-- LIMI — aperçu du viewmodel en Edit (vérification des poses sans Play).
-- Construit le viewmodel dans Workspace._VMPreview devant une « caméra » fixe et
-- l'amène dans l'état demandé (variable STATE, PHOTO). Capturer ensuite avec
-- screen_capture depuis _VMPreview.Eye vers _VMPreview.Look. Ré-exécutable.
local STATE = _G.VM_STATE or "Ready"
local PHOTO = _G.VM_PHOTO or "none"
local RS = game:GetService("ReplicatedStorage")
local old = workspace:FindFirstChild("_VMPreview")
if old then
	old:Destroy()
end
local folder = Instance.new("Folder")
folder.Name = "_VMPreview"
folder.Parent = workspace
local Viewmodel = require(RS.PhotoSystem.Client.Viewmodel)
local eye = CFrame.lookAt(Vector3.new(0, 60, -200), Vector3.new(0, 60, -201))
local vm = Viewmodel.new(RS.PhotoSystem.Assets, {}, folder)
vm:setState(STATE)
if PHOTO ~= "none" then
	vm:spawnPhoto(Vector2.new(0.31, 0.38))
	if PHOTO ~= "eject" then
		vm:holdPhoto(PHOTO)
	end
end
for _ = 1, 240 do
	vm:solve(eye, 1 / 60)
end
return string.format("%s/%s eye=%s", STATE, PHOTO, tostring(eye.Position))
