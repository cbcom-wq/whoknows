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

func test_outside_the_well_is_true():
	SunClock.set_angle(KINDL, deg_to_rad(68.0))
	_put_focus_at(_kindl.point.plus(Vector3.UP * 500000.0))
	assert_true(SunClock.apparent_star(_recipe, _focus_point()).is_equal_approx(_recipe.star.point))
	var where := _fake_where(0.0)
	assert_eq(SunClock.true_share(where), 0.0, "outside a clock's well the true share is 0 (the main light is the true one)")
	where.free()

func test_true_share_bands():
	SunClock.set_angle(KINDL, deg_to_rad(68.0))
	var top := _kindl.recipe.air_top()
	var where := _fake_where(0.0)
	var at := func(share_of_top: float) -> float:
		where.altitude_now = share_of_top * top
		return SunClock.true_share(where)
	assert_eq(at.call(0.0), 0.0, "on the ground the apparent sun alone")
	assert_eq(at.call(SunClock.HAND_FROM), 0.0, "the band starts at HAND_FROM")
	var mid: float = at.call(1.0)
	assert_gt(mid, 0.0, "inside the band")
	assert_lt(mid, 1.0, "inside the band")
	assert_eq(at.call(SunClock.HAND_TO), 1.0, "all the true star at HAND_TO")
	assert_eq(at.call(3.0), 1.0)
	var last := 0.0
	for i in 21:
		var s: float = at.call(SunClock.HAND_TO * i / 20.0)
		assert_gte(s, last, "monotone with height")
		last = s
	where.free()

func test_no_angle_means_no_share():
	var where := _fake_where(1.5 * _kindl.recipe.air_top())
	assert_eq(SunClock.true_share(where), 0.0, "a world with no clock never hands over")
	where.free()

func test_the_band_ends_inside_the_well():
	assert_lt(SunClock.HAND_TO * _kindl.recipe.air_top(), _kindl.well_radius - _kindl.radius,
		"the handoff finishes before the well does")
