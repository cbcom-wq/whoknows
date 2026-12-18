extends GutTest
## The forest-ness the fog follows (docs/superpowers/specs/2026-12-17-kindl-forest-fog-design.md):
## the share of the eye's own direction and a ring round it that stand in forest, and its easing.

func test_all_inside_is_one():
	assert_almost_eq(ForestFog.share(func(_d): return true, Vector3.RIGHT, 1000.0), 1.0, 1e-6)

func test_none_inside_is_zero():
	assert_almost_eq(ForestFog.share(func(_d): return false, Vector3.RIGHT, 1000.0), 0.0, 1e-6)

func test_half_space_is_between():
	var s := ForestFog.share(func(d): return d.y > 0.0, Vector3.RIGHT, 1000.0)
	assert_gt(s, 0.0, "the ring straddles the plane through the eye")
	assert_lt(s, 1.0)

func test_a_pole_gives_a_finite_share():
	assert_almost_eq(ForestFog.share(func(_d): return true, Vector3.UP, 1000.0), 1.0, 1e-6)
	assert_almost_eq(ForestFog.share(func(_d): return true, Vector3.DOWN, 1000.0), 1.0, 1e-6)

func test_only_the_eye_inside_is_one_over_the_points():
	var s := ForestFog.share(func(d): return d.is_equal_approx(Vector3.RIGHT), Vector3.RIGHT, 1000.0)
	assert_almost_eq(s, 1.0 / float(ForestFog.RING_POINTS + 1), 1e-6)

func test_ease_never_overshoots_and_is_monotone():
	var v := 0.0
	for i in 100:
		var next := ForestFog.ease_toward(v, 1.0, 0.1)
		assert_true(next >= v and next <= 1.0, "up: %f -> %f" % [v, next])
		v = next
	v = 1.0
	for i in 100:
		var next := ForestFog.ease_toward(v, 0.0, 0.1)
		assert_true(next <= v and next >= 0.0, "down: %f -> %f" % [v, next])
		v = next

func test_ease_takes_about_the_ease_time():
	var v := 0.0
	for i in int(ForestFog.EASE_SECONDS / 0.1):
		v = ForestFog.ease_toward(v, 1.0, 0.1)
	assert_almost_eq(v, 1.0 - exp(-1.0), 0.01)

func test_ease_with_zero_delta_stays():
	assert_eq(ForestFog.ease_toward(0.3, 1.0, 0.0), 0.3)
