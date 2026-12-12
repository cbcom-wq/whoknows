extends GutTest

## Kerzental's saved state and the flip (Kerzental plan, Task 11; spec §6.4): under attack or
## restored, saved as the part "kerzental"; flipping it repaints only the dressing, the lights and
## the shells' look, over a few frames, and the solids stay.

var _place: PlaceDesign
var _terrain: WorldTerrain
var _layout: Dictionary

func before_all():
	var s := SystemRecipe.from_seed(1337)
	for p in s.places():
		if p.id == &"kerzental":
			_place = p
	_terrain = WorldTerrain.new(s.body(_place.body_id).recipe)
	_layout = _place.layout()

func _lights(node: Node) -> int:
	var n := 0
	for c in node.find_children("*", "Light3D", true, false):
		if c is OmniLight3D and not (node.get_node("Rooms") as Node).is_ancestor_of(c):
			n += 1
	return n

func _glow_vertices(node: Node3D) -> int:
	var n := 0
	for c in node.get_node("Shells").find_children("DressingGlow*", "MeshInstance3D", true, false):
		var m: Mesh = (c as MeshInstance3D).mesh
		for s in m.get_surface_count():
			n += (m.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	return n

func _bulbs(node: Node3D) -> int:
	var n := 0
	for c in node.get_node("Dressing").find_children("*", "MultiMeshInstance3D", true, false):
		n += (c as MultiMeshInstance3D).multimesh.instance_count
	return n

func _settle(node: Node3D) -> void:
	var frames := 0
	while KerzentalBuild.busy(node) and frames < 2000:
		await wait_process_frames(1)
		frames += 1

func test_an_old_save_starts_under_attack():
	assert_true(KerzentalState.from_dict({}).attack)
	assert_true(KerzentalState.new().attack)

func test_restored_round_trips():
	var s := KerzentalState.new()
	s.set_attack(false)
	var back := KerzentalState.from_dict(s.to_dict())
	assert_false(back.attack)
	assert_true(KerzentalState.from_dict(KerzentalState.new().to_dict()).attack)

func test_changed_fires_only_when_the_state_changes():
	var s := KerzentalState.new()
	watch_signals(s)
	s.set_attack(true)
	assert_signal_not_emitted(s, "changed")
	s.set_attack(false)
	assert_signal_emit_count(s, "changed", 1)
	s.set_attack(false)
	assert_signal_emit_count(s, "changed", 1)

func test_flipping_rebuilds_only_the_dressing():
	var node := Node3D.new()
	add_child_autofree(node)
	var state := KerzentalState.new()
	state.set_attack(false)
	KerzentalBuild.follow(node, _terrain, _place, _layout, state)
	KerzentalBuild.build_async(node, _terrain, _place, _layout, state.attack)
	assert_true(KerzentalBuild.busy(node), "it is built over frames")
	await _settle(node)
	var shells := node.get_node("Shells")
	var solids := node.get_node("Shells/Solids")
	var shapes := solids.get_child_count()
	var dressing_id := node.get_node("Dressing").get_instance_id()
	var lights := _lights(node)
	var lit := _glow_vertices(node)
	var bulbs := _bulbs(node)
	assert_gt(lights, 0)
	state.set_attack(true)
	await _settle(node)
	assert_eq(node.get_node("Shells").get_instance_id(), shells.get_instance_id(), "the same Shells")
	assert_eq(node.get_node("Shells/Solids").get_instance_id(), solids.get_instance_id(), "the same body")
	assert_eq(solids.get_child_count(), shapes, "the same shapes")
	assert_ne(node.get_node("Dressing").get_instance_id(), dressing_id, "a new Dressing")
	assert_lt(_glow_vertices(node), lit, "the windows go dark")
	assert_lt(_bulbs(node), bulbs, "bulbs out")
	assert_lt(_lights(node), lights, "lights off")
	assert_lte(_lights(node), KerzentalBuild.MAX_LIGHTS)
	for n in ["Dressing", "Lights", "Beacon"]:
		assert_eq(node.get_children().filter(func(c: Node) -> bool: return c.name == StringName(n)).size(), 1, "one %s" % n)
	state.set_attack(false)
	await _settle(node)
	assert_eq(_lights(node), lights, "the lights come back, none doubled")
	assert_eq(_glow_vertices(node), lit)
	assert_eq(node.get_node("Shells/Solids").get_instance_id(), solids.get_instance_id())

func test_a_flip_in_the_middle_of_a_repaint_leaves_the_last_state():
	var node := Node3D.new()
	add_child_autofree(node)
	var state := KerzentalState.new()
	state.set_attack(false)
	KerzentalBuild.follow(node, _terrain, _place, _layout, state)
	KerzentalBuild.build(node, _terrain, _place, _layout, false)
	var lit := _glow_vertices(node)
	state.set_attack(true)
	await wait_process_frames(2)
	assert_true(KerzentalBuild.busy(node), "the repaint is still going")
	state.set_attack(false)
	await _settle(node)
	assert_eq(_glow_vertices(node), lit, "restored")
	assert_false(node.get_node("Dressing").get_meta(&"tree_down", true))
	assert_eq(node.get_children().filter(func(c: Node) -> bool: return c.name == &"Lights").size(), 1)

func test_a_build_spends_little_of_any_frame():
	var node := Node3D.new()
	add_child_autofree(node)
	var worst := 0
	var t0 := Time.get_ticks_usec()
	KerzentalBuild.build_async(node, _terrain, _place, _layout, true)
	worst = Time.get_ticks_usec() - t0
	var frames := 0
	while KerzentalBuild.busy(node) and frames < 2000:
		await wait_process_frames(1)
		frames += 1
	assert_gt(frames, 10, "spread over many frames")
	assert_lt(worst, 12000, "the first frame's share (us)")
	var slice := int(node.get_meta(&"kerzental_worst_us", 0))
	gut.p("worst slice %d us in %s" % [slice, node.get_meta(&"kerzental_worst_stage", "")])
	var commit := int(node.get_meta(&"kerzental_commit_us", 0))
	gut.p("longest kit commit %d us" % commit)
	assert_lt(commit, 8000, "no kit commit is more than 8 ms")
	var tail := int(node.get_meta(&"kerzental_tail_us", 0))
	gut.p("tail (lights + swap into the tree) %d us" % tail)
	assert_lt(tail, 8000, "the unbudgeted tail (lights, swap) is small")
	assert_lt(slice, 10000, "no frame spends much more than 8 ms on it (stage %s)" % node.get_meta(&"kerzental_worst_stage", ""))

func _tree_bulbs(node: Node3D) -> int:
	var n := 0
	for c in node.get_node("Dressing").get_children():
		if (c as Node).name.begins_with("Bulbs_tree") and c is MultiMeshInstance3D:
			n += (c as MultiMeshInstance3D).multimesh.instance_count
	return n

func test_under_attack_the_tree_is_down_and_dark():
	var node := Node3D.new()
	add_child_autofree(node)
	KerzentalBuild.build(node, _terrain, _place, _layout, true)
	assert_true(node.get_node("Dressing").get_meta(&"tree_down", false), "the big tree is down")
	var restored := Node3D.new()
	add_child_autofree(restored)
	KerzentalBuild.build(restored, _terrain, _place, _layout, false)
	assert_false(restored.get_node("Dressing").get_meta(&"tree_down", true))
	var big := int((_layout["tree"] as Dictionary).get("bulbs", 420))
	assert_gt(_tree_bulbs(restored), big, "standing and lit")
	assert_lte(_tree_bulbs(node), _tree_bulbs(restored) - big, "down: none of its 420 are lit")

func test_attack_shares_hold():
	var houses := KerzentalBuild._houses(_layout).filter(func(h: Dictionary) -> bool: return not h["open"])
	var dark := 0
	for h: Dictionary in houses:
		if KerzentalBuild.concept_hash(int(h["seed"]), 41) < KerzentalBuild.DARK_HOUSE:
			dark += 1
	var share := float(dark) / houses.size()
	assert_between(share, 0.5, 0.7, "dark houses %.2f" % share)
	var strands: Array = _layout["strands"]
	var dead := 0
	for s: Array in strands:
		if KerzentalBuild.concept_hash(float(s[0]) * 7.0 - float(s[1]), float(s[3]) * 3.0 - float(s[4]), 56) < KerzentalBuild.DEAD_STRAND:
			dead += 1
	var dead_share := float(dead) / strands.size()
	assert_between(dead_share, 0.6, 0.8, "dead strings %.2f" % dead_share)
	assert_almost_eq(KerzentalBuild.BOARDED, 0.3, 1e-9)
	assert_almost_eq(KerzentalBuild.CLAWS, 0.45, 1e-9)
	assert_almost_eq(KerzentalBuild.PLANKS, 0.25, 1e-9)
	assert_almost_eq(KerzentalBuild.DARK_LANTERN, 0.55, 1e-9)
	assert_almost_eq(KerzentalBuild.WARM_OFF, 0.5, 1e-9)
	assert_almost_eq(KerzentalBuild.COLOUR_OFF, 0.9, 1e-9)
	assert_almost_eq(KerzentalBuild.SMASHED, 0.7, 1e-9)
	assert_almost_eq(KerzentalBuild.BULB_OUT, 0.18, 1e-9)

func test_restored_survives_a_save_and_load():
	var path := "user://test_kerzental_state/game.json"
	var sg := SaveGame.new(path)
	var state := KerzentalState.new()
	state.set_attack(false)
	assert_eq(sg.write({"kerzental": state.to_dict()}, 1.0), OK)
	var back := KerzentalState.from_dict(SaveGame.new(path).read().get("kerzental", {}))
	assert_false(back.attack, "restored comes back restored")
	sg.write({"world": {"seed": 1}}, 1.0)
	assert_true(KerzentalState.from_dict(SaveGame.new(path).read().get("kerzental", {})).attack, "a save without the part is under attack")
	for suffix in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(path + suffix)
