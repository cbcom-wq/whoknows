extends GutTest

## Beds (docs/superpowers/specs/2026-12-13-day-night-design.md §4): the prompt, the refusals, and the avatar's
## sleep. The sleep's own timing is test_sleeper.gd.

const KINDL := &"p3.m1"

var _world: Node3D
var _avatar: Avatar
var _bed: Bed
var _clock: WorldClock
var _hostile := false
var _attack := false

func before_each():
	SunClock.clear()
	SleepEvents.clear()
	_world = Node3D.new()
	add_child_autofree(_world)
	_avatar = load("res://scenes/avatar.tscn").instantiate()
	_world.add_child(_avatar)
	_avatar.grasp.world_root = _world
	var system := SystemRecipe.from_seed(1337)
	_clock = WorldClock.new()
	add_child_autofree(_clock)
	_clock.setup(system)
	_clock.set_physics_process(false)
	_hostile = false
	_attack = false
	_bed = Bed.build(Transform3D.IDENTITY, "Bed_test")
	_world.add_child(_bed)
	_bed.clock = _clock
	_bed.world_id_of = func() -> StringName: return KINDL
	_bed.hostile_near = func() -> bool: return _hostile
	_bed.under_attack = func() -> bool: return _attack

func after_each():
	SunClock.clear()
	SleepEvents.clear()

func test_a_bed_is_interactable_on_layer_two():
	assert_true(_bed.is_in_group("interactable"))
	assert_eq(_bed.collision_layer, 2)
	assert_eq(_bed.prompt_text(), "Sleep")

func test_interact_starts_a_sleep():
	assert_null(_avatar.sleeper)
	_bed.interact(_avatar)
	assert_not_null(_avatar.sleeper)

func test_refusals_show_in_the_prompt_and_block_sleep():
	_hostile = true
	assert_string_contains(_bed.prompt_text(), "hostile")
	_bed.interact(_avatar)
	assert_null(_avatar.sleeper, "no sleep with a hostile near")
	_hostile = false
	_attack = true
	assert_string_contains(_bed.prompt_text(), "under attack")
	_bed.interact(_avatar)
	assert_null(_avatar.sleeper, "no sleep while the village is under attack")
	_attack = false
	assert_eq(_bed.prompt_text(), "Sleep")

func test_cannot_sleep_downed_or_twice():
	_avatar.downed = Downed.new()
	_bed.interact(_avatar)
	assert_null(_avatar.sleeper, "downed: nothing")
	_avatar.downed = null
	_bed.interact(_avatar)
	var first := _avatar.sleeper
	assert_not_null(first)
	_bed.interact(_avatar)
	assert_same(_avatar.sleeper, first, "asleep already: the same sleep goes on")

func test_pilot_seat_blocks_sleep():
	_avatar.seated_source = func() -> bool: return true
	_bed.interact(_avatar)
	assert_null(_avatar.sleeper)

func test_the_sleeper_ticks_with_the_avatar_and_wakes_it():
	_bed.interact(_avatar)
	assert_true(_avatar.busy() != "", "a save waits while you sleep")
	var t := 0.0
	while _avatar.sleeper != null and t < 20.0:
		_avatar._process(0.5)
		t += 0.5
	assert_null(_avatar.sleeper, "awake after the night")
	assert_almost_eq(float(_clock.seconds[KINDL]), 400.0, 1e-6, "a third of the day went by")
	assert_eq(_avatar.health.current, _avatar.health.max)
	assert_ne(_avatar.busy(), "asleep", "and a save may go on again")

func test_a_sleeper_cannot_walk():
	_bed.interact(_avatar)
	_avatar._physics_process(0.1)
	assert_eq(_avatar.velocity, Vector3.ZERO)

func test_hurt_edge_takes_the_darker_of_the_two():
	var edge := HurtEdge.new()
	autofree(edge)
	edge.avatar = _avatar
	_avatar.downed = Downed.new()
	_avatar.downed.t = 0.3
	_avatar.sleeper = Sleeper.new()
	_avatar.sleeper.begin(null, &"", _avatar.health)
	_avatar.sleeper.tick(1.05)
	assert_almost_eq(_avatar.downed.darkness(), 0.2, 1e-6)
	assert_almost_eq(_avatar.sleeper.darkness(), 0.7, 1e-6)
	assert_almost_eq(edge.darkness(), 0.7, 1e-6)
	_avatar.downed = null
	assert_almost_eq(edge.darkness(), 0.7, 1e-6, "asleep alone")
	_avatar.sleeper = null
	assert_eq(edge.darkness(), 0.0)

func test_hostiles_are_those_that_go_for_you_and_are_up():
	var near := Npc.new()
	near.species = load("res://data/npcs/glinter.tres")
	_world.add_child(near)
	near.global_position = Vector3(10, 0, 0)
	var calm := Npc.new()
	calm.species = load("res://data/npcs/delver.tres")
	_world.add_child(calm)
	calm.global_position = Vector3(2, 0, 0)
	assert_true(Bed.is_hostile(near), "a glinter goes for you")
	assert_false(Bed.is_hostile(calm), "a delver does not")
	var droid := Npc.new()
	droid.species = load("res://data/npcs/maintenance_droid.tres")
	_world.add_child(droid)
	assert_false(Bed.is_hostile(droid), "nor does a maintenance droid, whatever its bite number")
	assert_true(Bed.hostile_within([near, calm], Vector3.ZERO, Sleeper.HOSTILE_RANGE))
	assert_false(Bed.hostile_within([near, calm], Vector3(100, 0, 0), Sleeper.HOSTILE_RANGE), "out of range")
	assert_false(Bed.hostile_within([calm], Vector3.ZERO, Sleeper.HOSTILE_RANGE))
	near.down = true
	assert_false(Bed.hostile_within([near], Vector3.ZERO, Sleeper.HOSTILE_RANGE), "one that is down does not count")

func test_lying_down_is_announced_before_the_sleep_begins():
	var seen := []
	_bed.lay_down.connect(func() -> void: seen.append(_avatar.sleeper == null))
	_bed.interact(_avatar)
	assert_eq(seen, [true], "told once, before the avatar has a sleeper (so a provider can see where you lie)")

func test_waking_tells_what_woke_you():
	SleepEvents.register(func(_w: StringName, from: float, _to: float) -> Dictionary:
		return {"at": from + 100.0, "what": &"siege", "data": {}})
	var woke := []
	_avatar.woke_from_sleep.connect(func(event: Dictionary) -> void: woke.append(event))
	_bed.interact(_avatar)
	var t := 0.0
	while _avatar.sleeper != null and t < 60.0:
		_avatar.sleeper.tick(0.1)
		if _avatar.sleeper != null and _avatar.sleeper.step == Downed.Step.DONE:
			break
		t += 0.1
	assert_eq(woke.size(), 1)
	assert_eq(woke[0]["what"], &"siege")
