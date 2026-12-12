class_name TownLandmarks
extends RefCounted

## Kerzental's landmarks (the Kindl village; Kerzental plan, Task 9;
## docs/design/worlds/kindl.md): the church, with its tower and copper onion
## dome and its double door standing open onto the nave; the inn (salmon, a gold
## star for its sign) and the Rathaus (white, a clock, a balcony, flags and a
## lattice mast), both TownHouse houses with their own dressing on; and the
## barricade of planks, a cart and crates across a way in. Ported from the
## approved concept (docs/concepts/kindl-village/index.html: church, inn,
## rathaus, barricade), its numbers kept, its colours KerzentalPalette's and its
## snow Kindl's own.
##
## Each builder is `(kit, f, variety, opts)` with a twin less the kit,
## `<name>_shapes`, giving its solids as box CollisionShape3Ds for the caller's
## StaticBody3D. A frame `f` stands at the front's foot centre, its y up, its
## front toward -z, the building running back to +z (a barricade's frame is its
## centre, its planks along x). Built from a kit, a frame and a variety alone.
##
## The church is hollow: a nave behind a tower whose ground floor is a porch, its
## door open (the two leaves swung out) and a warm window at the nave's far end,
## so it can be walked into. The inn and the Rathaus are TownHouse houses with
## `open` set: their ground floors are hollow for Task 12 to furnish.
##
## `opts` (each optional): church `dark` (dark windows); inn and Rathaus `dark`
## (passed to the house); barricade `span` (the way's width, 8).

## The nave: width, wall height, length, m. The tower: its square side, its top, and
## how far back its centre is from the nave's centre.
const NAVE := Vector3(11.0, 9.0, 22.0)
const TOWER := 6.0
const TOWER_TOP := 21.0
const TOWER_Z := 13.4
## The church's wall thickness and its stone plinth's height, m; the nave's roof pitch, degrees.
const CHURCH_WALL := 0.4
const PLINTH := 0.7
const TOWER_PLINTH := 1.2
const CHURCH_PITCH := 50.0
## Where the church's front face is, from the nave's centre: the tower's front.
const CHURCH_FRONT := TOWER_Z + TOWER * 0.5
## The doorway's clear width and height; its stone surround's.
const CHURCH_DOOR := Vector2(1.9, 3.2)
const CHURCH_SURROUND := Vector2(2.4, 3.6)
## A door leaf: width, height, thickness; how far it swings (radians, outward).
const LEAF := Vector3(0.95, 3.2, 0.12)
const LEAF_SWING := 1.2
## The porch's ceiling: how high, and its thickness.
const PORCH_CEILING := 4.5
const SLAB := 0.3
## The clocks on the tower: radius, and how high (centre).
const CLOCK := 1.15
const CLOCK_Y := 15.4
const CLOCK_SIDES := 16
## The onion dome's profile (radius, height), scaled DOME_SCALE: the concept's lathe.
const DOME := [Vector2(0.01, 0), Vector2(3.0, 0), Vector2(3.0, 0.5), Vector2(3.35, 1.5), Vector2(3.25, 2.6),
	Vector2(2.55, 3.6), Vector2(1.45, 4.4), Vector2(0.72, 5.0), Vector2(0.55, 5.6), Vector2(0.95, 5.7),
	Vector2(0.95, 6.9), Vector2(0.55, 7.0), Vector2(1.05, 7.4), Vector2(0.95, 8.1), Vector2(0.45, 8.6),
	Vector2(0.14, 9.6), Vector2(0.01, 9.7)]
const DOME_SCALE := 0.85
const DOME_SIDES := 8
## A face of the dome whose normal points more up than this wears snow.
const DOME_SNOW := 0.8

## The inn: its house (width, height to the eaves, depth), m; the Rathaus's.
const INN := Vector3(11.5, 9.2, 10.0)
const RATHAUS := Vector3(10.0, 9.2, 10.5)
## The inn's sign star: its octahedron's radius and how flat it is; where it hangs
## (x, y and z in the concept's frame).
const SIGN_STAR := 0.42
const SIGN_FLAT := 0.35
const SIGN_AT := Vector3(4.6, 3.1, 6.3)
## The Rathaus's balcony: width, its rail's posts; the lattice mast: height and its square.
const BALCONY := 5.0
const MAST := 6.5

## The barricade: its way's width, and the planks' length.
const SPAN := 8.0
const PLANK := Vector3(2.4, 0.22, 0.1)
## The crates stand this far in from the way's edge, so the gap beside them is 1.2 m
## (the avatar's capsule is 0.7 m across).
const CRATE_SHIFT := 0.4

# --- the church ----------------------------------------------------------------

## The church at `f` (its front's foot centre, the front toward -z): a nave of
## white walls on a stone plinth under a steep roof heavy with snow, tall lit
## windows down both sides; a tower at the front with a clock on each face, a
## louvred belfry, a copper onion dome with a gold cross; the double door open.
static func church(kit: InteriorKit, f: Transform3D, variety: float, opts: Dictionary, pause: Callable = Callable()) -> void:
	var p := TownHouse._Painter.new(kit, variety, bool(TownHouse._Util.opt(opts, "dark", false)), 0.0,
		KerzentalPalette.SHUTTER[0])
	var base := _concept(f)
	p.cur = base
	var nw := NAVE.x
	var nh := NAVE.y
	var nl := NAVE.z
	var s := TOWER
	var tz := TOWER_Z
	var t := CHURCH_WALL
	var white := TownHouse._Util.white()
	var stone := KerzentalPalette.STONE
	var doorw := CHURCH_DOOR.x
	# The nave's walls: the back, the two sides, the front's two ends and the lintel.
	p.box(Vector3(nw, nh, t), Vector3(0, 0, -nl * 0.5 + t * 0.5), white)
	for sg in [-1.0, 1.0]:
		p.box(Vector3(t, nh, nl - 2.0 * t), Vector3(sg * (nw * 0.5 - t * 0.5), 0, 0), white)
		var end := nw * 0.5 - s * 0.5
		p.box(Vector3(end, nh, t), Vector3(sg * (s * 0.5 + end * 0.5), 0, nl * 0.5 - t * 0.5), white)
	p.box(Vector3(s - 2.0 * t, nh - 5.0, t), Vector3(0, 5.0, nl * 0.5 - t * 0.5), white)
	p.box(Vector3(nw - 2.0 * t, SLAB, nl - t), Vector3(0, nh - SLAB, t * 0.5), white)
	if pause.is_valid() and not await pause.call():
		return
	# The stone plinth: a skin proud of the outside, round the nave and the tower.
	var skin := 0.05
	p.box(Vector3(skin, PLINTH, nl + 2.0 * skin), Vector3(-nw * 0.5 - skin * 0.5, 0, 0), stone, TownHouse.LEDGE_SNOW)
	p.box(Vector3(skin, PLINTH, nl + 2.0 * skin), Vector3(nw * 0.5 + skin * 0.5, 0, 0), stone, TownHouse.LEDGE_SNOW)
	p.box(Vector3(nw + 2.0 * skin, PLINTH, skin), Vector3(0, 0, -nl * 0.5 - skin * 0.5), stone, TownHouse.LEDGE_SNOW)
	for sg in [-1.0, 1.0]:
		var end := nw * 0.5 + skin - s * 0.5
		p.box(Vector3(end, PLINTH, skin), Vector3(sg * (s * 0.5 + end * 0.5), 0, nl * 0.5 + skin * 0.5), stone,
			TownHouse.LEDGE_SNOW)
	if pause.is_valid() and not await pause.call():
		return
	# The roof: a tiled gable ridge along the nave.
	var tile := SpacePalette.shade(KerzentalPalette.TILE, int(TownHouse._Util.noise(variety, 3, 1.7) * 3.0) % 3)
	TownHouse._roof_z(p, nw, -nl * 0.5, nl * 0.5, nh, deg_to_rad(CHURCH_PITCH), white, tile)
	if pause.is_valid() and not await pause.call():
		return
	# Tall lit windows down both sides, in stone surrounds with a snowy sill.
	for sg in [-1.0, 1.0]:
		p.cur = base * Transform3D(Basis(Vector3.UP, sg * PI * 0.5), Vector3.ZERO)
		for x in [-7.5, -2.5, 2.5, 7.5]:
			p.box(Vector3(1.5, 3.4, 0.08), Vector3(x, 3.0, nw * 0.5 + 0.02), stone)
			p.glass(1.1, 3.0, x, 3.2, nw * 0.5 + 0.07)
			p.box(Vector3(1.8, 0.1, 0.3), Vector3(x, 2.95, nw * 0.5 + 0.13), TownHouse._Util.snow())
	if pause.is_valid() and not await pause.call():
		return
	# The tower's walls: the two sides and the front's two ends and lintel, round a
	# porch open to the nave behind, closed over by a ceiling and the cornice.
	p.cur = base
	var door_hw := doorw * 0.5
	var porch_end := s * 0.5 - t
	for sg in [-1.0, 1.0]:
		p.box(Vector3(t, TOWER_TOP, s), Vector3(sg * (s * 0.5 - t * 0.5), 0, tz), white)
		var wide := porch_end - door_hw
		p.box(Vector3(wide, TOWER_TOP, t), Vector3(sg * (door_hw + wide * 0.5), 0, tz + s * 0.5 - t * 0.5), white)
		p.box(Vector3(skin, TOWER_PLINTH, s + 2.0 * skin), Vector3(sg * (s * 0.5 + skin * 0.5), 0, tz), stone,
			TownHouse.LEDGE_SNOW)
	p.box(Vector3(doorw, TOWER_TOP - CHURCH_DOOR.y, t), Vector3(0, CHURCH_DOOR.y, tz + s * 0.5 - t * 0.5), white)
	p.box(Vector3(s - 2.0 * t, SLAB, s - t), Vector3(0, PORCH_CEILING, tz - t * 0.5), white)
	p.box(Vector3(s + 0.5, 0.45, s + 0.5), Vector3(0, TOWER_TOP, tz), white, TownHouse.LEDGE_SNOW)
	if pause.is_valid() and not await pause.call():
		return
	# The warm window at the nave's far end, seen through the open door.
	p.glass(3.0, 5.0, 0, 2.0, -nl * 0.5 + t + 0.01)
	if pause.is_valid() and not await pause.call():
		return
	# The tower's faces: front and the two sides, a clock, a louvred belfry and
	# its snow ledge; the front also the door's stone surround, the two leaves
	# swung open, and a lit window above.
	for a in [0.0, PI * 0.5, -PI * 0.5]:
		p.cur = base * InteriorKit.at(Vector3(0, 0, tz)) * Transform3D(Basis(Vector3.UP, a), Vector3.ZERO)
		var z := s * 0.5
		p.cylinder_z(Vector3(0, CLOCK_Y, z + 0.05), CLOCK, 0.1, CLOCK_SIDES, white)
		p.torus(InteriorKit.at(Vector3(0, CLOCK_Y, z + 0.08)), CLOCK, 0.09, 4, CLOCK_SIDES, TAU, KerzentalPalette.GOLD)
		p.box(Vector3(0.09, 0.8, 0.04), Vector3(0, CLOCK_Y - 0.4, z + 0.14), KerzentalPalette.DARK)
		p.box(Vector3(0.55, 0.09, 0.04), Vector3(0.27, CLOCK_Y - 0.05, z + 0.14), KerzentalPalette.DARK)
		p.box(Vector3(1.0, 1.9, 0.1), Vector3(0, 17.6, z + 0.02), KerzentalPalette.DARK)
		p.box(Vector3(1.3, 0.12, 0.3), Vector3(0, 17.5, z + 0.12), TownHouse._Util.snow())
		if a == 0.0:
			_church_door(p, z)
		if pause.is_valid() and not await pause.call():
			return
	# The onion dome and its cross.
	p.cur = base
	var foot := Vector3(0, TOWER_TOP + 0.45, tz)
	await _dome(p, foot, pause)
	var gold := KerzentalPalette.GOLD
	p.box(Vector3(0.12, 1.6, 0.12), foot + Vector3(0, 8.2, 0), gold)
	p.box(Vector3(0.8, 0.12, 0.12), foot + Vector3(0, 9.1, 0), gold)

## church's solids: the nave's back and sides, the front either side of the porch,
## the porch's own sides, front and ceiling, and the roof as one box. The doorway
## and the arch into the nave stay open: the church can be walked into.
static func church_shapes(f: Transform3D, _variety: float, _opts: Dictionary) -> Array[CollisionShape3D]:
	var nw := NAVE.x
	var nh := NAVE.y
	var nl := NAVE.z
	var s := TOWER
	var tz := TOWER_Z
	var t := CHURCH_WALL
	var base := _concept(f)
	var out: Array[CollisionShape3D] = []
	out.append(_box(base, Vector3(0, nh * 0.5, -nl * 0.5 + t * 0.5), Vector3(nw, nh, t)))
	var end := nw * 0.5 - s * 0.5
	for sg in [-1.0, 1.0]:
		out.append(_box(base, Vector3(sg * (nw * 0.5 - t * 0.5), nh * 0.5, 0), Vector3(t, nh, nl)))
		out.append(_box(base, Vector3(sg * (s * 0.5 + end * 0.5), nh * 0.5, nl * 0.5 - t * 0.5), Vector3(end, nh, t)))
		out.append(_box(base, Vector3(sg * (s * 0.5 - t * 0.5), TOWER_TOP * 0.5, tz), Vector3(t, TOWER_TOP, s)))
		var wide := s * 0.5 - t - CHURCH_DOOR.x * 0.5
		out.append(_box(base, Vector3(sg * (CHURCH_DOOR.x * 0.5 + wide * 0.5), TOWER_TOP * 0.5, tz + s * 0.5 - t * 0.5),
			Vector3(wide, TOWER_TOP, t)))
	out.append(_box(base, Vector3(0, (CHURCH_DOOR.y + TOWER_TOP) * 0.5, tz + s * 0.5 - t * 0.5),
		Vector3(CHURCH_DOOR.x, TOWER_TOP - CHURCH_DOOR.y, t)))
	out.append(_box(base, Vector3(0, (5.0 + nh) * 0.5, nl * 0.5 - t * 0.5), Vector3(s - 2.0 * t, nh - 5.0, t)))
	out.append(_box(base, Vector3(0, PORCH_CEILING + SLAB * 0.5, tz - t * 0.5), Vector3(s - 2.0 * t, SLAB, s - t)))
	var rise := nw * 0.5 * tan(deg_to_rad(CHURCH_PITCH))
	out.append(_box(base, Vector3(0, nh + rise * 0.25, 0), Vector3(nw, rise * 0.5, nl)))
	return out

## The church door on a tower face of half width `z`: a stone surround round the
## doorway, a lit window over it, the two leaves swung open outward.
static func _church_door(p: TownHouse._Painter, z: float) -> void:
	var stone := KerzentalPalette.STONE
	var jamb := (CHURCH_SURROUND.x - CHURCH_DOOR.x) * 0.5
	for sg in [-1.0, 1.0]:
		p.box(Vector3(jamb, CHURCH_SURROUND.y, 0.1), Vector3(sg * (CHURCH_DOOR.x + jamb) * 0.5, 0, z + 0.02), stone)
	p.box(Vector3(CHURCH_DOOR.x, CHURCH_SURROUND.y - CHURCH_DOOR.y, 0.1), Vector3(0, CHURCH_DOOR.y, z + 0.02), stone)
	p.glass(1.0, 1.4, 0, 6.5, z + 0.06)
	for sg in [-1.0, 1.0]:
		var leaf := Transform3D(Basis(Vector3.UP, sg * LEAF_SWING), Vector3(sg * 0.95, 0, z + 0.1)) \
			* InteriorKit.at(Vector3(-sg * LEAF.x * 0.5, 1.65, 0))
		p.solid_box(leaf, LEAF, KerzentalPalette.WOOD)

## The concept's lathe: the dome's profile turned DOME_SIDES round from `foot`, a
## face whose normal points more up than DOME_SNOW in snow, the rest copper.
static func _dome(p: TownHouse._Painter, foot: Vector3, pause: Callable = Callable()) -> void:
	var copper := InteriorKit.solid(KerzentalPalette.COPPER)
	var snow := InteriorKit.solid(TownHouse._Util.snow())
	for k in DOME.size() - 1:
		var a: Vector2 = (DOME[k] as Vector2) * DOME_SCALE
		var b: Vector2 = (DOME[k + 1] as Vector2) * DOME_SCALE
		var flat := Vector2(b.y - a.y, -(b.x - a.x)).normalized()
		for i in DOME_SIDES:
			var t0 := TAU * i / DOME_SIDES
			var t1 := TAU * (i + 1) / DOME_SIDES
			var tm := (t0 + t1) * 0.5
			var n := Vector3(flat.x * cos(tm), flat.y, flat.x * sin(tm)).normalized()
			var colour := snow if (p.cur.basis * n).normalized().y > DOME_SNOW else copper
			var pa0 := foot + Vector3(a.x * cos(t0), a.y, a.x * sin(t0))
			var pa1 := foot + Vector3(a.x * cos(t1), a.y, a.x * sin(t1))
			var pb0 := foot + Vector3(b.x * cos(t0), b.y, b.x * sin(t0))
			var pb1 := foot + Vector3(b.x * cos(t1), b.y, b.x * sin(t1))
			var nn := (p.cur.basis * n).normalized()
			if a.x < 0.02:
				p.kit.tri(InteriorKit.Batch.SOLID, p.cur * pa0, p.cur * pb1, p.cur * pb0, nn, colour)
			elif b.x < 0.02:
				p.kit.tri(InteriorKit.Batch.SOLID, p.cur * pa0, p.cur * pa1, p.cur * pb0, nn, colour)
			else:
				p.kit.quad(InteriorKit.Batch.SOLID, p.cur * pa0, p.cur * pa1, p.cur * pb1, p.cur * pb0, nn, colour)
		if pause.is_valid() and not await pause.call():
			return

# --- the inn -------------------------------------------------------------------

## The inn at `f`: a salmon timbered three-storey house, eaves to the street,
## `open` onto a lit inside (the villagers' refuge), shuttered; its sign a gold
## star hung on an iron arm by the door. Its strand of bulbs over the ground
## floor is `inn_bulbs`.
static func inn(kit: InteriorKit, f: Transform3D, variety: float, opts: Dictionary, pause: Callable = Callable()) -> void:
	await TownHouse.house(kit, f, INN, variety, _inn_opts(opts), pause)
	var p := TownHouse._Painter.new(kit, variety, false, 0.0, KerzentalPalette.SHUTTER[0])
	p.cur = _concept(f, INN.z)
	var iron := KerzentalPalette.DARK
	p.box(Vector3(0.1, 0.1, 1.5), Vector3(SIGN_AT.x, 3.9, 5.75), iron)
	p.box(Vector3(0.06, 0.5, 0.06), Vector3(SIGN_AT.x, 3.45, SIGN_AT.z), iron)
	_sign_star(p, SIGN_AT)

## inn's solids (as TownHouse's open house).
static func inn_shapes(f: Transform3D, variety: float, opts: Dictionary) -> Array[CollisionShape3D]:
	return TownHouse.house_shapes(f, INN, variety, _inn_opts(opts))

## The inn's string of bulbs along the front at the first floor: 17, 11 m wide.
static func inn_bulbs(f: Transform3D) -> PackedVector3Array:
	var base := _concept(f, INN.z)
	var out := PackedVector3Array()
	for i in 17:
		out.append(base * Vector3(-5.5 + 11.0 * i / 16.0, 3.25, 5.25))
	return out

static func _inn_opts(opts: Dictionary) -> Dictionary:
	var o := {&"storeys": 3, &"timber": true, &"eaves": true, &"shop": false, &"shutters": true, &"open": true,
		&"plaster": KerzentalPalette.PLASTER[2]}
	o.merge(opts, true)
	return o

## A flattened octahedron, lit gold, in `p`'s frame (the sign).
static func _sign_star(p: TownHouse._Painter, at: Vector3) -> void:
	var r := SIGN_STAR
	var colour := InteriorKit.lit(KerzentalPalette.BULBS[1], TownHouse.STAR_ENERGY)
	var depth := r * SIGN_FLAT
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				p.kit.tri(InteriorKit.Batch.GLOW, p.cur * (at + Vector3(sx * r, 0, 0)), p.cur * (at + Vector3(0, sy * r, 0)),
					p.cur * (at + Vector3(0, 0, sz * depth)), (p.cur.basis * Vector3(sx, sy, sz / SIGN_FLAT)).normalized(), colour)

# --- the Rathaus ---------------------------------------------------------------

## The Rathaus at `f`: a white three-storey town hall, open onto a lit inside,
## with a clock in its gable, a stone balcony with a rail and two flag poles
## (blue and white), and the lattice mast on its ridge the distress call comes
## from. Returns the mast top's position in the space `f` is in, for the
## beacon's light.
static func rathaus(kit: InteriorKit, f: Transform3D, variety: float, opts: Dictionary, pause: Callable = Callable()) -> Vector3:
	await TownHouse.house(kit, f, RATHAUS, variety, _rathaus_opts(opts), pause)
	if pause.is_valid() and not await pause.call():
		return Vector3.ZERO
	var w := RATHAUS.x
	var d := RATHAUS.z
	var top := RATHAUS.y
	var base := _concept(f, d)
	var p := TownHouse._Painter.new(kit, variety, false, 0.0, KerzentalPalette.SHUTTER[0])
	p.cur = base
	var white := TownHouse._Util.white()
	var iron := KerzentalPalette.DARK
	var rise := w * 0.5 * tan(deg_to_rad(TownHouse.PITCH))
	var cy := top + 1.9
	p.cylinder_z(Vector3(0, cy, d * 0.5 + 0.08), 0.85, 0.12, 16, white)
	p.torus(InteriorKit.at(Vector3(0, cy, d * 0.5 + 0.12)), 0.85, 0.08, 4, 16, TAU, KerzentalPalette.GOLD)
	p.box(Vector3(0.07, 0.6, 0.04), Vector3(0, cy - 0.3, d * 0.5 + 0.16), iron)
	p.box(Vector3(0.45, 0.07, 0.04), Vector3(0.2, cy - 0.04, d * 0.5 + 0.16), iron)
	p.box(Vector3(BALCONY, 0.15, 1.1), Vector3(0, 3.4, d * 0.5 + 0.55), KerzentalPalette.STONE, TownHouse.LEDGE_SNOW)
	for i in 11:
		p.box(Vector3(0.06, 0.8, 0.06), Vector3(-2.4 + i * 0.48, 3.55, d * 0.5 + 1.05), iron)
	p.box(Vector3(BALCONY, 0.07, 0.07), Vector3(0, 4.35, d * 0.5 + 1.05), iron)
	for sg in [-1.0, 1.0]:
		p.box(Vector3(0.07, 2.4, 0.07), Vector3(sg * 2.6, 3.55, d * 0.5 + 1.0), iron)
		p.box(Vector3(0.8, 0.5, 0.03), Vector3(sg * 2.6 + 0.42, 5.4, d * 0.5 + 1.0),
			KerzentalPalette.BULBS[3] if sg < 0.0 else white)
	var my := top + rise - 0.2
	for x in [-0.25, 0.25]:
		for z in [-0.25, 0.25]:
			p.box(Vector3(0.06, MAST, 0.06), Vector3(x, my, -d * 0.25 + z), iron)
	for k in 6:
		p.box(Vector3(0.56, 0.05, 0.56), Vector3(0, my + 0.6 + k * 1.05, -d * 0.25), iron)
	return base * Vector3(0, my + MAST + 0.25, -d * 0.25)

## rathaus's solids: its house's, and the balcony's slab.
static func rathaus_shapes(f: Transform3D, variety: float, opts: Dictionary) -> Array[CollisionShape3D]:
	var out := TownHouse.house_shapes(f, RATHAUS, variety, _rathaus_opts(opts))
	out.append(_box(_concept(f, RATHAUS.z), Vector3(0, 3.475, RATHAUS.z * 0.5 + 0.55), Vector3(BALCONY, 0.15, 1.1)))
	return out

static func _rathaus_opts(opts: Dictionary) -> Dictionary:
	var o := {&"storeys": 3, &"timber": false, &"eaves": false, &"shop": false, &"shutters": true, &"open": true,
		&"plaster": KerzentalPalette.PLASTER[4]}
	o.merge(opts, true)
	return o

# --- the barricade ---------------------------------------------------------------

## A barricade across a way in at `f` (its centre, the planks along x): crossed
## planks, a cart on iron-dark wheels and crates, leaving a gap you can squeeze
## through. `opts` `span` is the way's width.
static func barricade(kit: InteriorKit, f: Transform3D, variety: float, opts: Dictionary) -> void:
	var span := float(TownHouse._Util.opt(opts, "span", SPAN))
	var p := TownHouse._Painter.new(kit, variety, false, 0.0, KerzentalPalette.SHUTTER[0])
	p.cur = f
	var half := span * 0.5 - 0.9
	var wood := KerzentalPalette.WOOD
	for k in 4:
		var x := -span * 0.5 + 0.3 + k * (half * 2.0 / 4.0)
		var lean := 0.55 + TownHouse._Util.noise(variety, k, 6.1) * 0.3
		p.solid_box(Transform3D(Basis(Vector3.BACK, lean), Vector3(x, 1.0, 0)), PLANK, wood)
		lean = -0.55 - TownHouse._Util.noise(variety, k, 6.2) * 0.3
		p.solid_box(Transform3D(Basis(Vector3.BACK, lean), Vector3(x + 0.2, 1.0, 0.12)), PLANK, wood)
	p.box(Vector3(2.2, 1.0, 1.3), Vector3(-span * 0.5 + 1.8, 0.35, -0.9), wood)
	p.box(Vector3(0.15, 0.7, 0.7), Vector3(-span * 0.5 + 0.9, 0, -1.5), KerzentalPalette.DARK)
	p.box(Vector3(0.15, 0.7, 0.7), Vector3(-span * 0.5 + 2.7, 0, -1.5), KerzentalPalette.DARK)
	p.box(Vector3(0.8, 0.8, 0.8), Vector3(half - CRATE_SHIFT - 0.8, 0, 0.6), wood)
	p.box(Vector3(0.6, 0.6, 0.6), Vector3(half - CRATE_SHIFT - 0.2, 0.8, 0.4), wood)

## barricade's solids: the planks and cart's side as one box (the concept's rect),
## the crates' as another. The gap between stays open.
static func barricade_shapes(f: Transform3D, _variety: float, opts: Dictionary) -> Array[CollisionShape3D]:
	var span := float(TownHouse._Util.opt(opts, "span", SPAN))
	var half := span * 0.5 - 0.9
	var out: Array[CollisionShape3D] = []
	# The planks' reach: the first one's left end to the last one's right end
	# (the concept's -4.6 to 2.1 on an 8 m way); the cart's side lies inside it.
	var from := -span * 0.5 + 0.3 - 0.9
	var to := -span * 0.5 + 0.3 + 1.5 * half + 1.15
	out.append(_box(f, Vector3((from + to) * 0.5, 0.9, 0), Vector3(to - from, 1.8, 1.6)))
	out.append(_box(f, Vector3(half - CRATE_SHIFT - 0.55, 0.7, 0.5), Vector3(1.3, 1.4, 0.9)))
	return out

# --- helpers ---------------------------------------------------------------------

## The concept's frame for the church at `f` (its front's foot centre).
static func _concept(f: Transform3D, depth: float = CHURCH_FRONT * 2.0) -> Transform3D:
	return TownHouse._concept(f, depth)

## A box solid at `at` in `base`, `size` big.
static func _box(base: Transform3D, at: Vector3, size: Vector3) -> CollisionShape3D:
	return TownHouse._shape(base * InteriorKit.at(at), size)
