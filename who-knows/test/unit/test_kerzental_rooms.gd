extends GutTest

## Kerzental's four rooms (Kerzental plan, Task 12; docs/superpowers/specs/2026-12-11-kindl-village-design.md
## §6.5): the church, the inn, the Rathaus and the open home, each a model (assets/kindl/<room>.glb) put
## in its open building's frame by KerzentalBuild, in both states. The town is built once for the file,
## each state in its own node, as test_kerzental_build.gd does.

const ROOMS := [&"church", &"inn", &"rathaus", &"home"]
const CAPSULE_RADIUS := 0.35
const CAPSULE_HEIGHT := 1.8
## The capsule is held this far over the floor: steps of the doorstep's size are climbed, not struck.
const CLEARANCE := 0.05
const MAX_STEP := 0.3

var _place: PlaceDesign
var _terrain: WorldTerrain
var _layout: Dictionary
var _restored: Node3D
var _attack: Node3D

func before_all():
	var s := SystemRecipe.from_seed(1337)
	for p in s.places():
		if p.id == &"kerzental":
			_place = p
	_terrain = WorldTerrain.new(s.body(_place.body_id).recipe)
	_layout = _place.layout()
	_restored = Node3D.new()
	add_child(_restored)
	KerzentalBuild.build(_restored, _terrain, _place, _layout, false)
	_attack = Node3D.new()
	add_child(_attack)
	KerzentalBuild.build(_attack, _terrain, _place, _layout, true)

func after_all():
	_restored.free()
	_attack.free()

func _room(node: Node3D, room: StringName) -> Node3D:
	return node.get_node("Rooms/Room_%s" % room) as Node3D

func _piece(node: Node3D, room: StringName) -> Dictionary:
	var pieces: Array = node.get_node("Shells").get_meta(&"pieces", [])
	for p: Dictionary in pieces:
		if p["id"] == String(room):
			return p
	return {}

## The lamps of a room that show (their set, if any, is shown).
func _lamps(root: Node3D) -> Array:
	var out := []
	for c in root.find_children("Light_*", "OmniLight3D", true, false):
		if (c as Node3D).is_visible_in_tree() or _visible_here(c, root):
			out.append(c)
	return out

## A node is shown as far as `root` (the root itself may be outside the tree).
func _visible_here(n: Node, root: Node) -> bool:
	var p := n
	while p != null and p != root:
		if p is Node3D and not (p as Node3D).visible:
			return false
		p = p.get_parent()
	return true

## Wakes a room's lamps (as a camera standing in it would).
func _wake(r: Node3D) -> void:
	KerzentalRooms.wake(r, true)

func test_each_room_loads_and_is_lit():
	for room in ROOMS:
		var r := _room(_restored, room)
		_wake(r)
		assert_not_null(r, "%s is in the town" % room)
		assert_gt(r.find_children("*", "MeshInstance3D", true, false).size(), 0, "%s has a model" % room)
		var lamps := _lamps(r)
		assert_gte(lamps.size(), 3, "%s has at least three lamps lit" % room)
		for l: OmniLight3D in lamps:
			assert_false(l.shadow_enabled, "no shadow")
			assert_almost_eq(l.light_energy, KerzentalRooms.LAMP_ENERGY, 0.001)
			assert_eq(l.light_color, KerzentalPalette.LAMP_GLOW, "warm")
			assert_eq(l.light_cull_mask, KerzentalRooms.ROOM_LAYER, "the lamps light the room, not the street")
		assert_not_null(r.get_node_or_null("Solid"), "%s has its solids" % room)
		assert_gt(r.get_node("Solid").get_child_count(), 6, "%s has a floor and furniture" % room)
	assert_eq(KerzentalRooms.ROOMS.size(), 4)

func test_each_room_paints_from_the_palette():
	for room in ROOMS:
		var scene := load(KerzentalRooms.SCENES[room]) as PackedScene
		var model := scene.instantiate() as Node3D
		for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			for s in mi.mesh.get_surface_count():
				var name := mi.mesh.surface_get_material(s).resource_name
				assert_true(KerzentalRooms.KNOWN.has(name), "%s: material %s is one the palette paints" % [room, name])
		model.free()
		for mi: MeshInstance3D in _room(_restored, room).find_children("*", "MeshInstance3D", true, false):
			assert_eq(mi.layers & KerzentalRooms.ROOM_LAYER, KerzentalRooms.ROOM_LAYER, "on the room layer")
			for s in mi.mesh.get_surface_count():
				var m := mi.get_surface_override_material(s) as StandardMaterial3D
				assert_not_null(m, "%s surface %d is painted" % [room, s])
				if m != null:
					assert_eq(m.albedo_color, KerzentalRooms.colour(m.resource_name), "%s is its palette colour" % m.resource_name)
					assert_true(KerzentalRooms.KNOWN.has(m.resource_name))
	# Every colour the rooms use is a constant of KerzentalPalette (the style test reads the code too).
	var pal: Array[Color] = [KerzentalPalette.WOOD, KerzentalPalette.TIMBER, KerzentalPalette.STONE, KerzentalPalette.COBBLE,
		KerzentalPalette.TILE, KerzentalPalette.GOLD, KerzentalPalette.COPPER, KerzentalPalette.IRON, KerzentalPalette.DARK,
		KerzentalPalette.GARLAND, KerzentalPalette.XFIR, KerzentalPalette.WINDOW_GLOW]
	pal.append_array(KerzentalPalette.PLASTER)
	pal.append_array(KerzentalPalette.SHUTTER)
	pal.append_array(KerzentalPalette.BULBS)
	for key in KerzentalRooms.KNOWN:
		assert_true(pal.has(KerzentalRooms.colour(key)), "%s is a palette colour" % key)

func test_the_rooms_fit_their_buildings():
	var sizes := {&"inn": TownLandmarks.INN, &"rathaus": TownLandmarks.RATHAUS}
	for room in [&"inn", &"rathaus", &"home"]:
		var p := _piece(_restored, room)
		var half: Vector2 = p["half"]
		var inner := KerzentalRooms.inner(room)
		assert_almost_eq(inner.x, half.x - TownHouse.WALL, 0.01, "%s fills the inner width" % room)
		assert_almost_eq(inner.z, half.y - TownHouse.WALL, 0.01, "%s fills the inner depth" % room)
		assert_almost_eq(inner.y * 2.0, 3.4, 0.01, "%s reaches the ground floor's ceiling" % room)
	var nave := KerzentalRooms.inner(&"church")
	assert_almost_eq(nave.x, TownLandmarks.NAVE.x * 0.5 - TownLandmarks.CHURCH_WALL, 0.01)
	assert_almost_eq(nave.z, TownLandmarks.NAVE.z * 0.5 - TownLandmarks.CHURCH_WALL, 0.01)
	# The doors: where TownHouse puts each open house's doorway.
	for room in [&"inn", &"rathaus", &"home"]:
		var seed := 0
		var size := Vector3.ZERO
		if room == &"home":
			for h: Dictionary in KerzentalBuild._houses(_layout):
				if h["open"]:
					seed = int(h["seed"])
					size = Vector3(h["w"], TownHouse.GROUND + TownHouse.UPPER * (int(h["storeys"]) - 1), h["d"])
		else:
			seed = int((_layout[String(room)] as Dictionary)["seed"])
			size = sizes[room]
		var want := TownHouse.door_x(size, KerzentalBuild._variety(seed))
		assert_almost_eq(KerzentalRooms.door_x(room), want, 0.01, "%s: the model's door is the building's" % room)
	assert_almost_eq(KerzentalRooms.door_x(&"church"), 0.0, 0.01)

## From 2 m outside the door at 1 m (the capsule's middle) to the middle of the room, the way in is
## free of walls and furniture, and the floor never steps more than MAX_STEP.
func test_you_can_walk_in():
	# A control: the casts do meet walls (a straight run at the inn's shut front wall, off its door).
	await wait_physics_frames(2)
	var inn := _room(_restored, &"inn")
	var cq := PhysicsShapeQueryParameters3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = CAPSULE_RADIUS
	cap.height = CAPSULE_HEIGHT
	cq.shape = cap
	cq.collision_mask = BodyProxy.LAYER
	var inn_door := KerzentalRooms.door(&"inn")
	cq.transform = Transform3D(Basis.IDENTITY, inn.transform * Vector3(inn_door.x - 3.5, 1.1, inn_door.z - 3.0))
	cq.motion = inn.transform.basis * Vector3(0, 0, 4.0)
	var control := _restored.get_world_3d().direct_space_state.cast_motion(cq)
	assert_lt(float(control[0]), 0.9, "the wall beside the door stops the capsule")
	for node: Node3D in [_restored, _attack]:
		await wait_physics_frames(2)
		var space := node.get_world_3d().direct_space_state
		for room in ROOMS:
			var r := _room(node, room)
			var inner := KerzentalRooms.inner(room)
			var door := KerzentalRooms.door(room)
			var wall := TownLandmarks.CHURCH_WALL if room == &"church" else TownHouse.WALL
			var front := door.z - wall
			var way: Array[Vector3] = [Vector3(door.x, 0.0, front - 2.0), Vector3(door.x, 0.0, door.z + 1.0), Vector3(0, 0, 0)]
			if room == &"church":
				way = [Vector3(door.x, 0.0, front - 2.0), Vector3(door.x, 0.0, door.z + 1.0), Vector3(door.x, 0.0, -inner.z + 0.5),
					Vector3(0, 0, 0)]
			var last_floor := NAN
			for i in way.size() - 1:
				var a := way[i]
				var b := way[i + 1]
				var shape := CapsuleShape3D.new()
				shape.radius = CAPSULE_RADIUS
				shape.height = CAPSULE_HEIGHT
				var q := PhysicsShapeQueryParameters3D.new()
				q.shape = shape
				q.collision_mask = BodyProxy.LAYER
				var lift := Vector3(0, KerzentalRooms.FLOOR + CLEARANCE + CAPSULE_HEIGHT * 0.5, 0)
				q.transform = Transform3D(Basis.IDENTITY, r.transform * (a + lift))
				q.motion = r.transform.basis * (b - a)
				var cast := space.cast_motion(q)
				assert_eq(cast.size(), 2, "%s cast" % room)
				if cast.size() == 2:
					assert_almost_eq(float(cast[0]), 1.0, 0.0001, "%s (%s): nothing in the way from %s to %s" % [room, "attack" if node == _attack else "restored", a, b])
				# the floor under the way, every 0.25 m
				var n := int(ceil(a.distance_to(b) / 0.25))
				for k in range(1, n + 1):
					var p := a.lerp(b, float(k) / n)
					var top := _floor_at(space, r.transform * Vector3(p.x, 3.0, p.z))
					if is_nan(top):
						continue
					if not is_nan(last_floor):
						assert_lte(absf(top - last_floor), MAX_STEP, "%s: the floor steps %.2f at %s" % [room, top - last_floor, p])
					last_floor = top
			# The way in starts on the ground and reaches the floor by no more than a step.
			var outside := _floor_at(space, r.transform * Vector3(door.x, 3.0, front - 2.0))
			var piece := _piece(node, room)
			var ground := float(piece["foot"])
			var inside := _floor_at(space, r.transform * Vector3(0, 3.0, 0))
			if not is_nan(inside):
				assert_lte(absf(inside - ground), MAX_STEP, "%s: the floor is within a step of the ground" % room)
			if not is_nan(outside):
				assert_lte(absf(outside - inside), MAX_STEP)

## The y of the highest solid under `from` (a point 3 m up), NAN for none.
func _floor_at(space: PhysicsDirectSpaceState3D, from: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -6.0, 0), BodyProxy.LAYER)
	var hit := space.intersect_ray(q)
	return float(hit["position"].y) if not hit.is_empty() else NAN

func test_attack_shows_the_attack_set():
	for room in ROOMS:
		var rest := _room(_restored, room)
		var att := _room(_attack, room)
		var sets := KerzentalRooms.sets(rest)
		assert_gte((sets["restored"] as Array).size(), 1, "%s has a restored set" % room)
		assert_gte((sets["attack"] as Array).size(), 1, "%s has an attack set" % room)
		for state: Array in [[rest, false], [att, true]]:
			var root: Node3D = state[0]
			var attack: bool = state[1]
			for n: String in (sets["restored"] as Array):
				assert_eq(root.get_node(n).visible, not attack, "%s %s under %s" % [room, n, "attack" if attack else "restored"])
			for n: String in (sets["attack"] as Array):
				assert_eq(root.get_node(n).visible, attack, "%s %s under %s" % [room, n, "attack" if attack else "restored"])
			# a hidden set's solids are off, a shown set's on
			for c: CollisionShape3D in root.get_node("Solid").get_children():
				if c.has_meta(&"set"):
					var group := root.get_node(NodePath(str(c.get_meta(&"set")))) as Node3D
					assert_eq(c.disabled, not group.visible, "%s: %s follows its set" % [room, c.name])
		_wake(att)
		assert_gte(_lamps(att).size(), 1, "%s keeps a lamp lit under attack" % room)
	assert_gte(_lamps(_room(_attack, &"inn")).size(), 4, "the refuge stays lit")
	assert_lt(_lamps(_room(_attack, &"home")).size(), _lamps(_room(_restored, &"home")).size(), "the home is dimmer")

func test_a_flip_shows_the_sets_without_reloading_a_room():
	var node := Node3D.new()
	add_child_autofree(node)
	KerzentalBuild.build(node, _terrain, _place, _layout, false)
	var rooms := node.get_node("Rooms")
	var ids := {}
	for r in rooms.get_children():
		ids[r.name] = r.get_instance_id()
	assert_eq(ids.size(), 4)
	KerzentalBuild.rebuild_dressing(node, _terrain, _place, _layout, true)
	await wait_process_frames(1)
	assert_eq(node.get_node("Rooms"), rooms, "the same Rooms")
	for r in rooms.get_children():
		assert_eq(r.get_instance_id(), ids[r.name], "%s is not reloaded" % r.name)
	var church := node.get_node("Rooms/Room_church")
	for n: String in (KerzentalRooms.sets(church)["attack"] as Array):
		assert_true(church.get_node(n).visible, "%s shows" % n)
	for n: String in (KerzentalRooms.sets(church)["restored"] as Array):
		assert_false(church.get_node(n).visible, "%s hides" % n)
	KerzentalBuild.rebuild_dressing(node, _terrain, _place, _layout, false)
	await wait_process_frames(1)
	for n: String in (KerzentalRooms.sets(church)["restored"] as Array):
		assert_true(church.get_node(n).visible, "%s is back" % n)

func test_each_room_has_its_contents():
	# §6.5: the church's pews, altar and bell rope; the inn's bar, hearth and tables; the Rathaus's
	# radio set and stair up; the home's tree. Each is an empty of its own or a solid of its name.
	var want := {&"church": ["col_altar", "col_pew_e0", "col_pulpit", "col_font", "floor_chancel"],
		&"inn": ["col_counter", "col_hearth", "col_long", "col_settle_n"],
		&"rathaus": ["col_desk", "col_council", "col_stove", "floor_step14"],
		&"home": ["col_stove", "col_dining", "col_armchair", "col_books"]}
	for room in want:
		var node := (load(KerzentalRooms.SCENES[room]) as PackedScene).instantiate() as Node3D
		for n: String in want[room]:
			assert_not_null(node.find_child(n, true, false), "%s has %s" % [room, n])
		node.free()
	var tree := (load(KerzentalRooms.SCENES[&"home"]) as PackedScene).instantiate() as Node3D
	assert_not_null(tree.find_child("restored_tree", true, false))
	assert_not_null(tree.find_child("attack_tree", true, false))
	tree.free()

func test_the_town_still_says_four_open_rooms_in_its_pieces():
	for room in ROOMS:
		assert_false(_piece(_restored, room).is_empty(), String(room))
		assert_true(bool(_piece(_restored, room)["open"]))

func test_a_room_has_at_most_four_real_lamps_in_either_state():
	for node: Node3D in [_restored, _attack]:
		for room in ROOMS:
			var r := _room(node, room)
			_wake(r)
			var n := _lamps(r).size()
			assert_lte(n, KerzentalRooms.MAX_LAMPS, "%s (%s): %d lamps" % [room, "attack" if node == _attack else "restored", n])
			assert_gte(n, 2, "%s still has light" % room)

func test_a_room_made_sleeps_and_the_village_stays_within_its_light_budget():
	var fresh := Node3D.new()
	add_child(fresh)
	var made := KerzentalRooms.put(&"inn", fresh, Transform3D.IDENTITY, false)
	assert_eq(_lamps(made).size(), 0, "a room made is asleep, its lamps unlit")
	fresh.free()
	# a room is asleep when it is made; a camera wakes it only near, and the lights shining at any spot
	# of the village (the town's own and the rooms') stay under 16
	var worst := 0
	var at := Vector3.ZERO
	for node: Node3D in [_restored, _attack]:
		var spots: Array[Vector3] = []
		for i in range(-15, 16):
			for j in range(-15, 16):
				spots.append(node.global_transform * Vector3(i * 10.0, 1.7, j * 10.0))
		for room in ROOMS:
			var r := _room(node, room)
			for p: Vector3 in [Vector3(0, 1.6, 0), Vector3(KerzentalRooms.door(room).x, 1.6, KerzentalRooms.door(room).z - 2.0),
					Vector3(0, 1.6, 3.0)]:
				spots.append(r.global_transform * p)
		for spot in spots:
			var total := 0
			KerzentalRooms.wake_nearest(node.get_node("Rooms"), spot)
			for l in node.find_children("*", "OmniLight3D", true, false):
				var light := l as OmniLight3D
				if light.visible and _visible_here(light, node):
					total += 1
			if total > worst:
				worst = total
				at = spot
		KerzentalRooms.wake_nearest(node.get_node("Rooms"), Vector3(1e5, 0, 1e5))
	assert_lte(worst, 16, "at most 16 real lights shine anywhere in the village (worst at %s: %d)" % [at, worst])

func test_the_floor_is_over_the_ground_and_the_door_is_a_step():
	# Kindl's own terrain heights: the ground stays under each room's floor, and the way in is a step
	var on := PlaceField.ground_fn(_place, _terrain)
	for node: Node3D in [_restored, _attack]:
		for room in ROOMS:
			var r := _room(node, room)
			var floor_top := r.transform.origin.y + KerzentalRooms.FLOOR
			var inner := KerzentalRooms.inner(room)
			var door := KerzentalRooms.door(room)
			var worst := -INF
			for i in range(-10, 11):
				for j in range(-10, 11):
					var p := r.transform * Vector3(inner.x * i / 10.0, 0, inner.z * j / 10.0)
					worst = maxf(worst, (on.call(p.x, -p.z) as Vector3).y)
			assert_lte(worst, floor_top - 0.05, "%s: the ground stays %.2f m under the floor" % [room, floor_top - worst])
			var wall := TownLandmarks.CHURCH_WALL if room == &"church" else TownHouse.WALL
			for d in [0.5, 1.0, 2.0]:
				var q := r.transform * Vector3(door.x, 0, door.z - wall - d)
				var g := (on.call(q.x, -q.z) as Vector3).y
				assert_lte(absf(floor_top - g), MAX_STEP, "%s: the step from the ground %.1f m outside is %.2f" % [room, d, floor_top - g])
