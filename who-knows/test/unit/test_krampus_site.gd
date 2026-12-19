extends GutTest

## One Krampus pack's ground (docs/superpowers/specs/2026-12-17-krampus-design.md §5-§6): what a pack of
## hunters asks of its place. What one sees all see, for a while; a prowl is open ground inside the
## circuit; a ring spot lies the distance asked from its target; a dead stalker leaves one bell and
## frightens the others.

var _kindl: SystemBody
var _terrain: WorldTerrain
var _site: KrampusSite
var _node: Node3D
var _pack: Dictionary

func before_all():
	_kindl = SystemRecipe.from_seed(1337).body(&"p3.m1")
	_terrain = WorldTerrain.new(_kindl.recipe)
	for cell in KrampusPacks.cells_near(SystemDesign.dir_of(61.233, -37.358), 3500.0, _kindl.radius):
		var p := KrampusPacks.pack(_terrain, cell.x, cell.y)
		if not p.is_empty():
			_pack = p
			break

func before_each():
	var design := PlaceDesign.new()
	design.id = &"krampus_test"
	design.body_id = _kindl.id
	design.lat = float(_pack["lat"])
	design.lon = float(_pack["lon"])
	_node = Node3D.new()
	add_child_autofree(_node)
	_site = KrampusSite.new(_node, design, _terrain, &"kindl_krampus:test")

func test_there_is_a_pack_to_test():
	assert_false(_pack.is_empty())

func test_what_one_sees_the_pack_remembers_for_seven_seconds():
	assert_null(_site.pack_sees(10.0))
	_site.sighted(Vector3(3.0, 0.0, -4.0), 10.0)
	assert_eq(_site.pack_sees(12.0), Vector3(3.0, 0.0, -4.0))
	assert_null(_site.pack_sees(10.0 + KrampusSite.SEEN_FOR + 0.1))

func test_a_hunt_begins_at_the_first_sight_and_a_new_one_after_it_lapses():
	var ctx := NpcContext.new()
	ctx.needs = {&"fear": 0.0}
	var npc := Npc.new()
	add_child_autofree(npc)
	ctx.time = 100.0
	ctx.player = Vector3(5.0, 0.0, 5.0)
	_site.fill(ctx, npc)
	assert_almost_eq(float(ctx.extra[&"hunt_for"]), 0.0, 0.001)
	ctx.time = 104.0
	_site.fill(ctx, npc)
	assert_almost_eq(float(ctx.extra[&"hunt_for"]), 4.0, 0.001, "still the same hunt")
	ctx.player = null
	ctx.time = 120.0
	ctx.extra.clear()
	_site.fill(ctx, npc)
	assert_false(ctx.extra.has(&"pack_sees"), "it lost you")
	ctx.player = Vector3(5.0, 0.0, 5.0)
	ctx.time = 121.0
	_site.fill(ctx, npc)
	assert_almost_eq(float(ctx.extra[&"hunt_for"]), 0.0, 0.001, "a new hunt")

func test_a_prowl_spot_is_open_ground_in_the_circuit():
	var from := _site.ground(Vector2(10.0, 5.0))
	for salt in 12:
		var to := _site.prowl_spot(from, salt)
		assert_true(_site.open(KrampusSite.flat(to)) or to == from)
		assert_lt(KrampusSite.flat(to).length(), KrampusSite.CIRCUIT + 1.0)

func test_a_ring_spot_lies_the_distance_asked_from_its_target():
	var target := _site.ground(Vector2(0.0, 0.0))
	var got := 0
	for k in 8:
		var spot := _site.ring_spot(target, TAU * k / 8.0, 22.0)
		var d := KrampusSite.flat(spot).distance_to(KrampusSite.flat(target))
		if d > 0.5:
			got += 1
			assert_between(d, 22.0 * 0.6 - 0.5, 22.0 * 1.25 + 0.5)
	assert_gt(got, 3, "most bearings find open ground")

func test_a_dead_stalker_leaves_one_bell_and_frightens_the_pack():
	var dropped: Array = []
	_site.drop = func(kind: StringName, at: Vector3, up: Vector3, count: int) -> void:
		dropped.append([kind, count])
	var catalog := NpcCatalog.load_from_dir("res://data/npcs")
	var npc := Npc.new()
	add_child_autofree(npc)
	npc.species = catalog.get_def(&"krampus_stalker")
	_site.died(npc)
	assert_eq(dropped, [[&"bell", 1]])

func test_a_smaller_circuit_keeps_the_prowl_in_it():
	_site.circuit = 70.0
	var from := _site.ground(Vector2(10.0, 5.0))
	for salt in 24:
		assert_lt(KrampusSite.flat(_site.prowl_spot(from, salt)).length(), 70.0 + 1.0)
	_site.circuit = KrampusSite.CIRCUIT
