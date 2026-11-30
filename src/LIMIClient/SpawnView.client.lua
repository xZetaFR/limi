--!strict
-- LIMI — cadrage FPS à l'apparition (StarterPlayerScripts).
-- La caméra Play hérite sinon de l'orientation de la caméra d'édition : on
-- l'aligne sur l'orientation du personnage (donnée par le SpawnLocation).
-- Aucune mécanique : simple alignement initial du regard.

local Players = game:GetService("Players")
local player = Players.LocalPlayer

local function align(character: Model)
	local root = character:WaitForChild("HumanoidRootPart") :: BasePart
	local head = character:WaitForChild("Head") :: BasePart
	task.wait()
	local cam = workspace.CurrentCamera
	cam.CFrame = CFrame.lookAt(head.Position, head.Position + root.CFrame.LookVector)
end

player.CharacterAdded:Connect(align)
if player.Character then
	align(player.Character)
end
