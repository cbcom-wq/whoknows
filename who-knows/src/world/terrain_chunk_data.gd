class_name TerrainChunkData
extends RefCounted

## One chunk of a world's ground (docs/superpowers/specs/2026-09-30-world-scale-design.md
## §5.2, §5.4): a quadtree node's QUADS x QUADS quads, flat-shaded with one
## colour a triangle (a snow world's far chunks lit smoothly, smooth_at, and their
## forests blended in per vertex, blends_forest), with a
## skirt round its edge to hide cracks against a coarser neighbour, as packed
## arrays for a mesh and for collision. Pure: built on a worker thread with that
## thread's own WorldTerrain.
##
## Every number is relative to `centre`, the chunk's middle rounded to whole
## metres, so no 32-bit float ever holds a world-sized offset: heights and
## the subtraction are done in 64-bit, and the node sits at
## body.point + centre in the universe.

## A skirt drops this many quads' edge below the ground.
const SKIRT_QUADS := 2.0
## On a snow world, a chunk whose quads are this many metres or more across is lit
## smoothly (grid_normals; Task 15c): Kindl's chunks from about 300 m out (depth 5's
## 21.5 m quads and coarser). Flat-shaded, their long thin facets under a low sun
## flip lit and unlit row by row across a far slope and draw dark stripes over a
## range; the near ground, finer than this, keeps its chunky facets
## (docs/design/visual-style.md).
const SMOOTH_FROM_QUAD := 20.0

var key: Vector4i
## The chunk's middle, body-local, whole metres.
var centre: Vector3i
## The (QUADS + 1)^2 ground points, relative to centre, row by row in v.
var grid := PackedVector3Array()
var positions := PackedVector3Array()
## Parallel to `positions`: where each vertex is on the drawn surface of this
## chunk's parent (the parent's own detail, its triangles), relative to this
## chunk's centre. The ground's easing shader blends from it to `positions`
## (WorldSurface.ground_material); equal to `positions` at depth 0, and for a
## chunk drawn at full detail whatever its depth. Empty for collision.
var coarse := PackedVector3Array()
## `coarse - positions`, three floats a vertex: what the easing shader reads
## (Mesh.ARRAY_CUSTOM0).
var ease_by := PackedFloat32Array()
## The furthest `ease_by` moves any vertex, metres: the mesh's bounds need this
## much more room while it eases.
var ease_reach := 0.0
var normals := PackedVector3Array()
## Parallel to `normals`, three floats a vertex: the normal of the parent's
## drawn triangle each vertex lies on in `coarse` (every one of this chunk's
## triangles lies in one of its parent's), which the easing shader blends from
## to `normals` by the same amount as the shape (Mesh.ARRAY_CUSTOM1; the wadis
## land spec §8.6); where the parent is lit smoothly, the light it draws at that
## point instead (_coarse_normals). A skirt's and the water's are their own. Empty
## for collision.
## Written a triangle at a time as it is made: a pass over every vertex after,
## on the build jobs that share the cores with the main thread, cost a chunk
## about a fifth more to build (Task 24a fix round 1).
var ease_normal := PackedFloat32Array()
## Parallel to `grid` on a chunk lit smoothly (smooth_at): the ground's own normal
## at each grid point, which its ground vertices are lit by instead of their
## triangle's (lattice_normals). Empty on a flat-shaded chunk. A triangle's colour
## still keys off its own slope.
var grid_normals := PackedVector3Array()
var colours := PackedColorArray()
## For collision: the ground's triangles, relative to centre, and at the
## world's finest depth its boulders' after them, then on snow its firs'
## (GroundCover.fir_faces).
var faces := PackedVector3Array()
## Built for collision alone: no positions, normals, colours or skirt (Task
## 7b: a finest chunk only an anchor wants solid skips the colours, about
## half a build). Its grid and faces are the full build's to the bit.
var solid_only := false
## The sea over this chunk (the wadis land spec §7.2), where a quad has a corner
## under WorldTerrain.sea_level: two triangles a quad at sea level, in the same
## arrays and so the same surface as the ground, coloured by the depth under
## them (WorldTerrain.sea_colour), with a skirt on the chunk's edge. Their
## vertices never ease (their `coarse` is where they are), so the water neither
## rises from the seabed nor sinks to a coarse parent's height.
## `water_faces` is those triangles alone, relative to centre, for collision.
## Built for collision alone too: the water's collision wants them and nothing else.
var water_faces := PackedVector3Array()
## A chunk wholly more than WorldTerrain.SEA_COLOUR_DEEP metres under the sea
## draws its sheet and no seabed (the seabed is still in `faces`: it is solid).
var water_only := false
## A collision build of a chunk wholly more than SEABED_REACH under the sea
## leaves its seabed out (`faces` is empty): nothing that collides with the
## ground can come within reach of it, a hull being stopped by the water body
## (`water_faces`) first. The same chunk built to be drawn keeps its seabed.
var seabed_left_out := false
## `water_faces` as a ConcavePolygonShape3D, when the builder made it; else null.
var water_shape: ConcavePolygonShape3D
## Its faces as a ConcavePolygonShape3D, when the builder made it (WorldSurface
## does on its worker, off the main thread); else null.
var shape: ConcavePolygonShape3D
## The detail its ground is drawn at (quad_m_of): its quads' edge in metres on a
## coarse chunk, 0 (full detail) at the finest depth and for collision.
var quad_m := 0.0
## Each grid point where the parent's drawn surface has it (see `coarse`).
var _coarse_grid := PackedVector3Array()
## Parallel to `grid`, where the parent is lit smoothly: the light it draws at
## each grid point (its grid points' normals blended across its triangle as the
## GPU blends them), what `ease_normal` eases from. Empty otherwise.
var _coarse_normals := PackedVector3Array()
## Parallel to `grid` on a chunk that blends its forest per vertex (blends_forest):
## the forest's share at each grid point, and its colour there where the share is
## over 0. Empty otherwise: one colour a triangle.
var _forest_shares := PackedFloat32Array()
var _forest_colours := PackedColorArray()
## The farthest any grid point is from the ground under the chunk's middle, in
## metres: from its centre, which is that ground rounded to the metre, so a metre
## more. How far past the focus's distance to that ground its ground reaches
## (WorldSurface.band_of).
var reach := 0.0

## How far under the sea a collision chunk's whole seabed must lie for it to be
## left out (seabed_left_out): the reach the ground is looked for within round
## a hull (TerrainCollider.REACH).
const SEABED_REACH := TerrainCollider.REACH

## `p_key`'s chunk, at the detail its quads can show (quad_m_of; the wadis land
## spec §8.2); for collision alone (`p_solid_only`) or with `p_full` at full
## detail whatever its depth, as every chunk was before detail by level.
static func build(terrain: WorldTerrain, p_key: Vector4i, p_solid_only := false, p_full := false) -> TerrainChunkData:
	var c := TerrainChunkData.new()
	c.key = p_key
	c.solid_only = p_solid_only
	c.quad_m = 0.0 if p_solid_only or p_full else quad_m_of(terrain, p_key.y)
	var n := CubeSphere.QUADS
	var rect := CubeSphere.node_rect(p_key)
	var step := rect.z / n
	c.centre = centre_of(terrain, p_key)
	var cx := float(c.centre.x)
	var cy := float(c.centre.y)
	var cz := float(c.centre.z)
	var dirs := PackedVector3Array()
	dirs.resize((n + 1) * (n + 1))
	c.grid.resize((n + 1) * (n + 1))
	var heights := PackedFloat64Array()
	heights.resize((n + 1) * (n + 1))
	# What the forest needs of each grid point's ground, kept from its height_at
	# (WorldTerrain.forest_ground) so _forest_at_grid never works it out again.
	var forests := not p_solid_only and blends_forest(terrain, c.quad_m)
	var forest_grounds := PackedFloat64Array()
	if forests:
		forest_grounds.resize((n + 1) * (n + 1))
	# corner_dir and ground_point, written out (this runs per grid point): the
	# same numbers to the bit, which GroundCover relies on.
	for j in n + 1:
		for i in n + 1:
			var d := CubeSphere.direction(p_key.x, rect.x + i * step, rect.y + j * step)
			var h := terrain.height_at(d, c.quad_m)
			var r := terrain.radius + h
			dirs[j * (n + 1) + i] = d
			heights[j * (n + 1) + i] = h
			if forests:
				forest_grounds[j * (n + 1) + i] = terrain.forest_ground(d, c.quad_m)
			c.grid[j * (n + 1) + i] = Vector3(d.x * r - cx, d.y * r - cy, d.z * r - cz)
	for g in c.grid:
		c.reach = maxf(c.reach, g.length())
	c.reach += 1.0
	var wet := false
	if terrain.sea_level > -INF:
		var deep := terrain.sea_level - WorldTerrain.SEA_COLOUR_DEEP
		var out_of_reach := terrain.sea_level - SEABED_REACH
		var all_deep := true
		var all_out := true
		for h in heights:
			wet = wet or h < terrain.sea_level
			all_deep = all_deep and h < deep
			all_out = all_out and h < out_of_reach
		c.water_only = all_deep and not p_solid_only
		c.seabed_left_out = all_out and p_solid_only
	if p_key.y > 0 and not p_solid_only and not p_full and not c.water_only:
		c._ease_from_parent(terrain, p_key)
	else:
		c._coarse_grid = c.grid
	if not p_solid_only and not c.water_only and smooth_at(terrain, c.quad_m):
		c.grid_normals = lattice_normals(terrain, p_key, 0, 0, n, c.quad_m, dirs, heights)
	var quad := CubeSphere.edge_m(terrain.radius, p_key.y) / n
	var patch := quad * WorldTerrain.PATCH_QUADS
	if not c.grid_normals.is_empty() and blends_forest(terrain, c.quad_m):
		c._forest_at_grid(terrain, dirs, patch, forest_grounds)
	for j in (0 if c.seabed_left_out else n):
		for i in n:
			var i00 := j * (n + 1) + i
			var i10 := i00 + 1
			var i01 := i00 + n + 1
			var i11 := i01 + 1
			c._ground(terrain, dirs, heights, i00, i10, i11, patch)
			c._ground(terrain, dirs, heights, i00, i11, i01, patch)
	var drop := quad * SKIRT_QUADS
	for k in (0 if p_solid_only or c.water_only else n):
		c._skirt(terrain, dirs, heights, k, k + 1, drop, patch)                                   # v = start
		c._skirt(terrain, dirs, heights, n * (n + 1) + k, n * (n + 1) + k + 1, drop, patch)       # v = end
		c._skirt(terrain, dirs, heights, k * (n + 1), (k + 1) * (n + 1), drop, patch)             # u = start
		c._skirt(terrain, dirs, heights, k * (n + 1) + n, (k + 1) * (n + 1) + n, drop, patch)     # u = end
	if p_key.y == CubeSphere.depth_for(terrain.radius) and not c.seabed_left_out:
		# The finest chunks are what is solid: their boulders are too, and on
		# snow their firs.
		var cover := GroundCover.scatter(terrain, p_key, c.grid, true)
		c.faces.append_array(cover.boulder_faces())
		c.faces.append_array(cover.fir_faces())
	if terrain.sea_level > -INF:
		# Wet where the true ground is under the sea, or where the shape this
		# chunk eases from is (_coarse_grid): the parent drew water there, and the
		# ground rising through it must not leave a pit. Water over dry ground sits
		# hidden under it.
		var under := PackedByteArray()
		under.resize(heights.size())
		var sea_r := terrain.radius + terrain.sea_level
		for k in heights.size():
			var g := c._coarse_grid[k]
			var gx := g.x + float(c.centre.x)
			var gy := g.y + float(c.centre.y)
			var gz := g.z + float(c.centre.z)
			if heights[k] < terrain.sea_level or sqrt(gx * gx + gy * gy + gz * gz) < sea_r:
				under[k] = 1
				wet = true
		if wet:
			c._water(terrain, dirs, heights, under, drop)
	c.ease_by.resize(c.positions.size() * 3)
	for v in c.positions.size():
		var by := c.coarse[v] - c.positions[v]
		c.ease_by[v * 3] = by.x
		c.ease_by[v * 3 + 1] = by.y
		c.ease_by[v * 3 + 2] = by.z
		c.ease_reach = maxf(c.ease_reach, by.length())
	return c

## The middle of `key`'s ground, body-local, rounded to whole metres: what a
## chunk's numbers, and its cover's, are relative to.
static func centre_of(terrain: WorldTerrain, key: Vector4i) -> Vector3i:
	var rect := CubeSphere.node_rect(key)
	var mid := CubeSphere.direction(key.x, rect.x + rect.z * 0.5, rect.y + rect.z * 0.5)
	var mid_r := terrain.radius + terrain.height_at(mid)
	return Vector3i(roundi(mid.x * mid_r), roundi(mid.y * mid_r), roundi(mid.z * mid_r))

## Where `key`'s parent's drawn surface has each of `key`'s grid points
## (_coarse_grid): the parent's own grid, at the parent's detail, only the
## quarter `key` lies in, and the triangle each point falls in, split as build()
## splits a quad. Relative to `centre`. A point of the parent's lattice (an even
## one) is the parent's corner; one between is on its edge or its diagonal, and
## the middle of the quad on its diagonal. Where the parent is lit smoothly
## (smooth_at), the light it draws at each of them too (_coarse_normals): its
## grid normals, to the bit, mixed across the same triangle.
func _ease_from_parent(terrain: WorldTerrain, key: Vector4i) -> void:
	var n := CubeSphere.QUADS
	var half := n / 2
	var parent := CubeSphere.parent(key)
	var pq := quad_m_of(terrain, parent.y)
	var rect := CubeSphere.node_rect(parent)
	var step := rect.z / n
	var ox := (key.z & 1) * half
	var oy := (key.w & 1) * half
	var smooth := smooth_at(terrain, pq)
	var pdirs := PackedVector3Array()
	var pheights := PackedFloat64Array()
	if smooth:
		pdirs.resize((half + 1) * (half + 1))
		pheights.resize((half + 1) * (half + 1))
	# In 64-bit till the end: a mix of float32 corners strays a millimetre or
	# two, and the child's own corners are exact.
	var block := PackedFloat64Array()
	block.resize((half + 1) * (half + 1) * 3)
	for j in half + 1:
		for i in half + 1:
			var d := CubeSphere.direction(parent.x, rect.x + (ox + i) * step, rect.y + (oy + j) * step)
			var h := terrain.height_at(d, pq)
			var r := terrain.radius + h
			var at := (j * (half + 1) + i) * 3
			block[at] = d.x * r - centre.x
			block[at + 1] = d.y * r - centre.y
			block[at + 2] = d.z * r - centre.z
			if smooth:
				pdirs[j * (half + 1) + i] = d
				pheights[j * (half + 1) + i] = h
	var lit := PackedFloat64Array()
	if smooth:
		var pn := lattice_normals(terrain, parent, ox, oy, half, pq, pdirs, pheights)
		lit.resize(pn.size() * 3)
		for k in pn.size():
			lit[k * 3] = pn[k].x
			lit[k * 3 + 1] = pn[k].y
			lit[k * 3 + 2] = pn[k].z
		_coarse_normals.resize(grid.size())
	_coarse_grid.resize(grid.size())
	for j in n + 1:
		var bj := j >> 1
		var b := (j & 1) * 0.5
		var j1 := mini(bj + 1, half)
		for i in n + 1:
			var bi := i >> 1
			var a := (i & 1) * 0.5
			var i1 := mini(bi + 1, half)
			var p00 := (bj * (half + 1) + bi) * 3
			var p10 := (bj * (half + 1) + i1) * 3
			var p01 := (j1 * (half + 1) + bi) * 3
			var p11 := (j1 * (half + 1) + i1) * 3
			_coarse_grid[j * (n + 1) + i] = Vector3(
				_mix(block, p00, p10, p11, p01, a, b, 0),
				_mix(block, p00, p10, p11, p01, a, b, 1),
				_mix(block, p00, p10, p11, p01, a, b, 2))
			if smooth:
				_coarse_normals[j * (n + 1) + i] = Vector3(
					_mix(lit, p00, p10, p11, p01, a, b, 0),
					_mix(lit, p00, p10, p11, p01, a, b, 1),
					_mix(lit, p00, p10, p11, p01, a, b, 2)).normalized()

## Whether a chunk drawn at `quad_m` (quad_m_of) on `terrain` is lit smoothly
## (grid_normals): on a snow world, its quads SMOOTH_FROM_QUAD or more.
static func smooth_at(terrain: WorldTerrain, quad_m: float) -> bool:
	return quad_m >= SMOOTH_FROM_QUAD and terrain.archetype == WorldRecipe.Archetype.SNOW

## Whether a chunk drawn at `quad_m` on `terrain` blends its forest into the
## ground per vertex (_forest_shares; Task 15d): on a snow world, where its own
## forest ground is drawn (quads WorldTerrain.FOREST_GROUND_QUAD or more, which
## are lit smoothly too), so the GPU draws the forest's edge soft. Nearer, one
## flat colour a triangle (docs/design/visual-style.md).
static func blends_forest(terrain: WorldTerrain, quad_m: float) -> bool:
	return quad_m >= WorldTerrain.FOREST_GROUND_QUAD and terrain.archetype == WorldRecipe.Archetype.SNOW

## The forest's share (WorldTerrain.forest_share) at each grid point, on ground as
## steep as its own normal (grid_normals) shows, and where there is any, the
## forest's colour there (patches about `patch` metres across). `grounds` is
## each point's WorldTerrain.forest_ground, from its height_at.
func _forest_at_grid(terrain: WorldTerrain, dirs: PackedVector3Array, patch: float,
		grounds: PackedFloat64Array) -> void:
	_forest_shares.resize(grid.size())
	_forest_colours.resize(grid.size())
	for k in grid.size():
		var s := terrain.forest_share(dirs[k], grid_normals[k].angle_to(dirs[k]), quad_m, grounds[k])
		_forest_shares[k] = s
		if s > 0.0:
			_forest_colours[k] = terrain.forest_colour(dirs[k], patch)

## `colour`, the ground's under the forest, with the forest blended in as much as
## its share at grid point `k` (_forest_shares): wholly the forest's colour where
## it is all forest, `colour` itself where there is none.
func _with_forest(colour: Color, k: int) -> Color:
	var s := _forest_shares[k]
	if s <= 0.0:
		return colour
	if s >= 1.0:
		return _forest_colours[k]
	return colour.lerp(_forest_colours[k], s)

## The ground's own normal at grid points (i0..i0+m, j0..j0+m) of `key`, at the
## detail `q`, row by row: the cross of the lattice's central differences across
## the point, along u and along v, outward. Central differences
## rather than the mean of the faces round a point: they are even-handed (the
## faces round a point are not, a quad being split on one diagonal) and use only
## the lattice's own points, so a neighbour, or a child working out its parent's
## light, gets the same normal on a shared point. `dirs` and `heights` are the
## points' own (as build() works them out), given so they are not worked out
## twice; the ring round them is worked out here, 4 (m + 2) more height_at calls.
## In 64-bit till the normal.
static func lattice_normals(terrain: WorldTerrain, key: Vector4i, i0: int, j0: int, m: int, q: float,
		dirs: PackedVector3Array, heights: PackedFloat64Array) -> PackedVector3Array:
	var rect := CubeSphere.node_rect(key)
	var step := rect.z / CubeSphere.QUADS
	var w := m + 3
	var at := PackedFloat64Array()
	at.resize(w * w * 3)
	for j in w:
		for i in w:
			var d: Vector3
			var r: float
			if i == 0 or j == 0 or i == w - 1 or j == w - 1:
				d = _lattice_dir(key.x, rect.x + (i0 + i - 1) * step, rect.y + (j0 + j - 1) * step)
				r = terrain.radius + terrain.height_at(d, q)
			else:
				var k := (j - 1) * (m + 1) + i - 1
				d = dirs[k]
				r = terrain.radius + heights[k]
			var o := (j * w + i) * 3
			at[o] = d.x * r
			at[o + 1] = d.y * r
			at[o + 2] = d.z * r
	var out := PackedVector3Array()
	out.resize((m + 1) * (m + 1))
	for j in m + 1:
		for i in m + 1:
			var mid := ((j + 1) * w + i + 1) * 3
			var u1 := mid + 3
			var u0 := mid - 3
			var v1 := mid + w * 3
			var v0 := mid - w * 3
			var ux := at[u1] - at[u0]
			var uy := at[u1 + 1] - at[u0 + 1]
			var uz := at[u1 + 2] - at[u0 + 2]
			var vx := at[v1] - at[v0]
			var vy := at[v1 + 1] - at[v0 + 1]
			var vz := at[v1 + 2] - at[v0 + 2]
			var nx := uy * vz - uz * vy
			var ny := uz * vx - ux * vz
			var nz := ux * vy - uy * vx
			var length := sqrt(nx * nx + ny * ny + nz * nz)
			if nx * at[mid] + ny * at[mid + 1] + nz * at[mid + 2] < 0.0:
				length = -length
			out[j * (m + 1) + i] = Vector3(nx / length, ny / length, nz / length)
	return out

## Grid point (u, v) of `face`'s lattice, as build() works it out on the face;
## past the face's edge (a ring point of lattice_normals) the same mapping carried
## on, made unit.
static func _lattice_dir(face: int, u: float, v: float) -> Vector3:
	var d := CubeSphere.direction(face, u, v)
	return d if absf(u) <= 1.0 and absf(v) <= 1.0 else d.normalized()

## One coordinate `k` of the point at (a, b) in the quad whose corners start at
## `p00` (then `p10`, `p11`, `p01` round it) in `block`, on the triangle build()
## draws there.
static func _mix(block: PackedFloat64Array, p00: int, p10: int, p11: int, p01: int, a: float, b: float, k: int) -> float:
	if a >= b:
		return block[p00 + k] + (block[p10 + k] - block[p00 + k]) * a + (block[p11 + k] - block[p10 + k]) * b
	return block[p00 + k] + (block[p11 + k] - block[p01 + k]) * a + (block[p01 + k] - block[p00 + k]) * b

## The unit direction of grid point (i, j) of `key`, each 0 to QUADS.
static func corner_dir(key: Vector4i, i: int, j: int) -> Vector3:
	var rect := CubeSphere.node_rect(key)
	var step := rect.z / CubeSphere.QUADS
	return CubeSphere.direction(key.x, rect.x + i * step, rect.y + j * step)

## The detail a chunk at `depth` draws its ground at (WorldTerrain.height_at's
## `quad_m`): its quads' edge in metres, or 0, full detail, at the world's
## finest depth, the chunks that are solid.
static func quad_m_of(terrain: WorldTerrain, depth: int) -> float:
	if depth >= CubeSphere.depth_for(terrain.radius):
		return 0.0
	return CubeSphere.edge_m(terrain.radius, depth) / CubeSphere.QUADS

## The ground at unit direction `d`, relative to `centre`, at the detail
## `quad_m` asks for (a chunk's own, quad_m_of; 0, the finest chunks', by
## default): a grid point, to the last bit, whoever works it out. Heights and
## the subtraction in 64-bit.
static func ground_point(terrain: WorldTerrain, d: Vector3, centre: Vector3i, quad_m := 0.0) -> Vector3:
	var r := terrain.radius + terrain.height_at(d, quad_m)
	return Vector3(d.x * r - float(centre.x), d.y * r - float(centre.y), d.z * r - float(centre.z))

## How far `local` (from the world's centre) is over the ground the collision
## has there: the triangle of the finest chunk under it, found in the same
## quad and split build() makes (as GroundCover._Ground finds it), measured
## along the up through `local`. On open ground it is within centimetres of
## WorldTerrain.altitude_of; at a mesa's or a tower's lip the triangles cut
## the near-sheer edge and sit up to ~9 m under height_at (final review I1).
## About four height_at calls and a face_uv. Pure.
static func solid_altitude_of(terrain: WorldTerrain, local: Vector3) -> float:
	return drawn_altitude_of(terrain, local, CubeSphere.depth_for(terrain.radius))

## How far `local` (from the world's centre) is over the ground a chunk at
## `depth` draws there: solid_altitude_of for a coarser chunk, whose quads are
## bigger and so stray further from height_at between their corners, and whose
## corners are at its detail (quad_m_of). What a far piece laid on the ground
## (the oasis's tracks) is checked against. Pure.
static func drawn_altitude_of(terrain: WorldTerrain, local: Vector3, depth: int) -> float:
	if local.is_zero_approx():
		return -terrain.radius
	var n := CubeSphere.QUADS
	var fuv := CubeSphere.face_uv(local)
	var cells := 1 << depth
	var key := Vector4i(int(fuv.x), depth,
		clampi(floori((fuv.y + 1.0) * 0.5 * cells), 0, cells - 1),
		clampi(floori((fuv.z + 1.0) * 0.5 * cells), 0, cells - 1))
	var rect := CubeSphere.node_rect(key)
	var step := rect.z / n
	var fi := (fuv.y - rect.x) / step
	var fj := (fuv.z - rect.y) / step
	var i := clampi(floori(fi), 0, n - 1)
	var j := clampi(floori(fj), 0, n - 1)
	var up := local.normalized()
	var q := quad_m_of(terrain, depth)
	# Each corner as build() works it out, relative to `local`; the triangle
	# i00-i10-i11 or i00-i11-i01, as build() splits the quad.
	var p00 := _solid_corner(terrain, key.x, rect.x + i * step, rect.y + j * step, local, q)
	var p11 := _solid_corner(terrain, key.x, rect.x + (i + 1) * step, rect.y + (j + 1) * step, local, q)
	var other := _solid_corner(terrain, key.x, rect.x + (i + 1) * step, rect.y + j * step, local, q) \
		if fi - i >= fj - j else _solid_corner(terrain, key.x, rect.x + i * step, rect.y + (j + 1) * step, local, q)
	var normal := (p11 - p00).cross(other - p00)
	var across := normal.dot(up)
	if absf(across) < 1e-6 * normal.length():
		return terrain.altitude_of(local)
	# Where the up through `local` meets the triangle's plane, along up.
	return -normal.dot(p00) / across

## Grid point (u, v) of `face`, as build() works it out at the detail `q`
## (quad_m_of), relative to `local` (64-bit until the difference).
static func _solid_corner(terrain: WorldTerrain, face: int, u: float, v: float, local: Vector3, q: float) -> Vector3:
	var d := CubeSphere.direction(face, u, v)
	var r := terrain.radius + terrain.height_at(d, q)
	return Vector3(d.x * r - local.x, d.y * r - local.y, d.z * r - local.z)

## One ground triangle, wound so Godot draws its outward side, coloured at the
## chunk's detail (quad_m) where it stands its corners' mean height (`heights`),
## by its own slope; lit by that slope, or on a chunk lit smoothly by the ground's
## own normal at each corner (grid_normals). On a chunk that blends its forest
## (blends_forest) the colour is the ground's under the forest, and where that is
## a ground a forest covers (WorldTerrain.forest_may_cover: not rock, ice, a
## cone's or a stamp's) each corner blends in the forest's share there
## (_with_forest).
func _ground(terrain: WorldTerrain, dirs: PackedVector3Array, heights: PackedFloat64Array,
		ia: int, ib: int, ic: int, patch: float) -> void:
	var a := grid[ia]
	var b := grid[ib]
	var c := grid[ic]
	var ca := _coarse_grid[ia]
	var cb := _coarse_grid[ib]
	var cc := _coarse_grid[ic]
	var out := (dirs[ia] + dirs[ib] + dirs[ic]).normalized()
	var cross := (b - a).cross(c - a)
	# The grid points drawn second and third.
	var vb := ib
	var vc := ic
	if cross.dot(out) > 0.0:
		# Godot draws the side (b - a) x (c - a) points away from.
		var swap := b
		b = c
		c = swap
		swap = cb
		cb = cc
		cc = swap
		cross = -cross
		vb = ic
		vc = ib
	faces.append_array(PackedVector3Array([a, b, c]))
	if solid_only or water_only:
		return
	var normal := -cross.normalized()
	var woods := _forest_shares.is_empty()
	var colour := terrain.colour_at(out, normal.angle_to(out), patch, quad_m,
		(heights[ia] + heights[ib] + heights[ic]) / 3.0 if quad_m > 0.0 else NAN, woods)
	positions.append_array(PackedVector3Array([a, b, c]))
	coarse.append_array(PackedVector3Array([ca, cb, cc]))
	# Rock, ice, a cone's or a stamp's ground come before the forest: never tinted.
	if woods or not terrain.forest_may_cover:
		colours.append_array(PackedColorArray([colour, colour, colour]))
	else:
		colours.append_array(PackedColorArray([_with_forest(colour, ia), _with_forest(colour, vb),
			_with_forest(colour, vc)]))
	if not grid_normals.is_empty():
		var na := grid_normals[ia]
		var nb := grid_normals[vb]
		var nc := grid_normals[vc]
		normals.append_array(PackedVector3Array([na, nb, nc]))
		# Easing from a parent lit smoothly too (a parent is coarser), or from
		# nothing: its own light.
		if not _coarse_normals.is_empty():
			na = _coarse_normals[ia]
			nb = _coarse_normals[vb]
			nc = _coarse_normals[vc]
		ease_normal.append_array(PackedFloat32Array([na.x, na.y, na.z, nb.x, nb.y, nb.z, nc.x, nc.y, nc.z]))
		return
	normals.append_array(PackedVector3Array([normal, normal, normal]))
	if not _coarse_normals.is_empty():
		# A flat-shaded child of a parent lit smoothly eases from the parent's light.
		var pa := _coarse_normals[ia]
		var pb := _coarse_normals[vb]
		var pc := _coarse_normals[vc]
		ease_normal.append_array(PackedFloat32Array([pa.x, pa.y, pa.z, pb.x, pb.y, pb.z, pc.x, pc.y, pc.z]))
		return
	# The parent's triangle this one lies in has the coarse corners on it: its
	# normal, wound as this one is (and outward, should the ease fold it).
	var was := normal
	if ca != a or cb != b or cc != c:
		var coarse_cross := (cb - ca).cross(cc - ca)
		if coarse_cross.length_squared() > 0.0:
			was = -coarse_cross.normalized()
			if was.dot(out) < 0.0:
				was = -was
	ease_normal.append_array(PackedFloat32Array([was.x, was.y, was.z, was.x, was.y, was.z, was.x, was.y, was.z]))

## A skirt below the edge from grid point `ip` to `iq`, both ways round so
## it hides a crack whichever side it is seen from.
func _skirt(terrain: WorldTerrain, dirs: PackedVector3Array, heights: PackedFloat64Array,
		ip: int, iq: int, drop: float, patch: float) -> void:
	var p := grid[ip]
	var q := grid[iq]
	var p2 := p - dirs[ip] * drop
	var q2 := q - dirs[iq] * drop
	var normal := (dirs[ip] + dirs[iq]).normalized()
	var woods := _forest_shares.is_empty()
	var colour := terrain.colour_at(normal, 0.0, patch, quad_m,
		(heights[ip] + heights[iq]) * 0.5 if quad_m > 0.0 else NAN, woods)
	# Each skirt vertex the colour of its edge point (p, or q), the forest blended
	# in where its ground is one a forest covers.
	var tint := not woods and terrain.forest_may_cover
	var at_p := _with_forest(colour, ip) if tint else colour
	var at_q := _with_forest(colour, iq) if tint else colour
	positions.append_array(PackedVector3Array([p, q, q2, p, q2, p2, p, q2, q, p, p2, q2]))
	colours.append_array(PackedColorArray([at_p, at_q, at_q, at_p, at_q, at_p, at_p, at_q, at_q, at_p, at_p, at_q]))
	# A skirt vertex eases with its edge vertex: the same way, the same far.
	var cp := _coarse_grid[ip]
	var cq := _coarse_grid[iq]
	var cp2 := p2 + (cp - p)
	var cq2 := q2 + (cq - q)
	coarse.append_array(PackedVector3Array([cp, cq, cq2, cp, cq2, cp2, cp, cq2, cq, cp, cp2, cq2]))
	var own := PackedFloat32Array([normal.x, normal.y, normal.z])
	for k in 12:
		normals.append(normal)
		ease_normal.append_array(own)

## The water over every quad of the chunk with a corner under sea level, `drop`
## metres of skirt down its edge where such a quad is on it. Corners are at
## radius + sea level along their directions, in 64-bit till the subtraction like
## the grid's.
func _water(terrain: WorldTerrain, dirs: PackedVector3Array, heights: PackedFloat64Array,
		under: PackedByteArray, drop: float) -> void:
	var n := CubeSphere.QUADS
	var r := terrain.radius + terrain.sea_level
	var cx := float(centre.x)
	var cy := float(centre.y)
	var cz := float(centre.z)
	var sheet := PackedVector3Array()
	sheet.resize(dirs.size())
	for k in dirs.size():
		var d := dirs[k]
		sheet[k] = Vector3(d.x * r - cx, d.y * r - cy, d.z * r - cz)
	for j in n:
		for i in n:
			var i00 := j * (n + 1) + i
			var i10 := i00 + 1
			var i01 := i00 + n + 1
			var i11 := i01 + 1
			if under[i00] + under[i10] + under[i01] + under[i11] == 0:
				continue
			_water_tri(terrain, sheet, dirs, heights, i00, i10, i11)
			_water_tri(terrain, sheet, dirs, heights, i00, i11, i01)
			if solid_only:
				continue
			if j == 0:
				_water_skirt(terrain, sheet, dirs, heights, i00, i10, drop)
			if j == n - 1:
				_water_skirt(terrain, sheet, dirs, heights, i01, i11, drop)
			if i == 0:
				_water_skirt(terrain, sheet, dirs, heights, i00, i01, drop)
			if i == n - 1:
				_water_skirt(terrain, sheet, dirs, heights, i10, i11, drop)

## One water triangle, wound as _ground winds, in water_faces and (but for
## collision alone) the drawn arrays, in the colour of its depth.
func _water_tri(terrain: WorldTerrain, sheet: PackedVector3Array, dirs: PackedVector3Array,
		heights: PackedFloat64Array, ia: int, ib: int, ic: int) -> void:
	var a := sheet[ia]
	var b := sheet[ib]
	var c := sheet[ic]
	var out := (dirs[ia] + dirs[ib] + dirs[ic]).normalized()
	var cross := (b - a).cross(c - a)
	if cross.dot(out) > 0.0:
		var swap := b
		b = c
		c = swap
		cross = -cross
	water_faces.append_array(PackedVector3Array([a, b, c]))
	if solid_only:
		return
	var normal := -cross.normalized()
	var depth := terrain.sea_level - (heights[ia] + heights[ib] + heights[ic]) / 3.0
	var colour := terrain.sea_colour_at_depth(depth)
	positions.append_array(PackedVector3Array([a, b, c]))
	coarse.append_array(PackedVector3Array([a, b, c]))
	normals.append_array(PackedVector3Array([normal, normal, normal]))
	ease_normal.append_array(PackedFloat32Array([normal.x, normal.y, normal.z, normal.x, normal.y, normal.z,
		normal.x, normal.y, normal.z]))
	colours.append_array(PackedColorArray([colour, colour, colour]))

## A skirt below the water's edge from sheet point `ip` to `iq`, both ways round
## (see _skirt); it stays put as the chunk eases.
func _water_skirt(terrain: WorldTerrain, sheet: PackedVector3Array, dirs: PackedVector3Array,
		heights: PackedFloat64Array, ip: int, iq: int, drop: float) -> void:
	var p := sheet[ip]
	var q := sheet[iq]
	var p2 := p - dirs[ip] * drop
	var q2 := q - dirs[iq] * drop
	var normal := (dirs[ip] + dirs[iq]).normalized()
	var colour := terrain.sea_colour_at_depth(terrain.sea_level - (heights[ip] + heights[iq]) * 0.5)
	var skirt := PackedVector3Array([p, q, q2, p, q2, p2, p, q2, q, p, p2, q2])
	positions.append_array(skirt)
	coarse.append_array(skirt)
	var own := PackedFloat32Array([normal.x, normal.y, normal.z])
	for k in 12:
		normals.append(normal)
		ease_normal.append_array(own)
		colours.append(colour)
