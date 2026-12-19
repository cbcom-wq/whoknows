extends GutTest

## One herd's ground on Kindl (docs/superpowers/specs/2026-12-13-kindl-wildlife-design.md §4): the site's
## ground stands exactly over the spot asked (the lesson: PlaceField.ground_fn's own points do not, on
## Kindl's high ground, and a walker that trusted them ran away outward by 5% a step), a deer is told
## where it may stand and where to run, wakes on the ground, and leaves venison where it falls.

var _kindl: SystemBody
var _terrain: WorldTerrain
var _site: KindlDeerSite
var _node: Node3D
var _herd: Dictionary

func before_all():
	_kindl = SystemRecipe.from_seed(1337).body(&"p3.m1")
	_terrain = WorldTerrain.new(_kindl.recipe)
	for cell in KindlHerds.cells_near(SystemDesign.dir_of(61.233, -37.358), 3000.0, _kindl.radius):
		var h := KindlHerds.herd(_terrain, cell.x, cell.y)
		if not h.is_empty() and (h["members"] as Array).size() >= 3:
			_herd = h
			break

func before_each():
	var design := PlaceDesign.new()
	design.id = &"deer_test"
	design.body_id = _kindl.id
	design.lat = float(_herd["lat"])
	design.lon = float(_herd["lon"])
	_node = Node3D.new()
	add_child_autofree(_node)
	_site = KindlDeerSite.new(_node, design, _terrain, &"kindl_deer:test")

func test_there_is_a_herd_to_test():
	assert_false(_herd.is_empty())

func test_the_ground_stands_over_the_spot_asked():
	for p in [Vector2(0.0, 0.0), Vector2(-7.1, -0.7), Vector2(55.0, -8.0), Vector2(-60.0, 40.0), Vector2(120.0, 90.0)]:
		var g := _site.ground(p)
		assert_almost_eq(g.x, p.x, 0.02, "east at %s" % p)
		assert_almost_eq(-g.z, p.y, 0.02, "north at %s" % p)

func test_the_ground_follows_the_terrain_between_corners():
	var a := _site.ground(Vector2(10.0, 10.0))
	var b := _site.ground(Vector2(11.0, 10.0))
	var mid := _site.ground(Vector2(10.5, 10.0))
	assert_almost_eq(mid.y, (a.y + b.y) * 0.5, 0.01)

func test_up_is_away_from_the_worlds_middle_and_nearly_straight_up_here():
	var up := _site.up_at(_site.ground(Vector2(40.0, 0.0)))
	assert_gt(up.y, 0.99)
	assert_almost_eq(up.length(), 1.0, 0.001)

func test_a_walker_that_steps_from_ground_to_ground_does_not_drift():
	# the runaway: standing at ground(p) then asking again for ground of that spot must give the same spot
	var p := Vector2(-55.0, -8.0)
	for k in 20:
		var g := _site.ground(p)
		p = Vector2(g.x, -g.z)
	assert_almost_eq(p.x, -55.0, 0.05)
	assert_almost_eq(p.y, -8.0, 0.05)

func test_a_wander_spot_is_open_ground_a_few_metres_off():
	var near := _site.ground(Vector2.ZERO)
	for salt in 12:
		var spot := _site.wander_spot(near, salt)
		if spot == near:
			continue
		var d := Vector2(spot.x - near.x, spot.z - near.z).length()
		assert_between(d, 5.0, 19.0)
		assert_true(_site.open(KindlDeerSite.flat(spot)))

func test_a_flee_spot_lies_the_way_asked_and_is_open():
	var from := _site.ground(Vector2.ZERO)
	var got := false
	for turn in 6:
		var away := Vector3(1.0, 0.0, 0.0).rotated(Vector3.UP, TAU * turn / 6.0)
		var spot := _site.flee_spot(from, away, 80.0)
		if spot == from:
			continue
		got = true
		assert_true(_site.open(KindlDeerSite.flat(spot)))
		assert_gt(Vector2(spot.x - from.x, spot.z - from.z).length(), 20.0, "it runs a good way")
	assert_true(got, "somewhere it can run")

func test_it_wakes_on_the_ground_at_its_home():
	var records := KindlHerds.records(_herd, _site.id)
	for r in records:
		var pose := _site.start_pose(r, 0.0)
		var flat := KindlDeerSite.flat(pose.origin)
		assert_almost_eq(pose.origin.y, _site.ground(flat).y, 0.01)
		assert_lt(flat.length(), KindlHerds.SPREAD.y + 20.0)

func test_who_it_is_is_its_sex_and_its_seed():
	for r in KindlHerds.records(_herd, _site.id):
		var who := _site.person(r)
		assert_eq(who["model"], "stag" if r.species == KindlHerds.STAG else "doe")
		assert_eq(who["seed"], r.seed)

func test_a_dead_deer_leaves_venison_where_it_fell():
	var dropped: Array = []
	_site.drop = func(kind: StringName, at: Vector3, up: Vector3, count: int) -> void:
		dropped.append([kind, at, up, count])
	var catalog := NpcCatalog.load_from_dir("res://data/npcs")
	for sp in [&"deer_doe", &"deer_stag"]:
		var npc := Npc.new()
		add_child_autofree(npc)
		npc.species = catalog.get_def(sp)
		_site.died(npc)
	assert_eq(dropped.size(), 2)
	assert_eq(dropped[0][0], &"venison")
	assert_eq(dropped[0][3], 2, "a doe leaves two")
	assert_eq(dropped[1][3], 3, "a stag three")

func test_fear_fades_in_the_sites_fill_with_the_brains_own_needs():
	# the brain hands its needs to the context only inside its own think, after the fill: the fill must reach them itself
	var catalog := NpcCatalog.load_from_dir("res://data/npcs")
	var npc := Npc.new()
	add_child_autofree(npc)
	npc.species = catalog.get_def(&"deer_doe")
	npc.brain = Brain.new()
	npc.brain.needs = {&"fear": 0.8}
	var ctx := NpcContext.new()
	ctx.dt = 10.0
	ctx.record = NpcRecord.make(&"deer:t:0", &"deer_doe", &"kindl_deer:test", Vector3.ZERO, 1, 0)
	_site.fill(ctx, npc)
	assert_almost_eq(float(npc.brain.needs[&"fear"]), 0.8 - KindlDeerSite.CALMING * 10.0, 0.001)
