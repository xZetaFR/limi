--!strict
-- LIMI — Salle 01 « Galerie des tirages », v2 (Gate 01B, fidélité REF-01).
-- Référence approuvée : art/references/REF-01.png. Sources : docs/ROOM-01.md,
-- docs/ART-DIRECTION.md. REF-01 prévaut, sous réserve des contraintes de jeu.
--
-- Repère salle (repère « joueur ») :
--   X : -24 (gauche du joueur) → +24 (droite), nef de 48
--   Z :   0 (mur d'entrée) → 48 (mur de sortie), axe de progression
--   Y :   0 = plateformes ; fosse à -12 ; naissance de la voûte à 17
--   Roblox est main droite : face à +Z, la gauche du joueur est +X monde.
--   put() convertit repère salle → monde (x_monde = -x_salle, orientations ±X
--   inversées). Les modules asymétriques le long de leur X local (ArchedWall)
--   reçoivent leurs positions via alongWall().
--
-- Écarts assumés vs REF-01 (gameplay) :
--   * rive latérale gauche courte (Z 20–25, banc) au lieu d'une rive continue :
--     une rive continue permettrait de contourner l'énigme ;
--   * pas de garde-corps de rive (fosse récupérable par l'escalier de service).
--
-- Hiérarchie produite :
--   Room01/Architecture/{Shell, Walls, Vault, Pit, Alcove, ExitDoor, Details}
--   Room01/Exterior       (cour visible par les fenêtres, sans accès)
--   Room01/Gallery        (tirages, banc : décor)
--   Room01/Fragments      (éléments photographiables : tag "Photographable")
--   Room01/Gameplay       (spawn, seuil de sortie)
--   Room01/Markers        (caméras de capture ; Legacy = cadrages Gate 01)

local CollectionService = game:GetService("CollectionService")
local Kit = require(script.Parent.Kit)
local MaterialLibrary = require(script.Parent.MaterialLibrary)

local Room01 = {}

-- Cotes (studs). Modifier ici, jamais dans le code de placement.
local D = {
	HalfW = 24,
	T = 3, -- murs latéraux épais : embrasures profondes
	Base = -13,
	Len = 48,
	Spring = 17, -- naissance de la voûte
	VaultR = 24,
	VaultTop = 25, -- épaisseur du bloc de voûte au-dessus de la naissance
	PitZ0 = 20,
	PitZ1 = 36,
	PitFloor = -12,
	Ribs = { 12, 38.5 }, -- arcs doubleaux (centre Z) ; le 2e rapproché : cadre le fond (Gate 01C)
	RibT = 3,
	RibOpening = 40,
	-- grandes baies rectangulaires sous arcs (gauche) : centre Z, largeur ; clé à Spring
	Bays = { { z = 5, w = 8 }, { z = 19.5, w = 9 }, { z = 32, w = 9 } },
	WinSill = 1.6,
	Dado = 1.6, -- soubassement carrelé
	AlcoveZ0 = 18,
	AlcoveZ1 = 38,
	AlcoveSpring = 7,
	AlcoveBack = 37, -- fond intérieur de l'alcôve
	DeckY = 5, -- passerelle surélevée (hors de portée de saut)
	CatwalkW = 5,
	DoorW = 6,
	DoorH = 8.5,
	EntranceDoorW = 6,
	EntranceDoorH = 10,
	SpawnZ = 10,
	SpawnX = -2.5,
	SpawnLook = Vector3.new(5, 3.2, 40), -- regard légèrement en biais (lecture de la profondeur)
	-- Rives latérales (REF-01), rattachées à l'entrée seulement. Elles s'arrêtent à
	-- LedgeZ1 : 13 studs de vide jusqu'à la sortie. Portée de saut MESURÉE en Play
	-- (Gate 01C) : 9,3 à ~11 studs avec élan → 11 studs était franchissable.
	LedgeW = 12,
	LedgeZ1 = 23,
	-- Gate 02E : passage permanent au-dessus de la fosse (viaduc à arc, tablier au niveau
	-- des plateformes), décalé vers le tableau-portail ; la démonstration se concentre
	-- sur la traversée photographique (le fragment escalier reste photographiable)
	PassageX = -5,
	PassageW = 5.6,
}
Room01.Dimensions = D

local DIR = { ["+X"] = -90, ["-X"] = 90, ["-Z"] = 0, ["+Z"] = 180 }
local MIRROR = { ["+X"] = "-X", ["-X"] = "+X", ["-Z"] = "-Z", ["+Z"] = "+Z" }
local function toWorld(x: number, y: number, z: number): Vector3
	return Vector3.new(-x, y, z)
end
Room01.toWorld = toWorld
-- position le long du X local d'un mur latéral (orienté "+X" ou "-X" en repère salle)
local function alongWall(facing: string, z: number, zc: number): number
	return if facing == "+X" then -(z - zc) else (z - zc)
end

local function folder(parent: Instance, name: string): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

function Room01.Build(parent: Instance, origin: CFrame?): Model
	local O = origin or CFrame.identity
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
	room:SetAttribute("BuildVersion", "gate02e-v3")
	room:SetAttribute("Reference", "art/references/REF-01.png")
	room:SetAttribute("Envelope", "48x48, voute 41")
	room:SetAttribute("PitSpan", D.PitZ1 - D.PitZ0)
	room:SetAttribute("CatwalkLength", D.AlcoveZ1 - D.AlcoveZ0)

	local arch = folder(room, "Architecture")
	local shell = folder(arch, "Shell")
	local walls = folder(arch, "Walls")
	local vault = folder(arch, "Vault")
	local pit = folder(arch, "Pit")
	local alcove = folder(arch, "Alcove")
	local exitDoor = folder(arch, "ExitDoor")
	local details = folder(arch, "Details")
	local exterior = folder(room, "Exterior")
	local gallery = folder(room, "Gallery")
	local fragments = folder(room, "Fragments")
	local gameplay = folder(room, "Gameplay")
	local markers = folder(room, "Markers")

	local HW, T, W = D.HalfW, D.T, D.HalfW * 2
	local wallLen = D.Len + 4 -- z -2..50
	local wallZc = D.Len / 2
	local wallH = D.Spring - D.Base

	------------------------------------------------------------------ SHELL
	-- Plateformes : grandes dalles de pierre 4×4, variation de teinte, joints fins.
	local entD = D.PitZ0 - 1 -- 1 stud de bande mosaïque en rive
	local exitD = D.Len - D.PitZ1 - 1
	put(Kit.Floor({ w = W, d = entD, tile = W / 11, jitter = 0.07 }), shell, "FloorEntrance", 0, 0, entD / 2)
	put(Kit.Floor({ w = W, d = exitD, tile = W / 11, jitter = 0.07 }), shell, "FloorExit", 0, 0, D.PitZ1 + 1 + exitD / 2)
	local massH = -1.4 - D.Base
	put(Kit.Wall(W, massH, D.PitZ0, "Concrete"), shell, "MassEntrance", 0, D.Base, D.PitZ0 / 2)
	put(Kit.Wall(W, massH, D.Len - D.PitZ1, "Concrete"), shell, "MassExit", 0, D.Base, (D.PitZ1 + D.Len) / 2)
	put(Kit.Wall(W, 1.0, 1, "StoneBed"), shell, "RimBedEntrance", 0, -1.4, D.PitZ0 - 0.5)
	put(Kit.Wall(W, 1.0, 1, "StoneBed"), shell, "RimBedExit", 0, -1.4, D.PitZ1 + 0.5)
	-- bande de mosaïque vert d'eau sur les deux rives (REF-01)
	put(Kit.MeshNosing(W), details, "RimTileEntrance", 0, -0.45, D.PitZ0 - 0.5)
	put(Kit.MeshNosing(W), details, "RimTileExit", 0, -0.45, D.PitZ1 + 0.5)

	------------------------------------------------------------------ PIT (minérale)
	local pitLen = D.PitZ1 - D.PitZ0
	local pitMid = (D.PitZ0 + D.PitZ1) / 2
	local pitH = -D.PitFloor
	local band = 1.2 -- carrelage en tête de paroi, béton dessous
	put(Kit.Slab(W, 1, pitLen, "Concrete"), pit, "PitFloor", 0, D.PitFloor, pitMid)
	local function lining(name: string, len: number, x: number, z: number, facing: string)
		put(Kit.TileBand(len, pitH - band, 0.2, "Concrete"), pit, name .. "_Concrete", x, D.PitFloor, z, facing)
		put(Kit.TileBand(len, band, 0.2, "TileWater"), pit, name .. "_Tile", x, -band, z, facing)
	end
	lining("LiningEntrance", W, 0, D.PitZ0 + 0.1, "+Z")
	lining("LiningExit", W, 0, D.PitZ1 - 0.1, "-Z")
	lining("LiningLeft", pitLen, -HW + 0.1, pitMid, "+X")
	-- contreforts verticaux (sans aucune prise : sommet sous la bande carrelée)
	for _, x in { -16, -6, 6, 16 } do
		put(Kit.Pilaster(1.6, pitH - band, 0.8, "Concrete"), pit, "Buttress" .. x, x, D.PitFloor, D.PitZ1 - 0.6, "-Z")
	end
	-- tuyauterie technique (décor, sans collision)
	put(Kit.Pipe(pitH - band - 0.3, 0.32), pit, "PipeExitA", -2.4, D.PitFloor, D.PitZ1 - 0.75)
	put(Kit.Pipe(pitH - band - 0.3, 0.32), pit, "PipeExitB", -1.2, D.PitFloor, D.PitZ1 - 0.75)
	put(Kit.Pipe(pitH - band - 0.3, 0.32), pit, "PipeEntrance", -10, D.PitFloor, D.PitZ0 + 0.75)
	-- escalier de service : sortie de fosse sans mort punitive (côté entrée, à gauche)
	local rise, run = 0.75, 1.25
	local steps = math.round(pitH / rise)
	-- part du centre et débouche sur la rive latérale droite (Gate 01C)
	local stairX0 = HW - D.LedgeW - run * steps -- -8 → arrivée à x 12, bord de la rive droite
	put(Kit.Stair(3, rise, run, steps, "Concrete"), pit, "ServiceStair", stairX0, D.PitFloor, D.PitZ0 + 1.7, "+X")

	-- rives latérales (REF-01), rattachées à l'entrée seulement, interrompues à LedgeZ1 :
	-- 13 studs de vide jusqu'à la sortie (portée mesurée ≤ ~11) → infranchissables.
	local lw, lz0, lz1 = D.LedgeW, D.PitZ0, D.LedgeZ1
	local ld = lz1 - lz0
	for _, side in { -1, 1 } do
		local tag = side < 0 and "Left" or "Right"
		local lx = side * (HW - lw / 2)
		local edgeX = side * (HW - lw) -- bord côté fosse
		local inward = side < 0 and "+X" or "-X"
		put(Kit.Wall(lw, pitH - 1.4, ld, "Concrete"), pit, "Ledge" .. tag .. "Mass", lx, D.PitFloor, (lz0 + lz1) / 2)
		put(Kit.Wall(lw, 1, ld, "StoneBed"), pit, "Ledge" .. tag .. "Bed", lx, -1.4, (lz0 + lz1) / 2)
		put(Kit.Floor({ w = lw - 1, d = ld - 1, tile = (lw - 1) / 2, jitter = 0.07 }), pit, "Ledge" .. tag .. "Floor", lx - side * 0.5, 0, lz0 + (ld - 1) / 2)
		put(Kit.MeshNosing(ld), details, "Ledge" .. tag .. "TileSide", edgeX - side * 0.5, -0.45, (lz0 + lz1) / 2, "+X")
		put(Kit.MeshNosing(lw - 1), details, "Ledge" .. tag .. "TileEnd", lx - side * 0.5, -0.45, lz1 - 0.5)
		lining("Ledge" .. tag .. "Side", ld, edgeX + side * 0.1, (lz0 + lz1) / 2, inward)
		lining("Ledge" .. tag .. "End", lw, lx, lz1 + 0.1, "+Z")
	end

	------------------------------------------------------------------ WALLS
	-- Mur gauche : grandes baies RECTANGULAIRES hautes sous grands arcs (Gate 01C).
	-- Arc percé jusqu'à la naissance de voûte ; tympan plein en retrait au-dessus
	-- d'une traverse de pierre ; menuiserie à petits bois dans le rectangle.
	local LX = -HW - T / 2
	local winOpenings = {}
	for _, b in D.Bays do
		table.insert(winOpenings, {
			x = alongWall("+X", b.z, wallZc),
			w = b.w,
			bottom = D.WinSill - D.Base,
			spring = D.Spring - b.w / 2 - D.Base,
		})
	end
	put(Kit.ArchedWall({ length = wallLen, h = wallH, t = T, openings = winOpenings }), walls, "Left_Wall", LX, D.Base, wallZc, "+X")
	for i, b in D.Bays do
		local spring = D.Spring - b.w / 2
		-- menuiserie au nu intérieur du mur : aucun appui de fenêtre praticable
		-- (Gate 01C : les appuis profonds formaient un raccourci vers la sortie)
		put(Kit.WindowGrid(b.w, spring - D.WinSill - 0.5, 5, 6), walls, "Left_Window" .. i, -HW - 0.2, D.WinSill, b.z, "+X")
		put(Kit.Wall(b.w, 0.5, T - 0.4, "StoneWarm"), walls, "Left_Transom" .. i, LX, spring - 0.5, b.z, "+X")
		put(Kit.Tympanum(b.w / 2, 1), walls, "Left_Tympanum" .. i, LX + 0.6, spring, b.z, "+X")
	end

	-- Mur droit : une seule grande baie cintrée profonde (alcôve de la passerelle).
	local RX = HW + T / 2
	local ac = (D.AlcoveZ0 + D.AlcoveZ1) / 2
	local aw = D.AlcoveZ1 - D.AlcoveZ0
	put(
		Kit.ArchedWall({
			length = wallLen,
			h = wallH,
			t = T,
			openings = { { x = alongWall("-X", ac, wallZc), w = aw, bottom = D.PitFloor - D.Base, spring = D.AlcoveSpring - D.Base } },
		}),
		walls, "Right_Wall", RX, D.Base, wallZc, "-X"
	)

	-- Mur d'entrée (porte depuis la salle 00) et vestibule aveugle.
	local fullH = D.Spring + D.VaultTop - D.Base
	put(
		Kit.WallOpening({ w = W + 2 * T, h = fullH, t = 2, ow = D.EntranceDoorW, oh = D.EntranceDoorH, sill = -D.Base }),
		walls, "Entrance_Wall", 0, D.Base, -1, "+Z"
	)
	put(Kit.Wall(D.EntranceDoorW + 4, 1, 6, "StoneFloor"), walls, "Vestibule_Floor", 0, -1, -5)
	put(Kit.Wall(D.EntranceDoorW + 4, D.EntranceDoorH + 1, 2), walls, "Vestibule_End", 0, 0, -9)
	put(Kit.Wall(6, D.EntranceDoorH + 1, 2), walls, "Vestibule_L", -D.EntranceDoorW / 2 - 1, 0, -5, "+X")
	put(Kit.Wall(6, D.EntranceDoorH + 1, 2), walls, "Vestibule_R", D.EntranceDoorW / 2 + 1, 0, -5, "-X")
	put(Kit.Wall(D.EntranceDoorW + 4, 1, 6), walls, "Vestibule_Ceiling", 0, D.EntranceDoorH, -5)

	-- Mur de sortie : porte simple au centre, cadrée par l'arc doubleau.
	local farZ = D.Len + 1
	put(
		Kit.WallOpening({ w = W + 2 * T, h = fullH, t = 2, ow = D.DoorW, oh = D.DoorH, sill = -D.Base }),
		exitDoor, "Far_Wall", 0, D.Base, farZ
	)
	put(Kit.DoorFrame({ ow = D.DoorW, oh = D.DoorH, depth = 2.3, fw = 0.3, finish = "StoneWarm" }), exitDoor, "DoorFrame", 0, 0, farZ)
	-- couloir vers la salle 02, éclairé chaud (lumière de destination)
	local cz0, clen = D.Len + 2, 12
	local ch = D.DoorH + 1.5
	put(Kit.Slab(D.DoorW + 4, 1, clen, "StoneFloor"), exitDoor, "CorridorFloor", 0, 0, cz0 + clen / 2)
	put(Kit.Wall(clen, ch, 2), exitDoor, "CorridorL", -D.DoorW / 2 - 1, 0, cz0 + clen / 2, "+X")
	put(Kit.Wall(clen, ch, 2), exitDoor, "CorridorR", D.DoorW / 2 + 1, 0, cz0 + clen / 2, "-X")
	put(Kit.Wall(D.DoorW + 4, ch + 1, 2), exitDoor, "CorridorEnd", 0, 0, cz0 + clen + 1)
	put(Kit.Wall(D.DoorW + 4, 1, clen), exitDoor, "CorridorCeiling", 0, ch, cz0 + clen / 2)
	local lampPart = Kit.newPart(exitDoor, "CorridorLamp", Vector3.new(1.2, 0.2, 1.2), CFrame.identity, "PaperIvory")
	Kit.decor(lampPart)
	lampPart.Material = Enum.Material.Neon
	lampPart.Color = Color3.fromRGB(255, 226, 196)
	lampPart:PivotTo(O * CFrame.new(toWorld(0, ch - 0.15, cz0 + clen * 0.6)))
	local lamp = Instance.new("PointLight")
	lamp.Color = Color3.fromRGB(255, 206, 160)
	lamp.Brightness = 1.6
	lamp.Range = 16
	lamp.Shadows = true
	lamp.Parent = lampPart

	-- Soubassement carrelé vert d'eau (REF-01) : murs latéraux, entrée, sortie.
	local function dado(name: string, len: number, x: number, z: number, facing: string)
		put(Kit.TileBand(len, D.Dado, 0.2, "TileWater"), details, name, x, 0, z, facing)
	end
	dado("Dado_Left", D.Len, -HW + 0.1, D.Len / 2, "+X")
	dado("Dado_RightS", D.AlcoveZ0, HW - 0.1, D.AlcoveZ0 / 2, "-X")
	dado("Dado_RightN", D.Len - D.AlcoveZ1, HW - 0.1, (D.AlcoveZ1 + D.Len) / 2, "-X")
	local ed, dd = D.EntranceDoorW / 2, D.DoorW / 2 + 0.3
	dado("Dado_EntranceL", HW - ed, -(ed + (HW - ed) / 2), 0.1, "+Z")
	dado("Dado_EntranceR", HW - ed, ed + (HW - ed) / 2, 0.1, "+Z")
	dado("Dado_FarL", HW - dd, -(dd + (HW - dd) / 2), D.Len - 0.1, "-Z")
	dado("Dado_FarR", HW - dd, dd + (HW - dd) / 2, D.Len - 0.1, "-Z")

	------------------------------------------------------------------ FILL (Gate 01C)
	-- fill chaud discret, invisible, sans ombres : simule le rebond absent (pas de GI)
	local fill = folder(arch, "Fill")
	for i, z in { 8, 22, 36 } do
		local p = Instance.new("Part")
		p.Name = "FillLight" .. i
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Transparency = 1
		p.Size = Vector3.new(1, 1, 1)
		p.CFrame = O * CFrame.new(toWorld(0, 26, z))
		local l = Instance.new("PointLight")
		l.Color = Color3.fromRGB(255, 214, 170)
		l.Brightness = 0.5
		l.Range = 40
		l.Shadows = false
		l.Parent = p
		CollectionService:AddTag(p, "LIMI_Fill")
		p.Parent = fill
	end

	------------------------------------------------------------------ VAULT + ARCS DOUBLEAUX
	put(Kit.Vault({ w = W + 2 * T, d = wallLen, r = D.VaultR, top = D.VaultTop }), vault, "BarrelVault", 0, D.Spring, wallZc)
	for i, z in D.Ribs do
		put(Kit.MeshRib(nil, true), vault, "Rib" .. i, 0, 0, z) -- mesh adouci bas (repli CSG si absent)
	end

	------------------------------------------------------------------ ALCOVE (passerelle)
	local ax0 = HW + T -- 27
	local adepth = D.AlcoveBack - ax0
	local acx = (ax0 + D.AlcoveBack) / 2
	put(Kit.Slab(D.AlcoveBack - HW, 1, aw, "Concrete"), alcove, "Floor", (HW + D.AlcoveBack) / 2, D.PitFloor, ac)
	put(Kit.Wall(aw + 4, D.Spring + 1 - D.Base, 2), alcove, "Back", D.AlcoveBack + 1, D.Base, ac, "-X")
	put(Kit.Wall(adepth + 2, D.Spring + 1 - D.Base, 2), alcove, "EndS", acx + 1, D.Base, D.AlcoveZ0 - 1, "+Z")
	put(Kit.Wall(adepth + 2, D.Spring + 1 - D.Base, 2), alcove, "EndN", acx + 1, D.Base, D.AlcoveZ1 + 1, "-Z")
	put(Kit.Wall(adepth + 2, 1, aw + 4), alcove, "Ceiling", acx + 1, D.Spring, ac)
	put(Kit.TileBand(aw, band, 0.2, "TileWater"), alcove, "BackTile", D.AlcoveBack - 0.1, -band, ac, "-X")
	put(Kit.TileBand(aw, pitH - band, 0.2, "Concrete"), alcove, "BackConcrete", D.AlcoveBack - 0.1, D.PitFloor, ac, "-X")
	for i, z in { D.AlcoveZ0 + 1.2, D.AlcoveZ1 - 1.2 } do
		-- niveau bas de l'alcôve uniquement : ne traverse pas le tablier
		put(Kit.Pipe(D.DeckY - 1.6 - D.PitFloor, 0.4), alcove, "Pipe" .. i, D.AlcoveBack - 0.6, D.PitFloor, z)
	end
	for i, z in { ac - 5, ac + 5 } do
		put(Kit.WallLamp(2.4), alcove, "Lamp" .. i, D.AlcoveBack, D.DeckY + 7, z, "-X")
	end

	------------------------------------------------------------------ GALLERY
	-- deux GRANDS cadres de part et d'autre de la sortie (PHOTO-SYSTEM-DEMO) :
	-- gauche = futur tableau-portail (environnement), droite = tirage ordinaire.
	local portalFrame = put(Kit.PhotoPrint(6, 7.5, MaterialLibrary.Prints.Courtyard or MaterialLibrary.Prints.Arcade), gallery, "Frame_PortalCandidate", -10.5, 2.2, D.Len, "-Z")
	-- Gate 02 : cible portail du PhotoSystem (l'image du tableau = vue réelle de la destination)
	local portalImage = portalFrame:FindFirstChild("Image") :: BasePart
	CollectionService:AddTag(portalImage, "PhotoPortalTarget")
	portalImage:SetAttribute("DestinationId", "Courtyard01")
	portalImage.CanQuery = true -- l'occultation se mesure par raycast sur l'image
	put(Kit.PhotoPrint(6, 7.5, MaterialLibrary.Prints.Sphere), gallery, "Frame_Plain", 10.5, 2.2, D.Len, "-Z")
	put(Kit.PlanterWithPlant(), gallery, "Planter", -D.HalfW + D.LedgeW - 2.4, 0, D.PitZ0 + 0.4)
	put(Kit.Bench(4), gallery, "Bench", -HW + 4, 0, D.PitZ0 + 1.3)

	------------------------------------------------------------------ PASSAGE (Gate 02E)
	-- Viaduc : un arc plein cintre surbaissé en béton (matériau de la fosse) porte un
	-- tablier dallé posé exactement au niveau des plateformes (Y 0, aucune marche),
	-- rives en mosaïque d'eau comme le bord de la fosse, garde-corps de l'escalier.
	do
		local passage = folder(arch, "Passage")
		local px, pw = D.PassageX, D.PassageW
		local archH = -0.6 - D.PitFloor
		put(Kit.Arch({ w = pitLen, h = archH, t = pw - 0.2, ow = pitLen - 3.6, spring = archH - (pitLen - 3.6) / 2 - 1.6, finish = "Concrete" }),
			passage, "Viaduct", px, D.PitFloor, pitMid, "+X")
		put(Kit.Floor({ w = pw, d = pitLen, tile = pw / 3, jitter = 0.07 }), passage, "Deck", px, 0, pitMid)
		for side = -1, 1, 2 do
			local ex = px + side * (pw / 2 + 0.1)
			put(Kit.TileBand(pitLen, 1.2, 0.2, "TileWater"), passage, "Fascia" .. (if side < 0 then "L" else "R"), ex, -1.2, pitMid, if side < 0 then "-X" else "+X")
			put(Kit.Railing({ length = pitLen - 0.4, height = 3.2, every = 4 }), passage, "Railing" .. (if side < 0 then "L" else "R"), px + side * (pw / 2 - 0.25), 0, pitMid, "+X")
		end
	end

	------------------------------------------------------------------ EXTERIOR (cour, sans accès)
	put(Kit.Slab(100, 1, 160, "StoneFloor"), exterior, "Ground", -HW - T - 50, -0.2, 24)
	local arcade = {}
	for i = 0, 8 do
		table.insert(arcade, { x = -44 + i * 11, w = 6, bottom = 0, spring = 9 })
	end
	put(Kit.ArchedWall({ length = 100, h = 24, t = 3, openings = arcade }), exterior, "Facade", -78, -0.2, 24, "+X")
	put(Kit.Wall(3, 24, 90), exterior, "FacadeBack", -86, -0.2, 24)

	------------------------------------------------------------------ FRAGMENTS
	-- escalier à palier (Gate 01C) : 4 marches, palier, 4 marches ; 20 × 5, palier à +3
	local bridgeX = D.AlcoveBack - (D.CatwalkW / 2 + 0.15)
	local catwalk = Kit.StepBridge({ length = aw, width = D.CatwalkW, steps = 4, rise = 0.75, run = 1.25 })
	put(catwalk, fragments, "Fragment_Stair", bridgeX, D.DeckY, ac)
	for i, z in { D.AlcoveZ0 + 0.6, D.AlcoveZ1 - 0.6 } do
		put(Kit.Wall(D.CatwalkW, 1, 1.2, "StoneWarm"), alcove, "Corbel" .. i, bridgeX, D.DeckY - 0.75, z)
	end
	catwalk:SetAttribute("FragmentId", "R01_Stair")
	catwalk:SetAttribute("FragmentRole", "Source")
	catwalk:SetAttribute("SpanRequired", pitLen)
	catwalk:SetAttribute("OverlapPerSide", (aw - pitLen) / 2)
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
	do -- orientation du regard initial (repère salle → monde)
		local p = toWorld(D.SpawnX, 0.1, D.SpawnZ)
		local l = toWorld(D.SpawnLook.X, 0.1, D.SpawnLook.Z)
		spawn.CFrame = O * CFrame.lookAt(p, l)
	end
	spawn.Parent = gameplay
	local exitT = Instance.new("Part")
	exitT.Name = "ExitThreshold"
	exitT.Size = Vector3.new(D.DoorW, D.DoorH, 2)
	exitT.Anchored, exitT.CanCollide, exitT.CanQuery, exitT.Transparency = true, false, false, 1
	exitT.CFrame = O * CFrame.new(0, D.DoorH / 2, cz0 + 2)
	exitT:SetAttribute("LeadsTo", "Room02")
	CollectionService:AddTag(exitT, "RoomExit")
	exitT.Parent = gameplay

	------------------------------------------------------------------ MARKERS
	local eye = 4.25 -- hauteur d'œil mesurée en Play (R15, LockFirstPerson)
	local function mark(parentF: Instance, name: string, from: Vector3, to: Vector3)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = Vector3.new(0.4, 0.4, 0.4)
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
		p.Transparency = 1
		local a, b = toWorld(from.X, from.Y, from.Z), toWorld(to.X, to.Y, to.Z)
		p.CFrame = O * CFrame.lookAt(a, b)
		p:SetAttribute("LookAt", (O * CFrame.new(b)).Position)
		p.Parent = parentF
	end
	local V = Vector3.new
	mark(markers, "Cam_REF01B", V(0, eye, D.SpawnZ), V(0, eye - 1.35, 40)) -- cadrage REF-01 (Gate 01B)
	mark(markers, "Cam_REF01C", V(D.SpawnX, eye, D.SpawnZ), D.SpawnLook) -- = regard du spawn, en biais (Gate 01C)
	mark(markers, "Cam_Stair", V(-8, eye, 14), V(34, 7, 28))
	mark(markers, "Cam_Catwalk2", V(-10, eye, 15), V(34, 6, 28))
	mark(markers, "Cam_Materials", V(-15, eye, 9), V(-24.5, 0.8, 15))
	mark(markers, "Cam_Exit2", V(0, eye, 39), V(0, 4.5, 52))
	mark(markers, "Cam_Reverse2", V(6, eye, 46), V(-2, 6, 4))
	mark(markers, "Cam_Pit2", V(12, D.PitFloor + eye, 33), V(-12, -5, 21))
	-- cadrages Gate 01 conservés à l'identique pour les comparatifs avant/après
	local legacy = folder(markers, "Legacy")
	mark(legacy, "Cam_REF01", V(-2.5, eye, 3.5), V(4, 3.2, 40))
	mark(legacy, "Cam_Edge", V(0, eye, 17.5), V(14, 0.5, 30))
	mark(legacy, "Cam_Catwalk", V(-14, eye, 12), V(28, 1, 28))
	mark(legacy, "Cam_Exit", V(4, eye, 40), V(0, 6, 72))
	mark(legacy, "Cam_Pit", V(14, D.PitFloor + eye, 33), V(-10, -5, 21))

	room.WorldPivot = O
	room.Parent = parent
	return room
end

return Room01
