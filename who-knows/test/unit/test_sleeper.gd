extends GutTest

## Sleeping as logic (docs/superpowers/specs/2026-12-13-day-night-design.md §4): a third of a day passes,
## the sleeper heals in proportion, and an event can wake them early.

const KINDL := &"p3.m1"

var _system: SystemRecipe
var _clock: WorldClock
var _health: Health
var _sleeper: Sleeper
var _woke: Array = []

func before_each():
	SunClock.clear()
	SleepEvents.clear()
	_system = SystemRecipe.from_seed(1337)
	_clock = WorldClock.new()
	add_child_autofree(_clock)
	_clock.setup(_system)
	_clock.set_physics_process(false)
	_health = Health.make(100.0)
	_health.take(90.0)
	_sleeper = Sleeper.new()
	_woke.clear()
	_sleeper.woke.connect(func(event: Dictionary) -> void: _woke.append(event))

func after_each():
	SleepEvents.clear()
	SunClock.clear()

## Ticks a sleep to its end in 0.1 s steps; returns the seconds it took.
func _run_to_done() -> float:
	var t := 0.0
	while _sleeper.step != Downed.Step.DONE and t < 60.0:
		_sleeper.tick(0.1)
		t += 0.1
	return t

func test_a_full_sleep_passes_a_third_of_the_day_and_heals_to_full():
	_sleeper.begin(_clock, KINDL, _health)
	_run_to_done()
	assert_almost_eq(float(_clock.seconds[KINDL]), 400.0, 1e-6, "a third of Kindl's 1200 s day")
	assert_eq(_health.current, 100.0)
	assert_eq(_woke.size(), 1, "woke once")
	assert_eq(_woke[0], {}, "with no event")

func test_the_fade_timing_matches_downed():
	# Half-second ticks: exact in floating point, so the steps land on the second.
	_sleeper.begin(_clock, KINDL, _health)
	assert_eq(_sleeper.darkness(), 0.0, "clear at the start")
	for i in 3:
		_sleeper.tick(0.5)
	assert_almost_eq(_sleeper.darkness(), 1.0, 1e-6, "dark by 1.5 s")
	for i in 6:
		_sleeper.tick(0.5)
	assert_eq(_sleeper.darkness(), 1.0, "still dark at 4.5 s")
	for i in 2:
		_sleeper.tick(0.5)
	assert_almost_eq(_sleeper.darkness(), 0.0, 1e-6, "light again by 5.5 s")
	assert_eq(_sleeper.step, Downed.Step.DONE)

func test_the_clock_moves_only_in_the_dark():
	_sleeper.begin(_clock, KINDL, _health)
	for i in 14:
		_sleeper.tick(0.1)
	assert_eq(float(_clock.seconds.get(KINDL, 0.0)), 0.0, "still fading: nothing has passed")
	for i in 3:
		_sleeper.tick(0.1)
	assert_almost_eq(float(_clock.seconds[KINDL]), 400.0, 1e-6, "black: the time has passed")

func test_no_clock_world_heals_and_advances_nothing():
	for world: StringName in [&"p3", &""]:
		_health.current = 10.0
		_woke.clear()
		var sleeper := Sleeper.new()
		sleeper.begin(_clock, world, _health)
		var t := 0.0
		while sleeper.step != Downed.Step.DONE and t < 60.0:
			sleeper.tick(0.1)
			t += 0.1
		assert_eq(_health.current, 100.0, "'%s' still heals to full" % world)
		assert_true(_clock.seconds.is_empty(), "'%s' leaves every clock alone" % world)
		assert_eq(sleeper.step, Downed.Step.DONE)

func test_an_event_interrupts_and_heals_in_proportion():
	SleepEvents.register(func(_w: StringName, from: float, _to: float) -> Dictionary:
		return {"at": from + 100.0, "what": &"krampus", "data": {"n": 1}})
	_sleeper.begin(_clock, KINDL, _health)
	_run_to_done()
	assert_almost_eq(float(_clock.seconds[KINDL]), 100.0, 1e-6, "woken a quarter of the way")
	assert_almost_eq(_health.current, 10.0 + 100.0 * 100.0 / 400.0, 1e-6, "a quarter of a full sleep's healing")
	assert_eq(_woke.size(), 1)
	assert_eq(_woke[0]["what"], &"krampus", "woke carries the event")
	assert_eq(_woke[0]["data"], {"n": 1})

func test_earliest_event_wins_and_ties_go_to_the_first():
	SleepEvents.register(func(_w: StringName, from: float, _to: float) -> Dictionary:
		return {"at": from + 300.0, "what": &"late"})
	SleepEvents.register(func(_w: StringName, from: float, _to: float) -> Dictionary:
		return {"at": from + 100.0, "what": &"first_at_100"})
	SleepEvents.register(func(_w: StringName, from: float, _to: float) -> Dictionary:
		return {"at": from + 100.0, "what": &"second_at_100"})
	SleepEvents.register(func(_w: StringName, _from: float, _to: float) -> Dictionary:
		return {})
	var got := SleepEvents.first(KINDL, 0.0, 400.0)
	assert_eq(got["what"], &"first_at_100")

func test_an_event_outside_the_span_is_ignored():
	SleepEvents.register(func(_w: StringName, _from: float, to: float) -> Dictionary:
		return {"at": to + 1.0, "what": &"after"})
	SleepEvents.register(func(_w: StringName, from: float, _to: float) -> Dictionary:
		return {"at": from - 1.0, "what": &"before"})
	assert_eq(SleepEvents.first(KINDL, 0.0, 400.0), {}, "an `at` outside from..to is not offered to the sleeper")

func test_event_at_the_start_wakes_at_once_with_no_healing():
	SleepEvents.register(func(_w: StringName, from: float, _to: float) -> Dictionary:
		return {"at": from, "what": &"now"})
	_sleeper.begin(_clock, KINDL, _health)
	_run_to_done()
	assert_eq(float(_clock.seconds.get(KINDL, 0.0)), 0.0, "no time passed")
	assert_eq(_health.current, 10.0, "nothing healed")
	assert_eq(_woke.size(), 1)
	assert_eq(_woke[0]["what"], &"now")

func test_an_event_at_the_end_is_a_full_sleep():
	SleepEvents.register(func(_w: StringName, _from: float, to: float) -> Dictionary:
		return {"at": to, "what": &"dawn"})
	_sleeper.begin(_clock, KINDL, _health)
	_run_to_done()
	assert_almost_eq(float(_clock.seconds[KINDL]), 400.0, 1e-6)
	assert_eq(_health.current, 100.0)
	assert_eq(_woke[0]["what"], &"dawn")

func test_a_second_sleep_starts_from_where_the_clock_is():
	_clock.advance(KINDL, 1000.0)
	SleepEvents.register(func(_w: StringName, from: float, to: float) -> Dictionary:
		assert_almost_eq(from, 1000.0, 1e-6, "the span starts at the clock")
		# asked for the span, then once more as far as a carrying event may reach (Sleeper.CARRY_MAX)
		assert_true(is_equal_approx(to, 1400.0) or is_equal_approx(to, 1000.0 + 1200.0 * Sleeper.CARRY_MAX))
		return {})
	_sleeper.begin(_clock, KINDL, _health)
	_run_to_done()
	assert_almost_eq(float(_clock.seconds[KINDL]), 1400.0, 1e-6)

func test_refusals():
	assert_eq(Sleeper.refusal(false, false, false), Sleeper.Refusal.NONE)
	assert_eq(Sleeper.refusal(true, false, false), Sleeper.Refusal.HOSTILE_NEAR)
	assert_eq(Sleeper.refusal(false, true, false), Sleeper.Refusal.UNDER_ATTACK)
	assert_eq(Sleeper.refusal(false, false, true), Sleeper.Refusal.DOWNED)
	assert_eq(Sleeper.refusal(true, true, true), Sleeper.Refusal.DOWNED, "downed first")
	assert_eq(Sleeper.refusal(true, true, false), Sleeper.Refusal.UNDER_ATTACK, "then the village under attack")

func test_the_constants_are_the_designs():
	assert_almost_eq(Sleeper.SLEEP_DAY_SHARE, 1.0 / 3.0, 1e-9)
	assert_eq(Sleeper.HOSTILE_RANGE, 40.0)
	assert_eq(Sleeper.FADE, Downed.FADE)
	assert_eq(Sleeper.BLACK, Downed.BLACK)
	assert_eq(Sleeper.WAKE, Downed.WAKE)

func test_a_carry_event_makes_the_sleep_go_on_until_it():
	SleepEvents.register(func(_w: StringName, from: float, _to: float) -> Dictionary:
		return {"at": from + 700.0, "what": &"siege", "carry": true})
	_sleeper.begin(_clock, KINDL, _health)
	_run_to_done()
	assert_almost_eq(float(_clock.seconds[KINDL]), 700.0, 1e-6, "past the third of a day, to the event")
	assert_eq(_health.current, 100.0, "healing never goes past full")
	assert_eq(_woke[0]["what"], &"siege")

func test_an_event_without_carry_beyond_the_span_does_not_extend_it():
	SleepEvents.register(func(_w: StringName, from: float, _to: float) -> Dictionary:
		return {"at": from + 700.0, "what": &"raid"})
	_sleeper.begin(_clock, KINDL, _health)
	_run_to_done()
	assert_almost_eq(float(_clock.seconds[KINDL]), 400.0, 1e-6, "a plain sleep")
	assert_eq(_woke[0], {})

func test_a_carry_event_further_than_the_limit_is_ignored():
	SleepEvents.register(func(_w: StringName, from: float, _to: float) -> Dictionary:
		return {"at": from + 1200.0 * Sleeper.CARRY_MAX + 1.0, "what": &"siege", "carry": true})
	_sleeper.begin(_clock, KINDL, _health)
	_run_to_done()
	assert_almost_eq(float(_clock.seconds[KINDL]), 400.0, 1e-6)

func test_an_event_inside_the_span_still_cuts_it_short_before_a_carry_event():
	SleepEvents.register(func(_w: StringName, from: float, _to: float) -> Dictionary:
		return {"at": from + 700.0, "what": &"siege", "carry": true})
	SleepEvents.register(func(_w: StringName, from: float, _to: float) -> Dictionary:
		return {"at": from + 100.0, "what": &"raid"})
	_sleeper.begin(_clock, KINDL, _health)
	_run_to_done()
	assert_almost_eq(float(_clock.seconds[KINDL]), 100.0, 1e-6)
	assert_eq(_woke[0]["what"], &"raid")
