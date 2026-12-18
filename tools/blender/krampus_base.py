# The Krampus stalker: a rigged Blender model made entirely in code (nothing downloaded), with its
# motions baked as clips. Look B, "Folk tale", of the owner's concept (docs/concepts/krampus):
# gaunt and tall, ram horns, a goat's long head, long arms ending in claws, reverse-knee legs
# ending in hooves, a ragged fur loincloth and a belt of bells, in thousands of small fur tufts.
#
# One mesh, two materials: the body's UVs point at the texels of a 16 x 1 palette (SLOTS), as the
# Wadees' do, so the game colours it from KrampusPalette; the eyes are their own emissive material.
# The skeleton is the creature's own (Root, Hips, Spine ... Thigh, Shin, Meta, Hoof, bells,
# flaps). Every bone's X axis is the body's side to side axis at rest, so a turn about X is a pitch.
# Clips are baked at FPS: Idle, Prowl, Run, Lunge, Roar, Hit, Death, Claw.
#
#   blender -b --factory-startup --disable-autoexec --python krampus_base.py -- <out dir> [render]
#
# Writes <out dir>/krampus_stalker.glb (and, with `render`, test sheets as PNGs).
import bpy, bmesh, math, sys, os, random
from collections import defaultdict
from mathutils import Vector, Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from wkit import srgb, tube, ellipsoid  # noqa

ARGS = sys.argv[sys.argv.index("--") + 1:]
OUT = ARGS[0]
RENDER = "render" in ARGS
os.makedirs(OUT, exist_ok=True)
FPS = 30
RNG = random.Random(11)
for o_ in list(bpy.data.objects):
    bpy.data.objects.remove(o_)
sc = bpy.context.scene
sc.render.fps = FPS

# ------------------------------------------------------------------ the palette
# Slot order is the game's (KrampusPalette). Colours here only make the Blender test renders look
# right; the game paints from its own palette class.
SLOTS = ["fur_root", "fur_tip", "core", "skin", "horn_base", "horn", "horn_tip", "claw", "tooth",
         "rope", "brass", "hoof", "pupil", "nose", "spare1", "spare2"]
SLOT_HEX = {"fur_root": "#1b1e2b", "fur_tip": "#58648a", "core": "#10121b", "skin": "#2b2623",
            "horn_base": "#3b332c", "horn": "#b3a68e", "horn_tip": "#cfc4ac", "claw": "#3a342d",
            "tooth": "#c8bfa6", "rope": "#5a4a35", "brass": "#b98a3a", "hoof": "#2a2420",
            "pupil": "#1a0d02", "nose": "#10121b", "spare1": "#1b1e2b", "spare2": "#1b1e2b"}
NS = len(SLOTS)


def slot_u(name, frac=0.0):
    """The U of a slot's texel; `frac` runs on toward the next slot (a gradient)."""
    return (SLOTS.index(name) + 0.5 + frac) / NS


# ------------------------------------------------------------------ the body's numbers (metres)
GW = 1.35          # torso width factor (the owner: bulkier; was 1.0)
LW = 1.5           # limb width factor (was 1.0)
HUNCH = 0.36
HS = 1.4           # the head is drawn this much bigger than its base measure
LG = dict(th=0.62, sh=0.60, me=0.42)
R_TH, R_SH, R_ME = -0.55, 0.80, -0.26     # rest pitch of the leg bones, from the vertical, + is back
HOOF_H = 0.09
DROP_REST = LG["th"] * math.cos(R_TH) + LG["sh"] * math.cos(R_SH) + LG["me"] * math.cos(R_ME)
HIP_Z = DROP_REST + HOOF_H
UA, FA, HAND = 0.68, 0.80, 0.35
ARM_ROLL = (0.30, 0.42, 0.42)             # how far out each arm bone leans, rad
ARM_PITCH = (-0.10, -0.42, -0.54)


def down(p, length, a):
    """p moved `length` along a bone pitched back by `a` from straight down."""
    return p + Vector((0, math.sin(a) * length, -math.cos(a) * length))


def upward(p, length, a):
    """p moved `length` along a bone pitched forward by `a` from straight up."""
    return p + Vector((0, -math.sin(a) * length, math.cos(a) * length))


def rx(a):
    return Matrix.Rotation(a, 3, "X")


# joints
J = {}
J["hips"] = Vector((0, 0, HIP_Z + 0.02))
J["spine"] = J["hips"] + Vector((0, 0, 0.12))
A1 = HUNCH
A2 = HUNCH * 1.4
A3 = A2 + 0.45 + HUNCH * 0.5
HEAD_ABS = 0.12
J["chest"] = upward(J["spine"], 0.52, A1)
J["neck"] = upward(J["chest"], 0.38, A2) + rx(A2) @ Vector((0, -0.06, 0))
J["head"] = upward(J["neck"], 0.30, A3)


def head_pt(x, y, z):
    """A point of the head, given as (side, up, forward) in the head's own measure."""
    return J["head"] + rx(HEAD_ABS) @ (Vector((x, -z, y)) * HS)


def chest_pt(x, y, z):
    return J["chest"] + rx(A2) @ Vector((x, -z, y))


def spine_pt(x, y, z):
    return J["spine"] + rx(A1) @ Vector((x, -z, y))


SIDES = (("L", 1), ("R", -1))
for sd, sx in SIDES:
    hip = J["hips"] + Vector((sx * 0.14 * GW, 0, -0.02))
    knee = down(hip, LG["th"], R_TH)
    hock = down(knee, LG["sh"], R_SH)
    ankle = down(hock, LG["me"], R_ME)
    toe = ankle + Vector((0, -0.17, -0.02))
    J["hip" + sd], J["knee" + sd], J["hock" + sd], J["ankle" + sd], J["toe" + sd] = hip, knee, hock, ankle, toe
    sh_j = chest_pt(sx * (0.33 * GW + 0.04), 0.33, 0)
    J["sh" + sd] = sh_j
    roll = lambda v, r: Matrix.Rotation(-sx * r, 3, "Y") @ v
    d1 = roll(down(Vector(), UA, ARM_PITCH[0]), ARM_ROLL[0])
    J["el" + sd] = sh_j + d1
    d2 = roll(down(Vector(), FA, ARM_PITCH[1]), ARM_ROLL[1])
    J["wr" + sd] = J["el" + sd] + d2
    d3 = roll(down(Vector(), HAND, ARM_PITCH[2]), ARM_ROLL[2])
    J["tip" + sd] = J["wr" + sd] + d3
    assert d1.x * sx > 0 and d2.x * sx > 0, "arms must lean out"

NBELLS, NFLAPS = 4, 5
BELT_R = 0.205 * GW + 0.02
bell_at, flap_at, flap_len = [], [], []
for i in range(NBELLS):
    ang = (i / NBELLS) * math.pi * 1.5 + math.pi * 0.25 * 1.0 - 0.0
    bell_at.append(J["hips"] + Vector((math.sin(ang) * (BELT_R + 0.01) * (1 if i % 2 else -1) * 0.9,
                                       -math.cos(ang) * (BELT_R + 0.01), -0.05)))
for i in range(NFLAPS):
    ang = (i / (NFLAPS - 1) - 0.5) * 1.7
    flap_at.append(J["hips"] + Vector((math.sin(ang) * 0.2 * GW, -(math.cos(ang) * 0.2 * GW - 0.01), -0.05)))
    flap_len.append(0.26 + RNG.random() * 0.18)

# ------------------------------------------------------------------ bones
BONES = []     # (name, parent, head, tail, xaxis)


def bone(name, parent, head, tail, xaxis=(1, 0, 0)):
    BONES.append((name, parent, Vector(head), Vector(tail), Vector(xaxis)))


bone("Root", None, (0, 0, 0), (0, 0, 0.2))
bone("Hips", "Root", J["hips"], J["spine"])
bone("Spine", "Hips", J["spine"], J["chest"])
bone("Chest", "Spine", J["chest"], J["neck"])
bone("Neck", "Chest", J["neck"], J["head"])
head_up = rx(HEAD_ABS) @ Vector((0, 0, 0.3 * HS))
bone("Head", "Neck", J["head"], J["head"] + head_up)
bone("Jaw", "Head", head_pt(0, -0.062, 0.06), head_pt(0, -0.03, 0.42))
for sd, sx in SIDES:
    d = Vector((sx * 0.949, -(-0.108), 0.296))      # outward, back and up (head's own measure)
    base = head_pt(sx * 0.10, 0.06, -0.045)
    tipv = head_pt(sx * 0.10 + sx * 0.949 * 0.21, 0.06 + 0.296 * 0.21, -0.045 - 0.108 * 0.21)
    bone("Ear" + sd, "Head", base, tipv)
    rl = lambda v, r, sx=sx: Matrix.Rotation(-sx * r, 3, "Y") @ v
    bone("UpperArm" + sd, "Chest", J["sh" + sd], J["el" + sd], rl(Vector((1, 0, 0)), ARM_ROLL[0]))
    bone("Forearm" + sd, "UpperArm" + sd, J["el" + sd], J["wr" + sd], rl(Vector((1, 0, 0)), ARM_ROLL[1]))
    bone("Hand" + sd, "Forearm" + sd, J["wr" + sd], J["tip" + sd], rl(Vector((1, 0, 0)), ARM_ROLL[2]))
    bone("Thigh" + sd, "Hips", J["hip" + sd], J["knee" + sd])
    bone("Shin" + sd, "Thigh" + sd, J["knee" + sd], J["hock" + sd])
    bone("Meta" + sd, "Shin" + sd, J["hock" + sd], J["ankle" + sd])
    bone("Hoof" + sd, "Meta" + sd, J["ankle" + sd], J["toe" + sd])
for i in range(NBELLS):
    bone("Bell%d" % i, "Hips", bell_at[i], bell_at[i] + Vector((0, 0, -0.1)))
for i in range(NFLAPS):
    bone("Flap%d" % i, "Hips", flap_at[i], flap_at[i] + Vector((0, 0, -flap_len[i])))
BIDX = {b[0]: i for i, b in enumerate(BONES)}
PARENT = {b[0]: b[1] for b in BONES}
DOWNWARD = {n for n in BIDX if any(n.startswith(p) for p in ("UpperArm", "Forearm", "Hand", "Thigh", "Shin", "Meta",
                                                                  "Bell", "Flap"))}

# ------------------------------------------------------------------ weights along a chain


def smooth(x):
    x = max(0.0, min(1.0, x))
    return x * x * (3 - 2 * x)


class Chain:
    """Smooth weights for a point near a polyline of joints: bone k covers joint k to k + 1, and
    neighbours blend across a window `win` wide round each joint."""

    def __init__(self, pts, names, win=0.14):
        self.pts, self.names, self.win = pts, names, win
        self.cum = [0.0]
        for a, b in zip(pts[:-1], pts[1:]):
            self.cum.append(self.cum[-1] + (b - a).length)

    def at(self, p):
        best = None
        for i in range(len(self.pts) - 1):
            a, b = self.pts[i], self.pts[i + 1]
            ab = b - a
            t = max(0.0, min(1.0, (p - a).dot(ab) / ab.length_squared))
            d = (p - (a + ab * t)).length
            if best is None or d < best[0]:
                best = (d, i, t)
        _, i, t = best
        s = self.cum[i] + t * (self.cum[i + 1] - self.cum[i])
        h = self.win / 2
        w = {}
        last = len(self.names) - 1
        for k, name in enumerate(self.names):
            lo, hi = self.cum[k], self.cum[k + 1]
            v = 1.0
            if k > 0:
                v *= smooth((s - (lo - h)) / (2 * h))
            if k < last:
                v *= 1.0 - smooth((s - (hi - h)) / (2 * h))
            if v > 1e-3:
                w[name] = v
        tot = sum(w.values()) or 1.0
        return {n: x / tot for n, x in w.items()}


head_top = J["head"] + head_up
TORSO = Chain([J["hips"] - Vector((0, 0, 0.1)), J["spine"], J["chest"], J["neck"], J["head"], head_top],
              ["Hips", "Spine", "Chest", "Neck", "Head"], 0.16)
LEG = {}
ARM = {}
for sd, sx in SIDES:
    LEG[sd] = Chain([J["hips"], J["hip" + sd], J["knee" + sd], J["hock" + sd], J["ankle" + sd], J["toe" + sd]],
                    ["Hips", "Thigh" + sd, "Shin" + sd, "Meta" + sd, "Hoof" + sd], 0.12)
    ARM[sd] = Chain([J["chest"] + (J["sh" + sd] - J["chest"]) * 0.2, J["sh" + sd], J["el" + sd], J["wr" + sd],
                     J["tip" + sd]], ["Chest", "UpperArm" + sd, "Forearm" + sd, "Hand" + sd], 0.12)


def only(name):
    return lambda p: {name: 1.0}


# ------------------------------------------------------------------ the mesh builder
bm = bmesh.new()
DEF = bm.verts.layers.deform.verify()
ULAY = bm.verts.layers.float.new("u")
MIX = {"n": 0}


class Mark:
    """Remembers which vertices and faces exist now, so `done` can paint exactly the new ones. (Not
    by index: bmesh's sphere builder frees vertices, and later new vertices fill those holes.)"""

    def __init__(self):
        self.before_v = set(bm.verts)
        self.before_f = set(bm.faces)

    def done(self, slot, weights, smooth_faces=True, material=0, frac=0.0):
        new = [v for v in bm.verts if v not in self.before_v]
        for v in new:
            v[DEF].clear()
            for name, w in weights(v.co).items():
                v[DEF][BIDX[name]] = w
            v[ULAY] = slot_u(slot, frac)
        for f in bm.faces:
            if f not in self.before_f:
                f.smooth = smooth_faces
                f.material_index = material
        return new


def part(fn, slot, weights, smooth_faces=True, material=0):
    m = Mark()
    out = fn()
    return m.done(slot, weights, smooth_faces, material), out


def ring_polyline(pts, radii, per=3):
    """Rings along a polyline of joints with a radius at each, `per` rings per segment."""
    rings = []
    for k in range(len(pts) - 1):
        for j in range(per):
            t = j / per
            rings.append((pts[k].lerp(pts[k + 1], t), radii[k] + (radii[k + 1] - radii[k]) * t,
                          radii[k] + (radii[k + 1] - radii[k]) * t))
    rings.append((pts[-1], radii[-1], radii[-1]))
    return rings


SEGS = 10


# ---- fur
FUR = dict(dens=420.0, tl=0.2, tw=0.024, sides=4, droop=0.2, out=0.5)


def tuft(base, out, lm, weights, opts=None, grav=Vector((0, 0, -1))):
    o = dict(FUR)
    if opts:
        o.update(opts)
    D = (out * o["out"] + grav + Vector(((RNG.random() - .5) * .5, (RNG.random() - .5) * .5, (RNG.random() - .5) * .3)))
    D.normalize()
    length = o["tl"] * lm * (0.65 + RNG.random() * 0.7)
    w = o["tw"] * (0.75 + RNG.random() * 0.5) * math.sqrt(lm)
    ax = Vector((1, 0, 0)) if abs(D.x) < 0.9 else Vector((0, 1, 0))
    U = D.cross(ax).normalized()
    W = D.cross(U).normalized()
    n = o["sides"]
    ring = [bm.verts.new(base + (U * math.cos(2 * math.pi * i / n) + W * math.sin(2 * math.pi * i / n)) * w)
            for i in range(n)]
    tip = bm.verts.new(base + D * length + Vector((0, 0, -o["droop"] * length)))
    k = RNG.random()
    wts = weights(base)
    if not wts:
        import traceback; print("KDEBUG empty weights", base, traceback.extract_stack()[-3].lineno)
    for v in ring:
        v[ULAY] = slot_u("fur_root", RNG.random() * 0.25)
        v[DEF].clear()
        for name, x in wts.items():
            v[DEF][BIDX[name]] = x
    tip[ULAY] = slot_u("fur_root", k ** 1.6)
    tip[DEF].clear()
    for name, x in wts.items():
        tip[DEF][BIDX[name]] = x
    for i in range(n):
        f = bm.faces.new((ring[i], ring[(i + 1) % n], tip))
        f.smooth = False


def fur_tube(rings, weights, dens=None, lenmul=1.0, taper=0.0, opts=None):
    segs = []
    tot = 0.0
    for i in range(len(rings) - 1):
        a, b = rings[i], rings[i + 1]
        ln = (Vector(b[0]) - Vector(a[0])).length
        area = 2 * math.pi * (a[1] + b[1]) / 2 * ln
        segs.append(area)
        tot += area
    n = int(round((dens or FUR["dens"]) * tot))
    for _ in range(n):
        r = RNG.random() * tot
        i = 0
        while i < len(segs) - 1 and r > segs[i]:
            r -= segs[i]
            i += 1
        t = RNG.random()
        a, b = rings[i], rings[i + 1]
        c = Vector(a[0]).lerp(Vector(b[0]), t)
        rx_, ry_ = a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t
        T = Vector(b[0]) - Vector(a[0])
        side = T.cross(Vector((1, 0, 0)) if abs(T.normalized().x) < 0.9 else Vector((0, 1, 0))).normalized()
        front = T.cross(side).normalized()
        ang = RNG.random() * 2 * math.pi
        out = side * math.cos(ang) + front * math.sin(ang)
        tuft(c + out * rx_, out, lenmul * (1 + taper * (i + t) / max(1, len(segs))), weights, opts)


def fur_ellipsoid(c, r, rot, weights, dens=None, lenmul=1.0, flt=None, opts=None, lenfn=None, share=1.0):
    ap = 4 * math.pi * (((r[0] * r[1]) ** 1.6 + (r[0] * r[2]) ** 1.6 + (r[1] * r[2]) ** 1.6) / 3) ** (1 / 1.6)
    n = int(round((dens or FUR["dens"]) * ap * share))
    for _ in range(n):
        u = RNG.random() * 2 - 1
        t = RNG.random() * 2 * math.pi
        s = math.sqrt(1 - u * u)
        nv = Vector((s * math.cos(t), s * math.sin(t), u))            # a unit direction in the ellipsoid's frame
        if flt and not flt(nv):
            continue
        local = Vector((nv.x * r[0], nv.y * r[1], nv.z * r[2]))
        base = c + rot @ local
        out = (rot @ nv).normalized()
        tuft(base, out, lenmul * (lenfn(nv) if lenfn else 1.0), weights, opts)


# ------------------------------------------------------------------ parts
core_w = {}

# torso
pelvis_rot = Matrix.Identity(3)
part(lambda: ellipsoid(bm, J["hips"] + Vector((0, 0, 0.02)), (0.2 * GW, 0.17 * GW, 0.15), 14, 9), "core", TORSO.at)
fur_ellipsoid(J["hips"] + Vector((0, 0, 0.02)), (0.2 * GW, 0.17 * GW, 0.15), pelvis_rot, TORSO.at, lenmul=1.15)
chest_rot = rx(A2)
rib_c = chest_pt(0, 0.17, 0)
rib_r = (0.29 * GW, 0.21 * GW, 0.37)
part(lambda: ellipsoid(bm, rib_c, rib_r, 16, 10, chest_rot), "core", TORSO.at)
fur_ellipsoid(rib_c, rib_r, chest_rot, TORSO.at, lenmul=1.25,
              lenfn=lambda nv: 1 + max(0, -nv.y) * 0.9 + max(0, nv.z) * 0.5)
# the belly: a gaunt waist joining the pelvis to the ribs (the owner: the middle was empty and
# the top half floated), a tube along hips, spine and chest, wider at the ribs and the hips
belly = [(J["hips"] + Vector((0, 0, 0.02)), 0.19 * GW, 0.16 * GW),
         (J["spine"], 0.155 * GW, 0.135 * GW),
         (J["spine"].lerp(J["chest"], 0.6), 0.17 * GW, 0.14 * GW),
         (rib_c, 0.23 * GW, 0.17 * GW)]
part(lambda: tube(bm, belly, SEGS), "core", TORSO.at)
fur_tube(belly, TORSO.at, lenmul=1.3, dens=FUR["dens"] * 1.2)
# bony knobs down the back
for i in range(5):
    c = spine_pt(0, 0.05 + i * 0.09, -0.14 * GW)
    part(lambda c=c: ellipsoid(bm, c, (0.03, 0.03, 0.03), 6, 4), "skin", TORSO.at)
# neck
neck_rings = ring_polyline([J["neck"], J["head"]], [0.11 * GW, 0.085 * GW], 4)
part(lambda: tube(bm, neck_rings, SEGS), "core", TORSO.at)
fur_tube(neck_rings, TORSO.at, lenmul=1.6)

for sd, sx in SIDES:
    lw = LW
    # leg
    pts = [J["hip" + sd], J["knee" + sd], J["hock" + sd], J["ankle" + sd]]
    rad = [0.105 * lw, 0.065 * lw, 0.045 * lw, 0.035 * lw]
    rings = ring_polyline(pts, rad, 4)
    part(lambda rings=rings: tube(bm, rings, SEGS), "core", LEG[sd].at)
    part(lambda: ellipsoid(bm, J["hip" + sd], (0.08 * lw,) * 3, 8, 6), "core", LEG[sd].at)
    part(lambda: ellipsoid(bm, J["knee" + sd], (0.062 * lw,) * 3, 8, 6), "core", LEG[sd].at)
    fur_tube(rings, LEG[sd].at, lenmul=1.0)
    # hoof
    hf = J["ankle" + sd]
    def hoof(hf=hf):
        out = []
        for dx in (-0.032, 0.032):                          # a cloven hoof: two toes
            c = hf + Vector((dx, -0.07, -0.045))
            out += ellipsoid(bm, c, (0.032, 0.09, 0.045), 8, 6)
        return out
    part(hoof, "hoof", only("Hoof" + sd))
    # arm
    pts = [J["sh" + sd], J["el" + sd], J["wr" + sd]]
    rad = [0.07 * lw, 0.052 * lw, 0.038 * lw]
    rings = ring_polyline(pts, rad, 4)
    part(lambda rings=rings: tube(bm, rings, SEGS), "core", ARM[sd].at)
    part(lambda: ellipsoid(bm, J["sh" + sd], (0.1 * lw, 0.1 * lw, 0.09 * lw), 10, 7), "core", ARM[sd].at)
    part(lambda: ellipsoid(bm, J["el" + sd], (0.058 * lw,) * 3, 8, 6), "skin", ARM[sd].at)
    fur_tube(rings[:5], ARM[sd].at, lenmul=1.2, taper=0.4)          # upper arm
    fur_tube(rings[4:], ARM[sd].at, lenmul=0.9, taper=0.5, opts=dict(tl=0.15))   # forearm, shorter
    fur_ellipsoid(J["sh" + sd], (0.11 * lw, 0.11 * lw, 0.1 * lw), Matrix.Identity(3), ARM[sd].at, lenmul=1.4)
    # hand: a palm and long claws
    dh = (J["tip" + sd] - J["wr" + sd]).normalized()
    palm_c = J["wr" + sd] + dh * 0.07
    part(lambda: ellipsoid(bm, palm_c, (0.062 * LW ** 0.6, 0.05 * LW ** 0.6, 0.085 * LW ** 0.5), 8, 6, Matrix.Identity(3)), "skin", only("Hand" + sd))
    for k in range(4):
        off = Vector(((k - 1.5) * 0.032, 0, 0))
        base = J["wr" + sd] + dh * 0.12 + off
        clawdir = (dh + Vector((0, -0.18, 0))).normalized()
        def claw(base=base, clawdir=clawdir):
            return tube(bm, [(base, 0.0155, 0.0155), (base + clawdir * 0.12, 0.011, 0.011),
                             (base + clawdir * 0.25, 0.003, 0.003)], 4)
        part(claw, "claw", only("Hand" + sd))
    thb = J["wr" + sd] + dh * 0.08 + Vector((sx * 0.05, -0.02, 0))
    part(lambda: tube(bm, [(thb, 0.014, 0.014), (thb + (dh + Vector((sx * 0.4, -0.5, 0))).normalized() * 0.12, 0.004, 0.004)], 4),
         "claw", only("Hand" + sd))

# ------------------------------------------------------------------ head
HW = lambda p: {"Head": 1.0}
HJ = lambda p: {"Jaw": 1.0}


def hpt(x, y, z):
    return head_pt(x, y, z)


def hrot():
    return rx(HEAD_ABS)


hr = hrot()
# skull and snout
skull_c = hpt(0, 0, -0.005)
part(lambda: ellipsoid(bm, skull_c, (0.105 * HS, 0.14 * HS, 0.12 * HS), 14, 10, hr), "core", HW)
fur_ellipsoid(skull_c, (0.108 * HS, 0.142 * HS, 0.122 * HS), hr, HW, lenmul=1.5, opts=dict(tl=0.15),
              flt=lambda nv: nv.y < 0.35)
# muzzle (a cylinder along the head's forward axis, narrowing)
m_rings = [(hpt(0, -0.03, 0.05), 0.07 * HS, 0.07 * HS), (hpt(0, -0.03, 0.26), 0.05 * HS, 0.05 * HS),
           (hpt(0, -0.03, 0.47), 0.034 * HS, 0.034 * HS)]
part(lambda: tube(bm, m_rings, SEGS), "skin", HW)
fur_tube(m_rings, HW, dens=FUR["dens"] * 0.7, lenmul=0.45, opts=dict(tl=0.1, out=0.6, droop=0.1))
part(lambda: ellipsoid(bm, hpt(0, -0.025, 0.47), (0.045 * HS, 0.035 * HS, 0.045 * HS), 8, 6, hr), "nose", HW)
part(lambda: ellipsoid(bm, hpt(0, 0.068, 0.07), (0.12 * HS, 0.075 * HS, 0.034 * HS), 8, 6, hr), "core", HW)   # brow ridge
# jaw
j_rings = [(hpt(0, -0.062, 0.06), 0.052 * HS, 0.045 * HS), (hpt(0, -0.05, 0.25), 0.038 * HS, 0.034 * HS),
           (hpt(0, -0.045, 0.40), 0.024 * HS, 0.022 * HS)]
part(lambda: tube(bm, j_rings, SEGS), "skin", HJ)
# fangs (the upper pair on the head, the lower pair on the jaw)
for sd, sx in SIDES:
    a, b = hpt(sx * 0.03, -0.075, 0.43), hpt(sx * 0.03, -0.17, 0.43)
    part(lambda a=a, b=b: tube(bm, [(a, 0.012 * HS, 0.012 * HS), (b, 0.002, 0.002)], 4), "tooth", HW)
    a, b = hpt(sx * 0.028, -0.07, 0.37), hpt(sx * 0.028, 0.01, 0.37)
    part(lambda a=a, b=b: tube(bm, [(a, 0.011 * HS, 0.011 * HS), (b, 0.002, 0.002)], 4), "tooth", HJ)
# beard
m = Mark()
for _ in range(34):
    z = 0.06 + RNG.random() * 0.3
    x = (RNG.random() - .5) * 0.05
    tuft(hpt(x, -0.075, z), Vector((0, 0, -0.5)), 3.4, HJ, opts=dict(tl=0.1, tw=0.03, droop=0.1, out=0.2))
# ears
for sd, sx in SIDES:
    base = hpt(sx * 0.10, 0.06, -0.045)
    tipv = hpt(sx * (0.10 + 0.949 * 0.21), 0.06 + 0.296 * 0.21, -0.045 - 0.108 * 0.21)
    part(lambda base=base, tipv=tipv: tube(bm, [(base, 0.045 * HS, 0.03 * HS), (base.lerp(tipv, 0.6), 0.03 * HS, 0.02 * HS),
                                                   (tipv, 0.002, 0.002)], 5), "core", only("Ear" + sd))
# horns: a ram's, sweeping back and curling forward at the tip (concept hornGeo)
HORN_LEN, HORN_R0, HORN_CURL, HORN_SWEEP = 0.78, 0.05, 2.2, 0.55
pts = []
x = y = z = 0.0
psi = 0.3
N = 22
ds = HORN_LEN / N
for i in range(N + 1):
    t = i / N
    pts.append((x, y, z))
    psi = 0.3 + HORN_CURL * t ** 0.9
    x += math.cos(psi) * ds * 0.8
    y += math.sin(psi) * ds
    z += -HORN_SWEEP * ds * (1.4 * (1 - t * 1.55) + 0.25 * math.sin(t * 9))
for sd, sx in SIDES:
    rings = []
    for i, (hx, hy, hz) in enumerate(pts):
        t = i / N
        c = hpt(sx * (0.062 + hx), 0.095 + hy, -0.01 + hz)
        r = (HORN_R0 * (1 - t) ** 0.8 + 0.004) * (1 + 0.09 * math.sin(t * 46))
        rings.append((c, r * HS, r * HS))
    m = Mark()
    allr = tube(bm, rings, 9)
    bm.verts.ensure_lookup_table()
    verts = m.done("horn", HW)
    for i, ring in enumerate(allr):
        t = i / N
        fr = t / 0.2 * 0.0 if t >= 0.2 else None
        for v in ring:
            if t < 0.2:      # dark base
                v[ULAY] = slot_u("horn_base", (t / 0.2) * 1.0)
            else:
                v[ULAY] = slot_u("horn", (smooth((t - 0.7) / 0.3)) * 1.0)
# eyes: amber discs under the brow (their own material)
for sd, sx in SIDES:
    c = hpt(sx * 0.066, 0.03, 0.108)
    rot = hr @ Matrix.Rotation(-sx * 0.5, 3, "Z")
    m = Mark()
    ellipsoid(bm, c, (0.034 * HS, 0.014 * HS, 0.022 * HS), 10, 7, rot)
    m.done("pupil", HW, True, material=1)
    c2 = hpt(sx * 0.069, 0.03, 0.118)
    part(lambda c2=c2, rot=rot: ellipsoid(bm, c2, (0.0045 * HS, 0.004 * HS, 0.016 * HS), 5, 4, rot), "pupil", HW)

# ------------------------------------------------------------------ belt, bells and ragged flaps
belt = [((J["hips"] + Vector((BELT_R * math.cos(a), BELT_R * math.sin(a) * 0.95, -0.04))), 0.013, 0.013)
        for a in [2 * math.pi * k / 18 for k in range(18)]]
part(lambda: tube(bm, belt, 5, caps=False, loop=True), "rope", only("Hips"))
for i in range(NBELLS):
    at = bell_at[i]
    bn = "Bell%d" % i
    part(lambda at=at: tube(bm, [(at, 0.004, 0.004), (at + Vector((0, 0, -0.07)), 0.004, 0.004)], 3), "rope", only(bn))
    def bell(at=at):
        out = []
        prof = [(0.001, 0.0), (0.014, -0.004), (0.022, -0.03), (0.04, -0.075), (0.046, -0.082), (0.001, -0.082)]
        rings = [(at + Vector((0, 0, -0.065 + z * 1.0)), r, r) for r, z in prof]
        return tube(bm, rings, 8)
    part(bell, "brass", only(bn))
for i in range(NFLAPS):
    at, ln = flap_at[i], flap_len[i]
    fn = only("Flap%d" % i)
    rings = [(at, 0.075 * GW, 0.075 * GW), (at + Vector((0, 0, -ln)), 0.05 * GW, 0.05 * GW)]
    part(lambda rings=rings: tube(bm, rings, 8), "core", fn)
    fur_tube(rings, fn, dens=FUR["dens"] * 0.9, lenmul=1.5, opts=dict(tl=FUR["tl"] * 1.2, out=0.4))

# ------------------------------------------------------------------ to a mesh
# A few hundred vertices come out of the builders unpainted and unweighted: give each its
# nearest painted neighbour's weights and colour (found by a k-d tree).
from mathutils import kdtree
bm.verts.ensure_lookup_table()
_ok = [v for v in bm.verts if v[ULAY] >= 0.02 and len(v[DEF])]
_kd = kdtree.KDTree(len(_ok))
for i, v in enumerate(_ok):
    _kd.insert(v.co, i)
_kd.balance()
_fixed = 0
for v in bm.verts:
    if v[ULAY] < 0.02 or not len(v[DEF]):
        w = _ok[_kd.find(v.co)[1]]
        for k, x in w[DEF].items():
            v[DEF][k] = x
        v[ULAY] = w[ULAY]
        _fixed += 1
print("KRAMPUS repaired", _fixed, "unpainted vertices")
bmesh.ops.triangulate(bm, faces=bm.faces[:])
uvl = bm.loops.layers.uv.new("UVMap")
for f in bm.faces:
    for lp in f.loops:
        lp[uvl].uv = (lp.vert[ULAY], 0.5)

me = bpy.data.meshes.new("krampus_mesh")
bm.to_mesh(me)
tris = len(me.polygons)
bm.free()
body = bpy.data.objects.new("krampus_mesh", me)
sc.collection.objects.link(body)
for n, _, _, _, _ in BONES:
    body.vertex_groups.new(name=n)

image = bpy.data.images.new("krampus_palette", NS, 1, alpha=True)
px = []
for n in SLOTS:
    px += list(srgb(SLOT_HEX[n]))
image.pixels = px
image.pack()
pal = bpy.data.materials.new("krampus_palette")
pal.use_nodes = True
bsdf = pal.node_tree.nodes.get("Principled BSDF")
tex = pal.node_tree.nodes.new("ShaderNodeTexImage")
tex.image = image
tex.interpolation = "Linear"
pal.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
bsdf.inputs["Roughness"].default_value = 0.9
eye = bpy.data.materials.new("krampus_eye")
eye.use_nodes = True
eb = eye.node_tree.nodes.get("Principled BSDF")
eb.inputs["Base Color"].default_value = srgb("#ffb040")
for key in ("Emission Color", "Emission"):
    if key in eb.inputs:
        eb.inputs[key].default_value = srgb("#ffb040")
        break
if "Emission Strength" in eb.inputs:
    eb.inputs["Emission Strength"].default_value = 3.0
me.materials.append(pal)
me.materials.append(eye)
print("KRAMPUS mesh: %d triangles, %d vertices" % (tris, len(me.vertices)))
uvs = [l.uv[0] for l in me.uv_layers[0].data]
print("KRAMPUS u range %.3f .. %.3f" % (min(uvs), max(uvs)))
print("KRAMPUS zero-u loops", sum(1 for x in uvs if x < 0.02))

# ------------------------------------------------------------------ armature
ad = bpy.data.armatures.new("krampus")
arm = bpy.data.objects.new("krampus", ad)
sc.collection.objects.link(arm)
bpy.context.view_layer.objects.active = arm
bpy.ops.object.mode_set(mode="EDIT")
for name, parent, head, tail, xaxis in BONES:
    eb_ = ad.edit_bones.new(name)
    eb_.head, eb_.tail = head, tail
    d = (tail - head).normalized()
    eb_.align_roll(xaxis.cross(d))
    if parent:
        eb_.parent = ad.edit_bones[parent]
bpy.ops.object.mode_set(mode="OBJECT")
mod = body.modifiers.new("skeleton", "ARMATURE")
mod.object = arm
body.parent = arm
# check the roll: every bone's X axis should lean no more than its design says
for name, parent, head, tail, xaxis in BONES:
    bx = (ad.bones[name].matrix_local.to_3x3() @ Vector((1, 0, 0))).normalized()
    if bx.dot(xaxis.normalized()) < 0.99:
        print("KRAMPUS roll off", name, bx, xaxis)

# ------------------------------------------------------------------ motion
S1 = lambda u, k, ph=0.0: math.sin(2 * math.pi * (k * u + ph))
clamp = lambda v, a, b: max(a, min(b, v))
sstep = lambda a, b, x: smooth((x - a) / (b - a))


def leg_drop(dth, dsh, dme):
    return (LG["th"] * math.cos(R_TH + dth) + LG["sh"] * math.cos(R_SH + dth + dsh) +
            LG["me"] * math.cos(R_ME + dth + dsh + dme))


def make_pose(t, u, w=0.0, cr=0.0, spr=0.0, amp=1.0, lean=0.0, roar=0.0, hit=0.0, fall=0.0):
    """Per bone (pitch, twist, roll) in the JS concept's terms, plus the hips' lift and forward move."""
    P = defaultdict(lambda: [0.0, 0.0, 0.0])
    ph = 2 * math.pi * u
    idle_scan = S1(u, 1, 0.1)
    dsp = 0.18 * cr - 0.5 * spr + 0.07 * S1(u, 2) * (1 - w) + lean - 0.3 * hit + 0.5 * fall - 0.4 * roar * 0.0
    dch = 0.12 * cr - 0.2 * spr + 0.025 * S1(u, 5, 0.17) + lean * 0.4 - 0.15 * hit + 0.3 * fall + 0.3 * roar * -1
    P["Spine"] = [dsp, 0.1 * w * math.sin(ph), 0.05 * w * math.sin(ph)]
    P["Chest"] = [dch, -0.12 * w * math.sin(ph), 0.0]
    dnk = -0.35 * spr + 0.1 * cr - 0.5 * roar + 0.35 * hit + 0.1 * fall
    scan = 0.38 * idle_scan * (1 - w * 0.5) * (1 - cr) * (1 - spr) * (1 - roar) + 0.12 * S1(u, 3)
    P["Neck"] = [dnk, scan, 0.06 * S1(u, 1)]
    P["Head"] = [-(dsp + dch + dnk) + 0.25 * cr + 0.2 * roar * 0.0, 0.0, 0.0]
    P["Jaw"] = [0.06 + 0.04 * S1(u, 7) + 0.75 * spr + 0.11 * cr + 1.0 * roar + 0.5 * hit, 0.0, 0.0]
    P["EarL"][2] = -0.15 * max(0.0, S1(u, 1)) * S1(u, 13)
    P["EarR"][2] = 0.12 * max(0.0, S1(u, 1, 0.3)) * S1(u, 11)
    drops = []
    for i, sd in enumerate("LR"):
        a = ph + (math.pi if i else 0.0)
        swing = max(0.0, -math.cos(a))
        dth = w * 0.5 * amp * math.sin(a) - 0.5 * cr + 0.55 * spr
        dsh = w * 0.6 * amp * swing + 0.85 * cr - 0.6 * spr
        dme = -w * 0.25 * amp * swing - 0.35 * cr + 0.3 * spr
        P["Thigh" + sd][0] = dth
        P["Shin" + sd][0] = dsh
        P["Meta" + sd][0] = dme
        P["Hoof" + sd][0] = -(dth + dsh + dme) + w * 0.2 * swing
        drops.append(leg_drop(dth, dsh, dme))
    lift = max(drops) - DROP_REST + 0.22 * spr
    fwd = 0.55 * spr - 0.1 * cr
    for i, sd in enumerate("LR"):
        sx = 1 if sd == "L" else -1
        a = ph + (0.0 if i else math.pi)
        P["UpperArm" + sd][0] = (-(dsp + dch) + w * 0.32 * amp * math.sin(a) + 0.65 * cr - 2.3 * spr
                                 + 0.05 * S1(u, 1, i * 0.3) + 0.4 * roar - 0.3 * hit - 0.4 * fall)
        P["UpperArm" + sd][2] = -sx * (0.05 * S1(u, 2, i * 0.2) + 0.35 * roar + 0.5 * fall)
        P["Forearm" + sd][0] = -w * 0.18 * amp * max(0.0, math.sin(a + 1)) + 0.2 * cr - 0.5 * spr - 0.3 * roar
        P["Hand" + sd][0] = 0.1 * S1(u, 3, i * 0.31)
    for i in range(NBELLS):
        P["Bell%d" % i] = [0.1 * S1(u, 4, i * .13) + w * 0.55 * math.sin(2 * ph + i * 1.3) - 0.3 * spr,
                           0.0, -(0.1 * S1(u, 3, i * .2) + w * 0.25 * math.sin(2 * ph + i))]
    for i in range(NFLAPS):
        P["Flap%d" % i] = [0.08 * S1(u, 2, i * .15) + w * 0.35 * math.sin(ph + 0.7 * i) + 0.25 * spr, 0.0, 0.0]
    return P, lift, fwd


def clip_idle(f, n):
    u = f / n
    return make_pose(u * 3.0, u)


def clip_prowl(f, n):
    u = f / n
    return make_pose(u * 1.5, u, w=1.0)


def clip_run(f, n):
    u = f / n
    return make_pose(u * 0.8, u, w=1.0, amp=1.75, lean=0.22)


def clip_lunge(f, n):
    lt = f / n * 2.4
    cr = sstep(0, 1, lt) * (1 - sstep(1, 1.12, lt))
    spr = sstep(1, 1.12, lt) * (1 - sstep(1.3, 2.1, lt))
    return make_pose(lt, 0.0, cr=cr, spr=spr)


def clip_roar(f, n):
    t = f / n * 2.4
    roar = sstep(0, 0.5, t) * (1 - sstep(1.9, 2.4, t))
    return make_pose(t, f / n, roar=roar)


def clip_hit(f, n):
    t = f / n
    return make_pose(t * 0.6, 0.0, hit=math.sin(math.pi * t))


def clip_claw(f, n):
    """A right-handed swipe: the arm rises, rakes down across the front, and comes back (0.7 s)."""
    t = f / n
    P, lift, fwd = make_pose(t * 0.7, 0.0, w=0.0)
    sw = -2.0 * sstep(0, 0.4, t) + 2.8 * sstep(0.4, 0.58, t) - 0.8 * sstep(0.6, 1.0, t)
    P["UpperArmR"][0] += sw
    P["ForearmR"][0] += -0.4 * sstep(0.2, 0.4, t) * (1 - sstep(0.4, 0.6, t))
    P["Chest"][1] += 0.45 * sstep(0, 0.4, t) - 0.9 * sstep(0.4, 0.58, t) + 0.45 * sstep(0.6, 1.0, t)
    P["Spine"][0] += 0.2 * sstep(0.4, 0.58, t) * (1 - sstep(0.6, 1.0, t))
    return P, lift, fwd


def clip_death(f, n):
    t = f / n * 1.8
    fall = sstep(0, 1.3, t)
    P, lift, fwd = make_pose(t, 0.0, fall=fall)
    P["UpperArmL"][0] += 1.3 * fall
    P["UpperArmR"][0] += 1.0 * fall
    P["ForearmL"][0] += 0.3 * fall
    P["Spine"][0] = 0.1 * fall                                  # the spine goes slack, not forward
    P["Chest"][0] = 0.0
    P["Head"][0] = 0.25 * fall
    P["Hips"][0] = -1.75 * fall                                   # falls over backwards
    P["Thigh" + "L"][0] -= 0.5 * fall
    P["Thigh" + "R"][0] -= 0.7 * fall
    P["Shin" + "L"][0] += 0.6 * fall
    P["Shin" + "R"][0] += 0.9 * fall
    P["Neck"][0] -= 0.4 * fall
    lift = -(HIP_Z - 0.36) * fall
    fwd = -0.3 * fall
    return P, lift, fwd


CLIPS = [("Idle", 3.0, clip_idle, True), ("Prowl", 1.5, clip_prowl, True), ("Run", 0.8, clip_run, True),
         ("Lunge", 2.4, clip_lunge, False), ("Roar", 2.4, clip_roar, False), ("Hit", 0.6, clip_hit, False),
         ("Death", 1.8, clip_death, False), ("Claw", 0.7, clip_claw, False)]


def use_action(obj, act):
    if obj.animation_data is None:
        obj.animation_data_create()
    obj.animation_data.action = act
    if act is not None and hasattr(obj.animation_data, "action_slot") and len(getattr(act, "slots", [])):
        obj.animation_data.action_slot = act.slots[0]


for pb in arm.pose.bones:
    pb.rotation_mode = "XYZ"
acts = []
for clip, dur, fn, loop in CLIPS:
    n = int(round(dur * FPS))
    act = bpy.data.actions.new(clip)
    use_action(arm, act)
    for f in range(n + (0 if loop else 1)):
        P, lift, fwd = fn(f, n)
        for pb in arm.pose.bones:
            name = pb.name
            pitch, twist, roll = P[name] if name in P else (0.0, 0.0, 0.0)
            sg = -1.0 if name in DOWNWARD else 1.0
            pb.rotation_euler = (pitch, twist * sg, roll)
            pb.keyframe_insert("rotation_euler", frame=f + 1, group=name)
        hp = arm.pose.bones["Hips"]
        hp.location = (0.0, lift, fwd)                      # Hips' own axes: Y is up, Z is forward
        hp.keyframe_insert("location", frame=f + 1, group="Hips")
    acts.append((clip, act, n, loop))
use_action(arm, None)
for clip, act, n, loop in acts:
    tr = arm.animation_data.nla_tracks.new()
    tr.name = clip
    st = tr.strips.new(clip, 1, act)
    if hasattr(st, "action_slot") and len(getattr(act, "slots", [])):
        st.action_slot = act.slots[0]
for pb in arm.pose.bones:
    pb.rotation_euler = (0, 0, 0)
    pb.location = (0, 0, 0)


# ------------------------------------------------------------------ export
bpy.ops.object.select_all(action="DESELECT")
arm.select_set(True)
body.select_set(True)
bpy.context.view_layer.objects.active = arm
path = os.path.join(OUT, "krampus_stalker.glb")
bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=False,
                          export_animations=True, export_animation_mode="NLA_TRACKS", export_skins=True)
print("KRAMPUS wrote", path)

# ------------------------------------------------------------------ test renders
if RENDER:
    import numpy as np
    sc.render.engine = "BLENDER_EEVEE"
    sc.view_settings.view_transform = "Filmic" if "Filmic" in [
        v.identifier for v in sc.view_settings.bl_rna.properties["view_transform"].enum_items] else "AgX"
    world = bpy.data.worlds.new("w")
    sc.world = world
    bgn = world.node_tree.nodes.get("Background")
    bgn.inputs[0].default_value = srgb("#6c80a8")
    bgn.inputs[1].default_value = 0.8
    sun = bpy.data.lights.new("moon", "SUN")
    sun.energy = 2.2
    sun.color = (0.62, 0.72, 1.0)
    so = bpy.data.objects.new("moon", sun)
    sc.collection.objects.link(so)
    so.rotation_euler = (math.radians(55), 0, math.radians(35))
    rim = bpy.data.lights.new("rim", "SUN")
    rim.energy = 3.0
    rim.color = (0.55, 0.68, 1.0)
    ro = bpy.data.objects.new("rim", rim)
    sc.collection.objects.link(ro)
    ro.rotation_euler = (math.radians(70), 0, math.radians(-160))
    bmg = bmesh.new()
    bmesh.ops.create_grid(bmg, x_segments=1, y_segments=1, size=30)
    gme = bpy.data.meshes.new("ground")
    bmg.to_mesh(gme)
    g = bpy.data.objects.new("ground", gme)
    gm = bpy.data.materials.new("snow")
    gm.use_nodes = True
    gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = srgb("#a3aec6")
    gme.materials.append(gm)
    sc.collection.objects.link(g)
    cam_d = bpy.data.cameras.new("cam")
    cam = bpy.data.objects.new("cam", cam_d)
    sc.collection.objects.link(cam)
    sc.camera = cam
    sc.render.resolution_percentage = 100

    def shot(path, loc, target, lens, res):
        sc.render.resolution_x, sc.render.resolution_y = res
        cam_d.lens = lens
        cam.location = loc
        cam.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = path
        bpy.ops.render.render(write_still=True)

    def sheet(name, paths):
        imgs = [bpy.data.images.load(p) for p in paths]
        w_, h_ = imgs[0].size
        arrs = [np.array(i.pixels[:]).reshape(h_, w_, 4) for i in imgs]
        im = bpy.data.images.new(name, w_ * len(arrs), h_)
        im.pixels = np.concatenate(arrs, axis=1).ravel()
        im.filepath_raw = os.path.join(OUT, name + ".png")
        im.file_format = "PNG"
        im.save()
        for p in paths:
            os.remove(p)
        print("KRAMPUS render", im.filepath_raw)

    # still views at rest: front, three-quarter, side, head close
    use_action(arm, dict((c, a) for c, a, _, _ in acts)["Idle"])
    sc.frame_set(1)
    paths = []
    for k, (loc, tgt, lens) in enumerate((((0, -7.0, 1.6), (0, 0, 1.4), 40), ((4.8, -5.2, 1.7), (0, 0, 1.4), 40),
                                           ((7.0, 0.0, 1.6), (0, 0, 1.4), 40), ((0.9, -2.0, 2.0), (0, -0.3, 2.35), 50))):
        p = os.path.join(OUT, "_t%d.png" % k)
        shot(p, loc, tgt, lens, (600, 800))
        paths.append(p)
    sheet("krampus_views", paths)
    # clips, a row of moments each, from the side and a little in front
    for clip, n_shots, view in (("Prowl", 5, "side"), ("Run", 5, "side"), ("Lunge", 6, "side"),
                                ("Roar", 3, "front"), ("Death", 5, "side"), ("Claw", 5, "front")):
        act = dict((c, a) for c, a, _, _ in acts)[clip]
        use_action(arm, act)
        f0, f1 = act.frame_range
        paths = []
        for k in range(n_shots):
            sc.frame_set(int(f0 + (f1 - f0) * k / (n_shots - 1 if clip in ("Lunge", "Death", "Roar") else n_shots)))
            p = os.path.join(OUT, "_c%s%d.png" % (clip, k))
            loc = (7.5, 0.0, 1.5) if view == "side" else (0, -7.0, 1.5)
            shot(p, loc, (0, 0, 1.3), 40, (420, 640))
            paths.append(p)
        sheet("krampus_" + clip.lower(), paths)
