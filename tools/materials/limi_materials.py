"""LIMI — générateur de matériaux PBR originaux (Gate 01B).

À exécuter DANS Blender (testé 5.3, via Blender MCP) :
    exec(open(r"<repo>/tools/materials/limi_materials.py").read())

Produit, sans aucune ressource tierce :
  art/materials/textures/<Mat>_{Color,Normal,Roughness,Metalness}.png
  art/materials/LIMI_materials.blend   (matériaux de prévisualisation Principled)

Méthode : bruit filtré dans le domaine fréquentiel (FFT) → textures parfaitement
raccordables (tileables) par construction. Graine fixe → résultat déterministe.
Normal maps : espace tangent, convention OpenGL (+Y), attendue par Roblox.
Les teintes de base sont calibrées sur REF-01 (art/references/REF-01.png).
"""
import os
import numpy as np

try:
    import bpy
except ImportError:  # exécution hors Blender : export PNG via imageio si dispo
    bpy = None

REPO = os.environ.get("LIMI_REPO", r"c:\Users\zulus\Desktop\LIMI")
OUT = os.path.join(REPO, "art", "materials", "textures")
os.makedirs(OUT, exist_ok=True)


# ---------------------------------------------------------------- primitives
def fft_noise(n, beta, seed, aniso=(1.0, 1.0)):
    """Bruit 1/f^beta tileable, normalisé 0..1. aniso étire les fréquences (x, y)."""
    rng = np.random.default_rng(seed)
    white = rng.normal(size=(n, n))
    fy = np.fft.fftfreq(n)[:, None] * aniso[1]
    fx = np.fft.fftfreq(n)[None, :] * aniso[0]
    k = np.sqrt(fx * fx + fy * fy)
    k[0, 0] = 1.0
    spec = np.fft.fft2(white) / (k ** beta)
    spec[0, 0] = 0
    out = np.real(np.fft.ifft2(spec))
    out -= out.min()
    return out / max(out.max(), 1e-9)


def band(n, lo, hi, seed):
    """Bruit passe-bande (taches de taille contrôlée), 0..1."""
    rng = np.random.default_rng(seed)
    f = np.fft.fft2(rng.normal(size=(n, n)))
    fy = np.fft.fftfreq(n)[:, None] * n
    fx = np.fft.fftfreq(n)[None, :] * n
    k = np.sqrt(fx * fx + fy * fy)
    f *= ((k >= lo) & (k <= hi)).astype(float)
    out = np.real(np.fft.ifft2(f))
    out -= out.min()
    return out / max(out.max(), 1e-9)


def normal_from_height(h, strength):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5
    drow = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5
    nx, ny, nz = -dx * strength, drow * strength, np.ones_like(h)
    l = np.sqrt(nx * nx + ny * ny + nz * nz)
    return np.stack([nx / l, ny / l, nz / l], -1) * 0.5 + 0.5


def rgb(c):
    return np.array(c, dtype=float) / 255.0


def save(name, arr, color=True):
    """arr: HxW (gris) ou HxWx3, valeurs 0..1. Écrit un PNG 8 bits."""
    arr = np.clip(arr, 0, 1)
    if arr.ndim == 2:
        arr = np.repeat(arr[..., None], 3, -1)
    h, w, _ = arr.shape
    path = os.path.join(OUT, name + ".png")
    if bpy:
        old = bpy.data.images.get(name)
        if old:
            bpy.data.images.remove(old)
        img = bpy.data.images.new(name, w, h, alpha=False)
        # l'espace colorimétrique AVANT les pixels : le changer recharge l'image
        img.colorspace_settings.name = "sRGB" if color else "Non-Color"
        rgba = np.concatenate([arr, np.ones((h, w, 1))], -1)[::-1]  # Blender : bas → haut
        img.pixels.foreach_set(np.ascontiguousarray(rgba, dtype=np.float32).ravel())
        img.update()
        img.filepath_raw = path
        img.file_format = "PNG"
        img.save()
    else:
        import imageio.v3 as iio
        iio.imwrite(path, (arr * 255 + 0.5).astype(np.uint8))
    return path


# ---------------------------------------------------------------- matériaux
def plaster(n=1024):
    """Plâtre ivoire chaud, mat, grain fin et discret."""
    low = fft_noise(n, 2.2, 11)
    fine = fft_noise(n, 0.9, 12)
    base = rgb((236, 226, 208))  # v2 Gate 01C : ivoire plus lumineux
    col = base[None, None] * (0.965 + 0.05 * low[..., None] + 0.025 * fine[..., None])
    h = 0.6 * fine + 0.4 * fft_noise(n, 1.6, 13)
    save("Plaster_Color", col)
    save("Plaster_Normal", normal_from_height(h, 1.6), False)
    save("Plaster_Roughness", 0.86 + 0.08 * fine, False)
    save("Plaster_Metalness", np.zeros((n, n)), False)


def stone(n=1024):
    """Pierre beige satinée (calcaire/travertin), variations subtiles, fins pores."""
    clouds = fft_noise(n, 2.4, 21)
    mid = band(n, 6, 30, 22)
    rng = np.random.default_rng(23)
    pores = (rng.random((n, n)) > 0.9985).astype(float)
    pores = np.maximum(pores, np.roll(pores, 1, 1) * 0.6)
    vein = np.abs(np.sin((fft_noise(n, 2.0, 24) * 9.0 + np.linspace(0, 6, n)[None, :]) * np.pi))
    vein = (vein < 0.04).astype(float) * 0.5
    base = rgb((238, 228, 206))  # v2 Gate 01C : beige lumineux, moins rose
    tone = 0.94 + 0.08 * clouds + 0.04 * mid - 0.05 * vein - 0.18 * pores
    col = base[None, None] * tone[..., None]
    col[..., 0] *= 1.0 + 0.015 * (clouds - 0.5)  # légère dérive chaude
    h = 0.5 * fft_noise(n, 1.2, 25) - 0.8 * pores
    save("Stone_Color", col)
    save("Stone_Normal", normal_from_height(h, 1.2), False)
    save("Stone_Roughness", 0.42 + 0.12 * mid + 0.3 * pores, False)
    save("Stone_Metalness", np.zeros((n, n)), False)


def tile_water(n=512, count=8):
    """Mosaïque vert d'eau désaturé, joints fins clairs (8×8 carreaux par texture)."""
    cell = n // count
    rng = np.random.default_rng(31)
    yy, xx = np.mgrid[0:n, 0:n]
    u, v = (xx % cell) / cell, (yy % cell) / cell
    grout_w = 0.07
    edge = np.minimum(np.minimum(u, 1 - u), np.minimum(v, 1 - v))
    grout = (edge < grout_w / 2).astype(float)
    # bord arrondi du carreau émaillé
    bevel = np.clip((edge - grout_w / 2) / 0.08, 0, 1)
    jitter = rng.normal(0, 1, (count, count))
    tone = jitter[(yy // cell) % count, (xx // cell) % count]
    base = rgb((158, 186, 172))  # sauge désaturée (REF-01), v2
    tilecol = base[None, None] * (1.0 + 0.035 * tone[..., None]) * (0.97 + 0.04 * fft_noise(n, 1.0, 32)[..., None])
    groutcol = rgb((212, 208, 196))[None, None] * np.ones((n, n, 1))
    col = tilecol * (1 - grout[..., None]) + groutcol * grout[..., None]
    h = bevel * (1 - grout) + 0.02 * fft_noise(n, 1.0, 33)
    save("TileWater_Color", col)
    save("TileWater_Normal", normal_from_height(h, 5.0), False)
    save("TileWater_Roughness", 0.46 * (1 - grout) + 0.88 * grout, False)  # émail satiné, v2
    save("TileWater_Metalness", np.zeros((n, n)), False)


def concrete(n=1024):
    """Béton minéral chaud pour la fosse : marbrures, pores, joints de banche discrets."""
    mott = fft_noise(n, 2.3, 41)
    mid = band(n, 10, 60, 42)
    rng = np.random.default_rng(43)
    pores = (rng.random((n, n)) > 0.996).astype(float)
    rows = np.zeros((n, n))
    for y in (n // 4, 3 * n // 4):  # deux joints de banche horizontaux par tuile
        rows[y - 1:y + 1, :] = 1.0
    base = rgb((178, 170, 158))
    tone = 0.9 + 0.14 * mott + 0.05 * mid - 0.25 * pores - 0.08 * rows
    col = base[None, None] * tone[..., None]
    h = 0.6 * mid + 0.3 * fft_noise(n, 1.0, 44) - pores - 0.5 * rows
    save("Concrete_Color", col)
    save("Concrete_Normal", normal_from_height(h, 1.4), False)
    save("Concrete_Roughness", 0.78 + 0.12 * mid, False)
    save("Concrete_Metalness", np.zeros((n, n)), False)


def metal_brushed(n=512):
    """Métal légèrement brossé (stries horizontales), clair et satiné."""
    streak = fft_noise(n, 1.4, 51, aniso=(40.0, 1.0))
    soft = fft_noise(n, 2.2, 52)
    base = rgb((188, 187, 182))
    col = base[None, None] * (0.93 + 0.06 * streak[..., None] + 0.03 * soft[..., None])
    save("MetalBrushed_Color", col)
    save("MetalBrushed_Normal", normal_from_height(streak, 0.8), False)
    save("MetalBrushed_Roughness", 0.34 + 0.12 * streak, False)
    save("MetalBrushed_Metalness", np.ones((n, n)) * 0.95, False)


MATERIALS = {
    "Plaster": plaster,
    "Stone": stone,
    "TileWater": tile_water,
    "Concrete": concrete,
    "MetalBrushed": metal_brushed,
}


def build_preview_materials():
    """Matériaux Principled de prévisualisation dans le .blend (source éditable)."""
    for name in MATERIALS:
        mat = bpy.data.materials.get("LIMI_" + name) or bpy.data.materials.new("LIMI_" + name)
        mat.use_nodes = True
        nt = mat.node_tree
        bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
        for n in [n for n in nt.nodes if n.type == "TEX_IMAGE" or n.type == "NORMAL_MAP"]:
            nt.nodes.remove(n)

        def tex(kind, color):
            t = nt.nodes.new("ShaderNodeTexImage")
            t.image = bpy.data.images.get(f"{name}_{kind}")
            return t

        nt.links.new(tex("Color", True).outputs["Color"], bsdf.inputs["Base Color"])
        nt.links.new(tex("Roughness", False).outputs["Color"], bsdf.inputs["Roughness"])
        nt.links.new(tex("Metalness", False).outputs["Color"], bsdf.inputs["Metallic"])
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nt.links.new(tex("Normal", False).outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])


def run():
    for fn in MATERIALS.values():
        fn()
    if bpy:
        build_preview_materials()
        blend = os.path.join(REPO, "art", "materials", "LIMI_materials.blend")
        mats = {bpy.data.materials["LIMI_" + n] for n in MATERIALS}
        imgs = {i for i in bpy.data.images if i.name.split("_")[0] in MATERIALS}
        for i in imgs:  # chemins relatifs au .blend (art/materials/)
            i.filepath = "//textures/" + i.name + ".png"
        # n'écrit QUE les matériaux et leurs images (pas la scène ouverte)
        bpy.data.libraries.write(blend, mats | imgs, fake_user=True, path_remap="NONE")
    return sorted(os.listdir(OUT))


if __name__ == "__main__" or bpy:
    print(run())
