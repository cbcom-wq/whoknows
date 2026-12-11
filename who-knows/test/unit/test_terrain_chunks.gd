extends GutTest

## One chunk of a world's ground (the world scale spec §5.2, §5.4):
## deterministic, small chunk-relative numbers, edges that meet their
## neighbours across cube faces too, skirts, and collision that is exactly
## the ground drawn.

const N := CubeSphere.QUADS

var _terrain: WorldTerrain

func before_each():
	var r := WorldRecipe.from_seed(1337)
	r.radius_m = 60000.0
	r.relief_m = 1200.0
	_terrain = WorldTerrain.new(r)

func _abs(c: TerrainChunkData, i: int, j: int) -> Vector3:
	return c.grid[j * (N + 1) + i] + Vector3(c.centre)

func test_the_same_key_gives_the_same_chunk():
	var a := TerrainChunkData.build(_terrain, Vector4i(2, 5, 7, 11))
	var b := TerrainChunkData.build(WorldTerrain.new(_terrain.recipe), Vector4i(2, 5, 7, 11))
	assert_eq(a.centre, b.centre)
	assert_eq(a.positions, b.positions)
	assert_eq(a.colours, b.colours)

func test_numbers_are_chunk_sized_and_finite():
	for key in [Vector4i(0, 0, 0, 0), Vector4i(4, 12, 2000, 1000)]:
		var c := TerrainChunkData.build(_terrain, key)
		var reach := CubeSphere.edge_m(_terrain.radius, key.y) * 1.5 + _terrain.relief
		for p in c.positions:
			assert_true(p.is_finite())
			assert_lte(p.length(), reach, "%s: chunk-relative, never world-sized" % key)

func test_neighbours_on_a_face_share_their_edge():
	var a := TerrainChunkData.build(_terrain, Vector4i(1, 6, 20, 30))
	var b := TerrainChunkData.build(_terrain, Vector4i(1, 6, 21, 30))
	for j in N + 1:
		assert_almost_eq(_abs(a, N, j), _abs(b, 0, j), Vector3.ONE * 0.01)

func test_neighbours_across_a_cube_edge_share_their_edge():
	# Face 0's u = +1 edge is face 5's u = -1 edge, with the same v.
	var a := TerrainChunkData.build(_terrain, Vector4i(0, 2, 3, 1))
	var b := TerrainChunkData.build(_terrain, Vector4i(5, 2, 0, 1))
	for j in N + 1:
		assert_almost_eq(_abs(a, N, j), _abs(b, 0, j), Vector3.ONE * 0.01)

func test_ground_then_skirts_and_collision_is_the_ground_drawn():
	var c := TerrainChunkData.build(_terrain, Vector4i(3, 7, 40, 90))
	var ground := N * N * 2 * 3
	var skirts := 4 * N * 4 * 3
	assert_eq(c.positions.size(), ground + skirts)
	assert_eq(c.normals.size(), c.positions.size())
	assert_eq(c.colours.size(), c.positions.size())
	assert_eq(c.faces.size(), ground)
	for k in ground:
		assert_eq(c.faces[k], c.positions[k])

func test_ground_faces_look_outward():
	var c := TerrainChunkData.build(_terrain, Vector4i(4, 9, 300, 200))
	for t in range(0, N * N * 2 * 3, 3):
		var mid := (c.positions[t] + c.positions[t + 1] + c.positions[t + 2]) / 3.0 + Vector3(c.centre)
		assert_gt(c.normals[t].dot(mid.normalized()), 0.0)

func test_a_chunk_builds_in_time():
	var t0 := Time.get_ticks_usec()
	for k in 5:
		TerrainChunkData.build(_terrain, Vector4i(k, 10, 300 + k, 400))
	var ms := (Time.get_ticks_usec() - t0) / 5000.0
	gut.p("a chunk builds in %.1f ms on one thread (spec §5.6: 10 ms)" % ms)
	assert_lt(ms, 40.0, "far over budget: see the spec's fallbacks")

## Task 7b: a chunk built for collision alone (WorldSurface's for a finest
## chunk only an anchor wants solid) has the full build's grid and faces to
## the bit, boulders and all, and nothing to draw. Collision keeps full detail
## at every depth (the wadis land spec §8.2): a coarser one built for it is the
## full build of its key, not the drawn one, which leaves detail out.
func test_a_chunk_built_for_collision_alone_is_as_solid():
	var finest := CubeSphere.depth_for(_terrain.radius)
	for key in [Vector4i(2, 5, 7, 11), Vector4i(4, finest, 2000, 1000), Vector4i(1, finest, 77, 4001)]:
		var whole := TerrainChunkData.build(_terrain, key, false, key.y < finest)
		var solid := TerrainChunkData.build(_terrain, key, true)
		assert_true(solid.solid_only)
		assert_false(whole.solid_only)
		assert_eq(solid.centre, whole.centre)
		assert_eq(solid.grid, whole.grid, "%s: the same ground" % key)
		assert_eq(solid.faces, whole.faces, "%s: the same collision" % key)
		assert_eq(solid.positions.size(), 0, "nothing drawn")
		assert_eq(solid.colours.size(), 0)
	# And the shape WorldSurface makes of it holds exactly those faces.
	var c := TerrainChunkData.build(_terrain, Vector4i(4, finest, 2000, 1000), true)
	var shape := WorldSurface.shape_of(c)
	assert_true(shape.backface_collision)
	assert_eq(shape.get_faces(), c.faces)

# --- detail by level (the wadis land spec §8.2) ---------------------------------

## WADIS (1337's p3), its plan built once for all of these.
var _wadis_recipe: WorldRecipe

func _wadis() -> WorldRecipe:
	if _wadis_recipe == null:
		_wadis_recipe = SystemRecipe.from_seed(1337).body(&"p3").recipe
	return _wadis_recipe

## The first seed whose world is `archetype`.
func _seed_of(archetype: WorldRecipe.Archetype) -> int:
	var k := 0
	while WorldRecipe.from_seed(k).archetype != archetype:
		k += 1
	return k

func _dir() -> Vector3:
	return Vector3(0.31, -0.52, 0.79).normalized()

## Where _mean_error looks: on WADIS a canyon's wall, a range's spine, a butte
## and the first shore site, from its plan, and a few seeded places; on any
## other world the seeded places.
func _spots(t: WorldTerrain) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	for k in 4:
		var v := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))
		out.append(v.normalized())
	if t.plan == null:
		return out
	var shapes := t.plan.shapes
	var canyon: Dictionary = shapes.canyons[0]
	var path: PackedVector3Array = canyon.path
	var mid := path.size() / 2
	# Half the floor and a third of the walls out from the centreline.
	var side := path[mid].cross(path[mid + 1] - path[mid]).normalized()
	var out_m := float(canyon.half_floor[mid]) + float(canyon.rim[mid]) * WorldPlan.CANYON_WALL_RUN * 0.3
	out.append(path[mid].rotated(path[mid].cross(side).normalized(), out_m / t.radius))
	var spine: PackedVector3Array = shapes.ranges[0].spine
	out.append(spine[spine.size() / 2])
	out.append(shapes.buttes[0].dir)
	for s in t.plan.sites:
		if s.kind == PlanSite.Kind.SHORE:
			out.append(s.dir)
			break
	return out

## The mean, over one chunk of `t` at `depth` round each of _spots, of each grid
## point's distance from the full-detail ground's mean over the quad round it
## (4 x 4 heights), the point drawn with detail by level (`detail`) or at full
## detail, as every chunk was before it.
func _mean_error(t: WorldTerrain, depth: int, detail: bool) -> float:
	var q := TerrainChunkData.quad_m_of(t, depth) if detail else 0.0
	var sum := 0.0
	var count := 0
	for spot in _spots(t):
		var key := CubeSphere.key_for(spot, depth)
		var rect := CubeSphere.node_rect(key)
		var step := rect.z / N
		for j in range(0, N + 1, 2):
			for i in range(0, N + 1, 2):
				var mean := 0.0
				for b in 4:
					for a in 4:
						mean += t.height_at(CubeSphere.direction(key.x, rect.x + (i + (a + 0.5) / 4.0 - 0.5) * step,
							rect.y + (j + (b + 0.5) / 4.0 - 0.5) * step))
				mean /= 16.0
				sum += absf(t.height_at(TerrainChunkData.corner_dir(key, i, j), q) - mean)
				count += 1
	var e := sum / count
	gut.p("depth %d, %s: %.3f m from the quads' means" % [depth, "by level" if detail else "full detail", e])
	return e

## The least time, over three tries, that a dozen of WADIS's chunks at `depth`
## take to build, microseconds: with detail by level (`detail`) or at full
## detail.
func _build_usec(r: WorldRecipe, depth: int, detail: bool) -> int:
	var t := WorldTerrain.new(r)
	var rng := RandomNumberGenerator.new()
	rng.seed = 14
	var keys: Array[Vector4i] = []
	for k in 12:
		var v := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))
		keys.append(CubeSphere.key_for(v.normalized(), depth))
	var best := 1 << 62
	for attempt in 3:
		var t0 := Time.get_ticks_usec()
		for key in keys:
			TerrainChunkData.build(t, key, false, not detail)
		best = mini(best, Time.get_ticks_usec() - t0)
	gut.p("%d chunks at depth %d, %s: %.1f ms each" % [keys.size(), depth, "by level" if detail else "full detail",
		best / 1000.0 / keys.size()])
	return best

func test_the_finest_chunks_are_full_detail_to_the_bit():
	for r in [_wadis(), WorldRecipe.from_seed(_seed_of(WorldRecipe.Archetype.RIDGED))]:
		var t := WorldTerrain.new(r)
		var k := CubeSphere.key_for(_dir(), CubeSphere.depth_for(t.radius))
		var c := TerrainChunkData.build(t, k)
		for j in CubeSphere.QUADS + 1:
			for i in CubeSphere.QUADS + 1:
				assert_eq(c.grid[j * (CubeSphere.QUADS + 1) + i],
					TerrainChunkData.ground_point(t, TerrainChunkData.corner_dir(k, i, j), c.centre))

func test_coarse_chunks_sit_nearer_the_ground_they_stand_for():
	# each grid point's error against the mean full-detail height over its quad is no worse than today's
	for r in [_wadis(), WorldRecipe.from_seed(_seed_of(WorldRecipe.Archetype.ROLLING))]:
		var t := WorldTerrain.new(r)
		for depth in [6, 8, 10]:
			var e_new := _mean_error(t, depth, true)
			var e_old := _mean_error(t, depth, false)
			assert_lte(e_new, e_old + 0.01)

func test_a_coarse_chunk_builds_faster():
	assert_lt(_build_usec(_wadis(), 8, true), _build_usec(_wadis(), 8, false))

## A coarse chunk's grid points are the ground at its own detail, and so is
## what drawn_altitude_of measures against at its depth; at the finest depth,
## full detail, what solid_altitude_of measures against.
func test_a_chunk_draws_the_detail_of_its_depth():
	var t := WorldTerrain.new(_wadis())
	var finest := CubeSphere.depth_for(t.radius)
	assert_eq(TerrainChunkData.quad_m_of(t, finest), 0.0, "full detail at the finest depth")
	for depth in [5, 8, finest - 1]:
		var q := TerrainChunkData.quad_m_of(t, depth)
		assert_almost_eq(q, CubeSphere.edge_m(t.radius, depth) / N, 1e-9, "depth %d: its quad's edge" % depth)
		var k := CubeSphere.key_for(_dir(), depth)
		var c := TerrainChunkData.build(t, k)
		for j in N + 1:
			for i in N + 1:
				assert_eq(c.grid[j * (N + 1) + i], TerrainChunkData.ground_point(t, TerrainChunkData.corner_dir(k, i, j), c.centre, q))
		# A point on one of its triangles (i00-i10-i11 of quad 7, 5) is on the
		# ground drawn_altitude_of measures at that depth.
		var i00 := 5 * (N + 1) + 7
		var p := c.grid[i00] + (c.grid[i00 + 1] - c.grid[i00]) * 0.6 + (c.grid[i00 + N + 2] - c.grid[i00 + 1]) * 0.3
		assert_almost_eq(TerrainChunkData.drawn_altitude_of(t, p + Vector3(c.centre), depth), 0.0, 0.05,
			"depth %d: on the drawn ground" % depth)

## How far `p` is from the nearest of `c`'s drawn triangles (their corners and
## `p` in the same frame), by the plane when it lands inside the triangle and the
## edges when it does not; `only_near` skips triangles whose plane is further.
func _distance_to_surface(c: TerrainChunkData, p: Vector3) -> float:
	var best := INF
	for t in c.faces.size() / 3:
		var a := c.faces[t * 3]
		var b := c.faces[t * 3 + 1]
		var d := c.faces[t * 3 + 2]
		var n := (b - a).cross(d - a).normalized()
		if absf(n.dot(p - a)) >= minf(best, 1.0):
			continue
		var inside := (b - a).cross(p - a).dot(n) >= -1e-3 and (d - b).cross(p - b).dot(n) >= -1e-3 \
			and (a - d).cross(p - d).dot(n) >= -1e-3
		var dist := absf(n.dot(p - a)) if inside else minf(minf(
			Geometry3D.get_closest_point_to_segment(p, a, b).distance_to(p),
			Geometry3D.get_closest_point_to_segment(p, b, d).distance_to(p)),
			Geometry3D.get_closest_point_to_segment(p, d, a).distance_to(p))
		best = minf(best, dist)
	return best

func test_a_childs_coarse_shape_is_its_parents_drawn_surface():
	var t := WorldTerrain.new(_wadis())
	var parent_key := CubeSphere.key_for(_dir(), 9)
	var parent := TerrainChunkData.build(t, parent_key)
	for child_key in CubeSphere.children(parent_key):
		var c := TerrainChunkData.build(t, child_key)
		assert_eq(c.coarse.size(), c.positions.size())
		for v in range(0, N * N * 6, 37):
			# In the parent's frame; the whole-metre difference is exact, a world-sized sum is not.
			var in_parent := c.coarse[v] + Vector3(c.centre - parent.centre)
			assert_lt(_distance_to_surface(parent, in_parent), 0.001)

## Each ground triangle of a chunk lies in one of its parent's (the split of
## build() and of _parent_grid agree), and is lit as that one is at ease 0
## (the wadis land spec §8.6): at depth 9 and at the finest depth, drawn at
## full detail, every one of its four children's.
func test_ease_normal_is_the_parents_normal():
	var t := WorldTerrain.new(_wadis())
	var half := N / 2
	# A coarse depth three over the finest (10.5 m quads on the 54.6 km WADIS,
	# where this was 9; on the 27.5 km one depth 9's are 5.3 m, the plains' roll
	# too smooth there to light a child otherwise than its parent), and the finest.
	var finest := CubeSphere.depth_for(t.radius)
	for depth in [finest - 3, finest]:
		var parent_key := CubeSphere.key_for(_dir(), depth - 1)
		var parent := TerrainChunkData.build(t, parent_key)
		assert_false(parent.water_only, "dry ground")
		var differs := 0
		for child_key in CubeSphere.children(parent_key):
			var c := TerrainChunkData.build(t, child_key)
			assert_eq(c.ease_normal.size(), c.positions.size() * 3)
			var ox := (child_key.z & 1) * half
			var oy := (child_key.w & 1) * half
			for j in N:
				for i in N:
					for tri in 2:
						# The triangle's middle in the parent's quad, (0..1, 0..1): which of its two it is in.
						var a := ((i & 1) + (2.0 / 3.0 if tri == 0 else 1.0 / 3.0)) * 0.5
						var b := ((j & 1) + (1.0 / 3.0 if tri == 0 else 2.0 / 3.0)) * 0.5
						var pv := (((oy + (j >> 1)) * N + ox + (i >> 1)) * 2 + (0 if a >= b else 1)) * 3
						var want := parent.normals[pv]
						var v := ((j * N + i) * 2 + tri) * 3
						for corner in 3:
							var at := (v + corner) * 3
							var got := Vector3(c.ease_normal[at], c.ease_normal[at + 1], c.ease_normal[at + 2])
							assert_almost_eq(got, want, Vector3.ONE * 2e-4, "depth %d %s quad (%d, %d) tri %d" % [depth, child_key, i, j, tri])
						if c.normals[v].angle_to(want) > 0.001:
							differs += 1
		gut.p("depth %d: %d triangles lit otherwise than their parent's" % [depth, differs])
		assert_gt(differs, 0, "depth %d: the parent's light is not the child's own" % depth)

func test_a_chunk_with_nothing_to_ease_eases_no_normal():
	var t := WorldTerrain.new(_wadis())
	for c in [TerrainChunkData.build(t, Vector4i(2, 0, 0, 0)), TerrainChunkData.build(t, CubeSphere.key_for(_dir(), 9), false, true)]:
		assert_eq(c.ease_normal.size(), c.normals.size() * 3)
		for v in c.normals.size():
			assert_eq(Vector3(c.ease_normal[v * 3], c.ease_normal[v * 3 + 1], c.ease_normal[v * 3 + 2]), c.normals[v])

func test_a_root_chunk_and_a_full_one_have_nothing_to_ease():
	var t := WorldTerrain.new(_wadis())
	var root := TerrainChunkData.build(t, Vector4i(2, 0, 0, 0))
	assert_eq(root.coarse, root.positions)
	var full := TerrainChunkData.build(t, CubeSphere.key_for(_dir(), 9), false, true)
	assert_eq(full.coarse, full.positions)
	var solid := TerrainChunkData.build(t, CubeSphere.key_for(_dir(), 9), true)
	assert_eq(solid.coarse.size(), 0)

func test_a_skirt_eases_with_its_edge_vertex():
	var t := WorldTerrain.new(_wadis())
	var c := TerrainChunkData.build(t, CubeSphere.key_for(_dir(), 9))
	var ground := N * N * 6
	# The first skirt: p, q, q2, p, q2, p2 ..: q2 and q (and p2 and p) move together.
	var from_q := c.coarse[ground + 1] - c.positions[ground + 1]
	var from_q2 := c.coarse[ground + 2] - c.positions[ground + 2]
	assert_almost_eq(from_q2, from_q, Vector3.ONE * 1e-4)

# --- smooth light on a snow world's far slopes (Task 15c) ---------------------------

var _kindl_recipe: WorldRecipe

## Kindl (1337's p3.m1), the snow moon.
func _kindl() -> WorldTerrain:
	if _kindl_recipe == null:
		_kindl_recipe = SystemRecipe.from_seed(1337).body(&"p3.m1").recipe
	return WorldTerrain.new(_kindl_recipe)

## A direction high on one of `t`'s ranges, where the slopes are steep: the first
## of a seeded walk whose range mask is over 0.6.
func _on_a_range(t: WorldTerrain) -> Vector3:
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	for k in 100000:
		var d := WorldTerrain._direction(rng)
		if t.range_at(d) > 0.6:
			return d
	return Vector3.ZERO

## The ground of `t` at direction `x`, at the detail `q`, from the world's centre.
func _ground_at(t: WorldTerrain, x: Vector3, q: float) -> Vector3:
	var u := x.normalized()
	return u * (t.radius + t.height_at(u, q))

## The ground's own normal at `d` on `t` at the detail `q`: across `q` metres
## either way east-west and north-south, outward.
func _height_field_normal(t: WorldTerrain, d: Vector3, q: float) -> Vector3:
	var up := d.normalized()
	var east := Vector3.UP.cross(up).normalized()
	var north := up.cross(east).normalized()
	var a := q / t.radius
	var n := (_ground_at(t, up + east * a, q) - _ground_at(t, up - east * a, q)).cross(
		_ground_at(t, up + north * a, q) - _ground_at(t, up - north * a, q)).normalized()
	return n if n.dot(up) > 0.0 else -n

## Each drawn ground vertex of `c`'s index in its grid.
func _grid_index_of_vertices(c: TerrainChunkData) -> PackedInt32Array:
	var at := {}
	for k in c.grid.size():
		at[c.grid[k]] = k
	var out := PackedInt32Array()
	for v in N * N * 6:
		out.append(at[c.positions[v]])
	return out

## On a snow world a chunk whose quads are SMOOTH_FROM_QUAD or more is lit by
## the ground's own normal at each grid point, so a low sun falls off across a
## slope instead of flipping facet by facet (the stripes); where no forest ground
## is drawn (quads under FOREST_GROUND_QUAD) its colours stay one a triangle.
func test_a_snow_worlds_far_chunks_are_lit_by_the_grounds_own_normal():
	var t := _kindl()
	var d := _on_a_range(t)
	assert_ne(d, Vector3.ZERO, "a range on Kindl")
	for depth in [3, 4, 5]:
		var q := TerrainChunkData.quad_m_of(t, depth)
		assert_gte(q, TerrainChunkData.SMOOTH_FROM_QUAD, "depth %d is far" % depth)
		var c := TerrainChunkData.build(t, CubeSphere.key_for(d, depth))
		assert_eq(c.grid_normals.size(), c.grid.size(), "depth %d: a normal a grid point" % depth)
		var index := _grid_index_of_vertices(c)
		var smooth := 0
		for tri in N * N * 2:
			var v := tri * 3
			for corner in 3:
				assert_eq(c.normals[v + corner], c.grid_normals[index[v + corner]])
			if c.normals[v] != c.normals[v + 1] or c.normals[v] != c.normals[v + 2]:
				smooth += 1
			if q < WorldTerrain.FOREST_GROUND_QUAD:
				assert_eq(c.colours[v], c.colours[v + 1], "one colour a triangle")
				assert_eq(c.colours[v], c.colours[v + 2], "one colour a triangle")
		assert_eq(smooth, N * N * 2, "depth %d: every triangle's light varies across it" % depth)
		var worst := 0.0
		var sum := 0.0
		for k in c.grid.size():
			var want := _height_field_normal(t, c.grid[k] + Vector3(c.centre), q)
			var off := rad_to_deg(c.grid_normals[k].angle_to(want))
			worst = maxf(worst, off)
			sum += off
		gut.p("depth %d (%.1f m quads): grid normals %.2f deg from the height field's on average, %.2f at worst" % [
			depth, q, sum / c.grid.size(), worst])
		# Two estimates of one slope, across the lattice's axes and its spans and
		# across east and north a quad either way: on a steep range they part by a
		# few degrees where the ground turns within a quad (about 6 at worst).
		assert_lt(sum / c.grid.size(), 2.5, "depth %d: the ground's own normal" % depth)
		assert_lt(worst, 8.0, "depth %d: the ground's own normal" % depth)

## The near ground keeps its chunky facets (docs/design/visual-style.md): a snow
## world's chunks with smaller quads, and every chunk of every other world, are
## flat-shaded, one normal a triangle.
func test_near_chunks_and_other_worlds_stay_faceted():
	var kindl := _kindl()
	var on_kindl := _on_a_range(kindl)
	var wadis := WorldTerrain.new(_wadis())
	var ridged := WorldTerrain.new(WorldRecipe.from_seed(_seed_of(WorldRecipe.Archetype.RIDGED)))
	var cases := [[kindl, on_kindl, 6], [kindl, on_kindl, CubeSphere.depth_for(kindl.radius)],
		[wadis, _dir(), 3], [wadis, _dir(), 5], [ridged, _dir(), 3]]
	for each: Array in cases:
		var t: WorldTerrain = each[0]
		var c := TerrainChunkData.build(t, CubeSphere.key_for(each[1], each[2]))
		assert_eq(c.grid_normals.size(), 0, "depth %d: flat-shaded" % each[2])
		for v in range(0, N * N * 6, 3):
			assert_eq(c.normals[v], c.normals[v + 1])
			assert_eq(c.normals[v], c.normals[v + 2])

## On a snow world a far chunk (quads FOREST_GROUND_QUAD or more, lit smoothly)
## blends its forest into the ground round it per vertex (WorldTerrain.forest_share
## at each grid point), so the GPU draws a soft edge, not a triangle's hard one: at
## a forest's edge a triangle's three colours differ, and a vertex wholly in the
## forest is the forest's colour. The near chunks (smaller quads) keep one colour
## a triangle (docs/design/visual-style.md), and so does every chunk of every
## other world.
func test_a_snow_worlds_far_chunks_blend_their_forests_per_vertex():
	var t := _kindl()
	var rng := RandomNumberGenerator.new()
	rng.seed = 37
	var q3 := TerrainChunkData.quad_m_of(t, 3)
	var edge := Vector3.ZERO
	for k in 100000:
		var d := WorldTerrain._direction(rng)
		var s := t.forest_share(d, 0.0, q3)
		if s > 0.3 and s < 0.7:
			edge = d
			break
	assert_ne(edge, Vector3.ZERO, "a forest's edge on Kindl")
	var forest: Color = SpacePalette.WORLDS[SpacePalette.SNOW_PALETTE][&"forest"]
	var forest_shades: Array[Color] = []
	for shade in SpacePalette.SHADES.size():
		forest_shades.append(SpacePalette.shade(forest, shade))
	for depth in [2, 3, 4]:
		var c := TerrainChunkData.build(t, CubeSphere.key_for(edge, depth))
		assert_gte(c.quad_m, WorldTerrain.FOREST_GROUND_QUAD)
		var blended := 0
		var whole := 0
		for v in range(0, N * N * 6, 3):
			if c.colours[v] != c.colours[v + 1] or c.colours[v] != c.colours[v + 2]:
				blended += 1
		for k in N * N * 6:
			if forest_shades.has(c.colours[k]):
				whole += 1
		gut.p("depth %d: %d of %d triangles blend, %d vertices wholly forest" % [depth, blended, N * N * 2, whole])
		assert_gt(blended, 0, "depth %d: a soft edge" % depth)
		assert_gt(whole, 0, "depth %d: the forest's own colour inside it" % depth)
	# Near chunks and other worlds: one colour a triangle.
	var wadis := WorldTerrain.new(_wadis())
	for each: Array in [[t, edge, 5], [t, edge, 6], [t, edge, CubeSphere.depth_for(t.radius)],
			[wadis, _dir(), 3], [wadis, _dir(), 5]]:
		var w: WorldTerrain = each[0]
		var c := TerrainChunkData.build(w, CubeSphere.key_for(each[1], each[2]))
		for v in range(0, N * N * 6, 3):
			assert_eq(c.colours[v], c.colours[v + 1], "depth %d: one colour a triangle" % each[2])
			assert_eq(c.colours[v], c.colours[v + 2], "depth %d: one colour a triangle" % each[2])

## Where the firs hand over to the forest ground (depth 4, Task 15d fix round 1)
## a chunk's per-vertex forest is the firs' own decision at its grid points:
## whole at a grid point where ground_at, at the chunk's detail and the slope the
## chunk lights it by, says forest; none where it says a ground a forest stands on
## (snow, packed snow, dust). So the per-vertex sampling cannot drift from it.
func test_a_depth_4_chunks_forest_is_the_firs_decision_at_its_grid_points():
	var t := _kindl()
	var depth := CubeSphere.depth_for(t.radius)
	while depth > 0 and TerrainChunkData.quad_m_of(t, depth) < WorldTerrain.FOREST_GROUND_QUAD:
		depth -= 1
	var q4 := TerrainChunkData.quad_m_of(t, depth)
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var forest := 0
	var open := 0
	var bare := {&"ice": 0, &"rock": 0, &"basalt": 0}
	# Six chunks centred on firs, then two on ice and two on rock, which the forest never covers.
	var wanted := {&"forest": 6, &"ice": 2, &"rock": 2}
	var tries := 0
	while wanted.values().max() > 0 and tries < 200000:
		tries += 1
		var d := WorldTerrain._direction(rng)
		var kind := &"forest" if t.in_forest(d, t.slope_at(d)) else t.ground_at(d, t.slope_at(d), q4)
		if int(wanted.get(kind, 0)) <= 0:
			continue
		wanted[kind] -= 1
		var key := CubeSphere.key_for(d, depth)
		var c := TerrainChunkData.build(t, key)
		assert_eq(c._forest_shares.size(), c.grid.size(), "a share a grid point")
		for j in N + 1:
			for i in N + 1:
				var k := j * (N + 1) + i
				var at := TerrainChunkData.corner_dir(key, i, j)
				var ground := t.ground_at(at, c.grid_normals[k].angle_to(at), q4)
				var share := c._forest_shares[k]
				if ground == &"forest":
					forest += 1
					assert_eq(share, 1.0, "forest at grid point %d of %s" % [k, key])
				elif ground in [&"ground_low", &"ground_high", &"dust"]:
					open += 1
					assert_eq(share, 0.0, "open at grid point %d of %s" % [k, key])
				elif bare.has(ground):
					# Ice, rock and a cone come before the forest in ground_at (and a far chunk never
					# tints them: test_far_chunks_never_tint_ice_or_rock_with_forest). The share is
					# still the firs' decision there: never on rock (steeper than FOREST_SLOPE) or a
					# cone; on a coarse chunk's widened ice (SNOW_ICE_WIDEN) it may be whole.
					bare[ground] += 1
					var near := t._forest(at.normalized(), c.grid_normals[k].angle_to(at), q4)
					assert_eq(share, 1.0 if near else 0.0, "%s at grid point %d of %s" % [ground, k, key])
					if ground != &"ice":
						assert_eq(share, 0.0, "no forest on %s at grid point %d of %s" % [ground, k, key])
	gut.p("depth %d: %d grid points forest, %d open, %s bare, all as ground_at" % [depth, forest, open, bare])
	assert_eq(wanted.values().max(), 0, "chunks found on firs, ice and rock")
	assert_gt(forest, 50)
	assert_gt(open, 50)
	assert_gt(bare[&"ice"], 0, "ice points")
	assert_gt(bare[&"rock"], 0, "rock points")

## A far chunk never tints ice, rock or a cone's basalt with its forest (Task 15d
## fix round 1): as ground_at puts them before the forest, a triangle of one of
## them is that colour at all three corners, whatever the forest's share at them.
## Over far chunks by Kindl's forests.
func test_far_chunks_never_tint_ice_or_rock_with_forest():
	var t := _kindl()
	var p: Dictionary = SpacePalette.WORLDS[SpacePalette.SNOW_PALETTE]
	var kept: Array[Color] = []
	for key: StringName in [&"ice", &"rock", &"basalt"]:
		for shade in SpacePalette.SHADES.size():
			kept.append(SpacePalette.shade(p[key], shade))
	var rng := RandomNumberGenerator.new()
	rng.seed = 43
	var by_forest := 0
	var tinted := 0
	var chunks := 0
	var tries := 0
	while chunks < 40 and tries < 4000:
		tries += 1
		var d := WorldTerrain._direction(rng)
		if t.forest_share(d, 0.0, TerrainChunkData.quad_m_of(t, 3)) <= 0.0:
			continue
		chunks += 1
		for depth in [2, 3]:
			var c := TerrainChunkData.build(t, CubeSphere.key_for(d, depth))
			var index := _grid_index_of_vertices(c)
			for v in range(0, N * N * 6, 3):
				if not (kept.has(c.colours[v]) or kept.has(c.colours[v + 1]) or kept.has(c.colours[v + 2])):
					continue
				if c._forest_shares[index[v]] + c._forest_shares[index[v + 1]] + c._forest_shares[index[v + 2]] > 0.0:
					by_forest += 1
				if c.colours[v] != c.colours[v + 1] or c.colours[v] != c.colours[v + 2]:
					tinted += 1
	gut.p("%d chunks: %d ice, rock or basalt triangles with a corner in forest, %d tinted" % [chunks, by_forest, tinted])
	assert_gt(by_forest, 0, "ice or rock by a forest to look at")
	assert_eq(tinted, 0, "ice and rock keep their own colour")

## Two neighbours lit smoothly light their shared edge alike: no seam between them.
func test_smooth_neighbours_light_their_shared_edge_alike():
	var t := _kindl()
	var k := CubeSphere.key_for(_on_a_range(t), 4)
	var right := Vector4i(k.x, k.y, k.z + 1, k.w) if k.z + 1 < (1 << k.y) else Vector4i(k.x, k.y, k.z - 1, k.w)
	var a := TerrainChunkData.build(t, k)
	var b := TerrainChunkData.build(t, right)
	var ia := N if right.z > k.z else 0
	assert_eq(a.grid_normals.size(), a.grid.size())
	assert_eq(b.grid_normals.size(), b.grid.size())
	for j in N + 1:
		var na := a.grid_normals[j * (N + 1) + ia]
		var nb := b.grid_normals[j * (N + 1) + N - ia]
		assert_lt(na.angle_to(nb), 1e-4, "row %d" % j)

## The barycentric weights of `p` in triangle a b c.
func _barycentric(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var v0 := b - a
	var v1 := c - a
	var v2 := p - a
	var d00 := v0.dot(v0)
	var d01 := v0.dot(v1)
	var d11 := v1.dot(v1)
	var d20 := v2.dot(v0)
	var d21 := v2.dot(v1)
	var den := d00 * d11 - d01 * d01
	var wb := (d11 * d20 - d01 * d21) / den
	var wc := (d00 * d21 - d01 * d20) / den
	return Vector3(1.0 - wb - wc, wb, wc)

## Where the parent is lit smoothly, a child eases from the light the parent
## draws where each vertex lies (the parent's vertex normals across its triangle,
## as the GPU blends them), so there is no pop where depths meet: for a child lit
## smoothly too (depth 5 from 4) and for a flat-shaded one (depth 6 from 5).
func test_a_smooth_parent_lights_its_childs_ease():
	var t := _kindl()
	var d := _on_a_range(t)
	var half := N / 2
	for depth in [5, 6]:
		var parent_key := CubeSphere.key_for(d, depth - 1)
		var parent := TerrainChunkData.build(t, parent_key)
		assert_gt(parent.grid_normals.size(), 0, "the parent is lit smoothly")
		var worst := 0.0
		for child_key in CubeSphere.children(parent_key):
			var c := TerrainChunkData.build(t, child_key)
			assert_eq(c.ease_normal.size(), c.positions.size() * 3)
			var ox := (child_key.z & 1) * half
			var oy := (child_key.w & 1) * half
			for j in N:
				for i in N:
					for tri in 2:
						# Which of the parent's triangles this one lies in (as test_ease_normal_is_the_parents_normal).
						var a := ((i & 1) + (2.0 / 3.0 if tri == 0 else 1.0 / 3.0)) * 0.5
						var b := ((j & 1) + (1.0 / 3.0 if tri == 0 else 2.0 / 3.0)) * 0.5
						var pv := (((oy + (j >> 1)) * N + ox + (i >> 1)) * 2 + (0 if a >= b else 1)) * 3
						var v := ((j * N + i) * 2 + tri) * 3
						for corner in 3:
							var at := c.coarse[v + corner] + Vector3(c.centre - parent.centre)
							var w := _barycentric(at, parent.positions[pv], parent.positions[pv + 1], parent.positions[pv + 2])
							var want := (parent.normals[pv] * w.x + parent.normals[pv + 1] * w.y
								+ parent.normals[pv + 2] * w.z).normalized()
							var e := (v + corner) * 3
							var got := Vector3(c.ease_normal[e], c.ease_normal[e + 1], c.ease_normal[e + 2])
							worst = maxf(worst, got.angle_to(want))
		gut.p("depth %d: ease normals at most %.5f deg from the parent's drawn light" % [depth, rad_to_deg(worst)])
		assert_lt(rad_to_deg(worst), 0.05, "depth %d: eases from the parent's light" % depth)

## A smooth chunk with nothing to ease (a root) eases to its own light.
func test_a_smooth_root_eases_to_its_own_light():
	var c := TerrainChunkData.build(_kindl(), Vector4i(2, 0, 0, 0))
	assert_eq(c.grid_normals.size(), c.grid.size())
	for v in c.normals.size():
		assert_eq(Vector3(c.ease_normal[v * 3], c.ease_normal[v * 3 + 1], c.ease_normal[v * 3 + 2]), c.normals[v])

# --- the sea (the wadis land spec §7.2) ------------------------------------------

## The chunk at `depth` where the first shore site's land meets the water: the
## first place within 3 km of the site, walking out from it every 45 degrees in
## 25 m steps, whose ground is under the sea.
func _shore_key(t: WorldTerrain, depth: int) -> Vector4i:
	for s in t.plan.sites:
		if s.kind != PlanSite.Kind.SHORE:
			continue
		var a := s.dir.cross(Vector3.UP if absf(s.dir.y) < 0.9 else Vector3.RIGHT).normalized()
		var b := s.dir.cross(a)
		for m in range(0, 3000, 25):
			for k in 8:
				var way := a * cos(k * PI / 4.0) + b * sin(k * PI / 4.0)
				var d := (s.dir + way * (m / t.radius)).normalized()
				if t.height_at(d) < t.sea_level - 0.5:
					return CubeSphere.key_for(d, depth)
	fail_test("no shore found")
	return Vector4i.ZERO

## Up to `count` chunks at `depth` on the shoreline: from each shore site that
## stands on dry ground, out every 5 degrees in 10 m steps to the first ground
## under the sea (6 km at most), each chunk once.
func _shore_keys(t: WorldTerrain, depth: int, count: int) -> Array[Vector4i]:
	var out: Array[Vector4i] = []
	for s in t.plan.sites:
		if s.kind != PlanSite.Kind.SHORE or t.height_at(s.dir) < t.sea_level:
			continue
		var a := s.dir.cross(Vector3.UP if absf(s.dir.y) < 0.9 else Vector3.RIGHT).normalized()
		var b := s.dir.cross(a)
		for k in 72:
			var way := a * cos(k * PI / 36.0) + b * sin(k * PI / 36.0)
			for m in range(10, 6000, 10):
				var d := (s.dir + way * (m / t.radius)).normalized()
				if t.height_at(d) < t.sea_level:
					var key := CubeSphere.key_for(d, depth)
					if not out.has(key):
						out.append(key)
					break
			if out.size() >= count:
				return out
	return out

## The first chunk at `depth`, found along a seeded walk of directions, whose
## ground is all more than `under` m under the sea.
func _deep_key(t: WorldTerrain, depth: int) -> Vector4i:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 4000:
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))
		if d.length() < 0.1 or d.length() > 1.0:
			continue
		if t.height_at(d.normalized()) < t.sea_level - 100.0:
			var key := CubeSphere.key_for(d.normalized(), depth)
			if TerrainChunkData.build(t, key).water_only:
				return key
	fail_test("no chunk wholly under deep water")
	return Vector4i.ZERO

func test_a_chunk_by_the_shore_draws_its_water_at_sea_level():
	var t := WorldTerrain.new(_wadis())
	var c := TerrainChunkData.build(t, _shore_key(t, CubeSphere.depth_for(t.radius)))
	assert_gt(c.water_faces.size(), 0)
	for p in c.water_faces:
		assert_almost_eq((p + Vector3(c.centre)).length(), t.radius + t.sea_level, 0.01)

func test_the_water_is_drawn_with_the_ground_in_palette_colours_by_depth():
	var t := WorldTerrain.new(_wadis())
	var c := TerrainChunkData.build(t, _shore_key(t, CubeSphere.depth_for(t.radius)))
	var steps := {}
	for k in SpacePalette.SHADES.size():
		steps[t.sea_colour_at_depth((k + 0.5) / SpacePalette.SHADES.size() * WorldTerrain.SEA_COLOUR_DEEP)] = true
	var water := 0
	for v in c.positions.size():
		if absf((c.positions[v] + Vector3(c.centre)).length() - (t.radius + t.sea_level)) < 0.01:
			water += 1
			assert_true(steps.has(c.colours[v]), "a water vertex is one of the palette's steps")
	assert_gt(water, 0, "the water is in the drawn arrays")
	assert_gt(c.positions.size(), water, "and so is the ground")

func test_water_colours_come_from_the_palette():
	var desert: Dictionary = SpacePalette.WORLDS[SpacePalette.DESERT_PALETTE]
	assert_true(desert.has(&"sea_shallow") and desert.has(&"sea_deep"))
	var t := WorldTerrain.new(_wadis())
	assert_eq(t.sea_colour_at_depth(0.0), desert[&"sea_shallow"])
	assert_eq(t.sea_colour_at_depth(WorldTerrain.SEA_COLOUR_DEEP * 5.0), desert[&"sea_deep"])
	assert_eq(t.sea_colour_at_depth(-30.0), desert[&"sea_shallow"], "ground over the water counts as shallow")

func test_the_water_never_eases():
	var t := WorldTerrain.new(_wadis())
	var depth := CubeSphere.depth_for(t.radius) - 1
	var c := TerrainChunkData.build(t, _shore_key(t, depth))
	var level := t.radius + t.sea_level
	var held := 0
	for v in c.positions.size():
		if absf((c.positions[v] + Vector3(c.centre)).length() - level) < 0.001:
			held += 1
			assert_eq(c.coarse[v], c.positions[v], "a water vertex stays at sea level")
			assert_eq(Vector3(c.ease_normal[v * 3], c.ease_normal[v * 3 + 1], c.ease_normal[v * 3 + 2]), c.normals[v],
				"and lit as it is")
	assert_gt(held, 0)

func test_a_chunk_wholly_under_deep_water_draws_only_its_sheet():
	var t := WorldTerrain.new(_wadis())
	var key := _deep_key(t, CubeSphere.depth_for(t.radius))
	var c := TerrainChunkData.build(t, key)
	assert_true(c.water_only)
	var level := t.radius + t.sea_level
	assert_gt(c.positions.size(), 0)
	var n := CubeSphere.QUADS
	for p in c.positions:
		# The sheet, or its skirt below it.
		assert_lt((p + Vector3(c.centre)).length(), level + 0.01)
	assert_eq(c.water_faces.size(), n * n * 6, "two triangles a quad")
	assert_gt(c.faces.size(), 0, "the seabed is still solid")
	var shallow := TerrainChunkData.build(t, _shore_key(t, CubeSphere.depth_for(t.radius)))
	assert_false(shallow.water_only)

func test_a_world_with_no_sea_draws_no_water():
	var dry := WorldTerrain.new(WorldRecipe.from_seed(_seed_of(WorldRecipe.Archetype.ROLLING)))
	var c := TerrainChunkData.build(dry, CubeSphere.key_for(_dir(), CubeSphere.depth_for(dry.radius)))
	assert_eq(c.water_faces.size(), 0)
	assert_false(c.water_only)

func test_a_collision_chunk_carries_its_water_faces_and_no_drawing():
	var t := WorldTerrain.new(_wadis())
	var key := _shore_key(t, CubeSphere.depth_for(t.radius))
	var full := TerrainChunkData.build(t, key)
	var solid := TerrainChunkData.build(t, key, true)
	assert_eq(solid.water_faces, full.water_faces)
	assert_eq(solid.positions.size(), 0)

## A quad of `c` whose lowest corner of the parent's shape (_coarse_grid) is at
## least `by` metres under its lowest true corner: [quad index, the two radii].
func _quad_under_in_the_parent(c: TerrainChunkData, by: float) -> Array:
	var n := CubeSphere.QUADS
	for j in n:
		for i in n:
			var low := INF
			var true_low := INF
			for o: int in [0, 1, n + 1, n + 2]:
				var k := j * (n + 1) + i + o
				low = minf(low, (c._coarse_grid[k] + Vector3(c.centre)).length())
				true_low = minf(true_low, (c.grid[k] + Vector3(c.centre)).length())
			if true_low - low > by:
				return [j * n + i, low, true_low]
	return []

## Where a chunk eases up from its parent's shape the water must already be
## there: a quad whose true corners are all over the sea but whose parent's
## shape was under it draws water (it sits hidden under the ground that rises
## through it), or the swap pops a pit. WADIS's own coasts have none of these to
## the centimetre, so the sea is lowered onto a quad of dry, rolling ground.
func test_water_covers_where_the_parent_shape_was_under_the_sea():
	var t := WorldTerrain.new(_wadis())
	var n := CubeSphere.QUADS
	var depth := CubeSphere.depth_for(t.radius) - 2
	var found := []
	var key := Vector4i.ZERO
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for tries in 60:
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
		if t.height_at(d) < t.sea_level + 50.0:
			continue
		key = CubeSphere.key_for(d, depth)
		found = _quad_under_in_the_parent(TerrainChunkData.build(t, key), 0.5)
		if not found.is_empty():
			break
	assert_false(found.is_empty(), "a quad whose parent's shape is under its ground")
	if found.is_empty():
		return
	t.sea_level = (float(found[1]) + float(found[2])) * 0.5 - t.radius
	var c := TerrainChunkData.build(t, key)
	var level := t.radius + t.sea_level
	var surely := 0
	for j in n:
		for i in n:
			var low := INF
			for o: int in [0, 1, n + 1, n + 2]:
				low = minf(low, (c._coarse_grid[j * (n + 1) + i + o] + Vector3(c.centre)).length())
				low = minf(low, (c.grid[j * (n + 1) + i + o] + Vector3(c.centre)).length())
			if low < level - 0.1:
				surely += 1
	assert_gt(surely, 0)
	assert_gte(c.water_faces.size(), surely * 6, "water on every quad with a corner under the sea, in the true ground or the parent's shape")

## Task 22: a chunk built for collision wholly more than SEABED_REACH under the
## sea carries its water and leaves its seabed out: nothing that collides with
## the ground can come near it, a hull being stopped by the water first. The
## same chunk built to be drawn keeps its seabed (the drawn chunk is not the
## solid one).
func _left_out_key(t: WorldTerrain) -> Vector4i:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var depth := CubeSphere.depth_for(t.radius)
	for i in 4000:
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))
		if d.length() < 0.1 or d.length() > 1.0:
			continue
		if t.height_at(d.normalized()) < t.sea_level - 150.0:
			var key := CubeSphere.key_for(d.normalized(), depth)
			if TerrainChunkData.build(t, key, true).seabed_left_out:
				return key
	fail_test("no chunk wholly more than SEABED_REACH under the sea")
	return Vector4i.ZERO

func test_a_collision_chunk_over_deep_water_has_its_water_and_no_seabed():
	var t := WorldTerrain.new(_wadis())
	var key := _left_out_key(t)
	var solid := TerrainChunkData.build(t, key, true)
	var n := CubeSphere.QUADS
	assert_true(solid.seabed_left_out)
	assert_eq(solid.faces.size(), 0, "no seabed collision")
	assert_eq(solid.water_faces.size(), n * n * 6, "the whole sheet")
	assert_null(WorldSurface.shape_of(solid), "so no shape for it")
	assert_not_null(WorldSurface.water_shape_of(solid))
	var drawn := TerrainChunkData.build(t, key)
	assert_false(drawn.seabed_left_out)
	assert_gt(drawn.faces.size(), 0, "the drawn chunk keeps its seabed")

func test_a_collision_chunk_by_the_shore_keeps_its_seabed():
	var t := WorldTerrain.new(_wadis())
	var solid := TerrainChunkData.build(t, _shore_key(t, CubeSphere.depth_for(t.radius)), true)
	assert_false(solid.seabed_left_out)
	assert_gt(solid.faces.size(), 0)
	assert_gt(solid.water_faces.size(), 0)

func test_a_world_with_no_sea_leaves_no_seabed_out():
	var dry := WorldTerrain.new(WorldRecipe.from_seed(_seed_of(WorldRecipe.Archetype.ROLLING)))
	var c := TerrainChunkData.build(dry, CubeSphere.key_for(_dir(), CubeSphere.depth_for(dry.radius)), true)
	assert_false(c.seabed_left_out)
	assert_gt(c.faces.size(), 0)
