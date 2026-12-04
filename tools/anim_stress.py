"""LIMI — recette des animations (Gate 02D) : enchaînements rapides et cas limites, en Play.
Harnais de test (PhotoDemoAPI, placement initial par PivotTo) — pas le parcours de démo.
Vérifie : erreurs console, état final cohérent, main gauche revenue sur l'appareil, tirage
toujours attaché à la main pendant le maintien et la marche (distance coin↔pince).
    python tools/anim_stress.py → art/captures/gate-02d/play/anim_stress.json (+ vidéo)
"""
import json
import pathlib
import shutil
import sys
import time

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from studio_mcp import Studio  # noqa: E402

OUT = pathlib.Path(next((a.split("=", 1)[1] for a in sys.argv if a.startswith("--out=")), "art/captures/gate-02d/play"))
OUT.mkdir(parents=True, exist_ok=True)
st = Studio()
R = {}


def t(n, a):
    return "\n".join(c.get("text", "") for c in st.call(n, a).get("content", []))


def cli(c):
    return t("execute_luau", {"datamodel_type": "Client", "code": c})


def api(cmd, arg="nil"):
    return cli(f'return tostring(game.Players.LocalPlayer.PhotoDemoAPI:Invoke("{cmd}", {arg}))')


# mesure : écart entre le coin du tirage et le point de pince de la main gauche (studs),
# et position de la main gauche par rapport à sa prise sur l'appareil
PROBE = '''local vm = workspace.CurrentCamera:FindFirstChild("PhotoViewmodel")
if not vm then return "pas de viewmodel" end
local hl = vm:FindFirstChild("HandL") local photo = vm:FindFirstChild("HeldPhoto")
local cam = vm:FindFirstChild("InstantCamera")
local P = require(game.ReplicatedStorage.PhotoSystem.Client.HandPoses)
local root
for _, d in hl:GetDescendants() do if d:IsA("Bone") and d.Name == "Root_L" then root = d end end
local arm = root.WorldCFrame * P.RootRest:Inverse()
local s = "etat=" .. tostring(game.Players.LocalPlayer:GetAttribute("PhotoState"))
if photo then
	local corner = photo.CFrame * CFrame.new(-photo.Size.X / 2 + P.CornerInset, photo.Size.Y / 2 - P.CornerInset, 0)
	local want = corner * P.Wrist.Pinch
	s ..= string.format(" ecart_pince=%.4f", (want.Position - arm.Position).Magnitude)
else
	local want = cam:GetPivot() * P.Wrist.GripL
	s ..= string.format(" ecart_prise=%.4f", (want.Position - arm.Position).Magnitude)
end
return s'''

print(t("start_stop_play", {"is_start": True}))
time.sleep(9)
t("execute_luau", {"datamodel_type": "Server", "code": 'local c = game.Players:GetPlayers()[1].Character c:PivotTo(CFrame.lookAt(Vector3.new(8,3,14), Vector3.new(-34.35,3,28))) return 1'})
time.sleep(0.6)
cli('local h = game.Players.LocalPlayer.Character.Head.Position workspace.CurrentCamera.CFrame = CFrame.lookAt(h, Vector3.new(-34.35, 6.5, 28)) return 1')
t("video_capture", {"datamodel_type": "Client", "is_start": True})
time.sleep(1)
# 1) visée répétée rapide
for _ in range(4):
    api("aim", "true")
    time.sleep(0.25)
    api("aim", "false")
    time.sleep(0.25)
R["1_aim_toggle"] = cli(PROBE)
# 2) prise puis annulation PENDANT l'éjection
api("aim", "true"); time.sleep(0.7); api("shoot"); time.sleep(0.2); api("aim", "false")
time.sleep(0.9)
api("key", '"PhotoCancel"')
time.sleep(1.4)
R["2_cancel_during_eject"] = cli(PROBE)
time.sleep(1.5)
R["2_after_settle"] = cli(PROBE)
# 3) deux prises successives (la 2e remplace la 1re après annulation)
for i in range(2):
    api("aim", "true"); time.sleep(0.7); api("shoot"); time.sleep(0.2); api("aim", "false")
    time.sleep(3.2)
    R[f"3_shot{i + 1}_hold"] = cli(PROBE)
    if i == 0:
        api("key", '"PhotoCancel"')
        time.sleep(1.2)
# 4) maintien pendant la marche et la rotation (le tirage ne doit pas glisser)
t("user_keyboard_input", {"datamodel_type": "Client", "actions": [{"action": "keyDown", "key_code": "W"}, {"action": "keyDown", "key_code": "Left"}, {"action": "wait", "wait_time_ms": 1200}, {"action": "keyUp", "key_code": "Left"}, {"action": "keyDown", "key_code": "Right"}, {"action": "wait", "wait_time_ms": 900}, {"action": "keyUp", "key_code": "Right"}, {"action": "keyUp", "key_code": "W"}]})
samples = []
for _ in range(6):
    samples.append(cli(PROBE))
    time.sleep(0.15)
R["4_walk_turn_samples"] = samples
# 5) aperçu ↔ maintien rapides puis rangement
for _ in range(3):
    api("key", '"PhotoPlace"'); time.sleep(0.35); api("key", '"PhotoCancel"'); time.sleep(0.35)
R["5_preview_toggle"] = cli(PROBE)
api("key", '"PhotoCancel"')
time.sleep(1.4)
R["5_after_stow"] = cli(PROBE)
time.sleep(1)
vid = json.loads(t("video_capture", {"datamodel_type": "Client", "is_start": False}))
shutil.copy(vid["artifacts"]["video"], OUT / "anim_stress.mp4")
R["console"] = t("get_console_output", {})[-1500:]
print(t("start_stop_play", {"is_start": False}))
(OUT / "anim_stress.json").write_text(json.dumps(R, indent=1, ensure_ascii=False), encoding="utf-8")
print(json.dumps(R, indent=1, ensure_ascii=False))
