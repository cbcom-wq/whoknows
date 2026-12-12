extends SceneTree

# Where Kerzental's forest track and landing pad can go (docs/superpowers/specs/2026-12-11-kindl-village-design.md §4, §6.6).
# From a site (lat, lon) and a heading it prints the sun there, the floor's slope, the pad's candidate
# directions 236 m out, and the track's candidates (bearing in the place frame) from Seestrasse's end
# (east 96, north 60): the grade along them and the sun at 1.0, 1.5, 2.0 km along.
#
#   godot --headless --path . --script res://test/probes/kerzental_track.gd -- lat=6.164 lon=-28.421 heading=0

const SEED := 1337
const EYE := 1.6

var _terrain: WorldTerrain
var _kindl: SystemBody
var _sun: UniversePoint
var _r := 0.0

func _init() -> void:
	var o := {"lat": "6.164", "lon": "-28.421", "heading": "0", "from_e": "96", "from_n": "60", "len": "2000"}
	for a in OS.get_cmdline_user_args():
		if a.contains("="):
			var kv := a.split("=", true, 1)
			o[kv[0]] = kv[1]
	var sites_file: String = o.get("sites", "")
	var system := SystemRecipe.from_seed(SEED)
	_kindl = system.body(&"p3.m1")
	_sun = system.body(&"star").point
	_terrain = WorldTerrain.new(_kindl.recipe)
	_r = _terrain.radius
	if sites_file != "":
		_search(sites_file)
		quit()
		return
	var p := PlaceDesign.new()
	p.lat = float(o["lat"])
	p.lon = float(o["lon"])
	p.heading = float(o["heading"])
	var up := p.dir()
	print("site h %.1f sun %.2f bearing(world) %.1f; place east is world bearing %.0f" % [_terrain.height_at(up), _sun_el(up), _sun_bearing(up), 90.0 + p.heading])
	print("sun bearing in the place frame %.1f (anti-sun %.1f)" % [fposmod(_sun_bearing(up) - p.heading, 360.0), fposmod(_sun_bearing(up) - p.heading + 180.0, 360.0)])
	for r in [50.0, 100.0, 135.0, 141.0, 200.0, 236.0, 260.0]:
		var worst := 0.0
		var line := ""
		for a in 12:
			var ang := TAU * float(a) / 12.0
			var s := _slope(p, cos(ang) * r, sin(ang) * r)
			worst = maxf(worst, s)
			line += " %.0f" % s
		print("ring %3.0f m: worst slope %.1f deg ; by 30 deg from east:%s" % [r, worst, line])
	for a in 12:
		var ang := TAU * float(a) / 12.0
		print("pad candidate bearing(place) %3.0f at 236: slope %.1f ground %s" % [rad_to_deg(PI / 2.0 - ang), _slope(p, cos(ang) * 236.0, sin(ang) * 236.0), _terrain.ground_at(p.local_dir(cos(ang) * 236.0, sin(ang) * 236.0, _r), 0.0)])
	for dist in [236.0, 250.0, 275.0]:
		var line := "pad %3.0f m, height range over its 30 m disc by bearing:" % dist
		for b in range(0, 360, 10):
			var ce: float = sin(deg_to_rad(b)) * dist
			var cn: float = cos(deg_to_rad(b)) * dist
			var lo := INF
			var hi := -INF
			for a in 16:
				var ang := TAU * float(a) / 16.0
				var h := _terrain.height_at(p.local_dir(ce + cos(ang) * 30.0, cn + sin(ang) * 30.0, _r))
				lo = minf(lo, h)
				hi = maxf(hi, h)
			line += " %d:%.1f" % [b, hi - lo]
		print(line)
	var fe := float(o["from_e"])
	var fn := float(o["from_n"])
	var len_m := float(o["len"])
	for b in range(-40, 91, 5):
		var hs := PackedFloat32Array()
		var prev := _terrain.height_at(p.local_dir(fe, fn, _r))
		var worst := 0.0
		var sumsq := 0.0
		var n := 0
		var ice := 0
		var line := ""
		var m := 30.0
		while m <= len_m:
			var e := fe + sin(deg_to_rad(b)) * m
			var nn := fn + cos(deg_to_rad(b)) * m
			var d := p.local_dir(e, nn, _r)
			var h := _terrain.height_at(d)
			var g := rad_to_deg(atan(absf(h - prev) / 30.0))
			worst = maxf(worst, g)
			sumsq += g * g
			n += 1
			if _terrain.ground_at(d, 0.0) == &"ice":
				ice += 1
			prev = h
			if fmod(m, 500.0) == 0.0 or m == 1980.0:
				line += " %.0fm:sun %.1f" % [m, _sun_el(d)]
			m += 30.0
		print("track bearing %3d: grade max %.1f rms %.1f ice %d;%s" % [b, worst, sqrt(sumsq / n), ice, line])
	quit()

func _slope(p: PlaceDesign, e: float, n: float) -> float:
	var h := _terrain.height_at(p.local_dir(e, n, _r))
	var gx := _terrain.height_at(p.local_dir(e + 5.0, n, _r)) - h
	var gy := _terrain.height_at(p.local_dir(e, n + 5.0, _r)) - h
	return rad_to_deg(atan(sqrt(gx * gx + gy * gy) / 20.0))

func _sun_el(d: Vector3) -> float:
	var eye := _kindl.point.plus(d * (_r + _terrain.height_at(d) + EYE))
	return SkyGeometry.elevation_deg(d, _sun.minus(eye))

func _sun_bearing(d: Vector3) -> float:
	var eye := _kindl.point.plus(d * (_r + _terrain.height_at(d) + EYE))
	return SkyGeometry.bearing_deg(d, _sun.minus(eye))

## `sites_file`: kindl_fields.gd's `near=` output. Prints, for each site, the world bearing within 35 deg
## of the anti-sun that gives the gentlest 2 km line from 113 m off the site, and the numbers.
func _search(sites_file: String) -> void:
	var rx := RegEx.new()
	rx.compile("sample lat (-?[0-9.]+) lon (-?[0-9.]+) .*sun (-?[0-9.]+) WADIS.*ice within 300 m: (\\w+)")
	for line in FileAccess.get_file_as_string(sites_file).split("\n"):
		var m := rx.search(line)
		if m == null:
			continue
		var p := PlaceDesign.new()
		p.lat = float(m.get_string(1))
		p.lon = float(m.get_string(2))
		var up := p.dir()
		var anti := fposmod(_sun_bearing(up) + 180.0, 360.0)
		var best := {"rms": INF}
		for off in range(-35, 36, 5):
			var wb := fposmod(anti + off, 360.0)
			var sumsq := 0.0
			var worst := 0.0
			var n := 0
			var prev := 0.0
			var last := up
			var dist := 113.0
			while dist <= 2113.0:
				var d := _walk(up, wb, dist)
				var h := _terrain.height_at(d)
				if dist > 113.0:
					var g := rad_to_deg(atan(absf(h - prev) / 30.0))
					sumsq += g * g
					worst = maxf(worst, g)
					n += 1
				prev = h
				last = d
				dist += 30.0
			var rms := sqrt(sumsq / maxf(n, 1))
			if rms < best["rms"]:
				best = {"rms": rms, "max": worst, "wb": wb, "end": _sun_el(last)}
		print("site %s %s sun %.1f ice %s: best bearing %.0f (anti %.0f) rms %.1f max %.1f sun at end %.1f" % [m.get_string(1), m.get_string(2), float(m.get_string(3)), m.get_string(4), best["wb"], anti, best["rms"], best["max"], best["end"]])

## The direction `metres` from `up` along world bearing `bearing` (deg clockwise from north).
func _walk(up: Vector3, bearing: float, metres: float) -> Vector3:
	var f := SystemDesign.frame_at(up, 0.0)
	var way := f.x * sin(deg_to_rad(bearing)) - f.z * cos(deg_to_rad(bearing))
	var a := metres / _r
	return (up * cos(a) + way * sin(a)).normalized()
