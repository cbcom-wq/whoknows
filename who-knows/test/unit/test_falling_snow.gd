extends GutTest

## Falling snow (snow moon plan, Task 14): small pale flakes round the eye on
## Kindl in thick air and low; a member of the exterior space that never holds
## the floating origin back.

var _root: Node
var _ship: Ship
var _universe: Universe
var _snow: FallingSnow

func before_each():
	_root = load("res://scenes/flight_test.tscn").instantiate()
	add_child_autofree(_root)
	_ship = _root.get_node("Ship")
	_universe = _root.get_node("Universe")
	_snow = _root.star_system.snow
	await wait_physics_frames(3)

func _body(id: StringName) -> SystemBody:
	return (_root.system as SystemRecipe).body(id)

func _where() -> Whereabouts:
	return _root.star_system.whereabouts

## Hops to world `id` and holds the hull still and upright `clearance` m over
## its ground (past the hull's own stance), frozen. Returns the ground's up.
func _set_down(id: StringName, clearance := 2.0) -> Vector3:
	var planet := _body(id)
	_root.hop_index = (_root.system as SystemRecipe).bodies.find(planet) - 1
	assert_true(_root.hop(1))
	await wait_physics_frames(2)
	var centre := _universe.to_engine(planet.point)
	var out := (_ship.exterior.global_position - centre).normalized()
	var terrain := _where().terrain_of(planet)
	var ground := planet.radius + terrain.height_at(out)
	var along := out.cross(Vector3.UP if absf(out.y) < 0.9 else Vector3.RIGHT).normalized()
	var hull := _ship.exterior
	hull.linear_velocity = Vector3.ZERO
	hull.angular_velocity = Vector3.ZERO
	hull.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	hull.freeze = true
	hull.global_transform = Transform3D(Basis(along, out, along.cross(out).normalized()),
		centre + out * (ground + _ship.stance_depth() + clearance))
	var p := hull.global_position
	_universe.shift(Vector3(snappedf(p.x, Universe.STEP), snappedf(p.y, Universe.STEP), snappedf(p.z, Universe.STEP)))
	_root.star_system.place_all()
	_where().look()
	await wait_physics_frames(2)
	return out

func test_strength():
	assert_eq(FallingSnow.strength(0.2, 0.0), 0.0, "never in air under SNOW_AIR")
	assert_eq(FallingSnow.strength(1.0, 10.0), 1.0, "full at 10 m")
	assert_eq(FallingSnow.strength(1.0, FallingSnow.FALL_LOW), 1.0)
	assert_almost_eq(FallingSnow.strength(1.0, 45.0), 0.5, 0.001, "half-way between 30 and 60")
	assert_eq(FallingSnow.strength(1.0, FallingSnow.FALL_TOP), 0.0, "off at 60")
	assert_eq(FallingSnow.strength(1.0, INF), 0.0)

func test_off_in_space_and_on_wadis():
	assert_null(_where().well())
	await wait_physics_frames(1)
	assert_false(_snow.emitting, "no snow in space")
	var p3 := _body(&"p3")
	assert_ne(p3.recipe.archetype, WorldRecipe.Archetype.SNOW)
	await _set_down(&"p3")
	assert_eq(_where().well(), p3)
	assert_lt(_where().altitude(), FallingSnow.FALL_LOW)
	assert_false(_snow.emitting, "no snow on WADIS")
	assert_eq(_snow.amount_ratio, 0.0)

func test_on_at_kindl_s_ground():
	var kindl := _body(&"p3.m1")
	assert_eq(kindl.recipe.archetype, WorldRecipe.Archetype.SNOW)
	await _set_down(&"p3.m1")
	assert_eq(_where().well(), kindl)
	assert_gt(_where().air(), FallingSnow.SNOW_AIR, "Kindl has air")
	assert_true(_snow.emitting, "snow at Kindl's ground")
	assert_almost_eq(_snow.amount_ratio, 1.0, 0.005)
	var up := _where().up()
	var m := _snow.process_material as ParticleProcessMaterial
	var down := _snow.global_basis.inverse() * -up
	assert_gt(m.direction.normalized().dot(down), 0.7, "falling, leaning on the wind")
	var focus := _snow.to_local(_universe.focus.global_position)
	assert_eq(m.emission_box_extents, FallingSnow.FALL_BOX * 0.5)
	assert_true(_snow.visibility_aabb.has_point(m.emission_shape_offset))
	# The box stands on the local up: its Y axis is the up, and along it the box
	# runs from FALL_UNDER under the eye to FALL_BOX.y - FALL_UNDER over it.
	assert_gt(_snow.global_basis.y.normalized().dot(up), 0.9999, "the node stands to the up")
	var half := FallingSnow.FALL_BOX * 0.5
	var axes := [_snow.global_basis.x.normalized(), _snow.global_basis.y.normalized(), _snow.global_basis.z.normalized()]
	var centre := _snow.to_global(m.emission_shape_offset)
	var reach := 0.0
	for i in 3:
		reach += absf((axes[i] as Vector3).dot(up)) * half[i]
	var from_eye := (centre - _universe.focus.global_position).dot(up)
	assert_almost_eq(from_eye - reach, -FallingSnow.FALL_UNDER, 0.05, "the box starts 1 m under the eye")
	assert_almost_eq(from_eye + reach, FallingSnow.FALL_BOX.y - FallingSnow.FALL_UNDER, 0.05, "and runs 19 m over it")
	assert_gt(from_eye - reach, -2.0, "no part of it lies more than 2 m below the eye")

func test_off_in_thin_air_and_high_up():
	await _set_down(&"p3.m1")
	assert_true(_snow.emitting)
	var up := _where().up()
	_ship.exterior.global_position += up * (FallingSnow.FALL_TOP + 5.0 - _where().altitude())
	await wait_physics_frames(1)
	assert_false(_snow.emitting, "no snow %.0f m up" % _where().altitude())
	assert_eq(_snow.amount_ratio, 0.0)

func test_none_blows_under_a_roof():
	assert_true(_snow.sheltered.is_valid(), "the flight scene says where a roof is")
	await _set_down(&"p3.m1")
	assert_true(_snow.emitting)
	_snow.sheltered = func() -> bool: return true
	await wait_physics_frames(2)
	assert_false(_snow.emitting, "indoors: no snow")
	assert_eq(_snow.amount_ratio, 0.0)
	_snow.sheltered = func() -> bool: return false
	await wait_physics_frames(2)
	assert_true(_snow.emitting, "out again: it falls")

func test_layer_group_and_origin():
	assert_eq(_snow.layers, 1)
	assert_eq(FallingSnow.LAYER, BlowingSand.LAYER)
	assert_true(_snow.local_coords)
	assert_true(_snow.is_in_group(Universe.EXTERIOR_SPACE))
	assert_false(_snow.is_in_group(Universe.HOLDS_SHIFT))
	await _set_down(&"p3.m1")
	await wait_until(func() -> bool: return not _universe.is_held(), 3.0)
	assert_false(_universe.is_held(), "nothing holds the origin with the snow falling")
	var at := _snow.global_position
	var place := _universe.to_universe(at)
	var delta := Vector3(2000.0, 0.0, -1000.0)
	_universe.shift(delta)
	assert_almost_eq(_snow.global_position + delta, at, Vector3.ONE * 0.01)
	assert_almost_eq(_universe.to_universe(_snow.global_position).minus(place).length(), 0.0, 0.01)

func test_colour_is_the_snow_palette_s_flake():
	var flake: Color = SpacePalette.WORLDS[SpacePalette.SNOW_PALETTE][&"flake"]
	var look := (_snow.draw_pass_1 as QuadMesh).material as StandardMaterial3D
	assert_not_null(look)
	assert_true(Color(look.albedo_color.r, look.albedo_color.g, look.albedo_color.b).is_equal_approx(
		Color(flake.r, flake.g, flake.b)))
	assert_eq(look.shading_mode, BaseMaterial3D.SHADING_MODE_UNSHADED)
	assert_eq(_snow.amount, FallingSnow.FALL_AMOUNT)

## The departure from the brief, pinned: flakes are specks, never squares, and
## fade out close to the eye.
func test_flakes_are_small_soft_specks_faded_near_the_eye():
	assert_eq(FallingSnow.FALL_SIZE, Vector2(0.04, 0.065))
	assert_eq(FallingSnow.FADE_GONE, 2.0)
	assert_eq(FallingSnow.FADE_WHOLE, 7.0)
	var m := _snow.process_material as ParticleProcessMaterial
	assert_eq(m.scale_min, FallingSnow.FALL_SIZE.x)
	assert_eq(m.scale_max, FallingSnow.FALL_SIZE.y)
	var mesh := _snow.draw_pass_1 as QuadMesh
	assert_eq(mesh.size, Vector2.ONE)
	var look := mesh.material as StandardMaterial3D
	assert_eq(look.distance_fade_min_distance, FallingSnow.FADE_GONE)
	assert_eq(look.distance_fade_max_distance, FallingSnow.FADE_WHOLE)
	assert_not_null(look.albedo_texture, "a round soft speck, not a hard square")
	assert_eq(_snow.preprocess, FallingSnow.FALL_LIFE, "the box is full at once")

## Near a wind pole the flakes still fall, straight down: only the lean fades.
func test_flakes_fall_straight_at_the_wind_poles():
	var kindl := _body(&"p3.m1")
	await _set_down(&"p3.m1")
	var terrain := _where().terrain_of(kindl)
	var m := _snow.process_material as ParticleProcessMaterial
	var lean := m.direction.normalized().dot(_snow.global_basis.inverse() * -_where().up())
	assert_lt(lean, 0.9999, "leaning on the wind in the open")
	var axis := terrain.wind_axis
	var across := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
	var out := (axis * 0.98 + across * sqrt(1.0 - 0.98 * 0.98)).normalized()
	var centre := _universe.to_engine(kindl.point)
	var ground := kindl.radius + terrain.height_at(out)
	var along := out.cross(Vector3.UP if absf(out.y) < 0.9 else Vector3.RIGHT).normalized()
	_ship.exterior.global_transform = Transform3D(Basis(along, out, along.cross(out).normalized()),
		centre + out * (ground + _ship.stance_depth() + 2.0))
	var p := _ship.exterior.global_position
	_universe.shift(Vector3(snappedf(p.x, Universe.STEP), snappedf(p.y, Universe.STEP), snappedf(p.z, Universe.STEP)))
	_root.star_system.place_all()
	_where().look()
	await wait_physics_frames(2)
	assert_true(_snow.emitting, "it still falls at the pole")
	var straight := m.direction.normalized().dot(_snow.global_basis.inverse() * -_where().up())
	assert_almost_eq(straight, 1.0, 0.001, "straight down")