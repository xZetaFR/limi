-- Démo LIMI — démarrage serveur du PhotoSystem.
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.PhotoSystem.Config)
local cfg = Config.build(require(RS.PhotoDemo.DemoConfig))
require(RS.PhotoSystem.Server.PhotoServer).Start(cfg)
