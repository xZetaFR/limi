--!strict
-- LIMI — préréglage lumière Salle 01.
-- Une source naturelle principale : soleil bas du matin venant de la gauche du
-- joueur (+X monde), qui entre par la claire-voie et rase le mur droit / la
-- passerelle. Mesuré en Studio (GetSunDirection) : ClockTime 6.7 + latitude 34
-- ≈ direction (0.97, 0.18, 0.18) → élévation ~10° : lumière rasante qui touche
-- la passerelle à travers la claire-voie. Cohérent avec
-- PROGRESSION.md (matin diffus dans les premières salles).
--
-- NB : Lighting.Technology n'est pas modifiable par script (capacité
-- RobloxScript). À régler à la main sur Future dans Studio (cf. STATUS).

local Lighting = game:GetService("Lighting")

local LightingPreset = {}

local function ensure(className: string, name: string): Instance
	local e = Lighting:FindFirstChild(name)
	if e and e.ClassName ~= className then
		e:Destroy()
		e = nil
	end
	if not e then
		e = Instance.new(className)
		e.Name = name
		e.Parent = Lighting
	end
	return e :: Instance
end

function LightingPreset.ApplyRoom01()
	Lighting.ClockTime = 6.7
	Lighting.GeographicLatitude = 34
	Lighting.Brightness = 3
	Lighting.ExposureCompensation = 0.35
	Lighting.Ambient = Color3.fromRGB(104, 110, 118) -- ombre bleu-gris (froid)
	Lighting.OutdoorAmbient = Color3.fromRGB(150, 160, 168)
	Lighting.ColorShift_Top = Color3.fromRGB(255, 240, 222) -- soleil légèrement chaud
	Lighting.ColorShift_Bottom = Color3.fromRGB(0, 0, 0)
	Lighting.EnvironmentDiffuseScale = 1
	Lighting.EnvironmentSpecularScale = 0.35
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.15
	Lighting.FogEnd = 100000

	-- Pas de profondeur de champ constante (DA) : on retire celle du gabarit.
	local dof = Lighting:FindFirstChildOfClass("DepthOfFieldEffect")
	if dof then
		dof:Destroy()
	end

	local atmo = ensure("Atmosphere", "Atmosphere") :: Atmosphere
	atmo.Density = 0.18
	atmo.Offset = 0
	atmo.Color = Color3.fromRGB(205, 222, 230)
	atmo.Decay = Color3.fromRGB(160, 178, 186)
	atmo.Glare = 0
	atmo.Haze = 0

	local bloom = ensure("BloomEffect", "Bloom") :: BloomEffect
	bloom.Intensity = 0.25
	bloom.Size = 28
	bloom.Threshold = 1.6

	local rays = ensure("SunRaysEffect", "SunRays") :: SunRaysEffect
	rays.Intensity = 0.02
	rays.Spread = 0.4

	local cc = ensure("ColorCorrectionEffect", "Grade") :: ColorCorrectionEffect
	cc.Brightness = 0
	cc.Contrast = 0.06
	cc.Saturation = -0.06
	cc.TintColor = Color3.fromRGB(255, 252, 247)
end

return LightingPreset
