extends "res://test/probes/kerzental.gd"

# Kindl's deer in the real scene (docs/superpowers/specs/2026-12-13-kindl-wildlife-design.md): where
# they wake, how they stand, graze, walk, watch, bolt and lie, from eye height (1.6 m), and the frame
# rate with a herd in view. Run WITHOUT --headless, with no other windowed Godot running:
#
#   godot --path who-knows --resolution 1280x720 \
#     --script res://test/probes/kindl_deer.gd -- <abs out dir> [herd=<n>] [fps]
#
# It finds the herds round the village from the same recipe the game uses (`KindlHerds`), holds the
# starter 70 m off the nearest big one and waits for the deer to wake, then prints each deer (its
# species, its behaviour, its speed) and takes:
#   deer_herd_<t>      the herd from 14 m, at 5 s steps, eye height: standing, grazing, walking
#   deer_stag / _doe   one of each from 6 m, side on
#   deer_far           the herd from 45 m
#   deer_alert         the starter brought to 30 m: they should lift their heads
#   deer_bolt_<t>      a bolt of the pistol's strength (10 hp) into one: the herd runs; four frames
#   deer_dead          one shot until it lies: the corpse, and the venison it leaves
# and the frame rate over FPS_SECONDS at the herd, and with the whole herd awake and running.

const DEER_WAIT := 25.0
const NEAR := 14.0
const CLOSE := 6.0
const FAR := 45.0
const HOLD_BACK := 70.0

var _herd_pick := 0
var _last_at := {}
## When set, `_watch` keeps the camera `eye` m over this ground: (east, north) -> y in `_ground_frame`.
var _ground_frame := Transform3D.IDENTITY
var _ground_fn := Callable()
## How far over `at` the camera aims: a deer's back, a flower's head.
var _aim_up := 0.9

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
		if a.begins_with("herd="):
			_herd_pick = int(a.substr(5))
	print("gpu     %s (%s)" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_vendor()])
	var system: SystemRecipe = _scene.get("system")
	_kindl = system.body(KINDL_ID)
	_wadis = system.body(&"p3")
	for p in system.places():
		if p.id == &"kerzental" and p.body_id == _kindl.id:
			_kz = p
	if _kz == null:
		print("deer  no place kerzental on Kindl")
		quit(1)
		return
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
	_scene.get_tree().process_frame.connect(func() -> void:
		var now := Time.get_ticks_usec()
		_all.append([now, (now - _last_us) / 1000.0])
		_last_us = now)
	await _scenario()
	_let_go()
	print("        the frame rate, each over %.0f s:" % FPS_SECONDS)
	for line in _readings:
		print("        %s" % line)
	print("deer  %s" % ("ALL OK" if _fails == 0 else "%d FAILED" % _fails))
	quit(0 if _fails == 0 else 1)

# --- the herd --------------------------------------------------------------------

## What the probe shows: the deer (kindl_edelweiss.gd overrides it).
func _scenario() -> void:
	await _deer()

## The herds within 1.8 km of the village, nearest first: [distance m, i, j, herd].
func _herds_near() -> Array:
	var out: Array = []
	for cell in KindlHerds.cells_near(_kz.dir(), 1800.0, _kindl.radius):
		var h := KindlHerds.herd(_terrain, cell.x, cell.y)
		if h.is_empty():
			continue
		var d := SystemDesign.dir_of(float(h["lat"]), float(h["lon"]))
		out.append([acos(clampf(d.dot(_kz.dir()), -1.0, 1.0)) * _kindl.radius, cell.x, cell.y, h])
	# the biggest herds first, the nearer first among equals
	out.sort_custom(func(a: Array, b: Array) -> bool:
		var sa: int = (a[3]["members"] as Array).size()
		var sb: int = (b[3]["members"] as Array).size()
		return sa > sb or (sa == sb and a[0] < b[0]))
	return out

func _live_deer() -> Array:
	var out: Array = []
	var d: NpcDirector = _scene.get("exterior_npcs")
	for n in d.live_npcs():
		var npc := n as Npc
		if npc != null and npc.is_inside_tree() and str(npc.species.id).begins_with("deer"):
			out.append(npc)
	return out

## One line per live deer: id, species, behaviour, action, speed, distance from `from` (engine).
func _describe(tag: String) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	for n: Npc in _live_deer():
		var p := n.local_position()
		var speed := -1.0
		if _last_at.has(n):
			var was: Array = _last_at[n]
			speed = p.distance_to(was[0]) / maxf(now - float(was[1]), 0.001)
		_last_at[n] = [p, now]
		var site := n.site as KindlDeerSite
		var over := p.y - site.ground(KindlDeerSite.flat(p)).y if site != null else 0.0
		print("deer    %s %s %s %s act=%s moved %.1f m/s (body v %.1f) over ground %.2f m, hp=%.0f%s" % [tag, n.record.id,
			n.species.id, n.brain.current.id if n.brain != null and n.brain.current != null else "-",
			n.intent.action, speed, n.velocity.length(), over, n.health.current if n.health != null else -1.0,
			" DEAD" if n.is_dead() else ""])

func _deer() -> void:
	var near := _herds_near()
	print("deer    %d herds within 1.8 km of the village:" % near.size())
	for h: Array in near.slice(0, 8):
		var members: Array = h[3]["members"]
		print("deer      %s  %.0f m  %d deer (%s)" % [h[3]["key"], h[0], members.size(), ", ".join(members.map(
			func(m: Dictionary) -> String: return str(m["species"]).trim_prefix("deer_")))])
	if near.is_empty():
		_check(false, "deer there are herds round the village")
		return
	var pick: Array = near[mini(_herd_pick, near.size() - 1)]
	var herd: Dictionary = pick[3]
	var middle := SystemDesign.dir_of(float(herd["lat"]), float(herd["lon"]))
	var way := middle.cross(Vector3.UP).normalized()
	var expect: int = (herd["members"] as Array).size()
	print("deer    the herd %s, %d deer, %.0f m from the village; the starter %.0f m off" % [herd["key"], expect, pick[0], HOLD_BACK])
	await _hold_at(_step(middle, -way, HOLD_BACK), 3.0, way)
	var woke := await _until(func() -> bool: return _live_deer().size() >= expect, DEER_WAIT)
	_check(woke, "deer all %d wake (%d live)" % [expect, _live_deer().size()])
	await _seconds(2.0)
	_describe("t0")
	var deer := _live_deer()
	if deer.is_empty():
		return
	var walker: Npc = deer[0]
	for d: Npc in deer:
		if d.intent.action != &"graze" and d.intent.move_to != null:
			walker = d
	print("track   following %s, intent move_to %s action %s" % [walker.record.id, str(walker.intent.move_to), walker.intent.action])
	await _track(walker, 8.0)
	_starter.exterior.visible = false
	var first: Npc = deer[0]
	# the herd from NEAR m, eye height, 80 deg, at 5 s steps
	for t in 4:
		await _watch("deer_herd_%d" % t, _centre_of(deer), NEAR, 1.6, 0.0, 80.0)
		_describe("herd_%d" % t)
		await _seconds(5.0)
	for sp in ["stag", "doe"]:
		for n: Npc in _live_deer():
			if str(n.species.id) == "deer_" + sp:
				await _watch("deer_" + sp, n.global_position, CLOSE, 1.6, 0.0, 60.0, n)
				break
	await _watch("deer_far", _centre_of(_live_deer()), FAR, 1.6, 2.0, 70.0)
	await _reading("at the herd %s, %d deer grazing (%.0f m)" % [herd["key"], _live_deer().size(), FAR])
	# the starter brought up to 30 m: they should lift their heads
	await _hold_at(_step(middle, -way, 30.0), 3.0, way)
	await _seconds(4.0)
	_describe("starter_30m")
	await _watch("deer_alert", _centre_of(_live_deer()), NEAR, 1.6, 0.0, 70.0)
	# a wound: the herd runs
	var target: Npc = _live_deer()[0]
	var hit := Hit.make(target.global_position + target.global_basis.y * 0.8, target.global_basis.y,
		-target.global_basis.z, Vector3.ZERO, _avatar)
	hit.damage = 10.0
	hit.kind = &"plasma"
	target.receive_hit(hit)
	await _frames(2)
	for t in 4:
		await _seconds(0.7)
		_describe("bolt_%d" % t)
		await _watch("deer_bolt_%d" % t, target.global_position, 9.0, 1.6, 0.0, 70.0)
	await _reading("the herd running")
	# until one lies: 10 hp at a time
	var venison_before := _venison()
	var n_hits := 0
	while not target.is_dead() and n_hits < 20:
		hit.damage = 10.0
		target.receive_hit(hit)
		n_hits += 1
		await _frames(2)
	_check(target.is_dead(), "deer shot dead in %d bolts (%s, %.0f hp)" % [n_hits, target.species.id, target.health.max])
	await _seconds(2.0)
	await _watch("deer_dead", target.global_position, CLOSE, 1.6, 0.0, 60.0, target)
	print("deer    venison lying: %d before, %d after" % [venison_before, _venison()])
	for item in get_nodes_in_group(Item.GROUP):
		if item is Item and (item as Item).definition != null and (item as Item).definition.id == &"venison":
			print("deer    venison at %.2f m from the body, %.2f m over the body" % [item.global_position.distance_to(target.global_position),
				(item.global_position - target.global_position).dot((item.global_position - _centre()).normalized())])
			await _watch("deer_venison", item.global_position, 2.2, 1.2, 25.0, 60.0)
			break
	_check(_venison() > venison_before, "deer the dead one leaves venison")
	_starter.exterior.visible = true

## The count of venison items lying about (the strays and anything frozen in a place).
func _venison() -> int:
	var n := 0
	for item in get_nodes_in_group(Item.GROUP):
		if item is Item and (item as Item).definition != null and (item as Item).definition.id == &"venison":
			n += 1
	return n

## The middle of the live deer (engine position).
func _centre_of(deer: Array) -> Vector3:
	var sum := Vector3.ZERO
	for n: Npc in deer:
		sum += n.global_position
	return sum / maxf(deer.size(), 1)

## A render of `at` from `dist` m off at `eye` m up, `pitch` deg, `fov`, from whichever of eight bearings
## is brightest (a camera inside a fir's crown renders black): the way is kept in the name's `_n`.
func _watch(view: String, at: Vector3, dist: float, eye: float, pitch: float, fov: float,
		who: Npc = null, _unused := true) -> void:
	var up := (at - _centre()).normalized()
	var east := up.cross(Vector3.UP).normalized()
	var best := -INF
	var best_image: Image
	var site: KindlDeerSite = null
	for n: Npc in _live_deer():
		site = n.site as KindlDeerSite
		break
	var space := root.get_world_3d().direct_space_state
	for k in 6:
		var side := east.rotated(up, TAU * k / 6.0)
		var cam := at + side * dist + up * eye
		if _ground_fn.is_valid():
			var gl := _ground_frame.affine_inverse() * cam
			gl.y = float(_ground_fn.call(Vector2(gl.x, -gl.z))) + eye
			cam = _ground_frame * gl
		elif site != null:
			# eye height over the herd's own ground at the camera's spot
			var f := site.frame()
			var local := f.affine_inverse() * cam
			local.y = site.ground(KindlDeerSite.flat(local)).y + eye
			cam = f * local
		var aim := at + up * _aim_up
		var ray := PhysicsRayQueryParameters3D.create(cam, aim)
		ray.collide_with_areas = false
		var blocked := space.intersect_ray(ray)
		var look := (aim - cam).normalized().rotated(side.cross(up).normalized(), deg_to_rad(-pitch))
		_cam_on(cam, look, up, fov)
		await _seconds(0.3)
		await _frames(3)
		var image := root.get_viewport().get_texture().get_image()
		var small := image.duplicate() as Image
		small.resize(16, 9)
		var sum := 0.0
		for y in 9:
			for x in 16:
				sum += small.get_pixel(x, y).get_luminance()
		# a trunk or the ground between the camera and the deer ruins a bearing
		if not blocked.is_empty() and not (blocked["collider"] is Npc):
			sum -= 1000.0
		if sum > best:
			best = sum
			best_image = image
	best_image.save_png("%s/descent_%s.png" % [_out, view])
	print("render  %s/descent_%s.png (brightest of 8 bearings)" % [_out, view])
	_cam_off()

## One deer's every physics frame for `seconds`: the frames it moved more than 0.5 m in (site-local), the
## floating origin's shifts, and its marker's engine position, to tell a real step from a frame that moved.
func _track(n: Npc, seconds: float) -> void:
	var site := n.site as KindlDeerSite
	var shifts := []
	var on_shift := func(delta: Vector3) -> void: shifts.append([Engine.get_physics_frames(), delta.length()])
	_universe.shifted.connect(on_shift)
	var last := n.local_position()
	var last_marker := site.frame().origin
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	var frames := 0
	var big := 0
	while Time.get_ticks_msec() < end and is_instance_valid(n):
		await physics_frame
		frames += 1
		var p := n.local_position()
		var m := site.frame().origin
		if p.distance_to(last) > 0.5:
			big += 1
			if big <= 12:
				var gw: Object = n.active
				print("track   walker heading %s slide %s push %s path %s next %s move_every %d" % [str(gw.get("_heading")), str(gw.get("_slide")),
					str(gw.get("_push")), str(gw.get("_path")), str(gw.get("_next")), n.move_every])
				print("track   frame %d: moved %.2f m local (%.2f east %.2f up %.2f north), marker moved %.2f m, act=%s brain=%s" % [
					Engine.get_physics_frames(), p.distance_to(last), p.x - last.x, p.y - last.y, -(p.z - last.z),
					m.distance_to(last_marker), n.intent.action, n.brain.current.id if n.brain.current != null else "-"])
		var site_y := site.ground(KindlDeerSite.flat(p)).y
		if absf(p.y - site_y) > 0.25 and big < 40:
			big += 1
			print("track   frame %d: %.2f m off the ground at (%.1f, %.1f): y %.2f ground %.2f, velocity %.1f, act=%s move_to=%s" % [
				Engine.get_physics_frames(), p.y - site_y, p.x, -p.z, p.y, site_y, n.velocity.length(), n.intent.action, str(n.intent.move_to)])
		last = p
		last_marker = m
	_universe.shifted.disconnect(on_shift)
	print("track   %d frames, %d moved over half a metre, %d origin shifts %s" % [frames, big, shifts.size(), str(shifts.slice(0, 5))])
