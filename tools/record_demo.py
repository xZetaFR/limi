"""LIMI — enregistrement vidéo réel de la démo PhotoSystem (Gate 02), en Play.
video_capture plafonne à ~30 s : 3 segments enregistrés puis concaténés (ffmpeg).
Les actions passent par le vrai code (API locale de la démo) ; déplacements au
clavier (W). Les placements du joueur entre segments sont des téléportations de
mise en scène (hors cadre de la mécanique).
    python tools/record_demo.py  → art/captures/gate-02b/demo_parcours.mp4
"""
import json
import pathlib
import subprocess
import sys
import time

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from studio_mcp import Studio  # noqa: E402

OUT = pathlib.Path("art/captures/gate-02b")
st = Studio()


def text(n, a):
    return "\n".join(c.get("text", "") for c in st.call(n, a).get("content", []))


def srv(c):
    return text("execute_luau", {"datamodel_type": "Server", "code": c})


def cli(c):
    return text("execute_luau", {"datamodel_type": "Client", "code": c})


def api(cmd, arg=None):
    a = "nil" if arg is None else (("true" if arg else "false") if isinstance(arg, bool) else json.dumps(arg))
    return cli(f'return tostring(game.Players.LocalPlayer.PhotoDemoAPI:Invoke("{cmd}", {a}))')


def stand(x, z, look):
    srv(f"local c=game.Players:GetPlayers()[1].Character local p=Vector3.new({-x},3,{z}) c:PivotTo(CFrame.lookAt(p,Vector3.new({-look[0]},3,{look[2]}))) c.HumanoidRootPart.AssemblyLinearVelocity=Vector3.zero return 1")
    time.sleep(0.3)
    face(look)


def face(look):
    cli(f"local h=game.Players.LocalPlayer.Character.Head.Position workspace.CurrentCamera.CFrame=CFrame.lookAt(h,Vector3.new({-look[0]},{look[1]},{look[2]})) return 1")
    time.sleep(0.2)


def walk(ms):
    text("user_keyboard_input", {"datamodel_type": "Client", "actions": [
        {"action": "keyDown", "key_code": "W"}, {"action": "wait", "wait_time_ms": ms}, {"action": "keyUp", "key_code": "W"}]})


def rec(on):
    r = text("video_capture", {"datamodel_type": "Client", "is_start": on})
    return json.loads(r)["artifacts"]["video"] if not on else None


def shoot():
    api("aim", True)
    time.sleep(1.2)
    api("shoot")
    time.sleep(3.8)


print(text("start_stop_play", {"is_start": True}))
time.sleep(8)
segs = []

# Segment 1 — fragment : l'escalier de l'alcôve devient un passage
stand(-8, 14, (34.35, 6.5, 28))
rec(True)
time.sleep(1.5)
shoot()
stand(0, 15.5, (0, 0, 28))
face((0, -1, 30))
api("key", "PhotoPlace")
time.sleep(0.8)
for _ in range(7):
    api("key", "PhotoRotate")
    time.sleep(0.18)
for d in (-9, -9, -9):
    api("wheel", d)
    time.sleep(0.25)
time.sleep(0.8)
api("key", "PhotoPlace")
time.sleep(1.0)
face((0, 3, 44))
walk(2400)
time.sleep(1.0)
segs.append(rec(False))

# Segment 2 — portail : le tableau gauche, puis la cour réelle
stand(-10.5, 39.5, (-10.5, 5.9, 48))
rec(True)
time.sleep(0.8)
face((-10.5, 5.9, 48))
shoot()
stand(2, 38, (2, 0, 43))
face((2, -0.5, 42.5))
api("key", "PhotoPlace")
time.sleep(1.5)
api("key", "PhotoPlace")
time.sleep(1.2)
face((2, 3.5, 48))
time.sleep(1.2)
walk(2600)
time.sleep(3.5)
segs.append(rec(False))

# Segment 3 — photo ordinaire : une porte photographiée reste un mur ; reset
api("key", "PhotoReset")
time.sleep(3)
stand(0, 12, (0, 5, 0))
rec(True)
time.sleep(0.8)
shoot()
face((0, -1.5, 5))
api("key", "PhotoPlace")
time.sleep(1.2)
api("key", "PhotoPlace")
time.sleep(1.0)
face((0, 3, 0))
walk(2000)
time.sleep(1.5)
api("key", "PhotoReset")
time.sleep(2.5)
segs.append(rec(False))
print(text("start_stop_play", {"is_start": False}))

lst = OUT / "_segments.txt"
lst.write_text("\n".join(f"file '{pathlib.Path(s).as_posix()}'" for s in segs))
subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "concat", "-safe", "0", "-i", str(lst), "-c", "copy", str(OUT / "demo_parcours.mp4")], check=True)
lst.unlink()
print("vidéo :", OUT / "demo_parcours.mp4", segs)
