"""LIMI — sécurité de la traversée (Gate 02E) : appels faits depuis le client comme le
ferait un client modifié.  python tools/portal_security.py → art/captures/gate-02e/securite/portail.json"""
import json
import pathlib
import sys
import time

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import portal_harness as H  # noqa: E402

R = {}
print(H.t("start_stop_play", {"is_start": True}))
time.sleep(8)
H.setup_portal()
PRE = ('local RF = game.ReplicatedStorage.PhotoSystemRemotes local m for _, x in workspace.PhotoPlaced:GetChildren() do if x:GetAttribute("Kind") == "Portal" then m = x end end '
       'local function s(r) return tostring(r and r.ok) .. ":" .. tostring(r and r.err) end local root = game.Players.LocalPlayer.Character.HumanoidRootPart ')
# 1) arrivée annoncée qui n'est pas l'image du départ annoncé
R["1_post_incoherent"] = H.cli(PRE + 'return s(RF.Cross:InvokeServer(m, root.Position, root.Position + Vector3.new(0, 0, 600)))')
time.sleep(0.8)
# 2) départ annoncé loin de l'ouverture (mais cohérent avec la position répliquée)
time.sleep(1.6)
R["2_loin_de_l_ouverture"] = H.cli(PRE + 'local o = m.Opening local a for _, x in game:GetService("CollectionService"):GetTagged("PhotoDestinationArrival") do a = x end '
                                   'local M = (a.CFrame * CFrame.new(0, -3, 0)) * (o.CFrame * CFrame.new(0, -o.Size.Y / 2, 0)):Inverse() '
                                   'return s(RF.Cross:InvokeServer(m, root.Position, M * root.Position))')
time.sleep(1.6)
# 3) auto-téléportation du client dans la cour, sans traversée validée → garde serveur
H.cli('local c = game.Players.LocalPlayer.Character c:PivotTo(CFrame.new(0, 3, 610)) return 1')
time.sleep(0.4)
z0 = H.cli('return string.format("%.1f", game.Players.LocalPlayer.Character.HumanoidRootPart.Position.Z)')
time.sleep(3.0)
z1 = H.cli('return string.format("%.1f", game.Players.LocalPlayer.Character.HumanoidRootPart.Position.Z)')
R["3_auto_teleport_cour"] = f"juste après z={z0} ; 3 s plus tard z={z1} (galerie ≈ 0-48)"
R["console"] = H.t("get_console_output", {})[-600:]
print(H.t("start_stop_play", {"is_start": False}))
out = pathlib.Path("art/captures/gate-02e/securite")
out.mkdir(parents=True, exist_ok=True)
(out / "portail.json").write_text(json.dumps(R, indent=1, ensure_ascii=False), encoding="utf-8")
print(json.dumps(R, indent=1, ensure_ascii=False))
