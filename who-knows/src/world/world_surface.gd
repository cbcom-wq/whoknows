class_name WorldSurface
extends Node3D

## A world's ground at its true place and size
## (docs/superpowers/specs/2026-09-30-world-scale-design.md §5): a quadtree on
## each face of a cube-sphere, split finer where the focus is near and never
## drawn behind the horizon, each leaf one chunk of TerrainChunkData built on
## a worker thread and turned into a mesh here within a budget a tick.
##
## Nothing is a hole while it works, bar the horizon (the spec §13.9): a node
## stays drawn until every leaf beneath it that replaces it is built, and a
## chunk shows only while nothing drawn above it does. The six coarsest are
## built at once, so the world is whole on its first frame.
##
## Round every space anchor near the ground its finest chunks are solid too
## (§5.5): those under its footprint made solid at once once it is about to
## touch (a worker's result if there is one), the rest streamed, the
## footprint's first. If an anchor ever ends up more than FLOOR_SLACK under the ground
## -- a chunk late, or continuous collision missing -- it is lifted out and a
## warning logged. That should never happen; the probe counts it.
##
## The floating origin (CLAUDE.md): this node never moves and is not a member;
## each chunk is a member of Universe.EXTERIOR_SPACE of its own, placed from
## its UniversePoint when made. The boulders and grass round the focus are its
## CoverField's (a child that never moves either; its blocks are members).
##
## Choosing the leaves is pure (the statics below). A node is culled by its
## cull bound (safe for the horizon) but split by its ground (the real ground
## under it, less the corner chord), so the bound's pad never makes a far chunk
## look near enough to split. The cull bound is the corner chord plus half the
## relief, or on a planned desert the plan's least and most height under the
## node (the wadis land spec §8.3), whose 2 km peaks would leave a relief pad
## culling almost nothing; and the horizon reaches by the plan's too.

## Split a node when the focus is within SPLIT times its edge of it; merge it
## again only beyond MERGE (§5.2). About 21 leaves a level at 1.5.
const SPLIT := 1.5
const MERGE := 1.8
## Chunk builds in flight at once.
const MAX_JOBS := 12
## A planned desert's cull bound is this many metres wider than its plan's
## bounds make it: the bounds are 32-bit floats, and so are the node's corners.
const PLAN_SLACK := 1.0
## Main-thread time a tick may spend turning finished chunks into nodes: the
## asteroids' own budget.
const APPLY_BUDGET_USEC := AsteroidStream.APPLY_BUDGET_USEC
## The leaves are chosen afresh once the focus has moved this far.
const RESELECT_AFTER := 10.0
## Chunks are asked for by how near they are to where the focus is and to where
## it will be this many seconds on along its velocity (the way ahead goes
## first), the second no further off than AHEAD_MAX metres.
const AHEAD_S := 2.0
const AHEAD_MAX := 1000.0
## Chunks with an edge this short or shorter cast shadows: the sun's shadows
## reach 2 km.
const SHADOW_EDGE := 512.0
## Below the ground by more than this, an anchor is lifted out (§5.5).
const FLOOR_SLACK := 0.5
## Node bounds kept between selections. A long low flight leaves a trail of
## them, nearly one a metre; past this many only the last selection's stay.
const BOUNDS_KEPT := 20000
## In low flight a chunk is made nearly every tick, and sorting out which
## drawn chunks show and go cost most of a millisecond each time (Task 7b): so
## it is done at most once in this many ticks. A chunk made in between waits
## hidden, the chunks it replaces still drawn, so nothing is a hole.
const PRUNE_TICKS := 8

## How long a chunk takes to ease its vertices from its parent's drawn shape to
## its own (or back), seconds (the wadis land spec §8.2). Since §8.6 a backstop:
## a chunk is drawn at the lesser of this ease and its distance's (morph_band),
## so one shown late, inside its band, still slides in rather than pops.
const EASE_TIME := 0.5
const EASE_PARAM := &"ease"

## Coming into focus by distance (the wadis land spec §8.6), the way CDLOD
## morphs: each vertex of a chunk is drawn in its parent's shape (and light) at
## or past its band's far end from the eye, in its own at or inside its near end
## (morph_band), smoothly between. The band's ends, per chunk, are these
## instance uniforms; the eye is the shared material's EYE_PARAM, an engine
## position set each frame (and moved by a shift).
const BAND_NEAR_PARAM := &"band_near"
const BAND_FAR_PARAM := &"band_far"
const EYE_PARAM := &"eye"
## The band of a chunk with no parent (a root): never anything but its own shape.
const NO_BAND := Vector2(1e20, 2e20)
## The band's near end is past the farthest vertex the chunk can have from the
## eye while it is split (band_of): so when its children show, each one drawn in
## its shape, every vertex of it was drawn in its own, and a split moves nothing,
## its far side too (Task 24a fix round 1). NEAR_SLACK edges more cover an eye
## that stands off the focus the selection was made for; the far end is
## BAND_WIDTH edges past the near end. A chunk shown with vertices inside its far
## end (its parent split when it was nearer than that) slides them in on the
## timer above.
const BAND_WIDTH := 0.5
const NEAR_SLACK := 0.1
## After the canopy has stood its camera this frame (CanopyPortal, 1000), so the
## eye is where the outside is seen from.
const EYE_PRIORITY := 1001

## Tests quieten the floor's warning when they set it off on purpose.
static var warn_on_floor := true

var body: SystemBody
var universe: Universe
## The one material every chunk is drawn with (ground_material). Shared by
## every surface, so its eye is the last one set: right while one world's ground
## is drawn at a time, as there is (tests' leftover surfaces aside).
static var _ground_material: ShaderMaterial
## The main thread's own; each job makes another.
var terrain: WorldTerrain
var depth_max := 0
var leaves: Array[Vector4i] = []
## The leaves as a set: key -> true.
var _leaf_set := {}
## The boulders and grass drawn round the focus: a child that never moves.
var cover: CoverField

var _split := {}
var _bounds := {}
## key -> MeshInstance3D
var _chunks := {}
## The drawn chunks _prune hid (a drawn chunk above them): key -> true.
var _hidden := {}
## Chunks whose ease is running: key -> how far, 0 (the parent's shape) to 1.
var _easing := {}
## key -> 1.0 rising (a chunk shown over its parent), -1.0 falling (a merge).
var _ease_dir := {}
## Chunks drawn that a built chunk above them is about to replace, easing down to
## their parent's shape: key -> that chunk above (the nearest ancestor that is a
## leaf, one level up or more). They stay shown till every one under it has got
## there.
var _fading := {}
## Those chunks above the fading ones, hidden meanwhile: key -> true.
var _holding := {}
## Scratch for _ease: the keys to let go of, kept to allocate nothing a frame.
var _ease_done: Array[Vector4i] = []
## Chunks that have eased all the way down and are let go at the next prune.
var _faded := {}
## Drawn chunks let go of while split, kept hidden and out of _chunks, drawn
## again with no build once they are leaves again (flown on, each level merges
## behind what it split ahead), freed once no longer split: never more than the
## split nodes. key -> MeshInstance3D, a member of the exterior as every chunk is.
var _kept := {}
## key -> task id
var _jobs := {}
## The roots' jobs and results (start_roots).
var _root_jobs := {}
var _roots_done := {}
## key -> TerrainChunkData, written by the jobs under _mutex.
var _done := {}
var _mutex := Mutex.new()
## Terrains no job is using, for the next job to take (under _mutex): making
## one cost about 8 ms on WADIS, a third of a chunk's build (Task 19). Each is
## used by one job at a time, so no noise is ever read by two threads at once.
var _spare_terrains: Array[WorldTerrain] = []
## How many terrains the jobs have made: at most MAX_JOBS.
var terrains_made := 0
var _selected_at: UniversePoint
var _local := Vector3.ZERO
## Where the focus will be AHEAD_S seconds on, from the centre (_local while it
## is still or has no body to read a velocity from).
var _ahead := Vector3.ZERO
## The eye the ground eases by, as last set: an engine position (_set_eye).
var _eye := Vector3.ZERO

## How many times an anchor was lifted out from under the ground.
var floor_fired := 0
## How many chunks the near-ground gate built on the main thread, having no
## worker's result to use (see _solid_now).
var gate_builds := 0
## key -> StaticBody3D
var _solid := {}
var _wanted_solid := {}
## anchor instance id -> {local, end, keys}: what keys_along last said for it.
var _solid_cache := {}
## anchor instance id -> {local, soon, keys}: its footprint and the way of its
## next two ticks, as the near-ground gate last worked them out (_gate_keys).
var _gate_cache := {}
## The keys some anchor near the ground needs first (its _gate_keys): key ->
## its place in that anchor's list, nearest first. _request and _apply put
## them before everything else. Filled afresh each _solid_wanted.
var _urgent := {}
## Solid bodies let go of, kept with no shape to be used again: making a
## StaticBody3D with its shape took ~0.3 ms (a hull at 120 m/s wants ~60 a
## second), setting a kept one's shape a few microseconds (Task 7b fix
## round 2). At most SPARE_SOLIDS; the rest are freed.
var _spare: Array[StaticBody3D] = []
var _solids_made := 0
const SPARE_SOLIDS := 64
## The physics layer (9) of a solid chunk's water body, which only hulls mask
## (Ship's exterior): the sea is solid to a hull and to nothing else, so the
## avatar, items, NPCs and strays go through it to the seabed or, on foot,
## wade and tread it by their own rules (the wadis land spec §7.3).
const WATER_LAYER := 256
## The friction of a water body: what slows a hull lying on the sea with its
## assist off (Godot combines it with the hull's own). Measured on a box pulled
## down at WADIS's 5.28 m/s^2 (test_world_surface.gd), set sliding at 20 m/s it
## stops in about 7.5 s at 0.25 and 12.5 s at 0.15 (3 m/s^2 and 0.5: 6.6 s). 0.15:
## it drifts on a good way, as a hull does on water, and does stop (0 would slide
## on for ever).
const WATER_FRICTION := 0.15
## An anchor whose lowest point is this close over the ground has the ground
## under its footprint made solid at once (see _touching_soon, _gate_keys).
const ARRIVE := 10.0
## Within this many ARRIVEs its footprint is first in the workers' queue, so
## it is usually built before the gate needs it (final review I2).
const URGENT_ARRIVES := 3.0
## A node centre's direction -> the ground's height there: the selection asks
## the same few hundred nodes again every RESELECT_AFTER, and the ground never
## changes. Cleared with the bounds.
var _heights := {}
## Whether the leaves or the drawn chunks have changed since _prune last
## showed and freed them: it is a pure function of the two, so it runs again
## only then, not every tick.
var _prune_due := true
## Ticks since _prune last sorted the drawn chunks.
var _since_prune := PRUNE_TICKS

## The leaves to draw for a focus at `local` (from the world's centre), and
## which nodes are split: [leaves, split]. `was_split` is the last call's
## split, for hysteresis; `bounds` caches each node's bound between calls.
## `height_at` is an optional Callable(direction: Vector3) -> float that returns
## the height above the planet at a given direction; if provided, split decisions
## use the actual ground; if not, they use the sphere point at radius. The relief pad is
## only safe for horizon visibility, not for measuring proximity.
static func select(radius: float, relief: float, depth_max: int, local: Vector3,
		was_split: Dictionary, bounds: Dictionary, height_at := Callable()) -> Array:
	return _select(radius, relief, null, depth_max, local,
		horizon_reach(radius, -relief * 0.5, relief * 0.5, local.length()), was_split, bounds, height_at)

## `select` for `terrain`'s world: its heights (`height_at` if given, as
## update's remembered ones, else the terrain's own), and on a planned desert
## its plan's bounds, for the nodes and for the horizon (§8.3). On any other
## world exactly today's select, by its relief pad.
static func select_for(terrain: WorldTerrain, local: Vector3, was_split := {}, bounds := {},
		height_at := Callable()) -> Array:
	var heights := height_at if height_at.is_valid() else terrain.height_at
	var depth_max := CubeSphere.depth_for(terrain.radius)
	if terrain.plan == null:
		return select(terrain.radius, terrain.relief, depth_max, local, was_split, bounds, heights)
	return _select(terrain.radius, terrain.relief, terrain.plan, depth_max, local,
		horizon_reach(terrain.radius, terrain.lowest, terrain.highest, local.length()), was_split, bounds, heights)

## The walk from each face's root: nodes bounded by `plan`'s bounds if there is
## one, else the relief pad (bound_of), culled past `reach` (horizon_reach).
static func _select(radius: float, relief: float, plan: WorldPlan, depth_max: int, local: Vector3, reach: float,
		was_split: Dictionary, bounds: Dictionary, height_at: Callable) -> Array:
	var leaves: Array[Vector4i] = []
	var split := {}
	for f in CubeSphere.FACES:
		_walk(Vector4i(f, 0, 0, 0), radius, relief, plan, depth_max, local, reach, was_split, bounds, leaves, split, height_at)
	return [leaves, split]

## How far from a focus `d` from the centre any ground can still be seen, on a
## world whose ground lies from `lowest` to `highest` metres above `radius`: to
## the horizon of the lowest ground, then on to the highest ground beyond it.
## Everywhere, from inside the lowest ground.
static func horizon_reach(radius: float, lowest: float, highest: float, d: float) -> float:
	var low := radius + lowest
	var high := radius + highest
	if d <= low:
		return INF
	return sqrt(d * d - low * low) + sqrt(high * high - low * low)

## A node's [centre, cull_radius, ground, chord]. The cull_radius (corner
## chord + relief/2, or by `plan`'s bounds: _planned_bound) is safe for horizon
## visibility but not for split decisions; the chord is the corner chord alone.
## The centre, cull_radius and chord are cached; the ground is worked out fresh
## each call from `height_at` (the sphere point at radius if none) so a cache
## never holds stale ground. A bounds dictionary belongs to one planet's radius
## and relief, and its plan.
static func bound_of(key: Vector4i, radius: float, relief: float, bounds: Dictionary, height_at := Callable(),
		plan: WorldPlan = null) -> Array:
	if not bounds.has(key):
		if plan == null:
			var b := CubeSphere.node_bound(key, radius, relief)
			bounds[key] = [b[0], b[1], float(b[1]) - relief * 0.5]
		else:
			bounds[key] = _planned_bound(key, radius, plan)
	var cached: Array = bounds[key]
	var centre: Vector3 = cached[0]
	var ground := centre
	if height_at.is_valid():
		ground = centre.normalized() * (radius + height_at.call(centre.normalized()))
	return [centre, cached[1], ground, cached[2]]

## A planned desert's node bound, [centre, cull_radius, chord]: its ground lies
## from the plan's least to its most height under the node
## (WorldPlan.bounds_of), so the sphere round the middle of that span, over the
## node's middle, holds it. A point of the ground is no farther from that centre
## than the corner chord at the most height (scaled from the radius) plus half
## the span, and PLAN_SLACK.
static func _planned_bound(key: Vector4i, radius: float, plan: WorldPlan) -> Array:
	var b := CubeSphere.node_bound(key, radius, 0.0)
	var mid: Vector3 = b[0]
	var chord: float = b[1]
	var span := plan.bounds_of(key)
	var centre := mid.normalized() * (radius + (span.x + span.y) * 0.5)
	var cull := chord * (radius + span.y) / radius + (span.y - span.x) * 0.5 + PLAN_SLACK
	return [centre, cull, chord]

## One node of the walk and those under it. Written out rather than through
## bound_of (Task 19: the selection ran every 10 m and cost 3-6 ms, mostly the
## walk's own calls and arrays): the same cached bound, the ground asked only
## for a node not culled, the same split rule and children in the same order.
static func _walk(key: Vector4i, radius: float, relief: float, plan: WorldPlan, depth_max: int, local: Vector3,
		reach: float, was_split: Dictionary, bounds: Dictionary, leaves: Array[Vector4i], split: Dictionary,
		height_at: Callable) -> void:
	var cached: Variant = bounds.get(key)
	if cached == null:
		bound_of(key, radius, relief, bounds, Callable(), plan)
		cached = bounds[key]
	var centre: Vector3 = cached[0]
	if maxf(centre.distance_to(local) - float(cached[1]), 0.0) > reach:
		return
	var ground := centre
	if height_at.is_valid():
		var up := centre.normalized()
		ground = up * (radius + float(height_at.call(up)))
	var factor := split_factor(key, radius, plan, was_split.has(key))
	if key.y < depth_max and maxf(ground.distance_to(local) - float(cached[2]), 0.0) < factor * CubeSphere.edge_m(radius, key.y):
		split[key] = true
		var y := key.y + 1
		var z := key.z * 2
		var w := key.w * 2
		_walk(Vector4i(key.x, y, z, w), radius, relief, plan, depth_max, local, reach, was_split, bounds, leaves, split, height_at)
		_walk(Vector4i(key.x, y, z + 1, w), radius, relief, plan, depth_max, local, reach, was_split, bounds, leaves, split, height_at)
		_walk(Vector4i(key.x, y, z, w + 1), radius, relief, plan, depth_max, local, reach, was_split, bounds, leaves, split, height_at)
		_walk(Vector4i(key.x, y, z + 1, w + 1), radius, relief, plan, depth_max, local, reach, was_split, bounds, leaves, split, height_at)
	else:
		leaves.append(key)

## How many of its edges off `key` splits, on a world of `radius` with `plan`
## (or none): SPLIT, or MERGE once it is `split` (the hysteresis). The one rule
## the walk splits by and morph_band keeps its bands inside.
static func split_factor(_key: Vector4i, _radius: float, _plan: WorldPlan, split: bool) -> float:
	return MERGE if split else SPLIT

## The metres from the eye at which `key`'s chunk is drawn in its own shape
## (x, near) and in its parent's (y, far), on a world of `radius` and `relief`
## with `plan` (or none). A root's is NO_BAND.
##
## The near end is the farthest any vertex of the chunk can be from the eye while
## it is split: the walk splits it while the ground under its middle is within
## its split factor's edges plus its corner chord of the focus (the merge factor,
## the furthest it is ever kept split), every vertex is within `reach` of that
## ground (TerrainChunkData.reach), the focus has moved at most RESELECT_AFTER
## since, and the eye may stand NEAR_SLACK edges off the focus. So whenever its
## children show (each in its shape at first) it is drawn whole in its own shape,
## and its lighting: nothing moves, near side or far. A node's whole footprint is
## about one and a half edges across, more than lies between its split and its
## parent's, so this near end is past its parent's split: a chunk is shown with
## its nearest vertices inside its band, and the timer slides them in (the wadis
## land spec §8.6). Measured from the chunk's own ground, not the plan's bounds,
## which are no finer than its cells: a 42 m chunk by a butte has the cell's
## 1.7 km under it there.
static func band_of(key: Vector4i, radius: float, plan: WorldPlan, reach: float) -> Vector2:
	if key.y == 0:
		return NO_BAND
	var edge := CubeSphere.edge_m(radius, key.y)
	var split := maxf(split_factor(key, radius, plan, false), split_factor(key, radius, plan, true)) * edge
	var chord: float = CubeSphere.node_bound(key, radius, 0.0)[1]
	var near := split + chord + reach + RESELECT_AFTER + NEAR_SLACK * edge
	return Vector2(near, near + BAND_WIDTH * edge)

## The band of the chunk `data` on a world of `radius` with `plan` (band_of).
static func band_for(data: TerrainChunkData, radius: float, plan: WorldPlan) -> Vector2:
	return band_of(data.key, radius, plan, data.reach)

## The band `key`'s chunk is drawn with (band_for, set when it was made), or
## NO_BAND if none is made.
func morph_band(key: Vector4i) -> Vector2:
	var m := _chunks.get(key, _kept.get(key)) as MeshInstance3D
	if m == null:
		return NO_BAND
	return Vector2(float(m.get_instance_shader_parameter(BAND_NEAR_PARAM)),
		float(m.get_instance_shader_parameter(BAND_FAR_PARAM)))

## How far a vertex `distance` metres from the eye is drawn eased (0 its
## parent's shape and light, 1 its own), in a chunk with `band` (morph_band)
## whose timer is at `timer` (ease_of): the lesser of the two. The ground
## shader's vertex stage, to the letter (a band of no width is a step at its
## near end, never a division by nothing).
static func drawn_ease(timer: float, band: Vector2, distance: float) -> float:
	var t := clampf((band.y - distance) / maxf(band.y - band.x, MIN_BAND), 0.0, 1.0)
	return minf(timer, t * t * (3.0 - 2.0 * t))

## The narrowest band drawn_ease and the shader divide by, metres.
const MIN_BAND := 0.001

func setup(p_body: SystemBody, p_universe: Universe) -> void:
	body = p_body
	universe = p_universe
	process_priority = EYE_PRIORITY
	if universe != null and not universe.shifted.is_connected(_on_shifted):
		universe.shifted.connect(_on_shifted)
	name = "Surface_%s" % String(body.id).replace(".", "_")
	terrain = WorldTerrain.new(body.recipe)
	depth_max = CubeSphere.depth_for(body.radius)
	# The finest chunks scatter their boulders (GroundCover) on the jobs: what
	# they read is built here first, on the main thread.
	RockMesh.warm()
	cover = CoverField.new()
	cover.setup(body, universe, terrain)
	add_child(cover)

## The chunks' material: BodyLook.material(false)'s look, drawn by the one
## exterior shader there is, whose only job is easing (ground_ease.gdshader). The
## far mesh keeps BodyLook's.
static func ground_material() -> ShaderMaterial:
	if _ground_material == null:
		_ground_material = ShaderMaterial.new()
		_ground_material.shader = load("res://data/materials/exterior/ground_ease.gdshader")
	return _ground_material

## The six coarsest chunks, built now: whole on the first frame.
func build_roots() -> void:
	for f in CubeSphere.FACES:
		_make_chunk(TerrainChunkData.build(terrain, Vector4i(f, 0, 0, 0)))

## The six coarsest chunks, built in stages: the terrain work goes to workers
## and nothing is made on the main thread but a node a chunk. Call `roots_step`
## each tick until `roots_ready()`. The surface is hidden (a world's far mesh
## shows in its place) until all six are in, and `update` must wait for that.
func start_roots() -> void:
	visible = false
	for f in CubeSphere.FACES:
		var key := Vector4i(f, 0, 0, 0)
		_root_jobs[key] = WorkerThreadPool.add_task(_root_job.bind(key, body.recipe), false, "world root")

## On a worker: one root chunk's data, on a terrain of its own, given back after
## (see _job).
func _root_job(key: Vector4i, recipe: WorldRecipe) -> void:
	var t := _take_terrain(recipe)
	var data := TerrainChunkData.build(t, key)
	_mutex.lock()
	_roots_done[key] = data
	_spare_terrains.append(t)
	_mutex.unlock()

## Turns finished roots into chunks, until `deadline` and at least one a call;
## shows the surface when the sixth is in.
func roots_step(deadline: float) -> void:
	for k: Vector4i in _root_jobs.keys():
		if WorkerThreadPool.is_task_completed(_root_jobs[k]):
			WorkerThreadPool.wait_for_task_completion(_root_jobs[k])
			_root_jobs.erase(k)
	var ready: Array = []
	_mutex.lock()
	ready.assign(_roots_done.keys())
	_mutex.unlock()
	var applied := 0
	for k: Vector4i in ready:
		if applied > 0 and Time.get_ticks_usec() > deadline:
			break
		applied += 1
		_mutex.lock()
		var data: TerrainChunkData = _roots_done[k]
		_roots_done.erase(k)
		_mutex.unlock()
		_make_chunk(data)
	if roots_ready():
		visible = true

## True once all six roots are drawn (a surface built by `build_roots` always is).
func roots_ready() -> bool:
	return _chunks.size() >= CubeSphere.FACES and _root_jobs.is_empty() and _roots_done.is_empty()

## Chooses the leaves for `focus` if it has moved, collects finished jobs,
## asks for what is missing nearest first, applies what fits in the budget,
## and lets go of what nothing needs; then the cover does the same.
func update(focus: UniversePoint) -> void:
	_local = focus.minus(body.point)
	var mover := universe.focus
	var velocity := _velocity_of(mover) if mover != null else Vector3.ZERO
	_ahead = _local + (velocity * AHEAD_S).limit_length(AHEAD_MAX)
	var selected := false
	if _selected_at == null or focus.minus(_selected_at).length() >= RESELECT_AFTER:
		selected = true
		_selected_at = focus
		var sel := select_for(terrain, _local, _split, _bounds, _node_height)
		leaves.assign(sel[0])
		_leaf_set.clear()
		for k in leaves:
			_leaf_set[k] = true
		_split = sel[1]
		_prune_due = true
		_take_back_kept()
		if _bounds.size() > BOUNDS_KEPT:
			_bounds = _bounds_of_selection()
			_heights.clear()
	_wanted_solid = _solid_wanted()
	_collect()
	_request()
	_apply(Time.get_ticks_usec() + APPLY_BUDGET_USEC)
	_prune(false, selected)
	_keep_anchors_above_ground()
	cover.update(focus)

## The bounds the last selection looked at: the roots, and every child of a
## split node.
func _bounds_of_selection() -> Dictionary:
	var kept := {}
	for f in CubeSphere.FACES:
		var root := Vector4i(f, 0, 0, 0)
		kept[root] = _bounds[root]
	for k: Vector4i in _split:
		for c in CubeSphere.children(k):
			kept[c] = _bounds[c]
	return kept

## Waits for every job and applies everything: tests and probes.
func finish() -> void:
	_wanted_solid = _solid_wanted()
	while not _jobs.is_empty() or _missing().size() > 0:
		for id: int in _jobs.values():
			WorkerThreadPool.wait_for_task_completion(id)
		_jobs.clear()
		_request()
		for id: int in _jobs.values():
			WorkerThreadPool.wait_for_task_completion(id)
		_jobs.clear()
		_apply(INF)
	_prune(true)
	_settle_eases()
	cover.finish()

func chunk_count() -> int:
	return _chunks.size()

func visible_chunks() -> Array[Vector4i]:
	var out: Array[Vector4i] = []
	for k: Vector4i in _chunks:
		if (_chunks[k] as MeshInstance3D).visible:
			out.append(k)
	return out

func jobs_in_flight() -> int:
	return _jobs.size()

func _exit_tree() -> void:
	# A job holds this node; never let one outlive it.
	for id: int in _jobs.values():
		WorkerThreadPool.wait_for_task_completion(id)
	_jobs.clear()
	for id: int in _root_jobs.values():
		WorkerThreadPool.wait_for_task_completion(id)
	_root_jobs.clear()
	if cover != null:
		cover.wait_for_jobs()

## The ground's height at a node centre's direction `d`, remembered (see
## _heights).
func _node_height(d: Vector3) -> float:
	var h: Variant = _heights.get(d)
	if h == null:
		h = terrain.height_at(d)
		_heights[d] = h
	return h

## Wanted leaves not drawn, not building and not built.
func _missing() -> Array[Vector4i]:
	var out: Array[Vector4i] = []
	_mutex.lock()
	for k in leaves:
		if not _chunks.has(k) and not _jobs.has(k) and not _done.has(k):
			out.append(k)
	# A wanted leaf not drawn is listed already (final review M9: no
	# dictionary of them made every tick).
	for k: Vector4i in _wanted_solid:
		if not _solid.has(k) and not _jobs.has(k) and not _done.has(k) \
				and not (_leaf_set.has(k) and not _chunks.has(k)):
			out.append(k)
	_mutex.unlock()
	return out

func _collect() -> void:
	for k: Vector4i in _jobs.keys():
		var id: int = _jobs[k]
		if WorkerThreadPool.is_task_completed(id):
			WorkerThreadPool.wait_for_task_completion(id)
			_jobs.erase(k)

func _request() -> void:
	if _jobs.size() >= MAX_JOBS:
		return
	var missing := _missing()
	var near := {}
	for k in missing:
		near[k] = _rank(k)
	missing.sort_custom(func(a: Vector4i, b: Vector4i) -> bool: return near[a] < near[b])
	for k in missing:
		if _jobs.size() >= MAX_JOBS:
			return
		_jobs[k] = WorkerThreadPool.add_task(_job.bind(k, body.recipe, not _leaf_set.has(k),
			_wanted_solid.has(k) and not _solid.has(k)),
			false, "world chunk")

## On a worker: a terrain no other job is using (_take_terrain), one chunk;
## for collision alone if `solid_only` (no colours). Its collision shape, if
## an anchor wants it solid (`solid`), is made here too, off the main thread
## (Task 7b: in low flight its tree was half a solid chunk's main-thread
## time). A shape no node holds yet is the worker's own, as a threaded load's
## are. Not its mesh: a mesh made on a worker clashed with the main thread's
## RIDs.
func _job(key: Vector4i, recipe: WorldRecipe, solid_only: bool, solid: bool) -> void:
	var t := _take_terrain(recipe)
	var data := TerrainChunkData.build(t, key, solid_only)
	if solid:
		data.shape = shape_of(data)
		data.water_shape = water_shape_of(data)
	_mutex.lock()
	_done[key] = data
	_spare_terrains.append(t)
	_mutex.unlock()

## A terrain for one job: a spare one, else a new one (no more are ever made
## than jobs run at once). The job gives it back with its result. A surface has
## one recipe, its body's, so every spare is that recipe's.
func _take_terrain(recipe: WorldRecipe) -> WorldTerrain:
	_mutex.lock()
	var t: WorldTerrain = _spare_terrains.pop_back() if not _spare_terrains.is_empty() else null
	if t == null:
		terrains_made += 1
	_mutex.unlock()
	return t if t != null else WorldTerrain.new(recipe)

## Turns finished chunks into nodes, nearest first, until `deadline`, and at
## least one a call so the ground always catches up. Results the focus has
## left behind go first, all of them: skimming low and fast they pile up, and
## once sorting them took the whole budget nothing was made again (a key
## waiting here is never asked for again either).
func _apply(deadline: float) -> void:
	var wanted := _leaf_set
	var near := {}
	_mutex.lock()
	for k: Vector4i in _done.keys():
		if wanted.has(k) or _wanted_solid.has(k):
			near[k] = 0.0
		else:
			_done.erase(k)
	_mutex.unlock()
	for k: Vector4i in near:
		near[k] = _rank(k)
	var ready: Array = near.keys()
	ready.sort_custom(func(a: Vector4i, b: Vector4i) -> bool: return near[a] < near[b])
	var applied := 0
	for k: Vector4i in ready:
		if applied > 0 and Time.get_ticks_usec() > deadline:
			return
		applied += 1
		_mutex.lock()
		var data: TerrainChunkData = _done[k]
		_done.erase(k)
		_mutex.unlock()
		# One built for collision alone that is now to be drawn is asked for
		# again, whole.
		if wanted.has(k) and not _chunks.has(k) and not data.solid_only:
			_make_chunk(data, false)
		if _wanted_solid.has(k) and not _solid.has(k):
			_make_solid(data)

## A drawn chunk; hidden till the next _prune shows it unless `shown` (the
## roots, whole on the first frame).
func _make_chunk(data: TerrainChunkData, shown := true) -> void:
	var m := MeshInstance3D.new()
	m.name = "C%d_%d_%d_%d" % [data.key.x, data.key.y, data.key.z, data.key.w]
	m.mesh = mesh_of(data)
	m.material_override = ground_material()
	m.layers = 1
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON \
		if CubeSphere.edge_m(body.radius, data.key.y) <= SHADOW_EDGE \
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.add_to_group(Universe.EXTERIOR_SPACE)
	# The mesh's bounds know only its own vertices; mid-ease it is drawn up to
	# this far from them, in the view and in the shadow pass alike.
	m.extra_cull_margin = data.ease_reach
	var band := band_for(data, terrain.radius, terrain.plan)
	m.set_instance_shader_parameter(BAND_NEAR_PARAM, band.x)
	m.set_instance_shader_parameter(BAND_FAR_PARAM, band.y)
	if not shown:
		m.visible = false
		_hidden[data.key] = true
	add_child(m)
	m.global_position = universe.to_engine(body.point.plus(Vector3(data.centre)))
	_chunks[data.key] = m
	_prune_due = true

## Lets go of every drawn chunk nothing needs, and shows each only while
## nothing drawn above it is shown (only when the leaves or the chunks have
## changed, _prune_due, and at most once in PRUNE_TICKS ticks unless `now`;
## not on a tick that chose the leaves, `selected`, unless `now` or it has waited
## twice PRUNE_TICKS: each costs milliseconds, and together they made the worst
## frames, Task 19, but flown fast every tick chooses); and lets go of every
## solid chunk nothing needs.
func _prune(now := false, selected := false) -> void:
	_since_prune += 1
	if _prune_due and (now or (_since_prune >= PRUNE_TICKS
			and (not selected or _since_prune >= 2 * PRUNE_TICKS))):
		_prune_due = false
		_since_prune = 0
		_prune_chunks()
	for k: Vector4i in _solid.keys():
		if not _wanted_solid.has(k):
			_let_go_solid(k)

func _prune_chunks() -> void:
	var wanted := _leaf_set
	var waiting := {}
	var covering := {}
	for k in leaves:
		if not _chunks.has(k):
			waiting[k] = true
			var p := k
			while p.y > 0:
				p = CubeSphere.parent(p)
				if covering.has(p):
					# And so are all of its own.
					break
				covering[p] = true
	# What is drawn now, before this pass changes it: a chunk shown where one of
	# these was eases in from its shape.
	var drawn := {}
	for k: Vector4i in _chunks:
		if not _hidden.has(k):
			drawn[k] = true
	# A chunk easing down that is wanted again rises from where it is.
	for k: Vector4i in _fading.keys():
		if wanted.has(k):
			_fading.erase(k)
			_ease_dir[k] = 1.0
	_holding.clear()
	for k: Vector4i in _fading:
		_holding[_fading[k]] = true
	var under_waiting := {}
	for k: Vector4i in _chunks.keys():
		if wanted.has(k) or covering.has(k) or (not waiting.is_empty() and _below_any(k, waiting, under_waiting)) \
				or _fading.has(k) or _holding.has(k):
			continue
		var over := _leaf_above(k, wanted) if drawn.has(k) and not _faded.has(k) else Vector4i(-1, -1, -1, -1)
		if over.y >= 0 and _chunks.has(over):
			# A built chunk above it is to be drawn: it stays, easing down to
			# its parent's shape, and that chunk shows when every one under it
			# has got there.
			_fading[k] = over
			_holding[over] = true
			_easing[k] = _easing.get(k, 1.0)
			_ease_dir[k] = -1.0
			continue
		_let_go_chunk(k)
	_faded.clear()
	# Whether some ancestor is drawn, each ancestor worked out once (Task 7b:
	# walking every chunk to the root, and setting every chunk's `visible`,
	# cost a millisecond a tick in low flight, where a chunk is made nearly
	# every tick). Only a change is set.
	var above := {}
	var held := {}
	for k: Vector4i in _chunks:
		var hide := not _fading.has(k) and not (drawn.has(k) and wanted.has(k) and not _holding.is_empty()
				and _below_any(k, _holding, held)) \
				and (_holding.has(k) or _drawn_above(k, above))
		if hide != _hidden.has(k):
			(_chunks[k] as MeshInstance3D).visible = not hide
			if hide:
				_hidden[k] = true
			else:
				_hidden.erase(k)
				if _drawn_over(k, drawn):
					_start_ease(k)

## Lets go of the drawn chunk `key`: kept hidden (in _kept) while it is split,
## its ground drawn finer now, else freed.
func _let_go_chunk(key: Vector4i) -> void:
	var m := _chunks[key] as MeshInstance3D
	_chunks.erase(key)
	_hidden.erase(key)
	_easing.erase(key)
	_ease_dir.erase(key)
	if not _split.has(key):
		m.queue_free()
		return
	m.visible = false
	m.set_instance_shader_parameter(EASE_PARAM, 1.0)
	_kept[key] = m

## After a selection: each kept chunk that is a leaf again is drawn again (hidden
## till the next prune shows it, as a chunk just made is), with no build; each
## no longer split is freed.
func _take_back_kept() -> void:
	for k: Vector4i in _kept.keys():
		if _leaf_set.has(k):
			_chunks[k] = _kept[k]
			_hidden[k] = true
			_prune_due = true
			_kept.erase(k)
		elif not _split.has(k):
			(_kept[k] as Node).queue_free()
			_kept.erase(k)

## The nearest ancestor of `key` that is a leaf (in `wanted`), or (-1, -1, -1, -1).
func _leaf_above(key: Vector4i, wanted: Dictionary) -> Vector4i:
	var p := key
	while p.y > 0:
		p = CubeSphere.parent(p)
		if wanted.has(p):
			return p
	return Vector4i(-1, -1, -1, -1)

## Whether some ancestor of `key` is in `drawn`: it replaces ground that was shown.
func _drawn_over(key: Vector4i, drawn: Dictionary) -> bool:
	var p := key
	while p.y > 0:
		p = CubeSphere.parent(p)
		if drawn.has(p):
			return true
	return false

## A chunk just shown over where an ancestor was drawn: from its parent's shape
## (nearer the ground drawn there than the full difference, when the tree skipped
## a level).
func _start_ease(key: Vector4i) -> void:
	_easing[key] = 0.0
	_ease_dir[key] = 1.0
	(_chunks[key] as MeshInstance3D).set_instance_shader_parameter(EASE_PARAM, 0.0)

## Whether an ease is running on the drawn chunk `key`.
func is_easing(key: Vector4i) -> bool:
	return _easing.has(key)

## How far `key`'s chunk is eased: 0 its parent's drawn shape, 1 its own.
func ease_of(key: Vector4i) -> float:
	return _easing.get(key, 1.0)

func _process(delta: float) -> void:
	_ease(delta)
	_set_eye()

## The eye on the shared material, once a frame, late (EYE_PRIORITY): every
## pass, the shadows' too, eases by it, never by its own camera.
func _set_eye() -> void:
	var cam := outside_camera(get_viewport()) if is_inside_tree() else null
	if cam != null:
		_eye = cam.global_position
	elif universe != null and is_instance_valid(universe.focus) and universe.focus.is_inside_tree():
		_eye = universe.focus.global_position
	ground_material().set_shader_parameter(EYE_PARAM, _eye)

## The eye is an engine position: a shift moves it with everything outside.
func _on_shifted(delta: Vector3) -> void:
	_eye -= delta
	ground_material().set_shader_parameter(EYE_PARAM, _eye)

## The camera the outside is seen through from `viewport`: its own, unless that
## one is aboard a ship (under its interior, which never moves and is not
## outside), when it is that ship's canopy camera, which stands where the eye
## would be in the hull (CanopyPortal). Null if the viewport has none.
static func outside_camera(viewport: Viewport) -> Camera3D:
	var cam := viewport.get_camera_3d() if viewport != null else null
	if cam == null:
		return null
	var n := cam.get_parent()
	while n != null:
		if n is Ship:
			var ship := n as Ship
			return ship.canopy_camera if ship.interior != null and ship.interior.is_ancestor_of(cam) else cam
		n = n.get_parent()
	return cam

## Advances every running ease by `delta` seconds. A rising chunk that gets to 1
## is done; once every chunk easing down toward one parent has got to 0, they go
## and the parent shows, at once.
func _ease(delta: float) -> void:
	if _easing.is_empty():
		return
	var step := delta / EASE_TIME
	_ease_done.clear()
	for k: Vector4i in _easing:
		var m := _chunks.get(k) as MeshInstance3D
		if m == null:
			_ease_done.append(k)
			continue
		var up := float(_ease_dir[k]) > 0.0
		var v := clampf(float(_easing[k]) + (step if up else -step), 0.0, 1.0)
		if up and v >= 1.0:
			_ease_done.append(k)
			m.set_instance_shader_parameter(EASE_PARAM, 1.0)
		else:
			_easing[k] = v
			m.set_instance_shader_parameter(EASE_PARAM, v)
	for k in _ease_done:
		_easing.erase(k)
		_ease_dir.erase(k)
	if _fading.is_empty():
		return
	var waiting := {}
	for k: Vector4i in _fading:
		if float(_easing.get(k, 0.0)) > 0.0:
			waiting[_fading[k]] = true
	_ease_done.clear()
	for k: Vector4i in _fading:
		if not waiting.has(_fading[k]):
			_ease_done.append(k)
	if _ease_done.is_empty():
		return
	for k in _ease_done:
		_fading.erase(k)
		_easing.erase(k)
		_ease_dir.erase(k)
		_faded[k] = true
	_since_prune = 0
	_prune_due = false
	_prune_chunks()

## Every ease run out at once: a world caught up for tests and probes.
func _settle_eases() -> void:
	for pass_ in 4:
		if _easing.is_empty():
			return
		_ease(EASE_TIME * 2.0)

## True if a drawn chunk lies above `key`; `memo` holds the answer for each
## node already asked, so siblings share their ancestors' walk.
func _drawn_above(key: Vector4i, memo: Dictionary) -> bool:
	if key.y == 0:
		return false
	var p := Vector4i(key.x, key.y - 1, key.z >> 1, key.w >> 1)
	var known: Variant = memo.get(p)
	if known != null:
		return known
	var out := _chunks.has(p) or _drawn_above(p, memo)
	memo[p] = out
	return out

## Whether every finest chunk with ground within `radius` of `point` is
## solid (a restored hull's footprint: LandingMonitor waits on it).
func solid_round(point: UniversePoint, radius: float) -> bool:
	for k in TerrainCollider.keys_near(terrain, depth_max, point.minus(body.point), radius, true):
		if not _solid.has(k):
			return false
	return true

func solid_keys() -> Array[Vector4i]:
	var out: Array[Vector4i] = []
	out.assign(_solid.keys())
	return out

## Every finest chunk some anchor needs solid: those with ground within
## TerrainCollider.REACH of its way over the next second (a capsule). They
## are worked out again only once either end of its way has moved half a
## finest edge (near a cube edge they cost milliseconds), so they are worked
## out half an edge wider than the reach. An anchor near the ground has its
## footprint and the way of its next two ticks (_gate_keys) first in the
## workers' queue, and once it could touch the ground within two ticks,
## made solid now (_solid_now).
func _solid_wanted() -> Dictionary:
	var out := {}
	var seen := {}
	_urgent.clear()
	var half_edge := CubeSphere.edge_m(body.radius, depth_max) * 0.5
	for node in get_tree().get_nodes_in_group(AsteroidStream.SPACE_ANCHOR):
		var a := node as Node3D
		if a == null or not a.is_inside_tree():
			continue
		var id := a.get_instance_id()
		seen[id] = true
		var local := universe.to_universe(a.global_position).minus(body.point)
		var velocity := _velocity_of(a)
		var travel := (velocity * TerrainCollider.LOOKAHEAD).limit_length(TerrainCollider.TRAVEL_MAX)
		var cached: Dictionary = _solid_cache.get(id, {})
		if cached.is_empty() \
				or TerrainCollider._to_segment(local, cached.local, cached.end) > half_edge \
				or TerrainCollider._to_segment(local + travel, cached.local, cached.end) > half_edge:
			# Kept while both ends of the way stay within half an edge of the
			# way they were worked out for (a turn of ~6 deg at 120 m/s moves
			# its end that far), so every point of it does: worked out that
			# much wider (Task 7b fix rounds 1, 2). That way runs further
			# ahead by a tenth of the way the anchor would go uncapped (at most
			# LEAD_MAX), so a fast anchor's keys last a few ticks: at 2 km/s
			# they were worked out every tick (fix round 3), and a lead taken
			# from the capped way never passed 30 m (fix round 4).
			var lead := travel.normalized() * minf(velocity.length() * TerrainCollider.LOOKAHEAD * TerrainCollider.LEAD,
				TerrainCollider.LEAD_MAX) if not travel.is_zero_approx() else Vector3.ZERO
			cached = {"local": local, "end": local + travel + lead,
				"keys": TerrainCollider.keys_along(terrain, depth_max, local, travel + lead,
					TerrainCollider.REACH + half_edge)}
			_solid_cache[id] = cached
		for k: Vector4i in cached.keys:
			out[k] = true
		# Near the ground, its footprint and the way of its next two ticks
		# (the cells it hits on a fast slanting arrival, ~33 m a tick
		# sideways: fix round 4) go first to the workers; once it could touch
		# the ground within two ticks (arriving, landing, falling, restored or
		# woken) every one missing is made solid now. A hull's footprint is up
		# to 3 x 3 cells, and one left to the workers was queued behind the
		# focus's own (final review I2). Never on this thread for a level pass
		# higher up: at 2 km/s it crosses a cell a tick, each a main-thread
		# build (~2.5 ms; fix round 3).
		var radius := float(a.get_meta(AsteroidStream.ANCHOR_RADIUS, 1.0))
		var soon := _soon(local, velocity)
		if not _near_soon(local, soon, radius + ARRIVE * URGENT_ARRIVES):
			continue
		var gate := _gate_keys(id, local, soon, radius, half_edge)
		var now: Array = gate[1]
		var rank := 0
		for list: Array in [now, gate[0]]:
			for k: Vector4i in list:
				out[k] = true
				if not _urgent.has(k):
					_urgent[k] = rank
				rank += 1
		if _near_soon(local, soon, radius + ARRIVE):
			for k: Vector4i in now:
				if not _solid.has(k):
					_solid_now(k)
	for id: int in _solid_cache.keys():
		if not seen.has(id):
			_solid_cache.erase(id)
	for id: int in _gate_cache.keys():
		if not seen.has(id):
			_gate_cache.erase(id)
	return out

## The finest chunks under an anchor of `radius` (its ANCHOR_RADIUS) at
## `local`, there in two ticks at `soon`: [every one with ground within
## `radius` + ARRIVE + `half_edge` of that way, the one under it first, then
## nearest it first; and of those, the ones within `radius` + ARRIVE, which
## the gate makes solid at once]. The one under `soon` is in both. Kept while
## both ends stay within half an edge (`half_edge`) of where they were worked
## out, which the first list's margin covers; a landed hull's never change.
func _gate_keys(id: int, local: Vector3, soon: Vector3, radius: float, half_edge: float) -> Array:
	var cached: Dictionary = _gate_cache.get(id, {})
	if cached.is_empty() or local.distance_to(cached.local) > half_edge \
			or soon.distance_to(cached.soon) > half_edge:
		var end := soon if not soon.is_zero_approx() else local
		var keys: Array[Vector4i] = TerrainCollider.keys_along(terrain, depth_max, local, end - local,
			radius + ARRIVE + half_edge, true)
		var ahead := CubeSphere.key_for(end, depth_max)
		if not keys.has(ahead):
			keys.insert(1, ahead)
		var now: Array[Vector4i] = []
		for k in keys:
			if k == keys[0] or k == ahead or TerrainCollider.ground_gap(k, terrain, local, end) <= radius + ARRIVE:
				now.append(k)
		cached = {"local": local, "soon": soon, "keys": keys, "now": now}
		_gate_cache[id] = cached
	return [cached.keys, cached.now]

## Chunk `key` solid now, for the near-ground gate: a worker's finished
## result if there is one, else its job in flight waited on, and only with
## neither built here (final review M1: it was built here every time, ~2.5
## ms, with a worker's result waiting). A full build of a leaf not yet drawn
## stays for _apply to draw.
func _solid_now(key: Vector4i) -> void:
	var job: Variant = _jobs.get(key)
	if job != null:
		WorkerThreadPool.wait_for_task_completion(job)
		_jobs.erase(key)
	_mutex.lock()
	var data: TerrainChunkData = _done.get(key)
	if data != null and (data.solid_only or not _leaf_set.has(key) or _chunks.has(key)):
		_done.erase(key)
	_mutex.unlock()
	if data == null:
		data = TerrainChunkData.build(terrain, key, true)
		gate_builds += 1
	_make_solid(data)

## True if `anchor`, at `local` and moving at `velocity`, has its lowest
## point within ARRIVE of the ground under it, or will within two ticks
## (falling, or skimming toward rising ground). Its lowest point is its
## ANCHOR_RADIUS under its origin: measured from the origin, a hull whose
## stance is over 10 m touched down with the chunk under it left to the
## workers, and the Warden's feet, 6 m under its origin, had 4 m to spare
## (Task 7b fix round 4).
func _touching_soon(anchor: Node, local: Vector3, velocity: Vector3) -> bool:
	return _near_soon(local, _soon(local, velocity),
		ARRIVE + float(anchor.get_meta(AsteroidStream.ANCHOR_RADIUS, 1.0)))

## True if `local`, or `soon` (where it will be in two ticks), is within
## `within` of the surface under it: the water over a sea, which a hull
## alighting on it needs the ground under solid for (Task 20).
func _near_soon(local: Vector3, soon: Vector3, within: float) -> bool:
	if terrain.surface_altitude_of(local) <= within:
		return true
	return not soon.is_zero_approx() and terrain.surface_altitude_of(soon) <= within

## Where an anchor at `local`, moving at `velocity`, will be in two ticks.
static func _soon(local: Vector3, velocity: Vector3) -> Vector3:
	return local + velocity * 2.0 / Engine.physics_ticks_per_second

## A chunk's look: its triangles, normals and colours, and what the easing
## shader moves each vertex by (CUSTOM0) and the normal it eases from
## (CUSTOM1). Pure.
static func mesh_of(data: TerrainChunkData) -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = data.positions
	arrays[Mesh.ARRAY_NORMAL] = data.normals
	arrays[Mesh.ARRAY_COLOR] = data.colours
	arrays[Mesh.ARRAY_CUSTOM0] = data.ease_by
	arrays[Mesh.ARRAY_CUSTOM1] = data.ease_normal
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
		Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
		| Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	return mesh

## A chunk's collision: its faces, solid from both sides. Pure; a worker
## makes it (a shape no body holds yet is the worker's own, as a threaded
## load's are). This relies on GodotPhysics3D (the project's physics
## server, run on the main thread) keeping its shapes in a thread-safe RID
## owner (`RID_PtrOwner<GodotShape3D, true>`): creating a shape and setting
## its data from a worker only touches that owner and the new shape. A
## physics server without that (another engine, or one whose shape owner
## is not thread-safe) needs the shape made on the main thread again, in
## `_make_solid`, which still makes one when `data.shape` is null.
##
## It is also given to a CollisionShape3D outside the tree, once, here: the
## first time any CollisionShape3D takes a shape costs ~0.2 ms in the
## engine's debug build (it sets the shape's debug look; the second time,
## with the look the same, costs ~0.02 ms). Done here, it is off the main
## thread (Task 7b fix round 2, measured in a scratch bench).
static func shape_of(data: TerrainChunkData) -> ConcavePolygonShape3D:
	return _concave(data.faces)

## The chunk's water body: its water_faces as shape_of makes them, or null for
## a chunk with no water.
static func water_shape_of(data: TerrainChunkData) -> ConcavePolygonShape3D:
	return _concave(data.water_faces)

## `faces` as a two-sided concave shape (see shape_of), or null for none.
static func _concave(faces: PackedVector3Array) -> ConcavePolygonShape3D:
	if faces.is_empty():
		return null
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var holder := CollisionShape3D.new()
	holder.shape = shape
	holder.shape = null
	holder.free()
	return shape

## Chunk `data` solid: a kept body if there is one, else a new one; put in
## its place first, then given its shape.
func _make_solid(data: TerrainChunkData) -> void:
	var b: StaticBody3D = _spare.pop_back() if not _spare.is_empty() else _new_solid()
	b.global_position = universe.to_engine(body.point.plus(Vector3(data.centre)))
	(b.get_child(0) as CollisionShape3D).shape = data.shape if data.shape != null else shape_of(data)
	var water := data.water_shape if data.water_shape != null else water_shape_of(data)
	var water_body := water_body_of(b)
	if water_body == null and water != null:
		water_body = _new_water(b)
	if water_body != null:
		(water_body.get_child(0) as CollisionShape3D).shape = water
	_solid[data.key] = b

## A solid body with no shape yet, in the tree and the exterior's group.
func _new_solid() -> StaticBody3D:
	var b := StaticBody3D.new()
	b.name = "Solid%d" % _solids_made
	_solids_made += 1
	b.collision_layer = BodyProxy.LAYER
	b.collision_mask = 0
	b.add_child(CollisionShape3D.new())
	b.add_to_group(Universe.EXTERIOR_SPACE)
	add_child(b)
	return b

## The water body of solid body `b`, or null if none of its chunks has had
## water yet: a land chunk's has none (a second, empty body per chunk doubled
## the physics server's bodies). Made by _make_solid on first need and kept with
## the body, shapeless when its chunk has no water.
static func water_body_of(b: StaticBody3D) -> StaticBody3D:
	return b.get_node_or_null("Water") as StaticBody3D

## A water body for solid body `b`: its child, so it moves with it (a shift
## moves the solid, a member of the exterior's group), on WATER_LAYER, with the
## one shared slick material.
func _new_water(b: StaticBody3D) -> StaticBody3D:
	if _water_material == null:
		_water_material = PhysicsMaterial.new()
		_water_material.friction = WATER_FRICTION
	var water := StaticBody3D.new()
	water.name = "Water"
	water.collision_layer = WATER_LAYER
	water.collision_mask = 0
	water.physics_material_override = _water_material
	water.add_child(CollisionShape3D.new())
	b.add_child(water)
	return water

static var _water_material: PhysicsMaterial

## Chunk `key` no longer solid: its body keeps no shape and is kept for the
## next, or freed if SPARE_SOLIDS are kept already.
func _let_go_solid(key: Vector4i) -> void:
	var b: StaticBody3D = _solid[key]
	_solid.erase(key)
	(b.get_child(0) as CollisionShape3D).shape = null
	var water := water_body_of(b)
	if water != null:
		(water.get_child(0) as CollisionShape3D).shape = null
	if _spare.size() < SPARE_SOLIDS:
		_spare.append(b)
	else:
		b.queue_free()

## The solid bodies kept for use again (none holds a shape).
func spare_solids() -> int:
	return _spare.size()

## The analytic floor (§5.5): an anchor more than FLOOR_SLACK under the
## ground is put back above it, clear by its own reach, moving in no more.
## Under the ground means under the analytic ground and under the ground the
## collision has (TerrainChunkData.solid_altitude_of) both: at a mesa's or a
## tower's lip the triangles sit up to ~9 m under height_at, and judged by
## height_at alone the suit standing there was lifted, fell back and was
## lifted again (final review I1). The triangle is worked out only when the
## analytic ground says under, so open ground costs what it did. Lifted, it
## goes clear of the higher of the two. A hull (its mask has WATER_LAYER) is kept
## over the sea as over the ground: under the water it is lifted over the surface.
## Not a ghosted hull at warp: it passes through everything on purpose.
func _keep_anchors_above_ground() -> void:
	for node in get_tree().get_nodes_in_group(AsteroidStream.SPACE_ANCHOR):
		var a := node as CollisionObject3D
		if a == null or not a.is_inside_tree() or a.collision_mask & BodyProxy.LAYER == 0:
			continue
		var local := universe.to_universe(a.global_position).minus(body.point)
		if local.is_zero_approx():
			continue
		# A hull (it masks WATER_LAYER) is kept over the water as over the
		# ground: the sea is its floor. Everyone else's is the ground's.
		var hull := a.collision_mask & WATER_LAYER != 0
		var under_water := hull and terrain.surface_altitude_of(local) < -FLOOR_SLACK
		var solid := INF
		if not under_water:
			if terrain.altitude_of(local) >= -FLOOR_SLACK:
				continue
			solid = TerrainChunkData.solid_altitude_of(terrain, local)
			if solid >= -FLOOR_SLACK:
				continue
		var up := local.normalized()
		var clear := float(a.get_meta(AsteroidStream.ANCHOR_RADIUS, 1.0))
		var ground := terrain.radius + (terrain.surface_at(up) if hull else terrain.height_at(up))
		if solid < INF:
			ground = maxf(ground, local.length() - solid)
		a.global_position = universe.to_engine(body.point.plus(up * (ground + clear)))
		if a is RigidBody3D:
			var v := (a as RigidBody3D).linear_velocity
			(a as RigidBody3D).linear_velocity = v - up * minf(v.dot(up), 0.0)
		elif a is CharacterBody3D:
			var v := (a as CharacterBody3D).velocity
			(a as CharacterBody3D).velocity = v - up * minf(v.dot(up), 0.0)
		floor_fired += 1
		if warn_on_floor:
			push_warning("WorldSurface: %s was under %s's ground; lifted out" % [a.name, body.name])

static func _velocity_of(a: Node3D) -> Vector3:
	if a is RigidBody3D:
		return (a as RigidBody3D).linear_velocity
	if a is CharacterBody3D:
		return (a as CharacterBody3D).velocity
	return Vector3.ZERO

## True if an ancestor of `key` is in `set`. `memo` holds the answer for each
## node already asked, so siblings share their ancestors' walk (Task 19: a
## prune walked every chunk to the root; shared, a prune costs about 40% less).
## The parent is worked out here rather than by CubeSphere.parent, which costs
## more.
static func _below_any(key: Vector4i, set: Dictionary, memo: Dictionary) -> bool:
	if key.y == 0:
		return false
	var p := Vector4i(key.x, key.y - 1, key.z >> 1, key.w >> 1)
	var known: Variant = memo.get(p)
	if known != null:
		return known
	var out := set.has(p) or _below_any(p, set, memo)
	memo[p] = out
	return out

## Where `key` goes in the queue: an anchor's footprint near the ground first
## (_urgent, nearest the anchor first), then the rest nearest the focus first.
func _rank(key: Vector4i) -> float:
	var urgent: Variant = _urgent.get(key)
	return float(urgent) - 1e9 if urgent != null else _distance(key)

## How far `key`'s ground is from the focus, or from where the focus will be
## in AHEAD_S seconds along its velocity, whichever is nearer: the ground ahead
## is asked for before the ground behind.
func _distance(key: Vector4i) -> float:
	var b := bound_of(key, terrain.radius, terrain.relief, _bounds, Callable(), terrain.plan)
	var centre := b[0] as Vector3
	return maxf(minf(centre.distance_to(_local), centre.distance_to(_ahead)) - float(b[1]), 0.0)

