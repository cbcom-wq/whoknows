extends GutTest

## Palms along the canyon floors (docs/superpowers/specs/2026-11-19-wadis-land-design.md
## §9.1): clusters of palms on the green floors, the same every time, none where the
## floor is narrow, on the wall or in the sea, loaded near you like the wild oases.

var _root: Node

func _wadis() -> WorldRecipe:
	return SystemRecipe.from_seed(1337).body(&"p3").recipe

func _grove_places() -> Array[PlaceDesign]:
	var out: Array[PlaceDesign] = []
	for p in (_root.system as SystemRecipe).places():
		if String(p.id).begins_with("grove_"):
			out.append(p)
	return out

func test_groves_are_the_same_every_time():
	var a := _wadis().plan().groves
	var b := WorldPlan.build(_wadis()).groves
	assert_gt(a.size(), 0, "WADIS has groves")
	assert_eq(a.size(), b.size())
	for i in mini(a.size(), b.size()):
		assert_eq(a[i].place.id, b[i].place.id)
		assert_eq(a[i].place.lat, b[i].place.lat)
		assert_eq(a[i].layout, b[i].layout)

func test_groves_are_places_with_no_beacon_and_their_own_ids():
	var ids := {}
	for g: Dictionary in _wadis().plan().groves:
		var place: PlaceDesign = g.place
		assert_false(place.beacon)
		assert_true(String(place.id).begins_with("grove_"))
		assert_eq(place.layout(), g.layout)
		assert_false(g.layout.palms.is_empty())
		ids[place.id] = true
	assert_eq(ids.size(), _wadis().plan().groves.size(), "each its own id")

func test_clusters_hold_three_to_eight_palms():
	for g: Dictionary in _wadis().plan().groves:
		assert_between(g.layout.palms.size(), 3, 8)

func test_no_palm_stands_on_a_wall_or_in_water():
	var t := WorldTerrain.new(_wadis())
	var palms := 0
	for g: Dictionary in t.plan.groves:
		var place: PlaceDesign = g.place
		for palm: Array in g.layout.palms:
			palms += 1
			var d := place.local_dir(float(palm[0]), float(palm[1]), t.radius)
			var ground := t.ground_at(d, 0.0)
			assert_true(ground == WorldTerrain.CANYON_GREEN or ground == &"ground_low",
				"%s's palm at %s reads %s" % [place.id, palm, ground])
			assert_true(t.dry_enough(d), "%s's palm is not in the sea" % place.id)
			assert_gt(t.height_at(d), t.sea_level + 0.6, "over the waterline")
	assert_gt(palms, 0)

func test_no_grove_where_the_floor_is_narrow():
	var t := WorldTerrain.new(_wadis())
	for g: Dictionary in t.plan.groves:
		var place: PlaceDesign = g.place
		var d := place.dir()
		var parts := t.plan.shapes.canyon_parts_at(d, PlanShapes.cell_index(t.plan.map.cell_of(d)))
		assert_lt(parts.x, INF, "%s is in a canyon" % place.id)
		assert_gte(parts.y, CanyonGrove.GROVE_MIN_HALF - 0.01, "%s stands on a wide floor" % place.id)

func test_groves_keep_out_of_the_wild_oases():
	var t := WorldTerrain.new(_wadis())
	for g: Dictionary in t.plan.groves:
		for palm: Array in g.layout.palms:
			var d: Vector3 = (g.place as PlaceDesign).local_dir(float(palm[0]), float(palm[1]), t.radius)
			for o: Dictionary in t.plan.wild:
				assert_gt(d.angle_to((o.place as PlaceDesign).dir()) * t.radius, 50.0)

## The lab's canyon (smaller WADIS spec §7) ends in a dry basin, no beach: its floor
## is green as every canyon's, and its groves stand on it, the same every time.
func test_the_lab_canyon_with_no_beach_grows_groves_on_its_floor():
	var t := WorldTerrain.new(_wadis())
	var p := t.plan
	assert_gt(p.lab_canyon, -1, "WADIS has the lab's canyon")
	if p.lab_canyon < 0:
		return
	assert_eq(p.shapes.canyons[p.lab_canyon].mouth, &"basin")
	var made := CanyonGrove.make(p, p.lab_canyon, _wadis().seed, t)
	var again := CanyonGrove.make(p, p.lab_canyon, _wadis().seed, t)
	assert_eq(made.size(), again.size())
	assert_eq(made.map(func(g): return g.layout), again.map(func(g): return g.layout))
	assert_eq(made.size(), p.groves.filter(func(g): return g.canyon == p.lab_canyon).size(), "the plan's groves")
	gut.p("%d groves on the lab canyon" % made.size())
	assert_gt(made.size(), 0, "groves on its green floor")
	for g: Dictionary in made:
		var place: PlaceDesign = g.place
		for palm: Array in g.layout.palms:
			var d := place.local_dir(float(palm[0]), float(palm[1]), t.radius)
			var parts := p.shapes.canyon_parts_at(d, p.map.cell_number(d))
			assert_lt(parts.x, parts.y, "%s's palm on the floor" % place.id)
			var ground := t.ground_at(d, 0.0)
			assert_true(ground == WorldTerrain.CANYON_GREEN or ground == &"ground_low", "%s's palm reads %s" % [place.id, ground])

func test_groves_add_no_terrain_stamps():
	var p := _wadis().plan()
	assert_eq(p.stamps.size(), p.wild.size() * 4)

func test_generated_places_end_with_the_groves():
	var w := _wadis()
	var made := w.generated_places(&"p3")
	var wild := w.plan().wild.size()
	var groves := w.plan().groves
	assert_eq(made.size(), wild + groves.size())
	for i in groves.size():
		var place := made[wild + i]
		var own: PlaceDesign = groves[i].place
		assert_eq(place.body_id, &"p3")
		assert_eq(String(place.id), String(own.id).replace("grove_", "grove_p3_"))
		assert_eq(own.body_id, &"", "the plan's own place is unchanged")
		assert_eq(place.generated_layout, own.generated_layout)
		assert_eq(place.load_within, CanyonGrove.LOAD_WITHIN, "a grove loads only near you")

func test_groves_load_near_you_and_go_far_away():
	_root = load("res://scenes/flight_test.tscn").instantiate()
	add_child_autofree(_root)
	var ship: Ship = _root.get_node("Ship")
	var universe: Universe = _root.get_node("Universe")
	await wait_physics_frames(3)
	var groves := _grove_places()
	assert_gt(groves.size(), 0, "the system lists groves")
	var grove := groves[0]
	var body := (_root.system as SystemRecipe).body(grove.body_id)
	var terrain: WorldTerrain = _root.star_system.whereabouts.terrain_of(body)
	var d := grove.local_dir(0.0, 0.0, body.radius)
	ship.exterior.freeze = true
	ship.exterior.linear_velocity = Vector3.ZERO
	ship.exterior.global_position = universe.to_engine(body.point.plus(d * (body.radius + terrain.height_at(d) + 150.0)))
	await wait_physics_frames(3)
	var node: Node3D = _root.places.loaded(grove.id)
	assert_not_null(node, "loaded when you are over it")
	if node != null:
		assert_true(node.is_in_group(Universe.EXTERIOR_SPACE))
		await wait_physics_frames(8)
		assert_eq(node.get_node("Palms").get_child_count(), grove.layout()["palms"].size(), "each palm grown, a batch a tick")
	var mid := grove.local_dir(3000.0, 0.0, body.radius)
	ship.exterior.global_position = universe.to_engine(body.point.plus(mid * (body.radius + terrain.height_at(mid) + 150.0)))
	await wait_physics_frames(3)
	assert_null(_root.places.loaded(grove.id), "freed 3 km off, far inside a wild oasis's 8 km")
	var far := grove.local_dir(20000.0, 0.0, body.radius)
	ship.exterior.global_position = universe.to_engine(body.point.plus(far * (body.radius + terrain.height_at(far) + 150.0)))
	await wait_physics_frames(3)
	assert_null(_root.places.loaded(grove.id), "freed 20 km off")

## The final review's M1: a grove freed and loaded again in one frame (its old node
## not yet gone) never grows the old node's palms: its old work is dropped, and
## only the new node grows.
func test_a_grove_loaded_again_at_once_grows_only_its_new_node():
	_root = load("res://scenes/flight_test.tscn").instantiate()
	add_child_autofree(_root)
	await wait_physics_frames(3)
	var places: PlaceField = _root.places
	places.set_physics_process(false)
	places._growing.clear()
	var grove := _grove_places()[0]
	var body := (_root.system as SystemRecipe).body(grove.body_id)
	places._load(grove, body)
	var old := places.loaded(grove.id)
	places._grow()
	var old_trunks := old.get_node("Palms").get_child_count()
	assert_gt(old_trunks, 0, "the old node grew a batch")
	places._free(grove.id)
	places._load(grove, body)
	var fresh := places.loaded(grove.id)
	assert_ne(fresh, old)
	assert_true(is_instance_valid(old), "the old node is not gone until the frame ends")
	places._grow()
	assert_eq(old.get_node("Palms").get_child_count(), old_trunks, "nothing more grown on the old node")
	assert_eq(fresh.get_node("Palms").get_child_count(), PlaceField.PALM_BATCH, "the new node grew a batch")
	assert_false(places._growing.any(func(j: Dictionary) -> bool: return j["node"] == old), "none of the old node's work is left")
