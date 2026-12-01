--!strict
-- LIMI — destination de démonstration « Cour 01 » (Gate 02).
-- Petite cour extérieure liminale : pelouse, chemin de pierre, grande arche isolée,
-- murs ivoire bas, ciel ouvert, ombres longues. Aucune énigme. Construite avec le kit.
-- Elle sert de destination au cliché-portail : le tableau gauche de la galerie montre
-- une vue rendue depuis Courtyard01/Arrival (même caméra que l'arrivée).
--
-- Repère local (origine `origin`) : arrivée à Z 0, regard vers +Z ; X gauche = -X joueur.
-- (Même convention « repère joueur » que Room01 : x_monde = -x_local.)

local CollectionService = game:GetService("CollectionService")
local Kit = require(script.Parent.Kit)

local Courtyard01 = {}
Courtyard01.Id = "Courtyard01"
Courtyard01.Eye = 4.25

local DIR = { ["+X"] = -90, ["-X"] = 90, ["-Z"] = 0, ["+Z"] = 180 }
local MIRROR = { ["+X"] = "-X", ["-X"] = "+X", ["-Z"] = "-Z", ["+Z"] = "+Z" }

function Courtyard01.Build(parent: Instance, origin: CFrame): Model
	local O = origin
	local function put(inst: PVInstance, name: string, x: number, y: number, z: number, facing: string?): PVInstance
		inst.Name = name
		inst:PivotTo(O * CFrame.new(-x, y, z) * CFrame.Angles(0, math.rad(DIR[MIRROR[facing or "-Z"]]), 0))
		inst.Parent = parent
		return inst
	end
	local model = Instance.new("Model")
	model.Name = "Courtyard01"
	model:SetAttribute("DestinationId", Courtyard01.Id)
	model.Parent = parent
	parent = model

	-- pelouse (matériau natif Grass) et sous-sol
	local lawn = Kit.Slab(220, 2, 220, "Plaster")
	lawn.Material = Enum.Material.Grass
	lawn.MaterialVariant = ""
	lawn.Color = Color3.fromRGB(104, 140, 72)
	put(lawn, "Lawn", 0, 0, 50)

	-- chemin de pierre : grandes dalles espacées, de l'arrivée jusqu'à l'arche et au-delà
	local path = Instance.new("Folder")
	path.Name = "Path"
	path.Parent = model
	for i = 0, 15 do
		local slab = Kit.Slab(4.2, 0.3, 2.6, "StoneFloor")
		slab.Name = "PathSlab" .. i
		slab:PivotTo(O * CFrame.new(0, 0.08, 2 + i * 3.4))
		slab.Parent = path
	end

	-- grande arche isolée, plein cintre, ivoire (forme dominante)
	put(Kit.Arch({ w = 16, h = 24, t = 3.2, ow = 9, spring = 15, finish = "Plaster" }), "GreatArch", 0, 0, 34)
	-- socle de l'arche
	put(Kit.Wall(17, 0.6, 4.2, "StoneWarm"), "ArchPlinth", 0, -0.4, 34)

	-- murs ivoire bas, à distance : cadrent sans enfermer
	local wallL = Kit.ArchedWall({
		length = 70, h = 11, t = 2,
		openings = { { x = -14, w = 5, bottom = 0, spring = 6 }, { x = 14, w = 5, bottom = 0, spring = 6 } },
		finish = "Plaster",
	})
	put(wallL, "WallLeft", -26, 0, 40, "+X")
	put(Kit.Wall(70, 11, 2), "WallRight", 30, 0, 46, "-X")
	put(Kit.Wall(80, 7, 2), "WallBack", 0, 0, 88)
	-- deux cubes de pierre isolés, échelle et ombres
	put(Kit.Wall(3, 3, 3, "StoneWarm"), "Block1", 9, 0, 22)
	put(Kit.Wall(2, 5.5, 2, "Plaster"), "Block2", -12, 0, 52)

	-- marqueur d'arrivée (pose du joueur après la traversée) : à l'œil, regard +Z
	local arrival = Instance.new("Part")
	arrival.Name = "Arrival"
	arrival.Size = Vector3.new(1, 1, 1)
	arrival.Anchored, arrival.CanCollide, arrival.CanQuery, arrival.CanTouch = true, false, false, false
	arrival.Transparency = 1
	arrival.CFrame = O * CFrame.lookAt(Vector3.new(0, 3, 0), Vector3.new(0, 3, 1))
	arrival:SetAttribute("EyeHeight", Courtyard01.Eye)
	CollectionService:AddTag(arrival, "PhotoDestinationArrival")
	arrival:SetAttribute("DestinationId", Courtyard01.Id)
	arrival.Parent = model
	return model
end

return Courtyard01
