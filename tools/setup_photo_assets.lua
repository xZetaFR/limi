-- LIMI — normalise les meshes importés (ServerStorage/LIMIAssets) en gabarits du
-- produit : ReplicatedStorage/PhotoSystem/Assets. Exécuter en Edit. Ré-exécutable.
--   InstantCamera : appareil v3 (Gate 02B), avant (objectif) = -Z, haut = +Y,
--                   pivot = centre du boîtier, échelle réelle 1:28 ; attachment Slot.
--   HandKit/{Palm, Segment, Sleeve} : pièces des mains articulées (HandRig.lua).
-- Convention d'import vérifiée : axes Blender (X, Y, Z) → axes locaux de la pièce
-- (X, -Z, Y) ; le lacet arbitraire de l'import est porté par la CFrame de chaque pièce.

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
	error("pièce introuvable : " .. name)
end
local function style(p, color, material)
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
end

-- APPAREIL v3
local IVORY = Color3.fromRGB(232, 224, 206)
local GRAPHITE = Color3.fromRGB(38, 41, 43)
local spec = {
	{ "Cam_Body", "Body", IVORY, Enum.Material.SmoothPlastic },
	{ "Cam_Seam", "Seam", GRAPHITE, Enum.Material.SmoothPlastic },
	{ "Cam_Grip", "Grip", Color3.fromRGB(30, 32, 34), Enum.Material.Leather },
	{ "Cam_Lens", "Lens", Color3.fromRGB(16, 16, 18), Enum.Material.SmoothPlastic },
	{ "Cam_Glass", "Glass", Color3.fromRGB(22, 30, 36), Enum.Material.Glass },
	{ "Cam_Button", "Button", Color3.fromHex("B66349"), Enum.Material.SmoothPlastic },
	{ "Cam_ButtonCollar", "ButtonCollar", GRAPHITE, Enum.Material.Metal },
	{ "Cam_Eyepiece", "Eyepiece", Color3.fromRGB(28, 30, 32), Enum.Material.Rubber },
	{ "Cam_EyeGlass", "EyeGlass", Color3.fromRGB(18, 24, 28), Enum.Material.Glass },
	{ "Cam_FinderFront", "FinderFront", Color3.fromRGB(18, 24, 28), Enum.Material.Glass },
	{ "Cam_Flash", "Flash", Color3.fromRGB(226, 228, 224), Enum.Material.Glass },
	{ "Cam_Door", "Door", Color3.fromRGB(214, 205, 186), Enum.Material.SmoothPlastic },
	{ "Cam_LED", "LED", Color3.fromRGB(110, 210, 140), Enum.Material.Neon },
	{ "Cam_Dial", "Dial", GRAPHITE, Enum.Material.Metal },
	{ "Cam_Switch", "Switch", GRAPHITE, Enum.Material.SmoothPlastic },
}
local srcCam = src:WaitForChild("LIMI_InstantCameraV3")
local cam = Instance.new("Model")
cam.Name = "InstantCamera"
for _, s in spec do
	local p = findPart(srcCam, s[1]):Clone()
	p.Name = s[2]
	style(p, s[3], s[4])
	if p.Name == "Glass" or p.Name == "EyeGlass" or p.Name == "FinderFront" then
		p.Reflectance = 0.15
	end
	p.Parent = cam
end
-- repère canonique : axes de la pièce Body (lacet d'import retiré)
local base = cam.Body.CFrame
for _, p in cam:GetChildren() do
	p.CFrame = base:ToObjectSpace(p.CFrame)
end
cam.PrimaryPart = cam.Body
cam.Body.PivotOffset = CFrame.identity
local function forwardZ(m, probe)
	return m:GetPivot():PointToObjectSpace(m[probe].Position).Z
end
if forwardZ(cam, "Lens") > 0 then -- objectif vers -Z
	for _, p in cam:GetChildren() do
		p.CFrame = CFrame.Angles(0, math.pi, 0) * p.CFrame
	end
	cam.Body.PivotOffset = cam.Body.CFrame:Inverse()
end
-- fente d'éjection (cm, repère pivot) : bas de façade, centrée
local slot = Instance.new("Attachment")
slot.Name = "Slot"
slot.Parent = cam.Body
slot.WorldPosition = Vector3.new(0, -4.5 + 1.0, -4.1)
cam:ScaleTo(SCALE)
cam.Parent = out

-- KIT DE MAINS : chaque gabarit en orientation canonique (axes de la pièce)
local kit = Instance.new("Folder")
kit.Name = "HandKit"
kit.Parent = out
local srcHand = src:WaitForChild("LIMI_HandKit")
local hspec = {
	{ "Hand_Palm", "Palm", Color3.fromRGB(206, 164, 134), Enum.Material.SmoothPlastic },
	{ "Hand_Segment", "Segment", Color3.fromRGB(206, 164, 134), Enum.Material.SmoothPlastic },
	{ "Hand_Sleeve", "Sleeve", Color3.fromRGB(34, 37, 40), Enum.Material.Fabric },
}
for _, s in hspec do
	local p = findPart(srcHand, s[1]):Clone()
	p.Name = s[2]
	style(p, s[3], s[4])
	p:SetAttribute("CmSize", p.Size)
	p.CFrame = CFrame.identity
	p.Size = p.Size * SCALE
	p.Parent = kit
end

-- MAINS RIGGÉES (Gate 02D) : LIMI_HandsV5 (asset 108871185817889) → HandR / HandL.
-- L'import contient les deux mains (os suffixés _R / _L) sous un seul RootPart : chaque
-- main devient un modèle autonome (RootPart + Root_<side> + ses maillages), déplaçable
-- indépendamment. Échelle 1:28, ancré, sans collision ni ombre.
local srcRig = src:FindFirstChild("LIMI_HandsV5")
local rigNote = "mains riggées absentes (repli capsules)"
if srcRig then
	local SKIN_SLEEVE = Color3.fromRGB(64, 66, 72)
	local function handModel(side: string)
		local m = srcRig:Clone()
		local pl = m:FindFirstChildOfClass("PackageLink")
		if pl then
			pl:Destroy()
		end
		m:ScaleTo(SCALE)
		local meshName, sleeveName = "Hand" .. side .. "_Mesh", "Sleeve" .. side
		local mesh = m:FindFirstChild(meshName, true) :: MeshPart
		-- squelette de cette main : Root_<side> (os suffixés _R/_L, révision 2 de l'asset)
		for _, r in m.RootPart:GetChildren() do
			if r:IsA("Bone") and r.Name ~= "Root_" .. side then
				r:Destroy()
			end
		end
		local folder = m:FindFirstChild("InitialPoses")
		if folder then
			folder:Destroy()
		end
		for _, d in m:GetChildren() do
			if d:IsA("BasePart") and d ~= m.RootPart and d.Name ~= meshName and d.Name ~= sleeveName then
				d:Destroy()
			end
		end
		for _, d in m:GetDescendants() do
			if d:IsA("Motor6D") and not (d.Part1 and d.Part1.Parent == m) then
				d:Destroy()
			elseif d:IsA("CFrameValue") then
				d:Destroy()
			end
		end
		local ac = m:FindFirstChildOfClass("AnimationController")
		if ac then
			ac:Destroy()
		end
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
				d.CastShadow = false
				d.Massless = true
			end
		end
		m.RootPart.Transparency = 1
		local sleeve = m:FindFirstChild(sleeveName) :: MeshPart
		sleeve.Color = SKIN_SLEEVE
		sleeve.Material = Enum.Material.Fabric
		-- peau mate : SurfaceAppearance (texture de détails : ongles, plis) au lieu du
		-- SmoothPlastic très brillant de l'import
		local sa = Instance.new("SurfaceAppearance")
		sa.ColorMap = mesh.TextureID
		sa.Parent = mesh
		mesh.TextureID = ""
		mesh.Material = Enum.Material.SmoothPlastic
		mesh.Color = Color3.new(1, 1, 1)
		m.PrimaryPart = m.RootPart
		m.Name = "Hand" .. side
		m:SetAttribute("AssetId", 108871185817889)
		m.Parent = out
		return m
	end
	local hr, hl = handModel("R"), handModel("L")
	local function count(m)
		local n = 0
		for _, d in m:GetDescendants() do
			if d:IsA("Bone") then
				n += 1
			end
		end
		return n
	end
	rigNote = "mains riggées R/L : os " .. count(hr) .. "/" .. count(hl) .. " taille " .. tostring(hr:GetExtentsSize())
end

local checks = { rigNote, "Lens z=" .. string.format("%.3f", forwardZ(cam, "Lens")), "Slot y=" .. string.format("%.3f", cam:GetPivot():PointToObjectSpace(slot.WorldPosition).Y) }
for _, p in kit:GetChildren() do
	table.insert(checks, p.Name .. "=" .. tostring(p:GetAttribute("CmSize")))
end
return "Assets v3 : appareil " .. tostring(cam:GetExtentsSize()) .. " | " .. table.concat(checks, " ")
