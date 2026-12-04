--!strict
-- PhotoSystem — serveur (Gate 02B : intégrité). Ne dépend d'aucun lieu : tags + config.
--
-- Garanties (démo solo ; ce n'est PAS un anti-triche caméra complet) :
--  * Prise : pose caméra déclarée finie, orthonormée, à ≤ 6 studs de la tête ; FOV et
--    ratio bornés ; le serveur RE-CLASSIFIE lui-même (raycasts serveur). L'image
--    (rbxtemp://) reste locale au client : jamais transmise ni utilisée comme preuve.
--  * Prises : à usage unique (rejeu impossible), TTL, plafond par joueur, supprimées à la
--    pose, à l'annulation, à l'expiration et au départ du joueur.
--  * Appels : limitation de débit par joueur et par remote, verrou « occupé » (pas
--    d'appels simultanés).
--  * Pose : CFrame finie, distance ≤ Place.MaxDistance depuis la tête, appuis vérifiés
--    côté serveur (fragment : un appui à chaque extrémité ; tirage : sol sous la base),
--    collisions sur la géométrie réelle INCLUANT les personnages (pose refusée si un
--    joueur occupe le volume), quotas par propriétaire + plafond global.
--  * Clonage : copie d'un modèle tagué présent dans Workspace, scripts retirés.
--  * Portail (Gate 02E) : pour une traversée sans rupture, le client transpose son
--    personnage DANS L'IMAGE où l'œil franchit le seuil, puis demande la VALIDATION au
--    serveur (proximité du plan, ouverture, sens, destination résolue, délai, cohérence
--    des positions annoncées avec la position répliquée). Refus → le client revient à sa
--    pose d'avant. Garde serveur : un joueur présent dans une destination sans traversée
--    validée récente est renvoyé à sa dernière position sûre.
--  * Reset : par propriétaire uniquement, remote absente sauf Demo.AllowReset.

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Root = script.Parent.Parent
local Classifier = require(Root.Classifier)
local Shared = require(Root.Shared)

local PhotoServer = {}

type Capture = { id: string, owner: Player, kind: string, targetId: string?, target: Instance?, rel: CFrame?, rect: { number }?, t: number }

local captures: { [string]: Capture } = {}
local placedBy: { [Player]: { Instance } } = {}
local placedAll: { Instance } = {}
local lastCall: { [Player]: { [string]: number } } = {}
local busy: { [Player]: boolean } = {}
local lastCross: { [Player]: number } = {}
local approved: { [Player]: { dest: string, t: number } } = {}
local safePos: { [Player]: CFrame } = {}
local unseenSince: { [Player]: number } = {}

local function rateOk(cfg: any, plr: Player, name: string): boolean
	local t = os.clock()
	local row = lastCall[plr] or {}
	lastCall[plr] = row
	local min = cfg.RateLimit[name] or 0.2
	if row[name] and t - row[name] < min then
		return false
	end
	row[name] = t
	return true
end

local function guard(cfg: any, plr: Player, name: string, fn: () -> any): any
	if not rateOk(cfg, plr, name) then
		return { ok = false, err = "débit" }
	end
	if busy[plr] then
		return { ok = false, err = "occupé" }
	end
	busy[plr] = true
	local ok, res = pcall(fn)
	busy[plr] = nil
	if not ok then
		warn("[PhotoSystem] " .. name .. " : " .. tostring(res))
		return { ok = false, err = "interne" }
	end
	return res
end

local function folderOf(parent: Instance, name: string, class: string): Instance
	local f = parent:FindFirstChild(name)
	if not f then
		f = Instance.new(class)
		f.Name = name
		f.Parent = parent
	end
	return f :: Instance
end

local function headOf(plr: Player): BasePart?
	local c = plr.Character
	return c and c:FindFirstChild("Head") :: BasePart?
end

local function arrivalFor(cfg: any, id: string?): BasePart?
	if typeof(id) ~= "string" then
		return nil
	end
	for _, a in CollectionService:GetTagged(cfg.Tags.Arrival) do
		if a:IsA("BasePart") and a:IsDescendantOf(workspace) and a:GetAttribute("DestinationId") == id then
			return a
		end
	end
	return nil
end

local function removeCapturesOf(plr: Player)
	for k, c in captures do
		if c.owner == plr then
			captures[k] = nil
		end
	end
end

local function pendingCount(plr: Player): (number, string?)
	local n, oldest, oldestT = 0, nil, math.huge
	for k, c in captures do
		if c.owner == plr then
			n += 1
			if c.t < oldestT then
				oldest, oldestT = k, c.t
			end
		end
	end
	return n, oldest
end

local function charsList(): { Instance }
	local t = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(t, p.Character)
		end
	end
	return t
end

-- collisions sur la géométrie réelle ; les personnages COMPTENT (pose dans un joueur refusée).
-- minY : on ignore la portion des pièces sous minY (tirage planté dans le sol).
local function blocked(parts: { BasePart }, exclude: { Instance }, minY: number?): (boolean, string?)
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Exclude
	op.FilterDescendantsInstances = exclude
	op.RespectCanCollide = true
	local anyHit = false
	local firstHit: string? = nil
	for _, p in parts do
		if p.CanCollide then
			local hits: { BasePart }
			local bottom = p.Position.Y - p.Size.Y / 2
			if minY and bottom < minY then
				local h = p.Size.Y - (minY - bottom)
				if h <= 0.05 then
					continue
				end
				-- portion hors-sol testée sur sa géométrie réelle (copie temporaire rognée) :
				-- une boîte englobante bloquerait à tort sous une arche
				local probe = Instance.new("Part")
				probe.Anchored = true
				probe.CanCollide = false
				probe.CanQuery = false
				probe.Transparency = 1
				probe.Size = Vector3.new(p.Size.X, h, math.max(p.Size.Z, 0.1))
				probe.CFrame = p.CFrame * CFrame.new(0, (p.Size.Y - h) / 2, 0)
				probe.Parent = p.Parent
				hits = workspace:GetPartsInPart(probe, op)
				probe:Destroy()
			else
				hits = workspace:GetPartsInPart(p, op)
			end
			for _, h in hits do
				local model = h:FindFirstAncestorOfClass("Model")
				if model and Players:GetPlayerFromCharacter(model) then
					return true, "joueur" -- prioritaire : un joueur occupe le volume
				end
			end
			if #hits > 0 and not anyHit then
				anyHit = true
				firstHit = p.Name .. "→" .. hits[1]:GetFullName()
			end
		end
	end
	return anyHit, if anyHit then "collision:" .. tostring(firstHit) else nil
end

-- appuis d'un fragment : rayons verticaux aux 4 coins de l'emprise, un appui à chaque extrémité
local function fragmentSupported(m: Model, cfg: any, exclude: { Instance }): boolean
	local pivot = m:GetPivot()
	local bcf, bsize = m:GetBoundingBox()
	local localBox = pivot:ToObjectSpace(bcf)
	local bx, bz = bsize.X / 2 - 0.3, bsize.Z / 2 - 0.3
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = exclude
	rp.RespectCanCollide = true
	local tol = cfg.Place.SupportTolerance
	local function on(x: number, z: number): boolean
		local p = (pivot * CFrame.new(localBox.X, 0, localBox.Z) * CFrame.new(x, 0, z)).Position
		local hit = workspace:Raycast(Vector3.new(p.X, pivot.Y + 1.5, p.Z), Vector3.new(0, -3, 0), rp)
		return hit ~= nil and math.abs(hit.Position.Y - pivot.Y) <= tol
	end
	return (on(bx, bz) or on(-bx, bz)) and (on(bx, -bz) or on(-bx, -bz))
end

local function stripScripts(m: Instance)
	for _, d in m:GetDescendants() do
		if d:IsA("BaseScript") or d:IsA("ModuleScript") then
			d:Destroy()
		end
	end
end

local function track(cfg: any, plr: Player, inst: Instance)
	CollectionService:AddTag(inst, cfg.Tags.Placed)
	inst:SetAttribute("OwnerId", plr.UserId)
	local mine = placedBy[plr] or {}
	placedBy[plr] = mine
	table.insert(mine, inst)
	table.insert(placedAll, inst)
	while #mine > cfg.Place.MaxPlaced do
		local old = table.remove(mine, 1)
		if old then
			old:Destroy()
		end
	end
	while #placedAll > cfg.Place.MaxPlacedTotal do
		local old = table.remove(placedAll, 1)
		if old then
			old:Destroy()
		end
	end
end

local function clearOwner(plr: Player)
	for _, i in placedBy[plr] or {} do
		i:Destroy()
	end
	placedBy[plr] = nil
	removeCapturesOf(plr)
end

function PhotoServer.Start(cfg: any)
	local R = folderOf(ReplicatedStorage, "PhotoSystemRemotes", "Folder")
	local function remote(name: string): RemoteFunction
		return folderOf(R, name, "RemoteFunction") :: RemoteFunction
	end
	local placed = folderOf(workspace, "PhotoPlaced", "Folder")

	-- 1) PRISE
	remote("Capture").OnServerInvoke = function(plr: Player, shot: any)
		return guard(cfg, plr, "Capture", function()
			if typeof(shot) ~= "table" or not Shared.validCFrame(shot.cf) or typeof(shot.fov) ~= "number" or typeof(shot.aspect) ~= "number" then
				return { ok = false, err = "format" }
			end
			if not (Shared.finite(shot.fov) and shot.fov >= 20 and shot.fov <= 120 and Shared.finite(shot.aspect) and shot.aspect >= 0.5 and shot.aspect <= 3) then
				return { ok = false, err = "valeurs" }
			end
			local head = headOf(plr)
			if not head or (head.Position - shot.cf.Position).Magnitude > 6 then
				return { ok = false, err = "pose" }
			end
			local n, oldest = pendingCount(plr)
			if n >= cfg.Photo.MaxPending and oldest then
				captures[oldest] = nil
			end
			local s = { cf = shot.cf, fov = shot.fov, aspect = shot.aspect, zone = cfg.Photo.Zone }
			local ignore = charsList()
			table.insert(ignore, placed)
			local res = Classifier.classify(s, cfg, ignore)
			if res.kind == "Portal" and not arrivalFor(cfg, res.targetId) then
				res = { kind = "Plain", visible = res.visible, fill = res.fill } -- destination inconnue
			end
			if res.kind == "Fragment" then
				local t = res.target
				if not (t and t:IsA("Model") and typeof(t:GetAttribute("FragmentId")) == "string") then
					res = { kind = "Plain", visible = res.visible, fill = res.fill }
				end
			end
			local id = HttpService:GenerateGUID(false)
			local rel: CFrame? = nil
			if res.kind == "Fragment" and res.target then
				rel = shot.cf:ToObjectSpace((res.target :: Model):GetPivot())
			end
			captures[id] = { id = id, owner = plr, kind = res.kind, targetId = res.targetId, target = res.target, rel = rel, rect = res.rect, t = os.clock() }
			return { ok = true, id = id, kind = res.kind, targetId = res.targetId, rect = res.rect, rel = rel, visible = res.visible, fill = res.fill }
		end)
	end

	-- 2) ANNULATION d'une prise (cliché rangé)
	remote("Discard").OnServerInvoke = function(plr: Player, id: any)
		return guard(cfg, plr, "Discard", function()
			local c = typeof(id) == "string" and captures[id] or nil
			if c and c.owner == plr then
				captures[id] = nil
				return { ok = true }
			end
			return { ok = false, err = "capture" }
		end)
	end

	-- 3) POSE
	remote("Place").OnServerInvoke = function(plr: Player, id: any, pose: any)
		return guard(cfg, plr, "Place", function()
			local cap = typeof(id) == "string" and captures[id] or nil
			if not cap or cap.owner ~= plr then
				return { ok = false, err = "capture" }
			end
			if os.clock() - cap.t > cfg.Photo.CaptureTTL then
				captures[id] = nil
				return { ok = false, err = "expirée" }
			end
			if not Shared.validCFrame(pose) then
				return { ok = false, err = "pose" }
			end
			local head = headOf(plr)
			if not head or (head.Position - pose.Position).Magnitude > cfg.Place.MaxDistance then
				return { ok = false, err = "distance" }
			end
			-- consommée dès maintenant : aucun rejeu possible, même en cas d'échec
			captures[id] = nil
			local inst: Instance
			if cap.kind == "Fragment" then
				local src = cap.target :: Model?
				if not src or not src:IsDescendantOf(workspace) or not CollectionService:HasTag(src, cfg.Tags.Fragment) then
					return { ok = false, err = "source" }
				end
				local m = src:Clone()
				stripScripts(m)
				CollectionService:RemoveTag(m, cfg.Tags.Fragment)
				local _, yaw, _ = pose:ToEulerAnglesYXZ() -- redressé : lacet seul
				m:PivotTo(CFrame.new(pose.Position) * CFrame.Angles(0, yaw, 0))
				local parts = {}
				for _, d in m:GetDescendants() do
					if d:IsA("BasePart") then
						d.Anchored = true
						table.insert(parts, d)
					end
				end
				m.Parent = placed
				local hit, why = blocked(parts, { m }, nil)
				if hit then
					m:Destroy()
					return { ok = false, err = why }
				end
				if not fragmentSupported(m, cfg, { m }) then
					m:Destroy()
					return { ok = false, err = "appuis" }
				end
				m:SetAttribute("Kind", "Fragment")
				inst = m
			else
				local d = Shared.dims(cfg, cap.kind, cap.rect)
				local base = pose.Position
				-- un sol réel sous la base
				local rp = RaycastParams.new()
				rp.FilterType = Enum.RaycastFilterType.Exclude
				rp.FilterDescendantsInstances = charsList()
				local ground = workspace:Raycast(base + Vector3.new(0, 0.5, 0), Vector3.new(0, -1.2, 0), rp)
				if not ground then
					return { ok = false, err = "appuis" }
				end
				local cf = Shared.cardCFrame(base, pose.LookVector, d)
				local model = Instance.new("Model")
				model.Name = if cap.kind == "Portal" then "PortalPhoto" else "PlainPhoto"
				local solids = {}
				for _, pc in Shared.cardPieces(cfg, cap.kind, d, cap.rect) do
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
					if pc.crop then
						p:SetAttribute("Crop", Vector3.new(pc.crop[1], pc.crop[2], pc.crop[3]))
						p:SetAttribute("CropV1", pc.crop[4])
					end
					p.Parent = model
					if pc.solid then
						table.insert(solids, p)
					end
				end
				model.WorldPivot = cf
				model:SetAttribute("Kind", cap.kind)
				model:SetAttribute("ImgW", d.imgW)
				model:SetAttribute("ImgH", d.imgH)
				model:SetAttribute("CardCFrame", cf)
				if cap.kind == "Portal" then
					model:SetAttribute("DestinationId", cap.targetId)
				end
				model.Parent = placed
				local hit, why = blocked(solids, { model }, base.Y + 0.2)
				if hit then
					model:Destroy()
					return { ok = false, err = why }
				end
				inst = model
			end
			inst:SetAttribute("CaptureId", id)
			track(cfg, plr, inst)
			return { ok = true }
		end)
	end

	-- 4) TRAVERSÉE DE PORTAIL : validation (le client s'est déjà transposé, cf. en-tête)
	remote("Cross").OnServerInvoke = function(plr: Player, portal: any, claimedPre: any, claimedPost: any)
		return guard(cfg, plr, "Cross", function()
			if typeof(portal) ~= "Instance" or not portal:IsA("Model") or portal.Parent ~= placed or portal:GetAttribute("Kind") ~= "Portal" then
				return { ok = false, err = "portail" }
			end
			local now = os.clock()
			if lastCross[plr] and now - lastCross[plr] < cfg.Portal.Cooldown then
				return { ok = false, err = "délai" }
			end
			local char = plr.Character
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			local imgW = portal:GetAttribute("ImgW") :: number?
			local imgH = portal:GetAttribute("ImgH") :: number?
			local openingPart = portal:FindFirstChild("Opening") :: BasePart?
			local destId = portal:GetAttribute("DestinationId") :: string?
			local arrival = arrivalFor(cfg, destId)
			if not (root and imgW and imgH and openingPart and arrival) then
				return { ok = false, err = "état" }
			end
			local function vec(v: any): boolean
				return typeof(v) == "Vector3" and Shared.finite(v.X) and Shared.finite(v.Y) and Shared.finite(v.Z)
			end
			if not (vec(claimedPre) and vec(claimedPost)) then
				return { ok = false, err = "position" }
			end
			local opening = openingPart.CFrame
			-- même transformation que le client (bas de l'ouverture ↔ sol sous l'arrivée)
			local M = (arrival.CFrame * CFrame.new(0, -3, 0)) * (opening * CFrame.new(0, -openingPart.Size.Y / 2, 0)):Inverse()
			-- l'arrivée annoncée doit être l'image exacte du départ annoncé…
			if ((M * claimedPre) - claimedPost).Magnitude > 2 then
				return { ok = false, err = "position" }
			end
			-- … et la position répliquée doit correspondre à l'une des deux (la réplication
			-- peut précéder ou suivre la requête)
			-- (tolérance : la position répliquée est en retard d'environ 0,3 s sur un joueur rapide)
			if math.min((claimedPre - root.Position).Magnitude, (claimedPost - root.Position).Magnitude) > 10 then
				return { ok = false, err = "position" }
			end
			local l = opening:PointToObjectSpace(claimedPre)
			local inside = math.abs(l.X) < imgW / 2 + 0.5 and l.Y > -imgH / 2 - 1 and l.Y < imgH / 2 + 1
			local near = math.abs(l.Z) < cfg.Portal.CrossTolerance
			if not (inside and near) then
				return { ok = false, err = "hors ouverture" }
			end
			lastCross[plr] = now
			approved[plr] = { dest = destId :: string, t = now }
			return { ok = true }
		end)
	end

	-- garde serveur : pas de présence dans une destination sans traversée validée
	task.spawn(function()
		while true do
			task.wait(0.5)
			-- outil de recette uniquement (attribut posé côté serveur, jamais par un client)
			if workspace:GetAttribute("PhotoDevNoGuard") == true then
				continue
			end
			for _, plr in Players:GetPlayers() do
				local char = plr.Character
				local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
				if not root then
					continue
				end
				local inDest: string? = nil
				for _, a in CollectionService:GetTagged(cfg.Tags.Arrival) do
					local m = a:FindFirstAncestorWhichIsA("Model")
					if m and a:GetAttribute("DestinationId") then
						local cf, size = m:GetBoundingBox()
						local l = cf:PointToObjectSpace(root.Position)
						if math.abs(l.X) < size.X / 2 and math.abs(l.Z) < size.Z / 2 and l.Y > -size.Y / 2 - 5 and l.Y < size.Y / 2 + 20 then
							inDest = a:GetAttribute("DestinationId")
						end
					end
				end
				local ap = approved[plr]
				if inDest then
					if not (ap and ap.dest == inDest) then
						-- délai de grâce : la requête de validation peut arriver juste après
						unseenSince[plr] = unseenSince[plr] or os.clock()
						if os.clock() - (unseenSince[plr] :: number) > 1.5 and safePos[plr] then
							-- entrée non validée : retour à la dernière position sûre
							char:PivotTo(safePos[plr] :: CFrame)
							unseenSince[plr] = nil
						end
					else
						unseenSince[plr] = nil
					end
				elseif not (ap and os.clock() - ap.t < 4) then
					-- hors destination (et pas juste après une traversée validée : la position
					-- répliquée peut encore être celle d'avant le seuil)
					approved[plr] = nil
					unseenSince[plr] = nil
					safePos[plr] = root.CFrame
				end
			end
		end
	end)

	-- 5) RESET de démonstration (propriétaire uniquement ; remote créée seulement si autorisée)
	if cfg.Demo.AllowReset then
		remote("Reset").OnServerInvoke = function(plr: Player)
			return guard(cfg, plr, "Reset", function()
				clearOwner(plr)
				plr:LoadCharacter()
				return { ok = true }
			end)
		end
	end

	-- compteurs publiés (diagnostic / tests) sur le dossier des remotes
	task.spawn(function()
		while true do
			local st = PhotoServer.Stats()
			R:SetAttribute("PendingCaptures", st.captures)
			R:SetAttribute("Placed", st.placed)
			task.wait(0.5)
		end
	end)
	-- nettoyage : expiration périodique, départ des joueurs
	task.spawn(function()
		while true do
			task.wait(10)
			local now = os.clock()
			for k, c in captures do
				if now - c.t > cfg.Photo.CaptureTTL or not c.owner.Parent then
					captures[k] = nil
				end
			end
			for i = #placedAll, 1, -1 do
				if not placedAll[i].Parent then
					table.remove(placedAll, i)
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(plr)
		clearOwner(plr)
		lastCall[plr] = nil
		busy[plr] = nil
		lastCross[plr] = nil
		approved[plr] = nil
		safePos[plr] = nil
		unseenSince[plr] = nil
	end)
end

function PhotoServer.Stats()
	local n = 0
	for _ in captures do
		n += 1
	end
	local owners = 0
	for _ in placedBy do
		owners += 1
	end
	return { captures = n, placed = #placedAll, owners = owners }
end

return PhotoServer
