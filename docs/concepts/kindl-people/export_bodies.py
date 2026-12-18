# Throwaway concept helper: exports Blender's Human Base Meshes (CC0) as arms-down GLBs for the
# three.js concept page of Kerzental's people. COLOR_0.r = arm weight (garments in the page skip arms).
#   blender -b --factory-startup --disable-autoexec --python export_bodies.py -- <bundle.blend> <out dir>
import bpy, bmesh, math, sys, os, json
from mathutils import Vector, Matrix

ARGS = sys.argv[sys.argv.index("--") + 1:]
BUNDLE, OUT = ARGS[0], ARGS[1]
os.makedirs(OUT, exist_ok=True)
H = 1.745
TRIS = 52000

for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)
SRC = {"f": "GEO-body_female_realistic", "m": "GEO-body_male_realistic"}
with bpy.data.libraries.load(BUNDLE, link=False) as (src, dst):
    dst.objects = [n for k in SRC.values() for n in (k, k + ".eye.L", k + ".eye.R")]
for o in dst.objects:
    bpy.context.scene.collection.objects.link(o)


def smoothstep(a, b, x):
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def baked_mesh(o, level=None):
    if level is not None:
        for m in o.modifiers:
            if m.type == "MULTIRES":
                m.levels = level
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(o.evaluated_get(dg))
    me.transform(o.matrix_world)
    return me


def base_for(sex):
    name = SRC[sex]
    me = baked_mesh(bpy.data.objects[name], 2)
    eyes = [baked_mesh(bpy.data.objects[name + e]) for e in (".eye.L", ".eye.R")]
    zs = [v.co.z for v in me.vertices]
    xs = [v.co.x for v in me.vertices]
    k = H / (max(zs) - min(zs))
    T = Matrix.Diagonal((k, k, k, 1)) @ Matrix.Translation((-(min(xs) + max(xs)) / 2, 0, -min(zs)))
    for m in [me] + eyes:
        m.transform(T)
    return me, eyes


def pose_arms_down(me, down_deg):
    co = [v.co.copy() for v in me.vertices]
    w_all = [0.0] * len(co)
    for s in (-1, 1):
        side = [p for p in co if 0.05 < s * p.x < 0.6]
        armpit = None
        z = 0.80 * H
        while z > 0.6 * H and armpit is None:
            xs = sorted(s * p.x for p in side if abs(p.z - z) < 0.003)
            gaps = [(xs[i + 1] - xs[i], xs[i], xs[i + 1]) for i in range(len(xs) - 1)]
            big = [g for g in gaps if g[0] > 0.012]
            if big:
                g = min(big, key=lambda g: g[1])
                ys = [p.y for p in side if abs(p.z - z) < 0.003 and g[1] - 0.02 < s * p.x < g[2] + 0.02]
                armpit = Vector((s * (g[1] + g[2]) / 2, sum(ys) / len(ys), z))
            z -= 0.004
        hand = [p for p in co if s * p.x > 0.36 and p.z > 0.6]
        tip = sum(hand, Vector()) / len(hand)
        pivot = Vector((armpit.x + s * 0.012, armpit.y, armpit.z + 0.055))
        d = (tip - pivot).normalized()
        target = Vector((s * math.sin(math.radians(down_deg)), 0.03, -math.cos(math.radians(down_deg)))).normalized()
        axis = d.cross(target).normalized()
        ang = d.angle(target)
        n = Vector((s * 0.92, 0, 0.38)).normalized()
        for i, p in enumerate(co):
            if s * p.x <= 0:
                continue
            w = smoothstep(-0.012, 0.03, (p - armpit).dot(n)) * smoothstep(-0.06, 0.0, (p - pivot).dot(d))
            if w <= 0:
                continue
            me.vertices[i].co = pivot + Matrix.Rotation(ang * w, 3, axis) @ (p - pivot)
            w_all[i] = w
    me.update()
    return w_all


def to_child(me, eyes):
    """An adult body reshaped as a child of about 1.27 m: body shrunk, head kept larger."""
    neck = max(v.co.z for v in me.vertices) - 0.27
    np_ = Vector((0, 0.0, neck))
    def f(p):
        b = Vector((p.x * 0.70, p.y * 0.72, p.z * 0.69))
        hd = Vector((0, 0, neck * 0.69)) + (p - np_) * 0.90
        t = smoothstep(neck - 0.04, neck + 0.04, p.z)
        return b.lerp(hd, t)
    for m in [me] + eyes:
        for v in m.vertices:
            v.co = f(v.co)
        m.update()


def bump(c, h, x):
    """1 at c, falling smoothly to 0 at c +- h."""
    t = abs(x - c) / h
    return 0.0 if t >= 1 else (1 - t * t) ** 2


def feminize(me, eyes):
    """Softens the female base's face: a shorter lower face, a narrower jaw and smaller chin, a finer
    nose, fuller lips, a softer brow and a little cheek. Front is -y; heights are from the eyes."""
    centres = [sum((v.co for v in em.vertices), Vector()) / len(em.vertices) for em in eyes]
    ec = (centres[0] + centres[1]) / 2
    for em, c in zip(eyes, centres):  # slightly larger eyes
        for v in em.vertices:
            v.co = c + (v.co - c) * 1.04
        em.update()
    for v in me.vertices:  # open the lids a little round each eye
        for c in centres:
            dx, dz = v.co.x - c.x, v.co.z - c.z
            d = math.hypot(dx, dz)
            if d < 1e-6 or d > 0.024 or -v.co.y < -c.y - 0.012:
                continue
            k = 0.0013 * bump(0.011, 0.011, d) / d
            v.co.x += dx * k
            v.co.z += dz * k
    for v in me.vertices:
        x, f, u = v.co.x, -v.co.y, v.co.z - ec.z
        ax = abs(x)
        if ax > 0.12 or u > 0.08 or u < -0.2:
            continue
        dx = dy = df = 0.0
        # shorter lower face: below the nose's base everything rises, fading out down the neck
        if u < -0.04:
            d = (u + 0.04) * -0.12 if u > -0.13 else 0.0108 * (1 - smoothstep(-0.13, -0.18, u))
            dy += d * (1 - smoothstep(0.075, 0.11, ax))
        # narrower jaw and chin, on the face side of the head only
        wj = bump(-0.095, 0.055, u) * smoothstep(-0.04, 0.03, f) * smoothstep(0.008, 0.035, ax)
        dx -= x * 0.13 * wj
        # a smaller chin: less forward, a touch narrower at the point
        wc = bump(-0.115, 0.03, u) * smoothstep(0.12, 0.14, f) * (1 - smoothstep(0.02, 0.04, ax))
        df -= 0.003 * wc
        # a finer nose, slightly upturned
        wn = bump(-0.025, 0.03, u) * smoothstep(0.15, 0.165, f) * (1 - smoothstep(0.015, 0.03, ax))
        dx -= x * 0.12 * wn
        df -= 0.0018 * wn
        dy += 0.0015 * wn * smoothstep(-0.02, -0.04, u)
        # fuller lips
        wl = bump(-0.068, 0.02, u) * smoothstep(0.148, 0.158, f) * (1 - smoothstep(0.02, 0.03, ax))
        df += 0.0016 * wl
        dy += (u + 0.068) * 0.2 * bump(-0.068, 0.017, u) * smoothstep(0.145, 0.155, f) * (1 - smoothstep(0.022, 0.032, ax))
        # a softer brow ridge
        wb = bump(0.03, 0.018, u) * smoothstep(0.12, 0.135, f) * bump(0.03, 0.03, ax)
        df -= 0.0018 * wb
        # a little cheek, high on the face
        wk = bump(-0.022, 0.022, u) * bump(0.05, 0.022, ax) * smoothstep(0.08, 0.11, f)
        dx += math.copysign(0.0016, x) * wk
        df += 0.0012 * wk
        v.co.x += dx
        v.co.y -= df
        v.co.z += dy
    me.update()


def flatten_chest(me):
    """A child's chest from the female base: anything in front of the ribcage goes back to it."""
    zs = [v.co.z for v in me.vertices]
    top = max(zs)
    z0, z1 = 0.64 * top, 0.80 * top
    bins = {}
    for v in me.vertices:
        if z0 - 0.02 < v.co.z < z1 + 0.02 and abs(v.co.x) < 0.012:
            b = round(v.co.z / 0.01)
            bins[b] = min(bins.get(b, 9), v.co.y)
    for v in me.vertices:
        if not (z0 < v.co.z < z1) or abs(v.co.x) > 0.17:
            continue
        b = round(v.co.z / 0.01)
        if b not in bins:
            continue
        w = smoothstep(z0, z0 + 0.05, v.co.z) * (1 - smoothstep(z1 - 0.05, z1, v.co.z))
        rib = bins[b] + 2.2 * v.co.x * v.co.x + 0.004
        if v.co.y < rib:
            v.co.y = v.co.y + (rib - v.co.y) * w
    me.update()


def export(tag, sex, arms, child=False, slim=0.97):
    me, eyes = base_for(sex)
    w = pose_arms_down(me, arms)
    for m in [me] + eyes:
        for v in m.vertices:
            v.co.x *= slim
            v.co.y *= slim
        m.update()
    if sex == "f":
        feminize(me, eyes)
    if child:
        flatten_chest(me)
        to_child(me, eyes)
    ca = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    for i, v in enumerate(me.vertices):
        ca.data[i].color = (w[i], 0, 0, 1)
    for p in me.polygons:
        p.use_smooth = True
    for o in list(bpy.context.scene.collection.objects):
        o.select_set(False)
    body = bpy.data.objects.new("body", me)
    bpy.context.scene.collection.objects.link(body)
    d = body.modifiers.new("d", "DECIMATE")
    d.ratio = TRIS / (len(me.polygons) * 2)
    objs = [body]
    for i, em in enumerate(eyes):
        for p in em.polygons:
            p.use_smooth = True
        eo = bpy.data.objects.new("eye%d" % i, em)
        bpy.context.scene.collection.objects.link(eo)
        objs.append(eo)
    for o in bpy.context.scene.objects:
        o.select_set(o in objs)
    bpy.context.view_layer.objects.active = body
    # landmarks for the page (y is front-negative in Blender; glTF turns it to +z front)
    co = [v.co for v in me.vertices]
    top = max(p.z for p in co)
    crotch = None
    z = 0.6 * top
    while z > 0.3 * top:
        if not any(abs(p.x) < 0.01 and abs(p.z - z) < 0.004 and w[i] < 0.2 for i, p in enumerate(co)):
            crotch = z
            break
        z -= 0.003
    ec = [sum((v.co for v in em.vertices), Vector()) / len(em.vertices) for em in eyes]
    lm = {"top": round(top, 4), "crotch": round(crotch or 0, 4),
          "eyes": [[round(c.x, 4), round(c.z, 4), round(-c.y, 4)] for c in ec]}
    path = os.path.join(OUT, tag + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_apply=True,
                              export_attributes=True, export_vertex_color="ACTIVE",
                              export_materials="NONE", export_yup=True)
    for o in objs:
        bpy.data.objects.remove(o)
    print("LANDMARK", tag, json.dumps(lm))
    return lm


lms = {"f": export("f", "f", 9.0), "m": export("m", "m", 12.0), "k": export("k", "f", 9.0, child=True)}
with open(os.path.join(OUT, "landmarks.json"), "w") as fh:
    json.dump(lms, fh)
