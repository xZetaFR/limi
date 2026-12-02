--!strict
-- Démo LIMI — surcharge de configuration du PhotoSystem.
-- Le cœur ne connaît ni la galerie ni la cour : les cibles sont taguées dans le
-- monde (Photographable / PhotoPortalTarget / PhotoDestinationArrival).
return {
	Demo = { AllowReset = true }, -- la démo expose le reset (touche Retour arrière)
	Sounds = {
		Eject = "rbxassetid://116278316649384",
		Paper = "rbxassetid://129179415377578",
		Place = "rbxassetid://83815530876995",
		Portal = "rbxassetid://127100236390428",
		Rustle = "rbxassetid://122078417832948",
		Shutter = "rbxassetid://72712331228073",
	},
}
