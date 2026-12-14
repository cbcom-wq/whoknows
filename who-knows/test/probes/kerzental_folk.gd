extends "res://test/probes/kerzental.gd"

# Kerzental's people, the look spike (design 3 of the Krampus brief, the villagers): the concept's v7 cast,
# exported from docs/concepts/kindl-people/index.html (`__export`) as static GLBs into
# res://assets/kerzental_people/, stood in the market square of the real village for renders at eye height
# and a frame-rate reading. Throwaway: no rig, no motion, one GLB per person as the concept dressed them.
# Run WITHOUT --headless, with no other Godot running:
#
#   godot --path who-knows --resolution 1280x720 \
#     --script res://test/probes/kerzental_folk.gd -- <abs out dir> spot=folk,folk_close,folk_faces,folk_side [nofolk]
#
# `nofolk` leaves the square empty (the same spots, for the frame rate without them). The parent's spots
# (square, main, ...) work too, with the people standing.
#
# The motion spike: `motion` takes the rigged cast instead (res://assets/kerzental_folk/, from
# tools/blender/kerzental_rig.py: the Wadees' skeleton and the Quaternius UAL clips) and sets the square
# going (MOTION): eight walk or run round the tree in two lanes, ten stand talking, nodding, drinking or
# minding a stall. The film spots (FILM) save FILM_FRAMES frames, each FILM_DT of motion after the last
# (stepped, not timed, so a slow save never shows as a stutter), for a GIF.

## Spots: name -> [from (east, north), toward (east, north), pitch deg, fov, eye height m].
const FOLK_SPOTS := {
	"folk": [[0.0, 46.0], [0.0, 30.0], 0.0, 80.0, 1.6],
	"folk_close": [[0.0, 42.4], [0.0, 20.0], -4.0, 80.0, 1.6],
	"folk_faces": [[-0.8, 41.2], [-0.8, 20.0], -3.0, 45.0, 1.55],
	"folk_side": [[-6.5, 42.0], [3.0, 36.0], -2.0, 70.0, 1.6],
	"folk_feet": [[0.0, 37.6], [0.0, 30.0], -14.0, 50.0, 0.9],
}
## The cast: id -> [east, north, facing bearing deg (clockwise from north; null: toward the camera's spot)].
const CAST := {
	"liesl": [0.0, 39.6, null], "rosa": [-1.6, 39.0, null], "sepp": [1.7, 38.8, null],
	"anselm": [-3.6, 39.7, null], "korbinian": [3.8, 39.4, null],
	"leni": [-2.5, 41.0, 20.0], "toni": [2.6, 41.1, -15.0],
	"vroni": [-6.2, 38.4, 60.0], "resi": [6.3, 38.2, -60.0],
	"anna": [-1.1, 36.9, null], "lena": [1.0, 36.7, null],
	"marlene": [-8.6, 39.6, 30.0], "greta": [-10.6, 38.1, 80.0],
	"josef": [-7.4, 36.3, 120.0], "max": [7.3, 36.1, -120.0],
	"mia": [8.4, 40.3, -100.0], "tom": [9.5, 39.3, -80.0], "hans": [10.9, 37.6, -40.0],
}
const CAMERA_AT := [0.0, 46.0]
const DIR := "res://assets/kerzental_people/"
const RIGGED := "res://assets/kerzental_folk/"
## Round the tree (east, north), m.
const TREE := [0.0, 28.0]
## The motion spike's square: id -> [what, ...]. "walk"/"carry"/"jog": [radius m, start bearing from the
## tree deg, +1 clockwise / -1 anticlockwise]; clockwise keeps the inner lane, so none meet head on. A
## stander: [clip, east, north, faces (east, north) or a bearing deg].
const MOTION := {
	"tom": ["walk", 11.0, 30.0, -1], "mia": ["walk", 11.6, 33.0, -1], "hans": ["walk", 11.2, 0.0, -1],
	"vroni": ["carry", 11.4, 50.0, -1], "korbinian": ["walk", 10.0, -40.0, 1], "lena": ["walk", 10.0, -10.0, 1],
	"resi": ["walk", 10.0, 25.0, 1], "toni": ["jog", 12.0, 70.0, -1],
	"rosa": ["Idle_Hips", -4.6, 41.8, [-3.6, 41.8]], "liesl": ["Idle_Talking", -3.0, 42.6, [-3.6, 41.8]],
	"sepp": ["Idle_Talking", -3.2, 40.9, [-3.6, 41.8]], "leni": ["Idle_Relaxed", -5.3, 42.9, [-3.6, 41.8]],
	"anselm": ["Idle_Talking", 2.6, 40.6, [3.7, 41.2]], "greta": ["Yes", 3.7, 41.2, [2.6, 40.6]],
	"anna": ["Consume", 8.6, 38.6, [7.9, 39.6]], "marlene": ["Idle_Talking", 7.9, 39.6, [8.6, 38.6]],
	"josef": ["Idle_Relaxed", 3.45, 33.97, 30.0], "max": ["Idle_FoldArms", -3.45, 33.97, 330.0],
}
## The library's pace (WadeeLook): m/s at its hips' height LIB_HIPS m, at a speed scale of 1.
const PACE := {"walk": 1.05, "carry": 0.67, "jog": 5.9}
const LIB_HIPS := 0.917
## A child jogs slower than the clip's own pace (its speed scale).
const JOG_SCALE := 0.55
## Clips played once through by the library, held here as loops.
const HELD := ["Consume", "Yes"]
## Film spots: name -> [from (east, north), toward (east, north), pitch deg, fov, eye height m, arc deg].
## The walkers' start bearings (MOTION's, round north) are turned by `arc` as the film starts, so they
## cross its view.
const FILM := {
	"film": [[0.0, 46.0], [0.0, 30.0], -2.0, 75.0, 1.6, 0.0],
	"film_close": [[-11.4, 33.4], [0.0, 39.5], -2.0, 54.0, 1.6, 295.0],
	"film_talk": [[-7.0, 38.8], [-3.4, 42.0], -3.0, 40.0, 1.6, 0.0],
	"film_feet": [[-11.4, 33.4], [0.0, 39.5], -3.0, 54.0, 0.45, 295.0],
}
const FILM_FRAMES := 90
const FILM_DT := 1.0 / 15.0

var _folk := true
var _placed := false
var _motion := false
## `live`: the game's own people (KerzentalSource, the exterior director) instead of the probe's.
var _live := false
## `scared`: a villager is hurt (a real Hit on Rosa) and the scare never ends, so the inn stays full for the
## renders; `recover`: the same, then the scare is let lapse and everyone is watched out again.
var _scared := false
var _recover := false
## `harm`: the rules of §7 played through on the live people (wounds, children, deaths, the town turning).
var _harm := false
## `talk`: speak to Rosa through the real interaction (NpcTalk) and the scene's own panel.
var _talk := false
## `give`: the village is turned on you, and you give Korbinian venison, then Marlene edelweiss.
var _give := false
var _harm_done := false
## The rigged cast as placed: dicts of id, node, player, what, and for movers radius, bearing, way, speed.
var _movers: Array = []
var _town: Node3D
var _drive_us := 0
## Filming: motion moves only one FILM_DT step each time this is set.
var _filming := false
var _tick := false

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_live = args.has("live")
	_scared = args.has("scared")
	_recover = args.has("recover")
	_harm = args.has("harm")
	_talk = args.has("talk")
	_give = args.has("give")
	_folk = not (args.has("nofolk") or _live)
	_motion = args.has("motion")
	await super._run()

func _visit(spot: String) -> void:
	if FILM.has(spot):
		await _film(spot)
		return
	if not FOLK_SPOTS.has(spot):
		await super._visit(spot)
		return
	print("kerzental  --- %s (folk %s)" % [spot, "on" if _folk else "off"])
	var s: Array = FOLK_SPOTS[spot]
	# As the rooms do: a few metres' difference held as a far target, so the bearing keeps its digits.
	var way := Vector2(float(s[1][0]) - float(s[0][0]), float(s[1][1]) - float(s[0][1])).normalized() * 60.0
	await _stand(spot, _at(s[0]), _at([float(s[0][0]) + way.x, float(s[0][1]) + way.y]), s[2], s[3], s[4])

## The town stands: the cast joins it once, each a child of the place's node in its frame (east = x,
## north = -z), on the ground under it.
func _town_stands() -> void:
	await super._town_stands()
	if _live:
		await _wait_for_live()
	if _placed or not _folk:
		return
	_placed = true
	var places: PlaceField = _scene.get("places")
	var town: Node3D = places.loaded(&"kerzental")
	if _motion:
		await _set_going(town)
		return
	var tris := 0
	var surfaces := 0
	for id: String in CAST:
		var c: Array = CAST[id]
		var e := float(c[0])
		var n := float(c[1])
		var scene: PackedScene = load(DIR + id + ".glb")
		if scene == null:
			print("folk    no model %s" % id)
			_fails += 1
			continue
		var who: Node3D = scene.instantiate()
		who.name = "folk_" + id
		town.add_child(who)
		var ground := town.to_local(_centre() + _at([e, n]) * _ground_r(_at([e, n])))
		var faces: float = rad_to_deg(atan2(float(CAMERA_AT[0]) - e, float(CAMERA_AT[1]) - n)) if c[2] == null else float(c[2])
		who.position = Vector3(e, ground.y, -n)
		who.rotation = Vector3(0.0, PI - deg_to_rad(faces), 0.0)
		for m: MeshInstance3D in who.find_children("*", "MeshInstance3D", true, false):
			surfaces += m.mesh.get_surface_count()
			for i in m.mesh.get_surface_count():
				tris += m.mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX].size() / 3
	print("folk    %d people in the square: %d surfaces (draw calls before shadows), %d triangles" % [CAST.size(), surfaces, tris])
	await _frames(2)

## The rigged cast into the square, each going about what MOTION gives them; the motion then runs on
## every frame (_drive).
func _set_going(town: Node3D) -> void:
	_town = town
	var tris := 0
	var surfaces := 0
	var k := 0
	for id: String in MOTION:
		var m: Array = MOTION[id]
		var scene: PackedScene = load(RIGGED + id + ".glb")
		if scene == null:
			print("folk    no rigged model %s" % id)
			_fails += 1
			continue
		var who: Node3D = scene.instantiate()
		who.name = "folk_" + id
		town.add_child(who)
		var player := who.find_child("AnimationPlayer", true, false) as AnimationPlayer
		var skels := who.find_children("*", "Skeleton3D", true, false)
		var skel: Skeleton3D = skels[0] if not skels.is_empty() else null
		var hips := LIB_HIPS
		if skel != null and skel.find_bone("Hips") >= 0:
			hips = skel.get_bone_global_rest(skel.find_bone("Hips")).origin.y
		player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		var d := {"id": id, "node": who, "player": player, "what": m[0]}
		var clip := ""
		if m[0] in PACE:
			d["radius"] = float(m[1])
			d["bearing"] = deg_to_rad(float(m[2]))
			d["way"] = float(m[3])
			var scale := JOG_SCALE if m[0] == "jog" else 1.0
			d["speed"] = PACE[m[0]] * scale * hips / LIB_HIPS
			player.speed_scale = scale
			clip = {"walk": "Walk", "carry": "Walk_Carry", "jog": "Jog_Fwd"}[m[0]]
		else:
			var at := [float(m[1]), float(m[2])]
			var faces: float = float(m[3]) if not m[3] is Array else \
				rad_to_deg(atan2(float(m[3][0]) - at[0], float(m[3][1]) - at[1]))
			_put(who, at, faces)
			clip = m[0]
		var name := _clip_named(player, clip)
		if name == "":
			print("folk    %s has no clip %s; has %s" % [id, clip, player.get_animation_list()])
			_fails += 1
		else:
			if clip in HELD:
				player.get_animation(name).loop_mode = Animation.LOOP_LINEAR
			player.play(name)
			# out of step with each other: each starts a different way into its clip
			player.seek(fmod(0.37 * k, player.get_animation(name).length), true)
		k += 1
		_movers.append(d)
		for mi: MeshInstance3D in who.find_children("*", "MeshInstance3D", true, false):
			surfaces += mi.mesh.get_surface_count()
			for i in mi.mesh.get_surface_count():
				tris += mi.mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX].size() / 3
	print("folk    %d people going: %d surfaces (draw calls before shadows), %d triangles" % [_movers.size(), surfaces, tris])
	_drive_us = Time.get_ticks_usec()
	_drive_by(0.0)
	process_frame.connect(_drive)
	await _frames(2)

## The clip's name as Godot imported it (a library "_Loop" may or may not be kept).
static func _clip_named(player: AnimationPlayer, want: String) -> String:
	for n in [want, want + "_Loop"]:
		if player.has_animation(n):
			return n
	return ""

## The square's cobbles lie this far over the bare ground (kerzental_build.gd STREET_LIFT, plus the square's
## step as the street after the main one: 0.08 + 0.012): feet stand on them, not in them.
const COBBLES := 0.092

## Stands `who` at (east, north) on the ground, facing `faces` deg clockwise from north (the models face +z).
func _put(who: Node3D, en: Array, faces: float) -> void:
	var ground := _town.to_local(_centre() + _at(en) * _ground_r(_at(en)))
	who.position = Vector3(float(en[0]), ground.y + COBBLES, -float(en[1]))
	who.rotation = Vector3(0.0, PI - deg_to_rad(faces), 0.0)

func _drive() -> void:
	var now := Time.get_ticks_usec()
	var dt := (now - _drive_us) / 1e6
	_drive_us = now
	if _filming:
		if not _tick:
			return
		_tick = false
		dt = FILM_DT
	_drive_by(minf(dt, 0.1))

## Everyone on by `dt` s: the movers along their circles, every clip forward.
func _drive_by(dt: float) -> void:
	for d: Dictionary in _movers:
		if d.has("radius"):
			var r: float = d["radius"]
			d["bearing"] = float(d["bearing"]) + float(d["way"]) * float(d["speed"]) * dt / r
			var b: float = d["bearing"]
			_put(d["node"], [TREE[0] + r * sin(b), TREE[1] + r * cos(b)], rad_to_deg(b) + 90.0 * float(d["way"]))
		(d["player"] as AnimationPlayer).advance(dt)

## A film: the same stand as a spot (its render and frame-rate reading taken with the square moving in
## real time), then FILM_FRAMES frames each FILM_DT of motion apart, saved as film_<spot>_NNN.png.
func _film(spot: String) -> void:
	var s: Array = FILM[spot]
	var way := Vector2(float(s[1][0]) - float(s[0][0]), float(s[1][1]) - float(s[0][1])).normalized() * 60.0
	var from := _at(s[0])
	var to := _at([float(s[0][0]) + way.x, float(s[0][1]) + way.y])
	await _stand(spot, from, to, s[2], s[3], s[4])
	var fwd := _flat_to(from, to)
	var back := _step(from, -fwd, 60.0)
	await _hold_at(back, 3.0, fwd)
	var at := _centre() + from * (_ground_r(from) + float(s[4]))
	var look := fwd.rotated(fwd.cross(from).normalized(), deg_to_rad(float(s[2])))
	_cam_on(at, look, from, s[3])
	_starter.exterior.visible = false
	for d: Dictionary in _movers:
		if d.has("radius"):
			d["bearing"] = deg_to_rad(float(MOTION[d["id"]][2]) + float(s[5]))
	_drive_by(0.0)
	await _seconds(0.5)
	_filming = true
	for i in FILM_FRAMES:
		_tick = true
		await _frames(3)
		root.get_viewport().get_texture().get_image().save_png("%s/film_%s_%03d.png" % [_out, spot, i])
	_filming = false
	_drive_us = Time.get_ticks_usec()
	_cam_off()
	_starter.exterior.visible = true
	print("film    %s: %d frames, %.2f s apart" % [spot, FILM_FRAMES, FILM_DT])

## Waits (up to 900 frames) for the director to make Kerzental's people live, then lists them.
func _wait_for_live() -> void:
	var director: NpcDirector = _scene.get("exterior_npcs")
	var n := 0
	for i in 900:
		await process_frame
		n = 0
		for id: StringName in director.live:
			if String(id).begins_with("kerzental:"):
				n += 1
		if n >= KerzentalCast.count():
			break
	print("live    %d of %d people made live by the game" % [n, KerzentalCast.count()])
	if n < KerzentalCast.count():
		_fails += 1
	for id: StringName in director.live:
		if String(id).begins_with("kerzental:"):
			var npc: Node3D = director.live[id]
			var l := _town_local(npc)
			print("live      %-18s east %6.1f north %6.1f up %5.2f" % [id, l.x, -l.z, l.y])
	if _scared or _recover:
		await _scare_and_watch(director)
		return
	if _give and not _harm_done:
		_harm_done = true
		await _give_offerings(director)
		return
	if _talk and not _harm_done:
		_harm_done = true
		await _talk_to_rosa(director)
		return
	if _harm and not _harm_done:
		_harm_done = true
		await _harm_rules(director)
		return
	# a walker's way, a sample every half second of game time
	var walker: Node3D = director.live.get(&"kerzental:hans")
	for i in 20:
		var from := Time.get_ticks_msec()
		while Time.get_ticks_msec() - from < 500:
			await process_frame
		if walker != null and is_instance_valid(walker):
			var l := _town_local(walker)
			print("live    hans east %6.1f north %6.1f speed %.2f" % [l.x, -l.z, (walker.get(&"velocity") as Vector3).length()])
	for i in 120:
		await process_frame

func _town_local(npc: Node3D) -> Vector3:
	var places: PlaceField = _scene.get("places")
	return places.loaded(&"kerzental").to_local(npc.global_position)

## Hurts Rosa for real (Npc.receive_hit), watches everyone go into the inn, and for `recover` lets the scare lapse and
## watches them come out and take up the day again.
func _scare_and_watch(director: NpcDirector) -> void:
	var source: KerzentalSource = _scene.get("kerzental_folk")
	var site := source.site
	var rosa: Npc = director.live.get(&"kerzental:rosa")
	var hit := Hit.make(rosa.global_position, Vector3.UP, Vector3.DOWN, Vector3.ZERO, null)
	hit.damage = 5.0
	rosa.receive_hit(hit)
	print("scare   rosa hurt, alarm until %.1f (clock %.1f)" % [site.alarm_until, director.time])
	var inn_all := false
	for i in 40:
		var from := Time.get_ticks_msec()
		while Time.get_ticks_msec() - from < 1000:
			await process_frame
		var n := _in_inn(director, site)
		print("scare   %2d s: %d of %d in the inn" % [i + 1, n, director.live.size()])
		if n >= KerzentalCast.count():
			inn_all = true
			break
	if not inn_all:
		_fails += 1
		print("FAIL    not everyone reached the inn")
	if _scared:
		site.alarm_until = INF
		return
	for i in 50:
		var from := Time.get_ticks_msec()
		while Time.get_ticks_msec() - from < 1000:
			await process_frame
		var n := _in_inn(director, site)
		print("calm    %2d s: %d in the inn (clock %.1f, alarm until %.1f)" % [i + 1, n, director.time, site.alarm_until])
		if i > 32 and n == 0:
			break
	if _in_inn(director, site) != 0:
		_fails += 1
		print("FAIL    they did not come out")

func _in_inn(director: NpcDirector, site: KerzentalSite) -> int:
	var n := 0
	var inverse := site.frame().affine_inverse()
	for id: StringName in director.live:
		if String(id).begins_with("kerzental:") and site.in_inn(KerzentalSite.flat(inverse * (director.live[id] as Node3D).global_position)):
			n += 1
	return n

func _wound(director: NpcDirector, id: String, damage: float, by: Node = null) -> void:
	var npc: Npc = director.live.get(StringName("kerzental:" + id))
	var hit := Hit.make(npc.global_position, Vector3.UP, Vector3.DOWN, Vector3.ZERO, by)
	hit.damage = damage
	npc.receive_hit(hit)

func _is_dead(director: NpcDirector, id: String) -> bool:
	var npc: Npc = director.live.get(StringName("kerzental:" + id))
	return npc != null and npc.is_dead()

func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_fails += 1

func _wait_s(seconds: float) -> void:
	var from := Time.get_ticks_msec()
	while Time.get_ticks_msec() - from < int(seconds * 1000.0):
		await process_frame

func _harm_rules(director: NpcDirector) -> void:
	var source: KerzentalSource = _scene.get("kerzental_folk")
	var site := source.site
	var state := site.state
	var resets := [0]
	source.reset = func() -> void: resets[0] += 1
	# you, standing by the tree (the probe's avatar waits at the pad, outside the village)
	var you := Node3D.new()
	_scene.get("places").loaded(&"kerzental").add_child(you)
	you.position = Vector3(KerzentalCast.TREE.x + 5.0, 0.0, -KerzentalCast.TREE.y)
	source.avatar = you
	await process_frame
	var rosa: Npc = director.live.get(&"kerzental:rosa")
	_wound(director, "josef", 20.0)
	_wound(director, "josef", 20.0)
	_check(state.hits == 2 and not state.hostile and not _is_dead(director, "josef"), "two wounds only annoy: hits %d, hostile %s" % [state.hits, state.hostile])
	_wound(director, "toni", 100000.0)
	_check(not _is_dead(director, "toni") and resets[0] == 0, "a child cannot be killed")
	_check(state.hits == 3 and state.hostile, "the third wound turns the village on you: hits %d" % state.hits)
	_wound(director, "anna", 1000.0, rosa)
	await _wait_s(1.0)
	_check(_is_dead(director, "anna") and resets[0] == 0 and state.hits == 3, "an enemy kills a villager: no reset, no count against you (resets %d, hits %d)" % [resets[0], state.hits])
	_check(state.hostile, "the third wound (on a child) turned the village on you")
	_wound(director, "josef", 1000.0)
	await _wait_s(1.0)
	_check(_is_dead(director, "josef") and resets[0] == 1, "killing one you hurt costs you: resets %d" % resets[0])
	_wound(director, "rosa", 100000.0, director.live.get(&"kerzental:greta"))
	await _wait_s(1.0)
	_check(_is_dead(director, "rosa") and resets[0] == 2, "losing a key villager costs you: resets %d" % resets[0])
	await _wait_s(8.0)
	site.alarm_until = -INF
	await _wait_s(25.0)
	var living := 0
	for id: StringName in director.live:
		if String(id).begins_with("kerzental:") and not (director.live[id] as Npc).is_dead():
			living += 1
	var inside := _in_inn(director, site) - _dead_in_inn(director, site)
	_check(living > 0 and inside == living, "hostile, they stay in the inn though the scare has lapsed: %d of %d" % [inside, living])

func _dead_in_inn(director: NpcDirector, site: KerzentalSite) -> int:
	var n := 0
	var inverse := site.frame().affine_inverse()
	for id: StringName in director.live:
		var npc := director.live[id] as Npc
		if String(id).begins_with("kerzental:") and npc.is_dead() and site.in_inn(KerzentalSite.flat(inverse * npc.global_position)):
			n += 1
	return n

func _talk_to_rosa(director: NpcDirector) -> void:
	var rosa: Npc = director.live.get(&"kerzental:rosa")
	var dialog: Node = _scene.get("dialog")
	_check(NpcTalk.can(rosa, null), "you can talk to Rosa")
	print("prompt  %s" % NpcTalk.prompt(rosa))
	NpcTalk.run(rosa, null)
	await _wait_s(2.5)
	_check(dialog.is_open(), "the panel is open on her story")
	var look: KerzentalLook = rosa.look
	print("brain   %s scores %s" % [rosa.brain.current.id if rosa.brain.current != null else "none", rosa.brain.scores])
	_check(look.clip == &"Idle_Talking", "she talks (clip %s)" % look.clip)
	var state: KerzentalState = _scene.get("kerzental_state")
	print("state   met_mayor %s mission %s" % [state.met_mayor, state.mission])
	if OS.get_cmdline_user_args().has("talkopen"):
		return
	# every page, then the first answer, as the keys do
	for i in 8:
		if not dialog.is_open():
			break
		if dialog.stage == &"choice":
			dialog.pick(0)
		else:
			dialog.next()
		await _wait_s(0.2)
	print("state   after: met_mayor %s mission %s, open %s" % [state.met_mayor, state.mission, dialog.is_open()])

func _give_offerings(director: NpcDirector) -> void:
	var source: KerzentalSource = _scene.get("kerzental_folk")
	var state: KerzentalState = _scene.get("kerzental_state")
	var dialog: Node = _scene.get("dialog")
	var holding := [""]
	source.you = func() -> Dictionary: return {"holding": holding[0]}
	source.on_give = func(kind: StringName) -> bool:
		if holding[0] != String(kind):
			return false
		holding[0] = ""
		return true
	await _wait_s(1.0)
	for i in 3:
		state.annoy()
	_check(state.hostile, "the village is against you")
	var korbinian: Npc = director.live.get(&"kerzental:korbinian")
	var marlene: Npc = director.live.get(&"kerzental:marlene")
	holding[0] = "edelweiss"
	_check(not String(NpcTalk.prompt(korbinian)).begins_with("Give"), "Korbinian takes no flower: %s" % NpcTalk.prompt(korbinian))
	_check(NpcTalk.prompt(marlene) == "Give the edelweiss to Marlene", "Marlene takes it: %s" % NpcTalk.prompt(marlene))
	NpcTalk.run(marlene, null)
	await _wait_s(0.5)
	_check(dialog.is_open() and not state.hostile and state.regard == 0, "given in anger's time: forgiven (hostile %s, regard %d)" % [state.hostile, state.regard])
	dialog.close()
	await _wait_s(0.5)
	holding[0] = "venison"
	NpcTalk.run(korbinian, null)
	await _wait_s(0.5)
	_check(dialog.is_open() and state.regard == 1, "given in good graces: thought the better of (regard %d)" % state.regard)
	dialog.close()
