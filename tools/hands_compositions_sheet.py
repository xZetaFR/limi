"""LIMI — planches de comparaison des compositions FPS (Gate 02F), à partir des rendus
Blender de tools/meshes/limi_arms.py (render_state) et de mesures.json.
    python tools/hands_compositions_sheet.py → art/captures/gate-02f/mains/compositions/planche_{A,B,C}.png + planche_comparaison.png
"""
import json
import pathlib

from PIL import Image, ImageDraw, ImageFont

D = pathlib.Path("art/captures/gate-02f/mains/compositions")
M = json.loads((D / "mesures.json").read_text(encoding="utf-8"))
F = ImageFont.truetype("C:/Windows/Fonts/arial.ttf", 26)
FS = ImageFont.truetype("C:/Windows/Fonts/arial.ttf", 19)
LIM = M["limites_deg"]


def flag(key, v):
    cmin, cmax, lmin, lmax = LIM[key]
    return "" if cmin <= v <= cmax else (" (limite)" if lmin <= v <= lmax else " HORS LIMITE")


def metrics(st):
    lines = []
    for side, nm in (("R", "droite"), ("L", "gauche")):
        b = M_[st][side]["bras"]
        lines.append(f"main {nm} : poignet flexion {b['flex']:+.0f}°{flag('flex', b['flex'])}, déviation {b['dev']:+.0f}°{flag('dev', b['dev'])}, "
                     f"pronation {b['pron']:+.0f}°{flag('pron', b['pron'])}, coude {b['elbow']:.0f}°{flag('elbow', b['elbow'])}")
    return lines


sheets = []
for k in ("A", "B", "C"):
    M_ = M[k]
    W = 1920
    fa = Image.open(D / f"{k}_appareil_fps.png").convert("RGB").resize((960, 504))
    ft = Image.open(D / f"{k}_tirage_fps.png").convert("RGB").resize((960, 504))
    ex = [Image.open(D / f"{k}_{s}.png").convert("RGB").resize((640, 336)) for s in ("appareil_ext", "tirage_ext", "tirage_profil")]
    H = 60 + 504 + 40 + 336 + 40 + 110
    img = Image.new("RGB", (W, H), (24, 24, 26))
    d = ImageDraw.Draw(img)
    d.text((20, 16), M_["definition"]["titre"], font=F, fill=(240, 240, 240))
    img.paste(fa, (0, 60))
    img.paste(ft, (960, 60))
    d.text((20, 60 + 504 + 8), "Vue FPS — appareil à deux mains", font=FS, fill=(210, 210, 210))
    d.text((980, 60 + 504 + 8), "Vue FPS — tirage tenu par la main gauche", font=FS, fill=(210, 210, 210))
    y = 60 + 504 + 40
    for i, e in enumerate(ex):
        img.paste(e, (i * 640, y))
    for i, t in enumerate(("Extérieur — appareil à deux mains", "Extérieur — tirage tenu", "Profil — tirage tenu")):
        d.text((i * 640 + 14, y + 336 + 8), t, font=FS, fill=(210, 210, 210))
    y += 336 + 40
    d.text((20, y), "Appareil à deux mains — " + " | ".join(metrics("appareil")), font=FS, fill=(235, 220, 170))
    d.text((20, y + 30), "Tirage tenu — " + " | ".join(metrics("tirage")), font=FS, fill=(235, 220, 170))
    d.text((20, y + 64), "Mesures calculées sur la chaîne épaule-coude-poignet (cm, degrés). Mannequin gris = repère d'inspection, invisible en jeu.",
           font=FS, fill=(150, 150, 150))
    out = D / f"planche_{k}.png"
    img.save(out)
    sheets.append(img)
    print(out)
# comparaison côte à côte : les deux vues FPS de chaque composition
cmp = Image.new("RGB", (1920, 3 * (504 + 50)), (24, 24, 26))
d = ImageDraw.Draw(cmp)
for i, k in enumerate(("A", "B", "C")):
    y = i * (504 + 50)
    d.text((20, y + 12), M[k]["definition"]["titre"], font=F, fill=(240, 240, 240))
    cmp.paste(Image.open(D / f"{k}_appareil_fps.png").convert("RGB").resize((960, 504)), (0, y + 50))
    cmp.paste(Image.open(D / f"{k}_tirage_fps.png").convert("RGB").resize((960, 504)), (960, y + 50))
cmp.save(D / "planche_comparaison.png")
print(D / "planche_comparaison.png")
