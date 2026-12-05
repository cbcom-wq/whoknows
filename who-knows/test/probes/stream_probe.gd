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
#     --script res://test/probes/stream_probe.gd -- <dunes|canyon|range|coast|sea|wadoo|valley|all> [assist_off] [hug]
#
# `all` flies every route, assist on then off; a route alone flies the assist
# on unless `assist_off` follows it. `hug` flies FLY_OVER over the surface (the ground, or the water over a sea) right
# under the keel (no window), so a route over a range is flown at 30 m, not 30
# m over its crests (Task 19's low flight fps).

# The 27.5 km WADIS (the smaller WADIS plan's Task 14, two `all` runs on the
# GTX 960): lag and pops 0 on every route, and the surface's update a tick as
# it was on the 54.6 km world (2.1-2.6 ms mean on land). Under the floor, every
# second held by the CPU (GPU 7.2-8.4 ms): coast 77-78 and coast_off 71, by an
# OASIS site 3.4-4 km in (about 920 draws, 2970 objects a frame); wadoo_off 74,
# its first two seconds by the town; range 69-80, its first 6 s over the 2916 m
# crest (the 54.6 km world's range read 70.5 too); range_off 68-69, a 343-357
# ms hitch 37.2 s in, with a pipeline compiled over the pass; canyon_off 73.
# One route reads 70 to 94 run to run on that machine: a second under the floor
# once is re-flown alone before it is chased.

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
## A straight route's length along its great circle, m.
const ROUTE_M := 6000.0
const WADIS_ID := &"p3"
const SETTLE_S := 1.0
const PROGRESS_S := 30.0
## How many of a pass's slowest seconds the `slowest` line lists, each with
## when it began, its frames a second, its GPU, process, physics and placing
## milliseconds, and its draw calls and objects a frame (Task 14: what a second
## under the floor spent its time on). The physics monitor reads more than a
## frame whatever the rate: read the GPU's and process's, not it.
const SLOWEST := 3
## A frame at least this long (ms) gets a `hitch` line saying what changed over
## it (Task 14 fix round 1): the main thread's process and physics times and the
## renderer's CPU and GPU times the engine measured for it, the placing ticks run
## in it, and how many chunks, solids, cover blocks, nodes, origin shifts,
## pipelines and bytes of buffer and texture memory came or went.
const HITCH_NOTE := 100.0
## A `hitch` line names each gap of its frame at least this long (ms).
const GAP_NOTE := 5.0
## Routes on WADIS, waypoints [lat, lon, lat, lon, ...] in degrees. Two
## waypoints: the great circle from the first toward the second, ROUTE_M long.
## More: along each leg's great circle in turn, waypoint to waypoint. Chosen
## from the 27.5 km WADIS's plan (the smaller WADIS, Task 14) by a scratch
## script: dunes and sea whole stretches of that land with 400 / 600 m to spare
## either side; the canyon 6 km of a canyon's own path (its points 0 to 20, the
## stretch whose walls stand tallest); the range across the middle of the first
## range's spine (Wadoo's mountain), 3 km either side; the coast from the best of
## the plan's shore sites along its shore (square to the way it faces); wadoo from
## Wadoo's pool toward that range's middle, over the kept disc, its blend and the
## mountain; and the valley 6 km along the midline of the valley between ranges 1
## and 0 (group 0's first valley, its floor under VALLEY_FLAT of lift) to range
## 1's pass 22 (lined up with range 0's 23 across the valley), then over that pass
## and 1.5 km on. The routes before the smaller WADIS (on its 55 km plan) no
## longer lie on their land; they are in git history (035a43c).
const ROUTES := {
	"dunes": [2.331, 100.804, 12.641, 93.664],
	"canyon": [15.676, -31.543, 15.052, -31.528, 14.428, -31.523, 13.805, -31.497, 13.183, -31.444, 12.559, -31.419,
		11.935, -31.444, 11.311, -31.455, 10.688, -31.401, 10.067, -31.286, 9.445, -31.177, 8.822, -31.129, 8.198,
		-31.123, 7.574, -31.100, 6.951, -31.032, 6.328, -30.938, 5.704, -30.863, 5.080, -30.850, 4.456, -30.910,
		3.831, -31.039, 3.206, -31.201],
	"range": [1.560, -165.539, 7.752, -154.637],
	"coast": [-86.770, 11.299, -80.219, -124.695],
	"sea": [-37.086, 124.609, -48.441, 131.776],
	"wadoo": [-2.160, -171.970, 4.677, -160.112],
	"valley": [32.077, -166.185, 30.420, -164.647, 28.758, -163.142, 27.074, -161.693, 25.358, -160.315, 23.608,
		-159.012, 21.829, -157.775, 27.908, -147.716, 29.505, -144.653],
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

## Stamps the end of each frame's process and physics process (it runs last
## in both), so a `hitch` line can say where its frame's time went: in a
## physics tick's scripts, in the physics server's step after them, in the
## frame's process, or in drawing it (Task 14 fix round 1).
class _Clock extends Node:
	## [what, usec] since the last frame began, in order: "tick" (a physics
	## tick's first callback), "physics done" (its last), "process done".
	var stamps: Array = []
	## The roots of the subtrees added to the tree since the last frame: root
	## -> the nodes in it; and when each root came, as a stamp "added <root>".
	var added := {}
	func _ready() -> void:
		get_tree().node_added.connect(_on_added)
	func _on_added(n: Node) -> void:
		var p := n.get_parent()
		while p != null:
			if added.has(p):
				added[p] += 1
				return
			p = p.get_parent()
		added[n] = 1
		stamps.append(["added %s" % _named(n), Time.get_ticks_usec()])
	static func _named(n: Node) -> String:
		var path := str(n.get_path())
		var script: Script = n.get_script()
		return "%s (%s)" % [path.substr(maxi(path.length() - 70, 0)),
			script.resource_path.get_file() if script != null else n.get_class()]
	func _enter_tree() -> void:
		process_priority = 1 << 30
		process_physics_priority = 1 << 30
	func _process(_delta: float) -> void:
		stamps.append(["process done", Time.get_ticks_usec()])
	func _physics_process(_delta: float) -> void:
		stamps.append(["physics done", Time.get_ticks_usec()])

## Where a frame from `from` to `to` (usec) went, by `clock`'s stamps: each gap
## of GAP_NOTE ms or more and what it ran up to; then the GAP_NOTE gaps' sum
## and the rest; and the biggest subtrees `added` that frame (root -> nodes).
static func _gaps(stamps: Array, from: int, to: int, added := {}) -> String:
	var out := PackedStringArray()
	var last := from
	var small := 0.0
	stamps = stamps + [["the next frame", to]]
	for s: Array in stamps:
		var gap := (int(s[1]) - last) / 1000.0
		last = int(s[1])
		if gap >= GAP_NOTE:
			out.append("%.1f to %s" % [gap, s[0]])
		else:
			small += gap
	out.append("%.1f in gaps under %.0f ms" % [small, GAP_NOTE])
	var roots: Array = added.keys()
	roots.sort_custom(func(a: Variant, b: Variant) -> bool: return int(added[a]) > int(added[b]))
	var subtrees := PackedStringArray()
	for n: Variant in roots.slice(0, 6):
		subtrees.append("%s %d" % [_Clock._named(n as Node) if is_instance_valid(n) else "(freed since)", added[n]])
	if roots.size() > 6:
		subtrees.append("and %d more" % (roots.size() - 6))
	return ", ".join(out) + ("; added (nodes): " + ", ".join(subtrees) if not subtrees.is_empty() else "")

## The counters a `hitch` line compares, now.
func _snapshot() -> Dictionary:
	return {"chunks": _surface.chunk_count(), "terrains": _surface.terrains_made, "solids": _surface._solid.size(),
		"solids_made": _surface._solids_made, "gate": _surface.gate_builds, "floor": _surface.floor_fired,
		"jobs": _surface.jobs_in_flight(), "blocks": _surface.cover.block_count(),
		"cover_jobs": _surface.cover.jobs_in_flight(), "nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		"objects": Performance.get_monitor(Performance.OBJECT_COUNT), "shifts": _universe.shifts,
		"buffer_mb": Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0,
		"texture_mb": Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0,
		"pipelines": _pipelines()}

## What changed from snapshot `a` to `b`, the counters that moved only.
func _changed(a: Dictionary, b: Dictionary) -> String:
	var out := PackedStringArray()
	for k: String in a:
		if k == "pipelines":
			var c := _minus(b[k], a[k])
			if c != PackedInt64Array([0, 0, 0, 0, 0]):
				out.append("pipelines %s" % _pipelines_text(c))
		elif k.ends_with("_mb"):
			if absf(float(b[k]) - float(a[k])) >= 0.05:
				out.append("%s %+.1f" % [k, float(b[k]) - float(a[k])])
		elif b[k] != a[k]:
			out.append("%s %+d" % [k, int(b[k]) - int(a[k])])
	return ", ".join(out) if not out.is_empty() else "no counter moved"

func _minus(a: PackedInt64Array, b: PackedInt64Array) -> PackedInt64Array:
	var out := PackedInt64Array()
	for i in a.size():
		out.append(a[i] - b[i])
	return out

func _pipelines_text(c: PackedInt64Array) -> String:
	return "canvas %d mesh %d surface %d draw %d specialization %d" % [c[0], c[1], c[2], c[3], c[4]]

func _dir(lat: float, lon: float) -> Vector3:
	return SystemDesign.dir_of(lat, lon)

## The directions of `name`'s route, about ROUTE_STEP m apart: a straight one's
## along its great circle, ROUTE_M from the start toward the end; a longer one's
## along each leg in turn, each leg cut into whole steps of at most ROUTE_STEP.
func _route(route_name: String) -> PackedVector3Array:
	var r: Array = ROUTES[route_name]
	var a := _dir(r[0], r[1])
	var b := _dir(r[2], r[3])
	var out := PackedVector3Array()
	if r.size() == 4:
		var angle := ROUTE_M / _planet.radius
		var n := int(ROUTE_M / ROUTE_STEP)
		var axis := a.cross(b).normalized()
		for i in n + 1:
			out.append(a.rotated(axis, angle * i / n))
		return out
	out.append(a)
	for w in range(2, r.size(), 2):
		var from := out[out.size() - 1]
		var to := _dir(r[w], r[w + 1])
		var angle := from.angle_to(to)
		var n := maxi(ceili(angle * _planet.radius / ROUTE_STEP), 1)
		var axis := from.cross(to).normalized()
		for i in range(1, n + 1):
			out.append(from.rotated(axis, angle * i / n))
	return out

## A route's length along its directions, m.
func _route_m(dirs: PackedVector3Array) -> float:
	var m := 0.0
	for i in dirs.size() - 1:
		m += dirs[i].angle_to(dirs[i + 1]) * _planet.radius
	return m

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
		r.slowest = q.slowest
		r.hitches = q.hitches
		r.struck = q.struck
		note = " (fps and hitch from a second pass with the sampling off)"
	var label := route_name + ("_off" if assist_off else "")
	print("route   %-10s %5.1f %5.1f %.4f %.2f %d %.1f %.2f %.2f %.1f %.2f" % [
		label, r.fps_min, r.fps_mean, r.share, r.lag_longest, r.pops, r.speed_mean, r.tick_mean, r.tick_p95, r.hitch,
		r.probe_ms])
	print("flown   %-10s %.0f m in %.1f s, %d frames%s, %.0f m over the surface under the keel at the least (mean %.0f); the worst second began %.1f s in" % [
		label, r.length, r.elapsed, r.frames, note, r.over_min, r.over_mean, r.worst_at])
	print("worst   %-10s %.1f ms, %.1f s in; pipelines compiled in it %s, over the pass %s" % [
		label, r.hitch, r.hitch_at, _pipelines_text(r.hitch_compiled), _pipelines_text(r.compiled)])
	print("gpu     %-10s %.2f ms a frame over the pass; in the worst second %.2f ms and %.0f primitives a frame" % [
		label, r.gpu_mean, r.worst_gpu, r.worst_prims])
	print("origin  %-10s shifted %d times; the hull's radius from the centre kept to %.3f m over all ticks, %.3f m on a tick after a shift; the velocity read back held on %d of %d ticks (hull %s)" % [
		label, r.shifts, r.err_all, r.err_shift, r.kept, r.ticks, "free" if assist_off else "frozen"])
	var slow := PackedStringArray()
	for x: Array in r.slowest:
		slow.append("%.1f s in %.1f fps (gpu %.2f, process %.2f, physics %.2f ms a frame; placing %.0f ms; %.0f draws and %.0f objects a frame)" % [
			x[1], x[0], x[2], x[3], x[4], x[5], x[6], x[7]])
	print("slowest %-10s %s" % [label, "; ".join(slow)])
	for h: String in r.hitches:
		print("hitch   %-10s %s" % [label, h])
	for h: String in r.struck:
		print("struck  %-10s %s" % [label, h])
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
	# Metres along the route to each of its directions: a straight route's
	# ROUTE_STEP apart, as it was cut.
	var along := PackedFloat64Array([0.0])
	for i in range(1, n):
		along.append(i * ROUTE_STEP if ROUTES[route_name].size() == 4 \
			else along[i - 1] + dirs[i - 1].angle_to(dirs[i]) * _planet.radius)
	var total := along[n - 1]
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
	var st := {"s": 0.0, "i": 0, "v": v0, "ahead": Vector3.FORWARD, "done": false, "vsum": 0.0, "ticks": 0,
		"second_place": 0.0, "tick_place": 0.0, "t_start": 0,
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
		var i: int = st.i
		while i < n - 2 and along[i + 1] <= float(st.s):
			i += 1
		st.i = i
		var t := clampf((float(st.s) - along[i]) / (along[i + 1] - along[i]), 0.0, 1.0)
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
	var clock := _Clock.new()
	get_root().add_child(clock)
	# What the hull hits on the way, each a `struck` line: a route is meant to
	# be flown clear of everything, and a crash rebuilds the ship (Task 14 fix
	# round 1: range_off's 340 ms frame).
	var struck := PackedStringArray()
	var on_struck := func(body: Node) -> void:
		var over := ((body as Node3D).global_position - _centre()).length() - _planet.radius if body is Node3D else NAN
		struck.append("%s (%s, %.0f m over the radius) %.1f s in, %.0f m along, the keel %.1f m over the ground, at %.1f m/s" % [
			str(body.get_path()).substr(maxi(str(body.get_path()).length() - 60, 0)), body.get_class(), over,
			(Time.get_ticks_usec() - int(st.t_start)) / 1e6, float(st.s), _alt(_starter), hull.linear_velocity.length()])
	hull.body_entered.connect(on_struck)
	var place := func() -> void:
		if st.done:
			return
		var t0 := Time.get_ticks_usec()
		clock.stamps.append(["tick", t0])
		_stars.place_all()
		var tick_ms := (Time.get_ticks_usec() - t0) / 1000.0
		timed.append(tick_ms)
		st.second_place = float(st.second_place) + tick_ms
		st.tick_place = float(st.tick_place) + tick_ms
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
	# By second: the main thread's process and physics times a frame (the
	# engine's monitors) and the system's placing (the surface's update and the
	# rest of place_all) summed, for the SLOWEST slowest seconds.
	var second_process := 0.0
	var second_physics := 0.0
	var second_draws := 0.0
	var second_objects := 0.0
	st.second_place = 0.0
	var seconds: Array = []
	# Frames of HITCH_NOTE or more: their `hitch` lines' text.
	var hitches := PackedStringArray()
	var snap := _snapshot()
	st.tick_place = 0.0
	# A line every PROGRESS_S of the flight, so a watchdog reading the log sees
	# a long route is alive.
	var progress_at := stamp
	while not st.done:
		await process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - stamp) / 1000.0
		stamp = now
		if now - progress_at >= PROGRESS_S * 1000000:
			progress_at = now
			print("flying  %-10s %.0f of %.0f m%s" % [route_name + ("_off" if assist_off else ""), float(st.s), total,
				"" if sample else " (sampling off)"])
		var compiled := _pipelines()
		if times.is_empty():
			# Frame 0 is left out of everything below.
			times.append(0.0)
			t_start = now
			st.t_start = now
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
		second_process += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		second_physics += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		second_draws += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		second_objects += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
		var snap_now := _snapshot()
		if ms >= HITCH_NOTE:
			var cpu := 0.0
			var gpu_last := 0.0
			for rid: RID in viewports:
				cpu += RenderingServer.viewport_get_measured_render_time_cpu(rid)
				gpu_last += RenderingServer.viewport_get_measured_render_time_gpu(rid)
			hitches.append("%.1f ms, %.1f s in, %.0f m along: process %.1f, physics %.1f, render cpu %.1f (setup %.1f), gpu %.1f, placing %.1f over %s; %s" % [
				ms, (now - t_start) / 1e6, float(st.s),
				Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
				Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, cpu,
				RenderingServer.get_frame_setup_time_cpu(), gpu_last, float(st.tick_place),
				"its ticks", _changed(snap, snap_now)])
			hitches.append("  where it went: %s" % _gaps(clock.stamps, stamp - int(ms * 1000.0), now, clock.added))
		clock.stamps.clear()
		clock.added.clear()
		snap = snap_now
		st.tick_place = 0.0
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
			seconds.append([rate, (second_t0 - t_start) / 1e6, second_gpu / second_frames,
				second_process / second_frames, second_physics / second_frames, float(st.second_place),
				second_draws / second_frames, second_objects / second_frames])
			second_gpu = 0.0
			second_prims = 0.0
			second_process = 0.0
			second_physics = 0.0
			second_draws = 0.0
			second_objects = 0.0
			st.second_place = 0.0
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
	hull.body_entered.disconnect(on_struck)
	clock.queue_free()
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
	seconds.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return {"slowest": seconds.slice(0, SLOWEST), "hitches": hitches, "struck": struck, "fps_min": worst_second, "worst_at": worst_at, "fps_mean": fps_mean, "hitch": hitch,
		"hitch_at": hitch_at, "hitch_compiled": hitch_compiled, "compiled": _minus(compiled_last, compiled_from),
		"gpu_mean": gpu_sum / maxf(times.size() - 1, 1.0), "worst_gpu": worst_gpu, "worst_prims": worst_prims,
		"share": float(lag_points) / maxf(samples, 1.0), "lag_longest": lag_longest, "pops": pops,
		"speed_mean": float(st.vsum) / maxf(float(st.ticks), 1.0), "tick_mean": tick_mean, "tick_p95": tick_p95,
		"probe_ms": probe_us / 1000.0 / maxf(frames, 1.0) if sample else 0.0, "elapsed": elapsed, "frames": frames, "length": total,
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
