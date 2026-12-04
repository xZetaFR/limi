--!strict
-- PhotoSystem — contrôleur client v2 (Gate 02B) : machine d'états, entrées, UI minimale,
-- sons synchronisés, matérialisation. États : Ready → Aim → Capturing → Ejecting →
-- Holding ⇄ Preview → (pose + matérialisation) → Ready. Une seule photo en main.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Root = script.Parent.Parent
local Config = require(Root.Config)
local Capture = require(script.Parent.Capture)
local Viewmodel = require(script.Parent.Viewmodel)
local PrintVisual = require(script.Parent.PrintVisual)
local Placement = require(script.Parent.Placement)
local PortalClient = require(script.Parent.PortalClient)

local Controller = {}

-- aide contextuelle discrète (aucun identifiant technique)
local LABELS = {
	Ready = "Clic droit  viser",
	Aim = "Clic gauche  déclencher",
	Holding = "E  poser      Q  ranger",
	Preview = "E  confirmer      R  pivoter      molette  distance      Q  annuler",
}

function Controller.Start(overrides: any?)
	local cfg = Config.build(overrides)
	local plr = Players.LocalPlayer
	local remotes = ReplicatedStorage:WaitForChild("PhotoSystemRemotes")
	local rCapture = remotes:WaitForChild("Capture") :: RemoteFunction
	local rPlace = remotes:WaitForChild("Place") :: RemoteFunction
	local rDiscard = remotes:WaitForChild("Discard") :: RemoteFunction
	local rCross = remotes:WaitForChild("Cross") :: RemoteFunction
	local rReset = remotes:WaitForChild("Reset", 2) :: RemoteFunction?

	-- UI : viseur à coins, voile, flash, aide d'une ligne
	local gui = Instance.new("ScreenGui")
	gui.Name = "PhotoSystemUI"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.Parent = plr:WaitForChild("PlayerGui")
	local finder = Instance.new("Frame")
	finder.AnchorPoint = Vector2.new(0.5, 0.5)
	finder.Position = UDim2.fromScale(0.5, 0.5)
	finder.Size = UDim2.fromScale(cfg.Photo.Zone, cfg.Photo.Zone)
	finder.SizeConstraint = Enum.SizeConstraint.RelativeYY
	finder.BackgroundTransparency = 1
	finder.Visible = false
	finder.Parent = gui
	for _, c in { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } } do
		for _, horiz in { true, false } do
			local l = Instance.new("Frame")
			l.BackgroundColor3 = Color3.fromRGB(240, 236, 226)
			l.BackgroundTransparency = 0.1
			l.BorderSizePixel = 0
			l.AnchorPoint = Vector2.new(c[1], c[2])
			l.Position = UDim2.fromScale(c[1], c[2])
			l.Size = if horiz then UDim2.new(0.1, 0, 0, 2) else UDim2.new(0, 2, 0.1, 0)
			-- liseré sombre très fin : coins lisibles sur fonds clairs comme sombres
			local ls = Instance.new("UIStroke")
			ls.Color = Color3.fromRGB(28, 26, 24)
			ls.Transparency = 0.62
			ls.Thickness = 1
			ls.Parent = l
			l.Parent = finder
		end
	end
	local dim = Instance.new("Frame")
	dim.Size = UDim2.fromScale(1, 1)
	dim.BackgroundColor3 = Color3.new(0, 0, 0)
	dim.BackgroundTransparency = 1
	dim.ZIndex = 0
	dim.Parent = gui
	local flash = Instance.new("Frame")
	flash.Size = UDim2.fromScale(1, 1)
	flash.BackgroundColor3 = Color3.fromRGB(255, 252, 244)
	flash.BackgroundTransparency = 1
	flash.ZIndex = 10
	flash.Parent = gui
	-- aide et messages : petite pastille sombre translucide (lisible sur fond clair ou
	-- sombre), texte ivoire ; discrète, en bas de l'écran
	local PILL = 0.62 -- transparence du fond de la pastille
	local hint = Instance.new("TextLabel")
	hint.AnchorPoint = Vector2.new(0.5, 1)
	hint.Position = UDim2.new(0.5, 0, 1, -14)
	hint.Size = UDim2.new(0, 0, 0, 22)
	hint.AutomaticSize = Enum.AutomaticSize.X
	hint.BackgroundColor3 = Color3.fromRGB(26, 24, 22)
	hint.BackgroundTransparency = PILL
	hint.BorderSizePixel = 0
	hint.TextColor3 = Color3.fromRGB(244, 240, 230)
	hint.TextTransparency = 0.08
	hint.TextStrokeTransparency = 1
	hint.FontFace = Font.fromEnum(Enum.Font.Gotham)
	hint.TextSize = 13
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = hint
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 11), UDim.new(0, 11)
	pad.Parent = hint
	hint.Parent = gui
	local toast = hint:Clone()
	toast.Position = UDim2.new(0.5, 0, 1, -42)
	toast.TextTransparency = 1
	toast.BackgroundTransparency = 1
	toast.Parent = gui

	-- sons originaux (ids fournis par la configuration)
	local sounds: { [string]: Sound } = {}
	for name, id in cfg.Sounds do
		local s = Instance.new("Sound")
		s.Name = "Photo" .. name
		s.SoundId = id
		s.Volume = if name == "Eject" then 0.45 else 0.6
		s.Parent = SoundService
		sounds[name] = s
	end
	local function play(name: string)
		local s = sounds[name]
		if s then
			SoundService:PlayLocalSound(s)
		end
	end

	local assets = Root:WaitForChild("Assets") :: Folder
	local vm = Viewmodel.new(assets, cfg)
	local state = "Hidden"
	local held: any = nil
	local preview: any = nil

	local function say(msg: string)
		if msg == "" then
			return
		end
		toast.Text = msg
		toast.TextTransparency = 0.05
		toast.BackgroundTransparency = PILL
		TweenService:Create(toast, TweenInfo.new(1.8, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 1.4), { TextTransparency = 1, BackgroundTransparency = 1 }):Play()
	end
	local function setState(s: string)
		state = s
		vm:setState(if s == "Capturing" then "Shutter" elseif s == "Ejecting" then "Eject" else s)
		hint.Text = LABELS[s] or ""
		hint.Visible = hint.Text ~= ""
		finder.Visible = s == "Aim"
		TweenService:Create(dim, TweenInfo.new(0.2), { BackgroundTransparency = if s == "Aim" then 0.85 else 1 }):Play()
		plr:SetAttribute("PhotoState", s)
	end
	local function ignoreList(): { Instance }
		local t: { Instance } = { vm.root }
		if plr.Character then
			table.insert(t, plr.Character)
		end
		return t
	end
	local function discardHeld(tellServer: boolean)
		if preview then
			preview:destroy()
			preview = nil
		end
		if held and tellServer then
			local id = held.id
			task.spawn(function()
				rDiscard:InvokeServer(id)
			end)
		end
		held = nil
		vm:dropPhoto()
	end

	local function shoot()
		setState("Capturing")
		vm:pressButton()
		play("Shutter")
		vm:setVisible(false)
		local simulate = plr:GetAttribute("PhotoTestFailNextCapture") == true
		plr:SetAttribute("PhotoTestFailNextCapture", nil)
		local shot = Capture.take(cfg.Photo.Zone, { gui }, 5, simulate)
		plr:SetAttribute("PhotoUIRestored", gui.Enabled)
		vm:setVisible(true)
		flash.BackgroundTransparency = 0.45
		TweenService:Create(flash, TweenInfo.new(0.3), { BackgroundTransparency = 1 }):Play()
		if not shot.image then
			say("La prise a échoué")
			setState("Ready")
			return
		end
		local res = rCapture:InvokeServer({ cf = shot.cf, fov = shot.fov, aspect = shot.aspect })
		if not res or not res.ok then
			say("La prise n'a pas pu être enregistrée")
			setState("Ready")
			return
		end
		local cap = { image = shot.image :: string, aspect = shot.aspect, zone = shot.zone }
		held = { capture = cap, info = { kind = res.kind, targetId = res.targetId, rect = res.rect, rel = res.rel, capture = cap }, id = res.id }
		plr:SetAttribute("PhotoLastKind", res.kind)
		plr:SetAttribute("PhotoLastCaptureMs", math.floor(shot.ms))
		plr:SetAttribute("PhotoLastVisible", res.visible)
		-- éjection : moteur pendant que le papier sort de la fente, papier attrapé
		setState("Ejecting")
		play("Eject")
		local paper = vm:spawnPhoto(cfg.Photo.HeldCard)
		local hc = cfg.Photo.HeldCard
		local g = Instance.new("SurfaceGui")
		g.Face = Enum.NormalId.Back
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = 1400
		g.LightInfluence = 1
		g.Parent = paper
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency = 1
		local m = 0.04
		holder.Size = UDim2.new(1 - 2 * m / hc.X, 0, (hc.X - 2 * m) / hc.Y, 0)
		holder.Position = UDim2.new(m / hc.X, 0, m / hc.Y, 0)
		holder.Parent = g
		PrintVisual.cropInto(holder, cap, 0, 0, 1, 1)
		PrintVisual.develop(holder, cfg.Photo.DevelopSeconds)
		task.wait(0.8)
		play("Paper") -- la pince se referme sur le papier
		task.wait(0.25)
		vm:holdPhoto("hold")
		task.wait(0.35)
		if held then
			setState("Holding")
			local k = held.info.kind
			say(if k == "Fragment" then "Ce cliché peut devenir une structure" elseif k == "Portal" then "Ce cliché ouvre un passage" else "")
		end
	end

	local function beginPreview()
		if not held then
			return
		end
		local ok, p = pcall(Placement.new, cfg, held.info, ignoreList())
		if not ok then
			say("Aperçu impossible ici")
			return
		end
		preview = p
		vm:holdPhoto("preview")
		setState("Preview")
	end

	-- matérialisation : le tirage quitte la main, file vers la cible en grandissant,
	-- puis la structure apparaît (fondu) sous un liseré qui s'efface. Sobre, ~1 s.
	local function materialize(target: Instance)
		local parts = {}
		for _, d in target:GetDescendants() do
			if d:IsA("BasePart") and d.Transparency < 1 then
				d.LocalTransparencyModifier = 1
				table.insert(parts, d)
			end
		end
		local paper = vm:releasePhoto()
		local boxCF, boxSize = (target :: any):GetBoundingBox()
		local cam = workspace.CurrentCamera
		local t0 = os.clock()
		local start = if paper then paper.CFrame else boxCF
		local s0 = if paper then paper.Size else Vector3.one
		local goalPos = boxCF.Position
		local goalSize = Vector3.new(math.min(math.max(boxSize.X, boxSize.Z), 7), math.min(boxSize.Y, 7), 0.01)
		local hl = Instance.new("Highlight")
		hl.FillTransparency = 1
		hl.OutlineColor = Color3.fromRGB(240, 234, 218)
		hl.OutlineTransparency = 1
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		hl.Adornee = target
		hl.Parent = cam
		local conn: RBXScriptConnection
		conn = RunService.RenderStepped:Connect(function()
			local t = os.clock() - t0
			local e = 1 - (1 - math.clamp(t / 0.45, 0, 1)) ^ 3
			if paper then
				paper.CFrame = start:Lerp(CFrame.lookAt(goalPos, cam.CFrame.Position), e)
				paper.Size = s0:Lerp(goalSize, e)
				local fade = math.clamp((t - 0.35) / 0.3, 0, 1)
				paper.Transparency = fade
				for _, d in paper:GetDescendants() do
					if d:IsA("ImageLabel") then
						d.ImageTransparency = fade
					end
				end
			end
			local b = math.clamp((t - 0.3) / 0.5, 0, 1)
			for _, d in parts do
				if d.Parent then
					d.LocalTransparencyModifier = 1 - b
				end
			end
			hl.OutlineTransparency = if t < 0.3 then 1 else 0.2 + 0.8 * math.clamp((t - 0.7) / 0.4, 0, 1)
			if t > 1.15 then
				conn:Disconnect()
				hl:Destroy()
				if paper then
					paper:Destroy()
				end
				for _, d in parts do
					if d.Parent then
						d.LocalTransparencyModifier = 0
					end
				end
			end
		end)
		task.delay(0.55, function()
			play("Place")
		end)
	end

	local function confirmPlace()
		if not (preview and held) then
			return
		end
		local valid, pose = preview:update()
		if not valid or not pose then
			say("Emplacement impossible")
			return
		end
		local captureId = held.id
		local info = held.info
		local cap = held.capture
		local t0 = os.clock()
		local res = rPlace:InvokeServer(captureId, pose)
		plr:SetAttribute("PhotoLastPlaceMs", math.floor((os.clock() - t0) * 1000))
		plr:SetAttribute("PhotoLastPlaceErr", if res then res.err else "nil")
		if not res or not res.ok then
			say(if res and res.err == "joueur" then "Quelqu'un se trouve là" else "Emplacement impossible")
			-- la prise est consommée côté serveur : le cliché est perdu
			discardHeld(false)
			setState("Ready")
			return
		end
		preview:destroy()
		preview = nil
		held = nil
		setState("Ready")
		local placed = workspace:WaitForChild("PhotoPlaced")
		local target: Instance? = nil
		for _ = 1, 60 do
			for _, mm in placed:GetChildren() do
				if mm:GetAttribute("CaptureId") == captureId then
					target = mm
				end
			end
			if target then
				break
			end
			task.wait()
		end
		if not target then
			vm:dropPhoto()
			return
		end
		-- image locale sur le tirage posé (le serveur ne construit que la géométrie)
		if info.kind ~= "Fragment" then
			for _, part in (target :: Instance):GetChildren() do
				local c = part:GetAttribute("Crop") :: Vector3?
				local v1 = part:GetAttribute("CropV1") :: number?
				if part:IsA("BasePart") and c and v1 and not (part.Name == "Opening" and cfg.Portal.LiveView) then
					PrintVisual.onPart(part, Enum.NormalId.Back, cap, { c.X, c.Y, c.Z, v1 }, 40)
					if part.Name ~= "Opening" then
						PrintVisual.onPart(part, Enum.NormalId.Front, cap, { c.X, c.Y, c.Z, v1 }, 40)
					end
				end
			end
		end
		materialize(target :: Instance)
	end

	-- ENTRÉES (souris + clavier réels ; liaisons configurables)
	local function onAction(name: string, st: Enum.UserInputState, _input: InputObject?)
		if name == "PhotoAim" then
			if st == Enum.UserInputState.Begin and state == "Ready" then
				setState("Aim")
			elseif st == Enum.UserInputState.End and state == "Aim" then
				setState("Ready")
			end
		elseif name == "PhotoShoot" and st == Enum.UserInputState.Begin then
			if state == "Aim" then
				task.spawn(shoot)
			elseif state == "Preview" then
				confirmPlace()
			end
		elseif name == "PhotoPlace" and st == Enum.UserInputState.Begin then
			if state == "Holding" then
				beginPreview()
			elseif state == "Preview" then
				confirmPlace()
			end
		elseif name == "PhotoRotate" and st == Enum.UserInputState.Begin and preview then
			preview:rotate()
		elseif name == "PhotoCancel" and st == Enum.UserInputState.Begin then
			if state == "Preview" then
				preview:destroy()
				preview = nil
				vm:holdPhoto("hold")
				setState("Holding")
			elseif state == "Holding" then
				play("Rustle")
				discardHeld(true)
				setState("Ready")
			elseif state == "Aim" then
				setState("Ready")
			end
		elseif name == "PhotoReset" and st == Enum.UserInputState.Begin and rReset then
			discardHeld(true)
			setState("Ready")
			task.spawn(function()
				(rReset :: RemoteFunction):InvokeServer()
			end)
		end
		return Enum.ContextActionResult.Pass
	end
	local K = cfg.Keys
	ContextActionService:BindAction("PhotoAim", onAction, false, K.Aim)
	ContextActionService:BindAction("PhotoShoot", onAction, false, K.Capture)
	ContextActionService:BindAction("PhotoPlace", onAction, false, K.Place)
	ContextActionService:BindAction("PhotoRotate", onAction, false, K.Rotate)
	ContextActionService:BindAction("PhotoCancel", onAction, false, K.Cancel)
	if rReset then
		ContextActionService:BindAction("PhotoReset", onAction, false, K.Reset)
	end
	UserInputService.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseWheel and preview then
			preview:wheel(input.Position.Z)
		end
	end)
	RunService.RenderStepped:Connect(function()
		if preview then
			preview:update()
		end
	end)

	-- traversée silencieuse par défaut (l'immersion vient de la continuité) ; un son
	-- discret peut être choisi par configuration (Portal.CrossSound = nom de son)
	PortalClient.start(cfg, rCross, function(status: string?)
		if status == "pending" and cfg.Portal.CrossSound then
			play(cfg.Portal.CrossSound)
		end
	end)

	plr.CharacterAdded:Connect(function()
		discardHeld(true)
		setState("Hidden")
		task.wait(0.6)
		play("Rustle")
		setState("Ready")
	end)
	task.delay(0.6, function()
		play("Rustle")
		setState("Ready")
	end)

	-- API de test (outils) : n'est PAS utilisée pour le parcours de démonstration manuel
	local api = {}
	function api.state()
		return state
	end
	function api.aim(on: boolean)
		onAction("PhotoAim", if on then Enum.UserInputState.Begin else Enum.UserInputState.End)
	end
	function api.shoot()
		onAction("PhotoShoot", Enum.UserInputState.Begin)
	end
	function api.key(name: string)
		onAction(name, Enum.UserInputState.Begin)
	end
	function api.wheel(delta: number)
		if preview then
			preview:wheel(delta)
		end
	end
	function api.preview()
		if preview then
			local valid, pose = preview:update()
			return { valid = valid, pose = pose, reason = preview.reason, yaw = if pose then math.deg(math.atan2(-pose.LookVector.X, -pose.LookVector.Z)) else nil }
		end
		return nil
	end
	return api
end

return Controller
