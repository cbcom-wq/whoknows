"""Kerzental's six walk-in rooms (docs/superpowers/specs/2026-12-11-kindl-village-design.md §6.5, §6.5a).

Builds what stands inside six open buildings of the Kindl village (data/places/kerzental.json)
and writes each as a GLB, <room>.glb:

  church   the church's nave and porch: pews, altar, pulpit, font, candles, the bell rope;
  inn      the inn's taproom (the villagers' refuge): bar, hearth, tables, the beer barrels;
  rathaus  the town hall's council room: the council table, the radio set the distress call came
           from, the tiled stove, the stair up to the mast;
  home     the open home on Seestrasse: a family's living room with its own small tree;
  gasthof  the Gasthof on the square: a beer hall, and by its stair two floors of guest rooms
           (the building is hollow to its eaves), with its balcony, sign and garlands outside;
  badehaus the spa on the lake shore: an entry hall, a pine sauna, a quiet room and a massage room
           with hot stones, and behind it a deck with one long stone-edged pool and two round tubs
           (the deck runs on past the building to +z; `steam_<n>` empties are the steam's boxes).

  blender -b --factory-startup --disable-autoexec --python kerzental_rooms.py -- <out dir> [church] [inn] [rathaus] [home] [gasthof] [badehaus] [render]

With no room named, all six. Everything is plain shapes made here, no downloads (CC0 by nature).

The game puts a room in its building's frame (KerzentalRooms): its origin the middle of the floor,
y up, the door's wall toward -z. For the church the middle of the floor is the nave's, and the
tower's porch runs on to -z. Here everything is written in those Godot coordinates and turned into
Blender's (x, -z, y) by G(). The model lines the inside of its building's hollow walls (they are
bare plaster to the town): a floor, a ceiling, wall linings, a dado, the doorway's frame, and a
glowing pane on the inside of every window (the town's glass is one-sided, seen from outside).

Materials are named by what they are; the game paints each from KerzentalPalette, so the colours
set here are only for a preview render. Empties carry the rest:
  lamp_<n>      where a warm lamp's light sits (no shadow);
  bed_<n>       the middle of a guest bed's mattress top (the game builds a Bed there, its length along z);
  col_<name>    a solid box (its scale the half size);
  floor_<name>  a box you stand on (the floor itself, the chancel, the stair's steps);
  door          where the doorway is (x), at the front wall; inner  the room's half size (scale);
  restored_<n> / attack_<n>   sets: everything under one shows in its state only; a set holds
                meshes, lamps and solids, so a toppled pew has its own solid.
"""

import math
import sys
from contextlib import contextmanager

import bmesh
import bpy
from mathutils import Matrix, Vector

FLOOR = 0.2           # the floor's top over the foot of the building: the doorstep's (0.2), over the ground's small roll
CEIL = 3.4            # a house's ground floor
T = 0.012             # half the lining's thickness
WALL = 0.3            # TownHouse.WALL
DOOR = (1.15, 2.3)    # TownHouse.DOOR
WINDOW = (0.85, 1.15)  # TownHouse.WINDOW
SILL = 1.05           # TownHouse.SILL
BAY = 1.7             # TownHouse.BAY

# The four houses' insides: half width, half depth, door x (TownHouse.door_x at the layout's seeds).
INN = (5.45, 4.7, 2.875)
RATHAUS = (4.7, 4.95, -2.0)
HOME = (3.414035, 4.659785, 0.92850875854492)

PREVIEW = {
    "plaster": "e6d8b8", "white": "e9e5dc", "wood": "5a3a26", "timber": "4a2a1e", "stone": "8a7e74",
    "cobble": "6a625c", "tile": "6e3428", "gold": "c9a24a", "copper": "5f8a78", "iron": "2b2a2c",
    "dark": "1e1a1c", "red": "a8302a", "green": "3f5a46", "garland": "2d4a32", "fir": "1f3a2a",
    "ochre": "d9a441", "salmon": "d98e72", "sage": "a3b28c", "sky": "a3b8c8",
    "window": "ffc26b", "lamp": "ffc26b", "ember": "ff6100",
    "bulb0": "ff1a12", "bulb1": "ff9e14", "bulb2": "1aff40", "bulb3": "3366ff", "bulb4": "ff33a6",
    "bulb5": "1af2d9", "bulb6": "ff610d",
    "pine": "c09058", "pine_dark": "a97a46", "water": "5f9aa8", "snow": "e8ebf3",
}
GLOWS = ("window", "lamp", "ember", "water", "bulb0", "bulb1", "bulb2", "bulb3", "bulb4", "bulb5", "bulb6")

# Godot -> Blender, as a matrix.
C = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
CINV = C.inverted()
XF = Matrix.Identity(4)     # the current frame, in Godot space
TAG = None                  # the current set
PARTS = []                  # (object, tag)
EMPTIES = []                # (object, tag)
TAGS = []
PANE_SET = None             # when set, the lit panes of window_pane go in this set (a house that goes dark under attack)


def G(x, y, z):
    """A Godot point (x, y up, z toward the back) in Blender's space."""
    return Vector((x, -z, y))


def hexc(h):
    return tuple(int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4))


def mat(name):
    m = bpy.data.materials.get(name)
    if m is None:
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        bsdf = m.node_tree.nodes.get("Principled BSDF")
        c = hexc(PREVIEW[name])
        bsdf.inputs["Base Color"].default_value = (c[0], c[1], c[2], 1.0)
        bsdf.inputs["Roughness"].default_value = 0.8
        if name in GLOWS:
            bsdf.inputs["Emission Color"].default_value = (c[0], c[1], c[2], 1.0)
            bsdf.inputs["Emission Strength"].default_value = 3.0
    return m


@contextmanager
def at(x=0.0, y=0.0, z=0.0, yaw=0.0, pitch=0.0, roll=0.0):
    """Everything made inside is moved: turned `yaw` about y, `pitch` about x, `roll` about z, then put at (x, y, z)."""
    global XF
    old = XF
    XF = old @ Matrix.Translation((x, y, z)) @ Matrix.Rotation(yaw, 4, "Y") @ Matrix.Rotation(pitch, 4, "X") \
        @ Matrix.Rotation(roll, 4, "Z")
    try:
        yield
    finally:
        XF = old


@contextmanager
def group(tag):
    """Everything made inside belongs to the set `tag` (restored_<n> or attack_<n>)."""
    global TAG
    old = TAG
    TAG = tag if tag is not None else old
    if tag is not None and tag not in TAGS:
        TAGS.append(tag)
    try:
        yield
    finally:
        TAG = old


def _obj(name, bm, material, smooth=False):
    bm.transform(C @ XF @ CINV)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    ob.data.materials.append(mat(material))
    for p in ob.data.polygons:
        p.use_smooth = smooth
    PARTS.append((ob, TAG))
    return ob


def _bevel(ob, width, segments=1):
    mod = ob.modifiers.new("bevel", "BEVEL")
    mod.width = width
    mod.segments = segments
    mod.limit_method = "ANGLE"
    return ob


def box(name, centre, size, material, bevel=0.012, segments=1, turn=0.0):
    """A box `size` (Godot x, y, z) with its middle at Godot `centre`, its edges chamfered."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bm.transform(Matrix.Translation(G(*centre)) @ Matrix.Rotation(turn, 4, "Z")
                 @ Matrix.Diagonal((size[0], size[2], size[1], 1.0)))
    ob = _obj(name, bm, material)
    if bevel > 0.0:
        _bevel(ob, min(bevel, min(size) * 0.45), segments)
    return ob


def block(name, p0, p1, material, bevel=0.0, segments=1):
    """A box from corner p0 to corner p1."""
    c = tuple((p0[i] + p1[i]) * 0.5 for i in range(3))
    s = tuple(abs(p1[i] - p0[i]) for i in range(3))
    return box(name, c, s, material, bevel, segments)


def lathe(name, profile, centre, material, steps=10, smooth=False):
    """Turns `profile` [(radius, height), ...] about Godot y at `centre`."""
    bm = bmesh.new()
    verts = [bm.verts.new((r, 0.0, h)) for r, h in profile]
    edges = [bm.edges.new((verts[i], verts[i + 1])) for i in range(len(verts) - 1)]
    bmesh.ops.spin(bm, geom=verts + edges, cent=(0, 0, 0), axis=(0, 0, 1), angle=math.tau, steps=steps,
                   use_merge=True)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.transform(Matrix.Translation(G(*centre)))
    return _obj(name, bm, material, smooth)


def rod(name, a, b, radius, material, sides=6):
    """A round rod from Godot point `a` to `b`."""
    pa, pb = G(*a), G(*b)
    d = pb - pa
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=sides, radius1=radius, radius2=radius, depth=d.length)
    rot = d.to_track_quat("Z", "Y").to_matrix().to_4x4()
    bm.transform(Matrix.Translation((pa + pb) * 0.5) @ rot)
    return _obj(name, bm, material)


def beam(name, a, b, width, thick, material):
    """A flat board from Godot point `a` to `b`, `width` across (in the plane toward its roll) and `thick`."""
    pa, pb = G(*a), G(*b)
    d = pb - pa
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    rot = d.to_track_quat("X", "Z").to_matrix().to_4x4()
    bm.transform(Matrix.Translation((pa + pb) * 0.5) @ rot @ Matrix.Diagonal((d.length, width, thick, 1.0)))
    return _obj(name, bm, material)


def poly(name, pts, material, thick=0.012):
    """A flat polygon (Godot points, in order) given thickness along its facing; faces the viewer by its order."""
    bm = bmesh.new()
    vs = [bm.verts.new(G(*p)) for p in pts]
    bm.faces.new(vs)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = _obj(name, bm, material)
    sol = ob.modifiers.new("thick", "SOLIDIFY")
    sol.thickness = thick
    sol.offset = 0.0
    return ob


def empty(name, p, half=None):
    assert name not in [e.name for e, _ in EMPTIES], name
    ob = bpy.data.objects.new(name, None)
    ob.location = G(*p)
    if half is not None:
        ob.scale = (half[0], half[2], half[1])
    bpy.context.collection.objects.link(ob)
    EMPTIES.append((ob, TAG))
    return ob


def solid(name, p0, p1):
    """A solid box from corner p0 to p1 (axis-aligned, in the room's frame)."""
    c = tuple((p0[i] + p1[i]) * 0.5 for i in range(3))
    s = tuple(abs(p1[i] - p0[i]) * 0.5 for i in range(3))
    empty("col_%s" % name, c, s)


def walked(name, p0, p1):
    c = tuple((p0[i] + p1[i]) * 0.5 for i in range(3))
    s = tuple(abs(p1[i] - p0[i]) * 0.5 for i in range(3))
    empty("floor_%s" % name, c, s)


_N = [0]


def uid(stem):
    _N[0] += 1
    return "%s%d" % (stem, _N[0])


# --- small things --------------------------------------------------------------------

def candle(x, y, z, h=0.18, flame="restored"):
    """A candle on a surface at (x, y, z). Its flame is in the set `restored_flames` (so under attack it is out);
    flame="always" puts it in the current set, None leaves it out."""
    lathe(uid("candle"), [(0.0, 0.0), (0.024, 0.0), (0.022, h), (0.0, h - 0.01)], (x, y, z), "white", 5)
    if flame == "always":
        lathe(uid("flame"), [(0.0, h), (0.014, h + 0.02), (0.0, h + 0.07)], (x, y, z), "lamp", 4)
    elif flame == "restored":
        with group("restored_flames"):
            lathe(uid("flame"), [(0.0, h), (0.014, h + 0.02), (0.0, h + 0.07)], (x, y, z), "lamp", 4)


def bulb(x, y, z, m, r=0.032):
    lathe(uid("bulb"), [(0.0, -r), (r, 0.0), (0.0, r)], (x, y, z), m, 5)


def mug(x, y, z, m="white"):
    lathe(uid("mug"), [(0.0, 0.0), (0.04, 0.0), (0.045, 0.1), (0.0, 0.1)], (x, y, z), m, 6)


def bottle(x, y, z, m="green", h=0.28):
    lathe(uid("bottle"), [(0.0, 0.0), (0.04, 0.0), (0.045, h * 0.6), (0.018, h * 0.8), (0.018, h), (0.0, h)],
          (x, y, z), m, 6)


def stool(x, z, h=0.46, r=0.2, seat="wood", yaw=0.0, over=False):
    """A round stool; `over` lies it on its side."""
    if over:
        with at(x, r + 0.02, z, yaw, roll=math.pi * 0.5):
            _stool(h, r, seat)
    else:
        with at(x, 0.0, z, yaw):
            _stool(h, r, seat)


def _stool(h, r, seat):
    lathe(uid("stool"), [(0.0, h), (r, h), (r, h - 0.05), (0.0, h - 0.05)], (0, FLOOR, 0), seat, 8)
    for a in (0.4, 2.1, 4.2):
        x, z = math.cos(a) * r * 0.65, math.sin(a) * r * 0.65
        rod(uid("stoolleg"), (x, FLOOR, z), (x * 1.15, FLOOR + h - 0.04, z * 1.15), 0.025, "wood", 4)


def chair(x, z, yaw=0.0, over=False, tall=False, cushion=None):
    """A chair facing +z at yaw 0 (its back toward -z); `over` lays it on its back."""
    if over:
        with at(x, 0.24, z, yaw, pitch=-math.pi * 0.5):
            _chair(tall, cushion)
    else:
        with at(x, 0.0, z, yaw):
            _chair(tall, cushion)


def _chair(tall, cushion):
    y = FLOOR
    s = 0.22
    box(uid("seat"), (0, y + 0.45, 0), (s * 2, 0.045, s * 2), "wood", 0.01)
    for sx in (-1, 1):
        for sz in (-1, 1):
            block(uid("leg"), (sx * (s - 0.03) - 0.025, y, sz * (s - 0.03) - 0.025),
                  (sx * (s - 0.03) + 0.025, y + 0.43, sz * (s - 0.03) + 0.025), "timber")
    top = 1.15 if tall else 0.92
    for sx in (-1, 1):
        block(uid("post"), (sx * (s - 0.03) - 0.025, y + 0.47, -s - 0.02), (sx * (s - 0.03) + 0.025, y + top, -s + 0.03), "timber")
    block(uid("rail"), (-s, y + top - 0.14, -s - 0.02), (s, y + top - 0.04, -s + 0.02), "wood")
    block(uid("rail"), (-s, y + top - 0.34, -s - 0.02), (s, y + top - 0.26, -s + 0.02), "wood")
    if cushion:
        box(uid("cushion"), (0, y + 0.49, 0.0), (s * 1.7, 0.04, s * 1.7), cushion, 0.015)


def table_round(x, z, r=0.55, h=0.76, top="wood"):
    lathe(uid("table"), [(0.0, h), (r, h), (r, h - 0.05), (0.14, h - 0.07), (0.1, 0.1), (0.3, 0.0), (0.0, 0.0)],
          (x, FLOOR, z), top, 10)


def table_box(name, x0, x1, z0, z1, h=0.76, cloth=None):
    """A rectangular table from corner to corner, with a plank top and trestle ends."""
    y = FLOOR
    block(uid("top"), (x0, y + h - 0.05, z0), (x1, y + h, z1), "wood", 0.012)
    block(uid("apron"), (x0 + 0.1, y + h - 0.16, z0 + 0.05), (x1 - 0.1, y + h - 0.05, z1 - 0.05), "timber")
    for sx in (x0 + 0.12, x1 - 0.12):
        for sz in (z0 + 0.1, z1 - 0.1):
            block(uid("tleg"), (sx - 0.045, y, sz - 0.045), (sx + 0.045, y + h - 0.05, sz + 0.045), "timber")
    if cloth:
        block(uid("cloth"), (x0 + 0.03, y + h, z0 + 0.25), (x1 - 0.03, y + h + 0.012, z1 - 0.25), cloth)


def bench(x0, x1, z, yaw_back=0.0, over=False):
    """A bench along x from x0 to x1 at z, its back toward -z (yaw_back pi: toward +z)."""
    xm = (x0 + x1) * 0.5
    if over:
        with at(xm, 0.24, z, yaw_back, pitch=-math.pi * 0.5):
            _bench(x1 - x0)
    else:
        with at(xm, 0.0, z, yaw_back):
            _bench(x1 - x0)


def _bench(length):
    h = length * 0.5
    y = FLOOR
    block(uid("bseat"), (-h, y + 0.43, -0.17), (h, y + 0.47, 0.17), "wood", 0.01)
    for sx in (-h + 0.12, h - 0.12):
        block(uid("bleg"), (sx - 0.03, y, -0.14), (sx + 0.03, y + 0.43, 0.14), "timber")
    block(uid("bback"), (-h, y + 0.6, -0.2), (h, y + 0.9, -0.16), "wood", 0.01)


def barrel(x, z, y=0.0, r=0.3, h=0.7):
    lathe(uid("barrel"), [(0.0, 0.0), (r * 0.86, 0.0), (r, h * 0.5), (r * 0.86, h), (0.0, h)], (x, y, z), "wood", 10)
    for k in (0.16, 0.84):
        rr = r * (0.9 + 0.1 * (1.0 - abs(k - 0.5) * 2.0))
        lathe(uid("hoop"), [(rr, h * k - 0.02), (rr + 0.012, h * k - 0.02), (rr + 0.012, h * k + 0.02), (rr, h * k + 0.02)],
              (x, y, z), "iron", 10)


def pendant(name, x, y, z, top, shade="iron", glow="lamp", light=True):
    """A hanging lantern: a chain up to `top`, an iron cap, a glowing glass, with its lamp_<name> light (light=False: it only glows)."""
    rod(uid("chain"), (x, top, z), (x, y + 0.26, z), 0.012, "iron", 4)
    lathe(uid("cap"), [(0.0, 0.0), (0.16, 0.0), (0.1, 0.1), (0.0, 0.12)], (x, y + 0.2, z), shade, 6)
    lathe(uid("glass"), [(0.0, 0.0), (0.09, 0.0), (0.12, 0.1), (0.08, 0.2), (0.0, 0.2)], (x, y, z), glow, 6)
    lathe(uid("base"), [(0.0, -0.03), (0.07, -0.03), (0.0, 0.0)], (x, y, z), shade, 6)
    if light:
        empty("lamp_%s" % name, (x, y + 0.1, z))


def book_run(x0, x1, y, at_, depth=0.2, seed=0, along="x"):
    """A run of books standing on a shelf from x0 to x1 (along x, at z = at_; or along z, at x = at_)."""
    mats = ["red", "green", "sky", "ochre", "sage", "salmon", "white", "timber"]
    x = x0
    k = seed
    while x < x1 - 0.05:
        w = 0.035 + 0.02 * ((k * 7) % 4)
        h = 0.2 + 0.05 * ((k * 5) % 4)
        e = min(x + w, x1)
        if along == "x":
            block(uid("book"), (x, y, at_ - depth * 0.5), (e, y + h, at_ + depth * 0.5), mats[(k * 3) % len(mats)])
        else:
            block(uid("book"), (at_ - depth * 0.5, y, x), (at_ + depth * 0.5, y + h, e), mats[(k * 3) % len(mats)])
        x += w + 0.004
        k += 1


def garland(name, a, b, sag=0.18, n=6, m="garland", bows=True):
    """A swag from a to b: n rods along a sagging curve, red bows at the ends."""
    pts = []
    for i in range(n + 1):
        t = i / n
        p = [a[k] + (b[k] - a[k]) * t for k in range(3)]
        p[1] -= sag * 4.0 * t * (1.0 - t)
        pts.append(tuple(p))
    for i in range(n):
        rod("%s_%d" % (name, i), pts[i], pts[i + 1], 0.03, m, 5)
    if bows:
        for p in (pts[0], pts[-1]):
            box(uid("bow"), p, (0.12, 0.1, 0.05), "red", 0.01)


def stocking(x, y, z, m, yaw=0.0):
    with at(x, y, z, yaw):
        block(uid("stock"), (-0.05, -0.28, -0.03), (0.05, 0.0, 0.03), m)
        block(uid("stockf"), (-0.05, -0.28, -0.03), (0.13, -0.19, 0.03), m)
        block(uid("stockc"), (-0.055, -0.04, -0.035), (0.055, 0.0, 0.035), "white")


# --- the lining of a house's hollow ground floor ------------------------------------------

def front_windows(w_inner, door_x, bays_w):
    """The x of the ground floor's front windows in the room frame (TownHouse: bays of the house's width `bays_w`)."""
    w = bays_w
    bays = max(2, int(math.floor((w - 0.6) / BAY)))
    bay = w / bays
    door_bay = None
    xs = []
    for i in range(bays):
        cx = -w * 0.5 + bay * (i + 0.5)       # the concept's x; the room's is its mirror
        if abs(-cx - door_x) < 0.01:
            door_bay = i
            continue
        xs.append(-cx)
    assert door_bay is not None, (door_x, w)
    return sorted(xs)


def side_windows(d):
    ns = max(1, int(math.floor((d - 1.6) / 2.4)))
    return sorted(-d * 0.5 + (d / ns) * (i + 0.5) for i in range(ns))


def skipped(skip, side, v):
    return any(k[0] == side and abs(k[1] - v) < 0.05 for k in skip)


def window_pane(x0, z0, wall, y, w, h, facing, skip=False, curtain=None, pane="window"):
    """A lit pane on the inside of a wall. wall 'x': the wall at x0 (facing +x/-x into the room); wall 'z': at z0."""
    if skip:
        return
    th = 0.014
    if wall == "z":
        face = z0 - facing * (T + 0.002)      # facing = +1 when the room is toward -z of the wall... see callers
    else:
        face = x0 - facing * (T + 0.002)
    def pc(a, ya, b, yb, depth):
        # a horizontal span (x for wall z, z for wall x) a..b, y ya..yb, `depth` into the room from the face
        lo, hi = (face - facing * depth, face) if facing > 0 else (face, face - facing * depth)
        if wall == "z":
            return (a, ya, lo), (b, yb, hi)
        return (lo, ya, a), (hi, yb, b)
    cx = x0 if wall == "z" else z0
    p0, p1 = pc(cx - w * 0.5, y, cx + w * 0.5, y + h, th)
    with group(PANE_SET):
        block(uid("pane"), p0, p1, pane)
    f = 0.05
    for (a, b, ya, yb) in ((cx - w * 0.5 - f, cx - w * 0.5, y - f, y + h + f), (cx + w * 0.5, cx + w * 0.5 + f, y - f, y + h + f),
                           (cx - w * 0.5, cx + w * 0.5, y - f, y), (cx - w * 0.5, cx + w * 0.5, y + h, y + h + f),
                           (cx - 0.02, cx + 0.02, y, y + h), (cx - w * 0.5, cx + w * 0.5, y + h * 0.58 - 0.02, y + h * 0.58 + 0.02)):
        p0, p1 = pc(a, ya, b, yb, th + 0.02)
        block(uid("wframe"), p0, p1, "white")
    p0, p1 = pc(cx - w * 0.5 - 0.12, y - f - 0.05, cx + w * 0.5 + 0.12, y - f, 0.12)
    block(uid("sill"), p0, p1, "white")
    if curtain:
        for sg in (-1, 1):
            a = cx + sg * (w * 0.5 + 0.1)
            p0, p1 = pc(min(a - 0.1, a + 0.1), y - 0.05, max(a - 0.1, a + 0.1), y + h + 0.18, 0.07)
            block(uid("curtain"), p0, p1, curtain)
        p0, p1 = pc(cx - w * 0.5 - 0.22, y + h + 0.14, cx + w * 0.5 + 0.22, y + h + 0.2, 0.09)
        block(uid("pelmet"), p0, p1, "timber")


def house_lining(hx, hz, door_x, front_xs, side_zs, back_x, plaster="plaster", dado="wood", ceil=CEIL,
                 skip_side=(), skip_front=(), curtain="red", back_curtain="red", boards=True,
                 ceiling=True, inner_h=None, back_pane=True, back_door=None):
    """The floor, ceiling, linings, dado, door frame and window panes of a house's ground floor.
    `ceiling` False leaves the ceiling to the caller (a slab with a stairwell); `inner_h` the room's height for its
    `inner` mark (default the ceiling's); `back_pane` False leaves out the glazed door's pane; `back_door` x a doorway
    in the back wall (the Badehaus's, onto its deck)."""
    # the floor: a dark base and light boards, a stone threshold through the doorway
    block("floor", (-hx - 0.1, -0.3, -hz - 0.1), (hx + 0.1, FLOOR, hz + 0.1), "timber")
    if boards:
        n = int(2 * hx / 0.27)
        bw = 2 * hx / n
        for i in range(n):
            x0 = -hx + bw * i
            block(uid("board"), (x0 + 0.012, FLOOR, -hz), (x0 + bw - 0.012, FLOOR + 0.004, hz), "wood")
    block("threshold", (door_x - DOOR[0] * 0.5, -0.3, -hz - WALL), (door_x + DOOR[0] * 0.5, FLOOR + 0.006, -hz + 0.05), "stone")
    walked("floor", (-hx, -0.4, -hz), (hx, FLOOR, hz))
    # the ceiling and its beams
    if ceiling:
        block("ceiling", (-hx, ceil - T * 2, -hz), (hx, ceil + 0.01, hz), plaster)
        nb = max(3, int(2 * hz / 1.9))
        for i in range(nb):
            z = -hz + (i + 0.5) * 2 * hz / nb
            block(uid("beam"), (-hx, ceil - 0.2, z - 0.09), (hx, ceil - T * 2, z + 0.09), "timber", 0.01)
    # walls: back, two sides, the front round the doorway
    if back_door is None:
        block("wall_back", (-hx, FLOOR, hz - T), (hx, ceil, hz + T), plaster)
    else:
        e0, e1 = back_door - DOOR[0] * 0.5, back_door + DOOR[0] * 0.5
        block("wall_back_w", (-hx, FLOOR, hz - T), (e0, ceil, hz + T), plaster)
        block("wall_back_e", (e1, FLOOR, hz - T), (hx, ceil, hz + T), plaster)
        block("wall_back_top", (e0, DOOR[1], hz - T), (e1, ceil, hz + T), plaster)
        fw = 0.08
        block("bjamb_w", (e0 - fw, FLOOR, hz - T - 0.04), (e0, DOOR[1] + fw, hz - T), "timber")
        block("bjamb_e", (e1, FLOOR, hz - T - 0.04), (e1 + fw, DOOR[1] + fw, hz - T), "timber")
        block("blintel", (e0 - fw, DOOR[1], hz - T - 0.04), (e1 + fw, DOOR[1] + fw, hz - T), "timber")
    block("wall_w", (-hx - T, FLOOR, -hz), (-hx + T, ceil, hz), plaster)
    block("wall_e", (hx - T, FLOOR, -hz), (hx + T, ceil, hz), plaster)
    d0, d1 = door_x - DOOR[0] * 0.5, door_x + DOOR[0] * 0.5
    block("wall_front_w", (-hx, FLOOR, -hz - T), (d0, ceil, -hz + T), plaster)
    block("wall_front_e", (d1, FLOOR, -hz - T), (hx, ceil, -hz + T), plaster)
    block("wall_front_top", (d0, DOOR[1], -hz - T), (d1, ceil, -hz + T), plaster)
    # the dado: panelling 1 m high, a rail on it
    dh = 1.0
    dp = 0.03
    if back_door is None:
        block("dado_back", (-hx, FLOOR, hz - T - dp), (hx, dh, hz - T), dado)
    else:
        block("dado_back_w", (-hx, FLOOR, hz - T - dp), (back_door - DOOR[0] * 0.5 - 0.08, dh, hz - T), dado)
        block("dado_back_e", (back_door + DOOR[0] * 0.5 + 0.08, FLOOR, hz - T - dp), (hx, dh, hz - T), dado)
    block("dado_w", (-hx + T, FLOOR, -hz), (-hx + T + dp, dh, hz), dado)
    block("dado_e", (hx - T - dp, FLOOR, -hz), (hx - T, dh, hz), dado)
    block("dado_front_w", (-hx, FLOOR, -hz + T), (d0 - 0.06, dh, -hz + T + dp), dado)
    block("dado_front_e", (d1 + 0.06, FLOOR, -hz + T), (hx, dh, -hz + T + dp), dado)
    if back_door is None:
        block("rail_back", (-hx, dh, hz - T - dp - 0.03), (hx, dh + 0.05, hz - T), "timber")
    else:
        block("rail_back_w", (-hx, dh, hz - T - dp - 0.03), (back_door - DOOR[0] * 0.5 - 0.08, dh + 0.05, hz - T), "timber")
        block("rail_back_e", (back_door + DOOR[0] * 0.5 + 0.08, dh, hz - T - dp - 0.03), (hx, dh + 0.05, hz - T), "timber")
    block("rail_w", (-hx + T, dh, -hz), (-hx + T + dp + 0.03, dh + 0.05, hz), "timber")
    block("rail_e", (hx - T - dp - 0.03, dh, -hz), (hx - T, dh + 0.05, hz), "timber")
    block("rail_front_w", (-hx, dh, -hz + T), (d0 - 0.06, dh + 0.05, -hz + T + dp + 0.03), "timber")
    block("rail_front_e", (d1 + 0.06, dh, -hz + T), (hx, dh + 0.05, -hz + T + dp + 0.03), "timber")
    # the doorway's frame, on the inside
    fw = 0.08
    block("jamb_w", (d0 - fw, FLOOR, -hz + T), (d0, DOOR[1] + fw, -hz + T + 0.04), "timber")
    block("jamb_e", (d1, FLOOR, -hz + T), (d1 + fw, DOOR[1] + fw, -hz + T + 0.04), "timber")
    block("lintel", (d0 - fw, DOOR[1], -hz + T), (d1 + fw, DOOR[1] + fw, -hz + T + 0.04), "timber")
    # the windows: the front's (the wall at -z, the room toward +z), the sides', the back's glazed door
    for x in front_xs:
        window_pane(x, -hz, "z", SILL, WINDOW[0], WINDOW[1], -1, skip=skipped(skip_front, "f", x), curtain=curtain)
    for z in side_zs:
        window_pane(-hx, z, "x", SILL, WINDOW[0], WINDOW[1], -1, skip=skipped(skip_side, "w", z), curtain=curtain)
        window_pane(hx, z, "x", SILL, WINDOW[0], WINDOW[1], 1, skip=skipped(skip_side, "e", z), curtain=curtain)
    # the back: tall, to the floor, a glazed door (the town's own pane sits behind the wall here)
    if back_pane:
        window_pane(back_x, hz, "z", 0.2, 1.4, 2.0, 1, curtain=back_curtain)
    walls_empties(hx, hz, door_x, ceil if inner_h is None else inner_h)


def walls_empties(hx, hz, door_x, ceil):
    empty("door", (door_x, 0.0, -hz))
    empty("inner", (0.0, ceil * 0.5, 0.0), (hx, ceil * 0.5, hz))


# --- the inn ---------------------------------------------------------------------------

def inn():
    hx, hz, dx = INN
    # no pane where the hearth's breast covers the west wall; the east wall's z = 0 pane is under the board
    house_lining(hx, hz, dx, front_windows(hx, dx, 11.5), side_windows(10.0), dx, plaster="plaster", dado="wood",
                 skip_side=(("w", 0.0),), skip_front=(("f", 4.79), ("f", -2.875)), curtain="red", back_curtain="green")
    # the hearth: a stone breast on the west wall, a dark firebox with logs and embers, a mantel
    bx0, bx1 = -hx, -hx + 1.05
    block("breast_back", (bx0 - 0.02, FLOOR, -1.5), (bx0 + 0.3, CEIL, 1.5), "stone", 0.02)
    block("breast_l", (bx0, FLOOR, -1.5), (bx1, CEIL, -0.85), "stone", 0.02)
    block("breast_r", (bx0, FLOOR, 0.85), (bx1, CEIL, 1.5), "stone", 0.02)
    block("breast_top", (bx0, 1.3, -1.5), (bx1, CEIL, 1.5), "stone", 0.02)
    block("firebox_back", (bx0 + 0.28, FLOOR, -0.85), (bx0 + 0.3, 1.3, 0.85), "dark")
    block("hearth_slab", (bx0, FLOOR, -1.3), (bx1 + 0.55, FLOOR + 0.08, 1.3), "stone", 0.02)
    block("mantel", (bx0, 1.42, -1.7), (bx1 + 0.12, 1.52, 1.7), "timber", 0.012)
    for dz in (-0.35, 0.35):
        rod(uid("log"), (bx0 + 0.4, FLOOR + 0.16, dz - 0.25), (bx0 + 0.75, FLOOR + 0.2, dz + 0.3), 0.07, "wood", 5)
    block("embers", (bx0 + 0.4, FLOOR + 0.08, -0.5), (bx0 + 0.85, FLOOR + 0.2, 0.5), "ember")
    for dz in (-0.3, 0.0, 0.3):
        lathe(uid("fire"), [(0.0, 0.0), (0.1, 0.0), (0.05, 0.3), (0.0, 0.42)], (bx0 + 0.6, FLOOR + 0.2, dz), "ember", 5)
    solid("hearth", (bx0, 0.0, -1.5), (bx1 + 0.5, CEIL, 1.5))
    empty("lamp_fire", (bx0 + 0.9, 0.8, 0.0))
    candle(bx0 + 0.4, 1.52, -1.2)
    candle(bx0 + 0.4, 1.52, 1.2)
    stocking(bx1 + 0.02, 1.42, -0.9, "red", math.pi * 0.5)
    stocking(bx1 + 0.02, 1.42, -0.3, "green", math.pi * 0.5)
    stocking(bx1 + 0.02, 1.42, 0.3, "red", math.pi * 0.5)
    garland("mantel_garland", (bx1 + 0.1, 1.58, -1.65), (bx1 + 0.1, 1.58, 1.65), 0.0, 4)
    # two benches at the fire's sides, set along it so the fire shows between, a rug in front
    for sg in (-1, 1):
        z0, z1 = (0.85, 1.35) if sg > 0 else (-1.35, -0.85)
        block(uid("settle_seat"), (-4.15, FLOOR, z0), (-2.75, FLOOR + 0.45, z1), "wood", 0.015)
        block(uid("settle_back"), (-4.15, FLOOR + 0.45, z1 - 0.05 if sg > 0 else z0), (-2.75, FLOOR + 1.1, z1 if sg > 0 else z0 + 0.05), "timber", 0.015)
        block(uid("settle_cushion"), (-4.05, FLOOR + 0.45, z0 + 0.05), (-2.85, FLOOR + 0.5, z1 - 0.05), "red", 0.01)
        solid("settle_%s" % ("n" if sg > 0 else "s"), (-4.2, 0.0, z0), (-2.7, 1.15, z1))
    block("rug", (-4.2, FLOOR + 0.004, -1.5), (-3.55, FLOOR + 0.014, 1.5), "red")
    block("rug_stripe", (-4.12, FLOOR + 0.014, -1.4), (-3.63, FLOOR + 0.02, 1.4), "green")
    # the bar along the back wall: a counter, its footrail, a back-bar of shelves, barrels
    block("counter", (-4.9, FLOOR, 2.9), (0.9, 1.0, 3.55), "timber", 0.015)
    block("counter_top", (-5.0, 1.0, 2.84), (1.0, 1.06, 3.62), "wood", 0.012)
    rod("footrail", (-4.8, 0.3, 2.82), (0.8, 0.3, 2.82), 0.025, "gold", 6)
    garland("bar_garland", (-4.6, 0.95, 2.86), (0.6, 0.95, 2.86), 0.2, 8)
    for i, x in enumerate((-4.5, -3.2, -1.9, -0.6)):
        bulb(x, 0.88, 2.84, "bulb%d" % ((i * 2) % 7))
    solid("counter", (-5.0, 0.0, 2.84), (1.0, 1.06, 3.62))
    # the tap tower and mugs on the counter
    lathe("tap_tower", [(0.0, 0.0), (0.06, 0.0), (0.04, 0.3), (0.0, 0.34)], (-1.5, 1.06, 3.2), "gold", 6)
    rod("tap_arm", (-1.5, 1.3, 3.2), (-1.5, 1.3, 3.0), 0.02, "gold", 5)
    for i, x in enumerate((-3.9, -3.5, -2.6, -0.4, 0.2)):
        mug(x, 1.06, 3.2 + 0.1 * (i % 2), "white" if i % 2 else "gold")
    # bar stools
    for i in range(5):
        stool(-4.2 + i * 1.0, 2.35, h=0.68, r=0.2, seat="red", yaw=i * 0.7)
    solid("barstools", (-4.45, 0.0, 2.1), (0.25, 0.75, 2.6))
    # the back-bar: shelves on the back wall, bottles and barrels
    for k, y in enumerate((1.2, 1.65, 2.1)):
        block(uid("shelf"), (-4.9, y, 4.35), (1.0, y + 0.04, hz - T), "wood", 0.01)
        for j in range(9):
            x = -4.6 + j * 0.56
            bottle(x, y + 0.04, 4.5, ["green", "gold", "sky", "red"][(j + k) % 4], 0.26 + 0.04 * ((j + k) % 3))
    for x in (-4.6, 0.7):
        block(uid("bracket"), (x, 1.0, 4.35), (x + 0.05, 2.3, hz - T), "timber")
    barrel(-4.7, 4.2)
    barrel(-4.0, 4.3)
    solid("backbar", (-5.0, 0.0, 4.0), (1.0, 1.0, hz))
    # the coat board by the door, a row of pegs with cloaks
    block("coatboard", (3.9, 1.5, -hz + T), (5.35, 1.85, -hz + T + 0.04), "timber")
    for i, x in enumerate((4.1, 4.5, 4.9, 5.2)):
        block(uid("peg"), (x, 1.6, -hz + T + 0.04), (x + 0.04, 1.64, -hz + T + 0.16), "iron")
        if i != 2:
            block(uid("cloak"), (x - 0.08, 0.85, -hz + T + 0.045), (x + 0.12, 1.6, -hz + T + 0.11), ["green", "red", "wood"][i % 3])
    # the long table by the window with two benches, three round tables with stools
    table_box("long", -2.7, -0.4, -3.35, -2.45, cloth="white")
    bench(-2.6, -0.5, -3.95)
    solid("long", (-2.8, 0.0, -4.15), (-0.3, 0.8, -2.65))
    candle(-1.9, FLOOR + 0.76 + 0.012, -2.9)
    candle(-1.1, FLOOR + 0.76 + 0.012, -2.9)
    mug(-2.3, FLOOR + 0.775, -3.1)
    mug(-0.7, FLOOR + 0.775, -2.7, "gold")
    for (tx, tz) in ((3.9, -0.6), (3.9, 1.7)):
        table_round(tx, tz)
        solid("round_%d" % int(tz * 10), (tx - 0.58, 0.0, tz - 0.58), (tx + 0.58, 0.8, tz + 0.58))
        mug(tx + 0.1, FLOOR + 0.76, tz, "white")
        candle(tx - 0.15, FLOOR + 0.76, tz + 0.1)
        for k, a in enumerate((0.3, 2.4, 4.3)):
            stool(tx + math.cos(a) * 0.85, tz + math.sin(a) * 0.85, seat="wood", yaw=a)
    table_round(-1.5, 1.5)
    solid("round_c", (-2.08, 0.0, 0.92), (-0.92, 0.8, 2.08))
    mug(-1.4, FLOOR + 0.76, 1.5)
    candle(-1.7, FLOOR + 0.76, 1.4)
    with group("restored_stools"):
        for a in (1.6, 2.6, 3.7):
            stool(-1.5 + math.cos(a) * 0.85, 1.5 + math.sin(a) * 0.85, yaw=a)
        bench(-2.6, -0.5, -1.95, yaw_back=math.pi)
        solid("bench_s", (-2.7, 0.0, -2.2), (-0.4, 0.6, -1.7))
    # the walls: a painting each side of the east window, a menu board by the door, the sign
    for z in (-1.65, 1.65):
        block(uid("frame"), (hx - T - 0.05, 1.5, z - 0.4), (hx - T, 2.2, z + 0.4), "gold")
        block(uid("paint"), (hx - T - 0.07, 1.57, z - 0.33), (hx - T - 0.05, 2.13, z + 0.33), ["sky", "sage"][int(z > 0)])
    block("menu", (-3.3, 1.35, -hz + T), (-1.6, 2.3, -hz + T + 0.05), "dark")
    for i in range(5):
        block(uid("menuline"), (-3.15, 2.1 - i * 0.16, -hz + T + 0.05), (-3.15 + 1.0 - 0.1 * (i % 3), 2.13 - i * 0.16, -hz + T + 0.06), "white")
    block("menu_frame", (-3.36, 1.3, -hz + T), (-3.3, 2.35, -hz + T + 0.06), "timber")
    # the stag's head over the bar's corner
    block("trophy", (1.0, 2.1, hz - T - 0.04), (1.35, 2.5, hz - T), "timber")
    for sg in (-1, 1):
        rod(uid("antler"), (1.18, 2.4, hz - T - 0.06), (1.18 + sg * 0.3, 2.7, hz - T - 0.12), 0.015, "white", 4)
    # beams hung with lanterns
    pendant("a", -1.6, 2.35, -2.9, CEIL)
    pendant("b", 3.9, 2.35, 0.55, CEIL)
    pendant("c", -2.0, 2.35, 2.3, CEIL, light=False)
    # --- the attack set: the inn is the refuge. Planks over the back door, a table down, bedrolls ---
    with group("attack_boards"):
        for k, (a, b) in enumerate((((dx - 0.8, 0.45, hz - T - 0.12), (dx + 0.8, 1.15, hz - T - 0.12)),
                                    ((dx - 0.8, 1.2, hz - T - 0.14), (dx + 0.8, 0.5, hz - T - 0.14)),
                                    ((dx - 0.8, 1.9, hz - T - 0.16), (dx + 0.8, 1.55, hz - T - 0.16)))):
            beam(uid("plank"), a, b, 0.2, 0.05, "wood")
        for x, y in ((dx - 0.7, 0.5), (dx + 0.7, 1.1), (dx, 0.9), (dx - 0.7, 1.9), (dx + 0.7, 1.6)):
            box(uid("nail"), (x, y, hz - T - 0.19), (0.04, 0.04, 0.03), "iron", 0.0)
    with group("attack_stools"):
        for a in (1.6, 2.6):
            stool(-1.5 + math.cos(a) * 0.85, 1.5 + math.sin(a) * 0.85, yaw=a, over=True)
        stool(-1.5 + math.cos(3.7) * 0.85, 1.5 + math.sin(3.7) * 0.85, yaw=3.7)
        bench(-2.6, -0.5, -1.95, yaw_back=math.pi, over=True)
        solid("benchover", (-2.6, 0.0, -2.3), (-0.5, 0.6, -1.6))
        mug(-0.9, FLOOR, -1.3)
        mug(-2.2, FLOOR, -1.4, "gold")
    with group("attack_bedrolls"):
        for k, (bx, bz, bm, yaw) in enumerate(((-2.4, 1.9, "red", 0.2), (-3.3, 2.3, "green", -0.3), (-0.4, 3.9, "sky", 0.1))):
            with at(bx, 0.0, bz, yaw):
                lathe(uid("roll"), [(0.0, 0.0), (0.16, 0.0), (0.18, 0.18), (0.0, 0.2)], (0, FLOOR, 0), bm, 6)
                block(uid("rollblanket"), (-0.5, FLOOR, -0.3), (0.5, FLOOR + 0.07, 0.3), bm, 0.02)
        solid("bedrolls", (-3.8, 0.0, 1.55), (-2.0, 0.3, 2.55))
        candle(-2.4, FLOOR + 0.17, 1.9, flame="always")
    with group("attack_lights"):
        empty("lamp_refuge", (-2.9, 1.0, 1.6))


# --- the town hall ---------------------------------------------------------------------

def rathaus():
    hx, hz, dx = RATHAUS
    house_lining(hx, hz, dx, front_windows(hx, dx, 10.0), side_windows(10.5), -2.0, plaster="white", dado="wood",
                 skip_side=(("w", 3.5), ("e", 3.5)), curtain="sky", back_curtain="sky")
    # the stair up to the mast, along the west wall: steps you can climb, to a hatch in the ceiling
    n = 15
    run = 0.3
    z0 = 0.4
    for k in range(n):
        top = FLOOR + 0.2 * (k + 1)
        zz = z0 + run * k
        block(uid("step"), (-hx + T, FLOOR, zz), (-hx + 1.1, top, zz + run), "wood", 0.0)
        block(uid("riser"), (-hx + T, top - 0.2, zz - 0.012), (-hx + 1.1, top, zz + 0.01), "timber")
        walked("step%d" % k, (-hx + T, 0.0, zz), (-hx + 1.1, top, zz + run))
    for k in range(0, n - 2, 3):
        zz = z0 + run * k + 0.14
        rod(uid("post"), (-hx + 1.15, FLOOR + 0.2 * (k + 1), zz), (-hx + 1.15, FLOOR + 0.2 * (k + 1) + 0.95, zz), 0.03, "timber", 5)
    rod("handrail", (-hx + 1.15, FLOOR + 0.2 + 0.95, z0 + 0.14), (-hx + 1.15, FLOOR + 0.2 * (n - 2) + 0.95, z0 + run * (n - 3) + 0.14), 0.035, "wood", 6)
    block("hatch_frame", (-hx + 0.05, CEIL - 0.1, hz - 1.2), (-hx + 1.05, CEIL, hz - T), "timber")
    block("hatch", (-hx + 0.12, CEIL - 0.07, hz - 1.13), (-hx + 0.98, CEIL - 0.03, hz - T - 0.07), "wood")
    lathe("hatch_ring", [(0.04, 0.0), (0.06, 0.0), (0.06, 0.02), (0.04, 0.02)], (-hx + 0.55, CEIL - 0.1, hz - 0.7), "iron", 6)
    # the radio set on a desk by the east window
    block("desk", (3.65, FLOOR, -1.15), (hx - T - 0.02, 0.8, 1.15), "timber", 0.012)
    block("desk_top", (3.6, 0.8, -1.2), (hx - T, 0.85, 1.2), "wood", 0.012)
    for z in (-0.7, 0.0, 0.7):
        block(uid("drawer"), (3.62, 0.3, z - 0.28), (3.65, 0.7, z + 0.28), "wood")
        block(uid("pull"), (3.6, 0.5, z - 0.05), (3.62, 0.54, z + 0.05), "gold")
    solid("desk", (3.6, 0.0, -1.2), (hx - T, 0.85, 1.2))
    block("radio_body", (3.95, 0.85, -0.55), (4.5, 1.2, 0.45), "iron", 0.015)
    block("radio_face", (3.92, 0.88, -0.5), (3.95, 1.17, 0.4), "copper")
    for i, zz in enumerate((-0.3, 0.0, 0.3)):
        with at(3.9, 1.0, zz, roll=math.pi * 0.5):
            lathe(uid("dial"), [(0.0, 0.0), (0.045, 0.0), (0.04, 0.03), (0.0, 0.03)], (0, 0, 0), "gold", 6)
    block("radio_dial_glow", (3.9, 1.1, -0.38), (3.92, 1.15, 0.38), "lamp")
    box("indicator", (3.9, 0.95, 0.38), (0.03, 0.05, 0.05), "bulb0", 0.0)
    for zz in (-0.35, 0.35):
        lathe(uid("tube"), [(0.0, 0.0), (0.04, 0.0), (0.04, 0.16), (0.0, 0.2)], (4.25, 1.2, zz), "lamp", 5)
    lathe("horn", [(0.0, 0.0), (0.1, 0.0), (0.03, 0.1), (0.03, 0.25), (0.17, 0.5)], (4.3, 0.85, 0.9), "copper", 8)
    box("horn_rim", (4.3, 1.35, 0.9), (0.36, 0.02, 0.36), "gold", 0.0, turn=0.4)
    key = (4.0, 0.85, -0.95)
    block("key_base", (key[0] - 0.12, key[1], key[2] - 0.08), (key[0] + 0.12, key[1] + 0.04, key[2] + 0.08), "iron")
    rod("key_arm", (key[0] - 0.1, key[1] + 0.07, key[2]), (key[0] + 0.1, key[1] + 0.09, key[2]), 0.012, "gold", 5)
    for a in (-0.1, 0.1):
        lathe(uid("ear"), [(0.0, 0.0), (0.05, 0.0), (0.05, 0.03), (0.0, 0.03)], (4.05, 0.85, -0.2 + a), "iron", 6)
    rod("headband", (4.05, 0.88, -0.3), (4.05, 0.88, -0.1), 0.012, "iron", 4)
    rod("aerial_cable", (4.55, 1.2, 0.0), (4.55, CEIL - 0.04, 0.0), 0.015, "dark", 4)
    rod("aerial_run", (4.55, CEIL - 0.04, 0.0), (-hx + 0.55, CEIL - 0.04, hz - 0.7), 0.015, "dark", 4)
    # the tiled stove in the back corner
    block("stove_base", (3.3, FLOOR, 3.7), (hx - T, 0.35, hz - T), "stone", 0.02)
    block("stove_body", (3.4, 0.35, 3.8), (hx - T - 0.05, 2.1, hz - T - 0.05), "tile", 0.03)
    for k in range(4):
        block(uid("band"), (3.37, 0.5 + k * 0.4, 3.77), (hx - T - 0.02, 0.52 + k * 0.4, hz - T - 0.02), "gold")
    block("stove_cap", (3.33, 2.1, 3.73), (hx - T, 2.2, hz - T), "white", 0.02)
    block("stove_door", (3.37, 0.55, 3.95), (3.4, 0.95, 4.35), "iron")
    rod("stove_pipe", (4.2, 2.2, 4.2), (4.2, CEIL, 4.2), 0.07, "iron", 6)
    solid("stove", (3.3, 0.0, 3.7), (hx, 2.2, hz))
    block("stove_bench", (2.2, FLOOR, 3.6), (3.25, FLOOR + 0.45, 4.6), "wood", 0.012)
    solid("stove_bench", (2.2, 0.0, 3.6), (3.25, 0.5, 4.6))
    # the files: pigeon-holes on the back wall, a clock above the stove bench
    block("files", (-0.4, FLOOR, 4.2), (2.0, 2.2, hz - T), "timber", 0.012)
    for r in range(4):
        for c in range(5):
            block(uid("hole"), (-0.3 + c * 0.45, 0.4 + r * 0.45, 4.18), (0.05 + c * 0.45, 0.8 + r * 0.45 - 0.05, 4.2), "dark")
            if (r + c) % 3:
                block(uid("paper"), (-0.28 + c * 0.45, 0.4 + r * 0.45, 4.15), (0.03 + c * 0.45, 0.5 + r * 0.45, 4.18), "white")
    solid("files", (-0.4, 0.0, 4.15), (2.0, 2.2, hz))
    clock_x, clock_y = 2.7, 2.1
    block("clock_case", (clock_x - 0.22, clock_y, hz - T - 0.12), (clock_x + 0.22, clock_y + 0.9, hz - T), "timber", 0.02)
    with at(clock_x, clock_y + 0.62, hz - T - 0.12, pitch=-math.pi * 0.5):
        lathe("clock_face", [(0.0, 0.0), (0.17, 0.0), (0.17, 0.02), (0.0, 0.02)], (0, 0, 0), "white", 12)
    block("pendulum", (clock_x - 0.01, clock_y + 0.08, hz - T - 0.14), (clock_x + 0.01, clock_y + 0.42, hz - T - 0.13), "gold")
    # the valley map on the east wall, the flags in their stand by the door
    block("map", (hx - T - 0.05, 1.4, 1.6), (hx - T, 2.3, 3.0), "white")
    block("map_lake", (hx - T - 0.065, 1.55, 2.0), (hx - T - 0.05, 1.8, 2.4), "sky")
    block("map_wood", (hx - T - 0.065, 1.8, 2.45), (hx - T - 0.05, 2.15, 2.9), "sage")
    box("map_pin", (hx - T - 0.08, 2.0, 2.2), (0.04, 0.06, 0.06), "red", 0.0)
    block("map_frame_t", (hx - T - 0.07, 2.3, 1.55), (hx - T, 2.36, 3.05), "timber")
    block("map_frame_b", (hx - T - 0.07, 1.34, 1.55), (hx - T, 1.4, 3.05), "timber")
    rod("flagpole", (-3.7, FLOOR, -4.4), (-3.7, 3.0, -4.4), 0.025, "wood", 5)
    lathe("flagstand", [(0.0, 0.0), (0.18, 0.0), (0.1, 0.1), (0.0, 0.1)], (-3.7, FLOOR, -4.4), "iron", 6)
    block("flag_sky", (-3.68, 2.4, -4.4 - 0.45), (-3.66, 2.8, -4.4 + 0.0), "sky")
    block("flag_white", (-3.68, 2.4, -4.4 + 0.0), (-3.66, 2.8, -4.4 + 0.45), "white")
    block("flag_white2", (-3.68, 2.0, -4.4 - 0.45), (-3.66, 2.4, -4.4 + 0.0), "white")
    block("flag_sky2", (-3.68, 2.0, -4.4 + 0.0), (-3.66, 2.4, -4.4 + 0.45), "sky")
    solid("flagstand", (-3.9, 0.0, -4.6), (-3.5, 2.5, -4.2))
    # the council table: baize green, a chair at each end taller, three a side
    table_box("council", -1.3, 2.5, 1.75, 2.9, h=0.78, cloth="green")
    for x in (-0.7, 0.6, 1.9):
        block(uid("paper"), (x - 0.15, FLOOR + 0.8, 1.95), (x + 0.15, FLOOR + 0.8 + 0.004, 2.25), "white")
    candle(0.5, FLOOR + 0.8, 2.3)
    candle(1.2, FLOOR + 0.8, 2.3)
    lathe("inkwell", [(0.0, 0.0), (0.035, 0.0), (0.035, 0.05), (0.0, 0.05)], (-0.2, FLOOR + 0.8, 2.6), "dark", 5)
    solid("council", (-1.35, 0.0, 1.7), (2.55, 0.82, 2.95))
    with group("restored_chairs"):
        for x in (-0.7, 0.6, 1.9):
            chair(x, 1.2, 0.0)
            chair(x, 3.45, math.pi)
        chair(-1.9, 2.3, math.pi * 0.5)
        chair(3.2, 2.3, -math.pi * 0.5, tall=True, cushion="red")
        solid("chairs_n", (-1.0, 0.0, 0.95), (2.2, 0.9, 1.45))
        solid("chairs_s", (-1.0, 0.0, 3.2), (2.2, 0.9, 3.7))
        solid("chair_w", (-2.15, 0.0, 2.05), (-1.65, 0.9, 2.55))
        solid("chair_e", (2.95, 0.0, 2.05), (3.45, 1.2, 2.55))
    pendant("a", 0.6, 2.4, 2.3, CEIL, shade="gold")
    pendant("b", 3.9, 2.35, -0.1, CEIL)
    pendant("c", -2.0, 2.4, -2.5, CEIL)
    # --- the attack set: chairs down, papers over the floor, the hatch boarded ---
    with group("attack_chairs"):
        chair(-0.7, 1.2, 0.0, over=True)
        chair(0.6, 1.25, 0.4)
        chair(1.9, 1.2, 0.0)
        chair(-0.7, 3.45, math.pi)
        chair(0.9, 3.0, math.pi, over=True)
        chair(1.9, 3.45, math.pi)
        chair(-1.9, 2.3, math.pi * 0.5)
        chair(3.2, 2.0, -math.pi * 0.2, tall=True, cushion="red", over=True)
        solid("chairs_attack", (-1.2, 0.0, 0.8), (2.3, 0.7, 1.5))
        solid("chairs_attack_s", (0.2, 0.0, 2.9), (1.4, 0.7, 3.7))
        solid("chair_attack_e", (2.7, 0.0, 1.5), (3.7, 0.8, 2.5))
        for k, (px, pz, a) in enumerate(((-0.3, 0.2, 0.3), (-1.4, 0.8, 1.2), (1.5, 1.0, -0.4), (0.1, -1.6, 0.8), (-2.4, -1.2, 2.0),
                                         (2.6, -0.5, 0.2), (1.0, -2.4, 1.0))):
            with at(px, FLOOR + 0.004 + 0.002 * k, pz, a):
                block(uid("spill"), (-0.15, 0, -0.1), (0.15, 0.002, 0.1), "white")
    with group("attack_boards"):
        beam("hatchboard_a", (-hx + 0.3, CEIL - 0.12, hz - 1.3), (-hx + 0.3, CEIL - 0.12, hz - T - 0.02), 0.2, 0.05, "wood")
        beam("hatchboard_b", (-hx + 0.8, CEIL - 0.12, hz - 1.3), (-hx + 0.8, CEIL - 0.12, hz - T - 0.02), 0.2, 0.05, "wood")
        beam("stairplank_a", (-hx + 0.1, FLOOR + 3.0, z0 + run * 14), (-hx + 1.0, FLOOR + 3.3, z0 + run * 14 + 0.35), 0.18, 0.05, "wood")
        beam("stairplank_b", (-hx + 0.1, FLOOR + 3.3, z0 + run * 14), (-hx + 1.0, FLOOR + 3.0, z0 + run * 14 + 0.35), 0.18, 0.05, "wood")
    with group("attack_lights"):
        empty("lamp_radio", (3.7, 1.7, 0.0))


# --- the home --------------------------------------------------------------------------

def tree(x, z, lit=True, tilt=0.0, h=2.0):
    """A small fir: faceted tiers, garland, bulbs (lit or dark), a star."""
    with at(x, 0.0, z, 0.0, roll=tilt):
        lathe(uid("pot"), [(0.0, 0.0), (0.25, 0.0), (0.3, 0.3), (0.0, 0.3)], (0, FLOOR, 0), "red", 6)
        rod(uid("trunk"), (0, FLOOR + 0.2, 0), (0, FLOOR + h, 0), 0.05, "wood", 5)
        tiers = 5
        for k in range(tiers):
            y = FLOOR + 0.3 + k * (h - 0.8) / tiers
            r = 0.85 - k * 0.15
            lathe(uid("tier"), [(0.0, 0.0), (r, 0.0), (r * 0.6, 0.12), (0.0, 0.5)], (0, y, 0), "fir", 8)
            lathe(uid("tier_dn"), [(0.0, 0.0), (r * 0.9, 0.0), (0.0, -0.12)], (0, y, 0), "garland", 8)
        for k in range(14):
            a = k * 2.4
            y = FLOOR + 0.45 + (k * 0.113 % 1.0) * (h - 1.0)
            r = max(0.1, 0.8 - (y - FLOOR) * 0.33) * 0.9
            bulb(math.cos(a) * r, y, math.sin(a) * r, ("bulb%d" % (k % 7)) if lit else "iron", 0.04)
        lathe(uid("star"), [(0.0, 0.0), (0.09, 0.07), (0.0, 0.14), (-0.09, 0.07)], (0, FLOOR + h, 0), "gold" if not lit else "lamp", 4)


def home():
    hx, hz, dx = HOME
    house_lining(hx, hz, dx, front_windows(hx, dx, 7.42807), side_windows(9.919569), dx, plaster="plaster", dado="wood",
                 curtain="red", back_curtain="red")
    # the tiled stove and its bench in the east back corner
    block("stove_base", (2.2, FLOOR, 3.55), (hx - T, 0.3, hz - T), "stone", 0.02)
    block("stove_body", (2.3, 0.3, 3.65), (hx - T - 0.05, 2.0, hz - T - 0.05), "green", 0.03)
    for k in range(4):
        block(uid("band"), (2.27, 0.5 + k * 0.4, 3.62), (hx - T - 0.02, 0.52 + k * 0.4, hz - T - 0.02), "white")
    block("stove_cap", (2.23, 2.0, 3.58), (hx - T, 2.1, hz - T), "white", 0.02)
    block("stove_door", (2.27, 0.5, 3.9), (2.3, 0.9, 4.3), "iron")
    rod("stove_pipe", (3.0, 2.1, 4.2), (3.0, CEIL, 4.2), 0.07, "iron", 6)
    solid("stove", (2.2, 0.0, 3.55), (hx, 2.1, hz))
    block("ofenbank", (1.5, FLOOR, 3.0), (2.15, FLOOR + 0.45, 4.6), "wood", 0.012)
    block("ofenbank_cushion", (1.55, FLOOR + 0.45, 3.1), (2.1, FLOOR + 0.5, 4.5), "red", 0.01)
    solid("ofenbank", (1.5, 0.0, 3.0), (2.15, 0.5, 4.6))
    # the armchair and its little table by the east wall, a rug in the middle of the room
    with at(2.5, 0.0, 0.6, -math.pi * 0.5):
        block("arm_seat", (-0.4, FLOOR, -0.4), (0.4, FLOOR + 0.42, 0.4), "timber", 0.02)
        block("arm_cushion", (-0.34, FLOOR + 0.42, -0.3), (0.34, FLOOR + 0.5, 0.36), "red", 0.02)
        block("arm_back", (-0.4, FLOOR + 0.42, -0.45), (0.4, FLOOR + 1.05, -0.28), "red", 0.025)
        for sx in (-1, 1):
            block(uid("arm_arm"), (sx * 0.36 - 0.05, FLOOR + 0.42, -0.4), (sx * 0.36 + 0.05, FLOOR + 0.65, 0.35), "red", 0.02)
    solid("armchair", (2.05, 0.0, 0.2), (2.95, 1.1, 1.0))
    lathe("sidetable", [(0.0, 0.55), (0.25, 0.55), (0.25, 0.5), (0.04, 0.48), (0.04, 0.0), (0.0, 0.0)], (3.0, FLOOR, 1.7), "wood", 8)
    solid("sidetable", (2.7, 0.0, 1.4), (3.3, 0.7, 2.0))
    candle(3.0, FLOOR + 0.55, 1.7)
    lathe("rug", [(0.0, 0.0), (1.2, 0.0), (1.2, 0.012), (0.0, 0.012)], (0.5, FLOOR, 1.6), "red", 14)
    lathe("rug_ring", [(0.0, 0.0), (0.95, 0.0), (0.95, 0.018), (0.0, 0.018)], (0.5, FLOOR, 1.6), "green", 14)
    lathe("rug_centre", [(0.0, 0.0), (0.55, 0.0), (0.55, 0.024), (0.0, 0.024)], (0.5, FLOOR, 1.6), "ochre", 14)
    # the bookshelf on the west wall, the cuckoo clock and the inner door on the east wall
    block("books_back", (-hx + T, FLOOR, 0.5), (-hx + T + 0.03, 2.0, 2.6), "timber")
    for z in (0.5, 2.57):
        block(uid("books_side"), (-hx + T, FLOOR, z), (-hx + 0.4, 2.0, z + 0.03), "timber")
    block("books_top", (-hx + T, 2.0, 0.5), (-hx + 0.42, 2.05, 2.6), "timber")
    for k, y in enumerate((0.5, 0.95, 1.4, 1.85)):
        block(uid("shelf"), (-hx + T, y, 0.5), (-hx + 0.4, y + 0.03, 2.6), "wood")
        if k < 3:
            book_run(0.55, 2.55, y + 0.03, -hx + 0.22, 0.2, k * 3, along="z")
    solid("books", (-hx, 0.0, 0.5), (-hx + 0.4, 2.0, 2.6))
    block("clock_case", (hx - T - 0.1, 2.3, -0.25), (hx - T, 2.9, 0.25), "timber", 0.02)
    block("clock_roof", (hx - T - 0.14, 2.9, -0.3), (hx - T, 2.98, 0.3), "wood")
    with at(hx - T - 0.11, 2.75, 0.0, roll=math.pi * 0.5):
        lathe("clock_face", [(0.0, 0.0), (0.1, 0.0), (0.1, 0.02), (0.0, 0.02)], (0, 0, 0), "white", 8)
    rod("clock_chain", (hx - T - 0.06, 2.3, 0.1), (hx - T - 0.06, 1.85, 0.1), 0.01, "gold", 4)
    lathe("clock_weight", [(0.0, 0.0), (0.04, 0.0), (0.04, 0.12), (0.0, 0.12)], (hx - T - 0.06, 1.72, 0.1), "iron", 5)
    dz = -1.6
    block("door_in", (hx - T - 0.05, FLOOR, dz - 0.45), (hx - T, 2.15, dz + 0.45), "wood")
    block("door_in_top", (hx - T - 0.07, 2.15, dz - 0.52), (hx - T, 2.23, dz + 0.52), "timber")
    for sg in (-1, 1):
        block(uid("door_jamb"), (hx - T - 0.07, FLOOR, dz + sg * 0.46 - 0.04), (hx - T, 2.15, dz + sg * 0.46 + 0.04), "timber")
    box("door_handle", (hx - T - 0.09, 1.0, dz + 0.35), (0.06, 0.04, 0.12), "gold", 0.0)
    torus_wreath(hx - T - 0.07, 1.65, dz)
    # the dining table in the front corner with four chairs, an advent wreath on it
    table_box("dining", -2.6, -1.0, -2.1, -0.9, cloth="white")
    solid("dining", (-2.65, 0.0, -2.15), (-0.95, 0.82, -0.85))
    advent(-1.8, FLOOR + 0.76 + 0.012, -1.5)
    with group("restored_chairs"):
        chair(-2.25, -2.6, 0.0)
        chair(-1.4, -2.6, 0.0)
        chair(-2.25, -0.4, math.pi)
        chair(-1.4, -0.4, math.pi)
        solid("chairs_home_n", (-2.5, 0.0, -2.85), (-1.15, 0.9, -2.35))
        solid("chairs_home_s", (-2.5, 0.0, -0.65), (-1.15, 0.9, -0.15))
    # the tree in the west back corner, presents under it; a garland over the room
    with group("restored_tree"):
        tree(-2.3, 3.5, True)
        solid("tree", (-3.0, 0.0, 2.8), (-1.6, 1.0, 4.2))
    for k, (px, pz, m, s) in enumerate(((-1.6, 3.0, "red", 0.3), (-2.0, 2.6, "green", 0.25), (-1.35, 3.5, "gold", 0.22), (-2.9, 2.8, "sky", 0.2))):
        block(uid("present"), (px - s * 0.5, FLOOR, pz - s * 0.5), (px + s * 0.5, FLOOR + s * 0.8, pz + s * 0.5), m, 0.01)
        block(uid("ribbon"), (px - s * 0.5 - 0.004, FLOOR + s * 0.35, pz - 0.02), (px + s * 0.5 + 0.004, FLOOR + s * 0.45, pz + 0.02), "white")
    garland("garland_a", (-hx + 0.1, 2.9, -1.2), (hx - 0.1, 2.9, -1.2), 0.3, 10)
    for i in range(9):
        bulb(-hx + 0.4 + i * 0.7, 2.62 + 0.02 * (i % 2), -1.2, "bulb%d" % (i % 7), 0.03)
    # toys: a wooden horse and a drum by the rug
    block("horse_body", (-0.4, FLOOR + 0.3, 3.4), (0.2, FLOOR + 0.5, 3.6), "wood", 0.015)
    block("horse_neck", (0.0, FLOOR + 0.45, 3.4), (0.2, FLOOR + 0.8, 3.6), "wood", 0.015)
    block("horse_head", (0.0, FLOOR + 0.7, 3.38), (0.32, FLOOR + 0.82, 3.62), "wood", 0.012)
    for x in (-0.35, 0.1):
        for z in (3.43, 3.57):
            block(uid("horse_leg"), (x, FLOOR, z - 0.02), (x + 0.04, FLOOR + 0.3, z + 0.02), "timber")
    for sg in (-1, 1):
        lathe(uid("rocker"), [(0.0, 0.0), (0.02, 0.0), (0.02, 0.02), (0.0, 0.02)], (-0.1, FLOOR, 3.5 + sg * 0.1), "timber", 4)
    solid("horse", (-0.45, 0.0, 3.35), (0.35, 0.85, 3.65))
    pendant("a", -1.8, 2.35, -1.5, CEIL)
    with group("restored_lights"):
        pendant("b", 2.2, 2.2, 0.8, CEIL)
        empty("lamp_tree", (-1.4, 1.6, 3.1))
    # --- the attack set: the tree down and dark, the wardrobe against the inner door, chairs over ---
    with group("attack_tree"):
        tree(-2.0, 3.3, False, tilt=1.2)
        solid("tree_down", (-3.2, 0.0, 2.4), (-0.6, 0.9, 4.2))
    with group("attack_chairs"):
        chair(-2.25, -2.6, 0.2, over=True)
        chair(-1.4, -2.55, 0.0)
        chair(-2.1, -0.2, math.pi + 0.3)
        chair(-0.6, -1.1, 1.0, over=True)
        solid("chairs_home_attack", (-2.5, 0.0, -2.85), (-1.15, 0.5, -2.2))
        solid("chair_home_attack_b", (-2.5, 0.0, -0.65), (-1.15, 0.9, -0.15))
        solid("chair_home_attack_c", (-0.95, 0.0, -1.4), (-0.25, 0.5, -0.8))
    with group("attack_wardrobe"):
        block("wardrobe", (hx - T - 0.62, FLOOR, dz - 0.6), (hx - T - 0.04, 2.0, dz + 0.6), "timber", 0.02)
        block("wardrobe_l", (hx - T - 0.66, FLOOR + 0.1, dz - 0.57), (hx - T - 0.62, 1.9, dz - 0.02), "wood")
        block("wardrobe_r", (hx - T - 0.66, FLOOR + 0.1, dz + 0.02), (hx - T - 0.62, 1.9, dz + 0.57), "wood")
        box("wardrobe_knob", (hx - T - 0.68, 1.0, dz - 0.07), (0.04, 0.06, 0.04), "gold", 0.0)
        box("wardrobe_knob2", (hx - T - 0.68, 1.0, dz + 0.07), (0.04, 0.06, 0.04), "gold", 0.0)
        beam("plank_a", (hx - T - 0.7, 0.5, dz - 0.7), (hx - T - 0.7, 1.7, dz + 0.7), 0.16, 0.04, "wood")
        solid("wardrobe", (hx - T - 0.7, 0.0, dz - 0.62), (hx - T - 0.02, 2.0, dz + 0.62))
    with group("attack_lights"):
        empty("lamp_low", (-1.0, 1.0, -1.0))


def torus_wreath(x, y, z):
    """A wreath hung on the east wall at (x, y, z): a ring of rods, a red bow."""
    n = 8
    r = 0.22
    for i in range(n):
        a0, a1 = i * math.tau / n, (i + 1) * math.tau / n
        rod(uid("wreath"), (x, y + math.sin(a0) * r, z + math.cos(a0) * r), (x, y + math.sin(a1) * r, z + math.cos(a1) * r), 0.035, "garland", 4)
    box(uid("wbow"), (x - 0.03, y - r, z), (0.05, 0.12, 0.16), "red", 0.01)


def advent(x, y, z):
    """An advent wreath: a ring of rods with four candles, three flames in the restored state."""
    n = 8
    r = 0.2
    for i in range(n):
        a0, a1 = i * math.tau / n, (i + 1) * math.tau / n
        rod(uid("awreath"), (x + math.cos(a0) * r, y + 0.03, z + math.sin(a0) * r), (x + math.cos(a1) * r, y + 0.03, z + math.sin(a1) * r), 0.03, "garland", 4)
    for i in range(4):
        a = i * math.pi * 0.5 + 0.4
        cx, cz = x + math.cos(a) * r, z + math.sin(a) * r
        lathe(uid("acandle"), [(0.0, 0.0), (0.02, 0.0), (0.018, 0.14), (0.0, 0.13)], (cx, y + 0.04, cz), "red" if i < 3 else "white", 5)
        if i < 3:
            with group("restored_flames"):
                lathe(uid("aflame"), [(0.0, 0.0), (0.012, 0.015), (0.0, 0.06)], (cx, y + 0.18, cz), "lamp", 4)


# --- the church -------------------------------------------------------------------------

NAVE_HX = 5.1
NAVE_HZ = 10.6
NAVE_H = 8.7
PORCH_Z0 = -16.0     # the porch's front wall's inside
PORCH_HX = 2.6
PORCH_H = 4.5
CH_DOOR = (1.9, 3.2)
CHANCEL = 6.2        # the chancel platform starts here
CH_STEP = 0.32


def pointed_pane(x, z, w, y0, y1, tip, inward):
    """A pointed-arch glowing pane on a nave side wall at x, centred on z; `inward` +1 facing +x."""
    pts = [(x, y0, z - w * 0.5), (x, y0, z + w * 0.5), (x, y1, z + w * 0.5), (x, y1 + tip, z), (x, y1, z - w * 0.5)]
    if inward < 0:
        pts = pts[::-1]
    poly(uid("arch"), pts, "window", 0.03)


def church():
    hx, hz = NAVE_HX, NAVE_HZ
    # the nave's floor: flagstones laid chequered, a cobbled border; one solid floor underneath
    block("floor", (-hx - 0.1, -0.3, PORCH_Z0 - 0.1), (hx + 0.1, FLOOR, hz + 0.1), "cobble")
    nx, nz = 8, 17
    sw, sl = 2 * hx / nx, (hz + 10.4) / nz
    for i in range(nx):
        for j in range(nz):
            z0 = -10.4 + sl * j
            if z0 + sl > CHANCEL - 0.0 and z0 < CHANCEL + 4.4:
                continue
            block(uid("slab"), (-hx + sw * i + 0.02, FLOOR, z0 + 0.02), (-hx + sw * (i + 1) - 0.02, FLOOR + 0.006, z0 + sl - 0.02),
                  "stone" if (i + j) % 2 == 0 else "cobble")
    walked("floor", (-hx, -0.4, -10.6), (hx, FLOOR, hz))
    # the porch floor, flagged, through the doorway
    block("porch_floor", (-PORCH_HX - 0.1, -0.3, PORCH_Z0 - 0.3), (PORCH_HX + 0.1, FLOOR + 0.004, -10.4), "stone")
    walked("porch_floor", (-PORCH_HX, -0.4, PORCH_Z0 - 0.3), (PORCH_HX, FLOOR, -10.6))
    # the nave's walls: lined white above a stone dado, pilasters between the windows
    block("nave_w", (-hx - T, FLOOR, -10.6), (-hx + T, NAVE_H, hz), "white")
    block("nave_e", (hx - T, FLOOR, -10.6), (hx + T, NAVE_H, hz), "white")
    block("nave_back", (-hx, FLOOR, hz - T), (hx, NAVE_H, hz + T), "white")
    block("nave_front_w", (-hx, FLOOR, -10.6 - T), (-PORCH_HX, NAVE_H, -10.6 + T), "white")
    block("nave_front_e", (PORCH_HX, FLOOR, -10.6 - T), (hx, NAVE_H, -10.6 + T), "white")
    block("nave_front_top", (-PORCH_HX, 5.0, -10.6 - T), (PORCH_HX, NAVE_H, -10.6 + T), "white")
    block("nave_ceiling", (-hx, NAVE_H - 2 * T, -10.6), (hx, NAVE_H + 0.01, hz), "white")
    for z in (-9.0, -5.0, -1.0, 3.0, 7.0):
        block(uid("tie"), (-hx, NAVE_H - 0.34, z - 0.14), (hx, NAVE_H - 2 * T, z + 0.14), "timber", 0.012)
    block("dado_w", (-hx + T, FLOOR, -10.6), (-hx + T + 0.05, 1.1, hz), "stone")
    block("dado_e", (hx - T - 0.05, FLOOR, -10.6), (hx - T, 1.1, hz), "stone")
    block("dado_back", (-hx, FLOOR, hz - T - 0.05), (hx, 1.1, hz - T), "stone")
    for z in (-10.0, -5.0, 0.0, 5.0, 10.0):
        block(uid("pil"), (-hx + T, FLOOR, z - 0.18), (-hx + T + 0.22, NAVE_H - 0.3, z + 0.18), "stone", 0.012)
        block(uid("pil"), (hx - T - 0.22, FLOOR, z - 0.18), (hx - T, NAVE_H - 0.3, z + 0.18), "stone", 0.012)
    # the windows, seen from inside: pointed, lit, in stone surrounds, leaded
    for x, face in ((-hx + T, 1), (hx - T, -1)):
        for z in (-7.5, -2.5, 2.5, 7.5):
            pointed_pane(x + face * 0.015, z, 1.1, 3.2, 6.2, 0.55, face)
            for (zz0, zz1, ya, yb) in ((z - 0.62, z - 0.55, 3.1, 6.9), (z + 0.55, z + 0.62, 3.1, 6.9), (z - 0.62, z + 0.62, 3.05, 3.2),
                                       (z - 0.02, z + 0.02, 3.2, 6.6), (z - 0.55, z + 0.55, 4.5, 4.55), (z - 0.55, z + 0.55, 5.4, 5.45)):
                a, b = sorted((x, x + face * 0.06))
                block(uid("lead"), (a, ya, zz0), (b, yb, zz1), "stone" if abs(zz1 - zz0) < 0.1 and yb - ya > 1.0 and zz0 != z - 0.02 else "iron")
    # the great window over the altar (the town's pane is behind this wall's face)
    block("altar_window", (-1.5, 2.0, hz - T - 0.02), (1.5, 7.0, hz - T), "window")
    for (a, b, ya, yb) in ((-1.58, -1.5, 1.95, 7.1), (1.5, 1.58, 1.95, 7.1), (-1.58, 1.58, 1.95, 2.0), (-1.58, 1.58, 7.0, 7.1),
                           (-0.03, 0.03, 2.0, 7.0), (-1.5, 1.5, 3.7, 3.76), (-1.5, 1.5, 5.3, 5.36)):
        block(uid("altar_lead"), (a, ya, hz - T - 0.05), (b, yb, hz - T), "stone")
    # the chancel and its step, the altar, a cross and candlesticks, the pulpit
    walked("chancel", (-hx, 0.0, CHANCEL), (hx, CH_STEP, hz))
    walked("chancel_step", (-3.6, 0.0, CHANCEL - 0.45), (3.6, 0.16, CHANCEL))
    block("chancel", (-hx, FLOOR, CHANCEL), (hx, CH_STEP, hz), "stone", 0.012)
    block("chancel_step", (-3.6, FLOOR, CHANCEL - 0.45), (3.6, 0.16, CHANCEL), "stone", 0.012)
    block("carpet_chancel", (-0.7, CH_STEP, CHANCEL), (0.7, CH_STEP + 0.012, 8.0), "red")
    block("altar", (-1.3, CH_STEP, 8.2), (1.3, CH_STEP + 0.92, 9.0), "stone", 0.02)
    block("altar_top", (-1.4, CH_STEP + 0.92, 8.15), (1.4, CH_STEP + 1.0, 9.05), "stone", 0.012)
    block("altar_cloth", (-1.0, CH_STEP + 1.0, 8.15), (1.0, CH_STEP + 1.012, 9.05), "white")
    block("altar_cloth_front", (-1.0, CH_STEP + 0.45, 8.15), (1.0, CH_STEP + 1.0, 8.17), "red")
    block("altar_cloth_gold", (-1.0, CH_STEP + 0.43, 8.15), (1.0, CH_STEP + 0.47, 8.18), "gold")
    solid("altar", (-1.4, 0.0, 8.15), (1.4, CH_STEP + 1.0, 9.05))
    block("cross_post", (-0.05, CH_STEP + 1.01, 8.55), (0.05, CH_STEP + 1.9, 8.62), "gold", 0.01)
    block("cross_arm", (-0.3, CH_STEP + 1.5, 8.55), (0.3, CH_STEP + 1.6, 8.62), "gold", 0.01)
    for sx in (-0.95, 0.95):
        lathe(uid("candlestick"), [(0.0, 0.0), (0.09, 0.0), (0.04, 0.06), (0.03, 0.5), (0.07, 0.55), (0.0, 0.55)],
              (sx, CH_STEP + 1.01, 8.55), "gold", 6)
        candle(sx, CH_STEP + 1.01 + 0.55, 8.55, 0.3)
    # candles on the step and a cluster of votives at the altar's feet
    for sx in (-2.8, 2.8):
        lathe(uid("stand"), [(0.0, 0.0), (0.18, 0.0), (0.05, 0.1), (0.04, 1.3), (0.14, 1.34), (0.0, 1.36)], (sx, CH_STEP, 6.9), "iron", 6)
        for k in range(3):
            candle(sx + (k - 1) * 0.08, CH_STEP + 1.36, 6.9 + (k % 2) * 0.05, 0.25)
        solid("stand_%s" % ("w" if sx < 0 else "e"), (sx - 0.2, 0.0, 6.7), (sx + 0.2, 1.7, 7.1))
    # the pulpit on the north wall: a drum on a post, canopy over
    lathe("pulpit_post", [(0.0, 0.0), (0.22, 0.0), (0.16, 0.3), (0.16, 1.2), (0.0, 1.2)], (-hx + 0.9, FLOOR, 3.5), "wood", 8)
    lathe("pulpit", [(0.0, 0.0), (0.55, 0.0), (0.62, 0.15), (0.62, 0.85), (0.0, 0.85)], (-hx + 0.9, 1.2 + FLOOR, 3.5), "wood", 8)
    lathe("pulpit_rim", [(0.55, 0.85), (0.66, 0.85), (0.66, 0.92), (0.55, 0.92)], (-hx + 0.9, 1.2 + FLOOR, 3.5), "gold", 8)
    lathe("pulpit_canopy", [(0.0, 0.0), (0.7, 0.0), (0.4, 0.2), (0.0, 0.5)], (-hx + 0.9, 3.4, 3.5), "timber", 8)
    rod("pulpit_hang", (-hx + 0.9, 3.9, 3.5), (-hx + 0.9, NAVE_H - 0.2, 3.5), 0.03, "iron", 4)
    solid("pulpit", (-hx + 0.25, 0.0, 2.85), (-hx + 1.55, 2.2, 4.15))
    # the font by the door, stone, with a wooden cover
    lathe("font", [(0.0, 0.0), (0.3, 0.0), (0.2, 0.1), (0.2, 0.7), (0.4, 0.8), (0.42, 1.05), (0.0, 1.05)], (-3.3, FLOOR, -9.3), "stone", 8)
    lathe("font_water", [(0.0, 0.0), (0.34, 0.0), (0.0, 0.0)], (-3.3, FLOOR + 1.0, -9.3), "sky", 8)
    solid("font", (-3.75, 0.0, -9.75), (-2.85, 1.1, -8.85))
    # the pews: nine a side, each a seat, a back, two end boards, a kneeler; the aisle between stays clear
    runner_x = 0.65
    block("runner", (-runner_x, FLOOR, -10.4), (runner_x, FLOOR + 0.012, CHANCEL - 0.45), "red")
    block("runner_edge_w", (-runner_x, FLOOR + 0.012, -10.4), (-runner_x + 0.07, FLOOR + 0.016, CHANCEL - 0.45), "gold")
    block("runner_edge_e", (runner_x - 0.07, FLOOR + 0.012, -10.4), (runner_x, FLOOR + 0.016, CHANCEL - 0.45), "gold")
    zs = [-7.2 + 1.2 * k for k in range(9)]
    toppled_w = (0, 2, 3, 5)    # pews 3 and 4 on the west side lie over under attack; one east
    toppled_e = (1, 4, 6)
    for side, sg in (("w", -1), ("e", 1)):
        for k, z in enumerate(zs):
            over = (k in toppled_w) if sg < 0 else (k in toppled_e)
            if not over:
                pew(side, sg, z, k)
            else:
                with group("restored_pews"):
                    pew(side, sg, z, k)
                with group("attack_pews"):
                    with at(sg * 3.0, 0.0, z + 0.3, 0.0):
                        pew_over(sg, k)
                    solid("pew_over_%s%d" % (side, k), (sg * 3.0 - 1.9, 0.0, z - 0.9), (sg * 3.0 + 1.9, 0.8, z + 0.7))
    # the vestry door in the east wall: shut in both states, barred and blocked under attack
    block("vestry_door", (hx - 0.06, FLOOR, 4.55), (hx, 2.4, 5.85), "timber")
    block("vestry_lintel", (hx - 0.1, 2.4, 4.45), (hx, 2.5, 5.95), "timber")
    with group("attack_barricade"):
        for k, y in enumerate((0.7, 1.3, 1.9)):
            block(uid("bar"), (hx - 0.16, FLOOR + y, 4.3 + 0.05 * k), (hx - 0.06, FLOOR + y + 0.14, 6.1 - 0.05 * k), "wood", 0.01)
        with at(hx - 0.8, 0.0, 5.2, math.pi * 0.5):
            pew_over(1, 7)
        solid("barricade", (hx - 1.4, 0.0, 3.9), (hx - 0.1, 1.0, 6.5))
    # hymn books strewn under attack
    with group("attack_books"):
        for k, (px, pz, a) in enumerate(((-1.8, -3.0, 0.4), (1.5, 0.5, 1.2), (-1.0, 2.0, 2.2), (2.2, -4.5, 0.1), (-2.4, -6.0, 0.9))):
            with at(px, FLOOR + 0.012, pz, a):
                block(uid("hymnal"), (-0.1, 0.0, -0.07), (0.1, 0.03, 0.07), "red" if k % 2 else "green")
    # chandeliers: iron rings hung on chains, candles around
    for k, cz in enumerate((-5.4, 1.2, 4.6)):
        chandelier(0.0, NAVE_H - 0.1, cz, 5.0)
    # wall candles: sconces on the pilasters
    for z in (-7.5, -2.5, 2.5, 7.5):
        for sx, sg in ((-hx + T, 1), (hx - T, -1)):
            block(uid("sconce"), (sx - (0.0 if sg > 0 else 0.1), 2.0, z - 0.04), (sx + (0.1 if sg > 0 else 0.0), 2.05, z + 0.04), "iron")
            candle(sx + sg * 0.09, 2.05, z, 0.2)
    # the porch: lined, a notice board, the stoup, the bell rope
    block("porch_w", (-PORCH_HX - T, FLOOR, PORCH_Z0), (-PORCH_HX + T, PORCH_H, -10.6), "white")
    block("porch_e", (PORCH_HX - T, FLOOR, PORCH_Z0), (PORCH_HX + T, PORCH_H, -10.6), "white")
    block("porch_front_w", (-PORCH_HX, FLOOR, PORCH_Z0 - T), (-CH_DOOR[0] * 0.5, PORCH_H, PORCH_Z0 + T), "white")
    block("porch_front_e", (CH_DOOR[0] * 0.5, FLOOR, PORCH_Z0 - T), (PORCH_HX, PORCH_H, PORCH_Z0 + T), "white")
    block("porch_front_top", (-CH_DOOR[0] * 0.5, CH_DOOR[1], PORCH_Z0 - T), (CH_DOOR[0] * 0.5, PORCH_H, PORCH_Z0 + T), "white")
    block("porch_ceiling", (-PORCH_HX, PORCH_H - 2 * T, PORCH_Z0), (PORCH_HX, PORCH_H + 0.01, -10.6), "white")
    block("porch_beam", (-PORCH_HX, PORCH_H - 0.3, -13.2), (PORCH_HX, PORCH_H - 2 * T, -12.9), "timber")
    block("dado_porch_w", (-PORCH_HX + T, FLOOR, PORCH_Z0), (-PORCH_HX + T + 0.05, 1.1, -10.6), "stone")
    block("dado_porch_e", (PORCH_HX - T - 0.05, FLOOR, PORCH_Z0), (PORCH_HX - T, 1.1, -10.6), "stone")
    block("door_jamb_w", (-CH_DOOR[0] * 0.5 - 0.1, FLOOR, PORCH_Z0 + T), (-CH_DOOR[0] * 0.5, CH_DOOR[1], PORCH_Z0 + T + 0.05), "stone")
    block("door_jamb_e", (CH_DOOR[0] * 0.5, FLOOR, PORCH_Z0 + T), (CH_DOOR[0] * 0.5 + 0.1, CH_DOOR[1], PORCH_Z0 + T + 0.05), "stone")
    block("door_lintel", (-CH_DOOR[0] * 0.5 - 0.1, CH_DOOR[1], PORCH_Z0 + T), (CH_DOOR[0] * 0.5 + 0.1, CH_DOOR[1] + 0.1, PORCH_Z0 + T + 0.05), "stone")
    block("noticeboard", (-PORCH_HX + T, 1.2, -14.4), (-PORCH_HX + T + 0.05, 2.3, -13.0), "timber")
    for i, (zz, yy, wd) in enumerate(((-14.2, 2.0, 0.35), (-13.7, 1.9, 0.3), (-13.3, 2.05, 0.28), (-14.0, 1.5, 0.4))):
        block(uid("notice"), (-PORCH_HX + T + 0.05, yy, zz), (-PORCH_HX + T + 0.06, yy + 0.3, zz + wd), "white")
    lathe("stoup", [(0.0, 0.0), (0.06, 0.0), (0.06, 0.9), (0.2, 1.0), (0.2, 1.1), (0.0, 1.1)], (PORCH_HX - 0.4, FLOOR, -15.4), "stone", 6)
    solid("stoup", (PORCH_HX - 0.65, 0.0, -15.65), (PORCH_HX - 0.15, 1.15, -15.15))
    rod("bell_rope", (1.5, PORCH_H - 0.02, -13.4), (1.5, 1.55, -13.4), 0.025, "wood", 5)
    lathe("bell_sally", [(0.0, 0.0), (0.045, 0.0), (0.05, 0.1), (0.04, 0.3), (0.0, 0.3)], (1.5, 1.3, -13.4), "red", 6)
    lathe("bell_sally_w", [(0.05, 0.12), (0.052, 0.12), (0.052, 0.17), (0.05, 0.17)], (1.5, 1.3, -13.4), "white", 6)
    lathe("bell_knot", [(0.0, 0.0), (0.045, 0.0), (0.0, 0.1)], (1.5, 1.22, -13.4), "wood", 5)
    lathe("rope_hole", [(0.0, 0.0), (0.1, 0.0), (0.1, 0.01), (0.0, 0.01)], (1.5, PORCH_H - 0.012, -13.4), "dark", 6)
    # doorway and its inner curtain (a leather draught-curtain, tied back)
    block("curtain_l", (-0.95 - 0.12, 0.3, PORCH_Z0 + T + 0.04), (-0.95, 3.0, PORCH_Z0 + T + 0.14), "red", 0.02)
    block("curtain_r", (0.95, 0.3, PORCH_Z0 + T + 0.04), (0.95 + 0.12, 3.0, PORCH_Z0 + T + 0.14), "red", 0.02)
    # a lamp or two of the church's own, and the empties
    empty("lamp_porch", (0.0, 3.2, -13.4))
    with group("restored_lights"):
        for name, p in (("nave_a", (0.0, 4.2, -5.6)), ("nave_b", (0.0, 4.2, 1.6)),
                        ("altar", (0.0, 2.6, 7.4))):
            empty("lamp_%s" % name, p)
    with group("attack_lights"):
        empty("lamp_altar_low", (0.0, 1.8, 7.8))
        empty("lamp_nave_low", (0.0, 3.0, -2.0))
    empty("door", (0.0, 0.0, PORCH_Z0 - T))
    empty("inner", (0.0, NAVE_H * 0.5, 0.0), (NAVE_HX, NAVE_H * 0.5, NAVE_HZ))


def _pew_geom(x0, x1, z, k):
    block(uid("pseat"), (x0, FLOOR + 0.42, z - 0.22), (x1, FLOOR + 0.47, z + 0.22), "wood", 0.01)
    block(uid("pback"), (x0, FLOOR + 0.47, z + 0.18), (x1, FLOOR + 1.0, z + 0.24), "wood", 0.01)
    block(uid("prail"), (x0, FLOOR + 0.98, z + 0.14), (x1, FLOOR + 1.04, z + 0.27), "timber", 0.01)
    for x in (x0, x1 - 0.07):
        block(uid("pend"), (x, FLOOR, z - 0.28), (x + 0.07, FLOOR + 1.08, z + 0.28), "timber", 0.012)
    block(uid("pkneel"), (x0 + 0.07, FLOOR, z - 0.42), (x1 - 0.07, FLOOR + 0.1, z - 0.24), "timber", 0.01)
    if k % 3 == 0:
        block(uid("pbook"), (x0 + 0.5, FLOOR + 0.47, z - 0.05), (x0 + 0.68, FLOOR + 0.5, z + 0.04), "red")


def pew(side, sg, z, k):
    """A pew on `sg`'s side of the aisle at z: a seat, a back, end boards, a kneeler, a prayer book now and then."""
    x0, x1 = (0.95, 4.4) if sg > 0 else (-4.4, -0.95)
    _pew_geom(x0, x1, z, k)
    solid("pew_%s%d" % (side, k), (x0, 0.0, z - 0.42), (x1, 1.08, z + 0.28))


def pew_over(sg, k):
    """A pew thrown over, lying skew in the nave (its own frame is the pew's middle, x = its length)."""
    with at(0.0, 0.46, 0.0, 0.25 * sg, pitch=-math.pi * 0.5):
        _pew_geom(-1.7, 1.7, 0.0, k)


def chandelier(x, top, z, y):
    """An iron ring on three chains with eight candles round it."""
    n = 10
    r = 0.7
    for i in range(n):
        a0, a1 = i * math.tau / n, (i + 1) * math.tau / n
        rod(uid("ring"), (x + math.cos(a0) * r, y, z + math.sin(a0) * r), (x + math.cos(a1) * r, y, z + math.sin(a1) * r), 0.03, "iron", 4)
    for a in (0.0, 2.1, 4.2):
        rod(uid("chain"), (x + math.cos(a) * r, y, z + math.sin(a) * r), (x, top, z), 0.012, "iron", 4)
    for i in range(8):
        a = i * math.tau / 8
        candle(x + math.cos(a) * r, y + 0.03, z + math.sin(a) * r, 0.22)
    lathe(uid("boss"), [(0.0, 0.0), (0.1, 0.0), (0.0, 0.12)], (x, y - 0.12, z), "gold", 6)


# --- shared by the Gasthof and the Badehaus --------------------------------------------------

def slab(name, y0, y1, x0, x1, z0, z1, walk=True):
    """A floor between storeys: dark joists under, boards on top, and (walk) the solid you stand on."""
    block(uid(name), (x0, y0, z0), (x1, y1 - 0.04, z1), "plaster")
    block(uid(name + "_boards"), (x0, y1 - 0.04, z0), (x1, y1, z1), "wood")
    if walk:
        walked(name, (x0, y0, z0), (x1, y1, z1))


def upper_lining(y0, y1, hx, hz, front_xs, side_zs, win_y, plaster="plaster", dado="wood", curtain="red", skip_side=(),
                 skip_front=()):
    """The walls, a dado and the lit panes of an upper storey (floor top y0, ceiling y1)."""
    block(uid("uwall_b"), (-hx, y0, hz - T), (hx, y1, hz + T), plaster)
    block(uid("uwall_w"), (-hx - T, y0, -hz), (-hx + T, y1, hz), plaster)
    block(uid("uwall_e"), (hx - T, y0, -hz), (hx + T, y1, hz), plaster)
    block(uid("uwall_f"), (-hx, y0, -hz - T), (hx, y1, -hz + T), plaster)
    dp = 0.03
    dh = y0 + 0.9
    block(uid("udado_b"), (-hx, y0, hz - T - dp), (hx, dh, hz - T), dado)
    block(uid("udado_w"), (-hx + T, y0, -hz), (-hx + T + dp, dh, hz), dado)
    block(uid("udado_e"), (hx - T - dp, y0, -hz), (hx - T, dh, hz), dado)
    block(uid("udado_f"), (-hx, y0, -hz + T), (hx, dh, -hz + T + dp), dado)
    for x in front_xs:
        window_pane(x, -hz, "z", win_y, WINDOW[0], WINDOW[1], -1, skip=skipped(skip_front, "f", x), curtain=curtain)
    for z in side_zs:
        window_pane(-hx, z, "x", win_y, WINDOW[0], WINDOW[1], -1, skip=skipped(skip_side, "w", z), curtain=curtain)
        window_pane(hx, z, "x", win_y, WINDOW[0], WINDOW[1], 1, skip=skipped(skip_side, "e", z), curtain=curtain)


def rail(name, a, b, h=0.95, thick=0.05):
    """A railing: posts every ~0.8 m, a top rail, and a solid (named) so it stops you; a, b are floor points (x, y, z)."""
    d = Vector((b[0] - a[0], 0.0, b[2] - a[2]))
    n = max(1, int(d.length / 0.8))
    for i in range(n + 1):
        t = i / n
        x, z = a[0] + (b[0] - a[0]) * t, a[2] + (b[2] - a[2]) * t
        block(uid("rpost"), (x - 0.03, a[1], z - 0.03), (x + 0.03, a[1] + h, z + 0.03), "wood")
    rod(uid("rrail"), (a[0], a[1] + h, a[2]), (b[0], a[1] + h, b[2]), 0.03, "wood", 5)
    if name:
        solid(name, (min(a[0], b[0]) - thick, a[1], min(a[2], b[2]) - thick), (max(a[0], b[0]) + thick, a[1] + h, max(a[2], b[2]) + thick))


def doorway(x, z, y0, wall="x", w=0.9, h=2.1, leaf=True):
    """A door frame in a partition (running along x at z, or along z at x when wall == 'z'), with its leaf ajar."""
    fw = 0.07
    if wall == "x":
        block(uid("jamb"), (x - w * 0.5 - fw, y0, z - 0.13), (x - w * 0.5, y0 + h + fw, z + 0.13), "timber")
        block(uid("jamb"), (x + w * 0.5, y0, z - 0.13), (x + w * 0.5 + fw, y0 + h + fw, z + 0.13), "timber")
        block(uid("lintel"), (x - w * 0.5 - fw, y0 + h, z - 0.13), (x + w * 0.5 + fw, y0 + h + fw, z + 0.13), "timber")
        if leaf:
            with at(x - w * 0.5 + 0.02, y0, z + 0.14, yaw=-1.25):
                block(uid("leaf"), (0.0, 0.0, -0.02), (w - 0.04, h - 0.02, 0.02), "wood")
                block(uid("leafp"), (0.08, 0.1, 0.0), (w - 0.12, h - 0.14, 0.012), "timber")
                block(uid("handle"), (w - 0.2, 1.0, 0.0), (w - 0.14, 1.05, 0.05), "gold")
    else:
        block(uid("jamb"), (x - 0.13, y0, z - w * 0.5 - fw), (x + 0.13, y0 + h + fw, z - w * 0.5), "timber")
        block(uid("jamb"), (x - 0.13, y0, z + w * 0.5), (x + 0.13, y0 + h + fw, z + w * 0.5 + fw), "timber")
        block(uid("lintel"), (x - 0.13, y0 + h, z - w * 0.5 - fw), (x + 0.13, y0 + h + fw, z + w * 0.5 + fw), "timber")


def partition(name, y0, y1, a, b, along, at_, gaps=(), th=0.2, mat="plaster"):
    """A wall of thickness th from a to b along 'x' (at z = at_) or 'z' (at x = at_), with door gaps [(centre, width)]
    cut out to height 2.1; a solid for each piece."""
    pieces = []
    cur = a
    for c, w in sorted(gaps):
        pieces.append((cur, c - w * 0.5, False))
        pieces.append((c - w * 0.5, c + w * 0.5, True))
        cur = c + w * 0.5
    pieces.append((cur, b, False))
    for k, (s0, s1, gap) in enumerate(pieces):
        if s1 - s0 < 0.02:
            continue
        lo = y0 + 2.1 if gap else y0
        if along == "x":
            p0, p1 = (s0, lo, at_ - th * 0.5), (s1, y1, at_ + th * 0.5)
        else:
            p0, p1 = (at_ - th * 0.5, lo, s0), (at_ + th * 0.5, y1, s1)
        block(uid(name), p0, p1, mat)
        solid("%s_%d" % (name, k), p0, p1)


def bed(name, cx, y0, z_head, w=1.0, length=1.95):
    """A wooden bed with its head to +z at z_head (the wall): frame, headboard, footboard, mattress, a pillow.
    The duvet is the caller's (so a set can put it elsewhere)."""
    x0, x1 = cx - w * 0.5, cx + w * 0.5
    zf = z_head - length
    block(uid("bframe"), (x0, y0 + 0.12, zf), (x1, y0 + 0.36, z_head - 0.03), "wood", 0.01)
    for sx in (x0, x1 - 0.07):
        for sz in (zf, z_head - 0.1):
            block(uid("bleg"), (sx, y0, sz), (sx + 0.07, y0 + 0.14, sz + 0.07), "timber")
    block(uid("bmattress"), (x0 + 0.03, y0 + 0.36, zf + 0.04), (x1 - 0.03, y0 + 0.5, z_head - 0.06), "white", 0.02)
    block(uid("bhead"), (x0 - 0.02, y0 + 0.12, z_head - 0.1), (x1 + 0.02, y0 + 1.3, z_head - 0.03), "wood", 0.015)
    block(uid("bheadtop"), (x0 - 0.05, y0 + 1.3, z_head - 0.12), (x1 + 0.05, y0 + 1.37, z_head - 0.01), "timber", 0.01)
    block(uid("bfoot"), (x0 - 0.02, y0 + 0.12, zf), (x1 + 0.02, y0 + 0.62, zf + 0.07), "wood", 0.015)
    block(uid("bpillow"), (x0 + 0.1, y0 + 0.5, z_head - 0.45), (x1 - 0.1, y0 + 0.62, z_head - 0.12), "white", 0.04)
    solid(name, (x0 - 0.05, y0, zf), (x1 + 0.05, y0 + 0.62, z_head))


def duvet_on(cx, y0, z_head, w=1.0, length=1.95, m="red"):
    """The duvet drawn over a bed, with a white fold at the pillow and a check of white stripes."""
    block(uid("duvet"), (cx - w * 0.5 - 0.02, y0 + 0.5, z_head - length + 0.1), (cx + w * 0.5 + 0.02, y0 + 0.58, z_head - 0.5), m, 0.03)
    block(uid("duvetfold"), (cx - w * 0.5 - 0.03, y0 + 0.575, z_head - 0.62), (cx + w * 0.5 + 0.03, y0 + 0.6, z_head - 0.5), "white", 0.01)
    for i in range(4):
        block(uid("duvetcheck"), (cx - w * 0.5 + 0.1 + i * (w - 0.2) / 4, y0 + 0.581, z_head - length + 0.12),
              (cx - w * 0.5 + 0.1 + i * (w - 0.2) / 4 + 0.05, y0 + 0.586, z_head - 0.64), "white")


def duvet_off(x, y0, z, yaw, m="red"):
    """A duvet pulled off a bed and lying on the floor."""
    with at(x, y0, z, yaw):
        block(uid("duvetd"), (-0.5, 0.0, -0.6), (0.5, 0.1, 0.6), m, 0.04)
        block(uid("duvetdf"), (-0.5, 0.098, -0.6), (0.5, 0.108, -0.45), "white")


def washstand(x, z, y0, yaw=0.0):
    with at(x, y0, z, yaw):
        block(uid("wcabinet"), (-0.31, 0.0, -0.21), (0.31, 0.84, 0.21), "wood", 0.01)
        block(uid("wtop"), (-0.34, 0.84, -0.24), (0.34, 0.88, 0.24), "timber", 0.008)
        lathe(uid("basin"), [(0.0, 0.0), (0.14, 0.0), (0.18, 0.08), (0.0, 0.08)], (0.0, 0.88, 0.0), "white", 8)
        lathe(uid("pitcher"), [(0.0, 0.0), (0.06, 0.0), (0.07, 0.14), (0.04, 0.22), (0.0, 0.22)], (0.2, 0.88, -0.05), "sky", 7)
        block(uid("wmirror"), (-0.2, 1.3, 0.2), (0.2, 1.85, 0.23), "timber")
        block(uid("wglass"), (-0.16, 1.34, 0.19), (0.16, 1.81, 0.205), "sky")
        block(uid("wtowel"), (-0.34, 0.5, -0.24), (-0.31, 0.8, -0.1), "red")


def wardrobe(x, z, y0, yaw=0.0):
    with at(x, y0, z, yaw):
        block(uid("wbody"), (-0.5, 0.0, -0.3), (0.5, 2.0, 0.3), "wood", 0.012)
        block(uid("wcornice"), (-0.55, 2.0, -0.34), (0.55, 2.1, 0.34), "timber", 0.01)
        block(uid("wdoorline"), (-0.01, 0.1, -0.33), (0.01, 1.9, -0.3), "dark")
        for sx in (-0.07, 0.07):
            block(uid("wknob"), (sx - 0.02, 0.95, -0.36), (sx + 0.02, 1.07, -0.3), "gold")
        for sx in (-1, 1):
            block(uid("wpanel"), (sx * 0.25 - 0.17, 0.25, -0.325), (sx * 0.25 + 0.17, 1.8, -0.3), "timber")


def rug(x0, x1, z0, z1, y0, m, trim="white"):
    block(uid("rug"), (x0, y0, z0), (x1, y0 + 0.012, z1), m)
    block(uid("rugtrim"), (x0 + 0.08, y0 + 0.012, z0 + 0.08), (x1 - 0.08, y0 + 0.016, z1 - 0.08), trim)
    block(uid("rugin"), (x0 + 0.16, y0 + 0.016, z0 + 0.16), (x1 - 0.16, y0 + 0.02, z1 - 0.16), m)


def planter_tree(x, z, y0=FLOOR):
    """A tub with a small spruce in it."""
    lathe(uid("tub"), [(0.0, 0.0), (0.2, 0.0), (0.24, 0.4), (0.0, 0.4)], (x, y0, z), "wood", 8)
    for k in range(3):
        lathe(uid("cone"), [(0.0, 0.0), (0.34 - k * 0.08, 0.0), (0.0, 0.5)], (x, y0 + 0.36 + k * 0.3, z), "fir", 7)


def lounger(x, z, yaw, blanket, y0=FLOOR, over=False):
    """A wooden lounger with a cushion, a raised head and a folded blanket, head to -z at yaw 0."""
    if over:
        with at(x, y0 + 0.3, z, yaw, roll=1.45):
            _lounger(blanket)
    else:
        with at(x, y0, z, yaw):
            _lounger(blanket)


def _lounger(blanket):
    block(uid("lframe"), (-0.33, 0.22, -0.95), (0.33, 0.28, 0.95), "wood", 0.01)
    for sx in (-0.27, 0.27):
        for sz in (-0.85, 0.85):
            block(uid("lleg"), (sx - 0.04, 0.0, sz - 0.04), (sx + 0.04, 0.22, sz + 0.04), "wood")
    block(uid("lcushion"), (-0.3, 0.28, -0.5), (0.3, 0.38, 0.92), "white", 0.03)
    with at(0.0, 0.3, -0.5, pitch=0.5):
        block(uid("lhead"), (-0.3, 0.0, -0.5), (0.3, 0.09, 0.0), "white", 0.03)
    block(uid("lblanket"), (-0.31, 0.38, 0.35), (0.31, 0.43, 0.9), blanket, 0.02)


def post_lantern(x, z, h, y0=0.2):
    """A timber post with an iron cap and an unlit lantern; the lit glass is a set of the caller's."""
    block(uid("lpost"), (x - 0.07, y0, z - 0.07), (x + 0.07, y0 + h, z + 0.07), "wood")
    block(uid("lcap"), (x - 0.16, y0 + h, z - 0.16), (x + 0.16, y0 + h + 0.05, z + 0.16), "iron")
    lathe(uid("lroof"), [(0.0, 0.0), (0.22, 0.0), (0.0, 0.14)], (x, y0 + h + 0.38, z), "iron", 4)
    block(uid("lglass"), (x - 0.11, y0 + h + 0.05, z - 0.11), (x + 0.11, y0 + h + 0.38, z + 0.11), "dark")


def stoop(dx, hz, n):
    """A stone stoop outside the door: a landing a hand under the sill and `n` treads down (0.2 each), for a house stood
    on the highest of a sloping bank; the last treads go under the ground where it rises. Walkable."""
    zf = -(hz + WALL + 0.05)
    w = 0.95
    top = FLOOR - 0.02
    block("stoop_landing", (dx - w, top - 1.4, zf - 1.2), (dx + w, top, zf + 0.05), "stone", 0.02)
    walked("stoop_0", (dx - w, top - 1.4, zf - 1.2), (dx + w, top, zf + 0.05))
    z = zf - 1.2
    for k in range(1, n + 1):
        t = top - 0.2 * k
        block(uid("tread"), (dx - w, t - 1.2, z - 0.32), (dx + w, t, z), "stone", 0.02)
        walked("stoop_%d" % k, (dx - w, t - 1.2, z - 0.32), (dx + w, t, z))
        z -= 0.32


# --- the Gasthof -----------------------------------------------------------------------------

GAST = (4.9, 4.7, 2.08)   # half width, half depth, door x (TownHouse at its size 10.4 x 10.0, seed 1)
S2, S3, TOP = 3.7, 6.6, 9.2   # the first and second floors' tops, and the eaves' height (TownHouse: GROUND, UPPER)
CEIL2 = 6.3                   # the first floor's ceiling (the second floor's slab under)
STAIR_X = (3.7, 4.88)         # the first stair's width, along the east wall
HOLE1 = (3.7, 4.9, -4.19, -1.0)    # the first floor's stairwell (x0, x1, z0, z1)
HOLE2 = (-4.9, -1.5, -4.7, -3.6)   # the second floor's


def gasthof():
    global PANE_SET
    hx, hz, dx = GAST
    PANE_SET = "restored_panes"
    house_lining(hx, hz, dx, front_windows(hx, dx, 10.4), side_windows(10.0), dx, plaster="plaster", dado="wood", ceil=CEIL,
                 skip_side=(("e", -3.33), ("e", 0.0)), curtain="red", back_curtain="green", ceiling=False, inner_h=TOP)
    # the first floor's slab with the stairwell, the beams under it
    slab("slab2_w", CEIL, S2, -hx - 0.1, HOLE1[0], -hz - 0.1, hz + 0.1)
    slab("slab2_en", CEIL, S2, HOLE1[0], hx + 0.1, -hz - 0.1, HOLE1[2])
    slab("slab2_es", CEIL, S2, HOLE1[0], hx + 0.1, HOLE1[3], hz + 0.1)
    for z in (-3.0, -1.0, 1.0, 3.0):
        block(uid("beam"), (-hx, CEIL - 0.18, z - 0.1), (HOLE1[0], CEIL, z + 0.1), "timber", 0.01)
    # --- the beer hall ---
    # the first stair, along the east wall, up toward the front
    n1 = 17
    rise1 = (S2 - FLOOR) / n1
    for i in range(1, n1 + 1):
        top = FLOOR + rise1 * i
        zh = 0.4 - 0.27 * (i - 1)
        block(uid("step"), (STAIR_X[0], FLOOR, zh - 0.27), (STAIR_X[1], top, zh), "wood" if i % 2 else "pine_dark")
        block(uid("riser"), (STAIR_X[0], top - rise1, zh - 0.012), (STAIR_X[1], top, zh + 0.01), "timber")
        walked("step%d" % i, (STAIR_X[0], 0.0, zh - 0.27), (STAIR_X[1], top, zh))
    for i in range(1, n1 - 1, 3):
        zh = 0.4 - 0.27 * (i - 1) - 0.13
        rod(uid("spost"), (STAIR_X[0] - 0.04, FLOOR + rise1 * i, zh), (STAIR_X[0] - 0.04, FLOOR + rise1 * i + 0.95, zh), 0.03, "wood", 5)
    rod("handrail1", (STAIR_X[0] - 0.04, FLOOR + rise1 + 0.95, 0.27), (STAIR_X[0] - 0.04, FLOOR + rise1 * (n1 - 1) + 0.95, -4.05), 0.035, "wood", 6)
    # a long table either side of the middle, each with a bench a side
    for name, x0, x1 in (("t1", -3.45, -2.6), ("t2", -1.05, -0.2)):
        table_box(name, x0, x1, -2.6, 1.6)
        solid(name, (x0 - 0.05, 0.0, -2.65), (x1 + 0.05, 0.85, 1.65))
        for k in range(3):
            for dx_ in (0.18, -0.2):
                mug(x0 + (x1 - x0) * 0.5 + dx_, FLOOR + 0.76, -1.9 + k * 1.5, "white" if (k + int(dx_ > 0)) % 2 else "gold")
        candle((x0 + x1) * 0.5, FLOOR + 0.76, -0.4)
    with group("restored_seats"):
        for name, xb, back in (("bw1", -3.85, math.pi * 0.5), ("be1", -2.2, -math.pi * 0.5), ("bw2", -1.45, math.pi * 0.5),
                               ("be2", -0.05, -math.pi * 0.5)):
            with at(xb, 0.0, -0.5, back):
                _bench(4.0)
            solid(name, (xb - 0.2, 0.0, -2.5), (xb + 0.2, 0.95, 1.5))
        table_round(1.55, 2.9, r=0.5)
        solid("stamm", (1.0, 0.0, 2.35), (2.1, 0.8, 3.45))
        for a in (0.3, 1.9, 3.5, 5.1):
            stool(1.55 + math.cos(a) * 0.82, 2.9 + math.sin(a) * 0.82, yaw=a)
        solid("stamm_stools", (0.65, 0.0, 2.0), (2.45, 0.5, 3.8))
    with group("attack_seats"):
        for xb in (-3.85, -1.45):
            with at(xb, 0.24, -0.5, math.pi * 0.5, pitch=-math.pi * 0.5):
                _bench(4.0)
        solid("bench_down_w", (-4.1, 0.0, -2.0), (-3.5, 0.5, 1.4))
        solid("bench_down_m", (-1.75, 0.0, -2.0), (-1.2, 0.5, 1.4))
        with at(-2.2, 0.0, -0.9, math.pi * 0.5 + 0.2):
            _bench(3.0)
        solid("bench_skew", (-2.45, 0.0, -2.3), (-1.95, 0.6, 0.5))
        table_round(1.55, 2.9, r=0.5)
        solid("stamm_a", (1.0, 0.0, 2.35), (2.1, 0.8, 3.45))
        stool(1.55 + math.cos(0.3) * 0.82, 2.9 + math.sin(0.3) * 0.82, yaw=0.3)
        stool(2.6, 2.2, yaw=1.0, over=True)
        stool(0.7, 3.1, yaw=2.0, over=True)
        stool(1.2, 3.8, yaw=0.0, over=True)
        solid("stamm_stools_a", (0.55, 0.0, 1.9), (2.8, 0.5, 3.9))
        for mx, mz in ((-3.0, -2.0), (-1.3, 0.8), (0.9, -1.2), (-3.4, 1.2)):
            mug(mx, FLOOR + 0.002, mz, "white")
    # the tap counter along the back wall, a back-bar of steins, barrels
    block("counter", (-4.6, FLOOR, 3.1), (-0.4, 1.0, 3.8), "timber", 0.015)
    block("counter_top", (-4.7, 1.0, 3.04), (-0.3, 1.06, 3.9), "wood", 0.012)
    rod("footrail", (-4.5, 0.3, 3.0), (-0.5, 0.3, 3.0), 0.025, "gold", 6)
    solid("counter", (-4.7, 0.0, 3.04), (-0.3, 1.06, 3.9))
    for i in range(5):
        lathe(uid("tap"), [(0.0, 0.0), (0.02, 0.0), (0.02, 0.22), (0.0, 0.22)], (-3.6 + i * 0.32, 1.06, 3.5), "gold", 6)
        rod(uid("tapspout"), (-3.6 + i * 0.32, 1.26, 3.5), (-3.6 + i * 0.32, 1.22, 3.35), 0.012, "gold", 4)
        block(uid("taphandle"), (-3.62 + i * 0.32, 1.28, 3.47), (-3.58 + i * 0.32, 1.38, 3.53), "red" if i % 2 else "white")
    block("tap_tower", (-3.9, 1.06, 3.4), (-2.0, 1.3, 3.6), "timber")
    for i, x in enumerate((-4.4, -4.0, -1.6, -1.2, -0.8)):
        mug(x, 1.06, 3.4 + 0.05 * (i % 2), "white" if i % 2 else "gold")
    for k, y in enumerate((1.25, 1.75, 2.25)):
        block(uid("shelf"), (-4.6, y, 4.35), (-0.4, y + 0.04, hz - T), "wood", 0.01)
        for j in range(8):
            x = -4.4 + j * 0.5
            if k == 0:
                bottle(x, y + 0.04, 4.5, ["green", "gold", "sky", "red"][j % 4], 0.26 + 0.04 * (j % 3))
            else:
                mug(x, y + 0.04, 4.5, "gold" if j % 2 else "white")
    for x in (-4.65, -0.45):
        block(uid("bracket"), (x - 0.03, 1.1, 4.35), (x + 0.03, 2.4, hz - T), "timber")
    barrel(0.55, 4.2, y=FLOOR, r=0.34, h=0.85)
    barrel(1.3, 4.25, y=FLOOR, r=0.34, h=0.85)
    solid("barrels", (0.15, 0.0, 3.8), (1.7, 1.05, 4.65))
    for i in range(4):
        stool(-4.0 + i * 0.95, 2.6, h=0.68, r=0.2, seat="red", yaw=i * 0.7)
    solid("barstools", (-4.25, 0.0, 2.35), (-0.8, 0.75, 2.85))
    # the tiled stove on the east wall, the Herrgottswinkel in the back corner
    block("stove_base", (3.88, FLOOR, 1.5), (hx - T, 0.45, 2.8), "stone", 0.02)
    block("stove_body", (3.95, 0.45, 1.58), (hx - T - 0.05, 2.1, 2.72), "green", 0.03)
    for k in range(4):
        block(uid("band"), (3.92, 0.6 + k * 0.4, 1.55), (hx - T - 0.02, 0.62 + k * 0.4, 2.75), "gold")
    block("stove_cap", (3.88, 2.1, 1.5), (hx - T, 2.2, 2.8), "white", 0.02)
    block("stove_door", (3.9, 0.6, 1.95), (3.95, 1.05, 2.35), "iron")
    rod("stove_pipe", (4.4, 2.2, 2.15), (4.4, CEIL, 2.15), 0.07, "iron", 6)
    solid("stove", (3.85, 0.0, 1.5), (hx, 2.2, 2.8))
    with group("restored_flames"):
        block("stove_fire", (3.87, 0.72, 2.0), (3.92, 0.95, 2.3), "ember")
    block("corner_bench_b", (2.3, FLOOR, 4.12), (hx - T, FLOOR + 0.45, 4.62), "wood", 0.012)
    block("corner_bench_e", (4.32, FLOOR, 3.0), (hx - T, FLOOR + 0.45, 4.12), "wood", 0.012)
    block("corner_back", (2.3, FLOOR + 0.45, 4.58), (hx - T, FLOOR + 1.0, 4.64), "timber", 0.01)
    block("corner_table", (3.0, FLOOR + 0.7, 3.1), (3.8, FLOOR + 0.76, 3.9), "wood", 0.012)
    block("corner_table_leg", (3.37, FLOOR, 3.47), (3.43, FLOOR + 0.7, 3.53), "timber")
    solid("corner", (2.3, 0.0, 4.1), (hx, 0.7, hz - T))
    solid("corner_b", (4.3, 0.0, 3.0), (hx, 0.7, 4.1))
    solid("corner_t", (3.0, 0.0, 3.1), (3.8, 0.8, 3.9))
    block("cross_v", (3.4, 1.4, 4.6), (3.46, 2.1, 4.64), "gold")
    block("cross_h", (3.28, 1.85, 4.6), (3.58, 1.9, 4.64), "gold")
    block("hirsch_shelf", (3.0, 1.2, 4.5), (3.9, 1.25, 4.64), "wood")
    candle(3.3, 1.25, 4.56)
    candle(3.65, 1.25, 4.56)
    candle(3.5, FLOOR + 0.76, 3.5)
    # antlers over the bar
    for sg in (-1, 1):
        rod(uid("antler"), (-2.2, 2.55, hz - T - 0.06), (-2.2 + sg * 0.5, 2.9, hz - T - 0.12), 0.02, "white", 4)
        rod(uid("antler"), (-2.2 + sg * 0.3, 2.74, hz - T - 0.1), (-2.2 + sg * 0.4, 3.0, hz - T - 0.14), 0.015, "white", 4)
    block("trophy", (-2.35, 2.3, hz - T - 0.06), (-2.05, 2.6, hz - T), "timber")
    # pendants over the hall (their lamps are the set's), a coat peg board and a rug by the door
    pendant("hall_a", -3.0, 2.35, -1.0, CEIL, light=False)
    pendant("hall_b", -0.6, 2.35, 1.0, CEIL, light=False)
    pendant("hall_c", 1.8, 2.35, 2.9, CEIL, light=False)
    block("coatboard", (3.0, 1.5, -hz + T), (4.0, 1.85, -hz + T + 0.04), "timber")
    for x in (3.15, 3.45, 3.75):
        block(uid("peg"), (x, 1.6, -hz + T + 0.04), (x + 0.04, 1.64, -hz + T + 0.15), "iron")
    block("hall_rug", (0.7, FLOOR, -3.4), (3.2, FLOOR + 0.012, -1.0), "red")
    block("hall_rug_in", (0.85, FLOOR + 0.012, -3.25), (3.05, FLOOR + 0.018, -1.15), "ochre")
    # garlands along the walls (restored: swags; attack: cut, the ends hanging)
    with group("restored_garlands"):
        garland("g_back", (-4.8, 2.95, hz - T - 0.05), (4.8, 2.95, hz - T - 0.05), 0.35, 10)
        garland("g_west", (-hx + T + 0.05, 2.95, -4.6), (-hx + T + 0.05, 2.95, 4.5), 0.35, 8)
        garland("g_front", (-4.8, 2.95, -hz + T + 0.05), (1.1, 2.95, -hz + T + 0.05), 0.3, 6)
    with group("attack_garlands"):
        garland("gc_back", (-4.8, 2.95, hz - T - 0.05), (-2.0, 2.95, hz - T - 0.05), 0.35, 5)
        garland("gc_back2", (1.0, 2.95, hz - T - 0.05), (4.8, 2.95, hz - T - 0.05), 0.25, 5)
        rod(uid("dangle"), (-2.0, 2.95, hz - T - 0.05), (-1.9, 1.7, hz - T - 0.08), 0.03, "garland", 5)
        rod(uid("dangle"), (1.0, 2.95, hz - T - 0.05), (1.1, 2.2, hz - T - 0.08), 0.03, "garland", 5)
        garland("gc_west", (-hx + T + 0.05, 2.95, -4.6), (-hx + T + 0.05, 2.95, -1.0), 0.3, 4)

    # --- the first floor: a landing along the front, two guest rooms behind it ---
    upper_lining(S2, CEIL2, hx, hz, [2.08, 0.0, -2.08], side_windows(10.0), 4.2, curtain="green")
    # the second stair, along the front wall, up toward the west
    n2 = 14
    rise2 = (S3 - S2) / n2
    for j in range(1, n2 + 1):
        top = S2 + rise2 * j
        xh = -0.7 - 0.27 * (j - 1)
        block(uid("step"), (xh - 0.27, S2, -hz + 0.02), (xh, top, -3.6), "wood" if j % 2 else "pine_dark")
        block(uid("riser"), (xh - 0.012, top - rise2, -hz + 0.02), (xh + 0.01, top, -3.6), "timber")
        walked("step2_%d" % j, (xh - 0.27, S2 - 0.3, -hz + 0.02), (xh, top, -3.6))
    rod("handrail2", (-0.6, S2 + rise2 + 0.95, -3.56), (-0.7 - 0.27 * (n2 - 1), S2 + rise2 * (n2 - 1) + 0.95, -3.56), 0.035, "wood", 6)
    for j in range(1, n2 - 1, 3):
        xh = -0.7 - 0.27 * (j - 1) - 0.13
        rod(uid("spost"), (xh, S2 + rise2 * j, -3.56), (xh, S2 + rise2 * j + 0.95, -3.56), 0.03, "wood", 5)
    # the second floor's slab, with its well
    slab("slab3_e", CEIL2, S3, HOLE2[1], hx + 0.1, -hz - 0.1, hz + 0.1)
    slab("slab3_s", CEIL2, S3, -hx - 0.1, HOLE2[1], HOLE2[3], hz + 0.1)
    for z in (-0.2, 1.6, 3.4):
        block(uid("beam"), (-hx, CEIL2 - 0.18, z - 0.1), (hx, CEIL2, z + 0.1), "timber", 0.01)
    # rails round the wells (first floor level, second floor level)
    rail("rail1_w", (3.66, S2, -3.4), (3.66, S2, HOLE1[3] - 0.05))
    rail("rail2_s", (-3.3, S3, HOLE2[3] - 0.04), (HOLE2[1], S3, HOLE2[3] - 0.04))
    rail("rail2_e", (HOLE2[1] + 0.04, S3, HOLE2[3] - 0.04), (HOLE2[1] + 0.04, S3, -hz + 0.05))
    # the landing: a runner, a bench, a spruce in a tub, a pendant
    block("runner", (-3.2, S2, -3.4), (3.2, S2 + 0.012, -1.7), "red")
    block("runner_in", (-3.1, S2 + 0.012, -3.3), (3.1, S2 + 0.018, -1.8), "ochre")
    block("landing_bench", (0.6, S2, -hz + 0.05), (2.8, S2 + 0.45, -hz + 0.5), "wood", 0.012)
    solid("landing_bench", (0.6, S2, -hz), (2.8, S2 + 0.5, -hz + 0.55))
    pendant("up", 0.4, S2 + 2.3, -2.6, CEIL2, light=False)
    planter_tree(3.1, -2.2, y0=S2)
    solid("landing_tree", (2.85, S2, -2.45), (3.35, S2 + 0.5, -1.95))
    # the partitions: the rooms' wall at z = -0.9 with a door each, room A | B at x = -1.7
    partition("part_s2", S2, CEIL2, -hx, hx, "x", -0.9, gaps=[(-3.3, 0.9), (0.0, 0.9)])
    partition("part_ab", S2, CEIL2, -0.8, hz, "z", -1.7)
    doorway(-3.3, -0.9, S2, "x")
    doorway(0.0, -0.9, S2, "x")
    guest_room("a", -3.4, S2, -hx + 0.02, -1.8, k=0)
    guest_room("b", -0.7, S2, -1.6, hx - 0.02, k=1, two=2.3)
    # --- the second floor: the landing at the top of the stair, a suite and a store ---
    upper_lining(S3, TOP, hx, hz, [2.08, 0.0, -2.08], side_windows(10.0), 7.1, curtain="red")
    block("ceil3", (-hx, TOP - 0.04, -hz), (hx, TOP + 0.01, hz), "plaster")
    for z in (-3.0, -1.0, 1.0, 3.0):
        block(uid("beam"), (-hx, TOP - 0.2, z - 0.1), (hx, TOP - 0.04, z + 0.1), "timber", 0.01)
    partition("part_s3", S3, TOP, -hx, hx, "x", -0.9, gaps=[(-2.4, 0.9), (2.6, 0.9)])
    partition("part_cd", S3, TOP, -0.8, hz, "z", 0.6)
    doorway(-2.4, -0.9, S3, "x")
    doorway(2.6, -0.9, S3, "x")
    guest_room("c", -3.4, S3, -hx + 0.02, 0.5, k=2, two=-1.4, y_win=7.1)
    store_room()
    block("runner3", (-1.0, S3, -3.4), (3.4, S3 + 0.012, -1.7), "red")
    planter_tree(3.4, -3.8, y0=S3)
    solid("landing_tree3", (3.15, S3, -4.05), (3.65, S3 + 0.5, -3.55))
    block("landing_chest", (0.0, S3, -hz + 0.05), (1.6, S3 + 0.5, -hz + 0.55), "wood", 0.015)
    solid("landing_chest", (0.0, S3, -hz), (1.6, S3 + 0.55, -hz + 0.6))
    # the lights: three real lamps in the hall and one on the landing; under attack two
    with group("restored_lights"):
        empty("lamp_hall_a", (-2.4, 2.45, -0.5))
        empty("lamp_hall_c", (1.4, 2.45, 2.2))
        empty("lamp_rooms", (-0.9, S2 + 2.4, 1.0))
        empty("lamp_suite", (-2.4, S3 + 2.4, 1.2))
    with group("attack_lights"):
        empty("lamp_hall_low", (-0.6, 2.45, 1.0))
        empty("lamp_rooms_low", (-0.9, S2 + 2.4, 1.0))
    # the windows boarded under attack (planks over five panes), room A's door barricaded
    with group("attack_boards"):
        for x in (-2.08, 0.0, 4.16):
            _board_front(x, hz)
        _board_side(-hx, 0.0)
        _board_side(-hx, 3.33)
    with group("attack_planks"):
        for a, b in (((-3.8, S2 + 0.5, -0.9 - 0.18), (-2.8, S2 + 1.4, -0.9 - 0.18)),
                     ((-3.8, S2 + 1.5, -0.9 - 0.2), (-2.8, S2 + 0.6, -0.9 - 0.2)),
                     ((-3.85, S2 + 1.0, -0.9 - 0.22), (-2.75, S2 + 1.0, -0.9 - 0.22))):
            beam(uid("plank"), a, b, 0.2, 0.05, "wood")
        solid("barricade_a", (-3.85, S2, -1.2), (-2.75, S2 + 2.1, -1.0))
    # outside, over the street: the balcony over the door at the first floor, the sign, garlands, flower boxes
    gasthof_outside(hz, dx)
    stoop(dx, hz, 5)
    PANE_SET = None


def _board_front(x, hz):
    for a, b in ((-0.45, 0.35), (0.35, -0.45)):
        beam(uid("board"), (x - 0.55, SILL + 0.55 + a, -hz + T + 0.1), (x + 0.55, SILL + 0.55 + b, -hz + T + 0.1), 0.18, 0.04, "wood")
    beam(uid("board"), (x - 0.6, SILL + 0.55, -hz + T + 0.12), (x + 0.6, SILL + 0.55, -hz + T + 0.12), 0.16, 0.04, "wood")


def _board_side(xw, z):
    for a in (-0.4, 0.0, 0.4):
        beam(uid("board"), (xw + 0.1, SILL + 0.55 + a, z - 0.55), (xw + 0.1, SILL + 0.55 + a - 0.1, z + 0.55), 0.18, 0.04, "wood")


def guest_room(name, bx, y0, x0, x1, k=0, two=None, y_win=4.2):
    """A guest room behind the partition at z = -0.9: a bed (and a second at x `two`) against the back wall, a washstand,
    a wardrobe, a rug, a candle in the window; the duvets are sets of their own."""
    hz = GAST[1]
    zh = hz - T - 0.02
    bed("bed_%s" % name, bx, y0, zh)
    # the game's Bed (Bed, KerzentalRooms.put): at the middle of the mattress top, one to a guest room
    empty("bed_%s" % name, (bx, y0 + 0.5, zh - 0.975))
    beds = [bx]
    if two is not None:
        bed("bed_%s2" % name, two, y0, zh)
        beds.append(two)
        xm = (bx + two) * 0.5
        block(uid("night"), (xm - 0.2, y0, zh - 0.4), (xm + 0.2, y0 + 0.5, zh - 0.02), "wood", 0.01)
        candle(xm, y0 + 0.5, zh - 0.2)
    with group("restored_duvets"):
        for b in beds:
            duvet_on(b, y0, zh)
    with group("attack_duvets"):
        for i, b in enumerate(beds):
            if i == 0:
                duvet_off(b + 0.8, y0, 0.4, 0.5)
            else:
                duvet_on(b, y0, zh)
    rug(bx - 0.9, bx + 0.9, zh - 3.3, zh - 2.3, y0, "red" if k % 2 == 0 else "green")
    ex = GAST[0]
    if name == "a":
        washstand(-2.25, 3.5, y0, -math.pi * 0.5)
        solid("wash_a", (-2.5, y0, 3.2), (-1.85, y0 + 0.9, 3.8))
        wardrobe(-2.28, 0.3, y0, -math.pi * 0.5)
        solid("ward_a", (-2.6, y0, -0.2), (-1.85, y0 + 2.1, 0.8))
        _sill_candles(-1, y_win, (0.0, 3.33))
    elif name == "b":
        washstand(4.3, 2.4, y0, math.pi * 0.5)
        solid("wash_b", (4.05, y0, 2.1), (4.85, y0 + 0.9, 2.7))
        wardrobe(4.32, 0.6, y0, math.pi * 0.5)
        solid("ward_b", (4.0, y0, 0.05), (4.88, y0 + 2.1, 1.15))
        _sill_candles(1, y_win, (0.0, 3.33))
        block(uid("trunk"), (2.9, y0, 3.6), (3.8, y0 + 0.5, 4.2), "wood", 0.015)
        solid("trunk_b", (2.85, y0, 3.55), (3.85, y0 + 0.55, 4.25))
    else:
        washstand(-4.3, 2.0, y0, math.pi * 0.5)
        solid("wash_c", (-4.55, y0, 1.7), (-3.9, y0 + 0.9, 2.3))
        wardrobe(-4.35, 0.1, y0, math.pi * 0.5)
        solid("ward_c", (-4.65, y0, -0.45), (-3.95, y0 + 2.1, 0.7))
        _sill_candles(-1, y_win, (0.0, 3.33))
        with at(0.0, y0 - FLOOR, 0.0):
            table_round(-0.2, 0.9, r=0.4, h=0.74)
            chair(-0.2, 0.2, 0.0)
            chair(-0.2, 1.6, math.pi)
        solid("table_c", (-0.6, y0, 0.5), (0.2, y0 + 0.8, 1.3))
        solid("chairs_c", (-0.55, y0, 0.0), (0.15, y0 + 0.9, 0.5))
        solid("chairs_c2", (-0.55, y0, 1.3), (0.15, y0 + 0.9, 1.85))


def _sill_candles(side, y_win, zs):
    """A sill under each of a guest room's side windows with a lit candle (two, a pair) on it."""
    x = side * (GAST[0] - T)
    for z in zs:
        block(uid("sill"), (min(x, x - side * 0.2), y_win - 0.04, z - 0.5), (max(x, x - side * 0.2), y_win + 0.03, z + 0.5), "white")
        candle(x - side * 0.1, y_win + 0.03, z - 0.2, h=0.22)
        candle(x - side * 0.1, y_win + 0.03, z + 0.2, h=0.18)


def store_room():
    """The second floor's store (east of the suite): trunks, barrels, crates, linen on shelves."""
    y0 = S3
    for x, z, w in ((1.4, 4.0, 0.9), (2.5, 4.15, 0.7), (3.6, 4.05, 0.9)):
        block(uid("trunk"), (x - w * 0.5, y0, z - 0.3), (x + w * 0.5, y0 + 0.5, z + 0.3), "wood", 0.015)
        block(uid("trunkband"), (x - w * 0.5 - 0.01, y0 + 0.2, z - 0.31), (x + w * 0.5 + 0.01, y0 + 0.25, z + 0.31), "iron")
    solid("trunks", (0.9, y0, 3.65), (4.1, y0 + 0.55, 4.55))
    barrel(4.4, 2.8, y=y0, r=0.3, h=0.75)
    barrel(4.45, 1.9, y=y0, r=0.3, h=0.75)
    solid("barrels3", (4.1, y0, 1.55), (4.75, y0 + 0.8, 3.15))
    for k, y in enumerate((0.9, 1.4, 1.9)):
        block(uid("lshelf"), (4.55, y0 + y, -0.5), (4.85, y0 + y + 0.04, 1.4), "wood", 0.01)
        for j in range(4):
            block(uid("linen"), (4.58, y0 + y + 0.04, -0.4 + j * 0.46), (4.82, y0 + y + 0.22, -0.08 + j * 0.46),
                  "white" if (j + k) % 2 else "sky", 0.02)
    for i in range(3):
        block(uid("crate"), (1.0 + i * 0.7, y0, 1.0), (1.55 + i * 0.7, y0 + 0.5, 1.55), "wood", 0.01)
    solid("crates", (0.95, y0, 0.95), (3.1, y0 + 0.55, 1.6))


def gasthof_outside(hz, dx):
    """The front of the Gasthof, over the street: a balcony over the door at the first floor, its garland, a hanging sign
    on an iron arm, flower boxes. The front wall's outside is z = -hz - WALL; the first floor juts out JETTY."""
    zw = -hz - WALL
    zf = zw - 0.22
    y = S2 - 0.14
    x0, x1 = dx - 1.3, dx + 1.3
    block("balcony_floor", (x0, y, zf - 1.25), (x1, y + 0.14, zf + 0.05), "pine_dark", 0.01)
    for x in (x0 + 0.05, x1 - 0.05):
        block(uid("bpost"), (x - 0.04, y + 0.14, zf - 1.25), (x + 0.04, y + 1.05, zf - 1.17), "wood")
    rod("balcony_rail", (x0 + 0.05, y + 1.05, zf - 1.21), (x1 - 0.05, y + 1.05, zf - 1.21), 0.03, "wood", 5)
    for sx in (x0 + 0.05, x1 - 0.05):
        rod(uid("balcony_rail_side"), (sx, y + 1.05, zf - 1.21), (sx, y + 1.05, zf), 0.03, "wood", 5)
    for i in range(int((x1 - x0) / 0.22) + 1):
        block(uid("baluster"), (x0 + 0.08 + i * 0.22, y + 0.14, zf - 1.23), (x0 + 0.12 + i * 0.22, y + 1.02, zf - 1.19), "wood")
    for i in range(3):
        block(uid("bbracket"), (x0 + 0.3 + i * 0.9, y - 0.4, zf - 0.6), (x0 + 0.36 + i * 0.9, y, zf), "timber")
        rod(uid("bbrace"), (x0 + 0.33 + i * 0.9, y - 0.4, zf), (x0 + 0.33 + i * 0.9, y, zf - 0.9), 0.025, "timber", 4)
    with group("restored_garlands"):
        garland("balcony_garland", (x0 + 0.05, y + 0.95, zf - 1.28), (x1 - 0.05, y + 0.95, zf - 1.28), 0.2, 8)
        garland("door_garland", (x0 - 1.2, 2.75, zw - 0.08), (x1 + 1.2, 2.75, zw - 0.08), 0.45, 10)
    with group("attack_garlands"):
        garland("balcony_garland_c", (x0 + 0.05, y + 0.95, zf - 1.28), (dx - 0.3, y + 0.95, zf - 1.28), 0.2, 4)
        rod(uid("dangle"), (dx - 0.3, y + 0.95, zf - 1.28), (dx - 0.25, y + 0.1, zf - 1.3), 0.03, "garland", 5)
    # the sign: an iron arm, a board hung from it, a gold border and a stag's head
    sx = -1.04
    rod("sign_arm", (sx, 3.0, zw), (sx, 3.0, zw - 1.1), 0.025, "iron", 5)
    rod("sign_brace", (sx, 2.4, zw), (sx, 3.0, zw - 0.8), 0.02, "iron", 4)
    for dz in (-0.35, -0.95):
        rod(uid("sign_chain"), (sx, 3.0, zw + dz), (sx, 2.62, zw + dz), 0.008, "iron", 3)
    block("sign_board", (sx - 0.03, 2.0, zw - 1.1), (sx + 0.03, 2.62, zw - 0.25), "dark", 0.01)
    block("sign_border", (sx - 0.04, 1.97, zw - 1.14), (sx - 0.032, 2.65, zw - 0.21), "gold")
    block("sign_head", (sx - 0.05, 2.1, zw - 0.8), (sx - 0.04, 2.4, zw - 0.55), "gold", 0.02)
    for sg in (-1, 1):
        rod(uid("sign_antler"), (sx - 0.05, 2.4, zw - 0.675 + sg * 0.05), (sx - 0.05, 2.55, zw - 0.675 + sg * 0.22), 0.012, "gold", 4)
    # flower boxes of little spruces under the ground-floor windows
    for x in (-4.16, -2.08, 0.0):
        block(uid("fbox"), (x - 0.5, 0.9, zw - 0.22), (x + 0.5, 1.12, zw), "wood", 0.01)
        for j in range(4):
            lathe(uid("fspruce"), [(0.0, 0.0), (0.12, 0.0), (0.0, 0.3)], (x - 0.38 + j * 0.25, 1.1, zw - 0.11), "fir", 5)


# --- the Badehaus ----------------------------------------------------------------------------

BADE = (5.7, 3.7, 1.0)    # half width, half depth, door x (TownHouse at its size 12 x 8, seed 9)
BACK_DOOR = 1.65          # the back doorway's x, onto the deck
DECK = (-9.5, 9.5, 3.95, 14.3)    # x0, x1, z0, z1: the deck, from the back wall's outside to the lake's edge
POOL = (-5.2, 5.2, 8.8, 11.8)
DECK_Y = FLOOR            # the deck's top: the house floor's


def badehaus():
    global PANE_SET
    hx, hz, dx = BADE
    PANE_SET = "restored_panes"
    house_lining(hx, hz, dx, front_windows(hx, dx, 12.0), side_windows(8.0), 0.0, plaster="plaster", dado="wood", ceil=CEIL,
                 skip_side=(("w", 2.0),), curtain="sage", back_curtain="sage", back_pane=False, back_door=BACK_DOOR)
    PANE_SET = None
    # --- the hall: a bench, robes on pegs, towels on a rack, a rug, a pendant ---
    block("hall_bench", (-5.6, FLOOR, -3.3), (-5.05, FLOOR + 0.45, -1.2), "pine", 0.012)
    for z in (-3.2, -1.3):
        block(uid("benchleg"), (-5.55, FLOOR, z - 0.04), (-5.1, FLOOR + 0.43, z + 0.04), "pine_dark")
    solid("hall_bench", (-5.62, 0.0, -3.35), (-5.0, 0.5, -1.15))
    block("hook_rail", (-hx + T, 1.65, -3.4), (-hx + T + 0.07, 1.72, -1.0), "wood")
    for i in range(4):
        block(uid("robe"), (-hx + T + 0.02, 0.85, -3.2 + i * 0.6), (-hx + T + 0.12, 1.6, -2.95 + i * 0.6), "white" if i % 2 else "sky", 0.03)
        block(uid("hook"), (-hx + T, 1.6, -3.1 + i * 0.6), (-hx + T + 0.1, 1.66, -3.06 + i * 0.6), "gold")
    for k, y in enumerate((1.15, 1.7)):
        block(uid("tshelf"), (hx - T - 0.5, y, -3.3), (hx - T, y + 0.05, -1.2), "pine")
        for i in range(4):
            block(uid("towel"), (hx - T - 0.42, y + 0.05, -3.2 + i * 0.5), (hx - T - 0.05, y + 0.2, -2.8 + i * 0.5),
                  "white" if (i + k) % 2 else "sky", 0.02)
    block("tshelf_post", (hx - T - 0.06, FLOOR, -3.3), (hx - T, 1.7, -3.24), "pine_dark")
    block("tshelf_post2", (hx - T - 0.06, FLOOR, -1.26), (hx - T, 1.7, -1.2), "pine_dark")
    rug(-1.3, 2.2, -3.4, -1.1, FLOOR, "red")
    planter_tree(-4.2, -3.2)
    planter_tree(3.0, -3.1)
    solid("hall_trees", (-4.45, 0.0, -3.45), (-3.95, 0.5, -2.95))
    solid("hall_trees_e", (2.75, 0.0, -3.35), (3.25, 0.5, -2.85))
    pendant("hall", 0.0, 2.35, -2.2, CEIL, light=False)
    # a sign in the hall over the partition, garlands under the ceiling
    block("hall_sign", (-0.8, 2.5, -0.6 - 0.1 - 0.06), (0.8, 3.0, -0.6 - 0.1), "dark", 0.01)
    block("hall_sign_b", (-0.84, 2.46, -0.6 - 0.1 - 0.065), (0.84, 3.04, -0.6 - 0.1 - 0.06), "gold")
    block("hall_sign_t", (-0.6, 2.66, -0.6 - 0.1 - 0.08), (0.6, 2.8, -0.6 - 0.1 - 0.065), "gold")
    garland("hall_garland", (-5.5, 3.1, -hz + T + 0.05), (5.5, 3.1, -hz + T + 0.05), 0.35, 10)
    # --- the partitions: z = -0.6 (hall | rooms), x = -1.95 (sauna | quiet), x = 2.45 (quiet | massage) ---
    partition("part_h", 0.0, CEIL, -hx, hx, "x", -0.6, gaps=[(-3.8, 0.9), (0.6, 1.1), (4.0, 0.9)])
    partition("part_sq", 0.0, CEIL, -0.5, hz, "z", -1.95)
    partition("part_qm", 0.0, CEIL, -0.5, hz, "z", 2.45)
    doorway(-3.8, -0.6, 0.0, "x")
    doorway(0.6, -0.6, 0.0, "x", w=1.1)
    doorway(4.0, -0.6, 0.0, "x")
    stoop(dx, hz, 4)
    sauna()
    quiet_room()
    massage_room()
    deck()
    # the lamps: four real ones restored (hall, sauna, quiet room, massage), two under attack
    with group("restored_lights"):
        empty("lamp_hall", (0.0, 2.45, -2.2))
        empty("lamp_sauna", (-3.5, 2.0, 2.4))
        empty("lamp_quiet", (0.2, 2.5, 1.6))
        empty("lamp_massage", (4.2, 2.3, 1.2))
    with group("attack_lights"):
        empty("lamp_hall_low", (0.0, 2.45, -2.2))
        empty("lamp_quiet_low", (0.2, 2.5, 1.6))
    # the sauna's door barricaded under attack, two hall windows boarded
    with group("attack_planks"):
        for a, b in (((-4.25, 0.5, -0.6 - 0.2), (-3.35, 1.4, -0.6 - 0.2)), ((-4.25, 1.5, -0.6 - 0.22), (-3.35, 0.6, -0.6 - 0.22)),
                     ((-4.3, 1.0, -0.6 - 0.24), (-3.3, 1.0, -0.6 - 0.24))):
            beam(uid("plank"), a, b, 0.2, 0.05, "wood")
        solid("barricade_sauna", (-4.3, 0.0, -0.95), (-3.3, 2.1, -0.75))
    with group("attack_boards"):
        for x in (-3.0, 3.0):
            _board_front(x, hz)
    PANE_SET = None


def sauna():
    hx, hz = BADE[0], BADE[1]
    # pine on the west wall and the partitions, a low pine ceiling over the whole room (2.6 m)
    block("sauna_pine_w", (-hx + T, FLOOR, -0.5), (-hx + T + 0.03, 2.6, hz - T), "pine")
    block("sauna_pine_p", (-1.95 - 0.1 - 0.03, FLOOR, -0.5), (-1.95 - 0.1, 2.6, hz - T), "pine")
    block("sauna_pine_h", (-hx + T, FLOOR, -0.5), (-4.25, 2.6, -0.5 + 0.03), "pine_dark")
    block("sauna_pine_h2", (-3.35, FLOOR, -0.5), (-2.05, 2.6, -0.5 + 0.03), "pine_dark")
    block("sauna_pine_h3", (-4.25, 2.1, -0.5), (-3.35, 2.6, -0.5 + 0.03), "pine_dark")
    block("sauna_ceiling", (-hx + T, 2.6, -0.5), (-1.95 - 0.1, 2.66, hz - T), "pine_dark")
    block("sauna_floor", (-hx + T + 0.03, FLOOR, -0.4), (-2.05, FLOOR + 0.03, hz - T - 0.03), "pine_dark")
    # three tiers along the west wall
    for k, (x0, h) in enumerate(((-4.65, 0.4), (-5.15, 0.8), (-5.65, 1.2))):
        block(uid("tier"), (x0, FLOOR, -0.2), (x0 + 0.5, FLOOR + h, 3.5), "pine", 0.01)
        block(uid("tiertop"), (x0 - 0.01, FLOOR + h, -0.2), (x0 + 0.51, FLOOR + h + 0.04, 3.5), "pine_dark", 0.008)
        walked("tier%d" % k, (x0, FLOOR, -0.2), (x0 + 0.5, FLOOR + h, 3.5))
    # the stove: an iron box under the chimney, stones heaped on it, a rail round it
    block("stove_box", (-3.7, FLOOR, 1.15), (-3.1, FLOOR + 0.8, 1.75), "iron", 0.02)
    block("stove_door", (-3.7 - 0.02, FLOOR + 0.2, 1.3), (-3.7, FLOOR + 0.5, 1.6), "dark")
    with group("restored_flames"):
        block("stove_glow", (-3.7 - 0.03, FLOOR + 0.25, 1.35), (-3.7, FLOOR + 0.45, 1.55), "ember")
    for i in range(7):
        a = i * 0.9
        r = 0.13 + 0.02 * (i % 3)
        for tag, mat in (("restored_flames", "ember"), ("attack_stones", "cobble")):
            with group(tag):
                lathe(uid("stone"), [(0.0, 0.0), (r, 0.0), (r * 0.8, r), (0.0, r * 1.1)],
                      (-3.4 + math.cos(a) * 0.15, FLOOR + 0.8, 1.45 + math.sin(a) * 0.12), mat, 5)
    rod("stove_pipe", (-3.36, FLOOR + 0.8, 1.45), (-3.36, 2.6, 1.45), 0.06, "iron", 6)
    rod("stove_pipe2", (-3.36, 2.66, 1.45), (-3.36, CEIL, 1.45), 0.06, "iron", 6)
    for z in (1.0, 1.9):
        rod(uid("srail"), (-3.8, FLOOR + 0.1, z), (-3.0, FLOOR + 0.1, z), 0.025, "pine_dark", 4)
        rod(uid("srail"), (-3.8, FLOOR + 0.9, z), (-3.0, FLOOR + 0.9, z), 0.025, "pine_dark", 4)
    for x in (-3.8, -3.0):
        for z in (1.0, 1.9):
            rod(uid("spost"), (x, FLOOR, z), (x, FLOOR + 0.9, z), 0.025, "pine_dark", 4)
    solid("sauna_stove", (-3.85, 0.0, 0.9), (-2.95, 1.1, 2.0))
    # a bucket with a ladle, a thermometer board, a small window
    lathe("bucket", [(0.0, 0.0), (0.14, 0.0), (0.17, 0.26), (0.0, 0.26)], (-2.6, FLOOR, 2.2), "wood", 8)
    rod("ladle", (-2.6, FLOOR + 0.26, 2.2), (-2.35, FLOOR + 0.55, 2.2), 0.012, "wood", 4)
    solid("bucket", (-2.8, 0.0, 2.0), (-2.4, 0.5, 2.4))
    block("therm", (-5.0, 1.8, hz - T - 0.04), (-4.8, 2.3, hz - T), "wood")
    block("therm_scale", (-4.93, 1.85, hz - T - 0.045), (-4.87, 2.25, hz - T - 0.04), "white")
    block("therm_mercury", (-4.91, 1.85, hz - T - 0.05), (-4.89, 2.05, hz - T - 0.045), "red")
    window_pane(-3.3, hz, "z", 1.4, 0.6, 0.6, 1, pane="sky")
    block("sauna_towels", (-2.2, 1.4, 1.2), (-2.1, 1.75, 1.7), "white", 0.02)


def quiet_room():
    y = FLOOR
    hz = BADE[1]
    # the big window on the lake: a sky pane over snow, a white frame (a view, not a light)
    block("view_sky", (-1.6, 1.0, hz - T - 0.02), (0.2, 2.3, hz - T - 0.005), "sky")
    block("view_snow", (-1.6, 0.55, hz - T - 0.02), (0.2, 1.0, hz - T - 0.005), "snow")
    for x in (-1.6, -0.7, 0.2):
        block(uid("vframe"), (x - 0.04, 0.5, hz - T - 0.04), (x + 0.04, 2.35, hz - T - 0.005), "white")
    for yy in (0.5, 1.4, 2.3):
        block(uid("vframe"), (-1.64, yy - 0.03, hz - T - 0.04), (0.24, yy + 0.04, hz - T - 0.005), "white")
    block("view_sill", (-1.7, 0.45, hz - T - 0.16), (0.3, 0.5, hz - T), "pine")
    for x in (-1.7, 0.34):
        block(uid("vcurtain"), (x - 0.12, 0.3, hz - T - 0.09), (x + 0.12, 2.5, hz - T - 0.02), "sage", 0.03)
    rug(-1.7, 2.3, 0.3, 3.0, y, "sage")
    with group("restored_loungers"):
        for k, x in enumerate((-1.4, -0.7, 0.0)):
            lounger(x, 2.0, 0.0, "red" if k % 2 == 0 else "green")
        solid("loungers", (-1.75, 0.0, 1.0), (0.35, 0.5, 3.0))
    with group("attack_loungers"):
        lounger(-1.4, 2.0, 0.0, "red", over=True)
        lounger(-0.5, 2.1, 0.3, "green")
        lounger(0.0, 1.5, -0.5, "red", over=True)
        solid("loungers_low", (-1.75, 0.0, 1.0), (0.35, 0.45, 3.0))
        for k, (px, pz, a) in enumerate(((0.9, 2.2, 0.3), (-0.8, 1.0, 1.2), (1.6, 1.4, -0.4))):
            with at(px, y + 0.004 + 0.002 * k, pz, a):
                block(uid("spill"), (-0.2, 0, -0.15), (0.2, 0.003, 0.15), "white")
    # a tea table with candles and cups, two small spruces in tubs
    lathe("tea_table", [(0.0, 0.0), (0.4, 0.0), (0.4, 0.04), (0.06, 0.06), (0.06, 0.5), (0.4, 0.5), (0.4, 0.55), (0.0, 0.55)], (-0.7, y, 0.55), "pine", 8)
    solid("tea_table", (-1.1, 0.0, 0.15), (-0.3, 0.8, 0.95))
    for k, (x, z) in enumerate(((-0.85, 0.55), (-0.55, 0.65))):
        mug(x, y + 0.55, z, "white" if k else "red")
    candle(-0.7, y + 0.55, 0.4)
    planter_tree(-1.5, 3.3)
    planter_tree(2.1, 3.3)
    solid("quiet_trees", (-1.75, 0.0, 3.05), (-1.25, 0.5, 3.55))
    pendant("quiet", 0.2, 2.35, 1.6, CEIL, light=False)
    block("blanket_rack", (-1.8, 1.4, 0.2), (-1.7, 1.45, 1.4), "pine")
    for i in range(3):
        block(uid("blk"), (-1.8, 1.0, 0.3 + i * 0.35), (-1.72, 1.4, 0.55 + i * 0.35), ["red", "sage", "white"][i], 0.02)


def massage_room():
    y = FLOOR
    ex = BADE[0] - T
    # the padded table (north-south), a bolster, a folded sheet
    for sx in (3.55, 4.25):
        for sz in (0.7, 2.5):
            block(uid("mleg"), (sx - 0.04, y, sz - 0.04), (sx + 0.04, y + 0.62, sz + 0.04), "pine_dark")
    block("mtable_frame", (3.4, y + 0.62, 0.55), (4.4, y + 0.7, 2.65), "pine", 0.01)
    block("mtable_pad", (3.42, y + 0.7, 0.58), (4.38, y + 0.84, 2.62), "red", 0.04)
    block("mtable_sheet", (3.44, y + 0.84, 0.62), (4.36, y + 0.86, 2.0), "white", 0.01)
    block("mtable_bolster", (3.5, y + 0.84, 2.3), (4.3, y + 0.96, 2.55), "white", 0.05)
    solid("mtable", (3.35, 0.0, 0.5), (4.45, 0.9, 2.7))
    # a tray of hot stones on a side table, and a brazier of them (glowing when restored, cold under attack)
    block("tray_table", (4.9, y, 0.5), (5.45, y + 0.65, 1.3), "pine", 0.012)
    block("tray", (4.92, y + 0.65, 0.52), (5.43, y + 0.69, 1.28), "iron", 0.01)
    solid("tray_table", (4.85, 0.0, 0.45), (5.5, 0.75, 1.35))
    stones = [(5.05 + 0.15 * (i % 3), 0.65 + 0.16 * (i // 3)) for i in range(6)]
    with group("restored_stones"):
        for i, (sx, sz) in enumerate(stones):
            lathe(uid("hstone"), [(0.0, 0.0), (0.075, 0.0), (0.06, 0.045), (0.0, 0.05)], (sx, y + 0.69, sz), "ember" if i % 2 == 0 else "cobble", 6)
        lathe("brazier_stones", [(0.0, 0.0), (0.3, 0.0), (0.24, 0.12), (0.0, 0.16)], (5.05, y + 0.72, 3.2), "ember", 7)
    with group("attack_stones"):
        for i, (sx, sz) in enumerate(stones):
            lathe(uid("cstone"), [(0.0, 0.0), (0.075, 0.0), (0.06, 0.045), (0.0, 0.05)], (sx, y + 0.69, sz), "cobble", 6)
        lathe("brazier_cold", [(0.0, 0.0), (0.3, 0.0), (0.24, 0.12), (0.0, 0.16)], (5.05, y + 0.72, 3.2), "cobble", 7)
        for sx, sz in ((4.2, 3.3), (3.6, 3.6), (4.8, 2.6)):
            lathe(uid("fstone"), [(0.0, 0.0), (0.08, 0.0), (0.06, 0.05), (0.0, 0.05)], (sx, y, sz), "cobble", 6)
    lathe("brazier_bowl", [(0.0, 0.0), (0.34, 0.0), (0.4, 0.2), (0.0, 0.2)], (5.05, y + 0.55, 3.2), "iron", 8)
    for a in (0.3, 2.4, 4.5):
        rod(uid("brazier_leg"), (5.05 + math.cos(a) * 0.3, y + 0.58, 3.2 + math.sin(a) * 0.3),
            (5.05 + math.cos(a) * 0.36, y, 3.2 + math.sin(a) * 0.36), 0.03, "iron", 4)
    solid("brazier", (4.7, 0.0, 2.85), (5.4, 0.8, 3.55))
    # oils on a shelf, towels on a stool, candles, a rug
    block("oil_shelf", (ex - 0.28, 1.5, 2.6), (ex, 1.55, 3.55), "pine")
    for i in range(5):
        bottle(ex - 0.14, 1.55, 2.7 + i * 0.17, ["gold", "green", "sky", "red", "gold"][i], 0.2 + 0.03 * (i % 3))
    stool(2.95, 3.7, h=0.46, r=0.2, seat="wood", yaw=0.4)
    for i in range(4):
        block(uid("mtowel"), (2.77, y + 0.46 + i * 0.07, 3.52), (3.13, y + 0.52 + i * 0.07, 3.88), "white" if i % 2 else "sky", 0.015)
    solid("mstool", (2.73, 0.0, 3.45), (3.17, 0.75, 3.95))
    candle(ex - 0.14, 1.55, 3.4)
    candle(ex - 0.14, 1.55, 2.8)
    block("wsill", (ex - 0.14, 1.0, 1.7), (ex, 1.04, 2.3), "pine")
    candle(ex - 0.07, 1.04, 1.85)
    candle(ex - 0.07, 1.04, 2.15)
    rug(2.9, 4.9, 0.2, 3.0, y, "red")
    pendant("massage", 4.2, 2.35, 1.2, CEIL, light=False)
    pendant("massage_b", 3.2, 2.45, 2.7, CEIL, light=False)


def deck():
    y = DECK_Y
    x0, x1, z0, z1 = DECK
    px0, px1, pz0, pz1 = POOL

    def planks(name, a0, a1, b0, b1):
        block(uid(name), (a0, y - 2.0, b0), (a1, y - 0.02, b1), "timber")   # down into the bank: the ground slopes away
        block(uid(name + "_top"), (a0, y - 0.02, b0), (a1, y, b1), "pine_dark")
        walked(name, (a0, y - 0.4, b0), (a1, y, b1))
    # the sill of the back doorway, across the wall's thickness, joining the hall's floor to the deck
    block("back_sill", (BACK_DOOR - 0.62, y - 0.3, BADE[1] - 0.2), (BACK_DOOR + 0.62, y, z0 + 0.1), "stone", 0.01)
    walked("back_sill", (BACK_DOOR - 0.62, y - 0.4, BADE[1] - 0.2), (BACK_DOOR + 0.62, y, z0 + 0.1))
    planks("deck_a", x0, x1, z0, pz0)
    planks("deck_bw", x0, px0, pz0, pz1)
    planks("deck_be", px1, x1, pz0, pz1)
    planks("deck_c", x0, x1, pz1, z1)
    nb = int((x1 - x0) / 0.6)
    for i in range(nb + 1):
        x = x0 + (x1 - x0) * i / nb
        for a0, a1 in ((z0, pz0), (pz1, z1)):
            block(uid("seam"), (x - 0.012, y, a0), (x + 0.012, y + 0.004, a1), "wood")
    # the pool: a dark basin, water just under the deck's top, a stone kerb, boulders with snow on them
    block("pool_basin", (px0, y - 0.5, pz0), (px1, y - 0.25, pz1), "dark")
    block("pool_water", (px0 + 0.3, y - 0.25, pz0 + 0.3), (px1 - 0.3, y + 0.14, pz1 - 0.3), "water")   # a hand under the kerb
    kerb = 0.34
    block("kerb_n", (px0 - 0.1, y, pz0 - 0.1), (px1 + 0.1, y + 0.3, pz0 + kerb), "stone", 0.02)
    block("kerb_s", (px0 - 0.1, y, pz1 - kerb), (px1 + 0.1, y + 0.3, pz1 + 0.1), "stone", 0.02)
    block("kerb_w", (px0 - 0.1, y, pz0), (px0 + kerb, y + 0.3, pz1), "stone", 0.02)
    block("kerb_e", (px1 - kerb, y, pz0), (px1 + 0.1, y + 0.3, pz1), "stone", 0.02)
    solid("pool", (px0 - 0.1, y - 0.4, pz0 - 0.1), (px1 + 0.1, y + 0.45, pz1 + 0.1))
    n = int((px1 - px0) / 1.05)
    for i in range(n + 1):
        x = px0 + 0.3 + i * (px1 - px0 - 0.6) / n
        for side, z in (("n", pz0 - 0.02), ("s", pz1 + 0.02)):
            r = 0.38 + 0.12 * ((i * 7 + (3 if side == "s" else 0)) % 4) / 3.0
            _boulder(x + 0.1 * ((i * 5) % 3 - 1), y + 0.28, z + 0.05 * ((i * 3) % 3 - 1), r, i + (4 if side == "s" else 0))
    zc = (pz0 + pz1) * 0.5
    for sx, z in ((px0 - 0.05, zc - 0.5), (px0 - 0.05, zc + 0.5), (px1 + 0.05, zc - 0.5), (px1 + 0.05, zc + 0.5)):
        _boulder(sx, y + 0.28, z, 0.42, int(sx * 3 + z * 7))
    # two round hot tubs, with a step each
    _tub("tub_a", -7.7, 9.8, 1.3, 1.0)
    _tub("tub_b", 7.7, 10.0, 1.3, 0.95)
    # loungers on the deck (upright; overturned under attack), a bench
    with group("restored_loungers"):
        lounger(-2.9, 6.0, 0.0, "sage", y0=y)
        lounger(-2.0, 6.0, 0.0, "red", y0=y)
        solid("deck_loungers", (-3.4, y, 5.0), (-1.5, y + 0.5, 7.0))
    with group("attack_loungers"):
        lounger(-2.9, 6.0, 0.4, "sage", y0=y, over=True)
        lounger(-1.8, 6.3, -0.3, "red", y0=y)
        solid("deck_loungers_low", (-3.5, y, 5.0), (-1.3, y + 0.45, 7.2))
    block("deck_bench", (7.7, y, 4.8), (9.2, y + 0.45, 5.3), "pine", 0.012)
    solid("deck_bench", (7.65, y, 4.75), (9.25, y + 0.5, 5.35))
    # lantern posts along the lake's edge and by the door; the lantern glass lit when restored, dark under attack
    posts = [(-8.0, 13.9), (-4.0, 13.9), (0.0, 13.9), (4.0, 13.9), (8.0, 13.9), (-3.4, 4.5), (6.0, 4.5)]
    for x, z in posts:
        post_lantern(x, z, 2.0, y0=y)
    with group("restored_lanterns"):
        for x, z in posts:
            block(uid("lglow"), (x - 0.12, y + 2.07, z - 0.12), (x + 0.12, y + 2.4, z + 0.12), "lamp")
    with group("attack_lanterns"):
        for i, (x, z) in enumerate(posts):
            if i in (2, 5):
                block(uid("lglow"), (x - 0.12, y + 2.07, z - 0.12), (x + 0.12, y + 2.4, z + 0.12), "lamp")
    # the rail along the lake's edge and the deck's ends; snow banked round the deck's rim
    rail("deck_rail_a", (x0 + 0.1, y, z1 - 0.1), (x1 - 0.1, y, z1 - 0.1), h=0.9)
    rail("deck_rail_w", (x0 + 0.1, y, z0 + 0.1), (x0 + 0.1, y, z1 - 0.1), h=0.9)
    rail("deck_rail_e", (x1 - 0.1, y, z0 + 0.1), (x1 - 0.1, y, z1 - 0.1), h=0.9)
    mounds = [(-10.2 + i * 1.3, 15.1 + 0.4 * ((i * 5) % 3), 0.9 + 0.25 * ((i * 3) % 3)) for i in range(16)]
    mounds += [(x0 - 1.0 - 0.4 * (i % 2), 5.0 + i * 1.7, 0.8 + 0.2 * (i % 3)) for i in range(5)]
    mounds += [(x1 + 1.0 + 0.4 * (i % 2), 5.0 + i * 1.7, 0.8 + 0.2 * (i % 3)) for i in range(5)]
    for mx, mz, r in mounds:
        lathe(uid("mound"), [(0.0, -0.1), (r, -0.1), (r * 0.8, r * 0.3), (r * 0.4, r * 0.5), (0.0, r * 0.52)], (mx, y - 0.1, mz), "snow", 6)
    # steam: over the pool, over each tub; thin under attack
    with group("restored_steam"):
        empty("steam_pool", ((px0 + px1) * 0.5, y + 0.25, zc), (4.6, 0.05, 1.3))
        empty("steam_tub_a", (-7.7, y + 1.05, 9.8), (1.0, 0.05, 1.0))
        empty("steam_tub_b", (7.7, y + 1.0, 10.0), (1.0, 0.05, 1.0))
    with group("attack_steam"):
        empty("steam_thin_pool", (2.0, y + 0.25, zc), (1.8, 0.05, 1.0))
        empty("steam_thin_tub", (-7.7, y + 1.05, 9.8), (0.6, 0.05, 0.6))


def _boulder(x, y, z, r, k):
    """A rough boulder: a squat lathe, snow on its crown."""
    rr = r * (0.9 + 0.2 * ((k * 5) % 3) / 2.0)
    lathe(uid("boulder"), [(0.0, 0.0), (rr, 0.0), (rr * 1.12, rr * 0.45), (rr * 0.8, rr * 0.9), (0.0, rr * 1.0)], (x, y - rr * 0.3, z),
          "stone" if k % 2 else "cobble", 5 + k % 2)
    lathe(uid("boulder_snow"), [(0.0, 0.0), (rr * 0.8, 0.0), (rr * 0.6, rr * 0.28), (0.0, rr * 0.36)], (x, y - rr * 0.3 + rr * 0.72, z), "snow", 5 + k % 2)


def _tub(name, x, z, r, h):
    y = DECK_Y
    lathe(uid("tubwall"), [(r, 0.0), (r, h)], (x, y, z), "wood", 12)
    lathe(uid("tubwall_in"), [(r - 0.1, h), (r - 0.1, 0.0)], (x, y, z), "pine", 12)
    lathe(uid("tubrim"), [(r - 0.12, h), (r + 0.03, h), (r + 0.03, h + 0.04), (r - 0.12, h + 0.04)], (x, y, z), "pine", 12)
    for k in (0.25, 0.72):
        lathe(uid("tubhoop"), [(r + 0.012, h * k - 0.03), (r + 0.03, h * k - 0.03), (r + 0.03, h * k + 0.03), (r + 0.012, h * k + 0.03)],
              (x, y, z), "iron", 12)
    lathe(uid("tubwater"), [(0.0, 0.0), (r - 0.1, 0.0)], (x, y + h - 0.17, z), "water", 12)
    lathe(uid("tubfloor"), [(0.0, 0.0), (r - 0.1, 0.0)], (x, y + 0.02, z), "pine_dark", 12)
    block(uid("tubstep"), (x - 0.55, y, z - r - 0.62), (x + 0.55, y + 0.4, z - r - 0.05), "pine", 0.012)
    block(uid("tubstep2"), (x - 0.55, y + 0.4, z - r - 0.35), (x + 0.55, y + 0.46, z - r), "pine_dark", 0.01)
    solid(name, (x - r, y, z - r), (x + r, y + h + 0.05, z + r))
    solid(name + "_step", (x - 0.55, y, z - r - 0.62), (x + 0.55, y + 0.46, z - r))


# --- assembly -----------------------------------------------------------------------------

ROOMS = {"church": (church, "Church"), "inn": (inn, "Inn"), "rathaus": (rathaus, "Rathaus"), "home": (home, "Home"),
         "gasthof": (gasthof, "Gasthof"), "badehaus": (badehaus, "Badehaus")}
# Where each room's preview render stands and looks: (eye (Godot), yaw deg).
VIEWS = {"church": ((0.0, 1.6, -10.0), 180), "inn": ((2.875, 1.6, -3.8), 200), "rathaus": ((-2.0, 1.6, -3.9), 160),
         "home": ((0.93, 1.6, -3.7), 185), "gasthof": ((2.08, 1.6, -3.9), 200), "badehaus": ((1.0, 1.6, -3.1), 190)}


def finish(name):
    """Bakes the modifiers, joins each set's parts by material, parents everything under its set's empty."""
    sets = {}
    for ob, tag in PARTS:
        sets.setdefault(tag, []).append(ob)
    joined = {}
    for tag, obs in sets.items():
        bpy.ops.object.select_all(action="DESELECT")
        for ob in obs:
            bpy.context.view_layer.objects.active = ob
            for mod in list(ob.modifiers):
                ob.select_set(True)
                bpy.ops.object.modifier_apply(modifier=mod.name)
        bpy.ops.object.select_all(action="DESELECT")
        for ob in obs:
            ob.select_set(True)
        bpy.context.view_layer.objects.active = obs[0]
        bpy.ops.object.join()
        j = bpy.context.view_layer.objects.active
        j.name = name if tag is None else "%s_%s" % (name, tag)
        j.data.name = j.name
        joined[tag] = j
    tris = {}
    for tag, j in joined.items():
        tris[tag] = sum(len(p.vertices) - 2 for p in j.data.polygons)
    parents = {}
    for tag in set(list(joined) + [t for _, t in EMPTIES]):
        if tag is None:
            continue
        p = bpy.data.objects.new(tag, None)
        bpy.context.collection.objects.link(p)
        parents[tag] = p
    for tag, j in joined.items():
        if tag is not None:
            j.parent = parents[tag]
    for ob, tag in EMPTIES:
        if tag is not None:
            ob.parent = parents[tag]
    return tris


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out = argv[0] if argv else "."
    rooms = [a for a in argv[1:] if a in ROOMS] or list(ROOMS)
    for room in rooms:
        global XF, TAG
        XF = Matrix.Identity(4)
        TAG = None
        PARTS.clear()
        EMPTIES.clear()
        TAGS.clear()
        _N[0] = 0
        bpy.ops.wm.read_factory_settings(use_empty=True)
        make, name = ROOMS[room]
        make()
        tris = finish(name)
        print("%s triangles %s, sets %s" % (room.upper(), tris, sorted(t for t in tris if t)))
        bpy.ops.export_scene.gltf(filepath="%s/%s.glb" % (out, room), export_format="GLB", export_yup=True,
                                  export_apply=True, use_selection=False)
        if "render" in argv:
            render(out, room)


def render(out, room):
    scene = bpy.context.scene
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    scene.collection.objects.link(cam)
    eye, yaw = VIEWS[room]
    cam.location = G(*eye)
    cam.rotation_euler = (math.radians(86), 0.0, math.radians(yaw))
    cam.data.lens = 18
    scene.camera = cam
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 3.0
    scene.collection.objects.link(sun)
    sun.rotation_euler = (math.radians(50), 0.0, math.radians(30))
    world = bpy.data.worlds.new("w")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.6, 0.55, 0.5, 1.0)
    scene.world = world
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.color_type = "MATERIAL"
    scene.render.resolution_x = 1280
    scene.render.resolution_y = 720
    scene.render.filepath = "%s/blender_%s.png" % (out, room)
    bpy.ops.render.render(write_still=True)


main()
