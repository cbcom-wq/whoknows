extends "res://test/probes/land_render.gd"

# Saves made before the sea, loaded on it (the wadis land spec §7, Checkpoint 3):
# a ship saved LANDED where WADIS now has sea, and one saved landed where a
# mountain now stands. The save format is unchanged since main (the hull part is
# {at, turn, v, w, landed}; `git diff main..HEAD` on ship.gd's to_dict and
# restore_hull is empty), so each save is written with this branch's own
# capture, the hull then put where the old ground was and marked landed:
#
#   sea_on_the_bed    landed on the new seabed (old ground as low as the bed)
#   sea_over_water    landed 15 m over the new water (old ground that high)
#   flank_in_the_hill landed 60 m inside a range's flank (old plain was lower)
#   flank_on_ground   landed on the flank's real ground (the existing restore)
#
# Each save is loaded into a fresh flight scene and watched RESTORE_SECONDS.
# The sea ships must end afloat: not landed, the keel on the water (never
# under it), at rest. The flank ships must end with the keel not under the
# ground, no hard landing, no damage. Run WITHOUT --headless:
#
#   godot --path who-knows --resolution 1280x720 \
#     --script res://test/probes/sea_restore.gd -- <abs out dir>

const RESTORE_SECONDS := 40.0
const SAVES := "user://sea_restore"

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
	if not await _to_the_planet():
		quit(1)
		return
	_terrain = WorldTerrain.new(_planet.recipe)
	var sea := _terrain.plan.sea_level
	var shore := _shore_pick()
	var site: PlanSite = shore[0]
	var fall := _shore_fall(site.dir)
	var out := _off(site.dir, fall, 4000.0)
	var flank := _flank()
	print("restore sea at %.0f m off the shore: bed %.1f m, the water %.1f m deep; flank ground %.1f m, slope %.1f deg" % [
		4000.0, _terrain.height_at(out), sea - _terrain.height_at(out), _terrain.height_at(flank), _slope(flank)])
	var cases := [
		["sea_on_the_bed", out, 0.0, true],
		["sea_over_water", out, sea - _terrain.height_at(out) + 15.0, true],
		["flank_in_the_hill", flank, -60.0, false],
		["flank_on_ground", flank, 0.0, false],
	]
	DirAccess.make_dir_recursive_absolute(SAVES)
	for c: Array in cases:
		_starter.exterior.freeze = false
		_place(_starter, c[1], c[2], _tangents(c[1])[0])
		await _ground_built()
		var parts: Dictionary = _scene.call("capture")
		for ship: Dictionary in parts["ships"]:
			if ship["name"] == "Ship":
				ship["hull"]["landed"] = true
				ship["hull"]["v"] = SaveCodec.vec3(Vector3.ZERO)
				ship["hull"]["w"] = SaveCodec.vec3(Vector3.ZERO)
		var err := SaveGame.new("%s/%s.json" % [SAVES, c[0]]).write(parts, 0.0)
		_check(err == OK, "%s: the save is written" % c[0])
	_scene.free()
	_scene = null
	await _frames(3)
	for c: Array in cases:
		await _load(c[0], c[3])
	for suffix in ["", ".bak", ".tmp"]:
		for c: Array in cases:
			DirAccess.remove_absolute("%s/%s.json%s" % [SAVES, c[0], suffix])
	print("restore %s" % ("ALL OK" if _fails == 0 else "%d FAILED" % _fails))
	quit(0 if _fails == 0 else 1)

## A range's flank: halfway from the spine to the foot, on the first range.
func _flank() -> Vector3:
	var p := _terrain.plan
	var rg: Dictionary = p.shapes.ranges[0]
	var spine: PackedVector3Array = rg.spine
	var i := spine.size() / 2
	var s := spine[i]
	var w := s.cross(_way(spine[i - 1], spine[i + 1])).normalized()
	var m := 0.0
	while m < float(rg.half_width) * 2.0 + 5000.0 and p.map.at(WorldPlan.S_MOUNTAIN, _off(s, w, m)) > 0.0:
		m += 100.0
	return _off(s, w, m * 0.5)

func _slope(d: Vector3) -> float:
	var ab := _tangents(d)
	var worst := 0.0
	for t: Vector3 in ab:
		worst = maxf(worst, absf(_terrain.height_at(_off(d, t, 15.0)) - _terrain.height_at(_off(d, t, -15.0))))
	return rad_to_deg(atan2(worst, 30.0))

## A fresh flight scene resumed from the save `case_name`, watched.
func _load(case_name: String, afloat: bool) -> void:
	_scene = load("res://scenes/flight_test.tscn").instantiate()
	_scene.save_enabled = true
	_scene.save_path = "%s/%s.json" % [SAVES, case_name]
	root.add_child(_scene)
	_scene.set("reload", func() -> void: pass)
	await _frames(3)
	var ship: Ship = _scene.get_node("Ship")
	var gravity: WorldGravity = _scene.get("world_gravity")
	var landing := ship.landing
	var hard: Array[float] = []
	landing.hard_landing.connect(func(v: float) -> void: hard.append(v))
	var first := ship.flight_computer.keel_altitude()
	var low := first
	var line: Array[String] = []
	var end := Time.get_ticks_msec() + int(RESTORE_SECONDS * 1000.0)
	var next := 0.0
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() < end:
		await physics_frame
		var alt := ship.flight_computer.keel_altitude()
		low = minf(low, alt)
		if (Time.get_ticks_msec() - t0) / 1000.0 >= next:
			next += 4.0
			line.append("%s %.1f" % [LandingMonitor.State.keys()[landing.state].substr(0, 1), alt])
	var keel := ship.flight_computer.keel_altitude()
	var speed := ship.exterior.linear_velocity.length()
	var water := gravity.sea_at(ship.exterior.global_position).x
	print("restore %s: first keel %.1f m, lowest %.1f, final %.2f m over the %s (%.0f m of water under it), %s, %.2f m/s, hull %.0f%%, hard landings %s" % [
		case_name, first, low, keel, "water" if water > 0.0 else "ground", water, LandingMonitor.State.keys()[landing.state],
		speed, ship.hull_whole() * 100.0, str(hard)])
	print("        every 4 s (state, keel m): %s" % ", ".join(line))
	_check(keel > -0.5, "%s: the keel ends %.2f m over the surface, not under it" % [case_name, keel])
	_check(hard.is_empty() and ship.hull_whole() == 1.0, "%s: no hard landing, no damage (hull %.0f%%)" % [case_name, ship.hull_whole() * 100.0])
	if afloat:
		_check(not landing.is_landed() and water > 0.0 and absf(keel) < 3.0 and speed < 1.0,
			"%s: afloat: not landed, %.0f m of water under it, keel %.2f m over it, %.2f m/s" % [case_name, water, keel, speed])
	else:
		_check(speed < 1.0, "%s: set down at rest (%.2f m/s)" % [case_name, speed])
	root.remove_child(_scene)
	_scene.free()
	await _frames(3)
