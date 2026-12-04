--!strict
-- LIMI — point d'entrée de génération (édition uniquement, jamais en jeu).
-- Usage (barre de commande Studio ou outil MCP) :
--   require(game.ServerStorage.LIMIBuild.Build).Run()
-- Idempotent : reconstruit Workspace/Environment/Room01 à l'identique.

local Workspace = game:GetService("Workspace")
local StarterPlayer = game:GetService("StarterPlayer")

local Room01 = require(script.Parent.Room01)
local LightingPreset = require(script.Parent.LightingPreset)
local MaterialLibrary = require(script.Parent.MaterialLibrary)

local Build = {}

local function folder(parent: Instance, name: string): Instance
	local f = parent:FindFirstChild(name)
	if not f then
		f = Instance.new("Folder")
		f.Name = name
		f.Parent = parent
	end
	return f :: Instance
end

function Build.Run(preset: string?): string
	local t0 = os.clock()
	-- Gabarit de place vierge : retirer baseplate et spawn par défaut.
	for _, name in { "Baseplate", "SpawnLocation" } do
		local inst = Workspace:FindFirstChild(name)
		if inst then
			inst:Destroy()
		end
	end

	MaterialLibrary.Ensure() -- MaterialVariant partagés (avant toute pièce)
	require(script.Parent.MeshLibrary).Ensure() -- gabarits de meshes (ServerStorage/LIMIAssets)
	local env = folder(Workspace, "Environment")
	local old = env:FindFirstChild("Room01")
	if old then
		old:Destroy()
	end
	local room = Room01.Build(env, CFrame.identity)
	-- Gate 02 : destination de démonstration du cliché-portail (hors de vue de la galerie)
	local oldC = env:FindFirstChild("Courtyard01")
	if oldC then
		oldC:Destroy()
	end
	require(script.Parent.Courtyard01).Build(env, CFrame.new(0, 0, 600))
	LightingPreset.Apply(preset)
	-- acoustique de la galerie (voûte de pierre) ; la cour impose « Plain » à la traversée
	game:GetService("SoundService").AmbientReverb = Enum.ReverbType.StoneRoom

	-- Cadre FPS minimal pour juger l'échelle en Play (aucun gameplay ajouté).
	StarterPlayer.CameraMode = Enum.CameraMode.LockFirstPerson
	Workspace.CurrentCamera.FieldOfView = 70

	local parts, unions = 0, 0
	for _, d in room:GetDescendants() do
		if d:IsA("UnionOperation") then
			unions += 1
		elseif d:IsA("BasePart") then
			parts += 1
		end
	end
	return string.format("Room01 construite : %d parts, %d unions, %.2fs", parts, unions, os.clock() - t0)
end

return Build
