extends GutTest
## The plan's whole output pinned to the bit: every map field and its bounds,
## every shape record and the near lists, the sites, the wild oases with their
## stamps, the groves, the kept discs and the gives, each part's SHA-256 (its
## first 16 hex digits) for WADIS as its design pins it and for two rolled
## deserts. The expected digests were taken on bb0b694, before Task 14's speed
## work on the plan (the smaller WADIS plan): the plan builds as it did then.
## A change to the plan's output, or to a part's records (a field added to a
## site or a stamp), changes a digest here on purpose; re-take them only for a
## change meant to move the land.

const WORLDS := {
	"wadis": {
		"dials": "5dcd67040190c839", "map": "b3c1ec1b8ceb37e6", "seas": "9ab8e51f26b8a7c8",
		"ranges": "49f9a78a03e1e616", "plateaus": "7aca69df6e52458d", "canyons": "4c982767c13609e3",
		"buttes": "159ca26449a3bcc5", "spurs": "256d06a78bf87055", "near": "1a50e2219b25c505",
		"sites": "3d027c5d05d9acac", "wild": "b82ecc3fe4d25ad5", "stamps": "2e5981b9a73083b3",
		"groves": "bc4e89b60a21a0ab", "keeps": "d80371eb89ac40d1", "gives": "280263b8515b99c4",
	},
	"seed 8": {
		"dials": "646e668c46f4c09f", "map": "f937716d4832b321", "seas": "41ce0f8629a56525",
		"ranges": "157018c7a4a5dfce", "plateaus": "c348d973e1358415", "canyons": "1c56f7e9fc92b7a7",
		"buttes": "9c4b6be7d4219f19", "spurs": "66d126271254e63d", "near": "cdce3484f2c24479",
		"sites": "84385889de4053d7", "wild": "e0066346c7cf9700", "stamps": "5bf3360f85ebaff6",
		"groves": "3880204344bdc9a0", "keeps": "eda8679c28c3e4d3", "gives": "280263b8515b99c4",
	},
	"seed 119": {
		"dials": "5f5de89c6dec586a", "map": "c3e1b6e4dedacf56", "seas": "a7965634a8050f55",
		"ranges": "1e55241307a32b02", "plateaus": "dd36551e06e51755", "canyons": "e544ec958a2f1506",
		"buttes": "7bcb9c2000b0025c", "spurs": "e404bc8275df6b15", "near": "086e7a621f8f800a",
		"sites": "bbe0a9b07dfbdb92", "wild": "ba7cec6d125898a6", "stamps": "24ac5156d91de4d7",
		"groves": "39590bc0d81d022b", "keeps": "eda8679c28c3e4d3", "gives": "280263b8515b99c4",
	},
}

func _recipe(world: String) -> WorldRecipe:
	if world == "wadis":
		return SystemRecipe.from_seed(1337).body(&"p3").recipe
	return WorldRecipe.from_seed(int(world.trim_prefix("seed ")))

func test_the_plan_builds_what_it_built_before_task_14():
	for world: String in WORLDS:
		var r := _recipe(world)
		assert_true(r.is_desert(), "%s is a desert" % world)
		var got := parts_of(WorldPlan.build(r))
		gut.p("%s: %s" % [world, got])
		var want: Dictionary = WORLDS[world]
		for part: String in want:
			assert_eq(got[part], want[part], "%s: %s" % [world, part])

## Each part of plan `p`'s output, as its digest.
static func parts_of(p: WorldPlan) -> Dictionary:
	var fields := []
	for f in WorldPlan.S_SIZE:
		fields.append(p.map.values_of(f))
	return {
		"dials": _sha(p.dials),
		"map": _sha([fields, p.map._low, p.map._high, p.sea_level]),
		"seas": _sha(p.shapes.seas),
		"ranges": _sha(p.shapes.ranges),
		"plateaus": _sha(p.shapes.plateaus),
		"canyons": _sha(p.shapes.canyons),
		"buttes": _sha(p.shapes.buttes),
		"spurs": _sha(p.shapes.spurs),
		"near": _sha([p.shapes.kinds, p.shapes._near_from, p.shapes._near, p.shapes._near_first, p.shapes._near_last]),
		"sites": _sha(p.sites),
		"wild": _sha(p.wild),
		"stamps": _sha(p.stamps),
		"groves": _sha(p.groves),
		"keeps": _sha([p.keeps_centre, p.keeps_cos, p._keep_dirs]),
		"gives": _sha(p.gives),
	}

## The first 16 hex digits of the SHA-256 of `v` written out by _enc.
static func _sha(v: Variant) -> String:
	var bytes := PackedByteArray()
	_enc(v, bytes, {}, 0)
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(bytes)
	return h.finish().hex_encode().substr(0, 16)

## `v` as bytes: an object by its class and its script variables in order (one
## seen before by its first number, `seen`), a dictionary and an array by their
## size and items, anything else as var_to_bytes writes it (floats to the bit).
static func _enc(v: Variant, out: PackedByteArray, seen: Dictionary, depth: int) -> void:
	if depth > 12:
		out.append_array("<deep>".to_utf8_buffer())
		return
	match typeof(v):
		TYPE_OBJECT:
			if v == null:
				out.append_array("null".to_utf8_buffer())
				return
			var o: Object = v
			var id := o.get_instance_id()
			if seen.has(id):
				out.append_array(("ref%d" % seen[id]).to_utf8_buffer())
				return
			seen[id] = seen.size()
			out.append_array(o.get_class().to_utf8_buffer())
			for prop: Dictionary in o.get_property_list():
				if prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE == 0:
					continue
				out.append_array(String(prop.name).to_utf8_buffer())
				_enc(o.get(prop.name), out, seen, depth + 1)
		TYPE_DICTIONARY:
			var d: Dictionary = v
			out.append_array(("{%d" % d.size()).to_utf8_buffer())
			for k in d:
				_enc(k, out, seen, depth + 1)
				_enc(d[k], out, seen, depth + 1)
		TYPE_ARRAY:
			var a: Array = v
			out.append_array(("[%d" % a.size()).to_utf8_buffer())
			for e in a:
				_enc(e, out, seen, depth + 1)
		_:
			out.append_array(var_to_bytes(v))
