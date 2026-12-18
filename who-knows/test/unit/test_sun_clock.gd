extends GutTest

## The apparent sun and its handoff to the true star (docs/superpowers/specs/2026-12-13-day-night-design.md §2, §3).

const KINDL := &"p3.m1"
## A Whereabouts whose altitude is set by the test; the focus (and so the well) is the universe's.
const FAKE_WHERE := """extends Whereabouts
var altitude_now := 0.0
func altitude() -> float:
	return altitude_now
"""

var _recipe: SystemRecipe
var _kindl: SystemBody
var _universe: Universe
var _focus: Node3D

func before_each():
	SunClock.clear()
	_recipe = SystemRecipe.from_seed(1337)
	_kindl = _recipe.body(KINDL)
	_universe = Universe.new()
	add_child_autofree(_universe)
	_universe.origin = _kindl.point
	_focus = Node3D.new()
	add_child_autofree(_focus)
	_universe.set_focus(_focus)
	_put_focus_at(_kindl.point.plus(Vector3.UP * (_kindl.radius + 100.0)))

func after_each():
	SunClock.clear()

func _put_focus_at(p: UniversePoint) -> void:
	_focus.global_position = _universe.to_engine(p)

func _focus_point() -> UniversePoint:
	return _universe.to_universe(_focus.global_position)

func _fake_where(altitude: float) -> Whereabouts:
	var script := GDScript.new()
	script.source_code = FAKE_WHERE
	script.reload()
	var where := Whereabouts.new()
	where.set_script(script)
	where.recipe = _recipe
	where.universe = _universe
	where.altitude_now = altitude
	return where

func test_no_clock_is_the_true_star():
	var at := SunClock.apparent_star(_recipe, _focus_point())
	assert_true(at.is_equal_approx(_recipe.star.point), "with no clock the apparent star is the true one")

func test_apparent_star_keeps_distance_and_turns_by_angle():
	SunClock.set_angle(KINDL, deg_to_rad(68.0))
	var true_off := _recipe.star.point.minus(_kindl.point)
	var off := SunClock.apparent_star(_recipe, _focus_point()).minus(_kindl.point)
	assert_almost_eq(off.length(), true_off.length(), true_off.length() * 1e-5, "the star is the same distance off")
	assert_almost_eq(rad_to_deg(off.angle_to(true_off)), 68.0, 0.01, "turned by the clock's angle")

## Where the focus would be `h` metres over Kindl's sphere, straight up from the landing's side.
func _over_kindl(h: float) -> UniversePoint:
	return _kindl.point.plus(Vector3.UP * (_kindl.radius + h))

func test_far_away_is_true():
	SunClock.set_angle(KINDL, deg_to_rad(68.0))
	var far := _kindl.point.plus(Vector3.UP * 500000.0)
	assert_true(SunClock.apparent_star(_recipe, far).is_equal_approx(_recipe.star.point))
	assert_eq(SunClock.merge(_recipe, far), 1.0, "nothing to merge far from a clock world")

func test_the_merge_runs_from_the_air_top_to_merge_to():
	SunClock.set_angle(KINDL, deg_to_rad(68.0))
	var top := _kindl.recipe.air_top()
	assert_eq(SunClock.merge(_recipe, _over_kindl(0.0)), 0.0, "on the ground the sun is all apparent")
	assert_eq(SunClock.merge(_recipe, _over_kindl(top)), 0.0, "still at the air's top")
	var mid := SunClock.merge(_recipe, _over_kindl(20000.0))
	assert_gt(mid, 0.0)
	assert_lt(mid, 1.0)
	assert_eq(SunClock.merge(_recipe, _over_kindl(SunClock.MERGE_TO)), 1.0, "merged at MERGE_TO")
	var last := 0.0
	for i in 61:
		var m := SunClock.merge(_recipe, _over_kindl(SunClock.MERGE_TO * i / 60.0))
		assert_gte(m, last, "monotone with height")
		last = m

func test_the_turn_unwinds_with_the_merge():
	SunClock.set_angle(KINDL, deg_to_rad(68.0))
	var true_off := _recipe.star.point.minus(_kindl.point)
	for h in [0.0, 10000.0, 30000.0, 50000.0]:
		var at: UniversePoint = _over_kindl(h)
		var off := SunClock.apparent_star(_recipe, at).minus(_kindl.point)
		assert_almost_eq(rad_to_deg(off.angle_to(true_off)), 68.0 * (1.0 - SunClock.merge(_recipe, at)), 0.01,
			"at %d m turned by the angle times what is left of the merge" % h)
	assert_true(SunClock.apparent_star(_recipe, _over_kindl(SunClock.MERGE_TO + 10.0)).is_equal_approx(_recipe.star.point),
		"at MERGE_TO the apparent sun is the true star")

func test_the_clock_world_reaches_past_its_well():
	SunClock.set_angle(KINDL, deg_to_rad(68.0))
	assert_gt(20000.0, _kindl.well_radius - _kindl.radius, "20 km up is outside Kindl's well")
	assert_eq(SunClock.clock_world(_recipe, _over_kindl(20000.0)), _kindl, "but its sun is still apparent there")
	assert_null(SunClock.clock_world(_recipe, _over_kindl(SunClock.MERGE_TO + 1.0)))

func test_no_angle_means_no_turn():
	assert_eq(SunClock.merge(_recipe, _over_kindl(0.0)), 1.0, "a world with no clock has nothing to merge")
	assert_eq(SunClock.far_fade(_recipe, _over_kindl(0.0)), 1.0, "and hides nothing")

func test_far_bodies_fade_in_at_the_end_of_the_merge():
	SunClock.set_angle(KINDL, deg_to_rad(68.0))
	assert_eq(SunClock.far_fade(_recipe, _over_kindl(0.0)), 0.0, "hidden on the ground")
	var seen := false
	for i in 121:
		var at := _over_kindl(SunClock.MERGE_TO * i / 120.0)
		var m := SunClock.merge(_recipe, at)
		var f := SunClock.far_fade(_recipe, at)
		if m <= SunClock.FAR_FROM:
			assert_eq(f, 0.0, "hidden while the merge is under FAR_FROM")
		elif m < 1.0:
			seen = seen or (f > 0.0 and f < 1.0)
	assert_true(seen, "fading in between FAR_FROM and the end")
	assert_eq(SunClock.far_fade(_recipe, _over_kindl(SunClock.MERGE_TO)), 1.0, "whole at the end")

func test_the_merge_reach_stays_clear_of_every_other_world():
	for b in _recipe.bodies:
		if b.recipe == null or b.recipe.day_seconds <= 0.0:
			continue
		for o in _recipe.bodies:
			if o == b:
				continue
			var gap := o.point.minus(b.point).length() - b.radius - SunClock.MERGE_TO
			assert_gt(gap, o.well_radius, "%s's merge reach stays out of %s's well" % [b.id, o.id])
