--!strict
-- PhotoSystem — main articulée procédurale (Gate 02B).
-- Pièces : avant-bras (Sleeve), paume (Palm), 4 doigts × 3 phalanges + pouce × 3
-- (Segment, capsule unité). Articulations résolues en cinématique directe à chaque
-- image (angles de flexion par phalange, écartement par doigt) : pas d'animation
-- importée, des poses procédurales vérifiées en capture.
--
-- Repère du poignet W : -Z = vers les doigts, +Y = dos de la main, X : pouce du côté
-- -X pour la main droite (+X pour la gauche). Unités : centimètres → studs (1:28).

local HandRig = {}
HandRig.__index = HandRig

local CM = 1 / 28
local A = CFrame.Angles
local rad = math.rad

-- géométrie (cm) : base des doigts sur le bord avant de la paume
local FINGERS = {
	{ name = "Index", x = -2.55, len = { 3.9, 2.4, 1.9 }, r = 0.78 },
	{ name = "Middle", x = -0.85, len = { 4.3, 2.7, 2.0 }, r = 0.8 },
	{ name = "Ring", x = 0.85, len = { 4.0, 2.5, 1.9 }, r = 0.76 },
	{ name = "Pinky", x = 2.45, len = { 3.2, 1.9, 1.7 }, r = 0.66 },
}
local PALM_LEN = 7.2
local THUMB = { base = Vector3.new(-3.0, -0.6, -2.4), len = { 3.4, 2.8, 2.3 }, r = 0.95 }

export type Pose = {
	fingers: { { number } }?, -- par doigt : {écartement°, flex1°, flex2°, flex3°}
	thumb: { number }?, -- {lacet°, tangage°, flex1°, flex2°, flex3°}
}

function HandRig.new(kit: Folder, side: number, parent: Instance)
	local self = setmetatable({}, HandRig)
	self.side = side -- +1 droite, -1 gauche
	local model = Instance.new("Model")
	model.Name = if side > 0 then "HandR" else "HandL"
	self.model = model
	local function make(name: string, tmpl: string): BasePart
		local p = (kit:FindFirstChild(tmpl) :: BasePart):Clone()
		p.Name = name
		p.Parent = model
		return p
	end
	self.sleeve = make("Sleeve", "Sleeve")
	-- avant-bras allongé (≈ 35 cm) : son extrémité reste hors champ, jamais « flottante »
	self.sleeveLen = self.sleeve.Size.Z * 1.9
	self.sleeve.Size = Vector3.new(self.sleeve.Size.X, self.sleeve.Size.Y, self.sleeveLen)
	self.palm = make("Palm", "Palm")
	self.segs = {}
	for _, f in FINGERS do
		for i = 1, 3 do
			local s = make(f.name .. i, "Segment")
			s.Size = Vector3.new(2 * f.r, 2 * f.r, f.len[i] + 2 * f.r * 0.9) * CM
			table.insert(self.segs, s)
		end
	end
	for i = 1, 3 do
		local s = make("Thumb" .. i, "Segment")
		s.Size = Vector3.new(2 * THUMB.r, 2 * THUMB.r, THUMB.len[i] + 2 * THUMB.r * 0.9) * CM
		table.insert(self.segs, s)
	end
	model.Parent = parent
	self.pose = HandRig.poses.Relaxed
	return self
end

-- cinématique directe : place toutes les pièces à partir du repère du poignet
function HandRig:apply(wrist: CFrame, pose: Pose)
	local s = self.side
	self.sleeve.CFrame = wrist * CFrame.new(0, 0, self.sleeveLen / 2 - 0.4 * CM)
	self.palm.CFrame = wrist * CFrame.new(0, 0, -PALM_LEN / 2 * CM)
	local k = 1
	for fi, f in FINGERS do
		local p = (pose.fingers or HandRig.poses.Relaxed.fingers :: any)[fi]
		local j = wrist * CFrame.new(s * f.x * CM, 0.1 * CM, -PALM_LEN * CM) * A(0, rad(s * p[1]), 0)
		for i = 1, 3 do
			j = j * A(rad(-p[i + 1]), 0, 0)
			local L = f.len[i] * CM
			self.segs[k].CFrame = j * CFrame.new(0, 0, -L / 2)
			j = j * CFrame.new(0, 0, -L)
			k += 1
		end
	end
	local t = pose.thumb or HandRig.poses.Relaxed.thumb :: any
	local j = wrist * CFrame.new(s * THUMB.base.X * CM, THUMB.base.Y * CM, THUMB.base.Z * CM)
		* A(0, rad(s * t[1]), 0) * A(rad(-t[2]), 0, 0)
	for i = 1, 3 do
		-- le pouce fléchit vers la paume : rotation autour de l'axe Y local
		j = j * A(0, rad(-s * t[i + 2]), 0)
		local L = THUMB.len[i] * CM
		self.segs[k].CFrame = j * CFrame.new(0, 0, -L / 2)
		j = j * CFrame.new(0, 0, -L)
		k += 1
	end
end

-- pointe d'un doigt (repère monde) après apply : utile pour placer le papier
function HandRig:tip(name: string): Vector3
	local seg = self.model:FindFirstChild(name .. "3") :: BasePart
	return (seg.CFrame * CFrame.new(0, 0, -seg.Size.Z / 2)).Position
end

-- poses (degrés)
HandRig.poses = {
	Relaxed = {
		fingers = { { -4, 18, 22, 12 }, { 0, 20, 25, 14 }, { 4, 22, 26, 14 }, { 8, 24, 28, 15 } },
		thumb = { 38, 22, 10, 12, 10 },
	},
	-- main droite autour de la poignée : doigts enroulés, index posé sur le déclencheur
	Grip = {
		fingers = { { -6, 18, 34, 18 }, { 0, 72, 70, 38 }, { 4, 76, 72, 38 }, { 9, 80, 70, 36 } },
		thumb = { 20, 8, 8, 6, 4 },
	},
	GripPress = {
		fingers = { { -6, 26, 44, 24 }, { 0, 72, 70, 38 }, { 4, 76, 72, 38 }, { 9, 80, 70, 36 } },
		thumb = { 20, 8, 8, 6, 4 },
	},
	-- main gauche sous le boîtier, paume vers le haut, doigts légèrement repliés
	Support = {
		fingers = { { -3, 12, 20, 12 }, { 0, 14, 22, 12 }, { 3, 16, 24, 14 }, { 6, 18, 26, 14 } },
		thumb = { 46, 18, 6, 10, 8 },
	},
	-- pince pouce/index ouverte puis fermée sur le bord du papier
	PinchOpen = {
		fingers = { { -2, 22, 18, 10 }, { 2, 55, 70, 40 }, { 4, 62, 72, 40 }, { 8, 68, 72, 38 } },
		thumb = { 52, 26, 4, 6, 4 },
	},
	Pinch = {
		fingers = { { 0, 32, 34, 22 }, { 2, 58, 74, 42 }, { 4, 64, 74, 42 }, { 8, 70, 74, 40 } },
		thumb = { 38, 30, 14, 18, 12 },
	},
}

-- ── Ajustement (Gate 02C) : positionner des bouts de doigts sur des cibles ────────
-- Cinématique directe « pure » (sans pièces) identique à apply : point de bout d'une
-- chaîne. Les bouts visés sont les centres des coussinets (cible = surface + normale × r).
local function chainJoints(s: number, wrist: CFrame, which: number, p: { number }): { Vector3 }
	local pts = {}
	if which <= 4 then
		local f = FINGERS[which]
		local j = wrist * CFrame.new(s * f.x * CM, 0.1 * CM, -PALM_LEN * CM) * A(0, rad(s * p[1]), 0)
		table.insert(pts, j.Position)
		for i = 1, 3 do
			j = j * A(rad(-p[i + 1]), 0, 0) * CFrame.new(0, 0, -f.len[i] * CM)
			table.insert(pts, j.Position)
		end
		return pts
	end
	local j = wrist * CFrame.new(s * THUMB.base.X * CM, THUMB.base.Y * CM, THUMB.base.Z * CM) * A(0, rad(s * p[1]), 0) * A(rad(-p[2]), 0, 0)
	table.insert(pts, j.Position)
	for i = 1, 3 do
		j = j * A(0, rad(-s * p[i + 2]), 0) * CFrame.new(0, 0, -THUMB.len[i] * CM)
		table.insert(pts, j.Position)
	end
	return pts
end
local function chainTip(s: number, wrist: CFrame, which: number, p: { number }): Vector3
	local pts = chainJoints(s, wrist, which, p)
	return pts[#pts]
end
HandRig.chainJoints = chainJoints
HandRig.PALM_LEN = PALM_LEN * CM

local NAMES = { Index = 1, Middle = 2, Ring = 3, Pinky = 4, Thumb = 5 }
-- bornes articulaires (degrés) ; phalange distale couplée (≈ 0,7 × intermédiaire)
local FBOUNDS = { { -18, 18 }, { -5, 95 }, { 0, 100 } }
local TBOUNDS = { { -20, 90 }, { -30, 70 }, { -5, 60 }, { -5, 70 }, { -5, 70 } }

local function fitChain(s: number, wrist: CFrame, which: number, target: Vector3, init: { number }): ({ number }, number)
	local thumb = which == 5
	local p = table.clone(init)
	local free = if thumb then { 1, 2, 3, 4, 5 } else { 1, 2, 3 }
	local function full(q: { number }): { number }
		if thumb then
			return q
		end
		return { q[1], q[2], q[3], q[3] * 0.7 }
	end
	local function cost(q: { number }): number
		local e = (chainTip(s, wrist, which, full(q)) - target).Magnitude
		return e * e
	end
	local q = if thumb then p else { p[1], p[2], p[3] }
	local best = cost(q)
	for _, step in { 12, 6, 3, 1.5, 0.75, 0.3 } do
		local improved = true
		local guard = 0
		while improved and guard < 60 do
			improved = false
			guard += 1
			for _, k in free do
				local b = if thumb then TBOUNDS[k] else FBOUNDS[k]
				for _, d in { step, -step } do
					local old = q[k]
					q[k] = math.clamp(old + d, b[1], b[2])
					local c = cost(q)
					if c < best - 1e-12 then
						best = c
						improved = true
					else
						q[k] = old
					end
				end
			end
		end
	end
	return full(q), math.sqrt(best)
end

-- Pose dont les bouts des doigts nommés atteignent `targets` (repère monde, comme
-- `wrist`) ; les autres doigts gardent la pose de départ. Renvoie la pose et l'erreur
-- maximale (studs) pour contrôle.
function HandRig.fit(side: number, wrist: CFrame, targets: { [string]: Vector3 }, from: Pose): (Pose, number, { [string]: number })
	local pose = { fingers = table.clone(from.fingers :: any), thumb = table.clone(from.thumb :: any) }
	local worst = 0
	local errs = {}
	for name, target in targets do
		local w = NAMES[name]
		local init = if w == 5 then pose.thumb else pose.fingers[w]
		local q, err = fitChain(side, wrist, w, target, init)
		if w == 5 then
			pose.thumb = q
		else
			pose.fingers[w] = q
		end
		worst = math.max(worst, err)
		errs[name] = err
	end
	return pose :: any, worst, errs
end

function HandRig.lerpPose(a: Pose, b: Pose, t: number): Pose
	local f = {}
	for i = 1, 4 do
		local fa, fb = (a.fingers :: any)[i], (b.fingers :: any)[i]
		f[i] = { fa[1] + (fb[1] - fa[1]) * t, fa[2] + (fb[2] - fa[2]) * t, fa[3] + (fb[3] - fa[3]) * t, fa[4] + (fb[4] - fa[4]) * t }
	end
	local th = {}
	for i = 1, 5 do
		th[i] = (a.thumb :: any)[i] + ((b.thumb :: any)[i] - (a.thumb :: any)[i]) * t
	end
	return { fingers = f, thumb = th }
end

HandRig.FINGER_R = 0.78 * CM

function HandRig:destroy()
	self.model:Destroy()
end

return HandRig
