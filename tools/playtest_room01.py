"""LIMI — tests Play de la Salle 01 (Gate 01B), via Roblox Studio MCP.

    python tools/playtest_room01.py [out_dir]

Lance Play, exécute les tests, enregistre une vidéo client, mesure les
performances, puis arrête Play. Coordonnées en repère salle (gauche du joueur =
-X) converties en monde (x_monde = -x_salle). Déplacements et sauts par vraies
entrées clavier (W / Espace) ; trajets longs par character_navigation.
Résultats : JSON imprimé + <out_dir>/playtest.json.
"""
import json
import pathlib
import sys
import time

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from studio_mcp import Studio  # noqa: E402

OUT = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else "art/captures/gate-01b/play")
OUT.mkdir(parents=True, exist_ok=True)
st = Studio()
R = {}


def text(name, args):
    return "\n".join(c.get("text", "") for c in st.call(name, args).get("content", []))


def srv(code):
    return text("execute_luau", {"datamodel_type": "Server", "code": code})


def cli(code):
    return text("execute_luau", {"datamodel_type": "Client", "code": code})


def keys(actions):
    return text("user_keyboard_input", {"datamodel_type": "Client", "actions": actions})


def W(x):  # repère salle -> monde
    return -x


def place(x, y, z, dx, dz):
    """Téléporte le personnage (repère salle) et oriente caméra + corps vers (dx, dz)."""
    srv(f"""local c = game.Players:GetPlayers()[1].Character
local p = Vector3.new({W(x)}, {y}, {z})
c:PivotTo(CFrame.lookAt(p, p + Vector3.new({W(dx)}, 0, {dz})))
c.HumanoidRootPart.AssemblyLinearVelocity = Vector3.zero
return 1""")
    cli(f"""local cam = workspace.CurrentCamera
local h = game.Players.LocalPlayer.Character.Head.Position
cam.CFrame = CFrame.lookAt(h, h + Vector3.new({W(dx)}, 0, {dz}))
return 1""")
    time.sleep(0.6)


TRACK = """local c = game.Players:GetPlayers()[1].Character
local hrp = c.HumanoidRootPart
local maxY, t0 = -1e9, os.clock()
while os.clock() - t0 < %s do maxY = math.max(maxY, hrp.Position.Y) task.wait() end
local p = hrp.Position
return string.format('{"x":%%.2f,"y":%%.2f,"z":%%.2f,"maxY":%%.2f}', -p.X, p.Y, p.Z, maxY)"""


def pos():
    return json.loads(srv(TRACK % "0.05"))


def nav(x, y, z):
    return text("character_navigation", {"datamodel_type": "Client", "x": W(x), "y": y, "z": z})


def main():
    print(text("start_stop_play", {"is_start": True}))
    time.sleep(8)
    print(text("video_capture", {"datamodel_type": "Client", "is_start": True}))

    # T1 — apparition et hauteur d'œil
    R["T1_spawn"] = json.loads(cli("""local p = game.Players.LocalPlayer
local c = p.Character or p.CharacterAdded:Wait()
c:WaitForChild("HumanoidRootPart") task.wait(1)
local cam = workspace.CurrentCamera
return string.format('{"eyeY":%.2f,"z":%.2f,"lookZ":%.2f}', cam.CFrame.Position.Y, cam.CFrame.Position.Z, cam.CFrame.LookVector.Z)"""))
    time.sleep(2.5)  # plan fixe pour la capture Play

    # T2 — depuis l'apparition réelle (sans téléportation), marcher droit devant
    # avec la vraie touche W : le joueur doit tomber dans la fosse
    keys([{"action": "keyDown", "key_code": "W"}, {"action": "wait", "wait_time_ms": 1600},
          {"action": "keyUp", "key_code": "W"}, {"action": "wait", "wait_time_ms": 1500}])
    R["T2_walk_into_pit"] = pos()

    # T3 — remontée de fosse par l'escalier de service
    R["T3_pit_recovery_nav"] = nav(-16, 0, 15)
    R["T3_pit_recovery_pos"] = pos()

    # T4 — saut en course au bord de la fosse (W + Espace) : doit retomber dans la fosse
    place(0, 3, 12, 0, 1)
    keys([{"action": "keyDown", "key_code": "W"}, {"action": "wait", "wait_time_ms": 430},
          {"action": "keyPress", "key_code": "Space"}, {"action": "wait", "wait_time_ms": 1200},
          {"action": "keyUp", "key_code": "W"}, {"action": "wait", "wait_time_ms": 1200}])
    R["T4_running_jump_across"] = pos()
    nav(-16, 0, 15)

    # T5/T6 — tentatives d'accès direct à la passerelle (rive entrée puis rive sortie)
    for name, (z, dz) in {"T5_jump_to_catwalk_from_entrance": (18.6, 0.6),
                          "T6_jump_to_catwalk_from_exit": (37.4, -0.6)}.items():
        best = None
        for attempt in range(3):
            place(21.5 + attempt, 3, z, 1, dz)
            st.call("user_keyboard_input", {"datamodel_type": "Client", "actions": [
                {"action": "keyDown", "key_code": "W"}, {"action": "wait", "wait_time_ms": 120},
                {"action": "keyPress", "key_code": "Space"}, {"action": "wait", "wait_time_ms": 700},
                {"action": "keyPress", "key_code": "Space"}, {"action": "wait", "wait_time_ms": 900},
                {"action": "keyUp", "key_code": "W"}]})
            p = json.loads(srv(TRACK % "1.5"))
            best = p if best is None or p["maxY"] > best["maxY"] else best
            nav(-16, 0, 15)
        R[name] = best

    # T7 — remontée depuis le fond de l'alcôve (sous la passerelle)
    place(30, -9, 28, -1, 0)
    R["T7_alcove_recovery_nav"] = nav(-16, 0, 15)
    R["T7_alcove_recovery_pos"] = pos()

    # T8 — trois poses de la passerelle (clone de test, non persistant) puis traversée
    for x in (-5, 0, 5):
        srv(f"""local old = workspace:FindFirstChild("_TestPose") if old then old:Destroy() end
local m = workspace.Environment.Room01.Fragments.Fragment_Catwalk:Clone()
m.Name = "_TestPose" m:PivotTo(CFrame.new({W(x)}, 0, 28)) m.Parent = workspace return 1""")
        place(0, 3, 14, 0, 1)
        R[f"T8_pose_x{x}_nav"] = nav(x, 0, 42)
        R[f"T8_pose_x{x}_pos"] = pos()
    R["T9_exit_corridor_nav"] = nav(0, 0, 55)
    R["T9_exit_corridor_pos"] = pos()
    srv('local o = workspace:FindFirstChild("_TestPose") if o then o:Destroy() end return 1')

    # T10 — performances (client, Play solo dans Studio)
    place(0, 3, 10, 0, 1)
    time.sleep(1)
    R["T10_perf"] = json.loads(cli("""local RS = game:GetService("RunService")
local Stats = game:GetService("Stats")
local frames, t0, worst = 0, os.clock(), 0
local conn = RS.RenderStepped:Connect(function(dt) frames += 1 worst = math.max(worst, dt) end)
task.wait(6) conn:Disconnect()
local el = os.clock() - t0
local parts, unions = 0, 0
for _, d in workspace:GetDescendants() do
  if d:IsA("UnionOperation") then unions += 1 elseif d:IsA("BasePart") then parts += 1 end
end
local vp = workspace.CurrentCamera.ViewportSize
return string.format('{"avgFps":%.1f,"worstFrameMs":%.1f,"memMb":%.0f,"parts":%d,"unions":%d,"instances":%d,"viewport":"%dx%d"}',
  frames / el, worst * 1000, Stats:GetTotalMemoryUsageMb(), parts, unions, #workspace:GetDescendants(), vp.X, vp.Y)"""))

    vid = text("video_capture", {"datamodel_type": "Client", "is_start": False})
    R["video"] = vid
    print(text("start_stop_play", {"is_start": False}))
    (OUT / "playtest.json").write_text(json.dumps(R, indent=1, ensure_ascii=False), encoding="utf-8")
    print(json.dumps(R, indent=1, ensure_ascii=False))


if __name__ == "__main__":
    main()
