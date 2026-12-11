extends "res://test/probes/kindl_render.gd"

# What Kindl's firs cost a frame (docs/superpowers/specs/2026-11-29-snow-moon-design.md §7.3; the
# plan's Task 13): seated in the densest forest within 1.5 km of the landing (kindl_render.gd's
# _densest_forest), the nose toward the sun, and again 30 m over it, the frame rate with every
# fir drawn, then without the far firs, without the near firs' shadows, without the near firs' cones,
# without the near firs, and
# with none. Run WITHOUT --headless, with no other Godot running:
#
#   godot --path who-knows --resolution 1280x720 \
#     --script res://test/probes/kindl_forest_cost.gd -- <abs out dir> [seconds=4] \
#     [at=<lat>,<lon>,<bearing deg>,<metres>,<height>]
#
# `at=` measures instead `height` m over the ground `metres` along a kindl_trip.gd route from
# lat, lon on `bearing` (as its `route` line prints them), nosed along it.
#
# Each line: `cost <where> <variant>: <fps> fps (render gpu, cpu ms) process <ms> physics <ms>`.

var _seconds_each := 4.0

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
	var at := PackedFloat64Array()
	for a in OS.get_cmdline_user_args().slice(1):
		if a.begins_with("seconds="):
			_seconds_each = float(a.substr(8))
		elif a.begins_with("at="):
			at = PackedFloat64Array(Array(a.substr(3).split(",")).map(func(x: String) -> float: return float(x)))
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
	var best: Vector3
	var way: Vector3
	var heights := [0.0, 30.0]
	if at.size() == 5:
		var start := SystemDesign.dir_of(at[0], at[1])
		var t1: Vector3 = _tangents(start)[0]
		var heading := t1 * cos(deg_to_rad(at[2])) + start.cross(t1) * sin(deg_to_rad(at[2]))
		var arc := at[3] / _kindl.radius
		best = (start * cos(arc) + heading * sin(arc)).normalized()
		way = _flat_to(best, start * -sin(arc) + heading * cos(arc))
		heights = [at[4]]
		print("at      %.0f m along bearing %.0f from %.3f, %.3f, %.0f m up" % [at[3], at[2], at[0], at[1], at[4]])
	else:
		best = _densest_forest(land)
		way = _flat_to(best, _to_star())
	for height: float in heights:
		await _hold_at(best, height, way)
		await _seconds(1.0)
		var hull := _starter.exterior
		hull.global_transform = Transform3D(Basis.looking_at(way, _up(hull.global_position)), hull.global_position)
		await _seconds(1.0)
		var where := "seated" if height == 0.0 else "%dm" % roundi(height)
		for variant in ["all", "no_far", "no_shadows", "no_cones", "no_near", "none"]:
			_show(variant)
			await _seconds(1.0)
			var p0 := Performance.get_monitor(Performance.TIME_PROCESS)
			var fps := await _fps(_seconds_each)
			print("cost    %s %s: %.0f fps %s process %.1f ms physics %.1f ms" % [where, variant, fps, _ms(),
				Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0])
		_show("all")
		_fir_report("cost_" + where)
		_tri_report(where)
	_let_go()
	quit(0)

## Hides the fir nodes `variant` leaves out (and shows the rest).
func _show(variant: String) -> void:
	for k in _surface.cover.fir_keys():
		var block: Node3D = _surface.cover._firs[k]
		var far := String(block.name).begins_with("FarFirs")
		for m: MultiMeshInstance3D in block.get_children():
			var caster := String(m.name).begins_with("FirShadows")
			var on := true
			match variant:
				"no_far":
					on = not far
				"no_shadows":
					on = not caster
				"no_cones":
					on = String(m.name) != "FirCones"
				"no_near":
					on = far
				"none":
					on = false
			m.visible = on

## The triangles in one of each kind of fir mesh the blocks are drawing (the spruce is about
## 1.7 times the old fir's): `tris <where> <node kind> <triangles each> x <instances>`.
func _tri_report(where: String) -> void:
	var seen := {}
	for k in _surface.cover.fir_keys():
		var block: Node3D = _surface.cover._firs[k]
		var far := String(block.name).begins_with("FarFirs")
		for m: MultiMeshInstance3D in block.get_children():
			if m.multimesh == null or m.multimesh.mesh == null:
				continue
			var kind := ("far " if far else "near ") + String(m.name).rstrip("0123456789")
			var tris := 0
			for s in m.multimesh.mesh.get_surface_count():
				var arrays := m.multimesh.mesh.surface_get_arrays(s)
				var idx = arrays[Mesh.ARRAY_INDEX]
				tris += (idx.size() if idx != null else arrays[Mesh.ARRAY_VERTEX].size()) / 3
			if not seen.has(kind):
				seen[kind] = [tris, 0]
			seen[kind][1] += m.multimesh.instance_count
	for kind in seen:
		print("tris    %s %s: %d triangles each x %d instances" % [where, kind, seen[kind][0], seen[kind][1]])
