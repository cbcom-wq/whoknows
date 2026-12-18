extends GutTest

## The whole game through a save and a load, in the real flight scene
## (docs/superpowers/specs/2026-09-26-saving-design.md §6, §11.1): change
## something in every part, save, build a fresh scene from the file, and
## compare. Once walking, once seated and once on a spacewalk.

const SCENE := "res://scenes/flight_test.tscn"
const DIR := "user://test_save_scene"
const PATH := DIR + "/game.json"

var _real_save_time := 0

func before_all():
	_real_save_time = _modified(SaveGame.DEFAULT_PATH)

func after_all():
	assert_eq(_modified(SaveGame.DEFAULT_PATH), _real_save_time, "the owner's real save is untouched")

func before_each():
	_clear()

func after_each():
	_clear()

static func _modified(file_path: String) -> int:
	return FileAccess.get_modified_time(file_path) if FileAccess.file_exists(file_path) else 0

func _clear() -> void:
	for suffix in ["", ".bak", ".tmp", ".old"]:
		if FileAccess.file_exists(PATH + suffix):
			DirAccess.remove_absolute(PATH + suffix)

## A flight scene with saving on, at the test's own path.
func _scene() -> Node:
	var root: Node = load(SCENE).instantiate()
	root.save_enabled = true
	root.save_path = PATH
	add_child(root)
	return root

func _drop(root: Node) -> void:
	remove_child(root)
	root.free()

static func _items(ship: Ship) -> Array:
	return ship.items.get_children().filter(func(n): return n is Item)

## Every item aboard as [kind, state], sorted: what is where, not which node.
static func _manifest(ship: Ship) -> Array:
	var out := []
	for item: Item in _items(ship):
		out.append("%s:%s" % [item.definition.id, Item.State.keys()[item.state]])
	out.sort()
	return out

static func _hull_at(root: Node) -> UniversePoint:
	return root.get_node("Universe").to_universe(root.get_node("Ship").exterior.global_position)

## Changes something in every part aboard: the hull flies somewhere, the
## store and the suit change, salvage is taken, the flight settings change,
## a pistol comes off the rack onto the floor and a mug goes into your hand.
func _live_a_little(root: Node) -> void:
	var ship: Ship = root.get_node("Ship")
	var avatar: Avatar = root.get_node("Ship/Interior/Avatar")
	ship.exterior.global_position += Vector3(120, -40, -900)
	ship.exterior.global_basis = Basis(Vector3.UP, 0.7)
	ship.exterior.linear_velocity = Vector3(3, 0, -25)
	ship.exterior.angular_velocity = Vector3(0, 0.05, 0)
	ship.quantum.store.from_dict({"amount": 321})
	avatar.suit_cell.from_dict({"charge": 64.0})
	root.salvage.ledger.take(SalvageField.NEAR, 4)
	ship.flight_computer.from_dict({"assist": true, "speed_locked": true, "locked_speed": 25.0})
	var pistol: Item = _items(ship).filter(func(i): return i.definition.id == &"plasma_pistol")[0]
	pistol.stow_point.release()
	pistol.global_position = ship.interior.global_transform * Vector3(0, -0.5, 2)
	var mug: Item = _items(ship).filter(func(i): return i.definition.id == &"mug")[0]
	assert_true(avatar.grasp.take(mug), "took the mug")

func test_a_new_game_starts_when_there_is_no_save():
	var root := _scene()
	assert_false(root.resumed)
	_drop(root)

## The dev reset (F9 twice): the save goes aside as .old, nothing more is
## saved, and the scene built after it is a new game.
func test_the_dev_reset_starts_a_new_game():
	var root := _scene()
	assert_true(root.save_now(), "saved")
	root.new_game()
	assert_false(FileAccess.file_exists(PATH), "the save is set aside")
	assert_true(FileAccess.file_exists(PATH + ".old"), "kept as .old")
	assert_false(root.save_now(), "nothing more is saved")
	assert_false(FileAccess.file_exists(PATH), "still no save")
	_drop(root)
	var fresh := _scene()
	assert_false(fresh.resumed, "a new game")
	_drop(fresh)

func test_walking_round_trips():
	var a := _scene()
	_live_a_little(a)
	var avatar: Avatar = a.get_node("Ship/Interior/Avatar")
	var ship: Ship = a.get_node("Ship")
	var galley := ship.interior.global_transform * Vector3(0, InteriorBuilder.floor_y(Vector3i.ZERO) + 0.05, 2)
	avatar.place(Transform3D(Basis(Vector3.UP, 1.2), galley))
	avatar.set_head_pitch(-0.3)
	var hull := _hull_at(a)
	var manifest := _manifest(ship)
	var item_count := _items(ship).size()
	assert_true(a.save_now(), "saved")
	var was: Dictionary = a.capture()
	_drop(a)

	var b := _scene()
	assert_true(b.resumed)
	var ship_b: Ship = b.get_node("Ship")
	var avatar_b: Avatar = b.get_node("Ship/Interior/Avatar")
	assert_true(_hull_at(b).is_equal_approx(hull), "the hull is where it was")
	assert_almost_eq(ship_b.exterior.linear_velocity, Vector3(3, 0, -25), Vector3.ONE * 1e-4)
	assert_almost_eq(ship_b.exterior.angular_velocity, Vector3(0, 0.05, 0), Vector3.ONE * 1e-4)
	assert_true(ship_b.exterior.global_basis.is_equal_approx(Basis(Vector3.UP, 0.7)))
	assert_eq(ship_b.quantum.store.amount, 321)
	assert_eq(avatar_b.suit_cell.charge, 64.0)
	assert_true(b.salvage.ledger.is_taken(SalvageField.NEAR, 4))
	assert_true(ship_b.flight_computer.speed_locked)
	assert_eq(ship_b.flight_computer.locked_speed, 25.0)
	assert_eq(_items(ship_b).size(), item_count, "the shelves were not restocked on top")
	assert_eq(_manifest(ship_b), manifest)
	assert_eq(avatar_b.grasp.item.definition.id, &"mug", "the mug is still in your hand")
	assert_almost_eq(avatar_b.global_position, galley, Vector3.ONE * 1e-4)
	assert_almost_eq(avatar_b.head_pitch(), -0.3, 1e-5)
	assert_eq(avatar_b.mode, Avatar.Mode.PLATING)
	assert_eq(int(b.capture()["world"]["seed"]), int(was["world"]["seed"]))
	_drop(b)

func test_the_clock_round_trips_and_an_old_save_starts_at_zero():
	var a := _scene()
	_live_a_little(a)
	a.world_clock.advance(&"p3.m1", 555.0)
	assert_true(a.save_now(), "saved")
	_drop(a)
	var b := _scene()
	assert_true(b.resumed)
	var kept := float(b.world_clock.seconds.get(&"p3.m1", -1.0))
	assert_gte(kept, 555.0, "the clock kept what was saved")
	assert_lt(kept, 600.0, "and has run on only a little since")
	var old: Dictionary = b.capture()
	old.erase("clock")
	assert_eq(float(WorldClock.from_dict(old.get("clock", {}), b.system).seconds.get(&"p3.m1", 0.0)), 0.0, "a save with no clock part is clock zero")
	_drop(b)

func test_seated_round_trips():
	var a := _scene()
	var director: CameraDirector = a.get_node("CameraDirector")
	director.sit_now(a.get_node("Ship/Interior/PilotSeat"))
	assert_true(director.is_seated)
	assert_true(a.save_now())
	_drop(a)

	var b := _scene()
	var director_b: CameraDirector = b.get_node("CameraDirector")
	assert_true(director_b.is_seated, "back at the helm")
	assert_eq(director_b.view, CameraDirector.View.COCKPIT)
	assert_true(b.get_node("Ship/PilotControls").seated)
	assert_false(director_b.is_moving(), "no camera move on the way in")
	_drop(b)

func test_a_spacewalk_round_trips():
	var a := _scene()
	var ship: Ship = a.get_node("Ship")
	var avatar: Avatar = a.get_node("Ship/Interior/Avatar")
	var airlock: Airlock = ship.airlocks.values()[0]
	airlock.from_dict({"pressure": 0.0, "open": "outer"})
	var at := airlock.beacon() + ship.exterior.global_basis.z * 6.0
	avatar.enter_suit(a.get_node("Outside"), Transform3D(Basis(Vector3.RIGHT, 0.4), at), Vector3(0.5, 0, 0), ship.exterior)
	avatar.beacon_source = airlock.beacon
	avatar.home_source = airlock.home
	avatar.suit_cell.from_dict({"charge": 55.0})
	var you: UniversePoint = a.get_node("Universe").to_universe(avatar.global_position)
	var hull := _hull_at(a)
	assert_true(a.save_now())
	_drop(a)

	var b := _scene()
	var ship_b: Ship = b.get_node("Ship")
	var avatar_b: Avatar = b.get_node("Ship/Interior/Avatar") if b.has_node("Ship/Interior/Avatar") else null
	if avatar_b == null:
		avatar_b = b.get_node("Outside").find_child("Avatar", false, false)
	assert_not_null(avatar_b)
	var universe_b: Universe = b.get_node("Universe")
	assert_eq(avatar_b.mode, Avatar.Mode.SUIT)
	assert_eq(universe_b.focus, avatar_b, "the universe follows you outside")
	assert_true(universe_b.to_universe(avatar_b.global_position).is_equal_approx(you), "you are where you were")
	assert_true(_hull_at(b).is_equal_approx(hull))
	assert_true(avatar_b.global_basis.is_equal_approx(Basis(Vector3.RIGHT, 0.4)))
	assert_almost_eq(avatar_b.velocity, Vector3(0.5, 0, 0), Vector3.ONE * 1e-4)
	assert_eq(avatar_b.suit_cell.charge, 55.0)
	var airlock_b: Airlock = ship_b.airlocks.values()[0]
	assert_false(airlock_b.cycle.pressurized())
	assert_eq(airlock_b.cycle.open_side(), AirlockCycle.Door.OUTER, "the airlock stands open behind you")
	assert_true(avatar_b.beacon_source.is_valid(), "the way home is marked")
	_drop(b)

## On foot on a world (desert world spec §5.5): saved as FIELD, it loads as
## FIELD -- through enter_field, outside, hands working, the world's gravity
## given -- never as a spacewalk.
func test_a_walk_on_a_world_round_trips():
	var a := _scene()
	var ship: Ship = a.get_node("Ship")
	var avatar: Avatar = a.get_node("Ship/Interior/Avatar")
	var airlock: Airlock = ship.airlocks.values()[0]
	airlock.from_dict({"pressure": 0.0, "open": "outer"})
	var at := airlock.beacon() + ship.exterior.global_basis.z * 6.0
	avatar.enter_field(a.get_node("Outside"), Transform3D(Basis(Vector3.UP, 0.4), at), Vector3(0.5, 0, 0), ship.exterior)
	avatar.beacon_source = airlock.beacon
	avatar.home_source = airlock.home
	var you: UniversePoint = a.get_node("Universe").to_universe(avatar.global_position)
	assert_true(a.save_now())
	_drop(a)

	var b := _scene()
	var outside: Node3D = b.get_node("Outside")
	var avatar_b: Avatar = outside.find_child("Avatar", false, false)
	assert_not_null(avatar_b, "outside, not aboard")
	assert_eq(avatar_b.mode, Avatar.Mode.FIELD)
	assert_eq(avatar_b.motion_mode, CharacterBody3D.MOTION_MODE_GROUNDED)
	assert_false(avatar_b.grasp.suspended)
	assert_eq(avatar_b.grasp.world_root, outside, "what you drop lands outside, though the ship was boarded after")
	assert_same(avatar_b.gravity, b.world_gravity, "gravity given")
	assert_same(b.get_node("Universe").focus, avatar_b, "the universe follows you outside")
	assert_true(b.get_node("Universe").to_universe(avatar_b.global_position).is_equal_approx(you), "you are where you were")
	assert_true(avatar_b.global_basis.is_equal_approx(Basis(Vector3.UP, 0.4)))
	assert_almost_eq(avatar_b.velocity, Vector3(0.5, 0, 0), Vector3.ONE * 1e-4)
	assert_true(avatar_b.beacon_source.is_valid(), "the way home is marked")
	_drop(b)

func test_a_far_stray_round_trips_and_a_near_one_comes_back_in_the_world():
	var a := _scene()
	var universe: Universe = a.get_node("Universe")
	var ship: Ship = a.get_node("Ship")
	var crate := Item.new()
	crate.setup(ship.item_catalog.get_def(&"crate"), 0.5)
	crate.set_space(true)
	a.get_node("Outside").add_child(crate)
	crate.global_position = ship.exterior.global_position + Vector3(0, 30, 0)
	a.strays.adopt(crate)
	assert_eq(a.strays.count(), 1)
	assert_true(crate.is_in_group(Universe.EXTERIOR_SPACE))
	var where := universe.to_universe(crate.global_position)
	assert_true(a.save_now())
	_drop(a)

	var b := _scene()
	assert_eq(b.strays.count(), 1)
	var live: Item = b.strays.live(b.strays.ledger.entries.keys()[0])
	assert_not_null(live, "a stray near you loads")
	assert_eq(live.definition.id, &"crate")
	assert_true(live.is_in_group(Universe.EXTERIOR_SPACE))
	assert_true(b.get_node("Universe").to_universe(live.global_position).is_equal_approx(where))
	_drop(b)

func test_a_stowed_item_whose_point_is_gone_loads_loose():
	var a := _scene()
	var ship: Ship = a.get_node("Ship")
	var d := {"kind": "mug", "variety": 0.2, "state": "stowed", "point": [99.0, 0.0, 99.0],
		"place": SaveCodec.transform(Transform3D(Basis.IDENTITY, Vector3(99, 0.2, 99)))}
	var item := ship.restore_item(d)
	assert_eq(item.state, Item.State.LOOSE)
	_drop(a)

func test_a_save_waits_while_the_ship_is_busy():
	var a := _scene()
	var ship: Ship = a.get_node("Ship")
	assert_eq(ship.busy(), "")
	ship.since_struck = 0.0
	assert_eq(ship.busy(), "hull struck")
	ship.since_struck = Ship.STRUCK_CALM
	var airlock: Airlock = ship.airlocks.values()[0]
	airlock.cycle.press(&"room")
	airlock.tick(0.1)
	assert_eq(ship.busy(), "airlock cycling")
	_drop(a)

func test_a_save_waits_while_you_are_busy():
	var a := _scene()
	var avatar: Avatar = a.get_node("Ship/Interior/Avatar")
	assert_eq(avatar.busy(), "")
	avatar.since_bumped = 0.0
	assert_eq(avatar.busy(), "bumped a rock")
	avatar.since_bumped = Avatar.BUMP_CALM
	avatar.grasp.charge = 0.2
	assert_eq(avatar.busy(), "throwing")
	_drop(a)

func test_a_newer_save_is_left_alone_and_the_game_starts_new():
	DirAccess.make_dir_recursive_absolute(DIR)
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"format": SaveGame.FORMAT + 1}))
	f.close()
	var a := _scene()
	assert_false(a.resumed)
	assert_false(a.save_now())
	assert_eq(int(SaveGame._parse(PATH)["format"]), SaveGame.FORMAT + 1)
	assert_push_error("newer than this game")
	_drop(a)

## Health and damage spec §4.2, §8.2: damage and holes are kept, and so is the
## layout the ship launched with, which a rebuild puts back from.
## Ship damage sections spec §8: the sections and components are saved, and
## the grid comes back showing them, pieces lost and all.
func test_damage_and_the_launch_layout_round_trip():
	var a := _scene()
	var ship: Ship = a.get_node("Ship")
	ship.damage.section_damage[&"port_stern"] = ship.damage.section_hp[&"port_stern"] * 0.8
	ship.damage.section_damage[&"starboard_bow"] = 123.0
	ship.damage.component_damage[&"engines"] = 200.0
	ship._apply_view()
	var lost := ship.damage.lost().keys()
	assert_gt(lost.size(), 0, "port stern lost pieces")
	var saved := ship.damage.to_dict()
	ship.damage_log.since = DamageLog.CALM
	assert_true(a.save_now(), "saved")
	_drop(a)

	var b := _scene()
	assert_true(b.resumed)
	var ship_b: Ship = b.get_node("Ship")
	assert_eq(ship_b.damage.to_dict(), saved, "the damage is kept")
	for coord in lost:
		assert_false(ship_b.grid.has_block(coord), "and the holes")
		assert_false(ship_b.launch_block(coord).is_empty(), "the launch layout still has them")
	assert_eq(ship_b.grid.size(), ship_b.damage.launch.size() - lost.size())
	assert_eq(ship_b.launch_blueprint.damage_values.max(), 0.0, "nothing hurt in it")
	_drop(b)

func test_an_older_save_launches_from_its_own_layout():
	var d := {"layout": {"name": "Old", "format": 1, "cells": [[0, 0, 0, "core", 0, 0], [1, 0, 0, "hull", 4, 30]]}}
	var bp := Ship.launch_of(d)
	assert_eq(bp.coords, [Vector3i(0, 0, 0), Vector3i(1, 0, 0)] as Array[Vector3i])
	assert_eq(bp.damage_values.max(), 0.0)

## Health and damage spec §10: your health, the dead and the wounded are kept.
func test_health_and_the_ledger_round_trip():
	var a := _scene()
	var avatar: Avatar = a.get_node("Ship/Interior/Avatar")
	var ship: Ship = a.get_node("Ship")
	avatar.take_damage(35.0)
	ship.npc_director.review()
	var droid: Npc = ship.npc_director.live.values()[0]
	droid.take_damage(20.0)
	a.npc_ledger.mark_dead(&"skitter:somewhere:0:1")
	ship.damage_log.since = DamageLog.CALM
	avatar.health.since_hurt = 0.0
	assert_true(a.save_now(), "saved")
	var droid_id := droid.record.id
	_drop(a)

	var b := _scene()
	assert_true(b.resumed)
	var avatar_b: Avatar = b.get_node("Ship/Interior/Avatar")
	var ship_b: Ship = b.get_node("Ship")
	assert_almost_eq(avatar_b.health.current, 65.0, 0.01)
	assert_true(b.npc_ledger.is_dead(&"skitter:somewhere:0:1"))
	ship_b.npc_director.review()
	var droid_b: Npc = ship_b.npc_director.live.get(droid_id)
	assert_not_null(droid_b)
	assert_almost_eq(droid_b.health.current, droid_b.health.max - 20.0, 0.01)
	_drop(b)

## A second starter spawned 300 m off `root`'s.
func _spawn_second(root: Node, off := Vector3(300, 0, 0)) -> Ship:
	var starter: Ship = root.get_node("Ship")
	var place := Transform3D(starter.exterior.global_basis, starter.exterior.global_position + off)
	return root.fleet.spawn(root._starter_grid(), place)

static func _you(root: Node) -> Avatar:
	return root.get_tree().get_first_node_in_group(Avatar.GROUP) as Avatar

## Many ships (docs/superpowers/specs/2026-10-02-many-ships-design.md §6): two
## ships through a save, aboard the second at its helm. It comes back named and
## slotted as it was, where it was, with you in its seat.
func test_two_ships_round_trip_aboard_the_second_seated():
	var a := _scene()
	await wait_process_frames(2)
	var second := _spawn_second(a)
	second.quantum.store.from_dict({"amount": 123})
	assert_true(a.board_nearest())
	var was_at: UniversePoint = a.get_node("Universe").to_universe(second.exterior.global_position)
	assert_true(a.save_now())
	_drop(a)
	var b := _scene()
	await wait_process_frames(2)
	assert_eq(b.fleet.ships().size(), 2)
	var again: Ship = b.fleet.named(&"Ship2")
	assert_not_null(again, "Ship2 is back")
	assert_eq(again.interior_slot, 1)
	assert_same(b.aboard, again)
	assert_true(again.own)
	assert_false((b.get_node("Ship") as Ship).own)
	assert_eq(again.quantum.store.amount, 123)
	var director: CameraDirector = b.get_node("CameraDirector")
	assert_true(director.is_seated)
	assert_same(director.seat_ship(), again)
	assert_true(again.pilot.seated)
	assert_lt((b.get_node("Universe") as Universe).to_universe(again.exterior.global_position).minus(was_at).length(), 0.5)
	assert_eq(b.fleet.next_number, 3)
	_drop(b)

## Your save from before many ships: one ship, with you aboard it.
func test_a_format_1_save_loads_as_one_ship_with_you_aboard():
	var a := _scene()
	await wait_process_frames(2)
	var parts: Dictionary = a.capture()
	_drop(a)
	var old := parts.duplicate(true)
	var ship: Dictionary = old["ships"][0]
	ship.erase("name")
	old.erase("ships")
	old.erase("aboard")
	old.erase("fleet")
	old["ship"] = ship
	old["format"] = 1
	old["generators"] = SaveGame.generators()
	DirAccess.make_dir_recursive_absolute(DIR)
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(old, "", false, true))
	f.close()
	var b := _scene()
	await wait_process_frames(2)
	assert_true(b.resumed, "it loaded")
	assert_eq(b.fleet.ships().size(), 1)
	assert_same(b.aboard, b.get_node("Ship"))
	_drop(b)

func test_a_far_ship_loads_asleep_where_it_was():
	var a := _scene()
	await wait_process_frames(2)
	var far := _spawn_second(a, Vector3(0, 0, 25000))
	var was: UniversePoint = a.get_node("Universe").to_universe(far.exterior.global_position)
	a.fleet.check_sleep()
	assert_true(a.fleet.sleeping(far))
	assert_true(a.save_now())
	_drop(a)
	var b := _scene()
	await wait_process_frames(2)
	var again: Ship = b.fleet.named(&"Ship2")
	assert_true(b.fleet.sleeping(again), "it loads asleep")
	assert_lt(b.fleet.place_of(again).minus(was).length(), 0.01)
	_drop(b)

## Review focus: a spacewalk tied to the second ship comes back tied to it.
func test_a_spacewalk_tied_to_the_second_ship_comes_back_tied_to_it():
	var a := _scene()
	await wait_process_frames(2)
	var second := _spawn_second(a)
	assert_true(a.board_nearest())
	(a.get_node("CameraDirector") as CameraDirector).stand_now()
	var you := _you(a)
	you.enter_suit(a.get_node("Outside"), Transform3D(Basis.IDENTITY, second.exterior.global_position + Vector3(0, 25, 0)),
		Vector3.ZERO, second.exterior)
	var lock: Airlock = second.airlocks.values()[0]
	you.beacon_source = lock.beacon
	you.home_source = lock.home
	assert_true(a.save_now())
	_drop(a)
	var b := _scene()
	await wait_process_frames(2)
	var again: Ship = b.fleet.named(&"Ship2")
	var back := _you(b)
	assert_eq(back.mode, Avatar.Mode.SUIT)
	assert_same(b.aboard, again)
	assert_same(back.hull, again.exterior)
	assert_same(back.beacon_source.get_object(), again.airlocks.values()[0])
	_drop(b)

func test_seated_at_a_station_comes_back_at_the_station():
	var a := _bridge_scene()
	await wait_process_frames(2)
	var station: Seat = a.aboard.seat_at(Vector3i(2, 0, -4))
	a.get_node("CameraDirector").sit_now(station)
	assert_true(a.save_now())
	_drop(a)
	var b := _bridge_scene()
	await wait_process_frames(2)
	var director: CameraDirector = b.get_node("CameraDirector")
	assert_true(director.is_seated)
	assert_eq(director.seat().cell, Vector3i(2, 0, -4))
	assert_false(director.piloting())
	assert_false(b.aboard.pilot.seated, "the controls stay with nobody after a load at a station")
	_drop(b)

func test_a_seat_that_is_gone_seats_you_at_the_helm():
	var a := _bridge_scene()
	await wait_process_frames(2)
	a.get_node("CameraDirector").sit_now(a.aboard.seat_at(Vector3i(2, 0, -4)))
	assert_true(a.save_now())
	_drop(a)
	var saved := JSON.parse_string(FileAccess.get_file_as_string(PATH)) as Dictionary
	saved["avatar"]["seat"] = SaveCodec.cell_key(Vector3i(9, 9, 9))
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(saved))
	f.close()
	var b := _bridge_scene()
	await wait_process_frames(2)
	var director: CameraDirector = b.get_node("CameraDirector")
	assert_same(director.seat(), b.aboard.seat)
	_drop(b)

## A saving scene aboard the bridge fixture: saving kept on, with a path of
## the test's own, though starter_ship names another ship. A resumed game
## builds its ship from the save, so the second scene is the bridge again.
func _bridge_scene() -> Node:
	var root: Node = load("res://scenes/flight_test.tscn").instantiate()
	root.starter_ship = "res://test/fixtures/bridge/bridge.json"
	root.keep_saving = true
	root.save_enabled = true
	root.save_path = PATH
	add_child(root)
	return root

func test_places_round_trip_and_a_save_before_phase_3_takes_nothing():
	var a := _scene()
	a.places.from_dict({"taken": {"oasis": ["crate_hut"]}})
	assert_true(a.save_now())
	_drop(a)

	var b := _scene()
	assert_true(b.places.is_taken(&"oasis", "crate_hut"), "taken stays taken through a save")
	assert_false(b.places.is_taken(&"oasis", "canister_path"))
	var saved := SaveGame._parse(PATH)
	assert_true(saved.has("places"), "the part is written")
	saved.erase("places")
	_drop(b)
	for suffix in [".bak", ".tmp"]:
		if FileAccess.file_exists(PATH + suffix):
			DirAccess.remove_absolute(PATH + suffix)
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(saved))
	f.close()

	var c := _scene()
	assert_eq(c.places.to_dict(), {"taken": {}}, "an older save takes nothing")
	_drop(c)
