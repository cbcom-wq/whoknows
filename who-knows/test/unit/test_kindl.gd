extends GutTest

## Kindl, WADIS's snow moon, in WADIS b's place (docs/superpowers/specs/2026-11-29-snow-moon-design.md §5),
## and the sky geometry its placing rests on.

func _upoint(v: Vector3) -> UniversePoint:
	return UniversePoint.at(0, 0, 0).plus(v)

func test_overhead_is_ninety_degrees():
	assert_almost_eq(SkyGeometry.elevation_deg(Vector3.UP, Vector3.UP * 5.0), 90.0, 1e-6)

func test_the_eastern_horizon_is_zero_degrees_at_bearing_ninety():
	var up := Vector3.UP
	var east := SystemDesign.frame_at(up, 0.0).x
	assert_almost_eq(SkyGeometry.elevation_deg(up, east), 0.0, 1e-6)
	assert_almost_eq(SkyGeometry.bearing_deg(up, east), 90.0, 1e-6)
	var north := -SystemDesign.frame_at(up, 0.0).z
	assert_almost_eq(SkyGeometry.bearing_deg(up, north), 0.0, 1e-6)

func test_lit_share_is_full_opposite_the_sun_and_half_beside_it():
	var sun := _upoint(Vector3(1000, 0, 0))
	var target := _upoint(Vector3.ZERO)
	assert_almost_eq(SkyGeometry.lit_share(_upoint(Vector3(-10, 0, 0)), target, sun), 0.0, 1e-9)
	assert_almost_eq(SkyGeometry.lit_share(_upoint(Vector3(10, 0, 0)), target, sun), 1.0, 1e-9)
	assert_almost_eq(SkyGeometry.lit_share(_upoint(Vector3(0, 10, 0)), target, sun), 0.5, 1e-9)

func test_across_is_twice_the_arcsine():
	var got := SkyGeometry.across_deg(_upoint(Vector3.ZERO), _upoint(Vector3(0, 0, 200)), 100.0)
	assert_almost_eq(got, 60.0, 1e-6)

func test_kindl_is_p3_m1():
	var s := SystemRecipe.from_seed(1337)
	var k := s.body(&"p3.m1")
	assert_eq(k.name, "Kindl")
	assert_eq(k.radius, 7000.0)
	assert_eq(k.recipe.surface_gravity, 3.0)
	assert_eq(k.recipe.atmosphere, WorldRecipe.Atmosphere.THICK)
	assert_almost_eq(k.point.minus(s.body(&"p3").point).length(), 180000.0, 1.0)
	assert_true(s.problems().is_empty(), str(s.problems()))

func test_kindl_hangs_high_in_wadoos_sky():
	var s := SystemRecipe.from_seed(1337)
	var wadis := s.body(&"p3")
	var oasis: PlaceDesign = null
	for p in s.places():
		if p.id == &"oasis" and p.body_id == &"p3":
			oasis = p
	assert_not_null(oasis)
	var up := oasis.dir()
	var terrain := WorldTerrain.new(wadis.recipe)
	var eye := wadis.point.plus(up * (terrain.radius + terrain.height_at(up) + 1.6))
	var kindl := s.body(&"p3.m1")
	var to := kindl.point.minus(eye)
	var elevation := SkyGeometry.elevation_deg(up, to)
	assert_between(elevation, 45.0, 55.0, "elevation %.2f" % elevation)
	var sun_bearing := SkyGeometry.bearing_deg(up, s.body(&"star").point.minus(eye))
	var away := absf(fposmod(SkyGeometry.bearing_deg(up, to) - sun_bearing + 180.0, 360.0) - 180.0)
	assert_between(away, 150.0, 180.0, "away from the sun by %.2f" % away)
	var lit := SkyGeometry.lit_share(eye, kindl.point, s.body(&"star").point)
	assert_gte(lit, 0.55, "lit share %.3f" % lit)
	var across := SkyGeometry.across_deg(eye, kindl.point, kindl.radius)
	assert_between(across, 4.8, 5.6, "across %.2f" % across)

func test_only_kindl_moved():
	var design := SystemDesign.for_seed(1337)
	var only_p3 := SystemDesign.from_data({"seed": 1337, "bodies": {"p3": design.bodies[&"p3"]}}, "test")
	var before := SystemRecipe.with_design(1337, only_p3)
	var after := SystemRecipe.from_seed(1337)
	assert_eq(after.bodies.size(), before.bodies.size())
	for b in before.bodies:
		var a := after.body(b.id)
		assert_not_null(a, str(b.id))
		if b.id == &"p3.m1":
			assert_gt(a.point.minus(b.point).length(), 1000.0, "Kindl moved")
		else:
			assert_almost_eq(a.point.minus(b.point).length(), 0.0, 0.01, "%s stays" % b.id)
	assert_not_null(after.body(&"p3.m2"))

func test_a_ship_left_near_wadis_b_is_in_open_space():
	var old := SystemRecipe.from_seed(1337, false)
	var s := SystemRecipe.from_seed(1337)
	var spot := old.body(&"p3.m1").point
	for b in s.bodies:
		assert_gt(spot.minus(b.point).length(), b.well_radius, "outside the well of %s" % b.id)
	assert_null(Whereabouts.well_at(s, spot))

func test_kindl_is_snow_with_the_snow_palette():
	var k := SystemRecipe.from_seed(1337).body(&"p3.m1")
	assert_eq(k.recipe.archetype, WorldRecipe.Archetype.SNOW)
	assert_eq(k.recipe.palette, SpacePalette.SNOW_PALETTE)
	assert_eq(k.recipe.relief_m, 600.0)

func test_the_snow_palette_has_its_keys_and_is_held_under_white():
	var p: Dictionary = SpacePalette.WORLDS[SpacePalette.SNOW_PALETTE]
	assert_eq(p[&"name"], &"snow")
	for key in [&"ground_low", &"dust", &"ground_high", &"rock", &"basalt", &"ice", &"accent", &"sky", &"sky_low",
			&"sky_high", &"boulder", &"grass", &"flake", &"fir", &"fir_snow", &"forest"]:
		assert_true(p.has(key), str(key))
	var c: Color = p[&"ground_low"]
	assert_lt(maxf(c.r, maxf(c.g, c.b)), 0.8)

## Task 11b's tuning, pinned: the snow's low ground under white (max channel under 0.8, so the shade
## and the light still read on it), the drifts' lee dust left out where a coarse chunk's quads are
## wider than its face (SNOW_BAND_QUADS, over today's BAND_QUADS: no stripes on far lit slopes), and
## the drifts 9 m swells 60 m apart (6 m / 80 m read as nothing at eye height).
func test_the_snow_tuning_holds():
	var c: Color = SpacePalette.WORLDS[SpacePalette.SNOW_PALETTE][&"ground_low"]
	assert_lt(maxf(c.r, maxf(c.g, c.b)), 0.8, "ground_low under white")
	assert_eq(WorldTerrain.SNOW_BAND_QUADS, 6.0)
	assert_gt(WorldTerrain.SNOW_BAND_QUADS, WorldTerrain.BAND_QUADS)
	assert_eq(WorldTerrain.SNOW_DRIFT_HEIGHT, 9.0)
	assert_eq(WorldTerrain.SNOW_DRIFT_WAVE, 60.0)

## The forest's own ground, drawn only from afar, reads as a dark band against the snow (Task 15d,
## the owner on 2026-12-06): darker than the sage it was (3a4640, Task 13), and green-black like the
## firs, darker than one lit fir's `fir` (a forest seen from afar is its trees and their shade: the
## firs read dark by their shaded sides, the ground's one colour must carry it).
func test_the_forest_ground_is_dark_toward_the_firs():
	var p: Dictionary = SpacePalette.WORLDS[SpacePalette.SNOW_PALETTE]
	var forest: Color = p[&"forest"]
	var fir: Color = p[&"fir"]
	var sage := Color("3a4640")
	assert_lt(forest.get_luminance(), sage.get_luminance() * 0.6, "well darker than the sage")
	assert_lt(forest.get_luminance(), fir.get_luminance(), "as dark as the firs stand")
	assert_gt(forest.g, forest.r, "green-black, as the firs")
	assert_gt(forest.g, forest.b, "green-black, as the firs")

## The volcanoes' basalt is darker and cooler than the ranges' rock (the snow moon spec §7.2).
func test_basalt_is_darker_and_cooler_than_rock():
	var p: Dictionary = SpacePalette.WORLDS[SpacePalette.SNOW_PALETTE]
	assert_true(p.has(&"basalt"))
	if not p.has(&"basalt"):
		return
	var basalt: Color = p[&"basalt"]
	var rock: Color = p[&"rock"]
	assert_lt(basalt.get_luminance(), rock.get_luminance(), "darker")
	assert_gt(basalt.b - basalt.r, rock.b - rock.r, "cooler")

func _kindl_place(s: SystemRecipe, id: StringName) -> PlaceDesign:
	for p in s.places():
		if p.id == id and p.body_id == &"p3.m1":
			return p
	return null

func test_kindl_landing_has_the_afternoon_sun_and_wadis_high():
	var s := SystemRecipe.from_seed(1337)
	var landing := _kindl_place(s, &"landing")
	assert_not_null(landing)
	if landing == null:
		return
	assert_eq(landing.name, "KINDL LANDING")
	assert_true(landing.beacon)
	var kindl := s.body(&"p3.m1")
	var terrain := WorldTerrain.new(kindl.recipe)
	var up := landing.dir()
	var eye := kindl.point.plus(up * (terrain.radius + terrain.height_at(up) + 1.6))
	var sun := SkyGeometry.elevation_deg(up, s.body(&"star").point.minus(eye))
	var wadis := SkyGeometry.elevation_deg(up, s.body(&"p3").point.minus(eye))
	assert_between(sun, 27.0, 33.0, "sun %.2f" % sun)
	assert_between(wadis, 55.0, 65.0, "WADIS %.2f" % wadis)

func test_kindl_landing_lies_in_a_valley():
	var s := SystemRecipe.from_seed(1337)
	var landing := _kindl_place(s, &"landing")
	assert_not_null(landing)
	if landing == null:
		return
	var terrain := WorldTerrain.new(s.body(&"p3.m1").recipe)
	var floor_h := terrain.height_at(landing.dir())
	var highest := 0.0
	for r in [100.0, 200.0, 300.0, 400.0, 500.0, 600.0]:
		for a in 24:
			var ang := TAU * float(a) / 24.0
			highest = maxf(highest, terrain.height_at(landing.local_dir(cos(ang) * r, sin(ang) * r, terrain.radius)) - floor_h)
	assert_gte(highest, 150.0, "ground within 600 m rises %.0f m" % highest)

func test_kindl_landing_and_lake_stand_on_stamps_and_the_design_is_sound():
	var design := SystemDesign.for_seed(1337)
	assert_true(design.problems(SystemRecipe.from_seed(1337)).is_empty(), str(design.problems(SystemRecipe.from_seed(1337))))
	var s := SystemRecipe.from_seed(1337)
	var landing := _kindl_place(s, &"landing")
	var lake := _kindl_place(s, &"lake")
	assert_not_null(landing)
	assert_not_null(lake)
	if landing == null or lake == null:
		return
	var metres := landing.dir().angle_to(lake.dir()) * 7000.0
	assert_lt(metres, 2000.0, "the lake is %.0f m from the landing" % metres)

func test_kindl_has_ice_within_300_m_of_the_landing():
	var s := SystemRecipe.from_seed(1337)
	var landing := _kindl_place(s, &"landing")
	assert_not_null(landing)
	if landing == null:
		return
	var terrain := WorldTerrain.new(s.body(&"p3.m1").recipe)
	var nearest := INF
	for r in [0.0, 25.0, 50.0, 75.0, 100.0, 125.0, 150.0, 200.0, 250.0, 300.0]:
		for a in 24:
			var ang := TAU * float(a) / 24.0
			if terrain.ground_at(landing.local_dir(cos(ang) * r, sin(ang) * r, terrain.radius), 0.0) == &"ice":
				nearest = minf(nearest, r)
	assert_lt(nearest, 300.01, "the nearest ice is %.0f m from the landing" % nearest)

func test_kindl_lake_floor_is_ice():
	var s := SystemRecipe.from_seed(1337)
	var lake := _kindl_place(s, &"lake")
	assert_not_null(lake)
	if lake == null:
		return
	var terrain := WorldTerrain.new(s.body(&"p3.m1").recipe)
	assert_eq(terrain.ground_at(lake.dir(), 0.0), &"ice")
	assert_eq(terrain.ground_at(lake.local_dir(50.0, 0.0, terrain.radius), 0.0), &"ice")
	assert_ne(terrain.ground_at(lake.local_dir(400.0, 0.0, terrain.radius), 0.0), &"ice")

func test_kindl_has_forest_able_slope_within_300_m_of_the_landing():
	var s := SystemRecipe.from_seed(1337)
	var landing := _kindl_place(s, &"landing")
	assert_not_null(landing)
	if landing == null:
		return
	var terrain := WorldTerrain.new(s.body(&"p3.m1").recipe)
	var floor_h := terrain.height_at(landing.dir())
	var rise := 0.0
	for r in [100.0, 200.0, 300.0]:
		for a in 24:
			var ang := TAU * float(a) / 24.0
			var d := landing.local_dir(cos(ang) * r, sin(ang) * r, terrain.radius)
			var h := terrain.height_at(d)
			var gx := terrain.height_at(landing.local_dir(cos(ang) * r + 5.0, sin(ang) * r, terrain.radius)) - h
			var gy := terrain.height_at(landing.local_dir(cos(ang) * r, sin(ang) * r + 5.0, terrain.radius)) - h
			if h < WorldTerrain.TREELINE and rad_to_deg(atan(sqrt(gx * gx + gy * gy) / 5.0)) < 35.0:
				rise = maxf(rise, h - floor_h)
	assert_gte(rise, 40.0, "forest-able ground rises %.0f m within 300 m" % rise)

# --- Kerzental: the village's site, pad and forest track (docs/superpowers/specs/2026-12-11-kindl-village-design.md §4, §6.6) ---

## The village's centre, its pad (east, north of the place) and its track, as data/places/kerzental.json lays them out.
const KERZENTAL_FLOOR := 141.0
const FIR_OFF_PAD := 40.0
const TRACK_HALF_WIDTH := 3.2

func _kerzental_layout(place: PlaceDesign) -> Dictionary:
	return place.layout()

## The firs of the finest chunks the directions in `dirs` fall in, each as its direction from the world's centre.
func _firs_round(terrain: WorldTerrain, dirs: Array[Vector3]) -> Array[Vector3]:
	var depth := CubeSphere.depth_for(terrain.radius)
	var keys := {}
	for d in dirs:
		keys[CubeSphere.key_for(d, depth)] = true
	var out: Array[Vector3] = []
	for key: Vector4i in keys:
		var centre := TerrainChunkData.centre_of(terrain, key)
		for f: Array in GroundCover.firs_of(terrain, key, GroundCover.FIR_SPACING, centre):
			out.append((Vector3(centre) + (f[0] as Transform3D).origin).normalized())
	return out

func test_kerzental_stands_on_the_dusk_line():
	var s := SystemRecipe.from_seed(1337)
	var place := _kindl_place(s, &"kerzental")
	assert_not_null(place)
	if place == null:
		return
	assert_eq(place.name, "KERZENTAL")
	var kindl := s.body(&"p3.m1")
	var terrain := WorldTerrain.new(kindl.recipe)
	var up := place.dir()
	var eye := kindl.point.plus(up * (terrain.radius + terrain.height_at(up) + 1.6))
	var sun := SkyGeometry.elevation_deg(up, s.body(&"star").point.minus(eye))
	assert_between(sun, 0.0, 15.0, "sun %.2f" % sun)

func test_kerzental_floor_is_gentle():
	var s := SystemRecipe.from_seed(1337)
	var place := _kindl_place(s, &"kerzental")
	assert_not_null(place)
	if place == null:
		return
	var terrain := WorldTerrain.new(s.body(&"p3.m1").recipe)
	var worst := 0.0
	for r in [0.0, 30.0, 60.0, 90.0, 120.0, 135.0]:
		for a in 12:
			var ang := TAU * float(a) / 12.0
			var e: float = cos(ang) * r
			var n: float = sin(ang) * r
			var h := terrain.height_at(place.local_dir(e, n, terrain.radius))
			var gx := terrain.height_at(place.local_dir(e + 20.0, n, terrain.radius)) - h
			var gy := terrain.height_at(place.local_dir(e, n + 20.0, terrain.radius)) - h
			worst = maxf(worst, rad_to_deg(atan(sqrt(gx * gx + gy * gy) / 20.0)))
	assert_lt(worst, 8.0, "the steepest 20 m slope within 135 m is %.1f deg" % worst)

func test_no_fir_on_kerzental_or_its_track():
	var s := SystemRecipe.from_seed(1337)
	var place := _kindl_place(s, &"kerzental")
	assert_not_null(place)
	if place == null:
		return
	var terrain := WorldTerrain.new(s.body(&"p3.m1").recipe)
	var track: Dictionary = _kerzental_layout(place).get("track", {})
	assert_false(track.is_empty(), "the layout records the track")
	if track.is_empty():
		return
	# The place's disc: every fir round it is farther than the floor's radius.
	var disc: Array[Vector3] = []
	for r in [0.0, 40.0, 80.0, 120.0, 141.0, 160.0]:
		for a in 16:
			var ang := TAU * float(a) / 16.0
			disc.append(place.local_dir(cos(ang) * r, sin(ang) * r, terrain.radius))
	var seen := 0
	for f in _firs_round(terrain, disc):
		seen += 1
		var metres := f.angle_to(place.dir()) * terrain.radius
		assert_gte(metres, KERZENTAL_FLOOR, "a fir stands %.1f m from the place" % metres)
	# The track's line, every 2 m, and the firs of the chunks along it.
	var from: Array = track["from"]
	var bearing := deg_to_rad(float(track["bearing"]))
	var line: Array[Vector3] = []
	var m := 0.0
	while m <= float(track["length"]):
		line.append(place.local_dir(float(from[0]) + sin(bearing) * m, float(from[1]) + cos(bearing) * m, terrain.radius))
		m += 2.0
	var along: Array[Vector3] = []
	for k in range(0, line.size(), 10):
		along.append(line[k])
		for side in [-12.0, 12.0]:
			var e: float = float(from[0]) + sin(bearing) * (k * 2.0) + cos(bearing) * side
			var n: float = float(from[1]) + cos(bearing) * (k * 2.0) - sin(bearing) * side
			along.append(place.local_dir(e, n, terrain.radius))
	var nearest := INF
	for f in _firs_round(terrain, along):
		seen += 1
		for p in line:
			nearest = minf(nearest, f.angle_to(p) * terrain.radius)
	assert_gt(seen, 0, "firs stand round the place and the track at all")
	assert_gte(nearest, TRACK_HALF_WIDTH, "the nearest fir stands %.1f m from the track's line" % nearest)

func test_firs_keep_40_m_off_the_pads():
	var s := SystemRecipe.from_seed(1337)
	var terrain := WorldTerrain.new(s.body(&"p3.m1").recipe)
	var pads := {}
	var landing := _kindl_place(s, &"landing")
	var place := _kindl_place(s, &"kerzental")
	assert_not_null(landing)
	assert_not_null(place)
	if landing == null or place == null:
		return
	pads["landing"] = [landing.dir(), 60.0]
	var at: Array = place.layout().get("pad", {}).get("at", [0.0, -236.0])
	pads["kerzental"] = [place.local_dir(float(at[0]), float(at[1]), terrain.radius), float(place.layout().get("pad", {}).get("radius", 26.0))]
	for id: String in pads:
		var centre: Vector3 = pads[id][0]
		var radius: float = pads[id][1]
		var round_it: Array[Vector3] = []
		var f := SystemDesign.frame_at(centre, 0.0)
		for r in [0.0, radius, radius + 20.0, radius + FIR_OFF_PAD, radius + FIR_OFF_PAD + 10.0]:
			for a in 24:
				var ang := TAU * float(a) / 24.0
				round_it.append((centre + (f.x * cos(ang) + f.z * sin(ang)) * r / terrain.radius).normalized())
		var nearest := INF
		for fir in _firs_round(terrain, round_it):
			nearest = minf(nearest, fir.angle_to(centre) * terrain.radius)
		assert_gte(nearest, radius + FIR_OFF_PAD, "%s: the nearest fir stands %.1f m from its pad's centre" % [id, nearest])

func test_kerzentals_clear_stamps_load_from_the_real_design():
	var s := SystemRecipe.from_seed(1337)
	var design := SystemDesign.for_seed(1337)
	assert_true(design.problems(s).is_empty(), str(design.problems(s)))
	var terrain := WorldTerrain.new(s.body(&"p3.m1").recipe)
	var by_id := {}
	for st in s.body(&"p3.m1").recipe.stamps:
		by_id[st.id] = st
	for id in [&"kerzental_pad_clear", &"landing_clear", &"kerzental_track_0"]:
		assert_true(by_id.has(id), str(id))
		if by_id.has(id):
			assert_eq((by_id[id] as TerrainStamp).kind, TerrainStamp.Kind.CLEAR, str(id))
	if not by_id.has(&"kerzental_track_0"):
		return
	var t: TerrainStamp = by_id[&"kerzental_track_0"]
	assert_almost_eq(t.stretch, 50.0 / 4.0, 0.01)
	assert_almost_eq(t.heading, 60.0, 1e-4)
	assert_eq(t.ground, &"track")
	assert_almost_eq(t.radius, 50.0, 1e-4)

# --- Kerzental's forest belt (Task 6a) -------------------------------------------

func test_kerzental_is_ringed_by_forest():
	var s := SystemRecipe.from_seed(1337)
	var place := _kindl_place(s, &"kerzental")
	assert_not_null(place)
	if place == null:
		return
	var terrain := WorldTerrain.new(s.body(&"p3.m1").recipe)
	var samples: Array[Vector3] = []
	for r in [165.0, 200.0, 250.0, 300.0, 350.0, 395.0]:
		for a in 24:
			var ang := TAU * float(a) / 24.0
			samples.append(place.local_dir(cos(ang) * r, sin(ang) * r, terrain.radius))
	var bearing := deg_to_rad(60.0)
	for step in 70:
		var t := 50.0 + 24.0 * step
		for off: float in [-40.0, -30.0, -20.0, -10.0, 10.0, 20.0, 30.0, 40.0]:
			var e: float = 96.0 + t * sin(bearing) + off * cos(bearing)
			var n: float = 60.0 + t * cos(bearing) - off * sin(bearing)
			samples.append(place.local_dir(e, n, terrain.radius))
	var kept := 0
	var forest := 0
	for d in samples:
		if terrain.slope_at(d) > deg_to_rad(30.0) or terrain.ground_at(d, 0.0) == &"ice" or terrain.stamp_clear(d):
			continue
		kept += 1
		if terrain.in_forest(d, terrain.slope_at(d)):
			forest += 1
	assert_gt(kept, 100, "enough gentle, bare samples (%d)" % kept)
	assert_gte(float(forest) / float(maxi(kept, 1)), 0.7, "%d of %d samples are forest" % [forest, kept])
