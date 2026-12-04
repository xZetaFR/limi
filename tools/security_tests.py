"""LIMI — tests d'intégrité du PhotoSystem (Gate 02B), en Play, contre le vrai serveur.
Les appels aux remotes sont faits depuis le client (comme le ferait un client modifié).
    python tools/security_tests.py  → art/captures/gate-02b/security.json
"""
import json
import pathlib
import sys
import time

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from studio_mcp import Studio  # noqa: E402

st = Studio()
R = {}


def text(n, a):
    return "\n".join(c.get("text", "") for c in st.call(n, a).get("content", []))


def srv(c):
    return text("execute_luau", {"datamodel_type": "Server", "code": c})


def cli(c):
    return text("execute_luau", {"datamodel_type": "Client", "code": c})


PRE = '''local RF = game.ReplicatedStorage.PhotoSystemRemotes
local cam = workspace.CurrentCamera
local function shot() return { cf = cam.CFrame, fov = cam.FieldOfView, aspect = cam.ViewportSize.X / cam.ViewportSize.Y } end
local function s(r) return tostring(r and r.ok) .. ":" .. tostring(r and r.err) end
'''
STATS = 'local r = game.ReplicatedStorage.PhotoSystemRemotes return "captures=" .. tostring(r:GetAttribute("PendingCaptures")) .. " placed=" .. tostring(r:GetAttribute("Placed"))'

print(text("start_stop_play", {"is_start": True}))
time.sleep(8)

# 1) débit : 10 prises immédiates
R["1_spam_10_captures"] = cli(PRE + 'local o = {} for i = 1, 10 do table.insert(o, s(RF.Capture:InvokeServer(shot()))) end return table.concat(o, " ")')
time.sleep(1)
# 2) valeurs non finies / invalides
R["2_nan_cframe"] = cli(PRE + 'local nan = 0/0 return s(RF.Capture:InvokeServer({ cf = CFrame.new(nan, 0, 0), fov = 70, aspect = 1.8 }))')
time.sleep(0.8)
R["2_fov_out_of_bounds"] = cli(PRE + 'return s(RF.Capture:InvokeServer({ cf = cam.CFrame, fov = 1e9, aspect = 1.8 }))')
time.sleep(0.8)
R["2_far_camera_pose"] = cli(PRE + 'return s(RF.Capture:InvokeServer({ cf = cam.CFrame + Vector3.new(0, 200, 0), fov = 70, aspect = 1.8 }))')
time.sleep(0.8)
# 3) rejeu : une prise posée puis rejouée ; prise annulée puis posée
R["3_replay"] = cli(PRE + '''local c = RF.Capture:InvokeServer(shot())
local hrp = game.Players.LocalPlayer.Character.HumanoidRootPart
local pose = CFrame.lookAt(hrp.Position + hrp.CFrame.LookVector * 9 - Vector3.new(0, 3, 0), hrp.Position + hrp.CFrame.LookVector * 20 - Vector3.new(0, 3, 0))
task.wait(0.3) local a = RF.Place:InvokeServer(c.id, pose) task.wait(0.3) local b = RF.Place:InvokeServer(c.id, pose)
return "1re=" .. s(a) .. " rejeu=" .. s(b)''')
time.sleep(0.8)
R["3_discard_then_place"] = cli(PRE + '''local c = RF.Capture:InvokeServer(shot()) task.wait(0.2) local d = RF.Discard:InvokeServer(c.id) task.wait(0.3)
return "discard=" .. s(d) .. " place=" .. s(RF.Place:InvokeServer(c.id, CFrame.new(0, 0, 14)))''')
time.sleep(0.8)
# 4) pose NaN, pose dans le joueur, pose hors de portée
R["4_place_nan"] = cli(PRE + 'local c = RF.Capture:InvokeServer(shot()) task.wait(0.3) local nan = 0/0 return s(RF.Place:InvokeServer(c.id, CFrame.new(nan, nan, nan)))')
time.sleep(0.8)
R["4_place_inside_player"] = cli(PRE + '''local c = RF.Capture:InvokeServer(shot()) task.wait(0.3)
local hrp = game.Players.LocalPlayer.Character.HumanoidRootPart
local g = hrp.Position - Vector3.new(0, 3, 0)
return s(RF.Place:InvokeServer(c.id, CFrame.lookAt(g, g + hrp.CFrame.LookVector)))''')
time.sleep(0.8)
R["4_place_out_of_range"] = cli(PRE + 'local c = RF.Capture:InvokeServer(shot()) task.wait(0.3) return s(RF.Place:InvokeServer(c.id, CFrame.new(0, 0, 400)))')
time.sleep(0.8)
# 5) fragment : pose flottante forcée (escalier au-dessus du vide, sans appuis)
srv('local c = game.Players:GetPlayers()[1].Character local p = Vector3.new(8, 3, 14) c:PivotTo(CFrame.lookAt(p, Vector3.new(-34, 3, 28))) return 1')
time.sleep(0.5)
cli('local h = game.Players.LocalPlayer.Character.Head.Position workspace.CurrentCamera.CFrame = CFrame.lookAt(h, Vector3.new(-34.35, 6.5, 28)) return 1')
time.sleep(0.4)
R["5_floating_fragment"] = cli(PRE + '''local c = RF.Capture:InvokeServer(shot()) task.wait(0.3)
return "kind=" .. tostring(c.kind) .. " place=" .. s(RF.Place:InvokeServer(c.id, CFrame.new(0, 6, 28) * CFrame.Angles(0, math.pi / 2, 0)))''')
time.sleep(0.8)
# 6) portail non autorisé : objet quelconque / portail hors de portée
R["6_cross_fake_portal"] = cli(PRE + 'return s(RF.Cross:InvokeServer(workspace.Environment, Vector3.new(0, 3, 0)))')
time.sleep(0.8)
R["6_cross_far_claim"] = cli(PRE + 'local m = Instance.new("Model") return s(RF.Cross:InvokeServer(m, Vector3.new(0, 3, 600)))')
time.sleep(0.8)
# 7) 30 prises sans reset (usage normal espacé) : prises en attente plafonnées
for i in range(30):
    cli(PRE + 'RF.Capture:InvokeServer(shot()) return 1')
    time.sleep(0.75)
R["7_after_30_captures_stats"] = srv(STATS)
R["7_instances"] = srv("return #workspace:GetDescendants()")
# 8) réapparition avec une photo en main : la prise serveur est annulée
cli('local api = game.Players.LocalPlayer.PhotoDemoAPI api:Invoke("aim", true) task.wait(0.5) api:Invoke("shoot") task.wait(3.5) return 1')
time.sleep(0.6)
before = srv(STATS)
srv('game.Players:GetPlayers()[1]:LoadCharacter() return 1')
time.sleep(3.5)
R["8_respawn_with_photo"] = f"avant={before} après={srv(STATS)} état=" + cli('return tostring(game.Players.LocalPlayer:GetAttribute("PhotoState"))')
R["console_tail"] = text("get_console_output", {})[-1200:]
print(text("start_stop_play", {"is_start": False}))
out = pathlib.Path(next((a.split("=", 1)[1] for a in sys.argv if a.startswith("--out=")), "art/captures/gate-02b"))
out.mkdir(parents=True, exist_ok=True)
(out / "security.json").write_text(json.dumps(R, indent=1, ensure_ascii=False), encoding="utf-8")
print(json.dumps(R, indent=1, ensure_ascii=False))
