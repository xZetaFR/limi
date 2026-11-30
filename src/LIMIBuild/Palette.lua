--!strict
-- LIMI — palette de finitions réutilisables (Gate 01B, calée sur REF-01).
-- Une entrée = un rôle architectural, pas une salle. Les finitions texturées
-- pointent vers un MaterialVariant de MaterialLibrary (PBR original) ; la
-- couleur de la pièce reste proche du blanc pour laisser la ColorMap s'exprimer.

export type Finish = {
	Material: Enum.Material,
	Variant: string?,
	Color: Color3,
	Transparency: number?,
	Reflectance: number?,
}

local Palette = {}

-- Références DA (docs/ART-DIRECTION.md) — REF-01 est plus chaude que l'ivoire initial.
Palette.Ref = {
	Ivory = Color3.fromHex("E9E6D9"),
	WarmStone = Color3.fromHex("B9B3A3"),
	WaterGreen = Color3.fromHex("75B9B0"),
	ShadowBlue = Color3.fromHex("536D78"),
	Sky = Color3.fromHex("B8D8E8"),
	Terracotta = Color3.fromHex("B66349"),
	Graphite = Color3.fromHex("24292A"),
}

local WHITE = Color3.fromRGB(255, 255, 255)

local F: { [string]: Finish } = {
	-- Minéral (~70 %) — texturé
	Plaster = { Material = Enum.Material.Plaster, Variant = "LIMI_Plaster", Color = WHITE },
	PlasterShade = { Material = Enum.Material.Plaster, Variant = "LIMI_Plaster", Color = Color3.fromRGB(238, 232, 222) },
	StoneFloor = { Material = Enum.Material.Limestone, Variant = "LIMI_Stone", Color = WHITE },
	StoneWarm = { Material = Enum.Material.Limestone, Variant = "LIMI_Stone", Color = Color3.fromRGB(240, 234, 224) },
	Concrete = { Material = Enum.Material.Concrete, Variant = "LIMI_Concrete", Color = WHITE },
	-- lit de pose : sa teinte forme les joints fins entre dalles
	StoneBed = { Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(176, 160, 140) },
	StoneJoint = { Material = Enum.Material.Concrete, Variant = "LIMI_Concrete", Color = Color3.fromRGB(200, 196, 190) },
	-- Ambiance (~25 %)
	TileWater = { Material = Enum.Material.CeramicTiles, Variant = "LIMI_TileWater", Color = WHITE },
	Glass = { Material = Enum.Material.Glass, Color = Color3.fromRGB(214, 228, 232), Transparency = 0.86, Reflectance = 0.04 },
	-- Détails / accents (~5 %)
	MetalBrushed = { Material = Enum.Material.Metal, Variant = "LIMI_MetalBrushed", Color = WHITE },
	Graphite = { Material = Enum.Material.Metal, Color = Color3.fromRGB(46, 50, 51) },
	Terracotta = { Material = Enum.Material.Plaster, Color = Color3.fromHex("B66349") },
	PaperIvory = { Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(240, 236, 228) },
	-- Rétrocompatibilité Gate 01 (aplats non texturés)
	TileStone = { Material = Enum.Material.CeramicTiles, Color = Color3.fromRGB(205, 199, 184) },
	TileWaterPale = { Material = Enum.Material.CeramicTiles, Color = Color3.fromRGB(176, 211, 203) },
	PrintSky = { Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(184, 216, 232) },
	PrintShadow = { Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(110, 136, 146) },
	PrintWater = { Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(150, 200, 192) },
}
Palette.Finishes = F

function Palette.apply(part: BasePart, finishName: string)
	local f = F[finishName]
	assert(f, "Palette: finition inconnue " .. finishName)
	part.Material = f.Material
	part.MaterialVariant = f.Variant or ""
	part.Color = f.Color
	part.Transparency = f.Transparency or 0
	part.Reflectance = f.Reflectance or 0
	part:SetAttribute("Finish", finishName)
end

return Palette
