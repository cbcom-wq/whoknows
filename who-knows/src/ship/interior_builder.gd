class_name InteriorBuilder
extends Node3D

## Reads a ShipGrid and produces the walkable interior's structure: a floor
## under every walkable cell, a ceiling above it, and a wall on every face
## where a walkable cell meets solid structure or vacuum -- each a collider and
## a box built from the same numbers. What every face *is* is decided once, by
## InteriorLayout; everything attached to the surfaces is InteriorDressing's
## (docs/superpowers/specs/2026-09-23-ship-interior-redesign-design.md §4-§5).
##
## A walkable cell whose face touches a `canopy` cell keeps a collider there
## but no box: the visible canopy is the rounded nose InteriorDressing builds
## over the whole windshield (spec §6), so the avatar stops at the plane like
## a railing while the pilot looks out through the nose's windows. A pod face
## (cockpit pod spec §4) has no collider either: the pod's mouth is open, and
## the pod prop brings its own walls.
##
## The output never moves. That is the whole architecture.
##
## Never references ExteriorBuilder. Both are independent readers of the
## same ShipGrid, which is what makes the parity test honest.

## Deck and overhead slab thickness. Each slab eats half its thickness from
## the storey, so clear headroom is STOREY_HEIGHT - FLOOR_THICKNESS.
const FLOOR_THICKNESS := 0.1
const DEFAULT_GRAVITY := 9.8

## The interior is taller than the grid (docs/design/visual-style.md §3.2).
## Grid cells are 2 m cubes, and a 2 m storey left 1.9 m of headroom: the
## ceiling lights were at the player's eyebrows. The interior is its own
## space, never seen beside the hull, so its storeys can be taller than the
## cells they are built from -- 2.6 m, for 2.5 m clear. The floor stays where
## the grid puts it and only the ceiling rises, so everything at floor level
## (the pilot's seat and eye, the airlock) maps one to one onto the hull.
##
## Place interior things through floor_y() and interior_center(), never
## through ShipGrid.cell_center().y.
const STOREY_HEIGHT := 2.6

const _SLAB := Vector3(ShipGrid.CELL_SIZE, FLOOR_THICKNESS, ShipGrid.CELL_SIZE)

## The top of a walkable cell's deck slab, in interior space. Anchored to the
## grid: storey 0's floor is exactly where the hull's cabin floor is.
static func floor_y(coord: Vector3i) -> float:
	return coord.y * STOREY_HEIGHT - ShipGrid.CELL_SIZE * 0.5 + FLOOR_THICKNESS * 0.5

## How far storey `y`'s floor sits above where the hull's grid puts it: zero
## on storey 0, and STOREY_HEIGHT - CELL_SIZE more for each storey up. Anything
## that crosses between interior and hull space (the airlock's threshold, the
## windows' view) subtracts it going out and adds it coming in.
static func storey_offset(y: int) -> float:
	return y * (STOREY_HEIGHT - ShipGrid.CELL_SIZE)

## Which storey an interior-local height is on.
static func storey_at(y: float) -> int:
	return floori((y + ShipGrid.CELL_SIZE * 0.5) / STOREY_HEIGHT)

## The underside of a walkable cell's ceiling slab. The airlock's is low, at
## the top of its grid cell, so its copy on the hull can match it exactly
## (airlock spec §3.2); every other cell has the full storey.
static func ceiling_y(coord: Vector3i, zone: StringName) -> float:
	if zone == InteriorLayout.AIRLOCK_ZONE:
		return floor_y(coord) + InteriorProps.AIRLOCK_CLEAR
	return floor_y(coord) + STOREY_HEIGHT - FLOOR_THICKNESS

## The centre of a cell's storey in interior space: grid x and z, with y
## halfway between the middles of its deck and overhead slabs.
static func interior_center(coord: Vector3i) -> Vector3:
	var centre := ShipGrid.cell_center(coord)
	centre.y = floor_y(coord) - FLOOR_THICKNESS * 0.5 + STOREY_HEIGHT * 0.5
	return centre

## Names the parent under which this builder creates and owns its own
## StaticBody3D each rebuild() -- NOT a body to attach colliders to.
## This is the opposite of ExteriorBuilder.body_path, which names a
## scene-supplied RigidBody3D that colliders attach to directly. Same
## export name, deliberately different meaning between the two builders:
## a bare CollisionShape3D parented under a plain Node3D (which is what
## body_path would point at here, e.g. a Node3D "Interior" placeholder)
## never registers with the physics server, so InteriorBuilder cannot
## reuse ExteriorBuilder's shape -- it must own a StaticBody3D itself to
## carry the interior_geometry convention (collision_layer = 2,
## collision_mask = 0; see _physics_body below). If empty, the owned body
## is parented directly under this node.
@export var body_path: NodePath
## The nose shell's material: a ShaderMaterial on canopy_window.gdshader
## carrying the canopy SubViewport's ViewportTexture. Stays null in tests,
## where the nose falls back to the same shader with black windows -- never a
## hole.
@export var canopy_material: Material

var _grid: ShipGrid
var _catalog: BlockCatalog
var _layout: InteriorLayout
var _walkable: Array[Vector3i] = []
var _walls: Array[CollisionShape3D] = []
var _canopy_faces: Array[CollisionShape3D] = []
var _doorway_count := 0
var _fixtures: Array[MeshInstance3D] = []
var _gravity: Dictionary = {}   # Vector3i -> float

# Interior geometry owns one physics body per rebuild(), carrying every
# floor/ceiling/wall/canopy CollisionShape3D and MeshInstance3D, and the
# Dressing node. One body with many shapes is the normal Godot way to
# represent static level geometry, and it is what makes the
# interior_geometry collision convention (layer 2, mask 0) a single
# assignment instead of one per box.
var _physics_body: StaticBody3D

## The interior's felt gravity (hands-and-items spec §6). It persists across
## rebuilds, so MotionCoupling can hold on to it; each rebuild only replaces
## its boxes, one per walkable cell.
var felt_gravity: FeltGravity

func bind(grid: ShipGrid, catalog: BlockCatalog) -> void:
	_grid = grid
	_catalog = catalog

func rebuild() -> void:
	_clear()
	_ensure_felt_gravity()
	if _grid == null or _catalog == null:
		return
	var graph := DeckGraph.build(_grid, _catalog)
	_walkable.assign(graph.walkable_coords())
	_layout = InteriorLayout.plan(_grid, _catalog, _walkable)

	_physics_body = StaticBody3D.new()
	_physics_body.name = "InteriorGeometry"
	_physics_body.collision_layer = 2
	_physics_body.collision_mask = 0
	_body().add_child(_physics_body)

	_build_structure()
	_build_fixtures()
	InteriorDressing.build(_layout, _physics_body, canopy_material, wear_at, flicker_at)
	_compute_gravity()
	_fill_felt_gravity()

## How worn the cabin is as a whole (ship damage sections spec §5), set by the
## ship from HULL % before each rebuild: 0 as built, 1 scorched, 2 charred.
var hull_wear := 0
## Whether every ceiling light flickers: HULL under 20%.
var hull_flicker := false

## How worn the block a face looks onto is (health and damage spec §9), as
## InteriorKit.wear: a component's block (the core, the computer, the helm) by
## its own stage; any other, the hull's wear as a whole. The block is the one
## behind the face (a wall's hull, the hull under a floor), or, with none
## there, the cell's own (a deck, a fixture).
func wear_at(coord: Vector3i, normal: Vector3i) -> int:
	var inst := _looked_onto(coord, normal)
	if inst == null:
		return 0
	if not ShipDamage.degrades(inst.block_id):
		return hull_wear
	match BlockDamage.stage_of(inst, _catalog.get_def(inst.block_id)):
		BlockDamage.Stage.DAMAGED:
			return 1
		BlockDamage.Stage.WRECKED, BlockDamage.Stage.GONE:
			return 2
	return 0

## Whether the light on a face flickers: the hull is under 20% (ship damage
## sections spec §5), as the ship says in `hull_flicker`.
func flicker_at(_coord: Vector3i, _normal: Vector3i) -> bool:
	return hull_flicker

## The block a face looks onto: the one behind it, or with none there, the
## cell's own.
func _looked_onto(coord: Vector3i, normal: Vector3i) -> BlockInstance:
	if _grid == null or _catalog == null:
		return null
	var cell := coord + normal
	if normal == Vector3i.ZERO or not _grid.has_block(cell):
		cell = coord
	return _grid.get_block(cell)

## Whether anything aboard shows `coord`'s block: it is walkable, or next to
## a cell that is. A stage change anywhere else is only seen from outside.
func shows(coord: Vector3i) -> bool:
	if _walkable.has(coord):
		return true
	for n in ShipGrid.FACE_OFFSETS:
		if _walkable.has(coord + n):
			return true
	return false

## The body every interior surface and dressing collider is on (layer 2),
## rebuilt each rebuild(); null before the first.
func geometry_body() -> StaticBody3D:
	return _physics_body

## Every bridge computer the last rebuild dressed (bridge computer spec §10).
func computers() -> Array[ShipComputer]:
	var out: Array[ShipComputer] = []
	if is_instance_valid(_physics_body):
		for node in _physics_body.find_children("*", "ShipComputer", true, false):
			out.append(node as ShipComputer)
	return out

## The bridge's lights panels (ship exterior spec §7.3), for the ship to bind.
func lights_panels() -> Array[LightsPanel]:
	var out: Array[LightsPanel] = []
	if is_instance_valid(_physics_body):
		for node in _physics_body.find_children("*", "LightsPanel", true, false):
			out.append(node as LightsPanel)
	return out

## Every toilet lid the last rebuild dressed, for the ship to bind to its
## store (the dev QE refill button, ToiletLid).
func toilet_lids() -> Array[ToiletLid]:
	var out: Array[ToiletLid] = []
	if is_instance_valid(_physics_body):
		for node in _physics_body.find_children("*", "ToiletLid", true, false):
			out.append(node as ToiletLid)
	return out

func walkable_coords() -> Array:
	return _walkable.duplicate()

## What every interior face is, as decided for the last rebuild(). Null
## before the first.
func layout() -> InteriorLayout:
	return _layout

## The markers the dressing left, by name prefix ("Bunk_": one at each lower bunk's mattress top), in the
## interior's frame, in a stable order. Empty before the first rebuild.
func dressing_markers(prefix: String) -> Array[Node3D]:
	var out: Array[Node3D] = []
	var dressing := _physics_body.get_node_or_null("Dressing") if is_instance_valid(_physics_body) else null
	if dressing == null:
		return out
	for child in dressing.get_children():
		if child is Node3D and child.name.begins_with(prefix):
			out.append(child)
	return out

func wall_count() -> int:
	return _walls.size()

func canopy_face_count() -> int:
	return _canopy_faces.size()

func doorway_count() -> int:
	return _doorway_count

## How wide a way every doorway must leave straight through it: the avatar's
## capsule (0.7 m) and 5 cm either side. The Warden's bunk room left 0.55 m,
## its bunk's end standing in the opening, and the owner was stuck.
const DOORWAY_CLEAR_WIDTH := 0.8
## How far into each room, from the doorway's plane, that way must be clear.
const DOORWAY_CLEAR_DEPTH := 0.6
## The way's floor and top over the deck: over a threshold strip, under the
## lintel (InteriorProps.DOOR_HEIGHT).
const DOORWAY_CLEAR_FROM := 0.3
const DOORWAY_CLEAR_TO := 1.9

## Every doorway that leaves no way through it DOORWAY_CLEAR_WIDTH wide, as
## the last rebuild built it: a record {coord, normal, by} per collider that
## narrows it. A way is straight through the opening, DOORWAY_CLEAR_DEPTH into
## each room; it need not be centred (the starter's galley fridge takes
## 0.15 m off one side and leaves 0.85). Empty on a ship you can walk round.
## An airlock's inner hatch is left out: its leaves are meant to shut it.
## Works from the colliders' shapes, so it needs no physics frame, but the
## builder must be in the tree. A turned collider counts by its bounding box,
## which errs toward blocked.
func blocked_doorways() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _layout == null or not is_instance_valid(_physics_body) or not is_inside_tree():
		return out
	var shapes: Array[Dictionary] = []
	var to_builder := global_transform.affine_inverse()
	for node in _physics_body.find_children("*", "CollisionShape3D", true, false):
		var c := node as CollisionShape3D
		if c.shape == null or c.disabled or c.get_parent() is Area3D:
			continue   # a door's trigger is not in anyone's way
		shapes.append({"node": c, "box": to_builder * c.global_transform * c.shape.get_debug_mesh().get_aabb()})
	for face in _layout.faces():
		if face["kind"] != InteriorLayout.Kind.DOORWAY or not face["owner"] or face["hatch"]:
			continue
		var coord: Vector3i = face["coord"]
		var normal: Vector3i = face["normal"]
		var centre := interior_center(coord)
		var along := Vector3(absi(normal.z), 0, absi(normal.x))
		var across := Vector3(absi(normal.x), 0, absi(normal.z))
		var half := InteriorProps.DOOR_WIDTH * 0.5
		var size := along * InteriorProps.DOOR_WIDTH + across * DOORWAY_CLEAR_DEPTH * 2.0 \
			+ Vector3.UP * (DOORWAY_CLEAR_TO - DOORWAY_CLEAR_FROM)
		var at := Vector3(centre.x, floor_y(coord) + DOORWAY_CLEAR_FROM, centre.z) \
			+ Vector3(normal) * ShipGrid.CELL_SIZE * 0.5
		var opening := AABB(at - Vector3(size.x, 0, size.z) * 0.5, size)
		# What stands in the opening, as spans across it from -half to half.
		var mid := at.dot(along)
		var spans: Array[Vector2] = []
		var by: Array[CollisionShape3D] = []
		for s in shapes:
			var box: AABB = s["box"]
			if opening.intersects(box):
				var lo := box.position.dot(along) - mid
				spans.append(Vector2(maxf(lo, -half), minf(lo + box.size.dot(along), half)))
				by.append(s["node"])
		if spans.is_empty():
			continue
		spans.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
		var widest := 0.0
		var free_from := -half
		for span in spans:
			widest = maxf(widest, span.x - free_from)
			free_from = maxf(free_from, span.y)
		widest = maxf(widest, half - free_from)
		if widest < DOORWAY_CLEAR_WIDTH:
			for node in by:
				out.append({"coord": coord, "normal": normal, "by": node})
	return out

func fixture_count() -> int:
	return _fixtures.size()

func fixture_positions() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for f in _fixtures:
		out.append(f.position)
	return out

## Every airlock room the last rebuild dressed (airlock spec §3).
func airlock_rooms() -> Array[AirlockRoom]:
	var out: Array[AirlockRoom] = []
	if is_instance_valid(_physics_body):
		for node in _physics_body.find_children("*", "Node3D", true, false):
			if node is AirlockRoom:
				out.append(node)
	return out

## Every quantum core the last rebuild dressed (quantum energy spec §6.4).
func quantum_cores() -> Array[QuantumCore]:
	var out: Array[QuantumCore] = []
	if is_instance_valid(_physics_body):
		for node in _physics_body.find_children("*", "Node3D", true, false):
			if node is QuantumCore:
				out.append(node)
	return out

## Every quantum machine the last rebuild dressed (quantum energy spec §6.4).
func quantum_machines() -> Array[QuantumMachine]:
	var out: Array[QuantumMachine] = []
	if is_instance_valid(_physics_body):
		for node in _physics_body.find_children("*", "Node3D", true, false):
			if node is QuantumMachine:
				out.append(node)
	return out

## Every StowPoint the last rebuild() placed (hands-and-items spec §5),
## quantum bays included.
func stow_points() -> Array[StowPoint]:
	var out: Array[StowPoint] = []
	if not is_instance_valid(_physics_body):
		return out
	for node in _physics_body.find_children("*", "Node3D", true, false):
		if node is StowPoint:
			out.append(node)
	return out

func gravity_at(coord: Vector3i) -> float:
	return _gravity.get(coord, 0.0)

func _clear() -> void:
	# remove_child() then free() -- not queue_free(). remove_child() is
	# synchronous and fires NOTIFICATION_UNPARENTED immediately, which is
	# what actually deregisters a StaticBody3D (and every CollisionShape3D
	# it carries) from the physics server. queue_free() alone does not do
	# that: the node stays parented (and physics-registered) until the
	# delete queue is flushed, which never happens between two synchronous
	# rebuild() calls -- exactly what several cell_changed signals firing
	# in the same frame from the shipyard editor look like. free() then
	# deletes the body and its whole subtree (every CollisionShape3D,
	# MeshInstance3D and the Dressing under it) immediately, instead of
	# leaving them parentless-but-alive for the rest of the frame. This was a
	# Critical finding against Task 13's ExteriorBuilder for the identical
	# reason; fixed here from the start rather than round-tripped through review.
	if is_instance_valid(_physics_body):
		var parent := _physics_body.get_parent()
		if parent != null:
			parent.remove_child(_physics_body)
		_physics_body.free()
	_physics_body = null
	if felt_gravity != null:
		felt_gravity.set_cells([], Vector3.ZERO)
	_layout = null
	_walls.clear()
	_canopy_faces.clear()
	_doorway_count = 0
	_fixtures.clear()
	_walkable.clear()
	_gravity.clear()

func _body() -> Node:
	return get_node(body_path) if not body_path.is_empty() else self

func _build_structure() -> void:
	for face in _layout.faces():
		var coord: Vector3i = face["coord"]
		var normal: Vector3i = face["normal"]
		# Walls sit half a cell out; slabs sit half a storey up or down.
		var at := interior_center(coord) + Vector3(normal) * Vector3(
			ShipGrid.CELL_SIZE * 0.5, STOREY_HEIGHT * 0.5, ShipGrid.CELL_SIZE * 0.5)
		var wear := wear_at(coord, normal)
		match face["kind"]:
			InteriorLayout.Kind.FLOOR:
				_add_box(_physics_body, _SLAB, at,
					InteriorMaterials.flat(InteriorKit.worn(_floor_colour(face["zone"]), wear)))
			InteriorLayout.Kind.CEILING:
				at.y = ceiling_y(coord, face["zone"]) + FLOOR_THICKNESS * 0.5
				_add_box(_physics_body, _SLAB, at,
					InteriorMaterials.flat(InteriorKit.worn(InteriorPalette.CEILING, wear)))
			InteriorLayout.Kind.WALL:
				if not face["owner"]:
					continue   # the cell on the other side builds this partition
				if face["variant"] == InteriorLayout.WallVariant.HATCH:
					_add_opening(at, normal, InteriorProps.HATCH_HEIGHT)   # the airlock's outer hatch
				elif face["porthole"]:
					_walls.append(_add_collider(_physics_body, _wall_size(normal), at))
					_add_porthole_wall(at, normal, wear)
				else:
					_walls.append(_add_box(_physics_body, _wall_size(normal), at,
						InteriorMaterials.flat(InteriorKit.worn(InteriorPalette.WALL, wear))))
			InteriorLayout.Kind.DOORWAY:
				if face["owner"]:
					_add_doorway(at, normal,
						InteriorProps.HATCH_HEIGHT if face["hatch"] else InteriorProps.DOOR_HEIGHT)
			InteriorLayout.Kind.CANOPY:
				if not face["pod"]:
					_canopy_faces.append(_add_collider(_physics_body, _wall_size(normal), at))

static func _floor_colour(zone: StringName) -> Color:
	if InteriorPalette.ROOM_FLOOR.has(zone):
		return InteriorPalette.ROOM_FLOOR[zone]
	return InteriorPalette.FLOOR_BRIDGE if zone == InteriorLayout.ZONE_BRIDGE else InteriorPalette.FLOOR

static func _wall_size(normal: Vector3i) -> Vector3:
	return Vector3(
		FLOOR_THICKNESS if normal.x != 0 else ShipGrid.CELL_SIZE,
		STOREY_HEIGHT,
		FLOOR_THICKNESS if normal.z != 0 else ShipGrid.CELL_SIZE
	)

## A porthole wall's picture: four boxes round a square opening, centred where
## InteriorProps.porthole puts its frame. Only the picture has a hole -- the
## collider beside it is a whole wall, so a porthole is glass, never a way out.
func _add_porthole_wall(at: Vector3, normal: Vector3i, wear := 0) -> void:
	var material := InteriorMaterials.flat(InteriorKit.worn(InteriorPalette.WALL, wear))
	var along := Vector3(absi(normal.z), 0, absi(normal.x))
	var thick := Vector3(absi(normal.x), 0, absi(normal.z)) * FLOOR_THICKNESS
	var s := InteriorProps.PORTHOLE_OPENING
	var side_w := ShipGrid.CELL_SIZE * 0.5 - s
	var v_half := STOREY_HEIGHT * 0.5
	# The hole's centre, measured from the wall box's centre.
	var hole_y := InteriorProps.PORTHOLE_HEIGHT - (STOREY_HEIGHT - FLOOR_THICKNESS) * 0.5
	for side in [-1.0, 1.0]:
		_add_visual(_physics_body, thick + along * side_w + Vector3.UP * STOREY_HEIGHT,
			at + along * side * (s + side_w * 0.5), material)
	var below := hole_y - s + v_half
	_add_visual(_physics_body, thick + along * 2.0 * s + Vector3.UP * below,
		at + Vector3.UP * (below * 0.5 - v_half), material)
	var above := v_half - (hole_y + s)
	_add_visual(_physics_body, thick + along * 2.0 * s + Vector3.UP * above,
		at + Vector3.UP * (v_half - above * 0.5), material)

## A doorway: two jambs and a lintel, each a collider and a box, round an
## opening InteriorProps.DOOR_WIDTH wide and `height` high -- DOOR_HEIGHT, or
## HATCH_HEIGHT for an airlock's inner hatch. The opening itself never has a
## collider here: a SlidingDoor's leaves are only a picture, and an
## AirlockHatch brings its own.
func _add_doorway(at: Vector3, normal: Vector3i, height: float) -> void:
	_add_opening(at, normal, height)
	_doorway_count += 1

## Two jambs and a lintel round an opening DOOR_WIDTH wide and `height` high:
## a doorway's, or the airlock's outer hatch's.
func _add_opening(at: Vector3, normal: Vector3i, height: float) -> void:
	var along := Vector3(absi(normal.z), 0, absi(normal.x))
	var thick := Vector3(absi(normal.x), 0, absi(normal.z)) * FLOOR_THICKNESS
	var material := InteriorMaterials.flat(InteriorPalette.WALL)
	var jamb := (ShipGrid.CELL_SIZE - InteriorProps.DOOR_WIDTH) * 0.5
	for side in [-1.0, 1.0]:
		_walls.append(_add_box(_physics_body, thick + along * jamb + Vector3.UP * STOREY_HEIGHT,
			at + along * side * (InteriorProps.DOOR_WIDTH + jamb) * 0.5, material))
	# The wall box runs slab-middle to slab-middle; the opening starts on the deck.
	var lintel := STOREY_HEIGHT - FLOOR_THICKNESS * 0.5 - height
	_walls.append(_add_box(_physics_body, thick + along * InteriorProps.DOOR_WIDTH + Vector3.UP * lintel,
		at + Vector3.UP * (STOREY_HEIGHT - lintel) * 0.5, material))

## Draws every MOUNT block that has a mesh: seats, consoles, ladders -- the
## fixtures a player sees and walks up to. Without this the pilot seat is an
## invisible collider with an interact prompt and nothing to look at. Fixtures
## the dressing draws as props (InteriorDressing.draws_fixture) are left to it.
func _build_fixtures() -> void:
	for coord in _grid.coords():
		var inst := _grid.get_block(coord)
		var def := _catalog.get_def(inst.block_id)
		if def == null or def.mesh == null:
			continue
		if def.occupancy != BlockDefinition.Occupancy.MOUNT or InteriorDressing.draws_fixture(inst.block_id):
			continue
		var fixture := MeshInstance3D.new()
		fixture.mesh = def.mesh
		# Fixture meshes are modelled on a 2 m cell with the deck 0.95 m below
		# their origin; keep that deck on the (taller) storey's floor.
		var origin := ShipGrid.cell_center(coord)
		origin.y = floor_y(coord) + (ShipGrid.CELL_SIZE - FLOOR_THICKNESS) * 0.5
		fixture.transform = Transform3D(BlockOrientation.basis_for(inst.orientation), origin)
		fixture.layers = 2   # interior render layer, same as the walls
		_physics_body.add_child(fixture)
		_fixtures.append(fixture)

## A collider and a box from the same size and position. Never compute the two
## independently -- what you see must be exactly what you collide with. A
## porthole wall is the one deliberate exception, and it calls the halves itself.
func _add_box(parent: Node, size: Vector3, at: Vector3, material: Material) -> CollisionShape3D:
	var collider := _add_collider(parent, size, at)
	_add_visual(parent, size, at, material)
	return collider

func _add_collider(parent: Node, size: Vector3, at: Vector3) -> CollisionShape3D:
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = at
	parent.add_child(collider)
	return collider

func _add_visual(parent: Node, size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = mesh
	mesh_instance.position = at
	mesh_instance.layers = 2   # interior render layer; lights cull to it separately
	mesh_instance.material_override = material
	parent.add_child(mesh_instance)
	return mesh_instance

func _compute_gravity() -> void:
	var plates: Array = []
	for coord in _grid.coords():
		var def := _catalog.get_def(_grid.get_block(coord).block_id)
		if def != null and def.grav_radius > 0.0:
			plates.append({"center": ShipGrid.cell_center(coord), "radius": def.grav_radius})

	for coord in _walkable:
		var center := ShipGrid.cell_center(coord)
		var g := 0.0
		for plate in plates:
			if center.distance_to(plate["center"]) <= plate["radius"]:
				g = DEFAULT_GRAVITY
				break
		_gravity[coord] = g

func _ensure_felt_gravity() -> void:
	if felt_gravity != null:
		return
	felt_gravity = FeltGravity.new()
	felt_gravity.name = "FeltGravity"
	add_child(felt_gravity)
	felt_gravity.set_felt(Vector3.DOWN * DEFAULT_GRAVITY)

func _fill_felt_gravity() -> void:
	var centres: Array[Vector3] = []
	for coord in _walkable:
		centres.append(interior_center(coord))
	felt_gravity.set_cells(centres, Vector3(ShipGrid.CELL_SIZE, STOREY_HEIGHT, ShipGrid.CELL_SIZE))
