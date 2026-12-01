--!strict
-- LIMI — Kit architecture v0 (Gate 01).
--
-- Générateurs paramétriques déterministes. Chaque fonction construit un module
-- à l'origine puis le renvoie ; l'appelant le place avec :PivotTo(cf).
--
-- CONVENTIONS (valables pour tout le kit)
--  * Unité : stud. Grille de conception : 4 studs (demi-pas 2, détail 0.25).
--  * Repère local : X = largeur, Y = haut, Z = profondeur. La FACE AVANT d'un
--    module regarde -Z local (LookVector), comme une CFrame Roblox.
--  * Pivot = centre BAS de la boîte englobante, sauf :
--      - sols / passerelle : pivot = centre du plan de marche (dessus) ;
--      - plafond : pivot = centre du plan de sous-face ;
--      - escalier : pivot = centre bas du nez de la première marche, l'escalier
--        monte vers l'avant (-Z) ;
--      - vantail de porte : pivot = axe des paumelles, en bas.
--  * Tout est Anchored, CanTouch=false. Collisions simples (Box) sauf arches
--    franchissables (PreciseConvexDecomposition).
--  * Attribut "KitModule" sur la racine de chaque module.

local Palette = require(script.Parent.Palette)
local MeshLibrary = require(script.Parent.MeshLibrary)

local Kit = {}

local V3 = Vector3.new
local CF = CFrame.new

local function newPart(parent: Instance?, name: string, size: Vector3, cf: CFrame, finish: string): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cf
	Palette.apply(p, finish)
	p.Parent = parent
	return p
end
Kit.newPart = newPart

local function rootModel(name: string, kind: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m:SetAttribute("KitModule", kind)
	m.WorldPivot = CFrame.identity
	return m
end

-- Part dont le pivot est le centre bas.
local function basePart(name: string, kind: string, size: Vector3, finish: string): Part
	local p = newPart(nil, name, size, CF(0, size.Y / 2, 0), finish)
	p.PivotOffset = CF(0, -size.Y / 2, 0)
	p:SetAttribute("KitModule", kind)
	return p
end

local function decor(p: BasePart)
	p.CanCollide = false
	p.CanQuery = false
	p.CastShadow = true
end
Kit.decor = decor

-- Cylindre dont l'axe est Z local (pour les intrados d'arc).
local function zCylinder(name: string, radius: number, depth: number, center: Vector3): Part
	local c = Instance.new("Part")
	c.Name = name
	c.Shape = Enum.PartType.Cylinder
	c.Anchored = true
	c.Size = V3(depth, radius * 2, radius * 2)
	c.CFrame = CF(center) * CFrame.Angles(0, math.rad(90), 0)
	return c
end

local function subtract(base: Part, cutters: { BasePart }, finish: string, fidelity: Enum.CollisionFidelity): UnionOperation
	-- L'API CSG exige des pièces liées au DataModel : conteneur temporaire.
	local tmp = Instance.new("Folder")
	tmp.Name = "_LIMI_CSG"
	tmp.Parent = workspace
	base.Parent = tmp
	for _, c in cutters do
		c.Parent = tmp
	end
	local ok, result = pcall(function()
		return base:SubtractAsync(cutters, fidelity, Enum.RenderFidelity.Precise)
	end)
	assert(ok and result, "Kit: échec CSG " .. base.Name .. " " .. tostring(result))
	local u = result :: UnionOperation
	u.Name = base.Name
	u.Anchored = true
	u.CanTouch = false
	u.UsePartColor = true
	Palette.apply(u, finish)
	u.Parent = nil
	tmp:Destroy()
	return u
end

---------------------------------------------------------------------------
-- 1. Mur plein
function Kit.Wall(w: number, h: number, t: number, finish: string?): Part
	return basePart("Wall", "Wall", V3(w, h, t), finish or "Plaster")
end

---------------------------------------------------------------------------
-- 2. Mur avec ouverture rectangulaire (porte, baie, fenêtre).
-- ow/oh : taille de l'ouverture ; ox : décalage X du centre ; sill : allège.
type OpeningSpec = { w: number, h: number, t: number, ow: number, oh: number, ox: number?, sill: number?, finish: string? }
function Kit.WallOpening(s: OpeningSpec): Model
	local m = rootModel("WallOpening", "WallOpening")
	local finish = s.finish or "Plaster"
	local ox, sill = s.ox or 0, s.sill or 0
	local x0, x1 = ox - s.ow / 2, ox + s.ow / 2
	local left = x0 + s.w / 2
	local right = s.w / 2 - x1
	if left > 0.01 then
		newPart(m, "JambL", V3(left, s.h, s.t), CF(-s.w / 2 + left / 2, s.h / 2, 0), finish)
	end
	if right > 0.01 then
		newPart(m, "JambR", V3(right, s.h, s.t), CF(s.w / 2 - right / 2, s.h / 2, 0), finish)
	end
	local top = s.h - (sill + s.oh)
	if top > 0.01 then
		newPart(m, "Lintel", V3(s.ow, top, s.t), CF(ox, s.h - top / 2, 0), finish)
	end
	if sill > 0.01 then
		newPart(m, "Sill", V3(s.ow, sill, s.t), CF(ox, sill / 2, 0), finish)
	end
	return m
end

---------------------------------------------------------------------------
-- 3. Pilier / pilastre
function Kit.Pilaster(w: number, h: number, d: number, finish: string?): Part
	return basePart("Pilaster", "Pilaster", V3(w, h, d), finish or "Plaster")
end

---------------------------------------------------------------------------
-- 4. Arche en plein cintre (franchissable). w × h × t, ouverture ow,
-- naissance de l'arc à `spring`. Profondeur t = arche « profonde ».
type ArchSpec = { w: number, h: number, t: number, ow: number, spring: number, finish: string? }
function Kit.Arch(s: ArchSpec): Model
	local m = rootModel("Arch", "Arch")
	local finish = s.finish or "Plaster"
	local jw = (s.w - s.ow) / 2
	newPart(m, "JambL", V3(jw, s.h, s.t), CF(-s.w / 2 + jw / 2, s.h / 2, 0), finish)
	newPart(m, "JambR", V3(jw, s.h, s.t), CF(s.w / 2 - jw / 2, s.h / 2, 0), finish)
	local headH = s.h - s.spring
	local head = newPart(nil, "Head", V3(s.ow, headH, s.t), CF(0, s.spring + headH / 2, 0), finish)
	local cut = zCylinder("Intrados", s.ow / 2, s.t + 0.5, V3(0, s.spring, 0))
	local u = subtract(head, { cut }, finish, Enum.CollisionFidelity.PreciseConvexDecomposition)
	u.Parent = m
	return m
end

---------------------------------------------------------------------------
-- 4b. Panneau de mur avec niche cintrée (cimaise des tirages).
type NicheSpec = { w: number, h: number, t: number, nw: number, nh: number, nd: number, sill: number, finish: string? }
function Kit.ArchNiche(s: NicheSpec): UnionOperation
	local finish = s.finish or "Plaster"
	local panel = newPart(nil, "NichePanel", V3(s.w, s.h, s.t), CF(0, s.h / 2, 0), finish)
	local r = s.nw / 2
	local rectH = s.nh - r
	local zc = -s.t / 2 + s.nd / 2 - 0.05
	local box = Instance.new("Part")
	box.Anchored = true
	box.Size = V3(s.nw, rectH, s.nd + 0.1)
	box.CFrame = CF(0, s.sill + rectH / 2, zc)
	local cyl = zCylinder("Cintre", r, s.nd + 0.1, V3(0, s.sill + rectH, zc))
	local u = subtract(panel, { box, cyl }, finish, Enum.CollisionFidelity.Box)
	u.PivotOffset = u.CFrame:Inverse() * CFrame.identity
	u:SetAttribute("KitModule", "ArchNiche")
	return u
end

---------------------------------------------------------------------------
-- 5. Dalle / sol calepiné. Pivot = centre du plan de marche.
type FloorSpec = { w: number, d: number, tile: number, gap: number?, thick: number?, depth: number?, finish: string?, joint: string?, jitter: number? }
function Kit.Floor(s: FloorSpec): Model
	local m = rootModel("Floor", "Floor")
	local gap = s.gap or 0.04
	local thick = s.thick or 0.4
	local depth = s.depth or 1
	-- support (sa teinte forme les joints)
	newPart(m, "Bed", V3(s.w, depth, s.d), CF(0, -thick - depth / 2, 0), s.joint or "StoneBed")
	local nx = math.max(1, math.round(s.w / s.tile))
	local nz = math.max(1, math.round(s.d / s.tile))
	local tx, tz = s.w / nx, s.d / nz
	local tiles = Instance.new("Folder")
	tiles.Name = "Tiles"
	tiles.Parent = m
	for i = 0, nx - 1 do
		for j = 0, nz - 1 do
			local t = newPart(
				tiles,
				string.format("T_%02d_%02d", i, j),
				V3(tx - gap, thick, tz - gap),
				CF(-s.w / 2 + tx * (i + 0.5), -thick / 2, -s.d / 2 + tz * (j + 0.5)),
				s.finish or "StoneFloor"
			)
			-- variation de teinte déterministe d'une dalle à l'autre (pierre naturelle)
			if s.jitter then
				local v = s.jitter * (((i * 73 + j * 151 + 7) % 17) / 16)
				-- les dalles plus sombres sont aussi un peu plus chaudes
				t.Color = Color3.new(t.Color.R * (1 - v * 0.6), t.Color.G * (1 - v * 0.85), t.Color.B * (1 - v))
			end
		end
	end
	return m
end

-- 5b. Dalle simple (plancher technique, fond de fosse…). Pivot = dessus.
function Kit.Slab(w: number, t: number, d: number, finish: string?): Part
	local p = newPart(nil, "Slab", V3(w, t, d), CF(0, -t / 2, 0), finish or "StoneWarm")
	p.PivotOffset = CF(0, t / 2, 0)
	p:SetAttribute("KitModule", "Slab")
	return p
end

---------------------------------------------------------------------------
-- 6. Plafond à poutres. Pivot = plan de sous-face de la dalle.
-- beams : positions Z locales des poutres (liste explicite, déterministe).
type CeilingSpec = { w: number, d: number, t: number, beams: { number }?, beamW: number?, beamH: number?, finish: string? }
function Kit.Ceiling(s: CeilingSpec): Model
	local m = rootModel("Ceiling", "Ceiling")
	local finish = s.finish or "Plaster"
	newPart(m, "Slab", V3(s.w, s.t, s.d), CF(0, s.t / 2, 0), finish)
	local bw, bh = s.beamW or 2, s.beamH or 1.5
	for i, z in s.beams or {} do
		newPart(m, "Beam" .. i, V3(s.w, bh, bw), CF(0, -bh / 2, z), finish)
	end
	return m
end

---------------------------------------------------------------------------
-- 7. Encadrement de porte + vantail.
type FrameSpec = { ow: number, oh: number, depth: number, fw: number?, finish: string? }
function Kit.DoorFrame(s: FrameSpec): Model
	local m = rootModel("DoorFrame", "DoorFrame")
	local fw = s.fw or 0.35
	local f = s.finish or "Graphite"
	newPart(m, "JambL", V3(fw, s.oh + fw, s.depth), CF(-s.ow / 2 - fw / 2, (s.oh + fw) / 2, 0), f)
	newPart(m, "JambR", V3(fw, s.oh + fw, s.depth), CF(s.ow / 2 + fw / 2, (s.oh + fw) / 2, 0), f)
	newPart(m, "Head", V3(s.ow, fw, s.depth), CF(0, s.oh + fw / 2, 0), f)
	return m
end

-- Vantail fermé, largeur ow vers +X. Pivot = paumelles (bord -X), en bas :
-- l'ouvrir = tourner son pivot autour de Y.
function Kit.DoorLeaf(ow: number, oh: number, t: number, finish: string?): Part
	local p = newPart(nil, "DoorLeaf", V3(ow, oh, t), CF(ow / 2, oh / 2, 0), finish or "Graphite")
	p.PivotOffset = CF(-ow / 2, -oh / 2, 0)
	p:SetAttribute("KitModule", "DoorLeaf")
	return p
end

---------------------------------------------------------------------------
-- 8. Marche et volée. La volée monte vers -Z local.
function Kit.Step(w: number, rise: number, run: number, finish: string?): Part
	return basePart("Step", "Step", V3(w, rise, run), finish or "StoneWarm")
end

function Kit.Stair(w: number, rise: number, run: number, count: number, finish: string?): Model
	local m = rootModel("Stair", "Stair")
	for i = 1, count do
		-- chaque marche est pleine jusqu'au sol (collisions propres, pas de vide)
		local h = rise * i
		newPart(m, string.format("Step%02d", i), V3(w, h, run), CF(0, h / 2, -run * (i - 0.5)), finish or "StoneWarm")
	end
	return m
end

---------------------------------------------------------------------------
-- 9. Garde-corps fin (montants plats + main courante), le long de X local.
type RailSpec = { length: number, height: number?, every: number?, finish: string? }
function Kit.Railing(s: RailSpec): Model
	local m = rootModel("Railing", "Railing")
	local h = s.height or 3.2
	local f = s.finish or "MetalBrushed"
	local n = math.max(1, math.round(s.length / (s.every or 4)))
	local step = s.length / n
	for i = 0, n do
		newPart(m, "Post" .. i, V3(0.15, h - 0.15, 0.4), CF(-s.length / 2 + step * i, (h - 0.15) / 2, 0), f)
	end
	newPart(m, "HandRail", V3(s.length + 0.15, 0.15, 0.5), CF(0, h - 0.075, 0), f)
	local mid = newPart(m, "MidRail", V3(s.length, 0.1, 0.1), CF(0, h * 0.45, 0), f)
	decor(mid)
	return m
end

---------------------------------------------------------------------------
-- 10. Passerelle d'entretien. Longueur le long de Z local, pivot = dessus du tablier.
type CatwalkSpec = { length: number, width: number, deck: number?, railHeight: number? }
function Kit.Catwalk(s: CatwalkSpec): Model
	local m = rootModel("Catwalk", "Catwalk")
	local deck = s.deck or 0.5
	newPart(m, "Deck", V3(s.width - 0.3, deck, s.length), CF(0, -deck / 2, 0), "StoneWarm")
	newPart(m, "StringerL", V3(0.15, deck + 0.35, s.length), CF(-s.width / 2 + 0.075, -(deck + 0.35) / 2 + 0.05, 0), "Graphite")
	newPart(m, "StringerR", V3(0.15, deck + 0.35, s.length), CF(s.width / 2 - 0.075, -(deck + 0.35) / 2 + 0.05, 0), "Graphite")
	for _, side in { -1, 1 } do
		local r = Kit.Railing({ length = s.length - 0.4, height = s.railHeight or 3.2, every = 4 })
		r.Name = side < 0 and "RailL" or "RailR"
		r:PivotTo(CF(side * (s.width / 2 - 0.15), 0, 0) * CFrame.Angles(0, math.rad(90), 0))
		r.Parent = m
	end
	m.PrimaryPart = m:FindFirstChild("Deck") :: BasePart
	m.PrimaryPart.PivotOffset = m.PrimaryPart.CFrame:Inverse() * CFrame.identity -- pivot = dessus du tablier
	return m
end

---------------------------------------------------------------------------
-- 11. Bande de carrelage (plinthe / soubassement / habillage de fosse).
function Kit.TileBand(length: number, height: number, t: number?, finish: string?): Part
	return basePart("TileBand", "TileBand", V3(length, height, t or 0.2), finish or "TileWater")
end

---------------------------------------------------------------------------
-- 12. Vitrage fixe à meneaux (baie). Pivot centre bas.
function Kit.Glazing(w: number, h: number, every: number?): Model
	local m = rootModel("Glazing", "Glazing")
	local pane = newPart(m, "Pane", V3(w, h, 0.1), CF(0, h / 2, 0), "Glass")
	pane.CastShadow = false
	local n = math.max(1, math.round(w / (every or 4)))
	for i = 0, n do
		newPart(m, "Mullion" .. i, V3(0.2, h, 0.3), CF(-w / 2 + w / n * i, h / 2, 0), "MetalBrushed")
	end
	newPart(m, "Transom", V3(w, 0.2, 0.3), CF(0, h - 0.1, 0), "MetalBrushed")
	newPart(m, "Bottom", V3(w, 0.2, 0.3), CF(0, 0.1, 0), "MetalBrushed")
	return m
end

-- 12b. Meneaux de fenêtre haute (sans vitre : la lumière passe sans artefact).
function Kit.WindowMullions(ow: number, oh: number, count: number): Model
	local m = rootModel("Window", "Window")
	for i = 1, count do
		local x = -ow / 2 + ow / (count + 1) * i
		decor(newPart(m, "Mullion" .. i, V3(0.25, oh, 0.25), CF(x, oh / 2, 0), "MetalBrushed"))
	end
	return m
end

---------------------------------------------------------------------------
-- 13. Tirage encadré (cadre graphite, passe-partout, aplat). Pivot = centre bas du dos.
-- variant : nil = cadre vide (passe-partout seul).
function Kit.Print(w: number, h: number, variant: string?): Model
	local m = rootModel("Print", "Print")
	local fd = 0.12
	local frame = newPart(m, "Frame", V3(w, h, fd), CF(0, h / 2, -fd / 2), "Graphite")
	local mat = newPart(m, "Mat", V3(w - 0.25, h - 0.25, 0.02), CF(0, h / 2, -fd - 0.01), "PaperIvory")
	decor(frame)
	decor(mat)
	if variant then
		local img = newPart(m, "Image", V3(w * 0.55, h * 0.5, 0.02), CF(0, h * 0.54, -fd - 0.03), variant)
		decor(img)
	end
	return m
end

---------------------------------------------------------------------------
-- GATE 01B — modules ajoutés pour atteindre REF-01
---------------------------------------------------------------------------

-- 14. Mur percé de baies cintrées traversantes (une seule CSG).
-- openings : { x = centre le long de X local, w = largeur, bottom = bas de la
-- baie depuis le pied du mur, spring = naissance de l'arc depuis le pied }.
type ArchedOpening = { x: number, w: number, bottom: number, spring: number }
type ArchedWallSpec = { length: number, h: number, t: number, openings: { ArchedOpening }, finish: string? }
function Kit.ArchedWall(s: ArchedWallSpec): UnionOperation
	local finish = s.finish or "Plaster"
	local wall = newPart(nil, "ArchedWall", V3(s.length, s.h, s.t), CF(0, s.h / 2, 0), finish)
	local cutters = {}
	for i, o in s.openings do
		local rectH = o.spring - o.bottom
		local b = Instance.new("Part")
		b.Anchored = true
		b.Size = V3(o.w, rectH, s.t + 1)
		b.CFrame = CF(o.x, o.bottom + rectH / 2, 0)
		table.insert(cutters, b)
		table.insert(cutters, zCylinder("Arc" .. i, o.w / 2, s.t + 1, V3(o.x, o.spring, 0)))
	end
	local u = subtract(wall, cutters, finish, Enum.CollisionFidelity.PreciseConvexDecomposition)
	u.PivotOffset = u.CFrame:Inverse() * CFrame.identity
	u:SetAttribute("KitModule", "ArchedWall")
	return u
end

-- 15. Voûte en berceau (axe Z local). Pivot = centre de la ligne de naissance.
-- Hors d'atteinte du joueur : pas de collision.
type VaultSpec = { w: number, d: number, r: number, top: number, finish: string? }
function Kit.Vault(s: VaultSpec): UnionOperation
	local finish = s.finish or "Plaster"
	local block = newPart(nil, "Vault", V3(s.w, s.top, s.d), CF(0, s.top / 2, 0), finish)
	local cyl = zCylinder("Intrados", s.r, s.d + 1, V3(0, 0, 0))
	local u = subtract(block, { cyl }, finish, Enum.CollisionFidelity.Box)
	u.CanCollide = false
	u.CanQuery = false -- sa boîte de collision fausserait raycasts et futures captures
	u.PivotOffset = u.CFrame:Inverse() * CFrame.identity
	u:SetAttribute("KitModule", "Vault")
	return u
end

-- 16. Menuiserie vitrée à petits bois (grille + vitre), posée dans l'épaisseur
-- d'une baie : les barres qui dépassent de l'arc disparaissent dans le mur.
function Kit.WindowGrid(w: number, h: number, cols: number, rows: number): Model
	local m = rootModel("WindowGrid", "WindowGrid")
	local pane = newPart(m, "Pane", V3(w, h, 0.06), CF(0, h / 2, 0), "Glass")
	pane.CastShadow = false
	pane.CanCollide = true
	local bar = 0.11
	for i = 0, cols do
		decor(newPart(m, "V" .. i, V3(bar, h, 0.3), CF(-w / 2 + w / cols * i, h / 2, 0), "MetalBrushed"))
	end
	for j = 0, rows do
		decor(newPart(m, "H" .. j, V3(w, bar, 0.3), CF(0, h / rows * j, 0), "MetalBrushed"))
	end
	return m
end

-- 17. Banc minéral (deux appuis + assise).
function Kit.Bench(length: number, finish: string?): Model
	local m = rootModel("Bench", "Bench")
	local f = finish or "StoneWarm"
	local h, d = 1.5, 1.8
	newPart(m, "Seat", V3(length, 0.4, d), CF(0, h - 0.2, 0), f)
	for _, sx in { -1, 1 } do
		newPart(m, "Leg", V3(0.5, h - 0.4, d - 0.2), CF(sx * (length / 2 - 0.6), (h - 0.4) / 2, 0), f)
	end
	return m
end

-- 18. Tuyauterie technique verticale (décor, sans collision). Pivot = pied.
function Kit.Pipe(length: number, radius: number, finish: string?): Model
	local m = rootModel("Pipe", "Pipe")
	local f = finish or "MetalBrushed"
	local function ring(name: string, y: number, r: number, hgt: number)
		local p = newPart(m, name, V3(hgt, r * 2, r * 2), CF(0, y, 0) * CFrame.Angles(0, 0, math.rad(90)), f)
		p.Shape = Enum.PartType.Cylinder
		decor(p)
	end
	ring("Body", length / 2, radius, length)
	local n = math.max(1, math.floor(length / 6))
	for i = 1, n do
		ring("Collar" .. i, length / (n + 1) * i, radius * 1.25, 0.25)
	end
	return m
end

-- 19. Applique linéaire (lumière d'entretien chaude, discrète). Pivot = centre bas du dos.
function Kit.WallLamp(length: number): Model
	local m = rootModel("WallLamp", "WallLamp")
	local body = newPart(m, "Body", V3(length, 0.25, 0.5), CF(0, 0.125, -0.25), "MetalBrushed")
	decor(body)
	local light = Instance.new("SurfaceLight")
	light.Face = Enum.NormalId.Bottom
	light.Color = Color3.fromRGB(255, 214, 170)
	light.Brightness = 1.2
	light.Range = 12
	light.Angle = 120
	light.Shadows = true
	light.Parent = body
	return m
end

-- 20. Tirage photographique encadré (image originale). Pivot = centre bas du dos.
function Kit.PhotoPrint(w: number, h: number, image: string): Model
	local m = rootModel("PhotoPrint", "PhotoPrint")
	local fd = 0.12
	local frame = newPart(m, "Frame", V3(w, h, fd), CF(0, h / 2, -fd / 2), "Graphite")
	local mat = newPart(m, "Mat", V3(w - 0.16, h - 0.16, 0.02), CF(0, h / 2, -fd - 0.01), "PaperIvory")
	-- ratio des rendus 4:5 (640×800), légèrement remonté dans le passe-partout
	local iw = math.min(w * 0.7, (h * 0.72) / 1.25)
	local img = newPart(m, "Image", V3(iw, iw * 1.25, 0.02), CF(0, h / 2 + h * 0.03, -fd - 0.03), "PaperIvory")
	local decal = Instance.new("Decal")
	decal.Texture = image
	decal.Face = Enum.NormalId.Front
	decal.Parent = img
	for _, p in { frame, mat, img } do
		decor(p)
	end
	return m
end

-- 21. Passerelle d'entretien ouverte (Gate 01B) : tablier métal, garde-corps
-- d'un seul côté, consoles côté mur. Longueur le long de Z local ;
-- pivot = dessus du tablier ; railSide = +1 / -1 (X local) ; consoles à l'opposé.
type OpenCatwalkSpec = { length: number, width: number, railSide: number, railHeight: number? }
function Kit.OpenCatwalk(s: OpenCatwalkSpec): Model
	local m = rootModel("Catwalk", "Catwalk")
	local deck = 0.35
	newPart(m, "Deck", V3(s.width - 0.3, deck, s.length), CF(0, -deck / 2, 0), "MetalBrushed")
	for _, side in { -1, 1 } do
		newPart(m, side < 0 and "StringerL" or "StringerR", V3(0.15, 0.7, s.length), CF(side * (s.width / 2 - 0.075), -0.3, 0), "MetalBrushed")
	end
	local r = Kit.Railing({ length = s.length - 0.2, height = s.railHeight or 3.2, every = 4 })
	r.Name = "Rail"
	r:PivotTo(CF(s.railSide * (s.width / 2 - 0.1), 0, 0) * CFrame.Angles(0, math.rad(90), 0))
	r.Parent = m
	-- consoles triangulées côté mur (font partie du fragment photographié)
	local wallX = -s.railSide * (s.width / 2 + 0.15) -- plan du mur porteur
	local n = math.max(2, math.round(s.length / 5))
	for i = 0, n do
		local z = -s.length / 2 + 0.6 + (s.length - 1.2) / n * i
		local a = V3(wallX, -2.8, z) -- ancrage bas dans le mur
		local b = V3(wallX + s.railSide * s.width * 0.6, -deck, z) -- sous le tablier
		local strut = newPart(m, "Bracket" .. i, V3(0.2, 0.25, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), "MetalBrushed")
		decor(strut)
		local arm = newPart(m, "Arm" .. i, V3(s.width * 0.7, 0.25, 0.2), CF(wallX + s.railSide * s.width * 0.35, -deck - 0.125, z), "MetalBrushed")
		decor(arm)
	end
	m.PrimaryPart = m:FindFirstChild("Deck") :: BasePart
	m.PrimaryPart.PivotOffset = m.PrimaryPart.CFrame:Inverse() * CFrame.identity -- pivot = dessus du tablier
	return m
end

---------------------------------------------------------------------------
-- 22. Meshes adoucis (Blender). Repli sur primitives/CSG si gabarit absent.

local function meshBase(name: string, size: Vector3, finish: string): MeshPart?
	local m = MeshLibrary.Get(name)
	if not m then
		return nil
	end
	m.Size = size
	m.CFrame = CF(0, size.Y / 2, 0)
	m.PivotOffset = CF(0, -size.Y / 2, 0)
	m.Anchored = true
	m.CanTouch = false
	Palette.apply(m, finish)
	m:SetAttribute("KitModule", name)
	return m
end

-- Arc doubleau à arêtes adoucies (48 × 41 × 3, ouverture 40).
-- low = true : LIMI_RibLow, naissance 12 (clé 32) ; sinon naissance 17.
-- Mêmes cotes et même pivot que Kit.Arch : remplaçable à l'identique.
function Kit.MeshRib(finish: string?, low: boolean?): PVInstance
	local m = meshBase(if low then "LIMI_RibLow" else "LIMI_Rib", V3(48, 41, 3), finish or "Plaster")
	if m then
		pcall(function()
			(m :: MeshPart).CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition
		end)
		return m
	end
	return Kit.Arch({ w = 48, h = 41, t = 3, ow = 40, spring = if low then 12 else 17, finish = finish })
end

-- Nez de rive arrondi, le long de X local ; profil 0,45 × depth ; pivot centre bas.
function Kit.MeshNosing(length: number, depth: number?, finish: string?): BasePart
	local size = V3(length, 0.45, depth or 1)
	local m = meshBase("LIMI_Nosing", size, finish or "TileWater")
	if m then
		return m
	end
	return basePart("Nosing", "Nosing", size, finish or "TileWater")
end

-- Bac minéral + plante retombante (décor). Pivot = centre bas du bac.
function Kit.PlanterWithPlant(): Model
	local root = rootModel("Planter", "Planter")
	local pot = meshBase("LIMI_Planter", V3(2.8, 2.55, 2.8), "StoneWarm")
	if not pot then
		local p = basePart("Pot", "Planter", V3(2.8, 2.55, 2.8), "StoneWarm")
		p.Shape = Enum.PartType.Cylinder
		pot = nil
		p.Parent = root
	else
		pot.Name = "Pot"
		pot.Parent = root
	end
	local leaves = meshBase("LIMI_Plant", V3(4.47, 2.97, 4.35), "PaperIvory")
	if leaves then
		leaves.Name = "Plant"
		leaves.Material = Enum.Material.SmoothPlastic
		leaves.Color = Color3.fromRGB(86, 116, 70)
		leaves:PivotTo(CF(0, 0.15, 0))
		pcall(function()
			(leaves :: MeshPart).DoubleSided = true
		end)
		decor(leaves)
		leaves.Parent = root
	end
	return root
end

---------------------------------------------------------------------------
-- GATE 01C — direction « démonstrateur photo » (docs/PHOTO-SYSTEM-DEMO.md)
---------------------------------------------------------------------------

-- 23. Tympan plein en demi-disque (tête cintrée d'une baie rectangulaire).
-- Pivot = centre de la corde (en bas), face avant -Z.
function Kit.Tympanum(r: number, t: number, finish: string?): UnionOperation
	local f = finish or "Plaster"
	local disc = zCylinder("Tympanum", r, t, V3(0, 0, 0))
	disc.Anchored = true
	Palette.apply(disc, f)
	local below = Instance.new("Part")
	below.Anchored = true
	below.Size = V3(r * 2 + 1, r + 1, t + 1)
	below.CFrame = CF(0, -(r + 1) / 2, 0)
	local u = subtract(disc, { below }, f, Enum.CollisionFidelity.Box)
	u.PivotOffset = u.CFrame:Inverse() * CFrame.identity
	u:SetAttribute("KitModule", "Tympanum")
	return u
end

-- 24. Passerelle à degrés avec palier (fragment photographiable Gate 01C).
-- Longueur le long de Z local, pivot = niveau des extrémités (Y 0), centre.
-- Profil : `steps` marches montantes, palier, `steps` marches descendantes.
-- Franchit un vide de (length - 2 × appui) en reposant à niveau sur deux rives.
type StepBridgeSpec = { length: number, width: number, steps: number, rise: number, run: number, railHeight: number? }
function Kit.StepBridge(s: StepBridgeSpec): Model
	local m = rootModel("StepBridge", "StepBridge")
	local L, w = s.length, s.width
	local top = s.rise * s.steps
	local flight = s.run * s.steps
	local slab = 0.5
	local function surface(z: number): number -- hauteur de marche sous z
		local d = math.min(z + L / 2, L / 2 - z)
		if d >= flight then
			return top
		end
		return s.rise * math.min(s.steps, math.floor(d / s.run) + 1)
	end
	for side = -1, 1, 2 do
		for i = 1, s.steps do
			local zc = side * (L / 2 - s.run * (i - 0.5))
			local y = s.rise * i
			-- marche pleine sur toute la contremarche (pas de vide sous le nez : le
			-- personnage ne bute plus) ; dessous en gradins
			local h = if i == 1 then s.rise - 0.05 else s.rise -- 1re marche : 0,05 au-dessus du plan d'appui
			newPart(m, string.format("Step%s%d", side < 0 and "A" or "B", i), V3(w - 0.3, h, s.run), CF(0, y - h / 2, zc), "StoneWarm")
		end
	end
	local landing = newPart(m, "Landing", V3(w - 0.3, slab, L - 2 * flight), CF(0, top - slab / 2, 0), "StoneWarm")
	-- limons métalliques suivant le profil, et garde-corps des deux côtés
	local rh = s.railHeight or 3.2
	local zs = { -L / 2 + 0.3, -L / 2 + flight, 0, L / 2 - flight, L / 2 - 0.3 }
	for sx = -1, 1, 2 do
		local x = sx * (w / 2 - 0.1)
		local prev: Vector3? = nil
		local prevBase: Vector3? = nil
		for k, z in zs do
			local yb = if k == 1 or k == #zs then s.rise else surface(z)
			local base = V3(x, yb, z)
			local post = newPart(m, string.format("Post%d_%d", sx, k), V3(0.15, rh, 0.3), CF(x, yb + rh / 2, z), "MetalBrushed")
			local _ = post
			local head = V3(x, yb + rh, z)
			if prev and prevBase then
				local function bar(name: string, a: Vector3, b: Vector3, size: number)
					newPart(m, name, V3(size, size, (b - a).Magnitude + 0.1), CFrame.lookAt((a + b) / 2, b), "MetalBrushed")
				end
				bar(string.format("Rail%d_%d", sx, k), prev, head, 0.16)
				-- lisse intermédiaire : empêche de passer sous la main courante
				local midA, midB = prev - V3(0, rh * 0.55, 0), head - V3(0, rh * 0.55, 0)
				bar(string.format("Mid%d_%d", sx, k), midA, midB, 0.1)
				local sa, sb = prevBase - V3(0, slab + 0.05, 0), base - V3(0, slab + 0.05, 0) -- jamais sous le plan d'appui
				bar(string.format("Stringer%d_%d", sx, k), sa, sb, 0.35)
			end
			prev, prevBase = head, base
		end
	end
	m.PrimaryPart = landing
	-- avec un PrimaryPart, le pivot du Model = PrimaryPart.CFrame * PivotOffset :
	-- on le ramène au niveau des extrémités (Y 0 local), comme documenté.
	landing.PivotOffset = CF(0, -(top - slab / 2), 0)
	m:SetAttribute("Top", top)
	return m
end

return Kit
