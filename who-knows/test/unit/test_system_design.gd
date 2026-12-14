extends GutTest

## System designs (desert world spec §8; phase 3 plan, Task 3): tweaks, stamps
## and places from JSON, validated, and no change at all where there is no design.

const TEST_FILE := "user://test_system_design.json"
const FIELDS: Array[String] = ["name", "radius_m", "relief_m", "surface_gravity", "archetype", "palette", "atmosphere"]

## The designs, as dictionaries, from the data and for tests.
func _design(bodies: Dictionary, seed := 4242) -> SystemDesign:
	return SystemDesign.from_data({"seed": seed, "bodies": bodies}, "test")

func _first_planet(system: SystemRecipe) -> SystemBody:
	return system.planets()[0]

func _problems(bodies: Dictionary) -> PackedStringArray:
	var system := SystemRecipe.from_seed(4242, false)
	return _design(bodies).problems(system)

func _write(data: Dictionary) -> void:
	var file := FileAccess.open(TEST_FILE, FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()

func after_all() -> void:
	DirAccess.remove_absolute(TEST_FILE)

func test_every_design_in_the_data_is_valid() -> void:
	var files := DirAccess.get_files_at(SystemDesign.DIR)
	assert_gt(files.size(), 0, "there is at least the kesdra design")
	for file in files:
		if file.get_extension() != "json":
			continue
		var design := SystemDesign.load_file("%s/%s" % [SystemDesign.DIR, file])
		assert_not_null(design, file)
		var system := SystemRecipe.from_seed(design.seed)
		assert_eq(design.problems(system), PackedStringArray(), file)

func test_a_tweak_changes_only_its_fields() -> void:
	var plain := SystemRecipe.from_seed(4242, false)
	var target := _first_planet(plain)
	_write({"seed": 4242, "bodies": {str(target.id): {"tweak": {"name": "WELL MET", "palette": "ice"}}}})
	var design := SystemDesign.load_file(TEST_FILE)
	var changed := SystemRecipe.with_design(4242, design)
	var was := plain.body(target.id).recipe
	var now := changed.body(target.id).recipe
	assert_eq(now.name, "WELL MET")
	assert_eq(SpacePalette.WORLDS[now.palette][&"name"], &"ice")
	for field in ["radius_m", "relief_m", "surface_gravity", "archetype", "atmosphere"]:
		assert_eq(now.get(field), was.get(field), field)
	assert_eq(changed.bodies.size(), plain.bodies.size())
	for b in plain.bodies:
		if b.id == target.id:
			continue
		var other := changed.body(b.id)
		if b.parent_id != target.id:
			assert_eq(other.name, b.name, "%s's name" % b.id)
		assert_eq(other.point.minus(b.point).length(), 0.0, "%s's point" % b.id)
		if b.recipe != null:
			for field in FIELDS:
				assert_eq(other.recipe.get(field), b.recipe.get(field), "%s's %s" % [b.id, field])
			assert_eq(other.recipe.stamps.size(), 0)

func test_a_renamed_planet_names_its_moons() -> void:
	var plain: SystemRecipe
	var planet: SystemBody
	for seed in range(4242, 4342):
		plain = SystemRecipe.from_seed(seed, false)
		for p in plain.planets():
			if not plain.moons_of(p).is_empty() and planet == null:
				planet = p
		if planet != null:
			break
	assert_not_null(planet, "some seed has a planet with moons")
	var design := _design({str(planet.id): {"tweak": {"name": "HALLOW"}}}, plain.seed)
	var changed := SystemRecipe.with_design(plain.seed, design)
	assert_eq(changed.body(planet.id).name, "HALLOW")
	for m in changed.moons_of(changed.body(planet.id)):
		assert_true(m.name.begins_with("HALLOW "), m.name)
	assert_eq(changed.warp_target(planet.id).name, "HALLOW")

func test_stamps_land_on_the_recipe() -> void:
	var plain := SystemRecipe.from_seed(4242, false)
	var id := str(_first_planet(plain).id)
	var bodies := {id: {
		"places": [{"id": "camp", "name": "CAMP", "lat": 20.0, "lon": 35.0, "heading": 30.0}],
		"stamps": [
			{"id": "floor", "kind": "flatten", "place": "camp", "at": [12.0, -7.0], "radius": 60.0, "edge": 40.0, "ground": ""},
			{"id": "pool", "kind": "basin", "lat": 20.0, "lon": 35.0, "radius": 17.0, "floor": 9.0, "depth": 1.3},
		]}}
	var design := _design(bodies, plain.seed)
	var system := SystemRecipe.with_design(plain.seed, design)
	var recipe := system.body(StringName(id)).recipe
	var place := design.places_on(StringName(id))[0]
	assert_eq(recipe.stamps.size(), 2)
	var want := place.local_dir(12.0, -7.0, recipe.radius_m)
	assert_lt(recipe.stamps[0].centre.distance_to(want), 1e-9)
	assert_eq(recipe.stamps[0].radius, 60.0)
	assert_true(is_nan(recipe.stamps[0].level), "no level pinned: the terrain finds it")
	assert_eq(recipe.stamps[1].kind, TerrainStamp.Kind.BASIN)
	assert_eq(recipe.stamps[1].floor_radius, 9.0)
	assert_eq(recipe.stamps[1].depth, 1.3)
	assert_lt(recipe.stamps[1].centre.distance_to(SystemDesign.dir_of(20.0, 35.0)), 1e-12)
	# The offset really is 12 m east and 7 m south of the place, in metres on the ground.
	var off := (want - place.dir()) * recipe.radius_m
	assert_almost_eq(off.length(), Vector2(12.0, 7.0).length(), 0.01)
	assert_eq(system.places().filter(func(p): return not (String(p.id).begins_with("wild_") or String(p.id).begins_with("grove_"))).size(), 1, "the designed place, then any wild ones and groves")
	assert_eq(design.problems(system), PackedStringArray())

func test_problems_name_the_body() -> void:
	var plain := SystemRecipe.from_seed(4242, false)
	var id := str(_first_planet(plain).id)
	var flat := {"id": "a", "kind": "flatten", "lat": 10.0, "lon": 10.0, "radius": 50.0, "edge": 20.0}
	var cases := {
		"no such body": {"p99": {"tweak": {}}},
		"unknown tweak key": {id: {"tweak": {"colour": "red"}}},
		"unknown archetype": {id: {"tweak": {"archetype": "SWAMP"}}},
		"unknown atmosphere": {id: {"tweak": {"atmosphere": "SOUP"}}},
		"unknown palette": {id: {"tweak": {"palette": "mauve"}}},
		"unknown stamp key": {id: {"stamps": [flat.merged({"colour": 1}, true)]}},
		"latitude": {id: {"stamps": [flat.merged({"lat": 95.0}, true)]}},
		"keep outside 0 to 1": {id: {"stamps": [flat.merged({"keep": 1.0}, true)]}},
		"ground the palette lacks": {id: {"tweak": {"palette": "ice"}, "stamps": [flat.merged({"ground": "pad"}, true)]}},
		"stamps that overlap": {id: {"stamps": [flat, flat.merged({"id": "b", "lon": 10.01}, true)]}},
		"a place off the flat": {id: {"stamps": [flat],
			"places": [{"id": "far", "lat": 40.0, "lon": 10.0}]}},
		"a stamp's place that is not there": {id: {"stamps": [{"id": "s", "place": "nowhere", "at": [0, 0], "radius": 5.0}]}},
		"a mesa with no height": {id: {"stamps": [flat.merged({"kind": "mesa"}, true)]}},
		"a mesa with no edge": {id: {"stamps": [flat.merged({"kind": "mesa", "height": 6.0, "edge": 0.0}, true)]}},
		"a mesa stretched under 1": {id: {"stamps": [flat.merged({"kind": "mesa", "height": 6.0, "stretch": 0.5}, true)]}},
		"a mesa wobbled by half": {id: {"stamps": [flat.merged({"kind": "mesa", "height": 6.0, "wobble": 0.5}, true)]}},
		"a stretched flatten": {id: {"stamps": [flat.merged({"stretch": 2.0}, true)]}},
	}
	for label: String in cases:
		var out := _problems(cases[label])
		assert_eq(out.size(), 1, "%s: %s" % [label, out])
		if out.size() == 1:
			assert_string_contains(out[0], "p99" if label == "no such body" else id, label)

func test_problems_pass_stamps_that_nest_or_keep_apart() -> void:
	var plain := SystemRecipe.from_seed(4242, false)
	var id := str(_first_planet(plain).id)
	var floor_stamp := {"id": "floor", "kind": "flatten", "lat": 10.0, "lon": 10.0, "radius": 120.0, "edge": 150.0}
	var pad := {"id": "pad", "kind": "flatten", "lat": 10.0, "lon": 10.0, "radius": 26.0, "edge": 4.0}
	var far := {"id": "far", "kind": "flatten", "lat": 11.0, "lon": 10.0, "radius": 26.0, "edge": 4.0}
	var places := [{"id": "home", "lat": 10.0, "lon": 10.0}]
	assert_eq(_problems({id: {"stamps": [floor_stamp, pad, far], "places": places}}), PackedStringArray())
	assert_eq(_problems({id: {"stamps": [pad, floor_stamp]}}).size(), 1, "the outer one comes first")

## A MESA (Rework 1) reads from the file: its kind and its height.
func test_a_mesa_reads_from_the_file() -> void:
	var d := SystemDesign.new()
	d.seed = 4242
	d.bodies = {"x": {"stamps": [{"id": "ledge", "kind": "mesa", "lat": 1.0, "lon": 1.0, "radius": 14.0,
		"edge": 5.5, "height": 6.0, "ground": "ground_high"}]}}
	var errors := PackedStringArray()
	var out := d._stamps(&"x", 10000.0, errors)
	assert_eq(errors, PackedStringArray())
	assert_eq(out.size(), 1)
	assert_eq(out[0].kind, TerrainStamp.Kind.MESA)
	assert_eq(out[0].height, 6.0)
	assert_eq(out[0].reach(), 19.5)
	assert_true(is_nan(out[0].level), "its level is the ground's mean, found by the terrain")

## Round 2's ledge: a mesa's stretch, heading and wobble. Its long axis points
## along its heading (clockwise from north), and its reach is the long axis's.
func test_a_long_mesa_reads_from_the_file() -> void:
	var d := SystemDesign.new()
	d.seed = 4242
	d.bodies = {"x": {"stamps": [{"id": "ledge", "kind": "mesa", "lat": 1.0, "lon": 1.0, "radius": 20.0,
		"edge": 5.5, "height": 6.0, "stretch": 2.5, "heading": 90.0, "wobble": 0.1}]}}
	var errors := PackedStringArray()
	var out := d._stamps(&"x", 10000.0, errors)
	assert_eq(errors, PackedStringArray())
	assert_eq(out.size(), 1)
	var s: TerrainStamp = out[0]
	assert_eq([s.stretch, s.heading, s.wobble], [2.5, 90.0, 0.1])
	assert_almost_eq(s.reach(), 20.0 * 1.1 + 5.5, 1e-9)
	var north := (Vector3.UP - s.centre * s.centre.y).normalized()
	var east := north.cross(s.centre)
	assert_almost_eq(s.axis.normalized().dot(east), 1.0, 1e-6, "heading 90: its long axis points east")
	assert_lt(absf(s.axis.dot(s.centre)), 1e-6, "along the ground")

## How far two stamps are from breaking nest-or-apart (m): apart, the gap
## between their reaches; nested, how far inside the outer's flat part the
## inner's reach lies. Under 0 is a problem.
func test_the_margin_between_two_stamps() -> void:
	var a := TerrainStamp.new()
	a.radius = 120.0
	a.edge = 150.0
	a.centre = SystemDesign.dir_of(0.0, 0.0)
	var b := TerrainStamp.new()
	b.radius = 5.0
	b.edge = 1.5
	var world := 27300.0
	b.centre = SystemDesign.dir_of(0.0, rad_to_deg(100.0 / world))
	assert_almost_eq(SystemDesign.stamp_margin(a, b, world), 13.5, 0.001, "nested: 120 - (100 + 6.5)")
	var c := TerrainStamp.new()
	c.radius = 5.0
	c.edge = 1.5
	c.centre = SystemDesign.dir_of(0.0, rad_to_deg(115.0 / world))
	assert_almost_eq(SystemDesign.stamp_margin(b, c, world), 2.0, 0.001, "apart: 15 - 13")
	c.centre = SystemDesign.dir_of(0.0, rad_to_deg(110.0 / world))
	assert_lt(SystemDesign.stamp_margin(b, c, world), 0.0, "overlapping")

## A CLEAR changes no height, so it may overlap or enclose any stamp (Kerzental's pad clearing,
## its track against the village floor); two stamps that change the ground still may not.
func test_a_clear_may_overlap_any_stamp() -> void:
	var world := 7000.0
	var floor_stamp := TerrainStamp.new()
	floor_stamp.id = &"floor"
	floor_stamp.radius = 141.0
	floor_stamp.edge = 60.0
	floor_stamp.centre = SystemDesign.dir_of(0.0, 0.0)
	var pad := TerrainStamp.new()
	pad.id = &"pad"
	pad.radius = 26.0
	pad.edge = 4.0
	pad.centre = SystemDesign.dir_of(0.0, rad_to_deg(236.0 / world))
	var clear := TerrainStamp.new()
	clear.id = &"pad_clear"
	clear.kind = TerrainStamp.Kind.CLEAR
	clear.radius = 66.0
	clear.centre = pad.centre
	var d := SystemDesign.new()
	var bad := PackedStringArray()
	var both: Array[TerrainStamp] = [floor_stamp, clear, pad]
	d._overlap_problems(&"x", both, world, bad)
	assert_eq(bad, PackedStringArray(), "a clear round a pad overlaps the floor's blend and encloses the pad")
	var near_pad := TerrainStamp.new()
	near_pad.id = &"near"
	near_pad.radius = 26.0
	near_pad.edge = 4.0
	near_pad.centre = SystemDesign.dir_of(0.0, rad_to_deg(220.0 / world))
	var clash: Array[TerrainStamp] = [floor_stamp, near_pad]
	d._overlap_problems(&"x", clash, world, bad)
	assert_eq(bad.size(), 1, "two flattens that overlap are still a problem: %s" % str(bad))

func test_a_malformed_file_is_null_and_an_error() -> void:
	var file := FileAccess.open(TEST_FILE, FileAccess.WRITE)
	file.store_string("{ not json")
	file.close()
	assert_null(SystemDesign.load_file(TEST_FILE))
	assert_push_error("is not a system design")

func test_lat_lon_frame() -> void:
	assert_lt(SystemDesign.dir_of(0.0, 0.0).distance_to(Vector3.RIGHT), 1e-9)
	assert_lt(SystemDesign.dir_of(90.0, 0.0).distance_to(Vector3.UP), 1e-9)
	assert_lt(SystemDesign.dir_of(0.0, 90.0).distance_to(Vector3(0.0, 0.0, -1.0)), 1e-9)
	var d := SystemDesign.dir_of(30.0, 40.0)
	var frame := SystemDesign.frame_at(d, 0.0)
	assert_lt(frame.y.distance_to(d), 1e-9)
	var north := -frame.z
	assert_gt(north.dot(Vector3.UP), 0.0)
	assert_almost_eq(north.dot(d), 0.0, 1e-9)
	assert_lt(frame.x.distance_to(north.cross(d)), 1e-9)
	assert_almost_eq(frame.determinant(), 1.0, 1e-9)
	var turned := SystemDesign.frame_at(d, 90.0)
	assert_lt((-turned.z).distance_to(frame.x), 1e-6, "heading 90 faces east")
	assert_lt(turned.y.distance_to(d), 1e-6)

## `text` without its lines that name `world`.
func _unnamed(text: String, world: String) -> PackedStringArray:
	var out := PackedStringArray()
	for line in text.split("
"):
		if not line.contains(world):
			out.append(line)
	return out

func test_no_design_no_change() -> void:
	var plain := SystemRecipe.from_seed(1337, false)
	var designed := SystemRecipe.from_seed(1337)
	assert_null(plain.design)
	assert_not_null(designed.design)
	# Only p3 and its moons are named differently (WADIS), and p3.m1 is Kindl, placed by a pin; every other line is the same.
	assert_eq(_unnamed("
".join(_unnamed(designed.describe(), "WADIS")), "Kindl"), _unnamed(plain.describe(), "DRANAXNAX-50"))
	assert_eq(designed.bodies.size(), plain.bodies.size())
	for b in plain.bodies:
		var other := designed.body(b.id)
		if b.recipe == null:
			continue
		for field in FIELDS:
			if field == "name" and b.id == &"p3":
				assert_eq(other.recipe.name, "WADIS", "the owner named p3")
				continue
			if field == "radius_m" and b.id == &"p3":
				assert_eq(other.recipe.radius_m, 27500.0, "the owner halved p3")
				assert_eq(other.recipe.ground_radius_m, b.recipe.radius_m, "p3 keeps the radius it rolled")
				continue
			if b.id == &"p3.m1":
				continue
			assert_eq(other.recipe.get(field), b.recipe.get(field), "%s's %s" % [b.id, field])
		assert_eq(other.recipe.seed, b.recipe.seed)
		assert_eq(other.recipe.kind, b.recipe.kind)
		# Only p3 and Kindl have the design's stamps: p3's oasis floor, its pool bank, its pad, its pool,
		# the ledge, and a stamp under each of the five compounds and three gardens (Rework 1); Kindl's
		# landing flat and lake shore (the snow moon spec §7.1), Kerzental's floor, the flat under its church, halls and open home (Task 12), pad, the pad's and the landing's
		# clearings, the flat and clearing at the Badehaus (Task 12a) and its 30 track stretches (the Kindl village plan, Task 5), and its forest belt (a disc and 30 stretches, Task 6a).
		assert_eq(other.recipe.stamps.size(), {&"p3": 14, &"p3.m1": 72}.get(b.id, 0), "%s's stamps" % b.id)

func test_the_kesdra_tweak_pins_what_p3_rolls() -> void:
	var p3 := SystemRecipe.from_seed(1337, false).body(&"p3").recipe
	assert_eq(p3.archetype, WorldRecipe.Archetype.DUNES)
	assert_eq(p3.palette, SpacePalette.DESERT_PALETTE)
	assert_eq(p3.atmosphere, WorldRecipe.Atmosphere.THICK)

func test_the_offset_points_east_and_north_of_the_place() -> void:
	var plain := SystemRecipe.from_seed(4242, false)
	var id := StringName(str(_first_planet(plain).id))
	var r := plain.body(id).recipe.radius_m
	for heading in [0.0, 90.0]:
		var bodies := {str(id): {"places": [{"id": "camp", "lat": 20.0, "lon": 35.0, "heading": heading}]}}
		var place := _design(bodies).places_on(id)[0]
		var true_frame := SystemDesign.frame_at(place.dir(), 0.0)
		var east: Vector3 = true_frame.x
		var north: Vector3 = -true_frame.z
		# Layout [east, north] metres, in metres on the ground (the call 3 formula).
		var e_off := (place.local_dir(12.0, 0.0, r) - place.dir()) * r
		var n_off := (place.local_dir(0.0, 7.0, r) - place.dir()) * r
		if heading == 0.0:
			assert_almost_eq(e_off.dot(east), 12.0, 0.01, "+e is east")
			assert_almost_eq(n_off.dot(north), 7.0, 0.01, "+n is north")
		else:
			# Clockwise about up: layout north turns onto true east, layout east onto true south.
			assert_almost_eq(n_off.dot(east), 7.0, 0.01, "+n is east at heading 90")
			assert_almost_eq(e_off.dot(-north), 12.0, 0.01, "+e is south at heading 90")
		assert_almost_eq(e_off.length(), 12.0, 0.01)
		assert_almost_eq(n_off.length(), 7.0, 0.01)

func test_a_moons_own_name_tweak_wins() -> void:
	var plain: SystemRecipe
	var planet: SystemBody
	for seed in range(4242, 4442):
		plain = SystemRecipe.from_seed(seed, false)
		for p in plain.planets():
			if planet == null and plain.moons_of(p).size() >= 2:
				planet = p
		if planet != null:
			break
	assert_not_null(planet, "some seed has a planet with two moons")
	var moons := plain.moons_of(planet)
	var design := _design({str(moons[0].id): {"tweak": {"name": "PEBBLE"}}}, plain.seed)
	var changed := SystemRecipe.with_design(plain.seed, design)
	assert_eq(changed.body(moons[0].id).name, "PEBBLE")
	assert_eq(changed.body(moons[0].id).recipe.name, "PEBBLE")
	assert_eq(changed.warp_target(moons[0].id).name, "PEBBLE")
	assert_eq(changed.body(moons[1].id).name, moons[1].name, "a sibling keeps its derived name")
	assert_eq(changed.body(planet.id).name, planet.name)

func test_a_radius_tweak_keeps_the_rolled_radius_for_the_ground():
	var plain := SystemRecipe.from_seed(1337, false).body(&"p3").recipe
	var r := SystemRecipe.from_seed(1337).body(&"p3").recipe
	assert_eq(r.ground_radius_m, plain.radius_m)
	assert_eq(r.ground_stamps.size(), r.stamps.size())
	var place: Vector3 = r.pin_places[&"oasis"]
	for i in r.stamps.size():
		# The same stamp the same metres from Wadoo on the rolled world as on WADIS.
		assert_almost_eq(r.ground_stamps[i].metres_from(place, r.ground_radius_m),
			r.stamps[i].metres_from(place, r.radius_m), 0.05, String(r.stamps[i].id))
	var p2 := SystemRecipe.from_seed(1337).body(&"p2").recipe
	assert_eq(p2.ground_radius_m, p2.radius_m, "no tweak, the radius it rolled")
	assert_eq(p2.ground_stamps.size(), 0)

## WADIS as the seed rolled it, with the rest of its design: no radius tweak, so
## radius_m is ground_radius_m.
func _untweaked_wadis() -> WorldRecipe:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/systems/kesdra.json"))
	data["bodies"]["p3"]["tweak"].erase("radius")
	var u := WorldRecipe.from_seed(SystemRecipe.from_seed(1337).body(&"p3").recipe.seed, WorldRecipe.Kind.PLANET)
	SystemDesign.from_data(data).apply_to(u, &"p3")
	return u

## Half across, WADIS keeps its air, its well and its moons as they were (the
## smaller WADIS spec §5: gravity, air and orbit stay as they are).
func test_wadis_half_across_keeps_its_air_well_and_moons():
	var designed := SystemRecipe.from_seed(1337)
	var plain := SystemRecipe.from_seed(1337, false)
	var r := designed.body(&"p3").recipe
	var u := _untweaked_wadis()
	assert_eq(u.radius_m, u.ground_radius_m)
	assert_ne(r.radius_m, u.radius_m)
	assert_eq(r.air_top(), u.air_top())
	assert_eq(r.well_radius(), u.well_radius())
	for altitude in [0.0, 500.0, 3000.0, 8000.0]:
		assert_eq(r.air_at(altitude), u.air_at(altitude))
	assert_not_null(designed.body(&"p3.m1"))
	assert_not_null(designed.body(&"p3.m2"), "WADIS keeps its second moon")
	assert_eq(designed.body(&"p3").well_radius, plain.body(&"p3").well_radius)
	assert_eq(designed.body(&"p3").warp_limit, plain.body(&"p3").warp_limit)
	# p3.m1 is Kindl, pinned elsewhere (test_kindl.gd); WADIS c keeps its orbit.
	assert_true(designed.body(&"p3.m2").point.minus(plain.body(&"p3.m2").point).length() < 1.0, "p3.m2's orbit")

func test_wadis_pins_its_plan():
	var r := SystemRecipe.from_seed(1337).body(&"p3").recipe
	var d := r.plan().dials
	assert_eq([d.sea, d.seas, d.mountains, d.ranges, d.peak, d.plateaus, d.canyons, d.oases, d.buttes],
		[0.15, 1, 0.35, 3, 3000.0, 0.10, 4, 10, 5.0])
	assert_eq(r.keeps.size(), 1)
	assert_eq(r.keeps[0].radius, 2000.0)
	assert_eq(r.keeps[0].blend, 400.0)

func test_the_validator_knows_the_plan_key():
	var bad := SystemDesign.from_data({"seed": 1337, "bodies": {"p3": {"plan": {"sea": 0.6, "lakes": 2,
		"buttes": 12, "keep": [{"place": "nowhere", "radius": 2000, "blend": 1500}]}}}})
	var problems := bad.problems(SystemRecipe.from_seed(1337))
	assert_true(Array(problems).any(func(p): return "sea" in p))
	assert_true(Array(problems).any(func(p): return "lakes" in p))
	assert_true(Array(problems).any(func(p): return "buttes" in p), "buttes past the rolls' span")
	assert_true(Array(problems).any(func(p): return "nowhere" in p))
	var fine := SystemDesign.from_data({"seed": 1337, "bodies": {"p3": {"plan": {"buttes": 2.5}}}})
	assert_eq(fine.problems(SystemRecipe.from_seed(1337)).size(), 0, "buttes 2.5 is a dial in its span")
	assert_eq(SystemDesign.for_seed(1337).problems(SystemRecipe.from_seed(1337)).size(), 0)

## Place ids key the place field's nodes, points and kept items, so every
## place of a system has its own, wild oases of different desert worlds too.
func test_place_ids_are_unique_across_desert_worlds() -> void:
	var found := false
	for seed_value in range(1, 400):
		var system := SystemRecipe.from_seed(seed_value)
		var deserts := system.bodies.filter(func(b): return b.recipe != null and b.recipe.is_desert())
		if deserts.size() < 2:
			continue
		var worlds := deserts.filter(func(b): return not b.recipe.plan().wild.is_empty())
		if worlds.size() < 2:
			continue
		found = true
		var ids := {}
		for p in system.places():
			assert_false(ids.has(p.id), "%s twice in seed %d" % [p.id, seed_value])
			ids[p.id] = true
		break
	assert_true(found, "some seed has two desert worlds with wild oases")


func test_a_pin_places_its_moon():
	var data := {"seed": 1337, "bodies": {"p3.m1": {"pin": {"lat": 10.0, "lon": -150.0, "distance": 200000.0}}}}
	var s := SystemRecipe.with_design(1337, SystemDesign.from_data(data))
	var off := s.body(&"p3.m1").point.minus(s.body(&"p3").point)
	assert_almost_eq(off.length(), 200000.0, 0.5)
	assert_almost_eq(off.normalized().angle_to(SystemDesign.dir_of(10.0, -150.0)), 0.0, 1e-6)


func test_a_pin_moves_nothing_else():
	var bare := SystemRecipe.with_design(1337, SystemDesign.from_data({"seed": 1337, "bodies": {}}))
	var data := {"seed": 1337, "bodies": {"p3.m1": {"pin": {"lat": 10.0, "lon": -150.0, "distance": 200000.0}}}}
	var pinned := SystemRecipe.with_design(1337, SystemDesign.from_data(data))
	for b in bare.bodies:
		if b.id != &"p3.m1":
			assert_almost_eq(pinned.body(b.id).point.minus(b.point).length(), 0.0, 0.01, String(b.id))


func test_a_relief_tweak():
	var data := {"seed": 1337, "bodies": {"p3.m1": {"tweak": {"relief": 1000}}}}
	var d := SystemDesign.from_data(data)
	var s := SystemRecipe.with_design(1337, d)
	assert_eq(s.body(&"p3.m1").recipe.relief_m, 1000.0)
	assert_eq(d.problems(s), PackedStringArray())
	for bad: Variant in [-1.0, WorldRecipe.RELIEF_MAX + 1.0, "high"]:
		var b := SystemDesign.from_data({"seed": 1337, "bodies": {"p3.m1": {"tweak": {"relief": bad}}}})
		var out := b.problems(SystemRecipe.with_design(1337, b))
		assert_eq(out.size(), 1, "relief %s: %s" % [bad, out])
		if out.size() == 1:
			assert_string_contains(out[0], "relief")


func test_a_day_seconds_tweak():
	var data := {"seed": 1337, "bodies": {"p3.m1": {"tweak": {"day_seconds": 900}}}}
	var d := SystemDesign.from_data(data)
	var s := SystemRecipe.with_design(1337, d)
	assert_eq(s.body(&"p3.m1").recipe.day_seconds, 900.0)
	assert_eq(d.problems(s), PackedStringArray())
	for bad: Variant in [-5.0, "long"]:
		var b := SystemDesign.from_data({"seed": 1337, "bodies": {"p3.m1": {"tweak": {"day_seconds": bad}}}})
		var out := b.problems(SystemRecipe.with_design(1337, b))
		assert_eq(out.size(), 1, "day_seconds %s: %s" % [bad, out])
		if out.size() == 1:
			assert_string_contains(out[0], "day_seconds")


func test_problems_report_a_bad_pin():
	for pin: Dictionary in [{"lat": 0.0, "lon": 0.0, "distance": 150000.0},   # inside the limit, under MOON_NEAR
			{"lat": 0.0, "lon": 0.0}, {"lat": 0.0, "lon": 0.0, "distance": 2e5, "x": 1}]:
		var d := SystemDesign.from_data({"seed": 1337, "bodies": {"p3.m1": {"pin": pin}}})
		assert_false(d.problems(SystemRecipe.with_design(1337, d)).is_empty(), str(pin))
	var planet := SystemDesign.from_data({"seed": 1337, "bodies": {"p3": {"pin": {"lat": 0.0, "lon": 0.0, "distance": 2e5}}}})
	assert_false(planet.problems(SystemRecipe.with_design(1337, planet)).is_empty())
