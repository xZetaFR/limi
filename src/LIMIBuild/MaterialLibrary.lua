--!strict
-- LIMI — bibliothèque de matériaux PBR (MaterialVariant), Gate 01B.
-- Textures originales générées par tools/materials/limi_materials.py (Blender),
-- sources dans art/materials/, ids Roblox consignés dans art/roblox_assets.json.
-- Un MaterialVariant par rôle, partagé par toutes les salles (pas un par salle).

local MaterialService = game:GetService("MaterialService")

local MaterialLibrary = {}

type Def = {
	Base: Enum.Material,
	StudsPerTile: number,
	Color: string,
	Normal: string,
	Roughness: string,
	Metalness: string?,
}

local DEFS: { [string]: Def } = {
	LIMI_Plaster = {
		Base = Enum.Material.Plaster,
		StudsPerTile = 12,
		Color = "rbxassetid://84661315242902",
		Normal = "rbxassetid://91656252463919",
		Roughness = "rbxassetid://73590983944875",
	},
	LIMI_Stone = {
		Base = Enum.Material.Limestone,
		StudsPerTile = 8,
		Color = "rbxassetid://137567337223284",
		Normal = "rbxassetid://136642843949554",
		Roughness = "rbxassetid://82764419049380",
	},
	LIMI_TileWater = {
		Base = Enum.Material.CeramicTiles,
		StudsPerTile = 4, -- 8 carreaux par texture → mosaïque de 0,5 stud
		Color = "rbxassetid://92316728640675",
		Normal = "rbxassetid://91709252245568",
		Roughness = "rbxassetid://99541808814989",
	},
	LIMI_Concrete = {
		Base = Enum.Material.Concrete,
		StudsPerTile = 16,
		Color = "rbxassetid://127676188912705",
		Normal = "rbxassetid://133098623034037",
		Roughness = "rbxassetid://84797265377792",
	},
	LIMI_MetalBrushed = {
		Base = Enum.Material.Metal,
		StudsPerTile = 4,
		Color = "rbxassetid://126600565386734",
		Normal = "rbxassetid://133196400297200",
		Roughness = "rbxassetid://74222142178765",
		Metalness = "rbxassetid://114438866512627",
	},
}
MaterialLibrary.Defs = DEFS

-- Tirages (images originales rendues dans Blender, tools/prints/limi_prints.py)
MaterialLibrary.Prints = {
	Arcade = "rbxassetid://129230938248180",
	Sphere = "rbxassetid://120399372841868",
	Stair = "rbxassetid://117436472752104",
	-- Gate 02 : vue réelle de la destination Courtyard01 depuis son point d'arrivée (4:5)
	Courtyard = "rbxassetid://128052326933527",
}

-- Crée / met à jour les MaterialVariant (idempotent).
function MaterialLibrary.Ensure()
	for name, d in DEFS do
		local v = MaterialService:FindFirstChild(name) :: MaterialVariant?
		if not v then
			v = Instance.new("MaterialVariant")
			v.Name = name
		end
		local mv = v :: MaterialVariant
		mv.BaseMaterial = d.Base
		mv.StudsPerTile = d.StudsPerTile
		mv.ColorMap = d.Color
		mv.NormalMap = d.Normal
		mv.RoughnessMap = d.Roughness
		mv.MetalnessMap = d.Metalness or ""
		mv.Parent = MaterialService
	end
end

return MaterialLibrary
