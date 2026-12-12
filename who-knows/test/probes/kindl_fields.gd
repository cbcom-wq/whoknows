extends SceneTree

# Where on Kindl a town could stand (docs/superpowers/specs/2026-11-29-snow-moon-design.md §5, §7.1):
# the valley sites. It samples Kindl on a lat/lon grid about 100 m apart, marks a sample gentle when
# the slope from it to eight points on a 150 m circle round it (a 300 m disc) stays under 8 deg, joins
# gentle samples into fields, and calls a field of 300 m or more a valley site when some ground within
# 600 m of its edge stands at least 150 m higher than its floor. Each site is printed with its centre,
# size, wall height and light (§5): afternoon (sun 15 to 45 deg up), high day (over 45), dusk (-5 to 15),
# WADIS night (sun under -5, WADIS's centre over 10 up), dark (both lower).
# Passing (§7.1): at least 12 sites, 3 afternoon, 2 dusk, 3 WADIS night and 1 dark.
#
# Run headless, from who-knows:
#
#   godot --headless --path . --script res://test/probes/kindl_fields.gd -- [moon=p3.m1] [body=p3]
#   godot --headless --path . --script res://test/probes/kindl_fields.gd -- near=-7.0,-48.75 [sun=30] [sun_tol=2] [wadis=60] [wadis_tol=5]
#
# With `near` it instead lists the gentle samples of the valley sites that have those lights (the sun
# `sun` +- `sun_tol` up, `body`'s centre `wadis` +- `wadis_tol` up), nearest `near` (lat,lon) first, each with
# the wall within 600 m of it, and the forest-able slope within 300 m of it: ground under 35 deg and under
# WorldTerrain.TREELINE over the radius that rises over the sample, and whether ice lies within 300 m.

const SEED := 1337
const GRID_M := 100.0
const DISC_M := 300.0
const GENTLE_DEG := 8.0
const MIN_FIELD_M := 300.0
const WALL_REACH_M := 600.0
const WALL_RISE_M := 150.0
const EYE_HEIGHT := 1.6

var _terrain: WorldTerrain
var _r := 0.0

func _init() -> void:
	var opts := {"moon": "p3.m1", "body": "p3", "near": "", "sun": "30", "sun_tol": "2", "wadis": "60", "wadis_tol": "5", "show": "25"}
	for a in OS.get_cmdline_user_args():
		if a.contains("="):
			var kv := a.split("=", true, 1)
			opts[kv[0]] = kv[1]
	var system := SystemRecipe.from_seed(SEED)
	var moon := system.body(StringName(opts["moon"]))
	var wadis := system.body(StringName(opts["body"]))
	var sun := system.body(&"star").point
	_terrain = WorldTerrain.new(moon.recipe)
	_r = _terrain.radius
	var rows := int(floor(PI * _r / GRID_M))
	var counts: Array[int] = []
	var offsets: Array[int] = []
	var total := 0
	for i in rows + 1:
		var lat := -90.0 + 180.0 * float(i) / float(rows)
		var n := maxi(1, roundi(TAU * cos(deg_to_rad(lat)) * _r / GRID_M))
		counts.append(n)
		offsets.append(total)
		total += n
	var gentle := PackedByteArray()
	gentle.resize(total)
	var lats := PackedFloat32Array()
	lats.resize(total)
	var lons := PackedFloat32Array()
	lons.resize(total)
	var tan_limit := tan(deg_to_rad(GENTLE_DEG))
	var rim := DISC_M * 0.5
	for i in range(1, rows):
		var lat := -90.0 + 180.0 * float(i) / float(rows)
		for j in counts[i]:
			var lon := -180.0 + 360.0 * float(j) / float(counts[i])
			var k := offsets[i] + j
			lats[k] = lat
			lons[k] = lon
			if absf(lat) > 85.0:
				continue
			var d := SystemDesign.dir_of(lat, lon)
			var h := _terrain.height_at(d)
			var ok := true
			for a in 8:
				var ang := TAU * float(a) / 8.0
				var p := _offset(d, cos(ang) * rim, sin(ang) * rim)
				if absf(_terrain.height_at(p) - h) / rim > tan_limit:
					ok = false
					break
			gentle[k] = 1 if ok else 0
	# Fields: union gentle samples that touch.
	var parent := PackedInt32Array()
	parent.resize(total)
	for k in total:
		parent[k] = k
	for i in range(1, rows):
		for j in counts[i]:
			var k := offsets[i] + j
			if gentle[k] == 0:
				continue
			var nb: Array[int] = [offsets[i] + (j + 1) % counts[i]]
			if i + 1 < rows:
				var x := roundi(float(j) * float(counts[i + 1]) / float(counts[i]))
				for dj in [-1, 0, 1]:
					nb.append(offsets[i + 1] + posmod(x + dj, counts[i + 1]))
			for m in nb:
				if gentle[m] == 1 and _near(lats[k], lons[k], lats[m], lons[m]):
					_union(parent, k, m)
	var members := {}
	for k in total:
		if gentle[k] == 1:
			var root := _find(parent, k)
			if not members.has(root):
				members[root] = []
			members[root].append(k)
	var sites: Array = []
	var kept_roots: Array = []
	for root in members:
		var ks: Array = members[root]
		var dirs: Array[Vector3] = []
		var mean := Vector3.ZERO
		for k: int in ks:
			var d := SystemDesign.dir_of(lats[k], lons[k])
			dirs.append(d)
			mean += d
		mean = mean.normalized()
		var far_a := _farthest(dirs, dirs[0])
		var far_b := _farthest(dirs, far_a)
		var span := far_a.angle_to(far_b) * _r + GRID_M
		if span < MIN_FIELD_M:
			continue
		# Centre: the sample nearest the mean; wall: the highest ground within WALL_REACH_M of the field's edge.
		var centre := dirs[0]
		for d in dirs:
			if d.angle_to(mean) < centre.angle_to(mean):
				centre = d
		var reach := centre.angle_to(_farthest(dirs, centre)) * _r + GRID_M * 0.5
		var floor_h := _terrain.height_at(centre)
		var wall := 0.0
		var wall_600 := 0.0
		var rr := 100.0
		while rr <= reach + WALL_REACH_M:
			for a in 24:
				var ang := TAU * float(a) / 24.0
				var rise := _terrain.height_at(_offset(centre, cos(ang) * rr, sin(ang) * rr)) - floor_h
				wall = maxf(wall, rise)
				if rr <= WALL_REACH_M:
					wall_600 = maxf(wall_600, rise)
			rr += 100.0
		if wall < WALL_RISE_M:
			continue
		kept_roots.append(root)
		var up := centre
		var eye := moon.point.plus(up * (_r + floor_h + EYE_HEIGHT))
		var sun_el := SkyGeometry.elevation_deg(up, sun.minus(eye))
		var wadis_el := SkyGeometry.elevation_deg(up, wadis.point.minus(eye))
		var lat := rad_to_deg(asin(clampf(centre.y, -1.0, 1.0)))
		var lon := rad_to_deg(atan2(-centre.z, centre.x))
		sites.append({"lat": lat, "lon": lon, "size": span, "wall": wall, "wall600": wall_600, "floor": floor_h,
			"sun": sun_el, "wadis": wadis_el, "light": _light(sun_el, wadis_el), "ice": _ice_within(centre, 300.0)})
	if str(opts["near"]) != "":
		_near_samples(members, kept_roots, lats, lons, moon, wadis, sun, opts)
		quit()
		return
	sites.sort_custom(func(a, b) -> bool: return a["size"] > b["size"])
	var by := {"afternoon": 0, "high day": 0, "dusk": 0, "WADIS night": 0, "dark": 0}
	for s: Dictionary in sites:
		by[s["light"]] += 1
		print("site lat %.3f lon %.3f size %.0f m floor %.0f m wall %.0f m (within 600 m of the centre %.0f) sun %.1f WADIS %.1f: %s, ice within 300 m: %s" % [
			s["lat"], s["lon"], s["size"], s["floor"], s["wall"], s["wall600"], s["sun"], s["wadis"], s["light"], s["ice"]])
	print("sites %d: %s" % [sites.size(), by])
	var pass_ok: bool = sites.size() >= 12 and by["afternoon"] >= 3 and by["dusk"] >= 2 and by["WADIS night"] >= 3 and by["dark"] >= 1
	print("PASS" if pass_ok else "FAIL (need 12 sites, 3 afternoon, 2 dusk, 3 WADIS night, 1 dark)")
	quit()

func _near_samples(members: Dictionary, kept_roots: Array, lats: PackedFloat32Array, lons: PackedFloat32Array,
		moon: SystemBody, wadis: SystemBody, sun: UniversePoint, opts: Dictionary) -> void:
	var ll := str(opts["near"]).split(",")
	var target := SystemDesign.dir_of(float(ll[0]), float(ll[1]))
	var found: Array = []
	for root in kept_roots:
		for k: int in members[root]:
			var d := SystemDesign.dir_of(lats[k], lons[k])
			var h := _terrain.height_at(d)
			var eye := moon.point.plus(d * (_r + h + EYE_HEIGHT))
			var sun_el := SkyGeometry.elevation_deg(d, sun.minus(eye))
			var wadis_el := SkyGeometry.elevation_deg(d, wadis.point.minus(eye))
			if absf(sun_el - float(opts["sun"])) > float(opts["sun_tol"]) or absf(wadis_el - float(opts["wadis"])) > float(opts["wadis_tol"]):
				continue
			found.append({"k": k, "d": d, "h": h, "away": d.angle_to(target) * _r, "sun": sun_el, "wadis": wadis_el})
	found.sort_custom(func(a, b) -> bool: return a["away"] < b["away"])
	print("%d gentle samples have the lights" % found.size())
	var shown := 0
	for f: Dictionary in found:
		var d: Vector3 = f["d"]
		var h: float = f["h"]
		var wall := 0.0
		var forest := 0.0
		for rr in [100.0, 200.0, 300.0, 400.0, 500.0, 600.0]:
			for a in 24:
				var ang := TAU * float(a) / 24.0
				var p := _offset(d, cos(ang) * rr, sin(ang) * rr)
				var ph := _terrain.height_at(p)
				wall = maxf(wall, ph - h)
				if rr <= 300.0 and ph < WorldTerrain.TREELINE and _slope_deg(p) < 35.0:
					forest = maxf(forest, ph - h)
		if wall < 170.0:
			continue
		print("sample lat %.3f lon %.3f floor %.1f m, %.0f m from the target; wall %.0f m; forest-able rise within 300 m %.0f m; sun %.1f WADIS %.1f; ice within 300 m: %s" % [
			lats[f["k"]], lons[f["k"]], h, f["away"], wall, forest, f["sun"], f["wadis"], _ice_within(d, 300.0)])
		shown += 1
		if shown >= int(opts.get("show", "25")):
			break

## Whether a stream or lake (ground ice) lies within `metres` of `d`; "yes (distance)" or "no".
func _ice_within(d: Vector3, metres: float) -> String:
	var rr := 0.0
	while rr <= metres:
		for a in 24:
			var ang := TAU * float(a) / 24.0
			if _terrain.ground_at(_offset(d, cos(ang) * rr, sin(ang) * rr), 0.0) == &"ice":
				return "yes (%.0f m)" % rr
		rr += 25.0
	return "no"

func _slope_deg(d: Vector3) -> float:
	var h := _terrain.height_at(d)
	var gx := _terrain.height_at(_offset(d, 5.0, 0.0)) - h
	var gy := _terrain.height_at(_offset(d, 0.0, 5.0)) - h
	return rad_to_deg(atan(sqrt(gx * gx + gy * gy) / 5.0))

static func _light(sun_el: float, wadis_el: float) -> String:
	if sun_el > 45.0:
		return "high day"
	if sun_el >= 15.0:
		return "afternoon"
	if sun_el >= -5.0:
		return "dusk"
	return "WADIS night" if wadis_el > 10.0 else "dark"

func _offset(d: Vector3, east: float, north: float) -> Vector3:
	var f := SystemDesign.frame_at(d, 0.0)
	return (d + (f.x * east - f.z * north) / _r).normalized()

func _near(la: float, lo: float, lb: float, lob: float) -> bool:
	return SystemDesign.dir_of(la, lo).angle_to(SystemDesign.dir_of(lb, lob)) * _r <= GRID_M * 1.5

func _farthest(dirs: Array[Vector3], from: Vector3) -> Vector3:
	var best := from
	var best_a := -1.0
	for d in dirs:
		var a := from.angle_to(d)
		if a > best_a:
			best_a = a
			best = d
	return best

static func _find(parent: PackedInt32Array, k: int) -> int:
	while parent[k] != k:
		parent[k] = parent[parent[k]]
		k = parent[k]
	return k

static func _union(parent: PackedInt32Array, a: int, b: int) -> void:
	var ra := _find(parent, a)
	var rb := _find(parent, b)
	if ra != rb:
		parent[ra] = rb
