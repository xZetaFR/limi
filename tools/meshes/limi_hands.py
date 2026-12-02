"""LIMI — mains stylisées riggées (Gate 02D). À exécuter DANS Blender 5.x (MCP).

Construction : volumes implicites (métaballes) pour une anatomie continue (paume,
éminence thénar, articulations, poignet, avant-bras) → maillage → remaillage voxel →
lissage → décimation. Armature nommée (Forearm, Hand, <Doigt>1..3, Thumb1..3) +
poids automatiques. Manche en tricot (mesh séparé, attaché à l'avant-bras).
Main droite construite, main gauche = miroir X (os renommés _L).
Unités : cm. Repère main au repos : poignet à l'origine, doigts vers +Y, dos de la main
vers +Z, pouce côté -X (main droite).
"""
import math

import bpy
from mathutils import Matrix, Vector

REPO = r"c:\Users\zulus\Desktop\LIMI"
K = 0.573  # rayon visible / rayon d'élément (capsule, raideur 2, seuil 0.6) — calibré

FINGERS = {  # base (x, y, z), direction, longueurs, rayons visibles — repos en éventail
    # Gate 02D : doigts raccourcis (≈ -8 %) et épaissis (≈ +9 %) — moins longs et fins
    "Index": ((-2.75, 8.4, 0.15), (-0.2, 1, 0), (3.6, 2.15, 1.75), (1.1, 1.02, 0.95)),
    "Middle": ((-0.9, 8.8, 0.2), (-0.04, 1, 0), (3.9, 2.4, 1.85), (1.13, 1.05, 0.97)),
    "Ring": ((0.92, 8.5, 0.15), (0.12, 1, 0), (3.65, 2.25, 1.75), (1.08, 1.0, 0.93)),
    "Pinky": ((2.6, 7.7, 0.0), (0.3, 1, 0), (2.85, 1.75, 1.55), (0.95, 0.88, 0.83)),
}
# pouce : direction par phalange (courbure naturelle au repos)
THUMB = ((-1.9, 2.6, -0.6), [(-0.62, 0.75, -0.25), (-0.38, 0.91, -0.16), (-0.18, 0.98, -0.06)], (3.1, 2.4, 2.0), (1.52, 1.3, 1.16))  # pouce plus volumineux


def chain(base, direction, lengths):
    dirs = direction if isinstance(direction, list) else [direction] * len(lengths)
    pts = [Vector(base)]
    for L, d in zip(lengths, dirs):
        pts.append(pts[-1] + Vector(d).normalized() * L)
    return pts


def capsule(mb, a, b, r_vis, stiff=3.0):
    a, b = Vector(a), Vector(b)
    e = mb.elements.new(type="CAPSULE")
    e.co = (a + b) / 2
    axis = (b - a)
    e.size_x = axis.length / 2
    e.radius = r_vis / K * (0.93 if stiff > 2.5 else 1.0)
    e.stiffness = stiff
    e.rotation = Vector((1, 0, 0)).rotation_difference(axis.normalized())
    return e


KB = 0.695  # rayon visible / rayon de boule (chaîne dense, pas 0.3, raideur 2) — calibré


def tube(mb, pts, radii, step=0.3):
    """Tube effilé continu : chaîne dense de boules, rayon interpolé (pas de « perles »)."""
    for i in range(len(pts) - 1):
        a, b = pts[i], pts[i + 1]
        n = max(1, int((b - a).length / step))
        for k in range(n + (1 if i == len(pts) - 2 else 0)):
            t = k / n
            e = mb.elements.new(type="BALL")
            e.co = a.lerp(b, t)
            e.radius = (radii[i] + (radii[i + 1] - radii[i]) * t) / KB
            e.stiffness = 2.0


def ellipsoid(mb, co, semi, stiff=2.0):
    e = mb.elements.new(type="ELLIPSOID")
    e.co = co
    e.radius = 1.0 / K
    e.size_x, e.size_y, e.size_z = semi
    e.stiffness = stiff
    return e


def build_meta(sc, name="HandMeta"):
    mb = bpy.data.metaballs.new(name)
    mb.resolution = 0.12
    mb.render_resolution = 0.12
    mb.threshold = 0.6
    # avant-bras (ovale, s'affine vers le poignet)
    for i in range(36):
        t = i / 35
        y = -16 + t * 17.0
        ellipsoid(mb, (0, y, 0), (3.2 - 0.75 * t, 0.9, 2.45 - 0.75 * t), stiff=1.2)
    ellipsoid(mb, (0, 1.4, 0.0), (2.4, 1.6, 1.45))  # carpe
    ellipsoid(mb, (0.15, 4.7, 0.05), (3.45, 3.5, 1.3))  # paume
    ellipsoid(mb, (-1.85, 3.3, -0.55), (1.75, 2.5, 1.35))  # éminence thénar (comble le creux à la base du pouce)
    ellipsoid(mb, (2.3, 4.4, -0.3), (1.15, 2.7, 0.95))  # éminence hypothénar
    capsule(mb, (-2.7, 8.0, 0.12), (2.5, 7.4, 0.0), 1.18)  # rangée des articulations
    for _, (base, d, lens, rads) in FINGERS.items():
        pts = chain(base, d, lens)
        tube(mb, pts, [rads[0] * 1.02, rads[1] * 1.03, rads[2] * 1.02, rads[2] * 0.9])
    pts = chain(*THUMB[:3])
    r = THUMB[3]
    tube(mb, pts, [r[0], r[1] * 1.03, r[2] * 1.02, r[2] * 0.9])
    ob = bpy.data.objects.new(name, mb)
    sc.collection.objects.link(ob)
    return ob


def to_mesh(sc, meta, name="HandR_Mesh", voxel=0.09, smooth_iter=12, faces=5200):
    """Métaballes → maillage propre : remaillage voxel, lissage, décimation."""
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(meta.evaluated_get(dg))
    me.name = name
    ob = bpy.data.objects.new(name, me)
    sc.collection.objects.link(ob)
    meta.hide_viewport = meta.hide_render = True
    r = ob.modifiers.new("Remesh", "REMESH")
    r.mode = "VOXEL"
    r.voxel_size = voxel
    sm = ob.modifiers.new("Smooth", "LAPLACIANSMOOTH")
    sm.iterations = smooth_iter
    sm.lambda_factor = 0.6
    sm.use_volume_preserve = True
    with bpy.context.temp_override(object=ob, active_object=ob, selected_objects=[ob], scene=sc):
        for m in list(ob.modifiers):
            bpy.ops.object.modifier_apply(modifier=m.name)
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.005)
    # ne garder que la plus grande pièce (élimine d'éventuels îlots internes)
    seen, islands = set(), []
    for f in bm.faces:
        if f in seen:
            continue
        stack, isl = [f], []
        seen.add(f)
        while stack:
            g = stack.pop()
            isl.append(g)
            for e in g.edges:
                for h in e.link_faces:
                    if h not in seen:
                        seen.add(h)
                        stack.append(h)
        islands.append(isl)
    islands.sort(key=len, reverse=True)
    for isl in islands[1:]:
        bmesh.ops.delete(bm, geom=isl, context="FACES")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    nm = sum(1 for e in bm.edges if not e.is_manifold)
    bm.to_mesh(ob.data)
    bm.free()
    print("îlots", len(islands), "arêtes non manifold", nm)
    # quads réguliers (déformation propre aux articulations)
    sc.view_layers[0].objects.active = ob
    with bpy.context.temp_override(object=ob, active_object=ob, selected_objects=[ob], scene=sc, view_layer=sc.view_layers[0]):
        bpy.ops.object.quadriflow_remesh(target_faces=faces, use_preserve_sharp=False, use_preserve_boundary=False, smooth_normals=True, seed=0)
    for p in ob.data.polygons:
        p.use_smooth = True
    return ob


def build_rig(sc, mesh, name="HandR_Rig"):
    """Armature nommée + poids automatiques. Axe X local de chaque os = axe de flexion."""
    arm = bpy.data.armatures.new(name)
    rig = bpy.data.objects.new(name, arm)
    sc.collection.objects.link(rig)
    with bpy.context.temp_override(scene=sc, view_layer=sc.view_layers[0], active_object=rig, object=rig, selected_objects=[rig]):
        sc.view_layers[0].objects.active = rig
        bpy.ops.object.mode_set(mode="EDIT")
        eb = arm.edit_bones

        def bone(n, head, tail, parent=None, back=(0, 0, 1)):
            b = eb.new(n)
            b.head, b.tail = Vector(head), Vector(tail)
            b.align_roll(Vector(back))
            if parent:
                b.parent = eb[parent]
                b.use_connect = False
            return b

        bone("Root", (0, 0, 0), (0, 0, -2))  # racine sans influence (spéc. Roblox)
        bone("Forearm", (0, -16, 0), (0, 0, 0), "Root")
        bone("Hand", (0, 0, 0), (0, 7.4, 0.1), "Forearm")
        for f, (base, d, lens, _) in FINGERS.items():
            pts = chain(base, d, lens)
            prev = "Hand"
            for i in range(3):
                bone(f + str(i + 1), pts[i], pts[i + 1], prev)
                prev = f + str(i + 1)
        pts = chain(*THUMB[:3])
        back = Vector((-0.55, 0.0, 0.85))
        bone("Thumb1", (-1.1, 1.1, -0.55), pts[1], "Hand", back)
        bone("Thumb2", pts[1], pts[2], "Thumb1", back)
        bone("Thumb3", pts[2], pts[3], "Thumb2", back)
        bpy.ops.object.mode_set(mode="OBJECT")
    for o in sc.objects:
        o.select_set(False)
    mesh.select_set(True)
    rig.select_set(True)
    sc.view_layers[0].objects.active = rig
    with bpy.context.temp_override(scene=sc, view_layer=sc.view_layers[0], active_object=rig, object=rig, selected_objects=[mesh, rig]):
        bpy.ops.object.parent_set(type="ARMATURE")
    geometric_weights(mesh, rig)
    return rig


def _seg_dist(p, a, b):
    ab = b - a
    t = max(0.0, min(1.0, (p - a).dot(ab) / ab.length_squared))
    return (p - (a + ab * t)).length


def geometric_weights(mesh, rig, power=7.0):
    """Poids par distance aux os, LIMITÉS à la chaîne de l'os le plus proche (os, parent,
    enfant) : aucun débordement d'un doigt sur son voisin."""
    bones = rig.data.bones
    segs = {b.name: (b.head_local.copy(), b.tail_local.copy()) for b in bones}
    fam = {}
    for b in bones:
        f = {b.name}
        if b.parent:
            f.add(b.parent.name)
        for c in b.children:
            f.add(c.name)
        fam[b.name] = f
    mesh.vertex_groups.clear()
    groups = {n: mesh.vertex_groups.new(name=n) for n in segs}
    for v in mesh.data.vertices:
        d = {n: _seg_dist(v.co, a, b) for n, (a, b) in segs.items()}
        near = min(d, key=d.get)
        ws = {n: 1.0 / (max(d[n], 0.05) ** power) for n in fam[near]}
        if near == "Thumb1":
            # base du pouce partagée avec la main : l'éminence thénar ne s'effondre pas
            a0, b0 = segs["Thumb1"]
            t = max(0.0, min(1.0, (v.co - a0).dot(b0 - a0) / (b0 - a0).length_squared))
            k = t * t * (3 - 2 * t)
            w1 = ws.get("Thumb1", 0.0)
            ws["Thumb1"] = w1 * k
            ws["Hand"] = ws.get("Hand", 0.0) + w1 * (1 - k)
        tot = sum(ws.values())
        for n, w in ws.items():
            w /= tot
            if w > 0.01:
                groups[n].add([v.index], w, "REPLACE")


def skin_material(ob, rgb=(0.62, 0.37, 0.24)):  # sRGB (207,164,134), teinte du viewmodel
    m = bpy.data.materials.get("LIMI_Skin") or bpy.data.materials.new("LIMI_Skin")
    m.use_nodes = True
    bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*rgb, 1)
    bsdf.inputs["Roughness"].default_value = 0.62
    ob.data.materials.clear()
    ob.data.materials.append(m)


def aim_cam(sc, loc, tgt, lens=50, name="InspectCam"):
    cam = bpy.data.objects.get(name)
    if not cam:
        cam = bpy.data.objects.new(name, bpy.data.cameras.new(name))
        sc.collection.objects.link(cam)
    elif cam.name not in sc.collection.objects:
        sc.collection.objects.link(cam)
    sc.camera = cam
    cam.location = Vector(loc)
    cam.rotation_euler = (Vector(tgt) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = lens
    cam.data.clip_start = 0.1
    cam.data.clip_end = 2000
    return cam


def build_sleeve(sc, rig, name="SleeveR"):
    """Manche en maille graphite : tube elliptique (plis doux) + poignet côtelé ; suit
    l'os Forearm. Laisse ≈ 3,5 cm d'avant-bras visible avant le poignet."""
    import bmesh
    bm = bmesh.new()
    seg = 40
    rings = []
    ys = [-17.0 + i * 0.6 for i in range(int((17.0 - 4.2) / 0.6) + 1)] + [-4.0, -3.6, -3.2, -2.9]
    for y in ys:
        t = (y + 17.0) / 13.1  # 0 (coude) → 1 (poignet)
        cuff = y > -4.2
        rx = 3.95 - 0.55 * t
        rz = 3.05 - 0.45 * t
        ring = []
        for k in range(seg):
            a = 2 * math.pi * k / seg
            r = 1.0
            if cuff:
                r = 0.97 + 0.025 * math.cos(a * 18)  # côtes du poignet
            else:
                r = 1.0 + 0.03 * math.sin(a * 3 + y * 0.9) + 0.02 * math.sin(y * 2.1)  # plis
            ring.append(bm.verts.new((math.cos(a) * rx * r, y, math.sin(a) * rz * r)))
        rings.append(ring)
    for r0, r1 in zip(rings, rings[1:]):
        for k in range(seg):
            bm.faces.new((r0[k], r0[(k + 1) % seg], r1[(k + 1) % seg], r1[k]))
    # épaisseur au bord du poignet (ourlet arrondi vers l'intérieur)
    last = rings[-1]
    inner = [bm.verts.new((v.co.x * 0.9, v.co.y - 0.25, v.co.z * 0.9)) for v in last]
    for k in range(seg):
        bm.faces.new((last[k], last[(k + 1) % seg], inner[(k + 1) % seg], inner[k]))
    # normales vers l'extérieur (Roblox masque les faces arrière)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    c0 = sum((f.calc_center_median() for f in bm.faces), Vector()) / len(bm.faces)
    outward = sum(((f.calc_center_median() - c0).dot(f.normal) for f in bm.faces if abs(f.calc_center_median().y - c0.y) < 3))
    if outward < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    sc.collection.objects.link(ob)
    for p in me.polygons:
        p.use_smooth = True
    sub = ob.modifiers.new("Sub", "SUBSURF")
    sub.levels = sub.render_levels = 1
    m = bpy.data.materials.get("LIMI_Sleeve") or bpy.data.materials.new("LIMI_Sleeve")
    m.use_nodes = True
    bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (0.105, 0.11, 0.125, 1)
    bsdf.inputs["Roughness"].default_value = 0.9
    me.materials.append(m)
    # manche skinnée (100 % Forearm) : exportable comme maillage riggé
    ob.parent = rig
    g = ob.vertex_groups.new(name="Forearm")
    g.add([v.index for v in me.vertices], 1.0, "REPLACE")
    mod = ob.modifiers.new("Armature", "ARMATURE")
    mod.object = rig
    return ob


def mirror_hand(sc, mesh, rig, suffix="L"):
    """Main gauche = miroir X de la main droite (maillage, armature, poids)."""
    me = mesh.data.copy()
    me.name = "Hand" + suffix + "_Mesh"
    for v in me.vertices:
        v.co.x = -v.co.x
    me.flip_normals()
    ob = bpy.data.objects.new(me.name, me)
    sc.collection.objects.link(ob)
    for g in mesh.vertex_groups:
        ob.vertex_groups.new(name=g.name)
    arm = rig.data.copy()
    arm.name = "Hand" + suffix + "_Rig"
    r2 = bpy.data.objects.new(arm.name, arm)
    sc.collection.objects.link(r2)
    sc.view_layers[0].objects.active = r2
    with bpy.context.temp_override(scene=sc, view_layer=sc.view_layers[0], active_object=r2, object=r2, selected_objects=[r2]):
        bpy.ops.object.mode_set(mode="EDIT")
        for b in arm.edit_bones:
            z = b.z_axis.copy()
            b.head.x, b.tail.x = -b.head.x, -b.tail.x
            b.align_roll(Vector((-z.x, z.y, z.z)))
        bpy.ops.object.mode_set(mode="OBJECT")
    mod = ob.modifiers.new("Armature", "ARMATURE")
    mod.object = r2
    ob.parent = r2
    # poids : recopiés par index de sommet (le miroir conserve l'ordre)
    for g in mesh.vertex_groups:
        g2 = ob.vertex_groups[g.name]
        for v in mesh.data.vertices:
            for ge in v.groups:
                if ge.group == g.index:
                    g2.add([v.index], ge.weight, "REPLACE")
    ob.data.materials.clear()
    for m in mesh.data.materials:
        ob.data.materials.append(m)
    return ob, r2


IK_LIMITS = {  # (min, max) en degrés autour de X (flexion négative), Z (écartement)
    1: ((-95, 12), (-16, 16)),
    2: ((-105, 4), None),
    3: ((-80, 6), None),
}


def adduction_angle(rig, f):
    """Angle (rad, autour du Z local de <f>1) qui aligne le doigt sur l'axe de la main."""
    b = rig.data.bones[f + "1"]
    ref = rig.data.bones["Middle1"].matrix_local.to_3x3() @ Vector((0, 1, 0))
    m = b.matrix_local.to_3x3()
    loc = m.inverted() @ ref  # direction de référence dans le repère de l'os
    return math.atan2(-loc.x, loc.y)


def add_ik(sc, rig, side=""):
    """IK par doigt (bout de doigt → empty <Doigt>_T<side>) avec articulations en charnière."""
    targets = {}
    for f in ["Index", "Middle", "Ring", "Pinky", "Thumb"]:
        e = bpy.data.objects.get(f + "_T" + side) or bpy.data.objects.new(f + "_T" + side, None)
        if e.name not in sc.collection.objects:
            sc.collection.objects.link(e)
        e.empty_display_size = 0.4
        targets[f] = e
        for i in (1, 2, 3):
            pb = rig.pose.bones[f + str(i)]
            pb.rotation_mode = "XYZ"
            pb.rotation_euler = (0, 0, 0)
            pb.lock_ik_y = True
            thumb_root = f == "Thumb" and i == 1
            pb.lock_ik_z = (i > 1)
            pb.lock_ik_x = False
            if not thumb_root:
                lx, lz = IK_LIMITS[i]
                pb.use_ik_limit_x = True
                pb.ik_min_x, pb.ik_max_x = math.radians(lx[0]), math.radians(lx[1])
                if lz and f != "Thumb":
                    # doigts serrés : écartement limité autour de l'angle qui annule l'éventail du repos
                    th = adduction_angle(rig, f)
                    pb.use_ik_limit_z = True
                    pb.ik_min_z, pb.ik_max_z = th - math.radians(4), th + math.radians(4)
                elif lz:
                    pb.use_ik_limit_z = True
                    pb.ik_min_z, pb.ik_max_z = math.radians(lz[0]), math.radians(lz[1])
            else:
                pb.lock_ik_y = False
        last = rig.pose.bones[f + "3"]
        for c in list(last.constraints):
            last.constraints.remove(c)
        c = last.constraints.new("IK")
        c.target = e
        c.chain_count = 3
        c.use_tail = True
        c.use_stretch = False
        c.iterations = 500
    return targets


# ── Scène de pose (validation Gate 02D) ────────────────────────────────────────────
# Repère œil Blender : X droite, +Y avant, Z haut. Roblox (studs, œil) → Blender (cm) :
# (x, y, z) ↦ 28 · (x, −z, y). Les rotations s'y transposent par M R Mᵀ.
STUD = 28.0
M_RB = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))


def rbx_cf(pos, euler_deg):
    """CFrame Roblox (position studs, CFrame.Angles X,Y,Z en degrés) → Matrix Blender."""
    rx, ry, rz = (math.radians(a) for a in euler_deg)
    R = Matrix.Rotation(rx, 3, "X") @ Matrix.Rotation(ry, 3, "Y") @ Matrix.Rotation(rz, 3, "Z")
    Rb = M_RB @ R @ M_RB.transposed()
    p = M_RB @ Vector(pos) * STUD
    return Matrix.Translation(p) @ Rb.to_4x4()


CAM_POSES = {  # mêmes poses que Client/Viewmodel.lua (v4)
    "Ready": ((0.2, -0.33, -0.8), (6, -8, 1)),
    "Eject": ((0.16, -0.36, -0.78), (14, -6, 0)),
    "Holding": ((0.34, -0.42, -0.84), (6, -14, 3)),
}
PHOTO_HOLD = ((-0.2, -0.22, -0.68), (-4, 10, -3))
PRINT_CM = (0.31 * STUD, 0.38 * STUD)  # 8,68 × 10,64 cm


def setup_pose_scene(src_hand_scene="LIMI_HandsTest", name="LIMI_HandsPose"):
    repo = r"c:\Users\zulus\Desktop\LIMI"
    sc = bpy.data.scenes.get(name) or bpy.data.scenes.new(name)
    sc.unit_settings.system = "NONE"
    # référence appareil : instance de collection (les objets de l'appareil ne sont PAS modifiés)
    ref = bpy.data.collections.get("CameraV3_Ref")
    if not ref:
        ref = bpy.data.collections.new("CameraV3_Ref")
        for o in bpy.data.scenes["LIMI_Camera"].collection.objects:
            if o.name.startswith("Cam_") and not o.hide_get():
                ref.objects.link(o)
    root = bpy.data.objects.get("CamPose") or bpy.data.objects.new("CamPose", None)
    if root.name not in sc.collection.objects:
        sc.collection.objects.link(root)
    inst = bpy.data.objects.get("CameraInst") or bpy.data.objects.new("CameraInst", None)
    inst.instance_type = "COLLECTION"
    inst.instance_collection = ref
    inst.parent = root
    if inst.name not in sc.collection.objects:
        sc.collection.objects.link(inst)
    # fente supérieure (même pièce que Viewmodel.lua : SlotTop)
    import bmesh
    slit = bpy.data.objects.get("SlotTop")
    if not slit:
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1)
        me = bpy.data.meshes.new("SlotTop")
        bm.to_mesh(me)
        bm.free()
        slit = bpy.data.objects.new("SlotTop", me)
        slit.scale = (0.335 * STUD, 0.016 * STUD, 0.004 * STUD)
        slit.location = (-0.03 * STUD, -0.035 * STUD, 0.1605 * STUD + 0.02)
        m = bpy.data.materials.new("SlotDark")
        m.use_nodes = True
        next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (0.02, 0.02, 0.022, 1)
        me.materials.append(m)
        sc.collection.objects.link(slit)
    slit.parent = root
    # tirage : carte blanche + image (photo réelle du jeu) dans le cadre
    pr = bpy.data.objects.get("Print")
    if not pr:
        w, h = PRINT_CM
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1)
        me = bpy.data.meshes.new("Print")
        bm.to_mesh(me)
        bm.free()
        pr = bpy.data.objects.new("Print", me)
        pr.scale = (w, 0.02, h)
        sc.collection.objects.link(pr)
        mw = bpy.data.materials.new("PrintPaper")
        mw.use_nodes = True
        next(n for n in mw.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (0.88, 0.86, 0.81, 1)
        me.materials.append(mw)
        # image : plan sur la face arrière (-Y, côté joueur), marges 0,04 studs, carré
        img = bpy.data.images.load(repo + r"\art\blender\refs\photo_content.png", check_existing=True)
        s = (0.31 - 0.08) * STUD
        bpy.ops.mesh.primitive_plane_add(size=1)
        pl = bpy.context.active_object
        pl.name = "PrintImage"
        for c in pl.users_collection:
            c.objects.unlink(pl)
        sc.collection.objects.link(pl)
        pl.parent = pr
        pl.matrix_parent_inverse = Matrix.Identity(4)
        pl.rotation_euler = (math.radians(90), 0, 0)
        pl.location = (0, -0.6, (h / 2 - 0.04 * STUD - s / 2) / h)
        pl.scale = (s / w, s / h, 1)
        mi = bpy.data.materials.new("PrintImage")
        mi.use_nodes = True
        nt = mi.node_tree
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = img
        mp = nt.nodes.new("ShaderNodeMapping")  # recadrage carré au centre de la capture
        mp.inputs["Scale"].default_value = (628 / 1197, 1, 1)
        mp.inputs["Location"].default_value = ((1 - 628 / 1197) / 2, 0, 0)
        tc = nt.nodes.new("ShaderNodeTexCoord")
        nt.links.new(tc.outputs["UV"], mp.inputs["Vector"])
        nt.links.new(mp.outputs["Vector"], tex.inputs["Vector"])
        bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
        bsdf.inputs["Roughness"].default_value = 0.35
        pl.data.materials.append(mi)
    # caméra FPS : œil à l'origine, regard +Y, FOV vertical 70° (Roblox), 1197 × 628
    cam = bpy.data.objects.get("FPSCam") or bpy.data.objects.new("FPSCam", bpy.data.cameras.new("FPSCam"))
    if cam.name not in sc.collection.objects:
        sc.collection.objects.link(cam)
    cam.location = (0, 0, 0)
    cam.rotation_euler = (math.radians(90), 0, 0)
    cam.data.sensor_fit = "VERTICAL"
    cam.data.angle = math.radians(70)
    cam.data.clip_start = 1
    cam.data.clip_end = 5000
    sc.camera = cam
    sc.render.resolution_x, sc.render.resolution_y = 1197, 628
    sc.render.film_transparent = True
    # éclairage proche de la galerie : soleil chaud rasant + ciel doux
    sun = bpy.data.objects.get("PoseSun") or bpy.data.objects.new("PoseSun", bpy.data.lights.new("PoseSun", "SUN"))
    if sun.name not in sc.collection.objects:
        sc.collection.objects.link(sun)
    sun.data.energy = 3.2
    sun.data.color = (1.0, 0.93, 0.84)
    sun.rotation_euler = (math.radians(55), math.radians(-25), math.radians(-35))
    w = bpy.data.worlds.get("PoseWorld") or bpy.data.worlds.new("PoseWorld")
    w.use_nodes = True
    bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = (0.75, 0.68, 0.58, 1)
    bg.inputs["Strength"].default_value = 0.9
    sc.world = w
    return sc


def hand_from_v4(comps):
    """Poignet v4 (CFrame Roblox, repère appareil, conventions HandRig) → Matrix Blender."""
    x, y, z = comps[:3]
    R = comps[3:]
    Xh = Vector((R[0], R[3], R[6]))
    Yh = Vector((R[1], R[4], R[7]))
    Zh = Vector((R[2], R[5], R[8]))
    cx, cy, cz = M_RB @ Xh, M_RB @ (-Zh), M_RB @ Yh
    m = Matrix((cx, cy, cz)).transposed().to_4x4()
    m.translation = M_RB @ Vector((x, y, z)) * STUD
    return m


def rbx_pt(p):
    return M_RB @ Vector(p) * STUD


R_PAD = 0.036  # rayon de coussinet (studs) : doigts du modèle Gate 02D (≈ 1 cm)
GRIP_TARGETS = {  # repère appareil Roblox (studs) — mêmes cibles que tools/fit_hands.lua
    "R": {
        "Thumb": (0.14, -0.02, 0.143 + R_PAD), "Index": (0.161, 0.189 + R_PAD, -0.057),
        "Middle": (0.165, 0.03, -0.184 - R_PAD), "Ring": (0.17, -0.04, -0.184 - R_PAD), "Pinky": (0.16, -0.1, -0.143 - R_PAD),
    },
    "L": {
        "Thumb": (-0.14, -0.02, 0.143 + R_PAD), "Index": (-0.19, 0.07, -0.143 - R_PAD),
        "Middle": (-0.165, 0.03, -0.143 - R_PAD), "Ring": (-0.17, -0.04, -0.143 - R_PAD), "Pinky": (-0.16, -0.1, -0.143 - R_PAD),
    },
}
V4_WRIST = {
    "R": (0.3620, -0.0789, 0.2530, -0.3997, 0.9107, 0.1041, -0.8939, -0.3621, -0.2642, -0.2029, -0.1986, 0.9588),
    "L": (-0.4412, -0.1893, 0.1643, 0.1529, -0.9331, -0.3255, 0.7565, 0.3224, -0.5690, 0.6359, -0.1592, 0.7552),
}


def render_fps(sc, out_png, plate=r"c:\Users\zulus\Desktop\LIMI\art\blender\refs\plate_gallery.png", samples=48):
    """Rendu FPS (fond transparent) puis composition sur la capture Roblox du décor."""
    import os
    import subprocess
    sc.render.engine = "BLENDER_EEVEE"
    try:
        sc.eevee.taa_render_samples = samples
    except AttributeError:
        pass
    sc.render.film_transparent = True
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    tmp = out_png + ".rgba.png"
    sc.render.filepath = tmp
    with bpy.context.temp_override(scene=sc):
        bpy.ops.render.render(write_still=True, scene=sc.name)
    if plate:
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", plate, "-i", tmp, "-filter_complex", "[0][1]overlay=0:0", out_png], check=True)
        os.remove(tmp)
    else:
        os.replace(tmp, out_png)
    return out_png


def rebuild_hands(pose_scene="LIMI_HandsPose"):
    """Reconstruit les deux mains (maillage, armature, poids, manches, IK) dans la scène de pose."""
    sc = bpy.data.scenes[pose_scene]
    for n in ("HandR_Mesh", "HandR_Rig", "SleeveR", "HandL_Mesh", "HandL_Rig", "SleeveL", "HandMeta"):
        o = bpy.data.objects.get(n)
        if o:
            bpy.data.objects.remove(o, do_unlink=True)
    for coll in (bpy.data.metaballs, bpy.data.meshes, bpy.data.armatures):
        for m in list(coll):
            if m.users == 0:
                coll.remove(m)
    meta = build_meta(sc)
    mesh = to_mesh(sc, meta)
    bpy.data.objects.remove(meta, do_unlink=True)
    for p in mesh.data.polygons:
        p.use_smooth = True
    skin_material(mesh)
    uv_unwrap(mesh)
    rig = build_rig(sc, mesh)
    img = detail_texture(mesh, rig, REPO + "/art/meshes/LIMI_HandSkin.png")
    textured_skin(mesh, img)
    build_sleeve(sc, rig, "SleeveR")
    ml, rl = mirror_hand(sc, mesh, rig)
    build_sleeve(sc, rl, "SleeveL")
    add_ik(sc, rig, "R")
    add_ik(sc, rl, "L")
    return mesh, rig, ml, rl


def place_grip(sc, side, cam_pose_matrix, wrist=None, press=0.0):
    rig = bpy.data.objects["Hand" + side + "_Rig"]
    rig.parent = None
    rig.matrix_world = cam_pose_matrix @ (wrist or hand_from_v4(V4_WRIST[side]))
    for f, p in GRIP_TARGETS[side].items():
        q = Vector(p)
        if side == "R" and f == "Index":
            q.y -= press
        bpy.data.objects[f + "_T" + side].location = cam_pose_matrix @ rbx_pt(q)


def fingertip_errors(sc, side, fingers=("Index", "Middle", "Ring", "Pinky", "Thumb")):
    bpy.context.view_layer.update()
    rig = bpy.data.objects["Hand" + side + "_Rig"]
    return {f: round((rig.matrix_world @ rig.pose.bones[f + "3"].tail - bpy.data.objects[f + "_T" + side].location).length, 2)
            for f in fingers}


def pose_two_hands(sc, press=0.0):
    root = bpy.data.objects["CamPose"]
    root.matrix_world = rbx_cf(*CAM_POSES["Ready"])
    place_grip(sc, "R", root.matrix_world, press=press)
    place_grip(sc, "L", root.matrix_world)
    bpy.data.objects["Print"].location = (0, -500, 0)
    return fingertip_errors(sc, "R"), fingertip_errors(sc, "L")


def render_outside(sc, out_png, eye, target, lens=40):
    """Vue extérieure d'inspection (caméra InspectCam), fond neutre."""
    cam_prev = sc.camera
    aim_cam(sc, eye, target, lens)
    sc.camera.data.sensor_fit = "AUTO"
    try:
        render_fps(sc, out_png, plate=r"c:\Users\zulus\Desktop\LIMI\art\blender\refs\plate_neutral.png")
    finally:
        sc.camera = cam_prev
    return out_png


# boîtes de collision de l'appareil (repère appareil Blender, cm)
CAM_BOXES = [((-6.5, -4.0, -4.5), (6.5, 4.0, 4.5)), ((3.1, 3.75, -4.1), (6.1, 5.15, 3.3)),
             ((-4.2, 3.9, -3.2), (1.8, 6.1, 2.8)), ((3.6, 0.7, 4.5), (5.4, 2.5, 5.3))]


def penetration(mesh, inv, boxes, margin=0.12):
    """Somme des profondeurs (cm) des sommets évalués à l'intérieur des boîtes."""
    import numpy as np
    dg = bpy.context.evaluated_depsgraph_get()
    ev = mesh.evaluated_get(dg)
    me = ev.to_mesh()
    n = len(me.vertices)
    co = np.empty(n * 3, dtype=np.float32)
    me.vertices.foreach_get("co", co)
    ev.to_mesh_clear()
    co = co.reshape(n, 3)
    M = np.array(inv @ mesh.matrix_world, dtype=np.float32)
    p = co @ M[:3, :3].T + M[:3, 3]
    tot = 0.0
    for mn, mx in boxes:
        mn = np.array(mn) + margin
        mx = np.array(mx) - margin
        d = np.minimum(p - mn, mx - p).min(axis=1)
        tot += float(d[d > 0].sum())
    return tot


def optimize_wrist(sc, side, anchor, wrist0, boxes=None, w_pen=0.05, steps=((1.2, 8), (0.6, 4), (0.3, 2), (0.15, 1)),
                   fingers=("Index", "Middle", "Ring", "Pinky", "Thumb"), orient=None, wt=None, solver=None):
    """Descente par coordonnées sur le poignet (6 ddl, repère poignet) : erreurs IK des
    bouts de doigts + pénétration du maillage dans `boxes` (repère `anchor`)."""
    rig = bpy.data.objects["Hand" + side + "_Rig"]
    mesh = bpy.data.objects["Hand" + side + "_Mesh"]
    inv = anchor.inverted()
    off = [0.0] * 6

    def wm(o):
        return anchor @ wrist0 @ Matrix.Translation(o[:3]) @ Matrix.Rotation(math.radians(o[3]), 4, "X")             @ Matrix.Rotation(math.radians(o[4]), 4, "Y") @ Matrix.Rotation(math.radians(o[5]), 4, "Z")

    def cost(o):
        rig.matrix_world = wm(o)
        bpy.context.view_layer.update()
        errs = solver() if solver else fingertip_errors(sc, side, fingers)
        e = sum((wt or {}).get(f, 1.0) * v * v for f, v in errs.items())
        pen = penetration(mesh, inv, boxes or CAM_BOXES) if w_pen else 0.0
        o_cost = 0.0
        if orient:
            m = (inv @ rig.matrix_world).to_3x3()
            fy, bz, k = orient
            o_cost = k * ((1 - (m @ Vector((0, 0, 1))).dot(Vector(bz).normalized())) + 0.5 * (1 - (m @ Vector((0, 1, 0))).dot(Vector(fy).normalized())))
        return e + w_pen * pen + o_cost
    best = cost(off)
    for st, ang in steps:
        improved, n = True, 0
        while improved and n < 8:
            improved, n = False, n + 1
            for k in range(6):
                for sg in (1, -1):
                    old = off[k]
                    off[k] = old + sg * (st if k < 3 else ang)
                    c = cost(off)
                    if c < best - 1e-6:
                        best, improved = c, True
                    else:
                        off[k] = old
    rig.matrix_world = wm(off)
    bpy.context.view_layer.update()
    return anchor.inverted() @ rig.matrix_world, best


def sheet(sc, prefix, anchor, center_local=(0, 0, 0), dist=45, views=None):
    """Planche de validation : vue FPS (composite sur capture Roblox) + 4 vues extérieures."""
    import subprocess
    c = anchor @ Vector(center_local)
    views = views or {"face": (8, 45, 6), "droite": (45, -5, 8), "gauche": (-45, -8, 8), "dessus": (2, -6, 45)}
    files = [render_fps(sc, prefix + "_fps.png")]
    for k, d in views.items():
        eye = anchor @ (Vector(center_local) + Vector(d) * (dist / 45))
        files.append(render_outside(sc, prefix + "_" + k + ".png", tuple(eye), tuple(c), 45))
    out = prefix + "_planche.png"
    ins = sum([["-i", f] for f in files], [])
    flt = ("[0]scale=1400:-1[a];[1]scale=700:-1[b];[2]scale=700:-1[c];[3]scale=700:-1[d];[4]scale=700:-1[e];"
           "[b][c]hstack[bc];[d][e]hstack[de];[a][bc][de]vstack=inputs=3")
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", *ins, "-filter_complex", flt, out], check=True)
    return out


# ── Pince (main gauche) ────────────────────────────────────────────────────────────
V4_PINCH = (-0.1989, -0.2616, -0.0122, 0.8716, -0.4101, -0.2687, -0.3327, -0.0919, -0.9386, 0.3602, 0.9074, -0.2165)
SLOT_CM = Vector((-0.03, -0.035, 0.1605)) * STUD  # fente supérieure (repère appareil Blender)
CORNER_INSET = 0.03 * STUD
CURL = {"Middle": (-62, -78, -45), "Ring": (-68, -80, -45), "Pinky": (-74, -78, -42)}  # doigts repliés


def print_matrix(sc, mode):
    """Repère (sans échelle) du tirage : 'eject' (sort de la fente) ou 'hold' (tenu)."""
    w, h = PRINT_CM
    if mode == "eject":
        cam = bpy.data.objects["CamPose"].matrix_world
        return cam @ Matrix.Translation(SLOT_CM + Vector((0, 0, -h / 2 + 0.72 * h)))
    return rbx_cf(*PHOTO_HOLD)


def corner_matrix(pm):
    w, h = PRINT_CM
    return pm @ Matrix.Translation((-w / 2 + CORNER_INSET, 0, h / 2 - CORNER_INSET))


def pose_pinch(sc, mode, wrist_local=None):
    w, h = PRINT_CM
    pm = print_matrix(sc, mode)
    pr = bpy.data.objects["Print"]
    pr.matrix_world = pm @ Matrix.Diagonal((w, 0.02, h, 1))
    anchor = corner_matrix(pm)
    rig = bpy.data.objects["HandL_Rig"]
    rig.parent = None
    rig.matrix_world = anchor @ (wrist_local or hand_from_v4(V4_PINCH))
    # pouce devant (côté joueur, -Y), index derrière ; autres doigts repliés sans IK
    rp = 0.95
    bpy.data.objects["Thumb_TL"].location = anchor @ Vector((0.25, -(0.03 + rp), -0.2))
    bpy.data.objects["Index_TL"].location = anchor @ Vector((0.25, (0.03 + rp), -0.1))
    for f, angs in CURL.items():
        rig.pose.bones[f + "3"].constraints["IK"].mute = True
        for i, a in enumerate(angs):
            rig.pose.bones[f + str(i + 1)].rotation_euler = (math.radians(a), 0, 0)
    bpy.context.view_layer.update()
    return anchor


def unmute_ik(rig):
    for f in ("Index", "Middle", "Ring", "Pinky", "Thumb"):
        rig.pose.bones[f + "3"].constraints["IK"].mute = False
        for i in (1, 2, 3):
            rig.pose.bones[f + str(i)].rotation_euler = (0, 0, 0)


def print_boxes():
    """Boîte du tirage dans le repère du coin (cm) : pour la pénétration des doigts repliés."""
    w, h = PRINT_CM
    return [((-CORNER_INSET, -0.06, -(h - CORNER_INSET)), (w - CORNER_INSET, 0.06, CORNER_INSET))]

PINCH_ORIENT = ((0.55, 0.0, 0.8), (-0.8, 0.0, 0.55), 6.0)  # doigts vers haut-droite, dos de main vers haut-gauche


def matrix_prop(ob, key):
    v = ob[key]
    return Matrix([v[i * 4:(i + 1) * 4] for i in range(4)])


def fit_all_poses(sc):
    """Ajuste les prises sur le maillage courant et mémorise les poignets (props) :
    HandR_Rig['wrist_local'], HandL_Rig['wrist_local'] (repère appareil), HandL_Rig['pinch_local']
    (repère du coin du tirage)."""
    rr, rl = bpy.data.objects["HandR_Rig"], bpy.data.objects["HandL_Rig"]
    unmute_ik(rr)
    unmute_ik(rl)
    root = bpy.data.objects["CamPose"]
    root.matrix_world = rbx_cf(*CAM_POSES["Ready"])
    P = root.matrix_world.copy()
    bpy.data.objects["Print"].location = (0, -500, 0)
    out = {}
    for side, rig in (("R", rr), ("L", rl)):
        w0 = matrix_prop(rig, "wrist_local") if "wrist_local" in rig else hand_from_v4(V4_WRIST[side])
        place_grip(sc, side, P, wrist=w0)
        wt = {"Index": 6.0, "Middle": 3.0} if side == "R" else None
        w, c = optimize_wrist(sc, side, P, w0, wt=wt, steps=((2.0, 12), (1.0, 6), (0.5, 3), (0.25, 1.5), (0.12, 0.75)))
        rig["wrist_local"] = [x for row in w for x in row]
        out[side] = fingertip_errors(sc, side)
    # pince (éjection) : départ = pince mémorisée ou orientation de profil
    root.matrix_world = rbx_cf(*CAM_POSES["Eject"])
    place_grip(sc, "R", root.matrix_world, wrist=matrix_prop(rr, "wrist_local"))
    anchor = pose_pinch(sc, "eject", wrist_local=matrix_prop(rl, "pinch_local") if "pinch_local" in rl else None)
    w0 = (anchor.inverted() @ rl.matrix_world)
    w, c = optimize_wrist(sc, "L", anchor, w0, boxes=print_boxes(), fingers=("Thumb", "Index"), orient=PINCH_ORIENT,
                          steps=((1.0, 8), (0.5, 4), (0.25, 2), (0.12, 1)))
    rl["pinch_local"] = [x for row in w for x in row]
    out["pince"] = fingertip_errors(sc, "L", ("Thumb", "Index"))
    return out


def all_sheets(sc, prefix):
    rr, rl = bpy.data.objects["HandR_Rig"], bpy.data.objects["HandL_Rig"]
    root = bpy.data.objects["CamPose"]
    res = []
    # 1) deux mains
    unmute_ik(rl)
    unmute_ik(rr)
    root.matrix_world = rbx_cf(*CAM_POSES["Ready"])
    for side, rig in (("R", rr), ("L", rl)):
        natural_grip(sc, side, root.matrix_world, matrix_prop(rig, "wrist_local"))
        declip_grip(sc, side, root.matrix_world)
    bpy.data.objects["Print"].location = (0, -500, 0)
    res.append(sheet(sc, prefix + "_p1", root.matrix_world.copy()))
    # 2) index sur le déclencheur (pression), gros plans
    unmute_ik(rr)
    natural_grip(sc, "R", root.matrix_world, matrix_prop(rr, "wrist_local"), press=0.008)
    declip_grip(sc, "R", root.matrix_world)
    views = {"face": (10, 28, 8), "droite": (28, 4, 10), "dessus": (4, -6, 28), "trois_quarts": (22, -18, 16)}
    res.append(sheet(sc, prefix + "_p2", root.matrix_world.copy(), center_local=(4.0, 1.0, 3.5), views=views))
    # 3) pince à l'éjection
    root.matrix_world = rbx_cf(*CAM_POSES["Eject"])
    unmute_ik(rr)
    natural_grip(sc, "R", root.matrix_world, matrix_prop(rr, "wrist_local"))
    declip_grip(sc, "R", root.matrix_world)
    unmute_ik(rl)
    pose_pinch(sc, "eject", wrist_local=matrix_prop(rl, "pinch_local"))
    res.append(sheet(sc, prefix + "_p3", print_matrix(sc, "eject"), dist=40))
    # 4) tirage tenu
    root.matrix_world = rbx_cf(*CAM_POSES["Holding"])
    unmute_ik(rr)
    natural_grip(sc, "R", root.matrix_world, matrix_prop(rr, "wrist_local"))
    declip_grip(sc, "R", root.matrix_world)
    unmute_ik(rl)
    pose_pinch(sc, "hold", wrist_local=matrix_prop(rl, "pinch_local"))
    res.append(sheet(sc, prefix + "_p4", print_matrix(sc, "hold"), dist=40))
    return res


# ── Détails stylisés : texture couleur calculée sur la géométrie au repos ───────────
SKIN = (0.62, 0.37, 0.24)  # linéaire (sRGB 207,164,134)
NAIL = (0.74, 0.5, 0.4)
LINE = (0.42, 0.22, 0.14)


def uv_unwrap(mesh):
    sc = bpy.context.scene
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
    mesh.select_set(True)
    bpy.context.view_layer.objects.active = mesh
    with bpy.context.temp_override(object=mesh, active_object=mesh, selected_objects=[mesh], edit_object=mesh):
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.012)
        bpy.ops.object.mode_set(mode="OBJECT")


def bake_attr(mesh, kind, res):
    """Cuit la position (kind='pos') ou la normale (kind='nor') objet, au repos, dans un tableau numpy."""
    import numpy as np
    sc = bpy.context.scene
    arm = [m for m in mesh.modifiers if m.type == "ARMATURE"]
    for m in arm:
        m.show_render = False
    img = bpy.data.images.new("_bake_" + kind, res, res, float_buffer=True)
    mat = bpy.data.materials.new("_bake")
    mat.use_nodes = True
    nt = mat.node_tree
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    tc = nt.nodes.new("ShaderNodeTexCoord")
    em = nt.nodes.new("ShaderNodeEmission")
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    if kind == "pos":
        nt.links.new(tc.outputs["Object"], em.inputs["Color"])
    else:
        gm = nt.nodes.new("ShaderNodeNewGeometry")
        vt = nt.nodes.new("ShaderNodeVectorTransform")
        vt.vector_type, vt.convert_from, vt.convert_to = "NORMAL", "WORLD", "OBJECT"
        nt.links.new(gm.outputs["Normal"], vt.inputs["Vector"])
        nt.links.new(vt.outputs["Vector"], em.inputs["Color"])
    nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    nt.nodes.active = tex
    old = list(mesh.data.materials)
    mesh.data.materials.clear()
    mesh.data.materials.append(mat)
    prev_engine = sc.render.engine
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 1
    sc.render.bake.margin = 4
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
    mesh.select_set(True)
    bpy.context.view_layer.objects.active = mesh
    bpy.ops.object.bake(type="EMIT")
    a = np.array(img.pixels[:], dtype=np.float32).reshape(res, res, 4)
    sc.render.engine = prev_engine
    mesh.data.materials.clear()
    for m in old:
        mesh.data.materials.append(m)
    for m in arm:
        m.show_render = True
    bpy.data.images.remove(img)
    bpy.data.materials.remove(mat)
    return a


def detail_texture(mesh, rig, path, res=1024):
    """Couleur de peau + ongles + plis (paume, phalanges, articulations), PNG sRGB."""
    import numpy as np
    pos = bake_attr(mesh, "pos", res)
    nor = bake_attr(mesh, "nor", res)
    P, N, A = pos[..., :3], nor[..., :3], pos[..., 3]
    col = np.empty((res, res, 3), dtype=np.float32)
    col[:] = SKIN

    def ss(e0, e1, x):
        t = np.clip((x - e0) / (e1 - e0), 0, 1)
        return t * t * (3 - 2 * t)

    def blend(mask, c, k=1.0):
        m = (mask * k)[..., None]
        col[:] = col * (1 - m) + np.array(c, dtype=np.float32) * m

    bones = rig.data.bones
    for f in ["Index", "Middle", "Ring", "Pinky", "Thumb"]:
        b3 = bones[f + "3"]
        m3 = b3.matrix_local
        d = (m3.to_3x3() @ Vector((0, 1, 0))).normalized()
        z = (m3.to_3x3() @ Vector((0, 0, 1))).normalized()
        sd = d.cross(z).normalized()
        L = b3.length
        r = 1.0 if f != "Thumb" else 1.2
        tip = b3.tail_local
        c = tip - d * (0.42 * L) + z * (0.55 * r)
        rel = P - np.array(c, dtype=np.float32)
        u = rel @ np.array(d, dtype=np.float32)
        v = rel @ np.array(sd, dtype=np.float32)
        back = N @ np.array(z, dtype=np.float32)
        e = (u / (0.5 * L)) ** 2 + (v / (0.62 * r)) ** 2
        mask = (1 - ss(0.78, 1.0, e)) * ss(0.25, 0.55, back)
        blend(mask, NAIL)
        rim = (ss(0.7, 0.86, e) - ss(0.9, 1.05, e)).clip(0, 1) * ss(0.25, 0.55, back)
        blend(rim, LINE, 0.45)
        # plis des articulations : côté paume (bandes) et côté dos (petits arcs)
        for i in (1, 2, 3):
            bi = bones[f + str(i)]
            jd = (bi.matrix_local.to_3x3() @ Vector((0, 1, 0))).normalized()
            jz = (bi.matrix_local.to_3x3() @ Vector((0, 0, 1))).normalized()
            j = bi.head_local + (jd * 0.15 if i > 1 else jd * 0.55)
            rj = P - np.array(j, dtype=np.float32)
            uj = rj @ np.array(jd, dtype=np.float32)
            radial = np.linalg.norm(rj - np.outer(uj.reshape(-1), jd).reshape(rj.shape), axis=-1)
            near = 1 - ss(1.4, 1.9, radial)
            side = N @ np.array(jz, dtype=np.float32)
            palm = ss(0.2, 0.6, -side)
            for off in ((0.0,) if i == 1 else (-0.09, 0.09)):
                band = 1 - ss(0.025, 0.06, np.abs(uj - off))
                blend(band * palm * near, LINE, 0.38)
            if i > 1:
                dorsal = ss(0.3, 0.7, side)
                for off in (-0.12, 0.0, 0.12):
                    band = 1 - ss(0.015, 0.04, np.abs(uj - off))
                    blend(band * dorsal * near, LINE, 0.12)
    # plis de la paume (repère main au repos : paume = -Z)
    palm_side = ss(0.25, 0.6, -N[..., 2])

    def polyline(pts, w, k):
        best = np.full(P.shape[:2], 1e9, dtype=np.float32)
        for a, b in zip(pts, pts[1:]):
            a, b = np.array(a, dtype=np.float32), np.array(b, dtype=np.float32)
            ab = b - a
            t = np.clip(((P[..., :2] - a) @ ab) / (ab @ ab), 0, 1)
            q = a + t[..., None] * ab
            best = np.minimum(best, np.linalg.norm(P[..., :2] - q, axis=-1))
        blend((1 - ss(w * 0.5, w, best)) * palm_side, LINE, k)

    polyline([(3.3, 6.9), (1.2, 7.3), (-0.8, 7.1), (-2.4, 7.6)], 0.09, 0.4)  # ligne de cœur
    polyline([(-3.0, 6.3), (-1.0, 5.9), (1.2, 5.4), (2.6, 4.8)], 0.09, 0.36)  # ligne de tête
    polyline([(-3.0, 6.0), (-2.2, 4.6), (-1.5, 3.2), (-1.0, 1.6)], 0.09, 0.36)  # ligne de vie
    polyline([(-2.0, 0.55), (0.0, 0.35), (2.0, 0.55)], 0.08, 0.25)  # pli du poignet
    col[A < 0.5] = SKIN  # hors îlots UV
    srgb = np.where(col <= 0.0031308, col * 12.92, 1.055 * np.power(np.clip(col, 0, 1), 1 / 2.4) - 0.055)
    out = np.ones((res, res, 4), dtype=np.float32)
    out[..., :3] = srgb
    img = bpy.data.images.get("LIMI_HandSkin") or bpy.data.images.new("LIMI_HandSkin", res, res)
    img.scale(res, res)
    img.colorspace_settings.name = "sRGB"
    img.pixels[:] = out.reshape(-1)
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    return img


def textured_skin(mesh, img):
    m = bpy.data.materials.get("LIMI_Skin")
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    tex = next((n for n in nt.nodes if n.type == "TEX_IMAGE"), None) or nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])


def export_hands(path=None, restore_ik=True):
    """Export GLB des deux mains riggées au repos (cm, 1 unité = 1 « m » glTF ; mis à
    l'échelle 1:28 dans Roblox). Maillages + armatures + manches, texture embarquée."""
    path = path or REPO + "/art/meshes/LIMI_HandsV5.glb"
    names = ["HandR_Rig", "HandR_Mesh", "SleeveR", "HandL_Rig", "HandL_Mesh", "SleeveL"]
    saved = {}
    for side in ("R", "L"):
        rig = bpy.data.objects["Hand" + side + "_Rig"]
        saved[side] = rig.matrix_world.copy()
        rig.matrix_world = Matrix.Translation(((12 if side == "R" else -12), 0, 0))
        for pb in rig.pose.bones:
            for c in pb.constraints:
                c.mute = True
            pb.rotation_euler = (0, 0, 0)
            pb.location = (0, 0, 0)
    bpy.context.view_layer.update()
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
    for n in names:
        bpy.data.objects[n].select_set(True)
    bpy.context.view_layer.objects.active = bpy.data.objects["HandR_Rig"]
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=False,
                              export_yup=True, export_skins=True, export_animations=False, export_morph=False)
    for side in ("R", "L"):
        rig = bpy.data.objects["Hand" + side + "_Rig"]
        rig.matrix_world = saved[side]
        if restore_ik:
            unmute_ik(rig)
    return path


def add_root_bone(rig):
    """Ajoute l'os Root (sans influence) à une armature existante, parent de Forearm."""
    if "Root" in rig.data.bones:
        return
    sc = bpy.context.scene
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
    rig.select_set(True)
    bpy.context.view_layer.objects.active = rig
    with bpy.context.temp_override(active_object=rig, object=rig, selected_objects=[rig]):
        bpy.ops.object.mode_set(mode="EDIT")
        eb = rig.data.edit_bones
        r = eb.new("Root")
        r.head, r.tail = Vector((0, 0, 0)), Vector((0, 0, -2))
        eb["Forearm"].parent = r
        bpy.ops.object.mode_set(mode="OBJECT")


# ── Export des poses vers Luau (Client/HandPoses.lua) ──────────────────────────────
FINGER_BONES = ["Forearm", "Hand"] + [f + str(i) for f in ("Index", "Middle", "Ring", "Pinky", "Thumb") for i in (1, 2, 3)]


def bone_basis(rig):
    """Rotation locale de chaque os (repère de l'os au repos), IK comprise."""
    bpy.context.view_layer.update()
    out = {}
    for n in FINGER_BONES:
        pb = rig.pose.bones[n]
        b = pb.bone
        if b.parent:
            rest_rel = b.parent.matrix_local.inverted() @ b.matrix_local
            pose_rel = pb.parent.matrix.inverted() @ pb.matrix
        else:
            rest_rel = b.matrix_local
            pose_rel = pb.matrix
        q = (rest_rel.inverted() @ pose_rel).to_quaternion()
        out[n] = (q.w, q.x, q.y, q.z)
    return out


def fk_pose(rig, angles):
    """Pose FK simple : {doigt: (a1, a2, a3)} en degrés de flexion (IK coupée)."""
    for f in ("Index", "Middle", "Ring", "Pinky", "Thumb"):
        rig.pose.bones[f + "3"].constraints["IK"].mute = True
        a = angles.get(f, (0, 0, 0))
        for i in (1, 2, 3):
            pb = rig.pose.bones[f + str(i)]
            pb.rotation_euler = (math.radians(-a[i - 1]), 0, 0)
    bpy.context.view_layer.update()


def cf_lua(m, scale=1 / STUD):
    """Matrix Blender (repère local Blender, cm) → CFrame Roblox (mêmes axes de repère)."""
    R = M_RB.transposed() @ m.to_3x3()
    p = M_RB.transposed() @ m.translation * scale
    v = [p.x, p.y, p.z, R[0][0], R[0][1], R[0][2], R[1][0], R[1][1], R[1][2], R[2][0], R[2][1], R[2][2]]
    return "CFrame.new(" + ", ".join("%.5f" % x for x in v) + ")"


def cf_raw(m, scale=1 / STUD):
    """Matrix → CFrame SANS changement d'axes (repère d'armature Blender conservé)."""
    R = m.to_3x3()
    p = m.translation * scale
    v = [p.x, p.y, p.z, R[0][0], R[0][1], R[0][2], R[1][0], R[1][1], R[1][2], R[2][0], R[2][1], R[2][2]]
    return "CFrame.new(" + ", ".join("%.5f" % x for x in v) + ")"


def export_poses_lua(sc, path=None):
    path = path or REPO + "/src/PhotoSystem/Client/HandPoses.lua"
    rr, rl = bpy.data.objects["HandR_Rig"], bpy.data.objects["HandL_Rig"]
    root = bpy.data.objects["CamPose"]
    poses = {"R": {}, "L": {}}
    # prises sur l'appareil (IK)
    unmute_ik(rr)
    unmute_ik(rl)
    root.matrix_world = rbx_cf(*CAM_POSES["Ready"])
    natural_grip(sc, "R", root.matrix_world, matrix_prop(rr, "wrist_local"))
    natural_grip(sc, "L", root.matrix_world, matrix_prop(rl, "wrist_local"))
    clip = {"R": declip_grip(sc, "R", root.matrix_world), "L": declip_grip(sc, "L", root.matrix_world)}
    print("pénétration résiduelle (cm)", clip)
    poses["R"]["Grip"] = bone_basis(rr)
    poses["L"]["Grip"] = bone_basis(rl)
    natural_grip(sc, "R", root.matrix_world, matrix_prop(rr, "wrist_local"), press=0.008)
    declip_grip(sc, "R", root.matrix_world)
    poses["R"]["Press"] = bone_basis(rr)
    # repos de la main droite : légère détente (idle)
    rest = {f: tuple(v) for f, v in zip(("Index", "Middle", "Ring", "Pinky"), [(0, 0, 0)] * 4)}
    poses["R"]["Grip"] = poses["R"]["Grip"]
    # pince (IK pouce/index, autres doigts repliés)
    root.matrix_world = rbx_cf(*CAM_POSES["Eject"])
    unmute_ik(rl)  # l'ajustement des prises coupe l'IK des doigts : la pince en a besoin
    pose_pinch(sc, "eject", wrist_local=matrix_prop(rl, "pinch_local"))
    poses["L"]["Pinch"] = bone_basis(rl)
    bpy.data.objects["Thumb_TL"].location += (bpy.data.objects["Thumb_TL"].location - bpy.data.objects["Index_TL"].location).normalized() * 1.3
    bpy.data.objects["Index_TL"].location += (bpy.data.objects["Index_TL"].location - bpy.data.objects["Thumb_TL"].location).normalized() * 1.3
    poses["L"]["PinchOpen"] = bone_basis(rl)
    # poses libres (FK) : main en transit / main qui relâche
    fk_pose(rl, {"Index": (25, 30, 18), "Middle": (30, 35, 20), "Ring": (34, 38, 20), "Pinky": (38, 40, 22), "Thumb": (8, 12, 10)})
    poses["L"]["Reach"] = bone_basis(rl)
    fk_pose(rl, {"Index": (8, 10, 6), "Middle": (10, 12, 8), "Ring": (13, 14, 8), "Pinky": (16, 16, 10), "Thumb": (0, 4, 4)})
    poses["L"]["Release"] = bone_basis(rl)
    unmute_ik(rl)
    root0 = rr.data.bones["Root"].matrix_local
    w, h = PRINT_CM
    L = []
    L.append("--!strict")
    L.append("-- GÉNÉRÉ par tools/meshes/limi_hands.py (export_poses_lua) — ne pas éditer à la main.")
    L.append("-- Poses des mains riggées (Gate 02D) : rotations locales des os (quaternions w,x,y,z),")
    L.append("-- repères d'armature (= origine du rig au poignet) en repère appareil ou coin du tirage, studs.")
    L.append("local P = {}")
    L.append("P.RootRest = " + cf_raw(root0) + " -- os Root dans le repère d'armature")
    L.append("P.Wrist = {")
    L.append("\tGripR = " + cf_lua(matrix_prop(rr, "wrist_local")) + ",")
    L.append("\tGripL = " + cf_lua(matrix_prop(rl, "wrist_local")) + ",")
    L.append("\tPinch = " + cf_lua(matrix_prop(rl, "pinch_local")) + ", -- repère du coin haut-gauche du tirage")
    L.append("}")
    L.append("P.CornerInset = %.5f" % (CORNER_INSET / STUD))
    L.append("P.Bones = {")
    for side in ("R", "L"):
        L.append("\t%s = {" % side)
        for name, bones in poses[side].items():
            L.append("\t\t%s = {" % name)
            for n, q in bones.items():
                L.append("\t\t\t%s = { %.5f, %.5f, %.5f, %.5f }," % (n, *q))
            L.append("\t\t},")
        L.append("\t},")
    L.append("}")
    L.append("return P")
    open(path, "w", encoding="utf-8").write("\n".join(L) + "\n")
    return path


CURL_RATIO = (1.0, 1.2, 0.75)  # couplage naturel des phalanges (MCP, PIP, DIP)


def fit_curl(rig, f, target, ratio=CURL_RATIO, spread_lim=12, fast=False):
    """Enroulement naturel couplé (1 paramètre de flexion + écartement) vers `target` (monde)."""
    rig.pose.bones[f + "3"].constraints["IK"].mute = True
    th0 = math.degrees(adduction_angle(rig, f))

    def setp(c, sp):
        for i in (1, 2, 3):
            rig.pose.bones[f + str(i)].rotation_euler = (math.radians(-c * ratio[i - 1]), 0, math.radians(sp) if i == 1 else 0)
        bpy.context.view_layer.update()
        return (rig.matrix_world @ rig.pose.bones[f + "3"].tail - target).length
    best = (1e9, 0, th0)
    for c in range(0, 91, 6):
        for sp in (th0 - 8, th0 - 4, th0, th0 + 4, th0 + 8):
            e = setp(c, sp)
            if e < best[0]:
                best = (e, c, sp)
    e, c, sp = best
    for step in ((3,) if fast else (3, 1.5, 0.75, 0.3)):
        improved = True
        while improved:
            improved = False
            for dc, ds in ((step, 0), (-step, 0), (0, step), (0, -step)):
                nc, ns_ = min(90, max(0, c + dc)), max(th0 - spread_lim, min(th0 + spread_lim, sp + ds))
                ne = setp(nc, ns_)
                if ne < e - 1e-4:
                    e, c, sp, improved = ne, nc, ns_, True
    setp(c, sp)
    return round(e, 2), round(c, 1)


def natural_grip(sc, side, cam_pose_matrix, wrist, press=0.0):
    """Prise sur l'appareil : pouce en IK, autres doigts en enroulement naturel."""
    place_grip(sc, side, cam_pose_matrix, wrist=wrist, press=press)
    rig = bpy.data.objects["Hand" + side + "_Rig"]
    rig.pose.bones["Thumb3"].constraints["IK"].mute = False
    res = {}
    for f in ("Index", "Middle", "Ring", "Pinky"):
        res[f] = fit_curl(rig, f, bpy.data.objects[f + "_T" + side].location.copy())
    bpy.context.view_layer.update()
    res["Thumb"] = fingertip_errors(sc, side, ("Thumb",))["Thumb"]
    return res


def curl_solver(sc, side, fast=True):
    rig = bpy.data.objects["Hand" + side + "_Rig"]

    def run():
        out = {}
        for f in ("Index", "Middle", "Ring", "Pinky"):
            out[f] = fit_curl(rig, f, bpy.data.objects[f + "_T" + side].location.copy(), fast=fast)[0]
        bpy.context.view_layer.update()
        out["Thumb"] = fingertip_errors(sc, side, ("Thumb",))["Thumb"]
        return out
    return run


def fit_grips_natural(sc):
    """Ré-optimise les poignets des prises avec l'enroulement naturel des doigts."""
    root = bpy.data.objects["CamPose"]
    root.matrix_world = rbx_cf(*CAM_POSES["Ready"])
    P = root.matrix_world.copy()
    bpy.data.objects["Print"].location = (0, -500, 0)
    out = {}
    for side in ("R", "L"):
        rig = bpy.data.objects["Hand" + side + "_Rig"]
        w0 = matrix_prop(rig, "wrist_local")
        place_grip(sc, side, P, wrist=w0)
        rig.pose.bones["Thumb3"].constraints["IK"].mute = False
        wt = {"Index": 6.0, "Middle": 3.0, "Ring": 2.0} if side == "R" else {"Middle": 2.0, "Ring": 2.0}
        w, c = optimize_wrist(sc, side, P, w0, wt=wt, solver=curl_solver(sc, side),
                              steps=((1.5, 10), (0.75, 5), (0.35, 2.5), (0.15, 1)))
        rig["wrist_local"] = [x for row in w for x in row]
        out[side] = natural_grip(sc, side, P, w)
    return out


def suffix_bones(export=True):
    """Noms d'os UNIQUES par main pour l'export (l'importeur Roblox fusionne les os de même
    nom entre squelettes). Renomme temporairement <os> → <os>_<R|L> (groupes de sommets
    suivis), exporte, puis restaure les noms d'origine (le script de poses s'appuie dessus)."""
    pairs = []
    for side in ("R", "L"):
        rig = bpy.data.objects["Hand" + side + "_Rig"]
        for b in rig.data.bones:
            old = b.name
            b.name = old + "_" + side
            pairs.append((b, old))
    try:
        if export:
            return export_hands(restore_ik=False)
    finally:
        for b, old in pairs:
            b.name = old
        for side in ("R", "L"):
            unmute_ik(bpy.data.objects["Hand" + side + "_Rig"])


def _finger_vertices(mesh):
    """Indices de sommets par doigt (groupe dominant)."""
    sets = {}
    for v in mesh.data.vertices:
        if not v.groups:
            continue
        g = max(v.groups, key=lambda g: g.weight)
        name = mesh.vertex_groups[g.group].name
        for f in ("Index", "Middle", "Ring", "Pinky", "Thumb"):
            if name.startswith(f):
                sets.setdefault(f, []).append(v.index)
    return sets


def _pen(mesh, idx, inv, boxes, margin=0.05):
    import numpy as np
    dg = bpy.context.evaluated_depsgraph_get()
    ev = mesh.evaluated_get(dg)
    me = ev.to_mesh()
    n = len(me.vertices)
    co = np.empty(n * 3, dtype=np.float32)
    me.vertices.foreach_get("co", co)
    ev.to_mesh_clear()
    co = co.reshape(n, 3)[idx]
    M = np.array(inv @ mesh.matrix_world, dtype=np.float32)
    p = co @ M[:3, :3].T + M[:3, 3]
    worst = 0.0
    for mn, mx in boxes:
        d = np.minimum(p - (np.array(mn) + margin), (np.array(mx) - margin) - p).min(axis=1)
        if (d > 0).any():
            worst = max(worst, float(d.max()))
    return worst


def declip_grip(sc, side, cam_pose_matrix):
    """Après natural_grip : déplie chaque doigt (pas 1,5°) tant qu'il pénètre l'appareil ;
    recule la cible du pouce hors de la face arrière. Renvoie la pénétration résiduelle (cm)."""
    rig = bpy.data.objects["Hand" + side + "_Rig"]
    mesh = bpy.data.objects["Hand" + side + "_Mesh"]
    inv = cam_pose_matrix.inverted()
    sets = _finger_vertices(mesh)
    out = {}
    for f in ("Index", "Middle", "Ring", "Pinky"):
        # l'index droit appuie le déclencheur : la boîte du bouton n'est pas un obstacle pour lui
        boxes = CAM_BOXES[:3] if (side == "R" and f == "Index") else CAM_BOXES
        pb = [rig.pose.bones[f + str(i)] for i in (1, 2, 3)]
        for _ in range(40):
            d = _pen(mesh, sets[f], inv, boxes)
            if d <= 0:
                break
            for i, b in enumerate(pb):
                x, y, z = b.rotation_euler
                b.rotation_euler = (min(0.0, x + math.radians(1.5 * CURL_RATIO[i])), y, z)
            bpy.context.view_layer.update()
        out[f] = round(_pen(mesh, sets[f], inv, boxes), 2)
    t = bpy.data.objects["Thumb_T" + side]
    back = (cam_pose_matrix.to_3x3() @ Vector((0, -1, 0))).normalized()  # face arrière = -Y appareil
    for _ in range(25):
        d = _pen(mesh, sets["Thumb"], inv, CAM_BOXES)
        if d <= 0:
            break
        t.location += back * 0.15
        bpy.context.view_layer.update()
    out["Thumb"] = round(_pen(mesh, sets["Thumb"], inv, CAM_BOXES), 2)
    return out
