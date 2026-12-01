-- LIMI — normalise les meshes importés (ServerStorage/LIMIAssets) en gabarits du
-- produit : ReplicatedStorage/PhotoSystem/Assets/{InstantCamera, ArmR, ArmL}.
-- Exécuter en Edit (barre de commande ou MCP execute_luau). Ré-exécutable.
-- Repère cible : avant (objectif / main) = -Z, haut = +Y, pivot = centre du boîtier
-- (appareil) ou centre de la manche (bras), échelle réelle 1:28 (1 cm Blender = 1/28 stud).

local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local src = SS:WaitForChild("LIMIAssets")
local ps = RS:FindFirstChild("PhotoSystem") or Instance.new("Folder")
ps.Name = "PhotoSystem"
ps.Parent = RS
local out = ps:FindFirstChild("Assets")
if out then
	out:Destroy()
end
out = Instance.new("Folder")
out.Name = "Assets"
out.Parent = ps

local SCALE = 1 / 28
local function findPart(root, name)
	for _, d in root:GetDescendants() do
		if d:IsA("MeshPart") and d.Name == name then
			return d
		end
	end
end

local function style(p, color, material, extra)
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	if extra then
		extra(p)
	end
end

-- APPAREIL
local cam = Instance.new("Model")
cam.Name = "InstantCamera"
local srcCam = src:WaitForChild("LIMI_InstantCamera")
local spec = {
	{ "Cam_Body", "Body", Color3.fromRGB(232, 224, 206), Enum.Material.SmoothPlastic },
	{ "Cam_Face", "Face", Color3.fromRGB(38, 41, 43), Enum.Material.SmoothPlastic },
	{ "Cam_Lens", "Lens", Color3.fromRGB(16, 16, 18), Enum.Material.SmoothPlastic },
	{ "Cam_Glass", "Glass", Color3.fromRGB(22, 30, 36), Enum.Material.Glass },
	{ "Cam_Button", "Button", Color3.fromHex("B66349"), Enum.Material.SmoothPlastic },
	{ "Cam_Finder", "Finder", Color3.fromRGB(38, 41, 43), Enum.Material.SmoothPlastic },
	{ "Cam_Flash", "Flash", Color3.fromRGB(226, 228, 224), Enum.Material.Glass },
}
local body = findPart(srcCam, "Cam_Body")
local pivot = body.CFrame * CFrame.Angles(0, math.pi, 0) -- objectif → -Z
for _, s in spec do
	local p = findPart(srcCam, s[1]):Clone()
	p.Name = s[2]
	style(p, s[3], s[4], function(x)
		if x.Name == "Glass" then
			x.Reflectance = 0.15
			x.Transparency = 0
		end
		if x.Name == "Flash" then
			x.Transparency = 0.1
		end
	end)
	p.Parent = cam
	if p.Name == "Body" then
		cam.PrimaryPart = p
	end
end
cam.WorldPivot = pivot
-- fente d'éjection (cm, repère du pivot : avant = -Z) : bas de la façade
local slot = Instance.new("Attachment")
slot.Name = "Slot"
slot.Parent = cam.PrimaryPart
slot.WorldPosition = (pivot * CFrame.new(0, -4.95, -5.7)).Position
cam:PivotTo(CFrame.identity)
cam:ScaleTo(SCALE)
cam.Parent = out

-- BRAS
local srcArms = src:WaitForChild("LIMI_Arms")
for _, side in { "R", "L" } do
	local m = Instance.new("Model")
	m.Name = "Arm" .. side
	local sleeve = findPart(srcArms, "Arm_" .. side):Clone()
	local hand = findPart(srcArms, "Arm_" .. side .. "_Hand"):Clone()
	sleeve.Name = "Sleeve"
	hand.Name = "Hand"
	style(sleeve, Color3.fromRGB(34, 37, 40), Enum.Material.Fabric)
	style(hand, Color3.fromRGB(206, 164, 134), Enum.Material.SmoothPlastic)
	sleeve.Parent = m
	hand.Parent = m
	m.PrimaryPart = sleeve
	m.WorldPivot = sleeve.CFrame * CFrame.Angles(0, math.pi, 0) -- main → -Z
	m:PivotTo(CFrame.identity)
	m:ScaleTo(SCALE)
	m.Parent = out
end

-- Vérification d'orientation (avant = -Z) : si l'objectif / la main est côté +Z,
-- on tourne physiquement les pièces de 180° autour du pivot, puis pivot = identité.
-- (Assigner WorldPivot à un Model doté d'un PrimaryPart ne suffit pas toujours.)
local function faceForward(m, probeName)
	local probe = m:FindFirstChild(probeName)
	if m:GetPivot():PointToObjectSpace(probe.Position).Z > 0 then
		m:PivotTo(m:GetPivot() * CFrame.Angles(0, math.pi, 0))
		m.PrimaryPart.PivotOffset = m.PrimaryPart.CFrame:Inverse() * CFrame.identity
	end
	return m:GetPivot():PointToObjectSpace(probe.Position).Z
end
local checks = {
	"Lens z=" .. string.format("%.3f", faceForward(cam, "Lens")),
	"HandR z=" .. string.format("%.3f", faceForward(out.ArmR, "Hand")),
	"HandL z=" .. string.format("%.3f", faceForward(out.ArmL, "Hand")),
}
-- la rotation de 180° inverse droite/gauche : le pouce du « R » est désormais à
-- l'extérieur → on échange les noms pour garder le pouce vers l'appareil
out.ArmR.Name = "_tmp"
out.ArmL.Name = "ArmR"
out._tmp.Name = "ArmL"
local n = 0
for _, d in out:GetDescendants() do
	if d:IsA("BasePart") then
		n += 1
	end
end
return "Assets PhotoSystem : " .. n .. " pièces, appareil " .. tostring(cam:GetExtentsSize()) .. " | " .. table.concat(checks, " ")
