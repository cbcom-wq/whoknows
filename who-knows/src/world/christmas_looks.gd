class_name ChristmasLooks
extends RefCounted

## Kerzental's Christmas dressing (the Kindl village; Kerzental plan, Task 9;
## docs/design/worlds/kindl.md): the bulbs and the strings they hang on, a door's
## wreath and arch, a street lantern, a market stall, the market tree, the snowman
## and the hoof trail. Ported from the approved concept
## (docs/concepts/kindl-village/index.html: bulb, strand, stall, lantern,
## snowman, bigTree and hoofTrail), its numbers kept, its colours KerzentalPalette's
## and its snow Kindl's own (SpacePalette's snow world).
##
## Every piece is built from a kit, a frame and a variety alone (as TownHouse):
## never the grid or the place. Each comes in two states, and a bool says which
## (`smashed`, `broken`, `lit`, `down`), never a state read from elsewhere: the
## village's restored form and its under-attack form are one builder each.
##
## Bulbs are not in the kit. A builder that has some returns their points (in the
## kit's space, the frame's parent); `bulbs` turns points and colours into one
## MultiMeshInstance3D of low-poly spheres, a standard material that glows: no
## shader of its own. Colours for a string come from `multi` (the seven
## KerzentalPalette.BULBS in turn) or `uniform`.

## A bulb's radius, m, and how bright it glows (emission energy), as the
## Kindl look test tuned it.
const BULB_RADIUS := 0.06
const BULB_ENERGY := 1.5
## A bulb's sphere: facets round and rings from pole to pole.
const BULB_SIDES := 6
const BULB_RINGS := 3
## A strand hangs a bulb about this far along (m); an even number of gaps.
const BULB_SPACING := 0.9

## The market tree is the forest's old friendly fir, kept (the pre-branch
## GroundCover fir, the concept's firGeom over its 9.6 m): at unit height, its
## trunk's (radius, top); the lowest tier's (radius, height, base) and the top's,
## the tiers between spread evenly between them.
const FRIENDLY_FIR_TRUNK := Vector2(0.042, 0.23)
const FRIENDLY_FIR_TRUNK_SIDES := 6
const FRIENDLY_FIR_LOW_TIER := Vector3(0.323, 0.417, 0.156)
const FRIENDLY_FIR_TOP_TIER := Vector3(0.099, 0.26, 0.74)
const FRIENDLY_FIR_TIERS := 4
const FRIENDLY_FIR_SIDES := 7
## Each tier's snow starts this far up its height.
const FRIENDLY_FIR_SNOW_FROM := 0.5
## The friendly fir's height at scale 1.0, m.
const FRIENDLY_FIR_HEIGHT := 9.6
## The star on the tree's top: its octahedron's radius, and how high it sits (m at scale 1).
const STAR_RADIUS := 0.45
const STAR_HEIGHT := 9.35
## How bright a lit star or a lit lantern's glass glows.
const GLASS_ENERGY := 1.5
## A fallen tree's lean, radians: over about the x axis, a little about z.
const DOWN_PITCH := 1.42
const DOWN_ROLL := 0.12

## A stall's footprint (width, depth) in the concept, and its counter's height, m.
const STALL := Vector2(3.0, 1.8)
const STALL_ROOF_PITCH := 32.0

# --- bulbs --------------------------------------------------------------------

## One MultiMeshInstance3D of a low-poly sphere (BULB_RADIUS) at each of `points`,
## in the matching colour of `colours`. A StandardMaterial3D, unshaded by albedo
## and lit by emission at BULB_ENERGY (emission multiplies the instance's colour:
## the bulb glows in its own colour); no shader of ours.
static func bulbs(points: PackedVector3Array, colours: PackedColorArray) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _bulb_mesh()
	mm.instance_count = points.size()
	# One buffer in one call (a row-major 3x4 transform and an rgba colour each): a
	# call for every bulb costs several ms a few hundred bulbs on a real renderer.
	var buffer := PackedFloat32Array()
	buffer.resize(points.size() * 16)
	for i in points.size():
		var p := points[i]
		var c: Color = colours[i % colours.size()] if colours.size() > 0 else KerzentalPalette.WINDOW_GLOW
		var o := i * 16
		buffer[o] = 1.0
		buffer[o + 3] = p.x
		buffer[o + 5] = 1.0
		buffer[o + 7] = p.y
		buffer[o + 10] = 1.0
		buffer[o + 11] = p.z
		buffer[o + 12] = c.r
		buffer[o + 13] = c.g
		buffer[o + 14] = c.b
		buffer[o + 15] = c.a
	mm.buffer = buffer
	var mi := MultiMeshInstance3D.new()
	mi.name = "Bulbs"
	mi.multimesh = mm
	mi.material_override = _bulb_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

static var _bulb_mesh_cache: ArrayMesh
static var _bulb_mat_cache: StandardMaterial3D

static func _bulb_mesh() -> ArrayMesh:
	if _bulb_mesh_cache != null:
		return _bulb_mesh_cache
	var sphere := SphereMesh.new()
	sphere.radius = BULB_RADIUS
	sphere.height = BULB_RADIUS * 2.0
	sphere.radial_segments = BULB_SIDES
	sphere.rings = BULB_RINGS
	var arrays := sphere.get_mesh_arrays()
	_bulb_mesh_cache = ArrayMesh.new()
	_bulb_mesh_cache.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return _bulb_mesh_cache

static func _bulb_material() -> StandardMaterial3D:
	if _bulb_mat_cache != null:
		return _bulb_mat_cache
	var m := StandardMaterial3D.new()
	m.resource_name = "ChristmasBulb"
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.emission_enabled = true
	m.emission = KerzentalPalette.PLASTER[4]
	m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	m.emission_energy_multiplier = BULB_ENERGY
	_bulb_mat_cache = m
	return m

## `count` colours cycling through the seven festive bulb colours from `first`.
static func multi(count: int, first: int = 0) -> PackedColorArray:
	var out := PackedColorArray()
	for i in count:
		out.append(KerzentalPalette.BULBS[(i + first) % KerzentalPalette.BULBS.size()])
	return out

## `count` copies of one colour (warm white for candles, say).
static func uniform(count: int, colour: Color) -> PackedColorArray:
	var out := PackedColorArray()
	out.resize(count)
	out.fill(colour)
	return out

## The bulb points of a string hung from `a` to `b`, sagging `sag` m at its
## middle (the concept's strand): a bulb every BULB_SPACING or so, an even number
## of gaps so one bulb hangs lowest in the middle, both ends exact.
static func strand(a: Vector3, b: Vector3, sag: float, _variety: float) -> PackedVector3Array:
	var n := maxi(2, int(ceil(a.distance_to(b) / BULB_SPACING)))
	if n % 2 == 1:
		n += 1
	var out := PackedVector3Array()
	for i in n + 1:
		var t := float(i) / float(n)
		var p := a.lerp(b, t)
		p.y -= sag * 4.0 * t * (1.0 - t)
		out.append(p)
	out[n] = b
	return out

## A house's roofline string (the concept's house(): bulbs along the eaves of a
## gabled roof, along both slopes, or along the eaves of an eaves-on one).
## `f` is the house's frame (the front's foot centre, the front toward -z); `w`,
## `d`, `top` its width, depth and height to the eaves; `front_z` the gable's
## depth in front (d / 2 and a jetty); `eaves` for the eaves-on roof; `variety`
## the house's. Empty on the house that is not strung (a fifth of them).
static func roofline(f: Transform3D, w: float, d: float, top: float, eaves: bool, front_z: float,
		variety: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	if _noise(variety, 31, 0.1) >= 0.8:
		return out
	var base := _concept(f, d)
	if eaves:
		var pitch := deg_to_rad(TownHouse.EAVES_PITCH)
		var n := int(ceil((w + 1.0) / 0.42))
		for i in n + 1:
			out.append(base * Vector3(-w * 0.5 - 0.5 + (w + 1.0) * i / n,
				top - 0.55 * tan(pitch) - 0.08, d * 0.5 + 0.62))
	else:
		var pitch := deg_to_rad(TownHouse.PITCH)
		var rise := w * 0.5 * tan(pitch)
		var n := int(ceil((w * 0.5 + 0.5) / 0.42))
		for sg in [-1.0, 1.0]:
			for i in n + 1:
				var x: float = sg * (w * 0.5 + 0.5) * (1.0 - float(i) / n)
				out.append(base * Vector3(x, top + rise - absf(x) * tan(pitch) + 0.02, front_z + 0.64))
	return out

## The bulbs over a door: an arch of 11 round its wreath (the concept's door()).
## `f` stands at the door's foot centre, its face toward -z; `half` scales the
## arch's width, 0.85 in the concept.
static func arch(f: Transform3D, half: float = 0.85) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in 11:
		var a := PI * i / 10.0
		out.append(f * Vector3(-cos(a) * half, 2.0 + sin(a) * 0.48, -0.22))
	return out

## Seven candle bulbs in an arch on a window sill (the concept's candles()): `f`
## stands at the sill's foot centre, the window's face toward -z.
static func candles(f: Transform3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in 7:
		var a := PI * i / 6.0
		out.append(f * Vector3(-cos(a) * 0.34, 0.1 + sin(a) * 0.32, -0.16))
	return out

## A wreath of garland with a red bow at its top, facing -z in `f` (the concept's
## door wreath, for any other door or gate): a torus of `radius`.
static func wreath(kit: InteriorKit, f: Transform3D, radius: float = 0.28) -> void:
	var p := _painter(kit, 0.0, false)
	p.cur = f * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	p.torus(InteriorKit.at(Vector3(0, 0, 0.2)), radius, 0.08, 5, 10, TAU, KerzentalPalette.GARLAND)
	p.solid_box(InteriorKit.at(Vector3(0, radius, 0.24)), Vector3(0.2, 0.16, 0.06), KerzentalPalette.SHUTTER[1])

# --- a lantern -----------------------------------------------------------------

## A street lantern at `f`'s foot (the concept's lantern()): an iron post 3.2 m
## tall with a red bow, a glass box and a snowy iron cap. `lit` has the glass glow
## `spiral` (pass KerzentalPalette.LAMP_GLOW) and the bulbs wound round the post
## (their points are returned, 14 of them); unlit has dark glass and no bulbs.
static func lantern(kit: InteriorKit, f: Transform3D, variety: float, lit: bool, spiral: Color) -> PackedVector3Array:
	var p := _painter(kit, variety, not lit)
	p.cur = f
	var dark := KerzentalPalette.DARK
	p.box(Vector3(0.16, 3.2, 0.16), Vector3.ZERO, dark)
	p.box(Vector3(0.36, 0.08, 0.36), Vector3(0, 3.2, 0), dark)
	var red: Color = KerzentalPalette.SHUTTER[1]
	p.box(Vector3(0.34, 0.2, 0.06), Vector3(0, 2.55, 0.1), red)
	p.box(Vector3(0.1, 0.34, 0.05), Vector3(0, 2.3, 0.12), red)
	_glass_box(kit, f, Vector3(0, 3.5, 0), Vector3(0.32, 0.45, 0.32), lit, spiral)
	p.pyramid(Vector3(0, 3.74, 0), 0.34 / sqrt(2.0), 0.32, dark, 0.3)
	var out := PackedVector3Array()
	if lit:
		for i in 14:
			var a := i * 1.3
			out.append(f * Vector3(cos(a) * 0.13, 0.4 + i * 0.19, sin(a) * 0.13))
	return out

# --- a stall -------------------------------------------------------------------

## A market stall at `f`'s foot centre, its front toward -z (the concept's
## stall()): a counter with goods, four posts and a back, a tiled roof of snow, a
## green sign with red squares and a lit strip. `smashed` tips it over, spills
## its goods across the street and puts the glass out. Returns the stall's
## bulb points (13 along its front; none when smashed).
static func stall(kit: InteriorKit, f: Transform3D, variety: float, smashed: bool) -> PackedVector3Array:
	var p := _painter(kit, variety, smashed)
	var ground := f * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	var wood := KerzentalPalette.WOOD
	var red: Color = KerzentalPalette.SHUTTER[1]
	var goods := [red, KerzentalPalette.GOLD, KerzentalPalette.GARLAND, KerzentalPalette.PLASTER[0]]
	if smashed:
		p.cur = ground
		var crates := [red, KerzentalPalette.GOLD, KerzentalPalette.GARLAND, KerzentalPalette.PLASTER[0], wood]
		for i in 7:
			var a := _noise(variety, i, 1.1) * 6.28
			var r := 1.5 + _noise(variety, i, 1.2) * 2.5
			p.solid_box(Transform3D(Basis(Vector3.UP, a), Vector3(cos(a) * r, 0.12, sin(a) * r + 1.0)), Vector3(0.35, 0.25, 0.3),
				crates[i % 5])
		p.solid_box(Transform3D(Basis(Vector3.UP, 0.6), Vector3(0.8, 0.04, 2.4)), Vector3(2.2, 0.08, 0.5), wood)
		p.cur = ground * Transform3D(Basis(Vector3.BACK, (_noise(variety, 10, 1.0) - 0.5) * 0.7)
			* Basis(Vector3.RIGHT, 0.25), Vector3.ZERO) * InteriorKit.at(Vector3(0, -0.35, 0))
	else:
		p.cur = ground
	p.box(Vector3(3.0, 1.0, 1.8), Vector3.ZERO, wood)
	p.box(Vector3(3.1, 0.08, 2.0), Vector3(0, 1.0, 0.05), TownHouse._Util.snow())
	for x in [-1.42, 1.42]:
		for z in [-0.85, 0.85]:
			p.box(Vector3(0.12, 2.3, 0.12), Vector3(x, 0, z), wood)
	p.box(Vector3(3.0, 2.3, 0.1), Vector3(0, 0, -0.85), wood)
	var tile := SpacePalette.shade(KerzentalPalette.TILE, int(_noise(variety, 3, 1.7) * 3.0) % 3)
	TownHouse._roof_x(p, 3.0, 1.9, 2.3, deg_to_rad(STALL_ROOF_PITCH), wood, tile)
	p.glass(2.6, 0.22, 0, 0.72, 0.93)
	p.box(Vector3(3.1, 0.18, 0.2), Vector3(0, 2.15, 0.98), KerzentalPalette.GARLAND)
	for x in [-1.2, 0.0, 1.2]:
		p.box(Vector3(0.2, 0.2, 0.08), Vector3(x, 2.1, 1.1), red)
	for i in 5:
		p.box(Vector3(0.35, 0.25 + _noise(variety, i, 1.3) * 0.2, 0.3), Vector3(-1.1 + i * 0.55, 1.08, 0.3), goods[i % 4])
	var out := PackedVector3Array()
	if not smashed:
		for i in 13:
			out.append(ground * Vector3(-1.8 + 3.6 * i / 12.0, 2.02, 1.3))
	return out

# --- the snowman ---------------------------------------------------------------

## A snowman at `f`'s foot (the concept's snowman()): two big balls and a head,
## a carrot nose, a red scarf, a top hat with a brim. `broken` rolls the head off
## to one side and knocks the hat to the ground.
static func snowman(kit: InteriorKit, f: Transform3D, broken: bool) -> void:
	var p := _painter(kit, 0.0, false)
	p.cur = f
	var snow := TownHouse._Util.snow()
	var hx := 1.3 if broken else 0.0
	var hy := -1.7 if broken else 0.0
	_icosphere(kit, f, Vector3(0, 0.55, 0), 0.62, snow)
	_icosphere(kit, f, Vector3(0, 1.4, 0), 0.44, snow)
	_icosphere(kit, f, Vector3(hx, 2.0 + hy, 0), 0.31, snow)
	_nose(p, Vector3(hx, 2.0 + hy, 0.45), KerzentalPalette.PLASTER[0])
	p.torus(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 1.72, 0)), 0.3, 0.07, 4, 10, TAU,
		KerzentalPalette.SHUTTER[1])
	var hat := Vector3(-0.9, 0.18, 0.5) if broken else Vector3(0, 2.4, 0)
	_cylinder_y(p, hat, 0.2, 0.22, 0.35, 8, KerzentalPalette.DARK)
	if not broken:
		_cylinder_y(p, Vector3(0, 2.24, 0), 0.32, 0.32, 0.04, 8, KerzentalPalette.DARK)

# --- the market tree -----------------------------------------------------------

## The market tree at `f`'s foot (the concept's bigTree()): the friendly fir,
## `scale` times its 9.6 m, with a gold-lit star on top, glass ornaments and a
## ring of presents round its foot. Returns `bulbs` bulb points spiralled up it,
## hugging its tiers. `down` lays it on its side with nothing lit: no bulbs, a
## dark star. A tree with `bulbs` 0 keeps its star dark too.
static func market_tree(kit: InteriorKit, f: Transform3D, scale: float, bulbs: int, down: bool, pause: Callable = Callable()) -> PackedVector3Array:
	var lean := Basis.IDENTITY
	if down:
		lean = Basis(Vector3.RIGHT, DOWN_PITCH) * Basis(Vector3.BACK, DOWN_ROLL)
	var m := f * Transform3D(lean.scaled(Vector3.ONE * scale), Vector3.ZERO)
	_fir(kit, m)
	if pause.is_valid() and not await pause.call():
		return PackedVector3Array()
	var lit := bulbs > 0 and not down
	_star(kit, m, lit)
	var p := _painter(kit, 0.0, false)
	p.cur = m
	var gifts := [KerzentalPalette.SHUTTER[1], KerzentalPalette.GOLD, KerzentalPalette.BULBS[3],
		TownHouse._Util.white(), KerzentalPalette.SHUTTER[1], KerzentalPalette.GOLD]
	for i in int(bulbs * 0.45):
		var y := 1.3 + _noise(i, 7.1, 1.0) * 7.0
		var a := _noise(i, 7.2, 1.0) * TAU
		var r := _fir_radius(y) * 0.98
		_ornament(p, Vector3(cos(a) * r, y - 0.12, sin(a) * r), 0.13, gifts[i % 6])
		if i % 40 == 39 and pause.is_valid() and not await pause.call():
			return PackedVector3Array()
	p.cur = f
	var presents := [KerzentalPalette.SHUTTER[1], KerzentalPalette.GOLD, KerzentalPalette.GARLAND,
		KerzentalPalette.BULBS[3], TownHouse._Util.white()]
	for i in int(round(9.0 * scale)):
		var a := _noise(i, 8.1, 1.0) * TAU
		var r := (1.0 + _noise(i, 8.2, 1.0) * 1.2) * scale
		var sz := (0.35 + _noise(i, 8.3, 1.0) * 0.35) * sqrt(scale)
		var colour: Color = presents[i % 5]
		var ribbon: Color = KerzentalPalette.SHUTTER[1] if (colour == KerzentalPalette.GOLD or colour == TownHouse._Util.white()) \
			else KerzentalPalette.GOLD
		var at := Transform3D(Basis(Vector3.UP, a), Vector3(cos(a) * r, sz * 0.4, sin(a) * r))
		p.solid_box(at, Vector3(sz, sz * 0.8, sz), colour)
		p.solid_box(at, Vector3(sz + 0.02, sz * 0.8 + 0.02, sz * 0.18), ribbon)
		p.solid_box(at, Vector3(sz * 0.18, sz * 0.8 + 0.02, sz + 0.02), ribbon)
	var out := PackedVector3Array()
	if not lit:
		return out
	for i in bulbs:
		var t := float(i) / bulbs
		var y := 1.1 + t * 7.6
		var r := _fir_radius(y) * 1.03 + 0.05
		var a := t * 38.0 + _noise(i, 6.1, 1.0) * 0.4
		out.append(m * Vector3(cos(a) * r, y, sin(a) * r))
	return out

# --- the hoof trail ------------------------------------------------------------

## Cloven hoof prints wandering through the snow from `from` to `to` (kit space,
## the ground's height following the line between them), under attack (the
## concept's hoofTrail()): a pair of dark slots about every 1.15 m, left and right
## in turn, each nudged a little by `variety`.
static func hoof_trail(kit: InteriorKit, from: Vector3, to: Vector3, variety: float) -> void:
	var p := _painter(kit, variety, false)
	var run := Vector3(to.x - from.x, 0.0, to.z - from.z)
	var length := run.length()
	if length < 0.01:
		return
	var dx := run.x / length
	var dz := run.z / length
	var side := 1.0
	var k := 0
	var s := 0.0
	while s < length:
		var x := from.x + dx * s + dz * side * 0.28 + (_noise(variety, k, 6.3) - 0.5) * 0.1
		var z := from.z + dz * s - dx * side * 0.28
		var y := lerpf(from.y, to.y, s / length)
		p.cur = Transform3D(Basis(Vector3.UP, atan2(dx, dz)), Vector3(x, y, z))
		for o in [-0.07, 0.07]:
			p.box(Vector3(0.09, 0.025, 0.2), Vector3(o, 0.02, 0), KerzentalPalette.DARK)
		side = -side
		k += 1
		s += 1.15

# --- helpers -------------------------------------------------------------------

## The market tree's radius at height `y` (m at scale 1): along the tiers' sides.
static func _fir_radius(y: float) -> float:
	var r := FRIENDLY_FIR_TRUNK.x * FRIENDLY_FIR_HEIGHT
	for k in FRIENDLY_FIR_TIERS:
		var tier := _tier(k)
		var base := tier.z * FRIENDLY_FIR_HEIGHT
		var h := tier.y * FRIENDLY_FIR_HEIGHT
		if y >= base and y <= base + h:
			r = maxf(r, tier.x * FRIENDLY_FIR_HEIGHT * (1.0 - (y - base) / h))
	return r

## Tier `k` of the fir: (radius, height, base) at unit height.
static func _tier(k: int) -> Vector3:
	return FRIENDLY_FIR_LOW_TIER.lerp(FRIENDLY_FIR_TOP_TIER, float(k) / float(FRIENDLY_FIR_TIERS - 1))

## The friendly fir's mesh into the kit in the frame `m` (the old fir_mesh): a
## short prism trunk and FRIENDLY_FIR_TIERS stacked cones, each turned a half
## step from the last, FRIENDLY_FIR_SIDES sides; each cone's side in the fir's
## green below FRIENDLY_FIR_SNOW_FROM of its height and snow above, its base
## green.
static func _fir(kit: InteriorKit, m: Transform3D) -> void:
	var green := InteriorKit.solid(KerzentalPalette.XFIR)
	var snow := InteriorKit.solid(SpacePalette.WORLDS[SpacePalette.SNOW_PALETTE][&"fir_snow"])
	var big := FRIENDLY_FIR_HEIGHT
	var up := Vector3.UP * FRIENDLY_FIR_TRUNK.y * big
	var tr := FRIENDLY_FIR_TRUNK.x * big
	var n := FRIENDLY_FIR_TRUNK_SIDES
	for s in n:
		var a0 := TAU * float(s) / n
		var a1 := TAU * float(s + 1) / n
		var p0 := Vector3(cos(a0), 0.0, sin(a0)) * tr
		var p1 := Vector3(cos(a1), 0.0, sin(a1)) * tr
		_face(kit, m, p0, p1, p1 + up, up * 0.5, green)
		_face(kit, m, p0, p1 + up, p0 + up, up * 0.5, green)
	for k in FRIENDLY_FIR_TIERS:
		var tier := _tier(k)
		var base := tier.z * big
		var top := base + tier.y * big
		var r := tier.x * big
		var turn := PI * float(k) / FRIENDLY_FIR_SIDES
		var mid_y := lerpf(base, top, FRIENDLY_FIR_SNOW_FROM)
		var mid_r := r * (1.0 - FRIENDLY_FIR_SNOW_FROM)
		var tip := Vector3(0.0, top, 0.0)
		var inside := Vector3(0.0, lerpf(base, top, 0.25), 0.0)
		for s in FRIENDLY_FIR_SIDES:
			var a0 := turn + TAU * float(s) / FRIENDLY_FIR_SIDES
			var a1 := turn + TAU * float(s + 1) / FRIENDLY_FIR_SIDES
			var w0 := Vector3(cos(a0), 0.0, sin(a0))
			var w1 := Vector3(cos(a1), 0.0, sin(a1))
			var b0 := w0 * r + Vector3.UP * base
			var b1 := w1 * r + Vector3.UP * base
			var m0 := w0 * mid_r + Vector3.UP * mid_y
			var m1 := w1 * mid_r + Vector3.UP * mid_y
			_face(kit, m, b0, b1, m1, inside, green)
			_face(kit, m, b0, m1, m0, inside, green)
			_face(kit, m, m0, m1, tip, inside, snow)
			_face(kit, m, b0, b1, Vector3.UP * base, Vector3.UP * (base + 0.01), green)

## One solid triangle in frame `m`, facing away from `inside` (a point within its part).
static func _face(kit: InteriorKit, m: Transform3D, a: Vector3, b: Vector3, c: Vector3, inside: Vector3,
		colour: Color) -> void:
	var n := (b - a).cross(c - a).normalized()
	if n.dot((a + b + c) / 3.0 - inside) < 0.0:
		n = -n
	kit.tri(InteriorKit.Batch.SOLID, m * a, m * b, m * c, (m.basis * n).normalized(), colour)

## The tree's star: a lit octahedron on its top, dark glass when `lit` is false.
static func _star(kit: InteriorKit, m: Transform3D, lit: bool) -> void:
	var r := STAR_RADIUS
	var colour := InteriorKit.lit(KerzentalPalette.BULBS[1], GLASS_ENERGY) if lit else \
		InteriorKit.solid(KerzentalPalette.DEAD_GLASS)
	var batch := InteriorKit.Batch.GLOW if lit else InteriorKit.Batch.SOLID
	var c := Vector3(0, STAR_HEIGHT, 0)
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				kit.tri(batch, m * (c + Vector3(sx * r, 0, 0)), m * (c + Vector3(0, sy * r, 0)), m * (c + Vector3(0, 0, sz * r)),
					(m.basis * Vector3(sx, sy, sz)).normalized(), colour)

## A small solid octahedron ornament of `colour`, in `p`'s frame.
static func _ornament(p: TownHouse._Painter, centre: Vector3, r: float, colour: Color) -> void:
	var c := InteriorKit.solid(colour)
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				p.kit.tri(InteriorKit.Batch.SOLID, p.cur * (centre + Vector3(sx * r, 0, 0)), p.cur * (centre + Vector3(0, sy * r, 0)),
					p.cur * (centre + Vector3(0, 0, sz * r)), (p.cur.basis * Vector3(sx, sy, sz)).normalized(), c)

## A glass box centred at `centre` in `f`: six lit faces (or dark glass, solid).
static func _glass_box(kit: InteriorKit, f: Transform3D, centre: Vector3, size: Vector3, lit: bool, glow: Color) -> void:
	var h := size * 0.5
	var colour := InteriorKit.lit(glow, GLASS_ENERGY) if lit else InteriorKit.solid(KerzentalPalette.DEAD_GLASS)
	var batch := InteriorKit.Batch.GLOW if lit else InteriorKit.Batch.SOLID
	var faces := [[Vector3.RIGHT, Vector3.UP, Vector3.BACK], [Vector3.LEFT, Vector3.UP, Vector3.BACK],
		[Vector3.UP, Vector3.RIGHT, Vector3.BACK], [Vector3.DOWN, Vector3.RIGHT, Vector3.BACK],
		[Vector3.BACK, Vector3.RIGHT, Vector3.UP], [Vector3.FORWARD, Vector3.RIGHT, Vector3.UP]]
	for face: Array in faces:
		var n: Vector3 = face[0]
		var o := n * h
		var du: Vector3 = (face[1] as Vector3) * h
		var dv: Vector3 = (face[2] as Vector3) * h
		var at := f * Transform3D(Basis.IDENTITY, centre)
		kit.quad(batch, at * (o - du - dv), at * (o + du - dv), at * (o + du + dv), at * (o - du + dv),
			(f.basis * n).normalized(), colour)

## An icosphere (an icosahedron cut once, the concept's detail 1: 80 faces) at
## `centre` in `f`, flat-shaded in `colour`.
static func _icosphere(kit: InteriorKit, f: Transform3D, centre: Vector3, radius: float, colour: Color) -> void:
	var t := (1.0 + sqrt(5.0)) * 0.5
	var v := [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
	for i in v.size():
		v[i] = (v[i] as Vector3).normalized()
	var idx := [0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11, 1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8,
		3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9, 4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1]
	var c := InteriorKit.solid(colour)
	for k in range(0, idx.size(), 3):
		var a: Vector3 = v[idx[k]]
		var b: Vector3 = v[idx[k + 1]]
		var d: Vector3 = v[idx[k + 2]]
		var ab := ((a + b) * 0.5).normalized()
		var bd := ((b + d) * 0.5).normalized()
		var da := ((d + a) * 0.5).normalized()
		for tri: Array in [[a, ab, da], [ab, b, bd], [da, bd, d], [ab, bd, da]]:
			var p0: Vector3 = centre + (tri[0] as Vector3) * radius
			var p1: Vector3 = centre + (tri[1] as Vector3) * radius
			var p2: Vector3 = centre + (tri[2] as Vector3) * radius
			var n := ((tri[0] as Vector3) + (tri[1] as Vector3) + (tri[2] as Vector3)).normalized()
			kit.tri(InteriorKit.Batch.SOLID, f * p0, f * p1, f * p2, (f.basis * n).normalized(), c)

## A five-sided cone nose along +z from `centre` (the carrot).
static func _nose(p: TownHouse._Painter, centre: Vector3, colour: Color) -> void:
	var c := InteriorKit.solid(colour)
	var tip := centre + Vector3(0, 0, 0.175)
	var back := centre - Vector3(0, 0, 0.175)
	for i in 5:
		var a0 := TAU * i / 5.0
		var a1 := TAU * (i + 1) / 5.0
		var r0 := back + Vector3(cos(a0), sin(a0), 0) * 0.06
		var r1 := back + Vector3(cos(a1), sin(a1), 0) * 0.06
		var n := Vector3(cos((a0 + a1) * 0.5), sin((a0 + a1) * 0.5), 0.3).normalized()
		p.kit.tri(InteriorKit.Batch.SOLID, p.cur * r0, p.cur * r1, p.cur * tip, (p.cur.basis * n).normalized(), c)

## An upright cylinder, `sides` round, `height` tall, centred at `centre`.
static func _cylinder_y(p: TownHouse._Painter, centre: Vector3, r_top: float, r_bottom: float, height: float,
		sides: int, colour: Color) -> void:
	var c := InteriorKit.solid(colour)
	var top := centre + Vector3(0, height * 0.5, 0)
	var bottom := centre - Vector3(0, height * 0.5, 0)
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var n := (d0 + d1).normalized()
		p.kit.quad(InteriorKit.Batch.SOLID, p.cur * (bottom + d0 * r_bottom), p.cur * (bottom + d1 * r_bottom),
			p.cur * (top + d1 * r_top), p.cur * (top + d0 * r_top), (p.cur.basis * n).normalized(), c)
		p.kit.tri(InteriorKit.Batch.SOLID, p.cur * top, p.cur * (top + d1 * r_top), p.cur * (top + d0 * r_top),
			(p.cur.basis * Vector3.UP).normalized(), c)
		p.kit.tri(InteriorKit.Batch.SOLID, p.cur * bottom, p.cur * (bottom + d0 * r_bottom), p.cur * (bottom + d1 * r_bottom),
			(p.cur.basis * Vector3.DOWN).normalized(), c)

## TownHouse's painter, in no light of its own: lit glass unless `dark`.
static func _painter(kit: InteriorKit, variety: float, dark: bool) -> TownHouse._Painter:
	return TownHouse._Painter.new(kit, variety, dark, 0.0, KerzentalPalette.SHUTTER[0])

## The concept's centre-based frame for something `depth` deep at `f` (see TownHouse).
static func _concept(f: Transform3D, depth: float) -> Transform3D:
	return TownHouse._concept(f, depth)

## A deterministic number in 0..1 from a variety and two salts.
static func _noise(a: float, b: float, c: float) -> float:
	return TownHouse._Util.noise(a, b, c)
