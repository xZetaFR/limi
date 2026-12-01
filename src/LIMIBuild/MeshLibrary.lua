--!strict
-- LIMI — meshes originaux (Blender, tools/meshes/limi_meshes.py), Gate 01B.
-- Téléversés via Open Cloud (assets Model, ids dans art/roblox_assets.json),
-- insérés une fois dans ServerStorage/LIMIAssets. Ce module normalise les
-- gabarits (rotation nulle, taille en studs, plus de lien de package) et
-- renvoie des clones. Si un gabarit manque, Get() renvoie nil : le kit
-- retombe alors sur ses primitives / CSG (le générateur reste utilisable).

local ServerStorage = game:GetService("ServerStorage")

local MeshLibrary = {}

MeshLibrary.AssetIds = {
	LIMI_Rib = 110326302691058,
	LIMI_RibLow = 104414592558822, -- Gate 01C : naissance 12, clé 32
	LIMI_Nosing = 139196308093704,
	LIMI_Planter = 115527217136083,
	LIMI_Plant = 135477196158950,
}

-- tailles source en studs (cf. limi_meshes.py)
local STUDS: { [string]: Vector3 } = {
	LIMI_Rib = Vector3.new(48, 41, 3),
	LIMI_RibLow = Vector3.new(48, 41, 3),
	LIMI_Nosing = Vector3.new(1, 0.45, 1),
	LIMI_Planter = Vector3.new(2.8, 2.55, 2.8),
	LIMI_Plant = Vector3.new(4.47, 2.97, 4.35),
}

local function folder(): Folder?
	return ServerStorage:FindFirstChild("LIMIAssets") :: Folder?
end

-- Aplatit LIMIAssets/<name> (modèle de package importé) en un MeshPart gabarit.
local function normalize(name: string): MeshPart?
	local f = folder()
	local entry = f and f:FindFirstChild(name)
	if not entry then
		return nil
	end
	if entry:IsA("MeshPart") then
		return entry
	end
	local mp = entry:FindFirstChildWhichIsA("MeshPart", true)
	if not mp then
		return nil
	end
	local m = mp :: MeshPart
	m.Parent = f
	entry:Destroy()
	m.Name = name
	m.Anchored = true
	m.CanTouch = false
	m.CFrame = CFrame.identity -- l'import tourne le modèle d'un angle arbitraire
	m.Size = STUDS[name]
	return m
end

function MeshLibrary.Ensure()
	for name in STUDS do
		normalize(name)
	end
end

function MeshLibrary.Get(name: string): MeshPart?
	local t = normalize(name)
	return if t then t:Clone() else nil
end

return MeshLibrary
