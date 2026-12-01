--!strict
-- PhotoSystem — géométrie partagée client/serveur : construction des tirages
-- posés (cadre papier + image / ouverture), et utilitaires de pose.
-- Le serveur construit les pièces solides ; le client y attache l'image locale.

local Shared = {}

-- Rectangle de l'ouverture portail dans l'image carrée (u0,v0,u1,v1 ∈ 0..1).
-- Plain : nil. Retourne aussi l'échelle du tirage pour que l'ouverture ait une
-- hauteur humaine constante.
function Shared.cardLayout(cfg: any, kind: string, rect: { number }?): (number, { number }?)
	local P = cfg.Photo
	if kind == "Portal" and rect then
		local vh = math.max(0.2, rect[4] - rect[2])
		return P.PortalOpeningHeight / (vh * P.ImageSide), rect
	end
	return 1, nil
end

-- Dimensions du tirage posé à l'échelle s : carte, image, marges.
function Shared.cardDims(cfg: any, s: number)
	local P = cfg.Photo
	local w, h = P.Card.X * s, P.Card.Y * s
	local img = P.ImageSide * s
	local m = P.Margin * s
	return { w = w, h = h, img = img, side = (w - img) / 2, top = m, bottom = h - img - m }
end

-- Pose du tirage : `base` = point au sol. La ligne v = anchorV de l'image repose sur
-- le sol (Plain : bas de l'image, 1 ; Portal : bas de l'ouverture). Ce qui est plus bas
-- (marge épaisse) s'enfonce : le tirage est « planté ». `facing` = direction de
-- traversée ; le joueur voit la face Back (+Z local).
function Shared.cardCFrame(base: Vector3, facing: Vector3, dims: any, anchorV: number): CFrame
	local f = Vector3.new(facing.X, 0, facing.Z)
	if f.Magnitude < 1e-3 then
		f = Vector3.new(0, 0, -1)
	end
	f = f.Unit
	local imageBottom = base.Y - (1 - anchorV) * dims.img
	local imageCenter = imageBottom + dims.img / 2
	local centerY = imageCenter - (dims.h / 2 - dims.top - dims.img / 2)
	local c = Vector3.new(base.X, centerY, base.Z)
	return CFrame.lookAt(c, c + f)
end

-- Pièces d'un tirage posé, dans le repère de la carte (X droite, Y haut, -Z = avant
-- vers l'arrière). Plain : une seule plaque pleine. Portal : quatre bandes autour
-- d'une ouverture + un plan d'image non collidable dans l'ouverture.
export type Piece = { name: string, size: Vector3, offset: CFrame, solid: boolean, crop: { number } }
function Shared.cardPieces(cfg: any, kind: string, dims: any, hole: { number }?): { Piece }
	local t = cfg.Photo.CardThickness
	local pieces: { Piece } = {}
	-- repère image : coin haut-gauche de l'image en (-img/2, top)
	local imgCX = 0
	local imgTop = dims.h / 2 - dims.top
	local function region(name: string, u0: number, v0: number, u1: number, v1: number, solid: boolean)
		local w, h = (u1 - u0) * dims.img, (v1 - v0) * dims.img
		if w < 0.01 or h < 0.01 then
			return
		end
		local cx = imgCX - dims.img / 2 + (u0 + u1) / 2 * dims.img
		local cy = imgTop - (v0 + v1) / 2 * dims.img
		table.insert(pieces, { name = name, size = Vector3.new(w, h, t), offset = CFrame.new(cx, cy, 0), solid = solid, crop = { u0, v0, u1, v1 } })
	end
	-- papier : marges (sans image)
	local paper = {
		{ "MarginTop", Vector3.new(dims.w, dims.top, t), CFrame.new(0, dims.h / 2 - dims.top / 2, 0) },
		{ "MarginBottom", Vector3.new(dims.w, dims.bottom, t), CFrame.new(0, -dims.h / 2 + dims.bottom / 2, 0) },
		{ "MarginLeft", Vector3.new(dims.side, dims.img, t), CFrame.new(-dims.w / 2 + dims.side / 2, imgTop - dims.img / 2, 0) },
		{ "MarginRight", Vector3.new(dims.side, dims.img, t), CFrame.new(dims.w / 2 - dims.side / 2, imgTop - dims.img / 2, 0) },
	}
	for _, p in paper do
		table.insert(pieces, { name = p[1], size = p[2], offset = p[3], solid = true, crop = {} })
	end
	if kind == "Portal" and hole then
		local u0, v0, u1, v1 = hole[1], hole[2], hole[3], hole[4]
		region("ImgTop", 0, 0, 1, v0, true)
		region("ImgBottom", 0, v1, 1, 1, true)
		region("ImgLeft", 0, v0, u0, v1, true)
		region("ImgRight", u1, v0, 1, v1, true)
		region("Opening", u0, v0, u1, v1, false)
	else
		region("Image", 0, 0, 1, 1, true)
	end
	return pieces
end

return Shared
