"""LIMI — tirages photographiques originaux de la Galerie (Gate 01B).

À exécuter DANS Blender (testé 5.3 via Blender MCP). Construit trois petites
scènes architecturales abstraites, les rend en noir et blanc et écrit :
  art/prints/PRINT-01_arcade.png    galerie d'arcades en enfilade, soleil rasant
  art/prints/PRINT-02_sphere.png    sphère sur un plan infini, horizon brumeux
  art/prints/PRINT-03_escalier.png  volée de marches contre un mur, baie haute
Compositions originales, aucune image ni asset tiers. Scènes créées dans des
Scene dédiées puis supprimées : la scène ouverte de l'utilisateur n'est pas modifiée.
"""
import math
import os
import bpy
import numpy as np

REPO = os.environ.get("LIMI_REPO", r"c:\Users\zulus\Desktop\LIMI")
OUT = os.path.join(REPO, "art", "prints")
os.makedirs(OUT, exist_ok=True)
W, H = 640, 800


def new_scene(name, ambient=0.6):
    old = bpy.data.scenes.get(name)
    if old:
        bpy.data.scenes.remove(old)
    sc = bpy.data.scenes.new(name)
    sc.render.engine = "BLENDER_EEVEE"
    sc.render.resolution_x, sc.render.resolution_y = W, H
    sc.render.resolution_percentage = 100
    try:
        sc.view_settings.view_transform = "AgX"
    except TypeError:
        pass
    world = bpy.data.worlds.new(name + "_World")
    world.use_nodes = True
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = (0.55, 0.57, 0.6, 1)
    bg.inputs["Strength"].default_value = ambient
    sc.world = world
    return sc


def mat(name, grey, rough=0.8):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (grey, grey, grey, 1)
    b.inputs["Roughness"].default_value = rough
    return m


def box(sc, name, size, loc, m):
    me = bpy.data.meshes.new(name)
    import bmesh
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    ob.location = loc
    ob.data.materials.append(m)
    sc.collection.objects.link(ob)
    return ob


def cyl(sc, name, r, depth, loc, rot, m):
    import bmesh
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=64, radius1=r, radius2=r, depth=depth)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    ob.location, ob.rotation_euler = loc, rot
    ob.data.materials.append(m)
    sc.collection.objects.link(ob)
    return ob


def sun(sc, rot, strength=4.0, angle=0.6):
    ld = bpy.data.lights.new("Sun", "SUN")
    ld.energy = strength
    ld.angle = math.radians(angle)
    ob = bpy.data.objects.new("Sun", ld)
    ob.rotation_euler = [math.radians(a) for a in rot]
    sc.collection.objects.link(ob)


def camera(sc, loc, rot, lens=35):
    cd = bpy.data.cameras.new("Cam")
    cd.lens = lens
    ob = bpy.data.objects.new("Cam", cd)
    ob.location = loc
    ob.rotation_euler = [math.radians(a) for a in rot]
    sc.collection.objects.link(ob)
    sc.camera = ob


def boolean_cut(target, cutter):
    mod = target.modifiers.new("cut", "BOOLEAN")
    mod.operation = "DIFFERENCE"
    mod.object = cutter
    cutter.hide_render = True
    cutter.display_type = "WIRE"


def render_bw(sc, filename, gamma=1.0, contrast=1.15):
    path = os.path.join(OUT, filename)
    sc.render.filepath = path
    sc.render.image_settings.file_format = "PNG"
    win = bpy.context.window
    prev = win.scene
    win.scene = sc
    bpy.ops.render.render(write_still=True, scene=sc.name)
    win.scene = prev
    img = bpy.data.images.load(path, check_existing=False)
    px = np.empty(img.size[0] * img.size[1] * 4, dtype=np.float32)
    img.pixels.foreach_get(px)
    px = px.reshape(-1, 4)
    lum = px[:, 0] * 0.2126 + px[:, 1] * 0.7152 + px[:, 2] * 0.0722
    lum = np.clip((lum - 0.5) * contrast + 0.5, 0, 1) ** gamma
    # grain argentique très léger, déterministe
    lum = np.clip(lum + np.random.default_rng(7).normal(0, 0.012, lum.shape), 0, 1)
    px[:, 0] = px[:, 1] = px[:, 2] = lum
    img.pixels.foreach_set(px.ravel())
    img.update()
    img.filepath_raw = path
    img.save()
    bpy.data.images.remove(img)
    return path


def cleanup(sc):
    for ob in list(sc.collection.objects):
        bpy.data.objects.remove(ob, do_unlink=True)
    bpy.data.scenes.remove(sc)


def print_arcade():
    sc = new_scene("LIMI_Print_Arcade")
    white = mat("P_White", 0.82)
    floor = mat("P_Floor", 0.6, 0.6)
    box(sc, "Floor", (8, 60, 0.2), (0, 20, -0.1), floor)
    for side in (-1, 1):
        wall = box(sc, f"Wall{side}", (0.6, 60, 6), (side * 2.6, 20, 3), white)
        for i in range(12):
            y = -6 + i * 4.5
            c = box(sc, f"Cut{side}_{i}", (1.0, 2.4, 3.2), (side * 2.6, y, 1.6), white)
            boolean_cut(wall, c)
            k = cyl(sc, f"CutA{side}_{i}", 1.2, 1.0, (side * 2.6, y, 3.2), (0, math.radians(90), 0), white)
            boolean_cut(wall, k)
    box(sc, "Roof", (6, 60, 0.4), (0, 20, 6.2), white)
    box(sc, "End", (6, 0.5, 6), (0, 48, 3), white)
    sun(sc, (55, 0, -62), 5.0)
    camera(sc, (0.4, -9, 1.6), (90, 0, 0), 32)
    p = render_bw(sc, "PRINT-01_arcade.png", contrast=1.25)
    cleanup(sc)
    return p


def print_sphere():
    sc = new_scene("LIMI_Print_Sphere", 0.35)
    bg = next(n for n in sc.world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = (0.75, 0.76, 0.78, 1)
    ground = mat("P_Ground", 0.55, 0.9)
    ball = mat("P_Ball", 0.85, 0.35)
    box(sc, "Ground", (400, 400, 0.2), (0, 150, -0.1), ground)
    cyl_ob = None
    import bmesh
    me = bpy.data.meshes.new("Sphere")
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=96, v_segments=48, radius=1.0)
    bm.to_mesh(me)
    bm.free()
    for f in me.polygons:
        f.use_smooth = True
    ob = bpy.data.objects.new("Ball", me)
    ob.location = (0.6, 9, 1.0)
    ob.data.materials.append(ball)
    sc.collection.objects.link(ob)
    sun(sc, (68, 0, 125), 3.5, 2.0)
    camera(sc, (0, 0, 1.2), (88, 0, 0), 50)
    p = render_bw(sc, "PRINT-02_sphere.png", contrast=1.45)
    cleanup(sc)
    return p


def print_stair():
    sc = new_scene("LIMI_Print_Stair", 0.15)
    white = mat("P_White2", 0.8)
    stone = mat("P_Stone", 0.68, 0.7)
    box(sc, "Floor", (20, 20, 0.2), (0, 0, -0.1), stone)
    back = box(sc, "Back", (20, 0.5, 14), (0, 3, 7), white)
    side = box(sc, "Side", (0.5, 12, 14), (-4, -3, 7), white)
    win = box(sc, "WinCut", (2.2, 1.2, 3.0), (2.5, 3, 10.5), white)
    boolean_cut(back, win)
    n = 14
    for i in range(n):
        box(sc, f"Step{i}", (1.6, 0.55, 0.4 * (i + 1)), (-2.6 + i * 0.55, 2.0, 0.2 * (i + 1)), stone)
    sun(sc, (58, 0, 62), 6.0, 0.5)
    camera(sc, (1.5, -9, 4.2), (82, 0, 8), 35)
    p = render_bw(sc, "PRINT-03_escalier.png", contrast=1.5, gamma=1.1)
    cleanup(sc)
    return p


def run():
    return [print_arcade(), print_sphere(), print_stair()]


if __name__ == "__main__":
    print(run())
