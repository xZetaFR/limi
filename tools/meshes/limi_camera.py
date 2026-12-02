"""LIMI — appareil instantané original v3 + kit de mains articulées (Gate 02B).

À exécuter DANS Blender (testé 5.3 via Blender MCP). Scène dédiée, supprimée après
export. Aucun logo ni marque. Unités : centimètres, exportés tels quels (1 cm = 1 m
GLB) ; l'assemblage est mis à l'échelle d'un bloc dans Roblox (tools/setup_photo_assets.lua).

v3 (Gate 02B) — conçu pour la vue FPS (le joueur voit le DOS, le DESSUS et le flanc droit) :
  boîtier plus compact 13 × 8 × 9 cm, joint de coque, viseur arrière à œilleton,
  trappe arrière, voyant, molette d'exposition, curseur, poignée texturée à droite,
  déclencheur terre cuite sur le dessus (sous l'index), fente d'éjection en bas de face.

  art/meshes/LIMI_InstantCameraV3.glb : Cam_Body, Cam_Seam, Cam_Grip, Cam_Lens, Cam_Glass,
      Cam_Button, Cam_ButtonCollar, Cam_Eyepiece, Cam_EyeGlass, Cam_FinderFront, Cam_Flash,
      Cam_Door, Cam_LED, Cam_Dial, Cam_Switch
  art/meshes/LIMI_HandKit.glb : Hand_Palm, Hand_Segment (capsule unité), Hand_Sleeve
Repère : X droite, Y avant (objectif), Z haut. Origine = centre du boîtier.
"""
import math
import os

import bmesh
import bpy
from mathutils import Matrix

REPO = os.environ.get("LIMI_REPO", r"c:\Users\zulus\Desktop\LIMI")
OUT = os.path.join(REPO, "art", "meshes")
os.makedirs(OUT, exist_ok=True)

W, D, H = 13.0, 8.0, 9.0


def scene():
    old = bpy.data.scenes.get("LIMI_Camera")
    if old:
        for ob in list(old.collection.objects):
            bpy.data.objects.remove(ob, do_unlink=True)
        bpy.data.scenes.remove(old)
    return bpy.data.scenes.new("LIMI_Camera")


def mat(name, rgb, rough=0.6):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*rgb, 1)
    b.inputs["Roughness"].default_value = rough
    return m


def mesh_from(bm, name):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    return me


def obj(sc, name, bm, material, bevel=None, smooth=True, angle=35):
    me = mesh_from(bm, name)
    ob = bpy.data.objects.new(name, me)
    me.materials.append(material)
    sc.collection.objects.link(ob)
    if bevel:
        mod = ob.modifiers.new("Bevel", "BEVEL")
        mod.width, mod.segments = bevel
        mod.limit_method = "ANGLE"
        mod.angle_limit = math.radians(angle)
        mod.harden_normals = True
    if smooth:
        for p in me.polygons:
            p.use_smooth = True
    return ob


def box(size, loc=(0, 0, 0)):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    bmesh.ops.translate(bm, vec=loc, verts=bm.verts)
    return bm


def cyl(r, depth, loc, axis="Y", seg=48, r2=None):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r, radius2=r2 if r2 is not None else r, depth=depth)
    if axis == "Y":
        bmesh.ops.rotate(bm, verts=bm.verts, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(90), 3, "X"))
    elif axis == "X":
        bmesh.ops.rotate(bm, verts=bm.verts, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(90), 3, "Y"))
    bmesh.ops.translate(bm, vec=loc, verts=bm.verts)
    return bm


def cut(sc, ob, bm, name, op="DIFFERENCE"):
    c = bpy.data.objects.new(name, mesh_from(bm, name))
    sc.collection.objects.link(c)
    m = ob.modifiers.new(name, "BOOLEAN")
    m.operation, m.object, m.solver = op, c, "EXACT"
    c.hide_render = c.hide_viewport = True
    return c


def build_camera(sc):
    ivory = mat("Cam_Ivory", (0.80, 0.74, 0.62), 0.55)
    graphite = mat("Cam_Graphite", (0.035, 0.04, 0.042), 0.45)
    leather = mat("Cam_Leather", (0.03, 0.032, 0.034), 0.8)
    black = mat("Cam_Black", (0.012, 0.012, 0.013), 0.35)
    glass = mat("Cam_Glass", (0.02, 0.03, 0.035), 0.05)
    terra = mat("Cam_Terracotta", (0.46, 0.13, 0.07), 0.5)
    frost = mat("Cam_Frost", (0.85, 0.86, 0.84), 0.25)
    led = mat("Cam_LED", (0.25, 0.75, 0.35), 0.3)

    body = obj(sc, "Cam_Body", box((W, D, H)), ivory)
    # joint de coque : rainure périphérique à y = 0.6 (sépare façade et coque arrière)
    ring = box((W + 1, 0.3, H + 1), (0, 0.6, 0))
    inner = box((W - 0.7, 0.4, H - 0.7), (0, 0.6, 0))
    rc = cut(sc, body, ring, "SeamCut")
    ic = cut(sc, rc, inner, "SeamInner")  # la rainure est un anneau (évide le centre du couteau)
    # trappe arrière (rainure rectangulaire fine) et fente d'éjection
    door_o = box((9.2, 0.5, 5.6), (-0.4, -D / 2, -1.2))
    door_i = box((8.8, 0.7, 5.2), (-0.4, -D / 2, -1.2))
    dc = cut(sc, body, door_o, "DoorCut")
    cut(sc, dc, door_i, "DoorInner")
    cut(sc, body, box((9.4, 2.5, 0.38), (0, D / 2, -H / 2 + 1.0)), "Slot")
    bm = body.modifiers.new("Bevel", "BEVEL")
    bm.width, bm.segments, bm.limit_method = 1.7, 6, "ANGLE"
    bm.angle_limit = math.radians(60)
    bm.harden_normals = True
    # bande graphite au fond de la rainure de coque
    obj(sc, "Cam_Seam", box((W - 0.5, 0.22, H - 0.5), (0, 0.6, 0)), graphite)
    # poignée texturée (cuir) : flanc avant-droit, arrondie
    obj(sc, "Cam_Grip", box((3.0, 1.4, 7.4), (W / 2 - 1.9, D / 2 + 0.45, -0.4)), leather, bevel=(0.6, 4))
    # objectif
    lens = obj(sc, "Cam_Lens", cyl(3.0, 2.2, (-1.2, D / 2 + 1.0, -0.2)), black, bevel=(0.25, 3))
    cut(sc, lens, cyl(3.5, 0.5, (-1.2, D / 2 + 0.3, -0.2)), "LensRing", op="UNION")
    obj(sc, "Cam_Glass", cyl(2.2, 0.25, (-1.2, D / 2 + 2.05, -0.2)), glass)
    # déclencheur sur le dessus, au-dessus de la poignée (sous l'index droit)
    obj(sc, "Cam_ButtonCollar", cyl(1.25, 0.35, (W / 2 - 2.0, 1.6, H / 2 + 0.1), axis="Z"), graphite, bevel=(0.1, 2))
    obj(sc, "Cam_Button", cyl(0.9, 0.75, (W / 2 - 2.0, 1.6, H / 2 + 0.4), axis="Z"), terra, bevel=(0.2, 3))
    # viseur : fenêtre avant + œilleton arrière en relief (caoutchouc) avec verre sombre
    obj(sc, "Cam_FinderFront", box((2.4, 0.3, 1.5), (-W / 2 + 2.6, D / 2 + 0.1, H / 2 - 1.5)), glass, bevel=(0.1, 2))
    obj(sc, "Cam_Eyepiece", box((3.4, 1.4, 2.6), (-W / 2 + 2.6, -D / 2 - 0.55, H / 2 - 1.7)), graphite, bevel=(0.55, 4))
    obj(sc, "Cam_EyeGlass", box((2.1, 0.2, 1.4), (-W / 2 + 2.6, -D / 2 - 1.27, H / 2 - 1.7)), glass, bevel=(0.08, 2))
    # flash (bande dépolie en haut de façade)
    obj(sc, "Cam_Flash", box((4.6, 0.3, 1.2), (-1.5, D / 2 + 0.1, H / 2 - 1.2)), frost, bevel=(0.1, 2))
    # trappe arrière (panneau légèrement en retrait) + détails
    obj(sc, "Cam_Door", box((8.6, 0.2, 5.0), (-0.4, -D / 2 + 0.05, -1.2)), mat("Cam_IvoryDark", (0.72, 0.66, 0.55), 0.6), bevel=(0.15, 2))
    obj(sc, "Cam_LED", cyl(0.28, 0.3, (0.6, -D / 2 - 0.1, H / 2 - 1.4)), led)
    obj(sc, "Cam_Dial", cyl(1.1, 0.9, (-W / 2 + 0.2, -0.8, H / 2 - 1.6), axis="X", seg=24), graphite, bevel=(0.12, 2))
    obj(sc, "Cam_Switch", box((1.6, 0.5, 0.7), (W / 2 - 2.2, -D / 2 - 0.15, H / 2 - 1.8)), graphite, bevel=(0.15, 2))


def build_handkit(sc):
    skin = mat("Hand_Skin", (0.62, 0.43, 0.33), 0.55)
    sleeve = mat("Hand_Sleeve", (0.06, 0.065, 0.07), 0.85)
    # paume : bloc arrondi 8.4 (largeur X) × 2.4 (épaisseur Z) × 8.6 (longueur Y), effilé vers les doigts
    bm = box((8.4, 8.6, 2.4), (0, 4.3, 0))
    for v in bm.verts:
        if v.co.y > 6:
            v.co.x *= 0.94
            v.co.z *= 0.85
    pal = obj(sc, "Hand_Palm", bm, skin)
    sub = pal.modifiers.new("Sub", "SUBSURF")
    sub.levels = sub.render_levels = 2
    # segment de doigt : capsule unité, rayon 1, longueur hors-tout 4 le long de Y (0..4)
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=12, radius=1.0)
    for v in bm.verts:
        if v.co.z > 0:
            v.co.z += 1.0
        else:
            v.co.z -= 1.0
    bmesh.ops.rotate(bm, verts=bm.verts, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(-90), 3, "X"))
    bmesh.ops.translate(bm, vec=(0, 2.0, 0), verts=bm.verts)
    obj(sc, "Hand_Segment", bm, skin)
    # manche : avant-bras sobre (tronc de cône) + revers, poignet à y = 0, coude vers -y
    bm = cyl(3.0, 18, (0, -9.4, 0), r2=2.55)
    sl = obj(sc, "Hand_Sleeve", bm, sleeve, bevel=(0.4, 3))
    cut(sc, sl, cyl(2.75, 1.2, (0, -0.6, 0)), "Cuff", op="UNION")


def export(sc, names, filename):
    win = bpy.context.window
    prev = win.scene
    win.scene = sc
    vl = sc.view_layers[0]
    for o in sc.collection.objects:
        o.select_set(o.name in names, view_layer=vl)
    vl.objects.active = sc.collection.objects[names[0]]
    path = os.path.join(OUT, filename)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=True, export_yup=True)
    win.scene = prev
    return path


CAM = ["Cam_Body", "Cam_Seam", "Cam_Grip", "Cam_Lens", "Cam_Glass", "Cam_Button", "Cam_ButtonCollar", "Cam_Eyepiece",
       "Cam_EyeGlass", "Cam_FinderFront", "Cam_Flash", "Cam_Door", "Cam_LED", "Cam_Dial", "Cam_Switch"]
HAND = ["Hand_Palm", "Hand_Segment", "Hand_Sleeve"]


def run(keep=False):
    sc = scene()
    build_camera(sc)
    build_handkit(sc)
    # les mains sont décalées à l'aperçu seulement (export par sélection)
    p1 = export(sc, CAM, "LIMI_InstantCameraV3.glb")
    p2 = export(sc, HAND, "LIMI_HandKit.glb")
    if not keep:
        for ob in list(sc.collection.objects):
            bpy.data.objects.remove(ob, do_unlink=True)
        bpy.data.scenes.remove(sc)
    return [p1, p2]


if __name__ == "__main__":
    print(run(keep=True))
