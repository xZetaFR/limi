--!strict
-- PhotoSystem — affichage de la VRAIE capture (rbxtemp:// locale) sur une surface.
-- Recadrage sans connaître la résolution en pixels : un Frame ClipsDescendants
-- contient l'ImageLabel plein écran, agrandie et décalée pour ne montrer que la
-- région voulue. Coordonnées de capture normalisées (0..1, haut-gauche).

local PrintVisual = {}

export type Capture = { image: string, aspect: number, zone: number }

-- région de la zone photo carrée dans la capture complète
function PrintVisual.zoneRect(cap: Capture): (number, number, number, number)
	local zw = cap.zone / cap.aspect -- largeur de zone en fraction de largeur d'écran
	local zh = cap.zone
	return 0.5 - zw / 2, 0.5 - zh / 2, zw, zh
end

-- Affiche la sous-région (u0,v0,u1,v1) de la ZONE photo dans `parentGui`.
function PrintVisual.cropInto(parentGui: GuiObject | SurfaceGui, cap: Capture, u0: number, v0: number, u1: number, v1: number): ImageLabel
	local zx, zy, zw, zh = PrintVisual.zoneRect(cap)
	local cx, cy = zx + u0 * zw, zy + v0 * zh
	local cw, ch = (u1 - u0) * zw, (v1 - v0) * zh
	local clip = Instance.new("Frame")
	clip.Name = "Clip"
	clip.Size = UDim2.fromScale(1, 1)
	clip.BackgroundTransparency = 1
	clip.ClipsDescendants = true
	clip.Parent = parentGui
	local img = Instance.new("ImageLabel")
	img.Name = "Photo"
	img.BackgroundTransparency = 1
	img.Image = cap.image
	img.ScaleType = Enum.ScaleType.Stretch
	img.Size = UDim2.fromScale(1 / cw, 1 / ch)
	img.Position = UDim2.fromScale(-cx / cw, -cy / ch)
	img.Parent = clip
	return img
end

-- SurfaceGui sur une face de pièce, affichant la région de zone donnée
function PrintVisual.onPart(part: BasePart, face: Enum.NormalId, cap: Capture, crop: { number }, ppsd: number?): SurfaceGui
	local g = Instance.new("SurfaceGui")
	g.Name = "PhotoGui"
	g.Face = face
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = ppsd or 60
	g.LightInfluence = 1
	g.Adornee = part
	g.Parent = part
	PrintVisual.cropInto(g, cap, crop[1], crop[2], crop[3], crop[4])
	return g
end

-- voile de développement : ivoire opaque qui s'efface en `seconds`
function PrintVisual.develop(gui: Instance, seconds: number)
	local veil = Instance.new("Frame")
	veil.Name = "Develop"
	veil.Size = UDim2.fromScale(1, 1)
	veil.BackgroundColor3 = Color3.fromRGB(226, 222, 210)
	veil.BorderSizePixel = 0
	veil.ZIndex = 5
	veil.Parent = gui
	local TweenService = game:GetService("TweenService")
	TweenService:Create(veil, TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { BackgroundTransparency = 1 }):Play()
	task.delay(seconds + 0.1, function()
		veil:Destroy()
	end)
end

return PrintVisual
