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
type FloorSpec = { w: number, d: number, tile: number, gap: number?, thick: number?, depth: number?, finish: string?, joint: string? }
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
			newPart(
				tiles,
				string.format("T_%02d_%02d", i, j),
				V3(tx - gap, thick, tz - gap),
				CF(-s.w / 2 + tx * (i + 0.5), -thick / 2, -s.d / 2 + tz * (j + 0.5)),
				s.finish or "StoneFloor"
			)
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

return Kit
