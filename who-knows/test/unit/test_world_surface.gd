extends GutTest

## A world's surface (the world scale spec §5): which chunks are drawn for where you are, and the node that streams them.

const R := 60000.0
const RELIEF := 1200.0

var _depth := CubeSphere.depth_for(R)

func _leaves(altitude: float, was := {}) -> Array:
	return WorldSurface.select(R, RELIEF, _depth, Vector3.UP * (R + altitude), was, {})

func test_from_far_off_a_world_is_a_few_coarse_chunks():
	var leaves: Array[Vector4i] = _leaves(R * 9.0)[0]
	assert_between(leaves.size(), 1, 24)
	for k in leaves:
		assert_lte(k.y, 1)

func test_on_the_ground_the_finest_chunk_is_under_you():
	var leaves: Array[Vector4i] = _leaves(2.0)[0]
	assert_true(leaves.has(CubeSphere.key_for(Vector3.UP, _depth)))

func test_the_chunk_count_stays_in_budget_at_every_height():
	# These are chunks BUILT (leaves selected); the spec's binding budget is chunks IN VIEW (~150, spec §5.6), about a third.
	for altitude in [2.0, 1000.0, 10000.0, 100000.0]:
		var n: int = (_leaves(altitude)[0] as Array).size()
		gut.p("%.0f m up: %d chunks built" % [altitude, n])
		assert_lte(n, 500, "%.0f m up" % altitude)

func test_nothing_behind_the_horizon_is_chosen():
	for k: Vector4i in _leaves(100.0)[0]:
		var b := CubeSphere.node_bound(k, R, RELIEF)
		assert_gt((b[0] as Vector3).normalized().dot(Vector3.UP), 0.0, "%s is on the far side" % k)

func test_leaves_never_overlap():
	var leaves: Array[Vector4i] = _leaves(300.0)[0]
	var set := {}
	for k in leaves:
		set[k] = true
	for k in leaves:
		var p := k
		while p.y > 0:
			p = CubeSphere.parent(p)
			assert_false(set.has(p), "%s and its ancestor %s are both leaves" % [k, p])

func test_a_split_node_stays_split_until_merge():
	# A node between SPLIT and MERGE edges away splits only if it already was.
	var key := Vector4i(2, 4, 8, 8)
	var b := WorldSurface.bound_of(key, R, RELIEF, {})
	var edge := CubeSphere.edge_m(R, key.y)
	var ground: Vector3 = b[2]
	var chord: float = b[3]
	var at := ground + ground.normalized() * (chord + edge * (WorldSurface.SPLIT + WorldSurface.MERGE) * 0.5)
	var fresh: Dictionary = WorldSurface.select(R, RELIEF, _depth, at, {}, {})[1]
	assert_false(fresh.has(key), "not split from fresh")
	var kept: Dictionary = WorldSurface.select(R, RELIEF, _depth, at, {key: true}, {})[1]
	assert_true(kept.has(key), "kept split")

func test_selection_from_the_centre_is_sane():
	var sel := WorldSurface.select(R, RELIEF, _depth, Vector3.ZERO, {}, {})
	for k: Vector4i in sel[0]:
		assert_lte(k.y, _depth)
	assert_eq(WorldSurface.horizon_reach(R, -RELIEF * 0.5, RELIEF * 0.5, 0.0), INF)

func test_height_at_callable_is_honoured():
	# With a height callable providing +500 m, focus at R + 502 m sees the finest
	# chunk under an off-grid direction as a leaf; without the callable an ancestor
	# stays a leaf (because the ground is then 502 m away, within SPLIT * edge).
	var dir := Vector3(0.31, 0.9, 0.22).normalized()
	var at := dir * (R + 502.0)
	var height_at_func := func(_d: Vector3) -> float: return 500.0
	var key := CubeSphere.key_for(dir, _depth)
	var with_height: Array[Vector4i] = WorldSurface.select(R, RELIEF, _depth, at, {}, {}, height_at_func)[0]
	assert_true(with_height.has(key), "finest chunk is a leaf with height callable")
	var without_height: Array[Vector4i] = WorldSurface.select(R, RELIEF, _depth, at, {}, {})[0]
	assert_false(without_height.has(key), "finest chunk is an ancestor leaf without height callable")

func test_bounds_cache_respects_height_at():
	# A bounds dictionary filled without height_at and later read with one must
	# recompute ground; the lifted ground point (R + 500) is much closer.
	var bounds := {}
	var dir := Vector3(0.31, 0.9, 0.22).normalized()
	var at := dir * (R + 502.0)
	var key := CubeSphere.key_for(dir, _depth)
	var height_at_func := func(_d: Vector3) -> float: return 500.0
	# Fill cache without height_at
	WorldSurface.select(R, RELIEF, _depth, at, {}, bounds)
	# Use same bounds with height_at; ground should be lifted and key should be a leaf
	var with_height: Array[Vector4i] = WorldSurface.select(R, RELIEF, _depth, at, {}, bounds, height_at_func)[0]
	assert_true(with_height.has(key), "finest chunk is a leaf when bounds are reused with height_at")

# --- the plan's bounds (the wadis land spec §8.3) -------------------------------

## WADIS (1337's p3), its plan built once for all of these.
var _wadis_recipe: WorldRecipe

func _wadis() -> WorldRecipe:
	if _wadis_recipe == null:
		_wadis_recipe = SystemRecipe.from_seed(1337).body(&"p3").recipe
	return _wadis_recipe

static func _random_dir(rng: RandomNumberGenerator) -> Vector3:
	while true:
		var v := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))
		if v.length() > 0.1 and v.length() <= 1.0:
			return v.normalized()
	return Vector3.UP

## `per` foci at each of `altitudes` metres over the surface (the ground, or the
## sea): over the highest and the lowest of 4,000 directions tried (a range, the
## sea), the rest anywhere, by a fixed seed.
func _focuses(t: WorldTerrain, altitudes: Array, per: int) -> Array[Vector3]:
	var rng := RandomNumberGenerator.new()
	rng.seed = 811
	var high := Vector3.UP
	var low := Vector3.UP
	var most := -INF
	var least := INF
	for i in 4000:
		var d := _random_dir(rng)
		var h := t.height_at(d)
		if h > most:
			most = h
			high = d
		if h < least:
			least = h
			low = d
	var out: Array[Vector3] = []
	for altitude: float in altitudes:
		for i in per:
			var d := high if i == 0 else low if i == 1 else _random_dir(rng)
			out.append(d * (t.radius + t.surface_at(d) + altitude))
	return out

## Directions of `n` points on the surface (the ground, or the water over it) in
## sight from `focus` by the horizon the cull itself assumes: the way there never
## dips under the lowest ground, the plan's least or the lowest point tried if
## that is lower. Tried evenly over the cap a point as high as the plan's most
## could be seen in, eight times `n` of them; the farthest in sight kept, where
## a cull that bounds too little would first leave ground out.
func _ground_in_sight(t: WorldTerrain, focus: Vector3, n: int) -> Array[Vector3]:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(focus.x * 7.0 + focus.y * 13.0 + focus.z)
	var up := focus.normalized()
	var a := up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized()
	var b := up.cross(a)
	var high := t.radius + t.highest
	var low := t.radius + t.lowest
	var cap := PI if focus.length() <= low else acos(low / focus.length()) + acos(low / high)
	var tried: Array[Vector3] = []
	var lowest := t.lowest
	for i in n * 8:
		var c := rng.randf_range(cos(cap), 1.0)
		var phi := rng.randf() * TAU
		var d := (up * c + (a * cos(phi) + b * sin(phi)) * sqrt(maxf(1.0 - c * c, 0.0))).normalized()
		var h := t.height_at(d)
		lowest = minf(lowest, h)
		tried.append(d * (t.radius + maxf(h, t.sea_level)))
	var ball := t.radius + lowest
	var seen: Array[Vector3] = []
	for p in tried:
		var way := p - focus
		var s := clampf(-focus.dot(way) / way.length_squared(), 0.0, 1.0)
		if (focus + way * s).length() >= ball:
			seen.append(p)
	seen.sort_custom(func(p: Vector3, q: Vector3) -> bool:
		return p.distance_squared_to(focus) > q.distance_squared_to(focus))
	var out: Array[Vector3] = []
	for p in seen.slice(0, n):
		out.append(p.normalized())
	return out

static func _set_of(keys: Array) -> Dictionary:
	var out := {}
	for k: Vector4i in keys:
		out[k] = true
	return out

## Whether some node in `drawn` (a set of leaves) holds the direction `d`.
static func _covered(drawn: Dictionary, d: Vector3, depth_max: int) -> bool:
	var k := CubeSphere.key_for(d, depth_max)
	for depth in range(depth_max, -1, -1):
		var shift := depth_max - depth
		if drawn.has(Vector4i(k.x, depth, k.z >> shift, k.w >> shift)):
			return true
	return false

## The wadis land spec §7.1: the surface every flying thing knows is the
## higher of the ground and the sea; with no sea (sea_level -INF) the ground.
func test_the_surface_is_the_higher_of_the_ground_and_the_sea():
	var wadis := WorldTerrain.new(_wadis())
	assert_eq(wadis.sea_level, wadis.plan.sea_level, "WADIS's sea level is its plan's")
	var rng := RandomNumberGenerator.new()
	rng.seed = 17
	var wet := 0
	for i in 2000:
		var d := _random_dir(rng)
		var h := wadis.height_at(d)
		if h < wadis.sea_level:
			wet += 1
			assert_eq(wadis.surface_at(d), wadis.sea_level, "over the seabed, the water")
		else:
			assert_eq(wadis.surface_at(d), h, "on land, the ground")
	assert_gt(wet, 0, "some of WADIS is sea")
	var dry: WorldRecipe = null
	for s in 10000:
		var r := WorldRecipe.from_seed(s)
		if r.is_desert() and PlanDials.roll(r.seed, r.radius_m).sea == 0.0:
			dry = r
			break
	for t: WorldTerrain in [WorldTerrain.new(_planet().recipe), WorldTerrain.new(_desert().recipe),
			WorldTerrain.new(dry)]:
		assert_eq(t.sea_level, -INF, "%s: no sea" % t.recipe.name)
		for i in 50:
			var d := _random_dir(rng)
			assert_eq(t.surface_at(d), t.height_at(d), "%s: the ground" % t.recipe.name)

## Task 20: the altitude to the surface is the water's over a sea and the
## ground's everywhere else, and where there is no sea it is altitude_of's.
func test_surface_altitude_is_to_the_water_over_the_sea_and_the_ground_elsewhere():
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var wadis := WorldTerrain.new(_wadis())
	var wet := 0
	for i in 400:
		var d := _random_dir(rng)
		var p := d * (wadis.radius + wadis.surface_at(d) + 25.0)
		assert_almost_eq(wadis.surface_altitude_of(p), 25.0, 0.5)   # float32 at a planet's radius
		if wadis.height_at(d) < wadis.sea_level:
			wet += 1
			assert_gt(wadis.altitude_of(p), wadis.surface_altitude_of(p))
		else:
			assert_eq(wadis.altitude_of(p), wadis.surface_altitude_of(p))
	assert_gt(wet, 0)
	var dry := WorldTerrain.new(_desert().recipe)
	for i in 50:
		var p := _random_dir(rng) * (dry.radius + 100.0 * i)
		assert_eq(dry.surface_altitude_of(p), dry.altitude_of(p), "no sea: the ground, to the bit")
	assert_eq(wadis.surface_altitude_of(Vector3.ZERO), -wadis.radius)

## A focus `altitude` metres over the surface at `_up`.
func _over(t: WorldTerrain, altitude: float) -> Vector3:
	return _up * (t.radius + t.surface_at(_up) + altitude)

## The cull never leaves out ground the focus can see: every node's bound holds
## its ground, and the horizon reaches past the highest of it. The bounds must
## never under-bound.
func test_plan_bounds_never_cull_ground_in_sight():
	var t := WorldTerrain.new(_wadis())
	var depth_max := CubeSphere.depth_for(t.radius)
	var seen := 0
	var nearest_the_reach := 0.0
	for focus in _focuses(t, [30.0, 300.0, 2000.0, 10000.0], 20):
		var drawn := _set_of(WorldSurface.select_for(t, focus)[0])
		var sight := _ground_in_sight(t, focus, 500)
		assert_gt(sight.size(), 100, "%.0f m up: ground in sight" % t.altitude_of(focus))
		var reach := WorldSurface.horizon_reach(t.radius, t.lowest, t.highest, focus.length())
		var missed := 0
		for d in sight:
			if not _covered(drawn, d, depth_max):
				missed += 1
			var p := d * (t.radius + t.surface_at(d))
			nearest_the_reach = maxf(nearest_the_reach, p.distance_to(focus) / reach)
		seen += sight.size()
		assert_eq(missed, 0, "%.0f m up at %s: ground in sight left out" % [t.altitude_of(focus), focus.normalized()])
	gut.p("%d points of ground in sight from 80 foci, all drawn; the farthest %.2f of the way to the horizon's reach" % [
		seen, nearest_the_reach])

## The bound itself never under-bounds: every point of a planned node's ground,
## and of the water over it, lies in its cull sphere, at every depth from a
## face to the finest, its corners and edges too; and within the lowest and
## highest the horizon reaches by. (Seen from a focus, far nodes are so coarse
## that a bound or a horizon kilometres short still leaves no ground in sight
## out, as a scratch run found: so this is the test that would catch one.)
func test_a_planned_nodes_bound_holds_its_ground_and_its_water():
	var t := WorldTerrain.new(_wadis())
	var depth_max := CubeSphere.depth_for(t.radius)
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var keys: Array[Vector4i] = []
	for i in 300:
		keys.append(CubeSphere.key_for(_random_dir(rng), rng.randi_range(0, depth_max)))
	# The highest and lowest ground of 4,000 directions, at every depth: a peak's
	# and the seabed's nodes.
	for p in _focuses(t, [0.0], 2):
		for depth in depth_max + 1:
			keys.append(CubeSphere.key_for(p, depth))
	var worst := -INF
	var least := INF
	var most := -INF
	for key in keys:
		var b := WorldSurface.bound_of(key, t.radius, t.relief, {}, Callable(), t.plan)
		var centre: Vector3 = b[0]
		var cull: float = b[1]
		var rect := CubeSphere.node_rect(key)
		var out := 0
		for j in 9:
			for i in 9:
				var d := CubeSphere.direction(key.x, rect.x + rect.z * i / 8.0, rect.y + rect.z * j / 8.0)
				for h: float in [t.height_at(d), t.surface_at(d)]:
					least = minf(least, h)
					most = maxf(most, h)
					var by := (d * (t.radius + h)).distance_to(centre) - cull
					worst = maxf(worst, by)
					if by > 0.0:
						out += 1
		assert_eq(out, 0, "%s: ground outside its bound" % key)
	gut.p("%d nodes: their ground at most %.1f m inside their bounds' edge; %.0f to %.0f m, the horizon's %.0f to %.0f" % [
		keys.size(), -worst, least, most, t.lowest, t.highest])
	assert_gte(least, t.lowest, "no ground under the lowest")
	assert_lte(most, t.highest, "nor over the highest")

func test_plan_bounds_cull_more_than_the_relief_pad():
	var t := WorldTerrain.new(_wadis())
	var depth_max := CubeSphere.depth_for(t.radius)
	for altitude: float in [30.0, 300.0, 2000.0, 10000.0]:
		var focus := _over(t, altitude)
		var planned := WorldSurface.select_for(t, focus)
		var padded := WorldSurface.select(t.radius, t.relief, depth_max, focus, {}, {}, t.height_at)
		gut.p("%.0f m up: %d leaves, %d split by the plan's bounds; %d leaves, %d split by the relief pad" % [
			altitude, (planned[0] as Array).size(), (planned[1] as Dictionary).size(),
			(padded[0] as Array).size(), (padded[1] as Dictionary).size()])
	var focus := _over(t, 300.0)
	assert_lt(WorldSurface.select_for(t, focus)[0].size(),
		WorldSurface.select(t.radius, t.relief, depth_max, focus, {}, {})[0].size())

## Rock worlds, and a desert drawn as it always was, keep today's relief pad
## (§8): select_for is today's select with the terrain's heights, to the key.
func test_select_for_a_world_with_no_plan_is_todays_select():
	var desert := SystemRecipe.from_seed(1337).body(&"p3").recipe
	desert.planned = false
	for recipe: WorldRecipe in [_planet().recipe, desert]:
		var t := WorldTerrain.new(recipe)
		assert_null(t.plan)
		var depth_max := CubeSphere.depth_for(t.radius)
		for altitude: float in [30.0, 2000.0]:
			var focus := _up * (t.radius + t.height_at(_up) + altitude)
			var was := {}
			var bounds := {}
			var today := WorldSurface.select(t.radius, t.relief, depth_max, focus, was, bounds, t.height_at)
			var got := WorldSurface.select_for(t, focus, was, {})
			assert_eq(got[0], today[0], "%s, %.0f m up: the same leaves" % [recipe.name, altitude])
			assert_eq((got[1] as Dictionary).keys(), (today[1] as Dictionary).keys(), "and the same split")
			# Again, from the last split, with the same bounds cache.
			var moved := focus + _up.cross(Vector3.UP).normalized() * 40.0
			today = WorldSurface.select(t.radius, t.relief, depth_max, moved, today[1], bounds, t.height_at)
			got = WorldSurface.select_for(t, moved, got[1], {})
			assert_eq(got[0], today[0], "%s, %.0f m up, moved: the same leaves" % [recipe.name, altitude])

# --- the node (§5.3, §5.4) ----------------------------------------------------

var _universe: Universe
var _system: SystemRecipe

func after_each():
	WorldSurface.warn_on_floor = true

## Off the cube's grid lines: straight up is where four cells meet, and
## "the chunk under you" would be a tie.
var _up := Vector3(0.31, 0.9, 0.22).normalized()

func _planet() -> SystemBody:
	if _system == null:
		_system = SystemRecipe.from_seed(1337)
	return _system.planets()[0]

func _surface(altitude: float) -> WorldSurface:
	_universe = Universe.new()
	add_child_autofree(_universe)
	var p := _planet()
	var s := WorldSurface.new()
	s.setup(p, _universe)
	add_child_autofree(s)
	s.build_roots()
	var focus := _above(p, s, altitude)
	_universe.origin = focus
	s.update(focus)
	return s

func _above(p: SystemBody, s: WorldSurface, altitude: float) -> UniversePoint:
	return p.point.plus(_up * (p.radius + s.terrain.height_at(_up) + altitude))

func test_a_surface_is_whole_from_its_first_frame():
	_universe = Universe.new()
	add_child_autofree(_universe)
	var s := WorldSurface.new()
	s.setup(_planet(), _universe)
	add_child_autofree(s)
	s.build_roots()
	assert_eq(s.chunk_count(), 6)
	assert_eq(s.visible_chunks().size(), 6)

func test_the_roots_can_be_built_in_stages_and_match_the_synchronous_ones():
	_universe = Universe.new()
	add_child_autofree(_universe)
	var s := WorldSurface.new()
	s.setup(_planet(), _universe)
	add_child_autofree(s)
	s.start_roots()
	assert_eq(s.chunk_count(), 0, "nothing is built on the calling thread")
	assert_false(s.visible, "and nothing shows")
	assert_false(s.roots_ready())
	var tries := 0
	while not s.roots_ready() and tries < 2000:
		OS.delay_msec(5)
		s.roots_step(Time.get_ticks_usec() + 1000)
		tries += 1
	assert_true(s.roots_ready())
	assert_eq(s.chunk_count(), 6)
	assert_true(s.visible)
	assert_eq(s.visible_chunks().size(), 6)
	# Each root job gives its terrain back, for the chunk jobs after it.
	assert_between(s.terrains_made, 1, 6)
	assert_eq(s._spare_terrains.size(), s.terrains_made, "every root's terrain is spare again")

func test_every_leaf_is_drawn_once_and_nothing_overlaps():
	var s := _surface(500.0)
	s.finish()
	var shown := s.visible_chunks()
	assert_eq(shown.size(), s.leaves.size())
	for k in s.leaves:
		assert_true(shown.has(k), "%s is drawn" % k)
	assert_eq(s.jobs_in_flight(), 0)

func test_chunks_are_members_and_the_surface_never_moves():
	var s := _surface(500.0)
	s.finish()
	assert_false(s.is_in_group(Universe.EXTERIOR_SPACE))
	assert_eq(s.global_transform, Transform3D.IDENTITY)
	# The cover field never moves either; its blocks are members (test_cover_field).
	assert_false(s.cover.is_in_group(Universe.EXTERIOR_SPACE))
	for c in s.get_children():
		if c != s.cover:
			assert_true(c.is_in_group(Universe.EXTERIOR_SPACE), "%s shifts" % c.name)

func test_a_shift_moves_every_chunk_with_the_focus():
	var s := _surface(500.0)
	s.finish()
	var before := {}
	for c: Node3D in s.get_children():
		if c != s.cover:
			before[c.name] = c.global_position
	_universe.shift(Vector3(2000, 0, -1000))
	for c: Node3D in s.get_children():
		if c != s.cover:
			assert_almost_eq(c.global_position, before[c.name] - Vector3(2000, 0, -1000), Vector3.ONE * 0.001)
	assert_eq(s.cover.global_transform, Transform3D.IDENTITY)

func test_climbing_away_merges_chunks():
	var s := _surface(300.0)
	s.finish()
	var low := s.chunk_count()
	var p := _planet()
	var high := _above(p, s, 80000.0)
	s.update(high)
	s.finish()
	assert_lt(s.chunk_count(), low)
	assert_eq(s.visible_chunks().size(), s.leaves.size())

func test_a_surface_freed_mid_build_waits_for_its_jobs():
	var s := _surface(200.0)
	assert_gt(s.jobs_in_flight(), 0, "jobs are out")
	remove_child(s)
	s.free()
	pass_test("freed with jobs in flight, and nothing broke")

## Skimming fast, jobs finish for chunks the focus has already left. Those
## results must go at once and a wanted one must still be made, even with the
## budget spent: once they piled up, sorting them alone took the whole budget,
## nothing was ever made, and the pile grew for ever.
func test_results_nobody_wants_are_dropped_and_a_wanted_one_is_always_made():
	var s := _surface(500.0)
	s.finish()
	var k: Vector4i = s.leaves[0]
	(s._chunks[k] as Node).free()
	s._chunks.erase(k)
	var data := TerrainChunkData.build(s.terrain, k)
	var wanted := {}
	for l in s.leaves:
		wanted[l] = true
	s._done[k] = data
	var stale := 0
	for x in 64:
		for y in 64:
			var other := Vector4i(CubeSphere.face_of(-_up), 6, x, y)
			if not wanted.has(other):
				s._done[other] = data
				stale += 1
	assert_gt(stale, 4000)
	s._apply(0.0)
	assert_true(s._chunks.has(k), "the wanted chunk is made though the deadline has passed")
	assert_true(s._done.is_empty(), "the results nobody wants are gone")

## The bounds cache grows by nearly one node a metre on a long low flight;
## past BOUNDS_KEPT it keeps only what the last selection looked at.
func test_the_bounds_cache_stays_bounded_on_a_long_flight():
	var s := _surface(500.0)
	s.finish()
	var kept := s._bounds.size()
	for i in WorldSurface.BOUNDS_KEPT:
		s._bounds[Vector4i(CubeSphere.face_of(-_up), 14, i, 0)] = [Vector3.ZERO, 1.0, 1.0]
	s.update(_above(_planet(), s, 500.0 + 2.0 * WorldSurface.RESELECT_AFTER))
	assert_lt(s._bounds.size(), kept * 2, "only the last selection's bounds are kept")
	for k in s.leaves:
		assert_true(s._bounds.has(k), "%s's bound is kept" % k)
	s.finish()

## Task 7b: skimming low, chunks are made nearly every tick, and the drawn
## chunks are sorted out only once in PRUNE_TICKS ticks. A chunk made between
## waits hidden, so no tick ever shows a chunk over a shown ancestor (two
## grounds at once), and once the ticks catch up every leaf is drawn once.
func test_low_and_fast_nothing_overlaps_between_prunes():
	var s := _surface(30.0)
	s.finish()
	var p := _planet()
	var along := _up.cross(Vector3.RIGHT).normalized()
	var made_hidden := 0
	for tick in 60:
		# 120 m/s at 60 ticks a second, 30 m over the ground.
		var d := (_up + along * (2.0 * (tick + 1) / p.radius)).normalized()
		var focus := p.point.plus(d * (p.radius + s.terrain.height_at(d) + 30.0))
		var before := s._chunks.size()
		s.update(focus)
		for id: int in s._jobs.values():
			WorkerThreadPool.wait_for_task_completion(id)
		s._jobs.clear()
		var shown := {}
		for k in s.visible_chunks():
			shown[k] = true
		for k: Vector4i in shown:
			assert_false(_shown_above(k, shown), "tick %d: %s shows over a shown ancestor" % [tick, k])
		if s._chunks.size() > before and s._since_prune > 0:
			made_hidden += 1
	gut.p("%d ticks made a chunk between prunes" % made_hidden)
	assert_gt(made_hidden, 0, "some chunk was made between prunes")
	s.finish()
	var shown := s.visible_chunks()
	assert_eq(shown.size(), s.leaves.size())
	for k in s.leaves:
		assert_true(shown.has(k), "%s is drawn once it is all caught up" % k)

static func _shown_above(key: Vector4i, shown: Dictionary) -> bool:
	var k := key
	while k.y > 0:
		k = CubeSphere.parent(k)
		if shown.has(k):
			return true
	return false

# --- solid ground (§5.5) --------------------------------------------------------

func _anchor(s: WorldSurface, altitude: float, mask := BodyProxy.LAYER) -> RigidBody3D:
	var a := RigidBody3D.new()
	a.freeze = true
	a.collision_mask = mask
	a.add_to_group(AsteroidStream.SPACE_ANCHOR)
	a.add_to_group(Universe.EXTERIOR_SPACE)
	add_child_autofree(a)
	a.global_position = _universe.to_engine(_above(_planet(), s, altitude))
	return a

func test_no_keys_from_the_centre_or_far_away():
	var t := WorldTerrain.new(_planet().recipe)
	var d := CubeSphere.depth_for(t.radius)
	assert_eq(TerrainCollider.keys_near(t, d, Vector3.ZERO, 100.0).size(), 0)
	assert_eq(TerrainCollider.keys_near(t, d, Vector3.UP * (t.radius + t.relief + 5000.0), 160.0).size(), 0)

func test_the_ground_under_you_is_among_the_keys_and_they_are_few():
	var t := WorldTerrain.new(_planet().recipe)
	var d := CubeSphere.depth_for(t.radius)
	var local := _up * (t.radius + t.height_at(_up) + 10.0)
	var keys := TerrainCollider.keys_near(t, d, local, 160.0)
	assert_eq(keys[0], CubeSphere.key_for(local, d), "the one under you first")
	# A finest edge is 16-32 m, so 160 m reach is a disc of 6-11 cells' radius: 113 to
	# 380 chunks, 149 here. "A few dozen" (spec §5.5) is the common case, at 64 m.
	assert_lte(keys.size(), 200)
	assert_lt(TerrainCollider.keys_near(t, d, local, TerrainCollider.REACH).size(), keys.size())

## Task 7b: the keys are every cell with ground within the reach along the
## ground, and only those: the window of whole cells round the anchor was up
## to twice the reach's area, every cell of it a body made and freed in low
## flight. Some on a cube edge too.
func test_the_keys_are_the_ground_within_the_reach():
	var t := WorldTerrain.new(_planet().recipe)
	var d := CubeSphere.depth_for(t.radius)
	var edge := CubeSphere.edge_m(t.radius, d)
	var near_edge := Vector3(1.0, 0.31, 0.999).normalized()
	for dir: Vector3 in [_up, near_edge]:
		for reach: float in [TerrainCollider.REACH, 160.0]:
			var local := dir * (t.radius + t.height_at(dir) + 30.0)
			var keys := TerrainCollider.keys_near(t, d, local, reach)
			var have := {}
			for k in keys:
				have[k] = true
			assert_eq(have.size(), keys.size(), "no key twice")
			# Every point within the reach along the ground is in some key.
			var a := dir.cross(Vector3.UP).normalized()
			var b := dir.cross(a)
			var step := edge * 0.25
			var n := int(reach / step)
			var missed := 0
			for j in range(-n, n + 1):
				for i in range(-n, n + 1):
					var off := a * (i * step) + b * (j * step)
					if off.length() > reach:
						continue
					if not have.has(CubeSphere.key_for(dir * t.radius + off, d)):
						missed += 1
			assert_eq(missed, 0, "%s, %.0f m: every cell with ground within the reach" % [dir, reach])
			# And none whose nearest ground lies a cell's width past it.
			var here := dir * t.radius
			for k in keys:
				var r := CubeSphere.node_rect(k)
				var mid := CubeSphere.direction(k.x, r.x + r.z * 0.5, r.y + r.z * 0.5) * t.radius
				assert_lt(here.distance_to(mid), reach + edge, "%s lies within the reach" % k)
			gut.p("%.0f m reach: %d keys" % [reach, keys.size()])

## Fix round 2 of Task 7b: the solid ground is a capsule, 64 m round where
## the anchor is and round its way over the next second. Every cell with
## ground within the reach of that way's ground track is a key, on a face and
## across a cube edge, flying level, slanting down and diving.
func test_the_keys_are_the_ground_within_the_reach_of_the_way():
	var t := WorldTerrain.new(_planet().recipe)
	var d := CubeSphere.depth_for(t.radius)
	var edge := CubeSphere.edge_m(t.radius, d)
	var reach := TerrainCollider.REACH
	var near_edge := Vector3(1.0, 0.31, 0.999).normalized()
	for dir: Vector3 in [_up, near_edge]:
		var east := dir.cross(Vector3.UP).normalized()
		var north := dir.cross(east)
		var local := dir * (t.radius + t.height_at(dir) + 30.0)
		for v: Vector3 in [east * 150.0, (north - east).normalized() * 120.0,
				(east - dir).normalized() * 120.0]:
			var keys := TerrainCollider.keys_along(t, d, local, v * TerrainCollider.LOOKAHEAD, reach)
			var have := {}
			for k in keys:
				have[k] = true
			assert_eq(have.size(), keys.size(), "no key twice")
			var a := local.normalized() * t.radius
			var b := (local + v).normalized() * t.radius
			var step := edge * 0.25
			var n := int((reach + a.distance_to(b)) / step) + 1
			var missed := 0
			var tried := 0
			for j in range(-n, n + 1):
				for i in range(-n, n + 1):
					var g := a + east * (i * step) + north * (j * step)
					if TerrainCollider._to_segment(g, a, b) > reach:
						continue
					tried += 1
					if not have.has(CubeSphere.key_for(g, d)):
						missed += 1
			assert_eq(missed, 0, "%s, %s: every cell with ground within the reach of the way (%d tried)" % [dir, v, tried])
			# And none whose ground lies a cell's width past it.
			for k in keys:
				var r := CubeSphere.node_rect(k)
				var mid := CubeSphere.direction(k.x, r.x + r.z * 0.5, r.y + r.z * 0.5) * t.radius
				assert_lt(TerrainCollider._to_segment(mid, a, b), reach + edge, "%s lies within the reach" % k)
			gut.p("%s at %.0f m/s: %d keys (a still anchor's: %d)" % [dir, v.length(), keys.size(),
				TerrainCollider.keys_near(t, d, local, reach).size()])

## A hull at the speed limit, any way it flies -- level on eight headings,
## slanting down, diving straight at the ground, climbing -- never outruns the
## solid ground: under every point of its way over the next second, and
## round it as far as a hull reaches (20 m), the ground is a key.
func test_a_fast_hull_never_outruns_the_solid_ground():
	var t := WorldTerrain.new(_planet().recipe)
	var d := CubeSphere.depth_for(t.radius)
	var well := 1.0e6
	var near_edge := Vector3(1.0, 0.31, 0.999).normalized()
	var worst := 0
	var cases := 0
	for dir: Vector3 in [_up, near_edge]:
		var east := dir.cross(Vector3.UP).normalized()
		var north := dir.cross(east)
		var ways: Array[Vector3] = [-dir, dir, (east - dir).normalized(), (east - dir * 2.0).normalized()]
		for k in 8:
			ways.append(east.rotated(dir, k * TAU / 8.0))
		for altitude: float in [3.0, 30.0, 64.0, 120.0]:
			var speed := FlightComputer.speed_limit(altitude, well)
			var local := dir * (t.radius + t.height_at(dir) + altitude)
			for way in ways:
				var v := way * speed
				var keys := TerrainCollider.keys_along(t, d, local, v * TerrainCollider.LOOKAHEAD, TerrainCollider.REACH)
				var have := {}
				for k in keys:
					have[k] = true
				var missed := 0
				for i in 41:
					var p := local + v * TerrainCollider.LOOKAHEAD * (i / 40.0)
					if t.altitude_of(p) > TerrainCollider.REACH:
						continue
					var g := p.normalized() * t.radius
					var round_it: Array[Vector3] = [g]
					for q in 8:
						round_it.append(g + east.rotated(dir, q * TAU / 8.0) * 20.0)
					for at in round_it:
						if not have.has(CubeSphere.key_for(at, d)):
							missed += 1
				cases += 1
				worst = maxi(worst, missed)
				assert_eq(missed, 0, "%s, %.0f m up at %.0f m/s along %s: the ground under its way is solid" % [
					dir, altitude, speed, way])
	gut.p("%d ways flown at the speed limit; the most points uncovered on one: %d" % [cases, worst])

## A hull that turns hard is covered on its new heading at once: the keys
## are worked out again when the way's end has moved half an edge, not only
## when the hull has.
func test_a_hard_turn_is_covered_at_once():
	var s := _surface(3000.0)
	var a := _anchor(s, 30.0)
	var t := s.terrain
	var d := s.depth_max
	var east := _up.cross(Vector3.UP).normalized()
	a.linear_velocity = east * 120.0
	s._solid_wanted()
	var before: Dictionary = s._solid_cache[a.get_instance_id()]
	a.linear_velocity = east.rotated(_up, deg_to_rad(2.0)) * 120.0
	s._solid_wanted()
	assert_same(s._solid_cache[a.get_instance_id()], before, "a 2 deg turn keeps the keys")
	var north := _up.cross(east)
	var step := CubeSphere.edge_m(t.radius, d) * 0.25
	for turn: float in [90.0, 180.0, -45.0]:
		var v := east.rotated(_up, deg_to_rad(turn)) * 120.0
		a.linear_velocity = v
		var wanted := s._solid_wanted()
		var local := _universe.to_universe(a.global_position).minus(_planet().point)
		# Every ground point within the reach of the new way's ground track.
		var ga := local.normalized() * t.radius
		var gb := (local + v * TerrainCollider.LOOKAHEAD).normalized() * t.radius
		var n := int((TerrainCollider.REACH + ga.distance_to(gb)) / step) + 1
		var missed := 0
		var tried := 0
		for j in range(-n, n + 1):
			for i in range(-n, n + 1):
				var g := ga + east * (i * step) + north * (j * step)
				if TerrainCollider._to_segment(g, ga, gb) > TerrainCollider.REACH:
					continue
				tried += 1
				if not wanted.has(CubeSphere.key_for(g, d)):
					missed += 1
		assert_eq(missed, 0, "turned %.0f deg: the ground within 64 m of the new way is wanted solid (%d tried)" % [turn, tried])
	a.linear_velocity = Vector3.ZERO
	s.finish()   # no job left holding the surface when it is freed

## Fix round 3 of Task 7b: a dive with the assist off reaches ~2 km/s. The
## way is cut at TRAVEL_MAX, so a 2 km/s pass 30 m up costs a few hundred
## keys at most, and the guarantee holds to the cut: at 300 m/s every point
## of the next second is solid, and past it the 64 m round the hull and the
## first TRAVEL_MAX of the way. Fix round 4: the lead is taken from the
## uncapped speed (LEAD_MAX at 2 km/s), so the keys last a few ticks. The key
## count is the tight guard; the time a loose one (a loaded machine is slow).
func test_a_2_km_s_pass_stays_in_budget():
	var s := _surface(3000.0)
	var a := _anchor(s, 30.0)
	var t := s.terrain
	var d := s.depth_max
	var east := _up.cross(Vector3.UP).normalized()
	var north := _up.cross(east)
	var dt := 1.0 / Engine.physics_ticks_per_second
	var most := 0
	var total := 0
	var peak := 0
	var worked_out := 0
	var ticks := 30
	for way: Vector3 in [east, (east + north).normalized()]:
		a.global_position = _universe.to_engine(_above(_planet(), s, 30.0))
		a.linear_velocity = way * 2100.0
		s._solid_cache.clear()
		var last: Variant = null
		for i in ticks:
			a.global_position += way * 2100.0 * dt
			var t0 := Time.get_ticks_usec()
			s._wanted_solid = s._solid_wanted()
			s._missing()
			var took := Time.get_ticks_usec() - t0
			total += took
			peak = maxi(peak, took)
			most = maxi(most, s._wanted_solid.size())
			var cached: Dictionary = s._solid_cache[a.get_instance_id()]
			if not is_same(cached, last):
				worked_out += 1
				last = cached
				assert_almost_eq((cached.end - cached.local).length(),
					TerrainCollider.TRAVEL_MAX + TerrainCollider.LEAD_MAX, 0.01,
					"at 2 km/s the way is cut at TRAVEL_MAX and led by LEAD_MAX")
	var per_tick := total / float(ticks * 2) / 1000.0
	gut.p("2.1 km/s, 30 m up: %.2f ms a tick on average, %.2f ms at most, for the keys and what is missing; at most %d keys; worked out on %d of %d ticks" % [
		per_tick, peak / 1000.0, most, worked_out, ticks * 2])
	# 169 keys and 16 of 60 measured (fix round 4).
	assert_lt(most, 190, "the keys are bounded")
	assert_lte(worked_out, ticks * 2 / 3, "the keys last a few ticks, not one")
	assert_lt(per_tick, 4.0, "a 2 km/s pass works out its solid ground in a few ms a tick")
	# To the cut, every point of the next second; past it, the hull's own 64 m
	# and the first TRAVEL_MAX of its way.
	var local := _up * (t.radius + t.height_at(_up) + 30.0)
	for speed: float in [TerrainCollider.TRAVEL_MAX, 2100.0]:
		for way: Vector3 in [east, (east - _up).normalized(), -_up]:
			var v := way * speed * TerrainCollider.LOOKAHEAD
			var keys := TerrainCollider.keys_along(t, d, local, v, TerrainCollider.REACH)
			var have := {}
			for k in keys:
				have[k] = true
			for k in TerrainCollider.keys_near(t, d, local, TerrainCollider.REACH):
				assert_true(have.has(k), "%.0f m/s along %s: the 64 m round the hull" % [speed, way])
			var missed := 0
			var reach_m := minf(v.length(), TerrainCollider.TRAVEL_MAX)
			for i in 31:
				var p := local + v.normalized() * reach_m * (i / 30.0)
				if t.altitude_of(p) > TerrainCollider.REACH:
					continue
				if not have.has(CubeSphere.key_for(p, d)):
					missed += 1
			assert_eq(missed, 0, "%.0f m/s along %s: the ground under the first %.0f m of its way" % [speed, way, reach_m])
	a.linear_velocity = Vector3.ZERO
	s.finish()   # no job left holding the surface when it is freed

## A node standing for an anchor of `radius` (its ANCHOR_RADIUS), or of none.
func _sized(radius := -1.0) -> Node:
	var n := Node.new()
	if radius >= 0.0:
		n.set_meta(AsteroidStream.ANCHOR_RADIUS, radius)
	autofree(n)
	return n

## The chunk under a hull is built on the main thread only when it could
## touch the ground within two ticks (fix round 3 of Task 7b), measured from
## its lowest point, ANCHOR_RADIUS under its origin (fix round 4: a hull
## whose stance is over 10 m touched down with its chunk left to workers).
func test_only_an_anchor_near_the_ground_has_its_chunk_built_at_once():
	var s := _surface(3000.0)
	var t := s.terrain
	var east := _up.cross(Vector3.UP).normalized()
	var at := func(h: float) -> Vector3: return _up * (t.radius + t.height_at(_up) + h)
	var tick := 1.0 / Engine.physics_ticks_per_second
	var small := _sized()
	assert_true(s._touching_soon(small, at.call(5.0), Vector3.ZERO), "5 m up and still")
	assert_false(s._touching_soon(small, at.call(30.0), Vector3.ZERO), "30 m up and still: a worker's")
	assert_false(s._touching_soon(small, at.call(30.0), east * 2100.0), "a level pass at 2 km/s, 30 m up")
	assert_true(s._touching_soon(small, at.call(30.0), -_up * 30.0 / tick), "falling 30 m a tick")
	var big := _sized(30.0)
	assert_true(s._touching_soon(big, at.call(30.0), Vector3.ZERO), "a 30 m hull 30 m up stands on the ground")
	assert_true(s._touching_soon(big, at.call(39.0), Vector3.ZERO), "a 30 m hull 39 m up is 9 m off it")
	assert_false(s._touching_soon(big, at.call(45.0), Vector3.ZERO), "a 30 m hull 45 m up is 15 m off it: a worker's")
	assert_true(s._touching_soon(big, at.call(45.0), -_up * 3.0 / tick), "a 30 m hull 45 m up, falling 3 m a tick")
	s.finish()

## Fix round 4 of Task 7b (M3): the build itself, not only the gate. Small
## and 5 m up, the chunk under an anchor is solid after one _solid_wanted;
## the starter's size (24 m) 40 m up, and small 30 m up, it is left to the
## workers; a 30 m hull 30 m up, where a small anchor's would wait, has it
## built at once.
func test_the_chunk_under_a_hull_about_to_touch_is_built_at_once():
	for c: Array in [[-1.0, 5.0, true], [-1.0, 30.0, false], [24.0, 40.0, false], [30.0, 30.0, true]]:
		var s := _surface(3000.0)
		var a := _anchor(s, c[1])
		if c[0] >= 0.0:
			a.set_meta(AsteroidStream.ANCHOR_RADIUS, c[0])
		var local := _universe.to_universe(a.global_position).minus(_planet().point)
		var under := CubeSphere.key_for(local, s.depth_max)
		var wanted := s._solid_wanted()
		assert_true(wanted.has(under), "radius %.0f, %.0f m up: wanted solid" % [c[0], c[1]])
		assert_eq(s.solid_keys().has(under), c[2], "radius %.0f, %.0f m up: %s" % [c[0], c[1],
			"built at once" if c[2] else "left to the workers"])
		s.finish()
		a.remove_from_group(AsteroidStream.SPACE_ANCHOR)   # the next case's surface sees only its own

## Fix round 4 of Task 7b (M4): on a fast slanting arrival the hull hits the
## chunk under where it will be two ticks on, not the one under it now; that
## one is built at once too.
func test_a_fast_slanting_arrival_has_the_chunk_it_will_hit_built_at_once():
	var s := _surface(3000.0)
	var a := _anchor(s, 5.0)
	var east := _up.cross(Vector3.UP).normalized()
	var tick := 1.0 / Engine.physics_ticks_per_second
	var local := _universe.to_universe(a.global_position).minus(_planet().point)
	var under := CubeSphere.key_for(local, s.depth_max)
	# Some heading 33 m a tick sideways crosses into a neighbour in two ticks.
	var v := Vector3.ZERO
	var ahead := under
	for k in 8:
		v = east.rotated(_up, k * TAU / 8.0) * 33.0 / tick - _up * 1.0 / tick
		ahead = CubeSphere.key_for(local + v * 2.0 * tick, s.depth_max)
		if ahead != under:
			break
	assert_ne(ahead, under, "a heading whose two ticks cross a chunk's edge")
	a.linear_velocity = v
	var wanted := s._solid_wanted()
	assert_true(wanted.has(ahead), "the chunk it will hit is wanted")
	assert_true(s.solid_keys().has(under), "the chunk under it is built at once")
	assert_true(s.solid_keys().has(ahead), "the chunk it will hit is built at once")
	a.linear_velocity = Vector3.ZERO
	s.finish()

## The keys are worked out again only once an anchor has moved half a
## finest edge; until then the ground within the reach of where it is now,
## not where they were worked out, must still be solid (fix round 1 of
## Task 7b: cut at exactly the reach, it shrank to ~48 m ahead).
func test_the_reach_holds_until_the_keys_are_worked_out_again():
	var s := _surface(3000.0)
	var a := _anchor(s, 20.0)
	var t := s.terrain
	var d := s.depth_max
	var edge := CubeSphere.edge_m(t.radius, d)
	var reach := TerrainCollider.REACH
	s._solid_wanted()
	var a_dir := _up.cross(Vector3.UP).normalized()
	var b_dir := _up.cross(a_dir)
	var worst := 0
	for heading: Vector3 in [a_dir, -a_dir, b_dir, -b_dir, (a_dir + b_dir).normalized()]:
		var start := _universe.to_engine(_above(_planet(), s, 20.0))
		a.global_position = start + heading * edge * 0.49
		var wanted := s._solid_wanted()
		var local := _universe.to_universe(a.global_position).minus(_planet().point)
		var dir := local.normalized()
		var step := edge * 0.25
		var n := int(reach / step)
		var missed := 0
		for j in range(-n, n + 1):
			for i in range(-n, n + 1):
				var off := a_dir * (i * step) + b_dir * (j * step)
				if off.length() > reach:
					continue
				if not wanted.has(CubeSphere.key_for(dir * t.radius + off, d)):
					missed += 1
		worst = maxi(worst, missed)
		a.global_position = start
		s._solid_wanted()
	assert_eq(worst, 0, "every point within the reach of where the anchor is now is wanted solid")
	s.finish()   # no job left holding the surface when it is freed

func test_an_anchor_near_the_ground_has_solid_ground_round_it():
	var s := _surface(3000.0)
	var a := _anchor(s, 20.0)
	s.update(_universe.to_universe(a.global_position))
	s.finish()
	var solid := s.solid_keys()
	assert_gt(solid.size(), 0)
	var bodies := s.get_children().filter(func(n: Node) -> bool: return n is StaticBody3D)
	# Kept bodies (fix round 2 of Task 7b) hold no shape; the rest one each.
	var holding := bodies.filter(func(b: StaticBody3D) -> bool:
		return (b.get_child(0) as CollisionShape3D).shape != null)
	assert_eq(holding.size(), solid.size())
	assert_eq(bodies.size() - holding.size(), s.spare_solids())
	for b: StaticBody3D in bodies:
		assert_eq(b.collision_layer, BodyProxy.LAYER)
		assert_eq(b.collision_mask, 0)
		assert_true(b.is_in_group(Universe.EXTERIOR_SPACE))

## A solid let go of is kept and used again: moving on, no new body is made
## while one is kept, none kept holds a shape, and at most SPARE_SOLIDS are.
func test_solid_bodies_are_used_again():
	var s := _surface(3000.0)
	var a := _anchor(s, 20.0)
	s.update(_universe.to_universe(a.global_position))
	s.finish()
	var made := s._solids_made
	var east := _up.cross(Vector3.UP).normalized()
	for step in 6:
		a.global_position += east * 40.0
		s.update(_universe.to_universe(a.global_position))
		s.finish()
		assert_lte(s.spare_solids(), WorldSurface.SPARE_SOLIDS)
		for b: StaticBody3D in s._spare:
			assert_null((b.get_child(0) as CollisionShape3D).shape, "a kept body holds no shape")
			assert_false(s._solid.values().has(b), "a kept body stands for no chunk")
	var solid := s.solid_keys()
	for k in solid:
		var cs := (s._solid[k] as StaticBody3D).get_child(0) as CollisionShape3D
		assert_not_null(cs.shape, "%s is solid" % k)
	var bodies := s.get_children().filter(func(n: Node) -> bool: return n is StaticBody3D)
	assert_eq(bodies.size(), solid.size() + s.spare_solids(), "every body holds a chunk or is kept")
	gut.p("240 m flown: %d bodies made at first, %d in all; %d solid, %d kept" % [
		made, s._solids_made, solid.size(), s.spare_solids()])
	assert_lt(s._solids_made, made + solid.size(), "moving on uses kept bodies, not all new")

func test_an_anchor_arriving_fast_has_ground_under_it():
	var s := _surface(3000.0)
	var a := _anchor(s, 5.0)
	s.update(_universe.to_universe(a.global_position))   # no finish(): this tick
	var under := CubeSphere.key_for(_universe.to_universe(a.global_position).minus(_planet().point), s.depth_max)
	assert_true(s.solid_keys().has(under), "built at once, not waited for")
	s.finish()   # a worker mid-job locks the surface against being freed

func test_an_anchor_under_the_ground_is_lifted_out():
	WorldSurface.warn_on_floor = false
	var s := _surface(3000.0)
	var a := _anchor(s, -20.0)
	a.freeze = false
	var tangent := _up.cross(Vector3.RIGHT).normalized()
	a.linear_velocity = -_up * 30.0 + tangent * 5.0
	s.update(_universe.to_universe(a.global_position))
	WorldSurface.warn_on_floor = true
	var local := _universe.to_universe(a.global_position).minus(_planet().point)
	assert_gte(s.terrain.altitude_of(local), 0.0)
	assert_eq(s.floor_fired, 1)
	var up := local.normalized()
	assert_gte(a.linear_velocity.dot(up), -0.01, "no longer moving in")
	assert_almost_eq(a.linear_velocity.dot(tangent), 5.0, 0.1, "the sideways motion is kept")
	s.finish()

func test_the_chunk_under_you_is_always_first():
	var t := WorldTerrain.new(_planet().recipe)
	var d := CubeSphere.depth_for(t.radius)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for i in 50:
		var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
		var local := dir * (t.radius + t.height_at(dir) + 3.0)
		var keys := TerrainCollider.keys_near(t, d, local, TerrainCollider.REACH)
		assert_eq(keys[0], CubeSphere.key_for(local, d), "direction %d" % i)

func test_an_anchors_keys_are_kept_until_it_has_moved_half_an_edge():
	var s := _surface(3000.0)
	var a := _anchor(s, 40.0)
	s.update(_universe.to_universe(a.global_position))
	# 40 m up and still, the chunk under it is a worker's (not built at once:
	# see _touching_soon), so the keys it wants are what is checked.
	var first: Array = s._solid_cache[a.get_instance_id()].keys
	var edge := CubeSphere.edge_m(_planet().radius, s.depth_max)
	a.global_position += Vector3(0.1, 0, 0) * edge   # well under half an edge, in the same cell or a neighbour
	var cached_before: Dictionary = s._solid_cache.duplicate(true)
	s.update(_universe.to_universe(a.global_position))
	assert_eq(s._solid_cache[a.get_instance_id()].local, cached_before[a.get_instance_id()].local, "not recomputed")
	a.global_position += Vector3(0.9, 0, 0) * edge
	s.update(_universe.to_universe(a.global_position))
	assert_ne(s._solid_cache[a.get_instance_id()].local, cached_before[a.get_instance_id()].local, "recomputed")
	assert_gt(first.size(), 0)
	a.remove_from_group(AsteroidStream.SPACE_ANCHOR)
	s.update(_universe.to_universe(a.global_position))
	assert_true(s._solid_cache.is_empty(), "a gone anchor is forgotten")
	s.finish()

func test_a_ghosted_hull_is_left_alone():
	var s := _surface(3000.0)
	var a := _anchor(s, -20.0, 0)
	s.update(_universe.to_universe(a.global_position))
	assert_eq(s.floor_fired, 0, "at warp the hull passes through everything")
	s.finish()

# --- the floor at a lip (final review I1) --------------------------------------

## 1337's desert, p3, on today's ground (`planned = false`): its mesas' risers
## are near-sheer, so at a lip the finest chunk's triangles cut the convex edge
## metres under height_at. The mesas and towers live on inside the plan's kept
## discs; a system of its own, so `_planet()`'s is left as it is.
var _desert_system: SystemRecipe

func _desert() -> SystemBody:
	if _desert_system == null:
		_desert_system = SystemRecipe.from_seed(1337)
		_desert_system.body(&"p3").recipe.planned = false
	return _desert_system.body(&"p3")

## A point on the ground the collision has (a finest chunk's triangle, found
## as GroundCover finds it) where that triangle is more than `under` m under
## the analytic ground: on a mesa's or a tower's lip. Body-local; ZERO if none
## is found. The reviewer's search: lines across the mesa line, a step of more
## than 8 m in 2 m is an edge.
static func _a_lip(t: WorldTerrain, under: float) -> Vector3:
	var depth := CubeSphere.depth_for(t.radius)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var tried := {}
	for line in 4000:
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
		if absf(t.continent_at(d) - WorldTerrain.MESA_FROM) > 0.03:
			continue
		var a := d.cross(Vector3.UP).normalized()
		var h0 := t.height_at(d)
		for i in 1500:
			var p := (d + a * (i * 2.0 / t.radius)).normalized()
			var h := t.height_at(p)
			var key := CubeSphere.key_for(p, depth)
			if absf(h - h0) > 8.0 and not tried.has(key):
				tried[key] = true
				var g := GroundCover._Ground.new(t, key, PackedVector3Array())
				var centre := Vector3(TerrainChunkData.centre_of(t, key))
				for j in 16:
					for k in 16:
						var at: Vector3 = g.at((k + 0.5) / 16.0, (j + 0.5) / 16.0).point + centre
						if -t.altitude_of(at) > under:
							return at
			h0 = h
	return Vector3.ZERO

## The ground the collision has, worked out from a point: on a lip it is the
## triangle, metres under height_at; on open ground the same triangle too.
func test_the_solid_altitude_is_the_triangle_under_a_point():
	var t := WorldTerrain.new(_desert().recipe)
	var lip := _a_lip(t, 3.0)
	assert_ne(lip, Vector3.ZERO, "a lip with its triangle 3 m under the analytic ground")
	var up := lip.normalized()
	gut.p("a lip on p3: the triangle %.2f m under height_at" % -t.altitude_of(lip))
	assert_almost_eq(TerrainChunkData.solid_altitude_of(t, lip), 0.0, 0.05, "on the triangle")
	assert_almost_eq(TerrainChunkData.solid_altitude_of(t, lip + up * 2.0), 2.0, 0.05, "2 m over it")
	# Open ground: any point's triangle, as GroundCover finds it.
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var depth := CubeSphere.depth_for(t.radius)
	for n in 20:
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
		var key := CubeSphere.key_for(d, depth)
		var g := GroundCover._Ground.new(t, key, PackedVector3Array())
		var at: Vector3 = g.at(rng.randf(), rng.randf()).point + Vector3(TerrainChunkData.centre_of(t, key))
		assert_almost_eq(TerrainChunkData.solid_altitude_of(t, at + at.normalized() * 0.5), 0.5, 0.05, "point %d" % n)

## Final review I1: standing on the triangle at a lip, metres under the
## analytic ground, is standing on the ground, not under it: the floor leaves
## the anchor alone. A metre under the triangle there it is still lifted out.
func test_the_floor_leaves_an_anchor_on_the_triangles_at_a_lip_alone():
	var p := _desert()
	_universe = Universe.new()
	add_child_autofree(_universe)
	var s := WorldSurface.new()
	s.setup(p, _universe)
	add_child_autofree(s)
	s.build_roots()
	var lip := _a_lip(s.terrain, 3.0)
	assert_ne(lip, Vector3.ZERO, "a lip found")
	var up := lip.normalized()
	var focus := p.point.plus(lip + up * 1.6)
	_universe.origin = focus
	s.update(focus)
	var a := RigidBody3D.new()
	a.freeze = true
	a.collision_mask = BodyProxy.LAYER
	a.add_to_group(AsteroidStream.SPACE_ANCHOR)
	a.add_to_group(Universe.EXTERIOR_SPACE)
	add_child_autofree(a)
	a.global_position = _universe.to_engine(p.point.plus(lip + up * 0.05))
	for i in 3:
		s.update(focus)
	assert_eq(s.floor_fired, 0, "on the triangle, %.2f m under height_at: left alone" % -s.terrain.altitude_of(lip))
	WorldSurface.warn_on_floor = false
	a.global_position = _universe.to_engine(p.point.plus(lip - up * 1.0))
	s.update(focus)
	WorldSurface.warn_on_floor = true
	assert_eq(s.floor_fired, 1, "a metre under the triangle: lifted out")
	assert_gt(TerrainChunkData.solid_altitude_of(s.terrain, _universe.to_universe(a.global_position).minus(p.point)), 0.0,
		"over the triangle")
	s.finish()

# --- the near-ground gate makes the whole footprint solid (final review I2, M1) --

## An anchor of `radius` (its ANCHOR_RADIUS) at `local` (body-local), frozen.
func _anchor_at(local: Vector3, radius: float) -> RigidBody3D:
	var a := RigidBody3D.new()
	a.freeze = true
	a.collision_mask = BodyProxy.LAYER
	a.set_meta(AsteroidStream.ANCHOR_RADIUS, radius)
	a.add_to_group(AsteroidStream.SPACE_ANCHOR)
	a.add_to_group(Universe.EXTERIOR_SPACE)
	add_child_autofree(a)
	a.global_position = _universe.to_engine(_planet().point.plus(local))
	return a

## The corner of the finest cell under `_up` where four cells meet, and those
## four: [corner direction, keys].
func _a_corner(depth: int) -> Array:
	var t := WorldTerrain.new(_planet().recipe)
	var k := CubeSphere.key_for(_up * t.radius, depth)
	var rect := CubeSphere.node_rect(k)
	var corner := CubeSphere.direction(k.x, rect.x, rect.y)
	var keys: Array[Vector4i] = []
	for dy in 2:
		for dx in 2:
			keys.append(Vector4i(k.x, depth, k.z - dx, k.w - dy))
	return [corner, keys]

## A 30 m hull 12 m up, centred where four cells meet: its footprint covers
## all four, so all four are solid after one _solid_wanted, not only the one
## under its origin (the gate built "under" and "ahead" alone).
func test_a_wide_hull_has_its_whole_footprint_solid_at_once():
	var s := _surface(3000.0)
	var c := _a_corner(s.depth_max)
	var corner: Vector3 = c[0]
	var a := _anchor_at(corner * (s.terrain.radius + s.terrain.height_at(corner) + 12.0), 30.0)
	s._solid_wanted()
	for k: Vector4i in c[1]:
		assert_true(s.solid_keys().has(k), "%s, a corner cell, solid at once" % k)
	a.remove_from_group(AsteroidStream.SPACE_ANCHOR)
	s.finish()

## Final review M1: the gate uses a worker's finished result, or waits on the
## job in flight, before it builds a chunk itself on the main thread.
func test_the_gate_uses_finished_work_before_building():
	var s := _surface(3000.0)
	var c := _a_corner(s.depth_max)
	var keys: Array = c[1]
	# One finished, waiting to be applied; one still on a worker.
	var done := TerrainChunkData.build(s.terrain, keys[0], true)
	done.shape = WorldSurface.shape_of(done)
	s._done[keys[0]] = done
	s._jobs[keys[1]] = WorkerThreadPool.add_task(s._job.bind(keys[1], _planet().recipe, true, true), false, "test chunk")
	var corner: Vector3 = c[0]
	var a := _anchor_at(corner * (s.terrain.radius + s.terrain.height_at(corner) + 12.0), 30.0)
	var built := s.gate_builds
	s._solid_wanted()
	assert_true(s.solid_keys().has(keys[0]) and s.solid_keys().has(keys[1]), "both solid")
	assert_eq((s._solid[keys[0]].get_child(0) as CollisionShape3D).shape, done.shape, "the finished result's own shape")
	assert_false(s._jobs.has(keys[1]), "the job in flight was waited on and taken")
	assert_false(s._done.has(keys[0]) or s._done.has(keys[1]), "and neither is left to apply again")
	var now: Array = s._gate_cache[a.get_instance_id()].now
	gut.p("a 30 m hull 12 m up: %d chunks made solid at once, %d of them built here" % [now.size(), s.gate_builds - built])
	assert_eq(s.gate_builds - built, now.size() - 2, "all but those two were built here")
	a.remove_from_group(AsteroidStream.SPACE_ANCHOR)
	s.finish()

## The gate builds at once only the cells whose ground lies within the hull's
## reach plus ARRIVE of it, in 3D: the starter flown low (24 m reach, 33 m
## up, its lowest point 9 m over the ground) opens the gate, but the cells
## round it whose ground is 34 m and more away are left to the workers. Judged
## on the sphere it built every cell within 34 m along the ground, every tick
## a new one came in reach: low flight went from 98 fps to 93.
func test_flown_low_the_gate_builds_only_the_ground_in_reach():
	var s := _surface(3000.0)
	var c := _a_corner(s.depth_max)
	var corner: Vector3 = c[0]
	var a := _anchor_at(corner * (s.terrain.radius + s.terrain.height_at(corner) + 33.0), 24.0)
	var built := s.gate_builds
	s._solid_wanted()
	var gate: Dictionary = s._gate_cache[a.get_instance_id()]
	var on_sphere := 0
	var mid := corner * s.terrain.radius
	for k: Vector4i in gate.keys:
		if TerrainCollider.cell_gap(k, s.terrain.radius, mid, mid) <= 24.0 + WorldSurface.ARRIVE:
			on_sphere += 1
	gut.p("a 24 m hull 33 m up: %d chunks made solid at once (%d within its reach along the ground), %d built here" % [
		(gate.now as Array).size(), on_sphere, s.gate_builds - built])
	for k: Vector4i in c[1]:
		assert_true(s.solid_keys().has(k), "%s, a cell under it, solid at once" % k)
	assert_lte((gate.now as Array).size(), 6, "only the ground within its reach of it")
	a.remove_from_group(AsteroidStream.SPACE_ANCHOR)
	s.finish()

## Within 3 x ARRIVE of the ground the footprint is not built at once, but it
## is first in the workers' queue: a ship woken 18 km from you had its
## footprint queued behind every chunk round you.
func test_a_far_anchor_near_the_ground_has_its_footprint_queued_first():
	_universe = Universe.new()
	add_child_autofree(_universe)
	var p := _planet()
	var s := WorldSurface.new()
	s.setup(p, _universe)
	add_child_autofree(s)
	s.build_roots()
	var focus := _above(p, s, 3.0)
	_universe.origin = focus
	var east := _up.cross(Vector3.UP).normalized()
	var far := (_up + east * (18000.0 / p.radius)).normalized()
	var lowest := WorldSurface.ARRIVE * 2.0
	var a := _anchor_at(far * (s.terrain.radius + s.terrain.height_at(far) + 30.0 + lowest), 30.0)
	s.update(focus)
	var local := _universe.to_universe(a.global_position).minus(p.point)
	# Its footprint and the way of its next two ticks, as wide as the gate
	# works it out (half an edge wider, as the reach is).
	var half_edge := CubeSphere.edge_m(p.radius, s.depth_max) * 0.5
	var want := TerrainCollider.keys_near(s.terrain, s.depth_max, local, 30.0 + WorldSurface.ARRIVE + half_edge, true)
	assert_gt(want.size(), WorldSurface.MAX_JOBS, "more than a queue's worth")
	var queued := 0
	for k: Vector4i in s._jobs:
		if want.has(k):
			queued += 1
	assert_false(s.solid_keys().has(want[0]), "%.0f m over the ground: not built at once" % lowest)
	assert_eq(s.jobs_in_flight(), WorldSurface.MAX_JOBS)
	assert_eq(queued, WorldSurface.MAX_JOBS, "every job in flight is its footprint's (%d of %d)" % [
		queued, s.jobs_in_flight()])
	a.remove_from_group(AsteroidStream.SPACE_ANCHOR)
	s.finish()

## Final review M5: the solid ground's ConcavePolygonShape3Ds are made and
## first assigned on worker threads, which only GodotPhysics3D allows. A
## change of physics engine (Jolt) must move those builds to the main thread.
func test_the_physics_engine_allows_shapes_built_on_workers():
	var engine := str(ProjectSettings.get_setting("physics/3d/physics_engine", "DEFAULT"))
	assert_true(engine in ["DEFAULT", "GodotPhysics3D"],
		"physics/3d/physics_engine is %s: WorldSurface builds and assigns collision shapes on worker threads, which relies on GodotPhysics3D" % engine)

# --- easing detail in (the wadis land spec §8.2) -------------------------------

func test_chunks_draw_with_the_easing_material_and_the_far_mesh_does_not():
	var m := WorldSurface.ground_material()
	assert_is(m, ShaderMaterial)
	assert_eq(WorldSurface.ground_material(), m, "one material for every chunk")
	assert_is(BodyLook.material(false), StandardMaterial3D)
	var s := _surface(500.0)
	s.finish()
	for c: Node in s.get_children():
		if c is MeshInstance3D:
			assert_eq((c as MeshInstance3D).material_override, m)

## Updates toward `focus` until `done` says so (at most `ticks`), the jobs waited
## for and the prune let run each tick; true if it did.
func _run_until(s: WorldSurface, focus: UniversePoint, ticks: int, done: Callable) -> bool:
	for tick in ticks:
		s.update(focus)
		for id: int in s._jobs.values():
			WorkerThreadPool.wait_for_task_completion(id)
		s._jobs.clear()
		s._prune_due = true
		s._since_prune = WorldSurface.PRUNE_TICKS
		if done.call():
			return true
	return false

func test_a_chunk_shown_where_its_parent_was_drawn_eases_in():
	var s := _surface(3000.0)
	s.finish()
	var low := _above(_planet(), s, 400.0)
	_universe.origin = low
	var found: Array[Vector4i] = []
	var easing := func() -> bool:
		for k in s.visible_chunks():
			if s.is_easing(k):
				found.append(k)
		return found.size() > 0
	assert_true(_run_until(s, low, 400, easing), "some chunk eased in")
	var k := found[0]
	assert_eq(s.ease_of(k), 0.0, "from its parent's shape")
	s._ease(WorldSurface.EASE_TIME * 0.5)
	assert_almost_eq(s.ease_of(k), 0.5, 0.01)
	s._ease(WorldSurface.EASE_TIME)
	assert_eq(s.ease_of(k), 1.0)
	assert_false(s.is_easing(k))

func test_a_merge_keeps_the_children_easing_down_then_shows_the_parent():
	var s := _surface(300.0)
	s.finish()
	var high := _above(_planet(), s, 4000.0)
	_universe.origin = high
	var fading: Array[Vector4i] = []
	var easing := func() -> bool:
		for k in s.visible_chunks():
			if s.is_easing(k) and not s.leaves.has(k):
				fading.append(k)
		return fading.size() > 0
	assert_true(_run_until(s, high, 600, easing), "children kept drawing, easing down")
	var k := fading[0]
	var parent: Vector4i = s._fading[k]
	assert_true(s._chunks.has(parent), "the chunk it gives way to is built")
	assert_false(s.visible_chunks().has(parent), "and waits while they ease")
	s._ease(WorldSurface.EASE_TIME + 0.1)
	assert_false(s._chunks.has(k), "the child is gone")
	assert_true(s.visible_chunks().has(parent), "the parent shows")
	s.finish()
	assert_eq(s.visible_chunks().size(), s.leaves.size())
	for key in s.leaves:
		assert_eq(s.ease_of(key), 1.0)

## A leaf of a settled surface and a chunk two levels under it, built and made, hidden.
func _leaf_and_grandchild(s: WorldSurface) -> Array[Vector4i]:
	var leaf := Vector4i(-1, -1, -1, -1)
	for k in s.leaves:
		if k.y > 0:
			leaf = k
			break
	var g := CubeSphere.children(CubeSphere.children(leaf)[0])[0]
	s._make_chunk(TerrainChunkData.build(s.terrain, g), false)
	return [leaf, g]

func test_a_chunk_that_skips_a_level_still_eases_in():
	var s := _surface(3000.0)
	s.finish()
	var lg := _leaf_and_grandchild(s)
	s.leaves.assign([lg[1]])
	s._leaf_set = {lg[1]: true}
	s._prune_chunks()
	assert_true(s.visible_chunks().has(lg[1]), "the grandchild is shown")
	assert_false(s._chunks.has(lg[0]), "where its grandparent was")
	assert_true(s.is_easing(lg[1]), "eased in, though its parent was never drawn")
	assert_eq(s.ease_of(lg[1]), 0.0)

func test_a_merge_over_two_levels_eases_down_and_the_ancestor_fades_in():
	var s := _surface(3000.0)
	s.finish()
	var lg := _leaf_and_grandchild(s)
	s.leaves.assign([lg[1]])
	s._leaf_set = {lg[1]: true}
	s._prune_chunks()
	s._ease(WorldSurface.EASE_TIME * 2.0)
	assert_false(s.is_easing(lg[1]))
	# The ancestor is wanted and built again; the grandchild is drawn two levels below it.
	s._make_chunk(TerrainChunkData.build(s.terrain, lg[0]), false)
	s.leaves.assign([lg[0]])
	s._leaf_set = {lg[0]: true}
	s._prune_chunks()
	assert_true(s.visible_chunks().has(lg[1]), "the grandchild keeps drawing")
	assert_true(s.is_easing(lg[1]), "easing down")
	assert_false(s.visible_chunks().has(lg[0]), "the ancestor waits")
	s._ease(WorldSurface.EASE_TIME + 0.1)
	assert_false(s._chunks.has(lg[1]), "the grandchild is gone")
	assert_true(s.visible_chunks().has(lg[0]), "the ancestor shows")

# --- coming into focus by distance (the wadis land spec §8.6) -------------------

## The directions to the middles of the plan's cells (its nodes at
## PlanMap.PLAN_DEPTH) with the most height under them and the least: its
## steepest node, and its flattest.
func _steepest_and_flattest(plan: WorldPlan) -> Array[Vector3]:
	var depth := PlanMap.PLAN_DEPTH
	var n := 1 << depth
	var most := -INF
	var least := INF
	var steep := Vector3.UP
	var flat := Vector3.UP
	for f in CubeSphere.FACES:
		for y in n:
			for x in n:
				var key := Vector4i(f, depth, x, y)
				var b := plan.bounds_of(key)
				var span := b.y - b.x
				if span > most:
					most = span
					steep = (CubeSphere.node_bound(key, 1.0, 0.0)[0] as Vector3).normalized()
				if span < least:
					least = span
					flat = (CubeSphere.node_bound(key, 1.0, 0.0)[0] as Vector3).normalized()
	gut.p("the plan's steepest cell has %.0f m of height under it, its flattest %.1f m" % [most, least])
	return [steep, flat]

## The furthest `key` is ever split at: from fresh at its split factor, and kept
## split by its hysteresis till its merge factor (WorldSurface.split_factor).
func _splits_at(s: WorldSurface, key: Vector4i) -> float:
	var r := s.terrain.radius
	return maxf(WorldSurface.split_factor(key, r, s.terrain.plan, false),
		WorldSurface.split_factor(key, r, s.terrain.plan, true)) * CubeSphere.edge_m(r, key.y)

func test_a_chunk_at_its_band_far_end_draws_its_parents_shape():
	var s := _surface_on(_wadis(), 300.0, Vector3.ZERO)
	s.finish()
	var k := Vector4i(-1, -1, -1, -1)
	for leaf in s.leaves:
		if leaf.y > 0:
			k = leaf
			break
	var band := s.morph_band(k)
	assert_lt(band.x, band.y, "near before far")
	assert_eq(WorldSurface.drawn_ease(1.0, band, band.y), 0.0, "at the far end: the parent's shape")
	assert_eq(WorldSurface.drawn_ease(1.0, band, band.y + 100.0), 0.0, "and beyond it")
	assert_eq(WorldSurface.drawn_ease(1.0, band, band.x), 1.0, "at the near end: its own")
	assert_eq(WorldSurface.drawn_ease(1.0, band, band.x * 0.5), 1.0, "and nearer")
	var mid := WorldSurface.drawn_ease(1.0, band, (band.x + band.y) * 0.5)
	assert_almost_eq(mid, 0.5, 1e-6, "halfway, half")
	assert_eq(WorldSurface.drawn_ease(0.25, band, band.x), 0.25, "the timer's ease when it is the lesser")
	# The chunk carries its band, and what the shader moves its vertices by.
	var m := s._chunks[k] as MeshInstance3D
	assert_almost_eq(float(m.get_instance_shader_parameter(WorldSurface.BAND_NEAR_PARAM)), band.x, 1e-3)
	assert_almost_eq(float(m.get_instance_shader_parameter(WorldSurface.BAND_FAR_PARAM)), band.y, 1e-3)
	var data := TerrainChunkData.build(s.terrain, k)
	var arrays := WorldSurface.mesh_of(data).surface_get_arrays(0)
	assert_eq(arrays[Mesh.ARRAY_CUSTOM0], data.ease_by)
	assert_eq(arrays[Mesh.ARRAY_CUSTOM1], data.ease_normal)
	assert_eq(data.ease_normal.size(), data.positions.size() * 3, "a normal for every vertex")
	# At ease 0 a vertex is drawn where its parent's surface has it.
	for v in range(0, data.positions.size(), 97):
		var by := Vector3(data.ease_by[v * 3], data.ease_by[v * 3 + 1], data.ease_by[v * 3 + 2])
		assert_almost_eq(data.positions[v] + by, data.coarse[v], Vector3.ONE * 1e-3)

## A surface on WADIS set up and nothing built: its rules, to ask.
func _wadis_rules() -> WorldSurface:
	_universe = Universe.new()
	add_child_autofree(_universe)
	var p := SystemRecipe.from_seed(1337).body(&"p3")
	p.recipe = _wadis()
	var s := WorldSurface.new()
	s.setup(p, _universe)
	autofree(s)
	return s

## `key`'s chunk built as the surface builds it, and its band (band_for).
func _band_of(s: WorldSurface, key: Vector4i) -> Vector2:
	return WorldSurface.band_for(TerrainChunkData.build(s.terrain, key), s.terrain.radius, s.terrain.plan)

func test_a_chunk_is_its_own_shape_before_it_splits():
	var s := _wadis_rules()
	for d in _steepest_and_flattest(s.terrain.plan):
		for depth in s.depth_max + 1:
			var k := CubeSphere.key_for(d, depth)
			assert_gt(_band_of(s, k).x, _splits_at(s, k), "%s: its own shape out past where it splits" % k)

func test_a_chunk_made_carries_its_band():
	var s := _surface_on(_wadis(), 300.0, Vector3.ZERO)
	s.finish()
	for k: Vector4i in s._chunks:
		assert_eq(s.morph_band(k), _band_of(s, k), "%s: the band its build gives" % k)
	assert_eq(s.morph_band(Vector4i(0, 0, 0, 0)), WorldSurface.NO_BAND, "a root is only ever its own shape")

## The grid points of `child`'s parent (`parent`, its build) drawn as the GPU
## draws them with the eye at `eye` (relative to the child's centre) and the
## parent's timer run out (the shader's twin, drawn_ease), and the child's grid
## points where that drawn surface has them: on a parent corner, or halfway along
## its edge or its diagonal (build() splits each quad i00-i11), relative to the
## child's centre. [those points, the least ease of any parent grid point].
func _parent_drawn(s: WorldSurface, parent: TerrainChunkData, child: TerrainChunkData, eye: Vector3) -> Array:
	var n := CubeSphere.QUADS
	var half := n / 2
	var off := Vector3(parent.centre - child.centre)
	var band := WorldSurface.band_for(parent, s.terrain.radius, s.terrain.plan)
	var drawn := PackedVector3Array()
	drawn.resize(parent.grid.size())
	var least := 1.0
	for g in parent.grid.size():
		var own := parent.grid[g] + off
		var e := WorldSurface.drawn_ease(1.0, band, eye.distance_to(own))
		least = minf(least, e)
		drawn[g] = own + (parent._coarse_grid[g] + off - own) * (1.0 - e)
	var ox := (child.key.z & 1) * half
	var oy := (child.key.w & 1) * half
	var out := PackedVector3Array()
	for j in n + 1:
		for i in n + 1:
			var a := (oy + (j >> 1)) * (n + 1) + ox + (i >> 1)
			var b := (oy + ((j + 1) >> 1)) * (n + 1) + ox + ((i + 1) >> 1)
			out.append((drawn[a] + drawn[b]) * 0.5)
	return [out, least]

## A split of `key` moves nothing (the wadis land spec §8.2, §8.6): when its
## children show, each at ease 0 (its timer just started, so drawn where its
## coarse grid is, whatever its band), every grid point of each, the far corners
## too, is where `key`'s chunk drew it, with the eye as far off as it can be while
## `key` is split (its merge factor's edges plus its corner chord from the ground
## under its middle, and RESELECT_AFTER since the selection), beyond the middle
## from each corner in turn. [the worst gap in metres, the child with the most
## height under it, the parent's band, the parent's height from least to most].
func _a_split_moves_nothing(s: WorldSurface, key: Vector4i) -> Array:
	var n := CubeSphere.QUADS
	var r := s.terrain.radius
	var parent := TerrainChunkData.build(s.terrain, key)
	var b := CubeSphere.node_bound(key, r, 0.0)
	var up := (b[0] as Vector3).normalized()
	var ground := up * (r + s.terrain.height_at(up))
	var reach := _splits_at(s, key) + float(b[1]) + WorldSurface.RESELECT_AFTER - 0.01
	var children: Array[TerrainChunkData] = []
	var steepest := key
	var most := -INF
	for c in 4:
		var child := TerrainChunkData.build(s.terrain,
			Vector4i(key.x, key.y + 1, key.z * 2 + (c & 1), key.w * 2 + (c >> 1)))
		children.append(child)
		var span := _height_span(child)
		if span > most:
			most = span
			steepest = child.key
	var worst := 0.0
	for corner in [0, n, n * (n + 1), (n + 1) * (n + 1) - 1]:
		var far_point := Vector3(parent.centre) + parent.grid[corner]
		var eye := ground + (ground - far_point).normalized() * reach
		for child in children:
			var drawn := _parent_drawn(s, parent, child, eye - Vector3(child.centre))
			assert_eq(drawn[1], 1.0, "%s, eye beyond corner %d: drawn whole in its own shape" % [key, corner])
			var at: PackedVector3Array = drawn[0]
			for g in child.grid.size():
				worst = maxf(worst, (child._coarse_grid[g] - at[g]).length())
	var edge := CubeSphere.edge_m(r, key.y)
	assert_lt(worst, 2e-3 + edge * 1e-6, "%s: each child starts where its parent drew it" % key)
	return [worst, steepest, WorldSurface.band_for(parent, r, s.terrain.plan), _height_span(parent)]

## The metres between the lowest and highest of `data`'s grid points.
func _height_span(data: TerrainChunkData) -> float:
	var lo := INF
	var hi := -INF
	for g in data.grid:
		var h := (Vector3(data.centre) + g).length()
		lo = minf(lo, h)
		hi = maxf(hi, h)
	return hi - lo

func test_a_split_moves_nothing_on_flat_ground():
	var s := _wadis_rules()
	var flat := _steepest_and_flattest(s.terrain.plan)[1]
	for depth in s.depth_max:
		var k := CubeSphere.key_for(flat, depth)
		var got := _a_split_moves_nothing(s, k)
		var band: Vector2 = got[2]
		var edge := CubeSphere.edge_m(s.terrain.radius, depth)
		gut.p("flat %s (%.0f m of height, edge %.0f m): band %.2f-%.2f edges, worst gap %.4f m" % [k,
			got[3], edge, band.x / edge, band.y / edge, got[0]])

## Down from the plan's steepest cell's ancestors, then into whichever child has
## the most height under it, to the finest that can split.
func test_a_split_moves_nothing_on_a_steep_node():
	var s := _wadis_rules()
	var top := CubeSphere.key_for(_steepest_and_flattest(s.terrain.plan)[0], PlanMap.PLAN_DEPTH)
	var k := top
	while k.y > 0:
		k = CubeSphere.parent(k)
	while k.y < s.depth_max:
		var got := _a_split_moves_nothing(s, k)
		var band: Vector2 = got[2]
		var edge := CubeSphere.edge_m(s.terrain.radius, k.y)
		gut.p("steep %s (%.0f m of height, edge %.0f m): band %.2f-%.2f edges, worst gap %.4f m" % [k,
			got[3], edge, band.x / edge, band.y / edge, got[0]])
		if k.y < top.y:
			var next := top
			while next.y > k.y + 1:
				next = CubeSphere.parent(next)
			k = next
		else:
			k = got[1]

func test_a_band_has_width():
	var s := _wadis_rules()
	for d in _steepest_and_flattest(s.terrain.plan):
		for depth in range(1, s.depth_max + 1):
			var band := _band_of(s, CubeSphere.key_for(d, depth))
			assert_gt(band.y - band.x, WorldSurface.MIN_BAND, "depth %d: near before far" % depth)
	assert_eq(WorldSurface.drawn_ease(1.0, Vector2(50.0, 50.0), 49.0), 1.0, "a band of no width: own inside it")
	assert_eq(WorldSurface.drawn_ease(1.0, Vector2(50.0, 50.0), 51.0), 0.0, "and the parent's past it")

## The ease the ground draws at a sample of every shown chunk's vertices (the
## shader's CPU twin, by the eye on the shared material), and the eye: [eye, eases].
func _drawn_eases(s: WorldSurface) -> Array:
	var eye: Vector3 = WorldSurface.ground_material().get_shader_parameter(WorldSurface.EYE_PARAM)
	var eases := PackedFloat32Array()
	for k in s.visible_chunks():
		var m := s._chunks[k] as MeshInstance3D
		var positions: PackedVector3Array = m.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var band := s.morph_band(k)
		for v in range(0, positions.size(), 61):
			eases.append(WorldSurface.drawn_ease(s.ease_of(k), band, eye.distance_to(m.global_position + positions[v])))
	return [eye, eases]

func test_hovering_still_nothing_eases():
	var s := _surface_on(_wadis(), 200.0, Vector3.ZERO)
	s.finish()
	var focus := _universe.to_universe(_universe.focus.global_position)
	s._process(1.0 / 60.0)
	var before := _drawn_eases(s)
	assert_almost_eq(before[0] as Vector3, _universe.focus.global_position, Vector3.ONE * 1e-3,
		"with no camera, the eye is the focus")
	var shown := s.visible_chunks()
	for tick in 180:
		s.update(focus)
		s._process(1.0 / 60.0)
		assert_true(s._easing.is_empty(), "tick %d: no timer ease runs" % tick)
	assert_eq(s.visible_chunks(), shown, "the same chunks shown")
	var after := _drawn_eases(s)
	assert_eq(after[0], before[0], "the eye has not moved")
	assert_eq(after[1], before[1], "no vertex's ease has changed")

## Aboard, you see the outside through the canopy (CanopyPortal): the camera
## under the interior stands where the interior never moves, so the eye is the
## ship's canopy camera; outside it (the chase camera) the eye is the camera.
func test_the_eye_aboard_is_the_canopy_camera():
	var holder := Node3D.new()
	add_child_autofree(holder)
	var ship: Ship = load("res://scenes/ship.tscn").instantiate()
	ship.interior_slot = 3
	holder.add_child(ship)
	var inside := Camera3D.new()
	ship.interior.add_child(inside)
	inside.make_current()
	assert_eq(WorldSurface.outside_camera(get_viewport()), ship.canopy_camera, "aboard: the canopy's")
	ship.chase_camera.make_current()
	assert_eq(WorldSurface.outside_camera(get_viewport()), ship.chase_camera, "outside: its own")
	ship.chase_camera.clear_current()

func test_the_eye_follows_a_shift():
	var s := _surface_on(_wadis(), 200.0, Vector3.ZERO)
	s.finish()
	s._process(1.0 / 60.0)
	var eye: Vector3 = WorldSurface.ground_material().get_shader_parameter(WorldSurface.EYE_PARAM)
	_universe.shift(Vector3(2000, 0, -1000))
	assert_almost_eq(WorldSurface.ground_material().get_shader_parameter(WorldSurface.EYE_PARAM) as Vector3,
		eye - Vector3(2000, 0, -1000), Vector3.ONE * 1e-3, "moved with everything outside")

# --- asking ahead (the wadis land spec §8.4) ------------------------------------

## A surface on WADIS with the focus `altitude` m over its ground, moving at
## `velocity` (the focus is a body of that velocity, as the hull is).
func _surface_on(recipe: WorldRecipe, altitude: float, velocity: Vector3) -> WorldSurface:
	_universe = Universe.new()
	add_child_autofree(_universe)
	var p := SystemRecipe.from_seed(1337).body(&"p3")
	p.recipe = recipe   # its plan was built once, by _wadis()
	var s := WorldSurface.new()
	s.setup(p, _universe)
	add_child_autofree(s)
	s.build_roots()
	var mover := RigidBody3D.new()
	add_child_autofree(mover)
	mover.linear_velocity = velocity
	_universe.focus = mover
	var focus := _above(p, s, altitude)
	_universe.origin = focus
	mover.global_position = _universe.to_engine(focus)
	s.update(focus)
	return s

## A surface on WADIS with an anchor (a hull) `altitude` m over the water above
## sea at least 100 m deep: its ground is far under it, the water close.
func _surface_with_hull_over_sea(altitude: float) -> WorldSurface:
	var probe := WorldTerrain.new(_wadis())
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var d := Vector3.UP
	for i in 20000:
		var c := _random_dir(rng)
		if probe.height_at(c) < probe.sea_level - 100.0:
			d = c
			break
	assert_lt(probe.height_at(d), probe.sea_level - 100.0, "found deep sea")
	_universe = Universe.new()
	add_child_autofree(_universe)
	var p := SystemRecipe.from_seed(1337).body(&"p3")
	p.recipe = _wadis()
	var s := WorldSurface.new()
	s.setup(p, _universe)
	add_child_autofree(s)
	s.build_roots()
	var at := p.point.plus(d * (p.radius + s.terrain.sea_level + altitude))
	_universe.origin = at
	s.update(at)
	var a := RigidBody3D.new()
	a.freeze = true
	a.collision_mask = BodyProxy.LAYER
	a.add_to_group(AsteroidStream.SPACE_ANCHOR)
	a.add_to_group(Universe.EXTERIOR_SPACE)
	add_child_autofree(a)
	a.global_position = _universe.to_engine(at)
	return s

## Task 20: a hull over the water is near the surface, so the ground under the
## water is solid for it (the seabed is far under: it would not be, by ground).
func test_hulls_over_the_sea_want_solid_chunks():
	var s := _surface_with_hull_over_sea(10.0)
	var wanted := s._solid_wanted().size()
	s.finish()   # the chunks it queued are built before the surface is freed
	assert_gt(wanted, 0)

func test_a_hull_high_over_the_sea_wants_none():
	var s := _surface_with_hull_over_sea(2000.0)
	var wanted := s._solid_wanted().size()
	s.finish()
	assert_eq(wanted, 0)

## The finest chunk `metres` from the focus along `direction` (engine axes).
func _leaf_toward(s: WorldSurface, direction: Vector3, metres: float) -> Vector4i:
	var p := s.universe.to_universe(s.universe.focus.global_position).minus(s.body.point)
	return CubeSphere.key_for((p + direction * metres).normalized(), s.depth_max)

func test_ground_ahead_is_asked_for_before_ground_behind():
	var s := _surface_on(_wadis(), 30.0, Vector3(0, 0, -200.0))   # moving 200 m/s along -z
	var ahead := _leaf_toward(s, Vector3(0, 0, -1), 300.0)
	var behind := _leaf_toward(s, Vector3(0, 0, 1), 300.0)
	assert_lt(s._rank(ahead), s._rank(behind))

func test_a_still_focus_asks_for_the_nearest_first():
	var s := _surface_on(_wadis(), 30.0, Vector3.ZERO)
	var near := _leaf_toward(s, Vector3(0, 0, -1), 100.0)
	var far := _leaf_toward(s, Vector3(0, 0, -1), 600.0)
	assert_lt(s._rank(near), s._rank(far))

# --- build cost (the wadis land spec §8.4, Task 19) -------------------------------

## A job takes a terrain no other job is using and gives it back with its
## result: making one cost ~8 ms on WADIS, a third of a chunk's build, and
## every chunk made one. So a world's jobs make no more terrains than run at
## once, however many chunks they build.
func test_the_jobs_use_their_terrains_again():
	var s := _surface_on(_wadis(), 30.0, Vector3.ZERO)
	s.finish()
	assert_gt(s.chunk_count(), WorldSurface.MAX_JOBS * 4, "many chunks built")
	assert_between(s.terrains_made, 1, WorldSurface.MAX_JOBS)

## A terrain that has built other chunks (coarse and fine, here and far off)
## builds the same chunk to the bit as a new one: nothing a build leaves in it
## (its lazy noises, its plan's scratch fields) changes the ground.
func test_a_used_terrain_builds_what_a_new_one_does():
	var used := WorldTerrain.new(_wadis())
	var rng := RandomNumberGenerator.new()
	rng.seed = 19
	var depth := CubeSphere.depth_for(used.radius)
	var keys: Array[Vector4i] = []
	for i in 6:
		keys.append(CubeSphere.key_for(_random_dir(rng), [depth, depth - 3, depth - 6][i % 3]))
	for k in keys:
		var again := TerrainChunkData.build(used, k)
		var fresh := TerrainChunkData.build(WorldTerrain.new(_wadis()), k)
		assert_eq(again.positions, fresh.positions, "%s positions" % k)
		assert_eq(again.colours, fresh.colours, "%s colours" % k)
		assert_eq(again.ease_by, fresh.ease_by, "%s ease" % k)
		assert_eq(again.faces, fresh.faces, "%s faces" % k)

## Flown on, every level splits ahead and merges behind. A drawn chunk let go
## of because it is split is kept hidden, out of the drawn chunks, and drawn
## again with no build once it is a leaf again; once it is no longer split
## either, it is freed (Task 19: those merges were about one drawn build in six).
func test_a_chunk_split_away_is_drawn_again_with_no_build():
	var s := _surface(300.0)
	s.finish()
	var p := _planet()
	s.update(_above(p, s, 20.0))
	s.finish()
	var kept: Array = s._kept.keys()
	assert_gt(kept.size(), 0, "chunks split away are kept")
	for k: Vector4i in kept:
		assert_true(s._split.has(k), "%s is split" % k)
		assert_false(s._chunks.has(k), "%s is not among the drawn chunks" % k)
		assert_false((s._kept[k] as MeshInstance3D).visible, "%s is hidden" % k)
		assert_true((s._kept[k] as Node).is_in_group(Universe.EXTERIOR_SPACE), "%s shifts" % k)
	# Climbing back: each kept chunk is drawn again the moment it is a leaf.
	var back := {}
	var alt := 20.0
	while alt < 3000.0:
		alt += 40.0
		s.update(_above(p, s, alt))
		for k: Vector4i in kept:
			if s._leaf_set.has(k) and not back.has(k):
				back[k] = true
				assert_true(s._chunks.has(k), "%s is drawn again" % k)
				assert_false(s._jobs.has(k), "%s is not built again" % k)
	assert_gt(back.size(), 0, "some are leaves again")
	s.finish()
	assert_eq(s.visible_chunks().size(), s.leaves.size(), "every leaf drawn once")
	for k: Vector4i in s._kept:
		assert_true(s._split.has(k), "only split chunks stay kept")
	s.update(_above(p, s, 80000.0))
	s.finish()
	for k: Vector4i in kept:
		assert_false(s._kept.has(k) and not s._split.has(k), "%s is freed once no longer split" % k)

## Choosing the leaves and sorting out the drawn chunks each cost milliseconds;
## on one tick together they made the worst frames of a low flight (Task 19). A
## tick that chose the leaves leaves the prune to the next.
func test_a_tick_that_chose_the_leaves_does_not_prune():
	var s := _surface(500.0)
	s.finish()
	s._prune_due = true
	s._since_prune = WorldSurface.PRUNE_TICKS
	s._prune(false, true)
	assert_true(s._prune_due, "not on the tick that chose")
	s._prune(false, false)
	assert_false(s._prune_due, "on the next")
	s._prune_due = true
	s._prune(true, true)
	assert_false(s._prune_due, "at once when asked to")
	s._prune_due = true
	for i in 2 * WorldSurface.PRUNE_TICKS - 1:
		s._prune(false, true)
	assert_true(s._prune_due, "not while every tick chooses, for a while")
	s._prune(false, true)
	assert_false(s._prune_due, "but not for long")

## Flown fast (the focus moving RESELECT_AFTER or more every tick, so every tick
## chooses the leaves), the prune still runs: what is no longer wanted is let go
## and every leaf is shown. Diving, each coarse chunk split away goes with no
## ease, so only the prune lets it go (re-review 1 of Task 19).
func test_a_fast_flight_still_prunes():
	var s := _surface(3000.0)
	s.finish()
	var p := _planet()
	var coarse: Array = s._chunks.keys()
	var alt := 3000.0
	var longest := 0
	var ticks := 0
	var settled := 0
	while ticks < 2000 and settled < 3 * WorldSurface.PRUNE_TICKS:
		ticks += 1
		alt = maxf(alt - 15.0, 300.0)
		if alt == 300.0:
			alt = 300.0 + 15.0 * (ticks % 2)
		s.update(_above(p, s, alt))
		longest = maxi(longest, s._since_prune)
		OS.delay_msec(2)
		var built := s._jobs.is_empty() and s.leaves.all(func(k: Vector4i) -> bool: return s._chunks.has(k))
		settled = settled + 1 if alt <= 315.0 and built else 0
	assert_lt(ticks, 2000, "the ground caught up")
	assert_lte(longest, 2 * WorldSurface.PRUNE_TICKS, "never long without a prune")
	for k: Vector4i in coarse:
		if not s._leaf_set.has(k) and not s._fading.has(k):
			assert_false(s._chunks.has(k), "%s, split away, is let go" % k)
	for k: Vector4i in s.leaves:
		assert_false(s._hidden.has(k), "leaf %s is shown" % k)

## _below_any shares its walk through `memo`, and answers as a walk to the root.
func test_below_any_with_a_shared_memo_answers_as_a_walk_does():
	var s := _surface(30.0)
	s.finish()
	var set := {}
	for k: Vector4i in s.leaves.slice(0, 8):
		set[CubeSphere.parent(k)] = true
	var memo := {}
	for k: Vector4i in s._chunks:
		var walked := false
		var p := k
		while p.y > 0:
			p = CubeSphere.parent(p)
			if set.has(p):
				walked = true
				break
		assert_eq(WorldSurface._below_any(k, set, memo), walked, "%s" % k)

# --- hulls and the water (Task 22) ----------------------------------------------

## A hull over deep sea has the water solid under it, on WATER_LAYER only, as a
## child of the solid chunk (so a floating-origin shift moves it), and no seabed
## the hull can't reach: the seabed 100 m down is not built into collision.
func test_a_hull_over_deep_sea_has_the_water_body_and_no_seabed():
	var s := _surface_with_hull_over_sea(10.0)
	s._solid_wanted()
	assert_gt(s._solid.size(), 0, "the gate made the chunks under it solid")
	for k: Vector4i in s._solid:
		var b: StaticBody3D = s._solid[k]
		var water := WorldSurface.water_body_of(b)
		assert_eq(water.get_parent(), b, "the water is the solid's child")
		assert_eq(water.collision_layer, WorldSurface.WATER_LAYER)
		assert_eq(water.collision_mask, 0)
		assert_eq(b.collision_layer & WorldSurface.WATER_LAYER, 0, "the ground is not on the water's layer")
		assert_not_null((water.get_child(0) as CollisionShape3D).shape, "%s: water" % k)
		assert_null((b.get_child(0) as CollisionShape3D).shape, "%s: no seabed" % k)
	s.finish()

## A solid body let go of keeps neither shape, and is used again with the next's.
func test_a_solid_let_go_keeps_no_water_either():
	var s := _surface_with_hull_over_sea(10.0)
	s._solid_wanted()
	var k: Vector4i = s._solid.keys()[0]
	var b: StaticBody3D = s._solid[k]
	s._let_go_solid(k)
	assert_null((WorldSurface.water_body_of(b).get_child(0) as CollisionShape3D).shape)
	assert_eq(s.spare_solids(), 1)
	s.finish()

## The hull's analytic floor is the sea's: a hull under the water is lifted out
## of it, over the surface, and an avatar (no WATER_LAYER in its mask) is not.
func test_a_hull_under_the_water_is_lifted_over_it():
	WorldSurface.warn_on_floor = false
	var s := _surface_with_hull_over_sea(-20.0)
	var a: RigidBody3D = get_tree().get_nodes_in_group(AsteroidStream.SPACE_ANCHOR)[0]
	a.collision_mask = BodyProxy.LAYER | WorldSurface.WATER_LAYER
	a.freeze = false
	s._keep_anchors_above_ground()
	WorldSurface.warn_on_floor = true
	assert_eq(s.floor_fired, 1)
	var local := _universe.to_universe(a.global_position).minus(s.body.point)
	assert_gte(s.terrain.surface_altitude_of(local), 0.0, "over the water")
	s.finish()

func test_a_body_that_only_masks_the_ground_is_left_in_the_water():
	WorldSurface.warn_on_floor = false
	var s := _surface_with_hull_over_sea(-20.0)
	var a: RigidBody3D = get_tree().get_nodes_in_group(AsteroidStream.SPACE_ANCHOR)[0]
	s._keep_anchors_above_ground()
	WorldSurface.warn_on_floor = true
	assert_eq(s.floor_fired, 0, "the seabed is 100 m under it, and the sea is not its floor")
	assert_eq(a.collision_mask, BodyProxy.LAYER)
	s.finish()

## Only hulls mask the water (the wadis land spec §7.3): the avatar, items, NPCs
## and strays (items) go through it.
func test_only_hulls_mask_the_water():
	assert_eq(WorldSurface.WATER_LAYER, 256, "physics layer 9")
	var layers := [BodyProxy.LAYER, AsteroidBody.LAYER, Npc.LAYER, 1, 2, 4, 16, 32, 64]
	for l: int in layers:
		assert_eq(l & WorldSurface.WATER_LAYER, 0, "layer bit %d is not the water's" % l)
	for mask: int in [Avatar.COLLISION_MASK, Avatar.SUIT_MASK, Item.MASK, Item.SPACE_MASK, Npc.MASK_INSIDE, Npc.MASK_OUTSIDE]:
		assert_eq(mask & WorldSurface.WATER_LAYER, 0, "mask %d leaves the water to hulls" % mask)

## What WATER_FRICTION must do: a hull lying on a water body with nothing to
## drive it drifts to a stop. A box on a sheet, pulled down at WADIS's 5.28 m/s2, set
## moving at 20 m/s.
func test_a_hull_lying_on_the_water_drifts_to_a_stop():
	var sheet := StaticBody3D.new()
	sheet.collision_layer = WorldSurface.WATER_LAYER
	var slick := PhysicsMaterial.new()
	slick.friction = WorldSurface.WATER_FRICTION
	sheet.physics_material_override = slick
	var floor_shape := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(4000, 1, 4000)
	floor_shape.shape = slab
	sheet.add_child(floor_shape)
	sheet.position = Vector3(0, -0.5, 0)
	add_child_autofree(sheet)
	var hull := RigidBody3D.new()
	hull.collision_mask = 1 | WorldSurface.WATER_LAYER
	hull.can_sleep = false
	hull.gravity_scale = 0.0
	hull.constant_force = Vector3(0, -5.28, 0)   # mass 1: WADIS's pull (5.28 m/s2) on a kilo
	var box := CollisionShape3D.new()
	var hull_box := BoxShape3D.new()
	hull_box.size = Vector3(10, 2, 10)
	box.shape = hull_box
	hull.add_child(box)
	hull.position = Vector3(0, 1.0, 0)
	add_child_autofree(hull)
	await wait_physics_frames(5)
	hull.linear_velocity = Vector3(20, 0, 0)
	var stopped := -1.0
	for i in 60 * 40:
		await wait_physics_frames(1)
		if hull.linear_velocity.length() < 0.1:
			stopped = i / 60.0
			break
	gut.p("drifted to a stop in %.1f s from 20 m/s" % stopped)
	assert_gt(stopped, 0.0, "it stops")
	assert_lt(stopped, 30.0, "in a reasonable time")
	assert_gt(stopped, 8.0, "but not at once")

## A land chunk's solid body has no water body: a second, empty body each would
## double the physics server's solid bodies.
func test_a_land_chunk_has_no_water_body():
	var s := _surface(3000.0)
	var a := _anchor(s, 5.0)
	s.update(_universe.to_universe(a.global_position))
	assert_gt(s._solid.size(), 0)
	for k: Vector4i in s._solid:
		var b: StaticBody3D = s._solid[k]
		assert_eq(b.get_child_count(), 1, "just its ground shape")
		assert_null(WorldSurface.water_body_of(b))
	s.finish()

## Every water body shares one slick material.
func test_the_water_bodies_share_one_material():
	var s := _surface_with_hull_over_sea(10.0)
	s._solid_wanted()
	var seen := {}
	for k: Vector4i in s._solid:
		seen[WorldSurface.water_body_of(s._solid[k]).physics_material_override] = true
	assert_eq(seen.size(), 1)
	assert_almost_eq((seen.keys()[0] as PhysicsMaterial).friction, WorldSurface.WATER_FRICTION, 0.0001)
	s.finish()
