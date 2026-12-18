extends GutTest

## The deer's three behaviours (docs/superpowers/specs/2026-12-13-kindl-wildlife-design.md §5), each
## scored and thought from made-up contexts: forage by default, alert at the edge of its sight, bolt
## when hurt, close, shot at or told by a mate.

func _ctx(species := &"deer_doe", seed := 7, time := 10.0) -> NpcContext:
	var c := NpcContext.new()
	c.memory = NpcMemory.new()
	c.time = time
	c.dt = 0.2
	c.needs = {&"fear": 0.0}
	c.record = NpcRecord.make(&"deer:t:0", species, &"kindl_deer:t", Vector3.ZERO, seed, 0)
	c.species = NpcCatalog.load_from_dir("res://data/npcs").get_def(species)
	c.up = Vector3.UP
	c.forward = Vector3.FORWARD
	c.extra[&"wander_spot"] = func(near: Vector3, salt: int) -> Vector3:
		return near + Vector3(8.0 + float(salt % 3), 0.0, 0.0)
	c.extra[&"flee_spot"] = func(from: Vector3, away: Vector3, dist: float) -> Vector3:
		return from + away * dist
	return c

func test_every_behaviour_exists():
	for sp in [&"deer_stag", &"deer_doe"]:
		for id in NpcCatalog.load_from_dir("res://data/npcs").get_def(sp).behaviours:
			assert_true(NpcBehaviours.exists(id), "%s" % id)

func test_forage_is_the_default_and_fear_lowers_it():
	var b := NpcBehaviours.make(&"forage")
	var c := _ctx()
	assert_almost_eq(b.score(c), 0.4, 0.001)
	c.needs[&"fear"] = 1.0
	assert_almost_eq(b.score(c), 0.0, 0.001)

func test_forage_walks_to_a_spot_then_grazes():
	var b := NpcBehaviours.make(&"forage")
	var walked := false
	var grazed := false
	for seed in 12:
		var c := _ctx(&"deer_doe", seed)
		b.start(c)
		var i: Intent = b.think(c)
		if i.move_to != null and i.action != &"graze":
			walked = true
		else:
			grazed = true
			assert_eq(i.action, &"graze")
	assert_true(walked, "it sometimes walks first")
	assert_true(grazed, "it sometimes grazes where it stands")

func test_forage_grazes_for_seven_to_sixteen_seconds_then_is_done():
	var b := NpcBehaviours.make(&"forage")
	var c := _ctx()
	c.extra.erase(&"wander_spot")
	b.start(c)
	assert_eq(b.think(c).action, &"graze")
	assert_false(b.done(c))
	c.time += 17.0
	assert_true(b.done(c))

func test_forage_returns_to_the_herd_when_it_has_strayed():
	var b := NpcBehaviours.make(&"forage")
	var c := _ctx()
	c.position = Vector3(100.0, 0.0, 0.0)
	c.mates.append(Vector3(0.0, 0.0, 0.0))
	c.mates.append(Vector3(2.0, 0.0, 0.0))
	b.start(c)
	var i: Intent = b.think(c)
	assert_not_null(i.move_to)
	assert_lt((i.move_to as Vector3).x, 100.0 + 0.001, "toward the mates, not away")

func test_alert_needs_you_in_sight_and_near():
	var b := NpcBehaviours.make(&"alert")
	assert_true(b.reflex)
	var c := _ctx()
	assert_eq(b.score(c), 0.0, "nobody in sight")
	c.player = Vector3(0.0, 0.0, -60.0)
	c.player_moving = true
	assert_gt(b.score(c), b.threshold, "a walker at 60 m is watched")
	c.player_moving = false
	assert_eq(b.score(c), 0.0, "someone still at 60 m is not")
	c.player = Vector3(0.0, 0.0, -35.0)
	assert_gt(b.score(c), b.threshold, "still at 35 m is")

func test_alert_faces_you_and_stands():
	var b := NpcBehaviours.make(&"alert")
	var c := _ctx()
	c.player = Vector3(10.0, 0.0, 0.0)
	c.player_moving = true
	b.start(c)
	var i: Intent = b.think(c)
	assert_eq(i.action, &"alert")
	assert_eq(i.face, c.player)
	assert_null(i.move_to)

func test_bolt_when_close_hurt_or_told():
	var b := NpcBehaviours.make(&"bolt")
	assert_true(b.reflex)
	var c := _ctx()
	assert_lt(b.score(c), b.threshold, "nothing wrong")
	# you, near
	c.player = Vector3(0.0, 0.0, -20.0)
	c.player_moving = true
	assert_gt(b.score(c), b.threshold, "a walker at 20 m")
	c.player_moving = false
	assert_lt(b.score(c), b.threshold, "someone still at 20 m is only watched")
	c.player = Vector3(0.0, 0.0, -8.0)
	assert_gt(b.score(c), b.threshold, "still at 8 m")
	# a wound
	var h := _ctx()
	h.extra[&"hurt_ago"] = 0.2
	assert_almost_eq(b.score(h), 1.0, 0.001)
	h.extra[&"hurt_ago"] = 5.0
	assert_lt(b.score(h), b.threshold)
	# a mate that bolted, a shot nearby
	var m := _ctx()
	m.memory.note(Perception.MATE_BOLTED, 1, Vector3(5.0, 0.0, 0.0), 0.9, m.time)
	assert_gt(b.score(m), b.threshold)
	var s := _ctx()
	s.memory.note(Stimulus.SOUND, 0, Vector3(5.0, 0.0, 0.0), 0.9, s.time)
	assert_gt(b.score(s), b.threshold)

func test_bolt_runs_away_from_you_at_full_speed_and_raises_fear():
	var b := NpcBehaviours.make(&"bolt")
	var c := _ctx()
	c.player = Vector3(0.0, 0.0, -10.0)
	c.player_moving = true
	b.start(c)
	var i: Intent = b.think(c)
	assert_eq(i.action, &"bolt")
	assert_almost_eq(i.speed, 1.0, 0.001)
	var to: Vector3 = i.move_to
	assert_gt(to.z, c.position.z, "away from you (you are north)")
	var run := Vector3(to.x, 0.0, to.z).length()
	assert_between(run, 69.0, 131.0)
	assert_gt(c.need(&"fear"), 0.5)

func test_bolt_is_done_on_arrival_or_after_its_time():
	var b := NpcBehaviours.make(&"bolt")
	var c := _ctx()
	c.player = Vector3(0.0, 0.0, -10.0)
	b.start(c)
	assert_false(b.done(c))
	c.position = b.think(c).move_to
	assert_true(b.done(c))
	var late := _ctx()
	late.player = Vector3(0.0, 0.0, -10.0)
	b.start(late)
	late.time += 15.0
	assert_true(b.done(late))
