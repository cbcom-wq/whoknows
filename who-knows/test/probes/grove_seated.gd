extends "res://test/probes/stream_probe.gd"

# The frame rate on foot, eye 1.6 m over the ground, among a canyon grove on WADIS
# (docs/superpowers/specs/2026-11-19-wadis-land-design.md §9.1 Budget), over
# SECONDS, facing along the canyon, for the groves with the most palms. Run WITHOUT
# --headless, with no other Godot running:
#
#   godot --path who-knows --resolution 1280x720 --script res://test/probes/grove_seated.gd
#
# Prints one `fps` line per grove (and the palms loaded round you) and a verdict
# against FPS_FLOOR.

const SECONDS := 12.0
const GROVES := 3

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
	if not await _to_the_planet():
		quit(1)
		return
	_terrain = WorldTerrain.new(_planet.recipe)
	await _sit(_starter)
	await _hide_the_card()
	var groves: Array[PlaceDesign] = []
	for p: PlaceDesign in (_scene.get("system") as SystemRecipe).places():
		if String(p.id).begins_with("grove_") and p.body_id == _planet.id:
			groves.append(p)
	groves.sort_custom(func(a: PlaceDesign, b: PlaceDesign) -> bool:
		return a.layout()["palms"].size() > b.layout()["palms"].size())
	var worst := INF
	for k in mini(GROVES, groves.size()):
		var g := groves[k]
		var way := g.local_dir(0.0, 30.0, _planet.radius)
		_avatar.set_head_pitch(0.0)
		var hull := _starter.exterior
		hull.freeze = true
		hull.linear_velocity = Vector3.ZERO
		hull.angular_velocity = Vector3.ZERO
		hull.global_transform = Transform3D(Basis.IDENTITY, _universe.to_engine(_planet.point.plus(g.dir() * (_planet.radius + _terrain.height_at(g.dir()) + 40.0))))
		_universe.check()
		_stars.place_all()
		await _seconds(2.0)
		await _stand_far(g.dir(), (way - g.dir()).normalized())
		await _seconds(3.0)
		var palms := 0
		var node: Node3D = (_scene.get("places") as PlaceField).loaded(g.id)
		if node != null and node.has_node("Palms"):
			palms = node.get_node("Palms").get_child_count()
		var fps := await _fps(SECONDS)
		worst = minf(worst, fps)
		print("fps     %.1f seated-height among %s (%d palms of %d built), over %.0f s %s" % [fps, g.id, palms,
			g.layout()["palms"].size(), SECONDS, _ms()])
	print("verdict grove_seated %s (worst %.1f of %.0f)" % ["PASS" if worst >= FPS_FLOOR else "fails", worst, FPS_FLOOR])
	_let_go()
	quit(0)
