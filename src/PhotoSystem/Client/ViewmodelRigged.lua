--!strict
-- PhotoSystem — viewmodel FPS v5 (Gate 02D) : mains riggées (meshes skinnés, 18 os par main).
-- Poses des doigts et prises : générées dans Blender (tools/meshes/limi_hands.py → HandPoses).
--
-- Animation (pas de poses interpolées « mécaniquement ») :
--  * appareil sur ressort amorti (poids, léger dépassement) + respiration, balancement de
--    marche, inertie à la souris, recul au déclenchement, vibration du moteur d'éjection ;
--  * main droite : prise fixe sur l'appareil ; l'index se pose sur le déclencheur en visée
--    (mi-course) puis presse et se relève ; micro-mouvements des doigts au repos ;
--  * main gauche (machine d'états) : camera → reach (atteinte en arc, main qui s'ouvre) →
--    close (pince qui se referme SUR le coin) → carry (la main porte le tirage, sur ressort ;
--    le tirage est calculé depuis la main : il ne peut ni glisser ni flotter) → release (les
--    doigts s'ouvrent sur place) → back (retour en arc, la main se referme EN arrivant sur
--    le boîtier). Plus de pince dans le vide.

local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local HandPoses = require(script.Parent.HandPoses)

local VM = {}
VM.__index = VM

local A = CFrame.Angles
local rad = math.rad

-- poses de l'appareil (repère caméra, studs) ; en visée, l'appareil reste en bas de
-- l'écran (dessus + index visibles), hors de la zone de cadrage
local CAM_POSES = {
	Hidden = CFrame.new(0.22, -1.1, -0.75) * A(rad(-50), rad(-6), 0),
	Ready = CFrame.new(0.2, -0.33, -0.8) * A(rad(6), rad(-8), rad(1)),
	Aim = CFrame.new(0.06, -0.47, -0.55) * A(rad(16), rad(-3), 0),
	Shutter = CFrame.new(0.06, -0.48, -0.55) * A(rad(17), rad(-3), 0),
	Eject = CFrame.new(0.16, -0.36, -0.78) * A(rad(14), rad(-6), 0),
	Holding = CFrame.new(0.34, -0.42, -0.84) * A(rad(6), rad(-14), rad(3)),
	Preview = CFrame.new(0.38, -0.5, -0.86) * A(rad(2), rad(-18), rad(5)),
}
local PHOTO_HOLD = CFrame.new(-0.2, -0.22, -0.68) * A(rad(-4), rad(10), rad(-3))
local PHOTO_PREVIEW = CFrame.new(-0.24, -0.34, -0.74) * A(rad(-16), rad(14), rad(-5))
local BODY = Vector3.new(0.464, 0.321, 0.286)
local SLOT = Vector3.new(-0.03, BODY.Y / 2, 0.035)

local function ease(t: number): number -- smootherstep
	t = math.clamp(t, 0, 1)
	return t * t * t * (t * (t * 6 - 15) + 10)
end

-- ── poses (quaternions → CFrames de rotation) ─────────────────────────────────────
type Pose = { [string]: CFrame }
local POSES: { [string]: { [string]: Pose } } = {}
for side, set in HandPoses.Bones do
	POSES[side] = {}
	for name, bones in set do
		local p: Pose = {}
		for b, q in bones do
			p[b] = CFrame.new(0, 0, 0, q[2], q[3], q[4], q[1])
		end
		POSES[side][name] = p
	end
end

local function blend(a: Pose, b: Pose, t: number): Pose
	local out: Pose = {}
	for k, v in a do
		out[k] = v:Lerp(b[k] or v, t)
	end
	return out
end

-- ── main riggée ───────────────────────────────────────────────────────────────────
local Hand = {}
Hand.__index = Hand

function Hand.new(template: Model, side: string, parent: Instance)
	local self = setmetatable({}, Hand)
	self.side = side
	self.model = template:Clone()
	self.bones = {} :: { [string]: Bone }
	self.parts = {} :: { BasePart }
	for _, d in self.model:GetDescendants() do
		if d:IsA("Bone") then
			self.bones[(d.Name:gsub("_" .. side .. "$", ""))] = d
		elseif d:IsA("BasePart") then
			table.insert(self.parts, d)
		end
	end
	self.root = self.bones.Root
	self.model.Parent = parent
	return self
end

-- place le repère d'armature (poignet) en `arm` (monde)
function Hand:place(arm: CFrame)
	local want = arm * HandPoses.RootRest
	local cur = self.root.WorldCFrame
	self.model:PivotTo(want * cur:Inverse() * self.model:GetPivot())
end

function Hand:apply(pose: Pose, extra: { [string]: CFrame }?)
	for name, rot in pose do
		local b = self.bones[name]
		if b then
			local e = extra and extra[name]
			b.Transform = if e then rot * e else rot
		end
	end
end

function Hand:setHidden(h: boolean)
	for _, p in self.parts do
		p.LocalTransparencyModifier = if h then 1 else 0
	end
end

-- ── ressort amorti sur une CFrame (position + rotation) ───────────────────────────
type Spring = { cf: CFrame, v: Vector3, w: Vector3 }
local function springStep(s: Spring, target: CFrame, dt: number, k: number, zeta: number)
	local c = 2 * math.sqrt(k) * zeta
	local n = math.max(1, math.ceil(dt / (1 / 120)))
	local h = dt / n
	for _ = 1, n do
		s.v += ((target.Position - s.cf.Position) * k - s.v * c) * h
		local rel = s.cf.Rotation:Inverse() * target.Rotation
		local axis, ang = rel:ToAxisAngle()
		if ang > math.pi then
			ang -= 2 * math.pi
		end
		s.w += (axis * ang * k - s.w * c) * h
		local rot = s.cf.Rotation
		local wm = s.w.Magnitude
		if wm > 1e-7 then
			rot = rot * CFrame.fromAxisAngle(s.w / wm, wm * h)
		end
		s.cf = CFrame.new(s.cf.Position + s.v * h) * rot
	end
end

-- ── viewmodel ─────────────────────────────────────────────────────────────────────
function VM.new(assets: Folder, cfg: any, parent: Instance?)
	local self = setmetatable({}, VM)
	local root = Instance.new("Model")
	root.Name = "PhotoViewmodel"
	self.root = root
	self.camera = (assets:WaitForChild("InstantCamera") :: Model):Clone()
	self.camera.Parent = root
	local slit = Instance.new("Part")
	slit.Name = "SlotTop"
	slit.Size = Vector3.new(0.335, 0.004, 0.016)
	slit.Color = Color3.fromRGB(38, 38, 40)
	slit.Material = Enum.Material.SmoothPlastic
	slit.CFrame = self.camera:GetPivot() * CFrame.new(SLOT + Vector3.new(0, 0.0005, 0))
	slit.Parent = self.camera
	for _, d in self.camera:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch, d.CastShadow = true, false, false, false, false
		end
	end
	self.button = self.camera:FindFirstChild("Button") :: BasePart?
	self.buttonRest = if self.button then self.camera:GetPivot():ToObjectSpace(self.button.CFrame) else nil
	self.right = Hand.new(assets:WaitForChild("HandR") :: Model, "R", root)
	self.left = Hand.new(assets:WaitForChild("HandL") :: Model, "L", root)
	-- textures de peau chargées d'avance (sinon mains blanches au premier affichage)
	task.spawn(function()
		pcall(function()
			game:GetService("ContentProvider"):PreloadAsync({ self.right.model, self.left.model })
		end)
	end)
	self.fitError = 0
	self.state = "Hidden"
	self.spring = { cf = CAM_POSES.Hidden, v = Vector3.zero, w = Vector3.zero } :: Spring
	self.photo = nil :: BasePart?
	self.photoMode = "none" -- none | eject | hold | preview
	self.photoT = 0
	self.visible = true
	self.sway = Vector2.zero
	self.t = 0
	self.pressT = math.huge
	self.hiddenSince = 0
	-- main gauche
	self.L = {
		mode = "camera", t = 0, dur = 0,
		fromRel = CFrame.identity, fromPose = POSES.L.Grip,
		arm = CFrame.identity, pose = POSES.L.Grip,
		carry = nil :: Spring?, carryT = 0,
	}
	root.Parent = parent or workspace.CurrentCamera
	if not parent then
		-- après la caméra Roblox ET la traversée de portail (même image)
		self.bindName = "PhotoViewmodel" .. tostring(math.random(1e6))
		self.conn = true
		RunService:BindToRenderStep(self.bindName, Enum.RenderPriority.Camera.Value + 5, function(dt)
			self:solve(workspace.CurrentCamera.CFrame, dt)
		end)
	end
	return self
end

function VM:setState(state: string)
	self.state = state
end

function VM:setVisible(v: boolean)
	self.visible = v
end

function VM:pressButton()
	self.pressT = 0
	-- recul : l'appareil plonge et bascule légèrement sous la pression
	self.spring.v += Vector3.new(0, -0.35, 0.12)
	self.spring.w += Vector3.new(-1.1, 0, 0)
end

function VM:spawnPhoto(size: Vector2): BasePart
	if self.photo then
		self.photo:Destroy()
	end
	local p = Instance.new("Part")
	p.Name = "HeldPhoto"
	p.Size = Vector3.new(size.X, size.Y, 0.006)
	p.Material = Enum.Material.SmoothPlastic
	p.Color = Color3.fromRGB(242, 238, 228)
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Parent = self.root
	self.photo = p
	self.photoMode = "eject"
	self.photoT = 0
	return p
end

function VM:holdPhoto(mode: string)
	self.photoMode = mode
end

function VM:_leftTo(mode: string, dur: number, base: CFrame)
	local L = self.L
	L.mode, L.t, L.dur = mode, 0, dur
	L.fromRel = base:ToObjectSpace(L.arm)
	L.fromPose = L.pose
end

function VM:releasePhoto(): BasePart?
	local p = self.photo
	self.photo = nil
	self.photoMode = "none"
	if p then
		p.Parent = workspace.CurrentCamera
	end
	if self.L.mode ~= "camera" and self.L.mode ~= "back" then
		self:_leftTo("release", 0.14, self.lastBase or CFrame.identity)
	end
	return p
end

function VM:dropPhoto()
	if self.photo then
		self.photo:Destroy()
		self.photo = nil
	end
	self.photoMode = "none"
	if self.L.mode ~= "camera" and self.L.mode ~= "back" then
		self:_leftTo("release", 0.12, self.lastBase or CFrame.identity)
	end
end

local function cornerOffset(p: BasePart): CFrame
	return CFrame.new(-p.Size.X / 2 + HandPoses.CornerInset, p.Size.Y / 2 - HandPoses.CornerInset, 0)
end

function VM:solve(base0: CFrame, dt: number)
	dt = math.min(dt, 1 / 20)
	self.t += dt
	local t = self.t
	-- entrées : souris (inertie) et marche (balancement)
	local md = if self.conn then UserInputService:GetMouseDelta() else Vector2.zero
	self.sway = self.sway:Lerp(Vector2.new(math.clamp(md.X, -25, 25), math.clamp(md.Y, -25, 25)) * 0.0011, 1 - math.exp(-dt * 7))
	local plr = game:GetService("Players").LocalPlayer
	local hum = (plr and plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")) :: Humanoid?
	local speed = if hum then hum.MoveDirection.Magnitude else 0
	local bob = CFrame.new(math.sin(t * 7) * 0.007 * speed, -math.abs(math.cos(t * 7)) * 0.009 * speed, 0) * A(0, 0, math.sin(t * 7) * 0.006 * speed)
	-- seuil d'un portail : l'appareil s'abaisse (geste de franchissement) et ne traverse
	-- jamais le plan avant l'œil (attribut posé par PortalClient, 0..1)
	local near = if plr then (plr:GetAttribute("PhotoPortalNear") :: number?) or 0 else 0
	self.tuck = (self.tuck or 0) + (near - (self.tuck or 0)) * (1 - math.exp(-dt * 10))
	local tk = self.tuck
	local base = base0 * bob * CFrame.new(-self.sway.X, self.sway.Y, 0) * A(self.sway.Y * 0.6, self.sway.X * 0.6, 0)
		* CFrame.new(0, -0.95 * tk, 0.35 * tk) * A(-0.55 * tk, 0, 0)
	self.lastBase = base

	-- appareil : ressort vers la pose d'état + respiration ; vibration du moteur à l'éjection
	local goal = CAM_POSES[self.state] or CAM_POSES.Ready
	local breathe = CFrame.new(0, math.sin(t * 1.15) * 0.0022, 0) * A(math.sin(t * 0.9) * 0.0035, math.sin(t * 0.6) * 0.002, math.sin(t * 0.75) * 0.0025)
	local fast = self.state == "Aim" or self.state == "Shutter"
	springStep(self.spring, goal * breathe, dt, if fast then 260 else 120, 0.78)
	local camLocal = self.spring.cf
	if self.photo and self.photoMode == "eject" and self.photoT < 1 then
		camLocal *= CFrame.new(math.sin(t * 230) * 0.0009, math.sin(t * 190) * 0.0007, 0)
	end
	local camCF = base * camLocal
	self.camera:PivotTo(camCF)

	-- index : mi-course en visée, pression franche au déclenchement, relâché ensuite
	self.pressT += dt
	local press = 0
	if self.pressT < 0.06 then
		press = self.pressT / 0.06
	elseif self.pressT < 0.12 then
		press = 1
	elseif self.pressT < 0.3 then
		press = 1 - ease((self.pressT - 0.12) / 0.18)
	end
	if (self.state == "Aim" or self.state == "Shutter") and press < 0.35 then
		press = math.max(press, 0.35)
	end
	if not self.visible then
		self.pressT = math.min(self.pressT, 0.07) -- tenu enfoncé pendant la prise (masquée)
	end
	if self.button and self.buttonRest then
		self.button.CFrame = camCF * self.buttonRest * CFrame.new(0, -0.006 * math.clamp((press - 0.35) / 0.65, 0, 1), 0)
	end
	-- micro-mouvements des doigts (vie) : flexion de quelques degrés, désynchronisée
	local function micro(phase: number): { [string]: CFrame }
		local e = {}
		for i, f in { "Index", "Middle", "Ring", "Pinky" } do
			local a = rad(1.2 * math.sin(t * 0.8 + phase + i * 0.9))
			e[f .. "2"] = A(-a, 0, 0)
		end
		return e
	end
	self.right:place(camCF * HandPoses.Wrist.GripR)
	self.right:apply(blend(POSES.R.Grip, POSES.R.Press, press), micro(0))

	-- tirage (éjection : piloté par la fente) et main gauche
	local L = self.L
	L.t += dt
	local w = if L.dur > 0 then math.clamp(L.t / L.dur, 0, 1) else 1
	local photo = self.photo
	local h = if photo then photo.Size.Y else 0
	if photo and self.photoMode == "eject" then
		self.photoT = math.min(1, self.photoT + dt / 0.9)
		local out = ease(math.min(self.photoT / 0.8, 1)) * h * 0.72
		photo.CFrame = camCF * CFrame.new(SLOT + Vector3.new(0, -h / 2 + out, 0))
		if L.mode == "camera" and self.photoT > 0.3 then
			self:_leftTo("reach", 0.42, base)
			w = 0
		end
	end
	local gripL = camCF * HandPoses.Wrist.GripL
	local arm: CFrame, pose: Pose
	if L.mode == "camera" then
		arm, pose = gripL, POSES.L.Grip
	elseif L.mode == "reach" and photo then
		local target = photo.CFrame * cornerOffset(photo) * HandPoses.Wrist.Pinch
		local e = ease(w)
		arm = base * L.fromRel:Lerp(base:ToObjectSpace(target), e)
		arm += (base.LookVector * -0.08 + base.UpVector * 0.03 - base.RightVector * 0.03) * math.sin(math.pi * e)
		pose = if w < 0.5 then blend(L.fromPose, POSES.L.Reach, ease(w * 2)) else blend(POSES.L.Reach, POSES.L.PinchOpen, ease((w - 0.5) * 2))
		if w >= 1 and self.photoT >= 0.85 then
			self:_leftTo("close", 0.1, base)
		end
	elseif L.mode == "close" and photo then
		arm = photo.CFrame * cornerOffset(photo) * HandPoses.Wrist.Pinch
		pose = blend(POSES.L.PinchOpen, POSES.L.Pinch, ease(w))
		if w >= 1 and self.photoMode ~= "eject" then
			L.mode, L.carryT = "carry", 0
			L.carry = { cf = arm, v = Vector3.zero, w = Vector3.zero }
		end
	elseif L.mode == "carry" and photo and L.carry then
		-- la main porte le tirage : sortie complète de la fente, puis vers la pose tenue
		L.carryT += dt
		local paperGoal: CFrame
		if L.carryT < 0.16 then
			paperGoal = camCF * CFrame.new(SLOT + Vector3.new(-0.01, h / 2 + 0.02, 0.01))
		else
			paperGoal = base * (if self.photoMode == "preview" then PHOTO_PREVIEW else PHOTO_HOLD)
		end
		local armGoal = paperGoal * cornerOffset(photo) * HandPoses.Wrist.Pinch
		springStep(L.carry, armGoal, dt, if L.carryT < 0.16 then 340 else 95, 0.85)
		arm, pose = L.carry.cf, POSES.L.Pinch
	elseif L.mode == "release" then
		arm = base * L.fromRel
		pose = blend(L.fromPose, POSES.L.Release, ease(w))
		if w >= 1 then
			self:_leftTo("back", 0.5, base)
		end
	elseif L.mode == "back" then
		local e = ease(w)
		arm = base * L.fromRel:Lerp(base:ToObjectSpace(gripL), e)
		arm += (base.LookVector * -0.07 - base.UpVector * 0.05) * math.sin(math.pi * e)
		pose = if w < 0.65 then blend(L.fromPose, POSES.L.Reach, ease(w / 0.65)) else blend(POSES.L.Reach, POSES.L.Grip, ease((w - 0.65) / 0.35))
		if w >= 1 then
			L.mode = "camera"
		end
	else
		-- état incohérent (tirage retiré pendant une transition) : retour au boîtier
		arm, pose = L.arm, L.pose
		self:_leftTo("back", 0.45, base)
	end
	L.arm, L.pose = arm, pose
	self.left:place(arm)
	self.left:apply(pose, if L.mode == "camera" then micro(2.1) else nil)
	-- le tirage tenu est calculé DEPUIS la main (aucun glissement possible)
	if photo and (L.mode == "carry") then
		photo.CFrame = arm * HandPoses.Wrist.Pinch:Inverse() * cornerOffset(photo):Inverse()
	end

	-- visibilité (capture : tout est masqué)
	local hide = not self.visible
	for _, d in self.camera:GetDescendants() do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = if hide then 1 else 0
		end
	end
	if photo then
		photo.LocalTransparencyModifier = if hide then 1 else 0
	end
	self.right:setHidden(hide)
	self.left:setHidden(hide)
end

function VM:destroy()
	if self.bindName then
		RunService:UnbindFromRenderStep(self.bindName)
	end
	self.root:Destroy()
end

return VM
