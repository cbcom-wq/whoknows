class_name AirMood
extends Node
## The outside's sky, haze and light follow how thick the air is (desert-world
## spec §6.2-§6.3). With no air it is today's space exactly; as the air thickens
## the horizon fills first, then the top, the haze comes up, the sun warms and
## its halo widens. At night the sky goes to NIGHT_SKY, at dusk the horizon warms.
##
## It writes the outside's WorldEnvironment (the chase view and the canopy
## feed). That may change freely now: the interior camera carries its own
## environment (ship_interior.tres), so the cabin's look is untouched. Every
## colour comes from SpacePalette; this file names none.
##
## With no air (the mood's fog off) the sky is today's: unturned, the light in
## it (SKY_MODE_LIGHT_AND_SKY), so its own SPACE_HALO_DEG sun glow sits on the
## star, and StarHalo hidden. In air the sky turns onto the local up; the
## engine hands the sky shader the light's way unturned by sky_rotation, so the
## sky's own glow would sit as far off the star as the sky turned. There the
## light is taken out of the sky (SKY_MODE_LIGHT_ONLY) and StarHalo glows on the
## star instead. The turn and the mode change together, and only when the fog
## flips or the up has turned, so the sky is not baked again each tick.
##
## The sky is SpaceSky's (space sky spec): today's air and sun, plus the sky
## beyond, the painted nebula, which shows in space, leaves with the air and is
## read back through the sky's turn (universe_turn) so it never turns with it.

## No air: the values flight_test.gd always gave the outside.
const SPACE_AMBIENT_ENERGY := 0.4
const SPACE_BLOOM := 0.05
const SPACE_HALO_DEG := 1.0

## The air at which the horizon, and then the top, reach the world's sky.
const HORIZON_FULL_AT := 0.25
const TOP_FULL_AT := 0.6

## Haze: density per metre at full air, how much of the horizon colour shows
## in the distance, and how much the sun scatters through it by day.
const FOG_GROUND := 0.00004
const FOG_AERIAL := 0.5
const SUN_SCATTER := 0.25

## The haze thickens as you climb (wadis-land spec 8.6): from HAZE_FROM metres
## over the surface the density grows, smoothly, to 1 + HAZE_CLIMB times the
## ground's by HAZE_TO. It still goes with the air, so none at the edge of space.
const HAZE_FROM := 200.0
const HAZE_TO := 3000.0
const HAZE_CLIMB := 3.0

## How far the air washes a far world toward the sky colour at full air
## (tuned from Task 6's renders of Kindl from Wadoo's pad: 0.45 turned the moon a
## flat pink; 0.3 keeps its relief and a pale slate cast, 0.65 a glowing disc). By
## night the colour is the night sky's.
const FAR_WASH := 0.3

## The middle look (the snow moon spec 7.6), in Kindl's air: the sky lights the
## shade (LIT_SKY of it at full air), tone is ACES and the glow is added over
## HDR light. Starting values, tuned at the switch's renders. Levels are the
## editor's, 1 to 7.
const LIT_SKY := 1.0
const FILMIC_EXPOSURE := 0.75
const FILMIC_WHITE := 6.0
const FILMIC_GLOW := 0.35
const FILMIC_GLOW_LEVELS := [1, 2, 3, 4, 5]
const FILMIC_THRESHOLD := 1.0
## Today's outside: linear tone, screen glow (flight_test.gd's OUTSIDE_GLOW_* are
## these).
const TODAY_GLOW := 0.6
const TODAY_GLOW_BLEND := Environment.GLOW_BLEND_MODE_SCREEN
const TODAY_GLOW_LEVELS := [3, 5]
const TODAY_THRESHOLD := 1.0

const AMBIENT_IN_AIR := 0.9
const BLOOM_IN_AIR := 0.02
const HALO_DEG := 12.0

## The sun reddens low in thick air and thins a little in it.
const SUN_WARMTH := 0.6
const SUN_IN_AIR := 0.9
## On snow the sun's colour never whitens past what it is at 30° up (sin 30°):
## the day stays golden however high it climbs (the snow moon spec). Only its
## colour is held; the day, the dusk, the sky and the haze follow the true sun.
const WARM_CAP := 0.5
## And the star's light itself is turned this far toward SpacePalette.SNOW_SUN there, so
## the snow reads cream in the sun and not tan, from orbit as on the ground.
const SNOW_SUN_SHARE := 0.85
## Out in space the share fades with the distance to the nearest snow moon: full within
## SNOW_SUN_NEAR radii of its centre, gone by SNOW_SUN_FAR (so Kindl from orbit is cream too, and
## everywhere else the star's light is exactly today's).
const SNOW_SUN_NEAR := 3.0
const SNOW_SUN_FAR := 8.0

## Day comes in over sun_up from DAY_FROM to DAY_TO; dusk is the band round the
## horizon, warming the horizon by DUSK_WARMTH.
const DAY_FROM := -0.10
const DAY_TO := 0.20
const DUSK_BAND := 0.25
const DUSK_WARMTH := 0.5

## Kindl's air reads as air (look D, chosen by the owner on 2026-12-06 after playing it airless).
## Only where `mood()` is `lit`; every other world keeps today's values exactly. Kindl is small, so
## its air is thin to the eye and the horizon dips far: the numbers below bring back what the
## size takes away.
## Haze to Kindl's scale: the density is this many times a big world's, so the far hills fade.
const KINDL_HAZE := 10.0
## Low mist: near the ground the haze is a further 1 + KINDL_MIST times as thick, falling away
## smoothly to nothing at KINDL_MIST_TOP metres, so valleys and lakes sit in a soft low band.
const KINDL_MIST := 2.5
const KINDL_MIST_TOP := 120.0
## Kindl does not spin, so night comes by walking east: the mist thickens as the true sun sinks
## below the horizon, from KINDL_MIST at 0 degrees to KINDL_MIST_NIGHT by 12 degrees down.
const KINDL_MIST_NIGHT := 4.0
const KINDL_MIST_NIGHT_DEG := 12.0
## Forest fog (docs/superpowers/specs/2026-12-17-kindl-forest-fog-design.md): where Kindl's forest stands
## round the eye (`forest`, 0 to 1, from ForestFog) the haze is a further 1 + KINDL_FOREST_FOG times as thick
## (trunks gone by roughly 50 m at the full value), the aerial perspective comes up to KINDL_FOREST_AERIAL
## by day (aerial perspective takes the fog's colour from the sky, so at night it gives way to the fog's own),
## and the fog's colour moves KINDL_FOREST_TINT of the way to the sky's high colour. It is gone by
## KINDL_FOREST_TOP metres over the ground, and the haze never passes KINDL_FOREST_DENSITY_CAP per metre, so
## the forest is never a wall. First guesses, tuned from renders against the Krampus concept.
const KINDL_FOREST_FOG := 20.0
const KINDL_FOREST_AERIAL := 1.0
const KINDL_FOREST_TINT := 0.8
## At night the forest's fog moves this far (at the full forest) toward SpacePalette.FOREST_FOG_NIGHT.
const KINDL_FOREST_NIGHT := 1.0
const KINDL_FOREST_TOP := 150.0
const KINDL_FOREST_DENSITY_CAP := 0.08

## Kindl's low-mist factor for a sun `sun_elevation_deg` degrees above the horizon (negative: below).
static func kindl_mist(sun_elevation_deg: float) -> float:
	return lerpf(KINDL_MIST, KINDL_MIST_NIGHT, smoothstep(0.0, -KINDL_MIST_NIGHT_DEG, sun_elevation_deg))
## Twilight sky: on a small world the horizon dips about 34 degrees at the top of the air, so the
## air overhead stays sunlit after the sun has left your horizon. The sky's day starts
## TWILIGHT_DIP earlier (in sun_up) and ends TWILIGHT_LATE later, and its dusk warmth centres
## half a dip below the horizon, TWILIGHT_DUSK_BAND wide. Only the sky colours, ambient and sky
## light use it; the sun's own halo and its scatter in the haze keep the true day.
const TWILIGHT_DIP := 0.29
const TWILIGHT_LATE := 0.15
const TWILIGHT_DUSK_BAND := 0.55
## Soft shade: the sky lights the shade this many times as strongly as in other air, so shadows
## on snow stay blue and open and not black.
const KINDL_SOFT_SHADE := 1.8

## How often it looks, how far a value must move to be written, and how far
## the local up must turn to turn the sky.
const APPLY_EVERY := 0.1
const APPLY_STEP := 0.004
const TURN_STEP := deg_to_rad(0.2)
## How often the forest round the eye is looked at (it is eased in between), seconds.
const FOREST_EVERY := 0.5

var last_mood: Dictionary = {}
## The forest-ness the fog follows now, 0 to 1 (ForestFog), eased toward `_forest_goal`.
var forest := 0.0
## `(up: Vector3) -> float`: the share of forest at the focus, 0 to 1. Unset, the real one reads
## the well's terrain; tests put their own in.
var forest_sampler: Callable

var _env: Environment
var _sky: ShaderMaterial
var _sun: DirectionalLight3D
var _halo: StarHalo
var _where: Whereabouts
var _system: SystemRecipe
var _since := 0.0
var _forest_since := 0.0
var _forest_goal := 0.0
## The up the sky is turned onto (zero: unturned), and whether it was turned
## for air.
var _turned_up := Vector3.ZERO
var _sky_in_air := false

func setup(env: Environment, sun: DirectionalLight3D, whereabouts: Whereabouts, system: SystemRecipe,
		halo: StarHalo = null) -> void:
	_env = env
	_sky = env.sky.sky_material as ShaderMaterial
	assert(_sky != null, "AirMood.setup: the outside's sky must be SpaceSky.material() (a ShaderMaterial)")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_sun = sun
	_halo = halo
	_where = whereabouts
	_system = system
	env.sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_sky_affect = 0.0
	snap()

## Applies the mood for where the focus is now, at once.
func snap() -> void:
	if _env == null:
		return
	forest = _forest_target()
	_forest_goal = forest
	_forest_since = 0.0
	last_mood = _now()
	apply(last_mood, _env, _sky, _sun, _halo)
	_turn_sky()
	_since = 0.0

func _physics_process(delta: float) -> void:
	if _env == null:
		return
	_since += delta
	if _since < APPLY_EVERY:
		return
	var dt := _since
	_since = 0.0
	_forest_since += dt
	if _forest_since >= FOREST_EVERY:
		_forest_since = 0.0
		_forest_goal = _forest_target()
	forest = ForestFog.ease_toward(forest, _forest_goal, dt)
	var m := _now()
	if differs(m, last_mood, APPLY_STEP):
		last_mood = m
		apply(m, _env, _sky, _sun, _halo)
	var in_air := _in_air()
	var up := _where.up() if in_air else Vector3.ZERO
	if in_air != _sky_in_air or up.is_zero_approx() != _turned_up.is_zero_approx() \
			or (not up.is_zero_approx() and up.angle_to(_turned_up) > TURN_STEP):
		_turn_sky()

func _now() -> Dictionary:
	var b := _where.well()
	var palette: Dictionary = SpacePalette.WORLDS[0]
	if b != null and b.recipe != null:
		palette = SpacePalette.WORLDS[b.recipe.palette]
	var star_index := _system.star.star_palette if _system != null and _system.star != null else 0
	var star: Dictionary = SpacePalette.STARS[maxi(star_index, 0)]
	var altitude := _where.altitude()
	var snow := b != null and b.recipe != null and b.recipe.archetype == WorldRecipe.Archetype.SNOW
	var share := SNOW_SUN_SHARE if snow else snow_sun_share(_system, _focus_point())
	return mood(_where.air(), _where.sun_up(), palette, star, altitude if is_finite(altitude) else 0.0,
		WARM_CAP if snow else INF, snow, share, 0.0, forest)

## The share of forest at the focus now: 0 unless the focus is in a snow world's air within
## KINDL_FOREST_TOP of its ground; else `forest_sampler`'s, or by default the share of the eye's own
## point and a ring round it (ForestFog) that the well's terrain says stand in forest.
func _forest_target() -> float:
	var b := _where.well()
	if b == null or b.recipe == null or b.recipe.archetype != WorldRecipe.Archetype.SNOW:
		return 0.0
	if _where.air() <= 0.001 or _where.altitude() >= KINDL_FOREST_TOP:
		return 0.0
	if forest_sampler.is_valid():
		return clampf(float(forest_sampler.call(_where.up())), 0.0, 1.0)
	var terrain := _where.terrain_of(b)
	if terrain == null:
		return 0.0
	var inside := func(d: Vector3) -> bool:
		return terrain.may_be_forest(d) and terrain.in_forest(d, terrain.slope_at(d))
	return ForestFog.share(inside, _where.up(), terrain.radius)

func _focus_point() -> UniversePoint:
	var u := _where.universe
	if u == null or not is_instance_valid(u.focus) or not u.focus.is_inside_tree():
		return null
	return u.to_universe(u.focus.global_position)

## How far the star's light is turned toward SNOW_SUN at `at`, by the distance to the nearest
## snow moon of `system`: SNOW_SUN_SHARE within SNOW_SUN_NEAR radii of it, 0 from SNOW_SUN_FAR
## out (and with no `at`).
static func snow_sun_share(system: SystemRecipe, at: UniversePoint) -> float:
	if system == null or at == null:
		return 0.0
	var best := 0.0
	for b in system.bodies:
		if b.kind != SystemBody.Kind.MOON or b.recipe == null \
				or b.recipe.archetype != WorldRecipe.Archetype.SNOW:
			continue
		var radii := at.minus(b.point).length() / b.radius
		best = maxf(best, SNOW_SUN_SHARE * (1.0 - smoothstep(SNOW_SUN_NEAR, SNOW_SUN_FAR, radii)))
	return best

## Whether the mood last applied has air (its haze on).
func _in_air() -> bool:
	return bool(last_mood.get(&"fog", false))

## The sky as the air has it: in air, turned onto the local up with the light
## out of it; with none, today's, unturned with the light in it.
func _turn_sky() -> void:
	_sky_in_air = _in_air()
	_turned_up = _where.up() if _sky_in_air else Vector3.ZERO
	_env.sky_rotation = sky_basis(_turned_up).get_euler()
	_sky.set_shader_parameter(&"universe_turn", sky_basis(_turned_up))
	var mode := DirectionalLight3D.SKY_MODE_LIGHT_ONLY if _sky_in_air else DirectionalLight3D.SKY_MODE_LIGHT_AND_SKY
	if _sun.sky_mode != mode:
		_sun.sky_mode = mode

## Everything the outside shows for `air` and `sun_up` (spec §6.2), worked out
## from the world's `palette` and the `star`'s, `altitude` metres over its
## surface (the haze thickens with it). The sun's colour warms as if it were no
## higher than `warm_up` (WARM_CAP on snow; INF, no cap, elsewhere). `lit` takes
## the middle look in its air (on snow): the sky's light in the shade, with
## filmic tone and HDR glow where the fog is on. `snow_sun` is the share of the star's light
## turned toward SNOW_SUN (negative: SNOW_SUN_SHARE if `lit`, else none).
## The sky beyond (space sky spec §5.3) shows in full with no air and leaves
## with the top's black, to `nebula_in_air` in thick air (0: none, as on every
## world today; a world's sheet may ask for more). The sky's light in the shade
## (`sky_light`, the ambient's sky contribution) is 1 with no air and goes the
## same way to the world's own: LIT_SKY in Kindl's air, 0 (today's colour
## ambient) elsewhere, so Kindl's shade never dips at the edge of its air.
static func mood(air: float, sun_up: float, palette: Dictionary, star: Dictionary,
		altitude := 0.0, warm_up := INF, lit := false, snow_sun := -1.0,
		nebula_in_air := 0.0, forest := 0.0) -> Dictionary:
	var day := smoothstep(DAY_FROM, DAY_TO, sun_up)
	var dusk := 1.0 - clampf(absf(sun_up) / DUSK_BAND, 0.0, 1.0)
	var sun_day := day
	var haze := FOG_GROUND * sqrt(air) * (1.0 + HAZE_CLIMB * smoothstep(HAZE_FROM, HAZE_TO, altitude))
	var shade := AMBIENT_IN_AIR
	var f := 0.0
	if lit:
		day = smoothstep(DAY_FROM - TWILIGHT_DIP, DAY_TO + TWILIGHT_LATE, sun_up)
		dusk = 1.0 - clampf(absf(sun_up + TWILIGHT_DIP * 0.5) / TWILIGHT_DUSK_BAND, 0.0, 1.0)
		haze *= KINDL_HAZE * (1.0 + kindl_mist(rad_to_deg(asin(clampf(sun_up, -1.0, 1.0)))) * (1.0 - smoothstep(0.0, KINDL_MIST_TOP, altitude)))
		f = clampf(forest, 0.0, 1.0) * (1.0 - smoothstep(0.0, KINDL_FOREST_TOP, altitude))
		haze = minf(haze * (1.0 + KINDL_FOREST_FOG * f), KINDL_FOREST_DENSITY_CAP)
		shade *= KINDL_SOFT_SHADE
	var high: Color = SpacePalette.NIGHT_SKY.lerp(palette[&"sky_high"], day)
	var low: Color = SpacePalette.NIGHT_SKY.lerp(palette[&"sky_low"], day) \
		.lerp(SpacePalette.DUSK, dusk * DUSK_WARMTH * day)
	var h := smoothstep(0.0, HORIZON_FULL_AT, air)
	var t := smoothstep(0.0, TOP_FULL_AT, air)
	var horizon: Color = SpacePalette.SPACE_SKY_HORIZON.lerp(low, h)
	var sun_light: Color = star[&"light"]
	var share := snow_sun if snow_sun >= 0.0 else (SNOW_SUN_SHARE if lit else 0.0)
	if share > 0.0:
		sun_light = sun_light.lerp(SpacePalette.SNOW_SUN, share)
	return {
		&"sky_top": SpacePalette.SPACE_SKY_TOP.lerp(high, t),
		&"sky_horizon": horizon,
		&"ground_horizon": horizon,
		&"ground_bottom": SpacePalette.SPACE_GROUND_BOTTOM.lerp(low, h),
		&"halo_deg": lerpf(SPACE_HALO_DEG, HALO_DEG, air * sun_day),
		&"fog": air > 0.001,
		&"fog_density": haze,
		&"fog_colour": low.lerp(high, KINDL_FOREST_TINT * f) \
			.lerp(SpacePalette.FOREST_FOG_NIGHT, KINDL_FOREST_NIGHT * f * (1.0 - day)),
		&"far_wash": FAR_WASH * air,
		&"fog_aerial": lerpf(FOG_AERIAL * h, KINDL_FOREST_AERIAL * day, f),
		&"fog_sun_scatter": SUN_SCATTER * air * sun_day,
		&"ambient_colour": SpacePalette.AMBIENT.lerp(high, t),
		&"ambient_energy": lerpf(SPACE_AMBIENT_ENERGY, shade, t * day),
		&"bloom": lerpf(SPACE_BLOOM, BLOOM_IN_AIR, t),
		&"sun_colour": sun_light.lerp(SpacePalette.SUN_LOW, air * SUN_WARMTH * (1.0 - clampf(minf(sun_up, warm_up), 0.0, 1.0))),
		&"sun_energy": float(star[&"energy"]) * lerpf(1.0, SUN_IN_AIR, air),
		&"sky_light": lerpf(1.0, LIT_SKY if lit else 0.0, t),
		&"nebula_show": lerpf(1.0, nebula_in_air, t),
		&"filmic": lit and air > 0.001,
	}

## The shortest turn taking Vector3.UP onto `up`; none for a zero `up`.
static func sky_basis(up: Vector3) -> Basis:
	if up.is_zero_approx():
		return Basis.IDENTITY
	var u := up.normalized()
	var d := Vector3.UP.dot(u)
	if d > 0.999999:
		return Basis.IDENTITY
	if d < -0.999999:
		return Basis(Vector3.RIGHT, PI)
	return Basis(Quaternion(Vector3.UP, u))

## Moods' shares, 0 to 1, that go to 0 in air: compared by `step` itself, as
## a colour channel is, never by their own size (so a share near 0 does not
## re-bake the sky at every breath of air).
const SHARES: Array[StringName] = [&"nebula_show", &"sky_light"]

## True when `b` is empty, the haze switched, a colour channel or a share moved
## by more than `step`, or any other number by more than `step` of its own size
## (so a fog density of 4e-5 still counts).
static func differs(a: Dictionary, b: Dictionary, step: float) -> bool:
	if b.is_empty():
		return true
	for key in a:
		var x: Variant = a[key]
		var y: Variant = b.get(key)
		if x is bool:
			if x != y:
				return true
		elif x is Color:
			var c: Color = y
			if absf(x.r - c.r) > step or absf(x.g - c.g) > step or absf(x.b - c.b) > step:
				return true
		elif key in SHARES:
			if absf(x - y) > step:
				return true
		else:
			if absf(x - y) > step * maxf(absf(x), absf(y)):
				return true
	return false

## Writes every part of `m` where it lives; the star's `halo`, if given, glows
## halo_deg / HALO_DEG strong, and not at all with no air (today's space).
static func apply(m: Dictionary, env: Environment, sky: ShaderMaterial, sun: DirectionalLight3D,
		halo: StarHalo = null) -> void:
	if halo != null:
		halo.set_strength(float(m[&"halo_deg"]) / HALO_DEG if m[&"fog"] else 0.0)
	sky.set_shader_parameter(&"sky_top_color", m[&"sky_top"])
	sky.set_shader_parameter(&"sky_horizon_color", m[&"sky_horizon"])
	sky.set_shader_parameter(&"ground_horizon_color", m[&"ground_horizon"])
	sky.set_shader_parameter(&"ground_bottom_color", m[&"ground_bottom"])
	sky.set_shader_parameter(&"sun_angle_max", m[&"halo_deg"])
	sky.set_shader_parameter(&"nebula_show", m[&"nebula_show"])
	env.fog_enabled = m[&"fog"]
	env.fog_density = m[&"fog_density"]
	env.fog_light_color = m[&"fog_colour"]
	env.fog_aerial_perspective = m[&"fog_aerial"]
	env.fog_sun_scatter = m[&"fog_sun_scatter"]
	BodyLook.set_far_wash(m[&"fog_colour"], m[&"far_wash"])
	_apply_look(m, env)
	env.ambient_light_color = m[&"ambient_colour"]
	env.ambient_light_energy = m[&"ambient_energy"]
	env.glow_bloom = m[&"bloom"]
	sun.light_color = m[&"sun_colour"]
	sun.light_energy = m[&"sun_energy"]

## The tone and the glow's mode, which flip together, and only when the look
## does (the tone cannot blend). The ambient's source is the sky everywhere
## (space sky spec §5.2); how much the sky gives follows the air smoothly.
static func _apply_look(m: Dictionary, env: Environment) -> void:
	var filmic: bool = m[&"filmic"]
	var was := env.tonemap_mode == Environment.TONE_MAPPER_ACES
	if filmic != was:
		env.tonemap_mode = Environment.TONE_MAPPER_ACES if filmic else Environment.TONE_MAPPER_LINEAR
		env.tonemap_exposure = FILMIC_EXPOSURE if filmic else 1.0
		env.tonemap_white = FILMIC_WHITE if filmic else 1.0
		env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE if filmic else TODAY_GLOW_BLEND
		env.glow_intensity = FILMIC_GLOW if filmic else TODAY_GLOW
		env.glow_hdr_threshold = FILMIC_THRESHOLD if filmic else TODAY_THRESHOLD
		var on: Array = FILMIC_GLOW_LEVELS if filmic else TODAY_GLOW_LEVELS
		for i in 7:
			env.set_glow_level(i, 1.0 if (i + 1) in on else 0.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = m[&"sky_light"]
