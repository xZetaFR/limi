--!strict
-- LIMI — Salle 01 « Galerie des tirages » (Gate 01, blockout habillé).
-- Source : docs/ROOM-01.md, art/room-01-plan.svg, docs/ART-DIRECTION.md.
--
-- Repère salle (origine = `origin`) — repère « joueur » :
--   X : -24 (gauche du joueur) → +24 (droite), largeur intérieure 48
--   ATTENTION : Roblox est main droite ; face à +Z, la gauche du joueur est +X
--   monde. put() convertit donc repère salle → monde avec x_monde = -x_salle
--   (et inverse les orientations ±X). Tous les modules du kit étant symétriques
--   selon leur X local, cette conversion est une simple rotation de 180°.
--   Z :   0 (mur d'entrée) → 64 (mur de sortie), axe de progression
--   Y :   0 = niveau des plateformes ; fosse à -12 ; sous-face plafond à 22
-- Plateforme entrée Z 0–20 · fosse Z 20–36 (16 studs) · plateforme sortie Z 36–64.
-- Passerelle source : alcôve vitrée à droite, Z 18–38 (20 × 5), tablier à Y 0.
--
-- Hiérarchie produite :
--   Room01/Architecture/{Shell, Walls, Pit, Alcove, ExitPortal, Ceiling, Details}
--   Room01/Gallery        (tirages, signalétique : décor non interactif)
--   Room01/Fragments      (éléments photographiables : tag "Photographable")
--   Room01/Gameplay       (spawn, seuil de sortie)
--   Room01/Markers        (caméras de capture de référence, invisibles)

local CollectionService = game:GetService("CollectionService")
local Kit = require(script.Parent.Kit)

local Room01 = {}

-- Cotes (studs). Modifier ici, jamais dans le code de placement.
local D = {
	HalfW = 24, -- demi-largeur intérieure
	Len = 64,
	Ceil = 22,
	T = 2, -- épaisseur des murs
	Base = -13, -- dessous des fondations
	PitZ0 = 20,
	PitZ1 = 36,
	PitFloor = -12,
	Bay = 8, -- trame des pilastres et poutres
	MouthZ0 = 18, -- baie de l'alcôve (passerelle)
	MouthZ1 = 38,
	MouthY0 = -4,
	MouthY1 = 10,
	AlcoveX1 = 33, -- fond intérieur de l'alcôve
	CatwalkW = 5,
	CatwalkX = 29, -- axe de la passerelle
	ClerestoryY0 = 13,
	ClerestoryY1 = 20,
	BeamH = 1.5,
	PortalW = 12,
	PortalSpring = 11,
	PortalDepth = 6,
	Plinth = 1.2, -- niveau du seuil de sortie (2 marches de 0.6)
	DoorW = 5,
	DoorH = 9,
	EntranceDoorW = 6,
	EntranceDoorH = 10,
}
Room01.Dimensions = D

local DIR = { ["+X"] = -90, ["-X"] = 90, ["-Z"] = 0, ["+Z"] = 180 }
local MIRROR = { ["+X"] = "-X", ["-X"] = "+X", ["-Z"] = "-Z", ["+Z"] = "+Z" }
-- repère salle -> repère monde (voir en-tête)
local function toWorld(x: number, y: number, z: number): Vector3
	return Vector3.new(-x, y, z)
end
Room01.toWorld = toWorld

local function folder(parent: Instance, name: string): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

function Room01.Build(parent: Instance, origin: CFrame?): Model
	local O = origin or CFrame.identity
	-- place un module : position du pivot (repère salle) + direction de sa face avant
	local function put(inst: PVInstance, parentF: Instance, name: string, x: number, y: number, z: number, facing: string?): PVInstance
		inst.Name = name
		inst:PivotTo(O * CFrame.new(toWorld(x, y, z)) * CFrame.Angles(0, math.rad(DIR[MIRROR[facing or "-Z"]]), 0))
		inst.Parent = parentF
		return inst
	end

	local room = Instance.new("Model")
	room.Name = "Room01"
	room:SetAttribute("RoomId", "01")
	room:SetAttribute("RoomName", "Galerie des tirages")
	room:SetAttribute("BuildVersion", "gate01-v1")
	room:SetAttribute("Envelope", "48x64x22")
	room:SetAttribute("PitSpan", D.PitZ1 - D.PitZ0)
	room:SetAttribute("CatwalkLength", D.MouthZ1 - D.MouthZ0)

	local arch = folder(room, "Architecture")
	local shell = folder(arch, "Shell")
	local walls = folder(arch, "Walls")
	local pit = folder(arch, "Pit")
	local alcove = folder(arch, "Alcove")
	local portal = folder(arch, "ExitPortal")
	local ceiling = folder(arch, "Ceiling")
	local details = folder(arch, "Details")
	local gallery = folder(room, "Gallery")
	local fragments = folder(room, "Fragments")
	local gameplay = folder(room, "Gameplay")
	local markers = folder(room, "Markers")

	local W, HW, T = D.HalfW * 2, D.HalfW, D.T
	local fullLen = D.Len + 2 * T -- murs latéraux couvrant les angles

	------------------------------------------------------------------ SHELL
	-- Plateformes : sol calepiné 4×4 sur masse pleine.
	local entD = D.PitZ0
	local exitD = D.Len - D.PitZ1
	put(Kit.Floor({ w = W, d = entD, tile = 4 }), shell, "FloorEntrance", 0, 0, entD / 2)
	put(Kit.Floor({ w = W, d = exitD, tile = 4 }), shell, "FloorExit", 0, 0, D.PitZ1 + exitD / 2)
	local massH = -1.4 - D.Base
	put(Kit.Wall(W, massH, entD, "StoneJoint"), shell, "MassEntrance", 0, D.Base, entD / 2)
	put(Kit.Wall(W, massH, exitD, "StoneJoint"), shell, "MassExit", 0, D.Base, D.PitZ1 + exitD / 2)

	------------------------------------------------------------------ PIT
	local pitLen = D.PitZ1 - D.PitZ0
	local pitMid = (D.PitZ0 + D.PitZ1) / 2
	local pitH = -D.PitFloor
	put(Kit.Floor({ w = W, d = pitLen, tile = 2, gap = 0.05, finish = "TileStone", joint = "StoneJoint" }), pit, "PitFloor", 0, D.PitFloor, pitMid)
	-- habillage carrelé vert d'eau (fosse sèche)
	local lip = 0.5 -- nez de dalle en pierre au-dessus du carrelage
	put(Kit.TileBand(W, pitH - lip), pit, "LiningEntrance", 0, D.PitFloor, D.PitZ0 + 0.1, "+Z")
	put(Kit.TileBand(W, pitH - lip), pit, "LiningExit", 0, D.PitFloor, D.PitZ1 - 0.1, "-Z")
	put(Kit.TileBand(pitLen, pitH), pit, "LiningLeft", -HW + 0.1, D.PitFloor, pitMid, "+X")
	put(Kit.TileBand(pitLen, D.MouthY0 - D.PitFloor), pit, "LiningRight", HW - 0.1, D.PitFloor, pitMid, "-X")
	-- nez de dalle (pierre) sur les deux rives
	put(Kit.Wall(W, lip, 0.45, "StoneWarm"), pit, "NosingEntrance", 0, -lip, D.PitZ0 + 0.225)
	put(Kit.Wall(W, lip, 0.45, "StoneWarm"), pit, "NosingExit", 0, -lip, D.PitZ1 - 0.225)
	-- escalier de service : sortie de fosse sans mort punitive (côté entrée, à gauche)
	local rise, run = 0.75, 1.25
	local steps = math.round(pitH / rise)
	local stairTopX = -1 - run * steps -- -21
	put(Kit.Stair(3, rise, run, steps, "StoneWarm"), pit, "ServiceStair", -1, D.PitFloor, D.PitZ0 + 1.5, "-X")
	put(Kit.Slab(HW + stairTopX, pitH, 3, "StoneWarm"), pit, "ServiceLanding", (-HW + stairTopX) / 2, 0, D.PitZ0 + 1.5)

	------------------------------------------------------------------ WALLS
	local niche = Kit.ArchNiche({ w = D.Bay, h = D.ClerestoryY0, t = T, nw = 4, nh = 7, nd = 0.75, sill = 2 })
	local nicheBays = { 4, 12, 44, 52, 60 } -- centres Z des travées de cimaise
	local function nichePanel(name: string, x: number, z: number, facing: string)
		put(niche:Clone(), walls, name, x, 0, z, facing)
	end

	-- Mur gauche (x -26..-24), face +X : soubassement, cimaise, claire-voie, bandeau.
	local LX = -HW - T / 2
	put(Kit.Wall(fullLen, -D.Base, T), walls, "Left_Lower", LX, D.Base, D.Len / 2, "+X")
	for i, z in nicheBays do
		nichePanel("Left_Niche" .. i, LX, z, "+X")
	end
	local function segZ(name: string, x: number, y0: number, y1: number, z0: number, z1: number, facing: string, finish: string?)
		put(Kit.Wall(z1 - z0, y1 - y0, T, finish), walls, name, x, y0, (z0 + z1) / 2, facing)
	end
	segZ("Left_CornerS", LX, 0, D.ClerestoryY0, -T, 0, "+X")
	segZ("Left_Mid", LX, 0, D.ClerestoryY0, 16, 40, "+X")
	segZ("Left_CornerN", LX, 0, D.ClerestoryY0, D.Len, D.Len + T, "+X")
	-- claire-voie : trumeaux + meneaux, baies de 6 entre pilastres
	local piers = { { -T, 9 }, { 15, 17 }, { 23, 25 }, { 31, 33 }, { 39, 41 }, { 47, 49 }, { 55, D.Len + T } }
	for i, p in piers do
		segZ("Left_Pier" .. i, LX, D.ClerestoryY0, D.ClerestoryY1, p[1], p[2], "+X")
	end
	for i = 1, #piers - 1 do
		local z0, z1 = piers[i][2], piers[i + 1][1]
		put(Kit.WindowMullions(z1 - z0, D.ClerestoryY1 - D.ClerestoryY0, 1), walls, "Left_Window" .. i, LX, D.ClerestoryY0, (z0 + z1) / 2, "+X")
	end
	segZ("Left_Band", LX, D.ClerestoryY1, D.Ceil + 1, -T, D.Len + T, "+X")

	-- Mur droit (x 24..26), face -X : baie vitrée de l'alcôve Z 18–38.
	local RX = HW + T / 2
	segZ("Right_Lower", RX, D.Base, D.MouthY0, -T, D.Len + T, "-X")
	segZ("Right_SillS", RX, D.MouthY0, 0, -T, D.MouthZ0, "-X")
	segZ("Right_SillN", RX, D.MouthY0, 0, D.MouthZ1, D.Len + T, "-X")
	for i, z in nicheBays do
		nichePanel("Right_Niche" .. i, RX, z, "-X")
	end
	segZ("Right_CornerS", RX, 0, D.ClerestoryY0, -T, 0, "-X")
	segZ("Right_JambS", RX, 0, D.ClerestoryY0, 16, D.MouthZ0, "-X")
	segZ("Right_JambN", RX, 0, D.ClerestoryY0, D.MouthZ1, 40, "-X")
	segZ("Right_CornerN", RX, 0, D.ClerestoryY0, D.Len, D.Len + T, "-X")
	segZ("Right_MouthLintel", RX, D.MouthY1, D.ClerestoryY0, D.MouthZ0, D.MouthZ1, "-X")
	segZ("Right_Upper", RX, D.ClerestoryY0, D.Ceil + 1, -T, D.Len + T, "-X")

	-- Mur d'entrée (z -2..0), face +Z, porte depuis la salle 00.
	put(
		Kit.WallOpening({ w = W + 2 * T, h = D.Ceil + 1 - D.Base, t = T, ow = D.EntranceDoorW, oh = D.EntranceDoorH, sill = -D.Base }),
		walls, "Entrance_Wall", 0, D.Base, -T / 2, "+Z"
	)
	-- vestibule aveugle (raccord futur salle 00)
	put(Kit.Wall(D.EntranceDoorW + 2 * T, 1, 6, "StoneFloor"), walls, "Vestibule_Floor", 0, -1, -T - 3)
	put(Kit.Wall(D.EntranceDoorW + 2 * T, D.EntranceDoorH + 1, T), walls, "Vestibule_End", 0, 0, -T - 6 - T / 2)
	put(Kit.Wall(6, D.EntranceDoorH + 1, T), walls, "Vestibule_L", -D.EntranceDoorW / 2 - T / 2, 0, -T - 3, "+X")
	put(Kit.Wall(6, D.EntranceDoorH + 1, T), walls, "Vestibule_R", D.EntranceDoorW / 2 + T / 2, 0, -T - 3, "-X")
	put(Kit.Wall(D.EntranceDoorW + 2 * T, 1, 6), walls, "Vestibule_Ceiling", 0, D.EntranceDoorH, -T - 3)

	-- Mur de sortie (z 64..66), face -Z, autour du portail profond.
	local pw2 = D.PortalW / 2 + T -- demi-largeur hors-tout du portail (7)
	local farZ = D.Len + T / 2
	put(Kit.Wall(W + 2 * T, -D.Base, T), walls, "Far_Lower", 0, D.Base, farZ)
	put(Kit.Wall(HW + T - pw2, D.Ceil + 1, T), walls, "Far_Left", -(pw2 + (HW + T - pw2) / 2), 0, farZ)
	put(Kit.Wall(HW + T - pw2, D.Ceil + 1, T), walls, "Far_Right", pw2 + (HW + T - pw2) / 2, 0, farZ)
	local portalTop = D.PortalSpring + D.PortalW / 2 + 2
	put(Kit.Wall(pw2 * 2, D.Ceil + 1 - portalTop, T), walls, "Far_OverPortal", 0, portalTop, farZ)

	-- Pilastres (trame 8) : le gauche descend dans la fosse (carrelé sous Y 0).
	local pilasterTop = D.Ceil - D.BeamH
	for _, z in { 8, 16, 24, 32, 40, 48, 56 } do
		local inPit = z > D.PitZ0 and z < D.PitZ1
		if inPit then
			put(Kit.Pilaster(2, pitH, 1, "TileWater"), walls, "Left_PilasterPit" .. z, -HW + 0.5, D.PitFloor, z, "+X")
		end
		put(Kit.Pilaster(2, pilasterTop, 1), walls, "Left_Pilaster" .. z, -HW + 0.5, 0, z, "+X")
		if not (z > D.MouthZ0 and z < D.MouthZ1) then
			put(Kit.Pilaster(2, pilasterTop, 1), walls, "Right_Pilaster" .. z, HW - 0.5, 0, z, "-X")
		end
	end

	-- Plinthe carrelée vert d'eau (bande continue avec l'habillage de fosse).
	local band = 1.2
	local function skirt(name: string, len: number, x: number, z: number, facing: string)
		put(Kit.TileBand(len, band), details, name, x, 0, z, facing)
	end
	skirt("Skirt_LeftS", D.PitZ0, -HW + 0.1, D.PitZ0 / 2, "+X")
	skirt("Skirt_LeftN", D.Len - D.PitZ1, -HW + 0.1, (D.PitZ1 + D.Len) / 2, "+X")
	skirt("Skirt_RightS", D.MouthZ0, HW - 0.1, D.MouthZ0 / 2, "-X")
	skirt("Skirt_RightN", D.Len - D.MouthZ1, HW - 0.1, (D.MouthZ1 + D.Len) / 2, "-X")
	local ed = D.EntranceDoorW / 2
	skirt("Skirt_EntranceL", HW - ed, -(ed + (HW - ed) / 2), 0.1, "+Z")
	skirt("Skirt_EntranceR", HW - ed, ed + (HW - ed) / 2, 0.1, "+Z")
	skirt("Skirt_FarL", HW - pw2, -(pw2 + (HW - pw2) / 2), D.Len - 0.1, "-Z")
	skirt("Skirt_FarR", HW - pw2, pw2 + (HW - pw2) / 2, D.Len - 0.1, "-Z")

	-- Garde-corps des rives : ouverts au centre (16) pour la future pose du cliché.
	local function rail(name: string, x0: number, x1: number, z: number)
		put(Kit.Railing({ length = x1 - x0 }), details, name, (x0 + x1) / 2, 0, z)
	end
	rail("Rail_EntranceL", stairTopX + 0.2, -8, D.PitZ0 - 0.4)
	rail("Rail_EntranceR", 8, HW - 0.6, D.PitZ0 - 0.4)
	rail("Rail_ExitL", -HW + 0.6, -8, D.PitZ1 + 0.4)
	rail("Rail_ExitR", 8, HW - 0.6, D.PitZ1 + 0.4)

	------------------------------------------------------------------ ALCOVE
	local ax0 = HW + T -- 26
	local aw = D.AlcoveX1 - ax0 -- 7
	local acx = (ax0 + D.AlcoveX1) / 2
	local amid = (D.MouthZ0 + D.MouthZ1) / 2
	local alen = D.MouthZ1 - D.MouthZ0
	local trough = D.MouthY0 - 1 -- fond de l'alcôve (ombre sous le tablier)
	put(Kit.Slab(aw, 1, alen, "StoneJoint"), alcove, "TroughFloor", acx, trough, amid)
	put(Kit.Wall(alen + 2 * T, D.MouthY1 + 1 - (trough - 1), T), alcove, "Back", D.AlcoveX1 + T / 2, trough - 1, amid, "-X")
	put(Kit.Wall(aw, D.MouthY1 - (trough - 1), T), alcove, "EndS", acx, trough - 1, D.MouthZ0 - T / 2, "+Z")
	put(Kit.Wall(aw, D.MouthY1 - (trough - 1), T), alcove, "EndN", acx, trough - 1, D.MouthZ1 + T / 2, "-Z")
	put(Kit.Ceiling({ w = aw + T, d = alen + 2 * T, t = 1 }), alcove, "Ceiling", acx + T / 2, D.MouthY1, amid)
	-- corbeaux (architecture) qui portent les abouts de la passerelle
	for i, z in { D.MouthZ0 + 0.5, D.MouthZ1 - 0.5 } do
		put(Kit.Wall(D.CatwalkW, 1, 1, "StoneWarm"), alcove, "Corbel" .. i, D.CatwalkX, -1.5, z)
	end
	-- vitrage fixe : rend la passerelle visible et cadrable, mais inaccessible
	put(Kit.Glazing(alen, D.MouthY1 - D.MouthY0, 5), alcove, "Glazing", HW + T / 2, D.MouthY0, amid, "-X")

	------------------------------------------------------------------ EXIT PORTAL
	local pz = D.Len + D.PortalDepth / 2
	put(
		Kit.Arch({ w = pw2 * 2, h = portalTop, t = D.PortalDepth, ow = D.PortalW, spring = D.PortalSpring }),
		portal, "DeepArch", 0, 0, pz
	)
	put(Kit.Slab(D.PortalW, D.Plinth + 1, D.PortalDepth, "StoneWarm"), portal, "RecessFloor", 0, D.Plinth, pz)
	put(Kit.Stair(D.PortalW + 2, D.Plinth / 2, 1, 2, "StoneWarm"), portal, "Steps", 0, 0, D.Len - 2, "+Z")
	local doorZ = D.Len + D.PortalDepth + T / 2
	put(
		Kit.WallOpening({ w = pw2 * 2, h = portalTop, t = T, ow = D.DoorW, oh = D.DoorH, sill = D.Plinth }),
		portal, "DoorWall", 0, 0, doorZ
	)
	put(Kit.DoorFrame({ ow = D.DoorW, oh = D.DoorH, depth = T + 0.2 }), portal, "DoorFrame", 0, D.Plinth, doorZ)
	local leaf = put(Kit.DoorLeaf(D.DoorW, D.DoorH, 0.25), portal, "DoorLeaf", D.DoorW / 2 - 0.05, D.Plinth, doorZ - T / 2 - 0.15)
	leaf:PivotTo(leaf:GetPivot() * CFrame.Angles(0, math.rad(97), 0)) -- vantail ouvert vers la salle
	-- couloir vers la salle 02, puits de jour au bout (lumière de sortie)
	local cz0 = doorZ + T / 2
	local clen = 16
	local cIn = D.DoorW / 2
	local ch = D.Plinth + D.DoorH + 1
	put(Kit.Slab(D.DoorW + 2 * T, 2.2, clen, "StoneFloor"), portal, "CorridorFloor", 0, D.Plinth, cz0 + clen / 2)
	put(Kit.Wall(clen, ch, T), portal, "CorridorL", -cIn - T / 2, 0, cz0 + clen / 2, "+X")
	put(Kit.Wall(clen, ch, T), portal, "CorridorR", cIn + T / 2, 0, cz0 + clen / 2, "-X")
	put(Kit.Wall(D.DoorW + 2 * T, ch + 1, T), portal, "CorridorEnd", 0, 0, cz0 + clen + T / 2)
	put(Kit.Wall(D.DoorW + 2 * T, 1, clen - 6), portal, "CorridorCeiling", 0, ch, cz0 + (clen - 6) / 2)

	------------------------------------------------------------------ CEILING
	put(
		Kit.Ceiling({ w = W + 2 * T, d = fullLen, t = 1, beams = { -24, -16, -8, 0, 8, 16, 24 } --[[ Z monde 8..56 (trame des pilastres) ]], beamH = D.BeamH }),
		ceiling, "Ceiling", 0, D.Ceil, D.Len / 2
	)

	------------------------------------------------------------------ GALLERY
	local prints = {
		{ "L1", -1, 4, "PrintSky" }, { "L2", -1, 12, nil }, { "L3", -1, 44, "PrintShadow" }, { "L4", -1, 52, nil }, { "L5", -1, 60, "PrintWater" },
		{ "R1", 1, 4, nil }, { "R2", 1, 12, "PrintWater" }, { "R3", 1, 44, "PrintSky" }, { "R4", 1, 52, "PrintShadow" }, { "R5", 1, 60, nil },
	}
	for _, p in prints do
		local side, z, variant = p[2] :: number, p[3] :: number, p[4] :: string?
		local x = side * (HW + 0.75)
		put(Kit.Print(2.6, 3.4, variant), gallery, "Print_" .. (p[1] :: string), x, 3.2, z, side < 0 and "+X" or "-X")
	end
	-- signalétique terre cuite : numéro de la salle suivante au-dessus de la porte
	local plaque = Kit.newPart(gallery, "Sign_02", Vector3.new(1.6, 1, 0.1), CFrame.identity, "Terracotta")
	Kit.decor(plaque)
	plaque:PivotTo(O * CFrame.new(0, D.Plinth + D.DoorH + 1.4, doorZ - T / 2 - 0.06))
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.PixelsPerStud = 100
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.LightInfluence = 1
	gui.Parent = plaque
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = "02"
	label.TextScaled = true
	label.FontFace = Font.fromEnum(Enum.Font.GothamMedium)
	label.TextColor3 = Color3.fromHex("E9E6D9")
	label.Parent = gui
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0.18, 0)
	pad.PaddingBottom = UDim.new(0.18, 0)
	pad.Parent = label

	------------------------------------------------------------------ FRAGMENTS
	local catwalk = Kit.Catwalk({ length = alen, width = D.CatwalkW })
	put(catwalk, fragments, "Fragment_Catwalk", D.CatwalkX, 0, amid)
	catwalk:SetAttribute("FragmentId", "R01_Catwalk")
	catwalk:SetAttribute("FragmentRole", "Source")
	catwalk:SetAttribute("SpanRequired", D.PitZ1 - D.PitZ0)
	catwalk:SetAttribute("OverlapPerSide", (alen - (D.PitZ1 - D.PitZ0)) / 2)
	CollectionService:AddTag(catwalk, "Photographable")

	------------------------------------------------------------------ GAMEPLAY
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Spawn_Room01"
	spawn.Size = Vector3.new(4, 0.2, 4)
	spawn.Anchored = true
	spawn.CanCollide = false
	spawn.Transparency = 1
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.CFrame = O * CFrame.new(0, 0.1, 5) * CFrame.Angles(0, math.pi, 0) -- regard vers +Z (sortie)
	spawn.Parent = gameplay
	local exitT = Instance.new("Part")
	exitT.Name = "ExitThreshold"
	exitT.Size = Vector3.new(D.DoorW, D.DoorH, 2)
	exitT.Anchored, exitT.CanCollide, exitT.CanQuery, exitT.Transparency = true, false, false, 1
	exitT.CFrame = O * CFrame.new(0, D.Plinth + D.DoorH / 2, cz0 + 2)
	exitT:SetAttribute("LeadsTo", "Room02")
	CollectionService:AddTag(exitT, "RoomExit")
	exitT.Parent = gameplay

	------------------------------------------------------------------ MARKERS
	-- Caméras fixes de comparaison (même cadrage d'une itération à l'autre).
	local eye = 4.25 -- hauteur d'œil mesurée en Play (R15 défaut, LockFirstPerson) : 4.23
	local cams = {
		Cam_REF01 = { Vector3.new(-2.5, eye, 3.5), Vector3.new(4, 3.2, 40) },
		Cam_Edge = { Vector3.new(0, eye, 17.5), Vector3.new(14, 0.5, 30) },
		Cam_Catwalk = { Vector3.new(-14, eye, 12), Vector3.new(28, 1, 28) },
		Cam_Exit = { Vector3.new(4, eye, 40), Vector3.new(0, 6, 72) },
		Cam_Reverse = { Vector3.new(6, eye, 60), Vector3.new(-2, 2, 4) },
		Cam_Pit = { Vector3.new(14, D.PitFloor + eye, 33), Vector3.new(-10, -5, 21) },
	}
	for name, c in cams do
		local p = Instance.new("Part")
		p.Name = name
		p.Size = Vector3.new(0.4, 0.4, 0.4)
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
		p.Transparency = 1
		local a, b = toWorld(c[1].X, c[1].Y, c[1].Z), toWorld(c[2].X, c[2].Y, c[2].Z)
		p.CFrame = O * CFrame.lookAt(a, b)
		p:SetAttribute("LookAt", (O * CFrame.new(b)).Position)
		p.Parent = markers
	end

	room.WorldPivot = O
	room.Parent = parent
	niche:Destroy()
	return room
end

return Room01
