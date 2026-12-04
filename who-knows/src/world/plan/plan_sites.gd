class_name PlanSites
extends RefCounted

## Finds a world plan's sites (docs/superpowers/specs/2026-11-19-wadis-land-design.md
## §5.4 step 7, §5.5): its oases, its shore ledges and a kept site for each kept
## disc. Run once while the plan is built (WorldPlan.build), after its canyons,
## buttes and kept discs are in; the constants it uses are WorldPlan's.

var plan: WorldPlan

## The near oasis's candidate sites (WorldPlan.oasis_pin): at most NEAR_CAP, as far
## apart as any oasis sites.
const NEAR_SPACING := WorldPlan.OASIS_SPACING
const NEAR_CAP := 4

func _init(p_plan: WorldPlan) -> void:
	plan = p_plan

## How many cells off a dune oasis candidate's cell its hollow is read, on a
## world of `radius`: WorldPlan.OASIS_HOLLOW_REACH in whole cells, at least one.
static func hollow_cells(radius: float) -> int:
	return maxi(1, roundi(WorldPlan.OASIS_HOLLOW_REACH / CubeSphere.edge_m(radius, PlanMap.PLAN_DEPTH)))

## The mean of the base `hollow` cells off corner k each way along its face's
## grid, for a candidate within that of a face's edge: read from the map, so
## across the edge, each way `hollow` times the corner's own cell side along it
## (as the corners `hollow` off are, on the face).
func _around_over_edges(dirs: PackedVector3Array, k: int, hollow: int) -> float:
	var at := dirs[k]
	var sum := 0.0
	for next: Vector3 in [dirs[k + 1], dirs[k + PlanMap.SIDE]]:
		var way := (next - at * at.dot(next)).normalized()
		var angle := hollow * at.angle_to(next)
		for side: float in [-1.0, 1.0]:
			sum += plan.map.at(WorldPlan.S_BASE, (at * cos(angle) + way * (side * sin(angle))).normalized())
	return 0.25 * sum

## Lists the plan's sites (§5.4 step 7). `cv` is the map's base, shore, dunes,
## mountain and plateau fields by corner (corner_values). Candidates are cells,
## weighed from their corners alone: oases among every SITE_STRIDEth cell each
## way (sites lie thousands of metres apart), shore sites among the land cells
## beside a sea's. A candidate is ranked (see OASIS_FAVOUR and the constants
## round it), then the best first are looked at closely (_site_at) one at a
## time and kept if they pass and keep their distance from those kept: the
## cells' worth is weighed once, the exact work done for a few. Each kind is
## listed best first by its rank, its exact level in it. A KEPT site is added for
## each kept disc, and each oasis is given a seeded heading.
func list(recipe: WorldRecipe, dirs: PackedVector3Array, cv: Array[PackedFloat32Array]) -> Array[PlanSite]:
	var sites: Array[PlanSite] = []
	var radius := recipe.radius_m
	var edge := CubeSphere.edge_m(radius, PlanMap.PLAN_DEPTH)
	var base := cv[WorldPlan.S_BASE]
	var shore := cv[WorldPlan.S_SHORE]
	var dunes := cv[WorldPlan.S_DUNES]
	var mountain := cv[WorldPlan.S_MOUNTAIN]
	var up := PlanMap.SIDE
	var cells := CubeSphere.FACES * PlanMap.CELLS * PlanMap.CELLS
	assert(cells <= 32768, "_sort_key holds a cell number in 15 bits")
	# By cell, what ranking the candidates found: its rank and its cell-wide level.
	var rank := PackedFloat32Array()
	rank.resize(cells)
	var wide := PackedFloat32Array()
	wide.resize(cells)
	var oases := PackedFloat64Array()
	var shores := PackedFloat64Array()
	# The rise across a cell that is a level of 1.
	var steep := WorldPlan.SITE_ROUGH_SLOPE * edge
	var hollow := hollow_cells(radius)
	var c := -1
	for face in CubeSphere.FACES:
		for j in PlanMap.CELLS:
			var row := (face * up + j) * up
			for i in PlanMap.CELLS:
				c += 1
				if j % WorldPlan.SITE_STRIDE != 0 or i % WorldPlan.SITE_STRIDE != 0:
					continue
				var k := row + i
				var s := 0.25 * (shore[k] + shore[k + 1] + shore[k + up] + shore[k + up + 1])
				if s < WorldPlan.OASIS_SHORE_MIN:
					continue
				var a := base[k]
				var b := base[k + 1]
				var d := base[k + up]
				var e := base[k + up + 1]
				var spread := maxf(maxf(a, b), maxf(d, e)) - minf(minf(a, b), minf(d, e))
				if spread > steep * WorldPlan.OASIS_LEVEL_MAX:
					continue
				var m := maxf(maxf(mountain[k], mountain[k + 1]), maxf(mountain[k + up], mountain[k + up + 1]))
				var favours := int(m > 0.0) + int(s <= WorldPlan.OASIS_COAST) + int(plan.shapes.canyon_floor_low(c) < INF)
				var mean := 0.25 * (a + b + d + e)
				var dune := 0.25 * (dunes[k] + dunes[k + 1] + dunes[k + up] + dunes[k + up + 1])
				if dune >= WorldPlan.DUNES_FROM:
					var around: float
					if i >= hollow and j >= hollow and i < PlanMap.CELLS - hollow and j < PlanMap.CELLS - hollow:
						around = 0.25 * (base[k - hollow] + base[k + hollow] + base[k - hollow * up] + base[k + hollow * up])
					else:
						around = _around_over_edges(dirs, k, hollow)
					favours += int(mean <= around - WorldPlan.OASIS_HOLLOW)
				wide[c] = spread / steep
				rank[c] = wide[c] + WorldPlan.OASIS_LOW_RANK * clampf((mean + WorldPlan.BASE_ROLL) / (2.0 * WorldPlan.BASE_ROLL), 0.0, 1.0) \
					- WorldPlan.OASIS_FAVOUR * favours
				oases.append(_sort_key(rank[c], c))
	if plan.sea_level > -INF:
		var near := PackedInt32Array()
		near.resize(4)
		# 2 for a sea's cells, 1 for any other looked at.
		var listed := PackedByteArray()
		listed.resize(cells)
		listed.fill(0)
		for sea: Dictionary in plan.shapes.seas:
			for w: int in sea.cells:
				listed[w] = 2
		for sea: Dictionary in plan.shapes.seas:
			for w: int in sea.cells:
				plan._cell_neighbours(w, near)
				for o in near:
					if listed[o] != 0:
						continue
					listed[o] = 1
					var k := WorldPlan._first_corner(o)
					var s := 0.25 * (shore[k] + shore[k + 1] + shore[k + up] + shore[k + up + 1])
					if s <= 0.0 or s > WorldPlan.SHORE_SITE_REACH * 1.5:
						continue
					var spread := maxf(maxf(base[k], base[k + 1]), maxf(base[k + up], base[k + up + 1])) \
						- minf(minf(base[k], base[k + 1]), minf(base[k + up], base[k + up + 1]))
					if spread > steep * WorldPlan.SHORE_LEVEL_MAX:
						continue
					wide[o] = spread / steep
					rank[o] = wide[o]
					shores.append(_sort_key(rank[o], o))
	var rng := WorldSeed.rng(recipe.seed, &"plan_sites")
	# On a world pinning a near oasis (WorldPlan.oasis_pin), the sites within the
	# most it gives way to are looked at first, kept off the mountain's flank, so
	# the plan's first wild oasis has somewhere to stand.
	var seed_sites: Array[PlanSite] = []
	var pin := WorldPlan.oasis_pin(recipe)
	if not pin.is_empty():
		var near_keys := PackedFloat64Array()
		for key in oases:
			if WorldPlan._cell_centre(_cell_of_key(key), dirs).angle_to(pin.dir) * radius <= WorldPlan.OASIS_NEAR_GIVE:
				near_keys.append(key)
		seed_sites = _pick(near_keys, rank, wide, dirs, PlanSite.Kind.OASIS, NEAR_SPACING, NEAR_CAP, radius, [], true)
	for site: PlanSite in _pick(oases, rank, wide, dirs, PlanSite.Kind.OASIS, WorldPlan.OASIS_SPACING,
			plan.dials.oases + WorldPlan.OASIS_EXTRA, radius, seed_sites):
		site.heading = rng.randf_range(0.0, 360.0)
		sites.append(site)
	for site: PlanSite in _pick(shores, rank, wide, dirs, PlanSite.Kind.SHORE, WorldPlan.SHORE_SPACING, WorldPlan.SHORE_MAX, radius):
		site.heading = _facing_sea(site.dir, radius)
		sites.append(site)
	for keep: Dictionary in recipe.keeps:
		var site := PlanSite.new()
		site.kind = PlanSite.Kind.KEPT
		site.dir = keep.dir
		site.radius = keep.radius
		site.heading = float(keep.get("heading", 0.0))
		sites.append(site)
	if plan.lab_site != null:
		sites.append(plan.lab_site)
	return sites

## The lab's site on canyon `c` (a record as PlanCanyons.shape_of makes, on a world
## of `radius`, the ground there `height(d)` metres over the radius at the unit
## direction d), or null if it has none (the smaller WADIS spec §7): a stretch
## WorldPlan.LAB_WALL long of one of its walls' feet, its middle LAB_SITE_FROM to
## LAB_HIDDEN less half the stretch from the head, every LAB_SITE_STEP, where the
## rim stands LAB_WALL_HEIGHT or more over the floor all along it; and beside it,
## LAB_SKY_GAP in from the foot, a circle LAB_SKY across on the open floor (the
## floor is level across the canyon, and the walls rise from its edge). Of those,
## the one whose floor falls least over the circle (ties: nearest the head), on
## the side whose wall stands taller, if its wall (the most the ground stands over
## the floor within the walls' reach, every LAB_SITE_STEP along the stretch at its
## least) is LAB_WALL_HEIGHT or more; else the next.
static func lab_site_of(c: Dictionary, height: Callable, radius: float) -> PlanSite:
	var path: PackedVector3Array = c.path
	var bed: PackedFloat32Array = c.floor
	var half: PackedFloat32Array = c.half_floor
	var rim: PackedFloat32Array = c.rim
	var along := WorldPlan._along(path, radius)
	var length := along[along.size() - 1]
	var wall := WorldPlan.LAB_WALL
	var sky := WorldPlan.LAB_SKY
	# Each middle as Vector2(the floor's fall over the circle, metres from the head).
	var middles: Array[Vector2] = []
	var m := WorldPlan.LAB_SITE_FROM
	while m <= minf(WorldPlan.LAB_HIDDEN, length) - 0.5 * wall:
		var low := INF
		var s := m - 0.5 * wall
		while s <= m + 0.5 * wall + 0.01:
			low = minf(low, _at(along, rim, s))
			s += WorldPlan.LAB_SITE_STEP
		if low >= WorldPlan.LAB_WALL_HEIGHT and _at(along, half, m) >= WorldPlan.LAB_SKY_GAP + sky:
			middles.append(Vector2(absf(_at(along, bed, m - 0.5 * sky) - _at(along, bed, m + 0.5 * sky)), m))
		m += WorldPlan.LAB_SITE_STEP
	middles.sort()
	for at in middles:
		var best := -INF
		var best_side := 0.0
		for side: float in [1.0, -1.0]:
			var least := INF
			var s := at.y - 0.5 * wall
			while s <= at.y + 0.5 * wall + 0.01:
				least = minf(least, _wall_height(c, along, s, side, height, radius))
				s += WorldPlan.LAB_SITE_STEP
			if least > best:
				best = least
				best_side = side
		if best < WorldPlan.LAB_WALL_HEIGHT:
			continue
		var site := PlanSite.new()
		site.kind = PlanSite.Kind.LAB
		site.dir = _across(path, along, at.y, best_side * _at(along, half, at.y), radius)
		site.wall_from = _across(path, along, at.y - 0.5 * wall, best_side * _at(along, half, at.y - 0.5 * wall), radius)
		site.wall_to = _across(path, along, at.y + 0.5 * wall, best_side * _at(along, half, at.y + 0.5 * wall), radius)
		site.wall_height = best
		site.sky_centre = _across(path, along, at.y,
			best_side * (_at(along, half, at.y) - WorldPlan.LAB_SKY_GAP - 0.5 * sky), radius)
		site.radius = maxf(0.5 * wall, WorldPlan.LAB_SKY_GAP + sky)
		site.level = minf(at.x / sky / WorldPlan.SITE_ROUGH_SLOPE, 1.0)
		var frame := SystemDesign.frame_at(site.dir, 0.0)
		var out := site.sky_centre - site.dir
		site.heading = fposmod(rad_to_deg(atan2(out.dot(frame.x), -out.dot(frame.z))), 360.0)
		return site
	return null

## `values` (by path point, whose metres from the head are `along`) at `metres`
## from the head, straight between the points either side.
static func _at(along: PackedFloat64Array, values: PackedFloat32Array, metres: float) -> float:
	var s := 0
	while s < along.size() - 2 and along[s + 1] < metres:
		s += 1
	var span := along[s + 1] - along[s]
	return lerpf(values[s], values[s + 1], clampf((metres - along[s]) / span, 0.0, 1.0) if span > 0.0 else 0.0)

## The unit direction `off` metres across `path` (whose metres from the head by
## point are `along`; positive to the side path[k].cross(the way on) points) from
## its point `metres` from the head.
static func _across(path: PackedVector3Array, along: PackedFloat64Array, metres: float, off: float,
		radius: float) -> Vector3:
	var s := 0
	while s < along.size() - 2 and along[s + 1] < metres:
		s += 1
	var p := PlanCanyons.path_at(path, metres, radius)
	var way := (path[s + 1] - path[s]).normalized()
	var side := p.cross(way).normalized()
	var a := absf(off) / radius
	return (p * cos(a) + side * (signf(off) * sin(a))).normalized()

## How tall canyon `c`'s wall stands on `side` (1 or -1, as _across) `metres` from
## the head (`along` its path's metres by point): the most the ground (`height`)
## stands over the floor there, read every LAB_SITE_STEP from the floor's edge out
## to where the walls end and a step past.
static func _wall_height(c: Dictionary, along: PackedFloat64Array, metres: float, side: float,
		height: Callable, radius: float) -> float:
	var half := _at(along, c.half_floor, metres)
	var top := half + _at(along, c.rim, metres) * WorldPlan.CANYON_WALL_RUN + WorldPlan.LAB_SITE_STEP
	var floor_h := _at(along, c.floor, metres)
	var most := -INF
	var out := half
	while out <= top:
		most = maxf(most, float(height.call(_across(c.path, along, metres, side * out, radius))) - floor_h)
		out += WorldPlan.LAB_SITE_STEP
	return most

## A sort key for candidate cell `c` of rank `rank`: ascending is rank order,
## ties by cell (_cell_of_key undoes it). Exact in a double.
static func _sort_key(rank: float, c: int) -> float:
	return floorf((rank + 4.0) * 10000.0) * 32768.0 + c

static func _cell_of_key(key: float) -> int:
	return int(key) % 32768

## The sites of `kind` among the candidates `keys` (_sort_key), at most `cap`,
## at least `spacing` metres apart: the best candidate that passes a close look
## (_site_at), then the best that does and is clear of it, and so on. Listed
## best first by rank, with the exact level in place of the cell-wide `wide`.
func _pick(keys: PackedFloat64Array, rank: PackedFloat32Array, wide: PackedFloat32Array, dirs: PackedVector3Array,
		kind: PlanSite.Kind, spacing: float, cap: int, radius: float, kept: Array[PlanSite] = [],
		off_flank := false) -> Array[PlanSite]:
	keys.sort()
	# Past this cosine two directions are nearer than `spacing` (a hair more).
	var near := cos(minf(spacing * 1.001 / radius, PI))
	# `kept` sites already stand, counted and kept clear of; `off_flank` asks the
	# ground clear of a range's flank too.
	var out: Array[PlanSite] = kept.duplicate()
	var fields := PackedFloat64Array()
	fields.resize(WorldPlan.S_SIZE)
	for key in keys:
		if out.size() >= cap:
			break
		var c := _cell_of_key(key)
		var mid := WorldPlan._cell_centre(c, dirs)
		var clear := true
		for other in out:
			if mid.dot(other.dir) > near:
				clear = false
				break
		if not clear:
			continue
		if off_flank and not _off_flank(mid, radius):
			continue
		var level := _site_at(mid, c, kind, radius, fields)
		if level < 0.0:
			continue
		var site := PlanSite.new()
		site.kind = kind
		site.dir = mid
		site.radius = WorldPlan.SITE_RADIUS
		site.level = level
		site.rank = rank[c] - wide[c] + level
		out.append(site)
	out.sort_custom(func(a: PlanSite, b: PlanSite) -> bool: return a.rank < b.rank)
	return out

## True if `mid` and the ring of points SITE_RADIUS round it stand off a range's flank.
func _off_flank(mid: Vector3, radius: float) -> bool:
	if not plan.off_flank(mid):
		return false
	for n in 8:
		if not plan.off_flank(WorldPlan._toward(mid, WorldPlan.SITE_RADIUS / radius, n * TAU / 8.0)):
			return false
	return true

## The level of a site of `kind` at `mid`, the middle of cell number `c`, or -1
## if there can be none there: the ground is not what that kind needs (OASIS:
## dune or gravel ground OASIS_SHORE_MIN or more from the water; SHORE: land 0
## to SHORE_SITE_REACH from it), a kept disc is within SITE_RADIUS, a butte's
## reach within SITE_RADIUS and BUTTE_SITE_CLEAR, a canyon's walls or foothills
## reach it or the ring of points SITE_RADIUS round it, or its level is over the
## kind's most. `fields` is scratch, S_SIZE long.
func _site_at(mid: Vector3, c: int, kind: PlanSite.Kind, radius: float, fields: PackedFloat64Array) -> float:
	plan.map.sample(mid, fields, WorldPlan.LAND_FIELDS, WorldPlan.S_FOOTHILL)
	if fields[WorldPlan.S_FOOTHILL] > 0.0:
		return -1.0
	var metres := fields[WorldPlan.S_SHORE]
	var land := WorldPlan.land_in(fields)
	var most: float
	if kind == PlanSite.Kind.OASIS:
		if (land != WorldPlan.Land.DUNES and land != WorldPlan.Land.PLAINS) or metres < WorldPlan.OASIS_SHORE_MIN:
			return -1.0
		most = WorldPlan.OASIS_LEVEL_MAX
	else:
		if metres <= 0.0 or metres > WorldPlan.SHORE_SITE_REACH:
			return -1.0
		most = WorldPlan.SHORE_LEVEL_MAX
	if not _clear_of_sites(mid, WorldPlan.SITE_RADIUS, radius) or plan.shapes.canyon_at(mid, c).x < INF \
			or not plan.shapes.clear_of_buttes(mid, WorldPlan.SITE_RADIUS + WorldPlan.BUTTE_SITE_CLEAR):
		return -1.0
	if not clear_of_lab(plan, mid, WildOasis.REACH if kind == PlanSite.Kind.OASIS else WorldPlan.SITE_RADIUS):
		return -1.0
	var angle := WorldPlan.SITE_RADIUS / radius
	var near_canyon := plan.shapes.canyon_floor_low(c) < INF
	var base := fields[WorldPlan.S_BASE]
	var worst := 0.0
	for n in 8:
		var d := WorldPlan._toward(mid, angle, n * TAU / 8.0)
		if near_canyon and plan.shapes.canyon_at(d, plan.map.cell_number(d)).x < INF:
			return -1.0
		if plan.map.at(WorldPlan.S_FOOTHILL, d) > 0.0:
			return -1.0
		worst = maxf(worst, absf(plan.map.at(WorldPlan.S_BASE, d) - base))
	var level := minf(worst / WorldPlan.SITE_RADIUS / WorldPlan.SITE_ROUGH_SLOPE, 1.0)
	return level if level <= most else -1.0

## True if nothing `reach` metres round `d` comes within WorldPlan.LAB_CLEAR of
## `plan`'s lab site (its own reach and all), or it has none: what anything the
## plan or a place puts down keeps (the smaller WADIS spec §7).
static func clear_of_lab(plan: WorldPlan, d: Vector3, reach: float) -> bool:
	var lab := plan.lab_site
	return lab == null or d.angle_to(lab.dir) * plan.shapes.radius_m >= lab.radius + WorldPlan.LAB_CLEAR + reach

## True if `d`, and a disc of `margin` metres round it, is clear of every kept
## disc's radius and blend.
func _clear_of_sites(d: Vector3, margin: float, radius: float) -> bool:
	for n in plan._keep_dirs.size():
		if d.angle_to(plan._keep_dirs[n]) * radius - margin < plan._keep_radius[n] + plan._keep_blend[n]:
			return false
	return true

## The heading, degrees clockwise from north (as PlaceDesign.heading), toward the
## sea from `at`: the way the shore's metres fall off most steeply over 300 m
## either way.
func _facing_sea(at: Vector3, radius: float) -> float:
	var frame := SystemDesign.frame_at(at, 0.0)
	var east := frame.x
	var north := -frame.z
	var angle := 300.0 / radius
	var e := plan.nearest_shore_m((at * cos(angle) - east * sin(angle)).normalized()) \
		- plan.nearest_shore_m((at * cos(angle) + east * sin(angle)).normalized())
	var n := plan.nearest_shore_m((at * cos(angle) - north * sin(angle)).normalized()) \
		- plan.nearest_shore_m((at * cos(angle) + north * sin(angle)).normalized())
	return fposmod(rad_to_deg(atan2(e, n)), 360.0)
