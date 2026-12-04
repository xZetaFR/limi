"""LIMI — harnais de test du portail (Gate 02E) : prépare un portail posé devant le joueur
(PhotoDemoAPI + placement initial PivotTo : HARNAIS, pas la démo), puis rend la main.
Importé par tools/portal_tests.py. Fonctions : setup(), state helpers."""
import json
import pathlib
import sys
import time

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from studio_mcp import Studio  # noqa: E402

st = Studio()


def t(n, a):
    return "\n".join(c.get("text", "") for c in st.call(n, a).get("content", []))


def cli(c):
    return t("execute_luau", {"datamodel_type": "Client", "code": c})


def srv(c):
    return t("execute_luau", {"datamodel_type": "Server", "code": c})


def api(cmd, arg="nil"):
    return cli(f'return tostring(game.Players.LocalPlayer.PhotoDemoAPI:Invoke("{cmd}", {arg}))')


def stand(x, z, look, y=3):
    srv(f"""local c = game.Players:GetPlayers()[1].Character local p = Vector3.new({-x}, {y}, {z})
c:PivotTo(CFrame.lookAt(p, Vector3.new({-look[0]}, {y}, {look[2]}))) c.HumanoidRootPart.AssemblyLinearVelocity = Vector3.zero return 1""")
    time.sleep(0.4)
    cli(f"""local h = game.Players.LocalPlayer.Character.Head.Position
workspace.CurrentCamera.CFrame = CFrame.lookAt(h, Vector3.new({-look[0]}, {look[1]}, {look[2]})) return 1""")
    time.sleep(0.3)


def setup_portal():
    """Photographie le tableau et pose le tirage-portail au sol de la plateforme (repère
    salle x≈-4, z 42.5, traversée vers +x salle)."""
    stand(-10.5, 39.5, (-10.5, 5.9, 48))
    api("aim", "true")
    time.sleep(0.7)
    api("shoot")
    time.sleep(0.3)
    api("aim", "false")
    time.sleep(3.6)
    stand(-10.5, 42.5, (-4, 0, 42.5))
    api("key", '"PhotoPlace"')
    time.sleep(0.9)
    api("key", '"PhotoPlace"')
    time.sleep(1.8)
    return srv('local n = 0 for _, m in workspace.PhotoPlaced:GetChildren() do if m:GetAttribute("Kind") == "Portal" then n += 1 end end return n')


def portal_frame():
    """Repère de l'ouverture (monde) : centre, normale côté joueur, largeur."""
    r = srv('local m for _, x in workspace.PhotoPlaced:GetChildren() do if x:GetAttribute("Kind") == "Portal" then m = x end end '
            'local o = m.Opening.CFrame local s = m.Opening.Size '
            'return string.format("%f %f %f %f %f %f %f %f", o.X, o.Y, o.Z, o.LookVector.X, o.LookVector.Z, s.X, s.Y, o.Y - s.Y / 2)')
    v = [float(x) for x in r.split()]
    return {"c": v[0:3], "look": (v[3], v[4]), "w": v[5], "h": v[6], "floor": v[7]}
