class_name KerzentalRooms
extends RefCounted

## Kerzental's six walk-in rooms (Kerzental plan, Tasks 12 and 12a;
## docs/superpowers/specs/2026-12-11-kindl-village-design.md §6.5, §6.5a): a room model made in Blender
## (tools/blender/kerzental_rooms.py, assets/kindl/<room>.glb) set in its open building's frame,
## painted from KerzentalPalette by its materials' names, lit by its warm lamps, solid where its
## empties say. As WadooRooms does Wadoo's, with the same empties: lamp_<n> a lamp's light, col_<name>
## a solid box (its scale the half size) walked round, floor_<name> one you stand on (the floor
## itself, the chancel, the stair's steps). Six rooms: the church (its nave and porch), the inn (the
## refuge), the Rathaus (the council room, the radio set, the stair up to the mast), the home (a
## family's living room with its own small tree), the Gasthof (a beer hall, and by its stair three
## floors of guest rooms) and the Badehaus (a spa: sauna, quiet room, massage room, and its deck
## with a long pool and two hot tubs on the lake shore). `steam_<n>` empties (their scale the half
## size of a box) become steam, built-in particles in the room's own space, thinner under attack.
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
	&"rathaus": "res://assets/kindl/rathaus.glb", &"home": "res://assets/kindl/home.glb",
	&"gasthof": "res://assets/kindl/gasthof.glb", &"badehaus": "res://assets/kindl/badehaus.glb"}
## The rooms, in the order the town builds them.
const ROOMS: Array[StringName] = [&"church", &"inn", &"rathaus", &"home", &"gasthof", &"badehaus"]
## The rooms that are an open house's (the layout's house of that id), the others being landmarks.
const HOUSE_ROOMS: Array[StringName] = [&"home", &"gasthof", &"badehaus"]
const ROOT_NAME := "Room_%s"
## A lamp's light: warm, near, no shadow (the building's walls keep the daylight out).
const LAMP_ENERGY := 0.8
const LAMP_RANGE := 5.5
const LAMP_ATTENUATION := 1.4
## The church's nave is tall: its lamps reach further.
const ROOM_RANGE := {&"church": 7.5, &"gasthof": 6.5, &"badehaus": 6.5}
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
	&"home": Vector2(3.8, 5.1), &"gasthof": Vector2(5.5, 5.3), &"badehaus": Vector2(11.4, 9.6)}
## Where the middle of that box is in the room's frame, when it is not the room's own (the Badehaus's deck
## runs on behind it).
const CENTRE := {&"badehaus": Vector2(0.0, 5.2)}
## The depth of the floor's top over the foot of the building (kerzental_rooms.py FLOOR).
const FLOOR := 0.2
## A room set this much higher over its building's foot: the church stands on a ground that rolls 0.15 m
## along its length (the flat under it keeps the village's slight tilt), and its floor stays over all of it.
const LIFT := {&"church": 0.06}
## Roughness by material; gold and copper are metal, iron barely.
const ROUGH := {"water": 0.25, "snow": 0.95, "gold": 0.4, "copper": 0.5, "iron": 0.75, "wood": 0.8, "timber": 0.8, "stone": 0.85, "cobble": 0.9,
	"tile": 0.35, "window": 0.3, "lamp": 0.3}
const ROUGH_CLOTH := 0.9
const METAL := {"gold": 0.6, "copper": 0.45, "iron": 0.15}
## Every material name the models use (kerzental_rooms.py PREVIEW): the test checks each has its colour.
const KNOWN: Array[String] = ["plaster", "white", "wood", "timber", "stone", "cobble", "tile", "gold", "copper", "iron",
	"dark", "red", "green", "garland", "fir", "ochre", "salmon", "sage", "sky", "window", "lamp", "ember",
	"bulb0", "bulb1", "bulb2", "bulb3", "bulb4", "bulb5", "bulb6", "pine", "pine_dark", "water", "snow"]
## The materials that glow, and how brightly (energy multipliers; bulbs near 1.5 hold their colour under ACES).
const GLOWS := {"window": 1.1, "lamp": 1.5, "ember": 1.8, "water": 0.45, "bulb0": 1.5, "bulb1": 1.5, "bulb2": 1.5, "bulb3": 1.5,
	"bulb4": 1.5, "bulb5": 1.5, "bulb6": 1.5}
const RESTORED := "restored_"
const ATTACK := "attack_"
## Steam (the Badehaus): a puff lives this long (s) and rises this fast (m/s), grows this much, at most this
## many puffs to a square metre of its box, and at least STEAM_LEAST to an emitter. It is drawn at most
## STEAM_FADE_TO m off, fading out from STEAM_FADE_FROM.
const STEAM_LIFE := 5.0
const STEAM_RISE := Vector2(0.25, 0.5)
const STEAM_SIZE := Vector2(0.45, 0.9)
const STEAM_DENSITY := 1.2
const STEAM_LEAST := 4
const STEAM_FADE_FROM := 45.0
const STEAM_FADE_TO := 70.0

static var _materials := {}
## The loaded models (kept: a model dropped after its room is made would be read again for the next state).
static var _models := {}
static var _steam_materials := {}
static var _steam_ramp: GradientTexture1D
static var _steam_material: StandardMaterial3D
static var _steam_mesh: QuadMesh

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

## The room's model, loaded once.
static func model(room: StringName) -> PackedScene:
	if not _models.has(room):
		_models[room] = load(SCENES[room])
	return _models[room]

## Builds `room` under `holder` at the room frame `f` (holder-local), in the state `attack`: the
## model, its lamps (OmniLight3D), its solid boxes (BodyProxy.LAYER). The room's root node.
static func put(room: StringName, holder: Node3D, f: Transform3D, attack: bool) -> Node3D:
	var node := model(room).instantiate() as Node3D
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
		elif n.name.begins_with("bed_"):
			# A bed you can sleep in (Bed): its origin the mattress top, its length along x, so turned a
			# quarter from the model's (head to +z). It is the room's own, in no state's set.
			var bed := Bed.build(Transform3D(n.transform.basis * Basis(Vector3.UP, PI * 0.5), n.transform.origin),
				"Bed_" + String(n.name).trim_prefix("bed_"))
			n.get_parent().add_child(bed)
			bed.collision_layer = 0
	paint(node)
	for e: Node in node.find_children("steam_*", "Node3D", true, false):
		_steam(e as Node3D)
	apply(node, attack)
	var sleeper := _Sleeper.new()
	sleeper.name = "Lamps"
	sleeper.wake = wake_nearest
	node.add_child(sleeper)
	for l: Node in node.find_children("Light_*", "OmniLight3D", true, false):
		(l as OmniLight3D).visible = false
	return node

## How far a camera at `cam` (global) is from `room`'s walls (0 inside it); INF when far over or under it.
## `centre` is where the box's middle is, in the room's frame (x, z).
static func reach(room: Node3D, cam: Vector3, half: Vector2, centre := Vector2.ZERO) -> float:
	var local := room.global_transform.affine_inverse() * cam
	if absf(local.y) > 60.0:
		return INF
	return Vector2(maxf(absf(local.x - centre.x) - half.x, 0.0), maxf(absf(local.z - centre.y) - half.y, 0.0)).length()

## Wakes `room`'s real lamps (or sleeps them): the lamps are visible while `awake`.
static func wake(room: Node3D, awake: bool) -> void:
	for l: Node in room.find_children("Light_*", "OmniLight3D", true, false):
		(l as OmniLight3D).visible = awake
	# Its beds can be reached only while it is awake (a room far off is not slept in).
	for bed in beds(room):
		bed.collision_layer = 2 if awake else 0

## The Beds of `room` (the Gasthof's guest rooms'), in no state's set.
static func beds(room: Node3D) -> Array[Bed]:
	var out: Array[Bed] = []
	for b: Node in room.find_children("Bed_*", "Bed", true, false):
		out.append(b as Bed)
	return out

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
		var d := reach(r, cam, HALF[room], CENTRE.get(room, Vector2.ZERO))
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

## Steam over the box the empty `e` marks (its scale the half size): built-in particles, billboard puffs
## of a radial sprite in the room's local space (no world-space particles, no shader of its own), a few
## to the square metre and thinner under attack, where the empty is in an `attack_` set and smaller.
static func _steam(e: Node3D) -> void:
	var half := e.transform.basis.get_scale()
	var p := GPUParticles3D.new()
	p.name = "Steam_%s" % String(e.name).trim_prefix("steam_")
	p.transform = Transform3D(Basis.IDENTITY, e.transform.origin)
	p.local_coords = true
	p.lifetime = STEAM_LIFE
	p.preprocess = STEAM_LIFE
	p.amount = maxi(STEAM_LEAST, ceili(half.x * half.z * 4.0 * STEAM_DENSITY))
	p.fixed_fps = 30
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.layers = OasisLooks.WORLD_LAYER | ROOM_LAYER
	p.visibility_aabb = AABB(Vector3(-half.x - 3.0, -1.0, -half.z - 3.0), Vector3(half.x * 2.0 + 6.0, STEAM_LIFE * STEAM_RISE.y + 5.0, half.z * 2.0 + 6.0))
	var key := Vector3(snappedf(half.x, 0.01), snappedf(half.y, 0.01), snappedf(half.z, 0.01))
	var m: ParticleProcessMaterial = _steam_materials.get(key)
	if m == null:
		m = ParticleProcessMaterial.new()
		m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		m.emission_box_extents = Vector3(maxf(half.x, 0.05), maxf(half.y, 0.02), maxf(half.z, 0.05))
		m.direction = Vector3.UP
		m.spread = 12.0
		m.gravity = Vector3(0.0, 0.03, 0.0)
		m.initial_velocity_min = STEAM_RISE.x
		m.initial_velocity_max = STEAM_RISE.y
		m.scale_min = STEAM_SIZE.x
		m.scale_max = STEAM_SIZE.y
		m.turbulence_enabled = true
		m.turbulence_noise_strength = 0.6
		m.turbulence_noise_scale = 2.5
		var shrink := Curve.new()
		shrink.add_point(Vector2(0.0, 0.6))
		shrink.add_point(Vector2(1.0, 1.6))
		var shrink_tex := CurveTexture.new()
		shrink_tex.curve = shrink
		m.scale_curve = shrink_tex
		if _steam_ramp == null:
			var ramp := Gradient.new()
			ramp.offsets = PackedFloat32Array([0.0, 0.12, 0.5, 1.0])
			ramp.colors = PackedColorArray([KerzentalPalette.STEAM_CLEAR, KerzentalPalette.STEAM, KerzentalPalette.STEAM_THIN, KerzentalPalette.STEAM_CLEAR])
			_steam_ramp = GradientTexture1D.new()
			_steam_ramp.gradient = ramp
		m.color_ramp = _steam_ramp
		_steam_materials[key] = m
	p.process_material = m
	p.draw_pass_1 = _steam_quad()
	e.get_parent().add_child(p)

## Makes the steam's sprite and quad ahead of the room that first needs them (a slice of the build's own).
static func steam_ready() -> bool:
	return _steam_mesh != null

static func warm_steam() -> void:
	_steam_quad()
	var e := Node3D.new()
	var holder := Node3D.new()
	holder.add_child(e)
	e.scale = Vector3(1.0, 0.05, 1.0)
	_steam(e)
	holder.free()

static func _steam_quad() -> QuadMesh:
	if _steam_mesh != null:
		return _steam_mesh
	var disc := Gradient.new()
	disc.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	disc.colors = PackedColorArray([KerzentalPalette.STEAM_SOLID, KerzentalPalette.STEAM_SOLID, KerzentalPalette.STEAM_CLEAR])
	var sprite := GradientTexture2D.new()
	sprite.gradient = disc
	sprite.fill = GradientTexture2D.FILL_RADIAL
	sprite.fill_from = Vector2(0.5, 0.5)
	sprite.fill_to = Vector2(1.0, 0.5)
	sprite.width = 64
	sprite.height = 64
	var m := StandardMaterial3D.new()
	m.resource_name = "steam"
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = sprite
	m.disable_receive_shadows = true
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	m.distance_fade_min_distance = STEAM_FADE_TO
	m.distance_fade_max_distance = STEAM_FADE_FROM
	_steam_material = m
	_steam_mesh = QuadMesh.new()
	_steam_mesh.size = Vector2.ONE
	_steam_mesh.material = m
	return _steam_mesh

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
		"pine":
			return KerzentalPalette.PINE
		"pine_dark":
			return KerzentalPalette.PINE_DARK
		"water":
			return KerzentalPalette.WATER
		"snow":
			return SpacePalette.WORLDS[SpacePalette.SNOW_PALETTE][&"ground_low"]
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
