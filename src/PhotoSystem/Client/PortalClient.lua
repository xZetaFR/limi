--!strict
-- PhotoSystem — portails côté client (Gate 02B).
-- 1) Traversée : le client DÉTECTE le passage du plan de l'ouverture (avant → arrière,
--    dans l'ouverture) puis DEMANDE au serveur, qui valide et déplace le personnage.
--    Le client ne fait que réaligner la caméra (rotation relative renvoyée).
-- 2) Vue : si Portal.LiveView, l'ouverture affiche un aperçu 3D local de la vraie
--    destination (ViewportFrame + WorldModel, copie locale du modèle de destination),
--    caméra recalée sur l'œil du joueur → parallaxe. Projection non décentrée et
--    éclairage du ViewportFrame (sans ombres) : ce n'est pas une fenêtre optique exacte.
--    Sinon : recadrage de la vraie photo (intérieur du tableau) — fait par le contrôleur.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local PortalClient = {}

local function destinationModel(id: string): Model?
	for _, d in workspace:GetDescendants() do
		if d:IsA("Model") and d:GetAttribute("DestinationId") == id and d.Parent and d.Parent.Name ~= "PhotoPlaced" then
			return d
		end
	end
	return nil
end

local function arrivalFor(cfg: any, id: string): BasePart?
	for _, a in CollectionService:GetTagged(cfg.Tags.Arrival) do
		if a:IsA("BasePart") and a:GetAttribute("DestinationId") == id then
			return a
		end
	end
	return nil
end

-- vue 3D locale dans l'ouverture
local views: { [Instance]: { vp: ViewportFrame, cam: Camera, opening: BasePart, arrival: BasePart } } = {}
local worldCache: { [string]: Model } = {}

local function attachView(cfg: any, portal: Model)
	if views[portal] then
		return
	end
	local opening = portal:FindFirstChild("Opening") :: BasePart?
	local id = portal:GetAttribute("DestinationId") :: string?
	if not (opening and id) then
		return
	end
	local dest = destinationModel(id)
	local arrival = arrivalFor(cfg, id)
	if not (dest and arrival) then
		return
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "PortalView"
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 60
	gui.LightInfluence = 0
	gui.Adornee = opening
	gui.ZOffset = 1
	-- ciel (dégradé) derrière la vue 3D : le ViewportFrame ne rend pas le Sky
	local sky = Instance.new("Frame")
	sky.Size = UDim2.fromScale(1, 1)
	sky.BorderSizePixel = 0
	sky.BackgroundColor3 = Color3.new(1, 1, 1)
	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new(Color3.fromRGB(64, 128, 206), Color3.fromRGB(196, 222, 238))
	grad.Parent = sky
	sky.Parent = gui
	local vp = Instance.new("ViewportFrame")
	vp.Size = UDim2.fromScale(1, 1)
	vp.BackgroundTransparency = 1
	vp.Ambient = Color3.fromRGB(150, 140, 128)
	vp.LightColor = Color3.fromRGB(255, 238, 214)
	vp.LightDirection = -Lighting:GetSunDirection()
	vp.Parent = sky
	local world = Instance.new("WorldModel")
	world.Parent = vp
	local copy = worldCache[id]
	if not copy then
		copy = dest:Clone()
		worldCache[id] = copy
	end
	local c = (copy :: Model):Clone()
	for _, d in c:GetDescendants() do
		if d:IsA("BaseScript") then
			d:Destroy()
		end
	end
	c.Parent = world
	local cam = Instance.new("Camera")
	cam.Parent = vp
	vp.CurrentCamera = cam
	-- un ViewportFrame ne s'affiche pas dans une SurfaceGui parentée à une pièce du
	-- Workspace (constaté en Play) : SurfaceGui placée dans la PlayerGui + Adornee
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	portal.Destroying:Connect(function()
		gui:Destroy()
	end)
	views[portal] = { vp = vp, cam = cam, opening = opening, arrival = arrival }
end

local function updateViews()
	local eye = workspace.CurrentCamera.CFrame
	for portal, v in views do
		if not portal.Parent or not v.opening.Parent then
			views[portal] = nil
			continue
		end
		local o = v.opening.CFrame
		local h = v.opening.Size.Y
		-- repère « bas de l'ouverture » ↔ « sol sous l'arrivée »
		local openingBase = o * CFrame.new(0, -h / 2, 0)
		local arrivalBase = v.arrival.CFrame * CFrame.new(0, -3, 0)
		local map = arrivalBase * openingBase:Inverse()
		local eyeLocal = o:PointToObjectSpace(eye.Position)
		local dist = math.max(0.6, eyeLocal.Z) -- l'œil est côté +Z (devant)
		local mappedEye = map * eye.Position
		local mappedCenter = map * o.Position
		v.cam.CFrame = CFrame.lookAt(mappedEye, mappedCenter)
		v.cam.FieldOfView = math.clamp(2 * math.deg(math.atan((h / 2) / dist)), 10, 120)
	end
end

function PortalClient.start(cfg: any, rCross: RemoteFunction, onCross: () -> ())
	local prev: { [Instance]: number } = {}
	local pending = false
	return RunService.RenderStepped:Connect(function()
		local char = Players.LocalPlayer.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		for _, m in CollectionService:GetTagged(cfg.Tags.Placed) do
			if m:GetAttribute("Kind") ~= "Portal" or not m:IsA("Model") then
				continue
			end
			if cfg.Portal.LiveView then
				attachView(cfg, m)
			end
			local opening = m:FindFirstChild("Opening") :: BasePart?
			local imgW = m:GetAttribute("ImgW") :: number?
			if not (root and opening and imgW) then
				continue
			end
			local l = opening.CFrame:PointToObjectSpace(root.Position)
			local before = prev[m]
			prev[m] = l.Z
			local inside = math.abs(l.X) < imgW / 2 and l.Y > -opening.Size.Y / 2 - 1 and l.Y < opening.Size.Y / 2 + 1
			if before and before > 0 and l.Z <= 0 and inside and not pending then
				pending = true
				local cam = workspace.CurrentCamera
				task.spawn(function()
					local res = rCross:InvokeServer(m, root.Position)
					Players.LocalPlayer:SetAttribute("PhotoLastCross", if res then (if res.ok then "ok" else res.err) else "nil")
					if res and res.ok and typeof(res.delta) == "CFrame" then
						-- caméra : même regard relatif de l'autre côté
						local head = char and char:FindFirstChild("Head") :: BasePart?
						local pos = if head then head.Position else cam.CFrame.Position
						cam.CFrame = CFrame.new(pos) * res.delta * cam.CFrame.Rotation
						onCross()
					end
					prev = {}
					pending = false
				end)
			end
		end
		updateViews()
	end)
end

return PortalClient
