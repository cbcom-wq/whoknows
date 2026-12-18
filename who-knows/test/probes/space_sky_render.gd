extends "res://test/probes/descent_render.gd"
# The sky beyond (docs/superpowers/specs/2026-12-10-space-sky-design.md §6; the
# plan's Task 3), rendered in the flight scene for the owner's checkpoint, with
# the frame rate. Run it WITHOUT --headless, with no other Godot running:
#
#   godot --path who-knows --resolution 1280x720 \
#     --script res://test/probes/space_sky_render.gd -- <abs out dir> [energy=<x>] [only=<group,...>]
#
# `energy=` draws the nebula at that NEBULA_ENERGY instead of SpaceSky's, to
# judge a value. `only=` runs just the named groups: space, canopy, flank,
# nights, wadis, kindl, cost.
#
#   space   in open space, two radii over WADIS with WADIS off to one side, a
#           free camera looking along the blue heart's way (space_heart, [fps]),
#           back from it, to either side, straight up and straight down (the
#           picture's poles); the heart checked at the middle of space_heart
#   canopy  seated at the starter's helm, the nose on the heart (canopy_seated,
#           [fps]); standing in the cabin at a porthole (canopy_porthole)
#   flank   the starter's shaded flank, the sun behind it, the sky's light in
#           the shade and today's flat ambient (flank_sky, flank_today)
#   nights  WADIS's night side from three radii out, the sky's light and today's
#           flat ambient (night_wadis_sky, _today); the same for Kindl after the kindl group
#   wadis   the way down into WADIS's air, seated toward the sun: over the air
#           (wadis_over), at its top (wadis_top, [fps]), half way (wadis_half),
#           30 m over the ground by day (wadis_day) and by night (wadis_night);
#           the nebula's turn: on the night side in thin air at two places a
#           quarter turn apart, a free camera along the heart's way, the heart
#           checked at the middle of both (turn_a, turn_b)
#   kindl   the same way down into Kindl's air (kindl_*) and Kindl's night side
#   cost    in open space: the frame rate with the nebula, without it, and
#           with the old procedural sky, so the sky's cost is plain
#
# Every render prints the air there and the sky's shares (nebula_show, the
# ambient's sky contribution). Run ship_probe.gd too: its rock night side,
# floods off and on, is the anti-goal's check (spec §3).

## The way to the nebula's blue heart, in the universe (= engine) frame: the
## paint tool's core_dir.
const HEART := Vector3(0.45, 0.12, -1.0)
## The free camera's field of view, deg.
const FREE_FOV := 70.0
## How far off the middle of the view the heart's centre may sit, a share of
## the view's width.
const HEART_SLOP := 0.06

var _free_cam: Camera3D
var _only: PackedStringArray = []
var _energy := -1.0

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("energy="):
			_energy = float(a.trim_prefix("energy="))
		elif a.begins_with("only="):
			_only = a.trim_prefix("only=").split(",")
	super._initialize()

func _wants(group: String) -> bool:
	return _only.is_empty() or _only.has(group)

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
	print("gpu     %s (%s)" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_vendor()])
	var mat := _env().sky.sky_material
	_check(mat is ShaderMaterial and (mat as ShaderMaterial).shader == SpaceSky.SHADER,
		"the outside's sky is SpaceSky's shader, read back at runtime (%s)" % mat)
	_check(_env().ambient_light_source == Environment.AMBIENT_SOURCE_SKY, "the shade takes the sky's light")
	if _energy >= 0.0:
		_sky().set_shader_parameter(&"nebula_energy", _energy)
	print("sky     nebula_energy %.3f" % float(_sky().get_shader_parameter(&"nebula_energy")))
	if not await _to_the_planet():
		print("sky     no planet")
		quit(1)
		return
	_starter.flight_computer.assist_enabled = true
	await _sit(_starter)
	await _hide_the_card()
	if _wants("space"):
		await _space()
	if _wants("cost"):
		await _cost()
	if _wants("canopy"):
		await _canopy()
	if _wants("flank"):
		await _flank()
	if _wants("nights"):
		await _night_side("night_wadis")
	if _wants("wadis"):
		await _way_down("wadis")
		await _turn()
	if _wants("kindl"):
		var kindl := _kindl()
		if kindl == null:
			_check(false, "Kindl is in the system")
		elif await _hop_to(kindl):
			await _sit(_starter)
			await _way_down("kindl")
			if _wants("nights"):
				await _night_side("night_kindl")
	_free_camera_off()
	_let_go()
	print("        the frame rate, each over %.0f s:" % FPS_SECONDS)
	for line in _readings:
		print("        %s" % line)
	print("sky     %s" % ("ALL OK" if _fails == 0 else "%d FAILED" % _fails))
	quit(0 if _fails == 0 else 1)

# --- the views -------------------------------------------------------------------

## Open space: WADIS off to one side (the hull's up is square to the heart's
## way), two radii over its ground; a free camera along six ways.
func _space_spot() -> Vector3:
	var h := HEART.normalized()
	return h.cross(Vector3.UP).normalized()

func _space() -> void:
	var dir := _space_spot()
	await _hold_at(dir, _planet.radius * 2.0, HEART.normalized())
	var h := HEART.normalized()
	var side := h.cross(Vector3.UP).normalized()
	for view: Array in [["space_heart", h], ["space_back", -h], ["space_left", -side], ["space_right", side],
			["space_up", Vector3.UP], ["space_down", Vector3.DOWN]]:
		await _free_shot(view[0], view[1])
		if view[0] == "space_heart":
			_heart_check(view[0])
			await _reading("in open space, the free camera on the heart")

func _cost() -> void:
	await _hold_at(_space_spot(), _planet.radius * 2.0, HEART.normalized())
	await _free_look(HEART.normalized())
	var sky := _sky()
	var with := await _reading("open space, the nebula drawn")
	sky.set_shader_parameter(&"nebula_show", 0.0)
	var without := await _reading("open space, the nebula hidden")
	sky.set_shader_parameter(&"nebula_show", 1.0)
	var env := _env()
	var old := ProceduralSkyMaterial.new()
	old.sky_top_color = SpacePalette.SPACE_SKY_TOP
	old.sky_horizon_color = SpacePalette.SPACE_SKY_HORIZON
	old.ground_horizon_color = SpacePalette.SPACE_SKY_HORIZON
	old.ground_bottom_color = SpacePalette.SPACE_GROUND_BOTTOM
	old.sky_curve = 0.15
	old.ground_curve = 0.15
	old.sun_angle_max = AirMood.SPACE_HALO_DEG
	env.sky.sky_material = old
	var before := await _reading("open space, the old procedural sky")
	env.sky.sky_material = sky
	await _frames(5)
	print("cost    the nebula %.2f ms; the new sky against the old %.2f ms" % [
		1000.0 / with - 1000.0 / without, 1000.0 / with - 1000.0 / before])

func _canopy() -> void:
	_free_camera_off()
	await _hold_at(_space_spot(), _planet.radius * 2.0, HEART.normalized())
	await _aboard()
	await _shot("canopy_seated")
	await _reading("seated, the nose on the heart")
	await _porthole("canopy_porthole")
	await _aboard()

## The starter's shaded flank: the sun behind the hull, a free camera 25 m off
## on the night side of it, a little above.
func _flank() -> void:
	await _hold_at(_space_spot(), _planet.radius * 2.0, HEART.normalized())
	var hull := _starter.exterior.global_position
	var sun := _sun_dir()
	var up := _up(hull)
	var eye := hull - sun * 25.0 + up * 6.0
	_free_camera_at(eye, hull)
	await _shot("flank_sky")
	await _today_shot("flank_today")

## The planet's night side from three radii out, a little toward the dusk so
## the edge shows, the sky's light and today's flat ambient.
func _night_side(prefix: String) -> void:
	var sun := _sun_dir()
	var across := sun.cross(Vector3.UP).normalized()
	var n := (-sun + across * 0.35).normalized()
	await _hold_at(n, _planet.radius * 2.0, n.cross(across).normalized())
	var eye := _centre() + n * _planet.radius * 3.0
	_free_camera_at(eye, _centre())
	await _shot(prefix + "_sky")
	await _today_shot(prefix + "_today")
	_free_camera_off()
	await _frames(3)

## Down into the planet's air, seated toward the sun's way on the day side.
func _way_down(prefix: String) -> void:
	_free_camera_off()
	var day := _day_spot()
	var forward := _sun_way(day)
	var top := _planet.recipe.air_top()
	for stop: Array in [["over", top * 1.2], ["top", top], ["half", top * 0.5], ["day", 30.0]]:
		await _hold_at(day, stop[1], forward)
		await _shot("%s_%s" % [prefix, stop[0]])
		if stop[0] == "top":
			await _reading("seated at %s's air top" % _planet.name)
	var night := -_sun_dir()
	await _hold_at(night, 30.0, _square_to(night))
	await _shot("%s_night" % prefix)

## The nebula fixed to the universe in air: on the night side, where the air
## is thin, at two places a quarter turn apart (two ups, two sky turns), a free
## camera along the heart's way. The heart must sit in the middle of both.
func _turn() -> void:
	var sun := _sun_dir()
	var across := sun.cross(Vector3.UP).normalized()
	var a := (-sun + across * 0.2).normalized()
	var b := (-sun * 0.6 + across.cross(sun).normalized() * 0.8).normalized()
	var height := _planet.recipe.air_top() * 0.9
	for spot: Array in [["turn_a", a], ["turn_b", b]]:
		var up: Vector3 = spot[1]
		await _hold_at(up, height, _square_to(up))
		await _free_shot(spot[0], HEART.normalized())
		_heart_check(spot[0])
	_free_camera_off()

# --- helpers ---------------------------------------------------------------------

## WADIS: the largest desert world with thick air, as desert_render picks it.
func _pick_planet(system: SystemRecipe) -> SystemBody:
	var chosen: SystemBody = null
	for p in system.planets():
		var r := p.recipe
		if r.is_desert() and r.atmosphere == WorldRecipe.Atmosphere.THICK \
				and (chosen == null or p.radius > chosen.radius):
			chosen = p
	_check(chosen != null, "the system has a desert world with thick air (WADIS)")
	return chosen if chosen != null else super(system)

## A level way under `up`, whichever way it points.
static func _square_to(up: Vector3) -> Vector3:
	var other := Vector3.UP if absf(up.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
	return up.cross(other).normalized()

## The day side spot with the sun 30 deg up (descent_render's SUN_DEG).
func _day_spot() -> Vector3:
	var sun := _sun_dir()
	var across := sun.cross(Vector3.UP).normalized()
	var tip := across.cross(sun).normalized()
	return (sun * sin(deg_to_rad(SUN_DEG)) + tip * cos(deg_to_rad(SUN_DEG))).normalized()

func _kindl() -> SystemBody:
	for b in (_scene.get("system") as SystemRecipe).bodies:
		if b.recipe != null and b.recipe.archetype == WorldRecipe.Archetype.SNOW:
			return b
	return null

## The same view lit as today: the shade's ambient a flat colour, not the sky.
func _today_shot(shot_name: String) -> void:
	var env := _env()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	await _shot(shot_name)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY

func _free_camera() -> Camera3D:
	if _free_cam == null:
		_free_cam = Camera3D.new()
		var chase := _starter.chase_camera
		_free_cam.cull_mask = chase.cull_mask
		_free_cam.near = chase.near
		_free_cam.far = chase.far
		_free_cam.fov = FREE_FOV
		_scene.add_child(_free_cam)
	_free_cam.current = true
	return _free_cam

func _free_camera_at(eye: Vector3, target: Vector3) -> void:
	var cam := _free_camera()
	var way := (target - eye).normalized()
	var up := Vector3.UP if absf(way.dot(Vector3.UP)) < 0.95 else Vector3.FORWARD
	cam.global_transform = Transform3D(Basis.looking_at(way, up), eye)

## The free camera at the hull, looking along `way`.
func _free_look(way: Vector3) -> void:
	var eye := _starter.exterior.global_position + _up(_starter.exterior.global_position) * 8.0
	_free_camera_at(eye, eye + way)
	await _frames(3)

func _free_shot(shot_name: String, way: Vector3) -> void:
	await _free_look(way)
	await _shot(shot_name)

func _free_camera_off() -> void:
	if _free_cam != null and _free_cam.current:
		_free_cam.clear_current(true)
		_director.camera().current = true

## The heart's centre: the centroid of the bluest pixels, weighted by how much
## bluer than red and green they are, against the middle of the last render.
func _heart_check(shot_name: String) -> void:
	var img := root.get_viewport().get_texture().get_image()
	var sum := Vector2.ZERO
	var weight := 0.0
	for y in range(0, img.get_height(), 4):
		for x in range(0, img.get_width(), 4):
			var c := img.get_pixel(x, y)
			var w := maxf(c.b - maxf(c.r, c.g) - 0.08, 0.0)
			sum += Vector2(x, y) * w * w
			weight += w * w
	if weight <= 0.0:
		_check(false, "%s: the blue heart is in view" % shot_name)
		return
	var at := sum / weight
	var off := (at - Vector2(img.get_width(), img.get_height()) * 0.5).length() / img.get_width()
	_check(off <= HEART_SLOP, "%s: the blue heart sits %.1f%% of the width off the middle (at most %.0f%%)" % [
		shot_name, off * 100.0, HEART_SLOP * 100.0])

func _shot(shot_name: String) -> void:
	await super._shot(shot_name)
	print("        sky shares: nebula_show %.3f, the shade's sky contribution %.3f" % [
		float(_sky().get_shader_parameter(&"nebula_show")), _env().ambient_light_sky_contribution])
