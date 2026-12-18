extends GutTest

## Kindl's deer herds (docs/superpowers/specs/2026-12-13-kindl-wildlife-design.md §4): a pure recipe over
## the moon's forest. The same cell gives the same herd, the ids are unique, every herd stands in forest
## and on dry ground, and `cells_near` finds what lies within reach.

var _kindl: SystemBody
var _terrain: WorldTerrain
var _here: Vector3

func before_all():
	_kindl = SystemRecipe.from_seed(1337).body(&"p3.m1")
	_terrain = WorldTerrain.new(_kindl.recipe)
	_here = SystemDesign.dir_of(61.233, -37.358)

func _all_herds(reach: float) -> Array:
	var out: Array = []
	for cell in KindlHerds.cells_near(_here, reach, _kindl.radius):
		var h := KindlHerds.herd(_terrain, cell.x, cell.y)
		if not h.is_empty():
			out.append([cell, h])
	return out

func test_cells_are_450_m_bands_and_wrap():
	assert_gt(KindlHerds.bands(_kindl.radius), 40)
	var n := KindlHerds.bands(_kindl.radius)
	for i in [0, n / 2, n - 1]:
		assert_gt(KindlHerds.lons(KindlHerds.lat_of(i, n), _kindl.radius), 0)

func test_a_cell_gives_the_same_herd_every_time():
	var found := _all_herds(2500.0)
	assert_gt(found.size(), 0, "there are herds within 2.5 km of the village")
	for f: Array in found.slice(0, 6):
		var again := KindlHerds.herd(_terrain, f[0].x, f[0].y)
		assert_eq(again, f[1])

func test_the_cell_at_a_point_is_among_cells_near_it():
	var here := KindlHerds.cell_at(_here, _kindl.radius)
	assert_true(KindlHerds.cells_near(_here, 100.0, _kindl.radius).has(here))

func test_cells_near_covers_its_reach_and_no_cell_twice():
	var cells := KindlHerds.cells_near(_here, 1500.0, _kindl.radius)
	var seen := {}
	for c in cells:
		assert_false(seen.has(c), "no cell twice")
		seen[c] = true
	for dist in [200.0, 700.0, 1400.0]:
		for turn in 8:
			var way := _here.cross(Vector3.UP).normalized().rotated(_here, TAU * turn / 8.0)
			var a: float = dist / _kindl.radius
			var p := (_here * cos(a) + way * sin(a)).normalized()
			assert_true(cells.has(KindlHerds.cell_at(p, _kindl.radius)), "%.0f m at %d" % [dist, turn])

func test_every_herd_stands_in_dry_forest_and_has_a_stag_or_does():
	var found := _all_herds(3000.0)
	assert_gt(found.size(), 2)
	for f: Array in found:
		var h: Dictionary = f[1]
		var dir := SystemDesign.dir_of(float(h["lat"]), float(h["lon"]))
		assert_true(_terrain.in_forest(dir, _terrain.slope_at(dir)), "%s is in forest" % h["key"])
		assert_true(_terrain.dry_enough(dir), "%s is dry" % h["key"])
		var members: Array = h["members"]
		assert_between(members.size(), 1, KindlHerds.SIZE.y)
		for m: Dictionary in members:
			assert_true(m["species"] == KindlHerds.STAG or m["species"] == KindlHerds.DOE)
			assert_lt(Vector2(m["home"].x, m["home"].z).length(), KindlHerds.SPREAD.y + 0.01)

func test_records_have_unique_stable_ids_and_the_sites_name():
	var ids := {}
	for f: Array in _all_herds(3000.0):
		var site := KindlHerds.site_id(f[0].x, f[0].y)
		var a := KindlHerds.records(f[1], site)
		var b := KindlHerds.records(f[1], site)
		assert_eq(a.size(), (f[1]["members"] as Array).size())
		for n in a.size():
			assert_eq(a[n].id, b[n].id)
			assert_eq(a[n].seed, b[n].seed)
			assert_eq(a[n].site, site)
			assert_false(ids.has(a[n].id), "%s is unique" % a[n].id)
			ids[a[n].id] = true
			assert_true(str(a[n].id).begins_with("deer:"))

func test_about_half_the_forest_cells_hold_a_herd():
	var forest := 0
	var herds := 0
	for cell in KindlHerds.cells_near(_here, 6000.0, _kindl.radius):
		var at := KindlHerds.middle(cell.x, cell.y, _kindl.radius)
		var dir := SystemDesign.dir_of(at.x, at.y)
		if _terrain.in_forest(dir, _terrain.slope_at(dir)):
			forest += 1
			if not KindlHerds.herd(_terrain, cell.x, cell.y).is_empty():
				herds += 1
	assert_gt(forest, 20)
	assert_gt(float(herds) / float(forest), 0.15)
	assert_lt(float(herds) / float(forest), 0.7)
