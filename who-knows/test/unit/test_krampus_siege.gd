extends GutTest

## When the siege comes (KrampusSiege): at night, never in daylight, through the sleep's own hook.

const KINDL := &"p3.m1"
const DAY := 1200.0

var _village: KerzentalState
var _run: KrampusState
var _siege: KrampusSiege
var _in_bed := true

## A sun that is up for the first half of the day, down for the second, as a simple wave: height 0.6 rad at the top.
func _sun(seconds: float) -> float:
	return 0.6 * sin(TAU * fposmod(seconds, DAY) / DAY)

func before_each():
	SleepEvents.clear()
	_village = KerzentalState.new()
	_village.met_mayor = true
	_village.return_bell()
	_run = KrampusState.new()
	_in_bed = true
	_siege = KrampusSiege.new(KINDL, _village, _run, _sun, func() -> float: return DAY, func() -> bool: return _in_bed)

func after_each():
	SleepEvents.clear()

func test_it_is_always_dark_when_it_comes():
	var from := 0.0
	while from < DAY * 3.0:
		var at := _siege.at(from)
		assert_gt(at, -0.5, "a night is found from %.0f" % from)
		assert_true(_siege.is_dark(at), "dark at %.1f (lying down at %.0f)" % [at, from])
		assert_gte(at, from)
		from += DAY / 37.0

func test_lying_down_in_daylight_sleeps_on_to_the_night():
	var noon := DAY * 0.05
	var at := _siege.at(noon)
	assert_gt(at, DAY * 0.5, "after the sun is down")
	assert_lt(at, DAY * 0.5 + DAY * 0.12, "soon after dusk, not the middle of the night")
	assert_gt(at - noon, DAY / 3.0, "further than a normal sleep reaches")

func test_lying_down_after_dark_comes_a_short_while_in():
	var late := DAY * 0.75
	var at := _siege.at(late)
	assert_almost_eq(at, late + DAY * KrampusSiege.SETTLE, 0.001)

func test_lying_down_when_the_night_is_nearly_over_waits_for_the_next():
	var near_dawn := DAY * 0.97
	var at := _siege.at(near_dawn)
	assert_gt(at, DAY * 1.5, "the next night, not the grey of this morning")
	assert_true(_siege.is_dark(at))

func test_a_world_with_no_night_gives_none():
	var always_day := KrampusSiege.new(KINDL, _village, _run, func(_s: float) -> float: return 0.5, func() -> float: return DAY, func() -> bool: return true)
	assert_eq(always_day.at(0.0), -1.0)
	assert_eq(always_day.provide(KINDL, 0.0, 400.0), {}, "so no siege rather than one in daylight")

func test_the_provider_answers_only_in_its_case():
	var got := _siege.provide(KINDL, DAY * 0.25, DAY * 0.25 + 400.0)
	assert_eq(got["what"], &"siege")
	assert_true(got["carry"], "the sleep is to carry on to it")
	assert_true(_siege.is_dark(got["at"]))
	assert_eq(_siege.provide(&"p3.m2", 0.0, 400.0), {}, "another world")
	_in_bed = false
	assert_eq(_siege.provide(KINDL, 0.0, 400.0), {}, "a bed outside the village")
	_in_bed = true
	_run.begin([] as Array[StringName])
	assert_eq(_siege.provide(KINDL, 0.0, 400.0), {}, "not while it runs")

func test_not_before_the_bell_and_not_after_the_siege():
	var early := KerzentalState.new()
	var s := KrampusSiege.new(KINDL, early, _run, _sun, func() -> float: return DAY, func() -> bool: return true)
	assert_eq(s.provide(KINDL, 0.0, 400.0), {}, "no bell yet")
	_village.begin_siege()
	assert_eq(_siege.provide(KINDL, 0.0, 400.0), {}, "the siege is on")
	_village.end_siege(1, 0)
	assert_eq(_siege.provide(KINDL, 0.0, 400.0), {}, "and when it is won, sleep is only sleep")

func test_through_the_sleeper_a_daytime_sleep_wakes_in_the_dark():
	var system := SystemRecipe.from_seed(1337)
	var clock := WorldClock.new()
	add_child_autofree(clock)
	clock.setup(system)
	clock.set_physics_process(false)
	var s := KrampusSiege.new(KINDL, _village, _run, _sun, func() -> float: return DAY, func() -> bool: return true)
	s.register()
	clock.seconds[KINDL] = DAY * 0.25
	var health := Health.make(100.0)
	health.take(90.0)
	var sleeper := Sleeper.new()
	var woke := []
	sleeper.woke.connect(func(e: Dictionary) -> void: woke.append(e))
	sleeper.begin(clock, KINDL, health)
	var t := 0.0
	while sleeper.step != Downed.Step.DONE and t < 60.0:
		sleeper.tick(0.1)
		t += 0.1
	assert_eq(woke.size(), 1)
	assert_eq(woke[0]["what"], &"siege")
	assert_true(s.is_dark(float(clock.seconds[KINDL])), "the clock stands in the night when you wake")
	assert_almost_eq(float(clock.seconds[KINDL]), float(woke[0]["at"]), 1e-6)
	assert_eq(health.current, 100.0)

func test_the_real_villages_sun_has_a_night_to_come_to():
	var system := SystemRecipe.from_seed(1337)
	var body := system.body(KINDL)
	var up := Vector3.ZERO
	for p in system.places():
		if p.id == &"kerzental":
			up = p.dir()
	var to_star := system.star.point.minus(body.point).normalized()
	var axis := SunClock.axis(system, body)
	var day := body.recipe.day_seconds
	var sun := func(seconds: float) -> float:
		return asin(clampf(to_star.rotated(axis, TAU * fposmod(seconds, day) / day).dot(up), -1.0, 1.0))
	var s := KrampusSiege.new(KINDL, _village, _run, sun, func() -> float: return day, func() -> bool: return true)
	var from := 0.0
	while from < day * 2.0:
		var at := s.at(from)
		assert_gt(at, -0.5, "Kerzental has a night in reach from %.0f" % from)
		assert_true(s.is_dark(at))
		from += day / 53.0
