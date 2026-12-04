"""LIMI — mesures de performance en Play (Gate 02C). Studio doit être AU PREMIER PLAN
(sinon Studio bride le rendu à ≈ 15 FPS) : le script le vérifie et le note.
Harnais de test : placement (PivotTo) et actions via PhotoDemoAPI ; ce n'est pas le parcours de démo.
    python tools/perf_test.py → art/captures/gate-02c/perf.json
"""
import json
import pathlib
import subprocess
import sys
import time

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from studio_mcp import Studio  # noqa: E402

st = Studio()
R = {}


def text(n, a):
    return "\n".join(c.get("text", "") for c in st.call(n, a).get("content", []))


def srv(c):
    return text("execute_luau", {"datamodel_type": "Server", "code": c})


def cli(c):
    return text("execute_luau", {"datamodel_type": "Client", "code": c})


def api(cmd, arg=None):
    a = "nil" if arg is None else (("true" if arg else "false") if isinstance(arg, bool) else json.dumps(arg))
    return cli(f'return tostring(game.Players.LocalPlayer.PhotoDemoAPI:Invoke("{cmd}", {a}))')


def stand(x, z, look):
    srv(f"""local c = game.Players:GetPlayers()[1].Character local p = Vector3.new({-x}, 3, {z})
c:PivotTo(CFrame.lookAt(p, Vector3.new({-look[0]}, 3, {look[2]}))) c.HumanoidRootPart.AssemblyLinearVelocity = Vector3.zero return 1""")
    time.sleep(0.4)
    face(look)


def face(look):
    cli(f"""local h = game.Players.LocalPlayer.Character.Head.Position
workspace.CurrentCamera.CFrame = CFrame.lookAt(h, Vector3.new({-look[0]}, {look[1]}, {look[2]})) return 1""")
    time.sleep(0.3)


def focus():
    subprocess.run(["powershell", "-NoProfile", "-Command",
                    "$p = Get-Process RobloxStudioBeta | Where-Object { $_.MainWindowTitle -match 'liminal' } | Select-Object -First 1; "
                    "(New-Object -ComObject WScript.Shell).AppActivate($p.Id) | Out-Null"], check=False)
    time.sleep(1.0)


MEASURE = '''local RS = game:GetService("RunService") local ts = {} local t0 = os.clock()
local c = RS.RenderStepped:Connect(function(dt) table.insert(ts, dt * 1000) end) task.wait(SECS) c:Disconnect()
local el = os.clock() - t0 table.sort(ts) local function q(p) return ts[math.max(1, math.ceil(#ts * p))] end
local sum = 0 for _, v in ts do sum += v end
return string.format("fps=%.1f frames=%d moyMs=%.2f p50=%.2f p95=%.2f p99=%.2f maxMs=%.1f", #ts / el, #ts, sum / #ts, q(0.5), q(0.95), q(0.99), ts[#ts])'''


def measure(label, secs=5, during=None):
    focus()
    code = MEASURE.replace("SECS", str(secs))
    if during:
        cli("task.delay(0.5, function() " + during + " end) return 1")
    R[label] = cli(code)
    print(label, R[label])


print(text("start_stop_play", {"is_start": True}))
time.sleep(8)
R["viewport"] = cli("return tostring(workspace.CurrentCamera.ViewportSize)")
# A) galerie, aucun portail
stand(0, 12, (0, 5, 40))
measure("A_galerie_sans_portail")
# B) un portail posé, vue en direct visible
stand(-10.5, 39.5, (-10.5, 5.9, 48))
api("aim", True)
time.sleep(0.6)
api("shoot")
time.sleep(3.8)
stand(2, 38.2, (2, 0, 43))
face((2, -0.5, 42.5))
api("key", "PhotoPlace")
time.sleep(0.8)
api("key", "PhotoPlace")
time.sleep(1.5)
stand(2, 36.5, (2, 3.5, 48))
measure("B_un_portail_visible")
# C) deux portails visibles côte à côte
stand(-10.5, 39.5, (-10.5, 5.9, 48))
api("aim", True)
time.sleep(0.6)
api("shoot")
time.sleep(3.8)
stand(-6, 38.2, (-6, 0, 43))
face((-6, -0.5, 42.5))
api("key", "PhotoPlace")
time.sleep(0.8)
api("key", "PhotoPlace")
time.sleep(1.5)
R["C_portails_posés"] = srv('local n = 0 for _, m in workspace.PhotoPlaced:GetChildren() do if m:GetAttribute("Kind") == "Portal" then n += 1 end end return n')
stand(-2, 34, (-2, 3.5, 48))
measure("C_deux_portails_visibles")
# D) traversée d'un portail (fenêtre de 5 s contenant la traversée)
stand(2, 38.2, (2, 3.5, 48))
measure("D_traversee", 5, 'game.Players.LocalPlayer.Character.Humanoid:MoveTo(Vector3.new(-2, 3, 47))')
R["D_apres"] = cli('return tostring(game.Players.LocalPlayer:GetAttribute("PhotoLastCross")) .. " z=" .. string.format("%.0f", workspace.CurrentCamera.CFrame.Position.Z)')
# E) dans la cour (destination)
measure("E_cour")
R["instances_client"] = cli("return #workspace:GetDescendants()")
print(text("start_stop_play", {"is_start": False}))
hw = subprocess.run(["powershell", "-NoProfile", "-Command",
                     "$c = Get-CimInstance Win32_Processor | Select-Object -First 1; $g = Get-CimInstance Win32_VideoController | Select-Object -ExpandProperty Name; "
                     "$m = [math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB); "
                     "$d = Get-CimInstance Win32_VideoController | Select-Object -First 1; "
                     "\"CPU: $($c.Name) | GPU: $($g -join ', ') | RAM: $m Go | Écran: $($d.CurrentHorizontalResolution)x$($d.CurrentVerticalResolution) $($d.CurrentRefreshRate) Hz\""],
                    capture_output=True, text=True).stdout.strip()
R["machine"] = hw
out = pathlib.Path(next((a.split("=", 1)[1] for a in sys.argv if a.startswith("--out=")), "art/captures/gate-02c"))
out.mkdir(parents=True, exist_ok=True)
(out / "perf.json").write_text(json.dumps(R, indent=1, ensure_ascii=False), encoding="utf-8")
print(json.dumps(R, indent=1, ensure_ascii=False))
