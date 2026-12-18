extends GutTest
## The outside's sky, haze and light follow the air (desert-world spec §6.2-§6.3).

var P: Dictionary = SpacePalette.WORLDS[6]
var S: Dictionary = SpacePalette.STARS[0]

## A Whereabouts standing in a world's well, in thick air (or `air_now`), the
## sun overhead and "up" along +X.
const FAKE_WHERE := """extends Whereabouts
var body: SystemBody
var air_now := 1.0
var altitude_now := 0.0
func air() -> float:
	return air_now
func altitude() -> float:
	return altitude_now
func sun_up() -> float:
	return 1.0
func up() -> Vector3:
	return Vector3.RIGHT
func well() -> SystemBody:
	return body
"""

func _fake_where(body: SystemBody) -> Whereabouts:
	var script := GDScript.new()
	script.source_code = FAKE_WHERE
	script.reload()
	var where := Whereabouts.new()
	where.set_script(script)
	where.set(&"body", body)
	autofree(where)
	return where

func _share(c: Color, from: Color, to: Color) -> float:
	var total := 0.0
	for i in 3:
		total += (c[i] - from[i]) / (to[i] - from[i])
	return total / 3.0

func after_each():
	BodyLook.set_far_wash(SpacePalette.AMBIENT, 0.0)
	SunClock.clear()

func test_no_air_is_todays_space():
	var m := AirMood.mood(0.0, 0.7, P, S)
	assert_eq(m.sky_top, SpacePalette.SPACE_SKY_TOP)
	assert_eq(m.sky_horizon, SpacePalette.SPACE_SKY_HORIZON)
	assert_eq(m.ground_horizon, SpacePalette.SPACE_SKY_HORIZON)
	assert_eq(m.ground_bottom, SpacePalette.SPACE_GROUND_BOTTOM)
	assert_false(m.fog)
	assert_eq(m.ambient_colour, SpacePalette.AMBIENT)
	assert_almost_eq(m.ambient_energy, AirMood.SPACE_AMBIENT_ENERGY, 1e-6)
	assert_almost_eq(m.bloom, AirMood.SPACE_BLOOM, 1e-6)
	assert_almost_eq(m.halo_deg, AirMood.SPACE_HALO_DEG, 1e-6)
	assert_eq(m.sun_colour, S[&"light"])
	assert_almost_eq(m.sun_energy, S[&"energy"], 1e-6)

func test_thick_air_at_noon_is_the_worlds_sky():
	var m := AirMood.mood(1.0, 1.0, P, S)
	assert_true(m.sky_top.is_equal_approx(P[&"sky_high"]))
	assert_true(m.sky_horizon.is_equal_approx(P[&"sky_low"]))
	assert_true(m.fog)
	assert_almost_eq(m.fog_density, AirMood.FOG_GROUND, 1e-9)
	assert_true(m.fog_colour.is_equal_approx(P[&"sky_low"]))
	assert_almost_eq(m.halo_deg, AirMood.HALO_DEG, 1e-6)

func test_the_horizon_fills_before_the_top():
	var m := AirMood.mood(0.2, 1.0, P, S)
	assert_gt(_share(m.sky_horizon, SpacePalette.SPACE_SKY_HORIZON, P[&"sky_low"]),
		_share(m.sky_top, SpacePalette.SPACE_SKY_TOP, P[&"sky_high"]) + 0.2)

func test_the_haze_thickens_all_the_way_down():
	var last := 0.0
	for a in [0.05, 0.2, 0.5, 1.0]:
		var d: float = AirMood.mood(a, 1.0, P, S).fog_density
		assert_gt(d, last)
		last = d

func test_night_is_dark_and_dusk_is_warm():
	var night := AirMood.mood(1.0, -0.6, P, S)
	assert_true(night.sky_top.is_equal_approx(SpacePalette.NIGHT_SKY))
	assert_almost_eq(night.ambient_energy, AirMood.SPACE_AMBIENT_ENERGY, 1e-6)   # the lamp still matters
	var slate: Dictionary = SpacePalette.WORLDS[1]
	var dusk: Color = AirMood.mood(1.0, 0.02, slate, S).sky_horizon
	var noon: Color = AirMood.mood(1.0, 1.0, slate, S).sky_horizon
	assert_gt(dusk.r / dusk.b, noon.r / noon.b, "dusk's horizon is warmer than noon's")

func test_no_air_no_wash():
	var m := AirMood.mood(0.0, 1.0, P, S)
	assert_eq(m[&"far_wash"], 0.0)
	BodyLook.set_far_wash(m[&"fog_colour"], m[&"far_wash"])
	var far := BodyLook.far_material()
	assert_eq(far.albedo_color, Color(1, 1, 1))
	assert_eq(far.emission, Color(0, 0, 0))

func test_thick_air_washes():
	var m := AirMood.mood(1.0, 1.0, P, S)
	assert_almost_eq(m[&"far_wash"], AirMood.FAR_WASH, 1e-6)
	BodyLook.set_far_wash(m[&"fog_colour"], m[&"far_wash"])
	var far := BodyLook.far_material()
	var a := AirMood.FAR_WASH
	assert_true(far.albedo_color.is_equal_approx(Color(1.0 - a, 1.0 - a, 1.0 - a)))
	var sky: Color = m[&"fog_colour"]
	assert_true(far.emission.is_equal_approx(Color(sky.r * a, sky.g * a, sky.b * a)))
	BodyLook.set_far_wash(Color.BLACK, 0.0)

## The wash takes the mood's `fog_colour`, which goes to NIGHT_SKY by night, so a
## far world seen through night air is washed toward the dark and never glows grey.
func test_the_wash_takes_the_night_sky():
	var day := AirMood.mood(1.0, 1.0, P, S)
	var night := AirMood.mood(1.0, -0.6, P, S)
	assert_lt((night[&"fog_colour"] as Color).get_luminance(),
		(day[&"fog_colour"] as Color).get_luminance() * 0.5,
		"fog_colour darkens by night, and it is the key the wash takes")
	assert_almost_eq(night[&"far_wash"], day[&"far_wash"], 1e-6)

func test_every_world_palette_has_two_sky_colours():
	for p in SpacePalette.WORLDS:
		assert_true(p.has(&"sky_high") and p.has(&"sky_low"), String(p[&"name"]))

func test_sky_basis_turns_up_onto_the_local_up():
	for up in [Vector3.UP, Vector3.RIGHT, Vector3(0.3, -0.9, 0.2).normalized(), Vector3.DOWN]:
		assert_almost_eq(AirMood.sky_basis(up) * Vector3.UP, up, Vector3.ONE * 1e-5)
	assert_almost_eq(AirMood.sky_basis(Vector3.ZERO) * Vector3.UP, Vector3.UP, Vector3.ONE * 1e-6)

func test_differs():
	var m := AirMood.mood(0.5, 1.0, P, S)
	assert_true(AirMood.differs(m, {}, AirMood.APPLY_STEP))
	assert_false(AirMood.differs(m, m, AirMood.APPLY_STEP))
	assert_false(AirMood.differs(AirMood.mood(0.5005, 1.0, P, S), m, AirMood.APPLY_STEP))
	assert_true(AirMood.differs(AirMood.mood(0.6, 1.0, P, S), m, AirMood.APPLY_STEP))

func _rig() -> Array:
	var env := Environment.new()
	var mat := SpaceSky.material()
	env.sky = Sky.new()
	env.sky.sky_material = mat
	var sun := DirectionalLight3D.new()
	autofree(sun)
	return [env, mat, sun]

func test_apply_writes_what_reads_back():
	var r := _rig()
	var env: Environment = r[0]
	var mat: ShaderMaterial = r[1]
	var sun: DirectionalLight3D = r[2]
	var m := AirMood.mood(1.0, 1.0, P, S)
	AirMood.apply(m, env, mat, sun)
	assert_eq(mat.get_shader_parameter(&"sky_top_color"), m.sky_top)
	assert_eq(mat.get_shader_parameter(&"sky_horizon_color"), m.sky_horizon)
	assert_eq(mat.get_shader_parameter(&"ground_horizon_color"), m.ground_horizon)
	assert_eq(mat.get_shader_parameter(&"ground_bottom_color"), m.ground_bottom)
	assert_almost_eq(float(mat.get_shader_parameter(&"sun_angle_max")), m.halo_deg, 1e-6)
	assert_almost_eq(float(mat.get_shader_parameter(&"nebula_show")), m.nebula_show, 1e-6)
	assert_eq(env.ambient_light_source, Environment.AMBIENT_SOURCE_SKY)
	assert_almost_eq(env.ambient_light_sky_contribution, m.sky_light, 1e-6)
	assert_true(env.fog_enabled)
	assert_almost_eq(env.fog_density, m.fog_density, 1e-9)
	assert_eq(env.fog_light_color, m.fog_colour)
	assert_eq(env.ambient_light_color, m.ambient_colour)
	assert_eq(sun.light_color, m.sun_colour)

## An AirMood set up in a world's well (up +X) with `air`; [mood, env, sun,
## the fake whereabouts].
func _mood_at(air: float) -> Array:
	var r := _rig()
	var env: Environment = r[0]
	var sun: DirectionalLight3D = r[2]
	var body := SystemBody.new()
	body.recipe = WorldRecipe.new()
	body.recipe.palette = 6
	var where := _fake_where(body)
	where.set(&"air_now", air)
	var mood := AirMood.new()
	add_child_autofree(mood)
	mood.setup(env, sun, where, SystemRecipe.from_seed(1))
	return [mood, env, sun, where]

func _turn(env: Environment) -> Basis:
	return (env.sky.sky_material as ShaderMaterial).get_shader_parameter(&"universe_turn")

func _assert_todays_sky(env: Environment, sun: DirectionalLight3D, why: String) -> void:
	assert_eq(env.sky_rotation, Vector3.ZERO, why + ": the sky unturned")
	assert_true(_turn(env).is_equal_approx(Basis.IDENTITY), why + ": the nebula read unturned")
	assert_eq(sun.sky_mode, DirectionalLight3D.SKY_MODE_LIGHT_AND_SKY,
		why + ": the light in the sky, its own sun glow on the star")

func _assert_turned_for_air(env: Environment, sun: DirectionalLight3D, why: String) -> void:
	assert_almost_eq(Basis.from_euler(env.sky_rotation) * Vector3.UP, Vector3.RIGHT, Vector3.ONE * 1e-4,
		why + ": the sky turned onto the local up")
	assert_true(_turn(env).is_equal_approx(AirMood.sky_basis(Vector3.RIGHT)),
		why + ": the nebula read back through the sky's turn, so it stays fixed to the universe")
	assert_eq(sun.sky_mode, DirectionalLight3D.SKY_MODE_LIGHT_ONLY,
		why + ": the sky's own sun would sit off the star once the sky turns: StarHalo glows instead")

func test_setup_snaps_at_once():
	var m := _mood_at(1.0)
	var env: Environment = m[1]
	assert_true(env.fog_enabled, "no physics frame has run yet")
	assert_true((m[0] as AirMood).last_mood.fog)
	_assert_turned_for_air(env, m[2], "in air")

func test_no_air_keeps_todays_sky_on_a_bare_world():
	var m := _mood_at(0.0)
	assert_false((m[1] as Environment).fog_enabled)
	_assert_todays_sky(m[1], m[2], "no air, though in a well with an up")

func test_the_sky_turns_and_its_light_leaves_together_as_the_air_comes_and_goes():
	var m := _mood_at(0.0)
	var mood: AirMood = m[0]
	var where: Whereabouts = m[3]
	where.set(&"air_now", 0.5)
	mood._physics_process(AirMood.APPLY_EVERY * 2.0)
	_assert_turned_for_air(m[1], m[2], "into the air")
	where.set(&"air_now", 0.0)
	mood._physics_process(AirMood.APPLY_EVERY * 2.0)
	_assert_todays_sky(m[1], m[2], "out of it again")

func test_the_halo_glows_by_the_air_and_not_in_space():
	var r := _rig()
	var halo := StarHalo.new()
	autofree(halo)
	halo.setup(S)
	AirMood.apply(AirMood.mood(1.0, 1.0, P, S), r[0], r[1], r[2], halo)
	assert_almost_eq(halo.strength(), 1.0, 1e-6, "thick air by day: full")
	AirMood.apply(AirMood.mood(0.0, 1.0, P, S), r[0], r[1], r[2], halo)
	assert_eq(halo.strength(), 0.0, "no air: today's space, no halo")
	assert_false(halo.visible)

func test_the_haze_is_todays_near_the_ground():
	for a in [0.0, 50.0, AirMood.HAZE_FROM]:
		assert_almost_eq(AirMood.mood(1.0, 1.0, P, S, a).fog_density, AirMood.FOG_GROUND, 1e-12)
		assert_almost_eq(AirMood.mood(0.4, 1.0, P, S, a).fog_density, AirMood.mood(0.4, 1.0, P, S).fog_density, 1e-12)

func test_the_haze_thickens_as_you_climb():
	var low: float = AirMood.mood(1.0, 1.0, P, S, 200.0).fog_density
	var mid: float = AirMood.mood(1.0, 1.0, P, S, 1000.0).fog_density
	var high: float = AirMood.mood(1.0, 1.0, P, S, 3000.0).fog_density
	assert_gt(mid, low)
	assert_gt(high, mid)
	assert_almost_eq(high, AirMood.FOG_GROUND * (1.0 + AirMood.HAZE_CLIMB), 1e-12)

func test_the_haze_goes_with_the_air():
	for a in [0.0, 200.0, 3000.0, 10000.0]:
		var m := AirMood.mood(0.0, 1.0, P, S, a)
		assert_false(m.fog, "no air, no haze at %.0f m" % a)
		assert_eq(m.fog_density, 0.0)

## The steepest the ramp may be: 2 percent of the density in ten metres (the
## ramp's own steepest is about 1.6), far from a jump.
const STEP_PER_10M := 0.02

func test_the_haze_never_jumps():
	var last: float = AirMood.mood(1.0, 1.0, P, S, 0.0).fog_density
	var a := 10.0
	while a <= 4000.0:
		var d: float = AirMood.mood(1.0, 1.0, P, S, a).fog_density
		assert_lt(absf(d - last), STEP_PER_10M * last, "no step at %.0f m" % a)
		last = d
		a += 10.0

## The snow moon spec: on snow the sun never whitens past its colour at 30° up
## (AirMood.WARM_CAP), so the day stays golden; the day itself, the dusk and the
## haze still follow the true height of the sun.
func test_the_sun_stays_golden_on_snow():
	var high_capped := AirMood.mood(1.0, 0.98, P, S, 0.0, AirMood.WARM_CAP)
	var at_cap := AirMood.mood(1.0, 0.5, P, S, 0.0, AirMood.WARM_CAP)
	assert_true(high_capped.sun_colour.is_equal_approx(at_cap.sun_colour), "golden at 0.98 as at 0.5")
	var high := AirMood.mood(1.0, 0.98, P, S)
	assert_false(high.sun_colour.is_equal_approx(at_cap.sun_colour), "elsewhere the high sun whitens")
	var today: Color = (S[&"light"] as Color).lerp(SpacePalette.SUN_LOW, 1.0 * AirMood.SUN_WARMTH * (1.0 - 0.98))
	assert_true(high.sun_colour.is_equal_approx(today), "and is today's colour")
	for key in [&"sky_top", &"sky_horizon", &"ground_bottom", &"fog_colour", &"ambient_colour"]:
		assert_true((high_capped[key] as Color).is_equal_approx(high[key]), "%s by the true sun" % key)
	for key in [&"fog_density", &"fog_sun_scatter", &"ambient_energy", &"halo_deg", &"far_wash"]:
		assert_almost_eq(float(high_capped[key]), float(high[key]), 1e-9, "%s by the true sun" % key)
	assert_eq(high_capped.fog, high.fog)
	assert_almost_eq(AirMood.WARM_CAP, sin(deg_to_rad(30.0)), 1e-6)

## A world that is SNOW gets the cap from where you are; any other does not.
func test_a_snow_world_caps_the_suns_warmth():
	var m := _mood_at(1.0)
	var where: Whereabouts = m[3]
	(where.get(&"body") as SystemBody).recipe.archetype = WorldRecipe.Archetype.SNOW
	var mood: AirMood = m[0]
	mood.snap()
	var want := AirMood.mood(1.0, 1.0, SpacePalette.WORLDS[6], SpacePalette.STARS[maxi(SystemRecipe.from_seed(1).star.star_palette, 0)],
		0.0, AirMood.WARM_CAP, true)
	assert_true((mood.last_mood.sun_colour as Color).is_equal_approx(want.sun_colour), "capped on snow")
	assert_true(mood.last_mood[&"filmic"], "and lit like the concept")
	(where.get(&"body") as SystemBody).recipe.archetype = WorldRecipe.Archetype.ROLLING
	mood.snap()
	assert_false((mood.last_mood.sun_colour as Color).is_equal_approx(want.sun_colour), "not elsewhere")
	assert_false(mood.last_mood[&"filmic"], "nor lit so")

## Task 11b: Kindl's light is turned toward cream, so its snow is cream and not tan; nowhere else.
func test_kindls_light_is_cream_not_amber():
	var plain := AirMood.mood(1.0, 1.0, P, S, 0.0, AirMood.WARM_CAP)
	var lit := AirMood.mood(1.0, 1.0, P, S, 0.0, AirMood.WARM_CAP, true)
	var snow_sun: Color = SpacePalette.SNOW_SUN
	var plain_c: Color = plain.sun_colour
	var lit_c: Color = lit.sun_colour
	assert_gt(lit_c.b - lit_c.r, plain_c.b - plain_c.r, "less amber")
	assert_lt(absf(lit_c.b - snow_sun.b), absf(plain_c.b - snow_sun.b), "toward the cream")

func test_kindls_air_takes_the_middle_look():
	var full := AirMood.mood(1.0, 0.5, P, S, 0.0, AirMood.WARM_CAP, true)
	assert_true(full[&"filmic"])
	assert_almost_eq(full[&"sky_light"], AirMood.LIT_SKY, 1e-6)
	var thin := AirMood.mood(0.3, 0.5, P, S, 0.0, AirMood.WARM_CAP, true)
	assert_true(thin[&"filmic"])
	var none := AirMood.mood(0.0, 0.5, P, S, 0.0, AirMood.WARM_CAP, true)
	assert_false(none[&"filmic"])

func test_other_worlds_keep_todays_look():
	for a in [0.0, 0.5, 1.0]:
		var m := AirMood.mood(a, 0.5, P, S)
		assert_false(m[&"filmic"], "air %.1f" % a)
		assert_almost_eq(m[&"sky_light"], 1.0 - smoothstep(0.0, AirMood.TOP_FULL_AT, a), 1e-6,
			"air %.1f: the sky's light leaves with the top, to today's colour ambient" % a)

## An Environment as flight_test.gd's _set_outside_mood leaves it.
func _outside_env() -> Environment:
	var env: Environment = _rig()[0]
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 1.0
	env.ambient_light_color = SpacePalette.AMBIENT
	env.ambient_light_energy = AirMood.SPACE_AMBIENT_ENERGY
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = AirMood.SPACE_BLOOM
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	return env

func _look(env: Environment) -> Dictionary:
	var levels := []
	for i in 7:
		levels.append(env.get_glow_level(i))
	return {
		&"tone": env.tonemap_mode, &"exposure": env.tonemap_exposure, &"white": env.tonemap_white,
		&"blend": env.glow_blend_mode, &"intensity": env.glow_intensity,
		&"threshold": env.glow_hdr_threshold, &"levels": levels,
		&"source": env.ambient_light_source, &"sky": env.ambient_light_sky_contribution,
	}

func test_apply_writes_the_middle_look_and_takes_it_back():
	var r := _rig()
	var env := _outside_env()
	var mat: ShaderMaterial = r[1]
	env.sky = Sky.new()
	env.sky.sky_material = mat
	var sun: DirectionalLight3D = r[2]
	var before := _look(env)
	var lit := AirMood.mood(1.0, 1.0, P, S, 0.0, AirMood.WARM_CAP, true)
	AirMood.apply(lit, env, mat, sun)
	assert_eq(env.tonemap_mode, Environment.TONE_MAPPER_ACES)
	assert_almost_eq(env.tonemap_exposure, AirMood.FILMIC_EXPOSURE, 1e-6)
	assert_almost_eq(env.tonemap_white, AirMood.FILMIC_WHITE, 1e-6)
	assert_eq(env.glow_blend_mode, Environment.GLOW_BLEND_MODE_ADDITIVE)
	assert_almost_eq(env.glow_intensity, AirMood.FILMIC_GLOW, 1e-6)
	assert_almost_eq(env.glow_hdr_threshold, AirMood.FILMIC_THRESHOLD, 1e-6)
	for i in 7:
		assert_eq(env.get_glow_level(i), 1.0 if (i + 1) in AirMood.FILMIC_GLOW_LEVELS else 0.0, "level %d" % (i + 1))
	assert_eq(env.ambient_light_source, Environment.AMBIENT_SOURCE_SKY)
	assert_almost_eq(env.ambient_light_sky_contribution, lit[&"sky_light"], 1e-6)
	AirMood.apply(AirMood.mood(0.0, 1.0, P, S, 0.0, AirMood.WARM_CAP, true), env, mat, sun)
	assert_eq(_look(env), before, "every value back to what it was")

func test_apply_writes_the_far_wash():
	var r := _rig()
	var m := AirMood.mood(1.0, 1.0, P, S)
	AirMood.apply(m, r[0], r[1], r[2])
	var far := BodyLook.far_material()
	var a := AirMood.FAR_WASH
	assert_true(far.albedo_color.is_equal_approx(Color(1.0 - a, 1.0 - a, 1.0 - a)))
	var sky: Color = m[&"fog_colour"]
	assert_true(far.emission.is_equal_approx(Color(sky.r * a, sky.g * a, sky.b * a)))


## Task 11b fix round: from space the snow moon's light is cream too; everywhere else it is today's.
func test_the_snow_suns_share_fades_with_the_distance_to_a_snow_moon():
	var system := SystemRecipe.from_seed(1337)
	var kindl := system.body(&"p3.m1")
	var dir := Vector3(0.0, 1.0, 0.0)
	var near := kindl.point.plus(dir * kindl.radius * 3.0)
	var mid := kindl.point.plus(dir * kindl.radius * 5.0)
	var far := kindl.point.plus(dir * kindl.radius * 8.5)
	assert_almost_eq(AirMood.snow_sun_share(system, kindl.point.plus(dir * kindl.radius * 2.0)), AirMood.SNOW_SUN_SHARE, 1e-6)
	assert_almost_eq(AirMood.snow_sun_share(system, near), AirMood.SNOW_SUN_SHARE * (1.0 - smoothstep(3.0, 8.0, 3.0)), 1e-6)
	var m := AirMood.snow_sun_share(system, mid)
	assert_gt(m, 0.0)
	assert_lt(m, AirMood.SNOW_SUN_SHARE)
	assert_eq(AirMood.snow_sun_share(system, far), 0.0, "gone by 8 radii")
	assert_eq(AirMood.snow_sun_share(system, null), 0.0, "no focus")

func test_far_from_any_snow_moon_the_suns_light_is_exactly_todays():
	var system := SystemRecipe.from_seed(1337)
	var wadis := system.body(&"p3")
	var pad := wadis.point.plus(Vector3(0.0, 1.0, 0.0) * (wadis.radius + 5.0))
	assert_eq(AirMood.snow_sun_share(system, pad), 0.0, "at WADIS's surface")
	assert_eq(AirMood.snow_sun_share(system, system.star.point), 0.0, "at the star")
	assert_eq(AirMood.snow_sun_share(system, UniversePoint.at(1000000000, 2000000000, 3000000000)), 0.0, "deep space")
	var today := AirMood.mood(0.0, 1.0, P, S)
	var zero := AirMood.mood(0.0, 1.0, P, S, 0.0, INF, false, 0.0)
	assert_true((today.sun_colour as Color).is_equal_approx(zero.sun_colour), "zero share is today's colour")
	var cream := AirMood.mood(0.0, 1.0, P, S, 0.0, INF, false, AirMood.SNOW_SUN_SHARE)
	assert_false((today.sun_colour as Color).is_equal_approx(cream.sun_colour), "a share turns it")

## Task 4 (Kerzental): Kindl's low mist thickens as the sun sinks, to KINDL_MIST_NIGHT by 12 degrees down.
func test_kindl_mist_thickens_toward_night():
	assert_almost_eq(AirMood.kindl_mist(10.0), 2.5, 1e-9)
	assert_almost_eq(AirMood.kindl_mist(0.0), 2.5, 1e-9)
	assert_almost_eq(AirMood.kindl_mist(-12.0), 4.0, 1e-9)
	assert_almost_eq(AirMood.kindl_mist(-30.0), 4.0, 1e-9)
	var last := AirMood.kindl_mist(0.0)
	for i in range(1, 13):
		var m := AirMood.kindl_mist(-float(i))
		assert_gt(m, last, "rises at -%d deg" % i)
		last = m
	var day: float = AirMood.mood(1.0, 1.0, P, S, 0.0, AirMood.WARM_CAP, true).fog_density
	var night: float = AirMood.mood(1.0, -1.0, P, S, 0.0, AirMood.WARM_CAP, true).fog_density
	assert_gt(night, day, "the mood's mist follows the true sun")

## Task 15b: Kindl's air reads as air (look D). Only where `lit`; every other world is today's.
func test_kindls_haze_is_to_its_scale():
	var plain: float = AirMood.mood(1.0, 1.0, P, S, 500.0).fog_density
	var lit_high: float = AirMood.mood(1.0, 1.0, P, S, 500.0, AirMood.WARM_CAP, true).fog_density
	assert_almost_eq(lit_high, plain * AirMood.KINDL_HAZE, 1e-12, "no mist above its top")
	var top: float = AirMood.mood(1.0, 1.0, P, S, AirMood.KINDL_MIST_TOP, AirMood.WARM_CAP, true).fog_density
	var plain_top: float = AirMood.mood(1.0, 1.0, P, S, AirMood.KINDL_MIST_TOP).fog_density
	assert_almost_eq(top, plain_top * AirMood.KINDL_HAZE, 1e-12, "none at the top of the mist")
	var ground: float = AirMood.mood(1.0, 1.0, P, S, 0.0, AirMood.WARM_CAP, true).fog_density
	var plain_ground: float = AirMood.mood(1.0, 1.0, P, S, 0.0).fog_density
	assert_almost_eq(ground, plain_ground * AirMood.KINDL_HAZE * (1.0 + AirMood.KINDL_MIST), 1e-12, "the mist at the ground")
	var mid: float = AirMood.mood(1.0, 1.0, P, S, 60.0, AirMood.WARM_CAP, true).fog_density
	assert_lt(mid, ground)
	assert_gt(mid, top)

func test_kindls_sky_stays_lit_past_its_sunset():
	var lit := AirMood.mood(1.0, -0.1, P, S, 0.0, AirMood.WARM_CAP, true)
	var plain := AirMood.mood(1.0, -0.1, P, S, 0.0, AirMood.WARM_CAP, false)
	var lt: Color = lit.sky_top
	var pt: Color = plain.sky_top
	assert_gt(lt.b, pt.b + 0.02, "bluer")
	assert_gt(lt.get_luminance(), pt.get_luminance() + 0.01, "brighter")
	var night_lit := AirMood.mood(1.0, -0.6, P, S, 0.0, AirMood.WARM_CAP, true)
	var night_plain := AirMood.mood(1.0, -0.6, P, S, 0.0, AirMood.WARM_CAP, false)
	for m in [night_lit, night_plain]:
		var c: Color = m.sky_top
		var n: Color = SpacePalette.NIGHT_SKY
		assert_lt(absf(c.r - n.r) + absf(c.g - n.g) + absf(c.b - n.b), 0.02, "true night is the night sky")

func test_kindls_shade_is_softer():
	var m := AirMood.mood(1.0, 1.0, P, S, 0.0, AirMood.WARM_CAP, true)
	assert_almost_eq(m.ambient_energy, AirMood.AMBIENT_IN_AIR * AirMood.KINDL_SOFT_SHADE, 1e-6)

## Today's formulas, written out here so the numbers stay pinned.
func test_other_worlds_keep_todays_air():
	for air in [0.0, 0.3, 1.0]:
		for up in [-0.6, -0.1, 0.1, 0.6, 1.0]:
			for alt in [0.0, 100.0, 1500.0]:
				var m := AirMood.mood(air, up, P, S, alt)
				var why := "air %.1f sun %.1f alt %.0f" % [air, up, alt]
				var day := smoothstep(-0.10, 0.20, up)
				var dusk := 1.0 - clampf(absf(up) / 0.25, 0.0, 1.0)
				var high: Color = SpacePalette.NIGHT_SKY.lerp(P[&"sky_high"], day)
				var t := smoothstep(0.0, 0.6, air)
				var want_top: Color = SpacePalette.SPACE_SKY_TOP.lerp(high, t)
				assert_true((m.sky_top as Color).is_equal_approx(want_top), "sky_top " + why)
				assert_almost_eq(float(m.fog_density), 0.00004 * sqrt(air) * (1.0 + 3.0 * smoothstep(200.0, 3000.0, alt)), 1e-12, "fog " + why)
				assert_almost_eq(float(m.ambient_energy), lerpf(0.4, 0.9, t * day), 1e-9, "ambient " + why)
				assert_almost_eq(float(m.halo_deg), lerpf(1.0, 12.0, air * day), 1e-9, "halo " + why)
				assert_almost_eq(float(m.fog_sun_scatter), 0.25 * air * day, 1e-9, "scatter " + why)

func test_the_sun_keeps_its_true_day_in_kindls_air():
	# Just under the horizon and just over it.
	for up in [-0.1, 0.1]:
		var lit := AirMood.mood(1.0, up, P, S, 0.0, AirMood.WARM_CAP, true)
		var plain := AirMood.mood(1.0, up, P, S, 0.0, AirMood.WARM_CAP, false)
		assert_almost_eq(float(lit.halo_deg), float(plain.halo_deg), 1e-9, "halo at sun_up %s" % up)
		assert_almost_eq(float(lit.fog_sun_scatter), float(plain.fog_sun_scatter), 1e-9, "scatter at sun_up %s" % up)

## The day and night design §3: the mood says how much of the sun is the apparent one, and with no clock
## everything else in it is what it always was.
func test_no_clock_leaves_the_mood_unchanged():
	SunClock.clear()
	var m := _mood_at(1.0)
	var got: Dictionary = (m[0] as AirMood).last_mood
	var sys := SystemRecipe.from_seed(1)
	var star: Dictionary = SpacePalette.STARS[maxi(sys.star.star_palette, 0)]
	var want := AirMood.mood(1.0, 1.0, SpacePalette.WORLDS[6], star, 0.0, INF, false, AirMood.snow_sun_share(sys, null))
	for key: Variant in want:
		assert_eq(got.get(key), want[key], "%s is what it always was" % key)
	assert_false(got.has(&"apparent"), "one sun: no share of an apparent one")


## The sky beyond (space sky spec §5.3).

func test_no_air_shows_the_nebula_and_its_light():
	var m := AirMood.mood(0.0, 0.7, P, S)
	assert_almost_eq(m[&"nebula_show"], 1.0, 1e-6)
	assert_almost_eq(m[&"sky_light"], 1.0, 1e-6)

func test_thick_air_hides_the_nebula_on_a_default_world():
	for sun_up in [1.0, -1.0]:
		var m := AirMood.mood(1.0, sun_up, P, S)
		assert_almost_eq(m[&"nebula_show"], 0.0, 1e-6, "sun_up %.0f" % sun_up)
		assert_almost_eq(m[&"sky_light"], 0.0, 1e-6, "sun_up %.0f" % sun_up)

func test_the_nebula_leaves_with_the_top():
	var last := INF
	for i in 101:
		var air := i / 100.0
		var show: float = AirMood.mood(air, 0.5, P, S)[&"nebula_show"]
		assert_almost_eq(show, 1.0 - smoothstep(0.0, AirMood.TOP_FULL_AT, air), 1e-6, "air %.2f" % air)
		assert_true(show <= last + 1e-9, "never rises as the air thickens (air %.2f)" % air)
		last = show

func test_a_world_may_keep_the_nebula_in_its_air():
	var m := AirMood.mood(1.0, -1.0, P, S, 0.0, INF, false, -1.0, 0.4)
	assert_almost_eq(m[&"nebula_show"], 0.4, 1e-6)

func test_kindl_shade_keeps_the_sky_all_the_way_down():
	for air in [0.0, 0.3, 1.0]:
		var m := AirMood.mood(air, 0.5, P, S, 0.0, AirMood.WARM_CAP, true)
		assert_almost_eq(m[&"sky_light"], AirMood.LIT_SKY, 1e-6, "air %.1f" % air)

func test_a_share_near_zero_does_not_rebake_the_sky():
	var m := AirMood.mood(0.55, 1.0, P, S)
	var n := m.duplicate()
	n[&"nebula_show"] = m[&"nebula_show"] + AirMood.APPLY_STEP * 0.5
	n[&"sky_light"] = m[&"sky_light"] + AirMood.APPLY_STEP * 0.5
	assert_false(AirMood.differs(n, m, AirMood.APPLY_STEP))
	n[&"nebula_show"] = m[&"nebula_show"] + AirMood.APPLY_STEP * 2.0
	assert_true(AirMood.differs(n, m, AirMood.APPLY_STEP))

func test_leaving_lit_air_keeps_the_sky_source():
	var r := _rig()
	var env: Environment = r[0]
	AirMood.apply(AirMood.mood(1.0, 1.0, P, S, 0.0, AirMood.WARM_CAP, true), env, r[1], r[2])
	AirMood.apply(AirMood.mood(0.0, 1.0, P, S), env, r[1], r[2])
	assert_eq(env.ambient_light_source, Environment.AMBIENT_SOURCE_SKY)
	assert_almost_eq(env.ambient_light_sky_contribution, 1.0, 1e-6)

## Kindl's air (lit), thick, `sun_up` up, `altitude` metres over the ground, `forest` 0 to 1.
func _kindl(sun_up: float, altitude: float, forest: float) -> Dictionary:
	return AirMood.mood(1.0, sun_up, P, S, altitude, AirMood.WARM_CAP, true, 1.0, 0.0, forest)

func _rgb_distance(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()

func test_forest_zero_is_todays_mood_everywhere():
	for lit in [false, true]:
		for alt in [0.0, 500.0]:
			var today := AirMood.mood(1.0, 0.5, P, S, alt, AirMood.WARM_CAP, lit, 1.0)
			var zero := AirMood.mood(1.0, 0.5, P, S, alt, AirMood.WARM_CAP, lit, 1.0, 0.0, 0.0)
			assert_eq(zero, today, "lit %s, %.0f m" % [lit, alt])
	var kindl := _kindl(0.5, 0.0, 0.0)
	var want := AirMood.FOG_GROUND * AirMood.KINDL_HAZE \
		* (1.0 + AirMood.kindl_mist(rad_to_deg(asin(0.5))))
	assert_almost_eq(kindl.fog_density, want, want * 1e-6, "Kindl's own mist, unchanged")
	assert_almost_eq(kindl.fog_aerial, AirMood.FOG_AERIAL, 1e-6)

func test_forest_does_nothing_off_kindl_air():
	var a := AirMood.mood(1.0, 0.5, P, S, 0.0, INF, false, -1.0, 0.0, 1.0)
	var b := AirMood.mood(1.0, 0.5, P, S, 0.0, INF, false, -1.0, 0.0, 0.0)
	assert_eq(a, b)

func test_forest_thickens_fog_in_kindl_air():
	var none := _kindl(0.8, 0.0, 0.0)
	var half := _kindl(0.8, 0.0, 0.5)
	var full := _kindl(0.8, 0.0, 1.0)
	assert_gt(full.fog_density, none.fog_density * (1.0 + AirMood.KINDL_FOREST_FOG * 0.5))
	assert_gt(half.fog_density, none.fog_density)
	assert_lt(half.fog_density, full.fog_density)

func test_forest_raises_aerial_and_tints_toward_the_sky():
	var none := _kindl(0.8, 0.0, 0.0)
	var full := _kindl(0.8, 0.0, 1.0)
	assert_gt(full.fog_aerial, none.fog_aerial)
	var high: Color = P[&"sky_high"]
	assert_lt(_rgb_distance(full.fog_colour, high), _rgb_distance(none.fog_colour, high))

func test_forest_fades_with_altitude():
	var none := _kindl(0.8, AirMood.KINDL_FOREST_TOP, 0.0)
	var full := _kindl(0.8, AirMood.KINDL_FOREST_TOP, 1.0)
	assert_almost_eq(full.fog_density, none.fog_density, none.fog_density * 1e-6, "gone by the top")
	var mid_none := _kindl(0.8, AirMood.KINDL_FOREST_TOP * 0.5, 0.0)
	var mid_full := _kindl(0.8, AirMood.KINDL_FOREST_TOP * 0.5, 1.0)
	assert_gt(mid_full.fog_density, mid_none.fog_density)
	assert_lt(mid_full.fog_density / mid_none.fog_density, _kindl(0.8, 0.0, 1.0).fog_density / _kindl(0.8, 0.0, 0.0).fog_density)

func test_forest_fog_never_hides_everything():
	for sun_up in [-0.5, 0.0, 0.5, 1.0]:
		var d: float = _kindl(sun_up, 0.0, 1.0).fog_density
		assert_gt(d, 0.0)
		assert_lte(d, AirMood.KINDL_FOREST_DENSITY_CAP, "sun_up %.1f" % sun_up)

func test_forest_differs_is_seen():
	assert_true(AirMood.differs(_kindl(0.8, 0.0, 1.0), _kindl(0.8, 0.0, 0.0), AirMood.APPLY_STEP))

## An AirMood in a well (snow or not) with `sampler` for the forest, `air` and `altitude`; the sampler is in
## place before setup, so the first snap uses it. [mood, where].
func _forest_rig(snow: bool, sampler: Callable, air := 1.0, altitude := 0.0) -> Array:
	var r := _rig()
	var body := SystemBody.new()
	body.recipe = WorldRecipe.new()
	body.recipe.palette = 6
	if snow:
		body.recipe.archetype = WorldRecipe.Archetype.SNOW
	var where := _fake_where(body)
	where.set(&"air_now", air)
	where.set(&"altitude_now", altitude)
	var mood := AirMood.new()
	mood.forest_sampler = sampler
	add_child_autofree(mood)
	mood.setup(r[0], r[2], where, SystemRecipe.from_seed(1))
	return [mood, where]

func test_snap_takes_the_forest_at_once():
	var in_forest: AirMood = _forest_rig(true, func(_up): return 1.0)[0]
	var in_open: AirMood = _forest_rig(true, func(_up): return 0.0)[0]
	assert_almost_eq(in_forest.forest, 1.0, 1e-6, "no easing on a snap")
	assert_gt(in_forest.last_mood.fog_density, in_open.last_mood.fog_density)

func test_the_forest_eases_in_on_the_beat():
	var mood: AirMood = _forest_rig(true, func(_up): return 0.0)[0]
	mood.forest_sampler = func(_up): return 1.0
	mood._physics_process(AirMood.FOREST_EVERY)
	assert_gt(mood.forest, 0.0)
	assert_lt(mood.forest, 0.5, "not a snap")
	for i in 100:
		mood._physics_process(AirMood.FOREST_EVERY)
	assert_almost_eq(mood.forest, 1.0, 0.01)

func test_no_sampling_off_snow_or_with_no_air():
	var calls := [0]
	var count := func(_up):
		calls[0] += 1
		return 1.0
	var bare: AirMood = _forest_rig(false, count)[0]
	bare._physics_process(AirMood.FOREST_EVERY)
	var no_air: AirMood = _forest_rig(true, count, 0.0)[0]
	no_air._physics_process(AirMood.FOREST_EVERY)
	assert_eq(calls[0], 0, "never asked")
	assert_eq(bare.forest, 0.0)
	assert_eq(no_air.forest, 0.0)

func test_the_sampler_is_not_called_high_over_the_ground():
	var calls := [0]
	var count := func(_up):
		calls[0] += 1
		return 1.0
	var mood: AirMood = _forest_rig(true, count, 1.0, AirMood.KINDL_FOREST_TOP * 2.0)[0]
	mood._physics_process(AirMood.FOREST_EVERY)
	assert_eq(calls[0], 0)
	assert_eq(mood.forest, 0.0)

func test_forest_fog_glows_moonlit_at_night_and_not_by_day():
	var none := _kindl(-0.6, 0.0, 0.0)
	var full := _kindl(-0.6, 0.0, 1.0)
	var moon: Color = SpacePalette.FOREST_FOG_NIGHT
	assert_lt(_rgb_distance(full.fog_colour, moon), _rgb_distance(none.fog_colour, moon),
		"a sky gone black cannot light the fog: the forest's own moonlit colour does")
	var by_day: Color = _kindl(0.8, 0.0, 1.0).fog_colour
	var high: Color = P[&"sky_high"]
	var low: Color = _kindl(0.8, 0.0, 0.0).fog_colour
	assert_true(by_day.is_equal_approx(low.lerp(high, AirMood.KINDL_FOREST_TINT)), "by day it is the sky's, as before")

func test_forest_aerial_gives_way_to_the_fogs_own_colour_at_night():
	var none := _kindl(-0.6, 0.0, 0.0)
	var full := _kindl(-0.6, 0.0, 1.0)
	assert_lt(full.fog_aerial, none.fog_aerial,
		"aerial perspective takes the fog's colour from the sky, which is black at night")
