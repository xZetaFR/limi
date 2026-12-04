-- LIMI — banc isolé du transfert de personnage (Gate 02F), exécuté côté CLIENT en Play.
-- Aucun portail : marche continue (Humanoid:Move) dans la galerie, puis transfert vers la
-- cour selon une variante ; journal par pas physique (Heartbeat) avant/après.
-- Variantes (VARIANT) :
--   pivot_render   : char:PivotTo dans RenderStep (méthode Gate 02E sans ré-application)
--   pivot_render_y0 : idem, hauteur de pied recalée exactement sur le sol d'arrivée
--   pivot_heartbeat : PivotTo dans Heartbeat (après la simulation)
--   pivot_stepped   : PivotTo dans Stepped (avant la simulation)
--   root_cframe     : root.CFrame = … dans RenderStep
-- Le serveur doit avoir workspace.PhotoDevNoGuard = true (outil de recette).
local RS = game:GetService("RunService")
local plr = game.Players.LocalPlayer
local char = plr.Character
local root = char.HumanoidRootPart :: BasePart
local hum = char:FindFirstChildOfClass("Humanoid") :: Humanoid
local VARIANT = "%VARIANT%"
local params = RaycastParams.new()
params.FilterDescendantsInstances = { char, workspace.CurrentCamera }
local function floorY(p: Vector3): (number, string)
	local r = workspace:Raycast(p + Vector3.new(0, 1, 0), Vector3.new(0, -20, 0), params)
	return if r then r.Position.Y else 0 / 0, if r then r.Instance:GetFullName() .. "/" .. tostring(r.Instance.CanCollide) else "?"
end
local arrival
for _, a in game:GetService("CollectionService"):GetTagged("PhotoDestinationArrival") do arrival = a end
-- départ galerie (couloir du pont, marche vers -X monde) ; arrivée cour (le long de l'Arrival)
local startPos = Vector3.new(14, root.Position.Y, 42.5)
local dirG = Vector3.new(-1, 0, 0)
local dirC = Vector3.new(arrival.CFrame.LookVector.X, 0, arrival.CFrame.LookVector.Z).Unit
char:PivotTo(CFrame.lookAt(startPos, startPos + dirG))
root.AssemblyLinearVelocity = Vector3.zero
task.wait(0.6)
local fG = floorY(root.Position)
local hip = root.Position.Y - fG -- hauteur racine/sol en régime établi (galerie)
local log = {}
local stepIdx = 0
local crossedAt = nil
local cam = workspace.CurrentCamera
cam.CFrame = CFrame.lookAt(root.Position + Vector3.new(0, 1.5, 0), root.Position + Vector3.new(0, 1.3, 0) + dirG * 10)
local lastP = root.Position
local hb = RS.Heartbeat:Connect(function(dt)
	stepIdx += 1
	local p = root.Position
	local d = (p - lastP)
	lastP = p
	local f = floorY(p)
	local v = root.AssemblyLinearVelocity
	table.insert(log, string.format("%3d%s dt=%.4f avance=%.3f (attendu %.3f) vh=%.2f vy=%.2f haut=%.3f st=%s", stepIdx, if crossedAt == stepIdx then "*" else " ",
		dt, Vector3.new(d.X, 0, d.Z).Magnitude, hum.WalkSpeed * dt, Vector3.new(v.X, 0, v.Z).Magnitude, v.Y, p.Y - f - hip, hum:GetState().Name))
end)
_G.LabOut = nil
task.spawn(function()
-- attente du régime établi (marche réelle : touche W envoyée par le lanceur)
local t0 = os.clock()
repeat task.wait() until (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude > 15.5 or os.clock() - t0 > 4
task.wait(0.25)
-- transfert : translation + rotation qui envoie dirG sur dirC, pied à pied
local function target(): CFrame
	local p = root.Position
	local fy = floorY(p)
	local dstFloor = floorY(arrival.Position)
	local rel = p - Vector3.new(p.X, fy, p.Z) -- hauteur au-dessus du sol (conservée)
	local base = Vector3.new(arrival.Position.X, dstFloor, arrival.Position.Z) - dirC * 2
	local rot = CFrame.lookAt(Vector3.zero, dirC) * CFrame.lookAt(Vector3.zero, dirG):Inverse()
	return CFrame.new(base + rel) * rot * CFrame.new(-p) -- envoie p sur base+rel
end
local done = false
local function doIt()
	if done then return end
	done = true
	local M = target()
	local vel = root.AssemblyLinearVelocity
	if VARIANT == "root_cframe" then
		root.CFrame = M * root.CFrame
	else
		char:PivotTo(M * char:GetPivot())
	end
	root.AssemblyLinearVelocity = M:VectorToWorldSpace(vel)
	cam.CFrame = M * cam.CFrame
	crossedAt = stepIdx + 1
	lastP = root.Position
end
local conn
if VARIANT == "pivot_heartbeat" then
	conn = RS.Heartbeat:Connect(doIt)
elseif VARIANT == "pivot_stepped" then
	conn = RS.Stepped:Connect(doIt)
else
	RS:BindToRenderStep("LabTransfer", Enum.RenderPriority.Camera.Value + 2, doIt)
end
task.wait(1.0)
if conn then conn:Disconnect() else RS:UnbindFromRenderStep("LabTransfer") end
hb:Disconnect()
local fC, what = floorY(arrival.Position)
local out = { string.format("VARIANTE %s  sol galerie=%.3f sol cour=%.3f (%s) hauteur racine=%.3f arrival.CanCollide=%s", VARIANT, fG, fC, what, hip, tostring(arrival.CanCollide)) }
for i = math.max(1, (crossedAt or 1) - 6), math.min(#log, (crossedAt or 1) + 18) do
	table.insert(out, log[i])
end
_G.LabOut = table.concat(out, "\n")
end)
return "lancé"
