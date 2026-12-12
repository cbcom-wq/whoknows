extends GutTest

## Kerzental on Kindl (Kerzental plan, Task 10; docs/superpowers/specs/2026-12-11-kindl-village-design.md
## §6): the town built from data/places/kerzental.json by KerzentalBuild, in a bare node in the place's
## frame, both states. Built once for the file (a town is a second or so of work), each state in its node.

const POSTS_FROM := 15.0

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

func _pieces(node: Node3D) -> Array:
	return node.get_node("Shells").get_meta(&"pieces", [])

func _of_kind(node: Node3D, kind: String) -> Array:
	return _pieces(node).filter(func(p: Dictionary) -> bool: return p["kind"] == kind)

## The real lights now shining (a room's lamps are asleep until a camera is near).
func _lights(node: Node) -> Array:
	var out := []
	for c in node.find_children("*", "Light3D", true, false):
		if (c is OmniLight3D or c is SpotLight3D) and (c as Light3D).visible and not _in_a_sleeping_set(c):
			out.append(c)
	return out

## Light under a hidden set of a room (the other state's) does not shine.
func _in_a_sleeping_set(n: Node) -> bool:
	var p := n.get_parent()
	while p != null:
		if p is Node3D and not (p as Node3D).visible:
			return true
		p = p.get_parent()
	return false

func _bulbs(node: Node3D) -> int:
	var n := 0
	for c in node.find_children("*", "MultiMeshInstance3D", true, false):
		n += (c as MultiMeshInstance3D).multimesh.instance_count
	return n

func _glow_vertices(node: Node3D) -> int:
	var n := 0
	for c in node.get_node("Shells").find_children("DressingGlow", "MeshInstance3D", true, false):
		var m: Mesh = (c as MeshInstance3D).mesh
		for s in m.get_surface_count():
			n += (m.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	return n

## The concept's corners of a footprint: centre (east, north), half (width, depth), front facing `faces`.
func _corners(p: Dictionary) -> Array[Vector2]:
	var c: Vector2 = p["at"]
	var half: Vector2 = p["half"]
	var a := deg_to_rad(float(p["faces"]))
	var front := Vector2(sin(a), cos(a))
	var side := Vector2(front.y, -front.x)
	var out: Array[Vector2] = []
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			out.append(c + side * half.x * sx + front * half.y * sz)
	out.append(c)
	return out

func test_hash_is_the_concepts():
	# Values from the concept's own hash() (docs/concepts/kindl-village/index.html), run in node.
	assert_almost_eq(KerzentalBuild.concept_hash(11, 0, 3), 0.6178362055, 1e-9)
	assert_almost_eq(KerzentalBuild.concept_hash(-3.6, -76, 54), 0.6256908351, 1e-9)
	assert_almost_eq(KerzentalBuild.concept_hash(341, 41), 0.5054908572, 1e-9)
	assert_almost_eq(KerzentalBuild.concept_hash(2000000000, -2000000000, 7), 0.9578181731, 1e-9)
	assert_almost_eq(KerzentalBuild.concept_hash(0, 0), 0.6285668276, 1e-9)

func test_kerzental_has_three_streets_and_six_open_buildings():
	var names: Dictionary = _layout["street_names"]
	assert_eq(names.keys().size(), 3)
	for n in ["Hauptstrasse", "Hintergasse", "Seestrasse"]:
		assert_true(names.has(n), n)
		assert_between(int(names[n]), 0, (_layout["streets"] as Array).size() - 1, n)
	var open := _pieces(_restored).filter(func(p: Dictionary) -> bool: return p["open"])
	var kinds := open.map(func(p: Dictionary) -> String: return "%s:%s" % [p["kind"], p["id"]])
	kinds.sort()
	assert_eq(kinds, ["church:church", "house:gasthof", "house:home", "inn:inn", "rathaus:rathaus", "spa:badehaus"])

func test_houses_are_the_concepts_seventy_six():
	# The concept's buildVillage lays 74 houses in its rows and two one-offs (run in node); the Gasthof (Task 12a) replaces row 23's first house, so the count holds; the spec's
	# "30-40" undercounts the approved concept, whose rows are the layout (spec §6.1).
	assert_eq(_of_kind(_restored, "house").size(), 76)
	var closed := _of_kind(_restored, "house").filter(func(p: Dictionary) -> bool: return not p["open"])
	assert_eq(closed.size(), 74, "74 front-only houses; the other two are the home and the Gasthof")
	var inn_ids := _of_kind(_restored, "house").filter(func(p: Dictionary) -> bool: return p["open"]).map(func(p: Dictionary) -> String: return p["id"])
	inn_ids.sort()
	assert_eq(inn_ids, ["gasthof", "home"])
	assert_false(_of_kind(_restored, "house").any(func(p: Dictionary) -> bool: return p["id"] == "row23_0"), "the Gasthof took row 23's first house")
	assert_eq(_of_kind(_restored, "gate").size(), 2)

func test_lights_are_at_most_12():
	var n := _lights(_restored.get_node("Lights")).size()
	assert_between(n, 1, 12)
	assert_eq(_lights(_restored).size(), n, "no other real light in the town")
	assert_lt(_lights(_attack).size(), n, "under attack some are out")

func test_every_piece_is_a_child_never_a_member():
	for node in [_restored, _attack]:
		for c in node.find_children("*", "", true, false):
			assert_false(c.is_in_group(Universe.EXTERIOR_SPACE), "%s is a member" % c.name)
			assert_false(c.is_in_group(Universe.HOLDS_SHIFT), "%s holds the shift" % c.name)

func test_the_town_has_its_parts():
	for n in ["Shells", "Dressing", "Lights", "Beacon"]:
		assert_not_null(_restored.get_node_or_null(n), n)
	var solids: StaticBody3D = _restored.get_node("Shells/Solids")
	assert_eq(solids.collision_layer, BodyProxy.LAYER)
	assert_gt(solids.get_child_count(), 76 * 5, "every shell's solids")

func test_no_house_stands_on_the_track_or_the_pad():
	var pad: Dictionary = _layout["pad"]
	var pad_at := Vector2(float(pad["at"][0]), float(pad["at"][1]))
	var track: Dictionary = _layout["track"]
	var from := Vector2(float(track["from"][0]), float(track["from"][1]))
	var b := deg_to_rad(float(track["bearing"]))
	var to := from + Vector2(sin(b), cos(b)) * float(track["length"])
	for p: Dictionary in _pieces(_restored):
		for c in _corners(p):
			var on := Geometry2D.get_closest_point_to_segment(c, from, to)
			assert_gt(c.distance_to(on), 4.0, "%s on the track" % p["id"])
			assert_gt(c.distance_to(pad_at), float(pad["radius"]), "%s on the pad" % p["id"])

func test_shells_stand_on_the_lowest_ground_under_them():
	var ground := PlaceField.ground_fn(_place, _terrain)
	for p: Dictionary in _pieces(_restored):
		var lo := INF
		var hi := -INF
		for c in _corners(p):
			var y := (ground.call(c.x, c.y) as Vector3).y
			lo = minf(lo, y)
			hi = maxf(hi, y)
		if p["id"] in ["gasthof", "badehaus"]:
			# These two stand on the highest ground under them, a deeper plinth sunk into the slope.
			assert_gte(float(p["foot"]), hi - 0.01, "%s: the ground rises through its floor" % p["id"])
			assert_lte(float(p["foot"]), hi + 0.5, "%s floats" % p["id"])
			continue
		assert_lte(float(p["foot"]), lo + 0.01, "%s floats" % p["id"])
		assert_gt(float(p["foot"]), lo - 1.0, "%s sunk" % p["id"])

func test_under_attack_windows_go_dark_and_the_dressing_turns():
	assert_lt(float(_glow_vertices(_attack)), _glow_vertices(_restored) * 0.8, "dark windows")
	assert_lt(float(_bulbs(_attack)), _bulbs(_restored) * 0.6, "most bulbs out")
	var barricades: Array = _attack.get_node("Dressing").get_meta(&"barricades", [])
	assert_eq(barricades.size(), 4)
	assert_eq((_restored.get_node("Dressing").get_meta(&"barricades", []) as Array).size(), 0)
	assert_true(_attack.get_node("Dressing").get_meta(&"tree_down", false))
	assert_false(_restored.get_node("Dressing").get_meta(&"tree_down", true))

func test_rebuild_dressing_keeps_the_solids():
	var node := Node3D.new()
	add_child_autofree(node)
	KerzentalBuild.build(node, _terrain, _place, _layout, false)
	var solids := node.get_node("Shells/Solids")
	var shapes := solids.get_child_count()
	var lit := _glow_vertices(node)
	KerzentalBuild.rebuild_dressing(node, _terrain, _place, _layout, true)
	await wait_process_frames(1)
	assert_eq(node.get_node("Shells/Solids"), solids, "the same body")
	assert_eq(solids.get_child_count(), shapes)
	assert_eq(node.get_children().filter(func(c: Node) -> bool: return c.name == &"Dressing").size(), 1)
	assert_eq(node.get_children().filter(func(c: Node) -> bool: return c.name == &"Lights").size(), 1, "one Lights")
	assert_lte(_lights(node).size(), KerzentalBuild.MAX_LIGHTS, "no lights doubled")
	assert_lt(_glow_vertices(node), lit, "the windows go dark")
	assert_eq((node.get_node("Dressing").get_meta(&"barricades", []) as Array).size(), 4)

func test_the_fallen_market_tree_has_a_collision_body():
	var solids: StaticBody3D = _attack.get_node("Dressing/Solids")
	var fallen := solids.get_node_or_null("FallenTree") as CollisionShape3D
	assert_not_null(fallen, "the thrown-down trunk blocks")
	assert_null(_restored.get_node("Dressing/Solids").get_node_or_null("FallenTree"), "the standing tree has its upright box")

func test_a_flip_during_the_first_build_leaves_exactly_one_beacon():
	var node := Node3D.new()
	add_child_autofree(node)
	var state := KerzentalState.new()
	state.set_attack(false)
	KerzentalBuild.follow(node, _terrain, _place, _layout, state)
	KerzentalBuild.build_async(node, _terrain, _place, _layout, state.attack)
	var frames := 0
	while node.get_node_or_null("Shells") == null and KerzentalBuild.busy(node) and frames < 2000:
		await wait_process_frames(1)
		frames += 1
	assert_not_null(node.get_node_or_null("Shells"), "the shells are in")
	state.set_attack(true)
	frames = 0
	while KerzentalBuild.busy(node) and frames < 2000:
		await wait_process_frames(1)
		frames += 1
	for n in ["Dressing", "Lights", "Beacon"]:
		assert_eq(node.get_children().filter(func(c: Node) -> bool: return c.name == StringName(n)).size(), 1, "one %s" % n)

func test_the_beacon_blinks_on_a_1600_ms_cycle():
	assert_true(KerzentalBuild.beacon_lit(0))
	assert_true(KerzentalBuild.beacon_lit(650))
	assert_false(KerzentalBuild.beacon_lit(900))
	assert_true(KerzentalBuild.beacon_lit(1600 + 100))
	var beacon: Node3D = _restored.get_node("Beacon")
	var rathaus: Dictionary = _of_kind(_restored, "rathaus")[0]
	assert_gt(beacon.position.y, float(rathaus["foot"]) + 15.0, "high on the Rathaus's mast")

func test_the_track_has_posts_and_lanterns_near_the_town():
	var track: Dictionary = _layout["track"]
	var posts: int = _restored.get_node("Dressing").get_meta(&"track_posts", 0)
	assert_eq(posts, int((float(track["length"]) - POSTS_FROM) / float(track["posts"])) + 1)
	var lanterns: int = _restored.get_node("Dressing").get_meta(&"track_lanterns", 0)
	assert_eq(lanterns, int((float(track["lanterns_for"]) - POSTS_FROM) / float(track["posts"])) + 1)
