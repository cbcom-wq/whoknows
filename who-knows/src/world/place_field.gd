class_name PlaceField
extends Node3D

## The named places of a system's design (PlaceDesign), made real near you: the
## oasis on its world. Each place near the focus is one node, `Place_<id>`,
## standing on the ground in the place's own frame, and its pieces are that
## node's children. Far away the node is freed; the design stays data.
##
## The floating origin (CLAUDE.md): the field sits under Outside at the
## identity and is never moved. A place's node is a member of
## Universe.EXTERIOR_SPACE (moved itself, its parent never moves); its pieces
## are children and never members. Where a place stands is a UniversePoint,
## so it survives a shift.
##
## Later pieces (items, buildings) are added in `_build`, which makes
## a place's pieces from its layout.

## A place within this far of the focus is loaded; beyond FREE_BEYOND it is
## freed (so a place at the edge does not load and free each tick), m.
## A place was built (its node is new): what lives on it, or opens in it, may
## set itself up (the flight scene opens the queen's hall door from WadooState).
signal place_built(id: StringName, node: Node3D)

const LOAD_WITHIN := 8000.0
const FREE_BEYOND := 10000.0
## A place with its own `load_within` is freed this far past it, m.
const FREE_EXTRA := 400.0

## How far out from a pool's centre the shore is looked for, m, and the step it
## is looked for in.
const SHORE_SEARCH := 60.0
const SHORE_STEP := 0.25
## The water disc reaches this far past the shore, m: under the ground there,
## so the disc's facets never leave a gap at the bank.
const SHORE_LAP := 0.6
## A natural pool's shore (its layout's `natural`, Task 27a: a wild pool) is
## found on SHORE_BEARINGS bearings, each to within SHORE_STEP halved
## SHORE_SPLITS times.
const SHORE_BEARINGS := 48
const SHORE_SPLITS := 5
## Metres between the stones of a path, and between the joints of the pump's pipe.
const STONE_STEP := 0.9
const PIPE_STEP := 1.5
## Grass keeps this far out of a garden bed's circle, the pump's and a path stone's, m.
const GRASS_MARGIN := 0.5
const PUMP_CLEAR := 1.2
const PATH_CLEAR := 1.0
## The ground under the green patch is gathered this far past its reach, m,
## and the patch lies on or over the ground drawn up to GREEN_COARSER levels
## coarser than the finest: what the world draws round the oasis from up to
## about 300 m over it (2.6 and 5.2 m quads), which cut under the finest's
## where the pool bank's stamp eases out.
const GREEN_MARGIN := 2.0
const GREEN_COARSER := 2
## The broken wall's foot follows the ground, sampled about this often, m.
const WALL_STEP := 2.0
## A compound's yard walls (Rework 1, round 2) are this high (m) unless the
## layout says otherwise: lower than the ring wall's 2.6, over your eye.
const YARD_HEIGHT := 1.8
## A shell's footprint is sampled this often for the lowest ground under it,
## where an unstamped shell's walls start (its plinth), m.
const FOOT_STEP := 1.0

var universe: Universe
var system: SystemRecipe
var whereabouts: Whereabouts
var catalog: ItemCatalog

var _places: Array[PlaceDesign] = []
## Place id -> the UniversePoint of the place on its floor (made on first use).
var _points := {}
var _loaded := {}   # StringName id -> Node3D
## Where the focus was at the last full pass of update(), and the least distance it
## must travel from there before any place can need loading or freeing (no place
## can: a place `slack` metres from its trigger needs the focus to move that far).
var _pass_at: UniversePoint = null
var _pass_slack := 0.0
var _pass_loaded := 0
## The places still being built (_grow), oldest first: jobs {node, id, step, ...},
## where step(job, deadline) works on the job until the clock (Time.get_ticks_usec)
## reaches `deadline` and says whether it is done. A grove grows PALM_BATCH palms a
## physics tick (about 9 ms for six palms, of a 12 ms frame); a wild oasis
## (_wild_step: 0.6 to 1.6 s of work on WADIS, the final review found, built in
## one frame) works BUILD_MS a tick, a piece at a time.
var _growing: Array[Dictionary] = []
## What state Kerzental is in (the game's, saved as the part "kerzental"): a town
## loaded builds in it, and a change repaints a town already standing.
var kerzental := KerzentalState.new()
const PALM_BATCH := 2
const BUILD_MS := 3.0
## A wild oasis's green is laid this many ground triangles a piece.
const GREEN_SLICE := 64
enum WildStage { SHORE, WATER, PIECES, RING, GROUND, GREEN, DONE }
## Place id -> {item id: true}: what the hands have taken from each place, and
## which is never put back (saved as the part "places").
var _taken := {}
## Item -> [place id, item id]: the items lying in a loaded place now, ours.
var _lying := {}
## Item -> the Callable its `consumed` calls.
var _hooks := {}

func setup(p_universe: Universe, p_system: SystemRecipe, p_whereabouts: Whereabouts,
		p_catalog: ItemCatalog) -> void:
	universe = p_universe
	system = p_system
	whereabouts = p_whereabouts
	catalog = p_catalog
	_places = system.places()
	_pass_at = null

func _physics_process(_delta: float) -> void:
	update()
	_grow()

## Works on the oldest place still being built, for BUILD_MS at most past its first
## piece; a place freed meanwhile, or freed and loaded again (its node not the one
## loaded now), is dropped.
func _grow() -> void:
	var deadline := Time.get_ticks_usec() + int(BUILD_MS * 1000.0)
	while not _growing.is_empty():
		var job: Dictionary = _growing[0]
		var node: Node3D = job["node"]
		if not is_instance_valid(node) or _loaded.get(job["id"]) != node:
			_growing.pop_front()
			continue
		if (job["step"] as Callable).call(job, deadline):
			_growing.pop_front()
		return

## The place `id` is loaded and still being built (a grove's palms, a wild oasis).
func building(id: StringName) -> bool:
	var node := loaded(id)
	return node != null and _growing.any(func(j: Dictionary) -> bool: return j["node"] == node)

## Loads each place within LOAD_WITHIN of the focus and frees one beyond
## FREE_BEYOND.
func update() -> void:
	if universe == null or not is_instance_valid(universe.focus) or not universe.focus.is_inside_tree():
		return
	var focus := universe.to_universe(universe.focus.global_position)
	if _pass_at != null and _pass_loaded == _loaded.size() and focus.minus(_pass_at).length() < _pass_slack:
		return
	_pass_at = focus
	_pass_slack = INF
	for place in _places:
		var body := system.body(place.body_id)
		if body == null or body.recipe == null:
			continue
		var far := focus.minus(_point_of(place, body)).length()
		var within := LOAD_WITHIN if place.load_within <= 0.0 else place.load_within
		var beyond := FREE_BEYOND if place.load_within <= 0.0 else place.load_within + FREE_EXTRA
		if _loaded.has(place.id):
			if far > beyond:
				_free(place.id)
				_pass_slack = minf(_pass_slack, far - within)
			else:
				_pass_slack = minf(_pass_slack, beyond - far)
		elif far <= within:
			_load(place, body)
			_pass_slack = minf(_pass_slack, beyond - far)
		else:
			_pass_slack = minf(_pass_slack, far - within)
	_pass_loaded = _loaded.size()

## `id`'s node, or null when it is not loaded.
func loaded(id: StringName) -> Node3D:
	var node: Node3D = _loaded.get(id)
	return node if is_instance_valid(node) else null

## The design of the place `id`, or null.
func design(id: StringName) -> PlaceDesign:
	for p in _places:
		if p.id == id:
			return p
	return null

## The terrain of the world the place `id` is on, or null.
func terrain_of_place(id: StringName) -> WorldTerrain:
	var p := design(id)
	var body := system.body(p.body_id) if p != null else null
	return whereabouts.terrain_of(body) if body != null else null

func _point_of(place: PlaceDesign, body: SystemBody) -> UniversePoint:
	if not _points.has(place.id):
		_points[place.id] = ground_point(place, body, whereabouts.terrain_of(body))
	return _points[place.id]

func _load(place: PlaceDesign, body: SystemBody) -> void:
	var node := Node3D.new()
	node.name = "Place_%s" % place.id
	add_child(node)
	node.global_transform = Transform3D(place.frame(), universe.to_engine(_point_of(place, body)))
	node.add_to_group(Universe.EXTERIOR_SPACE)
	_loaded[place.id] = node
	_build(place, body, node)
	place_built.emit(place.id, node)

func _free(id: StringName) -> void:
	var node: Node3D = _loaded[id]
	_loaded.erase(id)
	# What lies in the place goes with it; what was taken is the hand's.
	for item: Variant in _lying.keys():
		if _lying[item][0] == id:
			_forget(item)
	if is_instance_valid(node):
		node.remove_from_group(Universe.EXTERIOR_SPACE)
		node.queue_free()

## Makes the pieces of `place` (its layout, data/places/<id>.json) as children
## of `node`, in the place's frame. Add each new kind of piece here.
func _build(place: PlaceDesign, body: SystemBody, node: Node3D) -> void:
	var terrain := whereabouts.terrain_of(body)
	var layout := place.layout()
	if place.load_within > 0.0:
		_start_grove(place, terrain, layout, node)
		return
	if not place.generated_layout.is_empty():
		_growing.append(_wild_job(place, terrain, layout, node))
		return
	if bool(layout.get("town", false)):
		_build_town(place, terrain, layout, node)
		return
	var water_radius := 0.0
	if layout.has("pool"):
		water_radius = _build_pool(place, terrain, layout["pool"], node)
	# the water's edge, for those who walk the place (WadooSite); round a
	# natural pool, the mean of its shore (its meta `shore` holds every bearing's)
	node.set_meta(&"water_radius", water_radius)
	_build_village(place, terrain, layout, node, water_radius)
	if layout.has("ledge"):
		_build_ledge(place, terrain, layout["ledge"], node)
	_build_tracks(place, terrain, layout, node)
	_build_items(place, terrain, layout, node)

## A town (a layout with `"town": true`: Kerzental, Kindl's village), built by
## KerzentalBuild over the next frames (never more than a few ms of one) in the state
## `kerzental` has (the saved one; under attack for a new game), and kept in step with
## it; then the layout's items.
func _build_town(place: PlaceDesign, terrain: WorldTerrain, layout: Dictionary, node: Node3D) -> void:
	node.set_meta(&"water_radius", 0.0)
	KerzentalBuild.follow(node, terrain, place, layout, kerzental)
	KerzentalBuild.build_async(node, terrain, place, layout, kerzental.attack)
	_build_items(place, terrain, layout, node)

## A grove (a place with its own `load_within`): palms and nothing else, standing on
## the ground of their layout points like a village's, built a batch a tick (_grow).
func _start_grove(place: PlaceDesign, terrain: WorldTerrain, layout: Dictionary, node: Node3D) -> void:
	node.set_meta(&"water_radius", 0.0)
	var trunks := _solid_body(node, "Palms")
	_growing.append({"node": node, "id": place.id, "step": _grove_step, "ground": ground_fn(place, terrain),
		"palms": layout.get("palms", []), "next": 0, "trunks": trunks})

## A grove's next PALM_BATCH palms, one kit "Palms<first>"; true when all are grown.
func _grove_step(job: Dictionary, _deadline: int) -> bool:
	var node: Node3D = job["node"]
	var palms: Array = job["palms"]
	var from: int = job["next"]
	var to := mini(from + PALM_BATCH, palms.size())
	var holder := Node3D.new()
	holder.name = "Palms%d" % from
	node.add_child(holder)
	var kit := OasisLooks.kit_under(holder)
	var ground: Callable = job["ground"]
	var trunks: StaticBody3D = job["trunks"]
	for i in range(from, to):
		var f := Transform3D(Basis.IDENTITY, ground.call(float(palms[i][0]), float(palms[i][1])))
		var variety := float((i * 37 + 13) % 100) / 100.0
		OasisLooks.palm(kit, f, variety)
		trunks.add_child(OasisLooks.palm_collider(f, variety))
	kit.commit()
	job["next"] = to
	return to >= palms.size()

## A wild oasis (a generated place, WildOasis: a natural pool, palms, a grass ring
## and the green under it, maybe ruins) as a job for _grow (the final review, I2:
## built at once it cost 0.6 to 1.6 s of one frame on WADIS). Its pieces, in the
## order _build makes Wadoo's: the pool's shore a bearing a piece, then its water;
## each palm, each ruin's wall run and each heap of rubble a piece (the Village);
## the grass ring a tuft or a tile a piece (OasisLooks.GrassRing); the green's
## ground a grid point or a row a piece (GroundTriangles), then the green laid
## GREEN_SLICE triangles a piece and made last. Built over ticks or at once (a
## deadline never reached), it comes out the same.
func _wild_job(place: PlaceDesign, terrain: WorldTerrain, layout: Dictionary, node: Node3D) -> Dictionary:
	var water := _pool_of(place, terrain, layout["pool"])
	return {"node": node, "id": place.id, "step": _wild_step, "place": place, "terrain": terrain,
		"layout": layout, "stage": WildStage.SHORE, "next": 0, "centre": water["centre"], "level": water["level"],
		"ground": water["ground"], "shore": PackedFloat64Array(), "last": 0.0}

## Works on a wild oasis's job, a piece at a time, until the clock reaches
## `deadline` (at least one piece); true when it is whole. A ruin's piece (a wall
## run or a heap of rubble: 5 to 10 ms on WADIS) is built in a step of its own,
## never after other pieces.
func _wild_step(job: Dictionary, deadline: int) -> bool:
	var first := true
	while job["stage"] != WildStage.DONE:
		var alone := _wild_alone(job)
		if alone and not first:
			break
		_wild_piece(job, deadline)
		first = false
		if alone or Time.get_ticks_usec() >= deadline:
			break
	return job["stage"] == WildStage.DONE

## The job's next piece is a ruin's, built alone.
static func _wild_alone(job: Dictionary) -> bool:
	return job["stage"] == WildStage.PIECES and int(job["next"]) >= int(job["ruins_from"]) \
		and int(job["next"]) < (job["pieces"] as Array).size()

func _wild_piece(job: Dictionary, deadline: int) -> void:
	var place: PlaceDesign = job["place"]
	var terrain: WorldTerrain = job["terrain"]
	var layout: Dictionary = job["layout"]
	var node: Node3D = job["node"]
	var k: int = job["next"]
	match job["stage"]:
		WildStage.SHORE:
			var shore: PackedFloat64Array = job["shore"]
			job["last"] = _shore_bearing(job["ground"], job["centre"], job["level"], k, job["last"])
			shore.append(job["last"])
			job["shore"] = shore
			job["next"] = k + 1
			if k + 1 >= SHORE_BEARINGS:
				job["stage"] = WildStage.WATER
		WildStage.WATER:
			var water_radius := _natural_water(job["shore"], job["centre"], job["level"], job["ground"], node)
			node.set_meta(&"water_radius", water_radius)
			job["water_radius"] = water_radius
			job["village"] = _village_start(node)
			job["pieces"] = _wild_pieces(place, terrain, layout, node, job["village"])
			job["ruins_from"] = (layout.get("palms", []) as Array).size()
			job["next"] = 0
			job["stage"] = WildStage.PIECES
		WildStage.PIECES:
			var pieces: Array[Callable] = job["pieces"]
			if k < pieces.size():
				pieces[k].call()
				job["next"] = k + 1
			else:
				_village_finish(job["village"])
				var ring := _ring_of(place, terrain, layout, node)
				job["ring"] = ring
				job["tufts"] = OasisLooks.GrassRing.new(Transform3D(Basis.IDENTITY, ring["centre"]), ring["axes"],
					job["water_radius"], ring["inner"], hash(String(place.id)), ring["floor_of"],
					job["village"]["avoid"], ring["shore"])
				job["stage"] = WildStage.RING
		WildStage.RING:
			var tufts: OasisLooks.GrassRing = job["tufts"]
			if tufts.step(deadline):
				node.add_child(tufts.ring)
				var centre: Vector3 = job["ring"]["centre"]
				job["triangles"] = GroundTriangles.new(place, terrain, centre.x, -centre.z,
					_green_reach(job["ring"]["axes"]), GREEN_COARSER)
				job["stage"] = WildStage.GROUND
		WildStage.GROUND:
			var triangles: GroundTriangles = job["triangles"]
			if triangles.step(deadline):
				job["green"] = _green_kit(node)
				job["laid"] = PackedVector3Array()
				job["next"] = 0
				job["stage"] = WildStage.GREEN
		WildStage.GREEN:
			var all: Array = (job["triangles"] as GroundTriangles).triangles
			var laid: PackedVector3Array = job["laid"]
			if k < all.size():
				var ring: Dictionary = job["ring"]
				laid.append_array(OasisLooks.green_patch(job["green"], all.slice(k, k + GREEN_SLICE), ring["centre"],
					ring["axes"], job["water_radius"], hash(String(place.id)), ring["shore"]))
				job["laid"] = laid
				job["next"] = k + GREEN_SLICE
			else:
				_green_done(job["green"], laid)
				job["stage"] = WildStage.DONE

## A wild oasis's village pieces, each a Callable that builds one into the village
## `v` (_village_start): every palm, then every ruin's wall run (`yards`) and heap
## of rubble, as _build_village and _build_brick make them.
func _wild_pieces(place: PlaceDesign, terrain: WorldTerrain, layout: Dictionary, node: Node3D,
		v: Dictionary) -> Array[Callable]:
	var pieces: Array[Callable] = []
	var palms: Array = layout.get("palms", [])
	if not palms.is_empty():
		var trunks := _solid_body(node, "Palms")
		var ground := ground_fn(place, terrain)
		for i in palms.size():
			pieces.append(_village_palm.bind(v, trunks, ground, palms, i))
	var yards: Array = layout.get("yards", [])
	var rubble: Array = layout.get("rubble", [])
	if not yards.is_empty() or not rubble.is_empty():
		var brick := _solid_body(node, "Brick")
		node.set_meta(&"rooms", {})
		var add := func(shapes: Array[CollisionShape3D]) -> void:
			for c in shapes:
				brick.add_child(c)
		for k in yards.size():
			pieces.append(_brick_yard.bind(place, terrain, yards[k], k, v["kit"], add, v["mark"], v["avoid"]))
		for k in rubble.size():
			pieces.append(_brick_rubble.bind(place, terrain, rubble[k], k, v["kit"], v["mark"]))
	return pieces

## The pool: its water, a flat faceted disc at its level, and the area that
## slows you in it. Returns the water's edge: how far from the pool's centre
## the ground comes up to the water level, m. A natural pool (its `natural`,
## Task 27a) is _build_natural_pool's.
func _build_pool(place: PlaceDesign, terrain: WorldTerrain, pool: Dictionary, node: Node3D) -> float:
	var water := _pool_of(place, terrain, pool)
	var centre: Vector2 = water["centre"]
	var level: float = water["level"]
	var ground: Callable = water["ground"]
	if bool(pool.get("natural", false)):
		return _build_natural_pool(centre, level, ground, node)
	var shore := 0.0
	while shore < SHORE_SEARCH and float(ground.call(centre + Vector2(shore, 0.0))) < level:
		shore += SHORE_STEP
	var holder := Node3D.new()
	holder.name = "Pool"
	node.add_child(holder)
	var kit := OasisLooks.kit_under(holder)
	OasisLooks.water(kit, Transform3D(Basis.IDENTITY, Vector3(centre.x, level, centre.y)), shore + SHORE_LAP)
	kit.commit()
	node.add_child(PoolWater.make(centre, shore + SHORE_LAP, level, ground))
	return shore

## A layout's `pool` in its place's frame: {"centre": its middle (x, z), "level":
## its water's height, "ground": Callable(x_z) -> the ground's height there}.
static func _pool_of(place: PlaceDesign, terrain: WorldTerrain, pool: Dictionary) -> Dictionary:
	var at: Array = pool.get("at", [0, 0])
	var east := float(at[0])
	var north := float(at[1])
	var ground := func(x_z: Vector2) -> float:
		return on_ground(place, terrain, x_z.x, -x_z.y).y
	return {"centre": Vector2(east, -north), "ground": ground,
		"level": floor_at(place, terrain, east, north).y + float(pool.get("level", -0.3))}

## A natural pool (Task 27a: a wild pool, whose basin is stretched and wobbled):
## its shore found on every bearing (shore_of), then its water (_natural_water).
## Returns the mean of the shore (the place's `water_radius`).
func _build_natural_pool(centre: Vector2, level: float, ground: Callable, node: Node3D) -> float:
	return _natural_water(shore_of(ground, centre, level), centre, level, ground, node)

## A natural pool's water round its `shore`: a faceted fan out to it at its level
## reaching SHORE_LAP past it each way (OasisLooks.water_outline), and the area
## that slows you in it out to its farthest. The shore is kept as the place's
## meta `shore` (bearing k at TAU k / SHORE_BEARINGS from x toward z, as
## OasisLooks.shore_at reads it), where the green and the tufts come down to it.
## Returns the mean of the shore.
func _natural_water(shore: PackedFloat64Array, centre: Vector2, level: float, ground: Callable, node: Node3D) -> float:
	var reach := PackedFloat64Array()
	var mean := 0.0
	for s in shore:
		reach.append(s + SHORE_LAP)
		mean += s
	mean /= shore.size()
	var holder := Node3D.new()
	holder.name = "Pool"
	node.add_child(holder)
	var kit := OasisLooks.kit_under(holder)
	OasisLooks.water_outline(kit, Transform3D(Basis.IDENTITY, Vector3(centre.x, level, centre.y)), reach)
	kit.commit()
	var farthest := 0.0
	for r in reach:
		farthest = maxf(farthest, r)
	node.add_child(PoolWater.make(centre, farthest, level, ground))
	node.set_meta(&"shore", shore)
	return mean

## How far out from `centre` (x, z in a place's frame) the ground `ground(x_z)`
## first comes up to `level` on each of SHORE_BEARINGS bearings (bearing k at
## TAU k / SHORE_BEARINGS from x toward z), m, to SHORE_STEP / 2^SHORE_SPLITS
## (never short of it: the ground there is at or over the level). Each bearing
## is bracketed from the last's shore by SHORE_STEP, out or in, then halved, so
## a pool costs a few hundred heights, not a march from the middle each way.
static func shore_of(ground: Callable, centre: Vector2, level: float) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	var last := 0.0
	for k in SHORE_BEARINGS:
		last = _shore_bearing(ground, centre, level, k, last)
		out.append(last)
	return out

## shore_of's bearing `k`, bracketed from `last`, the bearing before's shore.
static func _shore_bearing(ground: Callable, centre: Vector2, level: float, k: int, last: float) -> float:
	var theta := TAU * k / SHORE_BEARINGS
	var way := Vector2(cos(theta), sin(theta))
	# [wet, dry]: under the level at `wet` (or the middle), at or over it at `dry`.
	var wet := last
	var dry := last
	if float(ground.call(centre + way * last)) < level:
		while dry < SHORE_SEARCH and float(ground.call(centre + way * dry)) < level:
			wet = dry
			dry += SHORE_STEP
	else:
		while wet > 0.0 and float(ground.call(centre + way * wet)) >= level:
			dry = wet
			wet = maxf(wet - SHORE_STEP, 0.0)
	if wet < dry:
		for i in SHORE_SPLITS:
			var mid := (wet + dry) * 0.5
			if float(ground.call(centre + way * mid)) < level:
				wet = mid
			else:
				dry = mid
	return dry

## The green and the village outside: palms (trunks solid), the grass ring,
## gardens, the pump and its pipe, the path, the brick shells (Rework 1: twelve,
## in five compounds, each on its stamp), the compounds' yard walls, the ring
## wall with its gate and breach, the rubble and the shade sails. Every solid is one kit's, every tuft one MultiMesh's,
## the palms' trunks one body's, the shells' another's and the wall's a third,
## and each piece stands on the ground of its layout point (on_ground), never
## on a height of its own. Each piece's kind, id, lowest vertex and (for a
## shell or a garden) the floor it was built for are kept as the holder's meta
## `pieces` (a headless test reads them: a committed mesh reads back nothing
## without a renderer).
func _build_village(place: PlaceDesign, terrain: WorldTerrain, layout: Dictionary, node: Node3D,
		water_radius: float) -> void:
	var ground := ground_fn(place, terrain)
	var v := _village_start(node)
	var kit: InteriorKit = v["kit"]
	var avoid: Array[Vector3] = v["avoid"]
	var mark: Callable = v["mark"]
	var palms: Array = layout.get("palms", [])
	if not palms.is_empty():
		var trunks := _solid_body(node, "Palms")
		for i in palms.size():
			_village_palm(v, trunks, ground, palms, i)
	var gardens: Array = layout.get("gardens", [])
	for i in gardens.size():
		var g: Dictionary = gardens[i]
		var from := kit.vertex_count(InteriorKit.Batch.SOLID)
		var at: Array = g["at"]
		var size: Array = g.get("size", [4.0, 3.0])
		var f := Transform3D(Basis.IDENTITY, ground.call(float(at[0]), float(at[1])))
		OasisLooks.garden(kit, f, Vector2(float(size[0]), float(size[1])), bool(g.get("dried", false)),
			float(at[0] * 0.173 + at[1] * 0.291))
		avoid.append(Vector3(f.origin.x, f.origin.z, Vector2(float(size[0]), float(size[1])).length() * 0.5 + GRASS_MARGIN))
		mark.call("garden", str(g.get("id", "garden_%d" % i)), from, f.origin.y)
	if layout.has("pump"):
		var from := kit.vertex_count(InteriorKit.Batch.SOLID)
		var pump: Dictionary = layout["pump"]
		var at: Array = pump["at"]
		var foot: Vector3 = ground.call(float(at[0]), float(at[1]))
		OasisLooks.pump(kit, Transform3D(Basis.IDENTITY, foot))
		avoid.append(Vector3(foot.x, foot.z, PUMP_CLEAR))
		var end: Array = pump.get("pipe_to", at)
		var pipe_from := foot + Vector3(0.0, 0.2, 0.0)
		var steps := maxi(int(Vector2(float(end[0]) - float(at[0]), float(end[1]) - float(at[1])).length() / PIPE_STEP), 1)
		for k in range(1, steps + 1):
			var t := float(k) / steps
			var to: Vector3 = ground.call(lerpf(float(at[0]), float(end[0]), t), lerpf(float(at[1]), float(end[1]), t))
			to.y += 0.1
			OasisLooks.pipe(kit, pipe_from, to)
			pipe_from = to
		mark.call("pump", "pump", from)
	# Halla's sun pump by her dry garden (Wadoo spec §7): a piece of its own.
	if layout.has("sun_pump"):
		var sp: Dictionary = layout["sun_pump"]
		var at: Array = sp["at"]
		var foot: Vector3 = ground.call(float(at[0]), float(at[1]))
		var to: Array = sp.get("channel_to", at)
		var bed := {}
		for g: Dictionary in gardens:
			if str(g.get("id", "")) == str(sp.get("garden", "")):
				bed = g
		var bed_at: Array = bed.get("at", at)
		var bed_size: Array = bed.get("size", [4.0, 3.0])
		var pump := SunPump.make(Transform3D(Basis.IDENTITY, foot), ground.call(float(to[0]), float(to[1])),
			Transform3D(Basis.IDENTITY, ground.call(float(bed_at[0]), float(bed_at[1]))),
			Vector2(float(bed_size[0]), float(bed_size[1])), float(bed_at[0] * 0.173 + bed_at[1] * 0.291))
		node.add_child(pump)
		avoid.append(Vector3(foot.x, foot.z, PUMP_CLEAR))
	if layout.has("path"):
		var from := kit.vertex_count(InteriorKit.Batch.SOLID)
		var path: Dictionary = layout["path"]
		var stones := PackedVector3Array()
		var points: Array = path["points"]
		for k in range(points.size() - 1):
			var a := Vector2(float(points[k][0]), float(points[k][1]))
			var b := Vector2(float(points[k + 1][0]), float(points[k + 1][1]))
			var n := maxi(int(a.distance_to(b) / STONE_STEP), 1)
			for j in n:
				var p := a.lerp(b, float(j) / n)
				stones.append(ground.call(p.x, p.y))
		var last: Array = points[points.size() - 1]
		stones.append(ground.call(float(last[0]), float(last[1])))
		for stone in stones:
			avoid.append(Vector3(stone.x, stone.z, PATH_CLEAR))
		OasisLooks.path(kit, stones, float(path.get("width", 1.4)))
		mark.call("path", "path", from)
	_build_brick(place, terrain, layout, node, kit, mark, avoid)
	_village_finish(v)
	if layout.has("grass_ring") and layout.has("pool"):
		var ring := _ring_of(place, terrain, layout, node)
		node.add_child(OasisLooks.grass_ring(Transform3D(Basis.IDENTITY, ring["centre"]), ring["axes"], water_radius,
			ring["inner"], hash(String(place.id)), ring["floor_of"], avoid, ring["shore"]))
		_build_green(place, terrain, node, ring["centre"], ring["axes"], water_radius, ring["shore"])

## The village's holder "Village" under `node`, its kit (one for every solid) and
## what _build_village keeps as it goes: {"holder", "kit", "marks" (each piece's
## [kind, id, first vertex, last, floor, more]), "mark": Callable(kind, id, first
## vertex, floor = NAN, more = {}) that marks the piece just built, "avoid": the
## circles the grass keeps out of, [x, z, radius]}.
static func _village_start(node: Node3D) -> Dictionary:
	var holder := Node3D.new()
	holder.name = "Village"
	node.add_child(holder)
	var kit := OasisLooks.kit_under(holder)
	kit.keep_arrays = true
	var avoid: Array[Vector3] = []
	var marks := []
	var mark := func(kind: String, id: String, from: int, floor_y := NAN, more := {}) -> void:
		marks.append([kind, id, from, kit.vertex_count(InteriorKit.Batch.SOLID), floor_y, more])
	return {"holder": holder, "kit": kit, "marks": marks, "mark": mark, "avoid": avoid}

## Palm `i` of `palms` ([east, north] each) into the village `v`, on `ground`
## (ground_fn), its trunk solid on `trunks`.
static func _village_palm(v: Dictionary, trunks: StaticBody3D, ground: Callable, palms: Array, i: int) -> void:
	var kit: InteriorKit = v["kit"]
	var from := kit.vertex_count(InteriorKit.Batch.SOLID)
	var f := Transform3D(Basis.IDENTITY, ground.call(float(palms[i][0]), float(palms[i][1])))
	var variety := float((i * 37 + 13) % 100) / 100.0
	OasisLooks.palm(kit, f, variety)
	trunks.add_child(OasisLooks.palm_collider(f, variety))
	(v["mark"] as Callable).call("palm", "palm_%d" % i, from)

## The village `v` made: its kit committed, and each piece's kind, id, lowest
## vertex and floor kept as the holder's meta `pieces`.
static func _village_finish(v: Dictionary) -> void:
	var kit: InteriorKit = v["kit"]
	kit.commit()
	var positions := PackedVector3Array()
	if kit.arrays.has(InteriorKit.Batch.SOLID):
		positions = kit.arrays[InteriorKit.Batch.SOLID][Mesh.ARRAY_VERTEX]
	var pieces := []
	for m: Array in v["marks"]:
		var lowest := INF
		for i in range(m[2], mini(m[3], positions.size())):
			lowest = minf(lowest, positions[i].y)
		var piece := {"kind": m[0], "id": m[1], "lowest": lowest}
		if not is_nan(m[4]):
			piece["floor"] = m[4]
		piece.merge(m[5])
		pieces.append(piece)
	(v["holder"] as Node3D).set_meta(&"pieces", pieces)

## The grass ring of a layout's `grass_ring` round its `pool`, in the place's
## frame: {"centre": the pool's middle on the ground, "axes": the ring's ellipse,
## "inner": how far past the water its tufts start, "floor_of": Callable(x, z) ->
## the ground's height, "shore": a natural pool's shore by bearing (`node`'s meta
## `shore`, _natural_water), or none}.
static func _ring_of(place: PlaceDesign, terrain: WorldTerrain, layout: Dictionary, node: Node3D) -> Dictionary:
	var ground := ground_fn(place, terrain)
	var ring: Dictionary = layout["grass_ring"]
	var axes: Array = ring.get("axes", [36, 26])
	var at: Array = layout["pool"].get("at", [0, 0])
	var floor_of := func(x: float, z: float) -> float:
		return (ground.call(x, -z) as Vector3).y
	return {"centre": ground.call(float(at[0]), float(at[1])), "axes": Vector2(float(axes[0]), float(axes[1])),
		"inner": float(ring.get("inner", 1.5)), "floor_of": floor_of,
		"shore": node.get_meta(&"shore", PackedFloat64Array())}

## The green patch under the grass ring: its own mesh "GreenPatch", lit as the
## ground is (BodyLook's material), laid on the finest ground's own triangles
## round the pool, raised where a coarser chunk's lie higher
## (ground_triangles, GREEN_COARSER), down to a natural pool's `shore` when
## it has one. Every vertex laid is kept as its meta `laid` (a headless test
## reads them).
func _build_green(place: PlaceDesign, terrain: WorldTerrain, node: Node3D, centre: Vector3, axes: Vector2,
		water_radius: float, shore := PackedFloat64Array()) -> void:
	var kit := _green_kit(node)
	var laid := OasisLooks.green_patch(kit, ground_triangles(place, terrain, centre.x, -centre.z, _green_reach(axes),
		GREEN_COARSER), centre, axes, water_radius, hash(String(place.id)), shore)
	_green_done(kit, laid)

## How far either way of the pool's middle the green's ground is gathered, m.
static func _green_reach(axes: Vector2) -> Vector2:
	return axes * (1.0 + OasisLooks.green_spill()) + Vector2.ONE * GREEN_MARGIN

## The green patch's holder "GreenPatch" under `node`, and its kit, lit as the ground is.
static func _green_kit(node: Node3D) -> InteriorKit:
	var holder := Node3D.new()
	holder.name = "GreenPatch"
	node.add_child(holder)
	var kit := OasisLooks.kit_under(holder)
	kit.materials[InteriorKit.Batch.SOLID] = BodyLook.material(false)
	return kit

## The green patch made, casting no shadow, every vertex `laid` kept as its holder's meta.
static func _green_done(kit: InteriorKit, laid: PackedVector3Array) -> void:
	for m in kit.commit():
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	kit.root.set_meta(&"laid", laid)

## The ledge's dressing (Rework 2): the stair up its village side and the rocks
## at its foot (OasisLooks.ledge), on the ground its MESA stamp (the layout's
## `stamp`) made. The stair runs from the layout's `stair.from` toward
## `stair.to`; the rocks lie most toward the place's middle.
func _build_ledge(place: PlaceDesign, terrain: WorldTerrain, ledge: Dictionary, node: Node3D) -> void:
	var stamp: TerrainStamp = null
	for s in terrain.stamps:
		if String(s.id) == str(ledge.get("stamp", "ledge")):
			stamp = s
	if stamp == null:
		return
	var ground := ground_fn(place, terrain)
	var height_of := func(east: float, north: float) -> float:
		return (ground.call(east, north) as Vector3).y
	var at: Array = ledge["at"]
	var centre := Vector2(float(at[0]), float(at[1]))
	var radius := terrain.radius
	var foot_of := func(bearing: float) -> float:
		var p := centre + Vector2(sin(bearing), cos(bearing)) * 10.0
		return stamp.flat_radius(place.local_dir(p.x, p.y, radius)) + stamp.edge
	var stair: Dictionary = ledge.get("stair", {})
	var from: Array = stair["from"]
	var to: Array = stair["to"]
	var variety := float(ledge.get("variety", 0.37))
	var top := float(height_of.call(centre.x, centre.y))
	var steps := OasisLooks.ledge_stair(height_of, centre, Vector2(float(from[0]), float(from[1])),
		Vector2(float(to[0]), float(to[1])), top, variety)
	var facing := atan2(-centre.x, -centre.y)
	var boulders := int(ledge.get("boulders", 9))
	var rocks := OasisLooks.ledge_rocks(height_of, centre, foot_of, facing, steps["steps"], boulders,
		int(ledge.get("talus", 60)), variety)
	node.add_child(OasisLooks.ledge(steps, rocks, boulders, terrain.palette))

## The brick: the shells, the compounds' yard walls, the ring wall, its rubble
## and the shade sails, into the village's `kit`. The shells' and yards' solid
## parts are on one StaticBody3D "Brick", the ring wall's and its gate piers'
## on another, "Wall" (both on BodyProxy.LAYER). Each shell stands on its
## compound's stamp (Rework 1, round 2: the layout's `stamp`): its foundation
## (Rework 2) starts SUNK under the lowest ground under its footprint, which
## the stamp keeps level, and its floor slab is BrickShell.FOUNDATION over that
## ground (the frame it is built in; the meta's `slab`). A box shell has a door
## (BrickShell.DOOR, or the layout's `door_width`) in the middle of its front,
## which its yaw turns onto a lane, shut, with a threshold step before it; the
## meta's `doors` are each [its middle at the floor, the way out, width] in the
## place's frame. A wall's or a yard's foot follows the ground point to point.
func _build_brick(place: PlaceDesign, terrain: WorldTerrain, layout: Dictionary, node: Node3D,
		kit: InteriorKit, mark: Callable, avoid: Array[Vector3]) -> void:
	var shells: Array = layout.get("shells", [])
	var wall: Dictionary = layout.get("wall", {})
	if shells.is_empty() and wall.is_empty() and not layout.has("rubble") and not layout.has("sails") \
			and not layout.has("yards"):
		return
	var brick := _solid_body(node, "Brick")
	var add := func(shapes: Array[CollisionShape3D]) -> void:
		for c in shapes:
			brick.add_child(c)
	# Open shells with a room inside (Wadoo spec §8, §10), by shell id, for those
	# who walk them (WadooSite): {room, frame, size}.
	var rooms := {}
	for s: Dictionary in shells:
		var from := kit.vertex_count(InteriorKit.Batch.SOLID)
		var at: Array = s["at"]
		var east := float(at[0])
		var north := float(at[1])
		var yaw := float(s.get("yaw", 0.0))
		var variety := float(s.get("variety", 0.5))
		var centre := on_ground(place, terrain, east, north)
		var turn := Basis(Vector3.UP, -deg_to_rad(yaw))
		var foot := 0.0
		var doors := []
		var f := Transform3D.IDENTITY
		if str(s["kind"]) == "round":
			var radius := float(s["radius"])
			var height := float(s.get("height", 3.0))
			foot = lowest_ground(place, terrain, east, north, Vector2(radius, radius), yaw, true)
			f = Transform3D(turn, Vector3(centre.x, foot + BrickShell.FOUNDATION, centre.z))
			BrickShell.round_hut(kit, f, radius, height, variety)
			add.call(BrickShell.round_hut_shapes(f, radius, height, variety))
			doors = BrickShell.door_spots([], radius)
			avoid.append(Vector3(centre.x, centre.z, radius + GRASS_MARGIN))
		else:
			var sz: Array = s["size"]
			var size := Vector3(float(sz[0]), float(sz[1]), float(sz[2]))
			foot = lowest_ground(place, terrain, east, north, Vector2(size.x, size.z) * 0.5, yaw, false)
			f = Transform3D(turn, Vector3(centre.x, foot + BrickShell.FOUNDATION, centre.z))
			if str(s["kind"]) == "crushed":
				BrickShell.crushed(kit, f, size, variety)
				add.call(BrickShell.crushed_shapes(f, size, variety))
				doors = BrickShell.door_spots([], 0.0, size)
			else:
				var openings := BrickShell.openings_for(size, variety, float(s.get("door_width", BrickShell.DOOR.x)))
				var open := bool(s.get("open", false))
				BrickShell.box(kit, f, size, openings, variety, not open)
				add.call(BrickShell.box_shapes(f, size, openings, variety, not open))
				doors = BrickShell.door_spots(openings)
				if open and s.has("room"):
					var room := StringName(str(s["room"]))
					WadooRooms.build(room, node, f)
					rooms[str(s["id"])] = {"room": room, "frame": f, "size": size}
					if WadooRooms.DOORS.has(room) and not doors.is_empty():
						var d: Array = doors[0]
						var c: Vector3 = d[0]
						var width := float(d[2])
						var door := WadooDoor.make(width - 0.02, BrickShell.DOOR.y - 0.02, variety)
						node.add_child(door)
						door.transform = f * Transform3D(Basis.IDENTITY, Vector3(c.x - width * 0.5 + 0.01, 0.0, c.z + 0.1))
			avoid.append(Vector3(centre.x, centre.z, Vector2(size.x, size.z).length() * 0.5 + GRASS_MARGIN))
		# Each door in the place's frame: [its middle at the floor, the way out, width].
		var placed := []
		for d: Array in doors:
			placed.append([f * (d[0] as Vector3), (f.basis * (d[1] as Vector3)).normalized(), d[2]])
		mark.call("shell", str(s["id"]), from, foot, {"slab": foot + BrickShell.FOUNDATION, "doors": placed})
	node.set_meta(&"rooms", rooms)
	var yards: Array = layout.get("yards", [])
	for k in yards.size():
		_brick_yard(place, terrain, yards[k], k, kit, add, mark, avoid)
	if wall.has("ring"):
		_build_ring_wall(place, terrain, wall, node, kit, mark, avoid)
	var rubble: Array = layout.get("rubble", [])
	for k in rubble.size():
		_brick_rubble(place, terrain, rubble[k], k, kit, mark)
	var sails: Array = layout.get("sails", [])
	for k in sails.size():
		var from := kit.vertex_count(InteriorKit.Batch.SOLID)
		var s: Dictionary = sails[k]
		var at: Array = s["at"]
		var sz: Array = s.get("size", [4.5, 3.5])
		var size := Vector2(float(sz[0]), float(sz[1]))
		var f := Transform3D(Basis(Vector3.UP, -deg_to_rad(float(s.get("yaw", 0.0)))),
			on_ground(place, terrain, float(at[0]), float(at[1])))
		BrickShell.sail(kit, f, size, 0.2 + 0.5 * k)
		avoid.append(Vector3(f.origin.x, f.origin.z, size.length() * 0.5 + GRASS_MARGIN))
		mark.call("sail", "sail_%d" % k, from)
	# Under each sail two benches face each other (Wadoo spec §5: rest in the shade).
	var benches: Array = layout.get("benches", [])
	for k in benches.size():
		var from := kit.vertex_count(InteriorKit.Batch.SOLID)
		var b: Dictionary = benches[k]
		var at: Array = b["at"]
		var length := float(b.get("length", 2.4))
		var f := Transform3D(Basis(Vector3.UP, -deg_to_rad(float(b.get("yaw", 0.0)))),
			on_ground(place, terrain, float(at[0]), float(at[1])))
		BrickShell.bench(kit, f, length, fposmod(0.3 + 0.37 * k, 1.0))
		add.call(BrickShell.bench_shapes(f, length))
		mark.call("bench", "bench_%d" % k, from)
	# The memorial to those the beast killed (Wadoo spec §4).
	if layout.has("memorial"):
		var from := kit.vertex_count(InteriorKit.Batch.SOLID)
		var m: Dictionary = layout["memorial"]
		var at: Array = m["at"]
		var radius := float(m.get("radius", 2.4))
		var stones := int(m.get("stones", 6))
		var f := Transform3D(Basis.IDENTITY, on_ground(place, terrain, float(at[0]), float(at[1])))
		OasisLooks.memorial(kit, f, radius, stones, 0.61)
		add.call(OasisLooks.memorial_shapes(f, radius, stones))
		avoid.append(Vector3(f.origin.x, f.origin.z, radius + 0.8))
		mark.call("memorial", "memorial", from)
		# the lilies you lay before its stones (Wadoo spec §7)
		var feet := PackedVector3Array()
		for k in stones:
			var p := MemorialLilies.foot_of(Vector2(float(at[0]), float(at[1])), radius, k, stones)
			feet.append(on_ground(place, terrain, p.x, p.y))
		node.add_child(MemorialLilies.make(f, radius, stones, feet))

## Yard wall `k`, `y` (its `points`, [east, north] each, and `height`), into `kit`,
## its solids through `add`, the grass kept off it (`avoid`).
static func _brick_yard(place: PlaceDesign, terrain: WorldTerrain, y: Dictionary, k: int, kit: InteriorKit,
		add: Callable, mark: Callable, avoid: Array[Vector3]) -> void:
	var from := kit.vertex_count(InteriorKit.Batch.SOLID)
	var run := PackedVector2Array()
	for p: Array in y["points"]:
		run.append(Vector2(float(p[0]), float(p[1])))
	var points := wall_points(place, terrain, run)
	var height := float(y.get("height", YARD_HEIGHT))
	var variety := 0.17 + 0.23 * k
	BrickShell.wall(kit, points, height, variety)
	add.call(BrickShell.wall_shapes(points, height, variety))
	_keep_grass_off(points, avoid)
	mark.call("yard", str(y.get("id", "yard_%d" % k)), from)

## Heap of rubble `k`, `r` (its `at`, `spread` and `count`), into `kit`.
static func _brick_rubble(place: PlaceDesign, terrain: WorldTerrain, r: Dictionary, k: int, kit: InteriorKit,
		mark: Callable) -> void:
	var from := kit.vertex_count(InteriorKit.Batch.SOLID)
	var at: Array = r["at"]
	var spread: Array = r.get("spread", [4, 4])
	var f := Transform3D(Basis.IDENTITY, on_ground(place, terrain, float(at[0]), float(at[1])))
	BrickShell.rubble(kit, f, Vector2(float(spread[0]), float(spread[1])), int(r.get("count", 30)), 0.43 + 0.1 * k,
		_floor_in(place, terrain, f))
	mark.call("rubble", "rubble_%d" % k, from)

## The ground under a wall's line `run` ([east, north] m), in the place's
## frame, about every WALL_STEP: where its foot goes.
static func wall_points(place: PlaceDesign, terrain: WorldTerrain, run: PackedVector2Array) -> PackedVector3Array:
	var points := PackedVector3Array()
	for j in run.size() - 1:
		var n := maxi(1, roundi(run[j].distance_to(run[j + 1]) / WALL_STEP))
		for i in n:
			var p := run[j].lerp(run[j + 1], float(i) / n)
			points.append(on_ground(place, terrain, p.x, p.y))
	points.append(on_ground(place, terrain, run[run.size() - 1].x, run[run.size() - 1].y))
	return points

## A StaticBody3D `name` under `node`, on BodyProxy.LAYER, colliding with nothing.
static func _solid_body(node: Node3D, body_name: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = body_name
	body.collision_layer = BodyProxy.LAYER
	body.collision_mask = 0
	node.add_child(body)
	return body

## The ring wall (Rework 1): its runs between the gate and the breach
## (ring_wall), their foot following the ground, their courses stepping down
## where they end at the breach (Rework 2), and the gate's two piers, thicker
## and taller, on the ground under them, a wooden lintel beam across their
## tops. All on one StaticBody3D "Wall".
func _build_ring_wall(place: PlaceDesign, terrain: WorldTerrain, wall: Dictionary, node: Node3D,
		kit: InteriorKit, mark: Callable, avoid: Array[Vector3]) -> void:
	var body := _solid_body(node, "Wall")
	var ring := ring_wall(wall)
	var height := float(wall.get("height", 2.6))
	var runs: Array = ring["runs"]
	var breach: Array = ring.get("breach", [])
	var at_breach := func(p: Vector2) -> bool:
		return breach.any(func(q: Vector2) -> bool: return q.distance_to(p) < 0.01)
	for k in runs.size():
		var from := kit.vertex_count(InteriorKit.Batch.SOLID)
		var run: PackedVector2Array = runs[k]
		var points := wall_points(place, terrain, run)
		var variety := 0.31 + 0.27 * k
		var broken := [at_breach.call(run[0]), at_breach.call(run[run.size() - 1])]
		BrickShell.wall(kit, points, height, variety, broken)
		for c in BrickShell.wall_shapes(points, height, variety, broken):
			body.add_child(c)
		_keep_grass_off(points, avoid)
		mark.call("wall", "wall_%d" % k, from)
	var pier: Array = wall.get("gate", {}).get("pier", [1.2, 3.4])
	var size := Vector3(float(pier[0]), float(pier[1]), float(pier[0]))
	var piers: Array = ring["piers"]
	var tops: Array[Vector3] = []
	for k in piers.size():
		var from := kit.vertex_count(InteriorKit.Batch.SOLID)
		var at: Vector2 = piers[k][0]
		var along: Vector2 = piers[k][1]
		var x := Vector3(along.x, 0.0, -along.y)
		var yaw := rad_to_deg(atan2(-along.y, along.x))
		var foot := lowest_ground(place, terrain, at.x, at.y, Vector2.ONE * size.x * 0.5, yaw, false)
		var centre := on_ground(place, terrain, at.x, at.y)
		var f := Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), Vector3(centre.x, foot - BrickShell.SUNK, centre.z))
		BrickShell.pier(kit, f, size + Vector3(0.0, BrickShell.SUNK, 0.0), 0.6 + 0.2 * k)
		for c in BrickShell.pier_shapes(f, size + Vector3(0.0, BrickShell.SUNK, 0.0), 0.6 + 0.2 * k):
			body.add_child(c)
		tops.append(f * Vector3(0.0, size.y + BrickShell.SUNK - BrickShell.COPING.x, 0.0))
		avoid.append(Vector3(centre.x, centre.z, size.x + GRASS_MARGIN))
		mark.call("pier", "pier_%d" % k, from)
	if tops.size() == 2:
		var from := kit.vertex_count(InteriorKit.Batch.SOLID)
		BrickShell.gate_beam(kit, tops[0], tops[1], size.x, 0.4)
		mark.call("beam", "gate_beam", from)

## Keeps the grass's strays off a wall standing on `points`.
static func _keep_grass_off(points: PackedVector3Array, avoid: Array[Vector3]) -> void:
	for p in points:
		avoid.append(Vector3(p.x, p.z, WALL_STEP * 0.5 + BrickShell.RUN + GRASS_MARGIN))

## The ring wall of a layout's `wall` ({"ring": [[east, north]...], "gate":
## {"at", "width", "pier": [thickness, height]}, "breach": {"at", "width"}}),
## in [east, north] m, pure: the closed polygon `ring` cut open where the gate
## and the breach lie on it (each `at` taken to its nearest point on the ring).
## The gate's cut runs to its piers' middles, so the clear way between the
## piers is its `width`; the breach's is its `width`. Returns {"runs": the
## pieces left, each a PackedVector2Array along the ring; "piers": [middle,
## unit along the ring] for each gate pier; "gate", "breach": [the run ends
## either side]}.
static func ring_wall(wall: Dictionary) -> Dictionary:
	var ring := PackedVector2Array()
	for p: Array in wall.get("ring", []):
		ring.append(Vector2(float(p[0]), float(p[1])))
	var n := ring.size()
	var out := {"runs": [], "piers": []}
	if n < 3:
		return out
	var s_at := PackedFloat64Array([0.0])
	for i in n:
		s_at.append(s_at[i] + ring[i].distance_to(ring[(i + 1) % n]))
	var total := s_at[n]
	var cuts := []
	for which in ["gate", "breach"]:
		if not wall.has(which):
			continue
		var o: Dictionary = wall[which]
		var c := Vector2(float(o["at"][0]), float(o["at"][1]))
		var best := INF
		var s := 0.0
		for i in n:
			var q := Geometry2D.get_closest_point_to_segment(c, ring[i], ring[(i + 1) % n])
			if c.distance_to(q) < best:
				best = c.distance_to(q)
				s = s_at[i] + ring[i].distance_to(q)
		var half := float(o.get("width", 4.0)) * 0.5
		if which == "gate":
			half += float(o.get("pier", [1.2, 3.4])[0]) * 0.5
			for side in [-1.0, 1.0]:
				out["piers"].append([_ring_point(ring, s_at, s + side * half), _ring_along(ring, s_at, s + side * half)])
		out[which] = [_ring_point(ring, s_at, s - half), _ring_point(ring, s_at, s + half)]
		cuts.append([s - half, s + half])
	if cuts.is_empty():
		var whole := ring.duplicate()
		whole.append(ring[0])
		out["runs"].append(whole)
		return out
	cuts.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for k in cuts.size():
		var start: float = cuts[k][1]
		var end: float = cuts[(k + 1) % cuts.size()][0]
		while end <= start:
			end += total
		var run := PackedVector2Array([_ring_point(ring, s_at, start)])
		for lap in 3:
			for i in n:
				var si := s_at[i] + total * (lap - 1)
				if si > start + 0.01 and si < end - 0.01:
					run.append(ring[i])
		run.append(_ring_point(ring, s_at, end))
		out["runs"].append(run)
	return out

## The point `s` m round `ring` from its first corner (s_at: each corner's).
static func _ring_point(ring: PackedVector2Array, s_at: PackedFloat64Array, s: float) -> Vector2:
	var n := ring.size()
	s = fposmod(s, s_at[n])
	for i in n:
		if s <= s_at[i + 1]:
			return ring[i].lerp(ring[(i + 1) % n], (s - s_at[i]) / maxf(s_at[i + 1] - s_at[i], 1e-9))
	return ring[0]

## The unit way along `ring` at `s` m round it.
static func _ring_along(ring: PackedVector2Array, s_at: PackedFloat64Array, s: float) -> Vector2:
	var n := ring.size()
	s = fposmod(s, s_at[n])
	for i in n:
		if s <= s_at[i + 1]:
			return (ring[(i + 1) % n] - ring[i]).normalized()
	return (ring[1] - ring[0]).normalized()

## The beast's tracks: one mesh a set, "Tracks_<id>", on the ground's own
## triangles, in the place's frame.
func _build_tracks(place: PlaceDesign, terrain: WorldTerrain, layout: Dictionary, node: Node3D) -> void:
	var on := ground_fn(place, terrain)
	var floor_of := func(x: float, z: float) -> float:
		return (on.call(x, -z) as Vector3).y
	var sets: Array = layout.get("tracks", [])
	for k in sets.size():
		var t: Dictionary = sets[k]
		var from: Array = t["from"]
		var mesh := OasisLooks.tracks(Transform3D.IDENTITY, Vector2(float(from[0]), float(from[1])),
			float(t["bearing"]), float(t["length"]), floor_of, 0.29 + 0.31 * k, terrain.palette,
			float(t.get("fade_over", 0.0)))
		mesh.name = "Tracks_%s" % str(t.get("id", k))
		node.add_child(mesh)

## The things lying about (the layout's `items`: id, kind, at, yaw), each not
## yet taken: upright, the bottom centre of its box on the ground, frozen
## static, a child of the place's node (never a member of a shift group).
func _build_items(place: PlaceDesign, terrain: WorldTerrain, layout: Dictionary, node: Node3D) -> void:
	if catalog == null:
		return
	var ground := ground_fn(place, terrain)
	for entry: Dictionary in layout.get("items", []):
		var item_id := str(entry["id"])
		if is_taken(place.id, item_id):
			continue
		var at: Array = entry["at"]
		_lay(place.id, node, ground.call(float(at[0]), float(at[1])), item_id, StringName(entry["kind"]),
			float(entry.get("yaw", 0.0)))

## Lays a new item of `kind`, called `item_id`, on the ground of the loaded place
## `place_id` at `at` ([east, north] m), turned `yaw` degrees, as the layout's
## items lie, and marked taken once the hands take it: what the Wadees make
## (Daro's sun cell, a sun-lily; Wadoo spec §7). It goes with the place when the
## place is freed, and is never made again by the place itself. Null when the
## place is not loaded or there is no such kind.
func lay(place_id: StringName, item_id: String, kind: StringName, at: Vector2, yaw := 0.0) -> Item:
	var node := loaded(place_id)
	var place := design(place_id)
	if node == null or place == null or catalog == null:
		return null
	return _lay(place_id, node, on_ground(place, terrain_of_place(place_id), at.x, at.y), item_id, kind, yaw)

## Lays an item of `kind` called `item_id` with its foot at `foot`, in the place's
## own frame (a room's floor, say, which on_ground knows nothing of), turned
## `yaw` degrees: a gift handed to you (Wadoo spec §8). Null as for lay.
func lay_at(place_id: StringName, item_id: String, kind: StringName, foot: Vector3, yaw := 0.0) -> Item:
	var node := loaded(place_id)
	if node == null or catalog == null:
		return null
	return _lay(place_id, node, foot, item_id, kind, yaw)

## How many items of `kind` lie in the place `place_id` now, untaken.
func lying(place_id: StringName, kind: StringName) -> int:
	var n := 0
	for item: Variant in _lying:
		if is_instance_valid(item) and _lying[item][0] == place_id and (item as Item).definition.id == kind:
			n += 1
	return n

func _lay(place_id: StringName, node: Node3D, foot: Vector3, item_id: String, kind: StringName, yaw: float) -> Item:
	var def := catalog.get_def(kind)
	if def == null:
		push_warning("PlaceField: no item called %s for %s" % [kind, item_id])
		return null
	var item := Item.new()
	item.setup(def, float(hash(item_id) % 100) / 100.0)
	item.set_space(true)
	item.can_sleep = false
	item.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	item.freeze = true
	item.transform = Transform3D(Basis(Vector3.UP, -deg_to_rad(yaw)), foot + Vector3(0.0, def.size.y * 0.5, 0.0))
	node.add_child(item)
	_lying[item] = [place_id, item_id]
	_hooks[item] = take.bind(item)
	item.consumed.connect(_hooks[item])
	return item

## `item` has been taken into the hands (grasp.taken) or used up (Item.consumed):
## if it is one lying in a place, it is marked taken and is ours no more, so
## the place never makes it again. Any other item: nothing.
func take(item: Item) -> void:
	if not _lying.has(item):
		return
	var at: Array = _lying[item]
	var ids: Dictionary = _taken.get(at[0], {})
	ids[at[1]] = true
	_taken[at[0]] = ids
	_forget(item)

func _forget(item: Variant) -> void:
	var hook: Variant = _hooks.get(item)
	if is_instance_valid(item) and hook != null and item.consumed.is_connected(hook):
		item.consumed.disconnect(hook)
	_lying.erase(item)
	_hooks.erase(item)

func is_taken(place_id: StringName, item_id: String) -> bool:
	return _taken.get(place_id, {}).has(item_id)

## What is kept of the places: {"taken": {place id: [item ids, sorted]}}.
func to_dict() -> Dictionary:
	var taken := {}
	for id: Variant in _taken:
		var ids: Array = _taken[id].keys()
		ids.sort()
		taken[str(id)] = ids
	return {"taken": taken}

## Reads it back; a save with none (before phase 3) takes nothing. Places loaded
## now are made again, so what was taken is gone from them.
func from_dict(d: Dictionary) -> void:
	_taken = {}
	var taken: Dictionary = d.get("taken", {}) if d.get("taken") is Dictionary else {}
	for id: Variant in taken:
		var ids := {}
		for item_id: Variant in taken[id]:
			ids[str(item_id)] = true
		_taken[StringName(str(id))] = ids
	for id: StringName in _loaded.keys():
		_free(id)

## The ground's height under (x, z) of the frame `f` (in the place's frame),
## in f's own terms.
static func _floor_in(place: PlaceDesign, terrain: WorldTerrain, f: Transform3D) -> Callable:
	var on := ground_fn(place, terrain)
	var back := f.affine_inverse()
	return func(x: float, z: float) -> float:
		var p := f * Vector3(x, 0.0, z)
		return (back * (on.call(p.x, -p.z) as Vector3)).y

## The lowest ground under a footprint at layout `east`, `north`: `half` its
## half-size (east by north, before `yaw_deg` turns it clockwise), or a disc
## of `half.x` when `is_round`, sampled every FOOT_STEP and along its edge.
static func lowest_ground(place: PlaceDesign, terrain: WorldTerrain, east: float, north: float, half: Vector2,
		yaw_deg: float, is_round: bool) -> float:
	var on := ground_fn(place, terrain)
	var turn := deg_to_rad(yaw_deg)
	var lo := INF
	var nx := maxi(2, ceili(2.0 * half.x / FOOT_STEP))
	var ny := maxi(2, ceili(2.0 * half.y / FOOT_STEP))
	for i in nx + 1:
		for j in ny + 1:
			var e := -half.x + 2.0 * half.x * i / nx
			var n := -half.y + 2.0 * half.y * j / ny
			if is_round and Vector2(e, n).length() > half.x:
				continue
			lo = minf(lo, (on.call(east + e * cos(turn) + n * sin(turn), north - e * sin(turn) + n * cos(turn)) as Vector3).y)
	if is_round:
		for k in 48:
			var a := TAU * k / 48.0
			lo = minf(lo, (on.call(east + half.x * sin(a), north + half.x * cos(a)) as Vector3).y)
	return lo

# --- the ground, pure ---------------------------------------------------------

## The ground of the layout point `east`, `north` m from `place`, in the place's
## frame: the frame's origin is the place on its floor, and the world curves
## away from the frame's flat plane, which this follows.
static func on_ground(place: PlaceDesign, terrain: WorldTerrain, east: float, north: float) -> Vector3:
	var d := place.local_dir(east, north, terrain.radius)
	return _in_frame(place, terrain, d * (terrain.radius + terrain.height_at(d)))

## on_ground as a Callable(east, north) -> Vector3 for one place, with its frame
## and origin worked out once: the same numbers to the bit, at about half the
## cost (on_ground works the origin's height out again each call). For pieces
## that sample the ground thousands of times: the tracks.
static func ground_fn(place: PlaceDesign, terrain: WorldTerrain) -> Callable:
	var d := place.dir()
	var frame := place.frame()
	var inverse := frame.inverse()
	var origin := origin_of(place, terrain)
	var radius := terrain.radius
	return func(east: float, north: float) -> Vector3:
		# PlaceDesign.local_dir, written out with the frame kept.
		var offset := frame * Vector3(east, 0.0, -north)
		var metres := offset.length()
		var at := d
		if not is_zero_approx(metres):
			var angle := metres / radius
			at = (d * cos(angle) + offset / metres * sin(angle)).normalized()
		return inverse * (at * (radius + terrain.height_at(at)) - origin)

## The finest ground's own triangles over the rectangle `half` (east by north,
## m) either side of layout point `east`, `north`, in the place's frame: each
## a PackedVector3Array of three points, the very corners and split a finest
## chunk draws and collides with (TerrainChunkData.build: quad i00-i10-i11-
## i01, split i00-i10-i11 and i00-i11-i01). A quad is kept if any of its
## corners lies in the rectangle. With `coarser` over 0, a corner is raised
## to the ground drawn that many levels coarser where that lies higher (from
## the air the world draws a place in coarser chunks, whose quads cut under
## or over the finest's where the ground bends, and whose corners are at the
## detail they draw, TerrainChunkData.quad_m_of), so what lies on them lies
## on every one. The grid is the face's under the point; a rectangle across a
## cube face's edge is not handled (the oasis is far from one). Pure. All at
## once: GroundTriangles works the same out a piece at a time.
static func ground_triangles(place: PlaceDesign, terrain: WorldTerrain, east: float, north: float,
		half: Vector2, coarser := 0) -> Array:
	var job := GroundTriangles.new(place, terrain, east, north, half, coarser)
	job.step(GroundTriangles.ALL)
	return job.triangles

## The same point with any basin dug out of it: the level of the floor there
## (the stamps' FLATTENs), which a pool's water level is measured from.
static func floor_at(place: PlaceDesign, terrain: WorldTerrain, east: float, north: float) -> Vector3:
	var d := place.local_dir(east, north, terrain.radius)
	return _in_frame(place, terrain, d * (terrain.radius + floor_height(terrain, d)))

## The place's origin, on its floor and on the world's own axes (from the
## world's centre).
static func origin_of(place: PlaceDesign, terrain: WorldTerrain) -> Vector3:
	var d := place.dir()
	return d * (terrain.radius + floor_height(terrain, d))

## The universe point of `place` on its floor, on `body`.
static func ground_point(place: PlaceDesign, body: SystemBody, terrain: WorldTerrain) -> UniversePoint:
	return body.point.plus(origin_of(place, terrain))

## Metres over the radius at `d`: the ground with every BASIN's dig put back.
static func floor_height(terrain: WorldTerrain, d: Vector3) -> float:
	var h := terrain.height_at(d)
	for s in terrain.stamps:
		if s.kind == TerrainStamp.Kind.BASIN:
			h += s.dig(s.metres_from(d, terrain.radius), d)
	return h

static func _in_frame(place: PlaceDesign, terrain: WorldTerrain, from_centre: Vector3) -> Vector3:
	return place.frame().inverse() * (from_centre - origin_of(place, terrain))
