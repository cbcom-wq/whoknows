extends "res://test/probes/kindl_deer.gd"

# Kindl's Krampus packs in the real scene (docs/superpowers/specs/2026-12-17-krampus-design.md): where a pack
# wakes, how it prowls, and then what it does to you on foot: roar, stalk, ring in, lunge, claw, fall back;
# shot dead it leaves its belt bell. From eye height (1.6 m), with the frame rate at the pack and in the hunt.
# Run WITHOUT --headless, with no other windowed Godot running:
#
#   godot --path who-knows --resolution 1280x720 \
#     --script res://test/probes/krampus_play.gd -- <abs out dir> [pack=<n>] [fps] [track]
#
# `track` plays the pack Kerzental's layout places in the woods on the track to the Badehaus (KrampusPacks.placed).
#
# It finds the packs within 1.8 km of the village from the same recipe the game uses (KrampusPacks), holds the
# starter 90 m off the nearest (the biggest first) and waits for the stalkers to wake, then takes
#   kp_pack_<t>   the pack prowling from 14 m, at 5 s steps, the camera a probe's
# then steps you out on foot 38 m from the pack's middle, keeps you healed, and polls each stalker every frame:
# the first time any runs a behaviour (roar, stalk, ring_in, lunge, claw, fall_back) it takes
#   kp_<behaviour>   your eye's view, looking at that stalker
# and prints a line a second (behaviour per stalker, its distance, its speed), then the frame rate in the hunt.
# Then it shoots one with the pistol's 10 hp until it lies and takes `kp_dead` and `kp_bell` (what it left).

const HUNT_SECONDS := 75.0
const STAND_OFF := 28.0
const SEEN_BEHAVIOURS := [&"roar", &"stalk", &"ring_in", &"lunge", &"claw", &"fall_back"]

func _scenario() -> void:
	await _krampus()

func _live_deer() -> Array:
	var out: Array = []
	var d: NpcDirector = _scene.get("exterior_npcs")
	for n in d.live_npcs():
		var npc := n as Npc
		if npc != null and npc.is_inside_tree() and npc.species.id == KrampusPacks.SPECIES:
			out.append(npc)
	return out

## The packs within 1.8 km of the village, the biggest first, nearer among equals: [distance m, i, j, pack].
func _packs_near() -> Array:
	var out: Array = []
	if OS.get_cmdline_user_args().has("track"):
		for p: Dictionary in KrampusPacks.placed(_kz, _kindl.radius):
			var at := SystemDesign.dir_of(float(p["lat"]), float(p["lon"]))
			out.append([acos(clampf(at.dot(_kz.dir()), -1.0, 1.0)) * _kindl.radius, 0, 0, p])
		return out
	var avoid: Array[Vector3] = [_kz.dir()]
	for cell in KrampusPacks.cells_near(_kz.dir(), 1800.0, _kindl.radius):
		var p := KrampusPacks.pack(_terrain, cell.x, cell.y, avoid)
		if p.is_empty():
			continue
		var d := SystemDesign.dir_of(float(p["lat"]), float(p["lon"]))
		out.append([acos(clampf(d.dot(_kz.dir()), -1.0, 1.0)) * _kindl.radius, cell.x, cell.y, p])
	out.sort_custom(func(a: Array, b: Array) -> bool:
		var sa: int = (a[3]["members"] as Array).size()
		var sb: int = (b[3]["members"] as Array).size()
		return sa > sb or (sa == sb and a[0] < b[0]))
	return out

func _krampus() -> void:
	var near := _packs_near()
	print("krampus %d packs within 1.8 km of the village:" % near.size())
	for p: Array in near.slice(0, 8):
		print("krampus   %s  %.0f m  %d stalkers" % [p[3]["key"], p[0], (p[3]["members"] as Array).size()])
	if near.is_empty():
		_check(false, "krampus there are packs round the village")
		return
	var pick: Array = near[mini(_herd_pick, near.size() - 1)]
	var pack: Dictionary = pick[3]
	var middle := SystemDesign.dir_of(float(pack["lat"]), float(pack["lon"]))
	var way := middle.cross(Vector3.UP).normalized()
	var expect: int = (pack["members"] as Array).size()
	print("krampus the pack %s, %d stalkers, %.0f m from the village; the starter %.0f m off" % [pack["key"], expect, pick[0], 90.0])
	await _hold_at(_step(middle, -way, 90.0), 3.0, way)
	var woke := await _until(func() -> bool: return _live_deer().size() >= expect, DEER_WAIT)
	_check(woke, "krampus all %d wake (%d live)" % [expect, _live_deer().size()])
	await _seconds(2.0)
	_describe("t0")
	var stalkers := _live_deer()
	if stalkers.is_empty():
		return
	_starter.exterior.visible = false
	for t in 3:
		await _watch("kp_pack_%d" % t, _centre_of(_live_deer()), 14.0, 1.6, 0.0, 70.0)
		_describe("pack_%d" % t)
		await _seconds(5.0)
	await _reading("at the pack %s, %d stalkers prowling" % [pack["key"], _live_deer().size()])
	_starter.exterior.visible = true
	await _hunt(middle, way)
	await _kill_one()
	_starter.exterior.visible = true

## You on foot STAND_OFF m from its nearest stalker, kept healed; each behaviour seen is shot from your eye.
func _hunt(middle: Vector3, way: Vector3) -> void:
	# the pack has wandered since it woke: stand STAND_OFF m from the nearest stalker as it is now
	var near_one: Npc = _live_deer()[0]
	for n: Npc in _live_deer():
		if n.global_position.distance_to(_starter.exterior.global_position) < near_one.global_position.distance_to(_starter.exterior.global_position):
			near_one = n
	var at := (near_one.global_position - _centre()).normalized()
	var stand := _step(at, -way, STAND_OFF)
	_director.stand_now()
	await _frames(3)
	var feet := _centre() + stand * (_ground_r(stand) + 0.1)
	_avatar.enter_field(_starter.outside, Transform3D(_level(stand, way), feet), Vector3.ZERO, _starter.exterior)
	await _ground_built()
	_avatar.place(Transform3D(_level(stand, way), feet))
	_avatar.set_head_pitch(0.0)
	await _seconds(1.0)
	print("krampus you on foot %.0f m from the nearest stalker; its stalkers: %d live" % [STAND_OFF, _live_deer().size()])
	var shot := {}
	var seen := {}
	var hurt := 0
	var last_health: float = _avatar.health.current
	var started := Time.get_ticks_msec()
	var next_line := 0
	while (Time.get_ticks_msec() - started) / 1000.0 < HUNT_SECONDS:
		await physics_frame
		if _avatar.health.current < last_health - 0.5:
			hurt += 1
			print("krampus you lost %.0f hp (now %.0f)" % [last_health - _avatar.health.current, _avatar.health.current])
		if _avatar.health.current < _avatar.health.max * 0.85:
			_avatar.health.current = _avatar.health.max
		last_health = _avatar.health.current
		for n: Npc in _live_deer():
			var id: StringName = n.brain.current.id if n.brain != null and n.brain.current != null else &""
			seen[id] = int(seen.get(id, 0)) + 1
			if id in SEEN_BEHAVIOURS and not shot.has(id) and n.global_position.distance_to(_avatar.global_position) < 40.0:
				shot[id] = true
				await _eye_shot_of("kp_%s" % id, n)
		if (Time.get_ticks_msec() - started) / 1000 >= next_line:
			next_line += 2
			var line := PackedStringArray()
			for n: Npc in _live_deer():
				line.append("%s %.0fm %.1fm/s" % [n.brain.current.id if n.brain.current != null else "-",
					n.global_position.distance_to(_avatar.global_position), n.velocity.length()])
			print("krampus %2.0fs  %s" % [(Time.get_ticks_msec() - started) / 1000.0, " | ".join(line)])
	print("krampus behaviours seen (physics frames): %s" % str(seen))
	print("krampus you were clawed %d times in %.0f s" % [hurt, HUNT_SECONDS])
	for id in [&"stalk", &"ring_in", &"lunge", &"claw"]:
		_check(seen.has(id), "krampus they %s" % id)
	await _reading("on foot, the pack on you")

## Your eye (the avatar's own camera, turned to face `n` and pitched at it), the viewport as it stands.
func _eye_shot_of(view: String, n: Npc) -> void:
	var feet: Vector3 = _avatar.global_position
	var up: Vector3 = _avatar.up
	var to := n.global_position + n.global_basis.y * 1.5 - _avatar.camera.global_position
	var flat := to - up * to.dot(up)
	_avatar.place(Transform3D(_level(up, flat.normalized()), feet))
	_avatar.set_head_pitch(atan2(to.dot(up), flat.length()))
	await _frames(6)
	var image := root.get_viewport().get_texture().get_image()
	image.save_png("%s/%s.png" % [_out, view])
	print("render  %s/%s.png (%.1f m, %s)" % [_out, view, to.length(), n.record.id])

## Shot dead with the pistol's 10 hp, one at a time: how many bolts, and the bell it leaves.
func _kill_one() -> void:
	var stalkers := _live_deer()
	if stalkers.is_empty():
		_check(false, "krampus some stalker is left to shoot")
		return
	var target: Npc = stalkers[0]
	var bells_before := _items(&"bell")
	var hit := Hit.make(target.global_position + target.global_basis.y * 1.5, target.global_basis.y,
		-target.global_basis.z, Vector3.ZERO, _avatar)
	hit.kind = &"plasma"
	var bolts := 0
	while not target.is_dead() and bolts < 40:
		hit.damage = 10.0
		target.receive_hit(hit)
		bolts += 1
		_avatar.health.current = _avatar.health.max
		await _seconds(0.25)
	_check(target.is_dead(), "krampus shot dead in %d bolts (%.0f hp)" % [bolts, target.health.max])
	await _seconds(2.5)
	await _watch("kp_dead", target.global_position, 6.0, 1.6, 8.0, 65.0, target)
	print("krampus bells lying: %d before, %d after" % [bells_before, _items(&"bell")])
	_check(_items(&"bell") > bells_before, "krampus the dead one leaves its belt bell")
	for item in get_nodes_in_group(Item.GROUP):
		if item is Item and (item as Item).definition != null and (item as Item).definition.id == &"bell":
			await _watch("kp_bell", item.global_position, 1.6, 1.0, 25.0, 55.0)
			break
	print("krampus the others: %s" % str(_live_deer().filter(func(n: Npc) -> bool: return not n.is_dead()).map(
		func(n: Npc) -> String: return "%s fear %.2f" % [n.brain.current.id if n.brain.current != null else "-", n.brain.needs.get(&"fear", 0.0)])))

func _items(kind: StringName) -> int:
	var n := 0
	for item in get_nodes_in_group(Item.GROUP):
		if item is Item and (item as Item).definition != null and (item as Item).definition.id == kind:
			n += 1
	return n
