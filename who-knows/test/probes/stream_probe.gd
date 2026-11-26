extends "res://test/probes/desert_render.gd"

# How well WADIS's ground streams under low, fast flight (docs/superpowers/
# specs/2026-11-19-wadis-land-design.md §8.1). The starter is seated, flown
# along a fixed great circle FLY_OVER m over the ground, and every frame the
# probe takes three readings; then one line is printed per route:
#
#   route fps_min fps_mean lag_share lag_longest_s pops_within_300
#         speed_mean surface_ms_mean surface_ms_p95 hitch_ms_max
#
#   fps_min / fps_mean  the worst whole second's frames a second; all frames over the time
#   lag_share           the share of the detail-lag samples that lag. Each frame,
#                       LAG_POINTS points are spread over the ground within AHEAD
#                       m ahead of the ship (along it, and across it by up to
#                       +-40 m). A point lags when the chunk drawn under it (the
#                       deepest shown chunk holding it) is more than one level
#                       coarser than the quadtree wants there: the depth of the
#                       leaf of WorldSurface.leaves that holds it, the surface's
#                       own split rule's last selection (it is redone every
#                       RESELECT_AFTER m, so at worst that stale), so no second
#                       rule is written here. A hole counts as lagging.
#   lag_longest_s       the longest run of frames, in seconds, in each of which
#                       at least one of the points lags
#   pops_within_300     chunks shown or hidden (or freed) within POP_WITHIN m of
#                       the eye, in its view, with no ease running on them
#                       (_easing: none yet, so every swap is a pop)
#   speed_mean          the ground speed flown, m/s
#   surface_ms_*        StarSystem.place_all (the surface's update, on the main
#                       thread) a physics tick, mean and 95th percentile, ms
#   hitch_ms_max        the worst frame, ms
#
# The pass line (§8.1): lag_share <= LAG_SHARE, lag_longest_s <= LAG_MOST and
# pops_within_300 = 0, and at least FPS_FLOOR fps; a `verdict` line says which.
# A route's second line (`flown`) gives the height over the ground under the
# keel and the length flown.
#
# Each route is flown twice: `<name>` at the assist's limit for that height
# (the hull carried along the route at FlightComputer.speed_limit_now), and
# `<name>_off` with the assist off and boost and forward held, from that same
# speed (the hull is put back on the route and its velocity turned along it
# every tick, so the engines alone make the speed: with no air hold yet it
# grows). Routes are lat/lon pairs and everything used here exists on pre-land
# main too, so one file measures both trees. Run WITHOUT --headless and with no
# other Godot running:
#
#   godot --path who-knows --resolution 1280x720 \
#     --script res://test/probes/stream_probe.gd -- <dunes|canyon|range|coast|sea|all> [assist_off]
#
# `all` flies every route, assist on then off; a route alone flies the assist
# on unless `assist_off` follows it.

## Detail lag and pops (§8.1).
const AHEAD := 500.0
const LAG_POINTS := 64
const LAG_SHARE := 0.02
const LAG_MOST := 0.5
const POP_WITHIN := 300.0
## Over the ground, m (the highest within ROUTE_WINDOW samples either side).
const FLY_OVER := 30.0
const ROUTE_STEP := 20.0
const ROUTE_WINDOW := 3
## Every route's length along its great circle, m, on both trees.
const ROUTE_M := 6000.0
const WADIS_ID := &"p3"
const SETTLE_S := 1.0
## Fixed great circles on WADIS, [start lat, lon, end lat, lon] in degrees.
## Chosen from the world plan (Task 12) by a scratch script: dunes and sea whole
## stretches of that land with 400 / 600 m to spare either side, the canyon the
## straightest one that stays in a canyon, the range across the middle of the
## first range's spine, the coast along the shore of the best of the plan's
## shore sites (it follows it for under half of the way: the shore bends).
const ROUTES := {
	"dunes": [-60.000, -153.000, -55.289, -145.174],
	"canyon": [-65.950, -70.462, -71.342, -63.604],
	"range": [-7.750, 177.185, -10.560, 171.446],
	"coast": [-53.092, -166.237, -47.619, -171.213],
	"sea": [-60.000, -180.000, -53.705, -180.000],
}

func _initialize() -> void:
	_out = "user://stream_probe"
	DirAccess.make_dir_recursive_absolute(_out)
	# The frame rate is measured as combat_probe does: uncapped.
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_scene = load("res://scenes/flight_test.tscn").instantiate()
	_scene.save_enabled = false
	root.add_child(_scene)
	var shield := MouseShield.new()
	shield.name = "ProbeMouseShield"
	root.add_child(shield)
	# A script error mid-run stops _run without quitting: never hang.
	create_timer(3600.0).timeout.connect(func() -> void:
		_let_go()
		print("stream  TIMED OUT")
		quit(1))
	_run.call_deferred()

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
	var args := OS.get_cmdline_user_args()
	var which := args[0] if not args.is_empty() else "all"
	var off_only := args.size() > 1 and args[1] == "assist_off"
	if which != "all" and not ROUTES.has(which):
		print("stream  no route called %s: %s or all" % [which, ", ".join(ROUTES.keys())])
		quit(1)
		return
	print("gpu     %s (%s)" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_vendor()])
	if not await _to_the_planet():
		quit(1)
		return
	if _planet.id != WADIS_ID:
		print("stream  the chosen world is %s, not WADIS (%s): the routes are WADIS's" % [_planet.id, WADIS_ID])
		quit(1)
		return
	_terrain = WorldTerrain.new(_planet.recipe)
	_starter.flight_computer.assist_enabled = true
	await _sit(_starter)
	await _hide_the_card()
	print("columns route fps_min fps_mean lag_share lag_longest_s pops_within_300 speed_mean surface_ms_mean surface_ms_p95 hitch_ms_max")
	var names: Array = ROUTES.keys() if which == "all" else [which]
	var failed := 0
	for n: String in names:
		var modes := [false, true] if which == "all" else [off_only]
		for off: bool in modes:
			var passed := await _fly(n, off)
			if not passed:
				failed += 1
	_let_go()
	print("stream  %s" % ("DONE" if failed == 0 else "%d routes did not pass the pass line" % failed))
	quit(0)

func _dir(lat: float, lon: float) -> Vector3:
	return SystemDesign.dir_of(lat, lon)

## The directions of `name`'s route, ROUTE_STEP m apart along its great circle
## (the same length on every tree: ROUTE_M from the start toward the end).
func _route(route_name: String) -> PackedVector3Array:
	var r: Array = ROUTES[route_name]
	var a := _dir(r[0], r[1])
	var b := _dir(r[2], r[3])
	var angle := ROUTE_M / _planet.radius
	var out := PackedVector3Array()
	var n := int(ROUTE_M / ROUTE_STEP)
	var axis := a.cross(b).normalized()
	for i in n + 1:
		out.append(a.rotated(axis, angle * i / n))
	return out

## One route flown; true if it meets the pass line.
func _fly(route_name: String, assist_off: bool) -> bool:
	var dirs := _route(route_name)
	var n := dirs.size()
	var total := ROUTE_M
	var ground := PackedFloat32Array()
	for q in dirs:
		ground.append(_terrain.height_at(q))
	var height := PackedFloat32Array()
	for i in n:
		var hi := -INF
		for j in range(maxi(i - ROUTE_WINDOW, 0), mini(i + ROUTE_WINDOW, n - 1) + 1):
			hi = maxf(hi, ground[j])
		height.append(hi)
	var computer := _starter.flight_computer
	var hull := _starter.exterior
	var store := _starter.quantum.store
	computer.assist_enabled = true
	await _hold_at(dirs[0], height[0] + FLY_OVER - ground[0], _way_to(dirs[0], dirs[1]))
	await _seconds(SETTLE_S)
	var v0 := computer.speed_limit_now()
	if assist_off:
		computer.assist_enabled = false
		hull.freeze = false
		Input.action_press(&"move_forward")
		Input.action_press(&"boost")
	# State the tick's callback keeps.
	var st := {"s": 0.0, "v": v0, "ahead": Vector3.FORWARD, "done": false, "vsum": 0.0, "ticks": 0,
		"over_min": INF, "over_sum": 0.0, "over_n": 0}
	var fly := func() -> void:
		if st.done:
			return
		var dt := 1.0 / Engine.physics_ticks_per_second
		var v: float = st.v
		if assist_off:
			# Full boost needs full power: the store is kept full, or each run
			# would fly on what the last left.
			store.credit(store.room(), &"probe")
			v = maxf(hull.linear_velocity.dot(st.ahead), 0.0) if st.ticks > 0 else v0
		else:
			v = computer.speed_limit_now()
		st.v = v
		st.s = float(st.s) + v * dt
		if float(st.s) >= total:
			st.done = true
			return
		var f := float(st.s) / ROUTE_STEP
		var i := mini(int(f), n - 2)
		var t := clampf(f - i, 0.0, 1.0)
		var dir := dirs[i].slerp(dirs[i + 1], t)
		var nose := _way_to(dir, dirs[mini(i + 2, n - 1)])
		var h := lerpf(height[i], height[i + 1], t) + FLY_OVER
		var basis := _level(dir, nose)
		hull.global_transform = Transform3D(basis, _centre() + dir * (_planet.radius + h + _starter.stance_depth()))
		st.ahead = -basis.z
		if assist_off:
			hull.linear_velocity = basis * Vector3.FORWARD * v
			hull.angular_velocity = Vector3.ZERO
		st.vsum = float(st.vsum) + v
		st.ticks += 1
		var over := _alt(_starter)
		st.over_min = minf(float(st.over_min), over)
		st.over_sum = float(st.over_sum) + over
		st.over_n += 1
	var timed := PackedFloat64Array()
	var place := func() -> void:
		if st.done:
			return
		var t0 := Time.get_ticks_usec()
		_stars.place_all()
		timed.append((Time.get_ticks_usec() - t0) / 1000.0)
	_stars.set_physics_process(false)
	physics_frame.connect(fly)
	physics_frame.connect(place)
	# The readings, a frame at a time, until the route is flown.
	var times := PackedFloat64Array()
	var prev := _visible_boxes()
	var lag_points := 0
	var samples := 0
	var lag_frames_run := 0
	var lag_run_s := 0.0
	var lag_longest := 0.0
	var pops := 0
	var stamp := Time.get_ticks_usec()
	var t_start := stamp
	var second_frames := 0
	var second_t0 := stamp
	var worst_second := INF
	var shifts := _universe.shifts
	while not st.done:
		await process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - stamp) / 1000.0
		stamp = now
		times.append(ms)
		second_frames += 1
		if now - second_t0 >= 1000000:
			worst_second = minf(worst_second, second_frames / ((now - second_t0) / 1e6))
			second_frames = 0
			second_t0 = now
		if st.done:
			break
		var eye := hull.global_position - _centre()
		var ahead: Vector3 = st.ahead
		var lagging := _lagging_points(eye, ahead)
		samples += LAG_POINTS
		lag_points += lagging
		if lagging > 0:
			lag_run_s += ms / 1000.0
			lag_longest = maxf(lag_longest, lag_run_s)
		else:
			lag_run_s = 0.0
		var cur := _visible_boxes()
		pops += _pops(prev, cur, eye, ahead)
		prev = cur
	physics_frame.disconnect(fly)
	physics_frame.disconnect(place)
	_stars.set_physics_process(true)
	var elapsed := (Time.get_ticks_usec() - t_start) / 1e6
	if assist_off:
		Input.action_release(&"move_forward")
		Input.action_release(&"boost")
		computer.assist_enabled = true
	hull.linear_velocity = Vector3.ZERO
	hull.angular_velocity = Vector3.ZERO
	var frames := times.size() - 1
	var fps_mean := frames / maxf(elapsed, 0.001)
	if worst_second == INF:
		worst_second = fps_mean
	var tail := times.slice(1)
	var hitch := 0.0
	for x in tail:
		hitch = maxf(hitch, x)
	var tick_mean := 0.0
	for x in timed:
		tick_mean += x
	tick_mean /= maxf(timed.size(), 1.0)
	var sorted := timed.duplicate()
	sorted.sort()
	var tick_p95 := sorted[int(sorted.size() * 0.95)] if not sorted.is_empty() else 0.0
	var share := float(lag_points) / maxf(samples, 1.0)
	var label := route_name + ("_off" if assist_off else "")
	var speed_mean := float(st.vsum) / maxf(float(st.ticks), 1.0)
	var line := "route   %-10s %5.1f %5.1f %.4f %.2f %d %.1f %.2f %.2f %.1f" % [
		label, worst_second, fps_mean, share, lag_longest, pops, speed_mean, tick_mean, tick_p95, hitch]
	print(line)
	print("flown   %-10s %.0f m in %.1f s, %d frames, %.0f m over the ground under the keel at the least (mean %.0f), the origin shifted %d times" % [
		label, total, elapsed, frames, float(st.over_min), float(st.over_sum) / maxf(float(st.over_n), 1.0), _universe.shifts - shifts])
	var passed := share <= LAG_SHARE and lag_longest <= LAG_MOST and pops == 0 and worst_second >= FPS_FLOOR and fps_mean >= FPS_FLOOR
	print("verdict %-10s %s (lag %.2f%% of at most %.0f%%, longest %.2f s of %.1f, pops %d of 0, fps_min %.0f of %.0f)" % [
		label, "PASS" if passed else "fails", share * 100.0, LAG_SHARE * 100.0, lag_longest, LAG_MOST, pops, worst_second, FPS_FLOOR])
	return passed

## The unit way from `d` toward `to` along the ground.
func _way_to(d: Vector3, to: Vector3) -> Vector3:
	var w := to - d
	return (w - d * w.dot(d)).normalized()

## How many of the LAG_POINTS points spread over the ground within AHEAD m
## ahead of `eye` (from the centre, along `ahead`) have a chunk drawn more than
## one level coarser than the quadtree wants.
func _lagging_points(eye: Vector3, ahead: Vector3) -> int:
	var up := eye.normalized()
	var side := ahead.cross(up).normalized()
	var depth_max := _surface.depth_max
	var leaf_set: Dictionary = _surface._leaf_set
	var chunks: Dictionary = _surface._chunks
	var lagging := 0
	for i in LAG_POINTS:
		var m := AHEAD * (i + 0.5) / LAG_POINTS
		var across := float((i * 7) % 9 - 4) * 10.0
		var d := (eye + ahead * m + side * across).normalized()
		var key := CubeSphere.key_for(d, depth_max)
		var wanted := -1
		var drawn := -1
		while true:
			if wanted < 0 and leaf_set.has(key):
				wanted = key.y
			if drawn < 0:
				var c: Variant = chunks.get(key)
				if c != null and (c as MeshInstance3D).visible:
					drawn = key.y
			if (wanted >= 0 and drawn >= 0) or key.y == 0:
				break
			key = CubeSphere.parent(key)
		if wanted >= 0 and wanted - drawn > 1:
			lagging += 1
	return lagging

## The shown chunks: key -> their box from the planet's centre (so a shift of
## the origin does not move it).
func _visible_boxes() -> Dictionary:
	var out := {}
	var centre := _centre()
	var chunks: Dictionary = _surface._chunks
	for k: Vector4i in chunks:
		var m: MeshInstance3D = chunks[k]
		if m.visible:
			var box := m.global_transform * m.get_aabb()
			box.position -= centre
			out[k] = box
	return out

## Whether an ease is running on the chunk `key` (Task 15's ground shader);
## until then none is, and every swap is a pop.
func _easing(_key: Vector4i) -> bool:
	return false

## The chunks shown or hidden between `before` and `now`, within POP_WITHIN m
## of `eye` and in the view along `ahead`, with no ease running.
func _pops(before: Dictionary, now: Dictionary, eye: Vector3, ahead: Vector3) -> int:
	var changed: Array[AABB] = []
	for k: Vector4i in now:
		if not before.has(k) and not _easing(k):
			changed.append(now[k])
	for k: Vector4i in before:
		if not now.has(k) and not _easing(k):
			changed.append(before[k])
	if changed.is_empty():
		return 0
	var cam := root.get_viewport().get_camera_3d()
	var fov := cam.fov if cam != null else 75.0
	var size := root.get_viewport().get_visible_rect().size
	var up := eye.normalized()
	var look := Transform3D(Basis.looking_at(ahead, up), eye)
	var proj := Projection.create_perspective(fov, size.x / size.y, 0.1, 100000.0)
	var planes: Array[Plane] = []
	for side in [Projection.PLANE_NEAR, Projection.PLANE_FAR, Projection.PLANE_LEFT, Projection.PLANE_TOP,
			Projection.PLANE_RIGHT, Projection.PLANE_BOTTOM]:
		planes.append(look * proj.get_projection_plane(side))
	var inside := look.origin + ahead * 50.0
	var count := 0
	for box in changed:
		if eye.clamp(box.position, box.end).distance_to(eye) > POP_WITHIN:
			continue
		var visible := true
		for p: Plane in planes:
			var keep := signf(p.distance_to(inside))
			var all_out := true
			for c in 8:
				if signf(p.distance_to(box.get_endpoint(c))) == keep:
					all_out = false
					break
			if all_out:
				visible = false
				break
		if visible:
			count += 1
	return count
