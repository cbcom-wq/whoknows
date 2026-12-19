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
## A scare frightens everyone this near it, m, for this long after the last, s.
const ALARM_RADIUS := 40.0
const ALARM_FOR := 30.0
## Turned against you, they hide while you are this near the market tree, m.
const TOWN_RADIUS := 90.0
## The inn's floor's top over its room's frame (the model's floor_floor), and how far in from the walls.
const INN_FLOOR := 0.2
const INN_WALL := 0.1
## Where the refuge's people stand: a grid this fine, m, kept this far from furniture and walls, and the
## doorway's mark this deep inside the door and this far outside it.
const SPOT_GRID := 0.75
const SPOT_CLEAR := 0.5
const DOOR_IN := 0.9
const DOOR_OUT := 1.6
## A person caught outside sees a stalker this near, m, and runs for the inn; once they have they stay afraid this long, s.
## A stalker runs at 5.7 m/s and they at 2.7, so one seen at this range catches whoever is more than about this far
## from the door (the market's ring is 6 to 25 m from it).
const FEAR_SIGHT := 15.0
const AFRAID_FOR := 10.0

var node: Node3D
var layout: Dictionary
var ground_of: Callable
## The world's middle, site-local: up is away from it.
var centre := Vector3(0.0, -1.0e9, 0.0)
var director: NpcDirector
var avatar: Node3D

## True while the village is under attack (dark, barricaded). They hide in the inn only while the siege is on
## (`sheltering`): until then they are out in the streets (the owner, 2026-12-18).
var attack := false
## What the village has against you (KerzentalState), and what a death costs you (a Callable: you black out
## and wake, as when you die); set by the source.
var state: KerzentalState
var reset: Callable
## The siege's run (KrampusState): who is caught outside, and where the stalkers are now, as engine positions
## (a Callable `-> Array`, the scene's).
var run: KrampusState
var threats: Callable
## Shows what they say (the scene's panel): Callable(npc, person, said); and what of you the lines read.
var on_talk: Callable
var you: Callable
## Takes the item of a kind out of your hands, true if you held one (the scene's _give_held).
var on_give: Callable
## Who is talking with you now (a record id), &"" none.
var talking: StringName = &""
## Those you have hurt, who die for you.
var _hurt_by_you := {}
## A scare (a villager wounded, anything that frightens): where, and until when (the director's clock).
var alarm_at := Vector2.ZERO
var alarm_until := -INF

var _heights := {}  # Vector2i -> Vector3
var _afraid_until := {}  # record id -> director time
var _streets: Array = []
var _inn := {}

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
	if not _inn.is_empty():
		var l: Vector3 = _inn["inv"] * Vector3(p.x, (_inn["frame"] as Transform3D).origin.y, -p.y)
		var half: Vector2 = _inn["half"]
		if absf(l.x) <= half.x - INN_WALL and absf(l.z) <= half.y - INN_WALL:
			return (_inn["frame"] as Transform3D) * Vector3(l.x, INN_FLOOR, l.z)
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

## The inn, where they shelter, once the town has built its room: {frame, inv, half (the room's half
## size, x by z), door_in and door_out (just inside and outside the doorway, [east, north]), boxes
## (the furniture's, in the room's x, z, grown), spots (where a person stands, [east, north])}; {} before.
func inn() -> Dictionary:
	if not _inn.is_empty():
		return _inn
	var room := node.get_node_or_null("Rooms/Room_inn") as Node3D if is_instance_valid(node) else null
	if room == null:
		return {}
	var f := room.transform
	var inner := KerzentalRooms.inner(&"inn")
	var half := Vector2(inner.x, inner.z)
	var door := KerzentalRooms.door(&"inn")
	var boxes: Array[Rect2] = []
	for c: Node in room.find_children("col_*", "Node3D", true, false):
		var n := c as Node3D
		var s := n.transform.basis.get_scale()
		boxes.append(Rect2(n.transform.origin.x - s.x, n.transform.origin.z - s.z, s.x * 2.0, s.z * 2.0))
	var inn := {"frame": f, "inv": f.affine_inverse(), "half": half, "boxes": boxes,
		"door_in": _flat_of(f, Vector2(door.x, door.z + DOOR_IN)), "door_out": _flat_of(f, Vector2(door.x, door.z - DOOR_OUT))}
	var spots: Array[Vector2] = []
	var from := Vector2(door.x, door.z + DOOR_IN)
	var x := -half.x + SPOT_CLEAR
	while x <= half.x - SPOT_CLEAR:
		var z := -half.y + SPOT_CLEAR + 1.0
		while z <= half.y - SPOT_CLEAR:
			var at := Vector2(x, z)
			if _clear_room(boxes, at, SPOT_CLEAR) and _clear_line(boxes, from, at):
				spots.append(_flat_of(f, at))
			z += SPOT_GRID
		x += SPOT_GRID
	inn["spots"] = spots
	_inn = inn
	return _inn

static func _flat_of(f: Transform3D, room_xz: Vector2) -> Vector2:
	return flat(f * Vector3(room_xz.x, INN_FLOOR, room_xz.y))

static func _clear_room(boxes: Array[Rect2], at: Vector2, margin: float) -> bool:
	for b in boxes:
		if b.grow(margin).has_point(at):
			return false
	return true

## Whether the line from `a` to `b` (room x, z) keeps clear of the furniture.
static func _clear_line(boxes: Array[Rect2], a: Vector2, b: Vector2) -> bool:
	var steps := ceili(a.distance_to(b) / 0.2)
	for i in steps + 1:
		if not _clear_room(boxes, a.lerp(b, float(i) / maxf(steps, 1)), 0.3):
			return false
	return true

## Whether [east, north] `p` is inside the inn's walls.
func in_inn(p: Vector2) -> bool:
	var inn := inn()
	if inn.is_empty():
		return false
	var l: Vector3 = inn["inv"] * Vector3(p.x, (inn["frame"] as Transform3D).origin.y, -p.y)
	var half: Vector2 = inn["half"]
	return absf(l.x) <= half.x and absf(l.z) <= half.y

## How far in from the doorway's wall [east, north] `p` stands, m (negative: outside it); for the way in and out.
func inn_depth(p: Vector2) -> float:
	var inn := inn()
	var l: Vector3 = inn["inv"] * Vector3(p.x, (inn["frame"] as Transform3D).origin.y, -p.y)
	return l.z + (inn["half"] as Vector2).y

## Where person `n` stands in the inn, [east, north]; their own, wrapped when the room has fewer.
func inn_spot(n: int) -> Vector2:
	var spots: Array = inn()["spots"]
	return spots[(n * 7) % spots.size()] if not spots.is_empty() else inn()["door_in"]

## The live people of the town as bodies.
func people() -> Array[Npc]:
	var out: Array[Npc] = []
	if director == null:
		return out
	for n: Variant in director.live_npcs():
		var npc := n as Npc
		if npc != null and npc.site == self:
			out.append(npc)
	return out

## Whether everyone the siege has not caught outside is in the inn: while the village is under attack and the siege
## is on. Before the siege, dark as the village is, its people are out in the streets.
func sheltering() -> bool:
	return attack and run != null and run.active()

## Whether the siege has `id` caught outside now.
func is_outside(id: StringName) -> bool:
	return run != null and run.is_out(id)

## The people the siege has caught outside, who are awake and alive.
func outsiders() -> Array[Npc]:
	var out: Array[Npc] = []
	if run == null or not run.active():
		return out
	for p in people():
		if not p.is_dead() and run.is_out(p.record.id):
			out.append(p)
	return out

## Where the stalkers press the town: just outside the inn's door, as an engine position; Vector3.INF before the inn is built.
func door_point() -> Vector3:
	var inn := inn()
	if inn.is_empty():
		return Vector3.INF
	return frame() * ground(inn["door_out"] as Vector2)

## Whether a stalker is within FEAR_SIGHT of `p` [east, north].
func stalker_near(p: Vector2) -> bool:
	if not threats.is_valid():
		return false
	var inverse := frame().affine_inverse()
	for at: Vector3 in threats.call():
		if flat(inverse * at).distance_to(p) <= FEAR_SIGHT:
			return true
	return false

## A scare at `at` [east, north], now.
func scare(at: Vector2) -> void:
	alarm_at = at
	alarm_until = _now() + ALARM_FOR

## Whether `p` is frightened at `time`.
func frightened(p: Vector2, time: float) -> bool:
	return time < alarm_until and p.distance_to(alarm_at) < ALARM_RADIUS

func _now() -> float:
	return director.time if director != null else 0.0

## A villager was hurt: they are all frightened, wherever it was. A wound from anyone but another Npc is
## yours: it counts against you (the third turns the village on you), and if it kills, you pay for it.
func wounded(npc: Npc, hit: Hit, _taken: float) -> void:
	scare(flat(npc.local_position()))
	if hit != null and is_instance_valid(hit.source) and hit.source is Npc:
		return
	_hurt_by_you[npc.record.id] = true
	if state != null:
		state.annoy()

## A villager died: a key one is a lost village, and anyone you hurt is on your head. Either way you
## black out and wake, as if you had died yourself (Q4, Q5); children cannot be killed (their species' health).
func died(npc: Npc) -> void:
	if run != null:
		run.fall(npc.record.id)
	var n := KerzentalCast.index_of(npc.record.id)
	var key: bool = n >= 0 and (KerzentalCast.PEOPLE[n] as Dictionary).get("role", &"") == &"key"
	if (key or _hurt_by_you.has(npc.record.id)) and reset.is_valid():
		reset.call()
	_hurt_by_you.erase(npc.record.id)

## Whether `npc` will talk to you now: the village is wired to a panel and no one else is talking with you.
func can_talk(npc: Npc) -> bool:
	return state != null and on_talk.is_valid() and not npc.down and (talking == &"" or talking == npc.record.id)

## Their title if they have one (Bürgermeisterin Hagn), else their name.
func talk_name(npc: Npc) -> String:
	var p := person(npc.record)
	var title := str(p.get("title", ""))
	return title if title != "" else str(p.get("name", ""))

## What `npc` would take from your hands now (their `takes`, which you hold), or &"".
func gift_of(npc: Npc) -> StringName:
	var held := StringName(str(you_now().get("holding", "")))
	if held == KerzentalState.BELL and (state == null or not state.can_return_bell()):
		return &""
	return held if held != &"" and (person(npc.record).get("takes", []) as Array).has(held) else &""

## What you are, as the scene says now: what you hold, and so on.
func you_now() -> Dictionary:
	return you.call() if you.is_valid() else {}

## Give the venison to Sepp, or Talk to them.
func talk_prompt(npc: Npc) -> String:
	var gift := gift_of(npc)
	if gift != &"":
		return "Give the %s to %s" % [gift, talk_name(npc)]
	return "Talk to %s" % talk_name(npc)

## You speak to `npc`: the line their state and yours call for (KerzentalLines), shown by the scene; they stop
## and face you until end_talk. Holding what they take, you give it first: the village forgives you, or thinks the
## better of you, and they say thanks.
func talk(npc: Npc, _actor: Node) -> void:
	if not can_talk(npc):
		return
	var p := person(npc.record)
	var facts := you_now()
	var gift := gift_of(npc)
	if gift != &"" and on_give.is_valid() and bool(on_give.call(gift)):
		facts = facts.duplicate()
		facts["gave"] = String(gift)
		facts["was_hostile"] = state.hostile
		if gift == KerzentalState.BELL:
			state.return_bell()
		else:
			state.offer(gift)
	var said := KerzentalLines.shared().pick(p, state, npc.record.id, facts)
	if said.is_empty():
		return
	talking = npc.record.id
	on_talk.call(npc, p, said)

func end_talk() -> void:
	talking = &""

## Whether you are within the village (near its tree).
func you_in_town() -> bool:
	if not is_instance_valid(avatar) or not avatar.is_inside_tree():
		return false
	return flat(frame().affine_inverse() * avatar.global_position).distance_to(KerzentalCast.TREE) < TOWN_RADIUS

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
		if sheltering() and not inn().is_empty() and not is_outside(record.id):
			var door_at: Vector2 = inn()["door_out"]
			p = inn_spot(n)
			heading = (door_at - p).normalized()
		elif who.has("ring"):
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
	ctx.extra[&"index"] = KerzentalCast.index_of(npc.record.id)
	ctx.extra[&"talking"] = talking != &"" and talking == npc.record.id
	var here := flat(ctx.position)
	var out := is_outside(npc.record.id)
	if out:
		# caught outside: they carry on with their evening until they see a stalker, then run, and stay afraid a while
		if in_inn(here):
			run.reach(npc.record.id)
			out = false
		elif stalker_near(here):
			_afraid_until[npc.record.id] = ctx.time + AFRAID_FOR
	ctx.extra[&"attack"] = sheltering() and not out
	ctx.extra[&"frightened"] = frightened(here, ctx.time) or (state != null and state.hostile and you_in_town()) \
		or (out and ctx.time < float(_afraid_until.get(npc.record.id, -INF)))
