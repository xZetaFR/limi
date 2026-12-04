"""LIMI — chaîne anatomique des bras du viewmodel FPS (Gate 02F). À exécuter DANS Blender
(MCP), après tools/meshes/limi_hands.py (mêmes helpers, même scène LIMI_HandsPose).

Architecture (identique à celle portée ensuite dans Roblox) :
  1. référence stable : la POSE DE L'APPAREIL (et celle du tirage) dans le repère de l'œil,
     définie par la composition — jamais déduite des mains (pas de dépendance circulaire) ;
  2. contacts : bouts de doigts sur l'objet (repère de l'objet) → repère de la main H
     (optimisé : contacts + non-pénétration + confort anatomique) ;
  3. bras : épaule virtuelle S (repère œil), bras L1, avant-bras L2 ; le coude E est choisi
     sur le cercle des solutions (|E−S| = L1, |W−E| = L2) en minimisant l'écart du poignet,
     la torsion de l'avant-bras et en préférant un coude bas et extérieur ;
  4. poignet : rotation résiduelle avant-bras → main décomposée en flexion/extension,
     déviation radiale/ulnaire ; avant-bras : prono-supination mesurée par rapport au plan
     du coude. Toutes bornées (ANAT).
Unités : cm, repère œil Blender (X droite, +Y avant, Z haut).
Repère main (rig) : poignet à l'origine, doigts +Y, dos de main +Z ; pouce −X (droite), +X (gauche).
"""
import math

import bpy
from mathutils import Matrix, Vector

# exécuté après limi_hands.py dans le même espace de noms : STUD, rbx_cf, CAM_BOXES,
# penetration, fit_curl, fingertip_errors, unmute_ik, PRINT_CM, CURL, R_PAD…

SHOULDER = {"R": Vector((17.0, -6.0, -24.0)), "L": Vector((-17.0, -6.0, -24.0))}
L_UPPER, L_FORE = 29.0, 26.0  # cm : épaule→coude, coude→poignet
# bornes (degrés) : (confort min, confort max, limite min, limite max)
ANAT = {
    "flex": (-35, 45, -60, 70),  # + flexion (vers la paume), − extension
    "dev": (-22, 12, -30, 20),  # + radiale (vers le pouce), − ulnaire
    "pron": (-20, 75, -80, 88),  # + pronation (paume vers le bas), − supination
    "elbow": (25, 125, 5, 145),  # flexion du coude
}


def _clamp_cost(v, key, w_soft=0.01, w_hard=1.0):
    cmin, cmax, lmin, lmax = ANAT[key]
    c = 0.0
    if v < cmin:
        c += w_soft * (cmin - v) ** 2
    if v > cmax:
        c += w_soft * (v - cmax) ** 2
    if v < lmin:
        c += w_hard * (lmin - v) ** 2
    if v > lmax:
        c += w_hard * (v - lmax) ** 2
    return c


def _signed(a, b, axis):
    return math.degrees(math.atan2(a.cross(b).dot(axis), a.dot(b)))


def forearm_frame(f, H3):
    """Repère d'avant-bras : Y = f, X = projection du X de la main (torsion portée par
    l'avant-bras, pas par le poignet)."""
    x = H3.col[0] - f * H3.col[0].dot(f)
    if x.length < 1e-6:
        x = H3.col[2].cross(f)
    x.normalize()
    z = x.cross(f)
    return Matrix((x, f, z)).transposed()


def wrist_angles(side, F3, H3):
    R = F3.transposed() @ H3
    y = R @ Vector((0, 1, 0))
    flex = math.degrees(math.atan2(-y.z, y.y))
    dev = math.degrees(math.atan2(-y.x if side == "R" else y.x, y.y))
    return flex, dev, R


def solve_arm(side, H, samples=72):
    """Coude optimal pour le repère de main H (monde = œil). Renvoie un dict."""
    S = SHOULDER[side]
    W = H.translation.copy()
    H3 = H.to_3x3()
    d = W - S
    D = d.length
    n = d.normalized()
    reach = 0.0
    if D > L_UPPER + L_FORE - 0.5:
        reach = (D - (L_UPPER + L_FORE - 0.5)) ** 2 * 5
        D = L_UPPER + L_FORE - 0.5
    if D < abs(L_UPPER - L_FORE) + 0.5:
        reach = (abs(L_UPPER - L_FORE) + 0.5 - D) ** 2 * 5
        D = abs(L_UPPER - L_FORE) + 0.5
    a = (L_UPPER ** 2 - L_FORE ** 2 + D ** 2) / (2 * D)
    r = math.sqrt(max(0.0, L_UPPER ** 2 - a * a))
    C = S + n * a
    u = (Vector((0, 0, -1)) - n * Vector((0, 0, -1)).dot(n)).normalized()
    v = n.cross(u)
    best = None
    lateral = Vector((1, 0, 0)) if side == "R" else Vector((-1, 0, 0))
    for i in range(samples):
        phi = 2 * math.pi * i / samples
        E = C + (u * math.cos(phi) + v * math.sin(phi)) * r
        f = (W - E).normalized()
        up = (E - S).normalized()
        F3 = forearm_frame(f, H3)
        flex, dev, R = wrist_angles(side, F3, H3)
        nrm = up.cross(f)
        if nrm.length < 1e-6:
            continue
        nrm.normalize()
        neutral = nrm if side == "R" else -nrm
        tw = _signed(neutral, F3.col[2], f)
        pron = -tw if side == "R" else tw
        elbow = 180 - math.degrees(math.acos(max(-1, min(1, (S - E).normalized().dot((W - E).normalized())))))
        c = _clamp_cost(flex, "flex") + _clamp_cost(dev, "dev") + _clamp_cost(pron, "pron") + _clamp_cost(elbow, "elbow")
        # coude bas et extérieur (bras détendu le long du corps)
        # (coude devant la poitrine / au-dessus de l'épaule = pose « enlacée » non naturelle)
        c += 0.01 * max(0.0, E.z - (S.z - 12)) ** 2 + 0.05 * max(0.0, -(E - S).dot(lateral) - 2) ** 2             + 0.01 * max(0.0, (E - S).y - 14) ** 2
        if best is None or c < best["cost"]:
            best = {"cost": c + reach, "E": E, "F3": F3, "R": R, "flex": flex, "dev": dev, "pron": pron, "elbow": elbow, "phi": math.degrees(phi)}
    return best


# ── compositions ────────────────────────────────────────────────────────────────────
# appareil / tirage : (position studs repère œil Roblox, angles X,Y,Z degrés) — mêmes
# conventions que CAM_POSES (Roblox : X droite, Y haut, −Z avant)
COMPOSITIONS = {
    "A": {"titre": "A — prise naturelle, appareil légèrement bas",
          "cam": ((0.2, -0.62, -1.22), (10, -7, 2)), "cam_photo": ((0.3, -0.7, -1.2), (8, -12, 4)),
          "photo": ((-0.3, -0.36, -1.12), (-4, 16, -4))},
    "B": {"titre": "B — prise compacte, appareil plus éloigné",
          "cam": ((0.1, -0.5, -1.5), (6, -3, 0)), "cam_photo": ((0.22, -0.56, -1.5), (6, -8, 2)),
          "photo": ((-0.22, -0.3, -1.38), (-2, 12, -3))},
    "C": {"titre": "C — asymétrique, appareil à droite, tirage à gauche",
          "cam": ((0.36, -0.6, -1.25), (8, -16, 3)), "cam_photo": ((0.46, -0.66, -1.22), (8, -20, 4)),
          "photo": ((-0.44, -0.34, -1.08), (-4, 26, -5))},
}

# contacts sur l'appareil (repère appareil Blender, cm ; boîte du corps x ±6,5, y ±4, z ±4,5,
# poignée avant droite y → 5,15, déclencheur (4,5 ; 1,6) au sommet z 5,3)
PAD = R_PAD * STUD
GRIP_R = {"Index": (4.5, 1.6, 5.3 + PAD), "Middle": (4.3, 5.15 + PAD, 1.2), "Ring": (4.6, 5.15 + PAD, -1.0),
          "Pinky": (4.9, 5.0 + PAD, -3.0), "Thumb": (5.0, -4.0 - PAD, 1.6)}
GRIP_L = {"Index": (-5.4, 4.0 + PAD, 2.6), "Middle": (-5.6, 4.0 + PAD, 0.6), "Ring": (-5.7, 4.0 + PAD, -1.4),
          "Pinky": (-5.8, 4.0 + PAD, -3.2), "Thumb": (-5.0, -4.0 - PAD, 1.0)}
# tirage tenu par le bord gauche : pouce devant (côté joueur, −Y), index et majeur derrière
PW, PH = PRINT_CM
PINCH_L = {"Thumb": (-PW / 2 + 0.35, -(0.01 + PAD), -1.2), "Index": (-PW / 2 + 1.3, 0.01 + PAD, -0.4),
           "Middle": (-PW / 2 + 1.1, 0.01 + PAD, -2.7)}


def _hand_guess(fwd, back, wrist):
    y = Vector(fwd).normalized()
    z = Vector(back)
    z = (z - y * z.dot(y)).normalized()
    x = y.cross(z)
    m = Matrix((x, y, z)).transposed().to_4x4()
    m.translation = Vector(wrist)
    return m


# repères de main initiaux (repère objet) — l'optimiseur part de là
GUESS = {
    "R_cam": _hand_guess((0.05, 1, 0.25), (1, 0, 0.15), (8.6, -6.5, 0.6)),
    "L_cam": _hand_guess((-0.05, 1, 0.2), (-1, 0, 0.15), (-8.8, -6.5, 0.0)),
    "L_photo": _hand_guess((0.45, 0.1, 0.85), (-1, -0.15, 0.4), (-PW / 2 - 4.5, 1.0, -8.0)),
}


def _targets(side, anchor, pts):
    for f, p in pts.items():
        bpy.data.objects[f + "_T" + side].location = anchor @ Vector(p)


def _finger_solver(sc, side, fingers, fixed_curl=None):
    rig = bpy.data.objects["Hand" + side + "_Rig"]

    def run():
        out = {}
        for f in fingers:
            if f == "Thumb":
                continue
            out[f] = fit_curl(rig, f, bpy.data.objects[f + "_T" + side].location.copy(), fast=True)[0]
        for f, angs in (fixed_curl or {}).items():
            rig.pose.bones[f + "3"].constraints["IK"].mute = True
            for i, a in enumerate(angs):
                rig.pose.bones[f + str(i + 1)].rotation_euler = (math.radians(a), 0, 0)
        rig.pose.bones["Thumb3"].constraints["IK"].mute = False
        bpy.context.view_layer.update()
        out["Thumb"] = fingertip_errors(sc, side, ("Thumb",))["Thumb"]
        return out
    return run


def set_hand(side, H, arm=None):
    """Place la main : avant-bras le long de E→W (si `arm`), poignet = rotation résiduelle."""
    rig = bpy.data.objects["Hand" + side + "_Rig"]
    hb = rig.pose.bones["Hand"]
    hb.rotation_mode = "QUATERNION"
    if arm is None:
        rig.matrix_world = H
        hb.rotation_quaternion = (1, 0, 0, 0)
    else:
        F = arm["F3"].to_4x4()
        F.translation = H.translation
        rig.matrix_world = F
        B = rig.data.bones["Hand"].matrix_local.to_3x3()
        hb.rotation_quaternion = (B.transposed() @ arm["R"] @ B).to_quaternion()
    bpy.context.view_layer.update()


def optimize_hand(sc, side, anchor, H0, pts, boxes, fingers, fixed_curl=None, wt=None, w_anat=1.0,
                  steps=((1.5, 10), (0.75, 5), (0.35, 2.5), (0.15, 1.0))):
    """Descente par coordonnées sur H (6 ddl, repère main) : contacts + pénétration + bras."""
    mesh = bpy.data.objects["Hand" + side + "_Mesh"]
    inv = anchor.inverted()
    _targets(side, anchor, pts)
    solver = _finger_solver(sc, side, fingers, fixed_curl)
    off = [0.0] * 6

    def Hm(o):
        return anchor @ H0 @ Matrix.Translation(o[:3]) @ Matrix.Rotation(math.radians(o[3]), 4, "X") \
            @ Matrix.Rotation(math.radians(o[4]), 4, "Y") @ Matrix.Rotation(math.radians(o[5]), 4, "Z")

    def cost(o):
        H = Hm(o)
        set_hand(side, H)
        errs = solver()
        e = sum((wt or {}).get(f, 1.0) * v * v for f, v in errs.items())
        pen = penetration(mesh, inv, boxes)
        arm = solve_arm(side, H)
        return e + 0.08 * pen + w_anat * arm["cost"]
    best = cost(off)
    for st, ang in steps:
        improved, n = True, 0
        while improved and n < 6:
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
    H = Hm(off)
    set_hand(side, H)
    errs = solver()
    arm = solve_arm(side, H)
    set_hand(side, H, arm)
    solver()  # doigts recalculés après pose définitive (même repère de main)
    return {"H_local": inv @ H, "errs": errs, "arm": arm, "cost": best}


def arm_report(arm):
    return {k: round(arm[k], 1) for k in ("flex", "dev", "pron", "elbow")}


# ── visualisation : bras (épaule → coude → manche) et silhouette de tête/torse ─────────
ARM_MAT = None


def _mat(name, rgb):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (*rgb, 1)
    return m


def _segment(name, a, b, r, mat, sc):
    ob = bpy.data.objects.get(name)
    if not ob:
        me = bpy.data.meshes.new(name)
        import bmesh
        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=True, segments=20, radius1=1, radius2=1, depth=1)
        bm.to_mesh(me)
        bm.free()
        ob = bpy.data.objects.new(name, me)
        sc.collection.objects.link(ob)
        ob.data.materials.append(mat)
        for p in ob.data.polygons:
            p.use_smooth = True
    d = Vector(b) - Vector(a)
    q = Vector((0, 0, 1)).rotation_difference(d.normalized())
    ob.matrix_world = Matrix.Translation((Vector(a) + Vector(b)) / 2) @ q.to_matrix().to_4x4() @ Matrix.Diagonal((r, r, d.length, 1))
    ob.hide_render = False
    ob.hide_set(False)
    return ob


def _sphere(name, c, r, mat, sc):
    ob = bpy.data.objects.get(name)
    if not ob:
        bpy.ops.mesh.primitive_uv_sphere_add(radius=1, segments=24, ring_count=12)
        ob = bpy.context.active_object
        ob.name = name
        for cl in ob.users_collection:
            cl.objects.unlink(ob)
        sc.collection.objects.link(ob)
        ob.data.materials.append(mat)
        for p in ob.data.polygons:
            p.use_smooth = True
    ob.matrix_world = Matrix.Translation(Vector(c)) @ Matrix.Diagonal((r[0], r[1], r[2], 1))
    ob.hide_render = False
    ob.hide_set(False)
    return ob


def draw_body(sc, arms, visible=True):
    """Mannequin d'inspection (vue extérieure seulement) : tête, épaules, bras, coudes."""
    sleeve = _mat("ArmSleeve", (0.06, 0.06, 0.07))
    body = _mat("MannequinBody", (0.55, 0.55, 0.58))
    obs = [_sphere("Dbg_Head", (0, -9, 2), (8.5, 10, 11), body, sc),
           _segment("Dbg_Torso", (0, -10, -26), (0, -10, -70), 16, body, sc)]
    for side in ("R", "L"):
        a = arms.get(side)
        if not a:
            continue
        S, E = SHOULDER[side], a["E"]
        rig = bpy.data.objects["Hand" + side + "_Rig"]
        W = rig.matrix_world.translation
        f = (W - E).normalized()
        sleeve_end = W - f * 14.0  # la manche du modèle couvre ≈ 16 cm d'avant-bras
        obs += [_sphere("Dbg_Shoulder" + side, S, (5.5, 5.5, 5.5), sleeve, sc), _segment("Dbg_Upper" + side, S, E, 4.6, sleeve, sc),
                _sphere("Dbg_Elbow" + side, E, (4.4, 4.4, 4.4), sleeve, sc), _segment("Dbg_Fore" + side, E, sleeve_end, 4.1, sleeve, sc)]
    for o in obs:
        o.hide_render = not visible
        o.hide_set(not visible)
    return obs


def hide_body(sc):
    for o in bpy.data.objects:
        if o.name.startswith("Dbg_"):
            o.hide_render = True
            o.hide_set(True)


# ── pilotage : une composition = deux états (deux mains sur l'appareil / tirage tenu) ──
OUT = REPO + r"\art\captures\gate-02f\mains\compositions"
RESULTS = {}


def _cam_anchor(pose):
    root = bpy.data.objects["CamPose"]
    root.matrix_world = rbx_cf(*pose)
    bpy.context.view_layer.update()
    return root.matrix_world.copy()


def solve_state(sc, key, state, quick=False):
    """state 'appareil' : R et L sur l'appareil ; 'tirage' : R sur l'appareil, L tient le tirage."""
    C = COMPOSITIONS[key]
    rr, rl = bpy.data.objects["HandR_Rig"], bpy.data.objects["HandL_Rig"]
    unmute_ik(rr)
    unmute_ik(rl)
    steps = ((1.5, 10), (0.6, 4)) if quick else ((1.5, 10), (0.7, 5), (0.3, 2))
    pr = bpy.data.objects["Print"]
    out = {}
    if state == "appareil":
        A = _cam_anchor(C["cam"])
        pr.location = (0, -500, 0)
        out["R"] = optimize_hand(sc, "R", A, GUESS["R_cam"], GRIP_R, CAM_BOXES, ("Index", "Middle", "Ring", "Pinky", "Thumb"), wt={"Index": 4.0}, steps=steps)
        out["L"] = optimize_hand(sc, "L", A, GUESS["L_cam"], GRIP_L, CAM_BOXES, ("Index", "Middle", "Ring", "Pinky", "Thumb"), steps=steps)
    else:
        A = _cam_anchor(C["cam_photo"])
        out["R"] = optimize_hand(sc, "R", A, GUESS["R_cam"], GRIP_R, CAM_BOXES, ("Index", "Middle", "Ring", "Pinky", "Thumb"), wt={"Index": 4.0}, steps=steps)
        P = rbx_cf(*C["photo"])
        pr.matrix_world = P @ Matrix.Diagonal((PW, 0.02, PH, 1))
        box = [((-PW / 2, -0.06, -PH / 2), (PW / 2, 0.06, PH / 2))]
        out["L"] = optimize_hand(sc, "L", P, GUESS["L_photo"], PINCH_L, box, ("Index", "Middle", "Thumb"),
                                 fixed_curl={"Ring": CURL["Ring"], "Pinky": CURL["Pinky"]}, wt={"Thumb": 3.0, "Index": 2.0}, steps=steps)
    RESULTS[(key, state)] = out
    return {s: {"contacts_cm": r["errs"], "bras": arm_report(r["arm"])} for s, r in out.items()}


def apply_state(sc, key, state):
    """Ré-applique un état déjà résolu (sans ré-optimiser)."""
    C = COMPOSITIONS[key]
    out = RESULTS[(key, state)]
    A = _cam_anchor(C["cam"] if state == "appareil" else C["cam_photo"])
    pr = bpy.data.objects["Print"]
    if state == "appareil":
        pr.location = (0, -500, 0)
        anchors = {"R": A, "L": A}
        pts = {"R": GRIP_R, "L": GRIP_L}
    else:
        P = rbx_cf(*C["photo"])
        pr.matrix_world = P @ Matrix.Diagonal((PW, 0.02, PH, 1))
        anchors = {"R": A, "L": P}
        pts = {"R": GRIP_R, "L": PINCH_L}
    for side in ("R", "L"):
        rig = bpy.data.objects["Hand" + side + "_Rig"]
        unmute_ik(rig)
        H = anchors[side] @ out[side]["H_local"]
        _targets(side, anchors[side], pts[side])
        set_hand(side, H)
        if state == "tirage" and side == "L":
            _finger_solver(sc, side, ("Index", "Middle", "Thumb"), {"Ring": CURL["Ring"], "Pinky": CURL["Pinky"]})()
        else:
            _finger_solver(sc, side, ("Index", "Middle", "Ring", "Pinky", "Thumb"))()
        set_hand(side, H, solve_arm(side, H))
    return out


def render_state(sc, key, state, ext_eye=(78, 70, 34), ext_target=(2, 18, -22)):
    import os
    os.makedirs(OUT, exist_ok=True)
    out = apply_state(sc, key, state)
    hide_body(sc)
    sc.camera = bpy.data.objects["FPSCam"]
    fps = render_fps(sc, OUT + "\%s_%s_fps.png" % (key, state))
    draw_body(sc, {s: r["arm"] for s, r in out.items()})
    ext = render_outside(sc, OUT + "\%s_%s_ext.png" % (key, state), ext_eye, ext_target, lens=30)
    side_v = render_outside(sc, OUT + "\%s_%s_profil.png" % (key, state), (95, -6, -6), (0, 14, -18), lens=30)
    hide_body(sc)
    return fps, ext, side_v
