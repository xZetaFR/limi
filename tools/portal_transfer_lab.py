"""LIMI — lance le banc isolé du transfert (tools/portal_transfer_lab.lua) pour chaque variante.
    python tools/portal_transfer_lab.py [--variants=a,b] → art/captures/gate-02f/portail/transfert_lab.txt
"""
import pathlib
import subprocess
import sys
import time

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import portal_harness as H  # noqa: E402

LAB = (pathlib.Path(__file__).resolve().parent / "portal_transfer_lab.lua").read_text(encoding="utf-8")
VARS = next((a.split("=", 1)[1].split(",") for a in sys.argv if a.startswith("--variants=")),
            ["pivot_render", "pivot_heartbeat", "pivot_stepped", "root_cframe"])
OUT = pathlib.Path("art/captures/gate-02f/portail")
OUT.mkdir(parents=True, exist_ok=True)


def focus():
    subprocess.run(["powershell", "-NoProfile", "-Command",
                    "$p = Get-Process RobloxStudioBeta | Where-Object { $_.MainWindowTitle -match 'liminal' } | Select-Object -First 1; "
                    "(New-Object -ComObject WScript.Shell).AppActivate($p.Id) | Out-Null"], check=False)
    time.sleep(0.8)


print(H.t("start_stop_play", {"is_start": True}))
time.sleep(8)
H.srv("workspace:SetAttribute('PhotoDevNoGuard', true) return 1")
res = []
for v in VARS:
    focus()
    H.cli(LAB.replace("%VARIANT%", v))
    H.t("user_keyboard_input", {"datamodel_type": "Client", "actions": [{"action": "keyDown", "key_code": "W"}, {"action": "wait", "wait_time_ms": 2200}, {"action": "keyUp", "key_code": "W"}]})
    time.sleep(1.0)
    r = H.cli("return tostring(_G.LabOut)")
    print(r)
    res.append(r)
    time.sleep(0.5)
H.srv("workspace:SetAttribute('PhotoDevNoGuard', nil) return 1")
print(H.t("start_stop_play", {"is_start": False}))
tag = next((a.split("=", 1)[1] for a in sys.argv if a.startswith("--tag=")), "")
(OUT / f"transfert_lab{tag}.txt").write_text("\n\n".join(res), encoding="utf-8")
