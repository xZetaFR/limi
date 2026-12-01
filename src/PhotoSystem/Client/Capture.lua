--!strict
-- PhotoSystem — prise de vue réelle via CaptureService (client).
-- Masque l'interface du système et le viewmodel pendant la prise (la PlayerGui
-- APPARAÎT dans les captures — vérifié Phase A), restaure TOUJOURS, même en échec.
-- Renvoie l'image temporaire (rbxtemp://) + la pose exacte de la caméra.

local CaptureService = game:GetService("CaptureService")
local RunService = game:GetService("RunService")

local Capture = {}

export type Shot = { image: string?, cf: CFrame, fov: number, aspect: number, zone: number, ms: number, err: string? }

-- simulateFail : chemin d'échec testable (tout est masqué puis restauré, sans prise)
function Capture.take(zone: number, hide: { Instance }, timeout: number?, simulateFail: boolean?): Shot
	local cam = workspace.CurrentCamera
	-- masquage : ScreenGui.Enabled / LocalTransparencyModifier des pièces
	local restore = {}
	for _, inst in hide do
		if inst:IsA("ScreenGui") then
			table.insert(restore, { inst, "Enabled", inst.Enabled })
			inst.Enabled = false
		elseif inst:IsA("Model") or inst:IsA("BasePart") then
			for _, d in (if inst:IsA("BasePart") then { inst } else inst:GetDescendants()) do
				if d:IsA("BasePart") then
					table.insert(restore, { d, "LocalTransparencyModifier", d.LocalTransparencyModifier })
					d.LocalTransparencyModifier = 1
				end
			end
		end
	end
	RunService.RenderStepped:Wait()
	RunService.RenderStepped:Wait()
	local vp = cam.ViewportSize
	local shot: Shot = { cf = cam.CFrame, fov = cam.FieldOfView, aspect = vp.X / vp.Y, zone = zone, ms = 0 }
	local t0 = os.clock()
	local id: string? = nil
	local ok, err = pcall(function()
		if simulateFail then
			error("échec simulé (test)")
		end
		CaptureService:CaptureScreenshot(function(contentId: string)
			id = contentId
		end)
	end)
	local limit = timeout or 5
	while ok and not id and os.clock() - t0 < limit do
		RunService.RenderStepped:Wait()
	end
	shot.ms = (os.clock() - t0) * 1000
	-- restauration systématique
	for _, r in restore do
		pcall(function()
			(r[1] :: any)[r[2]] = r[3]
		end)
	end
	if not ok then
		shot.err = "CaptureScreenshot: " .. tostring(err)
	elseif not id then
		shot.err = "délai dépassé (" .. limit .. " s)"
	else
		shot.image = id
	end
	return shot
end

return Capture
