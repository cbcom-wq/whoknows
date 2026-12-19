extends GutTest

## The siege's minds (docs/superpowers/specs/2026-12-17-krampus-design.md §7): the stalkers go for a villager caught
## outside before you, march to the inn's door with nobody to hunt, and bite a villager in reach; the people caught
## outside carry on with their evening until a stalker is near, then run.

## A town for the tests: its people and door as given, no scene.
class FakeTown extends KerzentalSite:
	var out: Array[Npc] = []
	var door := Vector3.INF
	var inside := false
	func outsiders() -> Array[Npc]:
		return out
	func in_inn(_p: Vector2) -> bool:
		return inside
	func door_point() -> Vector3:
		return door

func _ctx(at := Vector3.ZERO, time := 100.0) -> NpcContext:
	var c := NpcContext.new()
	c.memory = NpcMemory.new()
	c.time = time
	c.dt = 0.2
	c.needs = {&"fear": 0.0}
	c.record = NpcRecord.make(&"krampus:siege:1:1:0", &"krampus_stalker", &"kindl_krampus_siege", Vector3.ZERO, 500, 0)
	c.species = NpcCatalog.load_from_dir("res://data/npcs").get_def(&"krampus_stalker")
	c.position = at
	c.up = Vector3.UP
	c.forward = Vector3.FORWARD
	c.extra[&"pack_slot"] = 0
	c.extra[&"pack_size"] = 3
	c.extra[&"ring_spot"] = func(target: Vector3, bearing: float, dist: float) -> Vector3:
		return target + Vector3(cos(bearing), 0.0, -sin(bearing)) * dist
	return c

func test_with_nobody_to_hunt_it_marches_to_the_door_and_stands_there():
	var b := NpcBehaviours.make(&"siege_march")
	var c := _ctx(Vector3(100.0, 0.0, 0.0))
	assert_eq(b.score(c), 0.0, "not in the forest, where no door is given")
	c.extra[&"march_to"] = Vector3(0.0, 0.0, 0.0)
	assert_almost_eq(b.score(c), 0.5, 0.001)
	var far: Intent = b.think(c)
	assert_almost_eq(far.speed, KrampusHunt.RUN, 0.001, "it runs while far")
	c.position = Vector3(20.0, 0.0, 0.0)
	assert_almost_eq((b.think(c) as Intent).speed, siege_walk(), 0.001, "and walks near")
	c.position = Vector3(2.0, 0.0, 0.0)
	assert_null((b.think(c) as Intent).move_to, "and stands before it")

func siege_walk() -> float:
	return NpcBehaviours.make(&"siege_march").WALK

func test_it_gives_way_to_what_it_can_hunt_and_runs_it_down():
	var march := NpcBehaviours.make(&"siege_march")
	var ring := NpcBehaviours.make(&"ring_in")
	var stalk := NpcBehaviours.make(&"stalk")
	var c := _ctx(Vector3(50.0, 0.0, 0.0))
	c.extra[&"march_to"] = Vector3.ZERO
	c.extra[&"prey"] = Vector3(0.0, 0.0, 20.0)
	assert_gt(ring.score(c), march.score(c), "a villager out in the street is hunted, not marched past, from any distance")
	assert_eq(stalk.score(c), 0.0, "and is not circled")
	var i: Intent = ring.think(c)
	assert_eq(i.move_to, Vector3(0.0, 0.0, 20.0), "it goes straight at them")
	assert_almost_eq(i.speed, KrampusHunt.RUN, 0.001, "at a run")

func test_prey_is_the_target_before_you_and_has_no_nerve_to_wait_for():
	var c := _ctx()
	c.player = Vector3(5.0, 0.0, 0.0)
	assert_eq(KrampusHunt.target(c), Vector3(5.0, 0.0, 0.0))
	c.extra[&"prey"] = Vector3(0.0, 0.0, 30.0)
	assert_eq(KrampusHunt.target(c), Vector3(0.0, 0.0, 30.0), "a person caught outside comes first")
	assert_eq(KrampusHunt.quarry(c), Vector3(0.0, 0.0, 30.0))
	assert_eq(KrampusHunt.nerve(c), 0.0, "it does not wait to circle a person who is running")
	c.extra.erase(&"prey")
	assert_gt(KrampusHunt.nerve(c), 2.9)

func test_it_claws_and_springs_at_prey_as_it_would_at_you():
	var claw := NpcBehaviours.make(&"claw")
	var lunge := NpcBehaviours.make(&"lunge")
	var c := _ctx()
	c.extra[&"prey"] = Vector3(1.5, 0.0, 0.0)
	assert_gt(claw.score(c), 0.9, "a villager within claw range")
	c.extra[&"prey"] = Vector3(6.0, 0.0, 0.0)
	c.extra[&"hunt_for"] = 3.0
	assert_gt(lunge.score(c), 0.8, "and one within a spring")
	assert_eq(claw.score(c), 0.0)

func _town() -> FakeTown:
	var t := FakeTown.new(Node3D.new(), {}, func(e: float, n: float) -> Vector3: return Vector3(e, 0.0, -n), Vector3(0.0, -1.0e9, 0.0))
	return t

func _person(id: String, at: Vector3) -> Npc:
	var n := Npc.new()
	n.record = NpcRecord.make(StringName("kerzental:" + id), &"kerzental_villager", &"kerzental", at, 1, 0)
	add_child_autofree(n)
	n.global_position = at
	return n

func test_the_siege_site_feeds_the_pack_the_nearest_outsider_and_the_door():
	var town := _town()
	var hans := _person("hans", Vector3(30.0, 0.0, 0.0))
	var lena := _person("lena", Vector3(0.0, 0.0, -50.0))
	town.out = [lena, hans] as Array[Npc]
	town.door = Vector3(-10.0, 0.0, 0.0)
	var node := Node3D.new()
	add_child_autofree(node)
	var terrain := WorldTerrain.new(SystemRecipe.from_seed(1337).body(&"p3.m1").recipe)
	var design := PlaceDesign.new()
	design.body_id = &"p3.m1"
	design.lat = 61.233
	design.lon = -37.358
	var site := KrampusSiegeSite.new(node, design, terrain, &"kindl_krampus_siege")
	site.town = town
	var stalker := Npc.new()
	add_child_autofree(stalker)
	stalker.global_position = Vector3(10.0, 0.0, 0.0)
	var c := _ctx(Vector3(10.0, 0.0, 0.0))
	site.fill(c, stalker)
	assert_eq(c.extra[&"prey"], Vector3(30.0, 0.0, 0.0), "Hans is nearer than Lena")
	assert_eq(c.extra[&"pack_sees"], Vector3(30.0, 0.0, 0.0), "and the pack knows it")
	assert_eq(c.extra[&"march_to"], Vector3(-10.0, 0.0, 0.0))
	town.out = [] as Array[Npc]
	var c2 := _ctx(Vector3(10.0, 0.0, 0.0))
	site.fill(c2, stalker)
	assert_false(c2.extra.has(&"prey"), "nobody outside: no prey")

func test_a_stalker_bites_the_nearest_villager_in_reach():
	var town := _town()
	var near := _person("hans", Vector3(2.0, 0.0, 0.0))
	var far := _person("lena", Vector3(10.0, 0.0, 0.0))
	town.out = [far, near] as Array[Npc]
	var node := Node3D.new()
	add_child_autofree(node)
	var terrain := WorldTerrain.new(SystemRecipe.from_seed(1337).body(&"p3.m1").recipe)
	var site := KrampusSiegeSite.new(node, PlaceDesign.new(), terrain, &"kindl_krampus_siege")
	site.town = town
	assert_eq(site.bite_prey(null, Vector3(1.5, 1.0, 0.0), 2.6), near)
	assert_null(site.bite_prey(null, Vector3(60.0, 1.0, 0.0), 2.6), "nobody in reach")

func test_people_caught_outside_carry_on_until_a_stalker_is_near_then_run():
	var town := _town()
	town.run = KrampusState.new()
	town.run.begin([&"kerzental:hans"] as Array[StringName])
	town.attack = true
	var stalkers := [Vector3(100.0, 0.0, 0.0)]
	town.threats = func() -> Array: return stalkers
	var hans := _person("hans", Vector3.ZERO)
	var rosa := _person("rosa", Vector3.ZERO)
	var c := _ctx(Vector3.ZERO, 10.0)
	town.fill(c, hans)
	assert_false(c.extra[&"attack"], "caught outside: not hurried into the inn at the start")
	assert_false(c.extra[&"frightened"], "and not afraid with no stalker near")
	var c2 := _ctx(Vector3.ZERO, 10.0)
	town.fill(c2, rosa)
	assert_true(c2.extra[&"attack"], "everyone else is in the inn")
	stalkers[0] = Vector3(KerzentalSite.FEAR_SIGHT - 1.0, 0.0, 0.0)
	var c3 := _ctx(Vector3.ZERO, 11.0)
	town.fill(c3, hans)
	assert_true(c3.extra[&"frightened"], "a stalker in sight: run")
	stalkers[0] = Vector3(200.0, 0.0, 0.0)
	var c4 := _ctx(Vector3.ZERO, 15.0)
	town.fill(c4, hans)
	assert_true(c4.extra[&"frightened"], "and they stay afraid a while after")
	var c5 := _ctx(Vector3.ZERO, 11.0 + KerzentalSite.AFRAID_FOR + 1.0)
	town.fill(c5, hans)
	assert_false(c5.extra[&"frightened"], "but not for ever")

func test_a_death_outside_is_counted_by_the_siege():
	var town := _town()
	town.run = KrampusState.new()
	town.run.begin([&"kerzental:hans", &"kerzental:lena"] as Array[StringName])
	town.reset = func() -> void: pass
	town.died(_person("hans", Vector3.ZERO))
	assert_eq(town.run.lost, [&"kerzental:hans"] as Array[StringName])
	town.died(_person("rosa", Vector3.ZERO))
	assert_eq(town.run.lost.size(), 1, "a death inside is not the siege's to count")

func test_a_person_who_gets_into_the_inn_is_saved_even_with_a_stalker_at_the_door():
	var town := _town()
	town.run = KrampusState.new()
	town.run.begin([&"kerzental:hans"] as Array[StringName])
	town.attack = true
	town.threats = func() -> Array: return [Vector3(2.0, 0.0, 0.0)]
	town.inside = true
	var c := _ctx(Vector3.ZERO, 20.0)
	town.fill(c, _person("hans", Vector3.ZERO))
	assert_true(town.run.saved.has(&"kerzental:hans"), "in the inn: saved, however near the stalker")
	assert_true(c.extra[&"attack"], "and they hide with everyone else")

## The owner (2026-12-18): the people are out in the streets until the siege, dark as the village is.
func test_before_the_siege_they_are_out_in_the_streets_and_hide_only_once_it_is_on():
	var town := _town()
	town.attack = true
	town.run = KrampusState.new()
	var rosa := _person("rosa", Vector3.ZERO)
	var c := _ctx(Vector3.ZERO, 10.0)
	town.fill(c, rosa)
	assert_false(c.extra[&"attack"], "under attack, no siege yet: out in the streets")
	assert_false(town.sheltering())
	town.run.begin([] as Array[StringName])
	var c2 := _ctx(Vector3.ZERO, 11.0)
	town.fill(c2, rosa)
	assert_true(c2.extra[&"attack"], "the siege on: into the inn")
	town.attack = false
	assert_false(town.sheltering(), "the village relit: nobody hides")
