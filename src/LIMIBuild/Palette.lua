--!strict
-- LIMI — palette de matériaux réutilisables (Gate 01).
-- Une entrée = un rôle architectural, pas une salle. Les couleurs dérivent de
-- docs/ART-DIRECTION.md (cibles visuelles sRGB), légèrement corrigées pour le
-- rendu Roblox sous lumière réelle. Matériaux natifs Roblox uniquement
-- (aucune ressource tierce, aucune texture importée).

export type Finish = {
	Material: Enum.Material,
	Color: Color3,
	Transparency: number?,
	Reflectance: number?,
}

local Palette = {}

-- Références DA (pour mémoire / signalétique / UI future)
Palette.Ref = {
	Ivory = Color3.fromHex("E9E6D9"),
	WarmStone = Color3.fromHex("B9B3A3"),
	WaterGreen = Color3.fromHex("75B9B0"),
	ShadowBlue = Color3.fromHex("536D78"),
	Sky = Color3.fromHex("B8D8E8"),
	Terracotta = Color3.fromHex("B66349"),
	Graphite = Color3.fromHex("24292A"),
}

local F: { [string]: Finish } = {
	-- Minéral (~70 %)
	-- Plâtre mat : SmoothPlastic (la texture Plaster native paraît tachée sous Future).
	Plaster = { Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(238, 234, 222) },
	PlasterShade = { Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(222, 218, 205) },
	-- Sol : A/B Gate 01 (captures REF01) — Marble sombre/veiné, Limestone et
	-- Sandstone tachés, Concrete et Slate nuageux et froids. Retenu : surface
	-- unie + joints fins (calepinage 4×4). Texture pierre dédiée = Gate suivant.
	StoneFloor = { Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(234, 228, 214) },
	StoneWarm = { Material = Enum.Material.Limestone, Color = Color3.fromRGB(214, 206, 188) },
	StoneJoint = { Material = Enum.Material.Concrete, Color = Color3.fromRGB(150, 144, 131) },
	StoneBed = { Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(196, 189, 175) }, -- lit des joints fins
	-- Ambiance (~25 %)
	TileWater = { Material = Enum.Material.CeramicTiles, Color = Color3.fromRGB(126, 190, 181) },
	TileWaterPale = { Material = Enum.Material.CeramicTiles, Color = Color3.fromRGB(176, 211, 203) },
	TileStone = { Material = Enum.Material.CeramicTiles, Color = Color3.fromRGB(205, 199, 184) },
	Glass = { Material = Enum.Material.Glass, Color = Color3.fromRGB(205, 226, 232), Transparency = 0.93 },
	-- Détails / accents (~5 %)
	MetalBrushed = { Material = Enum.Material.Metal, Color = Color3.fromRGB(168, 170, 166) },
	Graphite = { Material = Enum.Material.Metal, Color = Color3.fromRGB(46, 52, 53) },
	Terracotta = { Material = Enum.Material.Plaster, Color = Color3.fromHex("B66349") },
	-- Tirages (aplats abstraits originaux, aucune image de tiers)
	PaperIvory = { Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(242, 239, 230) },
	PrintSky = { Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(184, 216, 232) },
	PrintShadow = { Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(110, 136, 146) },
	PrintWater = { Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(150, 200, 192) },
}
Palette.Finishes = F

function Palette.apply(part: BasePart, finishName: string)
	local f = F[finishName]
	assert(f, "Palette: finition inconnue " .. finishName)
	part.Material = f.Material
	part.Color = f.Color
	part.Transparency = f.Transparency or 0
	part.Reflectance = f.Reflectance or 0
	part:SetAttribute("Finish", finishName)
end

return Palette
