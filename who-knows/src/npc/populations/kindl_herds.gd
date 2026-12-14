class_name KindlHerds
extends RefCounted

## Kindl's deer herds (docs/superpowers/specs/2026-12-13-kindl-wildlife-design.md §4), as a pure recipe:
## the same world makes the same herds. The moon is cut into cells of about CELL m (latitude bands, each
## split into as many cells of longitude as fit), and a cell whose jittered middle stands in a forest
## (WorldTerrain.in_forest, and again at points about FOREST_RING m round it) holds a herd with chance
## FOREST_CHANCE: a stag with does, a few does with their yearlings, or a lone stag. Each herd is a
## site of its own (KindlDeerSite) with its own tangent frame, so nothing here is an engine position.
## The cell's key and a member's index make its record's id, stable for good: a deer killed stays dead
## in the ledger.

const SITE_PREFIX := "kindl_deer"
const STAG := &"deer_stag"
const DOE := &"deer_doe"
const CELL := 450.0
## Cells nearer the poles than this are left out (the cube-face terrain's seams meet there).
const MAX_LAT := 84.0
const FOREST_CHANCE := 0.5
const FOREST_RING := 70.0
const FOREST_RING_NEEDED := 2
## A herd's size, and how often it is a stag alone and how often a stag leads.
const SIZE := Vector2i(2, 6)
const LONE_STAG := 0.15
const STAG_LEADS := 0.55
## A member's home, m from its herd's middle.
const SPREAD := Vector2(3.0, 11.0)

## How many bands of latitude cover a world of `radius`.
static func bands(radius: float, cell := CELL) -> int:
	return maxi(1, roundi(PI * radius / cell))

## The latitude, degrees, of the middle of band `i`.
static func lat_of(i: int, n: int) -> float:
	return -90.0 + (float(i) + 0.5) * 180.0 / float(n)

## How many cells of longitude band at `lat` holds.
static func lons(lat: float, radius: float, cell := CELL) -> int:
	return maxi(1, roundi(TAU * radius * cos(deg_to_rad(lat)) / cell))

## A number in [0, 1) that is the cell's own for `k`.
static func unit(i: int, j: int, k: int, salt := SITE_PREFIX) -> float:
	# Godot's String.hash changes mostly its high bits between near strings: a generator seeded by it mixes them
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s:%d:%d:%d" % [salt, i, j, k])
	return rng.randf()

static func key_of(i: int, j: int) -> String:
	return "%d_%d" % [i, j]

static func site_id(i: int, j: int) -> StringName:
	return StringName("%s:%s" % [SITE_PREFIX, key_of(i, j)])

## The cell holding `dir` (a unit direction from the world's middle, universe axes).
static func cell_at(dir: Vector3, radius: float, cell := CELL) -> Vector2i:
	var lat := rad_to_deg(asin(clampf(dir.y, -1.0, 1.0)))
	var lon := rad_to_deg(atan2(-dir.z, dir.x))
	var n := bands(radius, cell)
	var i := clampi(floori((lat + 90.0) / 180.0 * float(n)), 0, n - 1)
	var m := lons(lat_of(i, n), radius, cell)
	var j := posmod(floori((lon + 180.0) / 360.0 * float(m)), m)
	return Vector2i(i, j)

## Every cell whose middle may lie within `reach` m of `dir`, for a world of `radius`.
static func cells_near(dir: Vector3, reach: float, radius: float, cell := CELL) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var n := bands(radius, cell)
	var here := cell_at(dir, radius, cell)
	var span := ceili(reach / cell) + 1
	for i in range(maxi(0, here.x - span), mini(n - 1, here.x + span) + 1):
		var lat := lat_of(i, n)
		if absf(lat) > MAX_LAT:
			continue
		var m := lons(lat, radius, cell)
		# how many cells of this band span `reach` along its parallel
		var across := ceili(reach / (TAU * radius * maxf(cos(deg_to_rad(lat)), 0.01) / float(m))) + 1
		across = mini(across, m / 2)
		for dj in range(-across, across + 1):
			var j := posmod(_band_lon(dir, i, n, radius, cell) + dj, m)
			var at := Vector2i(i, j)
			if not out.has(at):
				out.append(at)
	return out

static func _band_lon(dir: Vector3, i: int, n: int, radius: float, cell := CELL) -> int:
	var lon := rad_to_deg(atan2(-dir.z, dir.x))
	var m := lons(lat_of(i, n), radius, cell)
	return posmod(floori((lon + 180.0) / 360.0 * float(m)), m)

## The middle of cell (i, j), jittered a little inside it: [latitude, longitude] degrees.
static func middle(i: int, j: int, radius: float, cell := CELL, salt := SITE_PREFIX) -> Vector2:
	var n := bands(radius, cell)
	var lat := lat_of(i, n)
	var m := lons(lat, radius, cell)
	var dlat := 180.0 / float(n)
	var dlon := 360.0 / float(m)
	return Vector2(lat + (unit(i, j, 0, salt) - 0.5) * 0.8 * dlat,
		-180.0 + (float(j) + 0.5 + (unit(i, j, 1, salt) - 0.5) * 0.8) * dlon)

## The herd of cell (i, j), or {} when it holds none: {key, lat, lon, members: [{species, seed, home}]},
## homes flat in the herd's own frame (x east, z south, y 0). Asks `terrain` where the forest is.
static func herd(terrain: WorldTerrain, i: int, j: int) -> Dictionary:
	var at := middle(i, j, terrain.radius)
	if absf(at.x) > MAX_LAT or unit(i, j, 2) >= FOREST_CHANCE:
		return {}
	var dir := SystemDesign.dir_of(at.x, at.y)
	if not _forest(terrain, dir) or not terrain.dry_enough(dir):
		return {}
	# the middle must be well inside it: most of a ring of points round it stand in the forest too
	var frame := SystemDesign.frame_at(dir, 0.0)
	var angle := FOREST_RING / terrain.radius
	var inside := 0
	for k in 4:
		var way := frame * Vector3(cos(TAU * k / 4.0), 0.0, sin(TAU * k / 4.0))
		var ring := (dir * cos(angle) + way * sin(angle)).normalized()
		if _forest(terrain, ring):
			inside += 1
	if inside < FOREST_RING_NEEDED:
		return {}
	var count := SIZE.x + int(unit(i, j, 3) * float(SIZE.y - SIZE.x + 1))
	var lone := unit(i, j, 4) < LONE_STAG
	if lone:
		count = 1
	var stag_leads := lone or unit(i, j, 5) < STAG_LEADS
	var members: Array[Dictionary] = []
	for k in count:
		var species := STAG if (k == 0 and stag_leads) else DOE
		var way := unit(i, j, 10 + k * 3) * TAU
		var far := lerpf(SPREAD.x, SPREAD.y, unit(i, j, 11 + k * 3))
		members.append({"species": species, "seed": int(unit(i, j, 100 + k) * 16777216.0),
			"home": Vector3(cos(way) * far, 0.0, -sin(way) * far)})
	return {"key": key_of(i, j), "lat": at.x, "lon": at.y, "members": members}

static func _forest(terrain: WorldTerrain, dir: Vector3) -> bool:
	return terrain.in_forest(dir, terrain.slope_at(dir))

## The herd's records, for site id `site`; each deer's id is `deer:<cell key>:<n>`.
static func records(herd_data: Dictionary, site: StringName) -> Array[NpcRecord]:
	var out: Array[NpcRecord] = []
	var members: Array = herd_data.get("members", [])
	for k in members.size():
		var m: Dictionary = members[k]
		out.append(NpcRecord.make(StringName("deer:%s:%d" % [herd_data["key"], k]), m["species"], site, m["home"],
			int(m["seed"]), 0))
	return out
