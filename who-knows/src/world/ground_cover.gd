class_name GroundCover
extends RefCounted

## What lies on a world's ground near you (the desert world spec §5.6, §7.2;
## phase 2 plan, Task 4): boulders on every world, a third sunk and solid, and
## on a desert tufts of dry grass in clumps, which are not. One finest chunk's
## worth, from that chunk's own seed (WorldSeed.sub(seed, &"cover") mixed with
## its key), so it is the same every time, whatever detail is drawn, whatever
## was built before and whichever thread builds it.
##
## Everything sits on the ground the chunk's triangles describe -- the
## collision -- found in the same quad and the same triangle split
## TerrainChunkData uses, never on a height sampled between its corners. Every
## number is relative to TerrainChunkData's `centre` for the same key.
##
## The boulders are the asteroids' (style guide §3.5): RockMesh's BOULDER and
## SHARD, turned and stretched as a rock's boulders are, each a shade of the
## palette's `boulder`. They gather in clusters with bare ground between, the
## big stones in a cluster's heart and the small round it (Task 7b, the
## owner's word at Checkpoint B: fewer, in clusters); on a desert most on the
## talus below the mesas and towers (WorldTerrain.in_talus), in larger,
## closer clusters, and few on the dunes; none within WorldPlan.LAB_CLEAR of
## the lab's site (the smaller WADIS spec §7). The grass is a shade of the
## palette's `grass`, on sand (`ground_low` and `dust`) and, in OasisPalette's green,
## on a canyon's green floor (`canyon_green`), linearised as the oasis kit's are.
##
## Pure, for worker threads: call RockMesh.warm() on the main thread first,
## and grass_mesh() too before anything draws it.

## Boulders: across, metres, skewed small (u^3); the share of that sunk below
## the ground; none on ground steeper than BOULDER_SLOPE.
const BOULDER_SIZE := Vector2(0.5, 4.0)
const BOULDER_SUNK := 0.33
const BOULDER_SLOPE := deg_to_rad(30.0)
## Boulders gather in clusters with bare ground between (Task 7b, the owner's
## word at Checkpoint B): a cluster is where a slow noise of the world's own,
## its blobs about CLUSTER_WAVE m across, is over a threshold -- lower on a
## desert's talus, so its clusters are larger and closer, a rockfall at the
## foot of every mesa. `m` rises from 0 at a cluster's rim to 1 at its heart,
## CLUSTER_SOFT higher on the noise. The noise is the world's, not a chunk's,
## so a cluster runs across chunk edges and is the same every visit.
const CLUSTER_WAVE := 55.0
const CLUSTER_OPEN := 0.28
const CLUSTER_TALUS := 0.0
const CLUSTER_SOFT := 0.3
## Boulders per 100 m^2 at a cluster's heart (m times this): on any world but
## a desert, whose clusters are the talus's size; on a desert's dunes and
## flats; on its talus. Over a talus band about a third of Task 7's even
## scatter; on the dunes and other worlds about half.
const BOULDERS_PER_100M2 := 1.0
const DESERT_BOULDERS := 0.8
const BOULDER_TALUS := 3.6
## At a cluster's rim a stone is at most the smallest EDGE_SIZE of the size
## range, skewed small as u^SKEW_RIM; at its heart any size, skewed less, as
## u^SKEW_HEART: big stones in the hearts, small ones round them.
const EDGE_SIZE := 0.4
const SKEW_RIM := 3.0
const SKEW_HEART := 2.2
## Grass, on a desert alone: tufts per 100 m^2 inside a clump (none outside),
## on sand no steeper than GRASS_SLOPE; the share of the ground in a clump;
## a tuft's height, metres.
const GRASS_PER_100M2 := 5.0
const GRASS_SLOPE := deg_to_rad(15.0)
const GRASS_CLUMP := 0.35
const GRASS_HEIGHT := Vector2(0.3, 0.7)
## The clumps' noise: about this many metres across.
const GRASS_CLUMP_WAVE := 40.0
## Of the boulders this share are round (BOULDER), the rest SHARD, as on a rock.
const ROUND_SHARE := 0.55
## A tuft (grass_mesh): its blades, each this wide at its foot.
const BLADES := 6
const BLADE_WIDTH := 0.07
## splitmix64's increment, as WorldSeed and AsteroidRecipe mix with it.
const _GOLDEN := -7046029254386353131
## On a snow world (the snow moon spec §7.3): this share of the stones are
## capped with snow. A capped stone turns only about the local up, tilted at
## most SNOW_TILT off it, so its cap (cap_mesh, drawn with the stone's own
## transform) lies on its upward faces. A cap's faces are the stone's own whose
## normal points up by at least CAP_FACING (the y of a unit normal), each lifted
## CAP_LIFT of the stone's diameter off it.
const SNOW_TILT := deg_to_rad(10.0)
const CAP_SHARE := 0.7
const CAP_FACING := 0.5
const CAP_LIFT := 0.012
## Ice shards, where a desert has grass (and instead of it): RockMesh's SHARD,
## SHARD_SIZE metres across, SHARDS_PER_100M2 in a clump on snow (`ground_low`
## and `dust`) under SHARD_SLOPE, leaning up to SHARD_LEAN off the up, SHARD_SUNK
## of their size below the ground. In clumps of a noise of their own, as the grass.
const SHARD_SIZE := Vector2(0.3, 1.2)
const SHARDS_PER_100M2 := 3.0
const SHARD_SLOPE := deg_to_rad(15.0)
const SHARD_LEAN := deg_to_rad(20.0)
const SHARD_SUNK := 0.3
const SHARD_CLUMP := 0.35
const SHARD_CLUMP_WAVE := 40.0
## Firs, spruce really, on a snow world where WorldTerrain.in_forest (the snow
## moon spec §7.3, Kerzental's §5): one a cell of a jittered grid FIR_SPACING
## metres square over each cube face (the world's, not a chunk's, so a forest
## runs across chunk edges and is the same whoever asks), each FIR_JITTER of a
## cell off the cell's corner at most; FIR_HEIGHT metres tall (skewed to the
## high end: pow(u, 0.8)), as wide as FIR_WIDTH of that times its mesh, sunk FIR_SUNK metres,
## upright. FIR_VARIETIES meshes (fir_mesh): FIR_TIERS - 1 to FIR_TIERS + 1
## narrow stacked cones (the middle twice as common), FIR_SIDES sides each, on
## a thin trunk bare for the lowest fifth of the tree, with a crown spike on
## top; snow only on each tier's top, from FIR_SNOW_FROM of its height, in
## `fir_snow` and the rest `fir`. Far off (CoverField) one six-sided cone each
## (far_fir_mesh, FAR_FIR_SIDES), `fir` with a `fir_snow` top from
## FAR_FIR_SNOW_FROM of its height. Built from the idea of the oasis's palms:
## one shared mesh a variety in MultiMesh blocks, flat colour.
const FIR_SPACING := 6.5
const FIR_JITTER := 0.8
const FIR_HEIGHT := Vector2(15.0, 30.0)
const FIR_WIDTH := Vector2(0.9, 1.0)
const FIR_SUNK := 0.3
const FIR_TIERS := 7
const FIR_VARIETIES := 3
const FIR_SIDES := 7
const FIR_SNOW_FROM := 0.74
const FAR_FIR_SIDES := 6
const FAR_FIR_SNOW_FROM := 0.88
## A fir at unit height (the concept's firGeometry): its trunk's radius and top
## (the bare trunk shows below the lowest tier, then runs up into the tiers); the
## lowest tier's [radius, height, base] and the top's, the tiers between spread
## evenly; the crown spike's radius and its [base, top]; the far cone's radius
## at its foot.
const FIR_TRUNK := Vector2(0.018, 0.37)
const FIR_TRUNK_SIDES := 6
const FIR_LOW_TIER := Vector3(0.136, 0.22, 0.20)
const FIR_TOP_TIER := Vector3(0.04, 0.14, 0.86)
const FIR_SPIKE_RADIUS := 0.02
const FIR_SPIKE := Vector2(0.93, 1.0)
const FAR_FIR_RADIUS := 0.12
## The sides of a fir's collision hull (fir_hull).
const FIR_HULL_SIDES := 5

## [Transform3D relative to the chunk's centre, shape (RockMesh.Shape),
## colour, diameter (metres)] per boulder; on a snow world two more: capped
## (bool) and the cap's colour, a `ground_low` shade.
var boulders: Array = []
## [Transform3D relative to the chunk's centre, colour] per tuft: its basis
## turned about the local up and scaled by its height.
var grass: Array = []
## On a snow world, in the grass's place: [Transform3D, colour] per ice shard
## (RockMesh.Shape.SHARD at its size). Not solid.
var shards: Array = []
## On a snow world, in its forests: [Transform3D relative to the chunk's
## centre, variety] per fir (firs_of at FIR_SPACING). Solid: fir_faces.
var firs: Array = []

static var _tuft: ArrayMesh
static var _caps := {}
## [palette name, variety] -> a fir's mesh; palette name -> the far fir's.
static var _firs := {}
static var _far_firs := {}
## variety -> a fir's shadow mesh (fir_shadow_mesh).
static var _fir_shadows := {}

## The cover of finest chunk `key` on `terrain`'s world. `grid` is the chunk's
## own TerrainChunkData.grid when its builder has it, which saves the heights:
## the cover is the same to the last bit either way. `solid_only` leaves out
## what is not solid (the shards), for the chunk's collision: the stones are the
## same either way, as they are rolled first. On a snow world its firs too,
## solid as they are (fir_faces), unless `with_firs` is false: CoverField draws
## them in blocks of their own (firs_of), and they have no rolls of the chunk's,
## so nothing else moves either way.
static func scatter(terrain: WorldTerrain, key: Vector4i, grid := PackedVector3Array(),
		solid_only := false, with_firs := true) -> GroundCover:
	var cover := GroundCover.new()
	var ground := _Ground.new(terrain, key, grid)
	var rng := RandomNumberGenerator.new()
	var h := WorldSeed.sub(terrain.recipe.seed, &"cover")
	for v in [key.x, key.y, key.z, key.w]:
		h = AsteroidRecipe.mix(h ^ AsteroidRecipe.mix(v + _GOLDEN))
	rng.seed = h
	var edge := CubeSphere.edge_m(terrain.radius, key.y)
	var area := edge * edge
	var desert := terrain.recipe.is_desert()
	var snow := terrain.recipe.archetype == WorldRecipe.Archetype.SNOW
	cover._boulders(terrain, ground, rng, area, desert, snow)
	if desert:
		cover._grass(terrain, ground, rng, area)
	elif snow and not solid_only:
		cover._shards(terrain, ground, rng, area)
	if snow and with_firs:
		cover.firs = firs_of(terrain, key, FIR_SPACING, ground.centre)
	return cover

## The firs standing on `key`'s ground (any depth) on `terrain`'s world, one a
## cell of a grid `spacing` metres square over its cube face where the cell's
## jittered point falls in `key` and stands in a forest (WorldTerrain.in_forest):
## [Transform3D relative to `centre`, variety] each, in the grid's order. Each
## stands on the ground at its point (full detail), sunk FIR_SUNK, upright along
## the local up, turned by its cell's hash; `far` ones (CoverField's far cones)
## have variety 0. Empty off a snow world. Pure: from the cells' hashes alone.
static func firs_of(terrain: WorldTerrain, key: Vector4i, spacing: float, centre: Vector3i,
		far := false) -> Array:
	var out: Array = []
	if terrain.recipe.archetype != WorldRecipe.Archetype.SNOW:
		return out
	var cells := maxi(1, roundi(CubeSphere.edge_m(terrain.radius, 0) / spacing))
	var cell := 2.0 / float(cells)
	var rect := CubeSphere.node_rect(key)
	var i0 := maxi(floori((rect.x + 1.0) / cell) - 1, 0)
	var i1 := mini(ceili((rect.x + rect.z + 1.0) / cell), cells - 1)
	var j0 := maxi(floori((rect.y + 1.0) / cell) - 1, 0)
	var j1 := mini(ceili((rect.y + rect.z + 1.0) / cell), cells - 1)
	var seed := WorldSeed.sub(terrain.recipe.seed, &"firs_far" if far else &"firs")
	var c := Vector3(centre)
	var stamped := not terrain.stamps.is_empty()
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var h := AsteroidRecipe.mix(seed ^ AsteroidRecipe.mix(key.x + _GOLDEN))
			h = AsteroidRecipe.mix(h ^ AsteroidRecipe.mix(i + _GOLDEN))
			h = AsteroidRecipe.mix(h ^ AsteroidRecipe.mix(j + _GOLDEN))
			var u := -1.0 + (float(i) + (1.0 - FIR_JITTER) * 0.5 + FIR_JITTER * _unit(h, 0)) * cell
			var v := -1.0 + (float(j) + (1.0 - FIR_JITTER) * 0.5 + FIR_JITTER * _unit(h, 1)) * cell
			if u < rect.x or u >= rect.x + rect.z or v < rect.y or v >= rect.y + rect.z:
				continue
			var dir := CubeSphere.direction(key.x, u, v)
			if not terrain.may_be_forest(dir):
				continue
			if stamped and terrain.stamp_clear(dir):
				continue
			if not terrain.in_forest(dir, terrain.slope_at(dir)):
				continue
			var tall := lerpf(FIR_HEIGHT.x, FIR_HEIGHT.y, pow(_unit(h, 2), 0.8))
			var wide := tall * lerpf(FIR_WIDTH.x, FIR_WIDTH.y, _unit(h, 3))
			var roll := _unit(h, 4)
			var variety := 0 if far else (0 if roll < 0.25 else (1 if roll < 0.75 else 2))
			var r := terrain.radius + terrain.height_at(dir)
			# In 64-bit till the subtraction, as TerrainChunkData.ground_point.
			var point := Vector3(dir.x * r - c.x, dir.y * r - c.y, dir.z * r - c.z)
			var basis := _standing(dir, TAU * _unit(h, 5), 0.0, 0.0) * Basis.from_scale(Vector3(wide, tall, wide))
			out.append([Transform3D(basis, point - dir * FIR_SUNK), variety])
	return out

## Ten bits of the hash `h`, from bit 10 `k` up (k 0 to 5), as 0 to 1.
static func _unit(h: int, k: int) -> float:
	return float((h >> (k * 10)) & 0x3FF) / 1024.0

## Every boulder's detail-0 hull, relative to the chunk's centre, wound as
## RockDetail winds its boulders: so the physics sees each face's front from
## outside the stone.
func boulder_faces() -> PackedVector3Array:
	var out := PackedVector3Array()
	var tris: PackedInt32Array = RockMesh.sphere(0)[1]
	for b: Array in boulders:
		var place: Transform3D = b[0]
		var verts := RockMesh.cut_vertices(b[1], 0)
		for k in range(0, tris.size(), 3):
			var p := place * verts[tris[k]]
			var q := place * verts[tris[k + 1]]
			var r := place * verts[tris[k + 2]]
			if (q - p).cross(r - p).dot((p + q + r) / 3.0 - place.origin) > 0.0:
				out.append_array(PackedVector3Array([p, r, q]))
			else:
				out.append_array(PackedVector3Array([p, q, r]))
	return out

## Every fir's hull for collision, relative to the chunk's centre (fir_hull),
## wound as boulder_faces winds a stone's, so the physics sees each face's
## front from outside.
func fir_faces() -> PackedVector3Array:
	var out := PackedVector3Array()
	if firs.is_empty():
		return out
	var hull := fir_hull()
	for f: Array in firs:
		var place: Transform3D = f[0]
		for p in hull:
			out.append(place * p)
	return out

## A fir's hull at unit height, as triangles (fir_faces): the trunk, a
## FIR_HULL_SIDES-sided prism of radius FIR_TRUNK.x from the ground to
## FIR_TRUNK.y, with no base (nothing comes at it from under the ground). The
## tiers have none: they hang over the ground a ship or a walker can pass
## under, and the trunk is what is solid. Two triangles a side: a forest's chunk
## takes it in a frame.
static func fir_hull() -> PackedVector3Array:
	var parts := _FirParts.new()
	parts.trunk(SpacePalette.UNTINTED, FIR_HULL_SIDES)
	var out := PackedVector3Array()
	for p in parts.positions:
		out.append(p)
	return out

## A fir of `variety` (0 to FIR_VARIETIES - 1) at unit height, in `palette`'s
## `fir` and `fir_snow` as vertex colours (the instance colour shades it): a
## thin trunk and FIR_TIERS - 1 + `variety` tiers of FIR_SIDES-sided cones
## from FIR_LOW_TIER up to FIR_TOP_TIER, each on its base, each turned half a
## side from the one below, its upper part from FIR_SNOW_FROM of its height in
## snow, and a crown spike in `fir`. Flat faces. Built once a palette and variety; call it on the main
## thread before any worker might.
static func fir_mesh(palette: Dictionary, variety: int) -> ArrayMesh:
	var key := [palette.get(&"name", &""), variety]
	if _firs.has(key):
		return _firs[key]
	var fir: Color = palette[&"fir"]
	var snow: Color = palette[&"fir_snow"]
	var parts := _FirParts.new()
	parts.trunk(fir)
	var tiers := FIR_TIERS - 1 + variety
	for k in tiers:
		var t := float(k) / float(tiers - 1)
		var tier := FIR_LOW_TIER.lerp(FIR_TOP_TIER, t)
		parts.cone(tier.z, tier.z + tier.y, tier.x, FIR_SIDES, PI * float(k) / FIR_SIDES, FIR_SNOW_FROM, fir, snow, true)
	parts.cone(FIR_SPIKE.x, FIR_SPIKE.y, FIR_SPIKE_RADIUS, FIR_SIDES, 0.0, 1.0, fir, fir, false)
	_firs[key] = parts.mesh()
	return _firs[key]

## The shadow a fir of `variety` casts, as cheap as it can be with the same
## outline: fir_mesh's trunk and tiers with no bases (they face away from any
## light over the ground) and each tier's side one triangle, not a band and a
## tip (a shadow has no colours). A third of fir_mesh's triangles. Built once a
## variety, on the main thread.
static func fir_shadow_mesh(variety: int) -> ArrayMesh:
	if _fir_shadows.has(variety):
		return _fir_shadows[variety]
	var parts := _FirParts.new()
	parts.trunk(SpacePalette.UNTINTED)
	var tiers := FIR_TIERS - 1 + variety
	for k in tiers:
		var t := float(k) / float(tiers - 1)
		var tier := FIR_LOW_TIER.lerp(FIR_TOP_TIER, t)
		parts.cone(tier.z, tier.z + tier.y, tier.x, FIR_SIDES, PI * float(k) / FIR_SIDES, 0.0,
			SpacePalette.UNTINTED, SpacePalette.UNTINTED, false)
	_fir_shadows[variety] = parts.mesh()
	return _fir_shadows[variety]

## A far fir at unit height: one FAR_FIR_SIDES-sided cone FAR_FIR_RADIUS
## across its foot, `fir` with a `fir_snow` top from FAR_FIR_SNOW_FROM of its
## height, no base. Built once a palette, on the main thread.
static func far_fir_mesh(palette: Dictionary) -> ArrayMesh:
	var key: StringName = palette.get(&"name", &"")
	if _far_firs.has(key):
		return _far_firs[key]
	var parts := _FirParts.new()
	parts.cone(0.0, 1.0, FAR_FIR_RADIUS, FAR_FIR_SIDES, 0.0, FAR_FIR_SNOW_FROM, palette[&"fir"], palette[&"fir_snow"], false)
	_far_firs[key] = parts.mesh()
	return _far_firs[key]

## Flat-faced triangles for a fir, each wound so Godot draws its outside.
class _FirParts:
	var positions := PackedVector3Array()
	var normals := PackedVector3Array()
	var colours := PackedColorArray()

	## The trunk: a `n`-sided prism from the foot to FIR_TRUNK.y.
	func trunk(colour: Color, n: int = FIR_TRUNK_SIDES) -> void:
		for s in n:
			var a0 := TAU * float(s) / n
			var a1 := TAU * float(s + 1) / n
			var p0 := Vector3(cos(a0), 0.0, sin(a0)) * FIR_TRUNK.x
			var p1 := Vector3(cos(a1), 0.0, sin(a1)) * FIR_TRUNK.x
			var up := Vector3.UP * FIR_TRUNK.y
			face(p0, p1, p1 + up, Vector3.UP * FIR_TRUNK.y * 0.5, colour)
			face(p0, p1 + up, p0 + up, Vector3.UP * FIR_TRUNK.y * 0.5, colour)

	## A cone from `base` (radius `r`) to its tip at `top`, `sides` sides turned
	## `turn`: below `snow_from` of its height a band in `low`, above it the tip
	## in `high`; with its base (in `low`) if `closed`.
	func cone(base: float, top: float, r: float, sides: int, turn: float, snow_from: float,
			low: Color, high: Color, closed: bool) -> void:
		var mid_y := lerpf(base, top, snow_from)
		var mid_r := r * (1.0 - snow_from)
		var tip := Vector3(0.0, top, 0.0)
		var inside := Vector3(0.0, lerpf(base, top, 0.25), 0.0)
		for s in sides:
			var a0 := turn + TAU * float(s) / sides
			var a1 := turn + TAU * float(s + 1) / sides
			var w0 := Vector3(cos(a0), 0.0, sin(a0))
			var w1 := Vector3(cos(a1), 0.0, sin(a1))
			var b0 := w0 * r + Vector3.UP * base
			var b1 := w1 * r + Vector3.UP * base
			if snow_from >= 1.0:
				face(b0, b1, tip, inside, low)
			else:
				var m0 := w0 * mid_r + Vector3.UP * mid_y
				var m1 := w1 * mid_r + Vector3.UP * mid_y
				if snow_from > 0.0:
					face(b0, b1, m1, inside, low)
					face(b0, m1, m0, inside, low)
				face(m0, m1, tip, inside, high)
			if closed:
				face(b0, b1, Vector3.UP * base, Vector3.UP * (base + 0.01), low)

	## One triangle facing away from `inside` (a point within its part): its
	## points in the order Godot draws the outside of, its normal outward.
	func face(a: Vector3, b: Vector3, c: Vector3, inside: Vector3, colour: Color) -> void:
		var cross := (b - a).cross(c - a)
		if cross.dot((a + b + c) / 3.0 - inside) > 0.0:
			var swap := b
			b = c
			c = swap
			cross = -cross
		var n := -cross.normalized()
		positions.append_array(PackedVector3Array([a, b, c]))
		normals.append_array(PackedVector3Array([n, n, n]))
		colours.append_array(PackedColorArray([colour, colour, colour]))

	func mesh() -> ArrayMesh:
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = positions
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colours
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return m

## One tuft at scale 1: BLADES thin triangles leaning out from a point, about
## a metre tall, in white vertex colours so each instance's colour tints it.
## Built once; call it on the main thread before any worker might.
static func grass_mesh() -> ArrayMesh:
	if _tuft != null:
		return _tuft
	var positions := PackedVector3Array()
	var normals := PackedVector3Array()
	var colours := PackedColorArray()
	for k in BLADES:
		# Spread round the foot unevenly, leaning out by turns, some shorter.
		var a := k * TAU / BLADES + 0.35 * float(k % 2)
		var out := Vector3(cos(a), 0.0, sin(a))
		var side := Vector3(-out.z, 0.0, out.x) * BLADE_WIDTH * 0.5
		var foot := out * 0.04
		var tip := out * (0.22 + 0.12 * float(k % 3)) + Vector3.UP * (1.0 - 0.12 * float((k * 2) % 3))
		var p := foot - side
		var q := tip
		var r := foot + side
		var n := (q - p).cross(r - p).normalized()
		positions.append_array(PackedVector3Array([p, q, r]))
		normals.append_array(PackedVector3Array([n, n, n]))
		colours.append_array(PackedColorArray([SpacePalette.UNTINTED, SpacePalette.UNTINTED, SpacePalette.UNTINTED]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colours
	_tuft = ArrayMesh.new()
	_tuft.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return _tuft

## The snow cap for a stone of `shape` at diameter one, in white vertex colours
## so the instance's colour tints it: the shape's detail-1 faces that look up
## (normal y at least CAP_FACING), each lifted CAP_LIFT along its normal. Drawn
## with the stone's own transform. Built once per shape; call it on the main
## thread before any worker might.
static func cap_mesh(shape: RockMesh.Shape) -> ArrayMesh:
	if _caps.has(shape):
		return _caps[shape]
	var from: Array = RockMesh.mesh(shape, 1).surface_get_arrays(0)
	var src: PackedVector3Array = from[Mesh.ARRAY_VERTEX]
	var src_n: PackedVector3Array = from[Mesh.ARRAY_NORMAL]
	var positions := PackedVector3Array()
	var normals := PackedVector3Array()
	var colours := PackedColorArray()
	for k in range(0, src.size(), 3):
		if src_n[k].y < CAP_FACING:
			continue
		for i in 3:
			positions.append(src[k + i] + src_n[k + i] * CAP_LIFT)
			normals.append(src_n[k + i])
			colours.append(SpacePalette.UNTINTED)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colours
	var cap := ArrayMesh.new()
	cap.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_caps[shape] = cap
	return cap

## A basis whose y is the local `up`, turned about it by `spin` and then leaned
## `lean` radians off it toward `way` (an angle about it).
static func _standing(up: Vector3, spin: float, way: float, lean: float) -> Basis:
	var across := up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized()
	var upright := Basis(across, up, across.cross(up)).orthonormalized()
	return Basis(up, spin) * upright * Basis(Vector3(cos(way), 0.0, sin(way)), lean)

## How many of something at `mean` a chunk: the whole part, and one more with
## the chance of its fraction.
static func _count(rng: RandomNumberGenerator, mean: float) -> int:
	var whole := floori(mean)
	return whole + (1 if rng.randf() < mean - whole else 0)

## The world's cluster noise for boulders (see CLUSTER_WAVE): one per
## scatter, as the grass's clumps.
static func _cluster_noise(terrain: WorldTerrain) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = WorldSeed.noise_seed(WorldSeed.sub(terrain.recipe.seed, &"boulders"))
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 1.0
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 2
	return noise

## How far into a cluster unit direction `dir` lies: 0 outside or at its rim,
## 1 at its heart. `talus` picks the talus's lower threshold (any world but a
## desert's too).
static func cluster_at(terrain: WorldTerrain, noise: FastNoiseLite, dir: Vector3, talus: bool) -> float:
	var from := CLUSTER_TALUS if talus else CLUSTER_OPEN
	var n := noise.get_noise_3dv(dir * (terrain.radius / CLUSTER_WAVE))
	return smoothstep(from, from + CLUSTER_SOFT, n)

## Each boulder rolled at the densest heart's density is kept with the chance
## of its own place's over that: its ground's heart density (a desert's talus
## or dunes, or any other world's) times how far into a cluster it lies.
func _boulders(terrain: WorldTerrain, ground: _Ground, rng: RandomNumberGenerator, area: float,
		desert: bool, snow := false) -> void:
	var most := BOULDER_TALUS if desert else BOULDERS_PER_100M2
	var base: Color = terrain.palette[&"boulder"]
	var snow_base: Color = terrain.palette[&"ground_low"]
	var noise := _cluster_noise(terrain)
	var stamped := not terrain.stamps.is_empty()
	# Off the lab's site by WorldPlan.LAB_CLEAR (the smaller WADIS spec §7),
	# the biggest stone's width and all: none nearer its middle than lab_cos.
	var lab := terrain.plan.lab_site if terrain.plan != null else null
	var lab_cos := 2.0
	if lab != null:
		lab_cos = cos((lab.radius + WorldPlan.LAB_CLEAR + BOULDER_SIZE.y) / terrain.radius)
	for n in _count(rng, area * most / 100.0):
		# Every roll is made, kept or not, so one stone never moves the next.
		var u := rng.randf()
		var v := rng.randf()
		var keep := rng.randf() * most
		var size := rng.randf()
		var stretch := Vector3(rng.randf_range(AsteroidRecipe.STRETCH_MIN, AsteroidRecipe.STRETCH_MAX),
			rng.randf_range(AsteroidRecipe.STRETCH_MIN, AsteroidRecipe.STRETCH_MAX),
			rng.randf_range(AsteroidRecipe.STRETCH_MIN, AsteroidRecipe.STRETCH_MAX))
		var turn := Basis.from_euler(Vector3(rng.randf_range(-PI, PI), rng.randf_range(-PI, PI), rng.randf_range(-PI, PI)))
		var shape := RockMesh.Shape.BOULDER if rng.randf() < ROUND_SHARE else RockMesh.Shape.SHARD
		var shade := rng.randi_range(0, SpacePalette.SHADES.size() - 1)
		# A snow world's more: whether it is capped, and how a capped one stands
		# (rolled after the rest, so no other world's rolls move).
		var capped := false
		var spin := 0.0
		var way := 0.0
		var lean := 0.0
		if snow:
			capped = rng.randf() < CAP_SHARE
			spin = rng.randf() * TAU
			way = rng.randf() * TAU
			lean = rng.randf() * SNOW_TILT
		var dir := ground.direction(u, v)
		# On a stamp's flat part (and its margin) nothing lies; every roll is
		# already made, so the stones elsewhere are the same as ever.
		if stamped and terrain.stamp_clear(dir):
			continue
		if lab != null and dir.dot(lab.dir) > lab_cos:
			continue
		var talus := desert and terrain.in_talus(dir)
		var heart := (BOULDER_TALUS if talus else DESERT_BOULDERS) if desert else BOULDERS_PER_100M2
		var m := cluster_at(terrain, noise, dir, talus or not desert)
		if keep >= heart * m:
			continue
		var at := ground.at(u, v)
		if at.slope > BOULDER_SLOPE:
			continue
		# None on a frozen stream or a lake (it is flat ground to the eye).
		if snow and terrain.ground_at(at.out, at.slope) == &"ice":
			continue
		var s := size * lerpf(EDGE_SIZE, 1.0, m)
		var diameter := lerpf(BOULDER_SIZE.x, BOULDER_SIZE.y, pow(s, lerpf(SKEW_RIM, SKEW_HEART, m)))
		var basis := (_standing(at.up, spin, way, lean) if capped else turn) * Basis.from_scale(stretch * diameter)
		# Its lowest point BOULDER_SUNK of its diameter under the ground, along
		# the local up.
		var lo := INF
		for p in RockMesh.cut_vertices(shape, 0):
			lo = minf(lo, (basis * p).dot(at.up))
		var origin := at.point + at.up * (-BOULDER_SUNK * diameter - lo)
		var stone := [Transform3D(basis, origin), shape, SpacePalette.shade(base, shade), diameter]
		if snow:
			stone.append(capped)
			stone.append(SpacePalette.shade(snow_base, shade))
		boulders.append(stone)

## Ice shards on snow, in clumps where a slow noise is over 1 - 2 SHARD_CLUMP:
## RockMesh's SHARD, tinted `grass`, leaning a little, part sunk.
func _shards(terrain: WorldTerrain, ground: _Ground, rng: RandomNumberGenerator, area: float) -> void:
	var clumps := FastNoiseLite.new()
	clumps.seed = WorldSeed.noise_seed(WorldSeed.sub(terrain.recipe.seed, &"shards"))
	clumps.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	clumps.frequency = 1.0
	clumps.fractal_type = FastNoiseLite.FRACTAL_NONE
	var scale := terrain.radius / SHARD_CLUMP_WAVE
	var base: Color = terrain.palette[&"grass"]
	var stamped := not terrain.stamps.is_empty()
	for n in _count(rng, area * SHARDS_PER_100M2 / 100.0):
		var u := rng.randf()
		var v := rng.randf()
		var spin := rng.randf() * TAU
		var way := rng.randf() * TAU
		var lean := rng.randf() * SHARD_LEAN
		var size := rng.randf_range(SHARD_SIZE.x, SHARD_SIZE.y)
		var fat := rng.randf_range(0.6, 1.0)
		var shade := rng.randi_range(0, SpacePalette.SHADES.size() - 1)
		var dir := ground.direction(u, v)
		if stamped and terrain.stamp_clear(dir):
			continue
		if clumps.get_noise_3dv(dir * scale) <= 1.0 - 2.0 * SHARD_CLUMP:
			continue
		var at := ground.at(u, v)
		if at.slope > SHARD_SLOPE:
			continue
		var kind := terrain.ground_at(at.out, at.slope)
		if kind != &"ground_low" and kind != &"dust":
			continue
		var basis := _standing(at.up, spin, way, lean) * Basis.from_scale(Vector3(0.7 * fat, 1.5, 0.45 * fat) * size)
		var origin := at.point - at.up * (SHARD_SUNK * size)
		shards.append([Transform3D(basis, origin), SpacePalette.shade(base, shade)])

## Tufts in clumps, where a slow noise is over 1 - 2 GRASS_CLUMP, on sand.
func _grass(terrain: WorldTerrain, ground: _Ground, rng: RandomNumberGenerator, area: float) -> void:
	var clumps := FastNoiseLite.new()
	clumps.seed = WorldSeed.noise_seed(WorldSeed.sub(terrain.recipe.seed, &"grass"))
	clumps.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	clumps.frequency = 1.0
	clumps.fractal_type = FastNoiseLite.FRACTAL_NONE
	var scale := terrain.radius / GRASS_CLUMP_WAVE
	var base: Color = terrain.palette[&"grass"]
	var green := OasisPalette.GRASS.srgb_to_linear()
	var stamped := not terrain.stamps.is_empty()
	for n in _count(rng, area * GRASS_PER_100M2 / 100.0):
		var u := rng.randf()
		var v := rng.randf()
		var spin := rng.randf() * TAU
		var tall := rng.randf_range(GRASS_HEIGHT.x, GRASS_HEIGHT.y)
		var shade := rng.randi_range(0, SpacePalette.SHADES.size() - 1)
		var dir := ground.direction(u, v)
		# Off a stamp's flat part and margin, as the boulders (all rolls made).
		if stamped and terrain.stamp_clear(dir):
			continue
		if clumps.get_noise_3dv(dir * scale) <= 1.0 - 2.0 * GRASS_CLUMP:
			continue
		var at := ground.at(u, v)
		if at.slope > GRASS_SLOPE:
			continue
		var kind := terrain.ground_at(at.out, at.slope)
		if kind != &"ground_low" and kind != &"dust" and kind != WorldTerrain.CANYON_GREEN:
			continue
		var across := at.up.cross(Vector3.UP if absf(at.up.y) < 0.9 else Vector3.RIGHT).normalized()
		var upright := Basis(across, at.up, across.cross(at.up)).orthonormalized()
		var basis := Basis(at.up, spin) * upright * Basis.from_scale(Vector3.ONE * tall)
		grass.append([Transform3D(basis, at.point), SpacePalette.shade(green if kind == WorldTerrain.CANYON_GREEN else base, shade)])

## A finest chunk's ground, as TerrainChunkData triangulates it: its grid
## points worked out only where asked (or read from the chunk's own grid),
## each by TerrainChunkData.ground_point, so they are the chunk's to the bit.
class _Ground:
	var terrain: WorldTerrain
	var key: Vector4i
	var centre: Vector3i
	var rect: Vector3
	var grid: PackedVector3Array
	var have := {}

	func _init(p_terrain: WorldTerrain, p_key: Vector4i, p_grid: PackedVector3Array) -> void:
		terrain = p_terrain
		key = p_key
		centre = TerrainChunkData.centre_of(terrain, key)
		rect = CubeSphere.node_rect(key)
		grid = p_grid

	## The unit direction at (u, v), each 0 to 1 across the chunk.
	func direction(u: float, v: float) -> Vector3:
		return CubeSphere.direction(key.x, rect.x + rect.z * u, rect.y + rect.z * v)

	## The ground at (u, v): its point on the triangle there, relative to the
	## centre; the triangle's outward normal, its `out` and slope as the chunk
	## colours it; the local up at the point.
	func at(u: float, v: float) -> Spot:
		var n := CubeSphere.QUADS
		var i := mini(floori(u * n), n - 1)
		var j := mini(floori(v * n), n - 1)
		var fu := u * n - i
		var fv := v * n - j
		var p00 := _point(i, j)
		var p10 := _point(i + 1, j)
		var p01 := _point(i, j + 1)
		var p11 := _point(i + 1, j + 1)
		var spot := Spot.new()
		var a: Vector3
		var b: Vector3
		var c: Vector3
		var out: Vector3
		if fu >= fv:
			# The triangle i00-i10-i11.
			spot.point = p00 + (p10 - p00) * fu + (p11 - p10) * fv
			a = p00
			b = p10
			c = p11
			out = (_dir(i, j) + _dir(i + 1, j) + _dir(i + 1, j + 1)).normalized()
		else:
			# The triangle i00-i11-i01.
			spot.point = p00 + (p01 - p00) * fv + (p11 - p01) * fu
			a = p00
			b = p11
			c = p01
			out = (_dir(i, j) + _dir(i + 1, j + 1) + _dir(i, j + 1)).normalized()
		var normal := (b - a).cross(c - a).normalized()
		if normal.dot(out) < 0.0:
			normal = -normal
		spot.normal = normal
		spot.out = out
		spot.slope = normal.angle_to(out)
		spot.up = (spot.point + Vector3(centre)).normalized()
		return spot

	func _dir(i: int, j: int) -> Vector3:
		return TerrainChunkData.corner_dir(key, i, j)

	func _point(i: int, j: int) -> Vector3:
		var k := j * (CubeSphere.QUADS + 1) + i
		if not grid.is_empty():
			return grid[k]
		if not have.has(k):
			have[k] = TerrainChunkData.ground_point(terrain, _dir(i, j), centre)
		return have[k]

## A point on the ground and what the ground is there.
class Spot:
	var point: Vector3
	var normal: Vector3
	var out: Vector3
	var slope: float
	var up: Vector3
