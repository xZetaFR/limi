--!strict
-- PhotoSystem — serveur : enregistrement des prises, re-classification, validation
-- et construction des poses, reset. Ne dépend d'aucun lieu : seulement des tags.
--
-- Sécurité / intégrité (démo solo, cf. GATE-02) :
--  * le client déclare la pose caméra de la prise ; le serveur vérifie qu'elle est
--    proche de la tête du joueur et RE-CLASSIFIE lui-même (raycasts serveur) ;
--  * l'image (rbxtemp://) reste locale au client : jamais transmise ni utilisée
--    comme preuve ; le serveur ne construit que la géométrie ;
--  * pose : types/valeurs validés, distance, collision, plafond d'instances.

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Root = script.Parent.Parent
local Classifier = require(Root.Classifier)
local Shared = require(Root.Shared)

local PhotoServer = {}

type Capture = { id: string, owner: Player, kind: string, targetId: string?, target: Instance?, rel: CFrame?, rect: { number }?, used: boolean, t: number }

local captures: { [string]: Capture } = {}
local placedOrder: { Instance } = {}

local function remotes(): Folder
	local f = ReplicatedStorage:FindFirstChild("PhotoSystemRemotes") :: Folder?
	if not f then
		f = Instance.new("Folder")
		f.Name = "PhotoSystemRemotes"
		f.Parent = ReplicatedStorage
	end
	local folder = f :: Folder
	for _, n in { "Capture", "Place", "Reset" } do
		if not folder:FindFirstChild(n) then
			local r = Instance.new("RemoteFunction")
			r.Name = n
			r.Parent = folder
		end
	end
	return folder
end

local function placedFolder(): Folder
	local f = workspace:FindFirstChild("PhotoPlaced") :: Folder?
	if not f then
		f = Instance.new("Folder")
		f.Name = "PhotoPlaced"
		f.Parent = workspace
	end
	return f :: Folder
end

local function isFinite(v: Vector3): boolean
	return v.X == v.X and v.Y == v.Y and v.Z == v.Z and math.abs(v.X) < 1e6 and math.abs(v.Y) < 1e6 and math.abs(v.Z) < 1e6
end

local function headOf(plr: Player): BasePart?
	local c = plr.Character
	return c and c:FindFirstChild("Head") :: BasePart?
end

-- chevauchement avec le monde (hors personnages, hors objet testé), boîtes réduites.
-- minY : on ne teste que la portion des pièces au-dessus de minY (tirage « planté »).
local function overlaps(parts: { BasePart }, exclude: { Instance }, shrink: number, minY: number?): boolean
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Exclude
	op.FilterDescendantsInstances = exclude
	op.RespectCanCollide = true
	for _, p in parts do
		if p.CanCollide then
			local cf, size = p.CFrame, p.Size
			if minY then
				-- pièces verticales : on rogne le bas sous minY (axe Y de la pièce ≈ vertical)
				local bottom = cf.Position.Y - size.Y / 2
				if bottom < minY then
					local h = size.Y - (minY - bottom)
					if h <= 0.05 then
						continue
					end
					cf = cf * CFrame.new(0, (size.Y - h) / 2, 0)
					size = Vector3.new(size.X, h, size.Z)
				end
			end
			-- on ne réduit que les dimensions > 1 (une carte de 0,12 d'épaisseur reste testée)
			local function sh(v: number): number
				return if v > 1 then v - 2 * shrink else v
			end
			local s = Vector3.new(sh(size.X), sh(size.Y), sh(size.Z))
			if s.X > 0.05 and s.Y > 0.05 and s.Z > 0.05 then
				if #workspace:GetPartBoundsInBox(cf, s, op) > 0 then
					return true
				end
			end
		end
	end
	return false
end

local function characters(): { Instance }
	local t = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(t, p.Character)
		end
	end
	return t
end

local function track(inst: Instance, cfg: any)
	CollectionService:AddTag(inst, cfg.Tags.Placed)
	table.insert(placedOrder, inst)
	while #placedOrder > cfg.Place.MaxPlaced do
		local old = table.remove(placedOrder, 1)
		if old then
			old:Destroy()
		end
	end
end

function PhotoServer.Start(cfg: any)
	local R = remotes()
	local placed = placedFolder()

	-- 1) PRISE : pose déclarée → re-classification serveur
	local rCapture = R:FindFirstChild("Capture") :: RemoteFunction
	rCapture.OnServerInvoke = function(plr: Player, shot: any)
		if typeof(shot) ~= "table" or typeof(shot.cf) ~= "CFrame" or typeof(shot.fov) ~= "number" or typeof(shot.aspect) ~= "number" then
			return { ok = false, err = "format" }
		end
		local head = headOf(plr)
		if not head or (head.Position - shot.cf.Position).Magnitude > 6 then
			return { ok = false, err = "pose" }
		end
		local s = { cf = shot.cf, fov = math.clamp(shot.fov, 20, 120), aspect = math.clamp(shot.aspect, 0.5, 3), zone = cfg.Photo.Zone }
		local ignore = characters()
		table.insert(ignore, placed)
		local res = Classifier.classify(s, cfg, ignore)
		local id = HttpService:GenerateGUID(false)
		local rel: CFrame? = nil
		if res.kind == "Fragment" and res.target then
			rel = shot.cf:ToObjectSpace((res.target :: Model):GetPivot())
		end
		captures[id] = { id = id, owner = plr, kind = res.kind, targetId = res.targetId, target = res.target, rel = rel, rect = res.rect, used = false, t = os.clock() }
		return { ok = true, id = id, kind = res.kind, targetId = res.targetId, rect = res.rect, rel = rel, visible = res.visible, fill = res.fill }
	end

	-- 2) POSE : validation + construction
	local rPlace = R:FindFirstChild("Place") :: RemoteFunction
	rPlace.OnServerInvoke = function(plr: Player, id: any, pose: any)
		local cap = typeof(id) == "string" and captures[id] or nil
		if not cap or cap.owner ~= plr or cap.used then
			return { ok = false, err = "capture" }
		end
		if typeof(pose) ~= "CFrame" or not isFinite(pose.Position) then
			return { ok = false, err = "pose" }
		end
		local head = headOf(plr)
		if not head or (head.Position - pose.Position).Magnitude > cfg.Place.MaxDistance + 10 then
			return { ok = false, err = "distance" }
		end
		local exclude = characters()
		local inst: Instance
		if cap.kind == "Fragment" then
			local src = cap.target :: Model?
			if not src or not src.Parent then
				return { ok = false, err = "source" }
			end
			local m = src:Clone()
			-- redressé : seul le lacet compte (pas de physique explosive)
			local _, yaw, _ = pose:ToEulerAnglesYXZ()
			m:PivotTo(CFrame.new(pose.Position) * CFrame.Angles(0, yaw, 0))
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then
					d.Anchored = true
				end
			end
			m:SetAttribute("FromCapture", id)
			CollectionService:RemoveTag(m, cfg.Tags.Fragment) -- la copie n'est pas une nouvelle source
			local parts = {}
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then
					table.insert(parts, d)
				end
			end
			m.Parent = placed
			table.insert(exclude, m)
			-- géométrie réelle des pièces solides (pas de boîte englobante)
			local op = OverlapParams.new()
			op.FilterType = Enum.RaycastFilterType.Exclude
			op.FilterDescendantsInstances = exclude
			op.RespectCanCollide = true
			local hit = false
			for _, p in parts do
				if p.CanCollide and #workspace:GetPartsInPart(p, op) > 0 then
					hit = true
					break
				end
			end
			if hit then
				m:Destroy()
				return { ok = false, err = "collision" }
			end
			inst = m
		else
			local scale, hole = Shared.cardLayout(cfg, cap.kind, cap.rect)
			local dims = Shared.cardDims(cfg, scale)
			local model = Instance.new("Model")
			model.Name = cap.kind == "Portal" and "PortalPhoto" or "PlainPhoto"
			model:SetAttribute("CaptureId", id)
			model:SetAttribute("Kind", cap.kind)
			model:SetAttribute("Scale", scale)
			if hole then
				model:SetAttribute("Hole", Vector3.new(hole[1], hole[2], hole[3]))
				model:SetAttribute("HoleV1", hole[4])
			end
			local anchorV = if hole then hole[4] else 1
			local base = pose.Position
			local cf = Shared.cardCFrame(base, pose.LookVector, dims, anchorV)
			local solids = {}
			for _, pc in Shared.cardPieces(cfg, cap.kind, dims, hole) do
				local p = Instance.new("Part")
				p.Name = pc.name
				p.Size = pc.size
				p.CFrame = cf * pc.offset
				p.Anchored = true
				p.CanCollide = pc.solid
				p.CanQuery = pc.solid
				p.CanTouch = false
				p.Material = Enum.Material.SmoothPlastic
				p.Color = Color3.fromRGB(240, 236, 226)
				p.Transparency = if pc.name == "Opening" then 1 else 0
				p.CastShadow = pc.solid
				p:SetAttribute("Crop", if #pc.crop == 4 then Vector3.new(pc.crop[1], pc.crop[2], pc.crop[3]) else nil)
				p:SetAttribute("CropV1", if #pc.crop == 4 then pc.crop[4] else nil)
				p.Parent = model
				if pc.solid then
					table.insert(solids, p)
				end
			end
			model.WorldPivot = cf
			if cap.kind == "Portal" then
				model:SetAttribute("DestinationId", cap.targetId)
				model:SetAttribute("PortalCFrame", cf)
			end
			model.Parent = placed
			table.insert(exclude, model)
			-- la partie enfouie sous le sol est tolérée : on ne teste que ce qui dépasse
			if overlaps(solids, exclude, cfg.Place.OverlapShrink, base.Y + 0.2) then
				model:Destroy()
				return { ok = false, err = "collision" }
			end
			inst = model
		end
		cap.used = true
		track(inst, cfg)
		return { ok = true, name = inst:GetFullName() }
	end

	-- 3) RESET de démonstration
	local rReset = R:FindFirstChild("Reset") :: RemoteFunction
	rReset.OnServerInvoke = function(plr: Player)
		for _, i in placedOrder do
			i:Destroy()
		end
		table.clear(placedOrder)
		for k, c in captures do
			if c.owner == plr then
				captures[k] = nil
			end
		end
		plr:LoadCharacter()
		return { ok = true }
	end

	Players.PlayerRemoving:Connect(function(plr)
		for k, c in captures do
			if c.owner == plr then
				captures[k] = nil
			end
		end
	end)
end

-- pour tests / outils
function PhotoServer.Stats()
	local n = 0
	for _ in captures do
		n += 1
	end
	return { captures = n, placed = #placedOrder }
end

return PhotoServer
