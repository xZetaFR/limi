"""LIMI — test de franchissement des coupures (Gate 01C). Repère salle : x_monde = -x_salle.
Pour chaque rive : élan depuis la plateforme d'entrée, saut au bord (plusieurs
timings), mesure de la plus grande distance atteinte au-dessus du niveau des rives
et de la position finale. Plus le pathfinding serveur entrée → sortie.
    python tools/jumptest_gaps.py
"""
import pathlib
import sys
import time

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from studio_mcp import Studio  # noqa: E402

st = Studio()


def text(name, args):
    return "\n".join(c.get("text", "") for c in st.call(name, args).get("content", []))


def srv(code):
    return text("execute_luau", {"datamodel_type": "Server", "code": code})


def cli(code):
    return text("execute_luau", {"datamodel_type": "Client", "code": code})


print(text("start_stop_play", {"is_start": True}))
time.sleep(7)
print("path entrée→sortie :", srv("""local p = game:GetService("PathfindingService"):CreatePath({AgentCanJump = true})
p:ComputeAsync(Vector3.new(0, 3, 10), Vector3.new(0, 3, 44)) return tostring(p.Status)"""))
for x in (-18, 18):
    for jump_ms in (560, 620, 680):
        srv(f"""local c = game.Players:GetPlayers()[1].Character local p = Vector3.new({-x}, 3, 14)
c:PivotTo(CFrame.lookAt(p, p + Vector3.new(0, 0, 1))) c.HumanoidRootPart.AssemblyLinearVelocity = Vector3.zero
_G.best = -1e9 _G.done = false
task.spawn(function() local h = c.HumanoidRootPart local t0 = os.clock()
  while os.clock() - t0 < 3 do if h.Position.Y > 2.5 then _G.best = math.max(_G.best, h.Position.Z) end task.wait() end
  _G.done = true end) return 1""")
        cli('local h = game.Players.LocalPlayer.Character.Head.Position workspace.CurrentCamera.CFrame = CFrame.lookAt(h, h + Vector3.new(0, 0, 1)) return 1')
        text("user_keyboard_input", {"datamodel_type": "Client", "actions": [
            {"action": "keyDown", "key_code": "W"}, {"action": "wait", "wait_time_ms": jump_ms},
            {"action": "keyPress", "key_code": "Space"}, {"action": "wait", "wait_time_ms": 1400},
            {"action": "keyUp", "key_code": "W"}]})
        time.sleep(1.5)
        print(f"rive x={x} saut à {jump_ms} ms :", srv('local h = game.Players:GetPlayers()[1].Character.HumanoidRootPart.Position '
              'return string.format("z max au-dessus du niveau = %.1f ; final y=%.1f z=%.1f", _G.best, h.Y, h.Z)'))
print(text("start_stop_play", {"is_start": False}))
