--!strict
-- PhotoSystem — viewmodel FPS v3 (Gate 02B) : appareil compact + deux mains articulées.
-- Main droite : saisit la poignée, index près du déclencheur, pouce au dos.
-- Main gauche : soutient le boîtier, puis pince (pouce/index) le tirage à la sortie
-- de la fente et le garde en main. Le tirage reste le même objet de bout en bout.
-- Les poses sont résolues par `solve(base, dt)` : `base` = repère caméra (Play) ou
-- n'importe quelle CFrame (aperçu en Edit, tools/preview_viewmodel.lua).

local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local HandRig = require(script.Parent.HandRig)

local Viewmodel = {}
Viewmodel.__index = Viewmodel

local A = CFrame.Angles
local rad = math.rad
local CM = 1 / 28

-- poses de l'appareil (repère caméra, studs)
local CAM_POSES = {
	Hidden = CFrame.new(0.3, -1.1, -0.75) * A(rad(-50), rad(-10), 0),
	Ready = CFrame.new(0.27, -0.3, -0.78) * A(rad(4), rad(-12), rad(2)),
	Aim = CFrame.new(0.02, -0.04, -0.3) * A(0, 0, 0),
	Shutter = CFrame.new(0.02, -0.05, -0.29) * A(rad(1.5), 0, 0),
	Eject = CFrame.new(0.16, -0.24, -0.72) * A(rad(-14), rad(62), rad(-6)),
	Holding = CFrame.new(0.36, -0.42, -0.82) * A(rad(4), rad(-18), rad(4)),
	Preview = CFrame.new(0.4, -0.5, -0.84) * A(rad(0), rad(-22), rad(6)),
}
-- tirage tenu (repère caméra)
local PHOTO_HOLD = CFrame.new(-0.2, -0.2, -0.66) * A(rad(-6), rad(12), rad(-5))
local PHOTO_PREVIEW = CFrame.new(-0.24, -0.33, -0.72) * A(rad(-18), rad(16), rad(-7))

-- Repère de main construit à partir de la direction des doigts et du dos de la main
-- (repère appareil/caméra) : l'avant-bras part toujours vers le bas et l'arrière.
local function handFrame(pos: Vector3, fingers: Vector3, back: Vector3): CFrame
	local z = -fingers.Unit
	local y = (back - z * back:Dot(z)).Unit
	local x = y:Cross(z)
	return CFrame.fromMatrix(pos, x, y, z)
end
-- main droite : paume sur le flanc droit, doigts vers l'avant/haut autour de la poignée
local RIGHT_FINGERS = Vector3.new(-0.15, 0.7, -1)
local RIGHT_BACK = Vector3.new(1, 0, 0.15)
local RIGHT_PALM = Vector3.new(7.7, -1.0, 0.2) * CM
-- main gauche : paume vers le haut sous le boîtier, doigts vers la droite/avant
local LEFT_FINGERS = Vector3.new(0.75, 0.85, -0.45)
local LEFT_BACK = Vector3.new(0, -1, 0)
local LEFT_PALM = Vector3.new(-2.6, -6.0, 0.4) * CM
-- pince : la main gauche arrive par le bas-gauche
local PINCH_FINGERS = Vector3.new(0.75, 0.75, -0.55)
local PINCH_BACK = Vector3.new(-0.5, 0.2, 1)
local PALM_HALF = 3.6 * CM

function Viewmodel.new(assets: Folder, cfg: any, parent: Instance?)
	local self = setmetatable({}, Viewmodel)
	local root = Instance.new("Model")
	root.Name = "PhotoViewmodel"
	self.root = root
	self.camera = (assets:WaitForChild("InstantCamera") :: Model):Clone()
	self.camera.Parent = root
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
	self.button = self.camera:FindFirstChild("Button") :: BasePart?
	self.buttonRest = if self.button then self.camera:GetPivot():ToObjectSpace(self.button.CFrame) else nil
	local slot = (self.camera.PrimaryPart :: BasePart):FindFirstChild("Slot") :: Attachment?
	self.slotLocal = if slot then CFrame.new(self.camera:GetPivot():PointToObjectSpace(slot.WorldPosition)) else CFrame.new(0, -0.125, -0.15)
	-- point de pincement de la main gauche (milieu pouce/index) dans le repère du poignet
	self.left:apply(CFrame.identity, HandRig.poses.Pinch)
	local mid = (self.left:tip("Index") + self.left:tip("Thumb")) / 2
	self.pinchInWrist = CFrame.new(mid)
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

-- détache le tirage (matérialisation) : le contrôleur l'anime ensuite vers le monde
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

function Viewmodel:solve(base0: CFrame, dt: number)
	self.t += dt
	local fast = self.state == "Aim" or self.state == "Shutter"
	self.current = lerp(self.current, CAM_POSES[self.state] or CAM_POSES.Ready, dt, if fast then 16 else 9)
	-- balancement très léger (souris + marche)
	local md = if self.conn then UserInputService:GetMouseDelta() else Vector2.zero
	self.sway = self.sway:Lerp(Vector2.new(math.clamp(md.X, -20, 20), math.clamp(md.Y, -20, 20)) * 0.0012, 1 - math.exp(-dt * 8))
	local plr = game:GetService("Players").LocalPlayer
	local hum = (plr and plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")) :: Humanoid?
	local speed = if hum then hum.MoveDirection.Magnitude else 0
	local bob = CFrame.new(math.sin(self.t * 7) * 0.006 * speed, math.abs(math.cos(self.t * 7)) * 0.008 * speed, 0)
	local base = base0 * bob * CFrame.new(-self.sway.X, self.sway.Y, 0) * A(self.sway.Y * 0.5, self.sway.X * 0.5, 0)
	local camCF = base * self.current
	self.camera:PivotTo(camCF)
	if self.button and self.buttonRest then
		local press = 0
		if self.buttonT > 0 then
			self.buttonT -= dt
			press = 0.006
		end
		self.button.CFrame = camCF * self.buttonRest * CFrame.new(0, -press, 0)
	end
	-- main droite : toujours sur la poignée (pression de l'index au déclenchement)
	local rf = handFrame(Vector3.zero, RIGHT_FINGERS, RIGHT_BACK)
	local rightWrist = camCF * (CFrame.new(RIGHT_PALM) * rf * CFrame.new(0, 0, PALM_HALF))
	self.right:apply(rightWrist, if self.buttonT > 0 then HandRig.poses.GripPress else HandRig.poses.Grip)

	-- tirage + main gauche
	local leftWrist: CFrame
	local leftPose = HandRig.poses.Support
	if self.photo and self.photoMode ~= "none" then
		local h = self.photo.Size.Y
		if self.photoMode == "eject" then
			-- le papier sort de la fente (glisse vers l'avant de l'appareil)
			self.photoT = math.min(1, self.photoT + dt / 0.9)
			local out = self.photoT * h * 0.82
			local pcf = camCF * self.slotLocal * CFrame.new(0, 0, -out + h / 2) * A(rad(-90), 0, 0)
			self.photo.CFrame = pcf
			self.photoCurrent = base:ToObjectSpace(pcf)
			-- la main gauche vient se placer, pince ouverte, au bord sorti du papier
			local grab = (pcf * CFrame.new(0, -h / 2 + 0.03, 0)).Position
			leftWrist = self:_pinchAt(base, grab)
			leftPose = if self.photoT > 0.85 then HandRig.poses.Pinch else HandRig.poses.PinchOpen
		else
			local goal = if self.photoMode == "preview" then PHOTO_PREVIEW else PHOTO_HOLD
			self.photoCurrent = lerp(self.photoCurrent, goal, dt, 8)
			local pcf = base * self.photoCurrent
			self.photo.CFrame = pcf
			-- pince sur le coin bas-gauche du tirage
			local grab = (pcf * CFrame.new(-self.photo.Size.X / 2 + 0.04, -h / 2 + 0.06, 0)).Position
			leftWrist = self:_pinchAt(base, grab)
			leftPose = HandRig.poses.Pinch
		end
	else
		local lf = handFrame(Vector3.zero, LEFT_FINGERS, LEFT_BACK)
		leftWrist = camCF * (CFrame.new(LEFT_PALM) * lf * CFrame.new(0, 0, PALM_HALF))
	end
	self.left:apply(leftWrist, leftPose)

	-- visibilité : en visée l'appareil est à l'œil (vue par le viseur)
	local hide = (not self.visible) or ((self.state == "Aim" or self.state == "Shutter") and self.current.Position.Z > -0.5)
	for _, d in self.root:GetDescendants() do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = if hide then 1 else 0
		end
	end
end

-- poignet gauche tel que le point de pince (milieu pouce/index) soit sur `point`,
-- main orientée « venant du bas-gauche » dans le repère caméra `base`
function Viewmodel:_pinchAt(base: CFrame, point: Vector3): CFrame
	local rot = base.Rotation * handFrame(Vector3.zero, PINCH_FINGERS, PINCH_BACK)
	return CFrame.new(point) * rot * self.pinchInWrist:Inverse()
end

function Viewmodel:destroy()
	if self.conn then
		self.conn:Disconnect()
	end
	self.root:Destroy()
end

return Viewmodel
