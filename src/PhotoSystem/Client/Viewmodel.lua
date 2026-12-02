--!strict
-- PhotoSystem — choix du viewmodel. Mains riggées (Gate 02D) si les gabarits HandR/HandL
-- sont présents et que la configuration ne demande pas le secours « Capsules » (v4).
local Viewmodel = {}

function Viewmodel.new(assets: Folder, cfg: any, parent: Instance?)
	local want = cfg and cfg.Viewmodel and cfg.Viewmodel.Hands or "Rigged"
	if want ~= "Capsules" and assets:FindFirstChild("HandR") and assets:FindFirstChild("HandL") then
		return require(script.Parent.ViewmodelRigged).new(assets, cfg, parent)
	end
	return require(script.Parent.ViewmodelCapsules).new(assets, cfg, parent)
end

return Viewmodel
