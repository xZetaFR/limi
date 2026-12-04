--!strict
-- Démo LIMI — surcharge de configuration du PhotoSystem.
-- Le cœur ne connaît ni la galerie ni la cour : les cibles sont taguées dans le
-- monde (Photographable / PhotoPortalTarget / PhotoDestinationArrival).
return {
	Demo = { AllowReset = true }, -- la démo expose le reset (touche Retour arrière)
	-- Gate 02E : éclairage de la vue du portail ÉTALONNÉ sur la vraie cour (même point de
	-- vue, bandes ciel / murs / pelouse / dalles ; écart final ≤ 5/255 en luminance,
	-- dominante bleue résiduelle ≤ 18 au sol) — tools/portal_calib.py, art/captures/gate-02e/portail/etalonnage.json
	Portal = {
		ViewLight = {
			Ambient = Color3.fromRGB(162, 148, 149),
			LightColor = Color3.fromRGB(232, 213, 210),
			GroundGain = Vector3.new(1.7, 0.945, 1), -- albédo (pelouse, pierre) de la COPIE, gains scalaires
			SkyZenith = Color3.fromRGB(33, 108, 236),
			SkyHorizon = Color3.fromRGB(135, 206, 255),
		},
	},
	Sounds = {
		Eject = "rbxassetid://116278316649384",
		Paper = "rbxassetid://129179415377578",
		Place = "rbxassetid://83815530876995",
		Portal = "rbxassetid://127100236390428",
		Rustle = "rbxassetid://122078417832948",
		Shutter = "rbxassetid://72712331228073",
	},
}
