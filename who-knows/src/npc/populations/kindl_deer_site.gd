class_name KindlDeerSite
extends NpcSite

## One herd's ground on Kindl (docs/superpowers/specs/2026-12-13-kindl-wildlife-design.md §4): a
## tangent frame at the herd's cell (x east, y up, z south, as a place's), the moon's ground in it
## (PlaceField.ground_fn, cached on a 1 m grid and bilinear between), where a deer may stand (not on
## ground steeper than STEEPEST, not in water over its knees), and what its deer are told: the herd's
## middle, a spot to wander to, a way to run. The frame rides on a marker node in group
## Universe.EXTERIOR_SPACE, so the floating origin moves it and nothing here ever holds an engine
## position. The body drops its venison here when a deer dies (`drop`, set by the flight scene).

const GROUND_CELL := 1.0
const GRAVITY := 1.6
## Ground steeper than this (radians) is no place for a deer to stand.
const STEEPEST := 0.62
## The grid of "may a deer stand here" answers is cleared past this many cells.
const OPEN_CELLS_MOST := 20000
## How many venison a deer leaves: a doe's, a stag's.
const VENISON := {&"deer_doe": 2, &"deer_stag": 3}
## Fear fades this fast, per second.
const CALMING := 0.03

var node: Node3D
var design: PlaceDesign
var terrain: WorldTerrain
## (east, north) -> Vector3, site-local: PlaceField.ground_fn.
var ground_of: Callable
## The world's middle, site-local: up is away from it.
var centre := Vector3(0.0, -1.0e9, 0.0)
var director: NpcDirector
## (kind: StringName, at: Vector3 engine, up: Vector3, count: int) -> void: lays the items.
var drop: Callable
var herd_key := ""

var _heights := {}  # Vector2i -> Vector3
var _open := {}     # Vector2i -> bool
var _near_frame := -1
var _near := {}     # Npc -> Vector2

func _init(p_node: Node3D, p_design: PlaceDesign, p_terrain: WorldTerrain, p_id: StringName) -> void:
	id = p_id
	node = p_node
	design = p_design
	terrain = p_terrain
	ground_of = PlaceField.ground_fn(design, terrain)
	centre = design.frame().inverse() * -PlaceField.origin_of(design, terrain)

func frame() -> Transform3D:
	return node.global_transform if is_instance_valid(node) and node.is_inside_tree() else Transform3D.IDENTITY

func alive() -> bool:
	return is_instance_valid(node) and node.is_inside_tree()

func gravity(local: Vector3) -> Vector3:
	return frame().basis * (-up_at(local) * GRAVITY)

## Up at a site-local point: away from the world's middle.
func up_at(local: Vector3) -> Vector3:
	return (local - centre).normalized()

static func flat(local_point: Vector3) -> Vector2:
	return Vector2(local_point.x, -local_point.z)

## The ground at [east, north] `p`, site-local: bilinear between the corners of its GROUND_CELL square.
func ground(p: Vector2) -> Vector3:
	var g := p / GROUND_CELL
	var c := Vector2i(floori(g.x), floori(g.y))
	var t := g - Vector2(c)
	var a := _corner(c)
	var b := _corner(c + Vector2i(1, 0))
	var d := _corner(c + Vector2i(0, 1))
	var e := _corner(c + Vector2i(1, 1))
	return a.lerp(b, t.x).lerp(d.lerp(e, t.x), t.y)

## The ground at the corner (east, north) of the grid, site-local, standing exactly over (east, north):
## PlaceField.ground_fn gives the true point of the curved ground, whose east and north differ from the
## ones asked by the world's height over its radius (up to 5% on Kindl's high ground, 300 m of a 7 km
## world), so a walker standing on it would drift outward by that share a step. It asks again, a little
## nearer in, until the point stands over the spot (three rounds, well under 1 cm).
func _corner(c: Vector2i) -> Vector3:
	if not _heights.has(c):
		var want := Vector2(c.x, c.y) * GROUND_CELL
		var ask := want
		var g: Vector3 = Vector3.ZERO
		for k in 3:
			g = ground_of.call(ask.x, ask.y)
			ask += want - flat(g)
		_heights[c] = Vector3(want.x, g.y, -want.y)
	return _heights[c]

## The way from `from` to `to`: straight (deer walk the open ground between trees; the herd's spots
## are chosen where they may stand).
func route(from: Vector2, to: Vector2) -> PackedVector2Array:
	return PackedVector2Array([from, to])

## Whether a deer may stand at `p` [east, north]: not steep, no water over its knees. Cached on the
## ground's 4 m grid.
func open(p: Vector2) -> bool:
	var cell := Vector2i(roundi(p.x / 4.0), roundi(p.y / 4.0))
	if not _open.has(cell):
		if _open.size() >= OPEN_CELLS_MOST:
			_open.clear()
		var at := Vector2(cell.x * 4.0, cell.y * 4.0)
		var dir := design.frame() * (ground(at) - centre).normalized()
		_open[cell] = terrain.slope_at(dir) <= STEEPEST and terrain.dry_enough(dir)
	return _open[cell]

## The nearest of the straight lines from `from` out to `dist` at `want` and the turns either side of
## it (the fan), whose far end is open ground and whose middle is too: the way a deer runs. `from`
## when none is.
func flee_spot(from: Vector3, away: Vector3, dist: float) -> Vector3:
	var here := flat(from)
	var dir2 := Vector2(away.x, -away.z)
	if dir2.length() < 0.01:
		dir2 = Vector2(0.0, 1.0)
	dir2 = dir2.normalized()
	for turn in [0.0, 0.4, -0.4, 0.8, -0.8, 1.2, -1.2, 1.7, -1.7]:
		var way := dir2.rotated(turn)
		for scale in [1.0, 0.6, 0.35]:
			var end: Vector2 = here + way * dist * scale
			if open(end) and open(here + way * dist * scale * 0.5):
				return ground(end)
	return from

## A spot 6-18 m from `near` to wander to, open ground, or `near` when there is none. `salt` picks it.
func wander_spot(near: Vector3, salt: int) -> Vector3:
	var here := flat(near)
	var rng := RandomNumberGenerator.new()
	rng.seed = salt
	for k in 8:
		var p := here + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(6.0, 18.0)
		if open(p):
			return ground(p)
	return near

## Others near `npc`, [east, north]: the herd's live deer within a few metres.
func neighbours(npc: Npc) -> PackedVector2Array:
	_refresh_near(npc)
	var out := PackedVector2Array()
	var here: Vector2 = _near.get(npc, flat(npc.local_position()))
	for other: Npc in _near:
		if other == npc:
			continue
		var p: Vector2 = _near[other]
		if p.distance_squared_to(here) < 9.0:
			out.append(p)
	return out

func _refresh_near(npc: Npc) -> void:
	var f := Engine.get_physics_frames()
	if f == _near_frame:
		return
	_near_frame = f
	_near.clear()
	var inverse := frame().affine_inverse()
	for other: Npc in _herd(npc):
		if is_instance_valid(other):
			_near[other] = flat(inverse * other.global_position)

func _herd(npc: Npc) -> Array:
	if director != null:
		return director.herd_of(npc)
	return [npc]

## Who `record` is, for DeerLook: its model is its sex, its seed its coat.
func person(record: NpcRecord) -> Dictionary:
	return {"model": "stag" if record.species == KindlHerds.STAG else "doe", "seed": record.seed}

func group_seed(record: NpcRecord) -> int:
	return hash(String(record.site))

## Where `record` wakes: at its home, on the ground, facing a way of its own.
func start_pose(record: NpcRecord, time: float) -> Transform3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = record.seed + int(time / 120.0)
	var p := flat(record.home)
	if not open(p):
		p = flat(wander_spot(ground(p), record.seed))
	var at := ground(p)
	var heading := Vector2.from_angle(rng.randf() * TAU)
	var up := up_at(at)
	var fwd := Vector3(heading.x, 0.0, -heading.y)
	return Transform3D(Basis.looking_at((fwd - up * fwd.dot(up)).normalized(), up), at)

## What the herd's deer ask of the place: where its mates are, where to wander and run, whether a
## spot is open; and their fear fades.
func fill(ctx: NpcContext, npc: Npc) -> void:
	ctx.extra[&"wander_spot"] = wander_spot
	ctx.extra[&"flee_spot"] = flee_spot
	ctx.extra[&"open"] = open
	# the brain hands its needs to the context only in its own think, after this fill: easing needs them now
	if npc.brain != null:
		ctx.needs = npc.brain.needs
	ctx.ease(&"fear", CALMING)
	ctx.mates.clear()
	var inverse := frame().affine_inverse()
	for other: Npc in _herd(npc):
		if is_instance_valid(other) and other != npc and not other.is_dead():
			ctx.mates.append(inverse * other.global_position)

## A deer dies: its venison lies where it fell (the body is dead by now).
func died(npc: Npc) -> void:
	if not drop.is_valid():
		return
	var count: int = VENISON.get(npc.species.id, 2)
	var up := npc.global_basis.y.normalized()
	drop.call(&"venison", npc.global_position, up, count)
