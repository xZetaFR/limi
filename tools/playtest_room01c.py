"""LIMI — tests Play Gate 01C (une session, ~2 min). Repère salle : x_monde = -x_salle.
    python tools/playtest_room01c.py [out_json]
"""
import json
import pathlib
import sys
import time

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from studio_mcp import Studio  # noqa: E402

st = Studio()
OUT = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else "art/captures/gate-01c/playtest.json")
OUT.parent.mkdir(parents=True, exist_ok=True)
R = {}


def text(name, args):
    return "\n".join(c.get("text", "") for c in st.call(name, args).get("content", []))


def srv(code):
    return text("execute_luau", {"datamodel_type": "Server", "code": code})


def cli(code):
    return text("execute_luau", {"datamodel_type": "Client", "code": code})


POS = ('local h = game.Players:GetPlayers()[1].Character.HumanoidRootPart.Position '
       'return string.format("x=%.1f y=%.1f z=%.1f", -h.X, h.Y, h.Z)')


def path(a, b):  # pathfinding serveur, agent par défaut (R 2, H 5, saut autorisé)
    return srv(f"""local p = game:GetService("PathfindingService"):CreatePath({{AgentCanJump = true}})
p:ComputeAsync(Vector3.new({-a[0]}, {a[1]}, {a[2]}), Vector3.new({-b[0]}, {b[1]}, {b[2]}))
return tostring(p.Status)""")


def tp(x, y, z, dx, dz):
    srv(f"""local c = game.Players:GetPlayers()[1].Character
local p = Vector3.new({-x}, {y}, {z})
c:PivotTo(CFrame.lookAt(p, p + Vector3.new({-dx}, 0, {dz})))
c.HumanoidRootPart.AssemblyLinearVelocity = Vector3.zero return 1""")
    cli(f"""local h = game.Players.LocalPlayer.Character.Head.Position
workspace.CurrentCamera.CFrame = CFrame.lookAt(h, h + Vector3.new({-dx}, 0, {dz})) return 1""")
    time.sleep(0.5)


def run_jump():
    text("user_keyboard_input", {"datamodel_type": "Client", "actions": [
        {"action": "keyDown", "key_code": "W"}, {"action": "wait", "wait_time_ms": 250},
        {"action": "keyPress", "key_code": "Space"}, {"action": "wait", "wait_time_ms": 1300},
        {"action": "keyUp", "key_code": "W"}]})
    time.sleep(1.2)
    return srv(POS)


def nav(x, y, z):
    return text("character_navigation", {"datamodel_type": "Client", "x": -x, "y": y, "z": z})


print(text("start_stop_play", {"is_start": True}))
time.sleep(7)
R["spawn"] = cli('local c = workspace.CurrentCamera return string.format("eyeY=%.2f look=%s", c.CFrame.Position.Y, tostring(c.CFrame.LookVector))')

# chemins (pathfinding serveur) — aucun ne doit exister sans photo
R["path_entrance_to_exit"] = path((0, 3, 10), (0, 3, 44))
R["path_left_ledge_to_exit"] = path((-18, 3, 24), (-18, 3, 40))
R["path_right_ledge_to_exit"] = path((18, 3, 24), (18, 3, 40))
R["path_entrance_to_stair_source"] = path((0, 3, 10), (34.35, 11, 28))

# sauts réels (clavier) : bout de rive -> sortie ; rive droite -> escalier source
tp(-18, 3, 22.5, 0, 1)
R["jump_left_ledge_end_to_exit"] = run_jump()
nav(-4, 0, 14)
tp(18, 3, 22.5, 0, 1)
R["jump_right_ledge_end_to_exit"] = run_jump()
nav(-4, 0, 14)
tp(22.5, 3, 24, 1, 0.3)
R["jump_right_ledge_to_stair_source"] = run_jump()

# remontée de fosse (depuis le fond, puis depuis le fond de l'alcôve)
tp(0, -9, 30, 0, -1)
R["pit_recovery_nav"] = nav(-4, 0, 14)
R["pit_recovery_pos"] = srv(POS)
tp(31, -9, 28, -1, 0)
nav(-4, 0, 14)
R["alcove_recovery_nav"] = nav(-4, 0, 14)
R["alcove_recovery_pos"] = srv(POS)

# escalier photographié posé en travers du vide (clone de test), 3 positions
for x in (-5, 0, 5):
    srv(f"""local o = workspace:FindFirstChild("_TestPose") if o then o:Destroy() end
local m = workspace.Environment.Room01.Fragments.Fragment_Stair:Clone()
m.Name = "_TestPose" m:PivotTo(CFrame.new({-x}, 0, 28)) m.Parent = workspace return 1""")
    tp(0, 3, 14, 0, 1)
    R[f"pose_x{x}_nav"] = nav(x, 0, 42)
    R[f"pose_x{x}_pos"] = srv(POS)
srv('local o = workspace:FindFirstChild("_TestPose") if o then o:Destroy() end return 1')

# performances (client, Play solo)
tp(-2.5, 3, 10, 7.5, 30)
time.sleep(1)
R["perf"] = cli("""local RS = game:GetService("RunService")
local n, t0, worst = 0, os.clock(), 0
local c = RS.RenderStepped:Connect(function(dt) n += 1 worst = math.max(worst, dt) end)
task.wait(5) c:Disconnect()
local parts = 0 for _, d in workspace:GetDescendants() do if d:IsA("BasePart") then parts += 1 end end
local vp = workspace.CurrentCamera.ViewportSize
return string.format("avgFps=%.1f worstMs=%.1f parts=%d mem=%.0fMB viewport=%dx%d", n / (os.clock() - t0), worst * 1000, parts,
  game:GetService("Stats"):GetTotalMemoryUsageMb(), vp.X, vp.Y)""")
print(text("start_stop_play", {"is_start": False}))
OUT.write_text(json.dumps(R, indent=1, ensure_ascii=False), encoding="utf-8")
print(json.dumps(R, indent=1, ensure_ascii=False))
