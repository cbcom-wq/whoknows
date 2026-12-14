class_name KerzentalSite
extends NpcSite

## The village as a site for its people (docs/superpowers/specs/2026-12-13-kerzental-people-design.md
## §11): its frame is the place's node, it is alive while the node is, and its ground is the terrain
## with the cobbles' lift put back, so a person stands on the stones, never in them (the first motion
## spike's feet sank 9 cm into them). The base walks straight lines between the points the cast
## gives, which keep to the square; a walking graph of the streets is later work.

const GRAVITY := 9.8
## The ground's grid, m, as the Wadoo's.
const GROUND_CELL := 1.0
## How far a person keeps from another, and the room the walkers ask of others, m.
const NEAR := 3.0

var node: Node3D
var layout: Dictionary
var ground_of: Callable
## The world's middle, site-local: up is away from it.
var centre := Vector3(0.0, -1.0e9, 0.0)
var director: NpcDirector
var avatar: Node3D

var _heights := {}  # Vector2i -> Vector3
var _streets: Array = []

func _init(p_node: Node3D, p_layout: Dictionary, p_ground: Callable, p_centre: Vector3) -> void:
	id = KerzentalCast.SITE
	node = p_node
	layout = p_layout
	ground_of = p_ground
	centre = p_centre
	_streets = layout.get("streets", [])

func frame() -> Transform3D:
	return node.global_transform if is_instance_valid(node) and node.is_inside_tree() else Transform3D.IDENTITY

func alive() -> bool:
	return is_instance_valid(node) and node.is_inside_tree()

func gravity(local: Vector3) -> Vector3:
	return frame().basis * (-up_at(local) * GRAVITY)

func up_at(local: Vector3) -> Vector3:
	return (local - centre).normalized()

## The ground at [east, north] `p`, site-local: its height bilinear between the corners of its GROUND_CELL
## square, over the cobbles where a street lies (KerzentalBuild._streets).
func ground(p: Vector2) -> Vector3:
	var g := p / GROUND_CELL
	var c := Vector2i(floori(g.x), floori(g.y))
	var t := g - Vector2(c)
	var a := _corner(c)
	var b := _corner(c + Vector2i(1, 0))
	var d := _corner(c + Vector2i(0, 1))
	var e := _corner(c + Vector2i(1, 1))
	var at := a.lerp(b, t.x).lerp(d.lerp(e, t.x), t.y)
	# Only the height is the ground's: the ground's own east and north run (1 + its height / the world's
	# radius) too long (0.2% at Kerzental's 15 m on Kindl's 7 km), so a walker placed on it would be carried
	# off by the difference each step (the first run's walkers left the village at 18 m/s).
	return Vector3(p.x, at.y + _lift(p), -p.y)

func _corner(c: Vector2i) -> Vector3:
	if not _heights.has(c):
		_heights[c] = ground_of.call(c.x * GROUND_CELL, c.y * GROUND_CELL)
	return _heights[c]

## How far the cobbles over `p` lie over the ground: the highest street's, 0 off the streets.
func _lift(p: Vector2) -> float:
	var lift := 0.0
	for si in _streets.size():
		var s: Array = _streets[si]
		var a := Vector2(float(s[0]), float(s[1]))
		var b := Vector2(float(s[2]), float(s[3]))
		var on := Geometry2D.get_closest_point_to_segment(p, a, b)
		if on.distance_to(p) <= float(s[4]) * 0.5:
			lift = maxf(lift, KerzentalBuild.STREET_LIFT + si * KerzentalBuild.STREET_STEP)
	return lift

## The way from `from` to `to`, [east, north]: straight.
func route(from: Vector2, to: Vector2) -> PackedVector2Array:
	return PackedVector2Array([from, to])

## Whether the people can stand at `p`: anywhere, in the base.
func open(_p: Vector2) -> bool:
	return true

## Others near `npc`, [east, north]: the live people of the town, and you.
func neighbours(npc: Npc) -> PackedVector2Array:
	var out := PackedVector2Array()
	var inverse := frame().affine_inverse()
	var here := flat(npc.local_position())
	var town: Array = director.herd_of(npc) if director != null else []
	for other: Npc in town:
		if other == npc or not is_instance_valid(other):
			continue
		var p := flat(inverse * other.global_position)
		if p.distance_squared_to(here) < NEAR * NEAR:
			out.append(p)
	if is_instance_valid(avatar) and avatar.is_inside_tree():
		var you := flat(inverse * avatar.global_position)
		if you.distance_squared_to(here) < NEAR * NEAR:
			out.append(you)
	return out

static func flat(local_point: Vector3) -> Vector2:
	return Vector2(local_point.x, -local_point.z)

## Who `record` is (KerzentalCast.person), or {}.
func person(record: NpcRecord) -> Dictionary:
	var n := KerzentalCast.index_of(record.id)
	return KerzentalCast.person(n) if n >= 0 else {}

func group_seed(record: NpcRecord) -> int:
	return record.seed

## Where `record` wakes: where its entry puts it, facing as it would stand.
func start_pose(record: NpcRecord, _time: float) -> Transform3D:
	var n := KerzentalCast.index_of(record.id)
	var p := KerzentalCast.start_of(n) if n >= 0 else flat(record.home)
	var heading := Vector2(0.0, 1.0)
	if n >= 0:
		var who := KerzentalCast.PEOPLE[n] as Dictionary
		if who.has("ring"):
			var way := float((who["ring"] as Array)[2])
			var radial := (p - KerzentalCast.TREE).normalized()
			heading = Vector2(radial.y, -radial.x) * way
		elif KerzentalCast.facing(who) != Vector2.ZERO:
			heading = KerzentalCast.facing(who)
	var at := ground(p)
	var up := up_at(at)
	var fwd := Vector3(heading.x, 0.0, -heading.y)
	return Transform3D(Basis.looking_at((fwd - up * fwd.dot(up)).normalized(), up), at)

## Fills in the town and who they are.
func fill(ctx: NpcContext, npc: Npc) -> void:
	ctx.extra[&"town"] = self
	ctx.extra[&"person"] = person(npc.record)
