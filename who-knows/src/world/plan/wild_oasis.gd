class_name WildOasis
extends RefCounted

## A wild oasis made from a plan's oasis site
## (docs/superpowers/specs/2026-11-19-wadis-land-design.md §9): Wadoo's pieces
## without the town. A spring pool in a basin, a green ring round it, palms in
## clusters, and in about one in three a few old walls half buried in the sand.
## Nobody there and no beacon. Pure: every roll comes from the oasis's own
## generator, so it is the same every visit and on every thread.
##
## Everything is in the place's frame, [east, north] metres from the pool's
## middle, which is the place's own. The stamps are concentric, outer first,
## each wholly inside the flat part of the one before (TerrainStamp's rule), and
## their levels are left for a terrain to work out (WorldPlan does, once).

## The floor: a FLATTEN keeping FLOOR_KEEP of the land's roll, FLOOR_PAST metres
## (drawn) past the green, blending out over FLOOR_EDGE (Wadoo's oasis_floor).
const FLOOR_KEEP := 0.35
const FLOOR_PAST := Vector2(40.0, 70.0)
const FLOOR_EDGE := 150.0
## The green ring: a FLATTEN of ground `grass`, GREEN_RADIUS metres, raised by
## nothing, keeping GREEN_KEEP of the roll the floor left and blending over
## GREEN_EDGE (Wadoo's pool_bank).
const GREEN_RADIUS := Vector2(35.0, 60.0)
const GREEN_KEEP := 0.2
const GREEN_EDGE := 4.0
## The pool's basin: its rim POOL_RADIUS metres (8 to 25 m long before the wobble,
## up to about 32 m with it; spec §9) along its long
## axis, its flat floor POOL_FLOOR of that, POOL_DEPTH.x plus POOL_DEPTH.y a
## metre of rim under the shore, so a small pool's sides are no steeper than a
## big one's are much; its ground `damp`. Task 27a (the owner: "Make wild pools
## natural shapes"): the rim is an ellipse POOL_STRETCH times as long as it is
## wide, on a bearing of its own, wobbled in and out by POOL_WOBBLE of it
## (TerrainStamp's stretch and wobble). The shore round it (Wadoo's pool_shore)
## is a FLATTEN SHORE_PAST past the rim's reach, SHORE_RAISE under the green,
## blending over SHORE_EDGE.
const POOL_RADIUS := Vector2(4.0, 12.5)
const POOL_FLOOR := 0.45
const POOL_DEPTH := Vector2(0.5, 0.06)
const POOL_STRETCH := Vector2(1.0, 1.6)
const POOL_WOBBLE := Vector2(0.15, 0.3)
## A draw that comes out nearly round (the wobble's broad lobes can undo the
## stretch) is stretched UNROUND_STEP times over until its rim's longest
## bearing, of UNROUND_BEARINGS, is POOL_UNROUND times its shortest.
const POOL_UNROUND := 1.3
const UNROUND_STEP := 1.1
const UNROUND_BEARINGS := 36
const SHORE_PAST := 0.4
const SHORE_EDGE := 1.3
const SHORE_RAISE := -0.05
## The water stands this far under the shore (PlaceField's pool `level`), and
## follows it round (the pool's `natural`): nearer the shore than Wadoo's 0.3, so
## no bare bank shows between it and the green (Task 27a).
const WATER_LEVEL := -0.12
## The grass ring's ellipse: its long half axis the green's radius, its short
## GRASS_SHORT of that (Wadoo's is 26 by 36); its tufts start GRASS_INNER past
## the water (Wadoo's 1.5: a wild pool's green comes down to its water).
const GRASS_SHORT := Vector2(0.72, 0.9)
const GRASS_INNER := 0.3
## Palms: PALM_CLUSTERS clusters of PALM_EACH, each cluster's middle
## PALM_NEAR metres past the pool's long half axis, each palm within PALM_SPREAD
## of it, at least PALM_APART from the others and PALM_WET past the rim toward
## it. A palm that finds no room in PALM_TRIES draws is left out.
const PALM_CLUSTERS := Vector2i(2, 4)
const PALM_EACH := Vector2i(2, 4)
const PALM_NEAR := Vector2(3.0, 14.0)
const PALM_SPREAD := 4.0
const PALM_APART := 2.0
const PALM_WET := 1.5
const PALM_TRIES := 8
## The share of oases with ruins: RUIN_RUNS low wall runs (PlaceField's `yards`)
## of RUIN_LEGS legs, each RUIN_LEG metres, turning about square (RUIN_TURN
## radians either way of it), RUIN_HEIGHT tall, half buried; started RUIN_FROM
## of the green's radius out from the pool, and RUIN_RUBBLE heaps of fallen
## brick by them, RUIN_SPREAD across and RUIN_BRICKS bricks each.
const RUINS := 1.0 / 3.0
const RUIN_RUNS := Vector2i(1, 3)
const RUIN_LEGS := Vector2i(1, 3)
const RUIN_LEG := Vector2(3.0, 9.0)
const RUIN_TURN := 0.35
const RUIN_HEIGHT := Vector2(0.5, 1.2)
const RUIN_FROM := Vector2(0.8, 1.6)
const RUIN_RUBBLE := Vector2i(1, 3)
const RUIN_SPREAD := Vector2(3.0, 7.0)
const RUIN_BRICKS := Vector2i(14, 36)
## The most metres anything of a wild oasis reaches from its middle: its floor's
## blend at the widest draw. Its palms keep to the green, and its ruins stand
## well inside the floor (RUIN_FROM of the green, then a few legs). What keeps
## clear of a wild oasis, or of which one keeps clear (the lab's site,
## PlanSites.clear_of_lab), keeps this far from its middle.
const REACH := GREEN_RADIUS.y + FLOOR_PAST.y + FLOOR_EDGE

## The oasis numbered `k` of the world seeded `world_seed`, on `site`, on a world
## `world_radius` metres round: {"place": its PlaceDesign, "stamps": its
## Array[TerrainStamp], outer first, levels NAN; "layout": PlaceField's keys,
## `pool`, `palms`, `grass_ring`, and with ruins `rubble` and `yards`}.
static func make(site: PlanSite, world_seed: int, k: int, world_radius: float) -> Dictionary:
	var rng := WorldSeed.rng(WorldSeed.sub(world_seed, &"wild_oasis"), StringName("o%d" % k))
	var place := PlaceDesign.new()
	place.id = StringName("wild_%d" % k)
	place.lat = rad_to_deg(asin(clampf(site.dir.y, -1.0, 1.0)))
	place.lon = rad_to_deg(atan2(-site.dir.z, site.dir.x))
	place.heading = site.heading
	place.beacon = false
	var pool_r := rng.randf_range(POOL_RADIUS.x, POOL_RADIUS.y)
	var green_r := rng.randf_range(GREEN_RADIUS.x, GREEN_RADIUS.y)
	var floor_r := green_r + rng.randf_range(FLOOR_PAST.x, FLOOR_PAST.y)
	var grass_short := green_r * rng.randf_range(GRASS_SHORT.x, GRASS_SHORT.y)
	var centre := place.dir()
	# The pool's shape (Task 27a), drawn after the floor's, the green's and the
	# grass's own rolls, which keep theirs; the palms' and the ruins' come after.
	var pool := TerrainStamp.new()
	pool.id = StringName("%s_pool" % place.id)
	pool.kind = TerrainStamp.Kind.BASIN
	pool.centre = centre
	pool.radius = pool_r
	pool.floor_radius = pool_r * POOL_FLOOR
	pool.depth = POOL_DEPTH.x + POOL_DEPTH.y * pool_r
	pool.ground = &"damp"
	pool.heading = rng.randf() * 360.0
	var bearing := deg_to_rad(pool.heading)
	pool.axis = place.local_dir(sin(bearing), cos(bearing), world_radius) - centre
	pool.stretch = rng.randf_range(POOL_STRETCH.x, POOL_STRETCH.y)
	pool.wobble = rng.randf_range(POOL_WOBBLE.x, POOL_WOBBLE.y)
	pool.shape()
	_unround(pool, place, world_radius)
	var stamps: Array[TerrainStamp] = []
	var floor_stamp := _flatten(place.id, &"floor", centre, floor_r, FLOOR_EDGE)
	floor_stamp.keep = FLOOR_KEEP
	stamps.append(floor_stamp)
	var green := _flatten(place.id, &"green", centre, green_r, GREEN_EDGE)
	green.keep = GREEN_KEEP
	green.raise = 0.0
	green.ground = &"grass"
	stamps.append(green)
	var shore := _flatten(place.id, &"shore", centre, pool.reach() + SHORE_PAST, SHORE_EDGE)
	shore.raise = SHORE_RAISE
	stamps.append(shore)
	stamps.append(pool)
	var rim := func(at: Vector2) -> float:
		return pool.flat_radius(place.local_dir(at.x, at.y, world_radius))
	var layout := {
		"pool": {"at": [0.0, 0.0], "level": WATER_LEVEL, "natural": true},
		"grass_ring": {"axes": [green_r, grass_short], "inner": GRASS_INNER},
		"palms": _palms(rng, pool_r, green_r, rim),
	}
	if rng.randf() < RUINS:
		_ruins(rng, green_r, layout)
	place.generated_layout = layout
	return {"place": place, "stamps": stamps, "layout": layout}

## Stretches `pool` (a shaped BASIN round `place`) until it is POOL_UNROUND
## from round (or twice POOL_STRETCH's most, which no draw needs).
static func _unround(pool: TerrainStamp, place: PlaceDesign, world_radius: float) -> void:
	while pool.stretch < POOL_STRETCH.y * 2.0:
		var least := INF
		var most := 0.0
		for k in UNROUND_BEARINGS:
			var a := TAU * k / UNROUND_BEARINGS
			var rim := pool.flat_radius(place.local_dir(sin(a), cos(a), world_radius))
			least = minf(least, rim)
			most = maxf(most, rim)
		if most >= least * POOL_UNROUND:
			return
		pool.stretch *= UNROUND_STEP

static func _flatten(id: StringName, part: StringName, centre: Vector3, radius: float, edge: float) -> TerrainStamp:
	var s := TerrainStamp.new()
	s.id = StringName("%s_%s" % [id, part])
	s.kind = TerrainStamp.Kind.FLATTEN
	s.centre = centre
	s.radius = radius
	s.edge = edge
	return s

## The palms, [east, north] each, in clusters round the pool: out of the water
## (PALM_WET past `rim(at)`, the pool's rim toward a point), on the green.
static func _palms(rng: RandomNumberGenerator, pool_r: float, green_r: float, rim: Callable) -> Array:
	var palms := []
	var outer := green_r - PALM_APART
	for c in rng.randi_range(PALM_CLUSTERS.x, PALM_CLUSTERS.y):
		var bearing := rng.randf() * TAU
		var middle := Vector2(sin(bearing), cos(bearing)) * (pool_r + rng.randf_range(PALM_NEAR.x, PALM_NEAR.y))
		for n in rng.randi_range(PALM_EACH.x, PALM_EACH.y):
			for t in PALM_TRIES:
				var turn := rng.randf() * TAU
				var at := middle + Vector2(sin(turn), cos(turn)) * PALM_SPREAD * sqrt(rng.randf())
				var m := at.length()
				if m > outer or m < float(rim.call(at)) + PALM_WET:
					continue
				if palms.any(func(p: Array) -> bool: return at.distance_to(Vector2(p[0], p[1])) < PALM_APART):
					continue
				palms.append([at.x, at.y])
				break
	return palms

## A few old walls half buried, out on the floor round the green, as low wall
## runs (`yards`, each [east, north] points and its `height`) with fallen brick
## (`rubble`) by them.
static func _ruins(rng: RandomNumberGenerator, green_r: float, layout: Dictionary) -> void:
	var runs := []
	var rubble := []
	var bearing := rng.randf() * TAU
	for r in rng.randi_range(RUIN_RUNS.x, RUIN_RUNS.y):
		var way := bearing + rng.randf_range(-0.6, 0.6)
		var at := Vector2(sin(way), cos(way)) * green_r * rng.randf_range(RUIN_FROM.x, RUIN_FROM.y)
		var facing := rng.randf() * TAU
		var points := [[at.x, at.y]]
		for leg in rng.randi_range(RUIN_LEGS.x, RUIN_LEGS.y):
			if leg > 0:
				facing += (PI * 0.5 if rng.randf() < 0.5 else -PI * 0.5) + rng.randf_range(-RUIN_TURN, RUIN_TURN)
			at += Vector2(sin(facing), cos(facing)) * rng.randf_range(RUIN_LEG.x, RUIN_LEG.y)
			points.append([at.x, at.y])
		runs.append({"id": "ruin_%d" % r, "points": points, "height": rng.randf_range(RUIN_HEIGHT.x, RUIN_HEIGHT.y)})
	for h in rng.randi_range(RUIN_RUBBLE.x, RUIN_RUBBLE.y):
		var run: Dictionary = runs[rng.randi_range(0, runs.size() - 1)]
		var by: Array = run["points"][rng.randi_range(0, run["points"].size() - 1)]
		var off := rng.randf() * TAU
		rubble.append({"at": [float(by[0]) + 2.0 * sin(off), float(by[1]) + 2.0 * cos(off)],
			"spread": [rng.randf_range(RUIN_SPREAD.x, RUIN_SPREAD.y), rng.randf_range(RUIN_SPREAD.x, RUIN_SPREAD.y)],
			"count": rng.randi_range(RUIN_BRICKS.x, RUIN_BRICKS.y)})
	layout["yards"] = runs
	layout["rubble"] = rubble
