class_name WadooSite
extends NpcSite

## Wadoo, the oasis town (docs/superpowers/specs/2026-11-16-wadoo-design.md §4, §5,
## §12), as its people know it: the place's frame, its ground, where they can walk
## (WadooPaths), the spots where each job is done, who holds which spot, who is
## talking with whom, and who is indoors out of sight.
##
## Points are site-local: the place's frame, x = east, z = -north, y up at the
## place's origin. A spot is {key, kind, at: Vector3, face: Vector3, action}.
## The paths and the spots come from the layout alone; the ground from a Callable
## (east, north) -> Vector3, as PlaceField.ground_fn gives, cached on a 1 m grid.

const SPOT_KINDS: Array[StringName] = [&"garden", &"dry", &"pump", &"glass", &"breach", &"memorial",
	&"shade", &"bank", &"wash", &"post", &"court", &"gather"]
## Where the Sunguard gather at the breach once you take up the hunt: [in from the
## breach, to the side] m, Kesh first.
const GATHER := [Vector2(2.0, 0.0), Vector2(3.2, 1.4), Vector2(3.2, -1.4), Vector2(4.3, 2.6), Vector2(4.3, -2.6)]
## How far out from what is worked a worker stands, m.
const GARDEN_OUT := 0.7
const PUMP_OUT := 1.5
const MEMORIAL_OUT := 1.0
const BANK_OUT := 1.1
const BANK_SPOTS := 12
## A sitter stands this far in front of a bench's middle line before sitting.
const SIT_OUT := 0.38
const SEAT_APART := 0.6
## The last stretch to a spot may cross the margins the paths keep (to a bench).
const LAST_STRETCH := 1.2
## Talking: partners within this, and wanting company over this, stand this apart.
const PAIR_REACH := 20.0
const PAIR_WANTS := 0.45
const PAIR_APART := 1.1
## Others counted near, m.
const NEAR := 3.0
const GROUND_CELL := 1.0
## Before an open shell's door the ground rises to its floor over this, m.
const RAMP := 1.2
## The ramp is this much wider than the door, each side, m.
const RAMP_SIDE := 0.3
## A Sunguard this near their post, m, holds it (`holds_ground`).
const HOLDS := 0.6
const GRAVITY := 9.8
## Harm and defence (§9). The Sunguard fight from this far from you, m.
const FIGHT_NEAR := 10.0
const FIGHT_FAR := 25.0
## A Wadee's eye (and staff) over their feet, and your chest under your eye, m.
const EYE := 1.5
const CHEST_UNDER_EYE := 0.45
## You aim at a Wadee when the line of your eye passes this near their chest,
## within AIM_RANGE, holding a gun.
const AIMED_NEAR := 1.2
const AIM_RANGE := 40.0
## A bolt leaves the staff this long after the shot is asked for: the throw in
## the clip (Spell_Simple_Shoot is 0.5 s), s.
const RELEASE := 0.25
## They aim where you will be this share of the bolt's flight ahead, and miss
## by up to SPREAD, rad.
const LEAD := 0.5
const SPREAD := 0.02
## What blocks a line of fire: the hull, and the ground, walls and houses.
const SIGHT_MASK := 1 | BodyProxy.LAYER
## Places to fight from: rings about you, so many round each.
const SPOT_RINGS: Array[float] = [12.0, 16.0, 20.0, 24.0]
const SPOT_AROUND := 12
## A place with something solid this near is in cover, worth this many metres
## less walking; and so many rays at most to find one with a clear line.
const COVER := 1.5
const COVER_WORTH := 6.0
const MOST_RAYS := 4

## The paths of each place's layout, built once (a grid of a few hundred thousand
## cells is not built again each time the place loads).
static var _paths_of := {}

var node: Node3D
var layout: Dictionary
var pool_radius := 0.0
var paths: WadooPaths
## The ground of a layout point (east, north) -> Vector3, site-local.
var ground_of: Callable
## Whether the ground at (east, north) has no water over its knees: Callable
## (Vector2) -> bool, from the world's terrain. Unset, every open place is dry.
var dry: Callable
## The cache is cleared past this many cells (the people only walk a town's ground).
const DRY_CELLS_MOST := 20000
var _dry_cells := {}   # Vector2i -> bool
## The world's middle, site-local: up is away from it.
var centre := Vector3(0.0, -1.0e9, 0.0)
var director: NpcDirector
## You, when you are near: they keep a little room from you too.
var avatar: Node3D
## What the village knows of you (saved by the flight scene), and who shows what
## is said: the scene's Callable (npc, person, said) -> void. Without both, no one
## talks (as in tests of walking). Once the sun pump is fitted Halla's dry
## garden is a garden again: its spots are remade as the state changes.
var state: WadooState:
	set(value):
		if state != null and state.changed.is_connected(_on_state_changed):
			state.changed.disconnect(_on_state_changed)
		state = value
		if state != null:
			state.changed.connect(_on_state_changed)
		_make_spots()
var on_talk: Callable
## What you are to them now (§7): {holding: the kind of item in your hands or "",
## hurt: whether you have lost health}, from the flight scene; unset, nothing.
var you: Callable
## Takes the item of a kind out of your hands when you give it (true if it did).
var on_give: Callable
## Who is talking with you now (a record id), or &"".
var talking: StringName = &""

var _spots := {}   # kind -> Array[Dictionary]
var _claims := {}  # spot key -> who (a record id)
var _held := {}    # who -> spot key
var _pairs := {}   # who -> {partner, at, face}
var _hidden := {}  # who -> true
var _state := {}   # who -> &"seated"
var _heights := {}  # Vector2i -> Vector3
var _near_frame := -1
var _near := {}    # Npc -> Vector2, this physics frame's
## The open shells' rooms (PlaceField's meta "rooms" on the place's node):
## [{id, room, frame, inv, half, door_x, door_half}]; null until asked.
var _rooms: Variant = null
## Whether the spots were made with the dry garden green (the pump fitted).
var _green := false
## The wall's ring, [east, north].
var _ring := PackedVector2Array()
## You as the town sees you this physics frame (you_here), and when you were
## last down (blacked out), by the director's clock.
var _you := {}
var _you_frame := -1
var _down_at := -INF
## Bolts the Sunguard have thrown, and dice for their aim (not seeded: §9).
var shots := 0
var rolls := RandomNumberGenerator.new()

func _init(p_node: Node3D, p_layout: Dictionary, p_pool_radius: float, p_ground: Callable,
		p_centre := Vector3(0.0, -1.0e9, 0.0), place_id := &"oasis") -> void:
	id = WadooCast.SITE
	node = p_node
	layout = p_layout
	pool_radius = p_pool_radius
	ground_of = p_ground
	centre = p_centre
	var key := "%s:%.2f" % [place_id, pool_radius]
	if not _paths_of.has(key):
		_paths_of[key] = WadooPaths.build(layout, pool_radius)
	paths = _paths_of[key]
	for v: Array in layout.get("wall", {}).get("ring", []):
		_ring.append(Vector2(float(v[0]), float(v[1])))
	rolls.randomize()
	_make_spots()

func frame() -> Transform3D:
	return node.global_transform if is_instance_valid(node) and node.is_inside_tree() else Transform3D.IDENTITY

func alive() -> bool:
	return is_instance_valid(node) and node.is_inside_tree()

func gravity(local: Vector3) -> Vector3:
	return frame().basis * (-up_at(local) * GRAVITY)

## Up at a site-local point: away from the world's middle.
func up_at(local: Vector3) -> Vector3:
	return (local - centre).normalized()

## The ground at [east, north] `p`, site-local: a room's floor (its dais raised)
## inside an open shell, a ramp up to it before its door, else bilinear between
## the corners of its GROUND_CELL square.
func ground(p: Vector2) -> Vector3:
	for r: Dictionary in rooms():
		var f: Transform3D = r["frame"]
		var l: Vector3 = r["inv"] * Vector3(p.x, f.origin.y, -p.y)
		var half: Vector2 = r["half"]
		if absf(l.x) <= half.x and absf(l.z) <= half.y:
			return f * Vector3(l.x, WadooRooms.raised(r["room"], Vector2(l.x, l.z)), l.z)
		if absf(l.x - float(r["door_x"])) <= float(r["door_half"]) and l.z < -half.y and l.z >= -half.y - RAMP:
			return (f * Vector3(l.x, 0.0, l.z)).lerp(_terrain(p), (-half.y - l.z) / RAMP)
	return _terrain(p)

## The id of the open shell whose walls hold [east, north] `p`, "" outside.
func room_at(p: Vector2) -> String:
	for r: Dictionary in rooms():
		var f: Transform3D = r["frame"]
		var l: Vector3 = r["inv"] * Vector3(p.x, f.origin.y, -p.y)
		var half: Vector2 = r["half"]
		if absf(l.x) <= half.x and absf(l.z) <= half.y:
			return str(r["id"])
	return ""

## The open shells' rooms, from the place's node: [{id, room, frame, inv, half
## (the shell's outer half size, x by z), door_x (its door's middle, x in its
## frame), door_half}].
func rooms() -> Array:
	if _rooms != null:
		return _rooms
	_rooms = []
	var meta: Dictionary = node.get_meta(&"rooms", {}) if is_instance_valid(node) else {}
	for shell_id: String in meta:
		var r: Dictionary = meta[shell_id]
		var f: Transform3D = r["frame"]
		var size: Vector3 = r["size"]
		var door_x := 0.0
		var door_half := BrickShell.DOOR.x * 0.5 + RAMP_SIDE
		var list: Array = paths.doors.get(shell_id, [])
		if not list.is_empty():
			var d: Vector2 = list[0]["door"]
			door_x = (f.affine_inverse() * Vector3(d.x, f.origin.y, -d.y)).x
		_rooms.append({"id": shell_id, "room": StringName(r["room"]), "frame": f, "inv": f.affine_inverse(),
			"half": Vector2(size.x, size.z) * 0.5, "door_x": door_x, "door_half": door_half})
	return _rooms

## The room of the open shell `shell_id`, or {}.
func room_of(shell_id: String) -> Dictionary:
	for r: Dictionary in rooms():
		if r["id"] == shell_id:
			return r
	return {}

func _terrain(p: Vector2) -> Vector3:
	var g := p / GROUND_CELL
	var c := Vector2i(floori(g.x), floori(g.y))
	var t := g - Vector2(c)
	var a := _corner(c)
	var b := _corner(c + Vector2i(1, 0))
	var d := _corner(c + Vector2i(0, 1))
	var e := _corner(c + Vector2i(1, 1))
	return a.lerp(b, t.x).lerp(d.lerp(e, t.x), t.y)

func _corner(c: Vector2i) -> Vector3:
	if not _heights.has(c):
		_heights[c] = ground_of.call(c.x * GROUND_CELL, c.y * GROUND_CELL)
	return _heights[c]


static func flat(local_point: Vector3) -> Vector2:
	return Vector2(local_point.x, -local_point.z)

# --- walking ------------------------------------------------------------------

## The way from `from` to `to`, [east, north]: the paths' route, and the last
## stretch to `to` itself when it lies within a margin the paths keep (a seat).
func route(from: Vector2, to: Vector2) -> PackedVector2Array:
	var r := paths.route(from, to)
	if not r.is_empty() and r[r.size() - 1].distance_to(to) > 0.01 and r[r.size() - 1].distance_to(to) < LAST_STRETCH:
		r.append(to)
	return r

## Whether the people can stand at `p` [east, north]: the paths' open ground,
## with no water over their knees (WorldTerrain.KNEE) when the site was told
## how to tell (`dry`). Cached on the ground's 1 m grid.
func open(p: Vector2) -> bool:
	if not paths.is_open(p):
		return false
	if not dry.is_valid():
		return true
	var cell := Vector2i(roundi(p.x / GROUND_CELL), roundi(p.y / GROUND_CELL))
	if not _dry_cells.has(cell):
		if _dry_cells.size() >= DRY_CELLS_MOST:
			_dry_cells.clear()
		_dry_cells[cell] = bool(dry.call(Vector2(cell.x * GROUND_CELL, cell.y * GROUND_CELL)))
	return _dry_cells[cell]

## Others near `npc`, [east, north]: the town's live people and you.
func neighbours(npc: Npc) -> PackedVector2Array:
	_refresh_near(npc)
	var out := PackedVector2Array()
	var here: Vector2 = _near.get(npc, flat(npc.local_position()))
	for other: Npc in _near:
		if other == npc:
			continue
		var p: Vector2 = _near[other]
		if p.distance_squared_to(here) < NEAR * NEAR:
			out.append(p)
	if is_instance_valid(avatar) and avatar.is_inside_tree():
		var you := flat(frame().affine_inverse() * avatar.global_position)
		if you.distance_squared_to(here) < NEAR * NEAR:
			out.append(you)
	return out

## Every live person's place, once a physics frame.
func _refresh_near(npc: Npc) -> void:
	var f := Engine.get_physics_frames()
	if f == _near_frame:
		return
	_near_frame = f
	_near.clear()
	var inverse := frame().affine_inverse()
	for other: Npc in _town(npc):
		if is_instance_valid(other) and not _hidden.has(other.record.id):
			_near[other] = flat(inverse * other.global_position)

## The live people of the town.
func _town(npc: Npc) -> Array:
	if director != null:
		return director.herd_of(npc)
	return [npc]

# --- who they are -------------------------------------------------------------

## Who `record` is (WadooCast.person), wearing what they were given once it is
## given (`wears`: Lio's armlet).
func person(record: NpcRecord) -> Dictionary:
	var n := WadooCast.index_of(record.id)
	if n < 0:
		return {}
	var p := WadooCast.person(n)
	var takes: Array = p.get("takes", [])
	if not takes.is_empty() and state != null and state.did(StringName(takes[1])):
		p = p.duplicate()
		p["wears"] = [StringName(takes[0])]
	return p

func group_seed(record: NpcRecord) -> int:
	return record.seed

## Where `record` is when it wakes at `time`: a Sunguard at their post, the queen
## before her hall, anyone else somewhere their day takes them, by seed and the
## hour, a little off it so no two wake on one spot.
func start_pose(record: NpcRecord, time: float) -> Transform3D:
	# asked only of those not live: whatever they held or were doing is over
	release(record.id)
	end_pair(record.id)
	_hidden.erase(record.id)
	_state.erase(record.id)
	var n := WadooCast.index_of(record.id)
	var who := WadooCast.person(n) if n >= 0 else {}
	var p := flat(record.home)
	var face_at: Variant = null
	var rng := RandomNumberGenerator.new()
	rng.seed = record.seed + int(time / 60.0)
	match who.get("role", &"villager"):
		&"sunguard":
			var post := post_of(str(who.get("post", "gate")))
			if state != null and state.hunt == WadooState.HUNT_ACCEPTED and not state.hostile:
				var slot := spot(&"gather", "gather:%d" % WadooCast.gather_slot(who))
				if not slot.is_empty():
					post = slot
			if post.is_empty():
				post = spot(&"post", "post:%s:0" % who.get("post", "gate"))
			if not post.is_empty():
				p = flat(post["at"])
				face_at = flat(post["face"])
		&"queen":
			var court := spot(&"court", "court:throne")
			if court.is_empty():
				court = spot(&"court", "court:queen")
			if not court.is_empty():
				p = flat(court["at"])
				face_at = flat(court["face"])
		_:
			var choices: Array = []
			var door := door_of(str(who.get("home", "")))
			if not door.is_empty():
				choices.append(flat(door["at"]))
			for kind: String in who.get("jobs", []):
				for s: Dictionary in _spots.get(StringName(kind), []):
					choices.append(flat(s["at"]))
			for s: Dictionary in _spots.get(&"bank", []):
				choices.append(flat(s["at"]))
			if not choices.is_empty():
				p = choices[rng.randi() % choices.size()]
				p = paths.nearest_open(p + Vector2(rng.randf_range(-2.5, 2.5), rng.randf_range(-2.5, 2.5)))
	var at := ground(p)
	var heading := Vector2.from_angle(rng.randf() * TAU) if face_at == null else ((face_at as Vector2) - p).normalized()
	if heading.length() < 0.5:
		heading = Vector2(0.0, 1.0)
	var up := up_at(at)
	var fwd := Vector3(heading.x, 0.0, -heading.y)
	return Transform3D(Basis.looking_at((fwd - up * fwd.dot(up)).normalized(), up), at)

## Fills in the town, who they are, and the open ground about them.
func fill(ctx: NpcContext, npc: Npc) -> void:
	ctx.extra[&"town"] = self
	ctx.extra[&"person"] = person(npc.record)
	ctx.extra[&"pair"] = pair_of(npc.record.id)
	ctx.extra[&"state"] = _state.get(npc.record.id, &"")
	ctx.extra[&"talking"] = talking != &"" and talking == npc.record.id
	ctx.extra[&"village"] = state
	if _hidden.has(npc.record.id):
		# indoors: they neither see you nor step aside for you
		ctx.extra[&"indoors"] = true
		ctx.player = null
	# where you are, whether you are on your feet within the walls, and whether
	# you aim at them (§9): the whole town knows once it has turned on you
	var you := you_here(ctx.time)
	ctx.extra[&"you"] = you
	ctx.extra[&"aimed_at"] = _aimed_at(you, ctx.position + ctx.up * EYE)
	var here := flat(ctx.position)
	# a Sunguard standing at their post holds it: they never step aside (Oru
	# stepped back from you through the queen's shut door)
	var post := str(ctx.extra[&"person"].get("post", ""))
	var held := post_of(post) if post != "" else {}
	ctx.extra[&"holds_ground"] = not held.is_empty() and here.distance_to(flat(held["at"])) < HOLDS
	# where to step aside to: open ground 2 m off, never into a building they are not in
	var room := room_at(here)
	var nearby: Array[Vector3] = []
	for k in 8:
		var p := here + Vector2.from_angle(TAU * k / 8.0) * 2.0
		if paths.is_open(p) and paths.clear_line(here, p) and room_at(p) == room:
			nearby.append(ground(p))
	ctx.extra[&"nearby"] = nearby

func died(npc: Npc) -> void:
	if talking == npc.record.id:
		talking = &""
	release(npc.record.id)
	end_pair(npc.record.id)
	_hidden.erase(npc.record.id)
	_state.erase(npc.record.id)

# --- spots --------------------------------------------------------------------

## Every spot of `kind`.
func spots(kind: StringName) -> Array:
	return _spots.get(kind, [])

## The spot of `kind` called `key`, or {}.
func spot(kind: StringName, key: String) -> Dictionary:
	for s: Dictionary in _spots.get(kind, []):
		if s["key"] == key:
			return s
	return {}

## Takes the spot called `key` for `who`, letting go of any other they held.
## False if someone else holds it.
func claim(key: String, who: StringName) -> bool:
	var holder: Variant = _claims.get(key)
	if holder != null and holder != who:
		return false
	release(who)
	_claims[key] = who
	_held[who] = key
	return true

func release(who: StringName) -> void:
	if _held.has(who):
		_claims.erase(_held[who])
		_held.erase(who)

func holder_of(key: String) -> Variant:
	return _claims.get(key)

## A free spot of `kind` for `who`, claimed: the nearest to `near`, give or take
## a few metres by `salt`, so the same person does not always pick the same. Only
## those whose key begins with `prefix`, if given ("home:home_4:": in one room).
## {} if every one is held.
func take_spot(kind: StringName, who: StringName, near: Vector3, salt: int, prefix := "") -> Dictionary:
	var best := {}
	var best_score := INF
	var list: Array = _spots.get(kind, [])
	for k in list.size():
		var s: Dictionary = list[k]
		if prefix != "" and not String(s["key"]).begins_with(prefix):
			continue
		var holder: Variant = _claims.get(s["key"])
		if holder != null and holder != who:
			continue
		var jitter := float(posmod(hash(salt + k * 7919), 1000)) / 1000.0 * 12.0
		var score := flat(s["at"]).distance_to(flat(near)) + jitter
		if score < best_score:
			best = s
			best_score = score
	if not best.is_empty():
		claim(best["key"], who)
	return best

## The spot of the post `post`, {} if none: the queen's door's is before it while
## it is shut and beside it once open (WadooState.door_open).
func post_of(post: String) -> Dictionary:
	if post == "queen_door" and state != null and not state.door_open():
		var shut := spot(&"post", "post:queen_door:shut")
		if not shut.is_empty():
			return shut
	return spot(&"post", "post:%s" % post)

## The door of the shell `home`: {at (where to stand, outside), door (its middle),
## out}, site-local; {} if it has none.
func door_of(home: String) -> Dictionary:
	var list: Array = paths.doors.get(home, [])
	if list.is_empty():
		return {}
	var d: Dictionary = list[0]
	return {"at": ground(d["at"]), "door": ground(d["door"]), "out": d["out"]}

func _on_state_changed() -> void:
	if _green != (state != null and state.did(&"pump")):
		_make_spots()

func _make_spots() -> void:
	_spots.clear()
	_green = state != null and state.did(&"pump")
	var pool_at := WadooPaths._v2(layout.get("pool", {}).get("at", [0, 0]))
	for g: Dictionary in layout.get("gardens", []):
		var c := WadooPaths._v2(g["at"])
		var size: Array = g.get("size", [4.0, 3.0])
		var half := Vector2(float(size[0]), float(size[1])) * 0.5
		var dried := bool(g.get("dried", false)) and not _green
		var kind := &"dry" if dried else &"garden"
		var sides := [Vector2(half.x + GARDEN_OUT, 0.0), Vector2(-half.x - GARDEN_OUT, 0.0),
			Vector2(0.0, half.y + GARDEN_OUT), Vector2(0.0, -half.y - GARDEN_OUT)]
		var actions := [&"kneel", &"kneel", &"kneel", &"kneel"] if dried else [&"water", &"harvest", &"plant", &"water"]
		for k in sides.size():
			_add(kind, "%s:%d" % [g["id"], k], c + sides[k], c, actions[k])
	if layout.has("pump"):
		var c := WadooPaths._v2(layout["pump"]["at"])
		var k := 0
		for dir: Vector2 in [Vector2(0, 1), Vector2(0, -1), Vector2(1, 0)]:
			_add(&"pump", "pump:%d" % k, c + dir * PUMP_OUT, c, &"interact")
			k += 1
	var works: Array = paths.doors.get("workshop", [])
	if not works.is_empty():
		var d: Dictionary = works[0]
		var out: Vector2 = d["out"]
		var side := Vector2(out.y, -out.x)
		var k := 0
		for at: Vector2 in [d["at"] + side * 1.4, d["at"] - side * 1.4, d["at"] + out * 1.2]:
			_add(&"glass", "glass:%d" % k, at, d["door"], [&"kneel", &"interact", &"kneel"][k])
			k += 1
	if paths.breach != Vector2.ZERO:
		var b := paths.breach
		var inward := (pool_at - b).normalized()
		var side := Vector2(inward.y, -inward.x)
		var k := 0
		for s: float in [-2.5, 0.0, 2.5]:
			_add(&"breach", "breach:%d" % k, b + inward * 3.0 + side * s, b + side * s, [&"lift", &"kneel", &"lift"][k])
			k += 1
		_add(&"post", "post:breach", b + inward * 5.0 + side * 3.5, b + side * 3.5, &"watch")
		_add(&"post", "post:breach_walk:0", b + inward * 2.2 + side * 4.5, b, &"watch")
		_add(&"post", "post:breach_walk:1", b + inward * 2.2 - side * 4.5, b, &"watch")
		for k2 in GATHER.size():
			var gat: Vector2 = b + inward * GATHER[k2].x + side * GATHER[k2].y
			_add(&"gather", "gather:%d" % k2, gat, gat - inward * 8.0, &"watch")
	if paths.gate != Vector2.ZERO:
		var inward := (pool_at - paths.gate).normalized()
		_add(&"post", "post:gate", paths.gate + inward * 3.0, paths.gate, &"watch")
	if layout.has("memorial"):
		var m: Dictionary = layout["memorial"]
		var c := WadooPaths._v2(m["at"])
		var r := float(m.get("radius", 2.4)) + MEMORIAL_OUT
		var stones := int(m.get("stones", 6))
		for k in stones:
			# before stone k (OasisLooks.memorial_dir), beside its lamp
			var d := OasisLooks.memorial_dir(k, stones)
			_add(&"memorial", "memorial:%d" % k, c + Vector2(d.x, -d.z) * r, c, &"kneel")
	var benches: Array = layout.get("benches", [])
	for b in benches.size():
		var bench: Dictionary = benches[b]
		var c := WadooPaths._v2(bench["at"])
		var yaw := float(bench.get("yaw", 0.0))
		var ahead := WadooPaths.local_to_place(Vector2(0.0, 1.0), yaw)
		for k in 2:
			var at := c + WadooPaths.local_to_place(Vector2((k - 0.5) * 2.0 * SEAT_APART, SIT_OUT), yaw)
			_add(&"shade", "shade:%d:%d" % [b, k], at, at + ahead * 2.0, &"sit", false)
	if pool_radius > 0.0:
		for k in BANK_SPOTS:
			var dir := Vector2.from_angle(TAU * k / BANK_SPOTS)
			var at := pool_at + dir * (pool_radius + BANK_OUT)
			if paths.is_open(at):
				_add(&"bank", "bank:%d" % k, at, pool_at, &"drink", false)
		for k in 4:
			var dir := Vector2.from_angle(TAU * k / 4.0 + 0.4)
			var at := pool_at + dir * (pool_radius + BANK_OUT)
			if paths.is_open(at):
				_add(&"wash", "wash:%d" % k, at, pool_at, &"kneel", false)
		_add(&"post", "post:pool", pool_at + Vector2(0.0, pool_radius + 2.4), pool_at, &"watch")
	var hall := door_of("house_b")
	if not hall.is_empty():
		var out: Vector2 = hall["out"]
		var side := Vector2(out.y, -out.x)
		var at := flat(hall["at"])
		_add(&"post", "post:queen_door", at + side * 1.3, at + side * 1.3 + out * 3.0, &"watch")
		_add(&"post", "post:queen_door:shut", at, at + out * 3.0, &"watch")
		var hall_room := room_of("house_b")
		if hall_room.is_empty():
			_add(&"court", "court:queen", at + out * 1.2, at + out * 6.0, &"")
		else:
			# inside: she sits on her throne and stands before it, looking down her hall
			var f: Transform3D = hall_room["frame"]
			var door := flat(hall["door"])
			var stand: Variant = WadooRooms.mark(hall_room["room"], "stand")
			var sit: Variant = WadooRooms.mark(hall_room["room"], "sit")
			if stand != null:
				_add(&"court", "court:queen", flat(f * (stand as Transform3D).origin), door, &"", false)
			if sit != null:
				_add(&"court", "court:throne", flat(f * (sit as Transform3D).origin), door, &"sit", false)
	# the rooms' own spots (Wadoo spec §10; WadooRooms.spots), keyed <kind>:<shell>:<n>:
	# a home's stools, loom and bedroll (home), its water jar (jar) and where its
	# people huddle in danger (hide); the Glassworks' kiln, bench and sand bins
	# (glass, beside the three before its door). Reached by the last stretch.
	for r: Dictionary in rooms():
		var rf: Transform3D = r["frame"]
		for s: Dictionary in WadooRooms.spots(r["room"]):
			_add(s["kind"], "%s:%s:%d" % [s["kind"], r["id"], s["n"]], flat(rf * (s["at"] as Vector3)),
				flat(rf * (s["look"] as Vector3)), s["action"], false)

## The first spot of `kind` in the room of the shell `shell`, or {} (a home's jar).
func spot_in(kind: StringName, shell: String) -> Dictionary:
	var prefix := "%s:%s:" % [kind, shell]
	for s: Dictionary in _spots.get(kind, []):
		if String(s["key"]).begins_with(prefix):
			return s
	return {}

## Whether anyone but `who` holds a spot of `kind` in the room of `shell` whose
## action is `action` (someone else sitting at a home's table).
func company_in(kind: StringName, shell: String, action: StringName, who: StringName) -> bool:
	var prefix := "%s:%s:" % [kind, shell]
	for s: Dictionary in _spots.get(kind, []):
		if s["action"] != action or not String(s["key"]).begins_with(prefix):
			continue
		var holder: Variant = _claims.get(s["key"])
		if holder != null and holder != who:
			return true
	return false

## A spot of `kind`, its point snapped to open ground unless `snap` is false (a
## seat is reached by the last stretch).
func _add(kind: StringName, key: String, at: Vector2, face: Vector2, action: StringName, snap := true) -> void:
	if snap and not paths.is_open(at):
		at = paths.nearest_open(at)
	_spots.get_or_add(kind, []).append({"key": key, "kind": kind, "at": ground(at), "face": ground(face),
		"action": action})

# --- talking ------------------------------------------------------------------

## Who `who` is talking with: {partner, at, face}, or {}.
func pair_of(who: StringName) -> Dictionary:
	var p: Dictionary = _pairs.get(who, {})
	if p.is_empty():
		return p
	if director != null and not director.live.has(p["partner"]):
		end_pair(who)
		return {}
	return p

## Finds `who` someone to talk with: the nearest live villager who wants company,
## is not talking, sitting or indoors; meets them halfway. The pair, or {}.
func ask_pair(who: StringName) -> Dictionary:
	var me := who
	if _pairs.has(me):
		return pair_of(me)
	var npc: Npc = director.live.get(who) if director != null else null
	if npc == null:
		return {}
	var here := flat(npc.local_position())
	var best: Npc = null
	var best_d := PAIR_REACH
	for other: Npc in _town(npc):
		if other == npc or not is_instance_valid(other) or other.record == null:
			continue
		var them := other.record.id
		if _pairs.has(them) or _hidden.has(them) or _state.has(them) or other.down \
				or other.species.id != &"wadee_villager":
			continue
		if other.brain == null or float(other.brain.needs.get(&"company", 0.0)) < PAIR_WANTS:
			continue
		var d := flat(other.local_position()).distance_to(here)
		if d < best_d:
			best = other
			best_d = d
	if best == null:
		return {}
	var there := flat(best.local_position())
	var mid := paths.nearest_open((here + there) * 0.5)
	var dir := (there - here).normalized() if there.distance_to(here) > 0.01 else Vector2(1, 0)
	var a := mid - dir * PAIR_APART * 0.5
	var b := mid + dir * PAIR_APART * 0.5
	if not paths.is_open(a) or not paths.is_open(b):
		dir = Vector2(dir.y, -dir.x)
		a = paths.nearest_open(mid - dir * PAIR_APART * 0.5)
		b = paths.nearest_open(mid + dir * PAIR_APART * 0.5)
	release(me)
	release(best.record.id)
	_pairs[me] = {"partner": best.record.id, "at": ground(a), "face": ground(b)}
	_pairs[best.record.id] = {"partner": me, "at": ground(b), "face": ground(a)}
	return _pairs[me]

## Ends `who`'s talk, for both.
func end_pair(who: StringName) -> void:
	var p: Dictionary = _pairs.get(who, {})
	_pairs.erase(who)
	if not p.is_empty() and _pairs.has(p["partner"]) and _pairs[p["partner"]]["partner"] == who:
		_pairs.erase(p["partner"])

# --- talking with you --------------------------------------------------------

## Whether `npc` will talk to you now: the village is wired to a panel, they are
## out of doors, and no one else is talking with you.
func can_talk(npc: Npc) -> bool:
	if state != null and state.hostile and person(npc.record).get("role", &"") == &"sunguard":
		# turned on you, the Sunguard do not talk (§9)
		return false
	return state != null and on_talk.is_valid() and not _hidden.has(npc.record.id) \
		and (talking == &"" or talking == npc.record.id)

## Their title if they have one (Queen Imsa), else their name.
func talk_name(npc: Npc) -> String:
	var p := person(npc.record)
	var title := str(p.get("title", ""))
	return title if title != "" else str(p.get("name", ""))

## Give the armlet to Lio, Ask Wenna to heal you, or Talk to them.
func talk_prompt(npc: Npc) -> String:
	var name := talk_name(npc)
	var gift := gift_of(npc)
	if not gift.is_empty():
		return "Give %s to %s" % [gift[2], name]
	if bool(person(npc.record).get("heals", false)) and bool(you_now().get("hurt", false)):
		return "Ask %s to heal you" % name
	return "Talk to %s" % name

## What `npc` would take from your hands now (WadooCast `takes`: [kind, task,
## what it is called]), or [] if you hold nothing they want or the task is done.
func gift_of(npc: Npc) -> Array:
	var takes: Array = person(npc.record).get("takes", [])
	if takes.is_empty() or state == null or state.did(StringName(takes[1])):
		return []
	return takes if str(you_now().get("holding", "")) == str(takes[0]) else []

## You as `you` says now, or {}.
func you_now() -> Dictionary:
	return you.call() if you.is_valid() else {}

## You speak to `npc`: the line their state and yours call for (WadooLines), shown
## by the scene; they stop and face you until end_talk. Holding what they want,
## you give it first, and the task it was is done.
func talk(npc: Npc, _actor: Node) -> void:
	if not can_talk(npc):
		return
	var p := person(npc.record)
	var gift := gift_of(npc)
	if not gift.is_empty() and on_give.is_valid() and bool(on_give.call(StringName(gift[0]))):
		state.do_task(StringName(gift[1]))
		# they put it on
		if npc.look != null and npc.look.has_method(&"wear"):
			npc.look.call(&"wear", StringName(gift[0]))
	var said := WadooLines.shared().pick(p, state, npc.record.id, you_now())
	if said.is_empty():
		return
	talking = npc.record.id
	end_pair(npc.record.id)
	on_talk.call(npc, p, said)

func end_talk() -> void:
	talking = &""

# --- indoors ------------------------------------------------------------------

## `who` indoors (out of sight, not solid) or out again.
func hide(who: StringName, on: bool) -> void:
	if on:
		_hidden[who] = true
	else:
		_hidden.erase(who)
	var npc: Npc = director.live.get(who) if director != null else null
	if npc == null:
		return
	if npc.look != null:
		npc.look.visible = not on
	npc.set_solid(not on)

## How `who` is placed, for what others may ask of them: &"seated", or &"" for
## nothing special.
func mark(who: StringName, state: StringName) -> void:
	if state == &"":
		_state.erase(who)
	else:
		_state[who] = state

func hidden(who: StringName) -> bool:
	return _hidden.has(who)

# --- harm and defence (§9) ----------------------------------------------------

## Whether [east, north] `p` lies within the town's wall.
func inside_walls(p: Vector2) -> bool:
	return _ring.size() >= 3 and Geometry2D.is_point_in_polygon(p, _ring)

## You as the town knows you this physics frame, {} when you are not about: {at
## (your feet), chest, vel (site-local), on_foot, down, armed (a gun in your
## hands), in_town (within the walls), up_for (s since you were last down, by
## `time`), eye and look (where your eye is and looks)}.
func you_here(time: float) -> Dictionary:
	var f := Engine.get_physics_frames()
	if f == _you_frame:
		return _you
	_you_frame = f
	_you = {}
	if not is_instance_valid(avatar) or not avatar.is_inside_tree() or not alive():
		return _you
	var now := you_now()
	var inv := frame().affine_inverse()
	var at := inv * avatar.global_position
	var down := bool(now.get("down", false))
	if down:
		_down_at = time
	var standing := avatar.global_transform.translated_local(Vector3.UP * (EYE + CHEST_UNDER_EYE))
	var eye_world: Transform3D = now.get("eye", standing)
	var eye := inv * eye_world
	var look := (inv.basis * -eye_world.basis.z).normalized()
	_you = {"at": at, "chest": eye.origin - up_at(at) * CHEST_UNDER_EYE,
		"vel": inv.basis * (now.get("velocity", Vector3.ZERO) as Vector3),
		"on_foot": bool(now.get("on_foot", false)), "down": down, "armed": bool(now.get("armed", false)),
		"in_town": inside_walls(flat(at)), "up_for": time - _down_at, "eye": eye.origin, "look": look}
	return _you

## Whether you, armed, aim at someone whose chest is at site-local `chest`.
func _aimed_at(you: Dictionary, chest: Vector3) -> bool:
	if you.is_empty() or not bool(you["armed"]):
		return false
	var to: Vector3 = chest - you["eye"]
	var along := to.dot(you["look"])
	return along > 0.0 and along < AIM_RANGE and (to - (you["look"] as Vector3) * along).length() < AIMED_NEAR

## Whether a bolt from site-local `from` reaches `to` with nothing solid between
## (the ground, a wall, a house, the hull).
func clear_line(from: Vector3, to: Vector3) -> bool:
	if not alive():
		return false
	var f := frame()
	var query := PhysicsRayQueryParameters3D.create(f * from, f * to, SIGHT_MASK)
	return node.get_world_3d().direct_space_state.intersect_ray(query).is_empty()

## Whether a Wadee standing at `at` can shoot you now: a clear line from their
## staff to your chest.
func clear_shot(at: Vector3, you: Dictionary) -> bool:
	return not you.is_empty() and clear_line(at + up_at(at) * EYE, you["chest"])

## A place for a Sunguard at `from` to fight you from (§9), site-local on the
## ground, or null: FIGHT_NEAR to FIGHT_FAR from you, open ground within the walls
## and out of doors, with a clear line to you; the nearest to them, in cover (a
## wall or house within COVER) counting COVER_WORTH metres nearer, give or take a
## few by `salt` so they do not all pick one.
func fire_spot(from: Vector3, you: Dictionary, salt: int) -> Variant:
	if you.is_empty():
		return null
	var here := flat(from)
	var them := flat(you["at"])
	var scored: Array = []
	var turn := fposmod(salt * 0.618034, 1.0)
	for r: float in SPOT_RINGS:
		for k in SPOT_AROUND:
			var p := them + Vector2.from_angle(TAU * (k + turn) / SPOT_AROUND) * r
			if not paths.is_open(p) or not inside_walls(p) or room_at(p) != "":
				continue
			var jitter := float(posmod(hash(salt * 31 + k * 7 + int(r)), 1000)) / 1000.0 * 4.0
			scored.append([p.distance_to(here) - (COVER_WORTH if _in_cover(p) else 0.0) + jitter, p])
	scored.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i in mini(scored.size(), MOST_RAYS):
		var g := ground(scored[i][1])
		if clear_shot(g, you):
			return g
	return null

## Something solid within COVER of [east, north] `p`.
func _in_cover(p: Vector2) -> bool:
	for k in 8:
		if not paths.is_open(p + Vector2.from_angle(TAU * k / 8.0) * COVER):
			return true
	return false

## A Sunguard throws a bolt of sun at you (the body asks: Npc.shoot), out of their
## staff's head after RELEASE, at where your chest will be, a little off.
func shoot(npc: Npc) -> void:
	if not npc.is_inside_tree() or you_here(director.time if director != null else 0.0).is_empty():
		return
	var record := npc.record
	npc.get_tree().create_timer(RELEASE, false, true).timeout.connect(func() -> void: _release(npc, record))

func _release(npc: Npc, record: NpcRecord) -> void:
	if not is_instance_valid(npc) or npc.record != record or npc.down or not npc.is_inside_tree() \
			or not is_instance_valid(avatar):
		return
	var you := you_here(director.time if director != null else 0.0)
	if you.is_empty():
		return
	var f := frame()
	var head: Variant = npc.look.call(&"staff_head") if npc.look != null and npc.look.has_method(&"staff_head") else null
	var from: Vector3 = head if head != null else f * (npc.local_position() + up_at(npc.local_position()) * EYE)
	var chest: Vector3 = f * (you["chest"] as Vector3)
	var lead := (f.basis * (you["vel"] as Vector3)) * (from.distance_to(chest) / SunBolt.SPEED) * LEAD
	var dir := (chest + lead - from).normalized()
	var side := dir.cross(Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT).normalized()
	dir = dir.rotated(side.rotated(dir, rolls.randf() * TAU), rolls.randf() * SPREAD)
	var bolt := SunBolt.new()
	bolt.source = npc
	bolt.outside = true
	bolt.ray_mask = SunBolt.AT_YOU_MASK
	npc.get_parent().add_child(bolt)
	bolt.launch(from, dir)
	ImpactFlash.spawn(npc.get_parent(), from, dir, ImpactFlash.Kind.MUZZLE, true)
	shots += 1

## A wound (§9): one dealt by anyone but a Wadee, which is to say by you, turns
## the town against you for good.
func wounded(_npc: Npc, hit: Hit, _taken: float) -> void:
	if state == null:
		return
	if is_instance_valid(hit.source) and hit.source is Npc:
		return
	state.turn_hostile()
