# Kindl's deer: CDmir's CC0 stag and doe (OpenGameArt "Old Deer Male" deer1.blend and "Deer Female" doe.blend)
# made ready for the game. Re-run from the command line (tools/blender/README.md):
#   blender -b --factory-startup --disable-autoexec <deer1.blend or doe.blend> --python deer_rig.py -- <stag|doe> <out dir> [render]
# What it does:
#   - drops the author's plane, camera and lamps, and keeps the 31-bone IK rig as it is;
#   - colours the deer from a palette ramp, not the painted textures: every vertex gets one UV that picks a colour
#     along DeerPalette's body ramp (hoof, dark leg, back, coat, belly, rump patch, muzzle), so the regions blend
#     softly and the game can dress each deer from a seed (src/npc/deer_palette.gd holds the same ramp and rows);
#   - joins body, head, eyes and antlers into one mesh with one material;
#   - scales the deer to metres (the stag's withers 1.35 m, the doe's 1.1 m) with the armature's own scale;
#   - makes the clips: Idle, Look, Graze, Gallop and Die are the author's, Walk is made here from the IK foot
#     controllers (a four-beat lateral walk), then bakes them all into one GLB with the clips named for the game.
import bpy, math, sys, os
from mathutils import Vector, Matrix

ARGS = sys.argv[sys.argv.index("--") + 1:]
TAG, OUT = ARGS[0], ARGS[1]
RENDER = "render" in ARGS
os.makedirs(OUT, exist_ok=True)

# The author's clips, by the game's names. The stag has Die.000/.001, the doe .000-.002 (the same fall).
CLIPS = {"Idle": "Idle.000", "Look": "LookAround.000", "Graze": "Eat.001", "Gallop": "Run", "Die": "Die.000"}
# Withers over the ground, m, once scaled (red deer: a hind about 1.1 m, a stag 1.35 m).
WITHERS = {"stag": 1.35, "doe": 1.1}

# The ramp's stops along the body's one coordinate t in 0..1 (the same in DeerPalette):
T_MUZZLE, T_HOOF, T_LEG, T_BACK, T_COAT, T_BELLY, T_RUMP = 0.0, 0.1, 0.22, 0.34, 0.5, 0.8, 1.0
# Palette rows (top-down in the image) and width, as DeerPalette.
ROW_BODY, ROW_ANTLER, ROW_EYE, ROWS, WIDTH = 7, 6, 5, 8, 64
# Colours for the Blender preview only (the game's are DeerPalette's).
PREVIEW_STOPS = [(T_MUZZLE, "2a1f18"), (T_HOOF, "1d1712"), (T_LEG, "3d291b"), (T_BACK, "4f3523"),
                 (T_COAT, "6f4a30"), (T_BELLY, "c4b08c"), (T_RUMP, "d8c9a6")]
PREVIEW_ANTLER = [(0.0, "5e4632"), (1.0, "d3c6a6")]


def srgb(h):
    return [int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]


def ramp(stops, t):
    for (t0, c0), (t1, c1) in zip(stops, stops[1:]):
        if t <= t1:
            k = 0.0 if t1 == t0 else (t - t0) / (t1 - t0)
            a, b = srgb(c0), srgb(c1)
            return [a[i] + (b[i] - a[i]) * k for i in range(3)]
    return srgb(stops[-1][1])


def uv_row(row):
    return 1.0 - (row + 0.5) / ROWS


def uv_u(t):
    return (0.5 + t * (WIDTH - 1)) / WIDTH


def smooth(a, b, x):
    k = max(0.0, min(1.0, (x - a) / (b - a)))
    return k * k * (3 - 2 * k)


def clean():
    # the author's actions keep their names under src_, so ours can be called Idle, Walk...
    for a in list(bpy.data.actions):
        a.name = "src_" + a.name
    for o in list(bpy.data.objects):
        if o.type in ("CAMERA", "LIGHT") or o.name.startswith("Plane"):
            bpy.data.objects.remove(o, do_unlink=True)
    arm = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
    if arm.animation_data:
        for t in list(arm.animation_data.nla_tracks):
            arm.animation_data.nla_tracks.remove(t)
    return arm


def meshes_of(arm):
    return {o.name: o for o in bpy.data.objects if o.type == "MESH"}


def paint(parts):
    """One UV per vertex: where on the ramp (body), or on the antler or eye row."""
    body = [parts[n] for n in ("Body", "Head") if n in parts]
    pts = [o.matrix_world @ v.co for o in body for v in o.data.vertices]
    ymin, ymax = min(p.y for p in pts), max(p.y for p in pts)
    zmin = min(p.z for p in pts)
    zmax_body = sorted(p.z for p in pts)[int(len(pts) * 0.9)]
    length = ymax - ymin
    print("PAINT extents y", round(ymin, 2), round(ymax, 2), "z", round(zmin, 2), round(zmax_body, 2))
    hoof_top = zmin + 0.45
    knee = zmin + 1.55
    for o in parts.values():
        me = o.data
        uv = me.uv_layers.get("Palette") or me.uv_layers.new(name="Palette")
        me.uv_layers.active = uv
        vt = {}
        if o.name in ("Body", "Head"):
            for v in me.vertices:
                p = o.matrix_world @ v.co
                n = (o.matrix_world.to_3x3() @ v.normal).normalized()
                t = T_COAT
                # the back: a darker stripe along the spine
                t = t + (T_BACK - t) * smooth(0.55, 0.9, n.z) * smooth(0.45, 0.2, abs(p.x))
                # the belly and throat, and the inside of the legs: light
                t = t + (T_BELLY - t) * smooth(0.0, 0.55, -n.z) * smooth(zmin + 3.6, zmin + 2.2, p.z)
                # the legs below the elbow and hock go dark, the hoof darkest
                t = t + (T_LEG - t) * smooth(knee, knee - 0.5, p.z)
                t = t + (T_HOOF - t) * smooth(hoof_top, hoof_top - 0.2, p.z)
                # the rump patch: pale, on the hindquarters
                rear = smooth(ymax - 1.0, ymax - 0.3, p.y) * smooth(zmin + 1.8, zmin + 2.4, p.z) * smooth(-0.1, 0.3, n.y)
                t = t + (T_RUMP - t) * rear
                # the muzzle
                if o.name == "Head":
                    tip = ymin
                    t = t + (T_MUZZLE - t) * smooth(tip + 0.75, tip + 0.25, p.y) * smooth(zmin + 3.0, zmin + 3.6, p.z)
                vt[v.index] = (uv_u(t), uv_row_v(ROW_BODY))
        elif o.name == "Horns":
            zs = [(o.matrix_world @ v.co).z for v in me.vertices]
            lo, hi = min(zs), max(zs)
            for v in me.vertices:
                z = (o.matrix_world @ v.co).z
                vt[v.index] = (uv_u((z - lo) / (hi - lo + 1e-6)), uv_row_v(ROW_ANTLER))
        else:  # Eyes
            for v in me.vertices:
                vt[v.index] = (uv_u(0.3), uv_row_v(ROW_EYE))
        for poly in me.polygons:
            for li in poly.loop_indices:
                uv.data[li].uv = vt[me.loops[li].vertex_index]


def uv_row_v(row):
    return uv_row(row)


def palette_image():
    img = bpy.data.images.new("DeerPalette", WIDTH, ROWS, alpha=False)
    px = [0.0] * (WIDTH * ROWS * 4)
    for row in range(ROWS):
        y = ROWS - 1 - row   # Blender's rows count from the bottom
        for x in range(WIDTH):
            t = x / (WIDTH - 1)
            if row == ROW_BODY:
                c = ramp(PREVIEW_STOPS, t)
            elif row == ROW_ANTLER:
                c = ramp(PREVIEW_ANTLER, t)
            elif row == ROW_EYE:
                c = srgb("120d09")
            else:
                c = [0.5, 0.5, 0.5]
            i = (y * WIDTH + x) * 4
            px[i:i + 4] = [c[0], c[1], c[2], 1.0]
    img.pixels = px
    img.colorspace_settings.name = "sRGB"
    img.pack()
    return img


def one_material():
    mat = bpy.data.materials.new("DeerSkin")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = palette_image()
    tex.interpolation = "Linear"
    tex.extension = "EXTEND"
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.9
    return mat


def join(parts, arm):
    for o in bpy.data.objects:
        o.select_set(False)
    active = parts["Body"]
    for o in parts.values():
        o.select_set(True)
    bpy.context.view_layer.objects.active = active
    bpy.ops.object.join()
    mesh = bpy.context.view_layer.objects.active
    mesh.name = "Deer"
    mesh.data.name = "Deer"
    mesh.data.materials.clear()
    mesh.data.materials.append(one_material())
    for uvl in list(mesh.data.uv_layers):
        if uvl.name != "Palette":
            mesh.data.uv_layers.remove(uvl)
    for p in mesh.data.polygons:
        p.use_smooth = True
    return mesh


def measure_withers(arm):
    """Height of the withers over the ground in the unscaled model: the elbow joint's bone is the front shoulder."""
    sh = arm.data.bones["Backbone.001"].head_local
    ground = arm.data.bones["Main"].head_local.z   # the controller sits on the ground
    return sh.z - ground


def scale_to_metres(arm):
    h = measure_withers(arm)
    s = WITHERS[TAG] / (h * 0.93)  # the withers stand a little over the spine bone's start
    # Scale about the model's own ground point under its middle, so it stands at the origin: the meshes hang on the
    # armature through a parent inverse of the author's placement, so the new placement is worked from the old one.
    old = arm.matrix_world.copy()
    mid_y = -0.55   # the middle of the deer's length, in the author's units
    q = old.inverted() @ Vector((0.0, mid_y, 0.0))
    arm.scale = (s, s, s)
    arm.location = -(q * s)
    print("SCALE", round(s, 4), "withers units", round(h, 2))
    return s


def bake_clip_names(arm):
    ad = arm.animation_data_create()
    for name, src in CLIPS.items():
        act = bpy.data.actions.get("src_" + src)
        if act is None:
            # the doe's file has Die.000-.002, both have Eat.001
            raise SystemExit("no action %s in %s" % (src, [a.name for a in bpy.data.actions]))
        act = act.copy()
        act.name = name
        track = ad.nla_tracks.new()
        track.name = name
        strip = track.strips.new(name, int(act.frame_range[0]), act)
        strip.name = name
    return ad


def foot_bones(arm):
    names = [b.name for b in arm.data.bones]
    pick = lambda prefix, side: [n for n in names if n.startswith(prefix) and n.endswith(side) and "Target" not in n][0]
    return {"FL": pick("IK-Fron", "_L"), "FR": pick("IK-Fron", "_R"), "HL": pick("IK-Backleg", "_L"),
            "HR": pick("IK-Backleg", "_R")}


def make_walk(arm, frames=36):
    """A four-beat walk made on the IK foot controllers: each foot steps forward in the air, then is carried back
    along the ground at the body's own speed; the order is hind left, fore left, hind right, fore right. The body
    rises and falls a little twice a stride and the head nods with it. Controllers move in the armature's
    own (unscaled) units, forward is -y, up is +z."""
    act = bpy.data.actions.new("Walk")
    arm.animation_data_create()
    arm.animation_data.action = act
    pose = arm.pose
    feet = foot_bones(arm)
    phase = {"HL": 0.0, "FL": 0.25, "HR": 0.5, "FR": 0.75}
    stride = 2.6          # units a foot covers on the ground in one stride
    lift = 0.55
    swing = 0.35          # share of the cycle a foot is in the air
    for pb in pose.bones:
        pb.location = (0, 0, 0)
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = (1, 0, 0, 0)
    rest = {k: pose.bones[n].bone.matrix_local.copy() for k, n in feet.items()}
    for f in range(frames + 1):
        t = (f % frames) / frames
        for k, n in feet.items():
            pb = pose.bones[n]
            ph = (t - phase[k]) % 1.0
            if ph < swing:           # in the air: forward, lifted
                s = ph / swing
                dy = -(stride * (s - 0.5)) * 1.0
                dz = lift * math.sin(math.pi * s) ** 1.2
            else:                     # on the ground: back
                s = (ph - swing) / (1.0 - swing)
                dy = -(stride * (0.5 - s))
                dz = 0.0
            # forward is -y: the stance foot moves from front (-) to back (+)
            pb.matrix = Matrix.Translation(Vector((0, dy, dz))) @ rest[k]
            pb.keyframe_insert("location", frame=f + 1)
            pb.keyframe_insert("rotation_quaternion", frame=f + 1)
        # the hips and the head ride the stride
        bob = 0.05 * math.cos(4 * math.pi * t)
        for name, amp in (("IK-Hip", 1.0), ("IK-Backbone", 0.8)):
            pb = pose.bones[name]
            pb.matrix = Matrix.Translation(Vector((0, 0, bob * amp))) @ pb.bone.matrix_local
            pb.keyframe_insert("location", frame=f + 1)
        pb = pose.bones["IK-Head"]
        pb.matrix = Matrix.Translation(Vector((0, 0, 0.12 * math.cos(2 * math.pi * t)))) @ pb.bone.matrix_local
        pb.keyframe_insert("location", frame=f + 1)
    act.frame_range = (1, frames + 1)
    arm.animation_data.action = None
    return act


def export(arm, mesh):
    ad = arm.animation_data
    for tr in list(ad.nla_tracks):
        ad.nla_tracks.remove(tr)
    ad.action = None
    names = list(CLIPS.keys()) + ["Walk"]
    for name in names:
        act = bpy.data.actions.get(name)
        track = ad.nla_tracks.new()
        track.name = name
        s = track.strips.new(name, int(act.frame_range[0]), act)
        s.name = name
    path = os.path.join(OUT, "deer_%s.glb" % TAG)
    bpy.ops.object.select_all(action="DESELECT")
    arm.select_set(True)
    mesh.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_animations=True,
                              export_animation_mode="NLA_TRACKS", export_force_sampling=True,
                              export_optimize_animation_size=True, export_yup=True, export_apply=False,
                              export_skins=True, export_image_format="AUTO")
    print("EXPORT", path, os.path.getsize(path))


def render_sheet(arm, mesh):
    """Workbench stills of every clip from the side, one PNG per clip and a few frames each."""
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"
    if sc.world is None:
        sc.world = bpy.data.worlds.new("w")
    sc.world.use_nodes = True
    sc.world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.62, 0.66, 0.74, 1.0)
    sc.world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.9
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 3.0
    sun.rotation_euler = (math.radians(55), math.radians(15), math.radians(-35))
    bpy.context.scene.collection.objects.link(sun)
    sc.render.resolution_x, sc.render.resolution_y = 700, 500
    cam_data = bpy.data.cameras.new("c")
    cam = bpy.data.objects.new("c", cam_data)
    bpy.context.scene.collection.objects.link(cam)
    sc.camera = cam
    cam_data.type = "ORTHO"
    ad = arm.animation_data
    ad.action = None
    for tr in list(ad.nla_tracks):
        tr.mute = True
    for name, frames in (("Idle", [0]), ("Walk", [1, 5, 10, 14, 19, 23, 28, 32]), ("Gallop", [0, 4, 8, 11]),
                         ("Graze", [30, 60]), ("Look", [0, 70]), ("Die", [16])):
        act = bpy.data.actions[name]
        ad.action = act
        for fr in frames:
            sc.frame_set(fr)
            bpy.context.view_layer.update()
            pts = [mesh.matrix_world @ Vector(c) for c in mesh.bound_box]
            ev = mesh.evaluated_get(bpy.context.evaluated_depsgraph_get())
            pts = [ev.matrix_world @ Vector(c) for c in ev.bound_box]
            mn = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
            mx = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
            print("BBOX", name, fr, [round(v, 2) for v in mn], [round(v, 2) for v in mx])
            c = Vector(((mn.x + mx.x) / 2, (mn.y + mx.y) / 2, 1.0))
            cam_data.ortho_scale = 4.2
            cam.location = Vector((8, c.y, c.z))
            cam.rotation_euler = (Vector((-1, 0, 0))).to_track_quat("-Z", "Y").to_euler()
            sc.render.filepath = os.path.join(OUT, "%s_%s_%02d.png" % (TAG, name, fr))
            bpy.ops.render.render(write_still=True)


arm = clean()
parts = meshes_of(arm)
paint(parts)
mesh = join(parts, arm)
scale_to_metres(arm)
bake_clip_names(arm)
make_walk(arm)
export(arm, mesh)
if RENDER:
    render_sheet(arm, mesh)
