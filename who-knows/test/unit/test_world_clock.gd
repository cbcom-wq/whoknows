extends GutTest

## The world clock (docs/superpowers/specs/2026-12-13-day-night-design.md §1): seconds per clock world,
## its angle, and saving it.

const KINDL := &"p3.m1"

var _system: SystemRecipe
var _clock: WorldClock

func before_each():
	SunClock.clear()
	_system = SystemRecipe.from_seed(1337)
	_clock = WorldClock.new()
	add_child_autofree(_clock)
	_clock.setup(_system)

func after_each():
	SunClock.clear()

func test_kindl_has_a_day_and_wadis_has_none():
	assert_eq(_clock.day_seconds(KINDL), 1200.0)
	assert_eq(_clock.day_seconds(&"p3"), 0.0)

func test_clock_zero_is_todays_light():
	assert_eq(_clock.angle(KINDL), 0.0)
	for id in SunClock.angles:
		assert_eq(float(SunClock.angles[id]), 0.0, "%s starts unturned" % id)

func test_angle_turns_once_a_day():
	_clock.advance(KINDL, 300.0)
	assert_almost_eq(_clock.angle(KINDL), TAU * 0.25, 1e-6)
	assert_almost_eq(float(SunClock.angles[KINDL]), TAU * 0.25, 1e-6, "SunClock is told")
	_clock.advance(KINDL, 900.0)
	assert_almost_eq(_clock.angle(KINDL), 0.0, 1e-6, "a whole day brings it round")

func test_a_world_with_no_day_has_no_clock():
	assert_false(_clock.has_clock(&"p3"))
	_clock.advance(&"p3", 50.0)
	assert_false(_clock.seconds.has(&"p3"), "nothing is kept for a world with no clock")

func test_time_carries_the_landing_from_afternoon_toward_dusk():
	var kindl := _system.body(KINDL)
	var landing := Vector3.ZERO
	for p in _system.places():
		if p.id == &"landing" and p.body_id == KINDL:
			landing = p.local_dir(0.0, 0.0, kindl.radius)
	var elevation := func() -> float:
		return rad_to_deg(asin(landing.dot(SunClock.turned_dir(_system, kindl))))
	_clock.advance(KINDL, 1.0)
	var afternoon: float = elevation.call()
	_clock.advance(KINDL, 1200.0 / 16.0)
	assert_lt(float(elevation.call()), afternoon, "the sun sets before it rises")

func test_save_round_trip():
	_clock.advance(KINDL, 777.0)
	var back := WorldClock.from_dict(_clock.to_dict(), _system)
	add_child_autofree(back)
	assert_almost_eq(float(back.seconds[KINDL]), 777.0, 1e-6)
	assert_almost_eq(float(SunClock.angles[KINDL]), TAU * fposmod(777.0, 1200.0) / 1200.0, 1e-6, "restoring turns the sun")

func test_missing_part_loads_as_zero():
	for d in [{}, {"seconds": {}}, {"seconds": {"nowhere": 12.0}}, {"seconds": {"p3": 5.0}}]:
		var back := WorldClock.from_dict(d, _system)
		add_child_autofree(back)
		assert_eq(back.angle(KINDL), 0.0, "%s loads as clock zero" % [d])
		assert_false(back.seconds.has(&"nowhere"), "unknown worlds are ignored")
		assert_false(back.seconds.has(&"p3"), "worlds with no clock are ignored")

func test_advanced_signal_carries_the_span():
	watch_signals(_clock)
	_clock.advance(KINDL, 400.0)
	assert_signal_emitted_with_parameters(_clock, "advanced", [KINDL, 0.0, 400.0])

func test_leaving_the_tree_gives_the_light_back():
	_clock.advance(KINDL, 300.0)
	assert_ne(float(SunClock.angles.get(KINDL, 0.0)), 0.0)
	remove_child(_clock)
	assert_true(SunClock.angles.is_empty(), "no clock, no apparent sun")
	add_child(_clock)
