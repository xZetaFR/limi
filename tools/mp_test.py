"""LIMI — validation multijoueur du PhotoSystem (Gate 02C).

ÉTAT : NON VALIDÉ. Le lancement serveur + 2 clients a fonctionné, mais le test a été
interrompu sur décision de la direction (la démo reste solo, filmée) : aucun résultat.

Lance une vraie session Studio « serveur + 2 clients » (StudioTestService:
ExecuteMultiplayerTestAsync, appelé depuis le DataModel Edit par le MCP) : un processus
serveur et deux processus clients Roblox distincts, connectés en réseau local.
Chaque fenêtre est pilotée séparément via son studio_id MCP.

Le placement des joueurs (PivotTo serveur) et les actions (PhotoDemoAPI, appels de
remotes) sont un HARNAIS DE TEST, pas le parcours de démonstration.
    python tools/mp_test.py → art/captures/gate-02c/multiplayer.json (+ vidéos)
"""
import json
import pathlib
import re
import shutil
import sys
import time

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from studio_mcp import Studio  # noqa: E402

OUT = pathlib.Path("art/captures/gate-02c")
OUT.mkdir(parents=True, exist_ok=True)
st = Studio()
EDIT = st.sid
R = {}


def call(sid, name, args):
    st.sid = sid
    return "\n".join(c.get("text", "") for c in st.call(name, args).get("content", []))


def studios():
    return json.loads(call(EDIT, "list_roblox_studios", {}))["studios"]


# ── démarrage : 1 serveur + 2 clients ──────────────────────────────────────────
def discover():
    srv_id, cl = None, {}
    for s in studios():
        if s["id"] == EDIT:
            continue
        r = call(s["id"], "execute_luau", {"datamodel_type": "Client", "code": "return tostring(game.Players.LocalPlayer)"})
        if r.startswith("Player"):
            cl[r.strip()] = s["id"]
        elif "PLAYCLIENT" in r:
            if "players=" in call(s["id"], "execute_luau", {"datamodel_type": "Server", "code": 'return "players=" .. #game.Players:GetPlayers()'}):
                srv_id = s["id"]
    return srv_id, cl


if "--attach" not in sys.argv:
    call(EDIT, "execute_luau", {"datamodel_type": "Edit", "code": 'task.spawn(function() game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(2, "gate02c") end) return 1'})
    time.sleep(45)
SRV, CL = discover()
for _ in range(3):  # la découverte peut échouer transitoirement : relire avant d'ajouter un joueur
    if SRV and len(CL) >= 2:
        break
    time.sleep(5)
    SRV, CL = discover()
for _ in range(6):
    if SRV and len(CL) >= 2:
        break
    if SRV and len(CL) == 1:  # le 2e client ne rejoint pas toujours au lancement : ajout explicite
        call(SRV, "execute_luau", {"datamodel_type": "Server", "code": 'game:GetService("StudioTestService"):AddPlayers(1) return 1'})
    time.sleep(20)
    SRV, CL = discover()
assert SRV and "Player1" in CL and "Player2" in CL, (SRV, CL)
for extra in [n for n in CL if n not in ("Player1", "Player2")]:  # joueurs en trop : quittent la session
    call(CL[extra], "execute_luau", {"datamodel_type": "Client", "code": 'task.spawn(function() game:GetService("StudioTestService"):LeaveTest() end) return 1'})
time.sleep(3)
P1, P2 = CL["Player1"], CL["Player2"]
R["sessions"] = {"server": SRV, "Player1": P1, "Player2": P2}
print(R["sessions"])
time.sleep(6)


def srv(code):
    return call(SRV, "execute_luau", {"datamodel_type": "Server", "code": code})


def cli(sid, code):
    return call(sid, "execute_luau", {"datamodel_type": "Client", "code": code})


def api(sid, cmd, arg=None):
    a = "nil" if arg is None else (("true" if arg else "false") if isinstance(arg, bool) else json.dumps(arg))
    return cli(sid, f'return tostring(game.Players.LocalPlayer.PhotoDemoAPI:Invoke("{cmd}", {a}))')


def W(x):
    return -x


def stand(name, x, z, look, y=3):
    """Harnais : place le joueur `name` (repère salle) et oriente son regard vers `look`."""
    srv(f"""local c = game.Players.{name}.Character local p = Vector3.new({W(x)}, {y}, {z})
c:PivotTo(CFrame.lookAt(p, Vector3.new({W(look[0])}, {y}, {look[2]}))) c.HumanoidRootPart.AssemblyLinearVelocity = Vector3.zero return 1""")
    time.sleep(0.5)
    face(name, look)


def face(name, look):
    cli(CL[name], f"""local h = game.Players.LocalPlayer.Character.Head.Position
workspace.CurrentCamera.CFrame = CFrame.lookAt(h, Vector3.new({W(look[0])}, {look[1]}, {look[2]})) return 1""")
    time.sleep(0.3)


def pos(name):
    return srv(f'local h = game.Players.{name}.Character.HumanoidRootPart.Position return string.format("%.1f %.1f %.1f", -h.X, h.Y, h.Z)')


def state(sid):
    return cli(sid, 'local p = game.Players.LocalPlayer return tostring(p:GetAttribute("PhotoState")) .. " kind=" .. tostring(p:GetAttribute("PhotoLastKind")) .. " err=" .. tostring(p:GetAttribute("PhotoLastPlaceErr"))')


def owners():
    return srv('local n = {} local f = workspace:FindFirstChild("PhotoPlaced") if f then for _, m in f:GetChildren() do local o = tostring(m:GetAttribute("OwnerId")) n[o] = (n[o] or 0) + 1 end end '
               'local s = {} for k, v in n do table.insert(s, k .. "=" .. v) end table.sort(s) local r = game.ReplicatedStorage.PhotoSystemRemotes '
               'return "posés{" .. table.concat(s, ",") .. "} prisesEnAttente=" .. tostring(r:GetAttribute("PendingCaptures"))')


def walk_to(name, x, z, timeout=6):
    """Marche réelle côté client (Humanoid:MoveTo : la physique du personnage est locale)."""
    return cli(CL[name], f"""local h = game.Players.LocalPlayer.Character.Humanoid h:MoveTo(Vector3.new({W(x)}, 3, {z}))
local t = os.clock() while os.clock() - t < {timeout} do task.wait(0.1) local p = h.RootPart.Position if (Vector3.new(p.X, 0, p.Z) - Vector3.new({W(x)}, 0, {z})).Magnitude < 1.5 then break end end
local p = h.RootPart.Position return string.format("%.1f %.1f %.1f", -p.X, p.Y, p.Z)""")


def preview_xyz(sid):
    p = api(sid, "preview")
    m = re.match(r"(\w+) (-?[\d.e-]+), (-?[\d.e-]+), (-?[\d.e-]+) (\S+) yaw=(-?\d+)", p)
    return (m.group(1) == "true", -float(m.group(2)), float(m.group(4)), int(m.group(6)), m.group(5)) if m else None


def place_aligned(sid, target_z):
    """Aperçu : molette jusqu'à z cible, R jusqu'à l'axe Z ; renvoie l'aperçu final."""
    api(sid, "key", "PhotoPlace")
    time.sleep(0.6)
    for _ in range(8):
        p = preview_xyz(sid)
        if not p or abs(p[2] - target_z) < 0.6:
            break
        api(sid, "wheel", -(p[2] - target_z))
        time.sleep(0.2)
    for _ in range(24):
        p = preview_xyz(sid)
        if p and min(p[3] % 180, 180 - p[3] % 180) <= 2:
            break
        api(sid, "key", "PhotoRotate")
        time.sleep(0.15)
    return api(sid, "preview")


R["0_start"] = owners() + " instances=" + srv("return #workspace:GetDescendants()")

# ── 1) prises SIMULTANÉES (même instant serveur) ───────────────────────────────
stand("Player1", -8, 14, (34.35, 6.5, 28))
stand("Player2", -14, 12, (34.35, 6.5, 28))
T = float(srv("return workspace:GetServerTimeNow()")) + 4
for sid in (P1, P2):
    cli(sid, f"""task.spawn(function() local api = game.Players.LocalPlayer.PhotoDemoAPI api:Invoke("aim", true)
while workspace:GetServerTimeNow() < {T} do task.wait() end
game.Players.LocalPlayer:SetAttribute("ShotAt", workspace:GetServerTimeNow()) api:Invoke("shoot") end) return 1""")
time.sleep(9)
R["1_simultaneous"] = {n: state(CL[n]) + " tirAt=" + cli(CL[n], 'return string.format("%.3f", game.Players.LocalPlayer:GetAttribute("ShotAt") or -1)') for n in ("Player1", "Player2")}
R["1_server"] = owners()

# ── 2) interférences : P2 manipule une prise de P1 ─────────────────────────────
PRE = 'local RF = game.ReplicatedStorage.PhotoSystemRemotes local cam = workspace.CurrentCamera local function s(r) return tostring(r and r.ok) .. ":" .. tostring(r and r.err) end '
cid = cli(P1, PRE + 'local c = RF.Capture:InvokeServer({ cf = cam.CFrame, fov = cam.FieldOfView, aspect = cam.ViewportSize.X / cam.ViewportSize.Y }) return c and c.id or "nil"').strip()
time.sleep(1)
R["2_p2_discard_p1_capture"] = cli(P2, PRE + f'return s(RF.Discard:InvokeServer("{cid}"))')
time.sleep(0.4)
R["2_p2_place_p1_capture"] = cli(P2, PRE + f'return s(RF.Place:InvokeServer("{cid}", CFrame.new(0, 0, 14)))')
time.sleep(0.4)
R["2_p1_discard_own_after"] = cli(P1, PRE + f'return s(RF.Discard:InvokeServer("{cid}"))')
time.sleep(0.4)

# ── 3) matérialisation par P1, vue et collisions chez P2 ───────────────────────
cli(P2, 'local p = game.Players.LocalPlayer.PhotoDemoAPI p:Invoke("key", "PhotoCancel") return 1')  # P2 range sa photo
stand("Player1", 0, 15.5, (0, 0, 28))
face("Player1", (0, -1, 30))
R["3_p1_preview"] = place_aligned(P1, 28)
stand("Player2", -3, 12, (0, 2, 28))  # P2 regarde la fosse pendant la matérialisation
call(P2, "video_capture", {"datamodel_type": "Client", "is_start": True})
time.sleep(0.5)
api(P1, "key", "PhotoPlace")
time.sleep(2.5)
R["3_p1_state"] = state(P1)
R["3_server"] = owners()
R["3_seen_by_p2"] = cli(P2, 'local f = workspace:FindFirstChild("PhotoPlaced") if not f then return "aucun" end local o = {} for _, m in f:GetChildren() do local n, col = 0, 0 '
                        'for _, d in m:GetDescendants() do if d:IsA("BasePart") then n += 1 if d.CanCollide then col += 1 end end end '
                        'table.insert(o, m.Name .. " owner=" .. tostring(m:GetAttribute("OwnerId")) .. " parts=" .. n .. " collide=" .. col) end return table.concat(o, " | ")')
# P2 traverse l'escalier posé par P1
stand("Player2", 0, 15.5, (0, 3, 44))
R["3_p2_walk_across_p1_stair"] = walk_to("Player2", 0, 44, 8)
time.sleep(1)
vid = json.loads(call(P2, "video_capture", {"datamodel_type": "Client", "is_start": False}))
shutil.copy(vid["artifacts"]["video"], OUT / "mp_p2_sees_p1_stair.mp4")

# ── 4) portail posé par P1, traversé par P1 PUIS par P2 ────────────────────────
stand("Player1", -10.5, 39.5, (-10.5, 5.9, 48))
api(P1, "aim", True)
time.sleep(0.6)
api(P1, "shoot")
time.sleep(3.6)
R["4_p1_portal_photo"] = state(P1) + " visible=" + cli(P1, 'return tostring(game.Players.LocalPlayer:GetAttribute("PhotoLastVisible"))')
stand("Player1", 2, 38, (2, 0, 43))
face("Player1", (2, -0.5, 42.5))
api(P1, "key", "PhotoPlace")
time.sleep(0.8)
R["4_p1_portal_preview"] = api(P1, "preview")
api(P1, "key", "PhotoPlace")
time.sleep(1.5)
R["4_server"] = owners()
stand("Player2", 6, 40, (2, 4, 42.5))  # P2 regarde le portail de biais (sa propre vue)
call(P2, "video_capture", {"datamodel_type": "Client", "is_start": True})
time.sleep(1.5)
face("Player1", (2, 3.5, 48))
R["4_p1_cross"] = walk_to("Player1", 2, 47, 5)
time.sleep(1.5)
R["4_p1_cross_result"] = cli(P1, 'return tostring(game.Players.LocalPlayer:GetAttribute("PhotoLastCross"))') + " pos=" + pos("Player1")
stand("Player2", 2, 38, (2, 3.5, 48))
R["4_p2_cross"] = walk_to("Player2", 2, 47, 5)
time.sleep(1.5)
R["4_p2_cross_result"] = cli(P2, 'return tostring(game.Players.LocalPlayer:GetAttribute("PhotoLastCross"))') + " pos=" + pos("Player2")
vid = json.loads(call(P2, "video_capture", {"datamodel_type": "Client", "is_start": False}))
shutil.copy(vid["artifacts"]["video"], OUT / "mp_p2_portal.mp4")

# ── 5) P1 ne peut pas poser DANS P2 ; P2 pose un mur à lui ─────────────────────
R["5_p1_place_into_p2"] = cli(P1, PRE + 'local c = RF.Capture:InvokeServer({ cf = cam.CFrame, fov = cam.FieldOfView, aspect = cam.ViewportSize.X / cam.ViewportSize.Y }) task.wait(0.4) '
                               'local h = game.Players.Player2.Character.HumanoidRootPart local g = h.Position - Vector3.new(0, 3, 0) '
                               'local r = RF.Place:InvokeServer(c.id, CFrame.lookAt(g, g + Vector3.new(0, 0, 1))) RF.Discard:InvokeServer(c.id) return "kind=" .. tostring(c.kind) .. " " .. s(r)')
time.sleep(1)
h = pos("Player2").split()
face("Player2", (30, 5, 646))
api(P2, "aim", True)
time.sleep(0.6)
api(P2, "shoot")
time.sleep(3.6)
R["5_p2_wall_photo"] = state(P2)
p2x, p2z = float(h[0]), float(h[2])
face("Player2", (p2x, 0, p2z + 9))
api(P2, "key", "PhotoPlace")
time.sleep(1.0)
R["5_p2_preview"] = api(P2, "preview")
api(P2, "key", "PhotoPlace")
time.sleep(1.6)
R["5_p2_state"] = state(P2)
R["5_server"] = owners()
R["5_p1_sees"] = cli(P1, 'local f = workspace:FindFirstChild("PhotoPlaced") local o = {} for _, m in f:GetChildren() do table.insert(o, m.Name .. "@" .. tostring(m:GetAttribute("OwnerId"))) end return table.concat(o, ",")')
# image du mur de P2 vue par P1 : présente localement ? (ImageLabel dans le tirage)
R["5_p1_image_of_p2_photo"] = cli(P1, 'local f = workspace.PhotoPlaced local o = {} for _, m in f:GetChildren() do if m:GetAttribute("OwnerId") == game.Players.Player2.UserId then '
                                   'for _, d in m:GetDescendants() do if d:IsA("ImageLabel") then table.insert(o, d.Image) end end end end return #o .. " images: " .. table.concat(o, ",")')
R["5_p2_image_of_own_photo"] = cli(P2, 'local f = workspace.PhotoPlaced local o = {} for _, m in f:GetChildren() do if m:GetAttribute("OwnerId") == game.Players.LocalPlayer.UserId then '
                                   'for _, d in m:GetDescendants() do if d:IsA("ImageLabel") then table.insert(o, d.Image) end end end end return #o .. " images: " .. table.concat(o, ",")')

# ── 6) déconnexion de P2 : nettoyage serveur ───────────────────────────────────
before = owners() + " instances=" + srv("return #workspace:GetDescendants()")
api(P2, "aim", True)  # P2 part avec une prise en attente
time.sleep(0.6)
api(P2, "shoot")
time.sleep(3.6)
before2 = owners()
cli(P2, 'task.spawn(function() game:GetService("StudioTestService"):LeaveTest() end) return 1')
time.sleep(6)
R["6_leave"] = {"avant": before, "avant_avec_prise": before2,
                "après": owners() + " instances=" + srv("return #workspace:GetDescendants()") + " joueurs=" + srv("return #game.Players:GetPlayers()")}
R["console_server"] = call(SRV, "get_console_output", {})[-1500:]
srv('game:GetService("StudioTestService"):EndTest("done") return 1')
(OUT / "multiplayer.json").write_text(json.dumps(R, indent=1, ensure_ascii=False), encoding="utf-8")
print(json.dumps(R, indent=1, ensure_ascii=False))
