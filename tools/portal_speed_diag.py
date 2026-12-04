"""LIMI — diagnostic de la vitesse au franchissement (Gate 02F), en Play, entrées réelles.
Journal par pas physique (Stepped/Heartbeat) et par image (RenderStepped) autour de la
traversée : vitesse de la racine, état du Humanoid, sol détecté, MoveDirection.
    python tools/portal_speed_diag.py [--cases=face,run] → art/captures/gate-02f/portail/vitesse_diag.json
"""
import json
import pathlib
import sys
import time

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import portal_harness as H  # noqa: E402

OUT = pathlib.Path(next((a.split("=", 1)[1] for a in sys.argv if a.startswith("--out=")), "art/captures/gate-02f/portail"))
OUT.mkdir(parents=True, exist_ok=True)

LOGGER = r'''
local RS = game:GetService("RunService")
local plr = game.Players.LocalPlayer
local log = {}
_G.SpeedLog = log
local frame = 0
local function rec(tag)
	local c = plr.Character if not c then return end
	local r = c:FindFirstChild("HumanoidRootPart") local h = c:FindFirstChildOfClass("Humanoid")
	if not (r and h) then return end
	local v = r.AssemblyLinearVelocity
	table.insert(log, string.format("%d %s t=%.4f z=%.2f vh=%.2f vy=%.2f st=%s fl=%s md=%.2f n=%s", frame, tag, os.clock(), r.Position.Z,
		Vector3.new(v.X, 0, v.Z).Magnitude, v.Y, h:GetState().Name, h.FloorMaterial.Name, h.MoveDirection.Magnitude, tostring(plr:GetAttribute("PhotoCrossCount"))))
	if #log > 4000 then table.remove(log, 1) end
end
if _G.SpeedConns then for _, c in _G.SpeedConns do c:Disconnect() end end
_G.SpeedConns = {
	RS.RenderStepped:Connect(function() frame += 1 rec("R") end),
	RS.Stepped:Connect(function() rec("S") end),
	RS.Heartbeat:Connect(function() rec("H") end),
}
return "ok"
'''

DUMP = r'''
local log = _G.SpeedLog local out = {}
local n0 = tostring(game.Players.LocalPlayer:GetAttribute("PhotoCrossCount"))
local idx
for i, l in log do if string.find(l, "n=" .. n0, 1, true) and not idx then idx = i end end
if not idx then return "pas de traversée" end
for i = math.max(1, idx - 24), math.min(#log, idx + 45) do table.insert(out, log[i]) end
return table.concat(out, "\n")
'''


def keys(actions):
    H.t("user_keyboard_input", {"datamodel_type": "Client", "actions": actions})


def start_pose(pf, back):
    cx, cy, cz = pf["c"]
    lx, lz = pf["look"]
    nx, nz = -lx, -lz
    px, pz = cx + nx * back, cz + nz * back
    tx, tz = cx - nx * 6, cz - nz * 6
    H.srv(f"""local c = game.Players:GetPlayers()[1].Character local p = Vector3.new({px}, 3, {pz})
c:PivotTo(CFrame.lookAt(p, Vector3.new({tx}, 3, {tz}))) c.HumanoidRootPart.AssemblyLinearVelocity = Vector3.zero
c.Humanoid.WalkSpeed = 16 return 1""")
    time.sleep(0.35)
    H.cli(f"""local h = game.Players.LocalPlayer.Character.Head.Position
workspace.CurrentCamera.CFrame = CFrame.lookAt(h, Vector3.new({tx}, h.Y - 0.2, {tz})) return 1""")
    time.sleep(0.8)


if __name__ == "__main__":
    R = {}
    print(H.t("start_stop_play", {"is_start": True}))
    time.sleep(8)
    R["setup"] = H.setup_portal()
    pf = H.portal_frame()
    R["ouverture"] = pf
    H.cli(LOGGER)
    for name, back, ws, ms in [("face", 7, 16, 1100), ("course", 10, 26, 1000)]:
        start_pose(pf, back)
        if ws != 16:
            H.srv(f"game.Players:GetPlayers()[1].Character.Humanoid.WalkSpeed = {ws} return 1")
        keys([{"action": "keyDown", "key_code": "W"}, {"action": "wait", "wait_time_ms": ms}, {"action": "keyUp", "key_code": "W"}])
        time.sleep(1.2)
        H.srv("game.Players:GetPlayers()[1].Character.Humanoid.WalkSpeed = 16 return 1")
        R[name] = {"journal": H.cli(DUMP).split("\n"), "continuite": H.cli('return tostring(game.Players.LocalPlayer:GetAttribute("PhotoCrossContinuity"))')}
        print(name, R[name]["continuite"])
        print("\n".join(R[name]["journal"]))
    print(H.t("start_stop_play", {"is_start": False}))
    tag = next((a.split("=", 1)[1] for a in sys.argv if a.startswith("--tag=")), "avant")
    (OUT / f"vitesse_diag_{tag}.json").write_text(json.dumps(R, indent=1, ensure_ascii=False), encoding="utf-8")
