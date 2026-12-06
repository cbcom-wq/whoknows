class_name BodyLook
extends RefCounted

## What a star, planet or moon looks like from afar (the system skeleton spec
## §7.2; the world scale spec §5.1): a faceted icosphere, flat-shaded, each
## face one colour (a snow world's forests blended in at its corners, as its far
## chunks blend them, so they read as soft dark bands). A world's far mesh is
## sampled from its WorldTerrain -- the same heights, patterns and craters its
## surface has up close -- so the
## hand-over to the surface changes a pixel or two. Each point stands on the
## surface (WorldTerrain.surface_at), so a planned desert's sea lies flat at sea
## level and its ranges stand over it; a face with any corner under the sea is
## water, as in a chunk (the wadis land spec §7.2). The star is
## one colour of its palette in broad shade patches. No texture, no noise on
## the surface itself: shape and flat colour carry it.
##
## Meshes are radius one; a proxy scales them.

## Subdivisions: a world from afar (1,280 faces), and the star (1,280).
const FAR_DETAIL := 3
const STAR_DETAIL := 3
## How finely the star's shade patches vary over it.
const SHADE_SCALE := 2.2

static var _materials := {}
static var _far: StandardMaterial3D

## The mesh for `body` at `detail` subdivisions, radius one.
static func mesh(body: SystemBody, detail: int) -> ArrayMesh:
	var sphere := RockMesh.sphere(detail)
	var dirs: PackedVector3Array = sphere[0]
	var faces: PackedInt32Array = sphere[1]
	var terrain: WorldTerrain = WorldTerrain.new(body.recipe) if body.recipe != null else null
	var shades := _star_shades(body) if terrain == null else null
	var lifted := PackedVector3Array()
	lifted.resize(dirs.size())
	var heights := PackedFloat64Array()
	heights.resize(dirs.size())
	for i in dirs.size():
		if terrain == null:
			lifted[i] = dirs[i]
			continue
		heights[i] = terrain.height_at(dirs[i])
		# The surface (WorldTerrain.surface_at): the higher of the ground and the sea.
		lifted[i] = dirs[i] * (1.0 + maxf(heights[i], terrain.sea_level) / terrain.radius)
	# One patch size for the whole mesh, from the detail's nominal edge (an
	# icosahedron's edge for unit radius, halved per subdivision), so the shade
	# field is one consistent field and not one per lifted face.
	var patch := 1.0515 / float(1 << detail) * terrain.radius * WorldTerrain.PATCH_QUADS if terrain != null else 0.0
	var forest_quad := WorldTerrain.FOREST_GROUND_QUAD \
		if terrain != null and terrain.archetype == WorldRecipe.Archetype.SNOW else 0.0
	# A snow world's forests, as seen from afar (WorldTerrain.forest_afar), are
	# blended in per vertex (_forest_corners), as its far chunks blend them.
	var shares := PackedFloat32Array()
	var forest_colours := PackedColorArray()
	if forest_quad > 0.0:
		terrain.forest_afar = true
		var forest := _forest_corners(terrain, dirs, lifted, faces, forest_quad, patch)
		shares = forest[0]
		forest_colours = forest[1]
	var positions := PackedVector3Array()
	var normals := PackedVector3Array()
	var colours := PackedColorArray()
	for t in range(0, faces.size(), 3):
		var a := lifted[faces[t]]
		var b := lifted[faces[t + 1]]
		var c := lifted[faces[t + 2]]
		var corners := [faces[t], faces[t + 1], faces[t + 2]]
		var cross := (b - a).cross(c - a)
		if cross.dot(a + b + c) > 0.0:
			# Godot draws the side (b - a) x (c - a) points away from.
			var swap := b
			b = c
			c = swap
			cross = -cross
			corners = [faces[t], faces[t + 2], faces[t + 1]]
		var n := -cross.normalized()
		var mid := (a + b + c).normalized()
		var colour: Color
		var h0 := heights[faces[t]]
		var h1 := heights[faces[t + 1]]
		var h2 := heights[faces[t + 2]]
		if terrain == null:
			colour = _star_colour(body, shades, mid)
		elif minf(h0, minf(h1, h2)) < terrain.sea_level:
			# Water, as the chunks draw it: any corner under the sea, in the colour
			# of the depth under the corners' mean.
			colour = terrain.sea_colour_at_depth(terrain.sea_level - (h0 + h1 + h2) / 3.0)
		elif not shares.is_empty():
			# A snow world's at the forest ground's detail, the ground under
			# its forests, the forests blended in at each corner where that is
			# a ground a forest covers (never rock, ice, a cone's or a stamp's).
			colour = terrain.colour_at(mid, n.angle_to(mid), patch, forest_quad, NAN, false)
			var tint := terrain.forest_may_cover
			positions.append_array(PackedVector3Array([a, b, c]))
			normals.append_array(PackedVector3Array([n, n, n]))
			for k: int in corners:
				var s := shares[k] if tint else 0.0
				colours.append(colour if s <= 0.0 else forest_colours[k] if s >= 1.0 \
					else colour.lerp(forest_colours[k], s))
			continue
		else:
			# Every other world's at full detail, as ever.
			colour = terrain.colour_at(mid, n.angle_to(mid), patch, forest_quad)
		positions.append_array(PackedVector3Array([a, b, c]))
		normals.append_array(PackedVector3Array([n, n, n]))
		colours.append_array(PackedColorArray([colour, colour, colour]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colours
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m

## A snow world's forest at each of the far mesh's points (`dirs`, drawn at
## `lifted`): [its share from afar (WorldTerrain.forest_share at `quad`, on ground
## as steep as the faces round the point lean, their outward normals summed), its
## colour there (patches about `patch` metres)], a packed array each.
static func _forest_corners(terrain: WorldTerrain, dirs: PackedVector3Array, lifted: PackedVector3Array,
		faces: PackedInt32Array, quad: float, patch: float) -> Array:
	var shares := PackedFloat32Array()
	var colours := PackedColorArray()
	var up := PackedVector3Array()
	up.resize(dirs.size())
	for t in range(0, faces.size(), 3):
		var a := lifted[faces[t]]
		var n := (lifted[faces[t + 1]] - a).cross(lifted[faces[t + 2]] - a).normalized()
		if n.dot(a) < 0.0:
			n = -n
		for k in 3:
			up[faces[t + k]] += n
	shares.resize(dirs.size())
	colours.resize(dirs.size())
	for i in dirs.size():
		shares[i] = terrain.forest_share(dirs[i], up[i].angle_to(dirs[i]), quad)
		if shares[i] > 0.0:
			colours[i] = terrain.forest_colour(dirs[i], patch)
	return [shares, colours]

## The material every world shares: its vertex colours, lit by the sun. The
## star's is unshaded: it is the light, and is never in shadow.
static func material(star: bool) -> StandardMaterial3D:
	if not _materials.has(star):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = 1.0
		if star:
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			# Haze never dims the star: it is the light itself.
			m.disable_fog = true
		_materials[star] = m
	return _materials[star]

## The material every far world shares, seen through air: its vertex colours,
## lit by the sun, with the fog off (WADIS's exponential haze would hide a world
## 125 km off). The air washes it instead, toward the sky by set_far_wash.
static func far_material() -> StandardMaterial3D:
	if _far == null:
		_far = StandardMaterial3D.new()
		_far.vertex_color_use_as_albedo = true
		_far.roughness = 1.0
		_far.disable_fog = true
		_far.emission_enabled = true
	return _far

## Blends every far world toward `colour` (the sky's) by `amount`: the albedo
## gives way as the emission, `colour` times `amount`, takes its place.
static func set_far_wash(colour: Color, amount: float) -> void:
	var m := far_material()
	var a := clampf(amount, 0.0, 1.0)
	var grey := m.albedo_color  # a grey: the vertex colours keep 1 - a of their weight
	grey.v = 1.0 - a
	m.albedo_color = grey
	m.emission = colour.darkened(1.0 - a)

static func _star_shades(body: SystemBody) -> FastNoiseLite:
	var shades := FastNoiseLite.new()
	shades.seed = WorldSeed.noise_seed(WorldSeed.sub(body.seed, &"shades"))
	shades.noise_type = FastNoiseLite.TYPE_CELLULAR
	shades.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
	shades.frequency = 1.0
	shades.fractal_type = FastNoiseLite.FRACTAL_NONE
	return shades

static func _star_colour(body: SystemBody, shades: FastNoiseLite, d: Vector3) -> Color:
	var base: Color = SpacePalette.STARS[body.star_palette][&"body"]
	var cell := (shades.get_noise_3dv(d * SHADE_SCALE) + 1.0) * 0.5
	return SpacePalette.shade(base, clampi(floori(cell * SpacePalette.SHADES.size()), 0, SpacePalette.SHADES.size() - 1))
