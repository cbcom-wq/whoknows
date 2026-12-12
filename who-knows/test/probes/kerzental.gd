extends "res://test/probes/kindl_render.gd"

# Kerzental's spots (docs/superpowers/specs/2026-12-11-kindl-village-design.md §8): the render and
# frame-rate probe every checkpoint of the village uses. Kindl is `p3.m1`, the place `kerzental`.
# Run WITHOUT --headless, with no other Godot running:
#
#   godot --path who-knows --resolution 1280x720 \
#     --script res://test/probes/kerzental.gd -- <abs out dir> spot=<name>[,<name>] [state=restored|attack] [shot=<abs png>]
#   godot ... -- <abs out dir> sweep [state=...]
#
# Each spot is a PNG <out>/<name>.png (or `shot=` for a single spot), and a frame rate over
# FPS_SECONDS at it. `sweep` runs every spot in SPOTS in turn and prints the table. `state=` is
# which state the village is in (restored, the default here, or attack): the probe sets the scene's
# KerzentalState before the place loads, and PlaceField builds the town in it. Each spot also prints the frame's draw calls and
# primitives, and the town's own triangles are counted once. Spots, in the place's frame (east, north in metres; the concept's (x, z) is
# east = x, north = -z), the eye 1.6 m over the ground unless the spot says:
#
#   pad / pad_path / gate   the village's pad looking at the south gate; half way there; outside the gate looking up the street
#   square   where the main street comes into the market square (north 44), looking at the tree; the
#            fallen tree (under attack) lies away from you, toward the forks, as in the concept
#   main     the concept's walk: the main street's far end, 80 m off, looking up it to the square
#   back     Hintergasse, the back street, on its middle line (east -38), looking north
#   see      Seestrasse from its west end, looking east along it to the track's head
#   hover    60 m over the square, looking down-north at 40 deg
#   hill     the higher ground 300-500 m west of the village, looking east over it
#   track_0 / _300 / _700 / _end   on the forest track at that distance, looking along it
#   air      400 m over the track at 500 m (inside Kindl's air), looking along it 26 deg down: the spruce from the air
#   range    2 km over the forest along the track, looking along it 52 deg down (Kindl is small: from 2 km its horizon dips 39 deg)
#   orbit    25 km over Kindl, the site toward the sun side, the moon whole
#   (Task 12 adds the rooms here: church, inn, rathaus, home; Task 12a: gasthof_hall, gasthof_room,
#   badehaus_out (the deck from the lake's edge), sauna, quiet, massage, deck)

## The spots: name -> [from (east, north), toward (east, north), pitch deg, fov, height m over the ground].
## `hill`, the track's and the aerial ones are worked out in `_spots`.
const TOWN_SPOTS := {
	"square": [[0.0, 44.0], [0.0, 28.0], 3.0, 80.0, 1.6],
	"main": [[0.0, 80.0], [0.0, 28.0], 4.0, 80.0, 1.6],
	"back": [[-38.0, 10.0], [-38.0, 100.0], 2.0, 80.0, 1.6],
	"see": [[10.0, 60.0], [96.0, 60.0], 2.0, 80.0, 1.6],
	"hover": [[0.0, 28.0], [0.0, 100.0], -40.0, 80.0, 60.0],
	"pad": [[-176.0, -148.0], [-18.0, -56.0], 2.0, 80.0, 1.6],
	"pad_path": [[-96.0, -103.0], [-18.0, -56.0], 2.0, 80.0, 1.6],
	"gate": [[-8.0, -76.0], [0.0, 40.0], 3.0, 80.0, 1.6],
}
## The rooms (Task 12): name -> [building, from (x, z in the room's frame), toward (x, z), pitch deg, fov, eye height over the
## ground (the floor is 0.12 up: the eye is 1.6 over it)]. The room's frame: the middle of its floor, the door's wall at -z.
const ROOM_SPOTS := {
	"church": ["church", [0.0, -9.0], [0.0, 10.0], 7.0, 80.0, 1.72],
	"inn": ["inn", [2.875, -3.6], [-2.6, 1.8], 0.0, 80.0, 1.72],
	"rathaus": ["rathaus", [-2.0, -3.8], [2.6, 1.0], 0.0, 80.0, 1.72],
	"home": ["home", [0.93, -3.6], [-1.6, 3.0], 0.0, 80.0, 1.72],
	"church_altar": ["church", [0.0, 5.0], [0.0, -14.0], 2.0, 80.0, 1.72],
	"church_porch": ["church", [0.0, -12.0], [0.0, -16.0], 0.0, 80.0, 1.72],
	"inn_bar": ["inn", [1.5, 0.8], [-3.0, 3.2], 0.0, 80.0, 1.72],
	"inn_hearth": ["inn", [1.5, -2.0], [-5.0, 0.0], 0.0, 80.0, 1.72],
	"rathaus_radio": ["rathaus", [-1.2, -1.0], [4.5, 0.0], 0.0, 80.0, 1.72],
	"rathaus_stair": ["rathaus", [1.0, -2.5], [-4.2, 3.0], 5.0, 80.0, 1.72],
	"home_tree": ["home", [1.0, 0.2], [-2.3, 3.5], 0.0, 80.0, 1.72],
	"home_stove": ["home", [-1.0, -0.5], [2.8, 3.8], 0.0, 80.0, 1.72],
	"gasthof_hall": ["gasthof", [2.2, -0.8], [-2.5, 3.0], 0.0, 80.0, 1.72],
	"gasthof_room": ["gasthof", [0.4, 0.5], [4.6, 2.4], 0.0, 80.0, 5.22],
	"badehaus_out": ["badehaus", [-8.5, 13.4], [1.0, 6.0], 0.0, 80.0, 1.72],
	"sauna": ["badehaus", [-2.5, 3.3], [-4.6, 0.8], 0.0, 80.0, 1.72],
	"quiet": ["badehaus", [1.9, 0.9], [-0.8, 3.2], 0.0, 80.0, 1.72],
	"massage": ["badehaus", [2.95, 2.6], [5.0, 0.9], 0.0, 80.0, 1.72],
	"deck": ["badehaus", [1.65, 5.2], [-0.5, 11.0], 0.0, 80.0, 1.72],
}
const TRACK_STARTS := [96.0, 60.0]
const TRACK_BEARING := 60.0
const TRACK_LENGTH := 1800.0
const TRACK_AT := {"track_0": 0.0, "track_300": 300.0, "track_700": 700.0, "track_end": 1800.0}
const SWEEP := ["pad", "pad_path", "gate", "square", "main", "back", "see", "hover", "church", "inn", "rathaus", "home", "gasthof_hall", "gasthof_room", "badehaus_out", "sauna", "quiet", "massage", "deck", "hill", "track_0", "track_300", "track_700", "track_end", "air", "range", "orbit"]
const ORBIT_HEIGHT := 25000.0
const RANGE_HEIGHT := 2000.0
const AIR_HEIGHT := 400.0

var _kz: PlaceDesign
var _state := "restored"
var _spots_wanted := PackedStringArray()
var _shot_file := ""
var _table: Array[String] = []
var _counted := false
## Every frame since the probe hooked in: [clock us, length ms]; the clock of the last frame.
var _all: Array = []
var _last_us := Time.get_ticks_usec()
var _built_us := 0
var _place_us := 0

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
		if a == "sweep":
			_spots_wanted = PackedStringArray(SWEEP)
		elif a.begins_with("spot="):
			_spots_wanted = a.substr(5).split(",")
		elif a.begins_with("state="):
			_state = a.substr(6)
			if _state != "restored" and _state != "attack":
				print("kerzental  state=%s: say restored or attack" % _state)
				quit(1)
				return
		elif a.begins_with("shot="):
			_shot_file = a.substr(5)
		elif a.begins_with("hide="):
			_hide = a.substr(5).split(",")
	if _spots_wanted.is_empty():
		print("kerzental  say spot=<name>[,<name>] or sweep; spots: %s" % ", ".join(SWEEP))
		quit(1)
		return
	print("gpu     %s (%s)" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_vendor()])
	print("kerzental  state %s" % _state)
	var system: SystemRecipe = _scene.get("system")
	_kindl = system.body(KINDL_ID)
	_wadis = system.body(&"p3")
	for p in system.places():
		if p.id == &"kerzental" and p.body_id == _kindl.id:
			_kz = p
	if _kz == null:
		print("kerzental  no place kerzental on Kindl")
		quit(1)
		return
	(_scene.get("kerzental_state") as KerzentalState).set_attack(_state == "attack")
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
	var places: PlaceField = _scene.get("places")
	_scene.get_tree().process_frame.connect(func() -> void:
		var now := Time.get_ticks_usec()
		_all.append([now, (now - _last_us) / 1000.0])
		_last_us = now)
	places.place_built.connect(_on_built)
	if places.loaded(&"kerzental") != null:
		_on_built(&"kerzental", places.loaded(&"kerzental"))
	print("kerzental  sun %.1f deg up at the site; sun bearing in the place frame %.0f" % [_elev(_kz.dir(), _to_star()), _sun_bearing_in_place()])
	for name in _spots_wanted:
		await _visit(name)
	_let_go()
	print("        the frame rate, each over %.0f s:" % FPS_SECONDS)
	for line in _readings:
		print("        %s" % line)
	print("kerzental  %s" % ("ALL OK" if _fails == 0 else "%d FAILED" % _fails))
	quit(0 if _fails == 0 else 1)

# --- the state and the town's numbers --------------------------------------------

## The place was built: the town stands over the next frames; each frame's time while it does is
## watched (the worst is printed), then the town's triangles are counted the first time. The state is
## the scene's (set before the place loads, from `state=`).
func _on_built(id: StringName, node: Node3D) -> void:
	if id != &"kerzental":
		return
	_place_us = Time.get_ticks_usec()
	_built_us = Time.get_ticks_usec()
	var times: Array[float] = []
	var last := Time.get_ticks_usec()
	while KerzentalBuild.busy(node):
		await _frames(1)
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		last = now
	times.sort()
	print("kerzental  built in %d frames; frame times while it did: median %.1f ms, 95th %.1f, worst %.1f (the build's own worst slice %.1f ms in %s) (state %s)" % [
		times.size(), times[times.size() / 2] if not times.is_empty() else 0.0,
		times[int(times.size() * 0.95)] if not times.is_empty() else 0.0, times.back() if not times.is_empty() else 0.0,
		float(node.get_meta(&"kerzental_worst_us", 0)) / 1000.0, node.get_meta(&"kerzental_worst_stage", ""), _state])
	var tail_us := int(node.get_meta(&"kerzental_tail_us", 0))
	print("kerzental  the longest dressing kit commit: %.1f ms" % (int(node.get_meta(&"kerzental_commit_us", 0)) / 1000.0))
	print("kerzental  the build's unbudgeted tail (lights + swap into the tree): %.1f ms" % (tail_us / 1000.0))
	# The slowest frames overall, and where each stood against the place's being made.
	var slow := _all.duplicate()
	slow.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	for i in mini(4, slow.size()):
		print("kerzental  slow frame %.1f ms, %+.2f s from place_built" % [slow[i][1], (float(slow[i][0]) - float(_place_us)) / 1e6])
	if not _counted:
		_counted = true
		var t0 := Time.get_ticks_usec()
		_census(node)
		print("kerzental  (the probe's own triangle census took %.0f ms, in one frame: that is the long frame after the build)" % ((Time.get_ticks_usec() - t0) / 1000.0))

## The town's triangles: each mesh's and each MultiMesh's (instances times its mesh's).
func _census(node: Node3D) -> void:
	var meshes := 0
	var tris := 0
	var bulbs := 0
	var bulb_tris := 0
	for c in node.find_children("*", "GeometryInstance3D", true, false):
		if c is MeshInstance3D and (c as MeshInstance3D).mesh != null:
			var m: Mesh = (c as MeshInstance3D).mesh
			for k in m.get_surface_count():
				tris += _tris_of(m, k)
			meshes += 1
		elif c is MultiMeshInstance3D:
			var mm: MultiMesh = (c as MultiMeshInstance3D).multimesh
			bulbs += mm.instance_count
			bulb_tris += mm.instance_count * _tris_of(mm.mesh, 0)
			meshes += 1
	var lights := node.find_children("*", "OmniLight3D", true, false).size()
	print("town    %d triangles in meshes, %d bulbs (%d triangles), %d mesh nodes (draws before culling), %d real lights" % [
		tris, bulbs, bulb_tris, meshes, lights])

static func _tris_of(m: Mesh, surface: int) -> int:
	var arrays := m.surface_get_arrays(surface)
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	if not index.is_empty():
		return index.size() / 3
	return (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3

# --- the spots --------------------------------------------------------------------

## The direction of the place's layout point (east, north), on Kindl.
func _at(en: Array) -> Vector3:
	return _kz.local_dir(float(en[0]), float(en[1]), _kindl.radius)

## The point `m` metres along the track from its head.
func _track_point(m: float) -> Array:
	return [TRACK_STARTS[0] + sin(deg_to_rad(TRACK_BEARING)) * m, TRACK_STARTS[1] + cos(deg_to_rad(TRACK_BEARING)) * m]

## The sun's bearing in the place frame, deg clockwise from north.
func _sun_bearing_in_place() -> float:
	var up := _kz.dir()
	var north := _flat_to(up, _at([0.0, 1000.0]))
	var east := _flat_to(up, _at([1000.0, 0.0]))
	var s := _flat_to(up, _to_star())
	return fposmod(rad_to_deg(atan2(s.dot(east), s.dot(north))), 360.0)

## Waits for the town to stand (it builds over frames once the place loads), at most 60 s.
func _town_stands() -> void:
	var places: PlaceField = _scene.get("places")
	var n := 0
	while n < 3600 and (places.loaded(&"kerzental") == null or not _counted):
		await _frames(1)
		n += 1

func _visit(spot: String) -> void:
	print("kerzental  --- %s" % spot)
	if TOWN_SPOTS.has(spot):
		var s: Array = TOWN_SPOTS[spot]
		await _stand(spot, _at(s[0]), _at(s[1]), s[2], s[3], s[4])
	elif ROOM_SPOTS.has(spot):
		var s: Array = ROOM_SPOTS[spot]
		var from := _room_point(str(s[0]), s[1])
		var to := _room_point(str(s[0]), s[2])
		# A room is a few metres across: the way it looks is kept, the target sent 60 m off (a unit direction
		# on a 7 km world holds only so many digits of a 5 m difference).
		var way := Vector2(float(to[0]) - float(from[0]), float(to[1]) - float(from[1]))
		to = [float(from[0]) + way.normalized().x * 60.0, float(from[1]) + way.normalized().y * 60.0]
		await _stand(spot, _at(from), _at(to), s[3], s[4], s[5])
	elif TRACK_AT.has(spot):
		var m: float = TRACK_AT[spot]
		await _stand(spot, _at(_track_point(m)), _at(_track_point(m + 60.0)), 1.0, 80.0, EYE)
	elif spot == "hill":
		var h := _hill()
		await _stand(spot, h[0], h[1], h[2], 80.0, EYE)
	elif spot == "range":
		var over := _at(_track_point(900.0))
		await _aerial_spot(spot, over, RANGE_HEIGHT, _flat_to(over, _at(_track_point(960.0))), -52.0)
	elif spot == "air":
		var over := _at(_track_point(500.0))
		await _aerial_spot(spot, over, AIR_HEIGHT, _flat_to(over, _at(_track_point(560.0))), -26.0)
	elif spot == "orbit":
		await _orbit()
	else:
		print("kerzental  no spot called %s" % spot)
		_fails += 1

## The place's (east, north) of the point (x, z) in building `id`'s room frame (the middle of its floor,
## the door's wall toward -z): the building's centre, the point turned by its bearing.
func _room_point(id: String, local: Array) -> Array:
	var layout := _kz.layout()
	var at := Vector2.ZERO
	var y := 0.0
	if layout.has(id):
		var c: Dictionary = layout[id]
		at = Vector2(float(c["at"][0]), -float(c["at"][1]))
		y = deg_to_rad(180.0 - float(c.get("faces", 180.0)))
	else:
		for h: Dictionary in KerzentalBuild._houses(layout):
			if str(h["id"]) == id:
				at = Vector2(float(h["x"]), float(h["z"]))
				y = float(h["Y"])
	var a := -float(local[0])
	var b := -float(local[1])
	var x := at.x + a * cos(y) + b * sin(y)
	var z := at.y - a * sin(y) + b * cos(y)
	return [x, -z]

## At `height` m over the ground at `from`, looking toward `to` (both directions on Kindl), `pitch` deg up:
## the hull held 60 m behind (out of the lens, its layer off), a render and the frame rate from there.
func _stand(view: String, from: Vector3, to: Vector3, pitch: float, fov: float, height: float) -> void:
	var fwd := _flat_to(from, to)
	var back := _step(from, -fwd, 60.0)
	await _hold_at(back if height < 10.0 else from, 3.0 if height < 10.0 else height, fwd)
	await _town_stands()
	await _seconds(1.5)
	var at := _centre() + from * (_ground_r(from) + height)
	var look := fwd.rotated(fwd.cross(from).normalized(), deg_to_rad(pitch))
	_cam_on(at, look, from, fov)
	# The parked hull would throw its shadow across a ground view: hide it for the render.
	_starter.exterior.visible = height >= 10.0
	await _seconds(1.0)
	await _shot(view)
	_frame_info(view)
	await _reading("at %s, eye %.1f m over the ground, state %s" % [view, height, _state])
	_cam_off()
	_starter.exterior.visible = true
	_keep(view)
	print("kerzental  %s: ground %.1f m, sun %.1f deg up" % [view, _terrain.height_at(from), _elev(from, _to_star())])

## 2 km up and the like: a probe camera 40 m off the hull, looking `pitch` deg up of the way `forward`.
func _aerial_spot(view: String, dir: Vector3, height: float, forward: Vector3, pitch: float) -> void:
	await _hold_at(dir, height, forward)
	await _seconds(1.5)
	var hull := _starter.exterior
	var at := hull.global_position + hull.global_basis.x * 40.0
	var look := forward.rotated(forward.cross(dir).normalized(), deg_to_rad(pitch))
	_cam_on(at, look, dir, 80.0)
	print("kerzental  %s: camera %.0f m over the centre-radius, look %.1f deg from the horizon, hull %.0f m over its ground" % [view, (at - _centre()).length() - _kindl.radius, rad_to_deg(asin(look.normalized().dot(_up(at)))), _alt(_starter)])
	await _seconds(1.0)
	await _shot(view)
	_frame_info(view)
	await _reading("at %s, %.0f m over the ground, state %s" % [view, height, _state])
	_cam_off()
	_keep(view)

## 25 km over Kindl, the site on the sun's side, the moon whole.
func _orbit() -> void:
	var star := _to_star()
	var site := _kz.dir()
	var dir := (site * 0.6 + star * 0.5).normalized()
	await _hold_at(dir, ORBIT_HEIGHT, _flat_to(dir, star))
	await _seconds(1.5)
	var hull := _starter.exterior
	var at := hull.global_position + hull.global_basis.x * 40.0
	_cam_on(at, _centre() - at, _flat_to(dir, star), 40.0)
	await _seconds(1.0)
	await _shot("orbit")
	await _reading("at orbit, %.0f km over the ground, the site %.0f deg off straight down, state %s" % [ORBIT_HEIGHT / 1000.0, rad_to_deg(dir.angle_to(site)), _state])
	_cam_off()
	_keep("orbit")

## The hillside: the highest open (forest-free) ground up to 180 m over the floor (the village stands on the high ground, so a gentle hill is not there), 300-600 m from the square, in the sun's half
## (place bearings 190-330, the sun at 258 behind the camera), from which the square's ground is in
## sight over the terrain between (the floor is the high ground to the west, so there may be only
## a modest rise): [from, toward, pitch]. What it found is printed.
func _hill() -> Array:
	var village := _at([0.0, 0.0])
	var h_village := _terrain.height_at(village) + 4.0
	var best := Vector3.ZERO
	var best_h := -INF
	var best_en := [0.0, 0.0]
	for r in range(300, 601, 20):
		for bearing in range(190, 331, 5):
			var en := [sin(deg_to_rad(bearing)) * r, cos(deg_to_rad(bearing)) * r]
			var d := _at(en)
			var h := _terrain.height_at(d)
			if h <= best_h or h > h_village + 180.0 or _terrain.in_forest(d, _terrain.slope_at(d)) or _terrain.ground_at(d, 0.0) == &"ice":
				continue
			var clear := true
			for k in range(1, 40):
				var f := float(k) / 40.0
				var mid := d.slerp(village, f)
				if _terrain.height_at(mid) > lerpf(h + EYE, h_village, f) - 2.0:
					clear = false
					break
			if clear:
				best_h = h
				best = d
				best_en = en
	if best == Vector3.ZERO:
		print("kerzental  hill: no open ground with the village in sight")
		_fails += 1
		best = _at([-400.0, 0.0])
		best_h = _terrain.height_at(best)
	var run := best.angle_to(village) * _kindl.radius
	print("kerzental  hill: at (%.0f, %.0f), %.0f m from the village, ground %.1f m (the square's %.1f m)" % [
		best_en[0], best_en[1], run, best_h, _terrain.height_at(village)])
	return [best, village, rad_to_deg(atan2(h_village - best_h - EYE, run))]

## The whole frame's draw calls and primitives at `view` (everything drawn, not the town alone).
func _frame_info(view: String) -> void:
	print("frame   %s: %d draw calls, %d primitives, %d objects" % [view,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)])

## The shot's file also goes to `shot=` when a single spot is wanted.
func _keep(view: String) -> void:
	if _shot_file != "" and _spots_wanted.size() == 1:
		DirAccess.copy_absolute("%s/%s.png" % [_out, view], _shot_file)
