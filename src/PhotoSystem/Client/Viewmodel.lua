--!strict
-- PhotoSystem — viewmodel FPS : appareil instantané + bras, animé par ressorts.
-- Gabarits dans PhotoSystem/Assets (InstantCamera, ArmR, ArmL), orientés avant = -Z,
-- haut = +Y, à l'échelle réelle (studs). Rendu local (enfant de CurrentCamera).
-- Poses exprimées dans le repère caméra. Aucune secousse : balancement très léger.

local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Viewmodel = {}
Viewmodel.__index = Viewmodel

local A = CFrame.Angles
local function rad(d: number): number
	return math.rad(d)
end

-- poses (repère caméra) : appareil, bras droit, bras gauche
local POSES = {
	Hidden = { cam = CFrame.new(0.34, -1.35, -0.8) * A(rad(-45), rad(-10), 0) },
	Ready = { cam = CFrame.new(0.38, -0.4, -1.0) * A(rad(8), rad(-18), rad(3)) },
	Aim = { cam = CFrame.new(0, -0.02, -0.42) * A(0, 0, 0) },
	Shutter = { cam = CFrame.new(0, -0.03, -0.4) * A(rad(1.5), 0, 0) },
	Eject = { cam = CFrame.new(0.2, -0.3, -0.85) * A(rad(28), rad(-38), rad(8)) },
	Holding = { cam = CFrame.new(0.42, -0.5, -0.95) * A(rad(4), rad(-20), rad(6)) },
	Preview = { cam = CFrame.new(0.45, -0.62, -0.95) * A(rad(0), rad(-24), rad(8)) },
}
-- tirage tenu (repère caméra), main gauche
local PHOTO_HOLD = CFrame.new(-0.24, -0.26, -0.78) * A(rad(-8), rad(14), rad(-6))
local PHOTO_PREVIEW = CFrame.new(-0.3, -0.42, -0.85) * A(rad(-20), rad(18), rad(-8))

function Viewmodel.new(assets: Folder, cfg: any)
	local self = setmetatable({}, Viewmodel)
	local root = Instance.new("Model")
	root.Name = "PhotoViewmodel"
	self.root = root
	self.camera = (assets:WaitForChild("InstantCamera") :: Model):Clone()
	self.armR = (assets:WaitForChild("ArmR") :: Model):Clone()
	self.armL = (assets:WaitForChild("ArmL") :: Model):Clone()
	for _, m in { self.camera, self.armR, self.armL } do
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
				d.CastShadow = false
			end
		end
		m.Parent = root
	end
	self.button = self.camera:FindFirstChild("Button", true) :: BasePart?
	self.buttonRest = if self.button then (self.camera:GetPivot():ToObjectSpace(self.button.CFrame)) else nil
	local body = self.camera.PrimaryPart :: BasePart
	local slot = body:FindFirstChild("Slot") :: Attachment?
	-- position de la fente dans le repère du pivot de l'appareil (avant = -Z)
	self.slotLocal = if slot then CFrame.new(self.camera:GetPivot():PointToObjectSpace(slot.WorldPosition)) else CFrame.new(0, -0.18, -0.2)
	self.state = "Hidden"
	self.current = POSES.Hidden.cam
	self.photo = nil :: BasePart?
	self.photoMode = "none" -- none | eject | hold | preview
	self.photoT = 0
	self.photoCurrent = PHOTO_HOLD
	self.visible = true
	self.sway = Vector2.zero
	self.t = 0
	root.Parent = workspace.CurrentCamera
	self.conn = RunService.RenderStepped:Connect(function(dt)
		self:_step(dt)
	end)
	return self
end

function Viewmodel:setState(state: string)
	self.state = state
end

function Viewmodel:setVisible(v: boolean)
	self.visible = v
	for _, d in self.root:GetDescendants() do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = if v then 0 else 1
		end
	end
end

-- crée la feuille de papier (sortie de fente) : face avant = image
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

function Viewmodel:dropPhoto()
	if self.photo then
		self.photo:Destroy()
		self.photo = nil
	end
	self.photoMode = "none"
end

function Viewmodel:pressButton()
	self.buttonT = 0.18
end

function Viewmodel:_step(dt: number)
	self.t += dt
	local cam = workspace.CurrentCamera
	local target = (POSES[self.state] or POSES.Ready).cam
	local a = 1 - math.exp(-dt * (if self.state == "Aim" or self.state == "Shutter" then 16 else 10))
	self.current = self.current:Lerp(target, a)
	-- balancement léger : souris + marche
	local md = UserInputService:GetMouseDelta()
	self.sway = self.sway:Lerp(Vector2.new(math.clamp(md.X, -20, 20), math.clamp(md.Y, -20, 20)) * 0.0015, 1 - math.exp(-dt * 8))
	local hum = (game.Players.LocalPlayer.Character and game.Players.LocalPlayer.Character:FindFirstChildOfClass("Humanoid")) :: Humanoid?
	local speed = if hum then hum.MoveDirection.Magnitude else 0
	local bob = CFrame.new(math.sin(self.t * 7) * 0.008 * speed, math.abs(math.cos(self.t * 7)) * 0.01 * speed, 0)
	local sway = CFrame.new(-self.sway.X, self.sway.Y, 0) * A(self.sway.Y * 0.6, self.sway.X * 0.6, 0)
	local base = cam.CFrame * bob * sway
	local camCF = base * self.current
	self.camera:PivotTo(camCF)
	-- bouton : enfoncement bref
	if self.button and self.buttonRest then
		local press = 0
		if self.buttonT and self.buttonT > 0 then
			self.buttonT -= dt
			press = 0.006
		end
		self.button.CFrame = camCF * self.buttonRest * CFrame.new(0, 0, press)
	end
	-- bras droit : main sur le flanc droit de l'appareil ; bras gauche : soutien / tirage
	-- avant-bras inclinés : ils montent des coins bas de l'écran vers l'appareil
	self.armR:PivotTo(camCF * CFrame.new(0.42, -0.5, 0.42) * A(rad(28), rad(40), rad(-15)))
	local leftTarget: CFrame
	if self.photo and self.photoMode ~= "none" then
		if self.photoMode == "eject" then
			self.photoT = math.min(1, self.photoT + dt / 1.0)
			local out = self.photoT * self.photo.Size.Y
			local pcf = camCF * self.slotLocal * CFrame.new(0, 0, -out / 2 + 0.02) * A(rad(-90), 0, 0)
			self.photo.CFrame = pcf
			self.photoCurrent = cam.CFrame:ToObjectSpace(pcf)
			leftTarget = camCF * CFrame.new(-0.42, -0.5, 0.42) * A(rad(28), rad(-40), rad(15))
		else
			local goal = if self.photoMode == "preview" then PHOTO_PREVIEW else PHOTO_HOLD
			self.photoCurrent = self.photoCurrent:Lerp(goal, 1 - math.exp(-dt * 9))
			local pcf = base * self.photoCurrent
			self.photo.CFrame = pcf
			leftTarget = pcf * CFrame.new(-0.3, -0.25, 0.5) * A(rad(20), rad(-40), rad(10))
		end
	else
		leftTarget = camCF * CFrame.new(-0.42, -0.5, 0.42) * A(rad(28), rad(-40), rad(15))
	end
	self.armL:PivotTo(leftTarget)
	-- en visée, l'appareil est à l'œil : on le masque (vue par le viseur)
	local hideCam = self.state == "Aim" or self.state == "Shutter"
	for _, m in { self.camera, self.armR, self.armL } do
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				d.LocalTransparencyModifier = if (not self.visible) or (hideCam and (self.current.Position.Z > -0.6)) then 1 else 0
			end
		end
	end
end

function Viewmodel:destroy()
	self.conn:Disconnect()
	self.root:Destroy()
end

return Viewmodel
