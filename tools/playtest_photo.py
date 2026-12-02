"""LIMI — tests Play du PhotoSystem (Gate 02). Pilote la démo via l'API locale
(PhotoDemoAPI) : prises de vue, aperçus et poses passent par le vrai code ; les
déplacements utilisent le clavier (W). Repère salle Room01 : x_monde = -x_salle.
    python tools/playtest_photo.py [out_dir]
Produit <out_dir>/playtest.json et la vidéo du parcours principal.
"""
import json
import pathlib
import shutil
import sys
import time

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from studio_mcp import Studio  # noqa: E402

OUT = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else "art/captures/gate-02/play")
OUT.mkdir(parents=True, exist_ok=True)
st = Studio()
R = {}


def text(name, args):
    return "\n".join(c.get("text", "") for c in st.call(name, args).get("content", []))


def srv(code):
    return text("execute_luau", {"datamodel_type": "Server", "code": code})


def cli(code):
    return text("execute_luau", {"datamodel_type": "Client", "code": code})


def api(cmd, arg=None):
    a = "nil" if arg is None else (("true" if arg else "false") if isinstance(arg, bool) else json.dumps(arg))
    return cli(f'return tostring(game.Players.LocalPlayer.PhotoDemoAPI:Invoke("{cmd}", {a}))')


def W(x):
    return -x


def stand(x, z, look):
    """Téléporte (harnais de test) en repère salle et oriente le regard vers `look` (x, y, z salle)."""
    srv(f"""local c = game.Players:GetPlayers()[1].Character local p = Vector3.new({W(x)}, 3, {z})
c:PivotTo(CFrame.lookAt(p, Vector3.new({W(look[0])}, 3, {look[2]}))) c.HumanoidRootPart.AssemblyLinearVelocity = Vector3.zero return 1""")
    time.sleep(0.4)
    face(look)


def face(look):
    cli(f"""local h = game.Players.LocalPlayer.Character.Head.Position
workspace.CurrentCamera.CFrame = CFrame.lookAt(h, Vector3.new({W(look[0])}, {look[1]}, {look[2]})) return 1""")
    time.sleep(0.3)


def pos():
    return srv('local h = game.Players:GetPlayers()[1].Character.HumanoidRootPart.Position return string.format("salle x=%.1f y=%.1f z=%.1f", -h.X, h.Y, h.Z)')


def last():
    return cli('local p = game.Players.LocalPlayer return string.format("kind=%s visible=%s captureMs=%s placeMs=%s", tostring(p:GetAttribute("PhotoLastKind")), tostring(p:GetAttribute("PhotoLastVisible")), tostring(p:GetAttribute("PhotoLastCaptureMs")), tostring(p:GetAttribute("PhotoLastPlaceMs")))')


def photo():
    api("aim", True)
    time.sleep(0.6)
    api("shoot")
    time.sleep(3.6)
    return api("state") + " " + last()


def walk(ms):
    text("user_keyboard_input", {"datamodel_type": "Client", "actions": [
        {"action": "keyDown", "key_code": "W"}, {"action": "wait", "wait_time_ms": ms}, {"action": "keyUp", "key_code": "W"}]})
    time.sleep(0.5)


def placed():
    return srv('local f = workspace:FindFirstChild("PhotoPlaced") local n = {} if f then for _, m in f:GetChildren() do table.insert(n, m.Name) end end return #n .. " " .. table.concat(n, ",")')


def instances():
    return srv("return #workspace:GetDescendants()")


print(text("start_stop_play", {"is_start": True}))
time.sleep(8)
R["instances_start"] = instances()
print(text("video_capture", {"datamodel_type": "Client", "is_start": True}))
time.sleep(2.5)  # plan d'ouverture : appareil sorti

# 1) FRAGMENT : l'escalier de l'alcôve, puis pose en travers de la fosse
stand(-8, 14, (34.35, 6.5, 28))
R["1_stair_photo"] = photo()
time.sleep(1.2)
stand(0, 15.5, (0, 0, 28))
face((0, -1, 30))
api("key", "PhotoPlace")
time.sleep(0.6)
# la prise oblique donne un lacet relatif ≈ 72° : 7 × 15° alignent l'escalier sur l'axe de la fosse
for _ in range(7):
    api("key", "PhotoRotate")
api("wheel", -27)
time.sleep(0.8)
R["1_stair_preview"] = api("preview")
api("key", "PhotoPlace")
time.sleep(1.0)
R["1_stair_placed"] = placed()
face((0, 3, 44))
walk(2600)
R["1_after_walk_across"] = pos()

# 2) PORTAIL : photographier le tableau gauche, poser le cliché, le traverser
stand(-10.5, 39.5, (-10.5, 5.9, 48))
R["2_portal_photo"] = photo()
stand(2, 38, (2, 0, 43))
face((2, -0.5, 42.5))
api("key", "PhotoPlace")
time.sleep(0.8)
R["2_portal_preview"] = api("preview")
api("key", "PhotoPlace")
time.sleep(1.2)
R["2_portal_placed"] = placed()
face((2, 3.5, 48))
time.sleep(1.5)
walk(2200)
time.sleep(1.5)
R["2_cross_result"] = cli('return tostring(game.Players.LocalPlayer:GetAttribute("PhotoLastCross"))')
R["2_after_portal"] = srv('local h = game.Players:GetPlayers()[1].Character.HumanoidRootPart.Position return string.format("monde x=%.1f y=%.1f z=%.1f (cour à z≈600)", h.X, h.Y, h.Z)')
time.sleep(2.5)
vid = text("video_capture", {"datamodel_type": "Client", "is_start": False})
R["video"] = vid

# 3) RESET
api("key", "PhotoReset")
time.sleep(3)
R["3_after_reset_pos"] = pos()
R["3_after_reset_placed"] = placed()

# 3b) ÉCHEC DE CAPTURE (chemin d'erreur réel : masquage puis restauration de l'UI)
cli('game.Players.LocalPlayer:SetAttribute("PhotoTestFailNextCapture", true) return 1')
R["3b_capture_failure"] = photo() + " uiRestored=" + cli('return tostring(game.Players.LocalPlayer:GetAttribute("PhotoUIRestored"))')


def align_preview():
    """Tourne par crans de 15° jusqu'à aligner l'escalier sur l'axe Z (±8°)."""
    out = ""
    for _ in range(24):
        out = api("preview")
        yaw = out.split("yaw=")[-1]
        try:
            y = float(yaw) % 180
        except ValueError:
            y = 90
        if min(y, 180 - y) <= 8:
            return out
        api("key", "PhotoRotate")
        time.sleep(0.15)
    return out


# 3c) FRAGMENT, 2e cadrage (autre position) et 2e pose (décalée), puis traversée
stand(-14, 12, (34.35, 6.5, 28))
R["3c_stair_photo_2"] = photo()
stand(5, 15.5, (5, 0, 28))
face((5, -1, 30))
api("key", "PhotoPlace")
time.sleep(0.6)
api("wheel", -40)
api("wheel", 8.5)
R["3c_stair_preview_2"] = align_preview()
api("key", "PhotoPlace")
time.sleep(0.8)
R["3c_stair_placed_2"] = placed()
face((5, 3, 44))
walk(2400)
R["3c_after_walk_2"] = pos()

# 3d) PORTAIL posé à un 2e endroit libre puis traversé
stand(-10.5, 39.5, (-10.5, 5.9, 48))
R["3d_portal_photo_2"] = photo()
stand(-6, 38, (-6, 0, 43))
face((-6, -0.5, 42.5))
api("key", "PhotoPlace")
time.sleep(0.6)
R["3d_portal_preview_2"] = api("preview")
api("key", "PhotoPlace")
time.sleep(1.0)
R["3d_portal_placed_2"] = placed()
face((-6, 3.5, 48))
time.sleep(1.0)
walk(2200)
time.sleep(1.2)
R["3d_after_portal_2"] = srv('local h = game.Players:GetPlayers()[1].Character.HumanoidRootPart.Position return string.format("monde z=%.1f (cour à z≈600)", h.Z)')
api("key", "PhotoReset")
time.sleep(3)

# 4) PLAIN : photo de la porte d'entrée (porte ordinaire), posée, bloquante
stand(0, 12, (0, 5, 0))
R["4_door_photo"] = photo()
face((0, -1.5, 5))
api("key", "PhotoPlace")
time.sleep(0.6)
R["4_plain_preview"] = api("preview")
api("key", "PhotoPlace")
time.sleep(0.8)
R["4_plain_placed"] = placed()
face((0, 3, 0))
walk(2500)
R["4_after_walk_into_plain"] = pos()

# 5) PLAIN : photo d'un mur nu (mur droit), posée
stand(10, 8, (24, 6, 8))
R["5_wall_photo"] = photo()
api("key", "PhotoCancel")  # range le cliché (annulation en main)
R["5_after_cancel_holding"] = api("state")

# 6) TABLEAU PARTIELLEMENT CADRÉ : ne doit PAS devenir un portail
stand(-10.5, 40, (-4.5, 6, 48))
R["6_partial_frame_photo"] = photo()
api("key", "PhotoCancel")

# 7) ANNULATIONS : visée → Q ; aperçu → Q ; pose invalide (escalier en porte-à-faux)
api("aim", True)
time.sleep(0.3)
api("key", "PhotoCancel")
R["7_cancel_aim"] = api("state")
stand(-8, 14, (34.35, 6.5, 28))
photo()
stand(0, 12, (0, 0, 28))
api("key", "PhotoPlace")
time.sleep(0.4)
for _ in range(7):
    api("key", "PhotoRotate")
api("wheel", -40)
api("wheel", 4)  # centre à ~8 studs : une extrémité sur la rive, l'autre dans le vide
time.sleep(0.4)
R["7_invalid_preview_overhang"] = api("preview")
api("key", "PhotoPlace")
time.sleep(0.4)
R["7_state_after_invalid_place"] = api("state") + " placed=" + placed()
api("key", "PhotoCancel")
R["7_cancel_preview"] = api("state")
api("key", "PhotoCancel")
# rejet serveur : identifiant de prise inconnu / pose hors portée
R["7_server_rejects_bogus_capture"] = cli('local r = game.ReplicatedStorage.PhotoSystemRemotes.Place:InvokeServer("bogus", CFrame.new(0, 0, 0)) return tostring(r.ok) .. " " .. tostring(r.err)')

# 8) 10 CYCLES prise → pose → reset (doublons / fuites)
api("key", "PhotoReset")
time.sleep(3)
before = instances()
for i in range(10):
    stand(0, 12, (0, 5, 0))
    photo()
    face((0, -1.5, 5))
    api("key", "PhotoPlace")
    time.sleep(0.3)
    api("key", "PhotoPlace")
    time.sleep(0.3)
    api("key", "PhotoReset")
    time.sleep(2.2)
R["8_instances_before_after_10_cycles"] = f"{before} -> {instances()}"
R["8_placed_after"] = placed()

# 9) PERFORMANCES
stand(0, 12, (0, 3, 40))
R["9_perf"] = cli("""local RS = game:GetService("RunService") local n, t0, worst = 0, os.clock(), 0
local c = RS.RenderStepped:Connect(function(dt) n += 1 worst = math.max(worst, dt) end) task.wait(5) c:Disconnect()
return string.format("avgFps=%.1f worstMs=%.1f mem=%.0fMB viewport=%s", n / (os.clock() - t0), worst * 1000,
game:GetService("Stats"):GetTotalMemoryUsageMb(), tostring(workspace.CurrentCamera.ViewportSize))""")
R["console_tail"] = text("get_console_output", {})[-1500:]
print(text("start_stop_play", {"is_start": False}))
try:
    v = json.loads(vid)["artifacts"]["video"]
    shutil.copy(v, OUT / "parcours.mp4")
except Exception as e:  # noqa: BLE001
    R["video_copy_error"] = str(e)
(OUT / "playtest.json").write_text(json.dumps(R, indent=1, ensure_ascii=False), encoding="utf-8")
print(json.dumps(R, indent=1, ensure_ascii=False))
