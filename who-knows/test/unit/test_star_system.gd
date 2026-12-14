extends GutTest

## The star system as you see it (the system skeleton spec §7): a proxy per
## body, placed for the focus, and the sun shining from the star.

var _universe: Universe
var _focus: Node3D
var _sun: DirectionalLight3D
var _system: StarSystem

func after_each():
	SunClock.clear()

func before_each():
	SunClock.clear()
	_universe = Universe.new()
	add_child_autofree(_universe)
	_focus = Node3D.new()
	add_child_autofree(_focus)
	_universe.set_focus(_focus)
	_sun = DirectionalLight3D.new()
	add_child_autofree(_sun)
	var recipe := SystemRecipe.from_seed(1337)
	_universe.origin = recipe.entry()
	_system = StarSystem.new()
	add_child_autofree(_system)
	_system.setup(recipe, _universe, _sun)

func test_every_body_has_a_proxy_placed_before_the_first_frame():
	assert_eq(_system.proxies.size(), _system.recipe.bodies.size())
	for p in _system.proxies:
		assert_lt(p.distance, INF)
		assert_lte(p.global_position.length(), BodyProxy.PROXY_AT + 1.0)

func test_the_sun_shines_from_the_star():
	var focus := _universe.to_universe(_focus.global_position)
	var from_star := focus.minus(_system.recipe.star.point).normalized()
	# A directional light shines along its -z.
	assert_almost_eq((-_sun.global_basis.z).dot(from_star), 1.0, 1e-5)
	var palette: Dictionary = SpacePalette.STARS[_system.recipe.star.star_palette]
	assert_eq(_sun.light_color, palette[&"light"])

func test_moving_the_focus_moves_the_sun():
	_focus.global_position = Vector3(0, 30000, 0)
	_system.place_all()
	var focus := _universe.to_universe(_focus.global_position)
	var from_star := focus.minus(_system.recipe.star.point).normalized()
	assert_almost_eq((-_sun.global_basis.z).dot(from_star), 1.0, 1e-5)

func test_the_star_is_the_one_unshaded_thing():
	var star := _system.proxy(&"star")
	var look := star.get_node("Far") as MeshInstance3D
	assert_eq((look.material_override as StandardMaterial3D).shading_mode, BaseMaterial3D.SHADING_MODE_UNSHADED)
	var planet := _system.proxy(_system.recipe.planets()[0].id)
	var p_look := planet.get_node("Far") as MeshInstance3D
	assert_eq((p_look.material_override as StandardMaterial3D).shading_mode, BaseMaterial3D.SHADING_MODE_PER_PIXEL)

func test_belts_and_dust_are_drawn_from_afar_and_follow_the_origin():
	assert_eq(_system.belts.size(), _system.recipe.belts.size())
	assert_not_null(_system.dust)
	for b in _system.belts:
		assert_true(b.is_in_group(Universe.EXTERIOR_SPACE))
		assert_eq(b.multimesh.instance_count, BeltLook.SLABS)
	var focus := _universe.to_universe(_focus.global_position)
	var belt := _system.belts[0]
	# Every slab within 28 km, and each along its true direction.
	for i in [0, 40, 80]:
		var t := AsteroidStream.unpack(belt.multimesh.buffer, i)
		assert_lte(t.origin.length(), BodyProxy.PROXY_AT + 1.0)
		var true_dir := belt.points[i].minus(focus).normalized()
		assert_almost_eq(t.origin.normalized().dot(true_dir), 1.0, 1e-5)

func test_a_ringed_planet_carries_its_ring():
	for p in _system.proxies:
		assert_eq(p.has_node("Ring"), p.body.ring != null, "%s" % p.body.id)

# --- the apparent sun and its handoff (the day and night design §2, §3) ---------

const KINDL := &"p3.m1"

## An AirMood over this system's whereabouts, writing to `_sun`.
func _air_mood() -> AirMood:
	var env := Environment.new()
	env.sky = Sky.new()
	env.sky.sky_material = ProceduralSkyMaterial.new()
	var mood := AirMood.new()
	add_child_autofree(mood)
	mood.setup(env, _sun, _system.whereabouts, _system.recipe, _system.halo)
	return mood

## Stands the focus `altitude` metres over Kindl's landing, the clock turned half a day.
func _stand_over_kindl(altitude: float) -> void:
	var k := _system.recipe.body(KINDL)
	var up := Vector3.UP
	for p in _system.recipe.places():
		if p.id == &"landing" and p.body_id == KINDL:
			up = p.dir()
	var ground := k.radius + _system.whereabouts.terrain_of(k).height_at(up)
	_universe.origin = k.point.plus(up * (ground + altitude))
	_focus.global_position = Vector3.ZERO

func _total_light() -> float:
	return _sun.light_energy + (_system.true_sun.light_energy if _system.true_sun.visible else 0.0)

func test_no_clock_hides_the_extra_sun():
	_stand_over_kindl(1.6)
	_system.place_all()
	assert_not_null(_system.virtual_sun)
	assert_not_null(_system.true_sun)
	assert_false(_system.virtual_sun.visible, "no clock, no apparent disc")
	assert_false(_system.true_sun.visible, "and no second light")
	var focus := _universe.to_universe(_focus.global_position)
	var from_star := focus.minus(_system.recipe.star.point).normalized()
	assert_almost_eq((-_sun.global_basis.z).dot(from_star), 1.0, 1e-5, "the main light aimed at the star")

func test_the_new_lights_follow_the_floating_origin_rules():
	assert_true(_system.true_sun.is_in_group(Universe.EXTERIOR_SPACE))
	assert_true(_system.virtual_sun.is_in_group(Universe.EXTERIOR_SPACE))
	assert_false(_system.true_sun.shadow_enabled, "the one shadowed light stays the main one")
	assert_eq(_system.true_sun.sky_mode, DirectionalLight3D.SKY_MODE_LIGHT_ONLY)

func test_on_the_ground_the_apparent_sun_alone_shines():
	SunClock.set_angle(KINDL, PI)
	var mood := _air_mood()
	_stand_over_kindl(1.6)
	mood.snap()
	_system.place_all()
	assert_true(_system.virtual_sun.visible, "the apparent disc is drawn")
	assert_false(_system.true_sun.visible, "the true star's light is off")
	var focus := _universe.to_universe(_focus.global_position)
	var apparent := SunClock.apparent_star(_system.recipe, focus)
	var from_apparent := focus.minus(apparent).normalized()
	assert_almost_eq((-_sun.global_basis.z).dot(from_apparent), 1.0, 1e-5, "the main light is aimed at the apparent sun")
	var true_far := _system.proxy(_system.recipe.star.id).get_node("Far") as GeometryInstance3D
	assert_false(true_far.visible, "the true star is not drawn on the ground of a world with a clock")

func test_mid_band_shows_both():
	SunClock.set_angle(KINDL, PI)
	var mood := _air_mood()
	var top := _system.recipe.body(KINDL).recipe.air_top()
	_stand_over_kindl(0.8 * top)
	mood.snap()
	_system.place_all()
	assert_true(_system.true_sun.visible, "the true star's light has come in")
	assert_true(_system.virtual_sun.visible, "the apparent disc has not gone")
	assert_gt(_sun.light_energy, 0.0)
	assert_gt(_system.true_sun.light_energy, 0.0)
	assert_almost_eq(_total_light(), SunClock.full_energy, SunClock.full_energy * 1e-6, "together they are one sun's worth")

func test_above_the_band_main_aims_at_the_true_star():
	SunClock.set_angle(KINDL, PI)
	var mood := _air_mood()
	var top := _system.recipe.body(KINDL).recipe.air_top()
	_stand_over_kindl(SunClock.HAND_TO * top + 100.0)
	mood.snap()
	_system.place_all()
	assert_false(_system.true_sun.visible, "the main light is the true star now")
	assert_false(_system.virtual_sun.visible, "the apparent disc is gone")
	var focus := _universe.to_universe(_focus.global_position)
	var from_star := focus.minus(_system.recipe.star.point).normalized()
	assert_almost_eq((-_sun.global_basis.z).dot(from_star), 1.0, 1e-3)
	assert_almost_eq(_sun.light_energy, SunClock.full_energy, SunClock.full_energy * 1e-6, "and carries all the light")

func test_total_light_is_continuous_across_the_band_and_the_well_edge():
	SunClock.set_angle(KINDL, PI)
	var mood := _air_mood()
	var k := _system.recipe.body(KINDL)
	var top_alt := k.well_radius - k.radius + 100.0
	var last := -1.0
	var most := 0.0
	for i in 61:
		_stand_over_kindl(top_alt * i / 60.0)
		mood.snap()
		_system.place_all()
		var total := _total_light()
		assert_gt(total, 0.0, "light at step %d" % i)
		if last >= 0.0:
			most = maxf(most, absf(total - last))
		last = total
	assert_lt(most, 0.15 * SunClock.full_energy, "no step changes the total by more than 15%")
