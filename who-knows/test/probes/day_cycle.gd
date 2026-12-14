extends "res://test/probes/kerzental.gd"

## Kindl's day, as the owner will see it (the day and night design §6, Checkpoint E): the landing and
## Kerzental at eye height in the morning, at noon, at dusk and at night, each by turning the clock
## with WorldClock.advance to the time that puts the apparent sun about 25 deg up (rising), as high
## as it goes there (up to 60 deg), 3 deg up (falling) and 25 deg down. Run WITHOUT --headless:
##
##   godot --path who-knows --resolution 1280x720 --script res://test/probes/day_cycle.gd \
##     -- <abs out dir> [only=<name,...>]
##
## Each view is <out>/day_<place>_<hour>.png, and prints `view` with the place, the clock's seconds
## and the sun's height there. Then the three seated views (the landing, 1 km up, Kerzental) read
## the frame rate against the floor. Close the game first: the readings share the GPU.

## The landing is seen at eye height from the ground beside its pad; Kerzental from the south end of
## its main street looking up it ("main" in kerzental.gd), the village built and restored.
const PLACES := [&"landing", &"kerzental"]
const HOURS := {
	"morning": {"want": 25.0, "rising": true},
	"noon": {"want": 60.0, "rising": true},
	"dusk": {"want": 3.0, "rising": false},
	"night": {"want": -25.0, "rising": false},
}
const SEAT_AT := 1000.0

var _only_views := PackedStringArray()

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
		if a.begins_with("only="):
			_only_views = a.substr(5).split(",")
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
	for p in system.places():
		if p.id == &"kerzental" and p.body_id == _kindl.id:
			_kz = p
	var places: PlaceField = _scene.get("places")
	places.place_built.connect(_on_built)
	if places.loaded(&"kerzental") != null:
		_on_built(&"kerzental", places.loaded(&"kerzental"))
	var star := _to_star()
	for place: StringName in PLACES:
		var dir := _place_dir(place)
		if dir == Vector3.ZERO:
			print("day     no place %s on Kindl" % place)
			_fails += 1
			continue
		# One bearing for every hour of a place, so the light is all that changes: toward where
		# the sun stands at clock zero.
		var way := _flat_to(dir, star)
		for hour: String in HOURS:
			var view := "day_%s_%s" % [place, hour]
			if not _only_views.is_empty() and not _only_views.has(view):
				continue
			var theta := _angle_for(system, dir, star, float(HOURS[hour]["want"]), bool(HOURS[hour]["rising"]))
			_set_clock(theta)
			if place == &"kerzental":
				var s: Array = TOWN_SPOTS["main"]
				await _stand(view, _at(s[0]), _at(s[1]), s[2], s[3], s[4])
			else:
				await _eye_view(view, dir, way, 10.0, 90.0)
			var clock: WorldClock = _scene.get("world_clock")
			print("view    %s: %s, clock %.0f s of %.0f (%.1f deg), sun %.1f deg up" % [
				view, place, float(clock.seconds.get(KINDL_ID, 0.0)), clock.day_seconds(KINDL_ID), theta,
				_elev(dir, SunClock.turned_dir(system, _kindl))])
	# The three seated readings, at dusk: the landing, 1 km up over it, and Kerzental.
	var land := _place_dir(&"landing")
	_set_clock(_angle_for(system, land, star, 3.0, false))
	var land_way := _flat_to(land, star)
	await _hold_at(land, 0.0, land_way)
	await _seated_look("day_seated_landing", _starter.exterior.global_position + land_way * 1000.0)
	await _hold_at(land, SEAT_AT, land_way)
	await _seconds(1.0)
	await _seated_look("day_seated_1km", _starter.exterior.global_position + land_way * 1000.0)
	var kdir := _at(TOWN_SPOTS["pad"][0])
	_set_clock(_angle_for(system, kdir, star, -25.0, false))
	var k_way := _flat_to(kdir, _at(TOWN_SPOTS["pad"][1]))
	await _hold_at(kdir, 0.0, k_way)
	await _town_stands()
	await _seated_look("day_seated_kerzental_night", _starter.exterior.global_position + k_way * 1000.0)
	_let_go()
	print("        the frame rate, each over %.0f s:" % FPS_SECONDS)
	for line in _readings:
		print("        %s" % line)
	print("day     %s" % ("ALL OK" if _fails == 0 else "%d FAILED" % _fails))
	quit(0 if _fails == 0 else 1)

## Turns Kindl's clock to `deg` and stops it there, so a slow probe does not drift off its light.
func _set_clock(deg: float) -> void:
	var clock: WorldClock = _scene.get("world_clock")
	clock.set_physics_process(false)
	var day := clock.day_seconds(KINDL_ID)
	var want := deg_to_rad(deg) / TAU * day
	var now := fposmod(float(clock.seconds.get(KINDL_ID, 0.0)), day)
	clock.advance(KINDL_ID, fposmod(want - now, day))

## The clock angle, deg, that puts the apparent sun nearest `want` deg over the horizon at `dir`, on
## the rising or falling side of the day (clock time only runs on: rising is where the sun climbs
## as the angle grows). `want` above the highest the place sees gets that highest.
func _angle_for(system: SystemRecipe, dir: Vector3, star: Vector3, want: float, rising: bool) -> float:
	var axis := SunClock.axis(system, _kindl)
	var best := 0.0
	var best_off := INF
	var step := 0.5
	for i in 720:
		var d := i * step
		var here := _elev(dir, star.rotated(axis, deg_to_rad(d)))
		var next := _elev(dir, star.rotated(axis, deg_to_rad(d + step)))
		if (next > here) != rising:
			continue
		var off := absf(here - want)
		if off < best_off:
			best_off = off
			best = d
	return best
