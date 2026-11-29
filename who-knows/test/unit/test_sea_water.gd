extends GutTest

## On foot in the sea (the wadis land spec §7.3, Task 23): SeaWater tells the
## avatar how deep the water is under it, it wades through the shallows and
## treads water in the deep, and it can always walk back out. Items are not
## the water's: they lie on the seabed.

## A flat sea over flat ground: the water's surface at y = `surface_y`, the
## ground (a slab the test makes) at y = 0, a pull straight down.
class SeaGravity extends WorldGravity:
	var surface_y := 1.0
	func at(_p: Vector3) -> Vector3:
		return Vector3(0, -9.8, 0)
	func up_at(_p: Vector3) -> Vector3:
		return Vector3.UP
	func on_world_at(_p: Vector3) -> bool:
		return true
	func air_at(_p: Vector3) -> float:
		return 0.0
	## A body with no recipe: drag_at takes the air_at above for its drag.
	func body_at(_p: Vector3) -> SystemBody:
		return SystemBody.new()
	func solid_altitude_at(p: Vector3) -> float:
		return p.y
	func altitude_at(p: Vector3) -> float:
		return p.y - surface_y
	func ground_altitude_at(p: Vector3) -> float:
		return p.y
	func sea_at(p: Vector3) -> Vector2:
		return Vector2(maxf(surface_y, 0.0), p.y - surface_y)

var _world: Node3D
var _avatar: Avatar
var _gravity: SeaGravity
var _sea: SeaWater

## A world with ground whose top is y = 0, a sea over it `depth` m deep, and an
## avatar standing on the ground with the SeaWater running.
func _avatar_at_depth(depth: float, holding := &"") -> Avatar:
	_world = Node3D.new()
	add_child_autofree(_world)
	var body := StaticBody3D.new()
	body.collision_layer = BodyProxy.LAYER
	var box := BoxShape3D.new()
	box.size = Vector3(80, 1, 80)
	var shape := CollisionShape3D.new()
	shape.shape = box
	body.add_child(shape)
	_world.add_child(body)
	body.global_position = Vector3(0, -0.5, 0)
	_avatar = load("res://scenes/avatar.tscn").instantiate()
	_world.add_child(_avatar)
	var aboard := Node3D.new()
	aboard.name = "AboardItems"
	_world.add_child(aboard)
	_avatar.grasp.world_root = aboard
	_gravity = SeaGravity.new()
	_gravity.surface_y = depth
	_avatar.gravity = _gravity
	_avatar.enter_field(_world, Transform3D(Basis.IDENTITY, Vector3(0, 0.02, 0)), Vector3.ZERO, null)
	if holding != &"":
		var held := Item.new()
		held.setup(ItemCatalog.load_from_dir().get_def(holding))
		_world.add_child(held)
		held.global_position = _avatar.global_position + Vector3(0, 1.0, -1.0)
		held.set_space(true)
		held.set_loose()
		assert_true(_avatar.grasp.take(held), "hands work on the ground")
	_sea = SeaWater.new()
	_world.add_child(_sea)
	_sea.setup(_avatar, _gravity)
	return _avatar

func _tick(frames := 5) -> void:
	await wait_physics_frames(frames)

func _feet_under_surface(a: Avatar) -> float:
	return _gravity.surface_y - a.global_position.y

func test_wading_in_the_shallows_slows_you():
	var a := _avatar_at_depth(0.8)
	await _tick()
	assert_almost_eq(a.wade_depth, 0.8, 0.05)
	assert_false(a.treading)

func test_out_of_the_water_you_are_dry():
	var a := _avatar_at_depth(0.8)
	await _tick()
	_gravity.surface_y = -1.0   # the sea is gone: ground over the surface
	await _tick()
	assert_eq(a.wade_depth, 0.0)
	assert_false(a.treading)

func test_deep_water_holds_you_at_chest_depth():
	var a := _avatar_at_depth(6.0)
	await _tick(240)
	assert_true(a.treading)
	assert_almost_eq(_feet_under_surface(a), Avatar.TREAD_DEPTH, 0.1)

func test_treading_moves_at_wading_pace_and_cannot_jump():
	var a := _avatar_at_depth(6.0)
	await _tick(240)
	var held := a.global_position.y
	a._jump_wanted = true
	await _tick(30)
	assert_almost_eq(a.global_position.y, held, 0.1, "no jump")
	assert_almost_eq(Avatar.wade_factor(a.wade_depth), Avatar.wade_factor(Avatar.WADE_DEEP), 1e-6)

func test_you_can_walk_back_out_of_the_deep():
	var a := _avatar_at_depth(6.0)
	await _tick(240)
	assert_true(a.treading)
	_gravity.surface_y = 0.6   # the seabed has risen under you
	await _tick(60)
	assert_false(a.treading)
	assert_almost_eq(a.wade_depth, 0.6, 0.05)
	assert_lt(a.global_position.y, 0.3, "standing on the ground again")

func test_you_cannot_drop_things_while_treading():
	var a := _avatar_at_depth(6.0, &"crate")
	await _tick(10)
	assert_true(a.treading)
	a.grasp.drop()
	assert_not_null(a.grasp.item)

func test_you_cannot_throw_things_while_treading():
	var a := _avatar_at_depth(6.0, &"crate")
	await _tick(10)
	assert_true(a.treading)
	a.grasp.throw(1.0)
	assert_not_null(a.grasp.item)

func test_you_can_drop_things_in_the_shallows():
	var a := _avatar_at_depth(0.8, &"crate")
	await _tick(10)
	a.grasp.drop()
	assert_null(a.grasp.item)

## Review Focus 4: a suit saved in deep water and restored there (enter_field at
## its saved point, as the flight scene does) treads at once.
func test_a_suit_restored_in_deep_water_treads():
	var a := _avatar_at_depth(30.0)
	a.enter_field(_world, Transform3D(Basis.IDENTITY, Vector3(0, 17.0, 0)), Vector3.ZERO, null)
	await _tick(240)
	assert_true(a.treading)
	assert_almost_eq(_feet_under_surface(a), Avatar.TREAD_DEPTH, 0.1, "held at chest depth, not sunk")

## The pool and the sea: the deeper wins, and neither undoes the other.
func test_the_deeper_of_the_pool_and_the_sea_wins():
	var a := _avatar_at_depth(0.6)
	var pool := PoolWater.make(Vector2.ZERO, 15.0, 1.0, func(_x_z: Vector2) -> float: return 0.0)
	_world.add_child(pool)
	await _tick(10)
	assert_almost_eq(a.wade_depth, 1.0, 0.01, "the pool is deeper")
	pool.queue_free()
	await _tick(3)
	assert_almost_eq(a.wade_depth, 0.6, 0.05, "the sea is all that is left")

## Review Focus 5: an item let go in the shallows lies on the seabed: the
## water is not on its layers.
func test_an_item_dropped_in_the_shallows_lies_on_the_seabed():
	_avatar_at_depth(0.6)
	var catalog := ItemCatalog.load_from_dir()
	var universe := Universe.new()
	add_child_autofree(universe)
	universe.set_physics_process(false)
	var field := StrayField.new()
	add_child_autofree(field)
	field.set_physics_process(false)
	field.setup(universe, catalog)
	field.gravity = _gravity
	var item := Item.new()
	item.setup(catalog.get_def(&"mug"))
	item.set_space(true)
	item.set_loose()
	_world.add_child(item)
	item.global_position = Vector3(2, 0.5, 0)   # in the water, 0.1 m under its surface
	field.adopt(item)
	for i in int((StrayField.REST_TIME + 1.5) * 60.0):
		field.pull(1.0 / 60.0)
		await wait_physics_frames(1)
	assert_true(item.freeze, "lying still")
	assert_almost_eq(_gravity.ground_altitude_at(item.global_position), 0.0, 0.3,
		"on the seabed, not floating at the surface 0.6 m up")

# --- the real world ---------------------------------------------------------

var _wadis_body: SystemBody

func _wadis() -> SystemBody:
	if _wadis_body == null:
		_wadis_body = SystemRecipe.from_seed(1337).body(&"p3")
	return _wadis_body

## A direction on WADIS whose seabed is between `low` and `high` m under the sea.
func _sea_dir(t: WorldTerrain, low: float, high: float) -> Vector3:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 40000:
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))
		if d.length() < 0.1 or d.length() > 1.0:
			continue
		d = d.normalized()
		var depth := t.sea_level - t.height_at(d)
		if depth >= low and depth <= high:
			return d
	fail_test("no sea %.1f to %.1f m deep found" % [low, high])
	return Vector3.UP

func _real_gravity() -> WorldGravity:
	var sys := SystemRecipe.from_seed(1337)
	var universe := Universe.new()
	add_child_autofree(universe)
	universe.origin = _wadis().point
	var where := Whereabouts.new()
	add_child_autofree(where)
	where.setup(sys, universe)
	var g := WorldGravity.new()
	g.setup(sys, universe, where)
	return g

func test_sea_at_reads_the_water_over_the_ground_and_the_surface_under_you():
	var g := _real_gravity()
	var t := g.whereabouts.terrain_of(_wadis())
	var d := _sea_dir(t, 5.0, 30.0)
	var depth := t.sea_level - t.height_at(d)
	var p := d * (t.radius + t.sea_level - 1.3)   # engine axes are the world's here
	var sea := g.sea_at(p)
	assert_almost_eq(sea.x, depth, 0.01, "the water over the ground")
	assert_almost_eq(sea.y, -1.3, 0.01, "1.3 m under the surface")

func test_sea_at_is_dry_where_there_is_no_sea():
	var sys := SystemRecipe.from_seed(1337)
	var universe := Universe.new()
	add_child_autofree(universe)
	var b := sys.planets()[0]
	universe.origin = b.point
	var where := Whereabouts.new()
	add_child_autofree(where)
	where.setup(sys, universe)
	var g := WorldGravity.new()
	g.setup(sys, universe, where)
	assert_eq(g.sea_at(Vector3.UP * (b.radius + 10.0)).x, 0.0)
	assert_eq(g.sea_at(Vector3.UP * (b.radius * 100.0)).x, 0.0, "off the world")

func test_dry_enough_is_no_water_over_the_knee():
	var t := WorldTerrain.new(_wadis().recipe)
	assert_eq(WorldTerrain.KNEE, 0.5)
	assert_false(t.dry_enough(_sea_dir(t, 1.0, 30.0)), "a metre of water is over the knee")
	assert_true(t.dry_enough(_sea_dir(t, 0.0, 0.3)), "ankle deep is not")
	var dry := Vector3.UP
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 2000:
		var c := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
		if t.height_at(c) > t.sea_level + 5.0:
			dry = c
			break
	assert_true(t.dry_enough(dry), "land")
	var plain := WorldTerrain.new(SystemRecipe.from_seed(1337).planets()[0].recipe)
	assert_true(plain.dry_enough(Vector3.UP), "a world with no sea")

## Review Focus 4: a suit restored under ground that has since risen (a range
## where the save had open ground) is lifted out of it.
func test_a_suit_restored_under_new_ground_is_lifted_out():
	var universe := Universe.new()
	add_child_autofree(universe)
	var p := _wadis()
	var s := WorldSurface.new()
	s.setup(p, universe)
	add_child_autofree(s)
	s.build_roots()
	var rng := RandomNumberGenerator.new()
	rng.seed = 17
	var d := Vector3.UP
	for i in 40000:
		var c := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))
		if c.length() < 0.1 or c.length() > 1.0:
			continue
		c = c.normalized()
		if s.terrain.height_at(c) > s.terrain.sea_level + 40.0:
			d = c
			break
	assert_gt(s.terrain.height_at(d), s.terrain.sea_level + 40.0, "found high ground")
	var under := p.point.plus(d * (p.radius + s.terrain.height_at(d) - 20.0))
	universe.origin = under
	var outside := Node3D.new()
	add_child_autofree(outside)
	var a: Avatar = load("res://scenes/avatar.tscn").instantiate()
	add_child_autofree(a)
	a.enter_field(outside, Transform3D(Basis.IDENTITY, universe.to_engine(under)), Vector3.ZERO, null)
	WorldSurface.warn_on_floor = false
	s.update(under)
	WorldSurface.warn_on_floor = true
	var local := universe.to_universe(a.global_position).minus(p.point)
	assert_gte(s.terrain.altitude_of(local), -WorldSurface.FLOOR_SLACK, "lifted out of the ground")
	s.finish()
