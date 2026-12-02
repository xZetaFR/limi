-- Démo LIMI — démarrage client du PhotoSystem.
-- * Inclinaison de la vue au clavier (Page préc. / Page suiv. ; ↑/↓ font marcher dans Roblox) : commande d'accessibilité de la DÉMO
--   (pas du produit). Les outils MCP ne peuvent pas injecter le regard souris en
--   première personne verrouillée ; ces touches permettent un parcours piloté par de
--   vraies entrées clavier/souris, sans téléportation ni API.
-- * API de test locale (BindableFunction) : réservée aux tests automatisés.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local api = require(RS.PhotoSystem.Client.Controller).Start(require(RS.PhotoDemo.DemoConfig))

local PITCH_RATE = math.rad(70) -- °/s
RunService:BindToRenderStep("PhotoDemoPitch", Enum.RenderPriority.Camera.Value + 1, function(dt)
	local dir = (if UserInputService:IsKeyDown(Enum.KeyCode.PageUp) then 1 else 0) - (if UserInputService:IsKeyDown(Enum.KeyCode.PageDown) then 1 else 0)
	if dir ~= 0 then
		local cam = workspace.CurrentCamera
		local x, y, _ = cam.CFrame:ToEulerAnglesYXZ()
		local nx = math.clamp(x + dir * PITCH_RATE * dt, math.rad(-75), math.rad(75))
		cam.CFrame = CFrame.new(cam.CFrame.Position) * CFrame.fromEulerAnglesYXZ(nx, y, 0)
	end
end)

local bf = Instance.new("BindableFunction")
bf.Name = "PhotoDemoAPI"
bf.OnInvoke = function(cmd: string, arg: any)
	if cmd == "state" then
		return api.state()
	elseif cmd == "aim" then
		api.aim(arg)
	elseif cmd == "shoot" then
		api.shoot()
	elseif cmd == "key" then
		api.key(arg)
	elseif cmd == "wheel" then
		api.wheel(arg)
	elseif cmd == "preview" then
		local p = api.preview()
		return p and (tostring(p.valid) .. " " .. tostring(p.pose and p.pose.Position) .. " " .. tostring(p.reason) .. " yaw=" .. tostring(p.yaw and math.floor(p.yaw + 0.5))) or "none"
	end
	return api.state()
end
bf.Parent = Players.LocalPlayer
