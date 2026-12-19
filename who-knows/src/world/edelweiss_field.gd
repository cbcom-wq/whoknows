class_name EdelweissField
extends Node3D

## Kindl's edelweiss, made real near you (docs/superpowers/specs/2026-12-13-kindl-wildlife-design.md §6):
## the patches of EdelweissPlan within REACH of the avatar stand as frozen items, each patch on a marker
## node in Universe.EXTERIOR_SPACE carrying its own tangent frame (so the floating origin moves it and no
## engine position is held), and are freed again beyond KEEP. A flower you take (the flight scene calls
## `take` from the hands' `taken`) is picked: it grows again REGROW s later, wherever you are (the clock
## is the game's, so a patch you left comes back when you return, and "something to keep doing").
## Picked flowers are saved as the part "edelweiss" (`to_dict`): the time each has left to grow, so the
## regrow clock does not run while the game is closed.

const PLACE := &"kerzental"
const KIND := &"edelweiss"
## Patches this near you stand, and are freed beyond KEEP, m.
const REACH := 220.0
const KEEP := 360.0
## How long a picked flower takes to grow again, s of game time.
const REGROW := 600.0
## How often the field looks to what should stand, s.
const REVIEW_EVERY := 0.5
## How near the surface you must be for the field to matter, m over the ground.
const NEAR_GROUND := 600.0

var places: PlaceField
var avatar: Node3D
var _body: SystemBody
var _terrain: WorldTerrain
var _patches := {}  # Vector2i -> Dictionary (the patch, or {})
var _standing := {} # Vector2i -> {node, items: {flower id: Item}, dir: Vector3 (from the body's centre, unit)}
var _picked := {}   # flower id -> the clock when it was picked, s
var _clock := 0.0
var _since := REVIEW_EVERY
var _item_of := {}  # Item -> [cell, flower id]

func setup(p_places: PlaceField, p_avatar: Node3D) -> void:
	places = p_places
	avatar = p_avatar

## Edelweiss standing now, for tests and probes.
func standing() -> int:
	var n := 0
	for s: Dictionary in _standing.values():
		n += (s["items"] as Dictionary).size()
	return n

## What the field sees, for a probe that finds nothing standing.
func debug_line() -> String:
	var ready := _world_ready()
	var viewer := _viewer() if places != null and places.universe != null else null
	var off := -1.0
	if ready and viewer != null:
		off = places.universe.to_universe(viewer.global_position).minus(_body.point).length()
	return "ready=%s viewer=%s offset=%.0f radius=%.0f cells=%d standing_cells=%d catalog=%s def=%s" % [ready, viewer, off,
		_terrain.radius if _terrain != null else -1.0, _patches.size(), _standing.size(), places.catalog != null if places != null else false,
		places.catalog.get_def(KIND) != null if places != null and places.catalog != null else false]

func picked_count() -> int:
	return _picked.size()

## The picked flowers as plain data: flower id -> seconds left before it grows again.
func to_dict() -> Dictionary:
	var out := {}
	for id: String in _picked.keys():
		var left := REGROW - (_clock - float(_picked[id]))
		if left > 0.0:
			out[id] = left
	return out

## Hands back what to_dict wrote. Anything odd is dropped; a flower with no time left is back already.
func from_dict(d: Dictionary) -> void:
	_picked.clear()
	for id: Variant in d.keys():
		var left: Variant = d[id]
		if (left is float or left is int) and float(left) > 0.0:
			_picked[String(id)] = _clock - (REGROW - minf(float(left), REGROW))

func _physics_process(delta: float) -> void:
	_clock += delta
	_since += delta
	if _since < REVIEW_EVERY:
		return
	_since = 0.0
	review()

## A flower the hands took (the scene's `taken` hook calls this for every item): ours, it is picked.
func take(item: Item) -> void:
	if not _item_of.has(item):
		return
	var at: Array = _item_of[item]
	_item_of.erase(item)
	_picked[at[1]] = _clock
	if _standing.has(at[0]):
		(_standing[at[0]]["items"] as Dictionary).erase(at[1])

## What is picked is back: the flowers whose REGROW has passed are forgotten.
func _regrown() -> void:
	for id: String in _picked.keys():
		if _clock - float(_picked[id]) >= REGROW:
			_picked.erase(id)

## Stands the patches within REACH of the avatar, frees those past KEEP, and grows back what is due.
func review() -> void:
	if not _world_ready():
		return
	var viewer := _viewer()
	if viewer == null:
		return
	_regrown()
	var offset := places.universe.to_universe(viewer.global_position).minus(_body.point)
	if offset.length() > _terrain.radius + NEAR_GROUND:
		_free_beyond(Vector3.ZERO, 0.0)
		return
	var dir := offset.normalized()
	for cell in KindlHerds.cells_near(dir, REACH, _terrain.radius, EdelweissPlan.CELL):
		var patch := _patch(cell)
		if patch.is_empty():
			continue
		var there := SystemDesign.dir_of(float(patch["lat"]), float(patch["lon"]))
		if _along(dir, there) > REACH:
			continue
		if not _standing.has(cell):
			_stand(cell, patch, there)
		_fill(cell, patch)
	_free_beyond(dir, KEEP)

## Whoever the world is centred on: the universe's focus (the ship's hull while aboard, the avatar on foot).
## The avatar's own position is inside the ship's interior while aboard, which is not in the world.
func _viewer() -> Node3D:
	if places.universe.focus != null and is_instance_valid(places.universe.focus) and places.universe.focus.is_inside_tree():
		return places.universe.focus
	if avatar != null and is_instance_valid(avatar):
		return avatar
	return null

func _ready_check() -> bool:
	return places != null and places.universe != null and places.system != null and places.whereabouts != null

func _world_ready() -> bool:
	if _terrain != null and _body != null:
		return true
	if not _ready_check():
		return false
	var design := places.design(PLACE)
	if design == null:
		return false
	_body = places.system.body(design.body_id)
	if _body == null:
		return false
	_terrain = places.whereabouts.terrain_of(_body)
	return _terrain != null and _terrain.archetype == WorldRecipe.Archetype.SNOW

func _patch(cell: Vector2i) -> Dictionary:
	if not _patches.has(cell):
		_patches[cell] = EdelweissPlan.patch(_terrain, cell.x, cell.y)
	return _patches[cell]

func _stand(cell: Vector2i, patch: Dictionary, there: Vector3) -> void:
	var design := PlaceDesign.new()
	design.id = StringName("edel_%s" % patch["key"])
	design.body_id = _body.id
	design.lat = float(patch["lat"])
	design.lon = float(patch["lon"])
	var marker := Node3D.new()
	marker.name = "Edelweiss_%s" % patch["key"]
	add_child(marker)
	marker.global_transform = Transform3D(design.frame(),
		places.universe.to_engine(PlaceField.ground_point(design, _body, _terrain)))
	marker.add_to_group(Universe.EXTERIOR_SPACE)
	_standing[cell] = {"node": marker, "items": {}, "dir": there, "ground": PlaceField.ground_fn(design, _terrain)}

## Lays the flowers of the patch not picked and not standing.
func _fill(cell: Vector2i, patch: Dictionary) -> void:
	var s: Dictionary = _standing[cell]
	var def := places.catalog.get_def(KIND) if places.catalog != null else null
	if def == null:
		return
	var flowers: Array = patch["flowers"]
	for n in flowers.size():
		var id := EdelweissPlan.flower_id(str(patch["key"]), n)
		if (s["items"] as Dictionary).has(id) or _picked.has(id):
			continue
		var at: Vector2 = flowers[n]
		var foot: Vector3 = (s["ground"] as Callable).call(at.x, at.y)
		var item := Item.new()
		item.setup(def, float(hash(id) % 100) / 100.0)
		item.set_space(true)
		item.can_sleep = false
		item.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
		item.freeze = true
		item.transform = Transform3D(Basis(Vector3.UP, float(hash(id) % 628) / 100.0), foot + Vector3(0.0, def.size.y * 0.5, 0.0))
		(s["node"] as Node3D).add_child(item)
		(s["items"] as Dictionary)[id] = item
		_item_of[item] = [cell, id]

## Metres along the ground between two directions from the body's centre (height is not counted: a summit
## 400 m up is as far as the valley under it).
func _along(a: Vector3, b: Vector3) -> float:
	return acos(clampf(a.dot(b), -1.0, 1.0)) * _terrain.radius

func _free_beyond(dir: Vector3, keep: float) -> void:
	for cell: Vector2i in _standing.keys():
		var s: Dictionary = _standing[cell]
		if keep > 0.0 and _along(dir, s["dir"] as Vector3) <= keep:
			continue
		for id: String in (s["items"] as Dictionary):
			var item: Item = s["items"][id]
			_item_of.erase(item)
		var node: Node3D = s["node"]
		_standing.erase(cell)
		if is_instance_valid(node):
			node.remove_from_group(Universe.EXTERIOR_SPACE)
			node.queue_free()
