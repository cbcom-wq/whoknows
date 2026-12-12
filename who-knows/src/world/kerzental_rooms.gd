class_name KerzentalRooms
extends RefCounted

## Kerzental's four walk-in rooms (Kerzental plan, Task 12;
## docs/superpowers/specs/2026-12-11-kindl-village-design.md §6.5): a room model made in Blender
## (tools/blender/kerzental_rooms.py, assets/kindl/<room>.glb) set in its open building's frame,
## painted from KerzentalPalette by its materials' names, lit by its warm lamps, solid where its
## empties say. As WadooRooms does Wadoo's, with the same empties: lamp_<n> a lamp's light, col_<name>
## a solid box (its scale the half size) walked round, floor_<name> one you stand on (the floor
## itself, the chancel, the stair's steps). Four rooms: the church (its nave and porch), the inn (the
## refuge), the Rathaus (the council room, the radio set, the stair up to the mast) and the home (a
## family's living room with its own small tree).
##
## A room's frame is the middle of its floor, y up, the door's wall toward -z; `frame` gives it from
## the building's own (the front's foot centre). The model lines the inside of the hollow building
## (floor, ceiling, walls, a dado, the doorway's frame, a lit pane inside each window: the town's
## own glass is one-sided, seen from outside), so a room is a lit box of its own.
##
## The state: sets in the model, `restored_<n>` and `attack_<n>` (empties holding meshes, lamps and
## solids). `apply` shows the ones for the state and hides the others, solids included, so a flip
## never reloads a room. The inn is the refuge and stays lit; the church, the home and the
## Rathaus each keep a lamp or two under attack.
##
## The light: the lamps shine on the room's own layer only (ROOM_LAYER), so none of it spills out
## through the thin walls onto the snow; a room's meshes are on that layer and the world's.

const SCENES := {&"church": "res://assets/kindl/church.glb", &"inn": "res://assets/kindl/inn.glb",
	&"rathaus": "res://assets/kindl/rathaus.glb", &"home": "res://assets/kindl/home.glb"}
## The rooms, in the order the town builds them.
const ROOMS: Array[StringName] = [&"church", &"inn", &"rathaus", &"home"]
const ROOT_NAME := "Room_%s"
## A lamp's light: warm, near, no shadow (the building's walls keep the daylight out).
const LAMP_ENERGY := 0.8
const LAMP_RANGE := 5.5
const LAMP_ATTENUATION := 1.4
## The church's nave is tall: its lamps reach further.
const ROOM_RANGE := {&"church": 7.5}
## Lamps this far off fade out (a town's rooms are not seen from the other end of it).
const FADE_BEGIN := 40.0
const FADE_LENGTH := 10.0
## The render layer only a room's meshes and lamps share (the lamps do not light the street).
const ROOM_LAYER := 1024
## A room's real lamps shine only while the camera is within WAKE_RANGE of the room's walls (the
## town's own 12 lights are the spec's budget); far rooms keep their glowing fittings, no light.
## At most MAX_LAMPS per room in either state (test_kerzental_rooms.gd).
const WAKE_RANGE := 20.0
const MAX_LAMPS := 4
const WAKE_EVERY := 0.25
## Half the room's length and width (the walls' distance from its middle, a little over).
const HALF := {&"church": Vector2(5.5, 16.5), &"inn": Vector2(5.8, 5.2), &"rathaus": Vector2(5.1, 5.4),
	&"home": Vector2(3.8, 5.1)}
## The depth of the floor's top over the foot of the building (kerzental_rooms.py FLOOR).
const FLOOR := 0.2
## A room set this much higher over its building's foot: the church stands on a ground that rolls 0.15 m
## along its length (the flat under it keeps the village's slight tilt), and its floor stays over all of it.
const LIFT := {&"church": 0.06}
## Roughness by material; gold and copper are metal, iron barely.
const ROUGH := {"gold": 0.4, "copper": 0.5, "iron": 0.75, "wood": 0.8, "timber": 0.8, "stone": 0.85, "cobble": 0.9,
	"tile": 0.35, "window": 0.3, "lamp": 0.3}
const ROUGH_CLOTH := 0.9
const METAL := {"gold": 0.6, "copper": 0.45, "iron": 0.15}
## Every material name the models use (kerzental_rooms.py PREVIEW): the test checks each has its colour.
const KNOWN: Array[String] = ["plaster", "white", "wood", "timber", "stone", "cobble", "tile", "gold", "copper", "iron",
	"dark", "red", "green", "garland", "fir", "ochre", "salmon", "sage", "sky", "window", "lamp", "ember",
	"bulb0", "bulb1", "bulb2", "bulb3", "bulb4", "bulb5", "bulb6"]
## The materials that glow, and how brightly (energy multipliers; bulbs near 1.5 hold their colour under ACES).
const GLOWS := {"window": 1.1, "lamp": 1.5, "ember": 1.8, "bulb0": 1.5, "bulb1": 1.5, "bulb2": 1.5, "bulb3": 1.5,
	"bulb4": 1.5, "bulb5": 1.5, "bulb6": 1.5}
const RESTORED := "restored_"
const ATTACK := "attack_"

static var _materials := {}

## The room frame from the frame `f` of its building (TownLandmarks / TownHouse: the front's foot
## centre, the front toward -z). `depth` is the building's depth (the home's; the others know theirs).
static func frame(room: StringName, f: Transform3D, depth := 0.0) -> Transform3D:
	var back := depth
	match room:
		&"church":
			back = TownLandmarks.CHURCH_FRONT * 2.0
		&"inn":
			back = TownLandmarks.INN.z
		&"rathaus":
			back = TownLandmarks.RATHAUS.z
	return f * Transform3D(Basis.IDENTITY, Vector3(0, LIFT.get(room, 0.0), back * 0.5))

## Builds `room` under `holder` at the room frame `f` (holder-local), in the state `attack`: the
## model, its lamps (OmniLight3D), its solid boxes (BodyProxy.LAYER). The room's root node.
static func put(room: StringName, holder: Node3D, f: Transform3D, attack: bool) -> Node3D:
	var scene := load(SCENES[room]) as PackedScene
	var node := scene.instantiate() as Node3D
	node.name = ROOT_NAME % room
	holder.add_child(node)
	node.transform = f
	var body := StaticBody3D.new()
	body.name = "Solid"
	body.collision_layer = BodyProxy.LAYER
	body.collision_mask = 0
	node.add_child(body)
	var reach := float(ROOM_RANGE.get(room, LAMP_RANGE))
	for child: Node in node.find_children("*", "Node3D", true, false):
		var n := child as Node3D
		if n.name.begins_with("col_") or n.name.begins_with("floor_"):
			var c := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = n.transform.basis.get_scale() * 2.0
			c.name = "Shape_%s" % n.name
			c.shape = box
			c.transform = Transform3D(Basis.IDENTITY, n.transform.origin)
			var group := set_of(n, node)
			if group != null:
				c.set_meta(&"set", group.name)
			body.add_child(c)
		elif n.name.begins_with("lamp_"):
			var light := OmniLight3D.new()
			light.name = "Light_%s" % n.name
			light.light_color = KerzentalPalette.LAMP_GLOW
			light.light_energy = LAMP_ENERGY
			light.omni_range = reach
			light.omni_attenuation = LAMP_ATTENUATION
			light.shadow_enabled = false
			light.light_cull_mask = ROOM_LAYER
			light.distance_fade_enabled = true
			light.distance_fade_begin = FADE_BEGIN
			light.distance_fade_length = FADE_LENGTH
			light.transform = Transform3D(Basis.IDENTITY, n.transform.origin)
			n.get_parent().add_child(light)
	paint(node)
	apply(node, attack)
	var sleeper := _Sleeper.new()
	sleeper.name = "Lamps"
	sleeper.wake = wake_nearest
	node.add_child(sleeper)
	for l: Node in node.find_children("Light_*", "OmniLight3D", true, false):
		(l as OmniLight3D).visible = false
	return node

## How far a camera at `cam` (global) is from `room`'s walls (0 inside it); INF when far over or under it.
static func reach(room: Node3D, cam: Vector3, half: Vector2) -> float:
	var local := room.global_transform.affine_inverse() * cam
	if absf(local.y) > 60.0:
		return INF
	return Vector2(maxf(absf(local.x) - half.x, 0.0), maxf(absf(local.z) - half.y, 0.0)).length()

## Wakes `room`'s real lamps (or sleeps them): the lamps are visible while `awake`.
static func wake(room: Node3D, awake: bool) -> void:
	for l: Node in room.find_children("Light_*", "OmniLight3D", true, false):
		(l as OmniLight3D).visible = awake

## For a camera at `cam`, wakes the lamps of the one room of `holder` nearest it, if within WAKE_RANGE of
## its walls, and sleeps all the rest: the village's budget is the town's 12 lights and at most MAX_LAMPS
## more. A room is put to sleep as it is made, so no lamp counts until a camera comes.
static func wake_nearest(holder: Node, cam: Vector3) -> void:
	var best: Node3D = null
	var best_d := WAKE_RANGE
	for room in ROOMS:
		var r := holder.get_node_or_null(NodePath(ROOT_NAME % room)) as Node3D
		if r == null:
			continue
		var d := reach(r, cam, HALF[room])
		if d <= best_d:
			best_d = d
			best = r
	for room in ROOMS:
		var r := holder.get_node_or_null(NodePath(ROOT_NAME % room)) as Node3D
		if r != null:
			wake(r, r == best)

## Looks for the camera on a timer (WAKE_EVERY), not every frame. No camera: the lamps stay as they are.
class _Sleeper extends Node:
	var wake: Callable
	var _t := 0.0

	func _ready() -> void:
		_t = randf() * WAKE_EVERY

	func _process(delta: float) -> void:
		_t -= delta
		if _t > 0.0:
			return
		_t = WAKE_EVERY
		var room := get_parent() as Node3D
		var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
		if room != null and cam != null and room.is_inside_tree():
			wake.call(room.get_parent(), cam.global_position)

## The set (a `restored_<n>` or `attack_<n>` node, below `root`) `n` is in; null for the room's own.
static func set_of(n: Node, root: Node) -> Node:
	var p := n.get_parent()
	while p != null and p != root:
		if p.name.begins_with(RESTORED) or p.name.begins_with(ATTACK):
			return p
		p = p.get_parent()
	return null

## Shows the sets of the state `attack` and hides the others, their solids with them.
static func apply(root: Node, attack: bool) -> void:
	for child: Node in root.get_children():
		_apply_set(root, child, attack)
	var body := root.get_node_or_null("Solid")
	if body == null:
		return
	for c: Node in body.get_children():
		if c is CollisionShape3D and c.has_meta(&"set"):
			var group := root.get_node_or_null(NodePath(str(c.get_meta(&"set")))) as Node3D
			(c as CollisionShape3D).disabled = group != null and not group.visible

static func _apply_set(root: Node, n: Node, attack: bool) -> void:
	if n.name.begins_with(RESTORED):
		(n as Node3D).visible = not attack
	elif n.name.begins_with(ATTACK):
		(n as Node3D).visible = attack

## The names of `root`'s sets by state: {restored: [...], attack: [...]}.
static func sets(root: Node) -> Dictionary:
	var out := {"restored": [], "attack": []}
	for child: Node in root.get_children():
		if child.name.begins_with(RESTORED):
			(out["restored"] as Array).append(child.name)
		elif child.name.begins_with(ATTACK):
			(out["attack"] as Array).append(child.name)
	return out

## Gives every surface of `node`'s meshes its KerzentalPalette colour by name.
static func paint(node: Node) -> void:
	for child: Node in node.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		mi.layers = OasisLooks.WORLD_LAYER | ROOM_LAYER
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s)
			var key := m.resource_name if m != null else ""
			mi.set_surface_override_material(s, material(key))

## The colour of the material called `key`.
static func colour(key: String) -> Color:
	match key:
		"plaster":
			return KerzentalPalette.PLASTER[1]
		"white":
			return KerzentalPalette.PLASTER[4]
		"ochre":
			return KerzentalPalette.PLASTER[0]
		"salmon":
			return KerzentalPalette.PLASTER[2]
		"sage":
			return KerzentalPalette.PLASTER[3]
		"sky":
			return KerzentalPalette.PLASTER[5]
		"wood":
			return KerzentalPalette.WOOD
		"timber":
			return KerzentalPalette.TIMBER
		"stone":
			return KerzentalPalette.STONE
		"cobble":
			return KerzentalPalette.COBBLE
		"tile":
			return KerzentalPalette.TILE
		"gold":
			return KerzentalPalette.GOLD
		"copper":
			return KerzentalPalette.COPPER
		"iron":
			return KerzentalPalette.IRON
		"dark":
			return KerzentalPalette.DARK
		"red":
			return KerzentalPalette.SHUTTER[1]
		"green":
			return KerzentalPalette.SHUTTER[0]
		"garland":
			return KerzentalPalette.GARLAND
		"fir":
			return KerzentalPalette.XFIR
		"window", "lamp":
			return KerzentalPalette.WINDOW_GLOW
		"ember":
			return KerzentalPalette.BULBS[6]
	if key.begins_with("bulb"):
		return KerzentalPalette.BULBS[clampi(key.substr(4).to_int(), 0, KerzentalPalette.BULBS.size() - 1)]
	return KerzentalPalette.PLASTER[1]

## The material called `key`, made once.
static func material(key: String) -> StandardMaterial3D:
	if _materials.has(key):
		return _materials[key]
	var m := StandardMaterial3D.new()
	m.resource_name = key
	m.albedo_color = colour(key)
	m.roughness = float(ROUGH.get(key, ROUGH_CLOTH))
	m.metallic = float(METAL.get(key, 0.0))
	if GLOWS.has(key):
		m.emission_enabled = true
		m.emission = colour(key)
		m.emission_energy_multiplier = float(GLOWS[key])
	_materials[key] = m
	return m

## The marks of the room model: where its door is (x, at the front wall) and its inner half size,
## both in the room's frame; read from the model's empties.
static func door_x(room: StringName) -> float:
	return float(_mark(room, "door").x)

## Where the doorway is in the room's frame: x along the front wall, z the wall's inside face.
static func door(room: StringName) -> Vector3:
	return _mark(room, "door")

static func inner(room: StringName) -> Vector3:
	return _scale(room, "inner")

static func _mark(room: StringName, name: String) -> Vector3:
	var node := (load(SCENES[room]) as PackedScene).instantiate() as Node3D
	var found := node.find_child(name, true, false) as Node3D
	var out := found.transform.origin if found != null else Vector3.ZERO
	node.free()
	return out

static func _scale(room: StringName, name: String) -> Vector3:
	var node := (load(SCENES[room]) as PackedScene).instantiate() as Node3D
	var found := node.find_child(name, true, false) as Node3D
	var out := found.transform.basis.get_scale() if found != null else Vector3.ZERO
	node.free()
	return out
