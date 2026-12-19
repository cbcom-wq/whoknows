extends GutTest

## Kindl's Krampus packs (docs/superpowers/specs/2026-12-17-krampus-design.md §6): a pure recipe over the
## moon's forest. The same cell gives the same pack, ids are unique, every pack stands in forest and on dry
## ground, a pack is two or three stalkers, and the cells round the village hold none.

var _kindl: SystemBody
var _terrain: WorldTerrain
var _village: Vector3

func before_all():
	_kindl = SystemRecipe.from_seed(1337).body(&"p3.m1")
	_terrain = WorldTerrain.new(_kindl.recipe)
	_village = SystemDesign.dir_of(61.233, -37.358)

func _all(reach: float, avoid: Array[Vector3] = []) -> Array:
	var out: Array = []
	for cell in KrampusPacks.cells_near(_village, reach, _kindl.radius):
		var p := KrampusPacks.pack(_terrain, cell.x, cell.y, avoid)
		if not p.is_empty():
			out.append([cell, p])
	return out

func test_there_are_packs_in_the_forest_within_reach_of_the_village():
	assert_gt(_all(3000.0).size(), 2, "packs within 3 km")

func test_a_cell_gives_the_same_pack_every_time():
	for f: Array in _all(3000.0).slice(0, 6):
		assert_eq(KrampusPacks.pack(_terrain, f[0].x, f[0].y), f[1])

func test_a_pack_is_two_or_three_stalkers_in_forest_on_dry_ground():
	for f: Array in _all(3000.0):
		var p: Dictionary = f[1]
		var n: int = (p["members"] as Array).size()
		assert_true(n >= KrampusPacks.SIZE.x and n <= KrampusPacks.SIZE.y, "%s has %d" % [p["key"], n])
		var dir := SystemDesign.dir_of(float(p["lat"]), float(p["lon"]))
		assert_true(_terrain.in_forest(dir, _terrain.slope_at(dir)), "%s is in forest" % p["key"])
		assert_true(_terrain.dry_enough(dir), "%s is dry" % p["key"])
		for m: Dictionary in p["members"]:
			assert_eq(m["species"], KrampusPacks.SPECIES)
			var home: Vector3 = m["home"]
			assert_between(Vector2(home.x, home.z).length(), KrampusPacks.SPREAD.x - 0.01, KrampusPacks.SPREAD.y + 0.01)

func test_ids_are_unique_and_named_for_their_cell():
	var seen := {}
	for f: Array in _all(4000.0):
		var recs := KrampusPacks.records(f[1], KrampusPacks.site_id(f[0].x, f[0].y))
		for r in recs:
			assert_false(seen.has(r.id), "%s twice" % r.id)
			seen[r.id] = true
			assert_true(String(r.id).begins_with("krampus:%s:" % f[1]["key"]))
			assert_eq(r.herd, 0)
			assert_eq(r.species, KrampusPacks.SPECIES)
	assert_gt(seen.size(), 4)

func test_no_pack_stands_within_the_villages_clearance():
	var kept: Array[Vector3] = [_village]
	for f: Array in _all(3000.0, kept):
		var dir := SystemDesign.dir_of(float(f[1]["lat"]), float(f[1]["lon"]))
		assert_gt(dir.angle_to(_village) * _kindl.radius, KrampusPacks.VILLAGE_CLEAR - 0.5)
	assert_lt(_all(3000.0, kept).size(), _all(3000.0).size() + 1)

func test_the_recipe_does_not_share_the_deers_cells():
	# a different cell size and salt: the cell grids differ, so a pack's cell is not a herd's
	assert_ne(KrampusPacks.CELL, KindlHerds.CELL)
	assert_ne(KindlHerds.unit(3, 4, 2, KrampusPacks.SALT), KindlHerds.unit(3, 4, 2))

## The woods on the track to the Badehaus lie inside the clearance, so Kerzental's layout places a pack
## there by hand (the owner walked it and met none, 2026-12-18).
func _kerzental() -> PlaceDesign:
	for p: PlaceDesign in SystemDesign.for_seed(1337).places_on(&"p3.m1"):
		if p.id == &"kerzental":
			return p
	return null

func test_the_woods_on_the_track_to_the_badehaus_hold_a_pack():
	var village := _kerzental()
	assert_not_null(village)
	var placed := KrampusPacks.placed(village, _kindl.radius)
	assert_eq(placed.size(), 1)
	var p: Dictionary = placed[0]
	assert_eq(p["key"], "kerzental_track_woods")
	assert_eq((p["members"] as Array).size(), 3)
	var dir := SystemDesign.dir_of(float(p["lat"]), float(p["lon"]))
	assert_true(_terrain.in_forest(dir, _terrain.slope_at(dir)), "in forest")
	assert_true(_terrain.dry_enough(dir), "dry")
	# its whole circuit stays out past the village's flattened floor (141 m), and the track runs through it
	var from_middle := dir.angle_to(village.dir()) * _kindl.radius
	assert_gt(from_middle - float(p["circuit"]), 150.0, "the circuit keeps off the walls")
	var track: Dictionary = village.layout()["track"]
	var start := Vector2(track["from"][0], track["from"][1])
	var way := Vector2.from_angle(PI / 2.0 - deg_to_rad(float(track["bearing"])))
	var nearest := INF
	for s in range(0, 400, 5):
		var at := start + way * s
		nearest = minf(nearest, village.local_dir(at.x, at.y, _kindl.radius).angle_to(dir) * _kindl.radius)
	assert_lt(nearest, float(p["circuit"]), "the track passes through its circuit")

func test_the_placed_pack_is_the_same_every_time_and_its_ids_are_its_own():
	var village := _kerzental()
	var a := KrampusPacks.placed(village, _kindl.radius)
	assert_eq(KrampusPacks.placed(village, _kindl.radius), a)
	var recs := KrampusPacks.records(a[0], StringName("%s:%s" % [KrampusPacks.SITE_PREFIX, a[0]["key"]]))
	var ids := {}
	for r in recs:
		ids[r.id] = true
		assert_true(String(r.id).begins_with("krampus:kerzental_track_woods:"))
	assert_eq(ids.size(), 3)
