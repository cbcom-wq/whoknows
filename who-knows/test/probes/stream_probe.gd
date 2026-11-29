extends "res://test/probes/desert_render.gd"

# How well WADIS's ground streams under low, fast flight (docs/superpowers/
# specs/2026-11-19-wadis-land-design.md §8.1). The starter is seated, flown
# along a fixed great circle FLY_OVER m over the surface (the ground, or the water
# over a sea), and every frame the probe takes three readings; then one line is
# printed per route. The sea routes' numbers before 9a53a57 were flown under the
# water (over the seabed), and are not comparable:
#
#   route fps_min fps_mean lag_share lag_longest_s pops_within_300
#         speed_mean surface_ms_mean surface_ms_p95 hitch_ms_max probe_ms_mean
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
#   lag_longest_s       the longest time one piece of ground stays lagging: a
#                       run starts at a wanted leaf's first lagging sample and
#                       ends at a sample of that leaf not lagging (or its last
#                       lagging sample, if it leaves the 500 m ahead first)
#   pops_within_300     chunk swaps, each chunk shown, hidden or freed (one split
#                       is five), within POP_WITHIN m of the eye, in its view,
#                       with no ease running on it (_easing: the ground shader's,
#                       on the chunk or on the chunks it swaps with; Task 15). A chunk is near and in view when one of
#                       its grid points (about 100 m apart) is.
#   speed_mean          the ground speed flown, m/s
#   surface_ms_*        StarSystem.place_all (the surface's update, on the main
#                       thread) a physics tick, mean and 95th percentile, ms
#   hitch_ms_max        the worst frame, ms; a `worst` line under each route says
#                       when it came and how many render pipelines the engine
#                       compiled in it and over the whole pass (draw is those
#                       compiled as they were drawn: the stalls), so a first-use
#                       compile shows itself (Task 24a fix round 1); and a `gpu`
#                       line the GPU's time a frame (every viewport's) over the
#                       pass and in the worst second, with the primitives drawn
#   probe_ms_mean       what this probe's own sampling costs a frame, ms; over
#                       PROBE_MOST, fps and hitch come from a pass without it
#
# The pass line (§8.1): lag_share <= LAG_SHARE, lag_longest_s <= LAG_MOST and
# pops_within_300 = 0, and at least FPS_FLOOR fps; a `verdict` line says which.
# A route's second line (`flown`) gives the height over the surface under the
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
#     --script res://test/probes/stream_probe.gd -- <dunes|canyon|range|coast|sea|all> [assist_off] [hug]
#
# `all` flies every route, assist on then off; a route alone flies the assist
# on unless `assist_off` follows it. `hug` flies FLY_OVER over the surface (the ground, or the water over a sea) right
# under the keel (no window), so a route over a range is flown at 30 m, not 30
# m over its crests (Task 19's low flight fps).

## Detail lag and pops (§8.1).
const AHEAD := 500.0
const LAG_POINTS := 64
const LAG_SHARE := 0.02
const LAG_MOST := 0.5
const POP_WITHIN := 300.0
## The highest ground over the radius a far chunk may hold, m; and the probe's
## own cost, ms a frame, above which the frame times come from a pass without it.
const POP_RELIEF := 2000.0
const PROBE_MOST := 0.5
## Over the ground, m (the highest within ROUTE_WINDOW samples either side, or
## right under the keel with `hug`).
const FLY_OVER := 30.0
const ROUTE_STEP := 20.0
const ROUTE_WINDOW := 3
## The window flown: ROUTE_WINDOW, or 0 with `hug`.
var _window := ROUTE_WINDOW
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
	var off_only := args.has("assist_off")
	if args.has("hug"):
		_window = 0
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
	print("columns route fps_min fps_mean lag_share lag_longest_s pops_within_300 speed_mean surface_ms_mean surface_ms_p95 hitch_ms_max probe_ms_mean")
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

## The render pipelines the engine has compiled so far, by why: [canvas, mesh,
## surface, draw, specialization] (RenderingServer's rendering info).
func _pipelines() -> PackedInt64Array:
	return PackedInt64Array([
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION)])

## Every viewport that draws (the window's and each SubViewport, the canopy's
## among them), its GPU time measured from now: their RIDs.
func _measured_viewports() -> Array[RID]:
	var out: Array[RID] = [get_root().get_viewport_rid()]
	for v in get_root().find_children("*", "SubViewport", true, false):
		out.append((v as SubViewport).get_viewport_rid())
	for rid in out:
		RenderingServer.viewport_set_measure_render_time(rid, true)
	return out

func _minus(a: PackedInt64Array, b: PackedInt64Array) -> PackedInt64Array:
	var out := PackedInt64Array()
	for i in a.size():
		out.append(a[i] - b[i])
	return out

func _pipelines_text(c: PackedInt64Array) -> String:
	return "canvas %d mesh %d surface %d draw %d specialization %d" % [c[0], c[1], c[2], c[3], c[4]]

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

## One route flown (see _pass) and its lines printed; true if it meets the pass
## line. The sampling costs main-thread time inside every frame, and that is
## printed as probe_ms_mean; when it is over PROBE_MOST the frame times (fps_min,
## fps_mean, hitch_ms_max) are those of the same route flown again with the
## sampling off, and lag and pops those of the sampled pass.
func _fly(route_name: String, assist_off: bool) -> bool:
	var r := await _pass(route_name, assist_off, true)
	var note := ""
	if float(r.probe_ms) > PROBE_MOST:
		var q := await _pass(route_name, assist_off, false)
		r.fps_min = q.fps_min
		r.worst_at = q.worst_at
		r.fps_mean = q.fps_mean
		r.hitch = q.hitch
		r.hitch_at = q.hitch_at
		r.hitch_compiled = q.hitch_compiled
		r.compiled = q.compiled
		r.gpu_mean = q.gpu_mean
		r.worst_gpu = q.worst_gpu
		r.worst_prims = q.worst_prims
		note = " (fps and hitch from a second pass with the sampling off)"
	var label := route_name + ("_off" if assist_off else "")
	print("route   %-10s %5.1f %5.1f %.4f %.2f %d %.1f %.2f %.2f %.1f %.2f" % [
		label, r.fps_min, r.fps_mean, r.share, r.lag_longest, r.pops, r.speed_mean, r.tick_mean, r.tick_p95, r.hitch,
		r.probe_ms])
	print("flown   %-10s %.0f m in %.1f s, %d frames%s, %.0f m over the surface under the keel at the least (mean %.0f); the worst second began %.1f s in" % [
		label, ROUTE_M, r.elapsed, r.frames, note, r.over_min, r.over_mean, r.worst_at])
	print("worst   %-10s %.1f ms, %.1f s in; pipelines compiled in it %s, over the pass %s" % [
		label, r.hitch, r.hitch_at, _pipelines_text(r.hitch_compiled), _pipelines_text(r.compiled)])
	print("gpu     %-10s %.2f ms a frame over the pass; in the worst second %.2f ms and %.0f primitives a frame" % [
		label, r.gpu_mean, r.worst_gpu, r.worst_prims])
	print("origin  %-10s shifted %d times; the hull's radius from the centre kept to %.3f m over all ticks, %.3f m on a tick after a shift; the velocity read back held on %d of %d ticks (hull %s)" % [
		label, r.shifts, r.err_all, r.err_shift, r.kept, r.ticks, "free" if assist_off else "frozen"])
	var passed: bool = r.share <= LAG_SHARE and r.lag_longest <= LAG_MOST and r.pops == 0 \
		and r.fps_min >= FPS_FLOOR and r.fps_mean >= FPS_FLOOR
	print("verdict %-10s %s (lag %.2f%% of at most %.0f%%, longest %.2f s of %.1f, pops %d of 0, fps_min %.0f of %.0f)" % [
		label, "PASS" if passed else "fails", r.share * 100.0, LAG_SHARE * 100.0, r.lag_longest, LAG_MOST, r.pops,
		r.fps_min, FPS_FLOOR])
	return passed

## One pass along a route; `sample` takes the lag and pops readings each frame.
## The results: {fps_min, fps_mean, hitch, share, lag_longest, pops, speed_mean,
## tick_mean, tick_p95, probe_ms, ...}.
func _pass(route_name: String, assist_off: bool, sample: bool) -> Dictionary:
	var dirs := _route(route_name)
	var n := dirs.size()
	var total := ROUTE_M
	var ground := PackedFloat32Array()
	for q in dirs:
		# The surface: over the sea the water, which a hull cannot go under
		# (Task 22); the ground everywhere else.
		ground.append(_terrain.surface_at(q))
	var height := PackedFloat32Array()
	for i in n:
		var hi := -INF
		for j in range(maxi(i - _window, 0), mini(i + _window, n - 1) + 1):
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
		"over_min": INF, "over_sum": 0.0, "kept": 0, "r": 0.0, "shifts": _universe.shifts, "shifts_all": 0,
		"err_all": 0.0, "err_shift": 0.0}
	var fly := func() -> void:
		if st.done:
			return
		var dt := 1.0 / Engine.physics_ticks_per_second
		var v: float = st.v
		if int(st.ticks) > 0:
			# The origin may have shifted since the last tick: the hull must
			# still be where it was put, from the centre.
			var err := absf((hull.global_position - _centre()).length() - float(st.r))
			st.err_all = maxf(float(st.err_all), err)
			if _universe.shifts != int(st.shifts):
				st.err_shift = maxf(float(st.err_shift), err)
				st.shifts_all += _universe.shifts - int(st.shifts)
			# The velocity set last tick, as the surface reads it (its
			# collision lookahead reads the anchor's linear_velocity).
			if hull.linear_velocity.length() > 0.5 * v:
				st.kept += 1
		st.shifts = _universe.shifts
		if assist_off:
			# Full boost needs full power: the store is kept full, or each run
			# would fly on what the last left.
			store.credit(store.room(), &"probe")
			v = maxf(hull.linear_velocity.dot(st.ahead), 0.0) if int(st.ticks) > 0 else v0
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
		st.r = _planet.radius + h + _starter.stance_depth()
		hull.global_transform = Transform3D(basis, _centre() + dir * float(st.r))
		st.ahead = -basis.z
		# Moving, in both modes (a frozen body keeps what it is set to).
		hull.linear_velocity = basis * Vector3.FORWARD * v
		hull.angular_velocity = Vector3.ZERO
		st.vsum = float(st.vsum) + v
		st.ticks += 1
		var over := _alt(_starter)
		st.over_min = minf(float(st.over_min), over)
		st.over_sum = float(st.over_sum) + over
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
	_shown_print = -1
	_shown = {}
	var times := PackedFloat64Array()
	var lag_points := 0
	var samples := 0
	# Runs of one piece of ground (a wanted leaf) lagging: leaf -> [first, last]
	# time lagging, s; the longest closed run.
	var open := {}
	var lag_longest := 0.0
	var pops := 0
	var probe_us := 0
	var stamp := Time.get_ticks_usec()
	var t_start := stamp
	var second_frames := 0
	var second_t0 := stamp
	var worst_second := INF
	# When the worst second began, s into the flight.
	var worst_at := 0.0
	# The pipelines compiled so far, and in the worst frame (and when it came).
	var compiled_from := _pipelines()
	var compiled_last := compiled_from
	var hitch_ms := 0.0
	var hitch_at := 0.0
	var hitch_compiled := PackedInt64Array([0, 0, 0, 0, 0])
	# The GPU's time a frame (every viewport's, the canopy's too) and the
	# primitives drawn: over this second, over the pass, and in the worst second.
	var viewports := _measured_viewports()
	var second_gpu := 0.0
	var second_prims := 0.0
	var gpu_sum := 0.0
	var worst_gpu := 0.0
	var worst_prims := 0.0
	while not st.done:
		await process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - stamp) / 1000.0
		stamp = now
		var compiled := _pipelines()
		if times.is_empty():
			# Frame 0 is left out of everything below.
			times.append(0.0)
			t_start = now
			second_t0 = now
			compiled_from = compiled
			compiled_last = compiled
			if sample:
				_rescan()
			continue
		times.append(ms)
		var gpu := 0.0
		for rid: RID in viewports:
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(rid)
		second_gpu += gpu
		gpu_sum += gpu
		second_prims += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		if ms > hitch_ms:
			hitch_ms = ms
			hitch_at = (now - t_start) / 1e6
			hitch_compiled = _minus(compiled, compiled_last)
		compiled_last = compiled
		second_frames += 1
		if now - second_t0 >= 1000000:
			var rate := second_frames / ((now - second_t0) / 1e6)
			if rate < worst_second:
				worst_second = rate
				worst_at = (second_t0 - t_start) / 1e6
				worst_gpu = second_gpu / second_frames
				worst_prims = second_prims / second_frames
			second_gpu = 0.0
			second_prims = 0.0
			second_frames = 0
			second_t0 = now
		if st.done:
			break
		if not sample:
			continue
		var p0 := Time.get_ticks_usec()
		var eye := hull.global_position - _centre()
		var ahead: Vector3 = st.ahead
		var changed := _rescan()
		pops += _pops(changed, eye, ahead)
		_was_easing = _surface._easing.duplicate()
		var seen := _lag_sample(eye, ahead)
		var t := (now - t_start) / 1e6
		samples += LAG_POINTS
		lag_points += int(seen.points)
		var leaves: Dictionary = seen.leaves
		for k: Vector4i in leaves:
			if leaves[k]:
				if open.has(k):
					open[k][1] = t
				else:
					open[k] = [t, t]
			elif open.has(k):
				lag_longest = maxf(lag_longest, t - float(open[k][0]))
				open.erase(k)
		for k: Vector4i in open.keys():
			if not leaves.has(k):
				lag_longest = maxf(lag_longest, float(open[k][1]) - float(open[k][0]))
				open.erase(k)
		probe_us += Time.get_ticks_usec() - p0
	for k: Vector4i in open:
		lag_longest = maxf(lag_longest, float(open[k][1]) - float(open[k][0]))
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
	var hitch := 0.0
	for x in times:
		hitch = maxf(hitch, x)
	var tick_mean := 0.0
	for x in timed:
		tick_mean += x
	tick_mean /= maxf(timed.size(), 1.0)
	var sorted := timed.duplicate()
	sorted.sort()
	var tick_p95 := sorted[int(sorted.size() * 0.95)] if not sorted.is_empty() else 0.0
	return {"fps_min": worst_second, "worst_at": worst_at, "fps_mean": fps_mean, "hitch": hitch,
		"hitch_at": hitch_at, "hitch_compiled": hitch_compiled, "compiled": _minus(compiled_last, compiled_from),
		"gpu_mean": gpu_sum / maxf(times.size() - 1, 1.0), "worst_gpu": worst_gpu, "worst_prims": worst_prims,
		"share": float(lag_points) / maxf(samples, 1.0), "lag_longest": lag_longest, "pops": pops,
		"speed_mean": float(st.vsum) / maxf(float(st.ticks), 1.0), "tick_mean": tick_mean, "tick_p95": tick_p95,
		"probe_ms": probe_us / 1000.0 / maxf(frames, 1.0) if sample else 0.0, "elapsed": elapsed, "frames": frames,
		"over_min": float(st.over_min), "over_mean": float(st.over_sum) / maxf(float(st.ticks), 1.0),
		"shifts": st.shifts_all, "err_all": st.err_all, "err_shift": st.err_shift,
		"kept": st.kept, "ticks": st.ticks}

## The unit way from `d` toward `to` along the ground.
func _way_to(d: Vector3, to: Vector3) -> Vector3:
	var w := to - d
	return (w - d * w.dot(d)).normalized()

## The shown chunks (key -> true) as last scanned, and the fingerprint of the
## surface's chunks and hidden ones then: it is scanned again only when that
## changes (a chunk is made, freed, shown or hidden only by the surface's
## _make_chunk and _prune_chunks).
var _shown := {}
var _shown_print := -1

## The keys shown or hidden (or freed) since the last scan; empty, and no work,
## while the surface has not changed. A shown chunk is one not in `_hidden`.
func _rescan() -> Array[Vector4i]:
	var chunks: Dictionary = _surface._chunks
	var hidden: Dictionary = _surface._hidden
	var print_now := hidden.hash() * 31 + chunks.size()
	var out: Array[Vector4i] = []
	if print_now == _shown_print:
		return out
	var first := _shown_print == -1
	_shown_print = print_now
	var now := {}
	for k: Vector4i in chunks:
		if not hidden.has(k):
			now[k] = true
	if not first:
		for k: Vector4i in now:
			if not _shown.has(k):
				out.append(k)
		for k: Vector4i in _shown:
			if not now.has(k):
				out.append(k)
	_shown = now
	return out

## LAG_POINTS points spread over the ground within AHEAD m ahead of `eye` (from
## the centre, along `ahead`): {points: how many have a chunk drawn more than one
## level coarser than the quadtree wants, leaves: wanted leaf -> whether any of
## its points does}.
func _lag_sample(eye: Vector3, ahead: Vector3) -> Dictionary:
	var up := eye.normalized()
	var side := ahead.cross(up).normalized()
	var depth_max := _surface.depth_max
	var leaf_set: Dictionary = _surface._leaf_set
	var lagging := 0
	var leaves := {}
	for i in LAG_POINTS:
		var m := AHEAD * (i + 0.5) / LAG_POINTS
		var across := float((i * 7) % 9 - 4) * 10.0
		var d := (eye + ahead * m + side * across).normalized()
		var key := CubeSphere.key_for(d, depth_max)
		var wanted := Vector4i(0, -1, 0, 0)
		var drawn := -1
		while true:
			if wanted.y < 0 and leaf_set.has(key):
				wanted = key
			if drawn < 0 and _shown.has(key):
				drawn = key.y
			if (wanted.y >= 0 and drawn >= 0) or key.y == 0:
				break
			key = CubeSphere.parent(key)
		if wanted.y >= 0:
			var lags := wanted.y - drawn > 1
			if lags:
				lagging += 1
			leaves[wanted] = bool(leaves.get(wanted, false)) or lags
	return {"points": lagging, "leaves": leaves}

## The chunks whose ease was running at the last sample: one that has just
## finished easing down is gone by the next.
var _was_easing := {}

## Whether a swap of the chunk `key` is eased: an ease runs, or ran at the last
## sample, on it, on any chunk above it or on any chunk below it (a swap eases
## across skipped levels and merges several at once: a split's ancestor goes as
## the chunks under it ease in; a merge's ancestor shows as those, easing down,
## go). The way up is by CubeSphere.parent; the way down is through the chunks
## that are easing, never a scan of every chunk.
func _easing(key: Vector4i) -> bool:
	var up := key
	while true:
		if _surface.is_easing(up) or _was_easing.has(up):
			return true
		if up.y == 0:
			break
		up = CubeSphere.parent(up)
	for k: Vector4i in _was_easing:
		if _under(k, key):
			return true
	for k: Vector4i in _surface._easing:
		if _under(k, key):
			return true
	return false

## Whether `deep` is `key` or lies under it.
static func _under(deep: Vector4i, key: Vector4i) -> bool:
	if deep.y < key.y:
		return false
	var shift := deep.y - key.y
	return deep.x == key.x and deep.z >> shift == key.z and deep.w >> shift == key.w

## How many of the `changed` chunks (shown, hidden or freed) are pops: within
## POP_WITHIN m of `eye` and in the view along `ahead`, with no ease running. A
## chunk is near and in view when one of its grid points (about 100 m apart, its
## vertices' own places) is.
func _pops(changed: Array[Vector4i], eye: Vector3, ahead: Vector3) -> int:
	if changed.is_empty():
		return 0
	var planes: Array[Plane] = []
	var inside := Vector3.ZERO
	var radius := _planet.radius
	var count := 0
	for key in changed:
		if _easing(key):
			continue
		var edge := CubeSphere.edge_m(radius, key.y)
		var rect := CubeSphere.node_rect(key)
		var mid := CubeSphere.direction(key.x, rect.x + 0.5 * rect.z, rect.y + 0.5 * rect.z)
		# Far off even by the highest ground and the chunk's own size.
		if (mid * radius).distance_to(eye) > POP_WITHIN + edge * 0.75 + POP_RELIEF:
			continue
		if planes.is_empty():
			var cam := root.get_viewport().get_camera_3d()
			var size := root.get_viewport().get_visible_rect().size
			var look := Transform3D(Basis.looking_at(ahead, eye.normalized()), eye)
			var proj := Projection.create_perspective(cam.fov if cam != null else 75.0, size.x / size.y, 0.1, 100000.0)
			for side in [Projection.PLANE_NEAR, Projection.PLANE_FAR, Projection.PLANE_LEFT, Projection.PLANE_TOP,
					Projection.PLANE_RIGHT, Projection.PLANE_BOTTOM]:
				planes.append(look * proj.get_projection_plane(side))
			inside = eye + ahead * 50.0
		var g := clampi(ceili(edge / 100.0) + 1, 2, 9)
		var hit := false
		for iu in g:
			for iv in g:
				var d := CubeSphere.direction(key.x, rect.x + rect.z * iu / (g - 1), rect.y + rect.z * iv / (g - 1))
				var p := d * (radius + _terrain.height_at(d))
				if p.distance_to(eye) > POP_WITHIN:
					continue
				var seen := true
				for pl: Plane in planes:
					if signf(pl.distance_to(p)) != signf(pl.distance_to(inside)):
						seen = false
						break
				if seen:
					hit = true
					break
			if hit:
				break
		if hit:
			count += 1
	return count
