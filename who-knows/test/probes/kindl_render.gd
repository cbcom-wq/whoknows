extends "res://test/probes/desert_render.gd"

# Kindl, WADIS's snow moon, in WADIS's sky and WADIS in Kindl's (docs/superpowers/
# specs/2026-11-29-snow-moon-design.md §10; the plan's Task 6, Checkpoint A).
# Kindl is still the placeholder ROLLING ice look here (Part B gives it its snow
# land), so these judge the placing, the size, the haze wash and the frame rate.
# Run WITHOUT --headless, with no other Godot running:
#
#   godot --path who-knows --resolution 1280x720 \
#     --script res://test/probes/kindl_render.gd -- <abs out dir> [wash=<0..1>] [only=<name,name>]
#
# `wash=` shows the far world's wash at that amount instead of AirMood.FAR_WASH
# (set each frame before the render; it changes nothing in the game), to judge a
# value from renders. `only=` renders just the named views.
#
# Each view is a PNG <out>/<name>.png, and the ones marked [fps] are measured
# seated (at the starter's helm, the nose on the view) over FPS_SECONDS:
#
#   pad_day          from Wadoo's pad (the oasis place's pad), eye 1.6 m over the
#                    ground, the camera on Kindl (the sun 29.5 deg up there)
#   pad_day_wide     the same, level, a wide look along Kindl's bearing with
#                    the horizon and the town's ground in it
#   pad_seated       [fps] seated at the pad, the nose on Kindl
#   up10km           [fps] seated 10 km over the pad, the nose on Kindl
#   up10km_wadis     the same camera looking back down at WADIS's ground
#   well_edge        [fps] seated at the edge of WADIS's well on the way to Kindl,
#                    the nose on Kindl
#   well_edge_back   the same camera looking back at WADIS
#   dusk_*           the dusk spot (kindl_sky.gd `spots`: the sun 0.7 deg up,
#                    Kindl 31 deg up): at eye height on Kindl (dusk_kindl), wide
#                    (dusk_wide), and [fps] seated (dusk_seated)
#   night_*          the night spot (the sun 25 deg down, Kindl 41 deg up): the same
#   look_switch_above / look_switch_below   the middle look's switch on Kindl (Task 10b): one
#                    camera 30 m over where Kindl's air begins, and 30 m under it, looking
#                    down the valley; the mean luminance of each is printed
#   kindl_eye_sun / kindl_eye_away   at eye height on Kindl's landing ground, looking
#                    toward the star and away from it
#   kindl_landing_seated [fps]   seated on the landing ground
#   wadis_from_kindl [fps] seated 100 m over Kindl's ground, the nose on WADIS,
#                    and from the probe camera (wadis_from_kindl_bare)
#   stream_2km / stream_300m [fps seated]   over a frozen stream in a valley in the
#                    afternoon light (Task 7b), looking along it 20 deg down
#   stream_eye       at eye height on its bank, looking along it; stream_seated [fps]
#   landing_water / landing_wall   at eye height on the landing (Task 9b), toward the nearest ice and toward
#                    the highest wall within 1.5 km (Task 11b)
#   lake_eye         at eye height on a seeded lake's shore, across the ice
#   snow_stones / snow_shards   at eye height 8 m from the biggest capped stone and from the thickest clump of ice
#                    shards within 1.5 km of the landing (Task 12)
#   volcano_eye      at eye height 1950 m from a volcano's centre on its lowest side,
#                    toward it; volcano_seated [fps]; volcano_2km [fps seated] 2 km up,
#                    3 km off it
#   terminator / terminator_zoom   on foot on a valley floor with the sun 0.5-4 deg up, toward the
#                    highest ground within 3 km (Task 15b: the air's twilight sky and haze)
#   stripes_sun      250 m over the terminator spot, toward the sun, over the lit far slopes
#                    (the air spike's stripes view; Task 15c: smooth light on far chunks)
#   low_sun_range    on foot with the sun 8-12 deg up, toward a range 1-3 km off that it lights (Task 15c)
#   forest_*         the densest forest within 1.5 km of the landing (Task 13): at eye height
#                    in it, toward the sun (forest_eye); at eye height 40 m out on the open snow
#                    by its nearest edge, toward it (forest_edge); [fps] seated in it
#                    (forest_seated); 300 m over it [fps seated] (forest_300m); 1 km over the
#                    landing looking down the valley at the far firs and the forest ground
#                    (forest_1km) [fps seated]. Each prints the fir blocks, firs and draw calls.
#                    forest_200m: at eye height 200 m out from that edge, toward it, 25 deg across (the
#                    near firs' swap to cones); forest_200m_seated [fps] seated there.
#   forest_dusk / forest_night   at eye height in the densest forest within 1.5 km of a forest where the
#                    sun is 0-6 deg up (dusk) or 12-25 deg down (night): the forest fog's look at
#                    the Krampus concept's hour (docs/superpowers/specs/2026-12-17-kindl-forest-fog-design.md).

## The dusk and night spots on WADIS (lat, lon), from
## `kindl_sky.gd -- spots`.
const DUSK_SPOT := Vector2(49.0, 161.0)
const NIGHT_SPOT := Vector2(34.0, 129.0)
const KINDL_ID := &"p3.m1"
const PAD_HEIGHT := 3.0
## The eye-height camera stands this far from the starter, m, so the hull is
## out of the picture.
const EYE_OFF := 60.0
const UP_HEIGHT := 10000.0
## The wide looks: this many degrees up of the horizon toward Kindl's bearing,
## and the field of view.
const WIDE_PITCH := 20.0
const WIDE_FOV := 80.0
## Over Kindl: the hull's height over its ground, and how far from the point
## straight under WADIS the view is taken, deg round Kindl.
const KINDL_HEIGHT := 100.0
const KINDL_OFF_DEG := 40.0
## The well's edge: this far inside it, m.
const EDGE_INSIDE := 500.0

var _kindl: SystemBody
var _wadis: SystemBody
## The wash to show, or -1 for the game's own.
var _wash := -1.0
## Parts of the scene to switch off for the whole run (hide=dust,sand,snow,halo,belts,wadis,sun,cover,surface):
## for finding what draws something in a render.
var _hide := PackedStringArray()
## A relief to render Kindl's ranges at in place of its design's, m, or -1.
var _relief := -1.0
var _only := PackedStringArray()
var _done_views := PackedStringArray()

func _initialize() -> void:
	super()

func _run() -> void:
	await _frames(3)
	_fleet = _scene.get("fleet")
	_starter = _scene.get_node("Ship")
	_director = _scene.get_node("CameraDirector")
	_avatar = get_first_node_in_group(Avatar.GROUP)
	_universe = _scene.get_node("Universe")
	_gravity = _scene.get("world_gravity")
	_stars = _scene.get("star_system")
	_scene.set("reload", func() -> void: pass)
	for a in OS.get_cmdline_user_args().slice(1):
		if a.begins_with("wash="):
			_wash = float(a.substr(5))
		elif a.begins_with("relief="):
			_relief = float(a.substr(7))
		elif a.begins_with("only="):
			_only = a.substr(5).split(",")
		elif a.begins_with("hide="):
			_hide = a.substr(5).split(",")
	print("gpu     %s (%s)" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_vendor()])
	var system: SystemRecipe = _scene.get("system")
	_kindl = system.body(KINDL_ID)
	_wadis = system.body(&"p3")
	if _relief >= 0.0:
		print("kindl   Kindl's relief %.0f m forced to %.0f m (this run only)" % [_kindl.recipe.relief_m, _relief])
		_kindl.recipe.relief_m = _relief
	if not await _to_the_planet():
		quit(1)
		return
	if _planet.id != _wadis.id:
		print("kindl   the chosen world is %s, not WADIS" % _planet.id)
		quit(1)
		return
	_terrain = WorldTerrain.new(_planet.recipe)
	_starter.flight_computer.assist_enabled = true
	await _sit(_starter)
	await _hide_the_card()
	print("kindl   the far wash %s" % ("the game's own, %.2f" % AirMood.FAR_WASH if _wash < 0.0 else "forced to %.2f" % _wash))
	await _from_wadoo()
	await _from_up_high()
	await _from_the_well_edge()
	await _from_wadis_spot("dusk", DUSK_SPOT)
	await _from_wadis_spot("night", NIGHT_SPOT)
	await _from_kindl()
	await _from_kindl_landing()
	await _from_kindl_orbit()
	await _from_kindl_land()
	await _from_kindl_sites()
	await _from_kindl_terminator()
	await _from_kindl_alpine()
	await _from_kindl_cover()
	await _from_kindl_forest()
	await _from_kindl_forest_light()
	_let_go()
	print("        the frame rate, each over %.0f s:" % FPS_SECONDS)
	for line in _readings:
		print("        %s" % line)
	print("kindl   %s" % ("ALL OK" if _fails == 0 else "%d FAILED" % _fails))
	quit(0 if _fails == 0 else 1)

# --- the views -------------------------------------------------------------------

func _wanted(view: String) -> bool:
	return _only.is_empty() or _only.has(view)

## Wadoo's pad: at eye height, and seated.
func _from_wadoo() -> void:
	var dir := _pad_dir()
	_planet = _wadis
	print("pad     the pad %.1f m over the radius; Kindl %.2f deg up, bearing %.1f, %.2f deg across, lit share %.3f" % [
		_terrain.height_at(dir), _elevation(dir, _kindl_point()), _bearing_to(dir, _kindl_point()), _across_of(dir), _lit(dir)])
	await _hold_at(dir, PAD_HEIGHT, _toward_kindl(dir))
	await _seconds(1.0)
	if _wanted("pad_day"):
		await _eye_shot("pad_day", dir, 0.0)
	if _wanted("pad_day_wide"):
		await _eye_shot("pad_day_wide", dir, WIDE_PITCH, WIDE_FOV)
	if _wanted("pad_seated"):
		await _seated_look("pad_seated", _kindl_pos())

## 10 km over the pad.
func _from_up_high() -> void:
	if not (_wanted("up10km") or _wanted("up10km_wadis")):
		return
	var dir := _pad_dir()
	await _hold_at(dir, UP_HEIGHT, _toward_kindl(dir))
	await _seconds(1.0)
	if _wanted("up10km"):
		await _seated_look("up10km", _kindl_pos())
	if _wanted("up10km_wadis"):
		await _look_from_canopy("up10km_wadis", _centre())

## The edge of WADIS's well, on the line to Kindl.
func _from_the_well_edge() -> void:
	if not (_wanted("well_edge") or _wanted("well_edge_back")):
		return
	var dir := _kindl_dir()
	var height := _wadis.well_radius - _wadis.radius - EDGE_INSIDE
	await _hold_at(dir, height, _tangents(dir)[0])
	await _seconds(1.5)
	print("edge    %.0f m over WADIS's ground, %.0f m inside its well's edge; Kindl %.0f m off" % [
		_alt(_starter), _wadis.well_radius - (_starter.exterior.global_position - _centre()).length(),
		(_kindl_pos() - _starter.exterior.global_position).length()])
	if _wanted("well_edge"):
		await _seated_look("well_edge", _kindl_pos())
	if _wanted("well_edge_back"):
		await _look_from_canopy("well_edge_back", _centre())

## A spot on WADIS at `lat_lon`, at eye height toward Kindl, wide, and seated.
func _from_wadis_spot(prefix: String, lat_lon: Vector2) -> void:
	if not (_wanted(prefix + "_kindl") or _wanted(prefix + "_wide") or _wanted(prefix + "_seated")):
		return
	var dir := SystemDesign.dir_of(lat_lon.x, lat_lon.y)
	print("%s    lat %.0f lon %.0f, ground %.1f m; Kindl %.2f deg up, bearing %.1f, lit share %.3f; sun %.2f deg up" % [
		prefix, lat_lon.x, lat_lon.y, _terrain.height_at(dir), _elevation(dir, _kindl_point()), _bearing_to(dir, _kindl_point()),
		_lit(dir), _sun_elevation(dir)])
	await _hold_at(dir, PAD_HEIGHT, _toward_kindl(dir))
	await _seconds(1.0)
	if _wanted(prefix + "_kindl"):
		await _eye_shot(prefix + "_kindl", dir, 0.0)
	if _wanted(prefix + "_wide"):
		await _eye_shot(prefix + "_wide", dir, WIDE_PITCH, WIDE_FOV)
	if _wanted(prefix + "_seated"):
		await _seated_look(prefix + "_seated", _kindl_pos())

## 100 m over Kindl, WADIS in its sky.
func _from_kindl() -> void:
	if not (_wanted("wadis_from_kindl") or _wanted("wadis_from_kindl_bare")):
		return
	if not await _hop_to(_kindl):
		return
	_planet = _kindl
	var terrain := WorldTerrain.new(_kindl.recipe)
	_terrain = terrain
	var to_wadis := _wadis.point.minus(_kindl.point).normalized()
	var to_star := (_scene.get("system") as SystemRecipe).star.point.minus(_kindl.point).normalized()
	var axis := to_wadis.cross(to_star).normalized()
	var dir := to_wadis.rotated(axis, deg_to_rad(KINDL_OFF_DEG)).normalized()
	await _hold_at(dir, KINDL_HEIGHT, _way_to(dir, to_wadis))
	await _seconds(1.5)
	var eye := _kindl.point.plus(dir * (_kindl.radius + terrain.height_at(dir) + KINDL_HEIGHT))
	var to := _wadis.point.minus(eye)
	print("kindl   %.0f m over Kindl at %.0f deg round from under WADIS: WADIS %.2f deg up, %.2f deg across, lit share %.3f (sun %.2f deg up)" % [
		_alt(_starter), KINDL_OFF_DEG, SkyGeometry.elevation_deg(dir, to), SkyGeometry.across_deg(eye, _wadis.point, _wadis.radius),
		SkyGeometry.lit_share(eye, _wadis.point, (_scene.get("system") as SystemRecipe).star.point),
		SkyGeometry.elevation_deg(dir, (_scene.get("system") as SystemRecipe).star.point.minus(eye))])
	if _wanted("wadis_from_kindl"):
		await _seated_look("wadis_from_kindl", _wadis_pos())
	if _wanted("wadis_from_kindl_bare"):
		var at := _starter.canopy_camera.global_position
		await _bare_look("wadis_from_kindl_bare", at, _wadis_pos() - at, _starter.exterior.global_basis.y)

## Kindl's landing ground and the switch of the middle look (Task 10b): the camera
## SWITCH_SIDE m over and under the height where the air's fog flips on, then at
## eye height on the ground, then seated.
const SWITCH_SIDE := 30.0

func _from_kindl_landing() -> void:
	var views := ["look_switch_above", "look_switch_below", "kindl_eye_sun", "kindl_eye_away", "snow_in_box_sun", "snow_in_box_away", "kindl_landing_seated"]
	if not views.any(func(v: String) -> bool: return _wanted(v)):
		return
	if not await _hop_to(_kindl):
		return
	_planet = _kindl
	_terrain = WorldTerrain.new(_kindl.recipe)
	var dir := Vector3.ZERO
	for p in (_scene.get("system") as SystemRecipe).places():
		if p.id == &"landing" and p.body_id == _kindl.id:
			dir = p.local_dir(0.0, 0.0, _kindl.radius)
	var to_star := (_scene.get("system") as SystemRecipe).star.point.minus(_kindl.point).normalized()
	var way := _way_to(dir, to_star)
	if way.is_zero_approx() or is_nan(way.x):
		way = _tangents(dir)[0]
	var air_ground: float = WorldRecipe.AIR_GROUND[_kindl.recipe.atmosphere]
	var switch_at: float = _kindl.recipe.air_top() * (1.0 - sqrt(0.001 / air_ground))
	print("switch  Kindl's air passes 0.001 at %.0f m over the ground" % switch_at)
	var down := -dir * sin(deg_to_rad(15.0)) + way * cos(deg_to_rad(15.0))
	for pair in [["look_switch_above", switch_at + SWITCH_SIDE], ["look_switch_below", switch_at - SWITCH_SIDE]]:
		if not _wanted(pair[0]):
			continue
		await _hold_at(dir, pair[1], way)
		await _seconds(1.0)
		var at := _centre() + dir * (_ground_r(dir) + _starter.stance_depth() + float(pair[1]))
		await _bare_look(pair[0], at, down, dir)
		_print_mean(pair[0])
	var side := way.cross(dir).normalized()
	var spot := (dir + side * (25.0 / _kindl.radius)).normalized()
	await _hold_at(dir, 3.0, way)
	await _seconds(1.0)
	var eye := _centre() + spot * (_ground_r(spot) + EYE)
	if _wanted("kindl_eye_sun"):
		await _bare_look("kindl_eye_sun", eye, way * cos(deg_to_rad(8.0)) + spot * sin(deg_to_rad(8.0)), spot, 80.0)
		_print_mean("kindl_eye_sun")
	if _wanted("kindl_eye_away"):
		await _bare_look("kindl_eye_away", eye, -way, spot, 80.0)
		_print_mean("kindl_eye_away")
	if _wanted("snow_in_box_sun") or _wanted("snow_in_box_away"):
		# The camera right at the focus (the hull), inside the falling snow's box.
		await _hold_at(dir, 3.0, way)
		await _seconds(2.0)
		var inside := _starter.exterior.global_position + dir * 0.6
		if _wanted("snow_in_box_sun"):
			await _bare_look("snow_in_box_sun", inside, way * cos(deg_to_rad(8.0)) + spot * sin(deg_to_rad(8.0)), dir, 80.0)
		if _wanted("snow_in_box_away"):
			await _bare_look("snow_in_box_away", inside, -way, dir, 80.0)
	if _wanted("kindl_landing_seated"):
		await _hold_at(dir, 0.0, way)
		await _seated_look("kindl_landing_seated", _starter.exterior.global_position + way * 1000.0)

## Checkpoint B's views of Kindl: the whole moon from orbit, the land by height, and eye height on
## each kind of ground and in each light. Directions are unit vectors from Kindl's centre.
const SITES := {
	"afternoon": Vector2(-16.027, -50.638),
	"high_day": Vector2(29.178, -80.625),
	"dusk": Vector2(53.836, -18.0),
	"wadis_night": Vector2(46.438, -2.970),
	"dark": Vector2(52.192, 66.667),
}

func _to_kindl_world() -> bool:
	if _planet != null and _planet.id == _kindl.id and _surface != null:
		return true
	if not await _hop_to(_kindl):
		return false
	_planet = _kindl
	_terrain = WorldTerrain.new(_kindl.recipe)
	return true

func _to_star() -> Vector3:
	return (_scene.get("system") as SystemRecipe).star.point.minus(_kindl.point).normalized()

func _to_wadis() -> Vector3:
	return _wadis.point.minus(_kindl.point).normalized()

func _place_dir(id: StringName) -> Vector3:
	for p in (_scene.get("system") as SystemRecipe).places():
		if p.id == id and p.body_id == _kindl.id:
			return p.local_dir(0.0, 0.0, _kindl.radius)
	return Vector3.ZERO

## The elevation, deg, of the direction `to` over the ground at `dir`.
func _elev(dir: Vector3, to: Vector3) -> float:
	return rad_to_deg(asin(clampf(dir.dot(to), -1.0, 1.0)))

## The way along the ground at `dir` toward the unit vector `to`; any tangent if it is straight over.
func _flat_to(dir: Vector3, to: Vector3) -> Vector3:
	var w := to - dir * to.dot(dir)
	return w.normalized() if w.length() > 0.001 else _tangents(dir)[0]

func _from_kindl_orbit() -> void:
	var views := ["orbit_both", "orbit_day", "orbit_night", "orbit_seated"]
	if not views.any(func(v: String) -> bool: return _wanted(v)):
		return
	if not await _to_kindl_world():
		return
	var star := _to_star()
	var wadis := _to_wadis()
	var across := star.cross(wadis).normalized()
	var height := _kindl.radius * 1.4
	var spots := {
		"orbit_both": across,
		"orbit_day": (star * 0.8 + across * 0.6).normalized(),
		"orbit_night": (-star * 0.6 + wadis * 0.5 + across * 0.6).normalized(),
	}
	for view: String in spots:
		if not _wanted(view):
			continue
		var dir: Vector3 = spots[view]
		await _hold_at(dir, height, _flat_to(dir, star))
		await _seconds(1.0)
		var at := _starter.exterior.global_position + _starter.exterior.global_basis.x * 40.0
		print("orbit   %s: %.0f m over the ground, the sun %.1f deg from straight up, WADIS %.1f" % [
			view, height, rad_to_deg(dir.angle_to(star)), rad_to_deg(dir.angle_to(wadis))])
		await _bare_look(view, at, _centre() - at, _flat_to(dir, star), 60.0)
		if view == "orbit_both" and _wanted("orbit_seated"):
			await _seated_look("orbit_seated", _centre())

## The land seen from the air and low on the ground: 2 km and 300 m over the landing's valley,
## 300 m along a range, then drifts, a mountain face, the lake, and a wind pole at eye height.
func _from_kindl_land() -> void:
	var views := ["landing_2km", "valley_300m", "range_300m", "drifts_eye", "drifts_low", "mountain_face", "lake_eye", "lake_seated",
		"wind_pole_high", "wind_pole_eye", "landing_water", "landing_wall"]
	if not views.any(func(v: String) -> bool: return _wanted(v)):
		return
	if not await _to_kindl_world():
		return
	var land := _place_dir(&"landing")
	var star := _to_star()
	var way := _flat_to(land, star)
	var side := way.cross(land).normalized()
	# 2 km over the landing, looking down the valley at the sun's side.
	if _wanted("landing_2km"):
		await _aerial("landing_2km", land, 2000.0, way, -22.0)
	# 300 m over the valley: toward the walls, across the way.
	if _wanted("valley_300m"):
		await _aerial("valley_300m", land, 300.0, side, -6.0)
	# 300 m along a range: from the foot of the highest wall near the landing, looking along it.
	if _wanted("range_300m"):
		var wall := _wall_bearing(land, 2500.0)
		var near := _step(land, wall, 600.0)
		var along := _flat_to(near, wall.cross(near).normalized())
		await _aerial("range_300m", near, 300.0, along, -6.0)
	# Drifts: low ground 600 m from the landing, looking down the wind (across the swells), at eye height
	# and at 25 cm over (a grazing look on the crests).
	if _wanted("drifts_eye") or _wanted("drifts_low"):
		var low := _lowest_ground(land, 700.0)
		var gradient := _flat_to(low, _terrain.wind_axis)
		print("drifts  at %.0f m from the landing, ground %.1f m, range %.2f; looking along the wind's gradient" % [
			low.angle_to(land) * _kindl.radius, _terrain.height_at(low), _terrain.range_at(low)])
		if _wanted("drifts_eye"):
			await _eye_view("drifts_eye", low, gradient, -4.0, 80.0)
		if _wanted("drifts_low"):
			await _eye_view("drifts_low", low, gradient, 2.0, 80.0, 0.4)
	if _wanted("mountain_face"):
		var wall := _wall_bearing(land, 2500.0)
		var foot := _foot_of(land, wall)
		var toward := _flat_to(foot, _bearing_dir(foot, land, wall))
		print("face    foot at %.0f m from the landing, ground %.0f m; face %.0f m over it" % [
			foot.angle_to(land) * _kindl.radius, _terrain.height_at(foot), _terrain.height_at(_step(foot, wall, 400.0)) - _terrain.height_at(foot)])
		await _eye_view("mountain_face", foot, toward, 22.0, 80.0)
	# The landing by its frozen stream (Task 9b), at eye height: toward the nearest ice and toward the highest wall.
	if _wanted("landing_water"):
		var best := way
		var near := INF
		var t1 := _tangents(land)[0]
		var t2 := land.cross(t1)
		for b in 72:
			var ang := deg_to_rad(b * 5.0)
			var w := t1 * cos(ang) + t2 * sin(ang)
			for i in range(1, 121):
				var m := float(i) * 5.0
				if _terrain.ground_at(_step(land, w, m), 0.0) == &"ice":
					if m < near:
						near = m
						best = w
					break
		print("landing ice %.0f m off, bearing %.0f deg from the sun's way" % [near, rad_to_deg(way.angle_to(best))])
		await _eye_view("landing_water", land, best, 2.0, 80.0)
	if _wanted("landing_wall"):
		await _eye_view("landing_wall", land, _wall_bearing(land, 1500.0), 6.0, 80.0)
	if _wanted("lake_eye") or _wanted("lake_seated"):
		var lake := _place_dir(&"lake")
		if _wanted("lake_eye"):
			await _eye_view("lake_eye", lake, _flat_to(lake, star), 4.0, 80.0)
		if _wanted("lake_seated"):
			await _hold_at(lake, 0.0, _flat_to(lake, star))
			await _seconds(1.0)
			await _seated_look("lake_seated", _starter.exterior.global_position + _flat_to(lake, star) * 1000.0)
	# A wind pole: the swells' crests are level lines of d . wind_axis, so near the axis they close into rings.
	if _wanted("wind_pole_high") or _wanted("wind_pole_eye"):
		var pole := _terrain.wind_axis.normalized()
		if _terrain.range_at(pole) > 0.2 and _terrain.range_at(-pole) < _terrain.range_at(pole):
			pole = -pole
		print("pole    wind axis end at %.0f m from the landing, ground %.1f m, range %.2f; sun %.1f deg up, WADIS %.1f" % [
			pole.angle_to(land) * _kindl.radius, _terrain.height_at(pole), _terrain.range_at(pole), _elev(pole, star), _elev(pole, _to_wadis())])
		if _wanted("wind_pole_high"):
			await _aerial("wind_pole_high", pole, 400.0, _tangents(pole)[0], -45.0)
		if _wanted("wind_pole_eye"):
			await _eye_view("wind_pole_eye", pole, _tangents(pole)[0], 0.0, 80.0)

## Eye height on a valley site in each light (kindl_fields.gd's sites): looking toward the sun (or WADIS
## when the sun is down), and toward the highest wall within 600 m; the frame rate seated there.
func _from_kindl_sites() -> void:
	var any := false
	for light: String in SITES:
		for suffix in ["_eye", "_wall", "_seated"]:
			any = any or _wanted("valley_" + light + suffix)
	if not any:
		return
	if not await _to_kindl_world():
		return
	var star := _to_star()
	var wadis := _to_wadis()
	for light: String in SITES:
		var lat_lon: Vector2 = SITES[light]
		var dir := SystemDesign.dir_of(lat_lon.x, lat_lon.y)
		var sun_up := _elev(dir, star)
		var wadis_up := _elev(dir, wadis)
		var toward := star if sun_up > -5.0 else wadis
		var up := sun_up if sun_up > -5.0 else wadis_up
		print("site    %s lat %.3f lon %.3f: ground %.1f m, sun %.1f deg up, WADIS %.1f deg up; looking toward %s" % [
			light, lat_lon.x, lat_lon.y, _terrain.height_at(dir), sun_up, wadis_up, "the sun" if toward == star else "WADIS"])
		if _wanted("valley_%s_eye" % light):
			await _eye_view("valley_%s_eye" % light, dir, _flat_to(dir, toward), clampf(up * 0.6, -3.0, 35.0), 80.0)
		if _wanted("valley_%s_wall" % light):
			var wall := _wall_bearing(dir, 600.0)
			await _eye_view("valley_%s_wall" % light, dir, wall, 10.0, 80.0)
		if _wanted("valley_%s_seated" % light):
			var way := _flat_to(dir, toward)
			await _hold_at(dir, 0.0, way)
			await _seconds(1.0)
			await _seated_look("valley_%s_seated" % light, _starter.exterior.global_position + way * 1000.0)

## The owner's spot (the air look, Task 15b): on foot on a valley floor with the sun 0.5 to 4 deg up
## at the eye, looking toward the highest ground within 3 km, which the low sun lights.
func _from_kindl_terminator() -> void:
	if not (_wanted("terminator") or _wanted("terminator_zoom") or _wanted("stripes_sun") or _wanted("low_sun_range")):
		return
	if not await _to_kindl_world():
		return
	var star := _to_star()
	if _wanted("terminator") or _wanted("terminator_zoom") or _wanted("stripes_sun"):
		var site := _low_sun_site(star, "terminator", 0.5, 4.0)
		if site.is_empty():
			return
		var best: Vector3 = site[0]
		var best_way: Vector3 = site[1]
		if _wanted("terminator"):
			await _eye_view("terminator", best, best_way, 3.0, 80.0)
		if _wanted("terminator_zoom"):
			await _eye_view("terminator_zoom", best, best_way, 9.0, 40.0)
		if _wanted("stripes_sun"):
			# The air spike's stripes view (Task 15c): 250 m over the site, toward the sun, 3 deg up,
			# over the lit slopes 300 m to 3 km off.
			await _hold_at(best, 250.0, _flat_to(best, best_way))
			await _seconds(1.0)
			var hull := _starter.exterior
			var fwd := _flat_to(best, star)
			var look := fwd.rotated(fwd.cross(best).normalized(), deg_to_rad(3.0))
			await _bare_look("stripes_sun", hull.global_position + hull.global_basis.x * 40.0, look, best, 60.0)
	if _wanted("low_sun_range"):
		# Task 15c: on foot with the sun 8 to 12 deg up, toward a range 1 to 3 km off that it lights.
		var site := _low_sun_site(star, "low_sun_range", 8.0, 12.0)
		if not site.is_empty():
			await _eye_view("low_sun_range", site[0], site[1], 4.0, 60.0)

## A spot on a valley floor with the sun `lo` to `hi` deg up, and the bearing of the highest
## ground within 3 km, the side the sun lights: [dir, way], or [] (a failure) if none is found.
func _low_sun_site(star: Vector3, view: String, lo: float, hi: float) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var best := Vector3.ZERO
	var best_rise := 0.0
	var best_way := Vector3.ZERO
	for i in 60000:
		var d := WorldTerrain._direction(rng)
		var sun := _elev(d, star)
		if sun < lo or sun > hi or _terrain.range_at(d) >= 0.03:
			continue
		var h0 := _terrain.height_at(d)
		var wall := _wall_bearing(d, 3000.0)
		var rise := 0.0
		for k in range(1, 7):
			rise = maxf(rise, _terrain.surface_at(_step(d, wall, 500.0 * k)) - h0)
		# Looking away from the sun, so the slopes facing us are the lit ones.
		var facing := _flat_to(d, wall).dot(_flat_to(d, star))
		if facing < 0.2 and facing > -0.9 and rise > best_rise:
			best_rise = rise
			best = d
			best_way = wall
			if rise > 450.0:
				break
	if best == Vector3.ZERO:
		print("%s no site found" % view)
		_fails += 1
		return []
	print("%s ground %.1f m, sun %.1f deg up, WADIS %.1f deg up, range rises %.0f m within 3 km, lat %.3f lon %.3f" % [
		view, _terrain.height_at(best), _elev(best, star), _elev(best, _to_wadis()), best_rise,
		rad_to_deg(asin(best.y)), rad_to_deg(atan2(-best.z, best.x))])
	return [best, best_way]

## Kindl's alpine ground (Task 7b): a frozen stream, a seeded lake and a volcano, each
## found in the afternoon light, as the concept's stream, lake and volcano views.
func _from_kindl_alpine() -> void:
	var views := ["stream_2km", "stream_300m", "stream_eye", "stream_seated", "lake_eye", "volcano_eye",
		"volcano_seated", "volcano_2km"]
	if not views.any(func(v: String) -> bool: return _wanted(v)):
		return
	if not await _to_kindl_world():
		return
	var star := _to_star()
	var stream := _stream_spot(star)
	if stream.is_empty():
		print("alpine  no stream found in the afternoon light")
		_fails += 1
	else:
		var at: Vector3 = stream[0]
		var along: Vector3 = stream[1]
		var across: Vector3 = stream[2]
		print("stream  at %.0f m from the landing, ground %.1f m, range %.3f, sun %.1f deg up; %.1f m of ice across" % [
			at.angle_to(_place_dir(&"landing")) * _kindl.radius, _terrain.height_at(at), _terrain.range_at(at),
			_elev(at, star), stream[3]])
		if _wanted("stream_2km"):
			await _aerial("stream_2km", _step(at, -along, 1500.0), 2000.0, along, -20.0)
		if _wanted("stream_300m"):
			await _aerial("stream_300m", _step(at, -along, 300.0), 300.0, along, -20.0)
		if _wanted("stream_eye") or _wanted("stream_seated"):
			var bank := _step(at, across, 35.0)
			var look := _flat_to(bank, along.rotated(bank, deg_to_rad(-8.0)))
			await _hold_at(_step(bank, -look, 150.0), 3.0, look)
			await _seconds(1.0)
			if _wanted("stream_eye"):
				await _bare_look("stream_eye", _centre() + bank * (_ground_r(bank) + EYE),
					look.rotated(look.cross(bank).normalized(), deg_to_rad(-3.0)), bank, 80.0)
			if _wanted("stream_seated"):
				await _hold_at(bank, 0.0, look)
				await _seconds(1.0)
				await _seated_look("stream_seated", _starter.exterior.global_position + look * 1000.0)
	if _wanted("lake_eye"):
		var lake := _lit_most(_terrain.lakes(), star)
		var centre: Vector3 = lake.dir
		var from_sun := _flat_to(centre, star)
		var shore := _step(centre, from_sun, float(lake.radius) + 40.0)
		var look := _flat_to(shore, centre)
		print("lake    radius %.0f m, level %.1f m, sun %.1f deg up" % [lake.radius, lake.level, _elev(centre, star)])
		await _hold_at(_step(shore, -look, 150.0), 3.0, look)
		await _seconds(1.0)
		await _bare_look("lake_eye", _centre() + shore * (_ground_r(shore) + EYE),
			look.rotated(look.cross(shore).normalized(), deg_to_rad(-3.0)), shore, 80.0)
	if _wanted("volcano_eye") or _wanted("volcano_seated") or _wanted("volcano_2km"):
		var volcano := _lit_most(_terrain.volcanoes(), star)
		var centre: Vector3 = volcano.dir
		print("volcano sun %.1f deg up, ground %.0f m at the centre" % [_elev(centre, star), _terrain.height_at(centre)])
		if _wanted("volcano_2km"):
			var off := _step(centre, _lowest_bearing(centre, 3000.0), 3000.0)
			await _aerial("volcano_2km", off, 2000.0, _flat_to(off, centre), -25.0)
		var foot := _step(centre, _lowest_bearing(centre, 1950.0), 1950.0)
		var look := _flat_to(foot, centre)
		if _wanted("volcano_eye"):
			await _hold_at(_step(foot, -look, 150.0), 3.0, look)
			await _seconds(1.0)
			await _bare_look("volcano_eye", _centre() + foot * (_ground_r(foot) + EYE),
				look.rotated(look.cross(foot).normalized(), deg_to_rad(11.0)), foot, 80.0)
		if _wanted("volcano_seated"):
			await _hold_at(foot, 0.0, look)
			await _seconds(1.0)
			await _seated_look("volcano_seated", _starter.exterior.global_position + look * 1000.0)

## Of 24 bearings from `dir`, the tangent toward the lowest ground `m` metres off: the open
## valley side of a volcano, where a range does not stand between it and the eye.
func _lowest_bearing(dir: Vector3, m: float) -> Vector3:
	var t1 := _tangents(dir)[0]
	var t2 := dir.cross(t1)
	var best := t1
	var best_h := INF
	for b in 24:
		var w := t1 * cos(TAU * b / 24.0) + t2 * sin(TAU * b / 24.0)
		var h := _terrain.height_at(_step(dir, w, m))
		if h < best_h:
			best_h = h
			best = w
	return best

## Of `features` (WorldTerrain.lakes() or volcanoes()), the one with the sun nearest 32 deg up.
func _lit_most(features: Array, star: Vector3) -> Dictionary:
	var best := {}
	var best_off := INF
	for f: Dictionary in features:
		var off := absf(_elev(f.dir, star) - 32.0)
		if off < best_off:
			best_off = off
			best = f
	return best

## A stretch of frozen stream on a valley floor, the sun 18 to 45 deg up, at least 600 m from
## every seeded lake and narrow (not a lake strung on it): [the point on it, the tangent along it,
## the tangent across it, its ice's width]; empty if none is found.
func _stream_spot(star: Vector3) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	for i in 200000:
		var d := WorldTerrain._direction(rng)
		var sun := _elev(d, star)
		if sun < 18.0 or sun > 45.0 or _terrain.range_at(d) >= 0.03 or _terrain.ground_at(d, 0.0) != &"ice":
			continue
		var near_lake := false
		for lake: Dictionary in _terrain.lakes():
			near_lake = near_lake or d.angle_to(lake.dir) * _kindl.radius < float(lake.radius) + 600.0
		if near_lake:
			continue
		var t1 := _tangents(d)[0]
		var t2 := d.cross(t1)
		var least := INF
		var across := t1
		for b in 16:
			var w := t1 * cos(PI * b / 16.0) + t2 * sin(PI * b / 16.0)
			var run := 0.0
			for way in [1.0, -1.0]:
				var m := 0.5
				while m < 200.0 and _terrain.ground_at(_step(d, w * way, m), 0.0) == &"ice":
					m += 0.5
				run += m
			if run < least:
				least = run
				across = w
		if least < 30.0:
			return [d, d.cross(across).normalized(), across, least]
	return []

## The point `m` metres along the ground from `dir` toward the tangent vector `way`.
func _step(dir: Vector3, way: Vector3, m: float) -> Vector3:
	var a := m / _kindl.radius
	return (dir * cos(a) + way.normalized() * sin(a)).normalized()

## The tangent bearing at `dir` along which the ground rises highest within `reach` m.
func _wall_bearing(dir: Vector3, reach: float) -> Vector3:
	var t1 := _tangents(dir)[0]
	var t2 := dir.cross(t1)
	var best := t1
	var best_h := -INF
	for b in 36:
		var ang := deg_to_rad(b * 10.0)
		var w := t1 * cos(ang) + t2 * sin(ang)
		for i in range(1, 41):
			var h := _terrain.surface_at(_step(dir, w, reach * float(i) / 40.0))
			if h > best_h:
				best_h = h
				best = w
	return best

## A spot, within `reach` m of `dir`, where the ground is lowest and not in a range.
func _lowest_ground(dir: Vector3, reach: float) -> Vector3:
	var t1 := _tangents(dir)[0]
	var t2 := dir.cross(t1)
	var best := dir
	var best_score := INF
	for b in 12:
		var ang := deg_to_rad(b * 30.0)
		var w := t1 * cos(ang) + t2 * sin(ang)
		for i in range(4, 15):
			var p := _step(dir, w, reach * float(i) / 14.0)
			var score := _terrain.range_at(p) * 100.0 + _terrain.height_at(p) * 0.1
			if score < best_score:
				best_score = score
				best = p
	return best

## The point along `wall` from `dir` where the ground has first risen 60 m over where it started, less 150 m.
func _foot_of(dir: Vector3, wall: Vector3) -> Vector3:
	var h0 := _terrain.height_at(dir)
	for i in range(1, 200):
		var m := float(i) * 10.0
		if _terrain.height_at(_step(dir, wall, m)) > h0 + 60.0:
			return _step(dir, wall, maxf(m - 150.0, 0.0))
	return dir

## The tangent at `foot` that points the way `wall` runs from `from`.
func _bearing_dir(foot: Vector3, from: Vector3, wall: Vector3) -> Vector3:
	var far := _step(from, wall, 2500.0)
	return far

## The hull held `height` m over `dir`, nosed along `forward`, and a probe camera from beside it
## looking along `forward`, `pitch` deg up.
func _aerial(view: String, dir: Vector3, height: float, forward: Vector3, pitch: float) -> void:
	await _hold_at(dir, height, forward)
	await _seconds(1.0)
	var hull := _starter.exterior
	var at := hull.global_position + hull.global_basis.x * 40.0
	var fwd := _flat_to(dir, forward)
	var look := fwd.rotated(fwd.cross(dir).normalized(), deg_to_rad(pitch))
	print("aerial  %s: %.0f m over the ground at %.1f m over the radius" % [view, height, _terrain.height_at(dir)])
	await _bare_look(view, at, look, dir, 80.0)
	await _seated_look(view + "_seated", hull.global_position + fwd * 1000.0)

## At `over` m (EYE if 0) over the ground 25 m beside `dir`, looking along the tangent `forward`, `pitch` deg up.
func _eye_view(view: String, dir: Vector3, forward: Vector3, pitch: float, fov: float, over := 0.0) -> void:
	var fwd := _flat_to(dir, forward)
	await _hold_at(dir, 3.0, fwd)
	await _seconds(1.0)
	var side := fwd.cross(dir).normalized()
	var spot := _fir_free((dir + side * (EYE_OFF / _kindl.radius)).normalized(), side, view)
	var at := _centre() + spot * (_ground_r(spot) + (over if over > 0.0 else EYE))
	var look := fwd.rotated(fwd.cross(spot).normalized(), deg_to_rad(pitch))
	await _bare_look(view, at, look, spot, fov)

## A fir's lowest tier reaches this far from its trunk at the tallest, m, and a
## little more: an eye this near one may stand under it, its closed base over the
## lens (final review M6: the flat dark block over valley_dusk_eye).
const FIR_CLEAR := 4.0
## _fir_free's step along the side, m.
const FIR_CLEAR_STEP := 2.0

## `spot`, or the nearest point FIR_CLEAR_STEP m steps along `side` from it (either
## way) with no fir within FIR_CLEAR of it (GroundCover.firs_of round it).
func _fir_free(spot: Vector3, side: Vector3, view: String) -> Vector3:
	for k in 40:
		var m := FIR_CLEAR_STEP * floorf((k + 1) * 0.5) * (1.0 if k % 2 == 0 else -1.0)
		var p := _step(spot, side, m) if m != 0.0 else spot
		if _fir_near(p) == INF:
			if m != 0.0:
				print("eye     %s: moved %.0f m along the side, off a fir" % [view, m])
			return p
	print("eye     %s: no fir-free spot within %.0f m" % [view, FIR_CLEAR_STEP * 20.0])
	return spot

## The distance along the ground from `dir` to the nearest fir within FIR_CLEAR, or
## INF: the firs of the finest chunks round it.
func _fir_near(dir: Vector3) -> float:
	var depth := CubeSphere.depth_for(_kindl.radius)
	var r := _kindl.radius + _terrain.height_at(dir)
	var here := dir * r
	var keys := {}
	for way: Vector3 in [Vector3.ZERO, Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.FORWARD, Vector3.BACK]:
		keys[CubeSphere.key_for((dir + way * (FIR_CLEAR / _kindl.radius)).normalized(), depth)] = true
	var best := INF
	for key: Vector4i in keys:
		var centre := TerrainChunkData.centre_of(_terrain, key)
		for f: Array in GroundCover.firs_of(_terrain, key, GroundCover.FIR_SPACING, centre):
			var at := Vector3(centre) + (f[0] as Transform3D).origin
			var flat := at - dir * at.dot(dir)
			var d := flat.distance_to(here - dir * here.dot(dir))
			if d < FIR_CLEAR:
				best = minf(best, d)
	return best

## The mean luminance of a saved render, to compare either side of the switch.
func _print_mean(view: String) -> void:
	var image := Image.load_from_file("%s/%s.png" % [_out, view])
	var sum := 0.0
	var n := 0
	for y in range(0, image.get_height(), 4):
		for x in range(0, image.get_width(), 4):
			sum += image.get_pixel(x, y).get_luminance()
			n += 1
	var env := _env()
	var am: AirMood = _scene.get("air_mood")
	print("mood    filmic %s, sky_light %s, archetype %s" % [am.last_mood.get(&"filmic"), am.last_mood.get(&"sky_light"), _kindl.recipe.archetype])
	print("mean    %s: luminance %.4f (tonemap %d, ambient source %d, sky light %.2f, glow blend %d, air %.4f)" % [view, sum / float(n),
		env.tonemap_mode, env.ambient_light_source, env.ambient_light_sky_contribution, env.glow_blend_mode, _stars.whereabouts.air()])

# --- the pieces ------------------------------------------------------------------

## The pad's direction on WADIS: the oasis place's pad.
func _pad_dir() -> Vector3:
	for p in (_scene.get("system") as SystemRecipe).places():
		if p.id == &"oasis" and p.body_id == _wadis.id:
			var at: Array = p.layout().get("pad", {}).get("at", [0.0, 0.0])
			return p.local_dir(float(at[0]), float(at[1]), _wadis.radius)
	return _kindl_dir()

## From WADIS's centre toward Kindl.
func _kindl_dir() -> Vector3:
	return _kindl.point.minus(_wadis.point).normalized()

func _kindl_point() -> UniversePoint:
	return _kindl.point

## Kindl's and WADIS's centres in engine space.
func _kindl_pos() -> Vector3:
	return _universe.to_engine(_kindl.point)

func _wadis_pos() -> Vector3:
	return _universe.to_engine(_wadis.point)

## The way along the ground at `dir` toward Kindl's centre.
func _toward_kindl(dir: Vector3) -> Vector3:
	var w := _way_to(dir, _kindl_dir())
	return w if not w.is_zero_approx() and not is_nan(w.x) else _tangents(dir)[0]

## The point `m` over the ground at `dir` on WADIS, in universe space.
func _eye_at(dir: Vector3, m: float) -> Vector3:
	return dir * (_wadis.radius + _terrain.height_at(dir) + m)

## The eye's view of `point` from `dir` at EYE m over the ground.
func _eye_up(dir: Vector3) -> UniversePoint:
	return _wadis.point.plus(_eye_at(dir, EYE))

func _elevation(dir: Vector3, point: UniversePoint) -> float:
	return SkyGeometry.elevation_deg(dir, point.minus(_eye_up(dir)))

func _bearing_to(dir: Vector3, point: UniversePoint) -> float:
	return SkyGeometry.bearing_deg(dir, point.minus(_eye_up(dir)))

func _across_of(dir: Vector3) -> float:
	return SkyGeometry.across_deg(_eye_up(dir), _kindl.point, _kindl.radius)

func _lit(dir: Vector3) -> float:
	return SkyGeometry.lit_share(_eye_up(dir), _kindl.point, (_scene.get("system") as SystemRecipe).star.point)

func _sun_elevation(dir: Vector3) -> float:
	return SkyGeometry.elevation_deg(dir, (_scene.get("system") as SystemRecipe).star.point.minus(_eye_up(dir)))

## A render from the probe's own camera at EYE m over WADIS's ground at `dir`
## (a little off the hull), looking at Kindl and `pitch` deg higher than the
## horizon in its bearing when pitch is not 0: with 0, straight at Kindl's
## centre. `fov` 0 leaves the camera's own.
func _eye_shot(view: String, dir: Vector3, pitch: float, fov := 0.0) -> void:
	var home := dir.normalized()
	var side_way := _tangents(home)[0] if absf(home.dot(_toward_kindl(home))) > 0.99 else _toward_kindl(home).cross(home).normalized()
	var up := (home + side_way * (EYE_OFF / _wadis.radius)).normalized()
	var at := _centre() + up * (_ground_r(up) + EYE)
	var to := _kindl_pos() - at
	var look := to
	if pitch != 0.0:
		var flat := to - up * to.dot(up)
		var side := flat.normalized().cross(up).normalized()
		look = flat.normalized().rotated(side, deg_to_rad(pitch))
	await _bare_look(view, at, look, up, fov)

## The probe camera at `at` looking along `look`, hull-free, one render.
func _bare_look(view: String, at: Vector3, look: Vector3, up: Vector3, fov := 0.0) -> void:
	if _cam == null:
		_cam = Camera3D.new()
		_cam.name = "ProbeCamera"
		_cam.far = BodyProxy.VIEW_FAR
		_scene.add_child(_cam)
		_cam.add_to_group(Universe.EXTERIOR_SPACE)
	var default_fov := _cam.fov
	if fov > 0.0:
		_cam.fov = fov
	_cam.cull_mask = 1 | BodyProxy.FAR_VISUAL_LAYER
	var hud := _scene.get_node("HudRoot")
	hud.set("visible", false)
	await _camera_shot(view, Transform3D(Basis.looking_at(look, up), at))
	hud.set("visible", true)
	_cam.cull_mask = 1 | ExteriorBuilder.OWN_HULL_LAYER | BodyProxy.FAR_VISUAL_LAYER
	_cam.fov = default_fov

## The canopy's own point of view (the hull turned on `target`, an engine point),
## with the probe camera at the canopy's place, hull-free: the same view as
## seated without the cabin's frame.
func _look_from_canopy(view: String, target: Vector3) -> void:
	# Off to one side, so the hull is not in the picture.
	var at := _starter.canopy_camera.global_position + _starter.exterior.global_basis.x * EYE_OFF
	await _bare_look(view, at, target - at, _starter.exterior.global_basis.y)

## Seated, the hull's nose turned on `target` (an engine point), one render and
## the frame rate.
func _seated_look(view: String, target: Vector3) -> void:
	var hull := _starter.exterior
	var up := _up(hull.global_position)
	var to := target - hull.global_position
	hull.global_transform = Transform3D(Basis.looking_at(to, up), hull.global_position)
	await _seconds(0.5)
	await _shot(view)
	await _reading("seated at the helm, %s" % view)

## One render once the mood has caught up, to <out>/<view>.png; the wash forced
## each frame if one was asked for.
func _shot(shot_name: String) -> void:
	await _seconds(0.3)
	# The forest fog eases over seconds; a probe has teleported, so take it at once (as a load does).
	var am_snap: AirMood = _scene.get("air_mood")
	if am_snap != null:
		am_snap.snap()
	for i in 5:
		if _wash >= 0.0:
			BodyLook.set_far_wash(_env().fog_light_color, _wash)
		await process_frame
	_apply_hide()
	await process_frame
	var image := root.get_viewport().get_texture().get_image()
	var file := "%s/%s.png" % [_out, shot_name]
	image.save_png(file)
	print("render  %s" % file)
	var w := _stars.whereabouts
	var env := _env()
	var am_now: AirMood = _scene.get("air_mood")
	print("air     %s: altitude %.0f m, air %.4f, sun_up %.3f, fog %s %s, forest %.2f, wash %.2f, tonemap %d, sky top #%s horizon #%s, ambient %.2f" % [
		shot_name, w.altitude(), w.air(), w.sun_up(), "on" if env.fog_enabled else "off", _sci(env.fog_density),
		am_now.forest if am_now != null else -1.0,
		1.0 - BodyLook.far_material().albedo_color.r,
		env.tonemap_mode, Color(_sky().get_shader_parameter(&"sky_top_color")).to_html(false), Color(_sky().get_shader_parameter(&"sky_horizon_color")).to_html(false), env.ambient_light_energy])

func _all_nodes(n: Node) -> Array:
	var out := [n]
	for c in n.get_children():
		out.append_array(_all_nodes(c))
	return out

func _apply_hide() -> void:
	for h in _hide:
		match h:
			"dust": _stars.dust.visible = false
			"sand": _stars.sand.visible = false; _stars.sand.emitting = false
			"snow": _stars.snow.visible = false; _stars.snow.emitting = false
			"halo": _stars.halo.visible = false
			"belts":
				for b in _stars.belts:
					b.visible = false
			"wadis": _stars.proxy(_wadis.id).visible = false
			"sun": _stars.proxy(_stars.recipe.star.id).visible = false
			"surface": _stars.proxy(_kindl.id).visible = false
			"particles":
				for n in _all_nodes(root):
					if (n is GPUParticles3D or n is CPUParticles3D) and n.visible:
						n.visible = false
			"dump":
				print("dump    %d nodes" % _all_nodes(root).size())
				for n in _all_nodes(root):
					if (n is GPUParticles3D or n is CPUParticles3D) and n.visible:
						print("dump    %s %s emitting=%s at %s amount=%s" % [n.get_class(), n.get_path(), n.emitting, n.global_position, n.amount])
			"cover":
				# Every world's ground cover (stones, tufts, shards, firs): Kindl's surface, not
				# only the probe's own _surface (which may be WADIS's, or none).
				for id: StringName in [_kindl.id, _wadis.id]:
					var proxy: BodyProxy = _stars.proxy(id)
					var s: WorldSurface = proxy.surface() if proxy != null else null
					if s != null and s.cover != null:
						s.cover.visible = false

## Snow-capped stones and ice shards (Task 12): the chunk within 1.5 km of the landing with the most
## capped stone, and the one with the most shards, each seen from 8 m at eye height.
func _from_kindl_cover() -> void:
	if not (_wanted("snow_stones") or _wanted("snow_shards")):
		return
	if not await _to_kindl_world():
		return
	var land := _place_dir(&"landing")
	var t1 := _tangents(land)[0]
	var t2 := land.cross(t1)
	var depth := CubeSphere.depth_for(_terrain.radius)
	var seen := {}
	var best_stone := Vector3.ZERO
	var best_size := 0.0
	var best_shard := Vector3.ZERO
	var best_shards := 0
	for i in range(-30, 31):
		for j in range(-30, 31):
			var key := CubeSphere.key_for(_step(land, t1 * i + t2 * j, 50.0 * sqrt(float(i * i + j * j))), depth)
			if seen.has(key):
				continue
			seen[key] = true
			var cover := GroundCover.scatter(_terrain, key)
			var centre := Vector3(TerrainChunkData.centre_of(_terrain, key))
			var size := 0.0
			var biggest := 0.0
			var where := Vector3.ZERO
			for b: Array in cover.boulders:
				if CoverField.is_capped(b):
					size += float(b[3])
					if float(b[3]) > biggest:
						biggest = float(b[3])
						where = ((b[0] as Transform3D).origin + centre).normalized()
			if size > best_size and biggest > 1.5 and biggest < 4.0:
				best_size = size
				best_stone = where
			if cover.shards.size() > best_shards:
				best_shards = cover.shards.size()
				var sum := Vector3.ZERO
				for s: Array in cover.shards:
					sum += (s[0] as Transform3D).origin
				best_shard = (sum / cover.shards.size() + centre).normalized()
	for view: String in ["snow_stones", "snow_shards"]:
		if not _wanted(view):
			continue
		var target := best_stone if view == "snow_stones" else best_shard
		if target == Vector3.ZERO:
			print("cover   %s: none found" % view)
			continue
		var way := _flat_to(target, _to_star())
		var spot := _step(target, -way, 8.0)
		print("cover   %s: %.0f m from the landing, %.1f m total capped / %d shards in its chunk" % [
			view, target.angle_to(land) * _kindl.radius, best_size, best_shards])
		var side := way.cross(spot).normalized()
		# _eye_view puts the camera EYE_OFF to the side of the point it is given.
		await _eye_view(view, _step(spot, -side, EYE_OFF), way, -6.0, 80.0)
## The forest fog at dusk and at night: a forest where the sun is in the band, the densest stand within
## 1.5 km of it, at eye height in it, toward the sun (dusk) or WADIS (night).
func _from_kindl_forest_light() -> void:
	var bands := {"forest_dusk": Vector2(0.0, 6.0), "forest_night": Vector2(-25.0, -12.0)}
	if not bands.keys().any(func(v: String) -> bool: return _wanted(v)):
		return
	if not await _to_kindl_world():
		return
	var star := _to_star()
	for view: String in bands:
		if not _wanted(view):
			continue
		var band: Vector2 = bands[view]
		var rng := RandomNumberGenerator.new()
		rng.seed = 91
		# A forest site near the band, then its densest stand (up to 1.5 km on, which moves the sun by
		# several degrees on Kindl): keep looking until the stand itself is in the band.
		var best := Vector3.ZERO
		var tries := 0
		for i in 400000:
			var d := WorldTerrain._direction(rng)
			var sun := _elev(d, star)
			if sun < band.x - 8.0 or sun > band.y + 8.0 or not _terrain.may_be_forest(d):
				continue
			if not _terrain.in_forest(d, _terrain.slope_at(d)):
				continue
			var stand := _densest_forest(d)
			tries += 1
			var at_stand := _elev(stand, star)
			if at_stand >= band.x and at_stand <= band.y:
				best = stand
				break
			if tries >= 40:
				break
		if best == Vector3.ZERO:
			print("%s no forest found with the sun %s deg" % [view, band])
			_fails += 1
			continue
		var way := _flat_to(best, star if view == "forest_dusk" else _to_wadis())
		# The focus (and so the forest fog's sample) is at the eye's own place, as a player's is.
		await _hold_at(_step(best, -way, 20.0), 30.0, way)
		await _seconds(1.0)
		var at := _centre() + best * (_ground_r(best) + EYE)
		await _bare_look(view, at, way.rotated(way.cross(best).normalized(), deg_to_rad(4.0)), best, 80.0)
		print("light   %s: the sun %.1f deg up" % [view, _elev(best, star)])

## Kindl's firs (Task 13): the densest forest within 1.5 km of the landing, at eye height in it and from
## its edge, seated in it, from 300 m over it, and from 1 km over the landing down the valley.
func _from_kindl_forest() -> void:
	var views := ["forest_eye", "forest_foot", "forest_edge", "forest_200m", "forest_200m_seated", "forest_seated", "forest_300m", "forest_1km"]
	if not views.any(func(v: String) -> bool: return _wanted(v)):
		return
	if not await _to_kindl_world():
		return
	var land := _place_dir(&"landing")
	var star := _to_star()
	var best := _densest_forest(land)
	var way := _flat_to(best, star)
	if _wanted("forest_eye"):
		await _hold_at(_step(best, -way, 80.0), 30.0, way)
		await _seconds(1.0)
		var at := _centre() + best * (_ground_r(best) + EYE)
		await _bare_look("forest_eye", at, way.rotated(way.cross(best).normalized(), deg_to_rad(4.0)), best, 80.0)
		_fir_report("forest_eye")
	if _wanted("forest_edge") or _wanted("forest_200m") or _wanted("forest_200m_seated"):
		# Out from the forest along the bearing that leaves it soonest, then 40 m on.
		var p1 := _tangents(best)[0]
		var p2 := best.cross(p1)
		var out_way := p1
		var out_m := INF
		for b in 24:
			var ang := TAU * b / 24.0
			var w := p1 * cos(ang) + p2 * sin(ang)
			for i in range(1, 80):
				var q := _step(best, w, i * 10.0)
				if not _terrain.in_forest(q, _terrain.slope_at(q)):
					var clear := true
					for k in range(1, 5):
						var r := _step(best, w, i * 10.0 + k * 10.0)
						clear = clear and not _terrain.in_forest(r, _terrain.slope_at(r))
					if clear and i * 10.0 < out_m:
						out_m = i * 10.0
						out_way = w
					if clear:
						break
		var spot := _step(best, out_way, out_m + 40.0)
		var back := _flat_to(spot, -out_way)
		print("forest  edge %.0f m out of the densest, the eye 40 m past it" % out_m)
		if _wanted("forest_edge"):
			await _hold_at(_step(spot, out_way, 80.0), 30.0, back)
			await _seconds(1.0)
			var at := _centre() + spot * (_ground_r(spot) + EYE)
			await _bare_look("forest_edge", at, back.rotated(back.cross(spot).normalized(), deg_to_rad(8.0)), spot, 80.0)
			_fir_report("forest_edge")
		# The edge from 200 m (the near firs' swap to cones), close in (25 deg across), and seated.
		var far_spot := _step(best, out_way, out_m + 200.0)
		var far_back := _flat_to(far_spot, -out_way)
		if _wanted("forest_200m"):
			await _hold_at(_step(far_spot, out_way, 80.0), 30.0, far_back)
			await _seconds(1.0)
			var at := _centre() + far_spot * (_ground_r(far_spot) + EYE)
			await _bare_look("forest_200m", at, far_back.rotated(far_back.cross(far_spot).normalized(), deg_to_rad(3.0)), far_spot, 25.0)
		if _wanted("forest_200m_seated"):
			await _hold_at(far_spot, 0.0, far_back)
			await _seconds(1.0)
			await _seated_look("forest_200m_seated", _starter.exterior.global_position + far_back * 1000.0)
	if _wanted("forest_foot"):
		# On foot (Checkpoint C): the probe camera at eye height at the focus in the densest forest,
		# the falling snow running round it, the frame rate read from there and one render.
		await _hold_at(best, 0.0, way)
		await _seconds(2.0)
		var foot := _starter.exterior.global_position + best * EYE
		var look := way.rotated(way.cross(best).normalized(), deg_to_rad(4.0))
		var snow: FallingSnow = _stars.snow
		print("forest  on foot: falling snow %s" % ("running" if snow != null and snow.emitting and snow.visible else "NOT running"))
		_cam_on(foot, look, best, 80.0)
		await _seconds(1.0)
		await _shot("forest_foot")
		await _reading("on foot in falling snow in the densest forest, forest_foot")
		_cam_off()
		_fir_report("forest_foot")
	if _wanted("forest_seated"):
		await _hold_at(best, 0.0, way)
		await _seconds(1.0)
		await _seated_look("forest_seated", _starter.exterior.global_position + way * 1000.0)
		_fir_report("forest_seated")
	if _wanted("forest_300m"):
		await _aerial("forest_300m", _step(best, -way, 400.0), 300.0, way, -14.0)
		_fir_report("forest_300m")
	if _wanted("forest_1km"):
		await _aerial("forest_1km", land, 1000.0, _flat_to(land, star), -24.0)
		_fir_report("forest_1km")

## The densest forest within 1.5 km of `land`: the 100 m grid point whose 9 x 9 patch 10 m apart is
## most in forest (the first such, nearest the grid's corner).
func _densest_forest(land: Vector3) -> Vector3:
	var t1 := _tangents(land)[0]
	var t2 := land.cross(t1)
	var best := land
	var best_n := -1
	for i in range(-15, 16):
		for j in range(-15, 16):
			if i * i + j * j > 225:
				continue
			var p := _step(land, t1 * i + t2 * j, 100.0 * sqrt(float(i * i + j * j)))
			if not _terrain.may_be_forest(p):
				continue
			var n := 0
			var p1 := _tangents(p)[0]
			var p2 := p.cross(p1)
			for a in range(-4, 5):
				for b in range(-4, 5):
					var q := _step(p, p1 * a + p2 * b, 10.0 * sqrt(float(a * a + b * b)))
					if _terrain.in_forest(q, _terrain.slope_at(q)):
						n += 1
			if n > best_n:
				best_n = n
				best = p
	print("forest  densest %.0f m from the landing: %d of 81 in forest, ground %.0f m, range %.2f, slope %.0f deg" % [
		best.angle_to(land) * _kindl.radius, best_n, _terrain.height_at(best), _terrain.range_at(best), rad_to_deg(_terrain.slope_at(best))])
	return best

## The probe camera made current at `at`, hull-free, until `_cam_off`.
func _cam_on(at: Vector3, look: Vector3, up: Vector3, fov: float) -> void:
	if _cam == null:
		_cam = Camera3D.new()
		_cam.name = "ProbeCamera"
		_cam.far = BodyProxy.VIEW_FAR
		_scene.add_child(_cam)
		_cam.add_to_group(Universe.EXTERIOR_SPACE)
	_cam.cull_mask = 1 | BodyProxy.FAR_VISUAL_LAYER
	_cam.fov = fov
	_cam.global_transform = Transform3D(Basis.looking_at(look, up), at)
	_cam.current = true
	_scene.get_node("HudRoot").set("visible", false)

func _cam_off() -> void:
	_cam.current = false
	_scene.get_node("HudRoot").set("visible", true)

## What the cover draws of the firs now: blocks, firs and the last frame's draw calls.
func _fir_report(view: String) -> void:
	var cover := _surface.cover
	var near_blocks := 0
	var far_blocks := 0
	var near_firs := 0
	var far_firs := 0
	var nodes := 0
	for k in cover.fir_keys():
		var block: Node = cover._firs[k]
		var far: bool = String(block.name).begins_with("FarFirs")
		if far:
			far_blocks += 1
		else:
			near_blocks += 1
		for m: MultiMeshInstance3D in block.get_children():
			nodes += 1
			if m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY or String(m.name) == "FirCones":
				continue
			if far:
				far_firs += m.multimesh.instance_count
			else:
				near_firs += m.multimesh.instance_count
	var stats := cover.fir_stats()
	var vp := root.get_viewport().get_viewport_rid()
	print("firs    %s: %d near blocks (%d firs), %d far blocks (%d cones), %d fir MultiMesh nodes; %d blocks built, mean %.1f ms, worst %.1f ms; the frame: %d draw calls, %d objects, %d primitives" % [
		view, near_blocks, near_firs, far_blocks, far_firs, nodes, stats[0], stats[1], stats[2],
		RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
		RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME),
		RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)])
