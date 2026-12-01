--!strict
-- PhotoSystem — classification d'un cliché par le contenu effectivement visible.
-- Utilisé par le client (retour immédiat) ET re-exécuté par le serveur à partir de
-- la pose caméra déclarée (le serveur ne fait jamais confiance à la classification
-- ni à l'image du client).
--
-- Méthode : on échantillonne des points sur chaque cible taguée, on les projette
-- dans la zone photo carrée (centre de l'écran) avec la vraie pose / FOV / ratio,
-- puis on teste l'occultation par raycast depuis l'objectif. Seuils (Config.Classify) :
--   Portal   : ≥ PortalMinVisible des points visibles dans la zone ET aire ≥ PortalMinFill
--   Fragment : ≥ FragmentMinVisible des points visibles dans la zone ET hauteur ≥ FragmentMinHeight
--   Priorité : Portal > Fragment (meilleure couverture) > Plain.
-- Aucune proximité ni regard approximatif : une cible coupée par le cadre échoue.

local CollectionService = game:GetService("CollectionService")

export type Shot = {
	cf: CFrame, -- pose de la caméra au déclenchement
	fov: number, -- FOV vertical (degrés)
	aspect: number, -- largeur / hauteur du viewport
	zone: number, -- côté de la zone carrée (fraction de la hauteur)
}

export type Result = {
	kind: "Plain" | "Fragment" | "Portal",
	target: Instance?,
	targetId: string?,
	visible: number, -- fraction 0..1
	fill: number, -- aire projetée / aire zone
	rect: { number }?, -- {u0, v0, u1, v1} de la cible dans la zone (0..1, haut-gauche)
}

local Classifier = {}

-- point monde -> coordonnées zone (u, v ∈ [0,1] si dedans), ou nil si derrière
function Classifier.project(shot: Shot, p: Vector3): (number?, number?)
	local l = shot.cf:PointToObjectSpace(p)
	if l.Z >= -0.05 then
		return nil, nil
	end
	local th = math.tan(math.rad(shot.fov) / 2)
	local ny = (l.Y / -l.Z) / th -- -1 (bas) .. 1 (haut) en hauteur d'écran
	local nx = (l.X / -l.Z) / (th * shot.aspect) -- -1 .. 1 en largeur d'écran
	-- zone carrée : demi-côté = zone en Y ; = zone / aspect en X
	local hx, hy = shot.zone / shot.aspect, shot.zone
	return (nx / hx + 1) / 2, (1 - ny / hy) / 2
end

local function partSamples(part: BasePart, grid: number, faceOnly: boolean): { Vector3 }
	local s, cf = part.Size, part.CFrame
	local pts = {}
	if faceOnly then
		-- grille bords inclus (léger retrait) : le rectangle projeté couvre toute l'image
		for i = 0, grid - 1 do
			for j = 0, grid - 1 do
				local x = (i / (grid - 1) - 0.5) * 0.98
				local y = (j / (grid - 1) - 0.5) * 0.98
				table.insert(pts, (cf * CFrame.new(x * s.X, y * s.Y, -s.Z / 2 - 0.02)).Position)
			end
		end
	else
		table.insert(pts, cf.Position)
		for _, sx in { -1, 1 } do
			for _, sy in { -1, 1 } do
				for _, sz in { -1, 1 } do
					-- légèrement rentré : évite qu'un coin collé à une autre pièce soit « occulté »
					table.insert(pts, (cf * CFrame.new(sx * s.X * 0.42, sy * s.Y * 0.42, sz * s.Z * 0.42)).Position)
				end
			end
		end
	end
	return pts
end

local function samplesFor(target: Instance, grid: number): { Vector3 }
	if target:IsA("BasePart") then
		return partSamples(target, grid, true)
	end
	local pts = {}
	for _, d in target:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.9 and d.Size.Magnitude > 0.6 then
			for _, p in partSamples(d, grid, false) do
				table.insert(pts, p)
			end
		end
	end
	return pts
end

-- évalue une cible : fraction visible dans la zone, aire et rectangle projetés
function Classifier.measure(shot: Shot, target: Instance, ignore: { Instance }, grid: number): (number, number, { number }?)
	local pts = samplesFor(target, grid)
	if #pts == 0 then
		return 0, 0, nil
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = false
	local origin = shot.cf.Position
	local ok = 0
	local u0, v0, u1, v1 = math.huge, math.huge, -math.huge, -math.huge
	for _, p in pts do
		local u, v = Classifier.project(shot, p)
		if u and v and u >= 0 and u <= 1 and v >= 0 and v <= 1 then
			local dir = p - origin
			local hit = workspace:Raycast(origin, dir * 0.995, params)
			if not hit or hit.Instance == target or hit.Instance:IsDescendantOf(target) then
				ok += 1
				u0, v0, u1, v1 = math.min(u0, u), math.min(v0, v), math.max(u1, u), math.max(v1, v)
			end
		end
	end
	if ok == 0 then
		return 0, 0, nil
	end
	local rect = { u0, v0, u1, v1 }
	return ok / #pts, (u1 - u0) * (v1 - v0), rect
end

function Classifier.classify(shot: Shot, cfg: any, ignore: { Instance }): Result
	local c = cfg.Classify
	local best: Result = { kind = "Plain", visible = 0, fill = 0 }
	local maxD = c.MaxDistance
	-- portails
	for _, t in CollectionService:GetTagged(cfg.Tags.Portal) do
		if t:IsA("BasePart") and t:IsDescendantOf(workspace) and (t.Position - shot.cf.Position).Magnitude < maxD then
			local vis, fill, rect = Classifier.measure(shot, t, ignore, c.Grid)
			if vis >= c.PortalMinVisible and fill >= c.PortalMinFill then
				return { kind = "Portal", target = t, targetId = t:GetAttribute("DestinationId") :: string?, visible = vis, fill = fill, rect = rect }
			end
		end
	end
	-- fragments
	for _, t in CollectionService:GetTagged(cfg.Tags.Fragment) do
		if t:IsA("Model") and t:IsDescendantOf(workspace) and (t:GetPivot().Position - shot.cf.Position).Magnitude < maxD then
			local vis, fill, rect = Classifier.measure(shot, t, ignore, c.Grid)
			local height = if rect then rect[4] - rect[2] else 0
			if vis >= c.FragmentMinVisible and height >= c.FragmentMinHeight and vis > best.visible then
				best = { kind = "Fragment", target = t, targetId = t:GetAttribute("FragmentId") :: string?, visible = vis, fill = fill, rect = rect }
			end
		end
	end
	return best
end

return Classifier
