--!strict
-- LIMI — préréglages lumière (Gate 01B, calés sur REF-01).
-- Une source naturelle principale : soleil chaud de matin, à gauche du joueur
-- et légèrement en arrière, qui traverse les grandes baies cintrées et dessine
-- la grille des petits bois au sol et sur la paroi de la fosse ; le fond de la
-- fosse reste dans l'ombre. Pas de compensation par saturation ni bloom.
--
-- Pipeline : Lighting.LightingStyle = Realistic, PrioritizeLightingQuality = true
-- (Lighting.Technology est déprécié). Directions mesurées avec GetSunDirection.
-- Banc d'essai Gate 01B (captures Cam_REF01B, docs/reports/GATE-01B.md) :
--   * soleil devant-gauche (8.7/54, 8.3/56, 8.6/30) : taches derrière la caméra,
--     mur de sortie à contre-jour → salle sombre ;
--   * fill bleu du ciel (EnvironmentDiffuse ~1) : pierre beige rendue gris-lavande ;
--   → retenu « Matin » : soleil à gauche, légèrement en arrière, élévation ~27°,
--     ciel atténué (Diffuse 0.3) et ambiance chaude.
--   Matin    ClockTime 7.9, lat 6  → (0.84, 0.46, -0.30)
--   Lateral  ClockTime 7.7, lat 20 → (0.90, 0.43, -0.06)
--   Frontal  ClockTime 8.7, lat 54 → (0.66, 0.56,  0.51)  (référence d'essai)

local Lighting = game:GetService("Lighting")

local LightingPreset = {}

type Preset = {
	ClockTime: number,
	Latitude: number,
	Brightness: number,
	Exposure: number,
	Ambient: Color3,
	Outdoor: Color3,
	SunTint: Color3,
	Diffuse: number,
}

-- Gate 01C, A/B (captures art/captures/gate-01c/ab) : ciel réduit (Diffuse 0.3 → 0.15)
-- + ambiance chaude + fill chaud discret dans la voûte (Room01/Architecture/Fill,
-- tag LIMI_Fill) → pierre beige ivoire, sans gris-violet. Pas une GI.
local FILL = {
	Brightness = 6, Exposure = 0.2, Diffuse = 0.15,
	Ambient = Color3.fromRGB(126, 110, 90), Outdoor = Color3.fromRGB(128, 116, 104),
	SunTint = Color3.fromRGB(255, 220, 180),
}
local function preset(clock: number, lat: number): Preset
	return {
		ClockTime = clock, Latitude = lat, Brightness = FILL.Brightness, Exposure = FILL.Exposure,
		Ambient = FILL.Ambient, Outdoor = FILL.Outdoor, SunTint = FILL.SunTint, Diffuse = FILL.Diffuse,
	}
end
local PRESETS: { [string]: Preset } = {
	Matin = preset(7.9, 6),
	Lateral = preset(7.7, 20),
	Frontal = preset(8.7, 54),
}
LightingPreset.Presets = PRESETS
LightingPreset.Default = "Matin"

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

function LightingPreset.Apply(name: string?)
	local p = PRESETS[name or LightingPreset.Default]
	assert(p, "LightingPreset inconnu")
	Lighting.LightingStyle = Enum.LightingStyle.Realistic
	Lighting.PrioritizeLightingQuality = true
	Lighting.GlobalShadows = true
	Lighting.ClockTime = p.ClockTime
	Lighting.GeographicLatitude = p.Latitude
	Lighting.Brightness = p.Brightness
	Lighting.ExposureCompensation = p.Exposure
	Lighting.Ambient = p.Ambient
	Lighting.OutdoorAmbient = p.Outdoor
	Lighting.ColorShift_Top = p.SunTint
	Lighting.ColorShift_Bottom = Color3.new(0, 0, 0)
	Lighting.EnvironmentDiffuseScale = p.Diffuse
	Lighting.EnvironmentSpecularScale = 0.3
	Lighting.ShadowSoftness = 0.12
	Lighting.FogEnd = 100000
	Lighting:SetAttribute("LIMI_Preset", name or LightingPreset.Default)

	local dof = Lighting:FindFirstChildOfClass("DepthOfFieldEffect")
	if dof then
		dof:Destroy() -- pas de profondeur de champ constante (DA)
	end
	local atmo = ensure("Atmosphere", "Atmosphere") :: Atmosphere
	atmo.Density = 0.22
	atmo.Offset = 0.25
	atmo.Color = Color3.fromRGB(214, 220, 226)
	atmo.Decay = Color3.fromRGB(190, 170, 150)
	atmo.Glare = 0.1
	atmo.Haze = 0.6
	local bloom = ensure("BloomEffect", "Bloom") :: BloomEffect
	bloom.Intensity = 0.15
	bloom.Size = 24
	bloom.Threshold = 2
	local rays = ensure("SunRaysEffect", "SunRays") :: SunRaysEffect
	rays.Intensity = 0.01
	rays.Spread = 0.3
	local cc = ensure("ColorCorrectionEffect", "Grade") :: ColorCorrectionEffect
	cc.Brightness = 0
	cc.Contrast = 0.04
	cc.Saturation = 0
	cc.TintColor = Color3.fromRGB(255, 255, 255)
end

-- compatibilité Gate 01
function LightingPreset.ApplyRoom01()
	LightingPreset.Apply()
end

return LightingPreset
