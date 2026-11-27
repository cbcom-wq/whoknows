class_name StrayField
extends Node3D

## Every stray: an item adrift outside that no seed accounts for
## (docs/superpowers/specs/2026-09-26-saving-design.md §7). Salvage in its
## cloud is not one -- SalvageField and its ledger account for it.
##
## Nothing makes strays yet: hands are suspended on a spacewalk and only
## salvage is ever outside. Whatever first puts an item outside -- carrying or
## throwing things out of the airlock -- calls adopt(item), and whatever
## brings one back aboard or swallows it calls let_go(item).
##
## The floating origin (CLAUDE.md): the field sits under Outside at the
## identity and is never moved. Each live stray is a member of
## Universe.EXTERIOR_SPACE of its own, directly under the field, and leaves the
## group before it goes. A stray further than SalvageField.FREE_BEYOND from
## you is unloaded -- its node freed, its last place kept -- and it stands
## still until you come back within SalvageField.LOAD_WITHIN, as the rocks do.

var universe: Universe
var catalog: ItemCatalog
var ledger := StrayLedger.new()

## What pulls (desert world spec §5.5), set by the flight scene; null where
## nothing does. On a world a live stray falls, and once it comes to rest on
## the ground it is frozen where it lies: world ground has colliders only near
## ships and you, and strays stay live up to 3 km off, so one left awake would
## fall through. Only on the ground: one resting on a landed hull or its ramp
## stays live, so it falls when the ship lifts off -- the hull is an anchor, so
## the ground under it stays solid meanwhile (final review I3). One found under
## the ground -- fallen where it had no collider -- is put on it and frozen
## (M5).
var gravity: WorldGravity

## A stray slower than this, for REST_TIME, is at rest.
const REST_SPEED := 0.1
const REST_TIME := 0.5
## How far under a resting stray's underside a ray looks for what holds it up,
## m, and what it can lie on: hulls and ramps (1), the ground, items and rocks.
## It is frozen only if the first thing there is the ground.
const REST_REACH := 0.3
const UNDER_MASK := 1 | BodyProxy.LAYER | Item.LAYER | AsteroidBody.LAYER
## A stray loaded on a world with its underside no more than this over the
## ground, m, is lying on it: put on it and frozen. Higher, it loads live and
## falls to whatever is under it.
const ON_GROUND := 0.25

var _live := {}   # int id -> Item
var _hooks := {}  # int id -> the Callable its item's `consumed` calls
var _calm := {}   # int id -> seconds spent under REST_SPEED

func setup(p_universe: Universe, p_catalog: ItemCatalog) -> void:
	universe = p_universe
	catalog = p_catalog

## Takes `item`, already outside and in space (Item.set_space), as a stray:
## under this field, in the shift group, remembered. Returns its id.
func adopt(item: Item) -> int:
	var at := item.global_transform
	if item.get_parent() != null:
		item.get_parent().remove_child(item)
	add_child(item, true)
	item.global_transform = at
	item.add_to_group(Universe.EXTERIOR_SPACE)
	var id := ledger.add(item.definition.id, item.variety(), universe.to_universe(at.origin), at.basis,
		item.linear_velocity, item.angular_velocity, _use_of(item))
	_track(id, item)
	return id

## Lets `item` stop being a stray -- carried back aboard -- out of the shift
## group and the ledger, left in the tree for the caller to move.
func let_go(item: Item) -> void:
	for id: int in _live.keys():
		if _live[id] == item:
			_untrack(id)
			ledger.remove(id)
			item.remove_from_group(Universe.EXTERIOR_SPACE)
			return

## The live stray with id `id`, or null while it is unloaded or gone.
func live(id: int) -> Item:
	var item: Variant = _live.get(id)
	return item if is_instance_valid(item) else null

func count() -> int:
	return ledger.entries.size()

## How many strays of `kind` lie within `radius` of the engine point `at`,
## those unloaded as well as those live: the ledger knows where each is, once
## the live ones have copied in where they have got to. A creature that caps
## what it hoards asks this (rock creatures spec §5.4, §6.4).
func count_of(kind: StringName, at: Vector3, radius: float) -> int:
	sync()
	var here := universe.to_universe(at)
	var n := 0
	for id: int in ledger.entries:
		var e: Dictionary = ledger.entries[id]
		if e["kind"] == kind and (e["at"] as UniversePoint).minus(here).length() <= radius:
			n += 1
	return n

func _physics_process(delta: float) -> void:
	pull(delta)
	tick(delta)

## Pulls each live, loose stray that is on a world, and freezes those that
## have come to rest on the ground; one under the ground is put on it and
## frozen. A frozen stray feels nothing; one in hand or let go of is no longer
## ours (let_go forgets it).
func pull(delta: float) -> void:
	if gravity == null:
		return
	for id: int in _live.keys():
		var item: Variant = _live[id]
		if not is_instance_valid(item) or item.freeze or item.state != Item.State.LOOSE:
			_calm.erase(id)
			continue
		var p: Vector3 = item.global_position
		if not gravity.on_world_at(p):
			_calm.erase(id)
			continue
		var up := gravity.up_at(p)
		var altitude := gravity.ground_altitude_at(p)   # items lie on the ground, under any water (Task 23)
		if not up.is_zero_approx() and altitude < -WorldSurface.FLOOR_SLACK:
			# Under the analytic ground; under the ground the collision has
			# too? At a lip that lies metres lower, and a stray resting on it
			# is on the ground (final review I1). Worked out only here, so a
			# falling stray costs what it did.
			altitude = gravity.solid_altitude_at(p)
			if altitude < -WorldSurface.FLOOR_SLACK:
				_onto_ground(item, up, altitude)
				_calm.erase(id)
				continue
		item.apply_central_force(gravity.at(p) * item.mass)
		item.apply_central_force(gravity.drag_at(p, item.linear_velocity) * item.mass)
		if item.linear_velocity.length() < REST_SPEED:
			_calm[id] = float(_calm.get(id, 0.0)) + delta
			if _calm[id] >= REST_TIME and _on_the_ground(item, up):
				_freeze(item)
				_calm.erase(id)
		else:
			_calm[id] = 0.0

## Whether what holds `item` up, under it along -`up`, is the ground: a ray
## from its middle to REST_REACH under its underside, whose first hit is on
## the terrain layer. A hull, a ramp or another stray first: no.
static func _on_the_ground(item: Item, up: Vector3) -> bool:
	if up.is_zero_approx() or not item.is_inside_tree():
		return false
	var p := item.global_position
	var reach := extent_along(item, up) + REST_REACH
	var query := PhysicsRayQueryParameters3D.create(p, p - up * reach, UNDER_MASK, [item.get_rid()])
	var hit := item.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return false
	var body := hit["collider"] as CollisionObject3D
	return body != null and (body.collision_layer & BodyProxy.LAYER) != 0

## How far `item`'s box reaches from its middle along `up` (a unit vector), m.
static func extent_along(item: Item, up: Vector3) -> float:
	var b := item.global_basis.orthonormalized()
	var h := item.definition.size * 0.5
	return absf(b.x.dot(up)) * h.x + absf(b.y.dot(up)) * h.y + absf(b.z.dot(up)) * h.z

## Puts `item`, its middle `altitude` over the ground along `up`, lying on
## that ground, frozen: the ground the collision has
## (WorldGravity.solid_altitude_at's), so at a lip it lies on the triangles,
## not in mid-air over them.
static func _onto_ground(item: Item, up: Vector3, altitude: float) -> void:
	item.global_position += up * (extent_along(item, up) - altitude)
	_freeze(item)

static func _freeze(item: Item) -> void:
	item.linear_velocity = Vector3.ZERO
	item.angular_velocity = Vector3.ZERO
	item.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	item.freeze = true

## Forgets strays you have been far from for long enough, and loads and
## unloads the rest as you come and go. Called every physics tick; tests
## call it directly.
func tick(delta: float) -> void:
	if universe == null or not is_instance_valid(universe.focus):
		return
	sync()
	var focus := universe.to_universe(universe.focus.global_position)
	for id in ledger.tick(delta, focus):
		_unload(id)
	for id: int in ledger.entries:
		var far := (ledger.entries[id]["at"] as UniversePoint).minus(focus).length()
		if not _live.has(id) and far <= SalvageField.LOAD_WITHIN:
			_load(id)
		elif _live.has(id) and far > SalvageField.FREE_BEYOND:
			_unload(id)

## Copies where each live stray is, and how it moves, into the ledger.
func sync() -> void:
	for id: int in _live.keys():
		var item: Variant = _live[id]
		if not is_instance_valid(item) or not ledger.has(id):
			_untrack(id)
			ledger.remove(id)
			continue
		var e: Dictionary = ledger.entries[id]
		e["at"] = universe.to_universe(item.global_position)
		e["turn"] = item.global_basis.orthonormalized()
		e["v"] = item.linear_velocity
		e["w"] = item.angular_velocity
		e["use"] = _use_of(item)
		e["frozen"] = item.freeze and item.state == Item.State.LOOSE

func to_dict() -> Dictionary:
	sync()
	return ledger.to_dict()

## Replaces every stray with the saved ones; those near you load at once.
func from_dict(d: Dictionary) -> void:
	for id: int in _live.keys():
		_unload(id)
	ledger.from_dict(d)
	tick(0.0)

func _load(id: int) -> void:
	var e: Dictionary = ledger.entries[id]
	var item := Item.from_dict({"kind": String(e["kind"]), "variety": e["variety"], "use": e["use"]}, catalog)
	if item == null:
		ledger.remove(id)
		return
	item.set_space(true)
	item.can_sleep = false
	item.transform = Transform3D(e["turn"], universe.to_engine(e["at"]))
	item.linear_velocity = e["v"]
	item.angular_velocity = e["w"]
	add_child(item, true)
	item.add_to_group(Universe.EXTERIOR_SPACE)
	if e["frozen"]:
		# It lay frozen where it came to rest: on the ground, or on a boulder,
		# which far from every anchor has no collider to stop it falling into
		# the stone (final review M3). It lies there again.
		_freeze(item)
	else:
		_settle_loaded(item)
	_track(id, item)

## A stray loaded on a world, not saved frozen (final review I3, T9a): lying
## on the ground, or under it, it is put on it and frozen; higher -- saved
## mid-fall, or resting on a hull or ramp -- it loads live and falls to
## whatever is under it now, as pull() lets it, and is frozen only once it
## rests on the ground.
func _settle_loaded(item: Item) -> void:
	if gravity == null or not gravity.on_world_at(item.global_position):
		return
	var up := gravity.up_at(item.global_position)
	if up.is_zero_approx():
		return
	# The ground the collision has: at a lip, metres under the analytic one
	# (final review I1).
	var altitude := gravity.solid_altitude_at(item.global_position)
	if altitude <= extent_along(item, up) + ON_GROUND:
		_onto_ground(item, up, altitude)

## Frees a live stray, out of the group first. Its entry stays unless the
## ledger has already forgotten it.
func _unload(id: int) -> void:
	var item: Variant = _live.get(id)
	_untrack(id)
	if not is_instance_valid(item):
		return
	item.remove_from_group(Universe.EXTERIOR_SPACE)
	if item.get_parent() != null:
		item.get_parent().remove_child(item)
	item.free()

func _track(id: int, item: Item) -> void:
	_live[id] = item
	_hooks[id] = _on_consumed.bind(id)
	item.consumed.connect(_hooks[id])

func _untrack(id: int) -> void:
	var item: Variant = _live.get(id)
	var hook: Variant = _hooks.get(id)
	if is_instance_valid(item) and hook != null and item.consumed.is_connected(hook):
		item.consumed.disconnect(hook)
	_live.erase(id)
	_hooks.erase(id)
	_calm.erase(id)

func _on_consumed(id: int) -> void:
	var item: Variant = _live.get(id)
	_untrack(id)
	ledger.remove(id)
	if is_instance_valid(item):
		item.remove_from_group(Universe.EXTERIOR_SPACE)

static func _use_of(item: Item) -> Dictionary:
	return item.use_node.save() if item.use_node != null else {}
