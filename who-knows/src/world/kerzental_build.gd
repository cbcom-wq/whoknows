class_name KerzentalBuild
extends RefCounted

## Kerzental on Kindl (Kerzental plan, Task 10; docs/superpowers/specs/2026-12-11-kindl-village-design.md
## §6; docs/design/worlds/kindl.md): the whole village built from its layout
## (data/places/kerzental.json) into a place's node, in the place's frame. PlaceField
## calls `build` for a layout with `"town": true`.
##
## The layout is the approved concept's (docs/concepts/kindl-village/index.html,
## buildVillage) re-centred on the concept's V, in [east, north] metres: east is the
## concept's x and north its -z, so the place's engine frame (x, z) is the concept's
## own (x, z), number for number. A building's `faces` is the bearing its front
## faces, degrees clockwise from north; the concept's yaw Y is 180 - faces. Rows
## (`rows`, as the concept's row(): `from`, `to`, `side`, `depth` the setback of the
## fronts from the street's line, `s0`, `s1`, `seed`, `shops`, `first`) are laid out
## here with the concept's own hash, so every house has the concept's width, depth,
## storeys, plaster, timbering, eaves, shop and shutters.
##
## The node gets five children, each a child and never a member of a shift group
## (the node itself is in Universe.EXTERIOR_SPACE, PlaceField's doing):
## - `Shells`: `Look` (one kit: every house, landmark and gate tower), `Streets`
##   (the cobbles, another kit) and `Solids` (one StaticBody3D on BodyProxy.LAYER with
##   every `_shapes` twin). Its meta `pieces` lists each building: kind, id, open,
##   at (east, north of its middle), half (width, depth), faces, foot.
## - `Dressing`: everything the state changes: the Christmas bulbs (one MultiMesh a
##   kind), stalls, the market tree, the snowman, lanterns, light arches, barricades,
##   hoof trails, the forest track's posts and lanterns, and their solids.
## - `Lights`: the layout's real lights (at most MAX_LIGHTS), none casting shadows.
## - `Beacon`: the red light on the Rathaus's mast, blinking on BLINK_MS.
## - `Rooms` (the whole town only): the walk-in rooms of the church, inn, Rathaus, the open home, the Gasthof and the Badehaus,
##   from KerzentalRooms, each in its building's frame and each a slice of its own. A flip shows
##   and hides the attack and restored sets inside the models and never reloads them.
##
## Both states are built from one layout and the concept's seeded choices: under
## attack about 60% of houses go dark (boarded on some windows, claw marks or
## planks on doors), strings die, stalls are smashed, the tree is down, barricades
## stand at the ways in, hoof trails cross the snow, lanterns and lights go out.
## A house's windows are in its shell's look, so `rebuild_dressing` re-paints
## `Shells/Look` with `Dressing` and `Lights`; the solids never change.

## At most this many real lights in the town (spec §6.3).
const MAX_LIGHTS := 12
## The beacon's blink: a cycle of BLINK_MS, lit for the first BLINK_ON (the concept's).
const BLINK_MS := 1600
const BLINK_ON := 700
## The beacon: a red ball this big, glowing this bright (it blooms).
const BEACON_RADIUS := 0.3
const BEACON_ENERGY := 4.0
## The concept's seed in its hash().
const SEED := 1337
## The concept's PLASTER draw (8 entries) as KerzentalPalette.PLASTER indices.
const ROW_PLASTER := [0, 1, 2, 3, 4, 5, 1, 0]
## A row's shop share when it names none.
const SHOPS := 0.35
## Under attack: the shares the concept draws (house dark, its bulbs dead too, a dark
## house's boarded windows, claw marks, planks, a bulb out, a strand dead, a stall
## smashed, a lantern dark, an arch dark, a small tree dark, a warm light off, a
## coloured light off).
const DARK_HOUSE := 0.6
const DEAD_HOUSE_BULBS := 0.5
const BOARDED := 0.3
const CLAWS := 0.45
const PLANKS := 0.25
const BULB_OUT := 0.18
const DEAD_STRAND := 0.7
const SMASHED := 0.7
const DARK_LANTERN := 0.55
const DARK_ARCH := 0.6
const DARK_TREE := 0.6
const WARM_OFF := 0.5
const COLOUR_OFF := 0.9
## A light arch: its posts' height and thickness, its bulbs' rise over them, and its bulbs.
const ARCH_POST := Vector2(5.2, 0.18)
const ARCH_RISE := 1.4
const ARCH_BULBS := 26
## Streets: the cobbles' cells along and across (m), how far over the ground they
## lie and each street a little higher than the last, so overlapping ones never fight.
const STREET_CELL := 1.8
const STREET_ACROSS := 1.1
const STREET_LIFT := 0.08
const STREET_STEP := 0.012
## The forest track: its posts' first and spacing come from the layout; a post's
## size, its arm's, its glass, how far either side of the line, and lanterns dark
## under attack past this far.
const POST_FROM := 15.0
const POST := Vector3(0.2, 1.5, 0.2)
const POST_ARM := Vector3(0.5, 0.14, 0.08)
const POST_GLASS := Vector3(0.24, 0.32, 0.24)
const POST_SIDE := 2.2
const POST_LIT_TO := 60.0
## Glass and light glow as bright as the town's windows.
const GLASS_ENERGY := 1.5
## A strand sags this much a metre plus this much (the concept's).
const SAG := Vector2(0.05, 0.3)
## Whether the shells' look casts the sun's shadows.
const SHELL_SHADOWS := true
## A frame's share of a build (async), microseconds; and how many buildings share a
## kit before it is committed (a commit is one piece of work that cannot be split).
const BUDGET_US := 3000
const LOOK_CHUNK := 3
## A kind's bulbs go into MultiMeshes of at most this many (one is a piece of work).
const BULB_CHUNK := 300

# --- the concept's hash -------------------------------------------------------

## The concept's hash(i, j, k) in 0..1: integers by truncation, 32-bit arithmetic,
## to the bit (test_kerzental_build.gd checks values the concept gives).
static func concept_hash(i: float, j: float, k: float = 0.0) -> float:
	var h := _i32(_imul(_i32(int(i)), 374761393) + _imul(_i32(int(j)), 668265263)
		+ _imul(_i32(int(k)), 1440662683) + SEED)
	h = _imul(h ^ ((h & 0xFFFFFFFF) >> 13), 1274126177)
	h = h ^ ((h & 0xFFFFFFFF) >> 16)
	return float(h & 0xFFFFFFFF) / 4294967296.0

## Math.imul: the low 32 bits of a * b, signed.
static func _imul(a: int, b: int) -> int:
	var au := a & 0xFFFFFFFF
	var bu := b & 0xFFFFFFFF
	var lo := au * (bu & 0xFFFF)
	var hi := ((au * (bu >> 16)) & 0xFFFF) << 16
	return _i32(lo + hi)

static func _i32(x: int) -> int:
	var u := x & 0xFFFFFFFF
	return u - 0x100000000 if u >= 0x80000000 else u

## The beacon is lit at `ms` (milliseconds of any clock).
static func beacon_lit(ms: int) -> bool:
	return posmod(ms, BLINK_MS) < BLINK_ON

# --- building -----------------------------------------------------------------

## Builds the whole town into `node` (in the place's frame), in the state `attack`,
## replacing any town already there, in one go (tests, tools). `build_async` is the
## same work spread over frames for the game.
static func build(node: Node3D, terrain: WorldTerrain, place: PlaceDesign, layout: Dictionary, attack: bool) -> void:
	_run(node, terrain, place, layout, attack, true, 0)

## Re-paints the town in the state `attack`: its dressing, its lights and its
## shells' look (a house's windows go dark in its shell); the solids stay.
static func rebuild_dressing(node: Node3D, terrain: WorldTerrain, place: PlaceDesign, layout: Dictionary, attack: bool) -> void:
	_run(node, terrain, place, layout, attack, false, 0)

## `build`, a little each frame (BUDGET_US a frame, plus the one piece it is in);
## the new town stands in place of the old, whole, at the end. A call made while
## another is running for the same node wins, and the older one gives up.
static func build_async(node: Node3D, terrain: WorldTerrain, place: PlaceDesign, layout: Dictionary, attack: bool) -> void:
	await _run(node, terrain, place, layout, attack, true, BUDGET_US)

## `rebuild_dressing`, a little each frame, the new paint swapped in at the end.
static func rebuild_dressing_async(node: Node3D, terrain: WorldTerrain, place: PlaceDesign, layout: Dictionary, attack: bool) -> void:
	await _run(node, terrain, place, layout, attack, false, BUDGET_US)

## A build or repaint of `node` is still going (build_async, rebuild_dressing_async).
static func busy(node: Node3D) -> bool:
	return is_instance_valid(node) and int(node.get_meta(&"kerzental_busy", 0)) > 0

## Keeps `node`'s town in the state `state` (a KerzentalState): its `changed` repaints
## the dressing over the next frames. Ends with the node.
static func follow(node: Node3D, terrain: WorldTerrain, place: PlaceDesign, layout: Dictionary, state: KerzentalState) -> void:
	var repaint := func() -> void:
		rebuild_dressing_async(node, terrain, place, layout, state.attack)
	state.changed.connect(repaint)
	node.tree_exiting.connect(func() -> void:
		if state.changed.is_connected(repaint):
			state.changed.disconnect(repaint))

static func _run(node: Node3D, terrain: WorldTerrain, place: PlaceDesign, layout: Dictionary, attack: bool,
		whole: bool, budget_us: int) -> void:
	var gen := int(node.get_meta(&"kerzental_gen", 0)) + 1
	node.set_meta(&"kerzental_gen", gen)
	node.set_meta(&"kerzental_busy", int(node.get_meta(&"kerzental_busy", 0)) + 1)
	var t := _Town.new(node, terrain, place, layout, attack)
	t.budget_us = budget_us
	t.gen = gen
	t.mark = Time.get_ticks_usec()
	var shells: Node3D = node.get_node_or_null("Shells")
	if shells == null:
		whole = true
	if whole:
		t.rooms = Node3D.new()
		t.rooms.name = "Rooms"
		t.pending.append(t.rooms)
		shells = Node3D.new()
		shells.name = "Shells"
		t.pending.append(shells)
		var solids := StaticBody3D.new()
		solids.name = "Solids"
		solids.collision_layer = BodyProxy.LAYER
		solids.collision_mask = 0
		shells.add_child(solids)
		t.solids = solids
	t.stage = "look"
	await _look(t)
	t.stage = "streets"
	if not t.dead and whole:
		await _streets(t)
	t.stage = "dressing"
	if not t.dead:
		await _dressing(t)
	t.pause = Callable()
	if t.dead:
		_give_up(t)
		return
	# All of it is made: it goes in over two frames, the shells first (their solids
	# register with physics), then the dressing and the lights; each step is timed.
	var step := Time.get_ticks_usec()
	if whole:
		for n in ["Shells", "Rooms"]:
			_drop(node, n)
		node.add_child(shells)
		node.add_child(t.rooms)
	else:
		_drop(shells, "Look")
	shells.add_child(t.look)
	if whole:
		shells.add_child(t.streets)
	shells.set_meta(&"pieces", t.pieces)
	var tail := Time.get_ticks_usec() - step
	if budget_us > 0:
		await (Engine.get_main_loop() as SceneTree).process_frame
		if not is_instance_valid(node) or int(node.get_meta(&"kerzental_gen", 0)) != gen:
			_give_up(t)
			return
	step = Time.get_ticks_usec()
	_lights(t)
	for n in ["Dressing", "Lights"]:
		_drop(node, n)
	node.add_child(t.dressing)
	node.add_child(t.lights)
	_flip_rooms(node, attack)
	# The old beacon goes in this same step as the new one (a whole build replaces it); a repaint
	# adds one whenever the mast has none, so a flip between the two steps never leaves it bare.
	if whole:
		_drop(node, "Beacon")
	if node.get_node_or_null("Beacon") == null:
		var beacon := Blinker.new()
		beacon.name = "Beacon"
		beacon.position = t.mast_top
		beacon.mesh = _beacon_mesh()
		beacon.layers = OasisLooks.WORLD_LAYER
		beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(beacon)
	tail = maxi(tail, Time.get_ticks_usec() - step)
	node.set_meta(&"kerzental_tail_us", tail)
	node.set_meta(&"kerzental_commit_us", t.commit_us)
	node.set_meta(&"kerzental_worst_us", t.worst_us)
	node.set_meta(&"kerzental_worst_stage", t.worst_stage)
	node.set_meta(&"kerzental_busy", int(node.get_meta(&"kerzental_busy", 1)) - 1)

## Shows each room's sets for the state `attack` (a flip never reloads a room).
static func _flip_rooms(node: Node3D, attack: bool) -> void:
	var rooms := node.get_node_or_null("Rooms")
	if rooms == null:
		return
	for r: Node in rooms.get_children():
		KerzentalRooms.apply(r, attack)

## A room put in its building's frame `f` (a slice of its own: its model loads and is made here, the
## frame given back before it when the build is on a budget). Nothing when the build is a repaint.
static func _room(t: _Town, room: StringName, f: Transform3D, depth := 0.0) -> void:
	if t.rooms == null:
		return
	t.stage = "room-" + String(room)
	if t.budget_us > 0:
		await (Engine.get_main_loop() as SceneTree).process_frame
		t.mark = Time.get_ticks_usec()
	if not await _pause(t):
		return
	# The model's load is a slice of its own (a big room, the Badehaus's, is the longest slice else).
	if t.budget_us > 0 and not KerzentalRooms._models.has(room):
		KerzentalRooms.model(room).instantiate().free()
		await (Engine.get_main_loop() as SceneTree).process_frame
		t.mark = Time.get_ticks_usec()
		if not await _pause(t):
			return
	if t.budget_us > 0 and room == &"badehaus" and not KerzentalRooms.steam_ready():
		KerzentalRooms.warm_steam()
		await (Engine.get_main_loop() as SceneTree).process_frame
		t.mark = Time.get_ticks_usec()
		if not await _pause(t):
			return
	KerzentalRooms.put(room, t.rooms, KerzentalRooms.frame(room, f, depth), t.attack)
	await _pause(t)

## A build that is no longer wanted: what it made and never added is freed.
static func _give_up(t: _Town) -> void:
	for n in t.pending:
		if is_instance_valid(n) and n.get_parent() == null:
			n.free()
	if is_instance_valid(t.node):
		t.node.set_meta(&"kerzental_busy", int(t.node.get_meta(&"kerzental_busy", 1)) - 1)

## Gives the frame back when this one has used its budget; false if the build is
## no longer wanted (the node freed, or a newer build of it started).
static func _pause(t: _Town) -> bool:
	var spent := Time.get_ticks_usec() - t.mark
	if spent > t.worst_us:
		t.worst_us = spent
		t.worst_stage = t.stage
	if t.budget_us > 0 and spent >= t.budget_us:
		await (Engine.get_main_loop() as SceneTree).process_frame
		t.mark = Time.get_ticks_usec()
	if not is_instance_valid(t.node) or int(t.node.get_meta(&"kerzental_gen", 0)) != t.gen:
		t.dead = true
	return not t.dead

static func _drop(parent: Node, child_name: String) -> void:
	var old := parent.get_node_or_null(child_name)
	if old != null:
		parent.remove_child(old)
		old.queue_free()

## Every building into `t.look` (detached, in kits of LOOK_CHUNK buildings each);
## their solids onto `t.solids` (when it is set); each building's piece record into
## `t.pieces`.
static func _look(t: _Town) -> void:
	t.look = Node3D.new()
	t.look.name = "Look"
	t.pending.append(t.look)
	var jobs := []
	for h: Dictionary in _houses(t.layout):
		jobs.append(["house", h])
	var church: Dictionary = t.layout.get("church", {})
	if not church.is_empty():
		jobs.append(["church", church])
	for which in ["inn", "rathaus"]:
		var d: Dictionary = t.layout.get(which, {})
		if not d.is_empty():
			jobs.append([which, d])
	var gates: Array = t.layout.get("gates", [])
	for i in gates.size():
		jobs.append(["gate", [gates[i], i]])
	var in_kit := 0
	for j in jobs.size():
		if in_kit == 0:
			var chunk := Node3D.new()
			chunk.name = "Chunk%d" % t.look.get_child_count()
			t.look.add_child(chunk)
			t.kit = OasisLooks.kit_under(chunk)
		t.stage = "look-" + str(jobs[j][0])
		match jobs[j][0]:
			"house":
				t.pieces.append(await _house(t, jobs[j][1]))
			"church":
				t.pieces.append(await _church(t, jobs[j][1]))
			"gate":
				t.pieces.append(await _gate(t, jobs[j][1][0], jobs[j][1][1]))
			_:
				t.pieces.append(await _hall(t, jobs[j][0], jobs[j][1]))
		in_kit += 1
		if in_kit == LOOK_CHUNK or j == jobs.size() - 1 or jobs[j][0] != "house":
			t.stage = "look-commit"
			_commit_look(t)
			in_kit = 0
		if not await _pause(t):
			return

static func _commit_look(t: _Town) -> void:
	var t0 := Time.get_ticks_usec()
	var made := t.kit.commit()
	t.commit_us = maxi(t.commit_us, Time.get_ticks_usec() - t0)
	for mi in made:
		if SHELL_SHADOWS and mi.name == InteriorKit.BATCH_NAMES[InteriorKit.Batch.SOLID]:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

## Every house of the layout: the rows' (the concept's row()) and the one-offs,
## each {id, x, z (the concept's centre: the engine frame's), Y (the concept's
## yaw), w, d, storeys, plaster (KerzentalPalette.PLASTER index), timber, eaves,
## shop, shutters, seed, open}.
static func _houses(layout: Dictionary) -> Array:
	var out := []
	for r: Dictionary in layout.get("rows", []):
		out.append_array(_row(r))
	for h: Dictionary in layout.get("houses", []):
		var at: Array = h["at"]
		var size: Array = h["size"]
		out.append({"id": str(h.get("id", "house_%d" % out.size())), "x": float(at[0]), "z": -float(at[1]),
			"Y": _yaw(float(h.get("faces", 180.0))), "w": float(size[0]), "d": float(size[1]),
			"storeys": int(h.get("storeys", 2)), "plaster": int(h.get("plaster", 0)), "timber": bool(h.get("timber", false)),
			"eaves": bool(h.get("eaves", false)), "shop": bool(h.get("shop", false)),
			"shutters": bool(h.get("shutters", false)), "seed": int(h.get("seed", 0)), "open": bool(h.get("open", false)),
			"hollow": bool(h.get("hollow", false)), "back_door": float(h.get("back_door", NAN)), "claws": bool(h.get("claws", false)),
			"shuts": bool(h.get("shuts", false)), "kind": str(h.get("kind", "house")), "peak": bool(h.get("peak", false))})
	return out

## The concept's row(): terraced houses along one side of a street.
static func _row(r: Dictionary) -> Array:
	var from: Array = r["from"]
	var to: Array = r["to"]
	var x0 := float(from[0])
	var z0 := -float(from[1])
	var x1 := float(to[0])
	var z1 := -float(to[1])
	var side := float(r.get("side", 1))
	var setback := float(r.get("depth", 4.0))
	var s1 := float(r["s1"])
	var seed := int(r["seed"])
	var shops := float(r.get("shops", SHOPS))
	var first: Dictionary = r.get("first", {})
	var over: Dictionary = r.get("over", {})
	var length := Vector2(x1 - x0, z1 - z0).length()
	var dx := (x1 - x0) / length
	var dz := (z1 - z0) / length
	var nx := dz * side
	var nz := -dx * side
	var yaw := atan2(-nx, -nz)
	var out := []
	var s := float(r["s0"])
	var k := 0
	while s < s1 - 4.0:
		var h := concept_hash(seed, k, 3)
		var w := 6.0 + concept_hash(seed, k, 1) * 3.2
		var ov: Dictionary = over.get(str(k), {})
		if ov.has("w"):
			w = float(ov["w"])
		elif s + w > s1:
			w = s1 - s
		if w < 4.5:
			break
		var d := 9.0 + concept_hash(seed, k, 2) * 2.5
		if ov.has("d"):
			d = float(ov["d"])
		var c := s + w * 0.5
		var house := {"id": "row%d_%d" % [seed, k], "x": x0 + dx * c + nx * (setback + d * 0.5),
			"z": z0 + dz * c + nz * (setback + d * 0.5), "Y": yaw, "w": w, "d": d,
			"storeys": 2 + (1 if concept_hash(seed, k, 4) > 0.45 else 0) + (1 if concept_hash(seed, k, 9) > 0.92 else 0),
			"plaster": ROW_PLASTER[int(floor(concept_hash(seed, k, 5) * ROW_PLASTER.size()))],
			"timber": h < 0.5, "eaves": h > 0.78, "shop": concept_hash(seed, k, 6) < shops,
			"shutters": concept_hash(seed, k, 7) < 0.5, "seed": seed * 31 + k, "open": false}
		if k == 0:
			for key: String in first:
				house[key] = first[key]
		for key: String in ov:
			if key != "w" and key != "d":
				house[key] = ov[key]
		out.append(house)
		s += w + (0.6 if concept_hash(seed, k, 8) < 0.3 else 0.0)
		k += 1
	return out

## The concept's yaw for a front facing the bearing `faces` (deg clockwise from north).
static func _yaw(faces: float) -> float:
	return deg_to_rad(180.0 - faces)

## The bearing a front faces for the concept's yaw `y`.
static func _faces(y: float) -> float:
	return fposmod(180.0 - rad_to_deg(y), 360.0)

## A variety in 0..1 from a seed.
static func _variety(seed: int) -> float:
	return fposmod(float(seed) * 0.6180339887, 1.0)

## The lowest ground under a footprint centred at the concept's (x, z), `half`
## (width, depth) turned by the concept's yaw `y`.
static func _foot(t: _Town, x: float, z: float, half: Vector2, y: float) -> float:
	return PlaceField.lowest_ground(t.place, t.terrain, x, -z, half, -rad_to_deg(y), false)

## The highest ground under the same footprint (`_foot`'s mirror).
static func _peak(t: _Town, x: float, z: float, half: Vector2, y: float) -> float:
	var on := PlaceField.ground_fn(t.place, t.terrain)
	var turn := -y
	var hi := -INF
	var nx := 8
	var ny := 8
	for i in nx + 1:
		for j in ny + 1:
			var e := -half.x + 2.0 * half.x * i / nx
			var n := -half.y + 2.0 * half.y * j / ny
			hi = maxf(hi, (on.call(x + e * cos(turn) + n * sin(turn), -z - e * sin(turn) + n * cos(turn)) as Vector3).y)
	return hi

## The frame TownHouse wants (its front's foot centre, the front toward -z) for a
## building `depth` deep whose concept centre is (x, foot, z), turned `y`.
static func _front(x: float, foot: float, z: float, y: float, depth: float) -> Transform3D:
	var turn := Basis(Vector3.UP, y)
	return Transform3D(Basis(Vector3.UP, y + PI), Vector3(x, foot, z) + turn * Vector3(0, 0, depth * 0.5))

static func _piece(kind: String, id: String, open: bool, x: float, z: float, half: Vector2, y: float, foot: float) -> Dictionary:
	return {"kind": kind, "id": id, "open": open, "at": Vector2(x, -z), "half": half, "faces": _faces(y), "foot": foot}

static func _add_solids(t: _Town, shapes: Array[CollisionShape3D]) -> void:
	for c in shapes:
		if t.solids == null:
			c.free()
		else:
			t.solids.add_child(c)

## One house: its shell, its solids, its bulbs (roofline, door arch, candles).
static func _house(t: _Town, h: Dictionary) -> Dictionary:
	var x: float = h["x"]
	var z: float = h["z"]
	var y: float = h["Y"]
	var w: float = h["w"]
	var d: float = h["d"]
	var storeys: int = h["storeys"]
	var seed: int = h["seed"]
	var open: bool = h["open"]
	var variety := _variety(seed)
	var size := Vector3(w, TownHouse.GROUND + TownHouse.UPPER * (storeys - 1), d)
	var foot := _foot(t, x, z, Vector2(w, d) * 0.5, y)
	# A house that stands on the highest of sloping ground (a bank, the world's curve far from the place's
	# middle) is sunk into it by a deeper plinth, so no ground rises through its floor.
	var sink := 0.0
	if bool(h.get("peak", false)):
		var high := _peak(t, x, z, Vector2(w, d) * 0.5, y) + 0.1
		sink = high - foot + 0.1
		foot = high
	await _pause(t)
	var f := _front(x, foot, z, y, d)
	var shuts: bool = bool(h.get("shuts", false))
	var dark := t.attack and ((not open and concept_hash(seed, 41) < DARK_HOUSE) or shuts)
	var dead := t.attack and (dark or concept_hash(seed, 42) < DEAD_HOUSE_BULBS)
	var marks := &""
	if t.attack and bool(h.get("claws", false)):
		marks = &"claws"
	elif t.attack and not open:
		if concept_hash(seed, 52) < CLAWS:
			marks = &"claws"
		elif concept_hash(seed, 53) < PLANKS / (1.0 - CLAWS):
			marks = &"planks"
	var opts := {&"storeys": storeys, &"timber": h["timber"], &"shop": h["shop"],
		&"plaster": KerzentalPalette.PLASTER[int(h["plaster"])], &"open": open, &"dark": dark,
		&"boarded": BOARDED if dark else 0.0, &"door_marks": marks, &"eaves": h["eaves"], &"shutters": h["shutters"],
		&"hollow": bool(h.get("hollow", false)), &"back_door": float(h.get("back_door", NAN)), &"sink": sink}
	t.stage = "house-body"
	await TownHouse.house(t.kit, f, size, variety, opts, t.pause)
	t.stage = "house-shapes-" + str(storeys)
	_add_solids(t, TownHouse.house_shapes(f, size, variety, opts))
	if open:
		var room := StringName(str(h["id"]))
		await _room(t, room if KerzentalRooms.HOUSE_ROOMS.has(room) else &"home", f, d)
	await _pause(t)
	_house_bulbs(t, f, size, storeys, bool(h["timber"]), bool(h["eaves"]), bool(h["shop"]), variety, seed, dead)
	return _piece(str(h.get("kind", "house")), str(h["id"]), open, x, z, Vector2(w, d) * 0.5, y, foot)

## A house's bulbs: its roofline string (multicoloured on 90%), the arch over its
## door, candle arches on some ground-floor sills (not a shop's).
static func _house_bulbs(t: _Town, f: Transform3D, size: Vector3, storeys: int, timber: bool, eaves: bool, shop: bool,
		variety: float, seed: int, dead: bool) -> void:
	var w := size.x
	var d := size.z
	var jet := TownHouse.JETTY if timber and not eaves else 0.0
	var roof := ChristmasLooks.roofline(f, w, d, size.y, eaves, d * 0.5 + jet * (storeys - 1), variety)
	var multi := concept_hash(seed, 32) < 0.9
	t.bulbs(&"houses", roof, ChristmasLooks.multi(roof.size(), 3 if eaves else 0) if multi
		else ChristmasLooks.uniform(roof.size(), KerzentalPalette.WINDOW_GLOW), dead)
	var door := TownHouse.door_x(size, variety)
	var arch := ChristmasLooks.arch(f * InteriorKit.at(Vector3(door, 0, 0)))
	t.bulbs(&"houses", arch, ChristmasLooks.multi(arch.size()), dead)
	if shop:
		return
	var bays := maxi(2, int(floor((w - 0.6) / TownHouse.BAY)))
	var bay := w / bays
	for i in bays:
		var bx := w * 0.5 - bay * (i + 0.5)
		if absf(bx - door) < 0.01 or concept_hash(seed, i, 21) >= 0.35:
			continue
		var sill := ChristmasLooks.candles(f * InteriorKit.at(Vector3(bx, TownHouse.SILL, 0)))
		t.bulbs(&"houses", sill, ChristmasLooks.uniform(sill.size(), KerzentalPalette.WINDOW_GLOW), dead)

## The church: open, its tower to the street.
static func _church(t: _Town, c: Dictionary) -> Dictionary:
	var at: Array = c["at"]
	var x := float(at[0])
	var z := -float(at[1])
	var y := _yaw(float(c.get("faces", 180.0)))
	var back := TownLandmarks.NAVE.z * 0.5
	var front := TownLandmarks.CHURCH_FRONT
	var half := Vector2(TownLandmarks.NAVE.x * 0.5, (front + back) * 0.5)
	var mid := Basis(Vector3.UP, y) * Vector3(0, 0, (front - back) * 0.5)
	var foot := _foot(t, x + mid.x, z + mid.z, half, y)
	await _pause(t)
	var f := _front(x, foot, z, y, front * 2.0)
	var variety := _variety(int(c.get("seed", 0)))
	await TownLandmarks.church(t.kit, f, variety, {}, t.pause)
	_add_solids(t, TownLandmarks.church_shapes(f, variety, {}))
	await _room(t, &"church", f)
	return _piece("church", "church", true, x + mid.x, z + mid.z, half, y, foot)

## The inn or the Rathaus (both open houses with their own dressing).
static func _hall(t: _Town, which: String, c: Dictionary) -> Dictionary:
	var at: Array = c["at"]
	var x := float(at[0])
	var z := -float(at[1])
	var y := _yaw(float(c.get("faces", 180.0)))
	var size: Vector3 = TownLandmarks.INN if which == "inn" else TownLandmarks.RATHAUS
	var seed := int(c.get("seed", 0))
	var variety := _variety(seed)
	var foot := _foot(t, x, z, Vector2(size.x, size.z) * 0.5, y)
	await _pause(t)
	var f := _front(x, foot, z, y, size.z)
	if which == "inn":
		await TownLandmarks.inn(t.kit, f, variety, {}, t.pause)
		_add_solids(t, TownLandmarks.inn_shapes(f, variety, {}))
		await _room(t, &"inn", f)
		var strand := TownLandmarks.inn_bulbs(f)
		t.bulbs(&"houses", strand, ChristmasLooks.multi(strand.size()), false)
		_house_bulbs(t, f, size, 3, true, true, false, variety, seed, false)
	else:
		t.mast_top = await TownLandmarks.rathaus(t.kit, f, variety, {}, t.pause)
		_add_solids(t, TownLandmarks.rathaus_shapes(f, variety, {}))
		await _room(t, &"rathaus", f)
		_house_bulbs(t, f, size, 3, false, false, false, variety, seed, false)
	return _piece(which, which, true, x, z, Vector2(size.x, size.z) * 0.5, y, foot)

## A gate tower over a fork's end.
static func _gate(t: _Town, g: Dictionary, i: int) -> Dictionary:
	var at: Array = g["at"]
	var x := float(at[0])
	var z := -float(at[1])
	var y := _yaw(float(g.get("faces", 180.0)))
	var s := TownHouse.TOWER
	var foot := _foot(t, x, z, Vector2(s, s) * 0.5, y)
	await _pause(t)
	var f := _front(x, foot, z, y, s)
	var variety := _variety(int(g.get("seed", i)))
	await TownHouse.gate_tower(t.kit, f, variety, {}, t.pause)
	_add_solids(t, TownHouse.gate_tower_shapes(f, variety, {}))
	return _piece("gate", "gate_%d" % i, false, x, z, Vector2(s, s) * 0.5, y, foot)

## The cobbled streets (the concept's buildStreets): a strip of faces on the ground
## each, cobbles down the middle, trodden snow along the edges; `Shells/Streets`.
static func _streets(t: _Town) -> void:
	var holder := Node3D.new()
	holder.name = "Streets"
	t.pending.append(holder)
	t.streets = holder
	var kit := OasisLooks.kit_under(holder)
	var snow: Color = SpacePalette.WORLDS[SpacePalette.SNOW_PALETTE][&"track"]
	var streets: Array = t.layout.get("streets", [])
	for si in streets.size():
		var st: Array = streets[si]
		var a := Vector2(float(st[0]), float(st[1]))
		var b := Vector2(float(st[2]), float(st[3]))
		var width := float(st[4])
		var run := b - a
		var length := run.length()
		var along := run / length
		var across := Vector2(along.y, -along.x)
		var nl := maxi(1, ceili(length / STREET_CELL))
		var na := maxi(6, roundi(width / STREET_ACROSS))
		var lift := STREET_LIFT + si * STREET_STEP
		var grid: Array[PackedVector3Array] = []
		for i in nl + 1:
			if not await _pause(t):
				return
			var line := PackedVector3Array()
			for j in na + 1:
				var p := a + along * (length * i / nl) + across * ((float(j) / na - 0.5) * width)
				var g: Vector3 = t.ground.call(p.x, p.y)
				line.append(g + Vector3(0, lift, 0))
			grid.append(line)
		for i in nl:
			for j in na:
				var colour := snow
				if j > 0 and j < na - 1:
					colour = SpacePalette.shade(KerzentalPalette.COBBLE, int(concept_hash(si * 977 + i, j, 13) * 3.0) % 3)
				var p00 := grid[i][j]
				var p10 := grid[i + 1][j]
				var p01 := grid[i][j + 1]
				var p11 := grid[i + 1][j + 1]
				var n := (p10 - p00).cross(p01 - p00).normalized()
				if n.y < 0.0:
					n = -n
				kit.tri(InteriorKit.Batch.SOLID, p00, p10, p11, n, InteriorKit.solid(colour))
				kit.tri(InteriorKit.Batch.SOLID, p00, p11, p01, n, InteriorKit.solid(colour))
			if not await _pause(t):
				return
	t.kit = kit
	_commit(t)

# --- the dressing -------------------------------------------------------------

## Everything the state changes, into `Dressing`: one kit for its solids, one
## MultiMesh of bulbs a kind, one StaticBody3D for its solids. Its meta:
## `barricades` (their ids), `tree_down`, `track_posts`, `track_lanterns`.
static func _dressing(t: _Town) -> void:
	var holder := Node3D.new()
	holder.name = "Dressing"
	t.pending.append(holder)
	t.dressing = holder
	t.kit = null
	var solids := StaticBody3D.new()
	solids.name = "Solids"
	solids.collision_layer = BodyProxy.LAYER
	solids.collision_mask = 0
	holder.add_child(solids)
	t.solids = solids
	t.stage = "market"
	_next_kit(t, holder)
	await _market(t, holder)
	t.stage = "lanterns"
	if t.dead:
		return
	_next_kit(t, holder)
	await _lanterns(t)
	if t.dead:
		return
	t.stage = "strands"
	await _strands(t)
	t.stage = "arches"
	if t.dead:
		return
	await _arches(t)
	if t.dead:
		return
	t.stage = "barricades"
	_next_kit(t, holder)
	var barricades := []
	if t.attack:
		var list: Array = t.layout.get("barricades", [])
		for i in list.size():
			var b: Dictionary = list[i]
			var at: Array = b["at"]
			var g: Vector3 = t.ground.call(float(at[0]), float(at[1]))
			var f := Transform3D(Basis(Vector3.UP, _yaw(float(b.get("faces", 180.0)))), g)
			var opts := {&"span": float(b.get("span", TownLandmarks.SPAN))}
			TownLandmarks.barricade(t.kit, f, 0.17 + 0.29 * i, opts)
			_add_solids(t, TownLandmarks.barricade_shapes(f, 0.17 + 0.29 * i, opts))
			barricades.append("barricade_%d" % i)
			if not await _pause(t):
				return
		var trails: Array = t.layout.get("hoof_trails", [])
		for k in trails.size():
			await _hoof_trail(t, trails[k], k + 1)
			if t.dead:
				return
	holder.set_meta(&"barricades", barricades)
	t.stage = "track"
	_next_kit(t, holder)
	await _track(t, holder)
	t.stage = "commit"
	if t.dead:
		return
	_commit(t)
	t.stage = "bulbs"
	for kind: StringName in t.points:
		var pts: PackedVector3Array = t.points[kind]
		var cols: PackedColorArray = t.colours[kind]
		for from in range(0, pts.size(), BULB_CHUNK):
			if not await _pause(t):
				return
			var to := mini(from + BULB_CHUNK, pts.size())
			var mm := ChristmasLooks.bulbs(pts.slice(from, to), cols.slice(from, to))
			mm.name = "Bulbs_%s" % kind if from == 0 else "Bulbs_%s_%d" % [kind, from / BULB_CHUNK]
			mm.layers = OasisLooks.WORLD_LAYER
			holder.add_child(mm)

## Commits the open kit, timing it (`t.commit_us` keeps the longest).
static func _commit(t: _Town) -> void:
	if t.kit == null:
		return
	var t0 := Time.get_ticks_usec()
	t.kit.commit()
	t.commit_us = maxi(t.commit_us, Time.get_ticks_usec() - t0)

## Commits the dressing's open kit (a commit is one piece of work, so it is done a
## part at a time) and opens the next in its own `Part<n>` under `holder`.
static func _next_kit(t: _Town, holder: Node3D) -> void:
	_commit(t)
	var part := Node3D.new()
	part.name = "Part%d" % holder.get_child_count()
	holder.add_child(part)
	t.kit = OasisLooks.kit_under(part)

## The market: the big tree with stalls round it, the small tree and the snowman.
static func _market(t: _Town, holder: Node3D) -> void:
	var down := false
	var tree: Dictionary = t.layout.get("tree", {})
	if not tree.is_empty():
		var at: Array = tree["at"]
		var scale := float(tree.get("scale", 1.75))
		down = t.attack
		var f := Transform3D(Basis.IDENTITY, t.ground.call(float(at[0]), float(at[1])))
		var pts := await ChristmasLooks.market_tree(t.kit, f, scale, int(tree.get("bulbs", 420)), down, t.pause)
		t.bulbs(&"tree", pts, ChristmasLooks.multi(pts.size()), false)
		if down:
			_fallen_solid(t, f, scale)
		else:
			_box_solid(t, f, Vector3(0, 1.5, 0), Vector3(1.2, 3.0, 1.2) * scale)
	holder.set_meta(&"tree_down", down)
	var small: Dictionary = t.layout.get("small_tree", {})
	if not small.is_empty():
		var at: Array = small["at"]
		var scale := float(small.get("scale", 0.75))
		var dark := t.attack and concept_hash(float(at[0]), -float(at[1]), 55) < DARK_TREE
		var f := Transform3D(Basis.IDENTITY, t.ground.call(float(at[0]), float(at[1])))
		var pts := await ChristmasLooks.market_tree(t.kit, f, scale, 0 if dark else int(small.get("bulbs", 90)), false, t.pause)
		t.bulbs(&"tree", pts, ChristmasLooks.multi(pts.size()), false)
		_box_solid(t, f, Vector3(0, 1.0, 0), Vector3(1.2, 2.0, 1.2) * scale)
	var stalls: Array = t.layout.get("stalls", [])
	for i in stalls.size():
		var s: Dictionary = stalls[i]
		var at: Array = s["at"]
		var seed := int(s.get("seed", i))
		var smashed := t.attack and concept_hash(seed, 9) < SMASHED
		var f := Transform3D(Basis(Vector3.UP, _yaw(float(s.get("faces", 180.0))) + PI), t.ground.call(float(at[0]), float(at[1])))
		var pts := ChristmasLooks.stall(t.kit, f, _variety(seed + 11), smashed)
		t.bulbs(&"stalls", pts, ChristmasLooks.multi(pts.size(), seed), false)
		_box_solid(t, f, Vector3(0, 0.5, 0), Vector3(3.2, 1.0, 2.0))
		if not await _pause(t):
			return
	var sm: Dictionary = t.layout.get("snowman", {})
	if not sm.is_empty():
		var at: Array = sm["at"]
		var f := Transform3D(Basis(Vector3.UP, _yaw(float(sm.get("faces", 180.0)))), t.ground.call(float(at[0]), float(at[1])))
		ChristmasLooks.snowman(t.kit, f, t.attack)
		_box_solid(t, f, Vector3(0, 0.7, 0), Vector3(1.2, 1.4, 1.2))

## The thrown-down market tree's trunk: a long thin box along its laid-down axis (the tree's own lean).
static func _fallen_solid(t: _Town, f: Transform3D, scale: float) -> void:
	var lean := Basis(Vector3.RIGHT, ChristmasLooks.DOWN_PITCH) * Basis(Vector3.BACK, ChristmasLooks.DOWN_ROLL)
	var length := ChristmasLooks.FRIENDLY_FIR_HEIGHT * scale * 0.7
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.2 * scale, length, 1.2 * scale)
	var c := CollisionShape3D.new()
	c.shape = shape
	c.name = "FallenTree"
	c.transform = f * Transform3D(lean, lean * Vector3(0, length * 0.5, 0))
	t.solids.add_child(c)

## A box solid of `size` at `at` in `f` (nothing when `size` is zero).
static func _box_solid(t: _Town, f: Transform3D, at: Vector3, size: Vector3) -> void:
	if size == Vector3.ZERO:
		return
	var shape := BoxShape3D.new()
	shape.size = size
	var c := CollisionShape3D.new()
	c.shape = shape
	c.transform = f * InteriorKit.at(at)
	t.solids.add_child(c)

## The street lanterns, lit (glass and a spiral of bulbs) or, under attack, some dark.
static func _lanterns(t: _Town) -> void:
	for at: Array in t.layout.get("lanterns", []):
		if not await _pause(t):
			return
		var e := float(at[0])
		var n := float(at[1])
		var lit := not (t.attack and concept_hash(e, -n, 54) < DARK_LANTERN)
		var f := Transform3D(Basis.IDENTITY, t.ground.call(e, n))
		var pts := ChristmasLooks.lantern(t.kit, f, fposmod(e * 0.173 + n * 0.291, 1.0), lit, KerzentalPalette.LAMP_GLOW)
		t.bulbs(&"lanterns", pts, ChristmasLooks.multi(pts.size()), false)
		_box_solid(t, f, Vector3(0, 1.6, 0), Vector3(0.3, 3.2, 0.3))

## Strings of lights across the streets and from the tree's top over the square.
static func _strands(t: _Town) -> void:
	for s: Array in t.layout.get("strands", []):
		if not await _pause(t):
			return
		var a: Vector3 = t.ground.call(float(s[0]), float(s[1])) + Vector3(0, float(s[2]), 0)
		var b: Vector3 = t.ground.call(float(s[3]), float(s[4])) + Vector3(0, float(s[5]), 0)
		var dead := t.attack and concept_hash(float(s[0]) * 7.0 - float(s[1]), float(s[3]) * 3.0 - float(s[4]), 56) < DEAD_STRAND
		var pts := ChristmasLooks.strand(a, b, SAG.x * a.distance_to(b) + SAG.y, 0.0)
		t.bulbs(&"strands", pts, ChristmasLooks.multi(pts.size()), dead)

## The light arches over the ways in: two iron posts and an arc of bulbs.
static func _arches(t: _Town) -> void:
	var iron := InteriorKit.solid(KerzentalPalette.DARK)
	for a: Dictionary in t.layout.get("arches", []):
		if not await _pause(t):
			return
		var at: Array = a["at"]
		var e := float(at[0])
		var n := float(at[1])
		var span := float(a.get("span", 8.0))
		var f := Transform3D(Basis(Vector3.UP, _yaw(float(a.get("faces", 180.0)))), t.ground.call(e, n))
		var dead := t.attack and concept_hash(e, -n, 57) < DARK_ARCH
		for sg in [-1.0, 1.0]:
			t.kit.box(InteriorKit.Batch.SOLID, f * InteriorKit.at(Vector3(sg * span * 0.5, ARCH_POST.x * 0.5, 0)),
				Vector3(ARCH_POST.y, ARCH_POST.x, ARCH_POST.y), iron)
			_box_solid(t, f, Vector3(sg * span * 0.5, ARCH_POST.x * 0.5, 0), Vector3(0.3, ARCH_POST.x, 0.3))
		var pts := PackedVector3Array()
		for i in ARCH_BULBS + 1:
			var ang := PI * i / ARCH_BULBS
			pts.append(f * Vector3(cos(ang) * span * 0.5, ARCH_POST.x + sin(ang) * ARCH_RISE, 0))
		t.bulbs(&"arches", pts, ChristmasLooks.multi(pts.size()), dead)

## A hoof trail along its points ([east, north] each), a few metres a piece so it
## keeps to the ground.
static func _hoof_trail(t: _Town, points: Array, seed: int) -> void:
	for i in points.size() - 1:
		if not await _pause(t):
			return
		var a := Vector2(float(points[i][0]), float(points[i][1]))
		var b := Vector2(float(points[i + 1][0]), float(points[i + 1][1]))
		var pieces := maxi(1, ceili(a.distance_to(b) / 4.6))
		for k in pieces:
			var p: Vector2 = a.lerp(b, float(k) / pieces)
			var q: Vector2 = a.lerp(b, float(k + 1) / pieces)
			ChristmasLooks.hoof_trail(t.kit, t.ground.call(p.x, p.y), t.ground.call(q.x, q.y),
				fposmod(seed * 0.37 + i * 0.11 + k * 0.053, 1.0))
			if not await _pause(t):
				return

## The forest track's old posts (every `posts` m from POST_FROM, either side in
## turn), a lantern on each for its first `lanterns_for` m, lit when restored (and
## under attack only near the town).
static func _track(t: _Town, holder: Node3D) -> void:
	var track: Dictionary = t.layout.get("track", {})
	var posts := 0
	var lanterns := 0
	if not track.is_empty():
		var from: Array = track["from"]
		var b := deg_to_rad(float(track.get("bearing", 0.0)))
		var along := Vector2(sin(b), cos(b))
		var across := Vector2(cos(b), -sin(b))
		var step := float(track.get("posts", 28.0))
		var lit_to := float(track.get("lanterns_for", 0.0))
		var length := float(track.get("length", 0.0))
		var timber := InteriorKit.solid(KerzentalPalette.TIMBER)
		var wood := InteriorKit.solid(KerzentalPalette.WOOD)
		var s := POST_FROM
		var i := 0
		while s < length:
			if not await _pause(t):
				return
			var p := Vector2(float(from[0]), float(from[1])) + along * s + across * (POST_SIDE if i % 2 == 1 else -POST_SIDE)
			var turn := -b + (concept_hash(i, 64) - 0.5) * 0.3
			var f := Transform3D(Basis(Vector3.UP, turn), t.ground.call(p.x, p.y))
			var lean := Basis(Vector3.BACK, (concept_hash(i, 65) - 0.5) * 0.25)
			t.kit.box(InteriorKit.Batch.SOLID, f * Transform3D(lean, Vector3(0, POST.y * 0.5 - 0.2, 0)), POST, timber)
			t.kit.box(InteriorKit.Batch.SOLID, f * InteriorKit.at(Vector3(0.15, 1.25, 0)), POST_ARM, wood)
			_box_solid(t, f, Vector3(0, 0.6, 0), Vector3(0.3, 1.2, 0.3))
			if s < lit_to:
				var lit := not (t.attack and s > POST_LIT_TO)
				var glass := f * InteriorKit.at(Vector3(0, 1.5 + POST_GLASS.y * 0.5, 0))
				if lit:
					t.kit.box(InteriorKit.Batch.GLOW, glass, POST_GLASS, InteriorKit.lit(KerzentalPalette.LAMP_GLOW, GLASS_ENERGY))
				else:
					t.kit.box(InteriorKit.Batch.SOLID, glass, POST_GLASS, InteriorKit.solid(KerzentalPalette.DEAD_GLASS))
				lanterns += 1
			posts += 1
			s += step
			i += 1
	holder.set_meta(&"track_posts", posts)
	holder.set_meta(&"track_lanterns", lanterns)

# --- the lights ---------------------------------------------------------------

## The layout's real lights (the first MAX_LIGHTS), into `Lights`; under attack about
## half the warm ones and nine in ten of the coloured are not made.
static func _lights(t: _Town) -> void:
	var holder := Node3D.new()
	holder.name = "Lights"
	t.pending.append(holder)
	t.lights = holder
	var list: Array = t.layout.get("lights", [])
	for i in mini(list.size(), MAX_LIGHTS):
		var l: Dictionary = list[i]
		var at: Array = l["at"]
		var kind := str(l.get("colour", "warm"))
		var e := float(at[0])
		var n := float(at[1])
		if t.attack and concept_hash(e, -n, 58) < (WARM_OFF if kind == "warm" else COLOUR_OFF):
			continue
		var light := OmniLight3D.new()
		light.name = "Light%d" % i
		light.position = (t.ground.call(e, n) as Vector3) + Vector3(0, float(at[2]), 0)
		light.light_color = _light_colour(kind)
		light.light_energy = float(l.get("energy", 1.0))
		light.omni_range = float(l.get("range", 12.0))
		light.shadow_enabled = false
		light.light_cull_mask = OasisLooks.WORLD_LAYER
		holder.add_child(light)

static func _light_colour(kind: String) -> Color:
	match kind:
		"red":
			return KerzentalPalette.BULBS[0]
		"green":
			return KerzentalPalette.BULBS[2]
		"blue":
			return KerzentalPalette.BULBS[3]
	return KerzentalPalette.LAMP_GLOW

static var _beacon_cache: SphereMesh

static func _beacon_mesh() -> SphereMesh:
	if _beacon_cache != null:
		return _beacon_cache
	var m := StandardMaterial3D.new()
	m.resource_name = "KerzentalBeacon"
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = KerzentalPalette.BULBS[0]
	m.emission_enabled = true
	m.emission = KerzentalPalette.BULBS[0]
	m.emission_energy_multiplier = BEACON_ENERGY
	var s := SphereMesh.new()
	s.radius = BEACON_RADIUS
	s.height = BEACON_RADIUS * 2.0
	s.radial_segments = 8
	s.rings = 4
	s.material = m
	_beacon_cache = s
	return s

## The beacon: shown on the first BLINK_ON ms of each BLINK_MS (posmod of the clock).
class Blinker extends MeshInstance3D:
	func _process(_delta: float) -> void:
		visible = KerzentalBuild.beacon_lit(Time.get_ticks_msec())

## What a build carries: its node, ground, layout, state, the kit and solids being
## built into, the bulbs by kind and the mast's top.
class _Town:
	var node: Node3D
	var terrain: WorldTerrain
	var place: PlaceDesign
	var layout: Dictionary
	var attack: bool
	var ground: Callable
	var kit: InteriorKit
	var solids: StaticBody3D
	var points := {}
	var colours := {}
	var mast_top := Vector3.ZERO
	var _counted := 0
	## The build in progress: the pieces made so far, detached until all stand,
	## its frame budget (microseconds, 0 for no limit) and where the frame began,
	## its generation (a newer build of the node ends this one) and whether it has.
	var look: Node3D
	## The four rooms (null on a repaint: the rooms stay).
	var rooms: Node3D
	var streets: Node3D
	var dressing: Node3D
	var lights: Node3D
	var pieces := []
	var pending: Array[Node] = []
	var budget_us := 0
	var mark := 0
	var gen := 0
	var dead := false
	var worst_us := 0
	var commit_us := 0
	var pause: Callable
	var stage := ""
	var worst_stage := ""

	func _init(n: Node3D, t: WorldTerrain, p: PlaceDesign, l: Dictionary, a: bool) -> void:
		node = n
		terrain = t
		place = p
		layout = l
		attack = a
		ground = PlaceField.ground_fn(p, t)
		pause = func() -> bool:
			return await KerzentalBuild._pause(self)

	## Bulbs of `kind` at `pts` in `cols`; none when `dead`, and under attack about
	## one in five out anyway (the concept's bulb()).
	func bulbs(kind: StringName, pts: PackedVector3Array, cols: PackedColorArray, dead: bool) -> void:
		# Packed arrays are copied on write: take them out, add to them, put them back.
		var p: PackedVector3Array = points.get(kind, PackedVector3Array())
		var c: PackedColorArray = colours.get(kind, PackedColorArray())
		points.erase(kind)
		colours.erase(kind)
		for i in pts.size():
			_counted += 1
			if dead:
				continue
			if attack and KerzentalBuild.concept_hash(_counted, 97) < KerzentalBuild.BULB_OUT:
				continue
			p.append(pts[i])
			c.append(cols[i % cols.size()])
		points[kind] = p
		colours[kind] = c
