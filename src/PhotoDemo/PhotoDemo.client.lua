-- Démo LIMI — démarrage client du PhotoSystem.
-- Expose une API de test locale (BindableFunction sous le joueur) pour piloter la
-- démo sans clavier : outils de capture vidéo / tests (tools/playtest_photo.py).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local api = require(RS.PhotoSystem.Client.Controller).Start(require(RS.PhotoDemo.DemoConfig))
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
