extends GutTest

## Kerzental's houses and gate towers (Kerzental plan, Task 8): each builds in a
## bare frame from a kit, a frame and a variety, in KerzentalPalette colours (and
## Kindl's snow from SpacePalette), with box solids for the walls and the roof.

const PATH := "res://src/world/town_house.gd"
const RULES := preload("res://test/unit/test_visual_style_rules.gd")

## A typical two-storey house: 7.4 m wide, 6.3 m to the eaves, 10 m deep.
const SIZE := Vector3(7.4, 6.3, 10.0)

var _root: Node3D
var _kit: InteriorKit

func before_each():
	_root = Node3D.new()
	add_child_autofree(_root)
	_kit = InteriorKit.new(_root)
	_kit.keep_arrays = true

## A frame off the origin and turned, so a frame mistake shows.
func _frame() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, 0.7), Vector3(12.0, 0.5, -4.0))

func _opts(extra: Dictionary = {}) -> Dictionary:
	var o := {&"storeys": 2, &"timber": true, &"shop": false, &"plaster": KerzentalPalette.PLASTER[0],
		&"open": false, &"dark": false, &"boarded": 0.0, &"door_marks": &""}
	o.merge(extra, true)
	return o

## [vertices, colours] of one batch, after commit.
func _batch(batch: InteriorKit.Batch) -> Array:
	var arrays: Array = _kit.arrays.get(batch, [])
	if arrays.is_empty():
		return [PackedVector3Array(), PackedColorArray()]
	return [arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_COLOR]]

func _same(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) < 0.002 and absf(a.g - b.g) < 0.002 and absf(a.b - b.b) < 0.002

## The shapes on one StaticBody3D in the tree, ready for rays.
func _solid_body(shapes: Array[CollisionShape3D]) -> StaticBody3D:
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

static func _code(path: String) -> String:
	var out := PackedStringArray()
	for line in FileAccess.get_file_as_string(path).split("\n"):
		var comment_at := line.find("#")
		out.append(line if comment_at < 0 else line.substr(0, comment_at))
	return "\n".join(out)

## Every solid colour the town may paint in: KerzentalPalette's, and Kindl's snow
## (SpacePalette's snow world) for snow on roofs, sills and ledges.
static func _allowed() -> Array:
	var out := [KerzentalPalette.TILE, KerzentalPalette.TIMBER, KerzentalPalette.STONE, KerzentalPalette.WOOD,
		KerzentalPalette.GOLD, KerzentalPalette.COPPER, KerzentalPalette.COBBLE, KerzentalPalette.DARK,
		KerzentalPalette.IRON, KerzentalPalette.GARLAND, KerzentalPalette.DEAD_GLASS]
	out.append_array(KerzentalPalette.PLASTER)
	out.append_array(KerzentalPalette.SHUTTER)
	var snow: Dictionary = SpacePalette.WORLDS[SpacePalette.SNOW_PALETTE]
	for key in [&"ground_low", &"flake", &"fir_snow"]:
		out.append(snow[key])
	return out

static func _glows() -> Array:
	var out := [KerzentalPalette.WINDOW_GLOW, KerzentalPalette.LAMP_GLOW]
	out.append_array(KerzentalPalette.BULBS)
	return out

## A colour's hue with its strength taken out: InteriorKit.lit scales a linear
## colour by its energy, so a lit vertex divided by its brightest channel is the
## palette colour's linear value divided by its own.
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

func _build_everything() -> void:
	var f := _frame()
	TownHouse.house(_kit, f, SIZE, 0.31, _opts())
	TownHouse.house(_kit, f * InteriorKit.at(Vector3(12, 0, 0)), Vector3(8.6, 9.2, 10.5), 0.62,
		_opts({&"storeys": 3, &"timber": false, &"shop": true, &"open": true, &"plaster": KerzentalPalette.plaster(0.7)}))
	TownHouse.house(_kit, f * InteriorKit.at(Vector3(-12, 0, 0)), Vector3(6.2, 6.3, 9.4), 0.88,
		_opts({&"dark": true, &"boarded": 1.0, &"door_marks": &"claws", &"eaves": true}))
	TownHouse.house(_kit, f * InteriorKit.at(Vector3(0, 0, 14)), Vector3(9.0, 6.3, 11.0), 0.12,
		_opts({&"dark": true, &"boarded": 0.3, &"door_marks": &"planks", &"shop": true}))
	TownHouse.gate_tower(_kit, f * InteriorKit.at(Vector3(0, 0, -14)), 0.5, {})

func test_a_house_paints_only_from_the_palette():
	_build_everything()
	_kit.commit()
	var solid: PackedColorArray = _batch(InteriorKit.Batch.SOLID)[1]
	assert_gt(solid.size(), 1000, "they have a shape")
	assert_eq(_strays(solid, _allowed()), 0, "every solid vertex is a KerzentalPalette colour, a shade of one, or Kindl's snow")
	var glow: PackedColorArray = _batch(InteriorKit.Batch.GLOW)[1]
	assert_gt(glow.size(), 0, "lit windows glow")
	var hues := []
	for c: Color in _glows():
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
	var code := _code(PATH)
	for ident in RULES.GRID_SIDE:
		assert_null(RegEx.create_from_string("\\b%s\\b" % ident).search(code),
			"town_house.gd uses %s: it builds from (kit, frame, variety) alone" % ident)
	assert_true(RULES.PAINTING_FILES.has(PATH), "and the rules test guards its colours")
	assert_false(code.contains("randf") or code.contains("randi"), "variety drives every choice, never a random number")

func test_a_closed_house_is_solid_at_its_door():
	var f := _frame()
	_solid_body(TownHouse.house_shapes(f, SIZE, 0.31, _opts()))
	await wait_physics_frames(2)
	var x := TownHouse.door_x(SIZE, 0.31)
	var hit := _ray(f * Vector3(x, 1.0, -2.0), f * Vector3(x, 1.0, 1.0))
	assert_false(hit.is_empty(), "a shut door is solid")
	if not hit.is_empty():
		assert_lt((hit["position"] as Vector3).distance_to(f * Vector3(x, 1.0, 0.0)), 0.1, "at the house's front")

func test_an_open_house_lets_you_in():
	var f := _frame()
	_solid_body(TownHouse.house_shapes(f, SIZE, 0.31, _opts({&"open": true})))
	await wait_physics_frames(2)
	var x := TownHouse.door_x(SIZE, 0.31)
	assert_true(_ray(f * Vector3(x, 1.0, -2.0), f * Vector3(x, 1.0, 1.0)).is_empty(), "the doorway is open")
	assert_true(_ray(f * Vector3(x, 2.1, -2.0), f * Vector3(x, 2.1, 1.0)).is_empty(), "and tall enough to walk through")
	var beside := x + (TownHouse.DOOR.x * 0.5 + 0.4) * (1.0 if x < 0.0 else -1.0)
	assert_false(_ray(f * Vector3(beside, 1.0, -2.0), f * Vector3(beside, 1.0, 1.0)).is_empty(), "the wall beside it is solid")

func test_the_walls_and_roof_are_solid():
	var f := _frame()
	var shapes := TownHouse.house_shapes(f, SIZE, 0.31, _opts())
	assert_eq(shapes.size(), 5, "four walls and a roof")
	_solid_body(shapes)
	await wait_physics_frames(2)
	var mid := 1.5
	for face_out: Array in [[Vector3(1.0, mid, SIZE.z), Vector3.BACK], [Vector3(SIZE.x * 0.5, mid, 4.0), Vector3.RIGHT],
			[Vector3(-SIZE.x * 0.5, mid, 6.0), Vector3.LEFT]]:
		var face: Vector3 = face_out[0]
		var out: Vector3 = face_out[1]
		var hit := _ray(f * (face + out * 2.0), f * (face - out * 2.0))
		assert_false(hit.is_empty(), "the wall at %s is solid" % face)
		if not hit.is_empty():
			assert_lt((hit["position"] as Vector3).distance_to(f * face), 0.1, "hit at the wall's face")
	var top := _ray(f * Vector3(0, SIZE.y + 8.0, SIZE.z * 0.5), f * Vector3(0, SIZE.y - 0.5, SIZE.z * 0.5))
	assert_false(top.is_empty(), "the roof is solid")

func test_a_dark_house_has_no_lit_glass():
	TownHouse.house(_kit, _frame(), SIZE, 0.31, _opts({&"dark": true, &"shop": true, &"door_marks": &"claws"}))
	TownHouse.house(_kit, _frame() * InteriorKit.at(Vector3(10, 0, 0)), SIZE, 0.55, _opts({&"dark": true, &"open": true}))
	TownHouse.gate_tower(_kit, _frame() * InteriorKit.at(Vector3(0, 0, -12)), 0.5, {&"dark": true})
	assert_eq(_kit.vertex_count(InteriorKit.Batch.GLOW), 0, "nothing glows in a dark house")
	_kit.commit()
	var dead := 0
	for c in (_batch(InteriorKit.Batch.SOLID)[1] as PackedColorArray):
		if _same(c, InteriorKit.solid(KerzentalPalette.DEAD_GLASS)):
			dead += 1
	assert_gt(dead, 0, "its windows are dark glass")
	var lit_kit := InteriorKit.new(_root)
	TownHouse.house(lit_kit, _frame(), SIZE, 0.31, _opts())
	assert_gt(lit_kit.vertex_count(InteriorKit.Batch.GLOW), 0, "a lit house glows")

func test_boarding_and_door_marks_add_wood():
	var plain := InteriorKit.new(_root)
	TownHouse.house(plain, _frame(), SIZE, 0.31, _opts({&"dark": true}))
	var marked := InteriorKit.new(_root)
	TownHouse.house(marked, _frame(), SIZE, 0.31, _opts({&"dark": true, &"boarded": 1.0, &"door_marks": &"planks"}))
	var clawed := InteriorKit.new(_root)
	TownHouse.house(clawed, _frame(), SIZE, 0.31, _opts({&"dark": true, &"door_marks": &"claws"}))
	assert_gt(marked.vertex_count(InteriorKit.Batch.SOLID), plain.vertex_count(InteriorKit.Batch.SOLID), "boards and planks")
	assert_gt(clawed.vertex_count(InteriorKit.Batch.SOLID), plain.vertex_count(InteriorKit.Batch.SOLID), "claw marks")

func test_the_same_variety_builds_the_same_house():
	var a := InteriorKit.new(_root)
	a.keep_arrays = true
	var b := InteriorKit.new(_root)
	b.keep_arrays = true
	for k: InteriorKit in [a, b]:
		TownHouse.house(k, _frame(), SIZE, 0.31, _opts({&"shop": true}))
		TownHouse.gate_tower(k, _frame() * InteriorKit.at(Vector3(0, 0, -12)), 0.5, {})
		k.commit()
	for batch in [InteriorKit.Batch.SOLID, InteriorKit.Batch.GLOW]:
		assert_eq(a.arrays[batch][Mesh.ARRAY_VERTEX], b.arrays[batch][Mesh.ARRAY_VERTEX], "the same vertices")
		assert_eq(a.arrays[batch][Mesh.ARRAY_COLOR], b.arrays[batch][Mesh.ARRAY_COLOR], "the same colours")
	var c := InteriorKit.new(_root)
	c.keep_arrays = true
	TownHouse.house(c, _frame(), SIZE, 0.77, _opts({&"shop": true}))
	c.commit()
	assert_ne(c.arrays[InteriorKit.Batch.SOLID][Mesh.ARRAY_COLOR], a.arrays[InteriorKit.Batch.SOLID][Mesh.ARRAY_COLOR],
		"another variety builds another house")

func test_the_gate_stays_open():
	var f := _frame()
	var shapes := TownHouse.gate_tower_shapes(f, 0.5, {})
	assert_gt(shapes.size(), 2, "piers and the tower over the gate")
	_solid_body(shapes)
	await wait_physics_frames(2)
	var s := TownHouse.TOWER
	for y in [0.5, 1.5, 2.6]:
		assert_true(_ray(f * Vector3(0, y, -2.0), f * Vector3(0, y, s + 2.0)).is_empty(), "you walk through the gate at %.1f m" % y)
	var pier := TownHouse.TOWER_OPENING * 0.5 + 0.8
	assert_false(_ray(f * Vector3(pier, 1.5, -2.0), f * Vector3(pier, 1.5, 1.0)).is_empty(), "a pier is solid")
	assert_false(_ray(f * Vector3(0, 10.0, -2.0), f * Vector3(0, 10.0, 1.0)).is_empty(), "the tower over it is solid")

func test_triangle_count_is_modest():
	TownHouse.house(_kit, _frame(), SIZE, 0.31, _opts())
	var tris := (_kit.vertex_count(InteriorKit.Batch.SOLID) + _kit.vertex_count(InteriorKit.Batch.GLOW)) / 3
	gut.p("a typical two-storey timbered house: %d triangles" % tris)
	assert_lt(tris, 4000, "about 40 houses stay cheap")
	var tower := InteriorKit.new(_root)
	TownHouse.gate_tower(tower, Transform3D.IDENTITY, 0.5, {})
	gut.p("a gate tower: %d triangles" % ((tower.vertex_count(InteriorKit.Batch.SOLID) + tower.vertex_count(InteriorKit.Batch.GLOW)) / 3))
