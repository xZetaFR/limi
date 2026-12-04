--!strict
-- PhotoSystem — portails côté client (Gate 02E : traversée continue).
--
-- 1) VUE = FENÊTRE OPTIQUE. La destination est rendue par un ViewportFrame (copie locale
--    du modèle de destination) avec une caméra PERPENDICULAIRE au plan de l'ouverture,
--    placée à l'œil transposé (même transformation que la traversée). Le cadrage décentré
--    (frustum « off-axis ») d'une vraie fenêtre est obtenu en décalant le ViewportFrame
--    dans la SurfaceGui : la projection d'un plan par une caméra perpendiculaire est
--    affine, donc l'image posée sur le plan est exacte quelle que soit la position de l'œil.
--    La SurfaceGui est portée par un plan-support local qui ne couvre que la partie de
--    l'ouverture réellement visible à l'écran, avec une densité de pixels adaptée :
--    l'image reste nette jusqu'au seuil.
-- 2) TRAVERSÉE LOCALE, MÊME IMAGE. Quand l'ŒIL (pas le centre du corps) atteint le plan,
--    le personnage, la caméra et la vitesse sont transposés avant le rendu de cette image
--    (Gate 02F : après la simulation physique, œil prédit — sinon le contrôleur du Humanoid
--    perd 30 % du premier pas) : position, orientation, vitesse et hauteur conservées,
--    aucune image intermédiaire. Le serveur VALIDE ensuite (géométrie, délai, débit) ; en cas
--    de refus, retour exact à la pose d'avant. Une surveillance serveur renvoie en arrière
--    tout joueur entré dans une destination sans traversée validée.
-- 3) Le viewmodel s'abaisse à l'approche du seuil (geste naturel de franchissement) :
--    l'appareil ne traverse jamais le plan avant l'œil.
-- 4) Ambiance : la réverbération de l'espace courant suit le joueur (attribut
--    AmbientReverb des modèles de destination / de la salle de départ). Aucun son de
--    traversée par défaut (Portal.CrossSound).

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local PortalClient = {}
PortalClient.groundGain = nil :: Vector3? -- fixé par start() depuis cfg.Portal.ViewLight.GroundGain

local TRIGGER = 0.12 -- studs : l'œil franchit le seuil (plan de l'ouverture) à cette distance
local TUCK_FAR, TUCK_NEAR = 2.2, 0.9 -- abaissement du viewmodel entre ces distances
local TARGET_PX = 1100 -- résolution visée (pixels) sur le plus grand côté visible
local MAX_VP_PX = 2600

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

-- transformation rigide « côté portail → côté destination » (bas de l'ouverture ↔ sol
-- sous l'arrivée) ; la même sert à la vue et à la traversée
local function mapping(opening: BasePart, arrival: BasePart): CFrame
	local base = opening.CFrame * CFrame.new(0, -opening.Size.Y / 2, 0)
	local arrivalBase = arrival.CFrame * CFrame.new(0, -3, 0)
	return arrivalBase * base:Inverse()
end
PortalClient.mapping = mapping

type View = {
	portal: Model, opening: BasePart, arrival: BasePart, dest: Model,
	proxy: Part, gui: SurfaceGui, sky: Frame, grad: UIGradient, vp: ViewportFrame, cam: Camera,
	flats: { { part: BasePart, color: Color3, lawn: boolean } }, gain: Vector3?,
}
local views: { [Instance]: View } = {}
local worldCache: { [string]: Model } = {}

local cfg_steep: number? = nil
local SKY_ZENITH = Color3.fromRGB(46, 112, 205)
local SKY_HORIZON = Color3.fromRGB(176, 212, 236)

local function attachView(cfg: any, portal: Model): View?
	local v = views[portal]
	if v then
		return v
	end
	local opening = portal:FindFirstChild("Opening") :: BasePart?
	local id = portal:GetAttribute("DestinationId") :: string?
	if not (opening and id) then
		return nil
	end
	local dest = destinationModel(id)
	local arrival = arrivalFor(cfg, id)
	if not (dest and arrival) then
		return nil
	end
	local proxy = Instance.new("Part")
	proxy.Name = "PortalViewPlane"
	proxy.Anchored, proxy.CanCollide, proxy.CanQuery, proxy.CanTouch, proxy.CastShadow = true, false, false, false, false
	proxy.Transparency = 1
	proxy.Size = Vector3.new(1, 1, 0.01)
	proxy.Parent = workspace.CurrentCamera
	local gui = Instance.new("SurfaceGui")
	gui.Name = "PortalView"
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 50
	gui.LightInfluence = 0
	gui.Adornee = proxy
	gui.ClipsDescendants = true
	-- ciel (dégradé recalculé selon le cadrage : horizon à la hauteur de l'œil)
	local sky = Instance.new("Frame")
	sky.BorderSizePixel = 0
	sky.BackgroundColor3 = Color3.new(1, 1, 1)
	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Parent = sky
	sky.Parent = gui
	local vp = Instance.new("ViewportFrame")
	vp.Size = UDim2.fromScale(1, 1)
	vp.BackgroundTransparency = 1
	-- éclairage du ViewportFrame calé sur la vraie cour (soleil chaud, ombres absentes :
	-- limite de l'API) ; cf. docs/reports/GATE-02E.md
	local L = cfg.Portal.ViewLight or {}
	vp.Ambient = L.Ambient or Color3.fromRGB(178, 170, 160)
	vp.LightColor = L.LightColor or Color3.fromRGB(255, 244, 226)
	vp.LightDirection = -Lighting:GetSunDirection()
	vp.Parent = sky
	local world = Instance.new("WorldModel")
	world.Parent = vp
	local copy = worldCache[id]
	if not copy then
		copy = dest:Clone()
		for _, d in (copy :: Model):GetDescendants() do
			if d:IsA("BaseScript") then
				d:Destroy()
			end
		end
		worldCache[id] = copy
	end
	local inst = (copy :: Model):Clone()
	inst.Parent = world
	-- surfaces horizontales minces (sol, dalles) : leur couleur d'origine, pour la
	-- compensation d'albédo de la vue (lumière du ciel absente du ViewportFrame)
	local flats = {}
	for _, d in inst:GetDescendants() do
		if d:IsA("BasePart") and math.abs(d.CFrame.UpVector.Y) > 0.9 and d.Size.Y < 2.5 and d.Size.X * d.Size.Z > 4 then
			local lawn = d.Material == Enum.Material.Grass or d.Material == Enum.Material.LeafyGrass
			table.insert(flats, { part = d, color = d.Color, lawn = lawn })
		end
	end
	local cam = Instance.new("Camera")
	cam.Parent = vp
	vp.CurrentCamera = cam
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	v = { portal = portal, opening = opening, arrival = arrival, dest = dest, proxy = proxy, gui = gui, sky = sky, grad = grad, vp = vp, cam = cam, flats = flats, gain = nil }
	views[portal] = v
	portal.Destroying:Connect(function()
		gui:Destroy()
		proxy:Destroy()
		views[portal] = nil
	end)
	return v
end

-- empreinte de l'écran sur le plan de l'ouverture (repère local), bornée à l'ouverture
local function visibleRegion(o: CFrame, W: number, H: number, cam: Camera): { number }?
	local vs = cam.ViewportSize
	local x0, x1, y0, y1 = math.huge, -math.huge, math.huge, -math.huge
	local escape = false
	for _, sp in { Vector2.new(0, 0), Vector2.new(vs.X, 0), Vector2.new(0, vs.Y), Vector2.new(vs.X, vs.Y), vs / 2 } do
		local ray = cam:ViewportPointToRay(sp.X, sp.Y)
		local p0 = o:PointToObjectSpace(ray.Origin)
		local d = o:VectorToObjectSpace(ray.Direction)
		if d.Z >= -1e-4 then
			escape = true -- ce rayon ne rencontre pas le plan devant l'œil
		else
			local t = -p0.Z / d.Z
			local hit = p0 + d * t
			x0, x1 = math.min(x0, hit.X), math.max(x1, hit.X)
			y0, y1 = math.min(y0, hit.Y), math.max(y1, hit.Y)
		end
	end
	if escape then
		x0, x1, y0, y1 = -W / 2, W / 2, -H / 2, H / 2
	end
	x0, x1 = math.max(x0, -W / 2), math.min(x1, W / 2)
	y0, y1 = math.max(y0, -H / 2), math.min(y1, H / 2)
	if x1 - x0 < 1e-3 or y1 - y0 < 1e-3 then
		return nil
	end
	return { x0, x1, y0, y1 }
end

local function skyColor(elev: number): Color3
	-- elev en radians au-dessus de l'horizon : horizon clair → zénith profond
	local z = workspace:GetAttribute("PortalSkyZenith")
	local hz = workspace:GetAttribute("PortalSkyHorizon")
	local zen = if typeof(z) == "Color3" then z else SKY_ZENITH
	local hor = if typeof(hz) == "Color3" then hz else SKY_HORIZON
	local t = math.clamp(elev / math.rad(55), 0, 1)
	return hor:Lerp(zen, math.sqrt(t))
end

local function updateView(v: View, cam: Camera)
	local o = v.opening.CFrame
	local W, H = v.opening.Size.X, v.opening.Size.Y
	local eye = o:PointToObjectSpace(cam.CFrame.Position)
	local ez = eye.Z
	if ez <= 0.01 then
		v.gui.Enabled = false
		return
	end
	local r = visibleRegion(o, W, H, cam)
	if not r then
		v.gui.Enabled = false
		return
	end
	local x0, x1, y0, y1 = r[1], r[2], r[3], r[4]
	v.gui.Enabled = true
	-- réglages d'étalonnage (outils de recette) : attributs Workspace facultatifs
	local tune = workspace:GetAttribute("PortalViewAmbient")
	if typeof(tune) == "Color3" then
		v.vp.Ambient = tune
	end
	tune = workspace:GetAttribute("PortalViewLight")
	if typeof(tune) == "Color3" then
		v.vp.LightColor = tune
	end
	-- direction de lumière : celle du soleil, rendue plus verticale (la lumière du
	-- ViewportFrame est bornée ; la vraie cour reçoit en plus la lumière du ciel au sol)
	local steep = workspace:GetAttribute("PortalViewSteep")
	local s0 = if typeof(steep) == "number" then steep else (cfg_steep or 0)
	v.vp.LightDirection = ((-Lighting:GetSunDirection()).Unit * (1 - s0) + Vector3.new(0, -1, 0) * s0).Unit
	-- compensation d'albédo, gains SCALAIRES (teinte préservée) : X = pelouse, Y = pierre
	local g = workspace:GetAttribute("PortalGroundGain")
	local gain = if typeof(g) == "Vector3" then g else (PortalClient.groundGain or Vector3.one)
	if gain ~= v.gain then
		v.gain = gain
		for _, f in v.flats do
			local c = f.color
			local k = if f.lawn then gain.X else gain.Y
			f.part.Color = Color3.new(math.min(1, c.R * k), math.min(1, c.G * k), math.min(1, c.B * k))
		end
	end
	tune = workspace:GetAttribute("PortalViewTint")
	if typeof(tune) == "Color3" then
		v.vp.ImageColor3 = tune
	end
	local rw, rh = x1 - x0, y1 - y0
	-- plan-support : exactement la région visible, un cheveu devant l'ouverture
	v.proxy.Size = Vector3.new(rw, rh, 0.01)
	v.proxy.CFrame = o * CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, 0.006)
	-- caméra perpendiculaire à l'œil transposé ; demi-cadrage couvrant la région
	local half = math.max(math.abs(x0 - eye.X), math.abs(x1 - eye.X), math.abs(y0 - eye.Y), math.abs(y1 - eye.Y)) * 1.01
	local fov = math.clamp(2 * math.deg(math.atan(half / ez)), 1, 120)
	half = ez * math.tan(math.rad(fov) / 2)
	local M = mapping(v.opening, v.arrival)
	v.cam.CFrame = M * o * CFrame.new(eye.X, eye.Y, ez) -- regard -Z local : perpendiculaire au plan
	v.cam.FieldOfView = fov
	-- densité de pixels : la région visible ≈ TARGET_PX, image complète bornée
	local k = math.min(TARGET_PX / math.max(rw, rh), MAX_VP_PX / (2 * half))
	v.gui.PixelsPerStud = k
	local size = 2 * half * k
	v.sky.Size = UDim2.fromOffset(size, size)
	v.sky.Position = UDim2.fromOffset((eye.X - half - x0) * k, (y1 - (eye.Y + half)) * k)
	-- dégradé du ciel : élévation de chaque bord vue depuis l'œil (horizon à mi-hauteur)
	local top = math.atan(half / ez)
	local kp = {}
	for i = 0, 4 do
		local f = i / 4
		local e = math.atan((1 - 2 * f) * half / ez)
		table.insert(kp, ColorSequenceKeypoint.new(f, skyColor(e)))
	end
	local _ = top
	v.grad.Color = ColorSequence.new(kp)
end

function PortalClient.start(cfg: any, rCross: RemoteFunction, onCross: (string?) -> ())
	local plr = Players.LocalPlayer
	local VL = cfg.Portal.ViewLight or {}
	PortalClient.groundGain = VL.GroundGain
	cfg_steep = VL.Steep
	SKY_ZENITH = VL.SkyZenith or SKY_ZENITH
	SKY_HORIZON = VL.SkyHorizon or SKY_HORIZON
	local cooldownUntil = 0
	local homeReverb = SoundService.AmbientReverb
	plr.CharacterAdded:Connect(function()
		SoundService.AmbientReverb = homeReverb
	end)
	local function setReverb(dest: Model?)
		local r = dest and dest:GetAttribute("AmbientReverb")
		if typeof(r) == "string" then
			local ok, e = pcall(function()
				return (Enum.ReverbType :: any)[r]
			end)
			if ok and e then
				SoundService.AmbientReverb = e
			end
		end
	end

	-- mesure de continuité (recette) : image suivant la traversée vs image transposée
	local probe: { cf: CFrame, vel: Vector3, frames: number }? = nil
	local floorParams = RaycastParams.new()
	floorParams.RespectCanCollide = true
	local function floorGap(char: Model, root: BasePart): number
		-- hauteur de la racine au-dessus du sol COLLISIONNABLE (recette du rebond vertical)
		floorParams.FilterDescendantsInstances = { char, workspace.CurrentCamera }
		local r = workspace:Raycast(root.Position, Vector3.new(0, -12, 0), floorParams)
		return if r then root.Position.Y - r.Position.Y else -1
	end
	local rendered: { [Instance]: number } = {} -- profondeur de l'œil à la dernière image rendue
	local lastRenderRoot: Vector3? = nil

	-- TRAVERSÉE (Gate 02F) : décidée et exécutée APRÈS la simulation physique (Heartbeat).
	-- Mesure (tools/portal_transfer_lab.py) : un transfert fait AVANT la simulation (rendu ou
	-- Stepped) fait calculer le pas suivant au contrôleur du Humanoid avec l'état de contact
	-- au sol de l'ancien emplacement : le premier pas ne parcourt que 70 % de la distance,
	-- le second 77 %. Fait après la simulation, aucune perte. L'œil de l'image suivante est
	-- prédit (caméra de la dernière image + déplacement de la racine depuis) : la traversée
	-- a lieu avant le rendu de l'image où l'œil aurait franchi le seuil.
	RunService.Heartbeat:Connect(function()
		local cam = workspace.CurrentCamera
		local char = plr.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not (char and root and lastRenderRoot) or os.clock() <= cooldownUntil then
			return
		end
		local eyeNext = cam.CFrame.Position + (root.Position - lastRenderRoot)
		for _, m in CollectionService:GetTagged(cfg.Tags.Placed) do
			if m:GetAttribute("Kind") ~= "Portal" or not m:IsA("Model") then
				continue
			end
			local opening = m:FindFirstChild("Opening") :: BasePart?
			local before = rendered[m]
			if not (opening and before) then
				continue
			end
			local o = opening.CFrame
			local W, H = opening.Size.X, opening.Size.Y
			local eye = o:PointToObjectSpace(eyeNext)
			local inside = math.abs(eye.X) < W / 2 - 0.15 and eye.Y > -H / 2 and eye.Y < H / 2 - 0.1
			local v = views[m]
			local arrival = v and v.arrival or arrivalFor(cfg, m:GetAttribute("DestinationId") :: string)
			if before > TRIGGER and eye.Z <= TRIGGER and inside and arrival then
				local M = mapping(opening, arrival :: BasePart)
				local preRoot = root.Position
				local vel = root.AssemblyLinearVelocity
				local gap0 = floorGap(char, root)
				char:PivotTo(M * char:GetPivot())
				root.AssemblyLinearVelocity = M:VectorToWorldSpace(vel)
				cam.CFrame = M * cam.CFrame
				cam.Focus = M * cam.Focus
				local gap1 = floorGap(char, root)
				cooldownUntil = os.clock() + 0.6
				probe = { cf = CFrame.new(M * eyeNext) * cam.CFrame.Rotation, vel = root.AssemblyLinearVelocity, frames = 0 }
				rendered = {}
				lastRenderRoot = nil
				local dest = destinationModel(m:GetAttribute("DestinationId") :: string)
				setReverb(dest)
				plr:SetAttribute("PhotoCrossCount", ((plr:GetAttribute("PhotoCrossCount") :: number?) or 0) + 1)
				plr:SetAttribute("PhotoCrossLog", string.format("eye=%.3f vel=%.2f sol_avant=%.3f sol_apres=%.3f t=%.3f", eye.Z, vel.Magnitude, gap0, gap1, os.clock()))
				onCross("pending")
				task.spawn(function()
					local res = rCross:InvokeServer(m, preRoot, root.Position)
					plr:SetAttribute("PhotoLastCross", if res then (if res.ok then "ok" else res.err) else "nil")
					if not (res and res.ok) then
						-- refus serveur : retour exact à la pose d'avant
						char:PivotTo(M:Inverse() * char:GetPivot())
						workspace.CurrentCamera.CFrame = M:Inverse() * workspace.CurrentCamera.CFrame
						SoundService.AmbientReverb = homeReverb
					end
					onCross(if res and res.ok then "ok" else "refused")
				end)
				return
			end
		end
	end)

	-- Juste après la caméra Roblox (Camera = 200), avant le viewmodel et le rendu : vue,
	-- abaissement du viewmodel, mémoire de l'œil rendu.
	RunService:BindToRenderStep("PhotoPortals", Enum.RenderPriority.Camera.Value + 2, function(dt)
		local cam = workspace.CurrentCamera
		local char = plr.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if probe then
			probe.frames += 1
			if probe.frames == 1 then
				local c = cam.CFrame
				local dPos = (c.Position - probe.cf.Position).Magnitude
				local dAng = math.deg(math.acos(math.clamp(c.LookVector:Dot(probe.cf.LookVector), -1, 1)))
				local v1 = if root then root.AssemblyLinearVelocity else Vector3.zero
				plr:SetAttribute("PhotoCrossContinuity", string.format("ecart_oeil_predit=%.3f rot=%.2f° vitesse=%.1f→%.1f",
					dPos, dAng, probe.vel.Magnitude, v1.Magnitude))
				probe = nil
			end
		end
		lastRenderRoot = if root then root.Position else nil
		local near = 0
		for _, m in CollectionService:GetTagged(cfg.Tags.Placed) do
			if m:GetAttribute("Kind") ~= "Portal" or not m:IsA("Model") then
				continue
			end
			if cfg.Portal.LiveView then
				attachView(cfg, m)
			end
			local opening = m:FindFirstChild("Opening") :: BasePart?
			if not opening then
				continue
			end
			local o = opening.CFrame
			local W, H = opening.Size.X, opening.Size.Y
			local eye = o:PointToObjectSpace(cam.CFrame.Position)
			local inside = math.abs(eye.X) < W / 2 - 0.15 and eye.Y > -H / 2 and eye.Y < H / 2 - 0.1
			-- abaissement du viewmodel à l'approche (dans l'axe de l'ouverture)
			if inside and eye.Z > 0 then
				near = math.max(near, math.clamp((TUCK_FAR - eye.Z) / (TUCK_FAR - TUCK_NEAR), 0, 1))
			end
			rendered[m] = eye.Z
		end
		for _, v in views do
			if v.portal.Parent then
				updateView(v, cam)
			end
		end
		plr:SetAttribute("PhotoPortalNear", near)
	end)
end

return PortalClient
