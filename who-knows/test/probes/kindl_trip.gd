extends "res://test/probes/desert_render.gd"

# The trip between WADIS and Kindl, flown in real time (docs/superpowers/specs/
# 2026-11-29-snow-moon-design.md §9, §10; the plan's Task 6, Checkpoint A). The
# starter is seated, the assist on, its heading held on the far world's centre
# (re-aimed every frame), full forward and no boost: the assist's speed limit
# (the climb through WADIS's well, the open gap, the descent through Kindl's) is
# the flight. Run WITHOUT --headless, with no other Godot running:
#
#   godot --path who-knows --resolution 1280x720 \
#     --script res://test/probes/kindl_trip.gd -- <under|pad|lap|back|all>
#
#   under  from WADIS's ground under Kindl (the point of the surface straight
#          below its centre), 20 m up, to 50 m over Kindl
#   pad    the same from Wadoo's landing pad (the place `oasis`'s pad)
#   lap    a lap of Kindl's equator at 100 m over the ground: the hull is
#          carried along the route at FlightComputer.speed_limit_now (as
#          stream_probe carries it), so the lap is the limit's, and the lap
#          route's ground is streamed in as it is flown
#   back   from where the starter is (over Kindl; alone, from Kindl's equator at
#          100 m, where the lap ends) to 50 m over WADIS
#   routes 5 km flown low (100 m over the highest ground within 3 steps) at the limit: along
#          a valley and over a range from the landing, and along a valley on WADIS's night side
#   range  the routes' range alone; night, their night alone
#   all    under, lap, back, then pad
#
# Each leg prints, in order:
#
#   trip    <label> sim <s> wall <s> fps_min <f> (the worst whole second, begun
#           <t> s in) worst_frame <ms> at <t> s (the well, the altitude, the speed)
#   cross   <label> <what> at <t> s (<speed>): worst frame within 5 s either side
#           <ms>, in the 5 s after <ms>
#   hitch   a frame of HITCH_NOTE ms or more: its time, process, physics and
#           render times, the nodes, chunks, jobs and pipelines that moved
#   verdict <label> PASS or fails against the pass marks below
#
# `sim` is the game's own time (physics ticks); `wall` is the clock's. The pass
# marks (Task 6): the trip 270-390 s (4.5-6.5 min; the owner moved the top from
# 6.0 at Checkpoint A, 2026-12-05: the climb out of WADIS's thick air is
# thrust-bound), the lap 540-690 s (9.0-11.5
# min), fps_min at least FPS_FLOOR, and every crossing's worst frame within 5 s
# of it under CROSS_MS (Review Focus 1).

const KINDL_ID := &"p3.m1"
const WADIS := &"p3"
## The starter starts this high over WADIS's ground, and a trip ends this high
## over the world it came to, m.
const START_HEIGHT := 20.0
const END_HEIGHT := 50.0
## The nose must be this near the aim, deg, before full forward, for at most
## AIM_LIMIT_S s.
const AIM_WITHIN := 2.0
const AIM_LIMIT_S := 20.0
## A trip longer than this has failed, s.
const TRIP_LIMIT_S := 900.0
const TRIP_PASS := Vector2(270.0, 390.0)
const LAP_PASS := Vector2(540.0, 690.0)
const CROSS_SPAN := 5.0
const CROSS_MS := 50.0
## A frame this long gets a `hitch` line, ms.
const HITCH_NOTE := 50.0
const PROGRESS_S := 30.0
## A `hitch` line names each gap of its frame at least this long, ms.
const GAP_NOTE := 5.0
## The lap: the height over the ground, the route's step and the window of
## ground the height is the highest of (as stream_probe's route).
const LAP_HEIGHT := 100.0
const LAP_STEP := 20.0
const LAP_WINDOW := 3
const SETTLE_S := 1.0

var _kindl: SystemBody
var _wadis: SystemBody
var _fails_here := 0
var _worst_summary: Array[String] = []

## What a leg's frames add up to: each frame's end (s into the leg) and its ms,
## the worst whole second, and the well changes.
class Meter:
	extends RefCounted
	var t := PackedFloat64Array()
	var ms := PackedFloat64Array()
	## Each well change: [s in, text].
	var crossings: Array = []
	var fps_min := INF
	var fps_min_at := 0.0
	var _second_frames := 0
	var _second_t0 := 0.0

	func frame(now_s: float, frame_ms: float) -> void:
		t.append(now_s)
		ms.append(frame_ms)
		_second_frames += 1
		if now_s - _second_t0 >= 1.0:
			var rate := _second_frames / (now_s - _second_t0)
			if rate < fps_min:
				fps_min = rate
				fps_min_at = _second_t0
			_second_frames = 0
			_second_t0 = now_s

	## The worst frame, [ms, s in]; [0, 0] with none.
	func worst() -> Vector2:
		return worst_between(-INF, INF)

	## The worst frame ending in [from, to] s, [ms, s in].
	func worst_between(from: float, to: float) -> Vector2:
		var out := Vector2.ZERO
		for i in t.size():
			if t[i] >= from and t[i] <= to and ms[i] > out.x:
				out = Vector2(ms[i], t[i])
		return out

## Stamps the end of each frame's process and physics process (it runs last in
## both), so a `hitch` line can say where its frame's time went (as
## stream_probe's _Clock does).
class _Clock extends Node:
	## [what, usec] since the last frame began, in order: "tick" (a physics
	## tick's start), "physics done" (its last callback), "process done".
	var stamps: Array = []
	## The roots of the subtrees added to the tree since the last frame: root
	## -> the nodes in it.
	var added := {}
	func _ready() -> void:
		get_tree().node_added.connect(_on_added)
		get_tree().physics_frame.connect(func() -> void: stamps.append(["tick", Time.get_ticks_usec()]))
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
## of GAP_NOTE ms or more and what it ran up to; the rest; and the biggest
## subtrees added that frame.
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

func _initialize() -> void:
	_out = "user://kindl_trip"
	DirAccess.make_dir_recursive_absolute(_out)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_scene = load("res://scenes/flight_test.tscn").instantiate()
	_scene.save_enabled = false
	root.add_child(_scene)
	var shield := MouseShield.new()
	shield.name = "ProbeMouseShield"
	root.add_child(shield)
	create_timer(5400.0).timeout.connect(func() -> void:
		_let_go()
		print("kindl   TIMED OUT")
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
	if not which in ["under", "pad", "lap", "back", "all", "routes", "range", "night", "forest"]:
		print("kindl   no leg called %s: under, pad, lap, back or all" % which)
		quit(1)
		return
	print("gpu     %s (%s)" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_vendor()])
	var system: SystemRecipe = _scene.get("system")
	_kindl = system.body(KINDL_ID)
	_wadis = system.body(WADIS)
	if _kindl == null or _wadis == null:
		print("kindl   no %s or %s in the system" % [KINDL_ID, WADIS])
		quit(1)
		return
	if not await _to_the_planet():
		quit(1)
		return
	if _planet.id != WADIS:
		print("kindl   the chosen world is %s, not WADIS" % _planet.id)
		quit(1)
		return
	_terrain = WorldTerrain.new(_planet.recipe)
	_starter.flight_computer.assist_enabled = true
	await _sit(_starter)
	await _hide_the_card()
	print("kindl   Kindl radius %.0f m, well %.0f m, %.0f m from WADIS's centre (WADIS radius %.0f m, well %.0f m)" % [
		_kindl.radius, _kindl.well_radius, _kindl.point.minus(_wadis.point).length(), _wadis.radius, _wadis.well_radius])
	match which:
		"under":
			await _under()
		"pad":
			await _pad()
		"lap":
			await _hop_to(_kindl)
			await _lap()
		"back":
			# From where a lap ends: Kindl's equator at 0 deg, 100 m over the ground.
			await _hop_to(_kindl)
			_planet = _kindl
			_terrain = WorldTerrain.new(_kindl.recipe)
			var at := SystemDesign.dir_of(0.0, 0.0)
			await _hold_at(at, LAP_HEIGHT, _tangents(at)[0])
			await _seconds(SETTLE_S)
			await _trip("back", _wadis)
		"routes":
			await _hop_to(_kindl)
			await _route("valley", -16.027, -50.638, false)
			await _route("range", -16.027, -50.638, true)
			await _route("night", 46.438, -2.970, false)
			await _route("forest", -16.027, -50.638, false, true)
		"forest":
			await _hop_to(_kindl)
			await _route("forest", -16.027, -50.638, false, true)
		"range":
			await _hop_to(_kindl)
			await _route("range", -16.027, -50.638, true)
		"night":
			await _hop_to(_kindl)
			await _route("night", 46.438, -2.970, false)
		"all":
			await _under()
			await _lap()
			await _trip("back", _wadis)
			await _pad()
	_let_go()
	print("kindl   %s" % ("DONE" if _fails_here == 0 else "%d legs missed a pass mark" % _fails_here))
	for line in _worst_summary:
		print("        %s" % line)
	quit(0)

# --- the legs --------------------------------------------------------------------

## From WADIS's ground straight under Kindl's centre.
func _under() -> void:
	_to_wadis()
	var dir := _kindl.point.minus(_wadis.point).normalized()
	_report_ground("under", dir)
	# Kindl is straight overhead: any way along the ground will do for the nose.
	await _start_over(dir, _tangents(dir)[0])
	await _trip("under", _kindl)

## From Wadoo's landing pad.
func _pad() -> void:
	_to_wadis()
	var place: PlaceDesign = null
	for p in (_scene.get("system") as SystemRecipe).places():
		if p.id == &"oasis" and p.body_id == _wadis.id:
			place = p
	if place == null:
		print("kindl   no oasis place on WADIS")
		return
	var at: Array = place.layout().get("pad", {}).get("at", [0.0, 0.0])
	var dir := place.local_dir(float(at[0]), float(at[1]), _wadis.radius)
	_report_ground("pad", dir)
	await _start_over(dir, _way_to(dir, _kindl.point.minus(_wadis.point).normalized()))
	await _trip("pad", _kindl)

## WADIS the world the probe's helpers work on.
func _to_wadis() -> void:
	_planet = _wadis
	_terrain = WorldTerrain.new(_wadis.recipe)

func _report_ground(label: String, dir: Vector3) -> void:
	var u := _kindl.point.minus(_wadis.point)
	var eye := _wadis.point.plus(dir * (_wadis.radius + _terrain.height_at(dir)))
	print("start   %s: lat/lon of the ground ~ %.2f %.2f; ground %.1f m, surface %.1f m over the radius; Kindl %.2f deg up from there, %.0f m off" % [
		label, rad_to_deg(asin(dir.y)), rad_to_deg(atan2(-dir.z, dir.x)), _terrain.height_at(dir), _terrain.surface_at(dir),
		SkyGeometry.elevation_deg(dir, _kindl.point.minus(eye)), _kindl.point.minus(eye).length()])
	if u.length() < 1.0:
		print("start   no gap")

## The starter held START_HEIGHT over WADIS's surface at `dir`, nosed along
## `forward`, its ground drawn; WADIS is the focus's world again.
func _start_over(dir: Vector3, forward: Vector3) -> void:
	_to_wadis()
	var proxy := _stars.proxy(_wadis.id)
	_surface = proxy.surface() if proxy != null else null
	if _surface == null:
		# Far off: the debug hop brings it back to WADIS first.
		await _hop_to(_wadis)
	await _hold_at(dir, START_HEIGHT + maxf(_terrain.surface_at(dir) - _terrain.height_at(dir), 0.0), forward)
	await _seconds(SETTLE_S)

## Flown from where the starter is, to END_HEIGHT over `to`'s surface, and the
## result printed (label `label`).
func _trip(label: String, to: SystemBody) -> void:
	var computer := _starter.flight_computer
	var hull := _starter.exterior
	_starter.exterior.freeze = false
	computer.assist_enabled = true
	var aim := func() -> void:
		computer.set_heading(_universe.to_engine(to.point) - hull.global_position)
	aim.call()
	# Swing the nose on the world first.
	var t_aim := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t_aim < int(AIM_LIMIT_S * 1000.0):
		await process_frame
		aim.call()
		var to_engine := _universe.to_engine(to.point) - hull.global_position
		if rad_to_deg((-hull.global_basis.z).angle_to(to_engine)) <= AIM_WITHIN:
			break
	var off := rad_to_deg((-hull.global_basis.z).angle_to(_universe.to_engine(to.point) - hull.global_position))
	print("aim     %s: the nose %.2f deg off %s's centre after %.1f s" % [label, off, to.id, (Time.get_ticks_msec() - t_aim) / 1000.0])
	var m := Meter.new()
	var ticks := [0]
	var count := func() -> void: ticks[0] += 1
	physics_frame.connect(count)
	var viewports := _measured_viewports()
	var well_id := _well_id()
	var hitches := PackedStringArray()
	var snap := _snapshot()
	var clock := _Clock.new()
	get_root().add_child(clock)
	# What the hull hits on the way, each a `struck` line.
	var struck := PackedStringArray()
	var t_zero := Time.get_ticks_usec()
	var on_struck := func(body: Node) -> void:
		var path := str(body.get_path())
		struck.append("%s (%s) %.1f s in, at %.0f m/s, %s" % [path.substr(maxi(path.length() - 70, 0)), body.get_class(),
			(Time.get_ticks_usec() - t_zero) / 1e6, hull.linear_velocity.length(), _well_id()])
	hull.body_entered.connect(on_struck)
	Input.action_press(&"move_forward")
	var stamp := Time.get_ticks_usec()
	var t_start := stamp
	var progress := stamp
	var first := true
	var done := false
	var why := ""
	var peak := 0.0
	var worst_ctx := ""
	var worst_ms := 0.0
	while not done:
		await process_frame
		aim.call()
		var now := Time.get_ticks_usec()
		var ms := (now - stamp) / 1000.0
		var frame_from := stamp
		stamp = now
		var t := (now - t_start) / 1e6
		var speed := hull.linear_velocity.length()
		peak = maxf(peak, speed)
		var w := _stars.whereabouts
		var altitude := w.altitude()
		var well_now := _well_id()
		if first:
			first = false
			well_id = well_now
			continue
		var ctx := "%s, %s, %.0f m/s" % [well_now if well_now != &"" else "open space", "%.0f m up" % altitude if not is_inf(altitude) else "no well", speed]
		if well_now != well_id:
			m.crossings.append([t, "%s -> %s" % [well_id if well_id != &"" else "open space", well_now if well_now != &"" else "open space"], speed])
			print("cross   %s: %s at %.1f s (%.0f m/s)" % [label, m.crossings[-1][1], t, speed])
			well_id = well_now
		m.frame(t, ms)
		if ms > worst_ms:
			worst_ms = ms
			worst_ctx = ctx
		if ms >= HITCH_NOTE:
			var cpu := 0.0
			var gpu := 0.0
			for rid: RID in viewports:
				cpu += RenderingServer.viewport_get_measured_render_time_cpu(rid)
				gpu += RenderingServer.viewport_get_measured_render_time_gpu(rid)
			var snap_now := _snapshot()
			hitches.append("%.1f ms, %.1f s in (%s): process %.1f, physics %.1f, render cpu %.1f gpu %.1f ms; %s" % [
				ms, t, ctx, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
				Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, cpu, gpu, _changed(snap, snap_now)])
			hitches.append("  where it went: %s" % _gaps(clock.stamps, frame_from, now, clock.added))
			snap = snap_now
		else:
			snap = _snapshot()
		clock.stamps.clear()
		clock.added.clear()
		if now - progress >= PROGRESS_S * 1000000:
			progress = now
			print("flying  %s: %.0f s in, %s (%.0f fps worst second so far); limit %.0f, forward push %.2f of %.0f N, nose %.1f deg off, energy %s, sleeping %s, frozen %s" % [
				label, t, ctx, m.fps_min, computer.current_limit, computer.commanded_force_local.z, float(computer.thrust_budget[&"forward"]),
				rad_to_deg((-hull.global_basis.z).angle_to(_universe.to_engine(to.point) - hull.global_position)),
				"%d of %d QE" % [_starter.quantum.store.amount, _starter.quantum.store.capacity],
				hull.sleeping, hull.freeze])
		if w.well() == to and altitude <= END_HEIGHT:
			done = true
		elif t > TRIP_LIMIT_S:
			done = true
			why = "no arrival in %.0f s" % TRIP_LIMIT_S
		elif hull.freeze or not is_instance_valid(hull):
			done = true
			why = "the hull froze"
	var sim: float = float(ticks[0]) / float(Engine.physics_ticks_per_second)
	var wall := (Time.get_ticks_usec() - t_start) / 1e6
	physics_frame.disconnect(count)
	hull.body_entered.disconnect(on_struck)
	clock.queue_free()
	Input.action_release(&"move_forward")
	hull.linear_velocity = Vector3.ZERO
	hull.angular_velocity = Vector3.ZERO
	var worst := m.worst()
	var fps_min: float = m.fps_min if m.fps_min != INF else 0.0
	print("trip    %s sim %.1f s (%.2f min) wall %.1f s fps_min %.1f (second begun %.1f s in) worst_frame %.1f ms at %.1f s (%s); peak speed %.0f m/s%s" % [
		label, sim, sim / 60.0, wall, fps_min, m.fps_min_at, worst.x, worst.y, worst_ctx, peak, " [%s]" % why if why != "" else ""])
	var worst_cross := 0.0
	for c: Array in m.crossings:
		var around := m.worst_between(float(c[0]) - CROSS_SPAN, float(c[0]) + CROSS_SPAN)
		var after := m.worst_between(float(c[0]), float(c[0]) + CROSS_SPAN)
		worst_cross = maxf(worst_cross, around.x)
		print("cross   %s %s at %.1f s (%.0f m/s): worst frame within 5 s either side %.1f ms (at %.1f s), in the 5 s after %.1f ms" % [
			label, c[1], float(c[0]), float(c[2]), around.x, around.y, after.x])
		_worst_summary.append("%s %s: %.1f ms within 5 s" % [label, c[1], around.x])
	for h in hitches:
		print("hitch   %s %s" % [label, h])
	for h in struck:
		print("struck  %s %s" % [label, h])
	var passed := why == "" and sim >= TRIP_PASS.x and sim <= TRIP_PASS.y and fps_min >= FPS_FLOOR and worst_cross < CROSS_MS
	print("verdict %s %s (trip %.0f s of %.0f-%.0f, fps_min %.0f of %.0f, crossings' worst %.1f ms of %.0f)" % [
		label, "PASS" if passed else "fails", sim, TRIP_PASS.x, TRIP_PASS.y, fps_min, FPS_FLOOR, worst_cross, CROSS_MS])
	_worst_summary.append("%s: sim %.0f s, wall %.0f s, fps_min %.0f, worst frame %.1f ms at %.1f s" % [label, sim, wall, fps_min, worst.x, worst.y])
	if not passed:
		_fails_here += 1

## The id of the world whose well holds the focus; &"" in open space.
func _well_id() -> StringName:
	var b := _stars.whereabouts.well()
	return b.id if b != null else &""

# --- the lap ---------------------------------------------------------------------

## Kindl's equator at LAP_HEIGHT over the ground, the hull carried round it at
## the assist's limit where it is (as stream_probe carries a route).
func _lap(label := "lap", route := PackedVector3Array()) -> void:
	_planet = _kindl
	var proxy := _stars.proxy(_kindl.id)
	_surface = proxy.surface() if proxy != null else null
	if _surface == null:
		await _hop_to(_kindl)
	_terrain = WorldTerrain.new(_kindl.recipe)
	var circumference := TAU * _kindl.radius
	var n := ceili(circumference / LAP_STEP)
	var dirs := PackedVector3Array()
	if route.is_empty():
		for i in n + 1:
			dirs.append(SystemDesign.dir_of(0.0, 360.0 * i / n))
	else:
		dirs = route
		n = dirs.size() - 1
		circumference = float(n) * LAP_STEP
	var ground := PackedFloat32Array()
	for q in dirs:
		ground.append(_terrain.surface_at(q))
	var height := PackedFloat32Array()
	for i in dirs.size():
		var hi := -INF
		for j in range(maxi(i - LAP_WINDOW, 0), mini(i + LAP_WINDOW, dirs.size() - 1) + 1):
			hi = maxf(hi, ground[j])
		height.append(hi)
	var total := circumference
	var computer := _starter.flight_computer
	var hull := _starter.exterior
	computer.assist_enabled = true
	await _hold_at(dirs[0], height[0] + LAP_HEIGHT - ground[0], _way_to(dirs[0], dirs[1]))
	await _seconds(SETTLE_S)
	var st := {"s": 0.0, "i": 0, "v": computer.speed_limit_now(), "ahead": Vector3.FORWARD, "done": false, "ticks": 0,
		"vsum": 0.0, "over_min": INF, "over_sum": 0.0, "r": 0.0}
	var fly := func() -> void:
		if st.done:
			return
		var dt := 1.0 / Engine.physics_ticks_per_second
		var v := computer.speed_limit_now()
		st.v = v
		st.s = float(st.s) + v * dt
		if float(st.s) >= total:
			st.done = true
			return
		var i: int = st.i
		while i < n - 1 and float(i + 1) * LAP_STEP <= float(st.s):
			i += 1
		st.i = i
		var t := clampf((float(st.s) - i * LAP_STEP) / LAP_STEP, 0.0, 1.0)
		var dir := dirs[i].slerp(dirs[mini(i + 1, n)], t)
		var nose := _way_to(dir, dirs[mini(i + 3, n)])
		var h := lerpf(height[i], height[mini(i + 1, n)], t) + LAP_HEIGHT
		var basis := _level(dir, nose)
		st.r = _kindl.radius + h + _starter.stance_depth()
		hull.global_transform = Transform3D(basis, _centre() + dir * float(st.r))
		st.ahead = -basis.z
		hull.linear_velocity = basis * Vector3.FORWARD * v
		hull.angular_velocity = Vector3.ZERO
		st.vsum = float(st.vsum) + v
		st.ticks += 1
		var over := _alt(_starter)
		st.over_min = minf(float(st.over_min), over)
		st.over_sum = float(st.over_sum) + over
	var m := Meter.new()
	var viewports := _measured_viewports()
	var hitches := PackedStringArray()
	var snap := _snapshot()
	var clock := _Clock.new()
	get_root().add_child(clock)
	physics_frame.connect(fly)
	var stamp := Time.get_ticks_usec()
	var t_start := stamp
	var progress := stamp
	var first := true
	var worst_ms := 0.0
	var worst_at := 0.0
	while not st.done:
		await process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - stamp) / 1000.0
		var frame_from := stamp
		stamp = now
		var t := (now - t_start) / 1e6
		if first:
			first = false
			continue
		m.frame(t, ms)
		if ms > worst_ms:
			worst_ms = ms
			worst_at = t
		if ms >= HITCH_NOTE:
			var cpu := 0.0
			var gpu := 0.0
			for rid: RID in viewports:
				cpu += RenderingServer.viewport_get_measured_render_time_cpu(rid)
				gpu += RenderingServer.viewport_get_measured_render_time_gpu(rid)
			var snap_now := _snapshot()
			hitches.append("%.1f ms, %.1f s in, %.0f m along: process %.1f, physics %.1f, render cpu %.1f gpu %.1f ms; %s" % [
				ms, t, float(st.s), Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
				Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, cpu, gpu, _changed(snap, snap_now)])
			hitches.append("  where it went: %s" % _gaps(clock.stamps, frame_from, now, clock.added))
			snap = snap_now
		else:
			snap = _snapshot()
		clock.stamps.clear()
		clock.added.clear()
		if now - progress >= PROGRESS_S * 1000000:
			progress = now
			print("flying  %s: %.0f of %.0f m, %.1f m/s, %.0f fps worst second so far" % [label, float(st.s), total, float(st.v), m.fps_min])
	physics_frame.disconnect(fly)
	clock.queue_free()
	hull.linear_velocity = Vector3.ZERO
	hull.angular_velocity = Vector3.ZERO
	var sim := float(st.ticks) / float(Engine.physics_ticks_per_second)
	var wall := (Time.get_ticks_usec() - t_start) / 1e6
	var fps_min: float = m.fps_min if m.fps_min != INF else 0.0
	print("%s sim %.1f s (%.2f min) wall %.1f s: %.0f m at %.1f m/s mean, %.0f m over the surface under the keel at the least (mean %.0f); fps_min %.1f (second begun %.1f s in), worst frame %.1f ms at %.1f s" % [
		label.rpad(7), sim, sim / 60.0, wall, total, float(st.vsum) / maxf(float(st.ticks), 1.0), float(st.over_min),
		float(st.over_sum) / maxf(float(st.ticks), 1.0), fps_min, m.fps_min_at, worst_ms, worst_at])
	for h in hitches:
		print("hitch   %s %s" % [label, h])
	var passed := (route.is_empty() and sim >= LAP_PASS.x and sim <= LAP_PASS.y or not route.is_empty()) and fps_min >= FPS_FLOOR
	print("verdict %s %s (%.0f s of %.0f-%.0f, fps_min %.0f of %.0f)" % [
		label, "PASS" if passed else "fails", sim, LAP_PASS.x, LAP_PASS.y, fps_min, FPS_FLOOR])
	_worst_summary.append("%s: sim %.0f s, wall %.0f s, fps_min %.0f, worst frame %.1f ms at %.1f s" % [label, sim, wall, fps_min, worst_ms, worst_at])
	if not passed:
		_fails_here += 1

## The routes flown low at the limit (Checkpoint B): from `lat`, `lon` on Kindl, the
## bearing (of 36) whose first ROUTE_M metres hold the lowest ground (a valley) or the
## highest (a range), flown as the lap is.
const ROUTE_M := 5000.0
func _route(label: String, lat: float, lon: float, highest: bool, forest := false) -> void:
	_planet = _kindl
	_terrain = WorldTerrain.new(_kindl.recipe)
	var start := SystemDesign.dir_of(lat, lon)
	if forest:
		start = _forested_start(start)
	var t1 := _tangents(start)[0]
	var t2 := start.cross(t1)
	var best := 0.0
	var best_score := -INF
	for b in 36:
		var ang := deg_to_rad(b * 10.0)
		var heading := t1 * cos(ang) + t2 * sin(ang)
		var top := -INF
		var sum := 0.0
		for i in 101:
			var a := ROUTE_M * float(i) / 100.0 / _kindl.radius
			var h := _terrain.surface_at((start * cos(a) + heading * sin(a)).normalized())
			top = maxf(top, h)
			sum += h
		var score := top if highest else -top
		if score > best_score:
			best_score = score
			best = ang
	var heading := t1 * cos(best) + t2 * sin(best)
	var dirs := PackedVector3Array()
	var n := ceili(ROUTE_M / LAP_STEP)
	for i in n + 1:
		var a := LAP_STEP * float(i) / _kindl.radius
		dirs.append((start * cos(a) + heading * sin(a)).normalized())
	var lo := INF
	var hi := -INF
	for q in dirs:
		var h := _terrain.surface_at(q)
		lo = minf(lo, h)
		hi = maxf(hi, h)
	var in_firs := 0
	for q in dirs:
		if _terrain.in_forest(q, _terrain.slope_at(q)):
			in_firs += 1
	print("route   %s: %d of %d points 20 m apart in forest" % [label, in_firs, dirs.size()])
	print("route   %s from lat %.3f lon %.3f, bearing %.0f deg, %.0f m: ground %.0f to %.0f m over the radius" % [label, lat, lon, rad_to_deg(best), ROUTE_M, lo, hi])
	await _lap(label, dirs)

## The start, within 1.2 km of `near` (a 9 x 9 grid 300 m apart), and the bearing (of 12) from it whose
## 5 km hold the most forest: where a forested valley can be flown.
func _forested_start(near: Vector3) -> Vector3:
	var t1 := _tangents(near)[0]
	var t2 := near.cross(t1)
	var best := near
	var best_n := -1
	for i in range(-4, 5):
		for j in range(-4, 5):
			var p := (near + (t1 * i + t2 * j) * (300.0 / _kindl.radius)).normalized()
			var u1 := _tangents(p)[0]
			var u2 := p.cross(u1)
			for b in 12:
				var ang := TAU * b / 12.0
				var heading := u1 * cos(ang) + u2 * sin(ang)
				var n := 0
				for k in 51:
					var a := ROUTE_M * float(k) / 50.0 / _kindl.radius
					var q := (p * cos(a) + heading * sin(a)).normalized()
					if _terrain.in_forest(q, _terrain.slope_at(q)):
						n += 1
				if n > best_n:
					best_n = n
					best = p
	print("route   forested start %.0f m from the landing: %d of 51 points in forest on its best bearing" % [best.angle_to(near) * _kindl.radius, best_n])
	return best

# --- the readings ----------------------------------------------------------------

## The render pipelines compiled so far: canvas, mesh, surface, draw, specialization.
func _pipelines() -> PackedInt64Array:
	return PackedInt64Array([
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION)])

## Every viewport that draws, its GPU and CPU time measured from now.
func _measured_viewports() -> Array[RID]:
	var out: Array[RID] = [get_root().get_viewport_rid()]
	for v in get_root().find_children("*", "SubViewport", true, false):
		out.append((v as SubViewport).get_viewport_rid())
	for rid in out:
		RenderingServer.viewport_set_measure_render_time(rid, true)
	return out

## The counters a `hitch` line compares: the chunks, terrains and jobs of each
## drawn surface (WADIS's and Kindl's), nodes, objects, origin shifts, pipelines.
func _snapshot() -> Dictionary:
	var out := {"nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		"objects": Performance.get_monitor(Performance.OBJECT_COUNT), "shifts": _universe.shifts,
		"pipelines": _pipelines()}
	for body: SystemBody in [_wadis, _kindl]:
		var proxy := _stars.proxy(body.id)
		var surface := proxy.surface() if proxy != null else null
		out["%s_surface" % body.id] = 1 if surface != null else 0
		out["%s_chunks" % body.id] = surface.chunk_count() if surface != null else 0
		out["%s_jobs" % body.id] = surface.jobs_in_flight() if surface != null else 0
	return out

## What changed from snapshot `a` to `b`.
func _changed(a: Dictionary, b: Dictionary) -> String:
	var out := PackedStringArray()
	for k: String in a:
		if k == "pipelines":
			var d := PackedStringArray()
			var moved := false
			for i in 5:
				var delta := int(b[k][i]) - int(a[k][i])
				moved = moved or delta != 0
				d.append(str(delta))
			if moved:
				out.append("pipelines canvas/mesh/surface/draw/spec %s" % "/".join(d))
		elif b[k] != a[k]:
			out.append("%s %+d" % [k, int(b[k]) - int(a[k])])
	return ", ".join(out) if not out.is_empty() else "no counter moved"
