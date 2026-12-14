extends "res://test/probes/day_cycle.gd"

## Sleeping, played through (docs/superpowers/specs/2026-12-13-day-night-design.md §4, Task 8): the starter parked at
## Kerzental's pad at dusk, the avatar lies down in a ship bunk (a whole sleep: the clock a third of a day on, health
## full, the view dark and clear again, control back), then is woken 100 s in by an event provider (partial healing),
## then the Gasthof's bed: refused while Kerzental is under attack, taken once it is restored. Each step prints the
## clock, health and darkness. Run WITHOUT --headless, with the owner's game closed:
##
##   godot --path who-knows --resolution 1280x720 --script res://test/probes/sleep_play.gd -- <abs out dir>

const KINDL_DAY := 1200.0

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
	var system: SystemRecipe = _scene.get("system")
	_kindl = system.body(KINDL_ID)
	_wadis = system.body(&"p3")
	for p in system.places():
		if p.id == &"kerzental" and p.body_id == _kindl.id:
			_kz = p
	(_scene.get("kerzental_state") as KerzentalState).set_attack(true)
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
	var places: PlaceField = _scene.get("places")
	places.place_built.connect(_on_built)
	if places.loaded(&"kerzental") != null:
		_on_built(&"kerzental", places.loaded(&"kerzental"))
	var star := _to_star()
	var pad := _at(TOWN_SPOTS["pad"][0])
	var toward := _flat_to(pad, _at(TOWN_SPOTS["pad"][1]))
	_set_clock(_angle_for(system, pad, star, 3.0, false))
	await _hold_at(pad, 0.0, toward)
	await _town_stands()
	# Out of the pilot's seat and aboard.
	_director.stand()
	await _until(func() -> bool: return not _director.is_seated and not _director.is_moving(), 3.0)
	await _seconds(1.0)
	var ship_bed: Bed = _starter.beds()[0]
	_check(_starter.beds().size() > 0, "the starter has %d bed(s)" % _starter.beds().size())
	await _sleep_in(ship_bed, "ship bunk, a whole sleep", 70.0, KINDL_DAY / 3.0, true)
	# Woken 100 s in by an event.
	SleepEvents.register(func(_w: StringName, from: float, _to: float) -> Dictionary:
		return {"at": from + 100.0, "what": &"probe_event", "data": {}})
	await _sleep_in(ship_bed, "ship bunk, woken 100 s in", 90.0, 100.0, false)
	SleepEvents.clear()
	# The Gasthof's bed: refused while under attack, taken once it is restored.
	var village := places.loaded(&"kerzental")
	_check(village != null, "Kerzental stands")
	var inn_bed: Bed = KerzentalRooms.beds(village.get_node("Rooms/Room_gasthof"))[0]
	_check(inn_bed.prompt_text().contains("under attack"), "under attack the Gasthof's bed says so: '%s'" % inn_bed.prompt_text())
	inn_bed.interact(_avatar)
	_check(_avatar.sleeper == null, "and no one sleeps in it")
	(_scene.get("kerzental_state") as KerzentalState).set_attack(false)
	_check(inn_bed.prompt_text() == "Sleep", "restored it says '%s'" % inn_bed.prompt_text())
	await _sleep_in(inn_bed, "Gasthof bed, a whole sleep", 70.0, KINDL_DAY / 3.0, true)
	_let_go()
	print("sleep   %s" % ("ALL OK" if _fails == 0 else "%d FAILED" % _fails))
	quit(0 if _fails == 0 else 1)

## Lies down in `bed` with `hurt` damage taken, steps through the sleep reading the fade each half second, and
## checks the clock moved `passed` seconds, health (full if `full`, else the interrupted share), the view and control.
func _sleep_in(bed: Bed, label: String, hurt: float, passed: float, full: bool) -> void:
	var clock: WorldClock = _scene.get("world_clock")
	var health := _avatar.health
	health.current = health.max
	health.take(hurt)
	var hp_before := health.current
	var seconds_before := float(clock.seconds.get(KINDL_ID, 0.0))
	var sun_before := _elev(_kz.dir(), SunClock.turned_dir(_kindl_system(), _kindl))
	bed.interact(_avatar)
	_check(_avatar.sleeper != null, "%s: lying down" % label)
	var samples := PackedStringArray()
	var t := 0.0
	while _avatar.sleeper != null and t < 15.0:
		samples.append("%.2f" % _avatar.sleeper.darkness())
		await _seconds(0.5)
		t += 0.5
	var seconds_after := float(clock.seconds.get(KINDL_ID, 0.0))
	var sun_after := _elev(_kz.dir(), SunClock.turned_dir(_kindl_system(), _kindl))
	print("sleep   %s: clock %.0f -> %.0f s, health %.0f -> %.0f, sun %.1f -> %.1f deg, darkness %s" % [
		label, seconds_before, seconds_after, hp_before, health.current, sun_before, sun_after, " ".join(samples)])
	_check(_avatar.sleeper == null, "%s: awake again after %.1f s" % [label, t])
	_check(absf(seconds_after - seconds_before - passed) < 0.5, "%s: the clock moved %.0f s (wanted %.0f)" % [label, seconds_after - seconds_before, passed])
	if full:
		_check(health.current == health.max, "%s: health is full" % label)
	else:
		var want := minf(hp_before + health.max * passed / (KINDL_DAY / 3.0), health.max)
		_check(absf(health.current - want) < 0.5, "%s: health %.1f (wanted %.1f)" % [label, health.current, want])
	_check(not _avatar.busy() == "asleep" and _avatar.get("_control_enabled") == true, "%s: control is back, nothing stuck" % label)
	# Walks again: one way or the other (the last walk may have left it against a wall).
	var before_pos := _avatar.global_position
	var moved := 0.0
	for action: StringName in [&"move_forward", &"move_back", &"move_left", &"move_right"]:
		Input.action_press(action)
		await _seconds(0.4)
		Input.action_release(action)
		moved = maxf(moved, _avatar.global_position.distance_to(before_pos))
		if moved > 0.05:
			break
	_check(moved > 0.05, "%s: the avatar walks again (%.2f m)" % [label, moved])

func _kindl_system() -> SystemRecipe:
	return _scene.get("system")
