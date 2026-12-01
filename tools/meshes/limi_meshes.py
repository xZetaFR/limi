"""LIMI — meshes adoucis + plante (Gate 01B, lot Blender).

À exécuter DANS Blender (testé 5.3 via Blender MCP). Construit dans une Scene
dédiée (la scène ouverte n'est pas touchée), exporte en GLB et supprime la scène :
  art/meshes/LIMI_Rib.glb      arc doubleau 48 × 41 × 3, ouverture 40, naissance 17,
                               arêtes chanfreinées/arrondies (remplace Kit.Arch des arcs)
  art/meshes/LIMI_Nosing.glb   nez de rive arrondi, profil 1 × 0,45, longueur 1
                               (étiré en longueur dans Roblox : profil constant)
  art/meshes/LIMI_Planter.glb  bac cylindrique minéral, Ø 2,8 × 2,6
  art/meshes/LIMI_Plant.glb    plante retombante (feuillage seul, double face)
Unités : modélisé en studs puis exporté à 0,28 m/stud (convention d'import Roblox).
Les tailles exactes sont reposées côté Roblox (MeshPart.Size) après import.
Graine fixe : résultat déterministe.
"""
import math
import os
import random

import bmesh
import bpy
from mathutils import Matrix, Vector

REPO = os.environ.get("LIMI_REPO", r"c:\Users\zulus\Desktop\LIMI")
OUT = os.path.join(REPO, "art", "meshes")
os.makedirs(OUT, exist_ok=True)
M_PER_STUD = 0.28


def new_scene():
    old = bpy.data.scenes.get("LIMI_Meshes")
    if old:
        for ob in list(old.collection.objects):
            bpy.data.objects.remove(ob, do_unlink=True)
        bpy.data.scenes.remove(old)
    return bpy.data.scenes.new("LIMI_Meshes")


def mat(name, rgb, rough=0.8):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*rgb, 1)
    b.inputs["Roughness"].default_value = rough
    return m


def link(sc, name, me, material):
    ob = bpy.data.objects.new(name, me)
    me.materials.append(material)
    sc.collection.objects.link(ob)
    return ob


def bevel(ob, width, segments, angle=40):
    mod = ob.modifiers.new("Bevel", "BEVEL")
    mod.width = width
    mod.segments = segments
    mod.limit_method = "ANGLE"
    mod.angle_limit = math.radians(angle)
    mod.harden_normals = True
    ob.data.shade_smooth() if hasattr(ob.data, "shade_smooth") else None
    return mod


def uv_box(me, scale):
    """Projection cubique simple : 1 unité UV = `scale` studs."""
    bm = bmesh.new()
    bm.from_mesh(me)
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        n = f.normal
        ax = max(range(3), key=lambda i: abs(n[i]))
        for l in f.loops:
            co = l.vert.co
            u, v = [(co.y, co.z), (co.x, co.z), (co.x, co.y)][ax]
            l[uv].uv = (u / scale, v / scale)
    bm.to_mesh(me)
    bm.free()


def export(sc, ob, name):
    """Applique l'échelle studs→mètres, exporte l'objet seul en GLB."""
    ob.scale = (M_PER_STUD,) * 3
    win = bpy.context.window
    prev = win.scene
    win.scene = sc
    vl = sc.view_layers[0]
    for o in sc.collection.objects:
        o.select_set(o == ob, view_layer=vl)
    vl.objects.active = ob
    path = os.path.join(OUT, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True,
                              export_apply=True, export_yup=True)
    win.scene = prev
    return path


def rib(sc, name="LIMI_Rib", SPRING=17.0):
    """Arc doubleau : profil (X, Z) extrudé sur Y (épaisseur), Z vers le haut.
    LIMI_RibLow (Gate 01C) : naissance 12 → clé 32, cadre le mur du fond comme REF-01."""
    W, H, T, OW = 48.0, 41.0, 3.0, 40.0
    r = OW / 2
    pts = [(-W / 2, 0), (-r, 0), (-r, SPRING)]
    n = 48
    for i in range(1, n):
        a = math.pi - math.pi * i / n
        pts.append((r * math.cos(a), SPRING + r * math.sin(a)))
    pts += [(r, SPRING), (r, 0), (W / 2, 0), (W / 2, H), (-W / 2, H)]
    bm = bmesh.new()
    vs = [bm.verts.new((x, -T / 2, z)) for x, z in pts]
    face = bm.faces.new(vs)
    ext = bmesh.ops.extrude_face_region(bm, geom=[face])
    moved = [e for e in ext["geom"] if isinstance(e, bmesh.types.BMVert)]
    bmesh.ops.translate(bm, vec=(0, T, 0), verts=moved)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    uv_box(me, 12.0)
    ob = link(sc, name, me, mat("LIMI_Rib_Plaster", (0.9, 0.85, 0.77)))
    bevel(ob, 0.35, 3)
    return export(sc, ob, name)


def nosing(sc):
    """Nez de rive : profil (Y, Z) 1 × 0,45, arête extérieure arrondie, longueur X = 1."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=(1.0, 1.0, 0.45), verts=bm.verts)
    me = bpy.data.meshes.new("LIMI_Nosing")
    bm.to_mesh(me)
    bm.free()
    uv_box(me, 4.0)
    ob = link(sc, "LIMI_Nosing", me, mat("LIMI_Nosing_Tile", (0.62, 0.73, 0.67), 0.45))
    bevel(ob, 0.16, 4, angle=30)
    return export(sc, ob, "LIMI_Nosing")


def planter(sc):
    """Bac cylindrique minéral avec lèvre et creux (terre)."""
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=48, radius1=1.4, radius2=1.4, depth=2.6)
    bmesh.ops.translate(bm, vec=(0, 0, 1.3), verts=bm.verts)
    top = [f for f in bm.faces if f.normal.z > 0.9][0]
    ins = bmesh.ops.inset_region(bm, faces=[top], thickness=0.18)
    bmesh.ops.translate(bm, vec=(0, 0, -0.35), verts=list(top.verts))
    me = bpy.data.meshes.new("LIMI_Planter")
    bm.to_mesh(me)
    bm.free()
    uv_box(me, 8.0)
    ob = link(sc, "LIMI_Planter", me, mat("LIMI_Planter_Stone", (0.86, 0.80, 0.72), 0.6))
    bevel(ob, 0.08, 3, angle=35)
    return export(sc, ob, "LIMI_Planter")


def plant(sc):
    """Feuillage retombant : brins depuis la lèvre du bac + dôme, feuilles en losange."""
    rnd = random.Random(1201)
    bm = bmesh.new()

    def leaf(pos, size):
        rot = Matrix.Rotation(rnd.uniform(0, 2 * math.pi), 3, "Z") @ Matrix.Rotation(
            rnd.uniform(-1.0, 1.0), 3, "X") @ Matrix.Rotation(rnd.uniform(-0.6, 0.6), 3, "Y")
        L, w = size, size * 0.62
        corners = [Vector((0, 0, 0)), Vector((w / 2, L * 0.45, 0.04)), Vector((0, L, 0)), Vector((-w / 2, L * 0.45, 0.04))]
        bm.faces.new([bm.verts.new(pos + rot @ c) for c in corners])

    top = 2.6 - 0.2
    # dôme de feuilles sur le bac
    for _ in range(170):
        a, rr = rnd.uniform(0, 2 * math.pi), 1.25 * math.sqrt(rnd.random())
        leaf(Vector((rr * math.cos(a), rr * math.sin(a), top + rnd.uniform(0.05, 0.75) * (1 - rr / 1.6))), rnd.uniform(0.28, 0.42))
    # brins retombants
    for s in range(34):
        a = 2 * math.pi * s / 34 + rnd.uniform(-0.1, 0.1)
        length = rnd.uniform(1.2, 2.4)
        out = Vector((math.cos(a), math.sin(a), 0))
        p = Vector((1.35 * math.cos(a), 1.35 * math.sin(a), top + 0.1))
        steps = int(length / 0.16)
        for i in range(steps):
            t = i / max(1, steps - 1)
            p = p + out * (0.1 * (1 - t)) + Vector((0, 0, -0.15))
            if p.z < 0.15:  # jamais sous le pied du bac (le sol)
                break
            for _ in range(2):
                leaf(p + Vector((rnd.uniform(-0.08, 0.08), rnd.uniform(-0.08, 0.08), 0)), rnd.uniform(0.26, 0.38) * (1 - 0.3 * t))
    me = bpy.data.meshes.new("LIMI_Plant")
    bm.to_mesh(me)
    bm.free()
    uv_box(me, 1.0)
    ob = link(sc, "LIMI_Plant", me, mat("LIMI_Plant_Leaf", (0.23, 0.36, 0.2), 0.55))
    return export(sc, ob, "LIMI_Plant")


def run():
    sc = new_scene()
    out = {}
    for fn in (rib, lambda s: rib(s, "LIMI_RibLow", 12.0), nosing, planter, plant):
        p = fn(sc)
        ob = sc.collection.objects[-1]
        dg = bpy.context.evaluated_depsgraph_get()
        ev = ob.evaluated_get(dg)
        tris = sum(len(p_.vertices) - 2 for p_ in ev.data.polygons)
        dims = [round(d / M_PER_STUD, 2) for d in ev.dimensions]
        out[os.path.basename(p)] = {"tris": tris, "studs": dims}
    for ob in list(sc.collection.objects):
        bpy.data.objects.remove(ob, do_unlink=True)
    bpy.data.scenes.remove(sc)
    return out


if __name__ == "__main__":
    print(run())
