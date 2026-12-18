extends "res://test/probes/kindl_render.gd"

## Climbs from Kindl's landing out past SunClock.MERGE_TO while the one sun merges from the apparent
## turn into the true star, and renders each height toward the sun, toward the true star (where the
## far bodies come back) and down at Kindl (the day and night design §2a). Run WITHOUT --headless:
##
##   godot --path who-knows --resolution 1280x720 --script res://test/probes/day_night_handoff.gd \
##     -- <abs out dir> [night=<deg below horizon>] [theta=<deg>] [heights=<m,m,...>] \
##        [views=app,true,down,both]
##
## `night=` picks the clock angle that puts the apparent sun that many degrees under the landing's
## horizon (default 35; negative is over it: night=-3 is dusk); `theta=` sets the angle directly.
## The merge runs from the air's top to SunClock.MERGE_TO over Kindl's sphere. Each view is
## <out>/handoff_<height>_<view>.png.

const HEIGHTS: Array[float] = [3.0, 1000.0, 5000.0, 15000.0, 30000.0, 45000.0, 55000.0, 59000.0, 70000.0]
const CAMERA_ASIDE := 40.0
const GROUND_ASIDE := 60.0

var _night_deg := 35.0
var _theta := NAN
var _heights: Array[float] = HEIGHTS.duplicate()
var _views := PackedStringArray(["app", "true", "down"])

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
		if a.begins_with("night="):
			_night_deg = float(a.substr(6))
		elif a.begins_with("theta="):
			_theta = float(a.substr(6))
		elif a.begins_with("heights="):
			_heights.clear()
			for h in a.substr(8).split(","):
				_heights.append(float(h))
		elif a.begins_with("views="):
			_views = a.substr(6).split(",")
	print("gpu     %s (%s)" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_vendor()])
	var system: SystemRecipe = _scene.get("system")
	_kindl = system.body(KINDL_ID)
	_wadis = system.body(&"p3")
	if not await _to_the_planet():
		quit(1)
		return
	_terrain = WorldTerrain.new(_planet.recipe)
	_starter.flight_computer.assist_enabled = true
	await _sit(_starter)
	await _hide_the_card()
	if not await _to_kindl_world():
		quit(1)
		return
	var land := _place_dir(&"landing")
	var star := _to_star()
	var way := _flat_to(land, star)
	_pick_angle(system, land, star)
	print("handoff the sun merges from %.0f m (the air's top) to %.0f m; far bodies back from merge %.2f" % [
		_kindl.recipe.air_top(), SunClock.MERGE_TO, SunClock.FAR_FROM])
	for h in _heights:
		await _at_height(land, way, h, system)
	_let_go()
	print("handoff DONE")
	quit(0)

## Sets Kindl's clock: `theta=` as given, else the turn that puts the apparent sun `_night_deg` deg
## under the horizon at `land`.
func _pick_angle(system: SystemRecipe, land: Vector3, star: Vector3) -> void:
	var axis := SunClock.axis(system, _kindl)
	var best := 0.0
	if is_nan(_theta):
		var best_off := INF
		for d in 360:
			var off := absf(_elev(land, star.rotated(axis, deg_to_rad(d))) + _night_deg)
			if off < best_off:
				best_off = off
				best = float(d)
	else:
		best = _theta
	_set_clock(best)
	var apparent := star.rotated(axis, deg_to_rad(best))
	print("clock   angle %.0f deg: at the landing the true sun is %.1f deg up, the apparent sun %.1f deg up, %.0f deg apart; WADIS %.1f deg up" % [
		best, _elev(land, star), _elev(land, apparent), rad_to_deg(star.angle_to(apparent)), _elev(land, _to_wadis())])

## Turns Kindl's clock to `deg` and stops it there, so a slow probe does not drift off its light.
func _set_clock(deg: float) -> void:
	var clock: WorldClock = _scene.get("world_clock")
	clock.set_physics_process(false)
	var day := clock.day_seconds(KINDL_ID)
	var want := deg_to_rad(deg) / TAU * day
	var now := fposmod(float(clock.seconds.get(KINDL_ID, 0.0)), day)
	clock.advance(KINDL_ID, fposmod(want - now, day))

func _at_height(land: Vector3, way: Vector3, height: float, system: SystemRecipe) -> void:
	await _hold_at(land, height, way)
	await _seconds(1.5)
	var star := _to_star()
	var focus := _universe.to_universe(_universe.focus.global_position)
	var merge := SunClock.merge(system, focus)
	var apparent := SunClock.turned_dir(system, _kindl, 1.0 - merge)
	var shown := 0
	for p in _stars.proxies:
		if p.visible and p.body.kind != SystemBody.Kind.STAR and p.body.id != KINDL_ID and p.body.id != &"p3":
			shown += 1
	print("height  %6.0f m: air %.4f, merge %.3f, far fade %.3f (%d far bodies drawn); the sun %.1f deg up, %.1f deg off the true star (%.1f up); light %.2f; apparent disc %s, star's own %s" % [
		_alt(_starter), _stars.whereabouts.air(), merge, SunClock.far_fade(system, focus), shown,
		_elev(land, apparent), rad_to_deg(apparent.angle_to(star)), _elev(land, star), _sun_energy(),
		"on" if _stars.virtual_sun.visible else "off", "on" if _stars.proxy(_stars.recipe.star.id).get_node("Far").visible else "off"])
	var tag := "handoff_%05d" % int(height)
	var at: Vector3
	if height < 20.0:
		var side := way.cross(land).normalized()
		var spot := (land + side * (GROUND_ASIDE / _kindl.radius)).normalized()
		at = _centre() + spot * (_ground_r(spot) + EYE)
	else:
		var hull := _starter.exterior
		at = hull.global_position + hull.global_basis.x * CAMERA_ASIDE
	var up := (at - _centre()).normalized()
	for view in _views:
		match view:
			"app":
				await _sun_view(tag + "_app", at, up, apparent)
			"true":
				await _sun_view(tag + "_true", at, up, star)
			"both":
				# Wide, along the middle of the two suns, so both discs are in the frame.
				var mid := (apparent + star).normalized()
				var fwd := _flat_to(up, mid)
				var look := fwd.rotated(fwd.cross(up).normalized(), deg_to_rad(clampf(_elev(up, mid), 0.0, 60.0)))
				await _bare_look(tag + "_both", at, look, up, 120.0)
			"down":
				var fwd := _flat_to(up, star)
				var look := fwd.rotated(fwd.cross(up).normalized(), deg_to_rad(-35.0))
				await _bare_look(tag + "_down", at, look, up, 90.0)

func _sun_energy() -> float:
	return (_scene.get_node("DirectionalLight3D") as DirectionalLight3D).light_energy

## Looks toward `toward` (a direction from Kindl's centre): along its bearing, pitched to its height over
## this horizon (at least 4 deg under it), wide enough to hold the horizon.
func _sun_view(view: String, at: Vector3, up: Vector3, toward: Vector3) -> void:
	var fwd := _flat_to(up, toward)
	var pitch := clampf(_elev(up, toward), -4.0, 60.0)
	var look := fwd.rotated(fwd.cross(up).normalized(), deg_to_rad(pitch))
	await _bare_look(view, at, look, up, 100.0)
