"""LIMI — planche d'aperçu du viewmodel en Edit (Gate 02C, inspection visuelle).

Construit le vrai Viewmodel (ReplicatedStorage.PhotoSystem) dans la galerie, le
résout dans chaque état, puis l'agrandit ×4 autour de l'œil (positions ET tailles) :
l'image est identique à l'échelle 1 (projection conservée) mais échappe au plan de
coupe proche de la capture Edit. Capture screen_capture FOV 70 depuis l'œil.
    python tools/vm_preview.py out.png [Etat/Photo ...]
"""
import base64
import pathlib
import subprocess
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from studio_mcp import Studio  # noqa: E402

HANDS = "Capsules" if "--capsules" in sys.argv else "Rigged"
STATES = [a for a in sys.argv[2:] if not a.startswith("--")] or ["Ready/none", "Shutter/none", "Eject/eject:0.4", "Eject/eject:1", "Holding/hold", "Preview/preview"]
OUT = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else "vm_sheet.png")
EYE = (2.6, 4.6, 12.0)
LOOK = (2.6, 4.2, 30.0)
K = 4
st = Studio()
tmp = OUT.parent / "_vm"
tmp.mkdir(parents=True, exist_ok=True)
files = []
VIEWS = {  # points de vue de contrôle (repère œil, échelle 1) : position, cible
    "fp": None,
    "right": ((0.9, -0.2, -0.75), (0.2, -0.33, -0.8)),
    "left": ((-0.7, -0.15, -0.75), (0.0, -0.33, -0.8)),
    "top": ((0.15, 0.45, -0.75), (0.15, -0.33, -0.8)),
    "front": ((0.15, -0.2, -1.6), (0.15, -0.33, -0.8)),
}
for spec in STATES:
    spec, _, view = spec.partition("@")
    view = view or "fp"
    state, photo = spec.split("/")
    mode, _, t = photo.partition(":")
    code = f'''
local RS = game:GetService("ReplicatedStorage")
local old = workspace:FindFirstChild("_VMPreview") if old then old:Destroy() end
local folder = Instance.new("Folder") folder.Name = "_VMPreview" folder.Parent = workspace
local Viewmodel = require(RS.PhotoSystem.Client.Viewmodel:Clone())
local eye = CFrame.lookAt(Vector3.new({EYE[0]}, {EYE[1]}, {EYE[2]}), Vector3.new({LOOK[0]}, {LOOK[1]}, {LOOK[2]}))
local vm = Viewmodel.new(RS.PhotoSystem.Assets, {{ Viewmodel = {{ Hands = "{HANDS}" }} }}, folder)
vm:setState("{state}")
local mode, t = "{mode}", {t or "nil"}
for _ = 1, 90 do vm:solve(eye, 1 / 60) end
if mode ~= "none" then
	vm:spawnPhoto(Vector2.new(0.31, 0.38))
	if mode == "eject" then
		for _ = 1, math.floor((t or 1) * 0.9 * 60) do vm:solve(eye, 1 / 60) end
	else
		-- vraie séquence : éjection (1,05 s, comme le contrôleur) puis maintien
		for _ = 1, 63 do vm:solve(eye, 1 / 60) end
		vm:holdPhoto(mode)
		for _ = 1, 150 do vm:solve(eye, 1 / 60) end
	end
else
	for _ = 1, 150 do vm:solve(eye, 1 / 60) end
end
-- agrandissement ×K autour de l'œil (positions, tailles ET os des maillages skinnés)
for _, m in folder:GetChildren() do
	if m:IsA("Model") then
		m.WorldPivot = eye
		m:ScaleTo(m:GetScale() * {K})
	end
end
return "ok " .. string.format("%.4f", vm.fitError)'''
    # le require d'un clone évite le cache de modules entre deux synchronisations
    code = code.replace('local Viewmodel = require(RS.PhotoSystem.Client.Viewmodel:Clone())',
                        'local c = RS.PhotoSystem.Client:Clone() c.Parent = folder local Viewmodel = require(c.Viewmodel)')
    r = st.luau(code)
    if not r.startswith("ok"):
        print(spec, r)
        continue
    f = tmp / (spec.replace("/", "_").replace(":", "") + "_" + view + ".png")
    if VIEWS[view]:
        pe = st.luau(f'''local eye = CFrame.lookAt(Vector3.new({EYE[0]}, {EYE[1]}, {EYE[2]}), Vector3.new({LOOK[0]}, {LOOK[1]}, {LOOK[2]}))
local a, b = eye * (Vector3.new({VIEWS[view][0][0]}, {VIEWS[view][0][1]}, {VIEWS[view][0][2]}) * {K}), eye * (Vector3.new({VIEWS[view][1][0]}, {VIEWS[view][1][1]}, {VIEWS[view][1][2]}) * {K})
return string.format("%f %f %f %f %f %f", a.X, a.Y, a.Z, b.X, b.Y, b.Z)''')
        v = [float(x) for x in pe.split()]
        st.capture(str(f), v[:3], v[3:])
    else:
        st.capture(str(f), list(EYE), list(LOOK))
    files.append(f)
    print(spec, r)
st.luau('local o = workspace:FindFirstChild("_VMPreview") if o then o:Destroy() end return 1')
cols = 3 if len(files) > 2 else len(files)
rows = (len(files) + cols - 1) // cols
inputs = sum([["-i", str(f)] for f in files], [])
# xstack : positions explicites
pos = "|".join(("+".join(["w0"] * (i % cols)) or "0") + "_" + ("+".join(["h0"] * (i // cols)) or "0") for i in range(len(files)))
flt = "".join(f"[{i}:v]scale=800:-1[v{i}];" for i in range(len(files))) + "".join(f"[v{i}]" for i in range(len(files))) + f"xstack=inputs={len(files)}:layout={pos}"
if len(files) == 1:
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", str(files[0]), str(OUT)], check=True)
else:
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", *inputs, "-filter_complex", flt, str(OUT)], check=True)
print(OUT)
