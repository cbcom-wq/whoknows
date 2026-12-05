extends "res://test/probes/desert_render.gd"

# WADIS's land, rendered in the flight scene for Checkpoint 1 of the wadis land
# spec (docs/superpowers/specs/2026-11-19-wadis-land-design.md §11): every
# point comes from the plan (WorldPlan.shapes, .sites), none is hand-picked.
#
#   orbit      WADIS from 3 radii off, from the lit side with the most sea and
#              range in view (orbit_3r)
#   10 km      over the land behind a shore site, looking out over the sea
#              (shore_10km)
#   2 km       over a range's flank (range_2km), and over the dry sea basin
#              (sea_2km); 200 m over the shallows (shallows_200m) and 300 m
#              over the deep water (deep_300m)
#   300 m      along a canyon (canyon_300m)
#   eye 1.6 m  on a canyon floor (canyon_floor_1.6m), at a range's foot
#              (range_foot_1.6m), on a beach looking out (beach_1.6m) and from
#              Wadoo's pad toward the range on its skyline (wadoo_pad_1.6m)
#   flown      the starter at its speed limit near the ground, 60 m over the
#              ground, along a canyon (flight_canyon) and over a range
#              (flight_range), each LAND_FLIGHT_SECONDS
#   the sea    (set `sea`, Checkpoint 3) skimming 30 m over the water toward a
#              shore (sea_skim_30m); a canyon opening onto its beach, seen from
#              the water (canyon_beach); the starter let go over the sea with
#              assist off, resting on the water (hull_on_water); and you on foot
#              wading out to the chest (wade_chest)
#   a butte    (set `butte`, alone: not in `all`; Task 24a, spec §8.6) flown
#              toward from BUTTE_FROM to BUTTE_TO m off at the speed limit,
#              BUTTE_OVER m up, looking at it, a frame every BUTTE_EVERY s saved
#              as land_butte_approach_<nnn>.png; and every frame the height the
#              ground is drawn at, at points on its top, edge and face, so a jump
#              or a slide of the drawn butte is a number (the drawn ease is the
#              timer's, and on a tree with WorldSurface.morph_band the lesser of
#              it and the distance's, as the shader draws it)
#   the haze   (set `haze`, alone: not in `all`; Task 24c, spec §8.6) the haze that
#              thickens as you climb: looking ahead and down from HAZE_HEIGHTS m
#              over the land (haze_land_<h>m), over a range's spine (haze_range_<h>m)
#              and over the sea (haze_sea_<h>m), and Wadoo from 3 km
#              (haze_wadoo_3000m). The starter is held at the same height (120 m
#              behind the camera), since the haze follows the focus, and every view
#              is relit to the sun SUN_UP deg up, so heights compare alike.
#
# Each view is held by the starter 120 m behind the camera with the hull's layer
# culled, the frame rate is read seated there, and the render is the probe's own
# camera. A view is lit by the system's real star: a candidate point is chosen
# in daylight (the sun SUN_MIN deg up or more over it); only when no candidate is
# lit does the probe move the star for that one view, and the PNG's name then
# ends in _relit (the star is put back after). Run WITHOUT --headless:
#
#   godot --path who-knows --resolution 1280x720 \
#     --script res://test/probes/land_render.gd -- <abs out dir> [views|flights|sea|all]
#
# The PNGs are land_<name>.png, and land_sheet.png tiles every view taken, 3
# across at half size, each with its name and the frame rate seated there.

## Daylight: the sun at least this many degrees up over a point.
const SUN_MIN := 12.0
## A relit view: the star moved to stand SUN_UP over the target's horizon,
## SUN_ROUND round from the way back to the camera.
const SUN_UP := 30.0
const SUN_ROUND := 50.0
const FLIGHT_OVER := 60.0
const LAND_FLIGHT_SECONDS := 20.0
## A flight's route is sampled this far apart, m, and its height is the highest
## ground within FLIGHT_WINDOW samples either side, plus the clearance.
const ROUTE_STEP := 20.0
const FLIGHT_WINDOW := 4
const ORBIT_CANDIDATES := 600
const ORBIT_REACH_DEG := 55.0
## The sea views: how far out from the shore the skim starts, m (the horizon
## from 30 m up is under 2 km off on this small world), and how high over the
## water it flies; how far out the hull is let go, m; how long the hull is given to settle on the water,
## s, and the speed (m/s) it counts as at rest under; how deep the water is
## where you wade (the chest: Avatar.WADE_DEEP to Avatar.TREAD_DEPTH), m.
const SKIM_OUT := 1200.0
const HULL_OUT := 4000.0
const SKIM_OVER := 30.0
const FLOAT_SECONDS := 25.0
const AT_REST := 0.3
const CHEST_DEEP := 1.15
## The butte approach: from and to how far off its middle, m; how high over the
## highest ground within FLIGHT_WINDOW samples either side, m; a frame every this
## many seconds of flight; the sun at least this high over it, deg (else the
## highest there is); a drawn height's change within one frame over this many
## metres, the eye moving less than BUTTE_JUMP_FLOWN m, counts as a jump.
const BUTTE_FROM := 4000.0
const BUTTE_TO := 200.0
const BUTTE_OVER := 60.0
const BUTTE_EVERY := 0.25
const BUTTE_SUN := 30.0
const BUTTE_JUMP := 0.5
const BUTTE_JUMP_FLOWN := 3.0
## The haze views: the heights, m, and how far ahead the camera looks, m, plus
## HAZE_AHEAD_PER_M of its height.
const HAZE_HEIGHTS: Array[float] = [30.0, 300.0, 1000.0, 3000.0, 10000.0]
const HAZE_AHEAD := 5000.0
const HAZE_AHEAD_PER_M := 1.5
## The sheet: tiles 3 across, each this many pixels.
const SHEET_COLUMNS := 3
const SHEET_TILE := Vector2i(640, 360)

var _relit_view := false
var _canyon_pick := {}
var _range_pick := {}
## The frame rate seated at each view, by name, and the names in the order taken.
var _fps_by := {}
var _taken: Array[String] = []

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
	var args := OS.get_cmdline_user_args()
	var which := args[1] if args.size() > 1 else "all"
	if not which in ["all", "views", "flights", "sea", "butte", "haze", "haze30", "oases", "mountains", "lab", "labhead"]:
		print("land    no set called %s: views, flights, sea, butte, haze, haze30, oases, mountains, lab or all" % which)
		quit(1)
		return
	print("gpu     %s (%s)" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_vendor()])
	if not await _to_the_planet():
		quit(1)
		return
	_terrain = WorldTerrain.new(_planet.recipe)
	_starter.flight_computer.assist_enabled = true
	await _sit(_starter)
	await _hide_the_card()
	if which in ["all", "views"]:
		await _views()
	if which in ["all", "flights"]:
		await _flights()
	if which in ["all", "sea"]:
		await _sea_views()
	if which == "butte":
		await _butte_approach()
	if which == "oases":
		await _oases()
	if which == "mountains":
		await _mountain_views()
	if which == "lab":
		await _lab_views()
	if which == "labhead":
		await _lab_wall(_terrain.plan.lab_site, true)
	if which == "haze":
		await _haze_views()
	if which == "haze30":
		await _haze_views([300.0, 30.0], true)
	if which == "lab":
		var walk: Array[String] = []
		var rest: Array[String] = []
		for n in _taken:
			(walk if n.begins_with("walk_") else rest).append(n)
		await _contact_sheet(walk, "land_walk_sheet.png")
		await _contact_sheet(rest, "land_lab_sheet.png")
	else:
		await _contact_sheet()
	_let_go()
	print("        the frame rate:")
	for line in _readings:
		print("        %s" % line)
	print("land    %s" % ("ALL OK" if _fails == 0 else "%d FAILED" % _fails))
	quit(0 if _fails == 0 else 1)

# --- helpers ---------------------------------------------------------------------

func _sun_up(d: Vector3) -> float:
	return 90.0 - rad_to_deg(d.angle_to(_to_star()))

func _lit(d: Vector3) -> bool:
	return _sun_up(d) >= SUN_MIN

## Ground height, or the sea's level where there is sea (the water, once drawn).
func _h(d: Vector3) -> float:
	return maxf(_terrain.height_at(d), _terrain.plan.sea_level)

func _pt(d: Vector3, h: float) -> Vector3:
	return _centre() + d * (_planet.radius + h)

func _way(d: Vector3, to: Vector3) -> Vector3:
	var w := to - d
	return (w - d * w.dot(d)).normalized()

## The star moved so the sun stands SUN_UP over `target`'s horizon, SUN_ROUND
## round from the way back to `cam`.
func _relight(target: Vector3, cam: Vector3) -> void:
	var star: SystemBody = (_scene.get("system") as SystemRecipe).star
	var dist := star.point.minus(_planet.point).length()
	var back := _way(target, cam).rotated(target, deg_to_rad(SUN_ROUND))
	var e := deg_to_rad(SUN_UP)
	star.point = _planet.point.plus((target * sin(e) + back * cos(e)).normalized() * dist)
	_moved()

## One view: the ship held `hold` m over the ground 120 m behind `cam`, the
## frame rate seated there, then the probe's camera `eye` m over the radius at
## `cam` looking at `target` at `target_h` m over the radius. `relit` moves the
## star for this view only, and says so in the name.
func _view(shot_name: String, cam: Vector3, eye: float, target: Vector3, target_h: float, hold := 40.0, relit := false) -> void:
	var way := _way(cam, target)
	var star: SystemBody = (_scene.get("system") as SystemRecipe).star
	var star_was := star.point
	if relit:
		_relight(target, cam)
		shot_name += "_relit"
	# The ship is held `hold` m over the water where there is sea, else the ground.
	var behind := _off(cam, -way, 120.0)
	await _hold_at(behind, hold + maxf(_terrain.plan.sea_level - _terrain.height_at(behind), 0.0), way)
	await _seconds(2.0)
	await _ground_built()
	var at := _pt(cam, eye)
	print("view    %s: camera sun %.1f deg up (target %.1f), eye %.1f m over the ground, the target %.0f m off along the ground, %.0f m over the eye%s" % [
		shot_name, _sun_up(cam), _sun_up(target), eye - _terrain.height_at(cam), cam.angle_to(target) * _planet.radius,
		target_h - eye, ", RELIT: no lit candidate" if relit else ""])
	_fps_by[shot_name] = await _reading_for("seated at %s" % shot_name, 3.0)
	await _bare_shot(shot_name, Transform3D(Basis.looking_at(_pt(target, target_h) - at, _up(at)), at))
	if relit:
		star.point = star_was
		_moved()

func _shot(shot_name: String) -> void:
	await _seconds(0.3)
	await _frames(5)
	var image := root.get_viewport().get_texture().get_image()
	var file := "%s/land_%s.png" % [_out, shot_name]
	image.save_png(file)
	print("render  %s" % file)
	_images[shot_name] = image
	if not shot_name in _taken:
		_taken.append(shot_name)

## The unit ground gradient of the shore field: the way down to the water.
func _shore_fall(d: Vector3) -> Vector3:
	var p := _terrain.plan
	var ab := _tangents(d)
	var gx := p.map.at(WorldPlan.S_SHORE, _off(d, ab[0], 1.0)) - p.map.at(WorldPlan.S_SHORE, _off(d, ab[0], -1.0))
	var gy := p.map.at(WorldPlan.S_SHORE, _off(d, ab[1], 1.0)) - p.map.at(WorldPlan.S_SHORE, _off(d, ab[1], -1.0))
	return -(ab[0] * gx + ab[1] * gy).normalized()

func _sites(kind: PlanSite.Kind) -> Array[PlanSite]:
	var out: Array[PlanSite] = []
	for s in _terrain.plan.sites:
		if s.kind == kind:
			out.append(s)
	return out

# --- the views -------------------------------------------------------------------

func _views() -> void:
	await _orbit()
	await _shore_views()
	await _range_views()
	await _canyon_views()
	await _wadoo_view()

## From 3 radii off, the lit vantage that shows the most sea, range and canyon
## within ORBIT_REACH_DEG of the point under it.
func _orbit() -> void:
	var p := _terrain.plan
	var star := _to_star()
	var marks := PackedVector3Array()
	for s in _sites(PlanSite.Kind.SHORE):
		marks.append(s.dir)
	for rg: Dictionary in p.shapes.ranges:
		for q: Vector3 in rg.spine:
			marks.append(q)
	for c: Dictionary in p.shapes.canyons:
		for q: Vector3 in c.path:
			marks.append(q)
	var best := star
	var best_score := -1.0
	for k in ORBIT_CANDIDATES:
		var y := 1.0 - 2.0 * (k + 0.5) / ORBIT_CANDIDATES
		var a := PI * (1.0 + sqrt(5.0)) * (k + 0.5)
		var v := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
		if v.dot(star) < 0.5:
			continue
		var score := 0.0
		for q in marks:
			if v.angle_to(q) < deg_to_rad(ORBIT_REACH_DEG):
				score += 1.0
		for j in 40:
			var w := v.rotated(_tangents(v)[0], deg_to_rad(ORBIT_REACH_DEG) * (j % 8) / 8.0).rotated(v, TAU * j / 40.0)
			if p.land_at(w) == WorldPlan.Land.SEA:
				score += 20.0
		score += 50.0 * v.dot(star)
		if score > best_score:
			best_score = score
			best = v
	var r := _planet.radius
	print("orbit   %.0f radii off, over the lit point %.1f deg from the star (sun %.0f deg up), score %.0f" % [
		ORBIT_RADII, rad_to_deg(best.angle_to(star)), _sun_up(best), best_score])
	await _hold_at(best, r * ORBIT_RADII - r, _tangents(best)[1])
	_fps_by["orbit_3r"] = await _reading_for("seated, WADIS from 3 radii off", 3.0)
	var at := _centre() + best * (r * ORBIT_RADII)
	await _bare_shot("orbit_3r", Transform3D(Basis.looking_at(_centre() - at, _tangents(best)[1]), at))

## 10 km over the land behind a lit shore site, looking out to sea; 2 km out
## over the dry basin, looking across it; at eye height on the beach.
func _shore_views() -> void:
	var shore := _shore_pick()
	var pick: PlanSite = shore[0]
	var relit: bool = shore[1]
	if pick == null:
		_check(false, "a shore site with sea beyond it")
		return
	var d := pick.dir
	var fall := _shore_fall(d)
	print("shore   site at %.1f deg off the star, sun %.1f deg up there%s" % [rad_to_deg(d.angle_to(_to_star())), _sun_up(d), ", relit" if relit else ""])
	var back := _off(d, -fall, 12000.0)
	var out := _off(d, fall, 4000.0)
	await _view("shore_10km", back, _h(back) + 10000.0, out, _h(out), 40.0, relit)
	# 2 km over the basin, 6 km out, looking on across it.
	var mid := _off(d, fall, 6000.0)
	var far := _off(d, fall, 16000.0)
	await _view("sea_2km", mid, _h(mid) + 2000.0, far, _terrain.height_at(far), 40.0, relit)
	# The water close up (the sea, Task 21): 200 m over the shallows looking back at
	# the shore, and 300 m over open water looking out over its depth.
	var shallows := _off(d, fall, 1500.0)
	await _view("shallows_200m", shallows, _terrain.plan.sea_level + 200.0, d, _h(d), 50.0, relit)
	var deep := _off(d, fall, 7000.0)
	var deep_far := _off(d, fall, 9000.0)
	await _view("deep_300m", deep, _terrain.plan.sea_level + 300.0, deep_far, _terrain.plan.sea_level - 20.0, 50.0, relit)
	# On the beach, eye height, looking out.
	var stand := _off(d, fall, 80.0)
	var seaward := _off(d, fall, 3000.0)
	await _view("beach_1.6m", stand, _terrain.height_at(stand) + EYE, seaward, _terrain.height_at(seaward) + 40.0, 30.0, relit)

## The shore site every shore view is taken at, and whether it needs the star
## moved: the first with the sun up over it and over the land 12 km behind and
## the sea 8 km out, else the first with sea beyond it (relit).
func _shore_pick() -> Array:
	var p := _terrain.plan
	for s in _sites(PlanSite.Kind.SHORE):
		var fall := _shore_fall(s.dir)
		if _lit(s.dir) and _lit(_off(s.dir, fall, 8000.0)) and _lit(_off(s.dir, -fall, 12000.0)) and p.land_at(_off(s.dir, fall, 4000.0)) == WorldPlan.Land.SEA:
			return [s, false]
	for s in _sites(PlanSite.Kind.SHORE):
		if p.land_at(_off(s.dir, _shore_fall(s.dir), 4000.0)) == WorldPlan.Land.SEA:
			return [s, true]
	return [null, true]

## A range: from 2 km over its flank, and at eye height at its foot.
func _range_views() -> void:
	var p := _terrain.plan
	var best := []
	var best_score := -INF
	var fallback := []
	var fallback_score := -INF
	for k in p.shapes.ranges.size():
		var rg: Dictionary = p.shapes.ranges[k]
		var spine: PackedVector3Array = rg.spine
		var hts: PackedFloat32Array = rg.height
		for i in range(2, spine.size() - 2, 2):
			var s := spine[i]
			var along := _way(spine[i - 1], spine[i + 1])
			var side := s.cross(along).normalized()
			for sg: float in [1.0, -1.0]:
				var w := side * sg
				var m := 0.0
				var foot := Vector3.ZERO
				while m < float(rg.half_width) * 2.0 + 5000.0:
					var q := _off(s, w, m)
					if p.map.at(WorldPlan.S_MOUNTAIN, q) <= 0.0:
						foot = q
						break
					m += 100.0
				if foot == Vector3.ZERO:
					continue
				var stand := _off(foot, w, 120.0)
				var c := _off(foot, w, 2500.0)
				var sl := p.land_at(stand)
				if sl != WorldPlan.Land.PLAINS and sl != WorldPlan.Land.DUNES:
					continue
				var all_lit := _lit(s) and _lit(stand) and _lit(c)
				var into := (-w).dot(_sun_way_at(c))
				var score := float(hts[i]) - 1500.0 * maxf(into, 0.0)
				var cand := [k, i, s, foot, c, stand, w, m]
				if all_lit and score > best_score:
					best_score = score
					best = cand
				if score > fallback_score:
					fallback_score = score
					fallback = cand
	var relit := best.is_empty()
	if relit:
		best = fallback
	if best.is_empty():
		_check(false, "a range with plains at its foot")
		return
	_range_pick = {"spine": best[2], "w": best[6], "foot": best[3]}
	var s: Vector3 = best[2]
	var foot: Vector3 = best[3]
	var stand: Vector3 = best[5]
	var w: Vector3 = best[6]
	print("range   %d, spine point %d: the spine %.0f m over the radius, foot %.0f m out, sun %.1f deg up%s" % [
		best[0], best[1], _terrain.height_at(s), float(best[7]), _sun_up(s), ", relit" if relit else ""])
	var cam := _off(s, w, float(best[7]) + 3000.0)
	await _view("range_2km", cam, _h(cam) + 2000.0, s, _terrain.height_at(s) * 0.6, 40.0, relit)
	await _view("range_foot_1.6m", stand, _terrain.height_at(stand) + EYE, s, _terrain.height_at(s), 30.0, relit)

func _sun_way_at(d: Vector3) -> Vector3:
	var t := _to_star()
	return (t - d * t.dot(d)).normalized()

## A canyon: 300 m over its floor looking along it, and at eye height on the
## floor. The canyon whose longest stretch is in daylight, at its middle.
func _canyon_views() -> void:
	var p := _terrain.plan
	var best := []
	var deepest := -1.0
	for n in p.shapes.canyons.size():
		var c: Dictionary = p.shapes.canyons[n]
		var path: PackedVector3Array = c.path
		for i in range(6, path.size() - 8):
			# The deepest lit stretch: the walls highest over the floor.
			if float(c.rim[i]) > deepest and _lit(path[i - 6]) and _lit(path[i]) and _lit(path[i + 6]):
				deepest = float(c.rim[i])
				best = [n, i, 0]
	var relit := best.is_empty()
	if relit:
		var longest := -1
		for n in p.shapes.canyons.size():
			var size := (p.shapes.canyons[n].path as PackedVector3Array).size()
			if size > longest:
				longest = size
				best = [n, size / 2, 0]
	var c: Dictionary = p.shapes.canyons[best[0]]
	var path: PackedVector3Array = c.path
	var i: int = clampi(best[1], 6, path.size() - 8)
	var floor_h: float = c.floor[i]
	print("canyon  %d of %d points at point %d: floor %.0f m, half floor %.0f m, rim %.0f m over it, mouth %s, sun %.1f deg up%s" % [
		best[0], path.size(), i, floor_h, float(c.half_floor[i]), float(c.rim[i]), c.get("mouth", &""), _sun_up(path[i]),
		", relit" if relit else ""])
	_canyon_pick = {"n": best[0], "i": i}
	var ahead: Vector3 = path[i + 6]
	await _view("canyon_300m", path[i], _h(path[i]) + 300.0, ahead, float(c.floor[i + 6]), 40.0, relit)
	await _view("canyon_floor_1.6m", path[i], floor_h + EYE, ahead, float(c.floor[i + 6]) + 40.0, 40.0, relit)

## Wadoo's middle, from the plan's one KEPT site.
func _wadoo_dir() -> Vector3:
	return _sites(PlanSite.Kind.KEPT)[0].dir

## Wadoo's pad is its own: places/oasis.json's "pad" "at", metres east and north
## of the place.
func _wadoo_pad() -> Vector3:
	var oasis := _wadoo_dir()
	var frame := SystemDesign.frame_at(oasis, 0.0)
	var at: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/places/oasis.json"))["pad"]["at"]
	return _off(_off(oasis, frame.x, float(at[0])), -frame.z, float(at[1]))

## From Wadoo's pad at eye height, toward the nearest range's spine (the one on
## its skyline).
func _wadoo_view() -> void:
	var p := _terrain.plan
	var oasis := _wadoo_dir()
	var pad := _wadoo_pad()
	var spine := Vector3.ZERO
	var near := INF
	for rg: Dictionary in p.shapes.ranges:
		for q: Vector3 in rg.spine:
			var m := oasis.angle_to(q) * _planet.radius
			if m < near:
				near = m
				spine = q
	var relit := not (_lit(pad) and _lit(spine))
	print("wadoo   pad %.0f m off the oasis's middle (inside the kept disc: weight %.2f), nearest range spine %.1f km off, sun %.1f deg up at the pad%s" % [
		pad.angle_to(oasis) * _planet.radius, p.keep_weight(pad), near / 1000.0, _sun_up(pad), ", relit" if relit else ""])
	await _view("wadoo_pad_1.6m", pad, _terrain.height_at(pad) + EYE, spine, _terrain.height_at(spine) * 0.5, 30.0, relit)

# --- the mountain country --------------------------------------------------------

## Checkpoint 1 of the smaller WADIS spec: Wadoo's mountain from its pad and the
## dunes the other way; a group's valley from 2 km up and its floor at eye height;
## a pass looked through; a flank's spurs from the side; WADIS from 3 radii; and
## Wadoo from 8 km up. Every spot comes from the plan. Where no candidate is lit
## the view is relit (and its name says so).
func _mountain_views() -> void:
	var p := _terrain.plan
	var oasis := _wadoo_dir()
	var pad := _wadoo_pad()
	var rg: Dictionary = p.shapes.ranges[p.mountain_range]
	var spine: PackedVector3Array = rg.spine
	var peak := spine[0]
	var near := INF
	for q in spine:
		var m := oasis.angle_to(q) * _planet.radius
		if m < near:
			near = m
			peak = q
	var mt_h := _terrain.height_at(peak)
	var relit := not (_lit(pad) and _lit(peak))
	print("mount   Wadoo's range %d: nearest spine point %.1f km off, %.0f m over the radius, %.1f deg from the pad, sun %.1f deg up at the pad%s" % [
		p.mountain_range, near / 1000.0, mt_h, rad_to_deg(pad.angle_to(peak)), _sun_up(pad), ", relit" if relit else ""])
	await _view("wadoo_pad_mountain_1.6m", pad, _terrain.height_at(pad) + EYE, peak, mt_h * 0.5, 30.0, relit)
	# The other way: due away from the mountain, 3 km out over the dunes.
	var away := -_way(pad, peak)
	var dunes := _off(pad, away, 3000.0)
	await _view("wadoo_pad_dunes_1.6m", pad, _terrain.height_at(pad) + EYE, dunes, _terrain.height_at(dunes) + 40.0, 30.0, relit)
	# A group's valley: the first range drawn beside another, with the lit stretch of
	# the valley between them, else the first (relit).
	var pick := _valley_pick()
	if pick.is_empty():
		_check(false, "a group with a valley between two ranges")
	else:
		var mid: Vector3 = pick["mid"]
		var along: Vector3 = pick["along"]
		var vrelit: bool = pick["relit"]
		print("valley  group %d, range %d beside %d: the valley %.0f m wide at its pick, ground %.0f m over the radius, sun %.1f deg up%s" % [
			pick["group"], pick["range"], pick["beside"], pick["width"], _terrain.height_at(mid), _sun_up(mid), ", relit" if vrelit else ""])
		var cam := _off(mid, -along, 4000.0)
		var to := _off(mid, along, 4000.0)
		await _view("group_2km", cam, _h(cam) + 2000.0, to, _terrain.height_at(to), 40.0, vrelit)
		await _view("valley_floor_1.6m", mid, _terrain.height_at(mid) + EYE, to, _terrain.height_at(to) + 200.0, 30.0, vrelit)
	await _pass_view()
	await _spur_view()
	await _orbit()
	var lo := _off(oasis, Vector3.ZERO, 0.0)
	await _view("wadoo_low_orbit", lo, _terrain.height_at(lo) + 8000.0, peak, mt_h * 0.5, 8000.0, relit)

## The valley between a range and the range of its group it was drawn beside: for
## each such range, spine points every few, the valley's middle being the midpoint
## of the spine point and the nearest point of the other spine. Returns {} if no
## range has a neighbour; else the first lit pick (relit false), else the first.
func _valley_pick() -> Dictionary:
	var p := _terrain.plan
	var first := {}
	for n in p.shapes.ranges.size():
		var rg: Dictionary = p.shapes.ranges[n]
		var b: int = rg.beside
		if b < 0:
			continue
		var spine: PackedVector3Array = rg.spine
		var other: PackedVector3Array = p.shapes.ranges[b].spine
		for i in range(2, spine.size() - 2, 3):
			var s := spine[i]
			var q := other[0]
			for o in other:
				if o.angle_to(s) < q.angle_to(s):
					q = o
			var mid := (s + q).normalized()
			var along := _way(spine[i - 1], spine[i + 1])
			var cand := {"range": n, "beside": b, "group": rg.group, "mid": mid, "along": along,
				"width": s.angle_to(q) * _planet.radius, "relit": true}
			if first.is_empty():
				first = cand
			if _lit(mid) and _lit(_off(mid, -along, 4000.0)) and _lit(_off(mid, along, 4000.0)):
				cand["relit"] = false
				return cand
	return first

## A pass looked through: 2 km over the ground 4 km to one side of the first pass
## found with daylight on it, looking at the pass's low across the range.
func _pass_view() -> void:
	var p := _terrain.plan
	var first := []
	for n in p.shapes.ranges.size():
		var rg: Dictionary = p.shapes.ranges[n]
		var spine: PackedVector3Array = rg.spine
		for i: int in rg.passes:
			if i < 1 or i >= spine.size() - 1:
				continue
			var s := spine[i]
			var side := s.cross(_way(spine[i - 1], spine[i + 1])).normalized()
			var side_t := (side - s * side.dot(s)).normalized()
			for sg: float in [1.0, -1.0]:
				var w := side_t * sg
				var cam := _off(s, -w, 4000.0)
				var cand := [n, i, s, cam, w]
				if first.is_empty():
					first = cand
				if _lit(s) and _lit(cam):
					first = cand
					first.append(false)
					break
			if first.size() > 5:
				break
		if first.size() > 5:
			break
	if first.is_empty():
		_check(false, "a range with a pass")
		return
	var relit := first.size() < 6
	var s: Vector3 = first[2]
	var cam: Vector3 = first[3]
	print("pass    range %d, spine point %d: the low %.0f m over the radius (the spine %.0f m), sun %.1f deg up%s" % [
		first[0], first[1], _terrain.height_at(s), float(p.shapes.ranges[first[0]].height[first[1]]), _sun_up(s), ", relit" if relit else ""])
	await _view("pass_2km", cam, _h(cam) + 2000.0, s, _terrain.height_at(s), 40.0, relit)

## A flank's spurs from the side: the spur of the plan with the most reach that has
## daylight on it, seen from 5 km back along its range and 1.5 km out from its
## flank, 2 km over the ground, looking at its middle.
func _spur_view() -> void:
	var p := _terrain.plan
	var best := {}
	var best_score := -INF
	for sp: Dictionary in p.shapes.spurs:
		var path: PackedVector3Array = sp.path
		var mid := path[path.size() / 2]
		var rg: Dictionary = p.shapes.ranges[sp["range"]]
		var spine: PackedVector3Array = rg.spine
		var k: int = clampi(sp["from"], 1, spine.size() - 2)
		var along := _way(spine[k - 1], spine[k + 1])
		var cam := _off(_off(mid, -along, 5000.0), _way(mid, path[path.size() - 1]), 1500.0)
		var lit := _lit(mid) and _lit(cam)
		var score := float(sp["reach"]) + (100000.0 if lit else 0.0)
		if score > best_score:
			best_score = score
			best = {"mid": mid, "cam": cam, "lit": lit, "sp": sp}
	if best.is_empty():
		_check(false, "a spur in the plan")
		return
	var mid: Vector3 = best["mid"]
	var cam: Vector3 = best["cam"]
	var relit: bool = not best["lit"]
	var sp: Dictionary = best["sp"]
	print("spur    of range %d, side %d, %d path points, reach %.0f m, crest %.0f m over the open ground, sun %.1f deg up%s" % [
		sp["range"], sp["side"], (sp["path"] as PackedVector3Array).size(), float(sp["reach"]),
		float((sp["height"] as PackedFloat32Array)[0]), _sun_up(mid), ", relit" if relit else ""])
	await _view("spurs_2km", cam, _h(cam) + 2000.0, mid, _terrain.height_at(mid), 40.0, relit)

# --- the lab's canyon (Checkpoint 2 of the smaller WADIS spec) --------------------

## The walk's still every this many metres along it.
const WALK_STILL_EVERY := 500.0
## Each walk still looks at the walk's point this far ahead of it, m.
const WALK_LOOK_AHEAD := 250.0
## The walk's pace, m/s.
const WALK_PACE := 4.0
## The lab views stand this far out from the wall (the open floor's way), m, for the
## view from above, and that high over the ground.
const LAB_BACK := 450.0
const LAB_UP := 300.0

## The walk from Wadoo's kept disc's edge, on the bearing to the lab site's open
## floor, to it (PlanReach.walk), a still every WALK_STILL_EVERY m facing along it; the
## lab's wall from the open floor beside it and the canyon from LAB_UP m over it; and
## the near oasis from 300 m and on foot. Every spot comes from the plan; a view with no
## daylight on it is relit (and says so in its name).
func _lab_views() -> void:
	var p := _terrain.plan
	var site := p.lab_site
	if site == null or p.lab_canyon < 0:
		_check(false, "lab: the plan has a lab site")
		return
	print("gives   %d: %s" % [p.gives.size(), " | ".join(p.gives)])
	var wadoo := _wadoo_dir()
	var keep: Dictionary = _planet.recipe.keeps[0]
	var way := _way(wadoo, site.sky_centre)
	var edge := (wadoo * cos(keep.radius / _planet.radius) + way * sin(keep.radius / _planet.radius)).normalized()
	var route := PlanReach.walk(_terrain, edge, site.sky_centre)
	_check(route.size() > 1, "lab: a walk from the kept disc's edge to the lab site")
	if route.size() > 1:
		await _walk_stills(route, edge, site)
	await _lab_wall(site)
	await _near_oasis_views()

func _walk_stills(route: PackedVector3Array, edge: Vector3, site: PlanSite) -> void:
	var at := PackedFloat32Array()
	var run := 0.0
	at.append(0.0)
	for k in range(1, route.size()):
		run += route[k - 1].angle_to(route[k]) * _planet.radius
		at.append(run)
	var straight := edge.angle_to(site.sky_centre) * _planet.radius
	print("walk    from the disc's edge to the lab site: %.0f m for %.0f m straight (%.2f times), %.1f minutes at %.0f m/s, %d points; the site %.0f m from Wadoo's middle" % [
		run, straight, run / straight, run / WALK_PACE / 60.0, WALK_PACE, route.size(), _wadoo_dir().angle_to(site.sky_centre) * _planet.radius])
	# The point `m` metres along the walk, and the heading there (to the point LOOK_AHEAD on).
	var stills: Array = []
	var m := 0.0
	while m <= run:
		stills.append(m)
		m += WALK_STILL_EVERY
	var relit := false
	for want: float in stills:
		var here := _along_walk(route, at, want)
		relit = relit or not (_lit(here) and _lit(_along_walk(route, at, minf(want + WALK_LOOK_AHEAD, run))))
	for want: float in stills:
		var here := _along_walk(route, at, want)
		var ahead := _along_walk(route, at, minf(want + WALK_LOOK_AHEAD, run))
		if want + WALK_LOOK_AHEAD > run:
			ahead = _off(here, _way(_along_walk(route, at, maxf(run - WALK_LOOK_AHEAD, 0.0)), site.sky_centre), WALK_LOOK_AHEAD)
		await _view("walk_%dm_1.6m" % int(want), here, _terrain.height_at(here) + EYE, ahead, _terrain.height_at(ahead) + EYE, 30.0, relit)

## The route's point `m` metres along it, `at` being the metres at each point.
func _along_walk(route: PackedVector3Array, at: PackedFloat32Array, m: float) -> Vector3:
	for k in range(1, route.size()):
		if at[k] >= m:
			var t := inverse_lerp(at[k - 1], at[k], m)
			return route[k - 1].slerp(route[k], clampf(t, 0.0, 1.0))
	return route[-1]

## The lab's wall from the open floor beside it at eye height, and the canyon from
## LAB_UP m over the floor out from it, looking at the wall's middle.
func _lab_wall(site: PlanSite, head_only := false) -> void:
	var wall := site.dir
	var floor_c := site.sky_centre
	var out := _way(wall, floor_c)
	var far := _off(wall, out, LAB_BACK)
	var top := _terrain.height_at(wall) + site.wall_height * 0.5
	var relit := not (_lit(wall) and _lit(floor_c) and _lit(far))
	print("lab     site: wall %.0f m long, %.1f m high over the floor, floor %.0f m over the radius, open floor %.0f m from the wall's middle, sun %.1f deg up%s" % [
		site.wall_from.angle_to(site.wall_to) * _planet.radius, site.wall_height, _terrain.height_at(wall),
		wall.angle_to(floor_c) * _planet.radius, _sun_up(wall), ", relit" if relit else ""])
	# The ground along the facing, from the eye out to 120 m: the plan's heights and the drawn ones.
	var line := "lab     ground facing the wall, m out: "
	for m in [0, 20, 35, 50, 70, 90, 120]:
		var d := _off(floor_c, _way(floor_c, wall), float(m))
		line += " %d: plan %.0f drawn %.0f;" % [m, _terrain.height_at(d), _surface.terrain.height_at(d)]
	print(line)
	# The wall is a climb, not a face: aim at where it tops out (the first ground 0.9 of its
	# height over the floor, stepping on from its foot), not at its foot's mid-height.
	var crest := wall
	for m in range(0, 400, 5):
		crest = _off(wall, -out, float(m))
		if _terrain.height_at(crest) >= _terrain.height_at(wall) + 0.9 * site.wall_height:
			break
	await _view("lab_head_1.6m", floor_c, _terrain.height_at(floor_c) + EYE, crest, _terrain.height_at(crest), 30.0, relit)
	if head_only:
		var fwd := -_cam.global_basis.z
		var up := _up(_cam.global_position)
		print("lab     lab_head camera: pitch %.1f deg, the crest %.0f m off, %.2f of its facing along the wall's way, eye %.2f m over the ground" % [
			rad_to_deg(asin(fwd.dot(up))), crest.angle_to(floor_c) * _planet.radius, fwd.dot(_way(floor_c, wall)) / maxf((fwd - up * fwd.dot(up)).length(), 0.001),
			_gravity.altitude_at(_cam.global_position)])
		return
	await _view("lab_300m", far, _h(far) + LAB_UP, wall, top, 40.0, relit)

## The near oasis (wild oasis 0): from 300 m, then on foot at the pool's edge.
func _near_oasis_views() -> void:
	var p := _terrain.plan
	if p.wild.is_empty():
		_check(false, "lab: a near oasis in the plan")
		return
	var id := StringName("wild_%s_0" % _planet.id)
	var g := _world_place(id)
	if g == null:
		_check(false, "lab: the near oasis place %s" % id)
		return
	var o: Dictionary = p.wild[0]
	var c := g.dir()
	var back := _sun_way_at(c).rotated(c, deg_to_rad(SUN_ROUND))
	var cam := _off(c, back, OASES_NEAR_UP * 2.0)
	var relit := not (_lit(c) and _lit(cam))
	var pool: TerrainStamp = null
	for s: TerrainStamp in o.stamps:
		if s.kind == TerrainStamp.Kind.BASIN:
			pool = s
	print("near    the near oasis %s: %.0f m from Wadoo, pool %.1f m, %d palms, sun %.1f deg up%s" % [
		id, c.angle_to(_wadoo_dir()) * _planet.radius, pool.radius if pool != null else -1.0,
		(o.layout.palms as Array).size(), _sun_up(c), ", RELIT" if relit else ""])
	await _hold_at(_off(c, -back, SEAT_BACK), SEAT_OVER, back)
	await _place_ready(id)
	await _view("near_oasis_300m", cam, _h(cam) + OASES_NEAR_UP, c, _terrain.height_at(c), 40.0, relit)
	var restore := _star_for(relit, c, _off(c, back, 100.0))
	var palms: Array = o.layout.palms
	var pm := Vector2.ZERO
	for q: Array in palms:
		pm += Vector2(q[0], q[1])
	var away := -pm.normalized() if pm.length() > 1.0 else Vector2.RIGHT
	var rim := pool.flat_radius(g.local_dir(away.x, away.y, _terrain.radius)) if pool != null else 6.0
	await _afoot_view("near_oasis_1.6m" + _relit_tag(relit), g, away * (rim + 2.5), -away, 0.0, "at the near oasis's pool, looking across the water")
	restore.call()

# --- the haze --------------------------------------------------------------------

## From each of HAZE_HEIGHTS over the land behind a shore, over a range's spine
## and over the sea, looking ahead and down; and Wadoo from 3 km. The ship is held
## at the camera's height, so the air's mood is the one at that height.
func _haze_views(heights: Array[float] = HAZE_HEIGHTS, only_low := false) -> void:
	var shore := _shore_pick()
	var pick: PlanSite = shore[0]
	if pick == null:
		_check(false, "haze: a shore site with sea beyond it")
		return
	var d := pick.dir
	var fall := _shore_fall(d)
	var sea := _terrain.plan.sea_level
	var land := _off(d, -fall, 12000.0)
	var spot := _haze_range_spot()
	print("haze    land %.1f deg sun up, range %.1f, sea %.1f" % [_sun_up(land), _sun_up(spot[0]), _sun_up(_off(d, fall, 6000.0))])
	for h in heights:
		var ahead := HAZE_AHEAD + HAZE_AHEAD_PER_M * h
		var tag := "%dm" % int(h)
		var to := _off(land, -fall, ahead)
		await _view("haze_land_" + tag, land, _terrain.height_at(land) + h, to, _terrain.height_at(to), h, true)
		var at: Vector3 = spot[0]
		var along: Vector3 = spot[1]
		var far := _off(at, along, ahead)
		await _view("haze_range_" + tag, at, _terrain.height_at(at) + h, far, _terrain.height_at(far), h, true)
		var out := _off(d, fall, 6000.0)
		var over := _off(out, fall, ahead)
		await _view("haze_sea_" + tag, out, sea + h, over, _h(over), h, true)
	if only_low:
		return
	var oasis := _wadoo_dir()
	var east := SystemDesign.frame_at(oasis, 0.0).x
	var off := _off(oasis, east, 3000.0)
	await _view("haze_wadoo_3000m", off, _terrain.height_at(off) + 3000.0, oasis, _terrain.height_at(oasis), 3000.0, true)

## A point on the spine of the tallest range, and the way along it.
func _haze_range_spot() -> Array:
	var best := -INF
	var out := [Vector3.UP, Vector3.RIGHT]
	for rg: Dictionary in _terrain.plan.shapes.ranges:
		var spine: PackedVector3Array = rg.spine
		var hts: PackedFloat32Array = rg.height
		for i in range(2, spine.size() - 2):
			if hts[i] > best:
				best = hts[i]
				out = [spine[i], _way(spine[i - 1], spine[i + 1])]
	return out

# --- flown at the limit ----------------------------------------------------------

func _flights() -> void:
	var p := _terrain.plan
	if _canyon_pick.is_empty():
		_canyon_pick = {"n": 0, "i": 6}
	var c: Dictionary = p.shapes.canyons[_canyon_pick.n]
	await _fly_route("flight_canyon", c.path, maxi(int(_canyon_pick.i) - 10, 0), FLIGHT_WINDOW)
	if _range_pick.is_empty():
		var rg: Dictionary = p.shapes.ranges[0]
		_range_pick = {"spine": rg.spine[rg.spine.size() / 2], "w": _way(rg.spine[2], rg.spine[4]).cross(rg.spine[2]), "foot": rg.spine[2]}
	# Across the range: a great circle through the spine point, along the way
	# the foot lies from it, from 12 km before to 12 km past.
	var s: Vector3 = _range_pick.spine
	var w: Vector3 = _range_pick.w
	var route := PackedVector3Array()
	var length := 25000.0
	for k in int(length / 500.0) + 1:
		route.append(_off(s, w, 12500.0 - k * 500.0))
	await _fly_route("flight_range", route, 0, 12)

## The route flown by carrying the frozen hull along it each physics tick at the
## speed limit where it is (FlightComputer.speed_limit_now), FLIGHT_OVER m over
## the highest ground within `window` samples either side, LAND_FLIGHT_SECONDS;
## the frame rate over the flight, and a render at the end. A route's points
## are directions; it is walked along the ground between them.
func _fly_route(shot_name: String, points: PackedVector3Array, from: int, window: int, clearance := FLIGHT_OVER) -> void:
	var step := ROUTE_STEP
	var dirs := PackedVector3Array()
	var total := 0.0
	for i in range(from, points.size() - 1):
		var a := points[i]
		var b := points[i + 1]
		var m := a.angle_to(b) * _planet.radius
		var n := maxi(1, int(m / step))
		for k in n:
			dirs.append(a.slerp(b, float(k) / n))
		total += m
	dirs.append(points[-1])
	var ground := PackedFloat32Array()
	for q in dirs:
		ground.append(_terrain.height_at(q))
	var height := PackedFloat32Array()
	var win := maxi(window, 1)
	for i in dirs.size():
		var hi := -INF
		for j in range(maxi(i - win, 0), mini(i + win, dirs.size() - 1) + 1):
			hi = maxf(hi, ground[j])
		height.append(hi)
	var computer := _starter.flight_computer
	await _hold_at(dirs[0], height[0] + clearance - ground[0], _way(dirs[0], dirs[1]))
	await _seconds(1.0)
	var limit := computer.speed_limit_now()
	var cap := FlightComputer.CRUISE_LIMIT_MPS
	print("flight  %s: %.0f m of route (%.0f m of ground flown at most), the speed limit %.1f m/s %.0f m over the ground (cruise %.0f, plus 1/%.0f per m), %.0f m over the highest ground within %d samples" % [
		shot_name, total, limit * LAND_FLIGHT_SECONDS, limit, clearance, cap, 1.0 / FlightComputer.LIMIT_PER_M, clearance, win])
	var flown := [0.0, INF, -INF]
	var fly := func() -> void:
		flown[0] = float(flown[0]) + limit / Engine.physics_ticks_per_second
		var f := float(flown[0]) / step
		var i := mini(int(f), dirs.size() - 2)
		var t := clampf(f - i, 0.0, 1.0)
		var dir := dirs[i].slerp(dirs[i + 1], t)
		var nose := _way(dir, dirs[mini(i + 2, dirs.size() - 1)])
		var h := lerpf(height[i], height[i + 1], t) + clearance
		_starter.exterior.global_transform = Transform3D(_level(dir, nose),
			_centre() + dir * (_planet.radius + h + _starter.stance_depth()))
		var over := _alt(_starter)
		flown[1] = minf(float(flown[1]), over)
		flown[2] = maxf(float(flown[2]), over)
	physics_frame.connect(fly)
	var shifts := _universe.shifts
	var fps := await _fps(LAND_FLIGHT_SECONDS)
	var line := "fps     %.0f seated flown %s at %.0f m/s for %.0f s (%.0f m flown, %.0f to %.0f m over the ground under the keel, the origin shifted %d times) %s" % [
		fps, shot_name, limit, LAND_FLIGHT_SECONDS, float(flown[0]), float(flown[1]), float(flown[2]), _universe.shifts - shifts, _ms()]
	print(line)
	_readings.append(line)
	_fps_by[shot_name] = fps
	_check(fps >= FPS_FLOOR, "fps %.0f flown %s (at least %.0f)" % [fps, shot_name, FPS_FLOOR])
	await _shot(shot_name)
	physics_frame.disconnect(fly)

# --- the sea ---------------------------------------------------------------------

## The star moved for the one view that needs it, and the way to put it back.
func _star_for(relit: bool, target: Vector3, cam: Vector3) -> Callable:
	var star: SystemBody = (_scene.get("system") as SystemRecipe).star
	var was := star.point
	if relit:
		_relight(target, cam)
	return func() -> void:
		star.point = was
		_moved()

## The sea close up (Checkpoint 3): skimming, a canyon's mouth, a hull on the
## water and you wading, all at the shore site the other shore views use.
func _sea_views() -> void:
	var shore := _shore_pick()
	var pick: PlanSite = shore[0]
	var relit: bool = shore[1]
	if pick == null:
		_check(false, "sea: a shore site with sea beyond it")
		return
	var d := pick.dir
	var fall := _shore_fall(d)
	var sea := _terrain.plan.sea_level
	# Skimming: SKIM_OVER m over the water, SKIM_OUT m off the shore, looking in.
	var out := _off(d, fall, SKIM_OUT)
	print("skim    %.0f m over the sea %.0f m off the shore, the water %.0f m deep there" % [
		SKIM_OVER, SKIM_OUT, sea - _terrain.height_at(out)])
	await _view("sea_skim_30m", out, sea + SKIM_OVER, d, _h(d) + 150.0, SKIM_OVER, relit)
	await _canyon_beach()
	await _hull_on_water(_off(d, fall, HULL_OUT), fall, relit)
	await _wade(d, fall, relit)

## A canyon whose mouth is the beach (the plan's "mouth" &"beach"), from the
## water off it, looking up it. The one whose walls are highest over its floor
## near the mouth, in daylight if any is.
func _canyon_beach() -> void:
	var p := _terrain.plan
	var best := -1
	var best_score := -INF
	var lit := false
	for n in p.shapes.canyons.size():
		var c: Dictionary = p.shapes.canyons[n]
		if c.get("mouth", &"") != &"beach":
			continue
		var path: PackedVector3Array = c.path
		var end := path[path.size() - 1]
		var day := _lit(end) and _lit(_off(end, _shore_fall(end), 400.0))
		var score := float(c.rim[path.size() - 8]) + (10000.0 if day else 0.0)
		if score > best_score:
			best_score = score
			best = n
			lit = day
	if best < 0:
		_check(false, "canyon_beach: a canyon whose mouth is a beach")
		return
	var c: Dictionary = p.shapes.canyons[best]
	var path: PackedVector3Array = c.path
	var end := path[path.size() - 1]
	var fall := _shore_fall(end)
	var up_it := path.size() - 9
	var cam := _off(end, fall, 350.0)
	print("beach   canyon %d of %d points opens onto the beach at its last point: floor there %.1f m, rim %.0f m over the floor eight points up, the sea level %.0f m; sun %.1f deg up%s" % [
		best, path.size(), float(c.floor[path.size() - 1]), float(c.rim[up_it]), p.sea_level, _sun_up(end), "" if lit else ", relit"])
	await _view("canyon_beach", cam, _h(cam) + 25.0, path[up_it], float(c.floor[up_it]) + 60.0, 25.0, not lit)

## The starter let go HULL_OUT m off the shore, 4 m over the water, assist off
## and no hand on the stick: it falls to the water and rests on it, never landed
## (the refusal "On water"), its keel not under the sheet. The frame rate seated
## there, and a render from the water 30 m off on the sun's side.
func _hull_on_water(at: Vector3, fall: Vector3, relit: bool) -> void:
	var sea := _terrain.plan.sea_level
	var restore := _star_for(relit, at, _off(at, fall, -60.0))
	await _unland()
	_starter.flight_computer.assist_enabled = false
	_starter.exterior.freeze = false
	_place(_starter, at, sea - _terrain.height_at(at) + 4.0, -fall)
	await _ground_built()
	var landing := _starter.landing
	var still := 0.0
	var end := Time.get_ticks_msec() + int(FLOAT_SECONDS * 1000.0)
	var low := INF
	while Time.get_ticks_msec() < end and still < 3.0:
		await physics_frame
		low = minf(low, _alt(_starter))
		if _starter.exterior.linear_velocity.length() < AT_REST:
			still += 1.0 / Engine.physics_ticks_per_second
		else:
			still = 0.0
	await _seconds(1.0)
	var keel := _alt(_starter)
	low = minf(low, keel)
	var speed := _starter.exterior.linear_velocity.length()
	var hd := _up(_starter.exterior.global_position)
	var state: String = LandingMonitor.State.keys()[landing.state]
	print("hull    on the sea: the monitor says %s, refuses '%s'; the keel %.2f m over the water (lowest %.2f), at %.2f m/s, tilt %.1f deg, %.0f m of water under it, the sun %.1f deg up" % [
		state, landing.refusal(), keel, low, speed, rad_to_deg(landing.tilt()),
		_gravity.sea_at(_starter.exterior.global_position).x, _sun_up(hd)])
	_check(not landing.is_landed(), "hull_on_water: the hull on the sea is not landed (%s)" % state)
	_check(landing.refusal() == "On water", "hull_on_water: the refusal is 'On water' ('%s')" % landing.refusal())
	_check(low > -0.5, "hull_on_water: the keel never goes under the sheet (lowest %.2f m over the water)" % low)
	_check(absf(keel) < 3.0 and speed < 1.0, "hull_on_water: it rests on the water (keel %.2f m over it, %.2f m/s)" % [keel, speed])
	_fps_by["hull_on_water"] = await _reading_for("seated at the helm of the hull resting on the sea", 3.0)
	var cam := _off(hd, _sun_way_at(hd), 30.0)
	var eye := _pt(cam, sea + 4.0)
	var hull := _starter.exterior.global_position
	await _camera_shot("hull_on_water", Transform3D(Basis.looking_at(hull + hd * 1.5 - eye, _up(eye)), eye))
	restore.call()
	_starter.flight_computer.assist_enabled = true

## You on foot where the sea is CHEST_DEEP over the bed, looking back to the shore:
## the first such depth out from the shore site. The ship is held inland, out
## of the view, and you step out of it there.
func _wade(site: Vector3, fall: Vector3, relit: bool) -> void:
	var sea := _terrain.plan.sea_level
	var m := 0.0
	while m < 3000.0 and sea - _terrain.height_at(_off(site, fall, m)) < CHEST_DEEP:
		m += 2.0
	var stand := _off(site, fall, m)
	var depth := sea - _terrain.height_at(stand)
	print("wade    %.0f m out from the shore site, the sea %.2f m deep over the bed" % [m, depth])
	_check(m < 3000.0, "wade_chest: water %.2f m deep within 3 km of the shore" % CHEST_DEEP)
	var restore := _star_for(relit, stand, _off(stand, -fall, 100.0))
	await _hold_at(_off(stand, fall, 150.0), 30.0, -fall)
	_director.stand_now()
	await _frames(3)
	var feet := _centre() + stand * (_planet.radius + _terrain.height_at(stand) + 0.1)
	_avatar.enter_field(_starter.outside, Transform3D(_level(stand, -fall), feet), Vector3.ZERO, _starter.exterior)
	_moved()
	await _ground_built()
	_avatar.place(Transform3D(_level(stand, -fall), feet))
	_avatar.set_head_pitch(deg_to_rad(-4.0))
	await _seconds(1.5)
	print("        wading %.2f m deep (treading %s), the surface %.2f m over your feet, eye %.2f m over the bed, the share of your speed left %.2f" % [
		_avatar.wade_depth, _avatar.treading, _avatar.surface_over_feet,
		(_avatar.camera.global_position - feet).dot(stand), Avatar.wade_factor(_avatar.wade_depth)])
	_check(_avatar.wade_depth >= Avatar.WADE_DEEP and not _avatar.treading,
		"wade_chest: wading %.2f m deep, not treading" % _avatar.wade_depth)
	_fps_by["wade_chest"] = await _reading_for("on foot wading to the chest", 3.0)
	await _shot("wade_chest")
	restore.call()

# --- toward a butte (Task 24a) ------------------------------------------------------

## The tall butte (not a small mesa) to fly toward and the way out from it to
## start along: [butte, way], or [] if none. Open ground all the way (plains or
## dunes from its reach to past BUTTE_FROM, clear of every other butte's reach),
## the sun at least BUTTE_SUN up over it if any is, and of those the one with the
## sun highest and most behind the eye.
func _butte_pick() -> Array:
	var p := _terrain.plan
	var r := _planet.radius
	var best := []
	var best_score := -INF
	for b: Dictionary in p.shapes.buttes:
		if b.mesa:
			continue
		var d: Vector3 = b.dir
		var sun := _sun_up(d)
		for k in 16:
			var a := TAU * k / 16.0
			var w: Vector3 = (b.east as Vector3) * cos(a) + (b.north as Vector3) * sin(a)
			var open := true
			var m := float(b.reach)
			while open and m <= BUTTE_FROM + 300.0:
				var q := _off(d, w, m)
				var land := p.land_at(q)
				open = land == WorldPlan.Land.PLAINS or land == WorldPlan.Land.DUNES
				for o: Dictionary in p.shapes.buttes:
					if open and o != b and q.angle_to(o.dir) * r < float(o.reach):
						open = false
				m += 100.0
			if not open:
				continue
			var score := minf(sun, 60.0) + 20.0 * _sun_way_at(d).dot(w) + (1000.0 if sun >= BUTTE_SUN else 0.0)
			if score > best_score:
				best_score = score
				best = [b, w]
	return best

## Flown toward the butte _butte_pick gives, from BUTTE_FROM to BUTTE_TO m off
## its middle at the speed limit, BUTTE_OVER m over the highest ground near the
## way, the probe's camera on the hull looking at the butte's middle; a frame
## every BUTTE_EVERY s of flight. Every frame the drawn height at _butte_points,
## and at the end each point's largest change within a frame and within any
## half second, and every frame where one changed by more than BUTTE_JUMP m.
func _butte_approach() -> void:
	var pick := _butte_pick()
	if pick.is_empty():
		_check(false, "butte_approach: a butte with open ground before it")
		return
	var b: Dictionary = pick[0]
	var w: Vector3 = pick[1]
	var d: Vector3 = b.dir
	var step := ROUTE_STEP
	var dirs := PackedVector3Array()
	var m := BUTTE_FROM
	while m >= BUTTE_TO:
		dirs.append(_off(d, w, m))
		m -= step
	var ground := PackedFloat32Array()
	for q in dirs:
		ground.append(_terrain.height_at(q))
	var height := PackedFloat32Array()
	for i in dirs.size():
		var hi := -INF
		for j in range(maxi(i - FLIGHT_WINDOW, 0), mini(i + FLIGHT_WINDOW, dirs.size() - 1) + 1):
			hi = maxf(hi, ground[j])
		height.append(hi + BUTTE_OVER)
	var target_h := float(b.top) - float(b.height) * 0.5
	var points := _butte_points(b, w)
	print("butte   %s %.0f m tall, top %.0f m over the radius, radius %.0f m, reach %.0f m; the sun %.1f deg up over it, %.0f deg round from behind the eye; flown from %.0f to %.0f m off, %.0f m over the highest ground near the way, %d points watched" % [
		"mesa" if b.mesa else "butte", float(b.height), float(b.top), float(b.radius), float(b.reach), _sun_up(d),
		rad_to_deg(acos(clampf(_sun_way_at(d).dot(w), -1.0, 1.0))), BUTTE_FROM, BUTTE_TO, BUTTE_OVER, points.size()])
	await _hold_at(dirs[0], height[0] - ground[0], -w)
	await _seconds(2.0)
	await _ground_built()
	var computer := _starter.flight_computer
	var speed := computer.speed_limit_now()
	var total := BUTTE_FROM - BUTTE_TO
	if _cam == null:
		_cam = Camera3D.new()
		_cam.name = "ProbeCamera"
		_cam.far = BodyProxy.VIEW_FAR
		_scene.add_child(_cam)
		_cam.add_to_group(Universe.EXTERIOR_SPACE)
	_cam.cull_mask = 1 | BodyProxy.FAR_VISUAL_LAYER
	var was := root.get_viewport().get_camera_3d()
	var flown := [0.0]
	var pose := func() -> void:
		var f := minf(float(flown[0]), total) / step
		var i := mini(int(f), dirs.size() - 2)
		var t := clampf(f - i, 0.0, 1.0)
		var at := dirs[i].slerp(dirs[i + 1], t)
		var h := lerpf(height[i], height[i + 1], t)
		_starter.exterior.global_transform = Transform3D(_level(at, -w),
			_centre() + at * (_planet.radius + h - 3.0 + _starter.stance_depth()))
		var eye := _pt(at, h)
		_cam.global_transform = Transform3D(Basis.looking_at(_pt(d, target_h) - eye, _up(eye)), eye)
	var fly := func() -> void:
		flown[0] = float(flown[0]) + speed / Engine.physics_ticks_per_second
		pose.call()
	pose.call()
	_cam.current = true
	await _frames(3)
	physics_frame.connect(fly)
	var drawn: Array[PackedFloat32Array] = []
	var off := PackedFloat32Array()
	var stamp := PackedFloat32Array()
	var t0 := Time.get_ticks_usec()
	var next_shot := 0.0
	var shots := 0
	var frames := 0
	var saving: Array[int] = []
	while float(flown[0]) < total:
		await RenderingServer.frame_post_draw
		frames += 1
		var row := PackedFloat32Array()
		for q in points:
			row.append(_drawn_height(q))
		drawn.append(row)
		off.append(BUTTE_FROM - minf(float(flown[0]), total))
		stamp.append((Time.get_ticks_usec() - t0) / 1e6)
		var flight_s := float(flown[0]) / speed
		if flight_s >= next_shot:
			# Written on a worker: on this thread each took a hitch long enough
			# to fly 17 m in one frame.
			var file := "%s/land_butte_approach_%03d.png" % [_out, shots]
			var image := root.get_viewport().get_texture().get_image()
			saving.append(WorkerThreadPool.add_task(func() -> void: image.save_png(file), false, "butte frame"))
			shots += 1
			next_shot += BUTTE_EVERY
	physics_frame.disconnect(fly)
	for id in saving:
		WorkerThreadPool.wait_for_task_completion(id)
	_cam.current = false
	if was != null:
		was.current = true
	_cam.cull_mask = 1 | ExteriorBuilder.OWN_HULL_LAYER | BodyProxy.FAR_VISUAL_LAYER
	var secs := (Time.get_ticks_usec() - t0) / 1e6
	print("butte   %d frames in %.1f s (%.0f fps) at %.1f m/s, %d saved as %s/land_butte_approach_NNN.png" % [
		frames, secs, frames / secs, speed, shots, _out])
	_butte_report(points.size(), drawn, off, stamp)

## Where the drawn butte is watched: its middle, and toward the eye (along `w`)
## half way out on its top, at its top's edge, on its face and at its foot; and
## across, at its top's edge either side.
func _butte_points(b: Dictionary, w: Vector3) -> PackedVector3Array:
	var d: Vector3 = b.dir
	var rad := float(b.radius)
	var face := float(b.face)
	var across := d.cross(w).normalized()
	var out := PackedVector3Array([d, _off(d, w, rad * 0.5), _off(d, w, rad * 0.95), _off(d, w, rad + face * 0.5),
		_off(d, w, rad + face + 20.0), _off(d, across, rad * 0.95), _off(d, -across, rad * 0.95)])
	return out

## Per point: its drawn height first and last; the largest change within one
## frame, and that change per metre flown in the frame (a change tied to the
## flight is small per metre; a pop is large); and the most within any half
## second. Every frame where a point's changed by more than BUTTE_JUMP m while
## the eye moved less than BUTTE_JUMP_FLOWN m is a jump, printed.
func _butte_report(n: int, drawn: Array[PackedFloat32Array], off: PackedFloat32Array, stamp: PackedFloat32Array) -> void:
	var names := ["middle", "half out", "top edge", "face", "foot", "edge left", "edge right"]
	var jumps := 0
	for k in n:
		var worst := 0.0
		var worst_at := 0
		var steep := 0.0
		var steep_at := 0
		var slide := 0.0
		var slide_at := 0
		var j := 0
		for i in range(1, drawn.size()):
			var dh := absf(drawn[i][k] - drawn[i - 1][k])
			if is_nan(dh):
				continue
			var moved := absf(off[i] - off[i - 1])
			if dh > worst:
				worst = dh
				worst_at = i
			if dh / maxf(moved, 0.05) > steep:
				steep = dh / maxf(moved, 0.05)
				steep_at = i
			if dh > BUTTE_JUMP and moved < BUTTE_JUMP_FLOWN:
				jumps += 1
				print("jump    %s at frame %d, %.0f m off: %.2f m in a frame, the eye %.2f m on (%.2f to %.2f)" % [
					names[k], i, off[i], dh, moved, drawn[i - 1][k], drawn[i][k]])
			while stamp[i] - stamp[j] > 0.5:
				j += 1
			var lo := INF
			var hi := -INF
			for q in range(j, i + 1):
				lo = minf(lo, drawn[q][k])
				hi = maxf(hi, drawn[q][k])
			if hi - lo > slide:
				slide = hi - lo
				slide_at = i
		print("drawn   %-10s %.2f to %.2f m over the radius; most in a frame %.2f m (%.0f m off), most a metre flown %.3f m (%.0f m off), most in half a second %.2f m (%.0f m off)" % [
			names[k], drawn[0][k], drawn[-1][k], worst, off[worst_at], steep, off[steep_at], slide, off[slide_at]])
	print("butte   %d jumps (over %.1f m in a frame with the eye under %.0f m on)" % [jumps, BUTTE_JUMP, BUTTE_JUMP_FLOWN])

## The chunk arrays _drawn_height reads, by key: [positions, ease_by].
var _chunk_arrays := {}

## The height over the radius the ground is drawn at along `d` this frame: in the
## deepest shown chunk holding it, on the triangle under it, each corner where
## the shader puts it (its timer's ease, and on a tree with morph_band the
## lesser of that and its distance's from the camera, by its band). NAN if no
## chunk shows ground there.
func _drawn_height(d: Vector3) -> float:
	var key := CubeSphere.key_for(d, _surface.depth_max)
	while not (_surface._chunks.has(key) and not _surface._hidden.has(key)):
		if key.y == 0:
			return NAN
		key = CubeSphere.parent(key)
	var mi := _surface._chunks[key] as MeshInstance3D
	var arrays: Array = _chunk_arrays.get(key, [])
	if arrays.is_empty() or arrays[2] != mi:
		var a := mi.mesh.surface_get_arrays(0)
		arrays = [a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_CUSTOM0], mi]
		_chunk_arrays[key] = arrays
	var positions: PackedVector3Array = arrays[0]
	var ease_by: PackedFloat32Array = arrays[1]
	var n := CubeSphere.QUADS
	if positions.size() < n * n * 6:
		return NAN
	var fuv := CubeSphere.face_uv(d)
	var rect := CubeSphere.node_rect(key)
	var st := rect.z / n
	var fi := (fuv.y - rect.x) / st
	var fj := (fuv.z - rect.y) / st
	var i := clampi(floori(fi), 0, n - 1)
	var j := clampi(floori(fj), 0, n - 1)
	var v := ((j * n + i) * 2 + (0 if fi - i >= fj - j else 1)) * 3
	var timer := _surface.ease_of(key)
	var banded := _surface.has_method("morph_band")
	var band: Vector2 = _surface.call("morph_band", key) if banded else Vector2.ZERO
	var eye := _cam.global_position
	var base := mi.global_position - _centre()
	var c: Array[Vector3] = []
	for corner in 3:
		var at := v + corner
		var p := positions[at]
		var e := timer
		if banded:
			var s := clampf((band.y - eye.distance_to(mi.global_position + p)) / (band.y - band.x), 0.0, 1.0)
			e = minf(timer, s * s * (3.0 - 2.0 * s))
		c.append(base + p + Vector3(ease_by[at * 3], ease_by[at * 3 + 1], ease_by[at * 3 + 2]) * (1.0 - e))
	var normal := (c[1] - c[0]).cross(c[2] - c[0])
	var across := normal.dot(d)
	if absf(across) < 1e-9:
		return NAN
	return normal.dot(c[0]) / across - _planet.radius

# --- the wild oases and the green canyons (Task 27, Checkpoint 4) --------------------

## The oasis views stand OASES_BACK m back from the place and as far up (45 deg
## down, 2 km off by the slant); the close one OASES_NEAR_UP up and twice that back. The camera
## stands round SUN_ROUND deg from the sun's way, so the place is side-lit.
const OASES_BACK := 1414.0
const OASES_NEAR_UP := 300.0
## A canyon view at 2 km, and the orbits, in radii off.
const GREEN_ORBITS: Array[float] = [3.0, 1.5]
## The ship held over a place for the seated frame rate: this high, this far back,
## its nose pitched down this many deg.
const SEAT_OVER := 25.0
const SEAT_BACK := 60.0
const SEAT_PITCH := 12.0
## The same over a canyon grove, whose palms stand in a patch 50 m wide on a
## floor hundreds of metres wide: nearer and lower.
const GROVE_BACK := 30.0
const GROVE_OVER := 10.0
const GROVE_PITCH := 5.0
## On the floor, looking along the canyon: this far before the grove's middle, m.
const GROVE_BEFORE := 30.0
## A wild oasis's landing spot: this far past the green's edge, m. A canyon's
## flight: how far before the grove it starts, in route points.
const LAND_PAST_GREEN := 25.0
const GREEN_RUN_UP := 12
## On foot: a stand spot is searched this far round each palm, on this grid, m, and
## stands no nearer a trunk than PALM_CLEAR m.
const PALM_SEARCH := 6.0
const PALM_GRID := 2.0
const PALM_CLEAR := 1.6
const PALM_NEIGHBOURS := 9.0

var _wild := {}
var _green := {}
var _afoot := false

## "_relit" for a view taken under a moved star, else nothing (every such view says so in its name).
func _relit_tag(relit: bool) -> String:
	return "_relit" if relit else ""

func _world_place(id: StringName) -> PlaceDesign:
	for p: PlaceDesign in (_scene.get("system") as SystemRecipe).places():
		if p.id == id:
			return p
	return null

## The direction `east`, `north` m from a place's middle.
func _at(g: PlaceDesign, east: float, north: float) -> Vector3:
	return g.local_dir(east, north, _planet.radius)

## The unit tangent at the place's point `from` toward its point `to` (both [east, north]).
func _look(g: PlaceDesign, from: Vector2, to: Vector2) -> Vector3:
	return _way(_at(g, from.x, from.y), _at(g, to.x, to.y))

## The place is loaded and its palms all grown (a grove grows 2 a tick).
func _place_ready(id: StringName, limit := 25.0) -> bool:
	var places := _scene.get("places") as PlaceField
	var ok := await _until(func() -> bool: return places.loaded(id) != null and places._growing.is_empty(), limit)
	_check(ok, "place %s loaded and grown within %.0f s" % [id, limit])
	if ok:
		await _frames(3)
	return ok

func _oases() -> void:
	_wild = _wild_pick()
	_green = _green_pick()
	if not _wild.is_empty():
		await _wild_seated()
	if not _green.is_empty():
		await _green_seated()
	if not _wild.is_empty():
		await _wild_foot()
	if not _green.is_empty():
		await _green_foot()

## The wild oasis every oasis view is of: the first in daylight (the sun up over it
## and over the camera's place 2 km off) with ruins, else a lit one, else one with
## ruins (relit), else the first. {k, id, place, layout, pool_r, green_r, relit, way}.
func _wild_pick() -> Dictionary:
	var p := _terrain.plan
	var best := {}
	var best_score := -INF
	var lines: Array[String] = []
	for k in p.wild.size():
		var o: Dictionary = p.wild[k]
		var id := StringName("wild_%s_%d" % [_planet.id, k])
		var g := _world_place(id)
		if g == null:
			continue
		var d := g.dir()
		var way := _sun_way_at(d).rotated(d, deg_to_rad(SUN_ROUND))
		var lit := _lit(d) and _lit(_off(d, way, OASES_BACK))
		var layout: Dictionary = o.layout
		var ruined := layout.has("yards")
		var pool_r := 0.0
		var pool: TerrainStamp = null
		for s: TerrainStamp in o.stamps:
			if s.kind == TerrainStamp.Kind.BASIN:
				pool_r = s.radius
				pool = s
		var green_r: float = layout.grass_ring.axes[0]
		lines.append("%s%s%s" % [id, " ruins" if ruined else "", "" if lit else " unlit"])
		var score := (100.0 if lit else 0.0) + (10.0 if ruined else 0.0)
		if score > best_score:
			best_score = score
			best = {"k": k, "id": id, "place": g, "layout": layout, "pool_r": pool_r, "pool": pool, "green_r": green_r,
				"relit": not lit, "way": way, "ruined": ruined}
	if best.is_empty():
		_check(false, "oases: a wild oasis in the plan")
		return best
	var shaped: TerrainStamp = best.pool
	print("oases   %d wild oases (%s); the views are of %s: pool %.1f m (stretch %.2f, wobble %.2f, reach %.1f m), green %.0f m, %d palms, ruins %s, sun %.1f deg up%s" % [
		p.wild.size(), ", ".join(lines), best.id, best.pool_r, shaped.stretch, shaped.wobble, shaped.reach(), best.green_r, (best.layout.palms as Array).size(),
		"yes" if best.ruined else "no", _sun_up(best.place.dir()), ", RELIT" if best.relit else ""])
	return best

## The canyon with the most palm groves (in daylight if any), its grove with the most
## palms in daylight, and the canyon's route point nearest it.
## {n, path, grove, id, place, layout, idx, tang, relit, way}.
func _green_pick() -> Dictionary:
	var p := _terrain.plan
	var count := {}
	for gr: Dictionary in p.groves:
		count[gr.canyon] = int(count.get(gr.canyon, 0)) + 1
	if count.is_empty():
		_check(false, "green: a canyon with palm groves in the plan")
		return {}
	var best := {}
	var best_score := -INF
	for gr: Dictionary in p.groves:
		var n: int = gr.canyon
		var local: PlaceDesign = gr.place
		var id := StringName(String(local.id).replace("grove_", "grove_%s_" % _planet.id))
		var g := _world_place(id)
		if g == null:
			continue
		var path: PackedVector3Array = p.shapes.canyons[n].path
		var idx := 0
		var near := INF
		for i in path.size():
			var a := path[i].angle_to(g.dir())
			if a < near:
				near = a
				idx = i
		var tang := _way(path[maxi(idx - 3, 0)], path[mini(idx + 3, path.size() - 1)])
		var way := (-tang).rotated(g.dir(), deg_to_rad(30.0))
		var lit := _lit(g.dir()) and _lit(_off(g.dir(), way, OASES_BACK))
		var palms := (gr.layout.palms as Array).size()
		var score := (1000.0 if lit else 0.0) + 100.0 * int(count[n]) + palms
		if score > best_score:
			best_score = score
			best = {"n": n, "path": path, "id": id, "place": g, "layout": gr.layout, "idx": idx, "tang": tang,
				"relit": not lit, "way": way, "palms": palms}
	var c: Dictionary = p.shapes.canyons[best.n]
	print("green   canyon %d (%d groves of %d in all): the grove %s, %d palms, at route point %d of %d, floor %.0f m wide, sun %.1f deg up%s" % [
		best.n, int(count[best.n]), p.groves.size(), best.id, best.palms, best.idx, best.path.size(),
		2.0 * float(c.half_floor[best.idx]), _sun_up(best.place.dir()), ", RELIT" if best.relit else ""])
	return best

## The ship held SEAT_OVER m up SEAT_BACK m back from `d` along `way`, nosed along it
## and pitched down, and the frame rate seated there, with the render from the helm.
func _seated_at(shot_name: String, id: StringName, d: Vector3, way: Vector3, what: String,
		back := SEAT_BACK, over := SEAT_OVER, pitch := SEAT_PITCH) -> void:
	var from := _off(d, -way, back)
	await _hold_at(from, over, way, Basis(Vector3.RIGHT, -deg_to_rad(pitch)))
	await _place_ready(id)
	await _seconds(1.0)
	_print_palms(shot_name, (_scene.get("places") as PlaceField).loaded(id), _starter.canopy_camera.global_position, _starter.canopy_camera)
	_fps_by[shot_name] = await _reading_for("seated %s" % what, 4.0)
	await _shot(shot_name)

func _wild_seated() -> void:
	var g: PlaceDesign = _wild.place
	var c := g.dir()
	var way: Vector3 = _wild.way
	var relit: bool = _wild.relit
	# The place is loaded and built before the camera comes (it stays loaded for 8 km).
	await _hold_at(_off(c, -way, SEAT_BACK), SEAT_OVER, way)
	await _place_ready(_wild.id)
	await _view("oasis_2km", _off(c, way, OASES_BACK), _h(_off(c, way, OASES_BACK)) + OASES_BACK, c, _terrain.height_at(c), 40.0, relit)
	await _view("oasis_300m", _off(c, way, OASES_NEAR_UP * 2.0), _h(_off(c, way, OASES_NEAR_UP * 2.0)) + OASES_NEAR_UP, c, _terrain.height_at(c), 40.0, relit)
	var restore := _star_for(relit, c, _off(c, way, 100.0))
	await _seated_at("oasis_seated" + _relit_tag(_wild.relit), _wild.id, c, -way, "at the wild oasis, %.0f m up, the nose to it" % SEAT_OVER)
	await _land_beside()
	restore.call()

## Landed beside the oasis: LAND_PAST_GREEN m past the green's edge, on the side away
## from the palms, the nose to the pool; the frame rate seated, and a render from
## 30 m off its flank with the oasis beyond it.
func _land_beside() -> void:
	var g: PlaceDesign = _wild.place
	var pm := Vector2.ZERO
	for q: Array in _wild.layout.palms:
		pm += Vector2(q[0], q[1])
	var away := -pm.normalized() if pm.length() > 1.0 else Vector2.RIGHT
	var spot: Vector2 = away * (float(_wild.green_r) + LAND_PAST_GREEN)
	var d := _at(g, spot.x, spot.y)
	var nose := _look(g, spot, Vector2.ZERO)
	if not await _land_here(d, nose, "oasis"):
		return
	await _seconds(1.0)
	_fps_by["oasis_landed" + _relit_tag(_wild.relit)] = await _reading_for("seated at the helm of the starter landed beside the wild oasis", 4.0)
	var side := Vector2(-away.y, away.x)
	var cam2 := spot + side * 45.0 + away * 5.0
	var cam := _at(g, cam2.x, cam2.y)
	var eye := _pt(cam, _terrain.height_at(cam) + 3.0)
	var aim := _pt(_at(g, spot.x * 0.55, spot.y * 0.55), _terrain.height_at(d) + 3.0)
	await _camera_shot("oasis_landed" + _relit_tag(_wild.relit), Transform3D(Basis.looking_at(aim - eye, _up(eye)), eye))

func _green_seated() -> void:
	var g: PlaceDesign = _green.place
	var c := g.dir()
	var relit: bool = _green.relit
	var path: PackedVector3Array = _green.path
	var cn: Dictionary = _terrain.plan.shapes.canyons[_green.n]
	var way: Vector3 = _green.way
	var cam := _off(c, way, OASES_BACK)
	await _view("canyon_green_2km", cam, _h(cam) + OASES_BACK, c, float(cn.floor[_green.idx]), 40.0, relit)
	# From orbit: over the grove, WADIS from 3 and 1.5 radii off.
	for radii in GREEN_ORBITS:
		var shot_name := "canyon_green_orbit_%sr%s" % [str(radii).replace(".", "_"), _relit_tag(relit)]
		var restore := _star_for(relit, c, _off(c, way, 1000.0))
		await _hold_at(c, _planet.radius * (radii - 1.0), _green.tang)
		_fps_by[shot_name] = await _reading_for("seated, WADIS from %.1f radii off over a green canyon" % radii, 3.0)
		var at := _centre() + c * (_planet.radius * radii)
		await _bare_shot(shot_name, Transform3D(Basis.looking_at(_centre() - at, _green.tang), at))
		restore.call()
	# Flown down at 30 m at the speed limit, the grove a third of the way down the run.
	var restore := _star_for(relit, c, _off(c, way, 1000.0))
	await _fly_route("canyon_flown_30m" + _relit_tag(relit), path, maxi(int(_green.idx) - GREEN_RUN_UP, 0), FLIGHT_WINDOW, 30.0)
	restore.call()
	var restore2 := _star_for(relit, c, _off(c, way, 100.0))
	await _seated_at("canyon_grove_seated" + _relit_tag(relit), _green.id, c, _green.tang, "among the grove, %.0f m up, the nose down the canyon" % GROVE_OVER, GROVE_BACK, GROVE_OVER, GROVE_PITCH)
	restore2.call()

## [spot, face, how many palms are within PALM_NEIGHBOURS] on a PALM_GRID m grid
## round each palm: not within `keep_out` m of the place's middle, nor PALM_CLEAR of a
## trunk, the most palms near; facing `want` if given, else toward the palms near.
func _palm_spot(palms: Array, keep_out: float, want := Vector2.ZERO) -> Array:
	var pts: Array[Vector2] = []
	for q: Array in palms:
		pts.append(Vector2(q[0], q[1]))
	var best := [Vector2.ZERO, Vector2.UP, -1]
	var steps := int(PALM_SEARCH / PALM_GRID)
	for a in pts:
		for ix in range(-steps, steps + 1):
			for iy in range(-steps, steps + 1):
				var s := a + Vector2(ix, iy) * PALM_GRID
				if s.length() < keep_out:
					continue
				var nearest := INF
				var n := 0
				var mean := Vector2.ZERO
				for b in pts:
					var m := s.distance_to(b)
					nearest = minf(nearest, m)
					if m < PALM_NEIGHBOURS:
						n += 1
						mean += b - s
				if nearest < PALM_CLEAR or n <= int(best[2]):
					continue
				var face := want if want != Vector2.ZERO else (mean.normalized() if mean.length() > 0.5 else Vector2.UP)
				best = [s, face, n]
	return best

## You on foot at `spot`, [east, north] m from `g`'s middle, facing `face`, the head
## `pitch` deg up; the place built and grown, the frame rate there, and the render.
## The ship is held 120 m behind you. The first call steps you out into the field.
func _afoot_view(shot_name: String, g: PlaceDesign, spot: Vector2, face: Vector2, pitch: float, what: String) -> void:
	var d := _at(g, spot.x, spot.y)
	var way := _look(g, spot, spot + face.normalized() * 20.0)
	await _hold_at(_off(d, -way, 120.0), 30.0, way)
	if not _afoot:
		_director.stand_now()
		await _frames(3)
		var feet := _centre() + d * (_ground_r(d) + 0.1)
		_avatar.enter_field(_starter.outside, Transform3D(_level(d, way), feet), Vector3.ZERO, _starter.exterior)
		_moved()
		_afoot = true
	_avatar.set_head_pitch(0.0)
	await _stand_far(d, way)
	await _place_ready(g.id)
	await _seconds(1.0)
	_avatar.set_head_pitch(deg_to_rad(pitch))
	await _seconds(0.5)
	var node: Node3D = (_scene.get("places") as PlaceField).loaded(g.id)
	print("foot    %s: %.1f m from the place's middle, eye %.2f m over the ground, the place has %d children; sun %.1f deg up" % [
		shot_name, spot.length(), _gravity.altitude_at(_avatar.camera.global_position),
		node.get_child_count() if node != null else -1, _sun_up(d)])
	_print_palms(shot_name, node, _avatar.camera.global_position, _avatar.camera)
	_fps_by[shot_name] = await _reading_for("on foot %s" % what, 5.0)
	await _shot(shot_name)

## Where the palms of a place stand from `eye`: how many trunks it has built, the
## nearest's distance, and how far its foot is over (+) or under (-) the ground there.
func _print_palms(shot_name: String, node: Node3D, eye: Vector3, cam: Camera3D = null) -> void:
	if node == null or not node.has_node("Palms"):
		print("palms   %s: no Palms node" % shot_name)
		return
	var near := INF
	var foot_over := 0.0
	var seen := 0
	var n := 0
	for c in node.get_node("Palms").get_children():
		if not c is CollisionShape3D:
			continue
		n += 1
		var shape := c.shape as CapsuleShape3D
		var mid := (c as Node3D).global_position
		var axis := (c as Node3D).global_basis.y.normalized()
		var foot := mid - axis * shape.height * 0.5
		var m := foot.distance_to(eye)
		if cam != null and not cam.is_position_behind(foot) and cam.is_position_in_frustum(foot):
			seen += 1
		if m < near:
			near = m
			foot_over = _gravity.altitude_at(foot)
	print("palms   %s: %d trunks, the nearest %.1f m from the eye, its foot %.2f m over the ground%s" % [shot_name, n, near, foot_over,
		", %d feet in the camera's frustum" % seen if cam != null else ""])

func _wild_foot() -> void:
	var g: PlaceDesign = _wild.place
	var relit: bool = _wild.relit
	var palms: Array = _wild.layout.palms
	var restore := _star_for(relit, g.dir(), _off(g.dir(), _wild.way, 100.0))
	# At the pool's edge, on the side away from the palms, looking across the water.
	var pm := Vector2.ZERO
	for q: Array in palms:
		pm += Vector2(q[0], q[1])
	var away := -pm.normalized() if pm.length() > 1.0 else Vector2.RIGHT
	# Task 27a: the pool's rim is not round; stand past it that way.
	var pool: TerrainStamp = _wild.pool
	var rim := pool.flat_radius(g.local_dir(away.x, away.y, _terrain.radius))
	await _afoot_view("oasis_pool_1.6m" + _relit_tag(relit), g, away * (rim + 2.5), -away, 0.0, "at the pool's edge, looking across the water")
	var spot := _palm_spot(palms, pool.reach() + 3.0)
	await _afoot_view("oasis_palms_1.6m" + _relit_tag(relit), g, spot[0], spot[1], 8.0, "among the palms (%d near)" % int(spot[2]))
	if _wild.ruined:
		var run: Dictionary = (_wild.layout.yards as Array)[0]
		var pts: Array = run.points
		var p0 := Vector2(pts[0][0], pts[0][1])
		var p1 := Vector2(pts[1][0], pts[1][1])
		var stand := p0 + (-p0).normalized() * 7.0 + (p1 - p0).normalized() * 2.0
		await _afoot_view("oasis_ruins_1.6m" + _relit_tag(relit), g, stand, (p0 + p1) * 0.5 - stand, -6.0, "at the ruins, %.1f m high" % float(run.height))
	else:
		_check(false, "oasis_ruins: the oasis chosen has ruins")
	restore.call()

func _green_foot() -> void:
	var g: PlaceDesign = _green.place
	var relit: bool = _green.relit
	var restore := _star_for(relit, g.dir(), _off(g.dir(), _green.way, 100.0))
	var frame := g.frame()
	var t: Vector3 = _green.tang
	var along := Vector2(t.dot(frame.x), -t.dot(frame.z))
	var spot := _palm_spot(_green.layout.palms, 0.0)
	await _afoot_view("canyon_floor_grove_1.6m" + _relit_tag(relit), g, spot[0], spot[1], 6.0, "on the canyon floor among the grove (%d palms near)" % int(spot[2]))
	await _afoot_view("canyon_floor_along_1.6m" + _relit_tag(relit), g, -along.normalized() * GROVE_BEFORE, along, 3.0, "on the canyon floor, looking along it to the grove")
	restore.call()

# --- the sheet -------------------------------------------------------------------

## land_sheet.png: every view taken, SHEET_COLUMNS across at half size, each
## with its name and the frame rate seated there, laid out and drawn by a
## viewport of its own.
func _contact_sheet(names: Array[String] = [], file_name := "land_sheet.png") -> void:
	var tiles: Array[String] = names if not names.is_empty() else _taken
	if tiles.is_empty():
		return
	var rows := ceili(float(tiles.size()) / SHEET_COLUMNS)
	var sheet := SubViewport.new()
	sheet.size = Vector2i(SHEET_TILE.x * SHEET_COLUMNS, SHEET_TILE.y * rows)
	sheet.disable_3d = true
	sheet.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var ground := ColorRect.new()
	ground.color = Color(0.1, 0.1, 0.1)
	ground.size = Vector2(sheet.size)
	sheet.add_child(ground)
	for k in tiles.size():
		var name_k := tiles[k]
		var at := Vector2(SHEET_TILE.x * (k % SHEET_COLUMNS), SHEET_TILE.y * (k / SHEET_COLUMNS))
		var tile := TextureRect.new()
		tile.texture = ImageTexture.create_from_image(_images[name_k])
		tile.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tile.stretch_mode = TextureRect.STRETCH_SCALE
		tile.position = at
		tile.size = Vector2(SHEET_TILE) - Vector2.ONE * 2.0
		sheet.add_child(tile)
		var label := Label.new()
		label.text = "%s  %s" % [name_k, ("%.0f fps" % _fps_by[name_k]) if _fps_by.has(name_k) else "fps not read"]
		label.position = at + Vector2(8.0, 6.0)
		label.add_theme_font_size_override("font_size", 22)
		label.add_theme_color_override("font_color", Color.WHITE)
		label.add_theme_color_override("font_outline_color", Color.BLACK)
		label.add_theme_constant_override("outline_size", 6)
		sheet.add_child(label)
	root.add_child(sheet)
	await _frames(4)
	var file := "%s/%s" % [_out, file_name]
	sheet.get_texture().get_image().save_png(file)
	print("render  %s (%d views)" % [file, tiles.size()])
	sheet.queue_free()
