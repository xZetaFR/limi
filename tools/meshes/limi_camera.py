"""LIMI — appareil instantané original + bras du viewmodel (Gate 02).

À exécuter DANS Blender (testé 5.3 via Blender MCP). Scène dédiée, supprimée après
export. Aucun logo, aucune marque. Unités : centimètres modélisés, exportés tels quels (1 cm = 1 m GLB) ; la
taille finale est donnée dans Roblox par Model:ScaleTo (PhotoSystem/Viewmodel).

  art/meshes/LIMI_InstantCamera.glb   pièces séparées (matériaux/animation) :
      Cam_Body       boîtier ivoire mat, arêtes adoucies, fente d'éjection en bas
      Cam_Face       façade graphite
      Cam_Lens       objectif circulaire noir (fût + bague)
      Cam_Glass      lentille (verre sombre)
      Cam_Button     déclencheur terre cuite
      Cam_Finder     viseur (fenêtre avant + oculaire arrière)
      Cam_Flash      fenêtre de flash dépolie
  art/meshes/LIMI_Arms.glb            Arm_R / Arm_L : manche graphite + main sobre
Repère : X largeur, Y profondeur (+Y = avant, objectif), Z haut. Origine = centre du boîtier.
"""
import math
import os

import bmesh
import bpy
from mathutils import Vector

REPO = os.environ.get("LIMI_REPO", r"c:\Users\zulus\Desktop\LIMI")
OUT = os.path.join(REPO, "art", "meshes")
os.makedirs(OUT, exist_ok=True)

W, D, H = 15.0, 11.0, 10.0  # boîtier (cm)


def scene():
    old = bpy.data.scenes.get("LIMI_Camera")
    if old:
        for ob in list(old.collection.objects):
            bpy.data.objects.remove(ob, do_unlink=True)
        bpy.data.scenes.remove(old)
    return bpy.data.scenes.new("LIMI_Camera")


def mat(name, rgb, rough=0.6, metal=0.0):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*rgb, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    return m


def obj(sc, name, bm, material, bevel=None, smooth=True):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    me.materials.append(material)
    sc.collection.objects.link(ob)
    if bevel:
        mod = ob.modifiers.new("Bevel", "BEVEL")
        mod.width, mod.segments = bevel
        mod.limit_method = "ANGLE"
        mod.angle_limit = math.radians(35)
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


def cyl_y(r, depth, loc, seg=64, r2=None):
    """Cylindre d'axe Y (avant)."""
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r, radius2=r2 if r2 else r, depth=depth)
    bmesh.ops.rotate(bm, verts=bm.verts, cent=(0, 0, 0), matrix=__import__("mathutils").Matrix.Rotation(math.radians(90), 3, "X"))
    bmesh.ops.translate(bm, vec=loc, verts=bm.verts)
    return bm


def boolean(ob, cutter_bm, name="cut", op="DIFFERENCE"):
    me = bpy.data.meshes.new(name)
    cutter_bm.to_mesh(me)
    cutter_bm.free()
    cut = bpy.data.objects.new(name, me)
    ob.users_collection[0].objects.link(cut)
    mod = ob.modifiers.new(name, "BOOLEAN")
    mod.operation = op
    mod.object = cut
    mod.solver = "EXACT"
    cut.hide_render = True
    cut.hide_viewport = True
    return cut


def build_camera(sc):
    ivory = mat("Cam_Ivory", (0.80, 0.74, 0.62), 0.55)
    graphite = mat("Cam_Graphite", (0.035, 0.04, 0.042), 0.45)
    black = mat("Cam_Black", (0.012, 0.012, 0.013), 0.35)
    glass = mat("Cam_Glass", (0.02, 0.03, 0.035), 0.05)
    terra = mat("Cam_Terracotta", (0.46, 0.13, 0.07), 0.5)
    frost = mat("Cam_Frost", (0.85, 0.86, 0.84), 0.25)
    cutters = []

    # boîtier : bloc principal + bosse supérieure du viseur, arêtes adoucies
    body = obj(sc, "Cam_Body", box((W, D, H)), ivory)
    top = box((W * 0.56, D * 0.7, 2.2), (-W * 0.1, -0.6, H / 2 + 1.0))
    me = bpy.data.meshes.new("tmp_top")
    top.to_mesh(me)
    top.free()
    topob = bpy.data.objects.new("tmp_top", me)
    sc.collection.objects.link(topob)
    mod = body.modifiers.new("Top", "BOOLEAN")
    mod.operation, mod.object, mod.solver = "UNION", topob, "EXACT"
    topob.hide_render = topob.hide_viewport = True
    cutters.append(topob)
    # fente d'éjection horizontale en bas de la face avant
    cutters.append(boolean(body, box((W * 0.72, 3.0, 0.45), (0, D / 2, -H / 2 + 1.1)), "Slot"))
    bm = body.modifiers.new("Bevel", "BEVEL")
    bm.width, bm.segments, bm.limit_method = 0.9, 4, "ANGLE"
    bm.angle_limit = math.radians(35)
    bm.harden_normals = True

    # façade graphite (plaque en léger relief sur la face avant)
    face = obj(sc, "Cam_Face", box((W - 1.6, 0.5, H - 3.4), (0, D / 2 + 0.2, 0.6)), graphite, bevel=(0.25, 3))
    # objectif : fût + bague, lentille
    lens = obj(sc, "Cam_Lens", cyl_y(3.1, 2.6, (1.0, D / 2 + 1.4, 0.4)), black, bevel=(0.25, 3))
    ring = cyl_y(3.6, 0.6, (1.0, D / 2 + 0.55, 0.4))
    bpy.data.meshes.new("x")
    ringob = obj(sc, "tmp_ring", ring, black)
    m2 = lens.modifiers.new("Ring", "BOOLEAN")
    m2.operation, m2.object, m2.solver = "UNION", ringob, "EXACT"
    ringob.hide_render = ringob.hide_viewport = True
    cutters.append(ringob)
    obj(sc, "Cam_Glass", cyl_y(2.3, 0.3, (1.0, D / 2 + 2.6, 0.4)), glass)
    # déclencheur terre cuite (face avant droite)
    obj(sc, "Cam_Button", cyl_y(0.95, 0.9, (W / 2 - 1.9, D / 2 + 0.65, 2.6)), terra, bevel=(0.2, 3))
    # viseur : fenêtre avant sur la bosse + oculaire arrière
    finder = obj(sc, "Cam_Finder", box((2.6, 0.6, 1.5), (-W * 0.24, D * 0.35 - 0.6 + 0.25, H / 2 + 1.0)), graphite, bevel=(0.15, 2))
    eye = box((2.4, 0.8, 1.6), (-W * 0.24, -D * 0.35 - 0.6 - 0.35, H / 2 + 1.0))
    eyeob = obj(sc, "tmp_eye", eye, graphite)
    m3 = finder.modifiers.new("Eye", "BOOLEAN")
    m3.operation, m3.object, m3.solver = "UNION", eyeob, "EXACT"
    eyeob.hide_render = eyeob.hide_viewport = True
    cutters.append(eyeob)
    # fenêtre de flash dépolie (face avant gauche, haut)
    obj(sc, "Cam_Flash", box((3.4, 0.4, 1.6), (-W / 2 + 3.0, D / 2 + 0.55, 2.9)), frost, bevel=(0.12, 2))
    return cutters


def build_arms(sc):
    sleeve = mat("Arm_Sleeve", (0.06, 0.065, 0.07), 0.8)
    skin = mat("Arm_Skin", (0.62, 0.43, 0.33), 0.55)
    made = []
    for side, name in ((1, "Arm_R"), (-1, "Arm_L")):
        bm = bmesh.new()
        # manche : tronc de cône le long de Y (vers l'avant), poignet à Y=0
        bmesh.ops.create_cone(bm, cap_ends=True, segments=32, radius1=4.2, radius2=3.4, depth=26)
        bmesh.ops.rotate(bm, verts=bm.verts, cent=(0, 0, 0), matrix=__import__("mathutils").Matrix.Rotation(math.radians(90), 3, "X"))
        bmesh.ops.translate(bm, vec=(0, -13 - 1.5, 0), verts=bm.verts)
        sl = obj(sc, name, bm, sleeve, bevel=(0.6, 3))
        # main : paume + doigts joints (moufle sobre) + pouce, peau neutre
        hb = box((7.5, 8.5, 2.6), (0, 4.0, 0))
        fing = box((7.0, 5.0, 2.2), (0, 9.6, -0.9))
        bmesh.ops.rotate(fing, verts=fing.verts, cent=(0, 7.5, 0), matrix=__import__("mathutils").Matrix.Rotation(math.radians(-28), 3, "X"))
        thumb = box((2.0, 5.0, 2.0), (side * -4.4, 4.8, 0.6))
        bmesh.ops.rotate(thumb, verts=thumb.verts, cent=(side * -4.4, 3.0, 0.6), matrix=__import__("mathutils").Matrix.Rotation(math.radians(side * 35), 3, "Z"))
        merged = bmesh.new()
        for part in (hb, fing, thumb):
            tmp = bpy.data.meshes.new("tmp")
            part.to_mesh(tmp)
            part.free()
            merged.from_mesh(tmp)
            bpy.data.meshes.remove(tmp)
        hand = obj(sc, name + "_Hand", merged, skin)
        sub = hand.modifiers.new("Sub", "SUBSURF")
        sub.levels = 2
        sub.render_levels = 2
        made.append((sl, hand))
    return made


def export(sc, names, filename):
    win = bpy.context.window
    prev = win.scene
    win.scene = sc
    vl = sc.view_layers[0]
    for o in sc.collection.objects:
        o.select_set(o.name in names, view_layer=vl)
    vl.objects.active = sc.collection.objects[names[0]]
    # pas de mise à l'échelle ici : les booléens (fente, bosse, bague) sont évalués
    # en espace monde ; l'assemblage est mis à l'échelle d'un bloc côté Roblox
    # (Model:ScaleTo) en conservant les positions relatives.
    path = os.path.join(OUT, filename)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=True, export_yup=True)
    win.scene = prev
    return path


def run():
    sc = scene()
    build_camera(sc)
    cam_names = ["Cam_Body", "Cam_Face", "Cam_Lens", "Cam_Glass", "Cam_Button", "Cam_Finder", "Cam_Flash"]
    p1 = export(sc, cam_names, "LIMI_InstantCamera.glb")
    build_arms(sc)
    arm_names = ["Arm_R", "Arm_R_Hand", "Arm_L", "Arm_L_Hand"]
    p2 = export(sc, arm_names, "LIMI_Arms.glb")
    return sc, [p1, p2]


if __name__ == "__main__":
    sc, paths = run()
    print(paths)
