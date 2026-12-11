extends SceneTree

# The sky from a place: for a body, how high it hangs, which way, how much of it the
# sun lights and how wide it looks, and the same for the sun. It can also search the
# lat/lon on the planet at which a pinned moon would hang where Kindl should (Tasks 2 and 9;
# docs/superpowers/specs/2026-11-29-snow-moon-design.md §5).
#
# Run headless, from who-knows:
#
#   godot --headless --path . --script res://test/probes/kindl_sky.gd -- [place=oasis] [body=p3] [moon=p3.m1] [distance=180000] [search] [elev=50] [offset=180]
#   godot --headless --path . --script res://test/probes/kindl_sky.gd -- spots [moon_elev=40] [dusk_sun=1] [night_sun=-25]
#   godot --headless --path . --script res://test/probes/kindl_sky.gd -- landing [sun=30] [sun_tol=2] [wadis=60] [wadis_tol=5]
#
# Without `search` it prints the view of `moon` as the design file has it. With `search` it finds the
# lat/lon of a moon `distance` from `body`'s centre that stands at elevation `elev` and at the sun's
# bearing plus `offset` degrees, and prints its view. With `spots` it scans `body`'s dry land (a
# grid 1 deg apart, outside the water) for the spots at eye height where the sun stands nearest
# `dusk_sun` and `night_sun` degrees up while `moon` stands nearest `moon_elev` up, and prints the
# view of the best of each (Task 6: kindl_render's dusk and night spots). With `landing` it scans
# Kindl's own surface (a grid 0.25 deg apart, at the ground) for the lat/lon nearest the point facing
# `body` (the one under its centre) where the sun stands `sun` (+- `sun_tol`) degrees up and `body`'s
# centre `wadis` (+- `wadis_tol`) up (Task 9: Kindl's landing); kindl_fields.gd `near=lat,lon` then picks
# the valley site nearest it with those lights.

const SEED := 1337
const EYE_HEIGHT := 1.6

func _init() -> void:
	var opts := {"sun": "30", "sun_tol": "2", "wadis": "60", "wadis_tol": "5", "place": "oasis", "body": "p3", "moon": "p3.m1", "distance": "180000", "elev": "50", "offset": "180",
		"moon_elev": "40", "dusk_sun": "1", "night_sun": "-25"}
	var search := false
	var spots := false
	var landing := false
	for a in OS.get_cmdline_user_args():
		if a == "search":
			search = true
		elif a == "spots":
			spots = true
		elif a == "landing":
			landing = true
		elif a.contains("="):
			var kv := a.split("=", true, 1)
			opts[kv[0]] = kv[1]
	var system := SystemRecipe.from_seed(SEED)
	var planet := system.body(StringName(opts["body"]))
	var place: PlaceDesign = null
	for p in system.places():
		if String(p.id) == opts["place"] and p.body_id == planet.id:
			place = p
	if place == null:
		print("no place %s on %s" % [opts["place"], planet.id])
		quit(1)
		return
	var terrain := WorldTerrain.new(planet.recipe)
	var up := place.dir()
	var eye := planet.point.plus(up * (terrain.radius + terrain.height_at(up) + EYE_HEIGHT))
	var sun := system.body(&"star").point
	var sun_bearing := SkyGeometry.bearing_deg(up, sun.minus(eye))
	print("eye on %s at %s: sun elevation %.2f bearing %.2f" % [planet.id, place.id,
		SkyGeometry.elevation_deg(up, sun.minus(eye)), sun_bearing])
	var moon := system.body(StringName(opts["moon"]))
	if spots:
		_spots(system, planet, terrain, moon, sun, float(opts["moon_elev"]), float(opts["dusk_sun"]), float(opts["night_sun"]))
		quit()
		return
	if landing:
		_landing(system, planet, moon, sun, opts)
		quit()
		return
	var dist := float(opts["distance"])
	var want_elev := float(opts["elev"])
	var want_bearing := fposmod(sun_bearing + float(opts["offset"]), 360.0)
	var radius := moon.radius
	var lat := 0.0
	var lon := 0.0
	var centre := moon.point
	if search:
		var best := INF
		var step := 1.0
		var window := [-90.0, 90.0, -180.0, 180.0]
		var best_lat := 0.0
		var best_lon := 0.0
		for _round in 4:
			var la: float = window[0]
			while la <= window[1] + 1e-9:
				var lo: float = window[2]
				while lo <= window[3] + 1e-9:
					var c := _cost(planet, eye, up, dist, la, lo, want_elev, want_bearing)
					if c < best:
						best = c
						best_lat = la
						best_lon = lo
					lo += step
				la += step
			window = [best_lat - step, best_lat + step, best_lon - step, best_lon + step]
			step /= 10.0
		lat = snappedf(best_lat, 0.01)
		lon = snappedf(best_lon, 0.01)
		print("found pin: lat %.2f lon %.2f distance %.0f" % [lat, lon, dist])
		centre = planet.point.plus(SystemDesign.dir_of(lat, lon) * dist)
	var to := centre.minus(eye)
	print("%s: elevation %.2f bearing %.2f (sun %.2f, offset %.2f) lit share %.3f across %.2f deg, %.0f m off" % [
		moon.id, SkyGeometry.elevation_deg(up, to), SkyGeometry.bearing_deg(up, to), sun_bearing,
		fposmod(SkyGeometry.bearing_deg(up, to) - sun_bearing, 360.0),
		SkyGeometry.lit_share(eye, centre, sun), SkyGeometry.across_deg(eye, centre, radius), to.length()])
	quit()

func _cost(planet: SystemBody, eye: UniversePoint, up: Vector3, dist: float, lat: float, lon: float,
		want_elev: float, want_bearing: float) -> float:
	var to := planet.point.plus(SystemDesign.dir_of(lat, lon) * dist).minus(eye)
	var de := SkyGeometry.elevation_deg(up, to) - want_elev
	var db := fposmod(SkyGeometry.bearing_deg(up, to) - want_bearing + 180.0, 360.0) - 180.0
	return de * de + db * db

## The dry land spots of `planet` that best have the sun `dusk_sun` and `night_sun` degrees up with
## `moon` `moon_elev` up: the one best cost of each, printed with its view.
func _spots(system: SystemRecipe, planet: SystemBody, terrain: WorldTerrain, moon: SystemBody, sun: UniversePoint,
		moon_elev: float, dusk_sun: float, night_sun: float) -> void:
	var best := {"dusk": INF, "night": INF}
	var at := {"dusk": Vector2.ZERO, "night": Vector2.ZERO}
	var want := {"dusk": dusk_sun, "night": night_sun}
	for lat in range(-89, 90):
		for lon in range(-180, 180):
			var d := SystemDesign.dir_of(float(lat), float(lon))
			if terrain.surface_at(d) != terrain.height_at(d) or terrain.height_at(d) > 100.0:
				continue
			var eye := planet.point.plus(d * (terrain.radius + terrain.height_at(d) + EYE_HEIGHT))
			var sun_el := SkyGeometry.elevation_deg(d, sun.minus(eye))
			var moon_el := SkyGeometry.elevation_deg(d, moon.point.minus(eye))
			for k: String in best:
				var c := pow(moon_el - moon_elev, 2.0) + 4.0 * pow(sun_el - float(want[k]), 2.0)
				if c < float(best[k]):
					best[k] = c
					at[k] = Vector2(lat, lon)
	for k: String in best:
		var la: float = at[k].x
		var lo: float = at[k].y
		var d := SystemDesign.dir_of(la, lo)
		var eye := planet.point.plus(d * (terrain.radius + terrain.height_at(d) + EYE_HEIGHT))
		var to := moon.point.minus(eye)
		print("%s spot: lat %.0f lon %.0f, ground %.1f m over the radius; sun elevation %.2f bearing %.2f; %s elevation %.2f bearing %.2f lit share %.3f across %.2f deg" % [
			k, la, lo, terrain.height_at(d), SkyGeometry.elevation_deg(d, sun.minus(eye)), SkyGeometry.bearing_deg(d, sun.minus(eye)),
			moon.id, SkyGeometry.elevation_deg(d, to), SkyGeometry.bearing_deg(d, to),
			SkyGeometry.lit_share(eye, moon.point, sun), SkyGeometry.across_deg(eye, moon.point, moon.radius)])

## The lat/lon on `moon` nearest the point facing `planet` where the sun stands within `sun_tol` of `sun`
## degrees up and `planet`'s centre within `wadis_tol` of `wadis` up: printed, with its view.
func _landing(system: SystemRecipe, planet: SystemBody, moon: SystemBody, sun: UniversePoint, opts: Dictionary) -> void:
	var terrain := WorldTerrain.new(moon.recipe)
	var facing := planet.point.minus(moon.point).normalized()
	var want_sun := float(opts["sun"])
	var want_wadis := float(opts["wadis"])
	var best := INF
	var at := Vector2.ZERO
	var la := -89.0
	while la <= 89.0:
		var lo := -180.0
		while lo < 180.0:
			var d := SystemDesign.dir_of(la, lo)
			var eye := moon.point.plus(d * (moon.radius + EYE_HEIGHT))
			var sun_el := SkyGeometry.elevation_deg(d, sun.minus(eye))
			var wadis_el := SkyGeometry.elevation_deg(d, planet.point.minus(eye))
			if absf(sun_el - want_sun) <= float(opts["sun_tol"]) and absf(wadis_el - want_wadis) <= float(opts["wadis_tol"]):
				var c := d.angle_to(facing)
				if c < best:
					best = c
					at = Vector2(la, lo)
			lo += 0.25
		la += 0.25
	print("point facing %s: lat %.2f lon %.2f" % [planet.id, rad_to_deg(asin(facing.y)), rad_to_deg(atan2(-facing.z, facing.x))])
	if best == INF:
		print("no point has those lights")
		return
	var d := SystemDesign.dir_of(at.x, at.y)
	var eye := moon.point.plus(d * (moon.radius + terrain.height_at(d) + EYE_HEIGHT))
	print("nearest with the lights: lat %.2f lon %.2f, %.0f m from the facing point; sun %.2f up, %s %.2f up" % [
		at.x, at.y, best * moon.radius, SkyGeometry.elevation_deg(d, sun.minus(eye)), planet.id,
		SkyGeometry.elevation_deg(d, planet.point.minus(eye))])
