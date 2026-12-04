"""LIMI — recette de la traversée du portail (Gate 02E), en Play, entrées clavier réelles.

Harnais : le portail est photographié et posé via la PhotoDemoAPI, et le joueur est
replacé entre deux essais (PivotTo serveur) — c'est la préparation de chaque essai.
CHAQUE TRAVERSÉE est jouée avec de vraies entrées (W, ←/→) ; rien n'est téléporté
pendant l'approche ni au franchissement.
Cas : face, diagonale, lent (impulsions), normal, course (WalkSpeed 26 posée par le
harnais : la démo n'a pas de sprint), caméra en mouvement, arrêt juste avant le seuil.
Contrôles par essai : une seule traversée (compteur), validation serveur « ok »,
arrivée dans la cour, distance de l'œil au déclenchement, continuité de l'image suivante
(déplacement réel vs attendu, rotation du regard), vitesse avant/après, contrôle gardé.
    python tools/portal_tests.py [--video] → art/captures/gate-02e/portail/tests.json (+ vidéo)
"""
import json
import math
import pathlib
import shutil
import sys
import time

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import portal_harness as H  # noqa: E402

OUT = pathlib.Path(next((a.split("=", 1)[1] for a in sys.argv if a.startswith("--out=")), "art/captures/gate-02e/portail"))
OUT.mkdir(parents=True, exist_ok=True)
R = {}
VIDEO = "--video" in sys.argv
segs = []

Q = ('local p = game.Players.LocalPlayer local r = p.Character.HumanoidRootPart local c = workspace.CurrentCamera.CFrame.Position '
     'return string.format("%s|%s|%s|%s|%.1f|%.1f|%.1f", tostring(p:GetAttribute("PhotoCrossCount")), tostring(p:GetAttribute("PhotoLastCross")), '
     'tostring(p:GetAttribute("PhotoCrossLog")), tostring(p:GetAttribute("PhotoCrossContinuity")), r.Position.Z, c.Z, r.AssemblyLinearVelocity.Magnitude)')


def keys(actions):
    H.t("user_keyboard_input", {"datamodel_type": "Client", "actions": actions})


def snap():
    v = H.cli(Q).split("|")
    return {"count": v[0], "server": v[1], "log": v[2], "continuity": v[3], "rootZ": float(v[4]), "camZ": float(v[5]), "speed": float(v[6])}


def start_pose(pf, back, lateral=0.0, aim_lateral=0.0):
    """Place le joueur `back` studs devant l'ouverture (côté entrée), décalé de `lateral`,
    regard vers un point au-delà du centre (décalé de aim_lateral)."""
    cx, cy, cz = pf["c"]
    lx, lz = pf["look"]  # LookVector de l'ouverture : la traversée se fait dans ce sens
    nx, nz = -lx, -lz  # côté joueur = +Z local = -LookVector
    sx, sz = -nz, nx  # latéral
    px, pz = cx + nx * back + sx * lateral, cz + nz * back + sz * lateral
    tx, tz = cx - nx * 6 + sx * aim_lateral, cz - nz * 6 + sz * aim_lateral
    H.srv(f"""local c = game.Players:GetPlayers()[1].Character local p = Vector3.new({px}, 3, {pz})
c:PivotTo(CFrame.lookAt(p, Vector3.new({tx}, 3, {tz}))) c.HumanoidRootPart.AssemblyLinearVelocity = Vector3.zero
c.Humanoid.WalkSpeed = 16 return 1""")
    time.sleep(0.35)
    H.cli(f"""local h = game.Players.LocalPlayer.Character.Head.Position
workspace.CurrentCamera.CFrame = CFrame.lookAt(h, Vector3.new({tx}, h.Y - 0.2, {tz})) return 1""")
    time.sleep(0.8)


def run_case(name, pf, fn):
    before = snap()
    t0 = time.time()
    fn(pf)
    time.sleep(1.6)
    after = snap()
    n0 = int(before["count"]) if before["count"] not in ("nil", "") else 0
    n1 = int(after["count"]) if after["count"] not in ("nil", "") else 0
    R[name] = {"traversees": n1 - n0, "serveur": after["server"], "declenchement": after["log"], "continuite": after["continuity"],
               "arrivee_cour": after["rootZ"] > 550, "rootZ": round(after["rootZ"], 1), "vitesse_finale": after["speed"],
               "duree_s": round(time.time() - t0, 1)}
    # contrôle conservé : un pas en arrière doit déplacer le joueur dans la cour
    z0 = after["rootZ"]
    keys([{"action": "keyDown", "key_code": "S"}, {"action": "wait", "wait_time_ms": 400}, {"action": "keyUp", "key_code": "S"}])
    time.sleep(0.4)
    R[name]["controle_apres"] = abs(snap()["rootZ"] - z0) > 1.0
    print(name, json.dumps(R[name], ensure_ascii=False))


def walk(ms):
    keys([{"action": "keyDown", "key_code": "W"}, {"action": "wait", "wait_time_ms": int(ms)}, {"action": "keyUp", "key_code": "W"}])


def case_face(pf):
    start_pose(pf, 6)
    walk(900)


def case_diag(pf):
    start_pose(pf, 5, lateral=2.2, aim_lateral=-2.6)
    walk(1000)


def case_slow(pf):
    start_pose(pf, 3)
    acts = []
    for _ in range(16):  # impulsions courtes : ≈ 3 studs/s en moyenne
        acts += [{"action": "keyDown", "key_code": "W"}, {"action": "wait", "wait_time_ms": 70}, {"action": "keyUp", "key_code": "W"}, {"action": "wait", "wait_time_ms": 230}]
    keys(acts)


def case_normal_long(pf):
    start_pose(pf, 9)
    walk(1400)


def case_run(pf):
    start_pose(pf, 10)
    H.srv('game.Players:GetPlayers()[1].Character.Humanoid.WalkSpeed = 26 return 1')
    walk(900)
    H.srv('game.Players:GetPlayers()[1].Character.Humanoid.WalkSpeed = 16 return 1')


def case_turning(pf):
    start_pose(pf, 5)
    keys([{"action": "keyDown", "key_code": "W"}, {"action": "wait", "wait_time_ms": 120}, {"action": "keyDown", "key_code": "Left"},
          {"action": "wait", "wait_time_ms": 260}, {"action": "keyUp", "key_code": "Left"}, {"action": "keyDown", "key_code": "Right"},
          {"action": "wait", "wait_time_ms": 400}, {"action": "keyUp", "key_code": "Right"}, {"action": "wait", "wait_time_ms": 300},
          {"action": "keyUp", "key_code": "W"}])


def case_stop_go(pf):
    start_pose(pf, 4)
    walk(185)  # l'œil s'arrête ≈ 0,3-0,6 stud avant le plan (élan compris)
    time.sleep(1.5)
    R["arret_avant_seuil_mesure"] = snap()
    walk(500)


print(H.t("start_stop_play", {"is_start": True}))
time.sleep(8)
R["setup_portails"] = H.setup_portal()
pf = H.portal_frame()
R["ouverture"] = pf
if VIDEO:
    H.t("video_capture", {"datamodel_type": "Client", "is_start": True})
cases = [("1_face", case_face), ("2_diagonale", case_diag), ("3_lent", case_slow), ("4_marche_normale", case_normal_long),
         ("5_course", case_run), ("6_camera_en_mouvement", case_turning), ("7_arret_puis_reprise", case_stop_go)]
for i, (name, fn) in enumerate(cases):
    run_case(name, pf, fn)
    if VIDEO and i in (2, 5):  # segments ≤ 30 s
        segs.append(json.loads(H.t("video_capture", {"datamodel_type": "Client", "is_start": False}))["artifacts"]["video"])
        H.t("video_capture", {"datamodel_type": "Client", "is_start": True})
if VIDEO:
    segs.append(json.loads(H.t("video_capture", {"datamodel_type": "Client", "is_start": False}))["artifacts"]["video"])
R["console"] = H.t("get_console_output", {})[-1200:]
print(H.t("start_stop_play", {"is_start": False}))
if VIDEO:
    import subprocess
    lst = OUT / "_segs.txt"
    lst.write_text("\n".join(f"file '{pathlib.Path(s).as_posix()}'" for s in segs))
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "concat", "-safe", "0", "-i", str(lst), "-c", "copy", str(OUT / "traversees_raw.mp4")], check=True)
    lst.unlink()
(OUT / "tests.json").write_text(json.dumps(R, indent=1, ensure_ascii=False), encoding="utf-8")
ok = all(isinstance(v, dict) and v.get("traversees") == 1 and v.get("serveur") == "ok" and v.get("arrivee_cour") for k, v in R.items() if k[0].isdigit())
print("TOUS OK" if ok else "ÉCHECS", json.dumps({k: (v.get("traversees"), v.get("serveur"), v.get("arrivee_cour")) for k, v in R.items() if k[0].isdigit()}, ensure_ascii=False))
