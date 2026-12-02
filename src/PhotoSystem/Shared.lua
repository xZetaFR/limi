--!strict
-- PhotoSystem — géométrie partagée client/serveur des tirages posés (Gate 02B).
-- Ordinaire : carte instantanée à taille humaine, image carrée pleine (solide).
-- Portail   : la carte ne garde QUE l'intérieur du tableau photographié (rect de la
--             cible dans la zone photo) comme ouverture, entourée d'un bord papier
--             propre ; pas de mur ni de double encadrement. Hauteur d'ouverture
--             constante (taille humaine), largeur selon le ratio réel du tableau.

local Shared = {}

local function finite(n: number): boolean
	return n == n and n > -1e7 and n < 1e7
end
Shared.finite = finite

-- toutes les composantes d'une CFrame sont finies et la rotation est orthonormée
function Shared.validCFrame(cf: any): boolean
	if typeof(cf) ~= "CFrame" then
		return false
	end
	for _, c in { cf:GetComponents() } do
		if not finite(c) then
			return false
		end
	end
	local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
	return math.abs(r.Magnitude - 1) < 1e-3 and math.abs(u.Magnitude - 1) < 1e-3 and math.abs(r:Dot(u)) < 1e-3 and math.abs(l:Dot(u)) < 1e-3
end

export type Dims = { w: number, h: number, imgW: number, imgH: number, side: number, top: number, bottom: number }

function Shared.dims(cfg: any, kind: string, rect: { number }?): Dims
	local P = cfg.Photo
	local side, top = P.Margin, P.Margin
	if kind == "Portal" and rect then
		local rw, rh = math.max(0.05, rect[3] - rect[1]), math.max(0.05, rect[4] - rect[2])
		local imgH = P.PortalOpeningHeight
		local imgW = math.clamp(imgH * rw / rh, 3.2, 9)
		local bottom = P.Card.Y - P.ImageSide - P.Margin
		return { w = imgW + 2 * side, h = imgH + top + bottom, imgW = imgW, imgH = imgH, side = side, top = top, bottom = bottom }
	end
	local img = P.ImageSide
	return { w = P.Card.X, h = P.Card.Y, imgW = img, imgH = img, side = (P.Card.X - img) / 2, top = top, bottom = P.Card.Y - img - top }
end

-- Pose du tirage : `base` = point au sol sous le bas de l'image / de l'ouverture.
-- La marge basse s'enfonce (tirage « planté »). `facing` = sens de traversée ;
-- le joueur voit la face Back (+Z local) de la carte.
function Shared.cardCFrame(base: Vector3, facing: Vector3, d: Dims): CFrame
	local f = Vector3.new(facing.X, 0, facing.Z)
	f = if f.Magnitude < 1e-3 then Vector3.new(0, 0, -1) else f.Unit
	local imageCenter = base.Y + d.imgH / 2
	local centerY = imageCenter - (d.h / 2 - d.top - d.imgH / 2)
	local c = Vector3.new(base.X, centerY, base.Z)
	return CFrame.lookAt(c, c + f)
end

-- image (ou ouverture) dans le repère de la carte
function Shared.imageRect(d: Dims): CFrame
	return CFrame.new(0, d.h / 2 - d.top - d.imgH / 2, 0)
end

export type Piece = { name: string, size: Vector3, offset: CFrame, solid: boolean, crop: { number }? }
function Shared.cardPieces(cfg: any, kind: string, d: Dims, rect: { number }?): { Piece }
	local t = cfg.Photo.CardThickness
	local imgY = d.h / 2 - d.top - d.imgH / 2
	local pieces: { Piece } = {
		{ name = "MarginTop", size = Vector3.new(d.w, d.top, t), offset = CFrame.new(0, d.h / 2 - d.top / 2, 0), solid = true },
		{ name = "MarginBottom", size = Vector3.new(d.w, d.bottom, t), offset = CFrame.new(0, -d.h / 2 + d.bottom / 2, 0), solid = true },
		{ name = "MarginLeft", size = Vector3.new(d.side, d.imgH, t), offset = CFrame.new(-d.w / 2 + d.side / 2, imgY, 0), solid = true },
		{ name = "MarginRight", size = Vector3.new(d.side, d.imgH, t), offset = CFrame.new(d.w / 2 - d.side / 2, imgY, 0), solid = true },
	}
	if kind == "Portal" and rect then
		table.insert(pieces, { name = "Opening", size = Vector3.new(d.imgW, d.imgH, t * 0.5), offset = CFrame.new(0, imgY, 0), solid = false, crop = rect })
	else
		table.insert(pieces, { name = "Image", size = Vector3.new(d.imgW, d.imgH, t), offset = CFrame.new(0, imgY, 0), solid = true, crop = { 0, 0, 1, 1 } })
	end
	return pieces
end

return Shared
