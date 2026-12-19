extends GutTest

## The siege's wiring in the real flight scene: its provider is registered, answers at night for a sleeper in
## Kerzental after the bell, and waking from it puts the village under attack with its people caught outside.

var _root: Node

func before_each():
	_root = load("res://scenes/flight_test.tscn").instantiate()
	_root.set("save_enabled", false)
	add_child_autofree(_root)

func _kindl() -> StringName:
	return (_root.get("krampus_siege") as KrampusSiege).world_id

func test_the_scene_registers_the_provider_and_it_answers_at_night():
	var siege := _root.get("krampus_siege") as KrampusSiege
	assert_not_null(siege)
	var village: KerzentalState = _root.get("kerzental_state")
	assert_eq(SleepEvents.first(_kindl(), 0.0, 400.0), {}, "nothing before the bell")
	village.met_mayor = true
	village.return_bell()
	_root.set("_sleeping_in_village", true)
	var got := SleepEvents.first(_kindl(), 0.0, 400.0, true)
	assert_eq(got.get("what"), &"siege", "the bell is back and you sleep in the village")
	assert_true(siege.is_dark(float(got["at"])), "at night")
	_root.set("_sleeping_in_village", false)
	assert_eq(SleepEvents.first(_kindl(), 0.0, 400.0, true), {}, "not for a bed elsewhere")

func test_waking_to_the_siege_puts_the_village_under_attack_with_people_outside():
	var village: KerzentalState = _root.get("kerzental_state")
	var run: KrampusState = _root.get("krampus_state")
	village.met_mayor = true
	village.return_bell()
	_root.call("_on_woke_from_sleep", {"at": 1.0, "what": &"siege", "data": {}})
	assert_eq(village.mission, &"siege")
	assert_true(village.attack)
	assert_true(run.active())
	assert_eq(run.outside, KrampusSiege.OUTSIDE)
	_root.call("_on_woke_from_sleep", {"at": 1.0, "what": &"siege", "data": {}})
	assert_eq(run.outside.size(), KrampusSiege.OUTSIDE.size(), "a second wake is no second siege")

func test_any_other_wake_does_nothing():
	var village: KerzentalState = _root.get("kerzental_state")
	_root.call("_on_woke_from_sleep", {})
	_root.call("_on_woke_from_sleep", {"what": &"raid"})
	assert_true(village.attack)
	assert_false((_root.get("krampus_state") as KrampusState).active())

func test_the_provider_goes_with_the_scene():
	var provide: Callable = (_root.get("krampus_siege") as KrampusSiege).provide
	_root.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(SleepEvents.first(&"p3.m1", 0.0, 400.0), {})
	assert_false(SleepEvents._providers.has(provide), "a scene gone leaves no provider behind")
