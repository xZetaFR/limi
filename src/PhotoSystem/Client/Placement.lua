--!strict
-- PhotoSystem — aperçu et calcul de pose côté client (le serveur re-valide).
-- Fragment : repère photo — l'objet garde sa position/orientation RELATIVES à la
--   caméra au moment de la prise (distance, décalage latéral, lacet), recalées sur la
--   caméra courante ; molette = distance ; R = rotation ; il descend jusqu'à reposer
--   sur des appuis réels (≥ 2 appuis aux extrémités). Aucun emplacement imposé.
-- Tirage (Plain / Portal) : planté verticalement là où vise le joueur, face à lui.

local CollectionService = game:GetService("CollectionService")
local Shared = require(script.Parent.Parent.Shared)
local PrintVisual = require(script.Parent.PrintVisual)

local Placement = {}
Placement.__index = Placement

export type Info = { kind: string, targetId: string?, rect: { number }?, rel: CFrame?, capture: any }

local function flatYaw(cf: CFrame): number
	local look = cf.LookVector
	return math.atan2(-look.X, -look.Z)
end

function Placement.new(cfg: any, info: Info, ignore: { Instance })
	local self = setmetatable({}, Placement)
	self.cfg = cfg
	self.info = info
	self.rot = 0
	self.ignore = ignore
	self.valid = false
	self.pose = nil :: CFrame?
	local ghost: Model
	if info.kind == "Fragment" then
		local src: Model? = nil
		for _, t in CollectionService:GetTagged(cfg.Tags.Fragment) do
			if t:IsA("Model") and t:GetAttribute("FragmentId") == info.targetId then
				src = t
			end
		end
		assert(src, "fragment source introuvable")
		ghost = src:Clone()
		local _, size = ghost:GetBoundingBox()
		self.footprint = size
		local rel = info.rel or CFrame.new(0, 0, -12)
		self.distance = math.clamp(-rel.Position.Z, cfg.Place.FragmentDistance.Min, cfg.Place.FragmentDistance.Max)
		self.lateral = math.clamp(rel.Position.X, -6, 6)
		local rx, ry, rz = rel:ToEulerAnglesYXZ()
		self.relYaw = ry
		local _ = rx, rz
		-- boîte englobante locale (au pivot, lacet nul)
		ghost:PivotTo(CFrame.identity)
		local bcf, bsize = ghost:GetBoundingBox()
		self.localBox = { cf = bcf, size = bsize }
	else
		self.dims = Shared.dims(cfg, info.kind, info.rect)
		ghost = Instance.new("Model")
		for _, pc in Shared.cardPieces(cfg, info.kind, self.dims, info.rect) do
			local p = Instance.new("Part")
			p.Name = pc.name
			p.Size = pc.size
			p.Color = Color3.fromRGB(240, 236, 226)
			p.Material = Enum.Material.SmoothPlastic
			p.Transparency = if pc.name == "Opening" then 1 else 0
			p:SetAttribute("Offset", pc.offset)
			p.Parent = ghost
			if pc.crop and info.capture then
				PrintVisual.onPart(p, Enum.NormalId.Back, info.capture, pc.crop, 30)
			end
		end
	end
	-- mémorise quelles pièces seront solides une fois posées (avant de les désactiver)
	self.collides = {}
	for _, d in ghost:GetDescendants() do
		if d:IsA("BasePart") then
			self.collides[d] = d.CanCollide
		end
	end
	for _, d in ghost:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
			d.LocalTransparencyModifier = 0.35
		end
	end
	CollectionService:RemoveTag(ghost, cfg.Tags.Fragment)
	ghost.Name = "PhotoPreview"
	local hl = Instance.new("Highlight")
	hl.FillTransparency = 1
	hl.OutlineTransparency = 0.2
	hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.Parent = ghost
	self.highlight = hl
	ghost.Parent = workspace.CurrentCamera
	self.ghost = ghost
	table.insert(self.ignore, ghost)
	return self
end

function Placement:rotate()
	self.rot += math.rad(self.cfg.Place.RotateStep)
end

function Placement:wheel(delta: number)
	if self.distance then
		self.distance = math.clamp(self.distance + delta, self.cfg.Place.FragmentDistance.Min, self.cfg.Place.FragmentDistance.Max)
	end
end

local function rayParams(ignore: { Instance }): RaycastParams
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = ignore
	rp.RespectCanCollide = true
	return rp
end

-- renvoie le premier obstacle (diagnostic) ou nil
local function overlapping(cf: CFrame, size: Vector3, ignore: { Instance }): BasePart?
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Exclude
	op.FilterDescendantsInstances = ignore
	op.RespectCanCollide = true
	local hits = workspace:GetPartBoundsInBox(cf, size, op)
	return hits[1]
end

function Placement:update()
	local cam = workspace.CurrentCamera
	local rp = rayParams(self.ignore)
	local valid = false
	local pose: CFrame? = nil
	if self.info.kind == "Fragment" then
		local yaw = flatYaw(cam.CFrame) + self.relYaw + self.rot
		-- alignement assisté optionnel : aimanté aux axes du monde s'il en est proche
		local assist = math.rad(self.cfg.Place.AlignAssist or 0)
		if assist > 0 then
			local q = math.round(yaw / (math.pi / 2)) * (math.pi / 2)
			if math.abs(yaw - q) <= assist then
				yaw = q
			end
		end
		local flat = CFrame.new(cam.CFrame.Position) * CFrame.Angles(0, flatYaw(cam.CFrame), 0)
		local center = (flat * CFrame.new(self.lateral, 0, -self.distance)).Position
		local rotCF = CFrame.Angles(0, yaw, 0)
		-- appuis : rayons verticaux aux 4 coins + centre de l'emprise
		local bx, bz = self.localBox.size.X / 2 - 0.3, self.localBox.size.Z / 2 - 0.3
		local top, hits = -math.huge, {}
		for _, o in { Vector3.new(bx, 0, bz), Vector3.new(-bx, 0, bz), Vector3.new(bx, 0, -bz), Vector3.new(-bx, 0, -bz), Vector3.zero } do
			local p = center + rotCF:VectorToWorldSpace(o)
			local hit = workspace:Raycast(Vector3.new(p.X, cam.CFrame.Position.Y + 12, p.Z), Vector3.new(0, -60, 0), rp)
			if hit then
				table.insert(hits, hit.Position.Y)
				top = math.max(top, hit.Position.Y)
			else
				table.insert(hits, -math.huge)
			end
		end
		if top > -math.huge then
			-- un appui à CHAQUE extrémité (coins 1-2 : +Z local, coins 3-4 : -Z local) :
			-- un porte-à-faux reposant sur une seule rive est refusé
			local tol = self.cfg.Place.SupportTolerance
			local function on(i: number): boolean
				return math.abs(hits[i] - top) <= tol
			end
			local endA = on(1) or on(2)
			local endB = on(3) or on(4)
			local supported = if endA and endB then 2 elseif endA or endB then 1 else 0
			pose = CFrame.new(center.X, top, center.Z) * rotCF
			self.ghost:PivotTo(pose)
			-- appuis aux deux extrémités (≥ 2 coins) ; chevauchement testé pièce par pièce,
			-- mêmes règles que le serveur (dimensions > 1 réduites de OverlapShrink)
			-- géométrie réelle (GetPartsInPart) : une arche ne bloque pas par sa boîte englobante
			local blocker: BasePart? = nil
			local op = OverlapParams.new()
			op.FilterType = Enum.RaycastFilterType.Exclude
			op.FilterDescendantsInstances = self.ignore
			op.RespectCanCollide = true
			for _, part in self.ghost:GetDescendants() do
				if part:IsA("BasePart") and self.collides[part] then
					blocker = workspace:GetPartsInPart(part, op)[1]
					if blocker then
						self.blockingPart = part.Name .. " " .. tostring(part.Size) .. " @" .. tostring(part.Position)
						break
					end
				end
			end
			self.reason = if supported < 2 then "appuis " .. supported elseif blocker then blocker:GetFullName() .. " ← " .. tostring(self.blockingPart) else nil
			valid = supported >= 2 and blocker == nil
		end
	else
		local origin = cam.CFrame.Position
		local hit = workspace:Raycast(origin, cam.CFrame.LookVector * self.cfg.Place.MaxDistance, rp)
		local ground: Vector3? = nil
		if hit then
			if hit.Normal.Y > 0.7 then
				ground = hit.Position
			else
				local back = hit.Position + hit.Normal * 0.6
				local down = workspace:Raycast(back + Vector3.new(0, 1, 0), Vector3.new(0, -40, 0), rp)
				if down then
					ground = down.Position
				end
			end
		end
		if ground then
			local look = cam.CFrame.LookVector
			local facing = (CFrame.Angles(0, self.rot, 0)):VectorToWorldSpace(Vector3.new(look.X, 0, look.Z))
			local cf = Shared.cardCFrame(ground, facing, self.dims)
			for _, p in self.ghost:GetChildren() do
				if p:IsA("BasePart") then
					p.CFrame = cf * (p:GetAttribute("Offset") :: CFrame)
				end
			end
			pose = CFrame.lookAt(ground, ground + facing)
			-- volume au-dessus du sol libre
			local h = self.dims.h
			local test = CFrame.new(ground + Vector3.new(0, h / 2 + 0.3, 0)) * cf.Rotation
			-- géométrie réelle (sonde temporaire) : pas de faux obstacle sous une arche
			if not self.probe then
				local pr = Instance.new("Part")
				pr.Name = "PhotoPlacementProbe"
				pr.Anchored, pr.CanCollide, pr.CanQuery, pr.CanTouch = true, false, false, false
				pr.Transparency = 1
				pr.Parent = workspace
				self.probe = pr
				table.insert(self.ignore, pr)
			end
			self.probe.Size = Vector3.new(self.dims.w - 0.5, h - 0.8, 0.3)
			self.probe.CFrame = test
			local op = OverlapParams.new()
			op.FilterType = Enum.RaycastFilterType.Exclude
			op.FilterDescendantsInstances = self.ignore
			op.RespectCanCollide = true
			local blocker = workspace:GetPartsInPart(self.probe, op)[1]
			self.reason = if blocker then blocker:GetFullName() else nil
			valid = blocker == nil
		end
	end
	self.pose = pose
	self.valid = valid
	self.highlight.OutlineColor = if valid then Color3.fromRGB(236, 230, 214) else Color3.fromRGB(182, 99, 73)
	self.ghost.Parent = if pose then workspace.CurrentCamera else nil
	return valid, pose
end

function Placement:destroy()
	if self.probe then
		self.probe:Destroy()
	end
	self.ghost:Destroy()
end

return Placement
