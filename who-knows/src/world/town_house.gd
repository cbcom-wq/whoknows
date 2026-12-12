class_name TownHouse
extends RefCounted

## Kerzental's houses and gate towers (the Kindl village; Kerzental plan, Task 8;
## docs/design/worlds/kindl.md): a Bavarian town house of plastered walls on a
## stone plinth, a steep tiled roof heavy with snow, a chimney, white-framed
## windows with snowy sills and shutters, a wreathed door on a step, half-timbering
## and a jettied upper floor on some, a shop front on others; and the gate tower
## that closes each fork of the street. Ported from the approved concept
## (docs/concepts/kindl-village/index.html: winStar, win, claws, door, house and
## gateTower), its numbers kept, its colours KerzentalPalette's and its snow
## Kindl's own (SpacePalette's snow world, `ground_low`).
##
## Built from a kit, a frame and a variety alone (as BrickShell): never the grid
## or the place. A frame `f` stands at the front's foot centre, its y up, its
## front (the door's side, the street) toward -z; the house runs back to +z by
## its depth. A gate tower's frame is the same: the foot centre of its front
## face, its passage running along +z for TOWER.
##
## Lit glass is InteriorKit.Batch.GLOW, painted with InteriorKit.lit (no shader
## of its own); dark glass is DEAD_GLASS in SOLID. A `dark` house has nothing in
## GLOW at all. The Christmas bulbs (roofline strings, candle arches, the arch of
## bulbs over a door) are not here: they are the village's dressing, built as
## instanced spheres apart from the shells.
##
## Each builder has a twin less the kit, `<name>_shapes`, giving its solids as
## box CollisionShape3Ds for the caller's StaticBody3D: a house's four walls
## (WALL thick; the front split round an `open` doorway) and its roof; a gate
## tower's two piers, the tower over the passage and its cornice. The passage
## stays open: it is the village gate.
##
## `opts` for a house (each optional): `storeys` int (2), `timber` bool,
## `shop` bool, `plaster` Color (KerzentalPalette.plaster(variety)), `open`
## bool (the door ajar, the doorway open onto a lit inside), `dark` bool (dark
## glass), `boarded` float (the share of a dark house's big windows boarded),
## `door_marks` StringName (&"", &"claws", &"planks"); `hollow` bool (an open house's upper
## storeys hollow too, walls round empty floors a room model lines: the Gasthof); `sink` metres (an open house's plinth runs this far below its foot, for a house stood on the highest of sloping ground: the Gasthof, the Badehaus); `back_door`
## float (an open house's back wall has a doorway at this x in the room's frame: the
## Badehaus's, onto its deck; NAN, the default, none); and, from the concept,
## `eaves` bool (the ridge along the street, a dormer in front) and `shutters`
## bool (else by variety). A gate tower takes `dark`.

## A storey's height in the concept: the ground floor's and each upper one's, m.
## A house's own `size.y` (to the eaves) scales them.
const GROUND := 3.4
const UPPER := 2.9
## The stone plinth: this high, standing 0.05 proud all round.
const PLINTH := 0.6
## A timbered house's upper floors jut out over the street this far each.
const JETTY := 0.22
## Roof pitch, degrees: a gabled house's, and an eaves-on house's.
const PITCH := 55.0
const EAVES_PITCH := 47.0
## How far a roof overhangs the walls, and its tiles' thickness, m.
const OVERHANG := 0.55
const ROOF_THICK := 0.32
## The snow along the ridge: width and height, m.
const RIDGE := Vector2(0.45, 0.3)
## A front is split into bays about BAY wide (at least two).
const BAY := 1.7
## A wall's thickness in the solids, and in the walls of an open house.
const WALL := 0.3
## A window's glass: width and height; a small one's (gables, the tower).
const WINDOW := Vector2(0.85, 1.15)
const SMALL_WINDOW := Vector2(0.62, 0.78)
## A ground-floor window's glass starts this high; an upper one's this far over its floor.
const SILL := 1.05
const UPPER_SILL := 0.8
## The doorway: width and height of the opening; its stone surround's outside.
const DOOR := Vector2(1.15, 2.3)
const DOOR_SURROUND := Vector2(1.5, 2.5)
## The door's step: width, height and depth.
const STEP := Vector3(1.7, 0.2, 0.7)
## A face whose normal points more up than this wears snow: a roof's, and a ledge's.
const ROOF_SNOW := 0.45
const LEDGE_SNOW := 0.5
## How bright a lit window glows, and a paper star in one (InteriorKit.lit).
const WINDOW_ENERGY := 1.5
const STAR_ENERGY := 1.5
## The paper star's size (an octahedron's radius).
const STAR := 0.17
## The ajar door leaf's swing, radians (outward, onto the street).
const AJAR := 1.1
## The gate tower: its square side, the passage's width, where the arch springs,
## the arch's band over it, and the tower's top under its cornice, m.
const TOWER := 6.6
const TOWER_OPENING := 3.4
const TOWER_SPRING := 3.0
const TOWER_ARCH := 2.4
const TOWER_TOP := 16.0
## The arch's curve in segments; the clock's and its rim's sides.
const ARCH_SEGMENTS := 10
const CLOCK_SIDES := 16

# --- a house -------------------------------------------------------------------

## A house of `size` (width, wall height to the eaves, depth) at `f`. See the
## header for `opts`. `pause`, when valid, is a coroutine returning bool that is
## awaited between the house's parts (a frame's budget may end there); false means
## the build is abandoned. Called without `await` and with no pause it runs whole.
static func house(kit: InteriorKit, f: Transform3D, size: Vector3, variety: float, opts: Dictionary, pause: Callable = Callable()) -> void:
	var pl := _Plan.new(size, variety, opts)
	var p := _Painter.new(kit, variety, pl.dark, pl.boarded, pl.shutter)
	var base := _concept(f, pl.d)
	p.cur = base
	var w := pl.w
	var d := pl.d
	var g := pl.ground
	var u := pl.upper
	var jet := pl.jet
	if pl.open:
		_hollow_ground(p, pl)
	else:
		p.box(Vector3(w + 0.1, PLINTH, d + 0.1), Vector3.ZERO, KerzentalPalette.STONE, LEDGE_SNOW)
		p.box(Vector3(w, g, d), Vector3.ZERO, pl.plaster)
	for fl in range(1, pl.storeys):
		if pl.open and pl.hollow:
			_hollow_upper(p, pl, fl)
		else:
			p.box(Vector3(w, u, d + jet * fl), Vector3(0, g + u * (fl - 1), jet * fl * 0.5), pl.plaster)
	# The ground floor: a door, windows or a shop front.
	for i in pl.bays:
		var x := -w * 0.5 + pl.bay * (i + 0.5)
		if i == pl.door_bay:
			_door(p, pl, x, d * 0.5)
		elif pl.shop:
			_shop_window(p, x, d * 0.5, pl.bay)
		else:
			p.window(x, SILL, d * 0.5, pl.shutters, false)
		if pause.is_valid() and not await pause.call():
			return
	if pl.shop:
		_shop_sign(p, pl)
	if pause.is_valid() and not await pause.call():
		return
	# Upper floors, half-timbered on some houses and jettied out over the street.
	for fl in range(1, pl.storeys):
		var y := g + u * (fl - 1)
		var zf := d * 0.5 + jet * fl
		var braced := pl.timber and pl.bays >= 3
		for i in pl.bays:
			if braced and (i == 0 or i == pl.bays - 1):
				continue
			var wx := -w * 0.5 + pl.bay * (i + 0.5)
			p.window(wx, y + UPPER_SILL, zf, pl.shutters and not pl.timber, false)
			if _Util.noise(variety, fl * 17 + i, 2.2) < 0.3:
				p.star(wx, y + 1.38, zf, _Util.noise(variety, fl + i, 2.3))
		if pause.is_valid() and not await pause.call():
			return
		if pl.timber:
			_timbers(p, pl, y, zf + 0.05, braced)
		elif fl == 1:
			p.box(Vector3(w + 0.04, 0.16, d + 0.04), Vector3(0, y - 0.08, 0), _Util.white())
		if pause.is_valid() and not await pause.call():
			return
	# Windows on the end walls, seen at corners and across the square.
	var ns := maxi(1, int(floor((d - 1.6) / 2.4)))
	for sg in [-1.0, 1.0]:
		p.cur = base * Transform3D(Basis(Vector3.UP, sg * PI * 0.5), Vector3.ZERO)
		for fl in pl.storeys:
			for i in ns:
				var x := -d * 0.5 + (d / ns) * (i + 0.5)
				var y := SILL if fl == 0 else g + u * (fl - 1) + UPPER_SILL
				p.window(x, y, w * 0.5, pl.shutters and _Util.noise(variety, fl * 13 + i + (7 if sg > 0 else 0), 4.4) < 0.6, false)
			if pause.is_valid() and not await pause.call():
				return
	p.cur = base
	if pause.is_valid() and not await pause.call():
		return
	if pl.eaves:
		_eaves_roof(p, pl)
	else:
		_gabled_roof(p, pl)

## house's solids: its four walls, WALL thick, the front split round the doorway
## when `open` (else whole, the shut door in it), and its roof as one box.
static func house_shapes(f: Transform3D, size: Vector3, variety: float, opts: Dictionary) -> Array[CollisionShape3D]:
	var pl := _Plan.new(size, variety, opts)
	var base := _concept(f, pl.d)
	var w := pl.w
	var d := pl.d
	var top := pl.top
	var out: Array[CollisionShape3D] = []
	if pl.open and pl.has_back_door:
		var b0 := pl.back_cx - DOOR.x * 0.5
		var b1 := pl.back_cx + DOOR.x * 0.5
		var zb := -d * 0.5 + WALL * 0.5
		out.append(_shape(base * InteriorKit.at(Vector3((-w * 0.5 + b0) * 0.5, top * 0.5, zb)), Vector3(b0 + w * 0.5, top, WALL)))
		out.append(_shape(base * InteriorKit.at(Vector3((b1 + w * 0.5) * 0.5, top * 0.5, zb)), Vector3(w * 0.5 - b1, top, WALL)))
		out.append(_shape(base * InteriorKit.at(Vector3(pl.back_cx, (DOOR.y + top) * 0.5, zb)), Vector3(DOOR.x, top - DOOR.y, WALL)))
	else:
		out.append(_shape(base * InteriorKit.at(Vector3(0, top * 0.5, -d * 0.5 + WALL * 0.5)), Vector3(w, top, WALL)))
	for sg in [-1.0, 1.0]:
		out.append(_shape(base * InteriorKit.at(Vector3(sg * (w * 0.5 - WALL * 0.5), top * 0.5, 0)),
			Vector3(WALL, top, d - 2.0 * WALL)))
	var zf := d * 0.5 - WALL * 0.5
	if pl.open:
		var x0 := pl.door_cx - DOOR.x * 0.5
		var x1 := pl.door_cx + DOOR.x * 0.5
		out.append(_shape(base * InteriorKit.at(Vector3((-w * 0.5 + x0) * 0.5, top * 0.5, zf)), Vector3(x0 + w * 0.5, top, WALL)))
		out.append(_shape(base * InteriorKit.at(Vector3((x1 + w * 0.5) * 0.5, top * 0.5, zf)), Vector3(w * 0.5 - x1, top, WALL)))
		out.append(_shape(base * InteriorKit.at(Vector3(pl.door_cx, (DOOR.y + top) * 0.5, zf)), Vector3(DOOR.x, top - DOOR.y, WALL)))
	else:
		out.append(_shape(base * InteriorKit.at(Vector3(0, top * 0.5, zf)), Vector3(w, top, WALL)))
	out.append(_shape(base * InteriorKit.at(Vector3(0, top + pl.rf * 0.25, 0)), Vector3(w, pl.rf * 0.5, d)))
	return out

## Where a house of `size` and `variety` has its door: the doorway's centre on x
## in the house's frame (its width is DOOR.x, from the ground to DOOR.y).
static func door_x(size: Vector3, variety: float) -> float:
	return -_Plan.new(size, variety, {}).door_cx

# --- a gate tower --------------------------------------------------------------

## A gate tower at `f` (see the header): stone piers either side of an arched
## passage TOWER_OPENING wide, a cream tower over it to TOWER_TOP with a clock
## front and back, a cornice, a tiled pyramid roof heavy with snow, a lantern and
## a gold ball. `opts`: `dark` (its windows dark).
static func gate_tower(kit: InteriorKit, f: Transform3D, variety: float, opts: Dictionary, pause: Callable = Callable()) -> void:
	var p := _Painter.new(kit, variety, bool(_Util.opt(opts, "dark", false)), 0.0, KerzentalPalette.SHUTTER[0])
	var s := TOWER
	var op := TOWER_OPENING
	var pw := (s - op) * 0.5
	var spring := TOWER_SPRING
	var top := TOWER_TOP
	var tile := SpacePalette.shade(KerzentalPalette.TILE, int(_Util.noise(variety, 3, 1.7) * 3.0) % 3)
	var base := _concept(f, s)
	p.cur = base
	for sg in [-1.0, 1.0]:
		p.box(Vector3(pw, spring + TOWER_ARCH, s), Vector3(sg * (op * 0.5 + pw * 0.5), 0, 0), KerzentalPalette.STONE)
	_arch(p, s, op * 0.5, spring, TOWER_ARCH)
	p.box(Vector3(s, top - spring - TOWER_ARCH, s), Vector3(0, spring + TOWER_ARCH, 0), KerzentalPalette.PLASTER[1])
	for sg in [-1.0, 1.0]:
		p.torus(InteriorKit.at(Vector3(0, spring, sg * (s * 0.5 + 0.04))), op * 0.5 + 0.14, 0.16, 4, 12, PI,
			KerzentalPalette.PLASTER[0])
	if pause.is_valid() and not await pause.call():
		return
	p.box(Vector3(s + 0.5, 0.45, s + 0.5), Vector3(0, top, 0), _Util.white(), LEDGE_SNOW)
	p.pyramid(Vector3(0, top + 0.45, 0), (s + 0.7) * 0.5, 7.0, tile, ROOF_SNOW)
	p.box(Vector3(1.1, 1.3, 1.1), Vector3(0, top + 6.2, 0), _Util.white())
	p.pyramid(Vector3(0, top + 7.5, 0), 0.95 / sqrt(2.0), 1.8, tile, ROOF_SNOW)
	p.ball(Vector3(0, top + 9.5, 0), 0.22, KerzentalPalette.GOLD)
	p.box(Vector3(0.07, 1.0, 0.07), Vector3(0, top + 9.4, 0), KerzentalPalette.GOLD)
	for i in 4:
		p.cur = base * Transform3D(Basis(Vector3.UP, i * PI * 0.5), Vector3.ZERO)
		var z := s * 0.5
		if i % 2 == 0:
			# The clock, on the faces you pass under.
			p.cylinder_z(Vector3(0, 12, z + 0.05), 1.2, 0.1, CLOCK_SIDES, _Util.white())
			p.torus(InteriorKit.at(Vector3(0, 12, z + 0.08)), 1.2, 0.09, 4, CLOCK_SIDES, TAU, KerzentalPalette.GOLD)
			p.box(Vector3(0.09, 0.85, 0.04), Vector3(0, 12, z + 0.14), KerzentalPalette.DARK)
			p.box(Vector3(0.6, 0.09, 0.04), Vector3(0.3, 11.95, z + 0.14), KerzentalPalette.DARK)
			p.box(Vector3(1.3, 0.5, 0.2), Vector3(0, 13.4, z + 0.1), KerzentalPalette.PLASTER[0], LEDGE_SNOW)
		for x in [-1.5, 1.5]:
			p.window(x, 7.6, z, false, true)
		p.window(0, top + 6.45, 0.55, false, true)
		if pause.is_valid() and not await pause.call():
			return
	p.cur = base

## gate_tower's solids: two piers, the tower over the passage from the arch's
## crown up, and the cornice. The passage itself stays open.
static func gate_tower_shapes(f: Transform3D, _variety: float, _opts: Dictionary) -> Array[CollisionShape3D]:
	var s := TOWER
	var op := TOWER_OPENING
	var pw := (s - op) * 0.5
	var crown := TOWER_SPRING + op * 0.5
	var base := _concept(f, s)
	var out: Array[CollisionShape3D] = []
	for sg in [-1.0, 1.0]:
		out.append(_shape(base * InteriorKit.at(Vector3(sg * (op * 0.5 + pw * 0.5), TOWER_TOP * 0.5, 0)), Vector3(pw, TOWER_TOP, s)))
	out.append(_shape(base * InteriorKit.at(Vector3(0, (crown + TOWER_TOP) * 0.5, 0)), Vector3(op, TOWER_TOP - crown, s)))
	out.append(_shape(base * InteriorKit.at(Vector3(0, TOWER_TOP + 0.225, 0)), Vector3(s + 0.5, 0.45, s + 0.5)))
	return out

# --- the house's parts (in the concept's frame: the house's centre, front +z) ---

## An open house's ground floor: walls WALL thick round an empty inside (Task 12
## puts a room in it), the doorway open, a plinth along the outside, and a warm
## light on the inside of the back wall facing the door.
static func _hollow_ground(p: _Painter, pl: _Plan) -> void:
	var w := pl.w
	var d := pl.d
	var g := pl.ground
	var x0 := pl.door_cx - DOOR.x * 0.5
	var x1 := pl.door_cx + DOOR.x * 0.5
	var stone := KerzentalPalette.STONE
	var deep := WALL + 0.05
	var zpb := -d * 0.5 + (WALL - 0.05) * 0.5
	if pl.has_back_door:
		var b0 := pl.back_cx - DOOR.x * 0.5 - 0.05
		var b1 := pl.back_cx + DOOR.x * 0.5 + 0.05
		p.box(Vector3(b0 + w * 0.5 + 0.05, PLINTH + pl.sink, deep), Vector3((b0 - w * 0.5 - 0.05) * 0.5, -pl.sink, zpb), stone, LEDGE_SNOW)
		p.box(Vector3(w * 0.5 + 0.05 - b1, PLINTH + pl.sink, deep), Vector3((b1 + w * 0.5 + 0.05) * 0.5, -pl.sink, zpb), stone, LEDGE_SNOW)
	else:
		p.box(Vector3(w + 0.1, PLINTH + pl.sink, deep), Vector3(0, -pl.sink, zpb), stone, LEDGE_SNOW)
	for sg in [-1.0, 1.0]:
		p.box(Vector3(deep, PLINTH + pl.sink, d - 2.0 * WALL), Vector3(sg * (w * 0.5 - (WALL - 0.05) * 0.5), -pl.sink, 0), stone, LEDGE_SNOW)
	var zp := d * 0.5 - (WALL - 0.05) * 0.5
	p.box(Vector3(x0 + w * 0.5 + 0.05, PLINTH + pl.sink, deep), Vector3((x0 - w * 0.5 - 0.05) * 0.5, -pl.sink, zp), stone, LEDGE_SNOW)
	p.box(Vector3(w * 0.5 + 0.05 - x1, PLINTH + pl.sink, deep), Vector3((x1 + w * 0.5 + 0.05) * 0.5, -pl.sink, zp), stone, LEDGE_SNOW)
	if pl.has_back_door:
		var b0 := pl.back_cx - DOOR.x * 0.5
		var b1 := pl.back_cx + DOOR.x * 0.5
		var zb := -d * 0.5 + WALL * 0.5
		p.box(Vector3(b0 + w * 0.5, g, WALL), Vector3((b0 - w * 0.5) * 0.5, 0, zb), pl.plaster)
		p.box(Vector3(w * 0.5 - b1, g, WALL), Vector3((b1 + w * 0.5) * 0.5, 0, zb), pl.plaster)
		p.box(Vector3(DOOR.x, g - DOOR.y, WALL), Vector3(pl.back_cx, DOOR.y, zb), pl.plaster)
	else:
		p.box(Vector3(w, g, WALL), Vector3(0, 0, -d * 0.5 + WALL * 0.5), pl.plaster)
	for sg in [-1.0, 1.0]:
		p.box(Vector3(WALL, g, d - 2.0 * WALL), Vector3(sg * (w * 0.5 - WALL * 0.5), 0, 0), pl.plaster)
	var zf := d * 0.5 - WALL * 0.5
	p.box(Vector3(x0 + w * 0.5, g, WALL), Vector3((x0 - w * 0.5) * 0.5, 0, zf), pl.plaster)
	p.box(Vector3(w * 0.5 - x1, g, WALL), Vector3((x1 + w * 0.5) * 0.5, 0, zf), pl.plaster)
	p.box(Vector3(DOOR.x, g - DOOR.y, WALL), Vector3(pl.door_cx, DOOR.y, zf), pl.plaster)
	if not pl.has_back_door:
		p.glass(1.6, 2.25, pl.door_cx, 0.05, -d * 0.5 + WALL - 0.005)

## An upper storey of a `hollow` house: the four walls round an empty floor (the front jetted out as
## the solid storey's is), `fl` storeys up.
static func _hollow_upper(p: _Painter, pl: _Plan, fl: int) -> void:
	var w := pl.w
	var d := pl.d
	var y := pl.ground + pl.upper * (fl - 1)
	var zf := d * 0.5 + pl.jet * fl
	p.box(Vector3(w, pl.upper, WALL), Vector3(0, y, -d * 0.5 + WALL * 0.5), pl.plaster)
	p.box(Vector3(w, pl.upper, WALL), Vector3(0, y, zf - WALL * 0.5), pl.plaster)
	for sg in [-1.0, 1.0]:
		p.box(Vector3(WALL, pl.upper, d + pl.jet * fl - 2.0 * WALL), Vector3(sg * (w * 0.5 - WALL * 0.5), y, (zf - d * 0.5) * 0.5), pl.plaster)

## The concept's door(): a stone surround, the leaf shut (claw marks or crossed
## planks on it, by `door_marks`) or ajar outward, a wreath with a red bow, and a
## step with snow on it.
static func _door(p: _Painter, pl: _Plan, x: float, z: float) -> void:
	var stone := KerzentalPalette.STONE
	var wood := KerzentalPalette.WOOD
	var jamb := (DOOR_SURROUND.x - DOOR.x) * 0.5
	for sg in [-1.0, 1.0]:
		p.box(Vector3(jamb, DOOR_SURROUND.y, 0.1), Vector3(x + sg * (DOOR.x + jamb) * 0.5, 0, z + 0.02), stone)
	p.box(Vector3(DOOR.x, DOOR_SURROUND.y - DOOR.y, 0.1), Vector3(x, DOOR.y, z + 0.02), stone)
	var wreath: Transform3D
	if pl.open:
		var leaf := Transform3D(Basis.IDENTITY, Vector3(x - 0.575, 0, z + 0.1)) \
			* Transform3D(Basis(Vector3.UP, -AJAR), Vector3.ZERO)
		p.solid_box(leaf * InteriorKit.at(Vector3(0.575, 1.175, 0)), Vector3(1.15, 2.25, 0.1), wood)
		if pl.marks == &"claws":
			var keep := p.cur
			p.cur = keep * leaf
			_claws(p, 0.575, 1.2, 0.07)
			p.cur = keep
		wreath = leaf * InteriorKit.at(Vector3(0.575, 1.75, 0.13))
	else:
		p.box(Vector3(1.15, 2.25, 0.14), Vector3(x, 0.05, z + 0.05), wood)
		if pl.marks == &"claws":
			_claws(p, x + 0.1, 1.2, z + 0.14)
		elif pl.marks == &"planks":
			for a in [0.7, -0.7]:
				p.solid_box(Transform3D(Basis(Vector3.BACK, a), Vector3(x, 1.2, z + 0.2)), Vector3(1.5, 0.2, 0.06), wood)
		wreath = InteriorKit.at(Vector3(x, 1.75, z + 0.2))
	p.torus(wreath, 0.28, 0.08, 5, 10, TAU, KerzentalPalette.GARLAND)
	p.solid_box(wreath * InteriorKit.at(Vector3(0, 0.28, 0.04)), Vector3(0.2, 0.16, 0.06), KerzentalPalette.SHUTTER[1])
	p.box(STEP, Vector3(x, 0, z + STEP.z * 0.5), stone, LEDGE_SNOW)

## The concept's claws(): three slashes, dark, across a door.
static func _claws(p: _Painter, x: float, y: float, z: float) -> void:
	for i in [-1, 0, 1]:
		p.solid_box(Transform3D(Basis(Vector3.BACK, 0.45), Vector3(x + i * 0.17, y + i * 0.05, z)), Vector3(0.05, 0.75, 0.03),
			KerzentalPalette.DARK)

## The concept's shopWin(): a big pane in a wooden frame, a snowy sill.
static func _shop_window(p: _Painter, x: float, z: float, bw: float) -> void:
	var ww := minf(1.6, bw - 0.55)
	var wood := KerzentalPalette.WOOD
	p.box(Vector3(ww + 0.26, 2.0, 0.1), Vector3(x, 0.5, z + 0.02), wood)
	p.glass(ww, 1.65, x, 0.68, z + 0.095)
	p.box(Vector3(0.06, 1.65, 0.03), Vector3(x, 0.68, z + 0.1), wood)
	p.box(Vector3(ww + 0.45, 0.1, 0.32), Vector3(x, 0.45, z + 0.14), _Util.snow())

## A shop's fascia (green, red squares over each bay) and its hanging sign by the door.
static func _shop_sign(p: _Painter, pl: _Plan) -> void:
	var w := pl.w
	var d := pl.d
	var g := pl.ground
	p.box(Vector3(w - 0.2, 0.22, 0.24), Vector3(0, g - 0.62, d * 0.5 + 0.16), KerzentalPalette.GARLAND)
	for i in pl.bays:
		p.box(Vector3(0.24, 0.24, 0.1), Vector3(-w * 0.5 + pl.bay * (i + 0.5), g - 0.64, d * 0.5 + 0.3), KerzentalPalette.SHUTTER[1])
	var sx := -w * 0.5 + pl.bay * (pl.door_bay + 1) - 0.1
	p.box(Vector3(0.07, 0.07, 1.2), Vector3(sx, g - 0.2, d * 0.5 + 0.6), KerzentalPalette.GOLD)
	p.box(Vector3(0.07, 0.75, 1.0), Vector3(sx, g - 1.05, d * 0.5 + 0.75), KerzentalPalette.WOOD)
	p.box(Vector3(0.08, 0.5, 0.7), Vector3(sx, g - 0.92, d * 0.5 + 0.75), KerzentalPalette.GOLD)

## An upper floor's half-timbering: rails at its foot, middle and head, a post
## at each bay's edge and, on a front of three bays or more, braces in the end bays.
static func _timbers(p: _Painter, pl: _Plan, y: float, zb: float, braced: bool) -> void:
	var w := pl.w
	var u := pl.upper
	for ry in [y + 0.1, y + u - 0.1, y + 0.62]:
		p.beam(-w * 0.5 + 0.1, ry, w * 0.5 - 0.1, ry, zb)
	for i in pl.bays + 1:
		var x := clampf(-w * 0.5 + pl.bay * i, -w * 0.5 + 0.1, w * 0.5 - 0.1)
		p.beam(x, y + 0.1, x, y + u - 0.1, zb)
	if braced:
		for sg in [-1.0, 1.0]:
			var xo: float = sg * (w * 0.5 - 0.1)
			var xi: float = sg * (w * 0.5 - pl.bay + 0.1)
			p.beam(xo, y + 0.15, xi, y + u - 0.2, zb + 0.01)
			p.beam(xi, y + 0.15, xo, y + u * 0.55, zb + 0.01)

## The concept's gabled roof: the ridge runs back from the street, a gable over
## the front (timbered on a timbered house), small windows in it and a chimney.
static func _gabled_roof(p: _Painter, pl: _Plan) -> void:
	var w := pl.w
	var d := pl.d
	var top := pl.top
	var z_top := d * 0.5 + pl.jet * (pl.storeys - 1)
	var rf := _roof_z(p, w, -d * 0.5, z_top, top, pl.pitch, pl.plaster, pl.tile)
	if pl.timber:
		var zb := z_top + 0.05
		p.beam(-w * 0.5 + 0.1, top + 0.1, w * 0.5 - 0.1, top + 0.1, zb)
		p.beam(0, top + 0.1, 0, top + rf - 0.3, zb)
		var hy := top + rf * 0.5
		var hw := w * 0.25
		p.beam(-hw, hy, hw, hy, zb)
		p.beam(-w * 0.5 + 0.3, top + 0.1, -hw * 0.6, hy, zb + 0.01)
		p.beam(w * 0.5 - 0.3, top + 0.1, hw * 0.6, hy, zb + 0.01)
	if w >= 6.0:
		for sg in [-1.0, 1.0]:
			p.window(sg * w * 0.19, top + 0.55, z_top, false, true)
	else:
		p.window(0, top + 0.55, z_top, false, true)
	p.window(0, top + rf * 0.58, z_top, false, true)
	var side := 1.0 if _Util.noise(pl.variety, 2, 1.1) > 0.5 else -1.0
	p.box(Vector3(0.7, 2.2, 0.7), Vector3(side * w * 0.22, top + rf * 0.45, -d * 0.15), KerzentalPalette.STONE, LEDGE_SNOW)

## The concept's eaves-on roof: the ridge along the street, a dormer in front,
## a chimney behind.
static func _eaves_roof(p: _Painter, pl: _Plan) -> void:
	var w := pl.w
	var d := pl.d
	var top := pl.top
	var rf := _roof_x(p, w, d, top, pl.pitch, pl.plaster, pl.tile)
	var dz := d * 0.5 * 0.75
	p.box(Vector3(1.5, 1.4, 1.7), Vector3(0, top + rf * 0.2, dz), pl.plaster)
	p.solid_box(InteriorKit.at(Vector3(0, top + rf * 0.2 + 1.5, dz + 0.1)), Vector3(2.0, 0.22, 2.1), pl.tile, ROOF_SNOW)
	p.glass(0.7, 0.8, 0, top + rf * 0.2 + 0.3, dz + 0.85)
	p.box(Vector3(0.7, 2.0, 0.7), Vector3(w * 0.28, top + rf * 0.5, -d * 0.1), KerzentalPalette.STONE, LEDGE_SNOW)

## The concept's roofZ: the ridge along z, gables at the z ends. Returns the
## roof's rise over `top`.
static func _roof_z(p: _Painter, w: float, z_back: float, z_front: float, top: float, pitch: float,
		gable: Color, tile: Color) -> float:
	var a := w * 0.5 + OVERHANG
	var rf := w * 0.5 * tan(pitch)
	var zmin := z_back - OVERHANG
	var zmax := z_front + OVERHANG
	var long := zmax - zmin
	var zc := (zmin + zmax) * 0.5
	var sl := a / cos(pitch) + 0.1
	var th := ROOF_THICK
	var cy := top + rf - a * 0.5 * tan(pitch)
	for sg in [-1.0, 1.0]:
		var xf := Transform3D(Basis(Vector3.BACK, -sg * pitch),
			Vector3(sg * a * 0.5 + sg * sin(pitch) * th * 0.5, cy + cos(pitch) * th * 0.5, zc))
		p.solid_box(xf, Vector3(sl, th, long), tile, ROOF_SNOW)
	p.box(Vector3(RIDGE.x, RIDGE.y, long), Vector3(0, top + rf + 0.05, zc), _Util.snow())
	p.tri3(Vector3(-w * 0.5, top, z_front), Vector3(w * 0.5, top, z_front), Vector3(0, top + rf, z_front), Vector3.BACK, gable)
	p.tri3(Vector3(-w * 0.5, top, z_back), Vector3(0, top + rf, z_back), Vector3(w * 0.5, top, z_back), Vector3.FORWARD, gable)
	return rf

## The concept's roofX: the ridge along x, gables at the x ends.
static func _roof_x(p: _Painter, w: float, d: float, top: float, pitch: float, gable: Color, tile: Color) -> float:
	var a := d * 0.5 + OVERHANG
	var rf := d * 0.5 * tan(pitch)
	var long := w + 2.0 * OVERHANG
	var sl := a / cos(pitch) + 0.1
	var th := ROOF_THICK
	var cy := top + rf - a * 0.5 * tan(pitch)
	for sg in [-1.0, 1.0]:
		var xf := Transform3D(Basis(Vector3.RIGHT, sg * pitch),
			Vector3(0, cy + cos(pitch) * th * 0.5, sg * a * 0.5 + sg * sin(pitch) * th * 0.5))
		p.solid_box(xf, Vector3(long, th, sl), tile, ROOF_SNOW)
	p.box(Vector3(long, RIDGE.y, RIDGE.x), Vector3(0, top + rf + 0.05, 0), _Util.snow())
	for sg in [-1.0, 1.0]:
		p.tri3(Vector3(sg * w * 0.5, top, -d * 0.5), Vector3(sg * w * 0.5, top, d * 0.5), Vector3(sg * w * 0.5, top + rf, 0),
			Vector3(sg, 0, 0), gable)
	return rf

## The gate's arch: a band `band` high over the springing, across the passage,
## less a half circle of `radius` (the concept's extruded arch shape).
static func _arch(p: _Painter, s: float, radius: float, spring: float, band: float) -> void:
	var stone := KerzentalPalette.STONE
	var hz := s * 0.5
	for i in ARCH_SEGMENTS:
		var u0 := PI * i / ARCH_SEGMENTS
		var u1 := PI * (i + 1) / ARCH_SEGMENTS
		var c0 := Vector2(cos(u0), sin(u0)) * radius
		var c1 := Vector2(cos(u1), sin(u1)) * radius
		for zs in [-1.0, 1.0]:
			var z: float = zs * hz
			p.quad3(Vector3(c0.x, spring + c0.y, z), Vector3(c1.x, spring + c1.y, z), Vector3(c1.x, spring + band, z),
				Vector3(c0.x, spring + band, z), Vector3(0, 0, zs), stone)
		var um := (u0 + u1) * 0.5
		p.quad3(Vector3(c0.x, spring + c0.y, hz), Vector3(c1.x, spring + c1.y, hz), Vector3(c1.x, spring + c1.y, -hz),
			Vector3(c0.x, spring + c0.y, -hz), Vector3(-cos(um), -sin(um), 0), stone)

# --- helpers ---------------------------------------------------------------------

## The concept's frame for a building `depth` deep at `f`: its centre at the foot,
## its front toward +z (the concept's), from our front's foot centre facing -z.
static func _concept(f: Transform3D, depth: float) -> Transform3D:
	return f * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, depth * 0.5))

static func _shape(xf: Transform3D, size: Vector3) -> CollisionShape3D:
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	var c := CollisionShape3D.new()
	c.shape = box_shape
	c.transform = xf
	return c

## The helpers house, gate_tower and their plan and painter share (an inner
## class, so the inner classes never name TownHouse: a script naming itself from
## an inner class is a cycle Godot leaks and crashes on at exit).
class _Util:
	## Kindl's snow, for snow on roofs, ledges and sills: the snow world's ground.
	static func snow() -> Color:
		return SpacePalette.WORLDS[SpacePalette.SNOW_PALETTE][&"ground_low"]

	## The concept's white: window frames, string courses, the tower's cornice.
	static func white() -> Color:
		return KerzentalPalette.PLASTER[4]

	## An option by name, whether its key is a StringName or a String (a layout's JSON).
	static func opt(opts: Dictionary, key: String, default: Variant) -> Variant:
		if opts.has(StringName(key)):
			return opts[StringName(key)]
		if opts.has(key):
			return opts[key]
		return default

	## A deterministic number in 0..1 from a variety and two salts (as BrickShell's).
	static func noise(a: float, b: float, c: float) -> float:
		var s := sin(a * 12.9898 + b * 78.233 + c * 37.719) * 43758.5453
		return s - floorf(s)

## What a house's size, variety and options make of it: its storeys, bays, door
## and colours. house and house_shapes read the same plan.
class _Plan:
	var variety: float
	var w: float
	var d: float
	var top: float
	var storeys: int
	var ground: float
	var upper: float
	var timber: bool
	var shop: bool
	var eaves: bool
	var open: bool
	## An open house's upper storeys are hollow too.
	var hollow: bool
	## An open house's back doorway: whether it has one, and its centre on x in the concept's frame.
	var has_back_door: bool
	## The plinth's extra depth below the foot (m).
	var sink: float
	var back_cx: float
	var dark: bool
	var boarded: float
	var marks: StringName
	var jet: float
	var bays: int
	var bay: float
	var door_bay: int
	## The door's centre on x in the concept's frame.
	var door_cx: float
	var shutters: bool
	var shutter: Color
	var plaster: Color
	var tile: Color
	var pitch: float
	## The roof's rise over the eaves.
	var rf: float

	func _init(size: Vector3, v: float, opts: Dictionary) -> void:
		variety = v
		w = size.x
		d = size.z
		top = size.y
		storeys = maxi(1, int(_Util.opt(opts, "storeys", 2)))
		var k := top / (GROUND + UPPER * (storeys - 1))
		ground = GROUND * k
		upper = UPPER * k
		timber = bool(_Util.opt(opts, "timber", false))
		shop = bool(_Util.opt(opts, "shop", false))
		eaves = bool(_Util.opt(opts, "eaves", false))
		open = bool(_Util.opt(opts, "open", false))
		hollow = bool(_Util.opt(opts, "hollow", false))
		sink = float(_Util.opt(opts, "sink", 0.0))
		var back := float(_Util.opt(opts, "back_door", NAN))
		has_back_door = open and not is_nan(back)
		back_cx = -back if has_back_door else 0.0
		dark = bool(_Util.opt(opts, "dark", false))
		boarded = float(_Util.opt(opts, "boarded", 0.0))
		marks = StringName(_Util.opt(opts, "door_marks", &""))
		jet = JETTY if timber and not eaves else 0.0
		bays = maxi(2, int(floor((w - 0.6) / BAY)))
		bay = w / bays
		door_bay = mini(int(floor(_Util.noise(v, 1, 1.3) * bays)), bays - 1)
		door_cx = -w * 0.5 + bay * (door_bay + 0.5)
		shutters = bool(_Util.opt(opts, "shutters", _Util.noise(v, 7, 2.9) < 0.5))
		shutter = KerzentalPalette.SHUTTER[0 if _Util.noise(v, 8, 3.3) < 0.6 else 1]
		plaster = _Util.opt(opts, "plaster", KerzentalPalette.plaster(v))
		tile = SpacePalette.shade(KerzentalPalette.TILE, int(_Util.noise(v, 3, 1.7) * 3.0) % 3)
		pitch = deg_to_rad(EAVES_PITCH if eaves else PITCH)
		rf = (d if eaves else w) * 0.5 * tan(pitch)

## Paints into a kit in a current frame `cur` (the concept's `cur`), from palette
## colours: a box whose up faces wear snow, glass lit or dark, beams, a torus, a
## star, a pyramid, a ball and a short cylinder.
class _Painter:
	const FACES := [
		[Vector3.RIGHT, Vector3.UP, Vector3.BACK], [Vector3.LEFT, Vector3.UP, Vector3.BACK],
		[Vector3.UP, Vector3.RIGHT, Vector3.BACK], [Vector3.DOWN, Vector3.RIGHT, Vector3.BACK],
		[Vector3.BACK, Vector3.RIGHT, Vector3.UP], [Vector3.FORWARD, Vector3.RIGHT, Vector3.UP],
	]
	var kit: InteriorKit
	var cur := Transform3D.IDENTITY
	var variety: float
	var dark: bool
	var boarded: float
	var shutter: Color
	var _salt := 0

	func _init(k: InteriorKit, v: float, is_dark: bool, boarded_share: float, shutter_colour: Color) -> void:
		kit = k
		variety = v
		dark = is_dark
		boarded = boarded_share
		shutter = shutter_colour

	## A box of `size` centred at `xf` (in cur), in `colour`; a face whose normal
	## points more up than `snow_above` is snow instead.
	func solid_box(xf: Transform3D, size: Vector3, colour: Color, snow_above := 2.0) -> void:
		var x := cur * xf
		var h := size * 0.5
		var c := InteriorKit.solid(colour)
		var snow := InteriorKit.solid(_Util.snow())
		for face: Array in FACES:
			var n: Vector3 = face[0]
			var u: Vector3 = face[1]
			var v: Vector3 = face[2]
			var normal := (x.basis * n).normalized()
			var o := n * h
			var du := u * h
			var dv := v * h
			kit.quad(InteriorKit.Batch.SOLID, x * (o - du - dv), x * (o + du - dv), x * (o + du + dv), x * (o - du + dv),
				normal, snow if normal.y > snow_above else c)

	## The concept's box(): `size` standing on `foot`.
	func box(size: Vector3, foot: Vector3, colour: Color, snow_above := 2.0) -> void:
		solid_box(InteriorKit.at(foot + Vector3(0, size.y * 0.5, 0)), size, colour, snow_above)

	## A pane w x h facing +z with its foot centre at (x, y, z): lit, or dark glass.
	func glass(w: float, h: float, x: float, y: float, z: float) -> void:
		var n := (cur.basis * Vector3.BACK).normalized()
		var a := cur * Vector3(x - w * 0.5, y, z)
		var b := cur * Vector3(x + w * 0.5, y, z)
		var c := cur * Vector3(x + w * 0.5, y + h, z)
		var d := cur * Vector3(x - w * 0.5, y + h, z)
		if dark:
			kit.quad(InteriorKit.Batch.SOLID, a, b, c, d, n, InteriorKit.solid(KerzentalPalette.DEAD_GLASS))
		else:
			kit.quad(InteriorKit.Batch.GLOW, a, b, c, d, n, InteriorKit.lit(KerzentalPalette.WINDOW_GLOW, WINDOW_ENERGY))

	## The concept's win(): a white frame, the glass, a mullion and transom, a
	## snowy sill, shutters; boarded across in a dark house, now and then.
	func window(x: float, y: float, z: float, shutters: bool, small: bool) -> void:
		var size := SMALL_WINDOW if small else WINDOW
		var ww := size.x
		var wh := size.y
		var white := _Util.white()
		box(Vector3(ww + 0.2, wh + 0.2, 0.08), Vector3(x, y - 0.1, z + 0.02), white)
		glass(ww, wh, x, y, z + 0.09)
		box(Vector3(0.07, wh, 0.03), Vector3(x, y, z + 0.1), white)
		box(Vector3(ww, 0.07, 0.03), Vector3(x, y + wh * 0.58, z + 0.1), white)
		box(Vector3(ww + 0.36, 0.1, 0.28), Vector3(x, y - 0.2, z + 0.13), _Util.snow())
		if shutters:
			for sg in [-1.0, 1.0]:
				box(Vector3(0.42, wh + 0.1, 0.05), Vector3(x + sg * (ww * 0.5 + 0.34), y - 0.05, z + 0.05), shutter)
		if dark and not small:
			_salt += 1
			if _Util.noise(variety, _salt, 5.1) < boarded:
				for a in [0.5, -0.45]:
					solid_box(Transform3D(Basis(Vector3.BACK, a), Vector3(x, y + wh * 0.5, z + 0.14)),
						Vector3(ww + 0.3, 0.18, 0.05), KerzentalPalette.WOOD)

	## The concept's winStar(): a paper star of two crossed octahedra hung in a
	## window, warm white, red or gold by `h`. Nothing in a dark house.
	func star(x: float, yc: float, z: float, h: float) -> void:
		if dark:
			return
		var colour: Color = KerzentalPalette.WINDOW_GLOW if h < 0.45 else (KerzentalPalette.BULBS[0] if h < 0.75 else KerzentalPalette.BULBS[1])
		var lit := InteriorKit.lit(colour, STAR_ENERGY)
		var at := Vector3(x, yc, z + 0.14)
		var turned := Basis(Vector3.RIGHT, PI * 0.25) * Basis(Vector3.UP, PI * 0.25)
		for basis: Basis in [Basis.IDENTITY, turned]:
			var xf := cur * Transform3D(basis, at)
			for sx in [-1.0, 1.0]:
				for sy in [-1.0, 1.0]:
					for sz in [-1.0, 1.0]:
						var r := STAR
						kit.tri(InteriorKit.Batch.GLOW, xf * Vector3(sx * r, 0, 0), xf * Vector3(0, sy * r, 0), xf * Vector3(0, 0, sz * r),
							(xf.basis * Vector3(sx, sy, sz)).normalized(), lit)

	## The concept's beam(): a timber 0.2 by 0.14 from (x0, y0) to (x1, y1) at z.
	func beam(x0: float, y0: float, x1: float, y1: float, z: float) -> void:
		var length := Vector2(x1 - x0, y1 - y0).length()
		var xf := Transform3D(Basis(Vector3.BACK, atan2(y1 - y0, x1 - x0)), Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, z))
		solid_box(xf, Vector3(length + 0.2, 0.2, 0.14), KerzentalPalette.TIMBER)

	## One triangle in cur, facing `n` (in cur).
	func tri3(a: Vector3, b: Vector3, c: Vector3, n: Vector3, colour: Color) -> void:
		kit.tri(InteriorKit.Batch.SOLID, cur * a, cur * b, cur * c, (cur.basis * n).normalized(), InteriorKit.solid(colour))

	func quad3(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, colour: Color) -> void:
		kit.quad(InteriorKit.Batch.SOLID, cur * a, cur * b, cur * c, cur * d, (cur.basis * n).normalized(), InteriorKit.solid(colour))

	## A torus in xf's xy plane (as three.js's): ring `radius`, tube `tube` with
	## `sides` facets, `segments` round `arc` from +x.
	func torus(xf: Transform3D, radius: float, tube: float, sides: int, segments: int, arc: float, colour: Color) -> void:
		var x := cur * xf
		var c := InteriorKit.solid(colour)
		for i in segments:
			var u0 := arc * i / segments
			var u1 := arc * (i + 1) / segments
			for j in sides:
				var v0 := TAU * j / sides
				var v1 := TAU * (j + 1) / sides
				var um := (u0 + u1) * 0.5
				var vm := (v0 + v1) * 0.5
				var n := Vector3(cos(vm) * cos(um), cos(vm) * sin(um), sin(vm))
				kit.quad(InteriorKit.Batch.SOLID, x * _torus_at(radius, tube, u0, v0), x * _torus_at(radius, tube, u1, v0),
					x * _torus_at(radius, tube, u1, v1), x * _torus_at(radius, tube, u0, v1), (x.basis * n).normalized(), c)

	static func _torus_at(radius: float, tube: float, u: float, v: float) -> Vector3:
		var r := radius + tube * cos(v)
		return Vector3(r * cos(u), r * sin(u), tube * sin(v))

	## A four-sided pyramid on a square base `half` from its centre `foot`, `height`
	## tall; its faces wear snow by `snow_above`, its base is `colour`.
	func pyramid(foot: Vector3, half: float, height: float, colour: Color, snow_above: float) -> void:
		var apex := foot + Vector3(0, height, 0)
		var corners := [foot + Vector3(-half, 0, -half), foot + Vector3(half, 0, -half),
			foot + Vector3(half, 0, half), foot + Vector3(-half, 0, half)]
		var c := InteriorKit.solid(colour)
		var snow := InteriorKit.solid(_Util.snow())
		for i in 4:
			var a: Vector3 = corners[i]
			var b: Vector3 = corners[(i + 1) % 4]
			var n := (b - a).cross(apex - a).normalized()
			if n.dot((a + b) * 0.5 - foot) < 0.0:
				n = -n
			var normal := (cur.basis * n).normalized()
			kit.tri(InteriorKit.Batch.SOLID, cur * a, cur * b, cur * apex, normal, snow if normal.y > snow_above else c)
		kit.quad(InteriorKit.Batch.SOLID, cur * corners[0], cur * corners[1], cur * corners[2], cur * corners[3],
			(cur.basis * Vector3.DOWN).normalized(), c)

	## A low-poly ball: 6 facets round, 4 high.
	func ball(centre: Vector3, radius: float, colour: Color) -> void:
		var c := InteriorKit.solid(colour)
		for i in 4:
			for j in 6:
				var t0 := PI * i / 4.0
				var t1 := PI * (i + 1) / 4.0
				var p0 := TAU * j / 6.0
				var p1 := TAU * (j + 1) / 6.0
				var n := _sphere_at((t0 + t1) * 0.5, (p0 + p1) * 0.5)
				var a := cur * (centre + _sphere_at(t0, p0) * radius)
				var b := cur * (centre + _sphere_at(t0, p1) * radius)
				var e := cur * (centre + _sphere_at(t1, p1) * radius)
				var g := cur * (centre + _sphere_at(t1, p0) * radius)
				var normal := (cur.basis * n).normalized()
				if i > 0:
					kit.tri(InteriorKit.Batch.SOLID, a, b, e, normal, c)
				if i < 3:
					kit.tri(InteriorKit.Batch.SOLID, a, e, g, normal, c)

	static func _sphere_at(t: float, ph: float) -> Vector3:
		return Vector3(sin(t) * cos(ph), cos(t), sin(t) * sin(ph))

	## A short cylinder along z centred at `centre`: its front disc and its side.
	func cylinder_z(centre: Vector3, radius: float, depth: float, sides: int, colour: Color) -> void:
		var c := InteriorKit.solid(colour)
		var front := centre + Vector3(0, 0, depth * 0.5)
		var back := centre - Vector3(0, 0, depth * 0.5)
		var n_front := (cur.basis * Vector3.BACK).normalized()
		for i in sides:
			var a0 := TAU * i / sides
			var a1 := TAU * (i + 1) / sides
			var r0 := Vector3(cos(a0), sin(a0), 0) * radius
			var r1 := Vector3(cos(a1), sin(a1), 0) * radius
			kit.tri(InteriorKit.Batch.SOLID, cur * front, cur * (front + r0), cur * (front + r1), n_front, c)
			kit.quad(InteriorKit.Batch.SOLID, cur * (back + r0), cur * (back + r1), cur * (front + r1), cur * (front + r0),
				(cur.basis * (r0 + r1)).normalized(), c)
