extends GutTest

## WorldGravity, the one source (desert-world spec §5.1).

var sys: SystemRecipe
var b: SystemBody
var star: SystemBody

func before_all():
	sys = SystemRecipe.from_seed(1337)
	b = sys.planets()[0]
	star = sys.star

func _ringed_system() -> SystemRecipe:
	for s in range(1, 200):
		var r := SystemRecipe.from_seed(s)
		if r.planets().any(func(p: SystemBody) -> bool: return p.ring != null and p.ring.inner < p.well_radius):
			return r
	return null

func test_surface_pull_is_the_recipes():
	var g := WorldGravity.vector(sys, b.point.plus(Vector3.UP * b.radius))
	assert_almost_eq(g.length(), b.recipe.surface_gravity, 0.001)
	assert_almost_eq(g.normalized(), Vector3.DOWN, Vector3.ONE * 1e-5)

func test_inverse_square():
	var g := WorldGravity.vector(sys, b.point.plus(Vector3.RIGHT * b.radius * 1.5))
	assert_almost_eq(g.length(), b.recipe.surface_gravity / 2.25, 0.001)

func test_nothing_beyond_the_well_or_from_the_star():
	assert_eq(WorldGravity.vector(sys, b.point.plus(Vector3.UP * (b.well_radius + 1.0))), Vector3.ZERO)
	assert_eq(WorldGravity.vector(sys, star.point.plus(Vector3.UP * star.radius * 1.1)), Vector3.ZERO)

func test_under_ground_pulls_as_at_the_ground():
	var g := WorldGravity.vector(sys, b.point.plus(Vector3.UP * b.radius * 0.5))
	assert_almost_eq(g.length(), b.recipe.surface_gravity, 0.001)

func test_on_world_line_is_the_air_top():
	var top := b.recipe.air_top()
	assert_true(WorldGravity.on_world(sys, b.point.plus(Vector3.UP * (b.radius + top - 1.0))))
	assert_false(WorldGravity.on_world(sys, b.point.plus(Vector3.UP * (b.radius + top + 1.0))))

func test_a_ring_is_not_on_a_world():
	var rs := _ringed_system()
	assert_not_null(rs)
	var ringed: SystemBody = rs.planets().filter(func(p: SystemBody) -> bool: return p.ring != null and p.ring.inner < p.well_radius)[0]
	# The part of the ring that lies inside the well (it begins at 1.6-2.0 R).
	var mid := (ringed.ring.inner + minf(ringed.ring.outer, ringed.well_radius)) * 0.5
	var u := ringed.point.plus(ringed.ring.normal.cross(Vector3.RIGHT).normalized() * mid)
	assert_false(WorldGravity.on_world(rs, u))
	assert_gt(WorldGravity.vector(rs, u).length(), 0.0)

func test_instance_reads_engine_positions():
	var universe := Universe.new()
	add_child_autofree(universe)
	universe.origin = b.point
	var w := WorldGravity.new()
	w.setup(sys, universe, null)
	var p := Vector3.UP * (b.radius + 10.0)
	assert_eq(w.body_at(p), b)
	assert_true(w.on_world_at(p))
	assert_almost_eq(w.up_at(p), Vector3.UP, Vector3.ONE * 1e-5)
	assert_gt(w.at(p).length(), 0.0)
	assert_almost_eq(w.surface_gravity_at(p), b.recipe.surface_gravity, 0.0001)
	assert_almost_eq(w.altitude_at(p), 10.0, 0.01)
	var far := Vector3.UP * (b.well_radius + 1.0)
	assert_null(w.body_at(far))
	assert_eq(w.up_at(far), Vector3.ZERO)
	assert_eq(w.altitude_at(far), INF)
	assert_eq(w.surface_gravity_at(far), 0.0)

func test_body_at_is_null_in_the_stars_well():
	var universe := Universe.new()
	add_child_autofree(universe)
	universe.origin = star.point
	var w := WorldGravity.new()
	w.setup(sys, universe, null)
	assert_null(w.body_at(Vector3.UP * star.radius * 1.1))

func test_air_at_is_the_recipes_at_the_altitude():
	var was := b.recipe.atmosphere
	b.recipe.atmosphere = WorldRecipe.Atmosphere.THICK
	var universe := Universe.new()
	add_child_autofree(universe)
	universe.origin = b.point
	var w := WorldGravity.new()
	w.setup(sys, universe, null)
	var p := Vector3.UP * (b.radius + 1500.0)
	assert_almost_eq(w.air_at(p), b.recipe.air_at(w.altitude_at(p)), 1e-6)
	assert_gt(w.air_at(p), 0.0)
	assert_eq(w.air_at(Vector3.UP * (b.well_radius + 10.0)), 0.0)
	b.recipe.atmosphere = was   # the system is shared by the file's other tests

func _coast(air: float, from: float, to: float) -> float:
	var v := Vector3(from, 0, 0)
	var t := 0.0
	while v.length() >= to and t < 600.0:
		v += WorldGravity.drag(air, v) / 60.0
		t += 1.0 / 60.0
	return t

func test_thick_air_coasts_120_to_20_in_about_30_s():
	assert_between(_coast(1.0, 120.0, 20.0), 27.0, 33.0)

func test_thin_air_takes_about_three_times_as_long():
	var thin: float = WorldRecipe.AIR_GROUND[WorldRecipe.Atmosphere.THIN]
	assert_between(_coast(thin, 120.0, 20.0) / _coast(1.0, 120.0, 20.0), 2.5, 3.5)

func test_no_air_no_drag():
	assert_eq(WorldGravity.drag(0.0, Vector3(300, 0, 0)), Vector3.ZERO)

## A gravity not set up yet (or a test's stand-in) knows no world: no body, no
## air and no drag, rather than a crash in whatever asks every frame.
func test_a_gravity_with_no_universe_knows_no_world_and_no_air():
	var g := WorldGravity.new()
	assert_null(g.body_at(Vector3(1, 2, 3)))
	assert_eq(g.air_at(Vector3(1, 2, 3)), 0.0)
	assert_eq(g.drag_at(Vector3(1, 2, 3), Vector3(100, 0, 0)), Vector3.ZERO)

func test_full_thrust_settles_near_the_limit_in_thick_air():
	var v := 70.0
	for tick in 600:
		v += (100.0 - WorldGravity.hold(1.0, Vector3(0, 0, v), 70.0, 1.0 / 60.0).length()) / 60.0
	assert_between(v, 70.0, 70.0 * 1.15)

func test_no_hold_without_air_or_under_the_limit():
	assert_eq(WorldGravity.hold(0.0, Vector3(0, 0, 300), 70.0, 1.0 / 60.0), Vector3.ZERO)
	assert_eq(WorldGravity.hold(1.0, Vector3(0, 0, 60), 70.0, 1.0 / 60.0), Vector3.ZERO)

func test_the_hold_never_takes_more_than_the_excess_in_a_tick():   # Review Focus 3
	var dt := 1.0 / 60.0
	for speed in [80.0, 200.0, 600.0, 2000.0]:
		var a := WorldGravity.hold(1.0, Vector3(0, 0, -speed), 70.0, dt)
		assert_lte(a.length() * dt, speed - 70.0 + 1e-6)
		assert_gt(a.z, 0.0)   # against the motion, never with it

## drag_at itself, with air over the limit: the hold is in the sum, not only in
## hold() on its own (the wiring the settle test above does not reach).
func test_drag_at_adds_the_hold_past_the_limit_in_thick_air():
	var was := b.recipe.atmosphere
	b.recipe.atmosphere = WorldRecipe.Atmosphere.THICK
	var universe := Universe.new()
	add_child_autofree(universe)
	universe.origin = b.point
	var w := WorldGravity.new()
	w.setup(sys, universe, null)
	var p := Vector3.UP * (b.radius + 10.0)
	var v := Vector3(0, 0, -300.0)
	var dt := 1.0 / Engine.physics_ticks_per_second
	var air := b.recipe.air_at(w.altitude_at(p))
	var limit := FlightComputer.speed_limit(w.altitude_at(p), b.well_radius - b.radius)
	var held := WorldGravity.hold(air, v, limit, dt)
	assert_gt(held.length(), 0.0)
	assert_almost_eq(w.drag_at(p, v), WorldGravity.drag(air, v) + held, Vector3.ONE * 1e-4)
	b.recipe.atmosphere = was   # the system is shared by the file's other tests

## Far from every well there is no body: no hold, and no error (Task 18 fix I2).
func test_drag_at_far_from_every_well_is_nothing():
	var universe := Universe.new()
	add_child_autofree(universe)
	universe.origin = b.point
	var w := WorldGravity.new()
	w.setup(sys, universe, null)
	assert_eq(w.drag_at(Vector3.UP * (b.well_radius + 1000.0), Vector3(0, 0, -300.0)), Vector3.ZERO)

## A gravity that offers air but no body: with no body there is no air and no
## hold, so drag_at is nothing and never asks for the air (a second scan of the
## wells every tick, Task 18 review).
class NoBodyAir extends WorldGravity:
	var air_asked := 0
	func air_at(_p: Vector3) -> float:
		air_asked += 1
		return 0.5
	func body_at(_p: Vector3) -> SystemBody:
		return null

func test_drag_at_with_no_body_is_no_air_and_no_hold_and_one_scan():
	var g := NoBodyAir.new()
	var v := Vector3(0, 0, -300.0)
	assert_eq(g.drag_at(Vector3.ZERO, v), WorldGravity.drag(0.0, v))
	assert_eq(g.air_asked, 0, "the air is not scanned for when there is no body")

# --- the surface (the wadis land spec §7.3, Task 20) -----------------------------

## WADIS (1337's p3), its plan built once for these.
var _wadis_body: SystemBody

## A gravity over `body`'s world (WADIS if none), the universe centred on it so
## engine positions are the world's local ones.
func _gravity_on(body: SystemBody = null) -> WorldGravity:
	if body == null:
		if _wadis_body == null:
			_wadis_body = SystemRecipe.from_seed(1337).body(&"p3")
		body = _wadis_body
	var universe := Universe.new()
	add_child_autofree(universe)
	universe.origin = body.point
	var where := Whereabouts.new()
	add_child_autofree(where)
	where.setup(sys, universe)
	var w := WorldGravity.new()
	w.setup(sys, universe, where)
	return w

func _gravity_on_wadis() -> WorldGravity:
	return _gravity_on()

## `metres` over the water, over sea at least `deep` m deep.
func _over_sea(w: WorldGravity, metres: float, deep := 100.0) -> Vector3:
	var t := w.whereabouts.terrain_of(_wadis_body)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 20000:
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))
		if d.length() < 0.1 or d.length() > 1.0:
			continue
		d = d.normalized()
		if t.height_at(d) < t.sea_level - deep:
			return d * (t.radius + t.sea_level + metres)
	fail_test("no sea %.0f m deep found" % deep)
	return Vector3.UP * t.radius

func test_altitude_over_the_sea_is_to_the_water():
	var g := _gravity_on_wadis()
	var p := _over_sea(g, 30.0)
	assert_almost_eq(g.altitude_at(p), 30.0, 0.5)
	assert_gt(g.ground_altitude_at(p), 100.0, "the ground is the seabed, far under")

func test_the_air_over_the_sea_follows_the_water():
	var g := _gravity_on_wadis()
	var p := _over_sea(g, 30.0)
	assert_almost_eq(g.air_at(p), _wadis_body.recipe.air_at(30.0), 1e-3)

func test_over_land_and_on_worlds_with_no_sea_the_surface_is_the_ground():
	var g := _gravity_on(b)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for i in 30:
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1) + 2.0, rng.randf_range(-1, 1)).normalized()
		var p := d * (b.radius + 50.0 + 400.0 * i)
		assert_eq(g.altitude_at(p), g.ground_altitude_at(p), "no sea: to the bit")
		assert_ne(g.altitude_at(p), INF)
