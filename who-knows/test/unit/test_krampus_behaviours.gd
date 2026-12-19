extends GutTest

## The Krampus's seven behaviours (docs/superpowers/specs/2026-12-17-krampus-design.md §5), each scored and
## thought from made-up contexts: prowl by default, stalk what the pack has seen, ring in once it has its
## nerve, roar at first sight, lunge from a few metres, claw close, fall back when afraid.

func _ctx(seed := 500, time := 100.0) -> NpcContext:
	var c := NpcContext.new()
	c.memory = NpcMemory.new()
	c.time = time
	c.dt = 0.2
	c.needs = {&"fear": 0.0}
	c.record = NpcRecord.make(&"krampus:t:0", &"krampus_stalker", &"kindl_krampus:t", Vector3.ZERO, seed, 0)
	c.species = NpcCatalog.load_from_dir("res://data/npcs").get_def(&"krampus_stalker")
	c.up = Vector3.UP
	c.forward = Vector3.FORWARD
	c.extra[&"prowl_spot"] = func(near: Vector3, _salt: int) -> Vector3:
		return near + Vector3(40.0, 0.0, 0.0)
	c.extra[&"ring_spot"] = func(target: Vector3, bearing: float, dist: float) -> Vector3:
		return target + Vector3(cos(bearing), 0.0, -sin(bearing)) * dist
	c.extra[&"flee_spot"] = func(from: Vector3, away: Vector3, dist: float) -> Vector3:
		return from + away * dist
	c.extra[&"pack_slot"] = 0
	c.extra[&"pack_size"] = 3
	return c

## `c` hunts: you at `at`, in sight, the pack hunting for `for_s`.
func _hunt(c: NpcContext, at: Vector3, for_s: float, in_sight := true) -> void:
	if in_sight:
		c.player = at
	c.extra[&"pack_sees"] = at
	c.extra[&"hunt_for"] = for_s

func test_every_behaviour_exists_and_the_reflexes_are_reflexes():
	var sp := NpcCatalog.load_from_dir("res://data/npcs").get_def(&"krampus_stalker")
	for id in sp.behaviours:
		assert_true(NpcBehaviours.exists(id), "%s" % id)
	for id in [&"lunge", &"claw", &"fall_back"]:
		assert_true(NpcBehaviours.make(id).reflex, "%s" % id)
	for id in [&"prowl", &"stalk", &"ring_in", &"roar"]:
		assert_false(NpcBehaviours.make(id).reflex, "%s" % id)

func test_prowl_is_the_default_and_fear_lowers_it():
	var b := NpcBehaviours.make(&"prowl")
	var c := _ctx()
	assert_almost_eq(b.score(c), 0.3, 0.001)
	c.needs[&"fear"] = 1.0
	assert_almost_eq(b.score(c), 0.0, 0.001)

func test_prowl_walks_to_a_spot_then_watches_then_is_done():
	var b := NpcBehaviours.make(&"prowl")
	var c := _ctx()
	b.start(c)
	var i: Intent = b.think(c)
	assert_not_null(i.move_to)
	assert_almost_eq(i.speed, KrampusHunt.PROWL, 0.001)
	c.position = i.move_to
	var w: Intent = b.think(c)
	assert_null(w.move_to, "it stands and watches")
	assert_false(b.done(c))
	c.time += 9.0
	assert_true(b.done(c))

func test_nothing_to_hunt_scores_nothing_to_hunt_with():
	var c := _ctx()
	for id in [&"stalk", &"ring_in", &"roar", &"lunge", &"claw", &"fall_back"]:
		assert_eq(NpcBehaviours.make(id).score(c), 0.0, "%s" % id)

func test_stalk_shadows_what_the_pack_has_seen_even_out_of_sight():
	var b := NpcBehaviours.make(&"stalk")
	var c := _ctx()
	_hunt(c, Vector3(0.0, 0.0, -30.0), 2.0, false)
	assert_almost_eq(b.score(c), 0.6, 0.001)
	var i: Intent = b.think(c)
	assert_not_null(i.move_to)
	var d := Vector2(i.move_to.x, i.move_to.z).distance_to(Vector2(0.0, -30.0))
	assert_almost_eq(d, KrampusHunt.ORBIT, 0.5, "it keeps to the ring, never straight in")

func test_stalk_runs_to_catch_up_and_gives_way_to_ring_in_with_nerve():
	var stalk := NpcBehaviours.make(&"stalk")
	var ring := NpcBehaviours.make(&"ring_in")
	var far := _ctx()
	_hunt(far, Vector3(0.0, 0.0, -60.0), 2.0)
	assert_almost_eq(stalk.think(far).speed, KrampusHunt.RUN, 0.001)
	var c := _ctx()
	_hunt(c, Vector3(0.0, 0.0, -20.0), 2.0)
	assert_eq(ring.score(c), 0.0, "no nerve yet")
	assert_gt(stalk.score(c), 0.0)
	_hunt(c, Vector3(0.0, 0.0, -20.0), 10.0)
	assert_almost_eq(ring.score(c), 0.7, 0.001)
	assert_eq(stalk.score(c), 0.0)

func test_ring_in_takes_each_its_own_side_at_seven_metres():
	var ring := NpcBehaviours.make(&"ring_in")
	var spots: Array[Vector3] = []
	for slot in 3:
		var c := _ctx()
		c.extra[&"pack_slot"] = slot
		_hunt(c, Vector3.ZERO, 12.0)
		var i: Intent = ring.think(c)
		assert_almost_eq(Vector2(i.move_to.x, i.move_to.z).length(), KrampusHunt.CLOSE, 0.01)
		spots.append(i.move_to)
	assert_gt(spots[0].distance_to(spots[1]), 5.0)
	assert_gt(spots[1].distance_to(spots[2]), 5.0)
	assert_gt(spots[0].distance_to(spots[2]), 5.0)

func test_roar_is_the_first_sight_and_once_a_minute():
	var b := NpcBehaviours.make(&"roar")
	var c := _ctx()
	_hunt(c, Vector3(0.0, 0.0, -30.0), 0.5)
	assert_almost_eq(b.score(c), 0.8, 0.001)
	b.start(c)
	assert_eq((b.think(c) as Intent).action, &"roar")
	assert_false(b.done(c))
	c.time += 2.5
	assert_true(b.done(c))
	_hunt(c, Vector3(0.0, 0.0, -30.0), 0.5)
	assert_eq(b.score(c), 0.0, "not again for a minute")
	c.time += 60.0
	assert_almost_eq(b.score(c), 0.8, 0.001)
	_hunt(c, Vector3(0.0, 0.0, -30.0), 5.0)
	assert_eq(b.score(c), 0.0, "only at the first sight")

func test_lunge_crouches_then_springs_through_you_and_not_again_for_five_seconds():
	var b := NpcBehaviours.make(&"lunge")
	var c := _ctx()
	_hunt(c, Vector3(0.0, 0.0, -6.0), 3.0)
	assert_almost_eq(b.score(c), 0.9, 0.001)
	b.start(c)
	var crouch: Intent = b.think(c)
	assert_eq(crouch.action, &"lunge")
	assert_null(crouch.move_to, "it crouches first")
	c.time += 1.0
	var spring: Intent = b.think(c)
	assert_not_null(spring.move_to)
	assert_almost_eq(spring.speed, b.LEAP, 0.001)
	assert_lt(spring.move_to.z, -6.0, "through you, not to you")
	assert_false(b.done(c))
	c.time += 0.6
	assert_true(b.done(c))
	assert_eq(b.score(c), 0.0, "it has just sprung")
	c.time += 5.0
	assert_gt(b.score(c), 0.0)

func test_lunge_needs_you_in_sight_in_range_and_a_hunt_under_way():
	var b := NpcBehaviours.make(&"lunge")
	var c := _ctx()
	_hunt(c, Vector3(0.0, 0.0, -20.0), 3.0)
	assert_eq(b.score(c), 0.0, "too far")
	_hunt(c, Vector3(0.0, 0.0, -1.5), 3.0)
	assert_eq(b.score(c), 0.0, "too close: it claws")
	_hunt(c, Vector3(0.0, 0.0, -6.0), 3.0, false)
	c.player = null
	assert_eq(b.score(c), 0.0, "only what it sees")
	_hunt(c, Vector3(0.0, 0.0, -6.0), 0.5)
	assert_eq(b.score(c), 0.0, "it has not had time to look")

func test_a_wound_breaks_a_lunge():
	var b := NpcBehaviours.make(&"lunge")
	var c := _ctx()
	_hunt(c, Vector3(0.0, 0.0, -6.0), 3.0)
	b.start(c)
	c.time += 0.5
	c.extra[&"hurt_ago"] = 0.1
	assert_true(b.done(c))

func test_claw_swipes_then_bites_a_moment_later_and_once_a_second():
	var b := NpcBehaviours.make(&"claw")
	var c := _ctx()
	_hunt(c, Vector3(0.0, 0.0, -1.5), 3.0)
	assert_almost_eq(b.score(c), 0.95, 0.001)
	b.start(c)
	assert_eq((b.think(c) as Intent).action, &"swipe")
	c.time += 0.2
	assert_eq((b.think(c) as Intent).action, &"claw", "the swing is not at its end yet")
	c.time += 0.1
	assert_eq((b.think(c) as Intent).action, &"bite", "the claws land")
	c.time += 0.2
	assert_eq((b.think(c) as Intent).action, &"claw")
	c.time += 0.8
	assert_eq((b.think(c) as Intent).action, &"swipe", "again after a second")

func test_claw_needs_you_in_reach():
	var b := NpcBehaviours.make(&"claw")
	var c := _ctx()
	_hunt(c, Vector3(0.0, 0.0, -4.0), 3.0)
	assert_eq(b.score(c), 0.0)

func test_fear_makes_it_fall_back_and_calm_lets_it_go_on():
	var b := NpcBehaviours.make(&"fall_back")
	var stalk := NpcBehaviours.make(&"stalk")
	var c := _ctx()
	_hunt(c, Vector3(0.0, 0.0, -10.0), 5.0)
	assert_eq(b.score(c), 0.0)
	c.needs[&"fear"] = 0.7
	assert_almost_eq(b.score(c), 0.85, 0.001)
	assert_eq(stalk.score(c), 0.0, "afraid, it does not stalk")
	b.start(c)
	var i: Intent = b.think(c)
	assert_gt(i.move_to.z, 0.0, "away from what it hunts")
	c.time += 3.5
	assert_false(b.done(c))
	c.needs[&"fear"] = 0.3
	assert_true(b.done(c))

## The species as authored (a .tres can drop a property silently: CLAUDE.md), read back at runtime.
func test_the_species_reads_back_as_authored():
	var s := NpcCatalog.load_from_dir("res://data/npcs").get_def(&"krampus_stalker")
	assert_eq(s.look, &"krampus")
	assert_eq(s.population, &"kindl_krampus")
	assert_eq(s.locomotors, [&"ground_walker"] as Array[StringName])
	assert_eq(s.max_health, 130.0, "about a dozen pistol hits")
	assert_eq(s.knocked_out_for, 0.0, "it dies")
	assert_eq(s.bite_damage, 18.0)
	assert_eq(s.bite_reach, 2.6)
	assert_true(s.hostile_to_player)
	assert_eq(s.sight_range, 45.0)
	assert_eq(s.sight_cone_deg, 140.0)
	assert_eq(s.top_speed, 6.0)
	assert_eq(s.needs, {&"fear": 0.0})
	assert_eq(s.behaviours.size(), 8)
	assert_eq(s.live_radius, 320.0)
	assert_eq(s.fade, Vector2(280.0, 316.0))
