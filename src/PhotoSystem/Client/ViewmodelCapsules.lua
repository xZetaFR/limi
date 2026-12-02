--!strict
-- PhotoSystem — viewmodel FPS v4 (Gate 02C) : appareil compact + deux mains articulées.
-- Prises AJUSTÉES sur la géométrie (HandRig.fit) une fois à la création :
--  * main droite : paume sur le flanc droit, talon dépassant derrière, pouce sur le dos,
--    index sur le déclencheur, autres doigts enroulés sur la poignée avant ;
--  * main gauche : symétrique sur le flanc gauche tant qu'aucun tirage n'est tenu ;
--  * éjection : le tirage monte par la fente du DESSUS (visible sans tourner l'appareil),
--    la main gauche quitte le boîtier, pince le coin haut-gauche (pouce devant, index
--    derrière) et l'emporte. La main reste attachée au tirage (repère du tirage).
-- `solve(base, dt)` : `base` = repère caméra (Play) ou toute CFrame (aperçu Edit).

local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local HandRig = require(script.Parent.HandRig)

local Viewmodel = {}
Viewmodel.__index = Viewmodel

local A = CFrame.Angles
local rad = math.rad
local R = HandRig.FINGER_R

-- poses de l'appareil (repère caméra, studs)
local CAM_POSES = {
	Hidden = CFrame.new(0.22, -1.1, -0.75) * A(rad(-50), rad(-6), 0),
	Ready = CFrame.new(0.2, -0.33, -0.8) * A(rad(6), rad(-8), rad(1)),
	Aim = CFrame.new(0.02, -0.04, -0.3) * A(0, 0, 0),
	Shutter = CFrame.new(0.02, -0.05, -0.29) * A(rad(1.5), 0, 0),
	Eject = CFrame.new(0.16, -0.36, -0.78) * A(rad(14), rad(-6), 0),
	Holding = CFrame.new(0.34, -0.42, -0.84) * A(rad(6), rad(-14), rad(3)),
	Preview = CFrame.new(0.38, -0.5, -0.86) * A(rad(2), rad(-18), rad(5)),
}
-- tirage tenu (repère caméra)
local PHOTO_HOLD = CFrame.new(-0.2, -0.22, -0.68) * A(rad(-4), rad(10), rad(-3))
local PHOTO_PREVIEW = CFrame.new(-0.24, -0.34, -0.74) * A(rad(-16), rad(14), rad(-5))

-- géométrie de l'appareil (repère pivot, mesurée sur l'asset normalisé v3)
local BODY = Vector3.new(0.464, 0.321, 0.286)
local SLOT = Vector3.new(-0.03, BODY.Y / 2, 0.035) -- fente supérieure
local BUTTON_TOP = Vector3.new(0.161, 0.189, -0.057)

-- Repère de main : direction des doigts et dos de la main
local function handFrame(pos: Vector3, fingers: Vector3, back: Vector3): CFrame
	local z = -fingers.Unit
	local y = (back - z * back:Dot(z)).Unit
	local x = y:Cross(z)
	return CFrame.fromMatrix(pos, x, y, z)
end

-- Prises ajustées HORS LIGNE (tools/fit_hands.lua : poignet 6 ddl + doigts, cibles sur
-- la géométrie, pénalité de pénétration). Mains : repère appareil ; pince : repère du
-- coin haut-gauche du tirage (+Z = face image). Erreurs résiduelles en commentaire
-- (doigts avant, cachés par le boîtier).
local GRIPS = {
	RightGrip = { CFrame.new(0.3620, -0.0789, 0.2530, -0.3997, 0.9107, 0.1041, -0.8939, -0.3621, -0.2642, -0.2029, -0.1986, 0.9588), { fingers = { { 12.3, 36.6, 31.9, 22.3 }, { -18.0, 2.4, 36.4, 25.5 }, { -18.0, -5.0, 41.5, 29.0 }, { -18.0, -2.5, 42.4, 29.7 } }, thumb = { -13.2, 70.0, 2.5, 35.5, 53.8 } } }, -- Index=0.002 Middle=0.027 Pinky=0.042 Ring=0.033 Thumb=0.001
	LeftGrip = { CFrame.new(-0.4412, -0.1893, 0.1643, 0.1529, -0.9331, -0.3255, 0.7565, 0.3224, -0.5690, 0.6359, -0.1592, 0.7552), { fingers = { { -17.2, -4.6, 41.2, 28.8 }, { -9.4, -3.5, 55.0, 38.5 }, { -9.4, 4.0, 57.5, 40.2 }, { -6.3, 34.1, 26.6, 18.7 } }, thumb = { 87.3, 69.6, -5.0, 22.2, 70.0 } } }, -- erreurs ≤ 0.001
	PinchOpen = { CFrame.new(-0.2726, -0.2394, -0.0690, 0.1080, -0.8416, -0.5293, 0.1370, 0.5399, -0.8305, 0.9847, 0.0172, 0.1736), { fingers = { { -17.6, -4.2, 88.5, 61.9 }, { 2.0, 58.0, 74.0, 42.0 }, { 4.0, 64.0, 74.0, 42.0 }, { 8.0, 70.0, 74.0, 40.0 } }, thumb = { 71.9, 29.1, 14.0, 39.9, 34.0 } } },
	Pinch = { CFrame.new(-0.2771, -0.1519, -0.1303, 0.0028, -0.8190, -0.5738, 0.0037, 0.5738, -0.8190, 1.0000, 0.0002, 0.0046), { fingers = { { 15.8, 25.7, 85.0, 59.5 }, { 2.0, 58.0, 74.0, 42.0 }, { 4.0, 64.0, 74.0, 42.0 }, { 8.0, 70.0, 74.0, 40.0 } }, thumb = { 80.8, 55.8, 13.4, 37.0, 57.6 } } },
}
local CORNER_INSET = 0.03

function Viewmodel.new(assets: Folder, cfg: any, parent: Instance?)
	local self = setmetatable({}, Viewmodel)
	local root = Instance.new("Model")
	root.Name = "PhotoViewmodel"
	self.root = root
	self.camera = (assets:WaitForChild("InstantCamera") :: Model):Clone()
	self.camera.Parent = root
	-- fente supérieure (détail visuel ; la fente avant du mesh reste décorative)
	local slit = Instance.new("Part")
	slit.Name = "SlotTop"
	slit.Size = Vector3.new(0.335, 0.004, 0.016)
	slit.Color = Color3.fromRGB(38, 38, 40)
	slit.Material = Enum.Material.SmoothPlastic
	slit.CFrame = self.camera:GetPivot() * CFrame.new(SLOT + Vector3.new(0, 0.0005, 0))
	slit.Parent = self.camera
	local kit = assets:WaitForChild("HandKit") :: Folder
	self.right = HandRig.new(kit, 1, root)
	self.left = HandRig.new(kit, -1, root)
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
		end
	end
	for _, h in { self.right, self.left } do
		h.sleeve.Color = Color3.fromRGB(74, 76, 82)
		h.sleeve.Material = Enum.Material.Fabric
	end
	self.button = self.camera:FindFirstChild("Button") :: BasePart?
	self.buttonRest = if self.button then self.camera:GetPivot():ToObjectSpace(self.button.CFrame) else nil
	-- prises (constantes) ; pression : seul l'index est réajusté, poignet inchangé
	self.gripR = GRIPS.RightGrip
	local pressPose, pressErr = HandRig.fit(1, GRIPS.RightGrip[1], { Index = BUTTON_TOP + Vector3.new(0, R - 0.008, 0) }, GRIPS.RightGrip[2] :: any)
	self.gripRPress = { GRIPS.RightGrip[1], pressPose }
	self.gripL = GRIPS.LeftGrip
	self.pinch = GRIPS.Pinch
	self.pinchOpen = GRIPS.PinchOpen
	self.fitError = pressErr
	-- main gauche : ancre courante + transition (aucun « glissement » une fois arrivée)
	self.leftAnchor = "camera"
	self.leftFrom = nil :: CFrame?
	self.leftFromPose = nil :: any
	self.leftT = 1
	self.leftLast = CFrame.identity
	self.leftLastPose = self.gripL[2]
	self.state = "Hidden"
	self.current = CAM_POSES.Hidden
	self.photo = nil :: BasePart?
	self.photoMode = "none" -- none | eject | hold | preview
	self.photoT = 0
	self.photoCurrent = PHOTO_HOLD
	self.visible = true
	self.sway = Vector2.zero
	self.t = 0
	self.buttonT = 0
	root.Parent = parent or workspace.CurrentCamera
	if not parent then
		self.conn = RunService.RenderStepped:Connect(function(dt)
			self:solve(workspace.CurrentCamera.CFrame, dt)
		end)
	end
	return self
end

function Viewmodel:setState(state: string)
	self.state = state
end

function Viewmodel:setVisible(v: boolean)
	self.visible = v
end

-- repère du coin pincé (haut-gauche) du tirage
function Viewmodel:_corner(pcf: CFrame): CFrame
	local sz = (self.photo :: BasePart).Size
	return pcf * CFrame.new(-sz.X / 2 + CORNER_INSET, sz.Y / 2 - CORNER_INSET, 0)
end

function Viewmodel:spawnPhoto(size: Vector2): BasePart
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

function Viewmodel:holdPhoto(mode: string)
	self.photoMode = mode
end

function Viewmodel:releasePhoto(): BasePart?
	local p = self.photo
	self.photo = nil
	self.photoMode = "none"
	if p then
		p.Parent = workspace.CurrentCamera
	end
	return p
end

function Viewmodel:dropPhoto()
	if self.photo then
		self.photo:Destroy()
		self.photo = nil
	end
	self.photoMode = "none"
end

function Viewmodel:pressButton()
	self.buttonT = 0.16
end

local function lerp(a: CFrame, b: CFrame, dt: number, k: number): CFrame
	return a:Lerp(b, 1 - math.exp(-dt * k))
end

local function smooth(t: number): number
	return t * t * (3 - 2 * t)
end

function Viewmodel:_left(anchor: string, cf: CFrame, pose: any, dt: number, dur: number, base: CFrame)
	if anchor ~= self.leftAnchor then
		self.leftAnchor = anchor
		self.leftFrom = self.leftLast
		self.leftFromPose = self.leftLastPose
		self.leftT = 0
	end
	self.leftT = math.min(1, self.leftT + dt / dur)
	local w = smooth(self.leftT)
	local out, outPose = cf, pose
	if w < 1 and self.leftFrom then
		-- arc : la main passe DEVANT le boîtier (côté joueur), jamais à travers
		local a = math.sin(w * math.pi)
		out = (self.leftFrom :: CFrame):Lerp(cf, w) + (base.LookVector * -0.14 + base.UpVector * 0.03 - base.RightVector * 0.04) * a
		outPose = HandRig.lerpPose(self.leftFromPose, pose, w)
	end
	self.leftLast, self.leftLastPose = out, outPose
	self.left:apply(out, outPose)
end

function Viewmodel:solve(base0: CFrame, dt: number)
	self.t += dt
	local fast = self.state == "Aim" or self.state == "Shutter"
	self.current = lerp(self.current, CAM_POSES[self.state] or CAM_POSES.Ready, dt, if fast then 16 else 9)
	local md = if self.conn then UserInputService:GetMouseDelta() else Vector2.zero
	self.sway = self.sway:Lerp(Vector2.new(math.clamp(md.X, -20, 20), math.clamp(md.Y, -20, 20)) * 0.0012, 1 - math.exp(-dt * 8))
	local plr = game:GetService("Players").LocalPlayer
	local hum = (plr and plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")) :: Humanoid?
	local speed = if hum then hum.MoveDirection.Magnitude else 0
	local bob = CFrame.new(math.sin(self.t * 7) * 0.006 * speed, math.abs(math.cos(self.t * 7)) * 0.008 * speed, 0)
	local base = base0 * bob * CFrame.new(-self.sway.X, self.sway.Y, 0) * A(self.sway.Y * 0.5, self.sway.X * 0.5, 0)
	local camCF = base * self.current
	self.camera:PivotTo(camCF)
	local pressing = false
	if self.button and self.buttonRest then
		local press = 0
		if self.buttonT > 0 then
			self.buttonT -= dt
			press = 0.006
			pressing = true
		end
		self.button.CFrame = camCF * self.buttonRest * CFrame.new(0, -press, 0)
	end
	local g = if pressing then self.gripRPress else self.gripR
	self.right:apply(camCF * g[1], g[2])

	-- tirage + main gauche
	if self.photo and self.photoMode ~= "none" then
		local h = self.photo.Size.Y
		local pcf: CFrame
		if self.photoMode == "eject" then
			-- le papier monte par la fente supérieure (face image vers le joueur)
			self.photoT = math.min(1, self.photoT + dt / 0.9)
			local out = math.min(self.photoT / 0.8, 1) * h * 0.72
			pcf = camCF * CFrame.new(SLOT + Vector3.new(0, -h / 2 + out, 0))
			self.photo.CFrame = pcf
			self.photoCurrent = base:ToObjectSpace(pcf)
			if self.photoT < 0.35 then
				self:_left("camera", camCF * self.gripL[1], self.gripL[2], dt, 0.3, base)
			else
				if self.photoT > 0.85 then
					self:_left("photo", self:_corner(pcf) * self.pinch[1], self.pinch[2], dt, 0.12, base)
				else
					self:_left("photoOpen", self:_corner(pcf) * self.pinchOpen[1], self.pinchOpen[2], dt, 0.38, base)
				end
			end
		else
			local goal = if self.photoMode == "preview" then PHOTO_PREVIEW else PHOTO_HOLD
			self.photoCurrent = lerp(self.photoCurrent, goal, dt, 8)
			pcf = base * self.photoCurrent
			self.photo.CFrame = pcf
			self:_left("photo", self:_corner(pcf) * self.pinch[1], self.pinch[2], dt, 0.3, base)
		end
	else
		self:_left("camera", camCF * self.gripL[1], self.gripL[2], dt, 0.35, base)
	end

	local hide = (not self.visible) or ((self.state == "Aim" or self.state == "Shutter") and self.current.Position.Z > -0.5)
	for _, d in self.root:GetDescendants() do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = if hide then 1 else 0
		end
	end
end

function Viewmodel:destroy()
	if self.conn then
		self.conn:Disconnect()
	end
	self.root:Destroy()
end

return Viewmodel
