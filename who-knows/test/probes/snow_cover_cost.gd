extends SceneTree

# What Kindl's ground cover costs a finest chunk's worker (Task 12): the mean and worst time of
# TerrainChunkData.build over finest chunks on a grid round the landing (valley floor, a range's
# foot and its wall), and of GroundCover.scatter alone (as CoverField's workers call it, with no
# grid), with how many stones, caps and shards they hold. Run headless, from who-knows:
#
#   godot --headless --path . --script res://test/probes/snow_cover_cost.gd -- [n=12] [step=120]

func _init() -> void:
	var n := 12
	var step := 120.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("n="):
			n = int(a.substr(2))
		elif a.begins_with("step="):
			step = float(a.substr(5))
	RockMesh.warm()
	GroundCover.grass_mesh()
	var system := SystemRecipe.from_seed(1337)
	var kindl := system.body(&"p3.m1")
	var land := Vector3.ZERO
	for p in system.places():
		if p.id == &"landing" and p.body_id == kindl.id:
			land = p.local_dir(0.0, 0.0, kindl.radius)
	var terrain := WorldTerrain.new(kindl.recipe)
	var depth := CubeSphere.depth_for(terrain.radius)
	var t1 := land.cross(Vector3.UP if absf(land.y) < 0.9 else Vector3.RIGHT).normalized()
	var t2 := land.cross(t1)
	var keys: Array[Vector4i] = []
	for i in n:
		for j in n:
			var d := (land + (t1 * (i - n / 2) + t2 * (j - n / 2)) * (step / kindl.radius)).normalized()
			var key := CubeSphere.key_for(d, depth)
			if not keys.has(key):
				keys.append(key)
	# One build first, so noise and caches are warm.
	TerrainChunkData.build(terrain, keys[0])
	var builds: Array[float] = []
	var scatters: Array[float] = []
	var stones := 0
	var caps := 0
	var shards := 0
	for key in keys:
		var t0 := Time.get_ticks_usec()
		TerrainChunkData.build(terrain, key)
		builds.append((Time.get_ticks_usec() - t0) / 1000.0)
		t0 = Time.get_ticks_usec()
		var cover := GroundCover.scatter(terrain, key)
		scatters.append((Time.get_ticks_usec() - t0) / 1000.0)
		stones += cover.boulders.size()
		for b: Array in cover.boulders:
			if b.size() > 4 and b[4]:
				caps += 1
		var sh: Variant = cover.get("shards")
		if sh != null:
			shards += (sh as Array).size()
	print("snow_cover_cost  %d finest chunks round the landing, %.0f m apart" % [keys.size(), step])
	print("  TerrainChunkData.build  mean %.2f ms  median %.2f  worst %.2f" % [_mean(builds), _median(builds), builds.max()])
	print("  GroundCover.scatter     mean %.2f ms  median %.2f  worst %.2f" % [_mean(scatters), _median(scatters), scatters.max()])
	print("  %d stones (%d capped), %d shards" % [stones, caps, shards])
	quit()

static func _mean(a: Array[float]) -> float:
	var s := 0.0
	for x in a:
		s += x
	return s / a.size()

static func _median(a: Array[float]) -> float:
	var c := a.duplicate()
	c.sort()
	return c[c.size() / 2]
