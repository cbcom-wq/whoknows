extends SceneTree

# What building a place costs the frame it loads in (the WADIS land plan's final
# review, I2): PlaceField._load for Wadoo and each of WADIS's wild oases, timed on
# the main thread, LOADS times each (the first cold, the rest warm), with a wild
# oasis's own parts timed alone too. A wild oasis is built over physics ticks
# (PlaceField._grow), so its _load is only the first tick's share and `ticks` how
# many more it takes, the costliest of them `tick_max`. Run WITHOUT --headless,
# with no other Godot running:
#
#   godot --path who-knows --resolution 1280x720 --script res://test/probes/place_build_cost.gd
#
# Prints one `load` line per place (ms) and, for a wild oasis, a `parts` line.

const LOADS := 3

var _scene: Node
var _places: PlaceField
var _system: SystemRecipe

func _initialize() -> void:
	_scene = load("res://scenes/flight_test.tscn").instantiate()
	_scene.save_enabled = false
	root.add_child(_scene)
	create_timer(600.0).timeout.connect(func() -> void:
		print("cost    TIMED OUT")
		quit(1))
	_run.call_deferred()

func _run() -> void:
	for i in 10:
		await physics_frame
	_places = _scene.get("places")
	_system = _scene.get("system")
	# Nothing but this probe loads or grows a place.
	_places.set_physics_process(false)
	var chosen: Array[PlaceDesign] = []
	for p in _system.places():
		if p.id == &"oasis" or String(p.id).begins_with("wild_"):
			chosen.append(p)
	var body := _system.body(chosen[0].body_id)
	var terrain := _places.whereabouts.terrain_of(body)
	terrain.height_at(Vector3.UP)
	print("gpu     %s" % RenderingServer.get_video_adapter_name())
	for place in chosen:
		var b := _system.body(place.body_id)
		var line := "load    %-10s" % place.id
		for n in LOADS:
			var t0 := Time.get_ticks_usec()
			_places._load(place, b)
			var first := (Time.get_ticks_usec() - t0) / 1000.0
			var ticks := 0
			var most := 0.0
			while _places._growing.size() > 0:
				var t1 := Time.get_ticks_usec()
				_places._grow()
				most = maxf(most, (Time.get_ticks_usec() - t1) / 1000.0)
				ticks += 1
			line += "  %6.1f (ticks %d, tick_max %.1f)" % [first, ticks, most]
			_places._free(place.id)
			await process_frame
		print(line)
		if String(place.id).begins_with("wild_"):
			_pieces(place, terrain)
			_parts(place, terrain)
	quit(0)

## A wild oasis built a piece a step (a deadline already passed): the costliest
## piece of each of its stages (PlaceField.WildStage), ms, and how many pieces.
func _pieces(place: PlaceDesign, terrain: WorldTerrain) -> void:
	var node := Node3D.new()
	_places.add_child(node)
	var job := _places._wild_job(place, terrain, place.layout(), node)
	var most := {}
	var count := {}
	var done := false
	while not done:
		var stage: int = job["stage"]
		var t := Time.get_ticks_usec()
		done = _places._wild_step(job, 0)
		var ms := (Time.get_ticks_usec() - t) / 1000.0
		var key: String = PlaceField.WildStage.keys()[stage]
		most[key] = maxf(float(most.get(key, 0.0)), ms)
		count[key] = int(count.get(key, 0)) + 1
	var line := "pieces  %-10s" % place.id
	for key: String in most:
		line += "  %s %.1f (%d)" % [key.to_lower(), most[key], count[key]]
	print(line)
	node.free()

## A wild oasis's parts, each timed alone (warm), ms.
func _parts(place: PlaceDesign, terrain: WorldTerrain) -> void:
	var layout := place.layout()
	var node := Node3D.new()
	_places.add_child(node)
	var ground := PlaceField.ground_fn(place, terrain)
	var t := Time.get_ticks_usec()
	var water := _places._build_pool(place, terrain, layout["pool"], node)
	var pool_ms := (Time.get_ticks_usec() - t) / 1000.0
	var shore: PackedFloat64Array = node.get_meta(&"shore")
	var at: Array = layout["pool"]["at"]
	var centre: Vector3 = ground.call(float(at[0]), float(at[1]))
	var ring: Dictionary = layout["grass_ring"]
	var axes := Vector2(float(ring["axes"][0]), float(ring["axes"][1]))
	t = Time.get_ticks_usec()
	var reach := axes * (1.0 + OasisLooks.green_spill()) + Vector2.ONE * PlaceField.GREEN_MARGIN
	var tris := PlaceField.ground_triangles(place, terrain, centre.x, -centre.z, reach, PlaceField.GREEN_COARSER)
	var tri_ms := (Time.get_ticks_usec() - t) / 1000.0
	t = Time.get_ticks_usec()
	var holder := Node3D.new()
	node.add_child(holder)
	var kit := OasisLooks.kit_under(holder)
	kit.materials[InteriorKit.Batch.SOLID] = BodyLook.material(false)
	OasisLooks.green_patch(kit, tris, centre, axes, water, hash(String(place.id)), shore)
	var patch_ms := (Time.get_ticks_usec() - t) / 1000.0
	t = Time.get_ticks_usec()
	kit.commit()
	var commit_ms := (Time.get_ticks_usec() - t) / 1000.0
	t = Time.get_ticks_usec()
	var ruins := {}
	for key in ["yards", "rubble"]:
		if layout.has(key):
			ruins[key] = layout[key]
	_places._build_village(place, terrain, ruins, node, water)
	var ruins_ms := (Time.get_ticks_usec() - t) / 1000.0
	t = Time.get_ticks_usec()
	var floor_of := func(x: float, z: float) -> float:
		return (ground.call(x, -z) as Vector3).y
	var grass := OasisLooks.grass_ring(Transform3D(Basis.IDENTITY, centre), axes, water, float(ring.get("inner", 1.5)),
		hash(String(place.id)), floor_of, [], shore)
	node.add_child(grass)
	var ring_ms := (Time.get_ticks_usec() - t) / 1000.0
	var tufts: PackedVector3Array = grass.get_meta(&"tufts")
	t = Time.get_ticks_usec()
	var palms: Array = layout.get("palms", [])
	var trees := Node3D.new()
	node.add_child(trees)
	var palm_kit := OasisLooks.kit_under(trees)
	for i in palms.size():
		var f := Transform3D(Basis.IDENTITY, ground.call(float(palms[i][0]), float(palms[i][1])))
		OasisLooks.palm(palm_kit, f, float((i * 37 + 13) % 100) / 100.0)
		trees.add_child(OasisLooks.palm_collider(f, float((i * 37 + 13) % 100) / 100.0))
	palm_kit.commit()
	var palm_ms := (Time.get_ticks_usec() - t) / 1000.0
	print("parts   %-10s pool %.1f  ground_triangles %.1f (%d)  green_patch %.1f commit %.1f  grass_ring %.1f (%d tufts, %d tiles)  palms %.1f (%d)  ruins %.1f (%s)" % [
		place.id, pool_ms, tri_ms, tris.size(), patch_ms, commit_ms, ring_ms, tufts.size(), grass.get_child_count(), palm_ms,
		palms.size(), ruins_ms, "yes" if layout.has("yards") else "no"])
	node.free()
