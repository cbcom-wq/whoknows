extends "res://test/probes/kerzental_folk.gd"

# The siege of Kerzental in the real scene (docs/superpowers/specs/2026-12-17-krampus-design.md §7): the bell is back,
# the village is relit, night comes, and the waves arrive while four of the village's people are caught outside.
# On foot at the inn's door, the eye 1.6 m up; it prints a line every two seconds (the wave, the stalkers, who is
# out, saved or lost), takes your eye's view at each turn of it, and the frame rate with the stalkers in view.
# Run WITHOUT --headless, with no other windowed Godot running:
#
#   godot --path who-knows --resolution 1280x720 \
#     --script res://test/probes/krampus_siege.gd -- <abs out dir> live spot=siege [fight] [flood]
#
#   passive  (the default) you stand at the door and do nothing but stay alive: what the stalkers do to the four
#            outside without you
#   fight    you shoot the nearest stalker within 25 m with the pistol's 10 hp twice a second, kept healed: the siege
#            should be won, the mayor's thanks and `siege_won`
#   flood    lets all three waves go at once (eight stalkers), the worst case for the frame rate
# It also prints how far each of the four's places on the market ring is from the inn's door.

const SIEGE_SECONDS := 140.0
const STAND_AT := Vector2(0.0, 44.0)
const DEBUG_FEAR := false
const VIEWS := [&"wave", &"run", &"door", &"claw", &"end"]

var _fight := false
var _flood := false
var _views_done := {}
var _siege_fps_done := false

func _run() -> void:
	_fight = OS.get_cmdline_user_args().has("fight")
	_flood = OS.get_cmdline_user_args().has("flood")
	await super._run()

func _visit(spot: String) -> void:
	if spot != "siege":
		await super._visit(spot)
		return
	await _siege()

func _source() -> KerzentalSource:
	return _scene.get("kerzental_folk")

func _siege() -> void:
	print("siege   FEAR_SIGHT %.0f m, AFRAID_FOR %.0f s" % [KerzentalSite.FEAR_SIGHT, KerzentalSite.AFRAID_FOR])
	# the village stands and its people are live
	await _stand("siege_start", _at([0.0, 44.0]), _at([0.0, 70.0]), 0.0, 70.0, 1.6)
	var site := _source().site
	var director: NpcDirector = _scene.get("exterior_npcs")
	var run: KrampusState = _scene.get("krampus_state")
	var village: KerzentalState = _scene.get("kerzental_state")
	var source: KrampusSiegeSource = _scene.get("krampus_siege_source")
	var siege: KrampusSiege = _scene.get("krampus_siege")
	_check(site != null and not site.inn().is_empty(), "siege the town has its inn")
	if site == null or site.inn().is_empty():
		return
	_ring_to_door(site)
	# you, on foot at the inn's door, looking at the market tree
	var door := site.door_point()
	# you stand where the main street comes into the square (the stalls leave it open), looking at the inn's door
	var aside := site.frame() * site.ground(STAND_AT)
	var up := (site.frame().basis * site.up_at(site.frame().affine_inverse() * aside)).normalized()
	var look := (door - aside)
	door = aside
	_starter.exterior.visible = true
	_director.stand_now()
	await _frames(3)
	_avatar.enter_field(_starter.outside, Transform3D(_level(up, look - up * look.dot(up)), door + up * 0.1), Vector3.ZERO, _starter.exterior)
	await _ground_built()
	_avatar.place(Transform3D(_level(up, look - up * look.dot(up)), door + up * 0.1))
	_avatar.set_head_pitch(0.0)
	# the bell back, and night: the clock goes to where the siege would have come
	village.met_mayor = true
	village.return_bell()
	var clock: WorldClock = _scene.get("world_clock")
	var now := float(clock.seconds.get(KINDL_ID, 0.0))
	var at := siege.at(now)
	_check(at > 0.0 and siege.is_dark(at), "siege it would come in the dark")
	clock.advance(KINDL_ID, at - now)
	await _seconds(4.0)
	print("siege   night: the clock %.0f s, the sun %.1f deg under; the town is %s" % [float(clock.seconds[KINDL_ID]),
		-rad_to_deg(float(siege.elevation.call(float(clock.seconds[KINDL_ID])))), "relit" if not village.attack else "dark"])
	_scene.call("_on_woke_from_sleep", {"at": at, "what": &"siege", "data": {}})
	_check(village.attack and run.active(), "siege you wake to the siege")
	print("siege   caught outside: %s" % str(run.outside))
	if _flood:
		# the worst case for the frame rate: all three waves at once, eight stalkers
		run.release_wave()
		run.release_wave()
		run.release_wave()
	var started := Time.get_ticks_msec()
	var next_line := 0
	var next_shot := 0.0
	var seen := {}
	var last_hit := 0.0
	while (Time.get_ticks_msec() - started) / 1000.0 < SIEGE_SECONDS and run.active():
		await physics_frame
		_avatar.health.current = _avatar.health.max
		var stalkers := source.live()
		for n: Npc in stalkers:
			var id: StringName = n.brain.current.id if n.brain != null and n.brain.current != null else &""
			seen[id] = int(seen.get(id, 0)) + 1
		var t := (Time.get_ticks_msec() - started) / 1000.0
		if _fight and not stalkers.is_empty() and t >= next_shot:
			var near := _nearest_npc(stalkers, _avatar.global_position)
			if near != null and near.global_position.distance_to(_avatar.global_position) < 25.0:
				next_shot = t + 0.5
				var hit := Hit.make(near.global_position + near.global_basis.y * 1.5, near.global_basis.y, -near.global_basis.z, Vector3.ZERO, _avatar)
				hit.kind = &"plasma"
				hit.damage = 10.0
				near.receive_hit(hit)
		await _views(site, run, stalkers)
		if not _siege_fps_done and stalkers.size() >= (8 if _flood else 3) and _nearest_npc(stalkers, _avatar.global_position).global_position.distance_to(_avatar.global_position) < 60.0:
			_siege_fps_done = true
			await _reading("in the siege, %d stalkers and %d villagers live" % [stalkers.size(), site.people().size()])
		if int(t) >= next_line:
			next_line += 2
			_line(t, site, run, stalkers)
	var left := source.live()
	print("siege   after %.0f s: siege %s, wave %d; saved %s; lost %s; behaviours seen %s" % [(Time.get_ticks_msec() - started) / 1000.0,
		KrampusState.Siege.keys()[run.siege], run.wave, str(run.saved), str(run.lost), str(seen)])
	print("siege   mission %s, rescue %s, regard %d; %d stalkers still up" % [village.mission, village.rescue(), village.regard, left.size()])
	_check(seen.has(&"siege_march") or seen.has(&"stalk"), "siege the stalkers came for the town")
	if _fight:
		_check(run.siege == KrampusState.Siege.DONE and village.mission == &"siege_won", "siege won: the mission stands at siege_won")
		_check(not village.attack, "siege the town is relit when it is won")
		if not _views_done.has(&"end"):
			await _seconds(2.0)
			await _shot("siege_end")
	var mayor: Dictionary = KerzentalLines.shared().pick(KerzentalCast.person(KerzentalCast.index_of(&"kerzental:rosa")), village, &"probe")
	print("siege   the mayor says: %s" % " ".join(mayor.get("pages", [])))

func _nearest_npc(stalkers: Array, from: Vector3) -> Npc:
	var best: Npc = null
	for n: Npc in stalkers:
		if best == null or n.global_position.distance_to(from) < best.global_position.distance_to(from):
			best = n
	return best

## The four's places on the market ring, from the inn's door: the walk each has to make.
func _ring_to_door(site: KerzentalSite) -> void:
	var door: Vector2 = site.inn()["door_out"]
	print("siege   the inn's door is at east %.1f north %.1f; the market tree at %s" % [door.x, door.y, str(KerzentalCast.TREE)])
	for id in KrampusSiege.OUTSIDE:
		var n := KerzentalCast.index_of(id)
		var p: Dictionary = KerzentalCast.PEOPLE[n]
		if p.has("ring"):
			var r: Array = p["ring"]
			var line := PackedStringArray()
			for b in 8:
				line.append("%.0f" % KerzentalCast.ring_point(float(r[0]), float(r[1]) + b * 45.0).distance_to(door))
			print("siege   %-10s walks a ring of %.1f m; its distance to the door every 45 deg: %s m" % [p["name"], float(r[0]), ", ".join(line)])
		else:
			print("siege   %-10s stands at %s: %.1f m from the door" % [p["name"], str(p["spot"]), KerzentalCast.start_of(n).distance_to(door)])

func _line(t: float, site: KerzentalSite, run: KrampusState, stalkers: Array) -> void:
	var nearest := 9999.0
	var by := {}
	for n: Npc in stalkers:
		var id: StringName = n.brain.current.id if n.brain != null and n.brain.current != null else &""
		by[id] = int(by.get(id, 0)) + 1
		if DEBUG_FEAR:
			by["f%d" % (by.size())] = "%.2f" % float(n.brain.needs.get(&"fear", 0.0))
		nearest = minf(nearest, n.global_position.distance_to(_avatar.global_position))
	var folk := PackedStringArray()
	var inverse := site.frame().affine_inverse()
	var door: Vector2 = site.inn()["door_out"]
	for id in KrampusSiege.OUTSIDE:
		var state := "out" if run.is_out(id) else ("saved" if run.saved.has(id) else "LOST")
		var npc: Npc = (_scene.get("exterior_npcs") as NpcDirector).live.get(id)
		var d := "-"
		if npc != null and is_instance_valid(npc):
			d = "%.0fm" % KerzentalSite.flat(inverse * npc.global_position).distance_to(door)
		folk.append("%s %s %s" % [String(id).get_slice(":", 1), state, d])
	print("siege %4.0fs wave %d, %d up (nearest %.0f m) %s | %s" % [t, run.wave, stalkers.size(), nearest, str(by), "; ".join(folk)])

## The shots, each the first time it happens: your eye's view at the stalker or the person.
func _views(site: KerzentalSite, run: KrampusState, stalkers: Array) -> void:
	if stalkers.is_empty():
		return
	var near := _nearest_npc(stalkers, _avatar.global_position)
	var d := near.global_position.distance_to(_avatar.global_position)
	if not _views_done.has(&"wave") and d < 45.0:
		_views_done[&"wave"] = true
		await _eye_shot_of("siege_wave", near)
	if not _views_done.has(&"door") and flat_dist(near, _avatar) < 8.0:
		_views_done[&"door"] = true
		await _eye_shot_of("siege_door", near)
	if not _views_done.has(&"run"):
		for id in KrampusSiege.OUTSIDE:
			var npc: Npc = (_scene.get("exterior_npcs") as NpcDirector).live.get(id)
			if npc != null and is_instance_valid(npc) and run.is_out(id) and npc.brain != null and npc.brain.current != null \
					and npc.brain.current.id == &"kerzental_shelter":
				_views_done[&"run"] = true
				await _eye_shot_of("siege_run", npc)
				break
	if not _views_done.has(&"claw") and not run.lost.is_empty():
		_views_done[&"claw"] = true
		await _seconds(0.5)
		await _eye_shot_of("siege_lost", near)

func flat_dist(a: Node3D, b: Node3D) -> float:
	var up: Vector3 = _avatar.up
	var d := a.global_position - b.global_position
	return (d - up * d.dot(up)).length()

## Your eye (the avatar's own camera, turned to face `n` and pitched at it), the viewport as it stands.
func _eye_shot_of(view: String, n: Npc) -> void:
	var feet: Vector3 = _avatar.global_position
	var up: Vector3 = _avatar.up
	var to := n.global_position + n.global_basis.y * 1.2 - _avatar.camera.global_position
	var flat := to - up * to.dot(up)
	_avatar.place(Transform3D(_level(up, flat.normalized()), feet))
	_avatar.set_head_pitch(atan2(to.dot(up), flat.length()))
	await _frames(6)
	var image := root.get_viewport().get_texture().get_image()
	image.save_png("%s/%s.png" % [_out, view])
	print("render  %s/%s.png (%.1f m, %s)" % [_out, view, to.length(), n.record.id])
