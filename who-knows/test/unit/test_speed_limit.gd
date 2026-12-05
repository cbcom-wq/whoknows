extends GutTest

## The speed limit rises with altitude inside a well (the world scale spec
## §6): 120 m/s high up, 1 m/s more for every 40 m up, at most 1,500,
## easing back to 120 over the top tenth of the well. Near the surface it is
## stricter (WADIS land spec §8.5): 70 m/s up to 50 m, blending to that curve
## by 1,000 m.

const FC := preload("res://src/flight/flight_computer.gd")

func test_the_limit_is_70_near_the_surface():
	assert_eq(FC.speed_limit(0.0, 50000.0), 70.0)
	assert_eq(FC.speed_limit(50.0, 50000.0), 70.0)
	assert_almost_eq(FC.speed_limit(1000.0, 50000.0), 145.0, 0.01)
	assert_almost_eq(FC.speed_limit(4000.0, 50000.0), 220.0, 0.01)   # today's above

func test_the_limit_never_falls_as_you_climb():
	var last := 0.0
	for a in range(0, 5000, 5):
		var l := FC.speed_limit(float(a), 50000.0)
		assert_gte(l, last - 1e-9)
		last = l

func test_the_limit_climbs_with_altitude():
	assert_almost_eq(FC.speed_limit(4000.0, 60000.0), 220.0, 1e-6)
	assert_almost_eq(FC.speed_limit(40000.0, 60000.0), 1120.0, 1e-6)
	assert_almost_eq(FC.speed_limit(54000.0, 60000.0), 1470.0, 1e-6, "the peak, just below the easing")

func test_it_eases_back_over_the_top_tenth_of_the_well():
	assert_almost_eq(FC.speed_limit(57000.0, 60000.0), lerpf(120.0, 1500.0, 0.5), 1e-6, "capped, then half eased")
	assert_almost_eq(FC.speed_limit(60000.0, 60000.0), 120.0, 1e-6)
	assert_almost_eq(FC.speed_limit(14250.0, 15000.0), lerpf(120.0, 120.0 + 14250.0 / 40.0, 0.5), 1e-6)

func test_the_limit_at_or_below_the_ground_is_the_low_limit():
	assert_almost_eq(FC.speed_limit(-3.0, 60000.0), 70.0, 1e-6, "under the ground, the low limit (§8.5)")
	assert_almost_eq(FC.speed_limit(0.0, 60000.0), 70.0, 1e-6)

func test_outside_a_well_the_limit_is_the_cruise_ceiling():
	assert_almost_eq(FC.speed_limit(INF, 60000.0), 120.0, 1e-6)
	assert_almost_eq(FC.speed_limit(100.0, 0.0), 120.0, 1e-6)

# --- where you are ----------------------------------------------------------------

var _universe: Universe
var _where: Whereabouts
var _focus: Node3D
var _system: SystemRecipe

func _place(u: UniversePoint) -> void:
	_universe.origin = u
	_focus.global_position = Vector3.ZERO

func _setup_where() -> void:
	_system = SystemRecipe.from_seed(1337)
	_universe = Universe.new()
	add_child_autofree(_universe)
	_focus = Node3D.new()
	add_child_autofree(_focus)
	_universe.set_focus(_focus)
	_where = Whereabouts.new()
	add_child_autofree(_where)
	_where.setup(_system, _universe)

func test_the_well_you_are_in_and_your_height_over_its_ground():
	_setup_where()
	var p := _system.planets()[0]
	var t := _where.terrain_of(p)
	_place(p.point.plus(Vector3.UP * (p.radius + t.height_at(Vector3.UP) + 4000.0)))
	assert_eq(_where.well(), p)
	assert_almost_eq(_where.altitude(), 4000.0, 0.1)
	_place(p.point.plus(Vector3.UP * (p.well_radius + 100.0)))
	assert_null(_where.well())
	assert_eq(_where.altitude(), INF)

## A hull and its flight computer 4,000 m over the first planet's ground,
## flying at `speed` m/s down the nose. Fills `_hull` and `_fc`.
var _hull: RigidBody3D
var _fc: FlightComputer

func _fly_over_a_planet(speed: float) -> void:
	_setup_where()
	var p := _system.planets()[0]
	var t := _where.terrain_of(p)
	_hull = RigidBody3D.new()
	_hull.mass = 95300.0
	add_child_autofree(_hull)
	_fc = FlightComputer.new()
	_fc.hull_path = NodePath("../" + _hull.name)
	_hull.get_parent().add_child(_fc)
	autofree(_fc)
	_fc.whereabouts = _where
	_universe.set_focus(_hull)
	_universe.origin = p.point.plus(Vector3.UP * (p.radius + t.height_at(Vector3.UP) + 4000.0))
	_hull.global_position = Vector3.ZERO
	_hull.linear_velocity = Vector3(0, 0, -speed)

## Moves the hull out past the planet's neighbourhood, where the limit is the
## cruise ceiling (just past the well's edge it climbs, open_limit).
func _leave_the_well() -> void:
	var p := _system.planets()[0]
	_place(p.point.plus(Vector3.UP * (p.neighbourhood + 100.0)))

func test_the_flight_computer_holds_you_to_the_limit_where_you_are():
	_fly_over_a_planet(500.0)
	var hull := _hull
	var fc := _fc
	fc._physics_process(1.0 / 60.0)
	assert_almost_eq(fc.current_limit, 220.0, 0.5)
	assert_almost_eq(hull.linear_velocity.length(), 220.0, 0.5)
	var tm := fc.build_telemetry()
	assert_almost_eq(tm.cruise_limit, 220.0, 0.5)
	assert_true(tm.limit_raised)

func test_the_hud_shows_the_low_limit_near_the_ground():
	_fly_over_a_planet(60.0)
	var p := _system.planets()[0]
	var t := _where.terrain_of(p)
	_universe.origin = p.point.plus(Vector3.UP * (p.radius + t.height_at(Vector3.UP) + 20.0))
	_fc._physics_process(1.0 / 60.0)
	assert_almost_eq(_fc.current_limit, 70.0, 0.01, "20 m over the ground")
	var tm := _fc.build_telemetry()
	assert_almost_eq(tm.cruise_limit, 70.0, 0.01)
	assert_true(tm.limit_raised, "the HUD shows a tightened limit too (§8.5)")

func test_no_limit_with_the_assist_off():
	_fly_over_a_planet(500.0)
	_fc.assist_enabled = false
	_fc._physics_process(1.0 / 60.0)
	assert_almost_eq(_hull.linear_velocity.length(), 500.0, 0.5, "the pilot's own risk")

func test_boost_never_raises_the_limit():
	_fly_over_a_planet(500.0)
	_fc.set_pilot_input(Vector3(0, 0, -1), Vector3.ZERO, true)
	_fc._physics_process(1.0 / 60.0)
	assert_true(_fc.boosting, "boost was applying")
	assert_almost_eq(_fc.current_limit, 220.0, 0.5, "the same limit with boost held")
	assert_almost_eq(_hull.linear_velocity.length(), 220.0, 0.5)

func test_a_lock_set_high_in_a_well_is_clamped_after_leaving_it():
	_fly_over_a_planet(1400.0)
	_fc.speed_locked = true
	_fc.locked_speed = 1400.0
	_leave_the_well()
	_fc._physics_process(1.0 / 60.0)
	assert_almost_eq(_fc.current_limit, 120.0, 1e-6)
	assert_almost_eq(_fc.locked_speed, 120.0, 1e-6, "no stale lock")
	assert_almost_eq(_fc.build_telemetry().locked_speed, 120.0, 1e-6, "nor on the readout")

func test_the_panel_shows_the_limit_only_while_it_is_raised():
	var panel := VelocityPanel.new()
	add_child_autofree(panel)
	var tm := VehicleTelemetry.new()
	tm.assist_enabled = true
	tm.cruise_limit = 1470.0
	tm.limit_raised = true
	panel.render(tm)
	assert_true(panel.mode_label.text.ends_with("LIMIT 1470"), panel.mode_label.text)
	tm.cruise_limit = 120.0
	tm.limit_raised = false
	panel.render(tm)
	assert_false(panel.mode_label.text.contains("LIMIT"), panel.mode_label.text)

# --- open space between close worlds (the snow moon spec §9) ------------------------

func test_open_limit():
	assert_eq(FC.open_limit(-1.0), FC.CRUISE_LIMIT_MPS)
	assert_eq(FC.open_limit(0.0), 120.0)
	assert_almost_eq(FC.open_limit(4000.0), 220.0, 1e-4)
	assert_eq(FC.open_limit(1e9), FC.LIMIT_CAP)

func test_the_limit_is_the_same_both_sides_of_a_well_edge():
	var top := 81715.0  # WADIS's well top over its ground: well 109215 - radius 27500
	assert_almost_eq(FC.speed_limit(top - 0.01, top), FC.open_limit(0.01), 0.5)

func test_open_reach():
	var s := SystemRecipe.from_seed(1337)
	var w: SystemBody = s.body(&"p3")
	var k: SystemBody = s.body(&"p3.m1")
	var d: AsteroidShapes.Debris = s.debris[s.planets().find(w)]
	# 1 m past WADIS's well along the debris disc's normal: reach within 1 m of 1
	var out := w.point.plus(d.normal * (w.well_radius + 1.0))
	assert_almost_eq(s.open_reach(out), 1.0, 1.0)
	# the middle of the gap between the two wells, on the line from w to k: the
	# least of the distance to either well's edge and the debris disc's gap
	var line := k.point.minus(w.point)
	var mid := w.point.plus(line.normalized() * (w.well_radius + line.length() - k.well_radius) * 0.5)
	var to_w := mid.minus(w.point).length() - w.well_radius
	var to_k := mid.minus(k.point).length() - k.well_radius
	assert_gt(minf(to_w, to_k), 20000.0)
	assert_almost_eq(s.open_reach(mid), minf(minf(to_w, to_k), d.gap(mid)), 100.0)
	assert_gt(s.open_reach(mid), 10000.0)
	# nearer Kindl, where its well's edge is the least: exactly that
	var near_k := w.point.plus(line.normalized() * (line.length() - k.well_radius - 8000.0))
	assert_almost_eq(s.open_reach(near_k), 8000.0, 1.0)
	# half way between the disc's inner and outer radius, in its plane: 0
	var side := d.normal.cross(Vector3.RIGHT).normalized()
	if side.is_zero_approx():
		side = d.normal.cross(Vector3.FORWARD).normalized()
	assert_eq(s.open_reach(w.point.plus(side * (d.inner + d.outer) * 0.5)), 0.0)
	# 5 km inside p3's neighbourhood edge, far from every well and field
	var far := w.point.plus(d.normal * (w.neighbourhood - 5000.0))
	assert_almost_eq(s.open_reach(far), 5000.0, 1.0)
	# inside any well, or outside every neighbourhood
	assert_eq(s.open_reach(w.point), -1.0)
	assert_eq(s.open_reach(k.point.plus(Vector3.UP * (k.well_radius - 10.0))), -1.0)
	assert_eq(s.open_reach(w.point.plus(d.normal * (w.neighbourhood + 100.0))), -1.0)

func test_the_trip_takes_about_five_minutes():
	var s := SystemRecipe.from_seed(1337)
	var w: SystemBody = s.body(&"p3")
	var k: SystemBody = s.body(&"p3.m1")
	var dir := k.point.minus(w.point).normalized()
	var total := k.point.minus(w.point).length()
	var r := w.radius          # distance from WADIS's centre along the line
	var v := 0.0
	var t := 0.0
	var dt := 0.05
	var climb_out := -1.0
	var gap_start := -1.0
	var descent := -1.0
	while t < 2000.0:
		var to_w := r
		var to_k := total - r
		var g := 0.0
		var limit: float
		if to_w <= w.well_radius:
			g = w.recipe.surface_gravity * pow(w.radius / to_w, 2.0)
			limit = FC.speed_limit(to_w - w.radius, w.well_radius - w.radius)
		elif to_k <= k.well_radius:
			g = -k.recipe.surface_gravity * pow(k.radius / to_k, 2.0)
			limit = FC.speed_limit(to_k - k.radius, k.well_radius - k.radius)
			if descent < 0.0:
				descent = t
		else:
			if climb_out < 0.0:
				climb_out = t
			limit = FC.open_limit(s.open_reach(w.point.plus(dir * r)))
		v = clampf(v + (14.2 - g) * dt, 0.0, limit)
		r += v * dt
		t += dt
		if to_k - k.radius <= 50.0:
			break
	gut.p("trip %.0f s: climb out of WADIS %.0f s, gap %.0f s, Kindl's well to 50 m %.0f s" % [t, climb_out, descent - climb_out, t - descent])
	assert_between(t, 270.0, 360.0)
