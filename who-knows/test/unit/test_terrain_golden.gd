extends GutTest
## Today's ground, pinned to the bit: every non-desert world at full detail and
## Wadoo's kept ground. Made by golden/make_terrain_golden.gd on the code as it
## was before the WADIS land plan, when WADIS was its rolled size.

const GOLDEN := "res://test/unit/golden/terrain_golden.json"

## Numbers are stored as the 16 hex digits of their 64-bit pattern (JSON text loses bits).
func _f(h: String) -> float:
	var b := PackedByteArray()
	b.resize(8)
	b.encode_u32(4, h.substr(0, 8).hex_to_int())
	b.encode_u32(0, h.substr(8, 8).hex_to_int())
	return b.decode_double(0)

func _golden() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(GOLDEN))

func test_every_other_world_keeps_its_ground_to_the_bit():
	for w: Dictionary in _golden().worlds:
		var t := WorldTerrain.new(WorldRecipe.from_seed(int(w.seed)))
		for s: Array in w.samples:
			var d := Vector3(_f(s[0]), _f(s[1]), _f(s[2]))
			assert_eq(t.height_at(d), _f(s[3]))
			assert_eq(t.colour_at(d, 0.2, 8.0), Color(_f(s[4]), _f(s[5]), _f(s[6])))
			# Full detail (quad_m 0) is the default; asked for by name, the same.
			assert_eq(t.height_at(d, 0.0), _f(s[3]))
			assert_eq(t.colour_at(d, 0.2, 8.0, 0.0), Color(_f(s[4]), _f(s[5]), _f(s[6])))

## Wadoo's stored ground may be this far (m) from the kept ground at the same
## metres off: a stored sample is a 32-bit direction on the rolled world, and a
## metres offset holds its place only to a 32-bit step there (about 3 mm), which
## moves the dunes by up to about 0.3 mm (the owner's choice B, 2026-12-01).
const WADOO_GOLDEN_MM := 0.001

## WADIS as the seed rolled it, with the rest of its design: radius_m is
## ground_radius_m, about 55 km. Its range and mountain pins are left out: they
## are set for the 27.5 km world, and the kept disc's ground, which is all this
## world is asked for, is no range's.
func _untweaked_wadis(r: WorldRecipe) -> WorldRecipe:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/systems/kesdra.json"))
	data["bodies"]["p3"]["tweak"].erase("radius")
	data["bodies"]["p3"]["plan"]["pins"].erase("range")
	data["bodies"]["p3"]["plan"]["pins"].erase("mountain")
	data["bodies"]["p3"]["plan"]["pins"].erase("lab_canyon")
	var u := WorldRecipe.from_seed(r.seed, WorldRecipe.Kind.PLANET)
	SystemDesign.from_data(data).apply_to(u, &"p3")
	return u

## Each Wadoo sample is a direction on WADIS as the seed rolled it (ground_radius_m,
## about 55 km). It is turned into metres east and north of Wadoo on the rolled
## world and placed there on WADIS as it is (radius_m; the smaller WADIS spec §9).
## There the ground is the rolled world's to the bit, read at the kept frame's own
## direction (ground_dir), and within WADOO_GOLDEN_MM of the stored height.
func test_wadoo_keeps_its_ground_to_the_bit():
	var r := SystemRecipe.from_seed(1337).body(&"p3").recipe
	var t := WorldTerrain.new(r)
	var u := _untweaked_wadis(r)
	assert_eq(u.radius_m, r.ground_radius_m)
	var then_t := WorldTerrain.new(u)
	var wadoo: Vector3 = r.pin_places[&"oasis"]
	var frame := WorldTerrain.kept_frame(SystemDesign.frame_at(wadoo, 0.0))
	for s: Array in _golden().wadoo:
		var then := Vector3(_f(s[0]), _f(s[1]), _f(s[2]))
		var m := WorldTerrain.metres_off(then, frame, r.ground_radius_m)
		var now := WorldTerrain.dir_off(m[0], m[1], frame, r.radius_m)
		# The same metres off on both worlds, and inside the kept disc.
		var metres := sqrt(m[0] * m[0] + m[1] * m[1])
		assert_almost_eq(metres, then.angle_to(wadoo) * r.ground_radius_m, 0.05)
		assert_almost_eq(metres, now.angle_to(wadoo) * r.radius_m, 0.05)
		assert_lt(metres, 2000.01)
		var back := t.ground_dir(now)
		var mb := WorldTerrain.metres_off(back, frame, r.ground_radius_m)
		assert_almost_eq(mb[0], m[0], 0.01)
		assert_almost_eq(mb[1], m[1], 0.01)
		var kept := then_t.height_at(back)
		assert_eq(t.height_at(now), kept)
		assert_eq(t.height_at(now, 0.0), kept)
		assert_almost_eq(t.height_at(now), _f(s[3]), WADOO_GOLDEN_MM)

## WADIS as it is, every pin of its design in (its ranges, its mountain, the lab's
## canyon and site, which the plan builds a terrain mid-way to find): Wadoo's kept
## ground is still the stored ground, at the same points and to the same
## WADOO_GOLDEN_MM.
func test_wadoo_keeps_its_ground_with_the_lab_s_canyon_in():
	var r := SystemRecipe.from_seed(1337).body(&"p3").recipe
	var p := r.plan()
	assert_gte(p.mountain_range, 0, "Wadoo's mountain")
	assert_gte(p.lab_canyon, 0, "the lab's canyon")
	assert_not_null(p.lab_site, "the lab's site")
	var t := WorldTerrain.new(r)
	var wadoo: Vector3 = r.pin_places[&"oasis"]
	var frame := WorldTerrain.kept_frame(SystemDesign.frame_at(wadoo, 0.0))
	var samples: Array = _golden().wadoo
	assert_gt(samples.size(), 0)
	for s: Array in samples:
		var m := WorldTerrain.metres_off(Vector3(_f(s[0]), _f(s[1]), _f(s[2])), frame, r.ground_radius_m)
		var now := WorldTerrain.dir_off(m[0], m[1], frame, r.radius_m)
		assert_lt(now.angle_to(wadoo) * r.radius_m, 2000.01, "inside the kept disc")
		assert_almost_eq(t.height_at(now), _f(s[3]), WADOO_GOLDEN_MM)
		assert_almost_eq(t.height_at(now, 0.0), _f(s[3]), WADOO_GOLDEN_MM)

## ground_dir writes metres_off and dir_off out (Task 14, for speed): the same
## direction to the bit as the two calls give, at Wadoo's samples, at its place
## and over the rest of the world, where a height reads it.
func test_ground_dir_is_metres_off_then_dir_off_to_the_bit():
	var r := SystemRecipe.from_seed(1337).body(&"p3").recipe
	var t := WorldTerrain.new(r)
	var wadoo: Vector3 = r.pin_places[&"oasis"]
	var frame := WorldTerrain.kept_frame(SystemDesign.frame_at(wadoo, 0.0))
	var dirs: Array[Vector3] = [wadoo, Vector3(frame[0], frame[1], frame[2])]
	for s: Array in _golden().wadoo:
		var m := WorldTerrain.metres_off(Vector3(_f(s[0]), _f(s[1]), _f(s[2])), frame, r.ground_radius_m)
		dirs.append(WorldTerrain.dir_off(m[0], m[1], frame, r.radius_m))
	var rng := RandomNumberGenerator.new()
	rng.seed = 14
	for k in 500:
		dirs.append(Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized())
	for d in dirs:
		var m := WorldTerrain.metres_off(d, frame, r.radius_m)
		assert_eq(t.ground_dir(d), WorldTerrain.dir_off(m[0], m[1], frame, r.ground_radius_m))

func test_wadis_is_half_across():
	var recipe := SystemRecipe.from_seed(1337).body(&"p3").recipe
	assert_eq(recipe.radius_m, 27500.0)
	assert_ne(recipe.ground_radius_m, 27500.0)
