"""LIMI — parcours de démonstration Gate 02E, piloté UNIQUEMENT par des entrées joueur.

Parcours : spawn → passage permanent au-dessus de la fosse → tableau → visée/photo →
tirage récupéré → aperçu/pose au sol → observation (pas de côté, angles) → approche →
traversée → marche dans la cour.
Entrées réelles MCP (user_keyboard_input / user_mouse_input) : W/A/S/D, ←/→ tourner,
Page préc./suiv. incliner (outil de dev, attribut Workspace LIMIDevPitchKeys), clic droit
viser, clic gauche déclencher, E poser/confirmer. Le script LIT la caméra (observation)
pour corriger le cap, comme un joueur. Aucune téléportation, aucune PhotoDemoAPI.
Un journal de traversée côté client (lecture seule) mesure la continuité.
    python tools/demo_run.py [--out=dossier] [--tag=nom]
"""
import json
import math
import pathlib
import subprocess
import sys
import time

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from studio_mcp import Studio  # noqa: E402

ARG = {a.split("=", 1)[0]: a.split("=", 1)[1] for a in sys.argv[1:] if "=" in a}
OUT = pathlib.Path(ARG.get("--out", "art/captures/gate-02e/run"))
TAG = ARG.get("--tag", "demo")
OUT.mkdir(parents=True, exist_ok=True)
st = Studio()
LOG = {}
segs = []


def text(n, a):
    return "\n".join(c.get("text", "") for c in st.call(n, a).get("content", []))


def observe(code):
    return text("execute_luau", {"datamodel_type": "Client", "code": code})


def keys(actions):
    return text("user_keyboard_input", {"datamodel_type": "Client", "actions": actions})


def hold(k, ms):
    keys([{"action": "keyDown", "key_code": k}, {"action": "wait", "wait_time_ms": int(ms)}, {"action": "keyUp", "key_code": k}])


def tap(k):
    keys([{"action": "keyPress", "key_code": k}])


def mouse(actions):
    return text("user_mouse_input", {"datamodel_type": "Client", "actions": [{"action": "moveTo", "x": 598, "y": 314}] + actions})


def look():
    s = observe('local c = workspace.CurrentCamera.CFrame local l, p = c.LookVector, c.Position '
                'return string.format("%.4f %.4f %.4f %.2f %.2f %.2f", l.X, l.Y, l.Z, p.X, p.Y, p.Z)')
    v = [float(x) for x in s.split()]
    return math.degrees(math.atan2(-v[0], v[2])), math.degrees(math.asin(max(-1, min(1, v[1])))), (-v[3], v[4], v[5])


def turn_to(target, tol=2.5):
    for _ in range(12):
        yaw = look()[0]
        d = (target - yaw + 540) % 360 - 180
        if abs(d) <= tol:
            return
        hold("Right" if d > 0 else "Left", min(900, max(25, abs(d) / 115 * 1000)))
        time.sleep(0.12)


def pitch_to(target, tol=1.5):
    for _ in range(10):
        p = look()[1]
        d = target - p
        if abs(d) <= tol:
            return
        hold("PageUp" if d > 0 else "PageDown", min(900, max(20, abs(d) / 70 * 1000)))
        time.sleep(0.1)


def face_point(x, y, z, z_off=0.0):
    _, _, (px, py, pz) = look()
    turn_to(math.degrees(math.atan2(x - px, z - pz)))
    pitch_to(math.degrees(math.atan2(y - py, math.hypot(x - px, z - pz))))


def walk_to(x, z, tol=0.8):
    for _ in range(10):
        _, _, (px, _, pz) = look()
        d = math.hypot(x - px, z - pz)
        if d <= tol:
            return
        turn_to(math.degrees(math.atan2(x - px, z - pz)), tol=3)
        hold("W", min(2500, d / 16 * 1000 * (0.9 if d > 6 else 0.6)))
        time.sleep(0.3)


def state():
    return observe('local p = game.Players.LocalPlayer return tostring(p:GetAttribute("PhotoState")) .. " kind=" .. tostring(p:GetAttribute("PhotoLastKind")) .. " err=" .. tostring(p:GetAttribute("PhotoLastPlaceErr"))')


def shoot():
    mouse([{"action": "mouseButtonDown", "mouse_button": "right"}, {"action": "wait", "wait_time_ms": 900},
           {"action": "mouseButtonClick", "mouse_button": "left"}, {"action": "wait", "wait_time_ms": 300},
           {"action": "mouseButtonUp", "mouse_button": "right"}])
    time.sleep(3.4)
    return state()


def rec(on):
    r = text("video_capture", {"datamodel_type": "Client", "is_start": on})
    if not on:
        segs.append(json.loads(r)["artifacts"]["video"])


def cross_log():
    return observe('local v = game.Players.LocalPlayer:GetAttribute("PhotoCrossLog") return tostring(v)')


print(text("start_stop_play", {"is_start": True}))
time.sleep(8)
text("execute_luau", {"datamodel_type": "Server", "code": 'workspace:SetAttribute("LIMIDevPitchKeys", true) return 1'})
time.sleep(0.5)
LOG["spawn"] = look()

# ── 1) le passage : traverser la fosse à pied ────────────────────────────────────
rec(True)
time.sleep(1.0)
walk_to(-5, 18.5)
face_point(-5, 4.2, 40)
hold("W", 1350)  # tout le tablier d'une traite
time.sleep(0.4)
LOG["1_after_passage"] = look()[2]
# ── 2) le tableau ─────────────────────────────────────────────────────────────────
walk_to(-10.5, 39.5)
face_point(-10.5, 5.9, 48)
_, _, (px, _, pz) = look()
if 48 - pz < 8.2:
    hold("S", (8.6 - (48 - pz)) / 16 * 1000)
    time.sleep(0.3)
face_point(-10.5, 5.9, 48)
LOG["2_portal_shot"] = shoot() + " visible=" + observe('return tostring(game.Players.LocalPlayer:GetAttribute("PhotoLastVisible"))')
rec(False)

# ── 3) poser le cliché au sol, l'observer, s'en approcher et le traverser ─────────
rec(True)
walk_to(-10.5, 42.5)
face_point(-4, 0, 42.5)
tap("E")
time.sleep(1.2)
tap("E")
time.sleep(1.8)
LOG["3_after_place"] = state()
# observation : recul, pas de côté en gardant le regard sur l'ouverture
face_point(-4, 3.3, 42.5)
hold("S", 500)
time.sleep(0.3)
for k, ms in (("A", 700), ("D", 1300), ("A", 600)):
    hold(k, ms)
    face_point(-4, 3.3, 42.5)
time.sleep(0.6)
# approche progressive puis traversée en marchant
face_point(2, 4.25, 42.5)
hold("W", 2600)
time.sleep(0.6)
LOG["3_cross_log"] = cross_log()
LOG["3_after_cross"] = observe('local p = workspace.CurrentCamera.CFrame.Position return string.format("monde z=%.1f", p.Z)')
# découverte de la cour : continuer, regarder autour
hold("W", 1500)
hold("Left", 500)
time.sleep(0.4)
hold("Right", 900)
time.sleep(1.0)
rec(False)

LOG["console"] = text("get_console_output", {})[-1000:]
print(text("start_stop_play", {"is_start": False}))
lst = OUT / "_segs.txt"
lst.write_text("\n".join(f"file '{pathlib.Path(s).as_posix()}'" for s in segs))
subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "concat", "-safe", "0", "-i", str(lst), "-c", "copy", str(OUT / f"{TAG}_raw.mp4")], check=True)
lst.unlink()
(OUT / f"{TAG}.json").write_text(json.dumps(LOG, indent=1, ensure_ascii=False), encoding="utf-8")
print(json.dumps(LOG, indent=1, ensure_ascii=False))
