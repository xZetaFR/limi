--!strict
-- PhotoSystem — contrôleur client : machine d'états, entrées, UI minimale, sons.
-- États : Ready → Aim → Capturing → Ejecting → Holding ⇄ Preview → (pose) → Ready.
-- Une seule photo tenue à la fois. Q : annule l'étape courante / range. Reset : démo.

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

local LABELS = {
	Ready = "Clic droit : viser",
	Aim = "Clic gauche : déclencher   ·   relâcher : abaisser",
	Capturing = "",
	Ejecting = "",
	Holding = "E : poser   ·   Q : ranger le cliché",
	Preview = "E : poser   ·   R : pivoter   ·   molette : distance   ·   Q : annuler",
}

function Controller.Start(overrides: any?)
	local cfg = Config.build(overrides)
	local plr = Players.LocalPlayer
	local remotes = ReplicatedStorage:WaitForChild("PhotoSystemRemotes")
	local rCapture = remotes:WaitForChild("Capture") :: RemoteFunction
	local rPlace = remotes:WaitForChild("Place") :: RemoteFunction
	local rReset = remotes:WaitForChild("Reset") :: RemoteFunction

	-- UI minimale : viseur (coins), voile de flash, consigne discrète
	local gui = Instance.new("ScreenGui")
	gui.Name = "PhotoSystemUI"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.Parent = plr:WaitForChild("PlayerGui")
	local finder = Instance.new("Frame")
	finder.Name = "Viewfinder"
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
			l.BorderSizePixel = 0
			l.AnchorPoint = Vector2.new(c[1], c[2])
			l.Position = UDim2.fromScale(c[1], c[2])
			l.Size = if horiz then UDim2.new(0.12, 0, 0, 2) else UDim2.new(0, 2, 0.12, 0)
			l.Parent = finder
		end
	end
	local dim = Instance.new("Frame")
	dim.Name = "Vignette"
	dim.Size = UDim2.fromScale(1, 1)
	dim.BackgroundColor3 = Color3.new(0, 0, 0)
	dim.BackgroundTransparency = 1
	dim.ZIndex = 0
	dim.Parent = gui
	local flash = Instance.new("Frame")
	flash.Name = "Flash"
	flash.Size = UDim2.fromScale(1, 1)
	flash.BackgroundColor3 = Color3.fromRGB(255, 252, 244)
	flash.BackgroundTransparency = 1
	flash.ZIndex = 10
	flash.Parent = gui
	local hint = Instance.new("TextLabel")
	hint.Name = "Hint"
	hint.AnchorPoint = Vector2.new(0.5, 1)
	hint.Position = UDim2.new(0.5, 0, 1, -18)
	hint.Size = UDim2.new(0.8, 0, 0, 20)
	hint.BackgroundTransparency = 1
	hint.TextColor3 = Color3.fromRGB(240, 236, 226)
	hint.TextTransparency = 0.25
	hint.TextStrokeTransparency = 0.7
	hint.FontFace = Font.fromEnum(Enum.Font.Gotham)
	hint.TextSize = 14
	hint.Parent = gui
	local toast = hint:Clone()
	toast.Name = "Toast"
	toast.Position = UDim2.new(0.5, 0, 1, -44)
	toast.TextTransparency = 1
	toast.Parent = gui

	-- sons (ids optionnels fournis par la configuration)
	local sounds: { [string]: Sound } = {}
	for name, id in cfg.Sounds do
		local s = Instance.new("Sound")
		s.Name = "Photo" .. name
		s.SoundId = id
		s.Volume = 0.6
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
	local held: any = nil -- { capture, info }
	local preview: any = nil

	local function say(msg: string)
		toast.Text = msg
		toast.TextTransparency = 0.1
		TweenService:Create(toast, TweenInfo.new(2.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 1.2), { TextTransparency = 1 }):Play()
	end
	local function setState(s: string)
		state = s
		vm:setState(if s == "Capturing" then "Shutter" elseif s == "Ejecting" then "Eject" elseif s == "Preview" then "Preview" else s)
		hint.Text = LABELS[s] or ""
		finder.Visible = s == "Aim"
		TweenService:Create(dim, TweenInfo.new(0.2), { BackgroundTransparency = if s == "Aim" then 0.82 else 1 }):Play()
	end

	local function ignoreList(): { Instance }
		local t: { Instance } = { vm.root }
		if plr.Character then
			table.insert(t, plr.Character)
		end
		return t
	end

	local function discardHeld()
		if preview then
			preview:destroy()
			preview = nil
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
		-- flash discret APRÈS la prise (n'apparaît pas dans l'image)
		flash.BackgroundTransparency = 0.35
		TweenService:Create(flash, TweenInfo.new(0.35), { BackgroundTransparency = 1 }):Play()
		if not shot.image then
			say("Échec de la prise : " .. tostring(shot.err))
			setState("Ready")
			return
		end
		local res = rCapture:InvokeServer({ cf = shot.cf, fov = shot.fov, aspect = shot.aspect })
		if not res or not res.ok then
			say("Prise refusée : " .. tostring(res and res.err))
			setState("Ready")
			return
		end
		local cap = { image = shot.image :: string, aspect = shot.aspect, zone = shot.zone }
		held = { capture = cap, info = { kind = res.kind, targetId = res.targetId, rect = res.rect, rel = res.rel, capture = cap }, id = res.id, ms = shot.ms }
		plr:SetAttribute("PhotoLastKind", res.kind)
		plr:SetAttribute("PhotoLastCaptureMs", math.floor(shot.ms))
		plr:SetAttribute("PhotoLastVisible", res.visible)
		-- éjection : le papier sort de la fente, vierge, puis se développe en main
		setState("Ejecting")
		play("Eject")
		local paper = vm:spawnPhoto(cfg.Photo.HeldCard)
		local hc = cfg.Photo.HeldCard
		local imgFrac = (hc.X - 0.04) / hc.Y
		-- image sur la face tournée vers le joueur (Back), carré en haut du tirage
		local g = Instance.new("SurfaceGui")
		g.Face = Enum.NormalId.Back
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = 1400
		g.LightInfluence = 1
		g.Parent = paper
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency = 1
		holder.Size = UDim2.new(1 - 0.04 / hc.X * 2, 0, imgFrac, 0)
		holder.Position = UDim2.new(0.04 / hc.X, 0, 0.04 / hc.Y, 0)
		holder.Parent = g
		PrintVisual.cropInto(holder, cap, 0, 0, 1, 1)
		PrintVisual.develop(holder, cfg.Photo.DevelopSeconds)
		task.wait(1.05)
		play("Paper")
		vm:holdPhoto("hold")
		task.wait(0.35)
		if held then
			setState("Holding")
			local k = held.info.kind
			say(if k == "Fragment" then "Fragment : " .. tostring(held.info.targetId) elseif k == "Portal" then "Cliché-portail : " .. tostring(held.info.targetId) else "Photographie ordinaire")
		end
	end

	local function beginPreview()
		if not held then
			return
		end
		local ok, p = pcall(Placement.new, cfg, held.info, ignoreList())
		if not ok then
			say("Aperçu impossible : " .. tostring(p))
			return
		end
		preview = p
		vm:holdPhoto("preview")
		setState("Preview")
	end

	local function confirmPlace()
		if not (preview and held) then
			return
		end
		local valid, pose = preview:update()
		if not valid or not pose then
			say("Emplacement invalide")
			return
		end
		local captureId = held.id
		local t0 = os.clock()
		local res = rPlace:InvokeServer(captureId, pose)
		local ms = (os.clock() - t0) * 1000
		if not res or not res.ok then
			say("Pose refusée : " .. tostring(res and res.err))
			return
		end
		plr:SetAttribute("PhotoLastPlaceMs", math.floor(ms))
		play("Place")
		-- image locale sur le tirage posé (le serveur ne construit que la géométrie)
		local cap = held.capture
		local placed = workspace:FindFirstChild("PhotoPlaced")
		if placed and held.info.kind ~= "Fragment" then
			task.spawn(function()
				for _ = 1, 50 do
					for _, m in placed:GetChildren() do
						if m:GetAttribute("CaptureId") == captureId then
							for _, part in m:GetChildren() do
								local c = part:GetAttribute("Crop") :: Vector3?
								local v1 = part:GetAttribute("CropV1") :: number?
								if part:IsA("BasePart") and c and v1 then
									PrintVisual.onPart(part, Enum.NormalId.Back, cap, { c.X, c.Y, c.Z, v1 }, 40)
									PrintVisual.onPart(part, Enum.NormalId.Front, cap, { c.X, c.Y, c.Z, v1 }, 40)
								end
							end
							return
						end
					end
					task.wait(0.05)
				end
			end)
		end
		discardHeld()
		setState("Ready")
	end

	-- ENTRÉES
	local function onAction(name: string, st: Enum.UserInputState, input: InputObject)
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
				discardHeld()
				setState("Ready")
			elseif state == "Aim" then
				setState("Ready")
			end
		elseif name == "PhotoReset" and st == Enum.UserInputState.Begin then
			discardHeld()
			setState("Ready")
			rReset:InvokeServer()
		end
		return Enum.ContextActionResult.Pass
	end
	local K = cfg.Keys
	ContextActionService:BindAction("PhotoAim", onAction, false, K.Aim)
	ContextActionService:BindAction("PhotoShoot", onAction, false, K.Capture)
	ContextActionService:BindAction("PhotoPlace", onAction, false, K.Place)
	ContextActionService:BindAction("PhotoRotate", onAction, false, K.Rotate)
	ContextActionService:BindAction("PhotoCancel", onAction, false, K.Cancel)
	ContextActionService:BindAction("PhotoReset", onAction, false, K.Reset)
	UserInputService.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseWheel and preview then
			preview:wheel(input.Position.Z)
		end
	end)

	-- boucle : mise à jour de l'aperçu
	RunService.RenderStepped:Connect(function()
		if preview then
			preview:update()
		end
	end)

	-- portails
	PortalClient.start(cfg, function(id)
		play("Portal")
		say("→ " .. id)
	end)

	-- apparition : sortie de l'appareil
	plr.CharacterAdded:Connect(function()
		discardHeld()
		setState("Hidden")
		task.wait(0.6)
		play("Rustle")
		setState("Ready")
	end)
	task.delay(0.6, function()
		play("Rustle")
		setState("Ready")
	end)

	-- API de test (outils / démo) : état courant et actions sans clavier
	local api = {}
	function api.state()
		return state
	end
	function api.aim(on: boolean)
		onAction("PhotoAim", if on then Enum.UserInputState.Begin else Enum.UserInputState.End, (nil :: any))
	end
	function api.shoot()
		onAction("PhotoShoot", Enum.UserInputState.Begin, (nil :: any))
	end
	function api.key(name: string)
		onAction(name, Enum.UserInputState.Begin, (nil :: any))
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
