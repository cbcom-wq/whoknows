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

## The angle (degrees) between the main light's aim and the way from the apparent star.
func _off_apparent() -> float:
	var focus := _universe.to_universe(_focus.global_position)
	var from_apparent := focus.minus(SunClock.apparent_star(_system.recipe, focus)).normalized()
	return rad_to_deg((-_sun.global_basis.z).angle_to(from_apparent))

## The proxies of the bodies that are not the star, Kindl or WADIS.
func _far_proxies() -> Array[BodyProxy]:
	var out: Array[BodyProxy] = []
	for p in _system.proxies:
		if p.body.id not in [&"star", KINDL, &"p3"] and p.body.kind != SystemBody.Kind.STAR:
			out.append(p)
	return out

func test_no_clock_draws_no_extra_sun():
	_stand_over_kindl(1.6)
	_system.place_all()
	assert_not_null(_system.virtual_sun)
	assert_false(_system.virtual_sun.visible, "no clock, no apparent disc")
	assert_false("true_sun" in _system, "one light only: no second sun")
	var focus := _universe.to_universe(_focus.global_position)
	var from_star := focus.minus(_system.recipe.star.point).normalized()
	assert_almost_eq((-_sun.global_basis.z).dot(from_star), 1.0, 1e-5, "the main light aimed at the star")
	for p in _far_proxies():
		assert_true(p.visible, "%s drawn" % p.body.id)

func test_the_apparent_disc_follows_the_floating_origin_rules():
	assert_true(_system.virtual_sun.is_in_group(Universe.EXTERIOR_SPACE))

func test_on_the_ground_the_apparent_sun_alone_shines():
	SunClock.set_angle(KINDL, PI)
	var mood := _air_mood()
	_stand_over_kindl(1.6)
	mood.snap()
	_system.place_all()
	assert_true(_system.virtual_sun.visible, "the apparent disc is drawn")
	assert_almost_eq(_off_apparent(), 0.0, 0.01, "the main light is aimed at the apparent sun")
	var true_far := _system.proxy(_system.recipe.star.id).get_node("Far") as GeometryInstance3D
	assert_false(true_far.visible, "the true star is not drawn on the ground of a world with a clock")

func test_one_sun_all_the_way_out():
	SunClock.set_angle(KINDL, PI * 0.9)
	var mood := _air_mood()
	var true_far := _system.proxy(_system.recipe.star.id).get_node("Far") as GeometryInstance3D
	var last := Vector3.ZERO
	var most := 0.0
	for i in 71:
		_stand_over_kindl(1000.0 * i)
		mood.snap()
		_system.place_all()
		var focus := _universe.to_universe(_focus.global_position)
		var merged := SunClock.merge(_system.recipe, focus) >= 1.0
		assert_almost_eq(_off_apparent(), 0.0, 0.01, "at %d km the one light aims at the apparent sun" % i)
		assert_ne(_system.virtual_sun.visible, true_far.visible, "at %d km one disc, not two" % i)
		assert_eq(true_far.visible, merged, "at %d km the star's own disc only once merged" % i)
		var aim := -_sun.global_basis.z
		if i > 0:
			most = maxf(most, rad_to_deg(aim.angle_to(last)))
		last = aim
	assert_lt(most, 6.0, "no kilometre of the climb swings the sun more than 6 degrees")
	var focus := _universe.to_universe(_focus.global_position)
	var from_star := focus.minus(_system.recipe.star.point).normalized()
	assert_almost_eq((-_sun.global_basis.z).dot(from_star), 1.0, 1e-5, "70 km out the sun is the true star")

func test_far_bodies_are_hidden_near_kindl_and_come_back():
	SunClock.set_angle(KINDL, PI)
	_stand_over_kindl(1.6)
	_system.place_all()
	assert_true(_system.proxy(KINDL).visible, "Kindl drawn")
	assert_true(_system.proxy(&"p3").visible, "WADIS drawn")
	assert_gt(_far_proxies().size(), 0)
	for p in _far_proxies():
		assert_false(p.visible, "%s hidden on Kindl's ground" % p.body.id)
	for b in _system.belts:
		assert_false(b.visible, "the belts hidden")
	# part way through the fade
	var fading := false
	for i in 600:
		var h := 40000.0 + 50.0 * i
		_stand_over_kindl(h)
		var f := SunClock.far_fade(_system.recipe, _universe.to_universe(_focus.global_position))
		if f > 0.2 and f < 0.8:
			_system.place_all()
			for p in _far_proxies():
				assert_true(p.visible, "%s coming back" % p.body.id)
				var far := p.get_node("Far") as GeometryInstance3D
				assert_almost_eq(far.transparency, 1.0 - f, 1e-4, "%s faded by what is left" % p.body.id)
			fading = true
			break
	assert_true(fading, "a height where the far bodies fade")
	_stand_over_kindl(SunClock.MERGE_TO + 1000.0)
	_system.place_all()
	for p in _far_proxies():
		assert_true(p.visible, "%s back" % p.body.id)
		assert_eq((p.get_node("Far") as GeometryInstance3D).transparency, 0.0, "%s whole" % p.body.id)
	for b in _system.belts:
		assert_true(b.visible, "the belts back")
