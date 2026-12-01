--!strict
-- PhotoSystem — traversée des clichés-portails (client, propriétaire réseau de son
-- personnage). Détection : passage du centre du personnage de l'avant (+Z local)
-- à l'arrière du plan de la photo, à l'intérieur de l'ouverture. Arrivée : pose
-- `Arrival` de la destination (tag + DestinationId, ou résolveur de config),
-- orientation et vitesse RELATIVES conservées. Pas d'écran noir, pas de touche.
-- Sens unique (avant → arrière) ; anti-reboucle par délai.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Shared = require(script.Parent.Parent.Shared)

local PortalClient = {}

local function arrivalFor(cfg: any, id: string): CFrame?
	local fn = cfg.Destinations[id]
	if fn then
		return fn()
	end
	for _, a in CollectionService:GetTagged(cfg.Tags.Arrival) do
		if a:IsA("BasePart") and a:GetAttribute("DestinationId") == id then
			return a.CFrame
		end
	end
	return nil
end
PortalClient.arrivalFor = arrivalFor

function PortalClient.start(cfg: any, onCross: (id: string) -> ())
	local last = 0
	local prev: { [Instance]: number } = {}
	return RunService.Heartbeat:Connect(function()
		local char = Players.LocalPlayer.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return
		end
		local now = os.clock()
		for _, m in CollectionService:GetTagged(cfg.Tags.Placed) do
			if m:GetAttribute("Kind") ~= "Portal" then
				continue
			end
			local pcf = m:GetAttribute("PortalCFrame") :: CFrame?
			local hole = m:GetAttribute("Hole") :: Vector3?
			local v1 = m:GetAttribute("HoleV1") :: number?
			local scale = m:GetAttribute("Scale") :: number?
			if not (pcf and hole and v1 and scale) then
				continue
			end
			local dims = Shared.cardDims(cfg, scale)
			local l = pcf:PointToObjectSpace(root.Position)
			local z = l.Z
			local before = prev[m]
			prev[m] = z
			if before == nil or now - last < cfg.Portal.Cooldown then
				continue
			end
			-- ouverture dans le repère de la carte
			local imgTop = dims.h / 2 - dims.top
			local x0 = -dims.img / 2 + hole.X * dims.img
			local x1 = -dims.img / 2 + hole.Z * dims.img
			local yTop = imgTop - hole.Y * dims.img
			local yBot = imgTop - v1 * dims.img
			local inside = l.X > x0 and l.X < x1 and l.Y > yBot - 3.5 and l.Y < yTop
			if before > 0 and z <= 0 and inside then
				local id = m:GetAttribute("DestinationId") :: string?
				local arrival = id and arrivalFor(cfg, id)
				if arrival then
					last = now
					-- orientation/vitesse relatives au plan de la photo
					local delta = arrival.Rotation * pcf.Rotation:Inverse()
					local rel = pcf:ToObjectSpace(root.CFrame)
					local newCF = arrival * CFrame.new(math.clamp(rel.X, -1.5, 1.5), 0, -0.6) * rel.Rotation
					local vel = root.AssemblyLinearVelocity
					local cam = workspace.CurrentCamera
					local camRot = cam.CFrame.Rotation
					char:PivotTo(newCF)
					root.AssemblyLinearVelocity = delta:VectorToWorldSpace(vel)
					cam.CFrame = CFrame.new(newCF.Position + Vector3.new(0, 1.5, 0)) * delta * camRot
					prev = {}
					onCross(id :: string)
				end
			end
		end
	end)
end

return PortalClient
