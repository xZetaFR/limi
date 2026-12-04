"""LIMI — planche de diagnostic des mains (Gate 02E) à partir de captures RÉELLES Roblox
(images de la vidéo du parcours). Annotations numérotées + propositions (non appliquées).
    python tools/hands_diag_sheet.py  (dans art/captures/gate-02e/mains)"""
from PIL import Image, ImageDraw, ImageFont

F = "C:/Windows/Fonts/arial.ttf"
FB = "C:/Windows/Fonts/arialbd.ttf"
W = 700
frames = [
    ("fps_1.0.png", "A. Appareil tenu à deux mains (galerie)", [(1, 560, 585), (2, 990, 470), (3, 880, 395)]),
    ("fps_12.6.png", "B. Visée : index sur le déclencheur", [(4, 790, 520)]),
    ("fps_16.4.png", "C. Tirage tenu", [(5, 300, 405), (6, 150, 515), (7, 380, 310)]),
    ("fps_23.0.png", "D. Aperçu de pose (tirage en main)", [(8, 365, 385)]),
    ("fps_39.0.png", "E. Cour, à l'ombre", [(9, 940, 450)]),
    ("fps_35.2.png", "F. Cour, au soleil", [(10, 905, 565)]),
]
notes = [
    "1  Pouce gauche géant au premier plan : coussinet plat, sans articulation lisible",
    "2  Main droite : doigts en éventail sur le flanc, silhouette de « gant »",
    "3  Index droit long et rectiligne (aspect bâton), sans phalanges perceptibles",
    "4  Index sur le déclencheur lisible, mais doigt cylindrique uniforme",
    "5  Poignet cassé à ~90° : la main se dresse au-dessus de l'avant-bras",
    "6  Avant-bras nu, long et fin entre manchette et poignet (effet « bras pendant »)",
    "7  Ongle du pouce très clair : effet d'autocollant",
    "8  Main en « bec » au-dessus du tirage : masque le coin de l'image",
    "9  Peau brun foncé à l'ombre…",
    "10 …presque blanche au soleil : le viewmodel subit tout l'éclairage de la scène",
    "11 (ralenti) transport : le tirage oscille d'environ ±15° (ressort de rotation trop souple)",
    "12 (ralenti) atteinte : torsion visible du poignet (interpolation directe entre deux orientations éloignées)",
]
props = [
    "P1  Poignet/avant-bras : manchette 2,5 cm plus près du poignet, poignet et avant-bras +12 %,",
    "      flexion du poignet ≤ 35° dans toutes les prises  → Blender + RÉVISION de l'asset",
    "P2  Doigts : section légèrement aplatie, effilement vers le bout, articulations discrètes",
    "      → Blender + RÉVISION de l'asset",
    "P3  Pouces moins dominants : appui plus bas sur le dos ; appareil reculé et abaissé de ~3 cm",
    "      → données de pose + code (sans asset)",
    "P4  Maintien par la marge basse du tirage (pouce devant, poignet neutre) : image dégagée",
    "      → poses Blender + code (sans asset)",
    "P5  Ongles plus proches de la peau (moins clairs), liseré adouci → texture (révision de l'asset)",
    "P6  Lumière d'appoint très douce liée à la caméra + contraste réduit du viewmodel → code",
    "P7  Transport plus amorti (ζ = 1), roulis du tirage borné ; orientation intermédiaire",
    "      pendant l'atteinte (pas de torsion) → code",
]
cells = []
for path, title, marks in frames:
    im = Image.open(path).convert("RGB")
    sx = W / im.width
    im = im.resize((W, int(im.height * sx)))
    d = ImageDraw.Draw(im)
    f = ImageFont.truetype(FB, 20)
    for n, x, y in marks:
        x, y = x * sx, y * sx
        d.ellipse([x - 30, y - 30, x + 30, y + 30], outline=(230, 40, 40), width=4)
        d.rectangle([x + 22, y - 44, x + 52, y - 18], fill=(230, 40, 40))
        d.text((x + 25, y - 44), str(n), fill="white", font=f)
    band = Image.new("RGB", (W, 32), (28, 26, 24))
    ImageDraw.Draw(band).text((10, 5), title, fill=(240, 236, 226), font=ImageFont.truetype(FB, 19))
    c = Image.new("RGB", (W, band.height + im.height))
    c.paste(band, (0, 0))
    c.paste(im, (0, band.height))
    cells.append(c)
ch = cells[0].height
grid = Image.new("RGB", (W * 3, ch * 2), "white")
for i, c in enumerate(cells):
    grid.paste(c, ((i % 3) * W, (i // 3) * ch))
strips = [Image.open(p).convert("RGB") for p in ("ralenti_saisie.png", "ralenti_lacher_retour.png")]
strips = [s.resize((W * 3, int(s.height * W * 3 / s.width))) for s in strips]
txt_h = 40 + 30 * (len(notes) + 1) + 30 * (len(props) + 1)
sheet = Image.new("RGB", (W * 3, 70 + grid.height + sum(s.height + 34 for s in strips) + txt_h), (246, 243, 236))
d = ImageDraw.Draw(sheet)
d.text((20, 18), "Gate 02E — Diagnostic des mains (captures réelles Roblox, Play, vue FPS) — aucune modification appliquée", fill=(20, 20, 20), font=ImageFont.truetype(FB, 28))
y = 70
sheet.paste(grid, (0, y))
y += grid.height
for s, lab in zip(strips, ("Ralenti ×4 — atteinte, saisie et transport (images à 15 i/s)", "Ralenti ×4 — lâcher et retour de la main gauche")):
    d.text((20, y + 6), lab, fill=(20, 20, 20), font=ImageFont.truetype(FB, 20))
    sheet.paste(s, (0, y + 34))
    y += s.height + 34
fn = ImageFont.truetype(F, 21)
d.text((20, y + 12), "Constats", fill=(150, 30, 30), font=ImageFont.truetype(FB, 23))
y += 44
for n in notes:
    d.text((30, y), n, fill=(20, 20, 20), font=fn)
    y += 30
d.text((20, y + 10), "Corrections proposées (à valider avant toute modification ou tout téléversement)", fill=(30, 90, 40), font=ImageFont.truetype(FB, 23))
y += 44
for p in props:
    d.text((30, y), p, fill=(20, 20, 20), font=fn)
    y += 30
sheet.save("planche_diagnostic_mains.png")
print(sheet.size)
