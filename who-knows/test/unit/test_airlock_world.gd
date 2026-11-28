extends GutTest

## The airlock on a world (docs/superpowers/specs/2026-11-03-desert-world-design.md):
## the room panel will not open onto ground until the ship is down.

const DT := 1.0 / 60.0

class OnWorld extends WorldGravity:
	func on_world_at(_p: Vector3) -> bool:
		return true
	func at(_p: Vector3) -> Vector3:
		return Vector3.ZERO
	func up_at(_p: Vector3) -> Vector3:
		return Vector3.UP
	func altitude_at(_p: Vector3) -> float:
		return INF

var _root: Node
var _ship: Ship
var _airlock: Airlock
var _avatar: Avatar

func test_warp_beats_everything():
	assert_eq(Airlock.refusal_order(true, "Not landed", true), "Not during a warp")

func test_world_refusal_beats_charge():
	assert_eq(Airlock.refusal_order(false, "Uneven ground · tilt 31°", true), "Uneven ground · tilt 31°")

func test_open_space_still_asks_for_charge():
	assert_eq(Airlock.refusal_order(false, "", true), "Charge suit first")

func test_nothing_to_refuse():
	assert_eq(Airlock.refusal_order(false, "", false), "")

func test_base_never_refuses_for_ground():
	var home := GridHome.new()
	assert_eq(home.outside_refusal(), "")
	assert_false(home.on_world())
	home.free()

# --- in the real scene -------------------------------------------------------

## The flight scene with `starter` (a library ship's id; the starter itself by
## default) as the ship you are aboard, you in its airlock room, the inner
## hatch open, on a world but not landed. Every library ship has one airlock.
func _build(starter := "") -> void:
	_root = load("res://scenes/flight_test.tscn").instantiate()
	if starter != "":
		_root.starter_ship = starter
	add_child_autofree(_root)
	_ship = _root.get_node("Ship")
	_airlock = _ship.airlocks.values()[0]
	_avatar = _root.get_node("Ship/Interior/Avatar")
	_avatar.suit_cell.charge = 0.0
	_airlock.set_physics_process(false)
	_ship.flight_computer.gravity = OnWorld.new()
	_airlock.room.corridor_panel.interact(null)
	_step(AirlockCycle.OPEN_TIME + 0.1)
	_avatar.position = _airlock.room.room_frame.origin
	_step(DT)

func _step(seconds: float) -> void:
	for i in int(round(seconds / DT)):
		_airlock.tick(DT)

func test_flying_over_a_world_refuses():
	_build()
	assert_true(_ship.on_world())
	assert_eq(_airlock.prompt(&"room"), "Not landed")
	assert_eq(_airlock.room.room_panel.readout_text(), "PRESSURE 101 kPa\nNOT LANDED")
	_airlock.room.room_panel.interact(null)
	_step(5.0)
	assert_eq(_airlock.cycle.stage, AirlockCycle.Stage.IDLE)
	assert_eq(_airlock.room.outer_hatch.open_amount, 0.0)

func test_landed_on_a_world_needs_no_charge():
	_build()
	_ship.landing.restore_landed()
	_step(DT)
	assert_eq(_airlock.world_refusal(), "")
	assert_false(_airlock.must_charge())
	assert_eq(_airlock.prompt(&"room"), _airlock.cycle.prompt(&"room"))
	assert_eq(_airlock.prompt(&"room"), "Depressurize")

func test_a_rock_outside_the_hatch_blocks_it():
	_build()
	_ship.landing.restore_landed()
	var body := StaticBody3D.new()
	body.collision_layer = BodyProxy.LAYER
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3.ONE
	shape.shape = box
	body.add_child(shape)
	_root.add_child(body)
	var hatch := _airlock.alcove.outer_hatch.global_transform
	body.global_position = hatch * Vector3(0, InteriorProps.HATCH_HEIGHT * 0.5, -1.5)
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_eq(_airlock.world_refusal(), "Hatch blocked")
	assert_eq(_airlock.prompt(&"room"), "Hatch blocked")

## A wide slab whose top is level with the keel (the hatch floor is 0.05 above
## it), running out under the hatch: the ship is landed on flat ground.
func _flat_ground() -> Transform3D:
	var hatch := _airlock.alcove.outer_hatch.global_transform
	var top := hatch.origin.y - 0.05
	var body := StaticBody3D.new()
	body.collision_layer = BodyProxy.LAYER
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40, 1, 40)
	shape.shape = box
	body.add_child(shape)
	_root.add_child(body)
	body.global_position = Vector3(hatch.origin.x, top - 0.5, hatch.origin.z)
	return hatch

func test_flat_ground_does_not_block():
	_build()
	_ship.landing.restore_landed()
	_flat_ground()
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_eq(_airlock.world_refusal(), "")

func test_a_step_you_can_climb_does_not_block():
	_build()
	_ship.landing.restore_landed()
	var hatch := _flat_ground()
	var bump := StaticBody3D.new()
	bump.collision_layer = BodyProxy.LAYER
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2, 0.3, 2)
	shape.shape = box
	bump.add_child(shape)
	_root.add_child(bump)
	bump.global_position = hatch * Vector3(0, -0.05 + 0.15, -1.5)
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_eq(_airlock.world_refusal(), "")

## Final review I4 (Ruling 15): an outer hatch with neither a step nor a ramp
## refuses the step out on a world -- out there you could never climb back in.
## Every library ship has its ramp now (the Warden since its forward retros
## moved, 4f27cde), so a hull block goes back where the Warden's RCS block was,
## in its ramp's path: its sill 5 m over the ground its legs stand on (its
## belly turrets' domes clear by 0.1 m), and no ramp through the hull.
func test_a_landed_warden_with_its_ramp_s_path_blocked_refuses_the_step_out_onto_a_drop():
	_build("warden")
	var block := BlockInstance.new()
	block.block_id = &"hull"
	_ship.grid.set_block(Vector3i(-4, -1, 2), block)
	_step(DT)
	_ship.landing.restore_landed()
	_step(DT)
	assert_null(_airlock.alcove.ramp, "no ramp is built through the hull")
	assert_eq(_airlock.world_refusal(), "No ramp · 5 m drop")
	assert_eq(_airlock.prompt(&"room"), "No ramp · 5 m drop")
	assert_eq(_airlock.room.room_panel.readout_text(), "PRESSURE 101 kPa\nNO RAMP · 5 M DROP")
	_airlock.room.room_panel.interact(null)
	_step(5.0)
	assert_eq(_airlock.cycle.stage, AirlockCycle.Stage.IDLE)
	assert_eq(_airlock.room.outer_hatch.open_amount, 0.0, "the outer hatch stays shut")

## ...after the ship's own word: flying, it is "Not landed" first.
func test_a_flying_warden_says_not_landed_first():
	_build("warden")
	assert_eq(_airlock.world_refusal(), "Not landed")

## No stepping out over deep water (the wadis land spec §7.3, Task 23): the sea
## under the outer hatch deeper than you can stand in (Avatar.TREAD_DEPTH)
## refuses the step out, and shallows do not.
class OverSea extends OnWorld:
	var depth := 0.0
	func sea_at(_p: Vector3) -> Vector2:
		return Vector2(depth, -1.0)

func test_the_hatch_over_deep_water_refuses_the_step_out():
	_build()
	var sea := OverSea.new()
	sea.depth = Avatar.TREAD_DEPTH + 0.5
	_ship.flight_computer.gravity = sea
	_ship.landing.restore_landed()
	_step(DT)
	assert_eq(_airlock.world_refusal(), "Over deep water")
	assert_eq(_airlock.prompt(&"room"), "Over deep water")
	assert_eq(_airlock.room.room_panel.readout_text(), "PRESSURE 101 kPa\nOVER DEEP WATER")
	_airlock.room.room_panel.interact(null)
	_step(5.0)
	assert_eq(_airlock.cycle.stage, AirlockCycle.Stage.IDLE)
	assert_eq(_airlock.room.outer_hatch.open_amount, 0.0, "the outer hatch stays shut")

func test_the_hatch_over_wading_water_lets_you_out():
	_build()
	var sea := OverSea.new()
	sea.depth = Avatar.TREAD_DEPTH - 0.3
	_ship.flight_computer.gravity = sea
	_ship.landing.restore_landed()
	_step(DT)
	assert_eq(_airlock.world_refusal(), "")
	assert_eq(_airlock.prompt(&"room"), "Depressurize")

## ...and it refuses nothing off a world.
func test_the_warden_lets_you_out_in_open_space():
	_build("warden")
	_ship.flight_computer.gravity = null
	_avatar.suit_cell.charge = SuitCell.CAPACITY
	assert_eq(_airlock.world_refusal(), "")
	assert_eq(_airlock.prompt(&"room"), "Depressurize")

## ...and the starter, whose ramp comes down, still lets you out.
func test_a_landed_starter_still_lets_you_out():
	_build()
	_ship.landing.restore_landed()
	_step(DT)
	assert_not_null(_airlock.alcove.ramp, "the starter has a ramp")
	assert_eq(_airlock.world_refusal(), "")
	assert_eq(_airlock.prompt(&"room"), "Depressurize")

func test_open_space_costs_no_query_and_still_asks_for_charge():
	_build()
	_ship.flight_computer.gravity = null
	assert_false(_ship.on_world())
	assert_eq(_airlock.world_refusal(), "")
	assert_eq(_airlock.prompt(&"room"), "Charge suit first")
