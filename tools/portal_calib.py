"""LIMI — étalonnage de la vue du portail (Gate 02E) : compare, depuis le MÊME point de vue,
l'image rendue dans l'ouverture (ViewportFrame) et la vraie cour, par bandes (ciel, murs,
pelouse) ; ajuste itérativement l'éclairage de la vue (attributs Workspace) et imprime les
valeurs retenues. Harnais (placements PivotTo) : outil d'étalonnage, pas la démo.
    python tools/portal_calib.py → art/captures/gate-02e/portail/etalonnage.json + paires PNG
"""
import json
import pathlib
import shutil
import subprocess
import sys
import time

import numpy as np

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import portal_harness as H  # noqa: E402

OUT = pathlib.Path("art/captures/gate-02e/portail")
OUT.mkdir(parents=True, exist_ok=True)
TMP = OUT / "_calib"
TMP.mkdir(exist_ok=True)


def grab(name):
    H.t("video_capture", {"datamodel_type": "Client", "is_start": True})
    time.sleep(1.3)
    v = json.loads(H.t("video_capture", {"datamodel_type": "Client", "is_start": False}))["artifacts"]["video"]
    png = TMP / f"{name}.png"
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-sseof", "-0.3", "-i", v, "-frames:v", "1", str(png)], check=True)
    w, h = 240, 126
    raw = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", str(png), "-vf", f"scale={w}:{h}", "-f", "rawvideo", "-pix_fmt", "rgb24", "-"], capture_output=True).stdout
    return png, np.frombuffer(raw, dtype=np.uint8).reshape(h, w, 3).astype(np.float32)


def bands(img):
    h = img.shape[0]
    # bande haute (ciel), milieu (murs/arche), basse (pelouse/chemin) ; bords exclus
    w = img.shape[1]
    out = {k: img[int(a * h):int(b * h), 30:-30].reshape(-1, 3).mean(axis=0).round(1).tolist()
           for k, a, b in (("ciel", 0.04, 0.22), ("milieu", 0.38, 0.55))}
    # pelouse : bas gauche (hors bacs et chemin) ; dalles : centre bas (chemin)
    out["pelouse"] = img[int(0.80 * h):int(0.95 * h), int(0.02 * w):int(0.14 * w)].reshape(-1, 3).mean(axis=0).round(1).tolist()
    out["dalles"] = img[int(0.86 * h):int(0.97 * h), int(0.44 * w):int(0.56 * w)].reshape(-1, 3).mean(axis=0).round(1).tolist()
    return out


POSE = '''local m for _, x in workspace.PhotoPlaced:GetChildren() do if x:GetAttribute("Kind") == "Portal" then m = x end end
local o = m.Opening
local arrival for _, a in game:GetService("CollectionService"):GetTagged("PhotoDestinationArrival") do if a:GetAttribute("DestinationId") == m:GetAttribute("DestinationId") then arrival = a end end
local M = (arrival.CFrame * CFrame.new(0, -3, 0)) * (o.CFrame * CFrame.new(0, -o.Size.Y / 2, 0)):Inverse()
local root = o.CFrame * CFrame.new(0, -o.Size.Y / 2 + 3, 0.55) * CFrame.Angles(0, 0, 0)
local want = if MAPPED then M * root else root
local c = game.Players:GetPlayers()[1].Character
c:PivotTo(want) c.HumanoidRootPart.AssemblyLinearVelocity = Vector3.zero c.HumanoidRootPart.Anchored = true
local eye = o.CFrame * CFrame.new(0, -o.Size.Y / 2 + 4.55, 0.55) * CFrame.Angles(math.rad(-4), 0, 0)
workspace:SetAttribute("CalibCam", if MAPPED then M * eye else eye)
return 1'''

print(H.t("start_stop_play", {"is_start": True}))
time.sleep(8)
H.srv('workspace:SetAttribute("PhotoDevNoGuard", true) return 1')
H.setup_portal()
STEEP = float(next((a.split("=")[1] for a in sys.argv if a.startswith("--steep=")), "0"))
H.srv(f'workspace:SetAttribute("PortalViewSteep", {STEEP}) return 1')
H.cli('game.Players.LocalPlayer.PlayerGui:FindFirstChild("PhotoSystemUI").Enabled = false return 1')
R = {"iterations": []}
# image de référence : la vraie cour vue depuis le point transposé
H.srv(POSE.replace("MAPPED", "true"))
time.sleep(1.0)
H.cli('workspace.CurrentCamera.CFrame = workspace:GetAttribute("CalibCam") return 1')
time.sleep(0.8)
print("caméra réel", H.cli('local c = workspace.CurrentCamera.CFrame return string.format("(%.1f,%.1f,%.1f) look=(%.2f,%.2f,%.2f)", c.X, c.Y, c.Z, c.LookVector.X, c.LookVector.Y, c.LookVector.Z)'))
_, real = grab("reel")
R["reel"] = bands(real)
print("réel", R["reel"])
# vue du portail depuis le point d'origine, réglages successifs
amb = np.array([178, 170, 160], dtype=np.float32)
lig = np.array([255, 244, 226], dtype=np.float32)
zen = np.array([46, 112, 205], dtype=np.float32)
hor = np.array([176, 212, 236], dtype=np.float32)
gain = np.ones(2, dtype=np.float32)  # pelouse, pierre
prev = OUT / "etalonnage.json"
if "--reprendre" in sys.argv and prev.exists():
    r0 = json.loads(prev.read_text(encoding="utf-8"))["retenu"]
    amb, lig, zen, hor = (np.array(r0[k], dtype=np.float32) for k in ("ambient", "light", "zenith", "horizon"))
    gain = np.array(r0.get("gain", [1, 1])[:2], dtype=np.float32)
H.srv(POSE.replace("MAPPED", "false"))
time.sleep(1.0)
for it in range(int(next((a.split("=")[1] for a in sys.argv if a.startswith("--n=")), "6"))):
    H.srv(f'workspace:SetAttribute("PortalViewAmbient", Color3.fromRGB({",".join(str(int(x)) for x in np.clip(amb, 0, 255))})) '
          f'workspace:SetAttribute("PortalViewLight", Color3.fromRGB({",".join(str(int(x)) for x in np.clip(lig, 0, 255))})) '
          f'workspace:SetAttribute("PortalSkyZenith", Color3.fromRGB({",".join(str(int(x)) for x in np.clip(zen, 0, 255))})) '
          f'workspace:SetAttribute("PortalSkyHorizon", Color3.fromRGB({",".join(str(int(x)) for x in np.clip(hor, 0, 255))})) '
          f'workspace:SetAttribute("PortalGroundGain", Vector3.new({gain[0]:.3f}, {gain[1]:.3f}, 1)) return 1')
    H.cli('workspace.CurrentCamera.CFrame = workspace:GetAttribute("CalibCam") return 1')
    time.sleep(0.8)
    _, view = grab(f"vue_{it}")
    b = bands(view)
    err = {k: (np.array(R["reel"][k]) - np.array(b[k])).round(1).tolist() for k in b}
    R["iterations"].append({"steep": STEEP, "gain": gain.round(3).tolist(), "ambient": amb.round().tolist(), "light": lig.round().tolist(), "zenith": zen.round().tolist(), "horizon": hor.round().tolist(), "vue": b, "ecart": err})
    print(it, "vue", b, "écart", err)
    # correction : ciel → couleurs du dégradé ; murs/sol → ambiante et lumière (gain par canal)
    ratio_sky = (np.array(R["reel"]["ciel"]) + 1) / (np.array(b["ciel"]) + 1)
    zen = zen * ratio_sky ** 0.8
    hor = hor * ratio_sky ** 0.6
    # découplé : l'ambiante règle le sol (faces horizontales peu éclairées par le soleil
    # rasant), la lumière directionnelle règle les murs (faces verticales)
    # murs → ambiante + lumière (même gain) ; sol → compensation d'albédo des surfaces horizontales
    rm = ((np.array(R["reel"]["milieu"]) + 1) / (np.array(b["milieu"]) + 1)) ** 0.9
    amb, lig = amb * rm, lig * rm
    lum = lambda c: 0.3 * c[0] + 0.59 * c[1] + 0.11 * c[2]  # noqa: E731
    gl = (lum(R["reel"]["pelouse"]) + 1) / (lum(b["pelouse"]) + 1)
    gs = (lum(R["reel"]["dalles"]) + 1) / (lum(b["dalles"]) + 1)
    gain = np.clip(gain * np.array([gl, gs]) ** 0.9 / float(np.mean(rm)), 0.5, 2.5)
R["retenu"] = R["iterations"][-1]
shutil.copy(TMP / "reel.png", OUT / "etalonnage_reel.png")
shutil.copy(TMP / f"vue_{len(R['iterations']) - 1}.png", OUT / "etalonnage_vue_finale.png")
shutil.copy(TMP / "vue_0.png", OUT / "etalonnage_vue_initiale.png")
H.srv('workspace:SetAttribute("PhotoDevNoGuard", nil) return 1')
print(H.t("start_stop_play", {"is_start": False}))
shutil.rmtree(TMP)
(OUT / "etalonnage.json").write_text(json.dumps(R, indent=1, ensure_ascii=False), encoding="utf-8")
