"""LIMI — parcours de démonstration piloté UNIQUEMENT par des entrées joueur (Gate 02B).

Aucune téléportation, aucune PhotoDemoAPI, aucun repositionnement : depuis le spawn,
le script envoie de vraies entrées (MCP user_keyboard_input / user_mouse_input) :
  W/S marche, ←/→ tourner (contrôle Roblox par défaut), Page préc./suiv. incliner la vue (outil de dev,
  activé par l'attribut Workspace LIMIDevPitchKeys), clic droit maintenu = viser, clic gauche = déclencher,
  E poser/confirmer, R pivoter, molette distance, Q annuler.
Les orientations sont corrigées en boucle fermée : le script LIT la direction de la
caméra (observation) puis tape les flèches — comme un joueur qui ajuste son cadrage.
Enregistrement vidéo par segments (limite ≈ 30 s de l'outil), sans coupe dans l'action :
chaque segment reprend exactement où le précédent s'arrête.
    python tools/manual_run.py → art/captures/gate-02b/manual_run.mp4 + manual_run.json
"""
import json
import math
import pathlib
import subprocess
import sys
import time

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from studio_mcp import Studio  # noqa: E402

OUT = pathlib.Path(next((a.split("=", 1)[1] for a in sys.argv if a.startswith("--out=")), "art/captures/gate-02b"))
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
    s = observe('local l = workspace.CurrentCamera.CFrame.LookVector local p = workspace.CurrentCamera.CFrame.Position '
                'return string.format("%.4f %.4f %.4f %.2f %.2f %.2f", l.X, l.Y, l.Z, p.X, p.Y, p.Z)')
    v = [float(x) for x in s.split()]
    yaw = math.degrees(math.atan2(-v[0], v[2]))  # repère salle : +x salle = droite, +z = avant
    pitch = math.degrees(math.asin(max(-1, min(1, v[1]))))
    return yaw, pitch, (-v[3], v[4], v[5])


def turn_to(target_yaw, tol=2.5):
    """Tourne (flèches ←/→) jusqu'au lacet visé (repère salle, 0 = +z, + = droite)."""
    for _ in range(12):
        yaw, _, _ = look()
        d = (target_yaw - yaw + 540) % 360 - 180
        if abs(d) <= tol:
            return yaw
        ms = min(900, max(25, abs(d) / 115 * 1000))
        hold("Right" if d > 0 else "Left", ms)
        time.sleep(0.15)
    return look()[0]


def pitch_to(target, tol=1.5):
    for _ in range(10):
        _, p, _ = look()
        d = target - p
        if abs(d) <= tol:
            return p
        hold("PageUp" if d > 0 else "PageDown", min(900, max(20, abs(d) / 70 * 1000)))
        time.sleep(0.1)
    return look()[1]


def face_point(x, y, z):
    _, _, (px, py, pz) = look()
    yaw = math.degrees(math.atan2(x - px, z - pz))
    dist = math.hypot(x - px, z - pz)
    turn_to(yaw)
    pitch_to(math.degrees(math.atan2(y - py, dist)))


def walk_to(x, z, tol=0.8):
    """Marche (W) vers un point du sol en corrigeant le cap (repère salle)."""
    for _ in range(8):
        _, _, (px, _, pz) = look()
        d = math.hypot(x - px, z - pz)
        if d <= tol:
            return
        turn_to(math.degrees(math.atan2(x - px, z - pz)), tol=3)
        hold("W", min(2500, d / 16 * 1000 * (0.9 if d > 6 else 0.6)))  # moins d'élan à l'approche
        time.sleep(0.35)


def state():
    return observe('local p = game.Players.LocalPlayer return tostring(p:GetAttribute("PhotoState")) .. " kind=" .. tostring(p:GetAttribute("PhotoLastKind")) .. " err=" .. tostring(p:GetAttribute("PhotoLastPlaceErr"))')


def shoot():
    mouse([{"action": "mouseButtonDown", "mouse_button": "right"}, {"action": "wait", "wait_time_ms": 900},
           {"action": "mouseButtonClick", "mouse_button": "left"}, {"action": "wait", "wait_time_ms": 300},
           {"action": "mouseButtonUp", "mouse_button": "right"}])
    time.sleep(3.4)
    return state()


def scroll(n):
    act = "scrollDown" if n < 0 else "scrollUp"
    mouse([{"action": act} for _ in range(abs(n))])


def rec(on):
    r = text("video_capture", {"datamodel_type": "Client", "is_start": on})
    if not on:
        segs.append(json.loads(r)["artifacts"]["video"])


print(text("start_stop_play", {"is_start": True}))
time.sleep(8)
# outil de dev : active les touches d'inclinaison (désactivées pour les joueurs)
text("execute_luau", {"datamodel_type": "Server", "code": 'workspace:SetAttribute("LIMIDevPitchKeys", true) return 1'})
time.sleep(0.5)
LOG["spawn"] = look()

# ── Segment 1 : le fragment (escalier) ──────────────────────────────────────────
rec(True)
time.sleep(1.2)
face_point(34.35, 6.5, 28)  # tourner vers l'escalier de l'alcôve depuis le spawn
LOG["1_stair_shot"] = shoot()
face_point(0, 0, 26)  # se retourner vers la fosse, regard vers le sol
walk_to(0, 15.2)
face_point(0, -1, 26)
tap("E")
time.sleep(0.6)


def ghost():
    """Observation de l'aperçu : centre (repère salle) et écart d'alignement à l'axe Z (°)."""
    r = observe('local g = workspace.CurrentCamera:FindFirstChild("PhotoPreview") if not g then return "none" end '
                'local cf = g:GetPivot() local l = cf.LookVector return string.format("%.2f %.2f %.3f %.3f", -cf.X, cf.Z, l.X, l.Z)')
    if r == "none":
        return None
    gx, gz, lx, lz = [float(v) for v in r.split()]
    ang = abs(math.degrees(math.atan2(lx, lz))) % 180
    return gx, gz, min(ang, 180 - ang)


for _ in range(10):  # molette : amener le centre de l'escalier au milieu de la fosse (z ≈ 28)
    g = ghost()
    if not g or abs(g[1] - 28) < 0.6:
        break
    scroll(int(round(-(g[1] - 28))))
    time.sleep(0.3)
for _ in range(12):  # R par crans de 15° jusqu'à l'aimantation aux axes (aide ±20°)
    g = ghost()
    if g and g[2] < 1:
        break
    tap("R")
    time.sleep(0.3)
LOG["1_preview"] = ghost()
time.sleep(0.6)
tap("E")
time.sleep(1.5)
LOG["1_after_place"] = state()
rec(False)

# ── Segment 2 : traverser l'escalier posé ───────────────────────────────────────
rec(True)
face_point(0, 3.5, 44)
hold("W", 1900)
time.sleep(0.8)
LOG["2_after_crossing"] = look()[2]
# vers le tableau gauche : se placer devant lui à ~8,5 studs
walk_to(-10.5, 39.5)
face_point(-10.5, 5.9, 48)
_, _, (px, _, pz) = look()
if 48 - pz < 8.2:  # trop près : le tableau déborderait du cadre → reculer (S)
    hold("S", (8.6 - (48 - pz)) / 16 * 1000)
    time.sleep(0.4)
face_point(-10.5, 5.9, 48)
LOG["2_portal_shot_from"] = look()
LOG["2_portal_shot"] = shoot() + " visible=" + observe('return tostring(game.Players.LocalPlayer:GetAttribute("PhotoLastVisible"))')
rec(False)

# ── Segment 3 : poser le cliché-portail sur le sol libre et le traverser ─────
rec(True)
walk_to(-10.5, 42.5)
face_point(-4, 0, 42.5)  # viser le sol libre de la plateforme, de côté (sens de traversée +x salle)
tap("E")
time.sleep(1.2)
if "--diag" in sys.argv:  # diagnostic uniquement (lecture), jamais dans le parcours final
    LOG["3_diag_preview"] = observe('return tostring(game.Players.LocalPlayer.PhotoDemoAPI:Invoke("preview"))')
    LOG["3_diag_from"] = look()
tap("E")
time.sleep(1.6)
LOG["3_after_portal_place"] = state()
face_point(2, 3.5, 42.5)
time.sleep(1.2)
hold("W", 1400)
time.sleep(2.5)
LOG["3_after_portal"] = observe('local p = workspace.CurrentCamera.CFrame.Position return string.format("monde z=%.1f (cour ≈ 600) cross=%s", p.Z, tostring(game.Players.LocalPlayer:GetAttribute("PhotoLastCross")))')
rec(False)

# ── Segment 4 : photo ordinaire bloquante (dans la cour : mur d'enceinte) ───────
rec(True)
face_point(30, 5, 646)  # mur droit de la cour (repère salle ; la cour est à z+600)
LOG["4_wall_shot"] = shoot()
_, _, (px, _, pz) = look()
face_point(px, 0, pz + 9)
tap("E")
time.sleep(1.2)
tap("E")
time.sleep(1.6)
LOG["4_after_plain_place"] = state()
face_point(px, 3.5, pz + 20)
hold("W", 1600)
time.sleep(0.6)
LOG["4_blocked_pos"] = look()[2]
time.sleep(1.5)
rec(False)

LOG["console"] = text("get_console_output", {})[-1000:]
print(text("start_stop_play", {"is_start": False}))
lst = OUT / "_segs.txt"
lst.write_text("\n".join(f"file '{pathlib.Path(s).as_posix()}'" for s in segs))
subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "concat", "-safe", "0", "-i", str(lst), "-c", "copy", str(OUT / "manual_run_raw.mp4")], check=True)
lst.unlink()
(OUT / "manual_run.json").write_text(json.dumps(LOG, indent=1, ensure_ascii=False), encoding="utf-8")
print(json.dumps(LOG, indent=1, ensure_ascii=False))
