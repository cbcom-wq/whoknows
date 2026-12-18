extends GutTest

## WADIS-shine: on Kindl's night side the ground is lit by the planet hanging in
## its sky (docs/superpowers/specs/2026-11-29-snow-moon-design.md, the golden day
## and WADIS-shine). The spots are worked out here from SkyGeometry's terms, not
## read from the game: WADIS-night is the point facing WADIS turned 45° away from
## the sun, dark the point facing away from WADIS, day Kindl's landing.

var _system: SystemRecipe
var _universe: Universe
var _focus: Node3D
var _where: Whereabouts
var _sun: DirectionalLight3D
var _shine: PlanetShine

func after_each():
	SunClock.clear()

func before_each():
	SunClock.clear()
	_system = SystemRecipe.from_seed(1337)
	_universe = Universe.new()
	add_child_autofree(_universe)
	_focus = Node3D.new()
	add_child_autofree(_focus)
	_universe.focus = _focus
	_where = Whereabouts.new()
	add_child_autofree(_where)
	_where.setup(_system, _universe)
	_sun = DirectionalLight3D.new()
	_sun.light_cull_mask = 1 | ExteriorBuilder.OWN_HULL_LAYER | Avatar.HANDS_LAYER | BodyProxy.FAR_VISUAL_LAYER
	add_child_autofree(_sun)
	_shine = PlanetShine.new()
	add_child_autofree(_shine)
	_shine.setup(_where, _system, _sun)

func _kindl() -> SystemBody:
	return _system.body(&"p3.m1")

func _wadis() -> SystemBody:
	return _system.body(&"p3")

## The focus `over` metres above Kindl's ground in direction `up`.
func _stand(body: SystemBody, up: Vector3, over: float) -> UniversePoint:
	var terrain := WorldTerrain.new(body.recipe)
	var at := body.point.plus(up * (terrain.radius + terrain.height_at(up) + over))
	_universe.origin = at
	_focus.global_position = Vector3.ZERO
	_shine.tick()
	return at

func _night_dir() -> Vector3:
	var k := _kindl()
	var to_wadis := _wadis().point.minus(k.point).normalized()
	var to_sun := _system.star.point.minus(k.point).normalized()
	var axis := to_wadis.cross(to_sun).normalized()
	return to_wadis.rotated(axis, -PI / 4.0)

func _landing_dir() -> Vector3:
	for p in _system.places():
		if p.id == &"landing" and p.body_id == &"p3.m1":
			return p.dir()
	return Vector3.ZERO

func test_strength_is_zero_with_the_planet_down_in_day_and_at_the_edge_of_reach():
	assert_eq(PlanetShine.strength(0.5, -5.0, -0.5, 0.2), 0.0, "the planet under the horizon")
	assert_eq(PlanetShine.strength(0.5, 30.0, 0.5, 0.2), 0.0, "full day")
	assert_eq(PlanetShine.strength(0.5, 30.0, -0.5, 1.0), 0.0, "at the edge of its reach")

func test_strength_is_full_with_the_planet_up_and_the_sun_down():
	var sun_down := sin(deg_to_rad(-30.0))
	assert_almost_eq(PlanetShine.strength(0.4, 30.0, sun_down, 0.2), PlanetShine.SHINE * 0.4, 1e-6)

## Task 11b fix round: the stronger, cooler shine is Kindl's alone.
func test_a_snow_world_gets_the_stronger_shine_and_others_keep_today_s():
	var sun_down := sin(deg_to_rad(-30.0))
	assert_eq(PlanetShine.SHINE, 0.5, "today's strength")
	assert_almost_eq(PlanetShine.strength(0.4, 30.0, sun_down, 0.2), 0.5 * 0.4, 1e-6, "elsewhere")
	assert_almost_eq(PlanetShine.strength(0.4, 30.0, sun_down, 0.2, true), PlanetShine.SNOW_SHINE * 0.4, 1e-6, "on snow")
	assert_gt(PlanetShine.SNOW_SHINE, PlanetShine.SHINE)

func test_a_snow_worlds_shine_is_desaturated_and_cool_and_others_are_unchanged():
	var ground: Color = SpacePalette.WORLDS[SpacePalette.DESERT_PALETTE][&"ground_low"]
	var light: Color = SpacePalette.STARS[0][&"light"]
	var cool: Color = SpacePalette.WORLDS[SpacePalette.SNOW_PALETTE][&"dust"]
	assert_eq(PlanetShine.colour(ground, light), ground * light, "elsewhere: the ground times the light")
	var snow := PlanetShine.colour(ground, light, cool)
	assert_ne(snow, ground * light)
	assert_lt(snow.s, (ground * light).s * 0.5, "far less saturated")
	assert_gt(snow.b, snow.r, "cool: bluer than red")
	assert_lt(snow.get_luminance(), 0.8, "dim")

func test_the_shine_on_kindl_uses_the_snow_values():
	_stand(_kindl(), _night_dir(), 1.6)
	var star_look: Dictionary = SpacePalette.STARS[maxi(_system.star.star_palette, 0)]
	var ground: Color = SpacePalette.WORLDS[_wadis().recipe.palette][&"ground_low"]
	var cool: Color = SpacePalette.WORLDS[_kindl().recipe.palette][&"dust"]
	assert_true(_shine.light_color.is_equal_approx(PlanetShine.colour(ground, star_look[&"light"], cool)))

func test_the_spots_are_what_they_say():
	var k := _kindl()
	var eye := _stand(k, _night_dir(), 1.6)
	var up := _night_dir()
	assert_gt(SkyGeometry.elevation_deg(up, _wadis().point.minus(eye)), 30.0, "WADIS high at the night spot")
	assert_lt(SkyGeometry.elevation_deg(up, _system.star.point.minus(eye)), -20.0, "the sun well down")
	assert_gt(SkyGeometry.lit_share(eye, _wadis().point, _system.star.point), 0.2, "WADIS partly lit")

func test_on_the_night_side_it_shines_from_wadis():
	var eye := _stand(_kindl(), _night_dir(), 1.6)
	assert_true(_shine.visible, "lit by WADIS")
	assert_gt(_shine.light_energy, 0.0)
	var from_wadis := eye.minus(_wadis().point).normalized()
	var forward: Vector3 = -_shine.global_basis.z
	assert_almost_eq(forward.dot(from_wadis), 1.0, 1e-4, "it points from WADIS at you")

func test_it_is_dark_where_wadis_is_down_and_off_by_day():
	_stand(_kindl(), -_wadis().point.minus(_kindl().point).normalized(), 1.6)
	assert_false(_shine.visible, "the far side, WADIS under the horizon")
	assert_ne(_landing_dir(), Vector3.ZERO, "Kindl has its landing")
	_stand(_kindl(), _landing_dir(), 1.6)
	assert_false(_shine.visible, "the landing, by day")

func test_on_wadis_itself_it_is_off():
	var w := _wadis()
	var at := w.point.plus(_kindl().point.minus(w.point).normalized() * (w.radius + 500.0))
	_universe.origin = at
	_focus.global_position = Vector3.ZERO
	_shine.tick()
	assert_false(_shine.visible)

func test_it_fades_as_you_climb():
	_stand(_kindl(), _night_dir(), 1.6)
	var ground: float = _shine.light_energy
	_stand(_kindl(), _night_dir(), 30000.0)
	assert_true(_shine.visible)
	assert_gt(_shine.light_energy, 0.0, "still lit 30 km up")
	assert_lt(_shine.light_energy, ground, "but dimmer than on the ground")

func test_it_lights_the_outside_only_and_casts_no_shadow():
	assert_eq(_shine.light_cull_mask & InteriorKit.LAYER, 0, "never the interior")
	assert_eq(_shine.light_cull_mask & BodyProxy.FAR_VISUAL_LAYER, 0, "never a far mesh")
	assert_eq(_shine.light_cull_mask, _sun.light_cull_mask & ~BodyProxy.FAR_VISUAL_LAYER, "the sun's otherwise")
	assert_false(_shine.shadow_enabled)
	assert_eq(_shine.sky_mode, DirectionalLight3D.SKY_MODE_LIGHT_ONLY, "no second sun drawn in the sky")
	assert_true(_shine.is_in_group(Universe.EXTERIOR_SPACE))

## Round 2: tick() passes snow through, so Kindl's light_energy follows SNOW_SHINE and a
## non-snow moon's SHINE (the same spot, only the archetype changed).
func test_tick_uses_the_snow_strength_on_snow_and_the_plain_one_elsewhere():
	var k := _kindl()
	_stand(k, _night_dir(), 1.6)
	assert_eq(k.recipe.archetype, WorldRecipe.Archetype.SNOW)
	var snow_energy: float = _shine.light_energy
	assert_gt(snow_energy, 0.0)
	k.recipe.archetype = WorldRecipe.Archetype.ROLLING
	_shine.tick()
	var plain_energy: float = _shine.light_energy
	assert_gt(plain_energy, 0.0)
	assert_almost_eq(snow_energy / plain_energy, PlanetShine.SNOW_SHINE / PlanetShine.SHINE, 1e-4)

## The day and night design §2: WADIS-shine follows the apparent sun, so a turned night lights the landing.
func test_shine_follows_the_apparent_sun():
	var k := _kindl()
	var up := _landing_dir()
	_stand(k, up, 1.6)
	assert_false(_shine.visible, "today: the landing, by day, no shine")
	var turned := -1.0
	for deg in range(0, 360, 5):
		SunClock.set_angle(k.id, deg_to_rad(float(deg)))
		var eye := _stand(k, up, 1.6)
		var sun_el := SkyGeometry.elevation_deg(up, SunClock.apparent_star(_system, eye).minus(eye))
		if sun_el < -20.0 and _shine.visible:
			turned = float(deg)
			break
	assert_gte(turned, 0.0, "some turn of the clock has the apparent sun well down and WADIS shining")
	assert_gt(_shine.light_energy, 0.0)
	SunClock.clear()
	_stand(k, up, 1.6)
	assert_false(_shine.visible, "cleared, it is today's: dark by day")
