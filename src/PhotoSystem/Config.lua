--!strict
-- PhotoSystem — configuration par défaut. Une démo / un acheteur surcharge via
-- PhotoSystem.Configure({...}) avant de démarrer client et serveur.
-- Aucune référence à un lieu, une salle ou un chemin d'instance précis.

local Config = {
	Keys = {
		Aim = Enum.UserInputType.MouseButton2, -- maintenir : viser
		Capture = Enum.UserInputType.MouseButton1, -- en visée : déclencher
		Place = Enum.KeyCode.E, -- photo en main : aperçu ; aperçu : poser
		Rotate = Enum.KeyCode.R, -- aperçu : pivoter par incréments
		Cancel = Enum.KeyCode.Q, -- annuler / ranger
		Reset = Enum.KeyCode.Backspace, -- reset de démonstration
	},
	Tags = {
		Fragment = "Photographable", -- Model : FragmentId (string)
		Portal = "PhotoPortalTarget", -- BasePart (face Front = image) : DestinationId (string)
		Arrival = "PhotoDestinationArrival", -- BasePart : DestinationId ; CFrame = pose d'arrivée
		Placed = "PhotoPlaced", -- objets posés par le système
	},
	Photo = {
		Zone = 0.62, -- côté de la zone photo carrée, en fraction de la hauteur d'écran
		CaptureTTL = 120, -- s : une prise non posée expire (serveur)
		MaxPending = 2, -- prises en attente par joueur (la plus ancienne est retirée)
		HeldCard = Vector2.new(0.31, 0.38), -- tirage tenu (studs, échelle 1:28)
		Card = Vector2.new(6.9, 8.4), -- tirage posé, taille humaine (studs)
		ImageSide = 6.2, -- côté de l'image carrée sur le tirage posé
		Margin = 0.35, -- marge latérale et haute ; la marge basse = reste
		PortalOpeningHeight = 6.6, -- hauteur de l'ouverture portail (taille humaine constante)
		DevelopSeconds = 2.6, -- développement visuel du cliché
		CardThickness = 0.12,
	},
	Classify = {
		Grid = 7, -- échantillons par côté (cible portail)
		FragmentMinVisible = 0.75, -- part des points de la cible visibles ET dans la zone
		FragmentMinHeight = 0.12, -- hauteur projetée minimale (fraction de la zone)
		PortalMinVisible = 0.92, -- cadre entier et non occulté
		PortalMinFill = 0.30, -- aire de la cible / aire de la zone
		MaxDistance = 150,
	},
	Place = {
		MaxDistance = 45, -- portée de pose depuis la tête du joueur
		MaxPlaced = 6, -- par propriétaire ; au-delà, son plus ancien posé est retiré
		MaxPlacedTotal = 24, -- plafond global (tous joueurs)
		AlignAssist = 20, -- ° : lacet d'un fragment aimanté aux axes s'il en est à moins de ça (0 = off)
		RotateStep = 15, -- R : pivote par 15° (le lacet relatif de la prise est conservé)
		FragmentDistance = NumberRange.new(4, 40),
		SupportTolerance = 0.6, -- deux appuis au moins à ±0,6 du plus haut
		OverlapShrink = 0.25,
	},
	Portal = {
		Cooldown = 1.5,
		LiveView = true, -- aperçu 3D local de la destination (ViewportFrame) dans l'ouverture
		CrossTolerance = 4, -- studs : distance max du centre du joueur au plan (validation serveur)
		CrossSound = nil :: string?, -- aucun son de traversée par défaut (Gate 02E)
		-- éclairage de la vue (à étalonner par lieu : tools/portal_calib.py) : Ambient,
		-- LightColor, GroundGain (Vector3), SkyZenith, SkyHorizon, Steep (0..1)
		ViewLight = nil :: { [string]: any }?,
	},
	RateLimit = { Capture = 0.7, Place = 0.25, Discard = 0.1, Cross = 0.5, Reset = 2 }, -- s entre appels
	Demo = { AllowReset = false }, -- remote de reset de démo : désactivée par défaut
	Viewmodel = {
		Scale = 1 / 28, -- 1 cm Blender = 1 stud à l'import → 1:28 (1 stud ≈ 28 cm)
		Hands = "Rigged", -- "Rigged" (mains riggées, Gate 02D) | "Capsules" (secours v4)
	},
	Sounds = {} :: { [string]: string }, -- Shutter, Eject, Paper, Place, Rustle, Portal
	Destinations = {} :: { [string]: () -> CFrame? }, -- optionnel ; sinon tag Arrival
}

-- Fusion profonde (tables) : renvoie une nouvelle configuration.
local function merge(base: any, over: any): any
	local out = {}
	for k, v in base do
		out[k] = v
	end
	for k, v in over or {} do
		if typeof(v) == "table" and typeof(out[k]) == "table" then
			out[k] = merge(out[k], v)
		else
			out[k] = v
		end
	end
	return out
end

local Module = {}
Module.Defaults = Config
function Module.build(overrides: any?): any
	return merge(Config, overrides or {})
end
return Module
