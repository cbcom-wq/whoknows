extends "res://test/probes/kerzental.gd"

# The Krampus look and motion spike (docs/concepts/krampus, tools/blender/krampus_base.py): stalkers
# placed on Kindl's forest track and rendered at eye height, with the frame rate in view.
# Run WITHOUT --headless, with no other Godot running:
#
#   godot --path who-knows --resolution 1280x720 \
#     --script res://test/probes/krampus_render.gd -- <abs out dir> spot=kr_pack,kr_close [state=restored]
#
# Spots (all on the track, `at` metres from its head, looking along it):
#   kr_close   one stalker 7 m off, watching
#   kr_pack    three prowling, 9-16 m off
#   kr_run     one running at you from 22 m (a burst of frames)
#   kr_walk    one prowling across the view, 12 frames 0.12 s apart (a motion strip)
#   kr_far     a pack 35-60 m off, seen as the player first notices them
#   kr_siege   eight at 10-30 m: the frame rate of a siege

## name -> [at (m along the track), [[distance, sideways m, yaw deg off facing you, speed m/s], ...], frames, gap s].
const SCENES := {
	"kr_close": [300.0, [[7.0, 0.0, 0.0, 0.0]], 1, 0.0],
	"kr_pack": [300.0, [[9.0, -3.0, 20.0, 1.4], [14.0, 2.5, -30.0, 1.4], [16.0, 6.5, 10.0, 0.0]], 1, 0.0],
	"kr_run": [300.0, [[22.0, 0.0, 0.0, 5.6]], 6, 0.25],
	"kr_walk": [300.0, [[9.0, 0.0, 90.0, 1.4]], 12, 0.12],
	"kr_far": [300.0, [[35.0, -4.0, 0.0, 0.0], [42.0, 5.0, 15.0, 1.4], [60.0, 0.0, -10.0, 1.4]], 1, 0.0],
	"kf_close": [-1.0, [[7.0, 0.0, 0.0, 0.0]], 1, 0.0],
	"kf_pack": [-1.0, [[9.0, -3.0, 20.0, 1.4], [14.0, 2.5, -30.0, 1.4], [16.0, 6.5, 10.0, 0.0]], 1, 0.0],
	"kf_walk": [-1.0, [[9.0, 0.0, 90.0, 1.4]], 12, 0.12],
	"kf_run": [-1.0, [[22.0, 0.0, 0.0, 5.6]], 6, 0.25],
	"kf_siege": [-1.0, [[10.0, -4.0, 0.0, 1.4], [12.0, 5.0, 10.0, 0.0], [15.0, -9.0, -20.0, 1.4], [18.0, 2.0, 30.0, 5.6],
		[20.0, 10.0, 0.0, 0.0], [24.0, -6.0, 15.0, 1.4], [27.0, 7.0, -15.0, 0.0], [30.0, -1.0, 5.0, 1.4]], 1, 0.0],
	"km_stride": [-1.0, [[11.0, 0.0, 90.0, 1.4]], 14, 0.1, ""],
	"km_run": [-1.0, [[16.0, 0.0, 90.0, 5.6]], 14, 0.08, ""],
	"km_lunge": [-1.0, [[11.0, 0.0, 0.0, 0.0]], 14, 0.18, "lunge"],
	"km_lunge_side": [-1.0, [[11.0, 0.0, 90.0, 0.0]], 14, 0.18, "lunge"],
	"km_death_side": [-1.0, [[10.0, 0.0, 90.0, 0.0]], 12, 0.17, "dead"],
	"km_roar": [-1.0, [[11.0, 0.0, 0.0, 0.0]], 14, 0.18, "roar"],
	"km_hit": [-1.0, [[9.0, 0.0, 20.0, 0.0]], 8, 0.08, "hurt"],
	"km_death": [-1.0, [[9.0, 0.0, 30.0, 0.0]], 12, 0.17, "dead"],
	"kr_siege": [300.0, [[10.0, -4.0, 0.0, 1.4], [12.0, 5.0, 10.0, 0.0], [15.0, -9.0, -20.0, 1.4], [18.0, 2.0, 30.0, 5.6],
		[20.0, 10.0, 0.0, 0.0], [24.0, -6.0, 15.0, 1.4], [27.0, 7.0, -15.0, 0.0], [30.0, -1.0, 5.0, 1.4]], 1, 0.0],
}

var _krampus: Array[Node3D] = []
var _moving := false
var _last_move_us := 0

func _is_moving() -> bool:
	for body in _krampus:
		if (body as CharacterBody3D).velocity.length() > 0.1:
			return true
	return false

## Each frame: every stalker with a velocity walks on over the ground (as its mind will drive it).
func _move_them() -> void:
	var now := Time.get_ticks_usec()
	var dt := float(now - _last_move_us) / 1e6
	_last_move_us = now
	for body in _krampus:
		var b := body as CharacterBody3D
		b.global_position += b.velocity * dt

func _visit(spot: String) -> void:
	if not SCENES.has(spot):
		await super._visit(spot)
		return
	print("krampus  --- %s" % spot)
	var s: Array = SCENES[spot]
	var m: float = s[0]
	if m < 0.0:
		m = _forest_at()
	var from := _at(_track_point(m))
	var to := _at(_track_point(m + 60.0))
	var fwd := _flat_to(from, to)
	var back := _step(from, -fwd, 60.0)
	await _hold_at(back, 3.0, fwd)
	await _town_stands()
	await _seconds(1.5)
	var side := fwd.cross(from).normalized()
	for row: Array in s[1]:
		_spawn(from, fwd, side, float(row[0]), float(row[1]), float(row[2]), float(row[3]))
	var at := _centre() + from * (_ground_r(from) + EYE)
	_cam_on(at, fwd, from, 80.0)
	_starter.exterior.visible = false
	await _seconds(1.5)
	var frames: int = s[2]
	var act: String = s[4] if s.size() > 4 else ""
	var series := act != "" or (frames > 1 and _is_moving())
	if series:
		_moving = true
		_last_move_us = Time.get_ticks_usec()
		_scene.get_tree().process_frame.connect(_move_them)
	for body in _krampus:
		var look := body.get_child(0) as KrampusLook
		match act:
			"lunge", "roar":
				look.act(StringName(act))
			"hurt":
				look.hurt(0.2)
			"dead":
				look.act(&"dead")
	if series:
		# a motion series: frames straight off the screen, gap seconds apart (no settling waits)
		for k in frames:
			var started := Time.get_ticks_usec()
			await process_frame
			var img := root.get_viewport().get_texture().get_image()
			img.save_png("%s/%s_%02d.png" % [_out, spot, k])
			while float(Time.get_ticks_usec() - started) / 1e6 < float(s[3]):
				await process_frame
		print("krampus  %s: %d frames, %.2f s apart" % [spot, frames, float(s[3])])
		_scene.get_tree().process_frame.disconnect(_move_them)
		_moving = false
	else:
		for k in frames:
			var view := spot if frames == 1 else "%s_%02d" % [spot, k]
			await _shot(view)
			if k == 0:
				_frame_info(view)
			if k < frames - 1:
				await _seconds(float(s[3]))
	var count := _krampus.size()
	await _reading("%s: %d stalkers, eye %.1f m over the ground" % [spot, count, EYE])
	_cam_off()
	_starter.exterior.visible = true
	for k in _krampus:
		k.queue_free()
	_krampus.clear()
	_keep(spot)

## One stalker `dist` m along `fwd` and `lat` m sideways of `from`, on the ground, turned `yaw` deg off facing the camera.
func _spawn(from: Vector3, fwd: Vector3, side: Vector3, dist: float, lat: float, yaw: float, speed: float) -> void:
	var dir := _step(_step(from, fwd, dist), side, lat)
	var pos := _centre() + dir * _ground_r(dir)
	var up := dir
	var toward := (-fwd + up * fwd.dot(up)).normalized().rotated(up, deg_to_rad(yaw))
	# the look faces -z: its -z toward the camera, its y up
	var z := -toward
	var x := up.cross(z).normalized()
	var body := CharacterBody3D.new()
	_scene.add_child(body)
	body.global_transform = Transform3D(Basis(x, z.cross(x), z).orthonormalized(), pos)
	body.velocity = toward * speed
	var look := KrampusLook.new()
	look.build(0.5, Vector2(330.0, 380.0))
	body.add_child(look)
	_krampus.append(body)

## The metre along the track from which the ground ahead (a 40 x 40 m patch 10-50 m on, 30 m each side)
## is most under forest: where the stalkers are placed for the forest shots. Printed.
func _forest_at() -> float:
	var best := 0.0
	var best_f := -1.0
	var m := 60.0
	while m <= 1700.0:
		var from := _at(_track_point(m))
		var fwd := _flat_to(from, _at(_track_point(m + 60.0)))
		var side := fwd.cross(from).normalized()
		var hit := 0
		var n := 0
		for dist in [10.0, 20.0, 30.0, 40.0, 50.0]:
			for lat in [-30.0, -15.0, 0.0, 15.0, 30.0]:
				var d := _step(_step(from, fwd, dist), side, lat)
				n += 1
				if _terrain.in_forest(d, _terrain.slope_at(d)):
					hit += 1
		var f := float(hit) / float(n)
		if f > best_f:
			best_f = f
			best = m
		m += 20.0
	print("krampus  forest: the track at %.0f m, %.0f%% of the ground ahead under forest" % [best, best_f * 100.0])
	return best
