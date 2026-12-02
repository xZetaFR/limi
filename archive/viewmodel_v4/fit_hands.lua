-- LIMI — ajustement HORS LIGNE des prises du viewmodel (Gate 02C). Exécuter en Edit
-- (python tools/studio_mcp.py luau tools/fit_hands.lua) puis recopier le bloc
-- imprimé dans Client/Viewmodel.lua (GRIPS). Optimise le poignet (6 ddl) + les doigts
-- (HandRig.fit) : bouts de doigts sur les cibles, pénalité de pénétration (paume et
-- articulations dans le boîtier ; doigts non pinceurs à travers le tirage).
local RS = game:GetService("ReplicatedStorage")
local tmp = Instance.new("Folder")
tmp.Parent = workspace
local cl = RS.PhotoSystem.Client:Clone()
cl.Parent = tmp
local H = require(cl.HandRig)
local R = H.FINGER_R
local A, rad = CFrame.Angles, math.rad

local BODY = Vector3.new(0.464, 0.321, 0.286)
local GRIP_MIN, GRIP_MAX = Vector3.new(0.11, -0.146, -0.184), Vector3.new(0.218, 0.118, -0.134)

local function hf(pos, fingers, back)
	local z = -fingers.Unit
	local y = (back - z * back:Dot(z)).Unit
	local x = y:Cross(z)
	return CFrame.fromMatrix(pos, x, y, z) * CFrame.new(0, 0, 3.6 / 28)
end

local function boxPen(p: Vector3, mn: Vector3, mx: Vector3, pad: number): number
	local d = math.min(p.X - (mn.X - pad), (mx.X + pad) - p.X, p.Y - (mn.Y - pad), (mx.Y + pad) - p.Y, p.Z - (mn.Z - pad), (mx.Z + pad) - p.Z)
	return if d > 0 then d else 0
end

local function palmPoints(wrist: CFrame): { Vector3 }
	local pts = {}
	for _, x in { -0.1, 0, 0.1 } do
		for _, z in { -0.02, -0.13, -0.24 } do
			table.insert(pts, (wrist * CFrame.new(x, -0.03, z)).Position) -- face paume
		end
	end
	return pts
end

local ORIENT -- { back = Vector3, fingers = Vector3, k = number } : orientation souhaitée
local function evaluate(side, wrist, targets, base, penFn)
	local pose, _, errs = H.fit(side, wrist, targets, base)
	local c = 0
	if ORIENT then
		c += ORIENT.k * ((1 - wrist.UpVector:Dot(ORIENT.back.Unit)) + 0.5 * (1 - wrist.LookVector:Dot(ORIENT.fingers.Unit)))
	end
	for _, e in errs do
		c += e * e
	end
	local pen = 0
	for w = 1, 5 do
		local p = if w == 5 then pose.thumb else pose.fingers[w]
		local pts = H.chainJoints(side, wrist, w, p)
		for i, q in pts do
			pen += penFn(q, w, i == #pts)
		end
	end
	for _, q in palmPoints(wrist) do
		pen += penFn(q, 0, false) * 2
	end
	return c + pen * pen * 4, pose, errs
end

local function optimize1(side, wrist0, targets, base, penFn)
	local off = { 0, 0, 0, 0, 0, 0 } -- dx dy dz (studs, repère poignet), rx ry rz (°)
	local function wristOf(o)
		return wrist0 * CFrame.new(o[1], o[2], o[3]) * A(rad(o[4]), rad(o[5]), rad(o[6]))
	end
	local best = evaluate(side, wristOf(off), targets, base, penFn)
	for _, step in { { 0.03, 10 }, { 0.015, 5 }, { 0.007, 2.5 }, { 0.003, 1 } } do
		local improved, n = true, 0
		while improved and n < 12 do
			improved = false
			n += 1
			for k = 1, 6 do
				for _, sgn in { 1, -1 } do
					local old = off[k]
					off[k] = old + sgn * (if k <= 3 then step[1] else step[2])
					local c = evaluate(side, wristOf(off), targets, base, penFn)
					if c < best - 1e-10 then
						best, improved = c, true
					else
						off[k] = old
					end
				end
				task.wait()
			end
		end
	end
	local w = wristOf(off)
	local _, pose, errs = evaluate(side, w, targets, base, penFn)
	return w, pose, errs, best
end

-- plusieurs départs (rotations du poignet autour de ses axes) : garde le meilleur
local function optimize(side, wrist0, targets, base, penFn)
	local bw, bp, be, bc
	for _, rz in { 0, -30, 30, 60, -60 } do
		for _, rx in { 0, -20, 20 } do
			local w, p, e, c = optimize1(side, wrist0 * A(rad(rx), 0, rad(rz)), targets, base, penFn)
			if not bc or c < bc then
				bw, bp, be, bc = w, p, e, c
			end
		end
	end
	return bw, bp, be, bc
end

local function fmtCF(cf: CFrame): string
	local t = { cf:GetComponents() }
	for i, v in t do
		t[i] = string.format("%.4f", v)
	end
	return "CFrame.new(" .. table.concat(t, ", ") .. ")"
end
local function fmtPose(p): string
	local f = {}
	for i = 1, 4 do
		local q = {}
		for j = 1, 4 do
			q[j] = string.format("%.1f", p.fingers[i][j])
		end
		f[i] = "{ " .. table.concat(q, ", ") .. " }"
	end
	local t = {}
	for j = 1, 5 do
		t[j] = string.format("%.1f", p.thumb[j])
	end
	return "{ fingers = { " .. table.concat(f, ", ") .. " }, thumb = { " .. table.concat(t, ", ") .. " } }"
end
local function fmtErr(e): string
	local s = {}
	for k, v in e do
		table.insert(s, k .. "=" .. string.format("%.3f", v))
	end
	table.sort(s)
	return table.concat(s, " ")
end

-- pénétration dans le boîtier (+ poignée avant) ; les bouts touchent la surface
local function camPen(q, _, isTip)
	local pad = if isTip then R * 0.6 else R * 0.85
	return math.max(boxPen(q, -BODY / 2, BODY / 2, pad), boxPen(q, GRIP_MIN, GRIP_MAX, pad))
end

local out = {}
local function grip(name, side, press)
	local wrist0 = hf(Vector3.new(side * 0.265, -0.035, 0.105), Vector3.new(-side * 0.08, 0.5, -1), Vector3.new(side, 0, 0.1))
	local fz = -BODY.Z / 2 - R
	local targets = {
		Thumb = Vector3.new(side * 0.14, -0.02, BODY.Z / 2 + R),
		Middle = Vector3.new(side * 0.165, 0.03, if side > 0 then -0.184 - R else fz),
		Ring = Vector3.new(side * 0.17, -0.04, if side > 0 then -0.184 - R else fz),
		Pinky = Vector3.new(side * 0.16, -0.1, fz),
		Index = if side > 0 then Vector3.new(0.161, 0.189 + R - press, -0.057) else Vector3.new(-0.19, 0.07, fz),
	}
	ORIENT = { back = Vector3.new(side, 0, 0.1), fingers = Vector3.new(-side * 0.08, 0.5, -1), k = 0.0005 }
	local w, pose, errs = optimize(side, wrist0, targets, H.poses.Grip, camPen)
	table.insert(out, string.format("\t%s = { %s, %s }, -- %s", name, fmtCF(w), fmtPose(pose), fmtErr(errs)))
end
grip("RightGrip", 1, 0)
grip("LeftGrip", -1, 0)

-- pince : repère « coin » du tirage (+Z = face image, +X vers l'intérieur, +Y vers le haut)
local HALF = 0.005
local lastPinch
local function pinch(name, open)
	local wrist0 = lastPinch or hf(Vector3.new(-0.14, -0.2, 0), Vector3.new(0.55, 0.8, 0), Vector3.new(-0.8, 0.55, 0))
	local targets = {
		Thumb = Vector3.new(0.008, -0.008, HALF + R + open),
		Index = Vector3.new(0.008, -0.004, -HALF - R - open),
	}
	local function pen(q, w, _)
		if w == 1 or w == 5 then
			return 0
		end
		-- tirage : x ∈ [-0.03, 0.28], y ∈ [-0.35, 0.03] autour du coin
		local inRect = q.X > -0.03 - R and q.X < 0.28 and q.Y > -0.35 and q.Y < 0.03 + R
		if inRect and math.abs(q.Z) < R + HALF then
			return R + HALF - math.abs(q.Z)
		end
		return 0
	end
	ORIENT = { back = Vector3.new(-0.8, 0.55, 0), fingers = Vector3.new(0.55, 0.8, 0), k = 0.003 }
	local w, pose, errs = optimize(-1, wrist0, targets, H.poses.Pinch, pen)
	lastPinch = w
	table.insert(out, string.format("\t%s = { %s, %s }, -- %s", name, fmtCF(w), fmtPose(pose), fmtErr(errs)))
end
pinch("PinchOpen", 0.035)
pinch("Pinch", 0)
tmp:Destroy()
return "local GRIPS = {\n" .. table.concat(out, "\n") .. "\n}"
