extends GutTest

## Kerzental's landmarks (church, inn, Rathaus, barricade) and its Christmas
## dressing (bulbs, strands, lanterns, stalls, the market tree, the snowman, the
## hoof trail), Kerzental plan Task 9: built from a kit, a frame and a variety,
## in KerzentalPalette colours (and Kindl's snow), each in a restored and an
## under-attack form.

const LOOKS := "res://src/world/christmas_looks.gd"
const LANDMARKS := "res://src/world/town_landmarks.gd"
const RULES := preload("res://test/unit/test_visual_style_rules.gd")

var _root: Node3D
var _kit: InteriorKit

func before_each():
	_root = Node3D.new()
	add_child_autofree(_root)
	_kit = InteriorKit.new(_root)
	_kit.keep_arrays = true

func _frame() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, 0.7), Vector3(12.0, 0.5, -4.0))

func _batch(batch: InteriorKit.Batch) -> Array:
	var arrays: Array = _kit.arrays.get(batch, [])
	if arrays.is_empty():
		return [PackedVector3Array(), PackedColorArray()]
	return [arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_COLOR]]

func _tris() -> int:
	var n := 0
	for batch in _kit.arrays:
		n += (_kit.arrays[batch][Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return n

func _same(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) < 0.002 and absf(a.g - b.g) < 0.002 and absf(a.b - b.b) < 0.002

static func _code(path: String) -> String:
	var out := PackedStringArray()
	for line in FileAccess.get_file_as_string(path).split("\n"):
		var comment_at := line.find("#")
		out.append(line if comment_at < 0 else line.substr(0, comment_at))
	return "\n".join(out)

## Every solid colour the dressing may paint in: the palette's (the bulbs'
## colours too, for the tree's ornaments) and Kindl's snow.
static func _allowed() -> Array:
	var out := [KerzentalPalette.TILE, KerzentalPalette.TIMBER, KerzentalPalette.STONE, KerzentalPalette.WOOD,
		KerzentalPalette.GOLD, KerzentalPalette.COPPER, KerzentalPalette.COBBLE, KerzentalPalette.DARK,
		KerzentalPalette.IRON, KerzentalPalette.GARLAND, KerzentalPalette.DEAD_GLASS, KerzentalPalette.XFIR]
	out.append_array(KerzentalPalette.PLASTER)
	out.append_array(KerzentalPalette.SHUTTER)
	out.append_array(KerzentalPalette.BULBS)
	var snow: Dictionary = SpacePalette.WORLDS[SpacePalette.SNOW_PALETTE]
	for key in [&"ground_low", &"flake", &"fir_snow"]:
		out.append(snow[key])
	return out

static func _hue(c: Color) -> Color:
	var m := maxf(c.r, maxf(c.g, c.b))
	return Color(c.r / m, c.g / m, c.b / m) if m > 0.0 else c

func _strays(colours: PackedColorArray, allowed: Array) -> int:
	var strays := 0
	for v in colours:
		var found := false
		for c: Color in allowed:
			for k in SpacePalette.SHADES.size():
				if _same(v, InteriorKit.solid(SpacePalette.shade(c, k))):
					found = true
					break
			if found:
				break
		if not found:
			strays += 1
	return strays

func _body(shapes: Array[CollisionShape3D]) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = BodyProxy.LAYER
	body.collision_mask = 0
	_root.add_child(body)
	for s in shapes:
		body.add_child(s)
	return body

func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, BodyProxy.LAYER)
	return _root.get_world_3d().direct_space_state.intersect_ray(query)

func _max_y(verts: PackedVector3Array) -> float:
	var top := -INF
	for v in verts:
		top = maxf(top, v.y)
	return top

func test_a_strand_sags_between_its_ends():
	var a := Vector3(2, 6, 1)
	var b := Vector3(12, 6, 1)
	var pts := ChristmasLooks.strand(a, b, 0.8, 0.3)
	assert_gt(pts.size(), 6)
	assert_eq(pts[0], a, "starts at a")
	assert_eq(pts[pts.size() - 1], b, "ends at b")
	var low := 0
	for i in pts.size():
		if pts[i].y < pts[low].y:
			low = i
	assert_eq(low, pts.size() / 2, "the middle point hangs lowest")
	var mid := pts[pts.size() / 2]
	assert_lt(mid.y, 6.0 - 0.7, "and it hangs well below the chord")

func test_bulb_energy_is_near_1_5():
	var m := ChristmasLooks.bulbs(PackedVector3Array([Vector3(0, 1, 0), Vector3(1, 1, 0)]),
		PackedColorArray([KerzentalPalette.BULBS[0], KerzentalPalette.BULBS[1]]))
	autofree(m)
	assert_not_null(m)
	assert_eq(m.multimesh.instance_count, 2)
	assert_true(m.multimesh.use_colors, "each bulb has its own colour")
	var mat := m.material_override as StandardMaterial3D
	assert_not_null(mat, "a standard material, no new shader")
	assert_true(mat.vertex_color_use_as_albedo)
	assert_true(mat.emission_enabled)
	assert_almost_eq(mat.emission_energy_multiplier, 1.5, 0.3)
	assert_almost_eq(ChristmasLooks.BULB_ENERGY, 1.5, 0.3)
	var box := m.multimesh.mesh.get_aabb()
	assert_almost_eq(box.size.x, ChristmasLooks.BULB_RADIUS * 2.0, 0.02, "radius 0.06")

func test_the_market_tree_is_the_friendly_fir():
	ChristmasLooks.market_tree(_kit, Transform3D.IDENTITY, 1.0, 0, false)
	_kit.commit()
	var solid: PackedVector3Array = _batch(InteriorKit.Batch.SOLID)[0]
	assert_almost_eq(_max_y(solid), 9.6, 0.5, "9.6 m at scale 1.0")
	assert_eq(ChristmasLooks.FRIENDLY_FIR_LOW_TIER, Vector3(0.323, 0.417, 0.156))
	assert_eq(ChristmasLooks.FRIENDLY_FIR_TOP_TIER, Vector3(0.099, 0.26, 0.74))
	assert_eq(ChristmasLooks.FRIENDLY_FIR_TRUNK, Vector2(0.042, 0.23))
	var widest := 0.0
	for v in solid:
		if v.y > 1.0 and v.y < 3.0:
			widest = maxf(widest, Vector2(v.x, v.z).length())
	assert_gt(widest, 2.4, "a broad friendly fir, not a slim spruce")

func test_a_taller_market_tree_scales():
	ChristmasLooks.market_tree(_kit, Transform3D.IDENTITY, 1.5, 0, false)
	_kit.commit()
	assert_almost_eq(_max_y(_batch(InteriorKit.Batch.SOLID)[0]), 14.4, 0.8)

func test_a_fallen_tree_has_no_bulbs():
	var up := await ChristmasLooks.market_tree(_kit, _frame(), 1.0, 40, false)
	assert_eq(up.size(), 40, "a standing tree carries its bulbs")
	var kit2 := InteriorKit.new(_root)
	kit2.keep_arrays = true
	var down := await ChristmasLooks.market_tree(kit2, _frame(), 1.0, 40, true)
	assert_eq(down.size(), 0, "a fallen tree carries none")
	kit2.commit()
	assert_false(kit2.arrays.has(InteriorKit.Batch.GLOW), "and its star is dark")
	var flat: PackedVector3Array = kit2.arrays[InteriorKit.Batch.SOLID][Mesh.ARRAY_VERTEX]
	var lowest := INF
	var top := -INF
	for v in flat:
		top = maxf(top, v.y)
		lowest = minf(lowest, v.y)
	assert_lt(top - lowest, 8.0, "lying on its side it is lower than standing")

func test_bulbs_of_a_standing_tree_hug_the_fir():
	var pts := await ChristmasLooks.market_tree(_kit, Transform3D.IDENTITY, 1.0, 30, false)
	for p in pts:
		assert_gt(p.y, 1.0)
		assert_lt(p.y, 9.0)
		assert_lt(Vector2(p.x, p.z).length(), 3.4)

func test_a_smashed_stall_is_dark_and_unlit():
	var good := ChristmasLooks.stall(_kit, _frame(), 0.4, false)
	var kit2 := InteriorKit.new(_root)
	var bad := ChristmasLooks.stall(kit2, _frame(), 0.4, true)
	assert_gt(good.size(), 8, "a stall strings bulbs along its front")
	assert_eq(bad.size(), 0, "a smashed one does not")

func test_a_lantern_lights_only_when_lit():
	var lit := ChristmasLooks.lantern(_kit, _frame(), 0.2, true, KerzentalPalette.LAMP_GLOW)
	var kit2 := InteriorKit.new(_root)
	var dark := ChristmasLooks.lantern(kit2, _frame(), 0.2, false, KerzentalPalette.LAMP_GLOW)
	assert_eq(lit.size(), 14, "a spiral of bulbs round the post")
	assert_eq(dark.size(), 0)
	_kit.commit()
	assert_true(_kit.arrays.has(InteriorKit.Batch.GLOW), "the lit lantern's glass glows")

func test_a_broken_snowman_has_lost_its_head():
	ChristmasLooks.snowman(_kit, Transform3D.IDENTITY, false)
	_kit.commit()
	var whole := _max_y(_batch(InteriorKit.Batch.SOLID)[0])
	var kit2 := InteriorKit.new(_root)
	kit2.keep_arrays = true
	ChristmasLooks.snowman(kit2, Transform3D.IDENTITY, true)
	kit2.commit()
	var broken := _max_y(kit2.arrays[InteriorKit.Batch.SOLID][Mesh.ARRAY_VERTEX])
	assert_gt(whole, 2.4, "a snowman stands over two metres")
	assert_lt(broken, whole - 0.6, "a broken one is lower")

func test_hoof_prints_wander_along_the_line():
	ChristmasLooks.hoof_trail(_kit, Vector3(0, 0, 0), Vector3(0, 0, 12), 0.5)
	_kit.commit()
	var solid: PackedVector3Array = _batch(InteriorKit.Batch.SOLID)[0]
	assert_gt(solid.size(), 100, "a print every metre or so, two hooves each")
	for v in solid:
		assert_lt(v.y, 0.1, "flat in the snow")
		assert_gt(v.z, -0.5)
		assert_lt(v.z, 12.5)

func test_the_roofline_and_arch_give_bulb_points():
	var f := _frame()
	var gable := ChristmasLooks.roofline(f, 7.4, 10.0, 6.3, false, 5.0, 0.31)
	var eaves := ChristmasLooks.roofline(f, 7.4, 10.0, 6.3, true, 5.0, 0.31)
	assert_true(gable.size() > 10 or gable.size() == 0)
	assert_true(eaves.size() > 10 or eaves.size() == 0)
	assert_eq(ChristmasLooks.arch(f, 1.0).size(), 11)
	assert_eq(ChristmasLooks.multi(9, 0).size(), 9)

func test_the_rathaus_gives_its_mast_top():
	var f := _frame()
	var top := await TownLandmarks.rathaus(_kit, f, 0.9, {})
	var local := f.affine_inverse() * top
	assert_gt(local.y, 12.0, "the mast stands over the ridge")
	assert_lt(local.y, 24.0)
	assert_lt(absf(local.x), 0.5, "on the middle")
	assert_gt(local.z, 0.0, "behind the front, toward the back")

func test_the_church_can_be_walked_into():
	var f := Transform3D.IDENTITY
	_body(TownLandmarks.church_shapes(f, 0.5, {}))
	await wait_physics_frames(2)
	# The street is at -z; the front's foot centre is the frame's origin, the
	# door in the middle of it, the nave running back along +z.
	var through := _ray(Vector3(0, 1.2, -3.0), Vector3(0, 1.2, 40.0))
	assert_false(through.is_empty(), "something is at the back")
	if not through.is_empty():
		assert_gt((through["position"] as Vector3).z, 26.0, "the doorway is open: the nave's end is far in")
	var wall := _ray(Vector3(1.8, 1.2, -3.0), Vector3(1.8, 1.2, 4.0))
	assert_false(wall.is_empty(), "beside the doorway is wall")

func test_a_barricade_leaves_a_gap():
	var f := Transform3D.IDENTITY
	_body(TownLandmarks.barricade_shapes(f, 0.5, {&"span": 8.0}))
	await wait_physics_frames(2)
	var blocked := _ray(Vector3(-2.5, 0.8, -3.0), Vector3(-2.5, 0.8, 3.0))
	assert_false(blocked.is_empty(), "the left is blocked")
	var planks := _ray(Vector3(1.9, 0.8, -3.0), Vector3(1.9, 0.8, 3.0))
	assert_false(planks.is_empty(), "the planks' far end (to x 2.1) is blocked too")
	var far := _ray(Vector3(-4.4, 0.8, -3.0), Vector3(-4.4, 0.8, 3.0))
	assert_false(far.is_empty(), "so is their near end (from x -4.6)")
	for x in [3.0, 3.3, 3.6, 3.9]:
		var gap := _ray(Vector3(x, 0.8, -3.0), Vector3(x, 0.8, 3.0))
		assert_true(gap.is_empty(), "the gap is open at x %.1f" % x)
	# The avatar's capsule (radius 0.35, height 1.8) walks through it.
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.collision_mask = BodyProxy.LAYER
	query.transform = Transform3D(Basis.IDENTITY, Vector3(3.4, 0.95, -3.0))
	query.motion = Vector3(0, 0, 6.0)
	var fractions := _root.get_world_3d().direct_space_state.cast_motion(query)
	assert_almost_eq(fractions[0], 1.0, 1e-4, "a capsule passes the gap")

func _build_everything() -> void:
	var f := _frame()
	TownLandmarks.church(_kit, f, 0.5, {})
	TownLandmarks.inn(_kit, f * InteriorKit.at(Vector3(40, 0, 0)), 0.3, {})
	TownLandmarks.rathaus(_kit, f * InteriorKit.at(Vector3(-40, 0, 0)), 0.8, {})
	TownLandmarks.barricade(_kit, f * InteriorKit.at(Vector3(0, 0, 40)), 0.4, {&"span": 8.0})
	for smashed in [false, true]:
		var g := f * InteriorKit.at(Vector3(0, 0, -30 if smashed else -20))
		ChristmasLooks.stall(_kit, g, 0.4, smashed)
		ChristmasLooks.lantern(_kit, g * InteriorKit.at(Vector3(6, 0, 0)), 0.4, not smashed, KerzentalPalette.LAMP_GLOW)
		ChristmasLooks.snowman(_kit, g * InteriorKit.at(Vector3(10, 0, 0)), smashed)
		ChristmasLooks.market_tree(_kit, g * InteriorKit.at(Vector3(20, 0, 0)), 1.2, 0 if smashed else 40, smashed)
		ChristmasLooks.wreath(_kit, g * InteriorKit.at(Vector3(0, 2, 0)), 0.28)
	ChristmasLooks.hoof_trail(_kit, f.origin, f.origin + Vector3(8, 0, 6), 0.6)

func test_dressing_paints_only_from_the_palette():
	_build_everything()
	_kit.commit()
	var solid: PackedColorArray = _batch(InteriorKit.Batch.SOLID)[1]
	assert_gt(solid.size(), 5000, "they have a shape")
	assert_eq(_strays(solid, _allowed()), 0, "every solid vertex is a palette colour, a shade of one, or Kindl's snow")
	var glow: PackedColorArray = _batch(InteriorKit.Batch.GLOW)[1]
	assert_gt(glow.size(), 0, "lit glass glows")
	var hues := []
	for c: Color in [KerzentalPalette.WINDOW_GLOW, KerzentalPalette.LAMP_GLOW] + KerzentalPalette.BULBS:
		hues.append(_hue(InteriorKit.solid(c)))
	var glow_strays := 0
	for v in glow:
		var h := _hue(v)
		var found := false
		for want: Color in hues:
			if absf(h.r - want.r) < 0.01 and absf(h.g - want.g) < 0.01 and absf(h.b - want.b) < 0.01:
				found = true
		if not found:
			glow_strays += 1
	assert_eq(glow_strays, 0, "every lit vertex is a palette glow at some energy")
	for path in [LOOKS, LANDMARKS]:
		var code := _code(path)
		for ident in RULES.GRID_SIDE:
			assert_null(RegEx.create_from_string("\\b%s\\b" % ident).search(code),
				"%s uses %s: it builds from (kit, frame, variety) alone" % [path, ident])
		assert_true(RULES.PAINTING_FILES.has(path), "the rules test guards %s's colours" % path)
		assert_true(RULES.REUSABLE_FILES.has(path))
		assert_false(code.contains("randf") or code.contains("randi"), "variety drives every choice, never a random number")

func test_triangle_counts_are_reported():
	var counts := {}
	var landmarks := {
		"church": func(k): TownLandmarks.church(k, Transform3D.IDENTITY, 0.5, {}),
		"inn": func(k): TownLandmarks.inn(k, Transform3D.IDENTITY, 0.3, {}),
		"rathaus": func(k): TownLandmarks.rathaus(k, Transform3D.IDENTITY, 0.8, {}),
		"market_tree": func(k): ChristmasLooks.market_tree(k, Transform3D.IDENTITY, 1.0, 40, false),
	}
	for key: String in landmarks:
		var k := InteriorKit.new(_root)
		k.keep_arrays = true
		(landmarks[key] as Callable).call(k)
		k.commit()
		var n := 0
		for batch in k.arrays:
			n += (k.arrays[batch][Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
		counts[key] = n
		assert_gt(n, 100, key)
	gut.p("TRIANGLES %s" % [counts])
