# Throwaway concept script: Kerzental's people from MakeHuman (MPFB 2, CC0 assets).
#   set BLENDER_USER_RESOURCES=D:/git/blender_base_assets/mpfb/blender_user  (MPFB installed there)
#   blender -b --disable-autoexec --python mpfb_people.py -- faces  <outdir> [body ids...]
#   blender -b --disable-autoexec --python mpfb_people.py -- hairs  <outdir> <body id> [hair names...]
#   blender -b --disable-autoexec --python mpfb_people.py -- export <outdir> [body ids...]
# export writes <id>.glb per body (body, eyes, eyebrows, eyelashes, hair_<name>...) and landmarks.json.
import bpy, sys, os, math, json
import numpy as np
from mathutils import Vector, Matrix, Quaternion
from bl_ext.user_default.mpfb.services.humanservice import HumanService
from bl_ext.user_default.mpfb.services.targetservice import TargetService
from bl_ext.user_default.mpfb.services.assetservice import AssetService

# Macro sliders (MakeHuman): gender 0 woman .. 1 man; age 0.5 = 25 years, 0.1875 = 11, 1 = 90 (linear above 0.5).
WOMAN = dict(gender=0.0, age=0.5, muscle=0.4, weight=0.45, proportions=1.0, height=0.56, cupsize=0.8, firmness=0.72)
MAN = dict(gender=1.0, age=0.55, muscle=0.6, weight=0.5, proportions=1.0, height=0.6, cupsize=0.5, firmness=0.5)
CHILD = dict(gender=0.0, age=0.165, muscle=0.5, weight=0.5, proportions=0.5, height=0.55, cupsize=0.0, firmness=0.5)
EURO = dict(asian=0.0, caucasian=1.0, african=0.0)
AGE = lambda years: 0.5 + (years - 25) / 130 if years >= 25 else 0.1875 + (years - 11) / 14 * 0.3125


def both(name, w):
    return {"l-" + name: w, "r-" + name: w}


# Adult feminine traits from the owner's references (an oval face, high cheekbones, an adult chin,
# almond eyes of normal size, a slim straight nose, full lips with a cupid's bow), kept mild.
SOFT = {"head-oval": 0.3, "chin-width-decr": 0.15, "nose-scale-horiz-decr": 0.15, "nose-point-width-decr": 0.2,
        "mouth-upperlip-volume-incr": 0.25, "mouth-lowerlip-volume-incr": 0.2, "mouth-cupidsbow-incr": 0.3,
        **both("cheek-bones-incr", 0.3)}

WOMEN_HAIR = ["braid01", "elvs_double_mh_braid", "elvs_french_braid_variation", "elvs_unkempt_french_braid",
              "elvs_reverse_french_braid_bun", "rehmanpolanski_hair_bun_brown", "ponytail01", "long01",
              "o4saken_long01", "bob02", "sonntag78_blond_with_headband", "culturalibre_hair_01",
              "culturalibre_hair_02", "culturalibre_hair_05", "culturalibre_hair_06", "faydaen_hair_1"]
MEN_HAIR = ["short01", "short02", "short03", "short04", "cortu_short_messy_hair", "culturalibre_hair_01"]

ROUND = {"head-oval": 0.2, "head-round": 0.15, **both("cheek-volume-incr", 0.2), "mouth-scale-horiz-incr": 0.08, "nose-point-up": 0.15}
# the owner on v4 (2026-12-12): softer shoulders, a fuller bust that fills out the dirndl. Narrower, rounder
# shoulders with less deltoid and pectoral; the bust lifted, closer and fuller on top, as a dirndl bodice holds it.
SHOULDERS = {"measure-shoulder-dist-decr": 0.35, "torso-vshape-decr": 0.3, **both("upperarm-shoulder-muscle-decr", 0.6),
             **both("upperarm-muscle-decr", 0.3), "torso-muscle-pectoral-decr": 0.3, "torso-muscle-dorsi-decr": 0.3}
LIFT = {"breast-trans-up": 0.25, "breast-dist-decr": 0.25, "breast-volume-vert-up": 0.25}
FEMBODY = {**SHOULDERS, **LIFT}
# Women's body types (the owner, 2026-12-12: "this one, the previous one ... a really busty and curvy one, and a
# plump chubby one", for variety in the game). Any woman's face takes any type: (macro sliders, body targets).
BODY_TYPES = {
    "slender": (dict(muscle=0.5, weight=0.42, cupsize=0.55, firmness=0.6), SHOULDERS),            # v4's body, softer shoulders
    "full": (dict(muscle=0.4, weight=0.45, cupsize=0.8, firmness=0.72), FEMBODY),                 # v5's body
    "curvy": (dict(muscle=0.4, weight=0.55, cupsize=1.0, firmness=0.8),
              {**FEMBODY, "breast-volume-vert-up": 0.4, "measure-bust-circ-incr": 0.6, "measure-underbust-circ-decr": 0.3,
               "measure-waist-circ-decr": 0.6, "measure-hips-circ-incr": 0.8, "hip-scale-horiz-incr": 0.25,
               "buttocks-volume-incr": 0.8, **both("upperleg-fat-incr", 0.3)}),
    "plump": (dict(muscle=0.25, weight=0.88, cupsize=0.9, firmness=0.55),
              {**{k: v * 0.6 for k, v in SHOULDERS.items()}, **LIFT, "stomach-pregnant-incr": 0.15,
               "measure-hips-circ-incr": 0.3, "buttocks-volume-incr": 0.3}),
}
ELEGANT = {"chin-height-incr": 0.15, **both("eye-corner2-up", 0.2), **both("cheek-bones-incr", 0.45)}
F = dict(brows="eyebrow010", lashes="eyelashes02")
M_ = dict(brows="eyebrow001", lashes="eyelashes01")

# Bodies carry no hair; each hair set is fitted once on its reference body and shared by its class.
BODIES = {
    "m1": dict(cls="m", hairset="m", macro=dict(MAN, age=AGE(29)), face={}, eyes="brown", skin="young_caucasian_male", **M_),
    "m2": dict(cls="m", hairset="m", macro=dict(MAN, age=AGE(46), weight=0.65), face={}, eyes="blue", skin="middleage_caucasian_male",
               **dict(M_, brows="eyebrow008")),
    "m3": dict(cls="m", hairset="m", macro=dict(MAN, age=AGE(63), weight=0.45, muscle=0.4, height=0.55), face={}, eyes="grey",
               skin="old_caucasian_male", **dict(M_, brows="eyebrow009")),
    "k1": dict(cls="k", hairset="k1", macro=dict(CHILD, age=AGE(9)), face={}, eyes="blue", skin="young_caucasian_female",
               brows="eyebrow010", lashes="eyelashes01"),
    "k2": dict(cls="k", hairset="k2", macro=dict(CHILD, gender=1.0, age=AGE(9)), face={}, eyes="brown", skin="young_caucasian_male", **M_),
}
# Women's faces (the owner, 2026-12-12: "the same concept with faces, to have a variety to mix and match"). A face is
# the head's shape, the age, skin, eyes and brows; the body type gives everything else, so any face takes any type.
# Each face is exported on the full body (f1..f10); the page adds a body type to any face as offsets, bt-<type>.json,
# made from f1's body in that type minus f1's full body (bodytypes mode). Adult proportions throughout: v2 showed that
# big eyes and a short lower face read as a child.
FACES = {
    "f1": dict(age=24, face=SOFT, eyes="blue", skin="young_caucasian_female", brows="eyebrow010"),
    "f2": dict(age=27, face={**SOFT, **ROUND}, eyes="green", skin="young_caucasian_female2", brows="eyebrow010"),
    "f3": dict(age=36, face={**SOFT, **ELEGANT}, eyes="brown", skin="young_caucasian_female", brows="eyebrow011"),
    "f4": dict(age=47, face={k: v * 0.5 for k, v in SOFT.items()}, eyes="bluegreen", skin="middleage_caucasian_female", brows="eyebrow006"),
    # heart-shaped: wide cheekbones, a narrow, neat chin, a small straight nose
    "f5": dict(age=25, face={**SOFT, "head-invertedtriangular": 0.35, "chin-width-decr": 0.3, "chin-prominent-incr": 0.1,
                             **both("cheek-bones-incr", 0.4), "nose-scale-horiz-decr": 0.25, "nose-point-up": 0.1,
                             "mouth-cupidsbow-incr": 0.4}, eyes="lightblue", skin="young_caucasian_female2", brows="eyebrow012"),
    # athletic: a defined jaw and chin kept feminine, a straight nose, full lips
    "f6": dict(age=30, face={"head-oval": 0.2, "head-square": 0.15, "chin-prominent-incr": 0.15, "nose-hump-decr": 0.3,
                             "nose-point-width-decr": 0.2, "mouth-upperlip-volume-incr": 0.3, "mouth-lowerlip-volume-incr": 0.35,
                             "mouth-cupidsbow-incr": 0.2, **both("cheek-bones-incr", 0.3)}, eyes="grey", skin="young_caucasian_female",
               brows="eyebrow002"),
    # Alpine: a long oval, a fine aquiline nose, high cheekbones over slightly hollow cheeks
    "f7": dict(age=33, face={"head-oval": 0.35, "head-scale-vert-incr": 0.12, "nose-hump-incr": 0.35, "nose-scale-vert-incr": 0.15,
                             "nose-point-width-decr": 0.25, **both("cheek-bones-incr", 0.45), **both("cheek-volume-decr", 0.2),
                             "mouth-upperlip-volume-incr": 0.1, "mouth-lowerlip-volume-incr": 0.15, **both("eye-corner2-up", 0.15),
                             "chin-height-incr": 0.1}, eyes="brownlight", skin="young_caucasian_female", brows="eyebrow001"),
    # cheerful: round, full cheeks, an upturned nose, the mouth turned up a little
    "f8": dict(age=26, face={**SOFT, "head-round": 0.3, **both("cheek-volume-incr", 0.35), "nose-point-up": 0.2,
                             "nose-scale-vert-decr": 0.1, "mouth-angles-up": 0.25, "mouth-scale-horiz-incr": 0.1},
               eyes="deepblue", skin="young_caucasian_female2", brows="eyebrow007"),
    # in her fifties, fine-boned: a long oval, high cheekbones, a slim nose with a slight bridge
    "f9": dict(age=54, face={**{k: v * 0.6 for k, v in SOFT.items()}, **ELEGANT, "head-oval": 0.3, **both("cheek-bones-incr", 0.5),
                             "nose-scale-horiz-decr": 0.2, "nose-hump-incr": 0.15, "mouth-upperlip-volume-decr": 0.1},
               eyes="grey", skin="middleage_caucasian_female", brows="eyebrow005"),
    # a grandmother: round and soft, a fuller nose, thinner lips with a smile in them, a soft double chin
    "f10": dict(age=64, face={"head-round": 0.25, **both("cheek-volume-incr", 0.25), "nose-volume-incr": 0.2, "nose-point-down": 0.1,
                              "mouth-upperlip-volume-decr": 0.2, "mouth-lowerlip-volume-decr": 0.1, "mouth-angles-up": 0.15,
                              "neck-double-incr": 0.25}, eyes="blue", skin="old_caucasian_female", brows="eyebrow008"),
}
for _fid, _w in FACES.items():
    for _t, (_mac, _tg) in BODY_TYPES.items():
        BODIES[_fid if _t == "full" else f"{_fid}-{_t}"] = dict(cls="f", hairset="f", btype=_t, macro=dict(WOMAN, age=AGE(_w["age"]), **_mac),
                                                             face={**_w["face"], **_tg}, eyes=_w["eyes"], skin=_w["skin"],
                                                             brows=_w["brows"], lashes="eyelashes02")

# The character maker (the owner, 2026-12-12: "the tools to tailor new body and faces by adjusting various
# parameters ... adjust and save in real time"). Each slider runs 0..100 with 50 the face as it is; its two ends are
# exported on a base body (f1 for women, m1 for men) and the page adds (end - base) x how far the slider is from 50,
# to any face and body type, as it does a body type. An end is macro values (set) and targets (added to the base's
# weight, both sides when the target has an l- and r- pair). sl-f-<id>-lo and -hi are the exported ends.
SL = lambda macro=None, **t: dict(macro=macro or {}, t={k.replace("_", "-"): v for k, v in t.items()})
SL2 = lambda names, w: dict(macro={}, t={n: w for n in names})
SLIDERS = [   # id, label, group, classes, low end, high end
    ("height", "Height", "Body", "fm", SL(dict(height=0.12)), SL(dict(height=0.95))),
    ("weight", "Weight", "Body", "fm", SL(dict(weight=0.08)), SL(dict(weight=0.95))),
    ("muscle", "Muscle", "Body", "fm", SL(dict(muscle=0.05)), SL(dict(muscle=0.95))),
    ("shoulders", "Shoulder width", "Body", "fm", SL2(["measure-shoulder-dist-decr"], 0.8), SL2(["measure-shoulder-dist-incr"], 0.8)),
    ("arms", "Arm thickness", "Body", "fm", SL2(["upperarm-fat-decr", "lowerarm-fat-decr", "upperarm-muscle-decr"], 1.0),
     SL2(["upperarm-fat-incr", "lowerarm-fat-incr"], 1.0)),
    ("legs", "Leg thickness", "Body", "fm", SL2(["upperleg-fat-decr", "lowerleg-fat-decr", "upperleg-muscle-decr"], 1.0),
     SL2(["upperleg-fat-incr", "lowerleg-fat-incr"], 1.0)),
    ("leglen", "Leg length", "Body", "fm", SL2(["upperlegs-height-decr", "lowerlegs-height-decr"], 1.0), SL2(["upperlegs-height-incr", "lowerlegs-height-incr"], 1.0)),
    ("bust", "Cup size", "Body", "f", SL(dict(cupsize=0.1)), dict(macro=dict(cupsize=1.0), t={"measure-bust-circ-incr": 0.5, "breast-volume-vert-up": 0.3})),
    ("bustlift", "Bust lift", "Body", "f", dict(macro=dict(firmness=0.1), t={"breast-trans-down": 0.5}), dict(macro=dict(firmness=1.0), t={"breast-trans-up": 0.5})),
    ("chest", "Chest", "Body", "m", SL2(["torso-muscle-pectoral-decr"], 1.0), SL2(["torso-muscle-pectoral-incr"], 1.0)),
    ("waist", "Waist", "Body", "fm", SL2(["measure-waist-circ-decr"], 1.0), SL2(["measure-waist-circ-incr"], 1.0)),
    ("hips", "Hips", "Body", "fm", dict(macro={}, t={"measure-hips-circ-decr": 1.0, "hip-scale-horiz-decr": 0.3}),
     dict(macro={}, t={"measure-hips-circ-incr": 1.0, "hip-scale-horiz-incr": 0.3})),
    ("belly", "Belly", "Body", "fm", SL2(["stomach-pregnant-decr"], 1.0), SL2(["stomach-pregnant-incr"], 0.7)),
    ("butt", "Butt size", "Body", "fm", SL2(["buttocks-volume-decr"], 1.0), SL2(["buttocks-volume-incr"], 1.0)),
    ("buttlift", "Butt lift", "Body", "fm", None, None),   # no MPFB target: made from the mesh (sliders mode, butt_lift)
    ("neck", "Neck length", "Body", "fm", SL2(["measure-neck-height-decr"], 1.0), SL2(["measure-neck-height-incr"], 1.0)),
    ("neckw", "Neck thickness", "Body", "fm", SL2(["measure-neck-circ-decr"], 1.0), SL2(["measure-neck-circ-incr"], 1.0)),
    ("age", "Age", "Face", "fm", "age-lo", "age-hi"),
    ("faceshape", "Face: round to square", "Face", "fm", SL2(["head-round"], 0.8), SL2(["head-square"], 0.8)),
    ("facelen", "Face length", "Face", "fm", SL2(["head-scale-vert-decr"], 0.7), SL2(["head-scale-vert-incr"], 0.7)),
    ("facew", "Face width", "Face", "fm", SL2(["head-scale-horiz-decr"], 0.6), SL2(["head-scale-horiz-incr"], 0.6)),
    ("jaw", "Jaw", "Face", "fm", SL2(["chin-bones-decr"], 1.0), SL2(["chin-bones-incr"], 1.0)),
    ("chinw", "Chin width", "Face", "fm", SL2(["chin-width-decr"], 1.0), SL2(["chin-width-incr"], 1.0)),
    ("chin", "Chin forward", "Face", "fm", SL2(["chin-prominent-decr"], 1.0), SL2(["chin-prominent-incr"], 1.0)),
    ("cheekb", "Cheekbones", "Face", "fm", SL2(["cheek-bones-decr"], 1.0), SL2(["cheek-bones-incr"], 1.0)),
    ("cheeks", "Cheek fullness", "Face", "fm", SL2(["cheek-volume-decr"], 1.0), SL2(["cheek-volume-incr"], 1.0)),
    ("nose", "Nose size", "Face", "fm", SL2(["nose-scale-vert-decr", "nose-scale-horiz-decr", "nose-scale-depth-decr"], 0.7),
     SL2(["nose-scale-vert-incr", "nose-scale-horiz-incr", "nose-scale-depth-incr"], 0.7)),
    ("nosew", "Nose width", "Face", "fm", dict(macro={}, t={"nose-nostrils-width-decr": 1.0, "nose-point-width-decr": 0.5}),
     dict(macro={}, t={"nose-nostrils-width-incr": 1.0, "nose-point-width-incr": 0.5})),
    ("nosehump", "Nose bridge", "Face", "fm", SL2(["nose-hump-decr"], 1.0), SL2(["nose-hump-incr"], 1.0)),
    ("nosetip", "Nose tip", "Face", "fm", SL2(["nose-point-down"], 1.0), SL2(["nose-point-up"], 1.0)),
    ("lips", "Lip fullness", "Face", "fm", SL2(["mouth-upperlip-volume-decr", "mouth-lowerlip-volume-decr"], 1.0),
     SL2(["mouth-upperlip-volume-incr", "mouth-lowerlip-volume-incr"], 1.0)),
    ("mouthw", "Mouth width", "Face", "fm", SL2(["mouth-scale-horiz-decr"], 0.8), SL2(["mouth-scale-horiz-incr"], 0.8)),
    ("smile", "Smile", "Face", "fm", SL2(["mouth-angles-down"], 1.0), SL2(["mouth-angles-up"], 1.0)),
    ("eyesize", "Eye size", "Face", "fm", SL2(["eye-scale-decr"], 0.8), SL2(["eye-scale-incr"], 0.8)),
    ("eyetilt", "Eye tilt", "Face", "fm", SL2(["eye-corner2-down"], 1.0), SL2(["eye-corner2-up"], 1.0)),
    ("eyegap", "Eye spacing", "Face", "fm", SL2(["eye-trans-in"], 0.8), SL2(["eye-trans-out"], 0.8)),
    ("browh", "Brow height", "Face", "fm", SL2(["eyebrows-trans-down"], 1.0), SL2(["eyebrows-trans-up"], 1.0)),
    ("browa", "Brow angle", "Face", "fm", SL2(["eyebrows-angle-down"], 1.0), SL2(["eyebrows-angle-up"], 1.0)),
    ("forehead", "Forehead height", "Face", "fm", SL2(["forehead-scale-vert-decr"], 1.0), SL2(["forehead-scale-vert-incr"], 1.0)),
]
SL_BASE = {"f": "f1", "m": "m1"}
# MPFB's face targets are subtle at weight 1 (the jaw moves 14 mm, the lips 4, the eye corners 2.5): each slider's ends
# are scaled by this gain when packed, so its range reads on screen (targets are linear, so a gain is an extrapolation).
SL_GAIN = {"arms": 1.5, "butt": 1.4, "neckw": 1.5, "faceshape": 1.6, "facew": 1.2, "jaw": 1.7, "chinw": 1.4, "chin": 1.3,
           "cheekb": 0.8, "cheeks": 1.0, "nose": 2.0, "nosew": 1.5, "nosehump": 2.0, "nosetip": 1.2, "lips": 2.0,
           "mouthw": 1.6, "smile": 1.6, "eyesize": 2.0, "eyetilt": 3.0, "eyegap": 2.0, "browh": 2.0, "browa": 2.0}
SL_AGE = {"age-lo": 18, "age-hi": 75}
for _id, _lab, _g, _cls, _lo, _hi in SLIDERS:
    for _c in _cls:
        for _end, _spec in (("lo", _lo), ("hi", _hi)):
            if _spec is None:
                continue
            _b = BODIES[SL_BASE[_c]]
            if isinstance(_spec, str):
                _spec = dict(macro=dict(age=AGE(SL_AGE[_spec])), t={})
            _face = dict(_b["face"])
            for _t, _w in _spec["t"].items():
                _face[_t] = min(1.0, _face.get(_t, 0.0) + _w)
            BODIES[f"sl-{_c}-{_id}-{_end}"] = dict(_b, macro=dict(_b["macro"], **_spec["macro"]), face=_face)

HAIRSETS = {
    "f": ("f1", ["braid01", "elvs_double_mh_braid", "elvs_french_braid_variation", "elvs_reverse_french_braid_bun",
                 "rehmanpolanski_hair_bun_brown", "ponytail01", "long01"]),
    "m": ("m1", ["short02", "short01", "short04", "culturalibre_hair_02"]),
    "k1": ("k1", ["elvs_double_mh_braid"]),
    "k2": ("k2", ["short02"]),
}

GLTF = lambda v: [round(v.x, 5), round(v.z, 5), round(-v.y, 5)]   # Blender z-up, front -y -> glTF y-up, front +z
ARM = ("upperarm", "lowerarm", "hand", "thumb", "index", "middle", "ring", "pinky")


def asset(sub, name, ext="mhclo"):
    p = AssetService.find_asset_absolute_path(f"{name}/{name}.{ext}", asset_subdir=sub)
    if p is None:
        raise IOError(f"no {sub} asset {name}")
    return p


def clear():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    bpy.ops.outliner.orphans_purge(do_recursive=True)


def kind_of(o):
    n = o.name.lower()
    for k in ("eyebrow", "eyelash", "eyes", "high-poly", "low-poly"):
        if k in n:
            return {"eyebrow": "eyebrows", "eyelash": "eyelashes"}.get(k, "eyes")
    return "hair"


def simple_material(o, part, colour=(0.08, 0.05, 0.035)):
    """MPFB's MakeSkin materials do not export; a Principled one with the diffuse texture (and its alpha) does."""
    for slot in o.material_slots:
        m, img = slot.material, None
        if m and m.use_nodes:
            imgs = [n for n in m.node_tree.nodes if n.type == "TEX_IMAGE" and n.image]
            pref = [n for n in imgs if "diffuse" in (n.name + n.label + n.image.name).lower()]
            pick = pref or [n for n in imgs if not any(k in (n.name + n.label + n.image.name).lower() for k in ("normal", "bump", "spec", "rough", "litsphere"))]
            img = pick[0].image if pick else None
        nm = bpy.data.materials.new(f"{o.name}_{part}")
        nm.use_nodes = True
        b = nm.node_tree.nodes["Principled BSDF"]
        b.inputs["Roughness"].default_value = {"hair": 0.45, "eyes": 0.15}.get(part, 0.55)
        if img:
            t = nm.node_tree.nodes.new("ShaderNodeTexImage"); t.image = img
            nm.node_tree.links.new(t.outputs["Color"], b.inputs["Base Color"])
            if part in ("hair", "eyebrows", "eyelashes"):
                nm.node_tree.links.new(t.outputs["Alpha"], b.inputs["Alpha"])
        else:
            b.inputs["Base Color"].default_value = (*colour, 1)
        nm.surface_render_method = "DITHERED"
        slot.material = nm


def add_part(bm, part, name):
    before = set(bpy.data.objects)
    HumanService.add_mhclo_asset(asset(part, name), bm, asset_type=part, subdiv_levels=0, material_type="MAKESKIN")
    new = [o for o in bpy.data.objects if o not in before and o.type == "MESH"]
    for o in new:
        o.name = "hair_" + name if part == "hair" else part
        simple_material(o, part)
    return new


def sides(t):
    """A target name, or its l- and r- pair when MPFB has it only per side."""
    has = lambda n: bool(TargetService.target_full_path(n)) and os.path.exists(TargetService.target_full_path(n))
    if has(t):
        return [t]
    if has("l-" + t) and has("r-" + t):
        return ["l-" + t, "r-" + t]
    raise KeyError("no target " + t)


def build(bid, hairs=()):
    d = BODIES[bid]
    bm = HumanService.create_human(mask_helpers=True, detailed_helpers=True, extra_vertex_groups=True,
                                   feet_on_ground=True, scale=0.1, macro_detail_dict=dict(d["macro"], race=dict(EURO)))
    for t0, w in d.get("face", {}).items():
        for t in sides(t0):
            TargetService.load_target(bm, TargetService.target_full_path(t), weight=w, name=t)
    rig = HumanService.add_builtin_rig(bm, "game_engine", import_weights=True)
    add_part(bm, "eyes", "high-poly")
    add_part(bm, "eyebrows", d["brows"])
    add_part(bm, "eyelashes", d["lashes"])
    for h in hairs:
        add_part(bm, "hair", h)
    HumanService.set_character_skin(asset("skins", d["skin"], "mhmat"), bm, skin_type="MAKESKIN")
    bm.name = "body"
    simple_material(bm, "skin")
    for p in bm.data.polygons:   # MPFB splits the skin into per-part instances; one material is enough here
        p.material_index = 0
    while len(bm.material_slots) > 1:
        bm.data.materials.pop(index=len(bm.material_slots) - 1)
    set_eye_colour(d["eyes"])
    return bm, rig


def set_eye_colour(name):
    root = os.path.dirname(os.path.dirname(asset("eyes", "high-poly")))
    path = os.path.join(root, "materials", f"{name}_eye.png")
    img = bpy.data.images.load(path, check_existing=True)
    o = bpy.data.objects.get("eyes")
    for slot in o.material_slots:
        nt = slot.material.node_tree
        t = next((n for n in nt.nodes if n.type == "TEX_IMAGE"), None)
        if t is None:
            t = nt.nodes.new("ShaderNodeTexImage")
            nt.links.new(t.outputs["Color"], nt.nodes["Principled BSDF"].inputs["Base Color"])
        t.image = img


def pose_arms(rig, out_deg=11, bend_deg=10):
    """MakeHuman stands in an A-pose; hang the arms a little off the body, the forearms slightly forward."""
    for side, sx in (("l", 1), ("r", -1)):
        for bone, fn in (("upperarm", lambda d: Vector((sx * math.sin(math.radians(out_deg)), d.y * 0.3, -math.cos(math.radians(out_deg))))),
                         ("lowerarm", None)):
            pb = rig.pose.bones[f"{bone}_{side}"]
            bpy.context.view_layer.update()
            head = pb.head.copy()
            if fn:
                d = (pb.tail - pb.head).normalized()
                q = d.rotation_difference(fn(d).normalized())
            else:
                q = Quaternion((1, 0, 0), -math.radians(bend_deg))
            pb.matrix = Matrix.Translation(head) @ q.to_matrix().to_4x4() @ Matrix.Translation(-head) @ pb.matrix
    bpy.context.view_layer.update()


def arm_weights(bm, rig):
    """COLOR_0.r = how much a vertex belongs to the arm, measured in the A-pose as the old bodies were: 0 over the
    torso and the shoulder's top, rising across a plane through the armpit (the rig's skin weights reach over the
    whole deltoid, which the page's garments would read as sleeve)."""
    me = bm.data
    shown = [m.show_viewport for m in bm.modifiers]
    for m in bm.modifiers:
        m.show_viewport = False
    dg = bpy.context.evaluated_depsgraph_get()
    ev = bm.evaluated_get(dg); em = ev.to_mesh()
    co = [bm.matrix_world @ v.co for v in em.vertices]
    ev.to_mesh_clear()
    for m, s_ in zip(bm.modifiers, shown):
        m.show_viewport = s_
    gi = bm.vertex_groups["body"].index
    body = [any(g.group == gi and g.weight > 0.5 for g in v.groups) for v in me.vertices]
    top = max(p.z for i, p in enumerate(co) if body[i])
    w = [0.0] * len(co)
    for s in (-1, 1):
        side = [p for i, p in enumerate(co) if body[i] and 0.04 < s * p.x < 0.8]
        sh = rig.matrix_world @ rig.pose.bones["upperarm_" + ("l" if s > 0 else "r")].head   # the shoulder joint, rest pose
        armpit, z = None, sh.z - 0.02
        while z > sh.z - 0.25 and armpit is None:
            xs = sorted(s * p.x for p in side if abs(p.z - z) < 0.004)
            big = [(b - a, a, b) for a, b in zip(xs, xs[1:]) if b - a > 0.015 and a > 0.55 * abs(sh.x)]
            if big:
                g = min(big, key=lambda g: g[1])
                ys = [p.y for p in side if abs(p.z - z) < 0.004 and g[1] - 0.02 < s * p.x < g[2] + 0.02]
                if ys:   # a tall body's sparse band can leave the gap with no points beside it
                    armpit = Vector((s * (g[1] + g[2]) / 2, sum(ys) / len(ys), z))
            z -= 0.004
        n = Vector((s * 0.92, 0, 0.38)).normalized()
        far = sorted(side, key=lambda p: -s * p.x)[:max(20, len(side) // 50)]   # the hand: the side's outermost points
        tip = sum(far, Vector()) / len(far)
        pivot = Vector((armpit.x + s * 0.012, armpit.y, armpit.z + 0.055))
        d = (tip - pivot).normalized()
        sm = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(max(0.0, min(1.0, (x - a) / (b - a))))
        for i, p in enumerate(co):
            if s * p.x > 0:
                w[i] = sm(-0.012, 0.03, (p - armpit).dot(n)) * sm(-0.06, 0.0, (p - pivot).dot(d))
    a = me.color_attributes.new("COLOR_0", "BYTE_COLOR", "POINT")
    for k, v in enumerate(w):
        a.data[k].color = (v, 0, 0, 1)
    me.color_attributes.active_color = a


def bake_all():
    dg = bpy.context.evaluated_depsgraph_get()
    for o in [o for o in bpy.data.objects if o.type == "MESH"]:
        me = bpy.data.meshes.new_from_object(o.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg)
        if o.data.shape_keys:
            o.shape_key_clear()
        o.modifiers.clear()
        o.data = me
        if me.color_attributes.get("COLOR_0"):
            me.color_attributes.active_color = me.color_attributes["COLOR_0"]
        mw = o.matrix_world.copy(); o.parent = None; o.matrix_world = mw
        for p in me.polygons:
            p.use_smooth = True


def landmarks(bid, bm, rig):
    d = BODIES[bid]
    V = [bm.matrix_world @ v.co for v in bm.data.vertices]
    A = [v.color[0] for v in bm.data.color_attributes["COLOR_0"].data]
    top = max(v.z for v in V)
    bone = lambda n: rig.matrix_world @ rig.pose.bones[n].head
    knee, ankle, hipj = bone("calf_l").z, bone("foot_l").z, bone("thigh_l").z
    crotch = min(v.z for v in V if abs(v.x) < 0.012 and knee < v.z < hipj + 0.05)
    hip = hipj + 0.01
    armpit = _armpit(V, A, bone("upperarm_l").z)
    eyes = bpy.data.objects["eyes"]
    ev = [eyes.matrix_world @ v.co for v in eyes.data.vertices]
    cen = [sum((v for v in ev if s * v.x > 0), Vector()) / max(1, sum(1 for v in ev if s * v.x > 0)) for s in (1, -1)]
    img = bm.material_slots[0].material.node_tree.nodes.get("Image Texture")
    avg = [0.8, 0.6, 0.5]
    if img and img.image:
        px = np.array(img.image.pixels[:]).reshape(-1, 4)
        lum = px[:, :3] @ [0.3, 0.59, 0.11]
        sel = px[(lum > 0.25) & (px[:, 3] > 0.5)]
        avg = [round(float(x), 4) for x in np.median(sel[:, :3], axis=0)]
    neck0, skull = bone("neck_01").z, bone("head").z   # the neck's base and the skull's base
    return dict(cls=d["cls"], btype=d.get("btype"), top=round(top, 4), neck=round(neck0, 4), skull=round(skull, 4), crotch=round(crotch, 4), hip=round(hip, 4), armpit=round(armpit, 4),
                knee=round(knee, 4), ankle=round(ankle, 4), eyes=[GLTF(c) for c in cen], skinAvg=avg, hairset=d["hairset"])


def _widest(V, A, z0, z1):
    best, bz = -1, z0
    for z in np.arange(z0, z1, 0.005):
        xs = [abs(v.x) for i, v in enumerate(V) if abs(v.z - z) < 0.003 and A[i] < 0.15]
        if xs and max(xs) > best:
            best, bz = max(xs), z
    return float(bz)


def _armpit(V, A, shoulder_z):
    """Highest height below the shoulder where a gap opens between the torso and the hanging arm."""
    for z in np.arange(shoulder_z - 0.03, shoulder_z - 0.3, -0.004):
        xs = sorted(v.x for v in V if abs(v.z - z) < 0.003 and v.x > 0.02)
        if any(b - a > 0.008 for a, b in zip(xs, xs[1:])):
            return float(z)
    return float(shoulder_z - 0.12)


def prepare_textures():
    """Hair textures go grey (the page tints them); every texture is at most 1024 px (eyes 256)."""
    for o in bpy.data.objects:
        if o.type != "MESH":
            continue
        for slot in o.material_slots:
            t = next((n for n in slot.material.node_tree.nodes if n.type == "TEX_IMAGE"), None)
            if not t or not t.image or t.image.get("prepared"):
                continue
            img, lim = t.image, 256 if o.name == "eyes" else 1024
            if max(img.size) > lim:
                img.scale(lim, lim)
            if o.name.startswith("hair_"):
                w, h = img.size
                px = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)
                lum = px[..., :3] @ np.array([0.3, 0.59, 0.11], dtype=np.float32)
                ref = np.percentile(lum[px[..., 3] > 0.5], 92) if (px[..., 3] > 0.5).any() else 1
                g = np.clip(lum / max(ref, 1e-3), 0, 1) ** 0.55 * 0.92   # lifted darks: tinted dark, bright baked highlights would glare
                px[..., 0] = px[..., 1] = px[..., 2] = g
                img.pixels[:] = px.ravel()
            img["prepared"] = 1


def export(bid, out, hairs=(), only_hair=False):
    clear()
    bm, rig = build(bid, hairs)
    arm_weights(bm, rig)
    pose_arms(rig)
    bake_all()
    lm = landmarks(bid, bm, rig)
    prepare_textures()
    bpy.ops.object.select_all(action="DESELECT")
    for o in bpy.data.objects:
        o.select_set(o.type == "MESH" and (o.name.startswith("hair_") if only_hair else not o.name.startswith("hair_")))
    path = os.path.join(out, (f"hair_{only_hair}" if only_hair else bid) + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_apply=False, export_attributes=True,
                              export_vertex_color="ACTIVE", export_materials="EXPORT", export_image_format="WEBP",
                              export_yup=True, export_skins=False, export_morph=False, export_animations=False)
    print("EXPORTED", os.path.basename(path), os.path.getsize(path), lm)
    return lm


def setup_render(top, face):
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"
    sc.render.resolution_x, sc.render.resolution_y = 520, 650
    sc.view_settings.view_transform = "AgX"
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.06, 0.05, 0.06, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.5
    for name, loc, en, size, col in (("key", (-0.9, -1.6, top + 0.5), 70, 1.2, (1, 0.9, 0.8)),
                                     ("fill", (1.2, -1.2, top - 0.1), 22, 1.5, (0.8, 0.85, 1)),
                                     ("rim", (0.4, 1.4, top + 0.4), 60, 0.8, (1, 0.85, 0.7))):
        L = bpy.data.lights.new(name, "AREA"); L.energy, L.size, L.color = en, size, col
        o = bpy.data.objects.new(name, L); sc.collection.objects.link(o); o.location = loc
        o.rotation_euler = (Vector(face) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
    return sc, cam


def shoot(sc, cam, path, tgt, ang, dist, lens=50):
    cam.data.lens = lens
    cam.location = tgt + Vector((math.sin(ang) * dist, -math.cos(ang) * dist, 0.02))
    cam.rotation_euler = (tgt - cam.location).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)


def face_target(bm):
    dg = bpy.context.evaluated_depsgraph_get()
    me = bm.evaluated_get(dg).to_mesh()
    top = max(v.co.z for v in me.vertices)
    ys = [v.co.y for v in me.vertices if v.co.z > top - 0.2]
    bm.evaluated_get(dg).to_mesh_clear()
    return top, Vector((0, min(ys) * 0.5, top - 0.12))


def faces(bid, out):
    clear()
    bm, rig = build(bid, BODIES[bid].get("preview_hair", HAIRSETS[BODIES[bid]["hairset"]][1][:1]))
    pose_arms(rig)
    top, face = face_target(bm)
    sc, cam = setup_render(top, face)
    for tag, ang, dist in (("front", 0.0, 0.62), ("three", 0.6, 0.62), ("side", 1.5, 0.66), ("back", 2.6, 0.7)):
        shoot(sc, cam, os.path.join(out, f"{bid}_{tag}.png"), face, ang, dist)
    shoot(sc, cam, os.path.join(out, f"{bid}_body.png"), Vector((0, 0, top * 0.52)), 0.35, 3.4 * top / 1.7)
    print("RENDERED", bid, "height %.3f" % top)


def hairs(bid, out, names):
    clear()
    bm, rig = build(bid)
    top, face = face_target(bm)
    sc, cam = setup_render(top, face)
    for h in names:
        objs = add_part(bm, "hair", h)
        for tag, ang in (("f", 0.55), ("b", 2.7)):
            shoot(sc, cam, os.path.join(out, f"hair_{h}_{tag}.png"), face + Vector((0, 0, -0.03)), ang, 0.8)
        for o in objs:
            bpy.data.objects.remove(o, do_unlink=True)
        print("HAIR", h)


def bodytypes(out):
    """bt-<type>.json: per part (body, eyebrows, eyelashes, eyes) the offsets of position (int16, 0.05 mm) and normal
    (int16, 1/16384) from f1's full body to f1's body in that type, and the landmarks' offsets."""
    import base64, struct as st
    def read(path):
        b = open(path, "rb").read(); L = st.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + L]); binb = b[28 + L:]
        def acc(i):
            a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]
            return np.frombuffer(binb, np.float32, a["count"] * 3, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, 3)
        return {n["name"]: {k: acc(j["meshes"][n["mesh"]]["primitives"][0]["attributes"][k]) for k in ("POSITION", "NORMAL")} for n in j["nodes"]}
    lm = json.load(open(os.path.join(out, "landmarks.json")))
    b64 = lambda a: base64.b64encode(np.clip(np.round(a), -32767, 32767).astype("<i2").tobytes()).decode()
    base = read(os.path.join(out, "f1.glb"))
    for t in BODY_TYPES:
        if t == "full":
            continue
        other, parts = read(os.path.join(out, f"f1-{t}.glb")), {}
        for name, g in base.items():
            dp, dn = other[name]["POSITION"] - g["POSITION"], other[name]["NORMAL"] - g["NORMAL"]
            parts[name] = dict(n=len(dp), dp=b64(dp / 5e-5), dn=b64(dn * 16384))
        a, b = lm["f1"], lm[f"f1-{t}"]
        dl = {k: round(b[k] - a[k], 5) for k in a if isinstance(a[k], float) and k in b}
        dl["eyes"] = [[round(q - p, 5) for p, q in zip(e0, e1)] for e0, e1 in zip(a["eyes"], b["eyes"])]
        path = os.path.join(os.path.dirname(os.path.abspath(out)), f"bt-{t}.json")
        json.dump(dict(type=t, lm=dl, parts=parts), open(path, "w"))
        print("BODYTYPE", t, os.path.getsize(path), {k: round(float(np.abs(other[k]["POSITION"] - base[k]["POSITION"]).max()), 4) for k in base})


def read_glb(path, attrs=("POSITION", "NORMAL")):
    import struct as st
    b = open(path, "rb").read(); L = st.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + L]); binb = b[28 + L:]
    def acc(i):
        a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]; k = {"VEC3": 3, "VEC4": 4}[a["type"]]
        dt = {5126: np.float32, 5123: np.uint16, 5121: np.uint8}[a["componentType"]]
        x = np.frombuffer(binb, dt, a["count"] * k, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, k)
        return x.astype(np.float32) / {np.float32: 1, np.uint16: 65535, np.uint8: 255}[dt]
    return {n["name"]: {k: acc(j["meshes"][n["mesh"]]["primitives"][0]["attributes"][k]) for k in attrs
                        if k in j["meshes"][n["mesh"]]["primitives"][0]["attributes"]} for n in j["nodes"]}


def butt_lift(g, lm):
    """The high end of 'butt lift': the lower buttocks raised and rounded a little, on the body only (MPFB has no
    target for it). Smooth weights over height, side and depth; arms excluded by their weight (COLOR_0)."""
    P = g["body"]["POSITION"]; A = g["body"]["COLOR_0"][:, 0] if "COLOR_0" in g["body"] else np.zeros(len(P))
    x, y, z = P[:, 0], P[:, 1], P[:, 2]; cr, hp = lm["crotch"], lm["hip"]; s = (lm["top"] / 1.65)
    ss = lambda a, b, v: np.clip((v - a) / (b - a), 0, 1) ** 2 * (3 - 2 * np.clip((v - a) / (b - a), 0, 1))
    band = (y > cr - 0.12 * s) & (y < hp + 0.15 * s) & (np.abs(x) < 0.2 * s) & (A < 0.5)
    zc = np.median(z[band])
    back = ss(0.0, 0.03 * s, zc - z) * (A < 0.5)
    lat = 1 - ss(0.13 * s, 0.19 * s, np.abs(x))
    fold = cr + 0.02 * s
    up = ss(cr - 0.1 * s, fold, y) * (1 - ss(fold, hp + 0.14 * s, y))   # most at the fold, none at the thigh or the waist
    w = back * lat * up
    bell = ss(fold - 0.03 * s, fold + 0.05 * s, y) * (1 - ss(hp, hp + 0.12 * s, y))   # fuller and rounder across the middle
    d = np.zeros_like(P); d[:, 1] = 0.042 * s * w; d[:, 2] = -0.022 * s * w * bell
    return d


def sliders(out):
    """sl-<cls>.json beside the page: per slider its label and group, and per end (lo, hi) the offsets from the base
    body, sparse (vertex index uint16, position int16 at 0.05 mm, normal int16 at 1/16384) per part, and the
    landmarks' offsets."""
    import base64
    b64 = lambda a, t: base64.b64encode(np.ascontiguousarray(a).astype(t).tobytes()).decode()
    q = lambda a, sc: np.clip(np.round(a * sc), -32767, 32767)
    lm0 = json.load(open(os.path.join(out, "landmarks.json")))
    for c, base_id in SL_BASE.items():
        sdir = os.path.join(out, "sl_" + c)
        if not os.path.isdir(sdir):
            continue
        lms = json.load(open(os.path.join(sdir, "landmarks.json")))
        base = read_glb(os.path.join(out, base_id + ".glb"), ("POSITION", "NORMAL", "COLOR_0")); bl = lm0[base_id]
        res = dict(cls=c, base=base_id, sliders=[])
        for sid, lab, grp, cls, lo, hi in SLIDERS:
            if c not in cls:
                continue
            ent = dict(id=sid, label=lab, group=grp)
            for end in ("lo", "hi"):
                if sid == "buttlift":
                    dp = butt_lift(base, bl) * (1 if end == "hi" else -1)
                    diffs = {"body": (dp, np.zeros_like(dp))}; dl = {}
                else:
                    bid = f"sl-{c}-{sid}-{end}"; o = read_glb(os.path.join(sdir, bid + ".glb")); el = lms[bid]
                    if sid == "age":   # MPFB shrinks the young: keep the base's height, scaled about the feet, so age changes the face
                        k_ = bl["top"] / el["top"]
                        for k in o: o[k]["POSITION"] = o[k]["POSITION"] * k_
                        el = {k: (v * k_ if isinstance(v, float) else v) for k, v in el.items()}
                        el["eyes"] = [[x * k_ for x in e] for e in el["eyes"]]
                    diffs = {k: (o[k]["POSITION"] - base[k]["POSITION"], o[k]["NORMAL"] - base[k]["NORMAL"]) for k in base}
                    dl = {k: round(el[k] - bl[k], 5) for k in bl if isinstance(bl[k], float) and k in el}
                    dl["eyes"] = [[round(b - a, 5) for a, b in zip(e0, e1)] for e0, e1 in zip(bl["eyes"], el["eyes"])]
                gain = SL_GAIN.get(sid, 1.0)
                dl = {k: (round(v * gain, 5) if k != "eyes" else [[round(x * gain, 5) for x in e] for e in v]) for k, v in dl.items()}
                parts = {}
                for k, (dp, dn) in diffs.items():
                    dp, dn = dp * gain, dn * gain
                    keep = np.where((np.abs(dp).max(1) > 2e-5) | (np.abs(dn).max(1) > 1e-3))[0]
                    if len(keep):
                        parts[k] = dict(n=len(base[k]["POSITION"]), i=b64(keep, "<u2"), dp=b64(q(dp[keep], 2e4), "<i2"), dn=b64(q(dn[keep], 16384), "<i2"))
                ent[end] = dict(lm=dl, parts=parts)
            res["sliders"].append(ent)
            print("SLIDER", c, sid, {e: {k: len(v["i"]) * 3 // 8 for k, v in ent[e]["parts"].items()} for e in ("lo", "hi")})
        path = os.path.join(os.path.dirname(os.path.abspath(out)), f"sl-{c}.json")
        json.dump(res, open(path, "w"))
        print("SLIDERS", c, os.path.getsize(path))


if __name__ == "__main__":
    a = sys.argv[sys.argv.index("--") + 1:]
    mode, out, rest = a[0], a[1], a[2:]
    os.makedirs(out, exist_ok=True)
    if mode == "faces":
        for bid in rest or list(BODIES):
            faces(bid, out)
    elif mode == "hairs":
        hairs(rest[0], out, rest[1:] or (MEN_HAIR if BODIES[rest[0]]["cls"] == "m" else WOMEN_HAIR))
    elif mode == "export":
        path = os.path.join(out, "landmarks.json")
        allm = json.load(open(path)) if os.path.exists(path) else {}
        for bid in rest or list(BODIES):
            allm[bid] = export(bid, out)
        json.dump(allm, open(path, "w"), indent=1)
    elif mode == "check":      # every target name of every body resolves
        for b, d in BODIES.items():
            for t in d.get("face", {}):
                try:
                    sides(t)
                except KeyError as e:
                    print("BAD", b, t)
        print("CHECKED", len(BODIES), "bodies", sum(1 for b in BODIES if b.startswith("sl-")), "slider ends")
    elif mode == "sliders":    # run after export of the base bodies and of sl-<cls>-* into <out>/sl_<cls>
        sliders(out)
    elif mode == "slexport":   # export every slider end of a class: slexport <out> <cls>
        rest = [b for b in BODIES if b.startswith(f"sl-{rest[0]}-")]
        path = os.path.join(out, "landmarks.json")
        allm = json.load(open(path)) if os.path.exists(path) else {}
        for bid in rest:
            if bid not in allm:
                allm[bid] = export(bid, out)
                json.dump(allm, open(path, "w"), indent=1)
    elif mode == "bodytypes":   # run after export of f1 and f1-<type>; writes bt-<type>.json beside the page
        bodytypes(out)
    elif mode == "hairsets":
        for hs in rest or list(HAIRSETS):
            export(HAIRSETS[hs][0], out, HAIRSETS[hs][1], only_hair=hs)
