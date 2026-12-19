class_name ItemLooks
extends RefCounted

## The item asset library (docs/superpowers/specs/
## 2026-09-23-hands-and-items-design.md §4.3): one static builder per look,
## drawing from InteriorKit primitives in flat InteriorPalette colour, centred
## on the origin and inside the item's `size`. Like InteriorProps it never
## sees a grid, so anything that makes items can draw them.
##
## Item-local frame: origin at the collider's centre, +y up, -z forward (a
## muzzle points along -z). Each look is designed at its starter size and
## scaled to whatever size it is given.

const SOLID := InteriorKit.Batch.SOLID
const GLOW := InteriorKit.Batch.GLOW

const LOOKS: Array[StringName] = [&"plasma_pistol", &"mug", &"canister", &"crate",
	&"toolbox", &"spare_helmet", &"power_cell", &"o2_tank", &"spanner", &"spare_module", &"medkit",
	&"ration_tin", &"rock_sample", &"hand_lamp", &"flare", &"datapad",
	&"rock_chunk", &"ice_chunk", &"scrap_plate", &"wire_coil", &"broken_module", &"quantum_shard",
	&"limpet_husk", &"crystal_grit", &"repair_torch", &"package_hub", &"package_drill", &"package_store", &"hose_nozzle",
	&"sun_cell", &"armlet", &"sun_lily", &"sun_rod", &"sun_rod_charmed", &"edelweiss", &"venison", &"bell"]
## Salvage (quantum energy spec §10.5): the looks that glint outside.
## The Limpet's husk glints too (rock creatures spec §6.4): it is salvage. So
## does the Delver's crystal grit (§5.4).
## Lio's armlet glints where it fell outside the breach (Wadoo spec §7).
const GLINTS: Array[StringName] = [&"rock_chunk", &"ice_chunk", &"scrap_plate", &"wire_coil",
	&"broken_module", &"quantum_shard", &"limpet_husk", &"crystal_grit", &"armlet"]

## Head room a module package leaves above its case for the carrying handle.
const PACKAGE_HANDLE_ROOM := 0.08

## The glint (spec §10.4): lit this long, every GLINT_EVERY seconds.
const GLINT_FLASH := 0.15
const GLINT_EVERY := Vector2(2.0, 4.0)
## Seen fully to x metres, and gone by y.
const GLINT_FADE := Vector2(50.0, 60.0)
## Its width on screen, as if it were this many metres across 1 m away: the
## same few pixels at any distance.
const GLINT_SIZE := 0.012
## How far it stands toward the camera from the item's centre, per metre away,
## so the item it sits in never hides it from the distances it is meant to be
## seen at.
const GLINT_LIFT := 0.03
## project.godot 3d_render/layer_1 "exterior": salvage glints only outside.
const GLINT_LAYER := 1

## Turn InteriorKit's x-axis tubes to run along y, or along z.
const _ALONG_Y := Basis(Vector3(0, 1, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1))
const _ALONG_Z := Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0))

static var _glint_mesh: ArrayMesh
static var _glint_material: StandardMaterial3D

static func has_look(look: StringName) -> bool:
	return LOOKS.has(look)

static func has_glint(look: StringName) -> bool:
	return GLINTS.has(look)

static func build(kit: InteriorKit, look: StringName, size: Vector3, variety: float) -> void:
	match look:
		&"plasma_pistol":
			plasma_pistol(kit, size)
		&"mug":
			mug(kit, size)
		&"canister":
			canister(kit, size)
		&"crate":
			crate(kit, size, variety)
		&"toolbox":
			toolbox(kit, size)
		&"spare_helmet":
			spare_helmet(kit, size)
		&"power_cell":
			power_cell(kit, size)
		&"o2_tank":
			o2_tank(kit, size)
		&"spanner":
			spanner(kit, size)
		&"repair_torch":
			repair_torch(kit, size)
		&"hose_nozzle":
			hose_nozzle(kit, size)
		&"spare_module":
			spare_module(kit, size)
		&"medkit":
			medkit(kit, size)
		&"ration_tin":
			ration_tin(kit, size)
		&"rock_sample":
			rock_sample(kit, size)
		&"hand_lamp":
			hand_lamp(kit, size)
		&"flare":
			flare(kit, size)
		&"datapad":
			datapad(kit, size)
		&"rock_chunk":
			rock_chunk(kit, size)
		&"ice_chunk":
			ice_chunk(kit, size)
		&"scrap_plate":
			scrap_plate(kit, size)
		&"wire_coil":
			wire_coil(kit, size)
		&"broken_module":
			broken_module(kit, size)
		&"quantum_shard":
			quantum_shard(kit, size)
		&"limpet_husk":
			limpet_husk(kit, size)
		&"crystal_grit":
			crystal_grit(kit, size)
		&"sun_cell":
			sun_cell(kit, size)
		&"armlet":
			armlet(kit, size)
		&"sun_lily":
			sun_lily(kit, size)
		&"edelweiss":
			edelweiss(kit, size)
		&"venison":
			venison(kit, size)
		&"bell":
			bell(kit, size)
		&"sun_rod":
			sun_rod(kit, size, false)
		&"sun_rod_charmed":
			sun_rod(kit, size, true)
		&"package_hub":
			package(kit, size, InteriorPalette.MODULE_COLOURS[&"hub"])
		&"package_drill":
			package(kit, size, InteriorPalette.MODULE_COLOURS[&"drill"])
		&"package_store":
			package(kit, size, InteriorPalette.MODULE_COLOURS[&"store"])
		_:
			push_error("ItemLooks: no look called %s" % look)
			kit.bevel_box(SOLID, Transform3D.IDENTITY, size, 0.01, _c(InteriorPalette.TRIM))

## A chunky pistol: gunmetal body and raked grip, a trim barrel and rail,
## terracotta stripes down the sides, a plasma glow in the muzzle and a charge
## light on the back, facing whoever holds it. Designed at 0.06 x 0.16 x 0.24.
static func plasma_pistol(kit: InteriorKit, size: Vector3) -> void:
	var k := Transform3D(Basis.from_scale(size / Vector3(0.06, 0.16, 0.24)), Vector3.ZERO)
	var gun := _c(InteriorPalette.GUNMETAL)
	var trim := _c(InteriorPalette.TRIM)
	kit.bevel_box(SOLID, k * _at(Vector3(0, 0.045, 0.01)), Vector3(0.055, 0.06, 0.2), 0.012, gun)
	kit.box(SOLID, k * _at(Vector3(0, 0.0765, 0.03)), Vector3(0.03, 0.006, 0.12), trim)
	for side in [-1.0, 1.0]:
		kit.box(SOLID, k * _at(Vector3(side * 0.0281, 0.045, 0.0)), Vector3(0.002, 0.014, 0.14),
			_c(InteriorPalette.BELT))
	kit.tube_x(SOLID, k * Transform3D(_ALONG_Z, Vector3(0, 0.045, -0.105)), 0.016, 0.03, trim)
	kit.disc(GLOW, k * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.045, -0.1201)), 0.011,
		_lit(InteriorPalette.PLASMA, 2.0))
	kit.bevel_box(SOLID, k * Transform3D(Basis(Vector3.RIGHT, -0.2), Vector3(0, -0.03, 0.07)),
		Vector3(0.045, 0.1, 0.05), 0.012, gun)
	kit.box(SOLID, k * _at(Vector3(0, -0.012, 0.02)), Vector3(0.014, 0.008, 0.06), gun)
	kit.box(SOLID, k * _at(Vector3(0, 0.0, 0.028)), Vector3(0.008, 0.024, 0.01), trim)
	kit.disc(GLOW, k * _at(Vector3(0, 0.05, 0.1101)), 0.012, _lit(InteriorPalette.PLASMA, 1.8))

## A mug of something hot: a faceted trim cup with a terracotta band and a
## handle on +x. Designed at 0.09 x 0.1 x 0.09.
static func mug(kit: InteriorKit, size: Vector3) -> void:
	var k := Transform3D(Basis.from_scale(size / Vector3(0.09, 0.1, 0.09)), Vector3.ZERO)
	var trim := _c(InteriorPalette.TRIM)
	var up := Basis(Vector3.RIGHT, -PI * 0.5)
	kit.tube_x(SOLID, k * Transform3D(_ALONG_Y, Vector3.ZERO), 0.032, 0.1, trim)
	kit.tube_x(SOLID, k * Transform3D(_ALONG_Y, Vector3(0, 0.015, 0)), 0.0335, 0.025, _c(InteriorPalette.BELT))
	kit.disc(SOLID, k * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, -0.05, 0)), 0.032, trim)
	kit.disc(SOLID, k * Transform3D(up, Vector3(0, 0.045, 0)), 0.03, _c(InteriorPalette.WOOD))
	kit.annulus(SOLID, k * Transform3D(up, Vector3(0, 0.05, 0)), 0.028, 0.034, trim)
	kit.bevel_box(SOLID, k * _at(Vector3(0.039, 0, 0)), Vector3(0.012, 0.06, 0.022), 0.004, trim)

## An olive gas canister with trim caps and a terracotta band. Designed at
## 0.16 x 0.34 x 0.16.
static func canister(kit: InteriorKit, size: Vector3) -> void:
	var k := Transform3D(Basis.from_scale(size / Vector3(0.16, 0.34, 0.16)), Vector3.ZERO)
	var trim := _c(InteriorPalette.TRIM)
	kit.tube_x(SOLID, k * Transform3D(_ALONG_Y, Vector3.ZERO), 0.068, 0.27, _c(InteriorPalette.OLIVE))
	kit.tube_x(SOLID, k * Transform3D(_ALONG_Y, Vector3(0, 0.02, 0)), 0.0695, 0.06, _c(InteriorPalette.BELT))
	for y in [-0.1525, 0.1525]:
		kit.tube_x(SOLID, k * Transform3D(_ALONG_Y, Vector3(0, y, 0)), 0.074, 0.035, trim)
	kit.disc(SOLID, k * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.17, 0)), 0.074, trim)
	kit.disc(SOLID, k * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, -0.17, 0)), 0.074, trim)

## A strapped crate in one of the shelf crates' colours, with a trim latch
## front and back. Any size.
static func crate(kit: InteriorKit, size: Vector3, variety: float) -> void:
	var colour: Color = InteriorPalette.CRATES[int(fposmod(variety, 1.0) * 5.0) % 5]
	kit.bevel_box(SOLID, Transform3D.IDENTITY, size - Vector3.ONE * 0.012, 0.03, _c(colour))
	for x in [-size.x * 0.27, size.x * 0.27]:
		kit.box(SOLID, _at(Vector3(x, 0, 0)), Vector3(0.04, size.y, size.z), _c(InteriorPalette.BELT))
	for z in [-1.0, 1.0]:
		kit.bevel_box(SOLID, _at(Vector3(0, size.y * 0.17, z * (size.z * 0.5 - 0.004))),
			Vector3(0.07, 0.04, 0.008), 0.003, _c(InteriorPalette.TRIM))

## A module package (habitat modules spec §4.1): a bevelled trim case with two
## terracotta straps, a carrying handle on top, a violet seam round its middle
## and the module's colour in a band across the lid. Designed at 0.5 x 0.35 x 0.5;
## the case is HANDLE_ROOM shorter than the box and sits low in it, so the
## handle stays inside the item's box.
static func package(kit: InteriorKit, size: Vector3, band: Color) -> void:
	var case_size := Vector3(size.x, size.y - PACKAGE_HANDLE_ROOM, size.z)
	var low := -PACKAGE_HANDLE_ROOM * 0.5
	var lid := low + case_size.y * 0.5
	kit.bevel_box(SOLID, _at(Vector3(0, low, 0)), case_size - Vector3.ONE * 0.012, 0.04, _c(InteriorPalette.TRIM))
	for x in [-size.x * 0.28, size.x * 0.28]:
		kit.box(SOLID, _at(Vector3(x, low, 0)), Vector3(0.05, case_size.y + 0.004, size.z + 0.004), _c(InteriorPalette.BELT))
	kit.box(SOLID, _at(Vector3(0, lid + 0.002, 0)), Vector3(size.x * 0.3, 0.006, size.z * 0.98), _c(band))
	kit.box(GLOW, _at(Vector3(0, low, 0)), Vector3(size.x + 0.006, 0.012, size.z + 0.006),
		InteriorKit.lit(InteriorPalette.QUANTUM, 1.2))
	kit.tube_between(SOLID, Vector3(-0.08, lid + 0.01, 0), Vector3(-0.08, lid + 0.06, 0),
		0.012, _c(InteriorPalette.GUNMETAL))
	kit.tube_between(SOLID, Vector3(0.08, lid + 0.01, 0), Vector3(0.08, lid + 0.06, 0),
		0.012, _c(InteriorPalette.GUNMETAL))
	kit.tube_between(SOLID, Vector3(-0.08, lid + 0.06, 0), Vector3(0.08, lid + 0.06, 0),
		0.014, _c(InteriorPalette.GUNMETAL))

## A coral toolbox with a gunmetal lid seam, trim latches and a carry handle.
## Designed at 0.5 x 0.26 x 0.2.
static func toolbox(kit: InteriorKit, size: Vector3) -> void:
	var k := _scale(size, Vector3(0.5, 0.26, 0.2))
	var gun := _c(InteriorPalette.GUNMETAL)
	var trim := _c(InteriorPalette.TRIM)
	kit.bevel_box(SOLID, k * _at(Vector3(0, -0.03, 0)), Vector3(0.5, 0.2, 0.2), 0.02, _c(InteriorPalette.CORAL))
	kit.box(SOLID, k * _at(Vector3(0, 0.035, 0)), Vector3(0.502, 0.01, 0.202), gun)
	for x in [-0.16, 0.16]:
		kit.bevel_box(SOLID, k * _at(Vector3(x, 0.035, 0.098)), Vector3(0.04, 0.03, 0.008), 0.003, trim)
	for x in [-0.1, 0.1]:
		kit.bevel_box(SOLID, k * _at(Vector3(x, 0.095, 0)), Vector3(0.02, 0.05, 0.03), 0.005, gun)
	kit.bevel_box(SOLID, k * _at(Vector3(0, 0.12, 0)), Vector3(0.24, 0.02, 0.03), 0.006, trim)

## A spare suit helmet: a rounded trim shell, a dark visor facing +z -- out
## into the room on a shelf, back at you in your hands -- a gunmetal neck ring,
## a terracotta crown stripe and an amber lamp on top. Designed at 0.34 x 0.34
## x 0.36.
static func spare_helmet(kit: InteriorKit, size: Vector3) -> void:
	var k := _scale(size, Vector3(0.34, 0.34, 0.36))
	kit.bevel_box(SOLID, k, Vector3(0.34, 0.34, 0.36), 0.09, _c(InteriorPalette.TRIM))
	kit.bevel_box(SOLID, k * _at(Vector3(0, 0.02, 0.172)), Vector3(0.25, 0.15, 0.02), 0.008,
		_c(InteriorPalette.SCREEN_BACK))
	kit.tube_x(SOLID, k * Transform3D(_ALONG_Y, Vector3(0, -0.155, 0)), 0.11, 0.03, _c(InteriorPalette.GUNMETAL))
	kit.box(SOLID, k * _at(Vector3(0, 0.168, -0.02)), Vector3(0.05, 0.008, 0.26), _c(InteriorPalette.BELT))
	kit.disc(GLOW, k * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.1701, 0.08)), 0.015,
		_lit(InteriorPalette.AMBER, 1.8))

## A power cell: a gunmetal block with trim caps, a terminal on top and a
## glowing charge stripe down its front. Designed at 0.1 x 0.18 x 0.1.
static func power_cell(kit: InteriorKit, size: Vector3) -> void:
	var k := _scale(size, Vector3(0.1, 0.18, 0.1))
	var trim := _c(InteriorPalette.TRIM)
	kit.bevel_box(SOLID, k, Vector3(0.09, 0.14, 0.09), 0.015, _c(InteriorPalette.GUNMETAL))
	for y in [-0.075, 0.075]:
		kit.bevel_box(SOLID, k * _at(Vector3(0, y, 0)), Vector3(0.1, 0.02, 0.1), 0.008, trim)
	kit.bevel_box(SOLID, k * _at(Vector3(0, 0.09, 0)), Vector3(0.03, 0.01, 0.03), 0.003, trim)
	kit.box(GLOW, k * _at(Vector3(0, 0, 0.046)), Vector3(0.014, 0.1, 0.004), _lit(InteriorPalette.SKY, 1.8))

## An oxygen tank: a beige cylinder with a domed top, a gunmetal neck and
## valve, a trim band and a glowing gauge. Designed at 0.13 x 0.4 x 0.13.
static func o2_tank(kit: InteriorKit, size: Vector3) -> void:
	var k := _scale(size, Vector3(0.13, 0.4, 0.13))
	var wall := _c(InteriorPalette.WALL)
	var gun := _c(InteriorPalette.GUNMETAL)
	kit.tube_x(SOLID, k * Transform3D(_ALONG_Y, Vector3(0, -0.04, 0)), 0.058, 0.3, wall)
	kit.disc(SOLID, k * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, -0.19, 0)), 0.058,
		_c(InteriorPalette.WALL_LOW))
	kit.bevel_box(SOLID, k * _at(Vector3(0, 0.135, 0)), Vector3(0.112, 0.05, 0.112), 0.02, wall)
	kit.tube_x(SOLID, k * Transform3D(_ALONG_Y, Vector3(0, 0.175, 0)), 0.02, 0.03, gun)
	kit.bevel_box(SOLID, k * _at(Vector3(0, 0.194, 0)), Vector3(0.05, 0.012, 0.05), 0.004, gun)
	kit.tube_x(SOLID, k * Transform3D(_ALONG_Y, Vector3(0, 0.0, 0)), 0.0595, 0.035, _c(InteriorPalette.TRIM))
	kit.disc(GLOW, k * _at(Vector3(0, 0.07, 0.0585)), 0.012, _lit(InteriorPalette.SKY, 1.8))

## A gunmetal spanner lying flat: an open jaw at -z, a ring end at +z and a
## terracotta grip band. Designed at 0.06 x 0.025 x 0.3.
static func spanner(kit: InteriorKit, size: Vector3) -> void:
	var k := _scale(size, Vector3(0.06, 0.025, 0.3))
	var gun := _c(InteriorPalette.GUNMETAL)
	var up := Basis(Vector3.RIGHT, -PI * 0.5)
	var down := Basis(Vector3.RIGHT, PI * 0.5)
	kit.bevel_box(SOLID, k * _at(Vector3(0, 0, 0.005)), Vector3(0.024, 0.012, 0.19), 0.004, gun)
	kit.bevel_box(SOLID, k * _at(Vector3(0, 0, -0.105)), Vector3(0.058, 0.014, 0.03), 0.005, gun)
	for x in [-0.021, 0.021]:
		kit.bevel_box(SOLID, k * _at(Vector3(x, 0, -0.135)), Vector3(0.016, 0.014, 0.03), 0.004, gun)
	kit.annulus(SOLID, k * Transform3D(up, Vector3(0, 0.006, 0.12)), 0.011, 0.026, gun)
	kit.annulus(SOLID, k * Transform3D(down, Vector3(0, -0.006, 0.12)), 0.011, 0.026, gun)
	kit.tube_x(SOLID, k * Transform3D(_ALONG_Y, Vector3(0, 0, 0.12)), 0.026, 0.012, gun)
	kit.box(SOLID, k * _at(Vector3(0, 0, 0.04)), Vector3(0.028, 0.014, 0.05), _c(InteriorPalette.BELT))

## The repair torch (health and damage spec §8.1): a stubby warm off-white
## body with the ship's BELT band, a gunmetal grip under it, a gunmetal nozzle
## out along -z, and an amber feed light on top. Designed at 0.07 x 0.09 x 0.28.
static func repair_torch(kit: InteriorKit, size: Vector3) -> void:
	var k := _scale(size, Vector3(0.07, 0.09, 0.28))
	var body := _c(InteriorPalette.TORCH_BODY)
	var nozzle := _c(InteriorPalette.TORCH_NOZZLE)
	var up := Basis(Vector3.RIGHT, -PI * 0.5)
	kit.bevel_box(SOLID, k * _at(Vector3(0, 0.012, 0.045)), Vector3(0.062, 0.05, 0.15), 0.01, body)
	kit.box(SOLID, k * _at(Vector3(0, 0.012, 0.075)), Vector3(0.066, 0.054, 0.022), _c(InteriorPalette.BELT))
	kit.bevel_box(SOLID, k * _at(Vector3(0, -0.02, 0.085)), Vector3(0.03, 0.045, 0.036), 0.006, nozzle)
	kit.bevel_box(SOLID, k * _at(Vector3(0, 0.012, -0.04)), Vector3(0.036, 0.034, 0.03), 0.006, nozzle)
	kit.tube_between(SOLID, k * Vector3(0, 0.012, -0.055), k * Vector3(0, 0.012, -0.13), 0.009, nozzle)
	kit.disc(GLOW, k * Transform3D(up, Vector3(0, 0.0375, 0.02)), 0.007, _lit(InteriorPalette.AMBER, 1.8))

## The hose's nozzle (quantum energy spec §11.1): a gunmetal body on a pistol
## grip, a cream flared collar, a QUANTUM mouth that reads as lit, and a ring
## at the back where the line joins. The mouth looks along -z. Designed at
## 0.1 x 0.12 x 0.3.
static func hose_nozzle(kit: InteriorKit, size: Vector3) -> void:
	var k := _scale(size, Vector3(0.1, 0.12, 0.3))
	var body := _c(InteriorPalette.GUNMETAL)
	var trim := _c(InteriorPalette.TRIM)
	kit.bevel_box(SOLID, k * _at(Vector3(0, 0.0, 0.06)), Vector3(0.07, 0.08, 0.16), 0.012, body)
	kit.bevel_box(SOLID, k * _at(Vector3(0, -0.045, 0.07)), Vector3(0.04, 0.03, 0.05), 0.008, body)
	kit.bevel_box(SOLID, k * _at(Vector3(0, 0.0, -0.05)), Vector3(0.1, 0.11, 0.06), 0.014, trim)
	kit.bevel_box(SOLID, k * _at(Vector3(0, 0.0, 0.13)), Vector3(0.05, 0.05, 0.03), 0.006, trim)
	kit.box(GLOW, k * _at(Vector3(0, 0.0, -0.081)), Vector3(0.07, 0.08, 0.004), _lit(InteriorPalette.QUANTUM, 1.8))

## A spare module: an olive circuit board with gunmetal chips, a trim edge
## connector and two lit indicator dots. Designed at 0.18 x 0.03 x 0.12.
static func spare_module(kit: InteriorKit, size: Vector3) -> void:
	var k := _scale(size, Vector3(0.18, 0.03, 0.12))
	var gun := _c(InteriorPalette.GUNMETAL)
	var up := Basis(Vector3.RIGHT, -PI * 0.5)
	kit.bevel_box(SOLID, k * _at(Vector3(0, -0.009, 0)), Vector3(0.18, 0.008, 0.12), 0.002, _c(InteriorPalette.OLIVE))
	kit.bevel_box(SOLID, k * _at(Vector3(-0.04, 0.0, -0.02)), Vector3(0.05, 0.01, 0.04), 0.003, gun)
	kit.bevel_box(SOLID, k * _at(Vector3(0.05, 0.0, 0.02)), Vector3(0.03, 0.01, 0.03), 0.003, gun)
	kit.bevel_box(SOLID, k * _at(Vector3(0.01, -0.001, 0.03)), Vector3(0.02, 0.008, 0.05), 0.002, gun)
	kit.box(SOLID, k * _at(Vector3(0, -0.009, 0.055)), Vector3(0.12, 0.004, 0.012), _c(InteriorPalette.TRIM))
	kit.disc(GLOW, k * Transform3D(up, Vector3(-0.07, -0.0045, -0.045)), 0.006, _lit(InteriorPalette.AMBER, 1.8))
	kit.disc(GLOW, k * Transform3D(up, Vector3(0.07, -0.0045, -0.04)), 0.006, _lit(InteriorPalette.SKY, 1.8))

## A medkit: a trim case with a coral band and lid -- not a cross; that emblem
## is protected -- a gunmetal handle on top and a lit indicator. Designed at 0.3
## x 0.22 x 0.12.
static func medkit(kit: InteriorKit, size: Vector3) -> void:
	var k := _scale(size, Vector3(0.3, 0.22, 0.12))
	var gun := _c(InteriorPalette.GUNMETAL)
	kit.bevel_box(SOLID, k * _at(Vector3(0, -0.025, 0)), Vector3(0.3, 0.17, 0.12), 0.025, _c(InteriorPalette.TRIM))
	kit.box(SOLID, k * _at(Vector3(0, -0.025, 0)), Vector3(0.302, 0.035, 0.122), _c(InteriorPalette.CORAL))
	kit.box(SOLID, k * _at(Vector3(0, 0.03, 0)), Vector3(0.302, 0.006, 0.122), gun)
	# A coral lid, so a medkit reads as one from above too, and in the hand
	# either side of the fist.
	kit.box(SOLID, k * _at(Vector3(0, 0.061, 0)), Vector3(0.25, 0.004, 0.09), _c(InteriorPalette.CORAL))
	for x in [-0.06, 0.06]:
		kit.bevel_box(SOLID, k * _at(Vector3(x, 0.075, 0)), Vector3(0.02, 0.03, 0.024), 0.005, gun)
	kit.bevel_box(SOLID, k * _at(Vector3(0, 0.099, 0)), Vector3(0.14, 0.018, 0.024), 0.005, gun)
	kit.disc(GLOW, k * _at(Vector3(0.1, 0.035, 0.0605)), 0.01, _lit(InteriorPalette.SKY, 1.6))

## A ration tin: a trim can with a terracotta label and gunmetal rims and lid.
## Designed at 0.08 x 0.1 x 0.08.
static func ration_tin(kit: InteriorKit, size: Vector3) -> void:
	var k := _scale(size, Vector3(0.08, 0.1, 0.08))
	var gun := _c(InteriorPalette.GUNMETAL)
	kit.tube_x(SOLID, k * Transform3D(_ALONG_Y, Vector3.ZERO), 0.036, 0.09, _c(InteriorPalette.TRIM))
	kit.tube_x(SOLID, k * Transform3D(_ALONG_Y, Vector3.ZERO), 0.0365, 0.05, _c(InteriorPalette.BELT))
	for y in [-0.046, 0.046]:
		kit.tube_x(SOLID, k * Transform3D(_ALONG_Y, Vector3(0, y, 0)), 0.038, 0.008, gun)
	kit.disc(SOLID, k * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.05, 0)), 0.036, gun)
	kit.disc(SOLID, k * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, -0.05, 0)), 0.036, gun)

## A rock sample from the debris outside: three chunky grey lumps, and a
## cluster of short, faintly glowing lavender crystals nobody has identified
## yet. Designed at 0.16 x 0.12 x 0.14.
static func rock_sample(kit: InteriorKit, size: Vector3) -> void:
	var k := _scale(size, Vector3(0.16, 0.12, 0.14))
	var gun := _c(InteriorPalette.GUNMETAL)
	kit.bevel_box(SOLID, k * Transform3D(Basis.from_euler(Vector3(0.15, 0.4, 0.1)), Vector3(0, -0.01, 0)),
		Vector3(0.1, 0.07, 0.085), 0.02, gun)
	kit.bevel_box(SOLID, k * Transform3D(Basis.from_euler(Vector3(0.5, -0.3, 0.4)), Vector3(0.03, 0.015, -0.01)),
		Vector3(0.065, 0.045, 0.055), 0.015, _c(InteriorPalette.WALL_LOW))
	kit.bevel_box(SOLID, k * Transform3D(Basis.from_euler(Vector3(-0.3, 0.8, 0.2)), Vector3(-0.035, 0.0, 0.025)),
		Vector3(0.05, 0.04, 0.05), 0.012, gun)
	var crystal := _lit(InteriorPalette.LAVENDER, 2.0)
	for c in [[Vector3(-0.012, 0.02, 0.012), Vector3(0.5, 0.2, 0.6)], [Vector3(0.004, 0.024, 0.02), Vector3(-0.3, 0.9, -0.5)],
			[Vector3(-0.022, 0.016, 0.028), Vector3(0.2, -0.6, 1.1)], [Vector3(0.012, 0.018, 0.03), Vector3(0.9, 0.3, -0.2)]]:
		kit.bevel_box(GLOW, k * Transform3D(Basis.from_euler(c[1]), c[0]), Vector3(0.018, 0.024, 0.018), 0.005, crystal)

## A hand lamp pointing along -z: a gunmetal body, a trim head with a dark lens
## (HandLamp lights it), a terracotta grip band and a coral switch. Designed at
## 0.06 x 0.07 x 0.22.
static func hand_lamp(kit: InteriorKit, size: Vector3) -> void:
	var k := _scale(size, Vector3(0.06, 0.07, 0.22))
	var gun := _c(InteriorPalette.GUNMETAL)
	var trim := _c(InteriorPalette.TRIM)
	kit.tube_x(SOLID, k * Transform3D(_ALONG_Z, Vector3(0, 0, 0.03)), 0.022, 0.15, gun)
	kit.disc(SOLID, k * _at(Vector3(0, 0, 0.105)), 0.022, gun)
	kit.tube_x(SOLID, k * Transform3D(_ALONG_Z, Vector3(0, 0, -0.085)), 0.03, 0.05, trim)
	kit.annulus(SOLID, k * _at(Vector3(0, 0, -0.06)), 0.022, 0.03, trim)
	kit.disc(SOLID, k * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -0.1101)), 0.026,
		_c(InteriorPalette.SCREEN_BACK))
	kit.tube_x(SOLID, k * Transform3D(_ALONG_Z, Vector3(0, 0, 0.05)), 0.0235, 0.04, _c(InteriorPalette.BELT))
	kit.bevel_box(SOLID, k * _at(Vector3(0, 0.026, 0.0)), Vector3(0.012, 0.01, 0.022), 0.003, _c(InteriorPalette.CORAL))

## An emergency flare pointing along -z: a coral tube, a trim striker cap and
## band, and a dark tip that Flare lights. Designed at 0.04 x 0.04 x 0.26.
static func flare(kit: InteriorKit, size: Vector3) -> void:
	var k := _scale(size, Vector3(0.04, 0.04, 0.26))
	var trim := _c(InteriorPalette.TRIM)
	var gun := _c(InteriorPalette.GUNMETAL)
	kit.tube_x(SOLID, k * Transform3D(_ALONG_Z, Vector3(0, 0, 0.01)), 0.017, 0.2, _c(InteriorPalette.CORAL))
	kit.tube_x(SOLID, k * Transform3D(_ALONG_Z, Vector3(0, 0, 0.12)), 0.019, 0.02, trim)
	kit.disc(SOLID, k * _at(Vector3(0, 0, 0.13)), 0.019, trim)
	kit.tube_x(SOLID, k * Transform3D(_ALONG_Z, Vector3(0, 0, -0.105)), 0.012, 0.03, gun)
	kit.disc(SOLID, k * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -0.12)), 0.012, gun)
	kit.tube_x(SOLID, k * Transform3D(_ALONG_Z, Vector3(0, 0, 0.04)), 0.0175, 0.02, trim)

## A datapad lying face up: a gunmetal slab, a dark screen inset (Datapad
## turns it on), a trim home button and an amber power dot. Designed at 0.18 x
## 0.02 x 0.26.
static func datapad(kit: InteriorKit, size: Vector3) -> void:
	var k := _scale(size, Vector3(0.18, 0.02, 0.26))
	var up := Basis(Vector3.RIGHT, -PI * 0.5)
	kit.bevel_box(SOLID, k, Vector3(0.18, 0.016, 0.26), 0.006, _c(InteriorPalette.GUNMETAL))
	kit.box(SOLID, k * _at(Vector3(0, 0.009, -0.01)), Vector3(0.14, 0.002, 0.2), _c(InteriorPalette.SCREEN_BACK))
	kit.disc(SOLID, k * Transform3D(up, Vector3(0, 0.0081, 0.11)), 0.009, _c(InteriorPalette.TRIM))
	kit.disc(GLOW, k * Transform3D(up, Vector3(0.07, 0.0082, 0.115)), 0.004, _lit(InteriorPalette.AMBER, 1.8))

## A lump of rock broken off something bigger: three heavily bevelled blocks
## run together into one faceted lump, all taupe. Designed at 0.2 x 0.16 x
## 0.18.
static func rock_chunk(kit: InteriorKit, size: Vector3) -> void:
	var k := _scale(size, Vector3(0.2, 0.16, 0.18))
	var rock := _c(InteriorPalette.WALL_LOW)
	kit.bevel_box(SOLID, k * Transform3D(Basis.from_euler(Vector3(0.3, 0.5, 0.2)), Vector3(-0.004, -0.004, 0)),
		Vector3(0.16, 0.12, 0.14), 0.035, rock)
	kit.bevel_box(SOLID, k * Transform3D(Basis.from_euler(Vector3(-0.4, -0.3, 0.6)), Vector3(0.035, 0.022, -0.022)),
		Vector3(0.11, 0.08, 0.1), 0.028, rock)
	kit.bevel_box(SOLID, k * Transform3D(Basis.from_euler(Vector3(0.7, 0.9, -0.3)), Vector3(-0.045, 0.016, 0.032)),
		Vector3(0.08, 0.07, 0.08), 0.022, rock)

## A chunk of ice: a pale lump, more sharply faceted than rock, with a spur of
## crystal growing out of it. Designed at 0.2 x 0.18 x 0.2.
static func ice_chunk(kit: InteriorKit, size: Vector3) -> void:
	var k := _scale(size, Vector3(0.2, 0.18, 0.2))
	var ice := _c(InteriorPalette.ICE)
	kit.bevel_box(SOLID, k * Transform3D(Basis.from_euler(Vector3(0.6, 0.2, -0.4)), Vector3(0, -0.001, 0)),
		Vector3(0.14, 0.12, 0.14), 0.02, ice)
	kit.bevel_box(SOLID, k * Transform3D(Basis.from_euler(Vector3(0.3, 0.1, 0.5)), Vector3(0.03, 0.023, 0.02)),
		Vector3(0.05, 0.12, 0.05), 0.012, ice)
	kit.bevel_box(SOLID, k * Transform3D(Basis.from_euler(Vector3(-0.5, 0.8, 0.3)), Vector3(-0.04, -0.009, -0.03)),
		Vector3(0.09, 0.08, 0.09), 0.02, ice)

## A piece of torn-off plating: a cream plate with its end bent up, and the
## ship's terracotta stripe along it, torn off raggedly short of the bend.
## Designed at 0.5 x 0.04 x 0.35.
static func scrap_plate(kit: InteriorKit, size: Vector3) -> void:
	var k := _scale(size, Vector3(0.5, 0.04, 0.35))
	var trim := _c(InteriorPalette.TRIM)
	kit.bevel_box(SOLID, k * _at(Vector3(-0.085, -0.014, 0)), Vector3(0.33, 0.012, 0.35), 0.004, trim)
	var flap := 0.17
	var hinge := Transform3D(Basis(Vector3.BACK, deg_to_rad(9.0)), Vector3(0.08, -0.014, 0))
	kit.bevel_box(SOLID, k * hinge * _at(Vector3(flap * 0.5, 0, 0)), Vector3(flap, 0.012, 0.35), 0.004, trim)
	# Three strands of the stripe, each torn off at a different place.
	for strand in [[0.07, 0.02], [0.09, -0.04], [0.11, 0.05]]:
		var from := -0.245
		var to: float = strand[1]
		kit.box(SOLID, k * _at(Vector3((from + to) * 0.5, -0.007, strand[0])), Vector3(to - from, 0.002, 0.02),
			_c(InteriorPalette.BELT))

## A coil of wire: a chunky copper torus lying flat, held by two gunmetal
## ties. Designed at 0.2 x 0.08 x 0.2.
static func wire_coil(kit: InteriorKit, size: Vector3) -> void:
	var k := _scale(size, Vector3(0.2, 0.08, 0.2))
	var ring := 0.063
	var wire := 0.035
	_torus(kit, k, ring, wire, 12, 6, _c(InteriorPalette.COPPER))
	for turn in [0.4, 0.4 + PI]:
		var out := Vector3(cos(turn), 0, sin(turn))
		kit.bevel_box(SOLID, k * Transform3D(Basis(out, Vector3.UP, out.cross(Vector3.UP)), out * ring),
			Vector3(wire * 2.2, wire * 2.15, 0.02), 0.008, _c(InteriorPalette.GUNMETAL))

## The spare module's board, broken: snapped across the middle, both halves
## sagging from the crack and one twisted out of line, half its edge connector
## gone and both indicators dead. The spare module's own pieces at 1.3 times
## its scale. Designed at 0.25 x 0.06 x 0.18.
static func broken_module(kit: InteriorKit, size: Vector3) -> void:
	var k := _scale(size, Vector3(0.25, 0.06, 0.18)) \
		* Transform3D(Basis.from_scale(Vector3.ONE * 1.3), Vector3(0, 0.006, 0))
	var gun := _c(InteriorPalette.GUNMETAL)
	var olive := _c(InteriorPalette.OLIVE)
	var dead := _c(InteriorPalette.SCREEN_BACK)
	var up := Basis(Vector3.RIGHT, -PI * 0.5)
	var sag := deg_to_rad(8.0)
	# Each half hangs from the bottom of the crack.
	var crack := Vector3(0.005, -0.013, 0)
	var left := k * Transform3D(Basis(Vector3.BACK, sag), crack)
	var right := k * Transform3D(Basis(Vector3.UP, deg_to_rad(6.0)) * Basis(Vector3.BACK, -sag), crack)
	kit.bevel_box(SOLID, left * _at(Vector3(-0.0475, 0.004, 0)), Vector3(0.095, 0.008, 0.12), 0.002, olive)
	kit.bevel_box(SOLID, left * _at(Vector3(-0.045, 0.013, -0.02)), Vector3(0.05, 0.01, 0.04), 0.003, gun)
	kit.box(SOLID, left * _at(Vector3(-0.0425, 0.004, 0.055)), Vector3(0.075, 0.004, 0.012), _c(InteriorPalette.TRIM))
	kit.disc(SOLID, left * Transform3D(up, Vector3(-0.075, 0.0085, -0.045)), 0.006, dead)
	kit.bevel_box(SOLID, right * _at(Vector3(0.0425, 0.004, 0)), Vector3(0.085, 0.008, 0.12), 0.002, olive)
	kit.bevel_box(SOLID, right * _at(Vector3(0.045, 0.013, 0.02)), Vector3(0.03, 0.01, 0.03), 0.003, gun)
	kit.bevel_box(SOLID, right * _at(Vector3(0.012, 0.012, 0.03)), Vector3(0.02, 0.008, 0.05), 0.002, gun)
	kit.disc(SOLID, right * Transform3D(up, Vector3(0.065, 0.0085, -0.04)), 0.006, dead)

## A quantum shard: one six-sided crystal, pointed at both ends, all glow in
## the colour of QE, its facets lit by turns brighter and softer so its shape
## reads. Designed at 0.08 x 0.2 x 0.08.
static func quantum_shard(kit: InteriorKit, size: Vector3) -> void:
	var k := _scale(size, Vector3(0.08, 0.2, 0.08))
	var bright := _lit(InteriorPalette.QUANTUM, 2.2)
	var soft := _lit(InteriorPalette.QUANTUM, 1.4)
	var top := Vector3(0.004, 0.1, 0)
	var bottom := Vector3(-0.003, -0.1, 0.002)
	var high: Array[Vector3] = []
	var low: Array[Vector3] = []
	for i in 6:
		var a := TAU * i / 6.0
		var d := Vector3(cos(a), 0, sin(a)) * 0.037
		high.append(d + Vector3(0, 0.05, 0))
		low.append(d + Vector3(0, -0.055, 0))
	for i in 6:
		var j := (i + 1) % 6
		var side := bright if i % 2 == 0 else soft
		var end := soft if i % 2 == 0 else bright
		_facet(kit, k, [low[i], low[j], high[j], high[i]], side)
		_facet(kit, k, [high[i], high[j], top], end)
		_facet(kit, k, [low[j], low[i], bottom], end)

## A Limpet's husk (rock creatures spec §6.4): the shell half it leaves, a
## low faceted dome of eight sides in lavender, shaded by turns, its pale rim
## round a dim hollow. Solid, not lit. Designed at 0.14 x 0.08 x 0.14.
static func limpet_husk(kit: InteriorKit, size: Vector3) -> void:
	var k := _scale(size, Vector3(0.14, 0.08, 0.14))
	var sides := 8
	var light := _c(InteriorPalette.LAVENDER)
	var shade := _c(InteriorPalette.HOLO_DIM)
	# Rim, shoulder, crown: radius and height of each ring of the dome.
	var rings := [[0.068, -0.035], [0.058, -0.004], [0.036, 0.024], [0.016, 0.04]]
	var at: Array = []
	for r in rings:
		var ring: Array[Vector3] = []
		for i in sides:
			var a := TAU * (i + 0.5) / sides
			ring.append(Vector3(cos(a) * r[0], r[1], sin(a) * r[0]))
		at.append(ring)
	for j in 3:
		for i in sides:
			var n := (i + 1) % sides
			_facet(kit, k, [at[j][i], at[j][n], at[j + 1][n], at[j + 1][i]], light, SOLID)
	for i in sides:
		var n := (i + 1) % sides
		_facet(kit, k, [at[3][i], at[3][n], Vector3(0, 0.04, 0)], light, SOLID)
	# The open side: a pale rim, and the dim hollow set a little in.
	kit.annulus(SOLID, k * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, -0.035, 0)), 0.056, 0.068,
		_c(InteriorPalette.TRIM))
	kit.disc(SOLID, k * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, -0.03, 0)), 0.056, shade)

## A Delver's grit (rock creatures spec §5.4): a crumb of three lavender crystal
## splinters, one upright and two leaning out, each a four-sided point with its
## faces shaded by turns. Solid, not lit. Designed at 0.09 x 0.07 x 0.09.
static func crystal_grit(kit: InteriorKit, size: Vector3) -> void:
	var k := _scale(size, Vector3(0.09, 0.07, 0.09))
	var light := _c(InteriorPalette.LAVENDER)
	var shade := _c(InteriorPalette.HOLO_DIM)
	# Base point, lean (the way its tip goes), radius, length.
	var splinters := [
		[Vector3(0.005, -0.035, 0.0), Vector3(0.0, 1.0, 0.0), 0.014, 0.07],
		[Vector3(-0.026, -0.035, 0.008), Vector3(-0.45, 1.0, 0.1), 0.012, 0.045],
		[Vector3(0.022, -0.035, -0.02), Vector3(0.3, 1.0, -0.5), 0.01, 0.04],
	]
	for s in splinters:
		_splinter(kit, k, s[0], (s[1] as Vector3).normalized(), s[2], s[3], light, shade)

## One crystal splinter for crystal_grit: a four-sided prism from `base` along
## `axis`, narrowing over its last third to a point, its faces alternately
## `light` and `shade`.
static func _splinter(kit: InteriorKit, k: Transform3D, base: Vector3, axis: Vector3, radius: float,
		length: float, light: Color, shade: Color) -> void:
	var u := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.9 else Vector3.BACK).normalized()
	var v := axis.cross(u)
	var foot: Array[Vector3] = []
	var neck: Array[Vector3] = []
	for i in 4:
		var turn := u * cos(TAU * (i + 0.5) / 4.0) + v * sin(TAU * (i + 0.5) / 4.0)
		foot.append(k * (base + turn * radius))
		neck.append(k * (base + axis * length * 0.66 + turn * radius * 0.8))
	var tip := k * (base + axis * length)
	var inside := k * (base + axis * length * 0.4)
	for i in 4:
		var j := (i + 1) % 4
		var colour := light if i % 2 == 0 else shade
		var side := (foot[j] - foot[i]).cross(neck[i] - foot[i]).normalized()
		if side.dot((foot[i] + foot[j]) * 0.5 - inside) < 0.0:
			side = -side
		kit.quad(SOLID, foot[i], foot[j], neck[j], neck[i], side, colour)
		var cap := (neck[j] - neck[i]).cross(tip - neck[i]).normalized()
		if cap.dot((neck[i] + neck[j] + tip) / 3.0 - inside) < 0.0:
			cap = -cap
		kit.tri(SOLID, neck[i], neck[j], tip, cap, light if i % 2 == 1 else shade)

## One flat facet of a solid round the origin, a triangle or a quad, facing
## away from it: glowing, unless `batch` says otherwise.
static func _facet(kit: InteriorKit, k: Transform3D, points: Array, colour: Color, batch := GLOW) -> void:
	var p: Array[Vector3] = []
	for q: Vector3 in points:
		p.append(k * q)
	var n := (p[1] - p[0]).cross(p[2] - p[0]).normalized()
	if n.dot(p[0] - k.origin) < 0.0:
		n = -n
	if p.size() == 4:
		kit.quad(batch, p[0], p[1], p[2], p[3], n, colour)
	else:
		kit.tri(batch, p[0], p[1], p[2], n, colour)

## A faceted torus lying flat in `k`'s xz plane: `ring` from the centre to the
## middle of the tube, `tube` the tube's radius, in `sides` straight pieces of
## `facets` faces each.
static func _torus(kit: InteriorKit, k: Transform3D, ring: float, tube: float, sides: int, facets: int,
		colour: Color) -> void:
	for i in sides:
		var a := [TAU * i / sides, TAU * (i + 1) / sides]
		var mid_out := Vector3(cos((a[0] + a[1]) * 0.5), 0, sin((a[0] + a[1]) * 0.5))
		for j in facets:
			var b := [TAU * j / facets, TAU * (j + 1) / facets]
			var p: Array[Vector3] = []
			for c in [[0, 0], [1, 0], [1, 1], [0, 1]]:
				var out := Vector3(cos(a[c[0]]), 0, sin(a[c[0]]))
				p.append(k * (out * (ring + tube * cos(b[c[1]])) + Vector3.UP * tube * sin(b[c[1]])))
			var mid: float = (b[0] + b[1]) * 0.5
			var n := (k.basis * (mid_out * cos(mid) + Vector3.UP * sin(mid))).normalized()
			kit.quad(SOLID, p[0], p[1], p[2], p[3], n, colour)

# --- the Wadees' things (Wadoo spec §7): their own colours, WadeePalette --------

## A sun cell for Halla's pump: a column of glowing sunglass in a bronze cage, two
## caps, four bars and a loop on top to lift it by. Designed at 0.2 x 0.28 x 0.2.
static func sun_cell(kit: InteriorKit, size: Vector3) -> void:
	var k := _scale(size, Vector3(0.2, 0.28, 0.2))
	var bronze := _c(WadeePalette.BRONZE)
	kit.tube_x(GLOW, k * Transform3D(_ALONG_Y, Vector3(0, -0.01, 0)), 0.068, 0.19, _lit(WadeePalette.SUNGLASS, 1.6))
	for y in [-0.11, 0.09]:
		kit.tube_x(SOLID, k * Transform3D(_ALONG_Y, Vector3(0, y, 0)), 0.09, 0.03, bronze)
	for i in 4:
		var d := Vector3(cos(TAU * (i + 0.5) / 4.0), 0, sin(TAU * (i + 0.5) / 4.0)) * 0.08
		kit.tube_between(SOLID, k * (d + Vector3(0, -0.1, 0)), k * (d + Vector3(0, 0.1, 0)), 0.009, bronze)
	_torus(kit, k * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.11, 0)), 0.022, 0.006, 10, 4, bronze)

## Lio's armlet: a bronze band with a water stone (turquoise) set on its outside.
## Designed at 0.1 x 0.04 x 0.1.
static func armlet(kit: InteriorKit, size: Vector3) -> void:
	var k := _scale(size, Vector3(0.1, 0.04, 0.1))
	_torus(kit, k, 0.036, 0.01, 14, 4, _c(WadeePalette.BRONZE))
	kit.bevel_box(SOLID, k * _at(Vector3(0.042, 0, 0)), Vector3(0.014, 0.024, 0.024), 0.005, _c(WadeePalette.TURQUOISE))

## A sun-lily: a green stem with two leaves and six pale petals round a glowing
## heart. Designed at 0.14 x 0.32 x 0.14.
static func sun_lily(kit: InteriorKit, size: Vector3) -> void:
	var k := _scale(size, Vector3(0.14, 0.32, 0.14))
	var green := _c(OasisPalette.CROP_GREEN)
	kit.tube_between(SOLID, k * Vector3(0, -0.16, 0), k * Vector3(0, 0.07, 0), 0.008, green)
	for side in [-1.0, 1.0]:
		var leaf := Basis(Vector3.BACK, side * 0.6)
		kit.bevel_box(SOLID, k * Transform3D(leaf, Vector3(side * 0.03, -0.08, 0)), Vector3(0.016, 0.1, 0.006), 0.003, green)
	for i in 6:
		var turn := TAU * i / 6.0
		var b := Basis(Vector3.UP, turn) * Basis(Vector3.BACK, -0.75)
		var at := Vector3(cos(-turn), 0, sin(-turn)) * 0.03 + Vector3(0, 0.1, 0)
		kit.bevel_box(SOLID, k * Transform3D(b, at), Vector3(0.016, 0.07, 0.03), 0.006, _c(WadeePalette.LILY))
	kit.bevel_box(GLOW, k * _at(Vector3(0, 0.08, 0)), Vector3(0.026, 0.03, 0.026), 0.008, _lit(WadeePalette.SUNGLASS, 1.4))

## Edelweiss (Kerzental: what grows near Kindl's summits, a gift to its people): a stem, two grey-green leaves
## and a flat star of woolly cream bracts round a gold heart. Designed at 0.1 x 0.22 x 0.1.
static func edelweiss(kit: InteriorKit, size: Vector3) -> void:
	var k := _scale(size, Vector3(0.1, 0.22, 0.1))
	var green := _c(KerzentalPalette.GARLAND)
	kit.tube_between(SOLID, k * Vector3(0, -0.11, 0), k * Vector3(0, 0.05, 0), 0.006, green)
	for side in [-1.0, 1.0]:
		var leaf := Basis(Vector3.BACK, side * 0.8)
		kit.bevel_box(SOLID, k * Transform3D(leaf, Vector3(side * 0.02, -0.06, 0)), Vector3(0.012, 0.06, 0.004), 0.002, green)
	for i in 7:
		var turn := TAU * i / 7.0
		var b := Basis(Vector3.UP, turn) * Basis(Vector3.BACK, -1.35)
		var at := Vector3(cos(-turn), 0, sin(-turn)) * 0.026 + Vector3(0, 0.07, 0)
		kit.bevel_box(SOLID, k * Transform3D(b, at), Vector3(0.008, 0.04, 0.016), 0.003, _c(KerzentalPalette.STEAM_SOLID))
	kit.bevel_box(SOLID, k * _at(Vector3(0, 0.075, 0)), Vector3(0.014, 0.012, 0.014), 0.004, _c(KerzentalPalette.GOLD))

## A haunch of venison (what a hunter brings home): a rounded red-brown joint with the bone out of its narrow end.
## Designed at 0.34 x 0.15 x 0.15, long along x.
static func venison(kit: InteriorKit, size: Vector3) -> void:
	var k := _scale(size, Vector3(0.34, 0.15, 0.15))
	kit.bevel_box(SOLID, k * _at(Vector3(-0.05, 0, 0)), Vector3(0.1, 0.065, 0.065), 0.03, _c(KerzentalPalette.TILE))
	kit.bevel_box(SOLID, k * _at(Vector3(-0.07, 0.02, 0)), Vector3(0.07, 0.04, 0.05), 0.02, _c(KerzentalPalette.TILE.lightened(0.12)))
	kit.tube_between(SOLID, k * Vector3(0.04, 0, 0), k * Vector3(0.155, 0, 0), 0.012, _c(KerzentalPalette.STEAM_SOLID))
	kit.bevel_box(SOLID, k * _at(Vector3(0.16, 0, 0)), Vector3(0.012, 0.022, 0.022), 0.006, _c(KerzentalPalette.STEAM_SOLID))

## A Krampus's belt bell (docs/superpowers/specs/2026-12-17-krampus-design.md §6, what a killed stalker leaves): a
## small brass bell, a dome that flares at the lip, with a ring to hang it by on a twist of rope and a clapper
## inside. Designed at 0.1 x 0.12 x 0.1, its mouth down.
static func bell(kit: InteriorKit, size: Vector3) -> void:
	var k := _scale(size, Vector3(0.1, 0.12, 0.1))
	var brass := _c(KrampusPalette.COLOURS[KrampusPalette.BRASS])
	var rope := _c(KrampusPalette.COLOURS[KrampusPalette.ROPE])
	kit.tube_between(SOLID, k * Vector3(0, 0.02, 0), k * Vector3(0, 0.032, 0), 0.022, brass)
	kit.tube_between(SOLID, k * Vector3(0, -0.005, 0), k * Vector3(0, 0.015, 0), 0.034, brass)
	kit.tube_between(SOLID, k * Vector3(0, -0.033, 0), k * Vector3(0, 0.0, 0), 0.043, brass)
	kit.tube_between(SOLID, k * Vector3(0, -0.036, 0), k * Vector3(0, -0.03, 0), 0.047, brass.darkened(0.15))
	kit.bevel_box(SOLID, k * _at(Vector3(0, -0.052, 0)), Vector3(0.014, 0.014, 0.014), 0.004, brass.darkened(0.3))
	kit.tube_between(SOLID, k * Vector3(0, 0.04, 0), k * Vector3(0, 0.05, 0), 0.007, rope)
	kit.bevel_box(SOLID, k * _at(Vector3(0, 0.055, 0)), Vector3(0.01, 0.008, 0.01), 0.003, rope)

## The queen's sun-rod (Wadoo spec §8): a short bronze sunstaff along -z, a
## leather-wrapped grip at the back, a bronze collar and a glowing sunglass head
## in a cage of three bronze prongs at the front. With the charm, a water stone
## (turquoise) is bound under the collar. Designed at 0.05 x 0.07 x 0.62.
static func sun_rod(kit: InteriorKit, size: Vector3, charm: bool) -> void:
	var k := _scale(size, Vector3(0.05, 0.07, 0.62))
	var bronze := _c(WadeePalette.BRONZE)
	var leather := _c(WadeePalette.LEATHER)
	kit.tube_between(SOLID, k * Vector3(0, 0, 0.3), k * Vector3(0, 0, -0.23), 0.011, bronze)
	kit.tube_between(SOLID, k * Vector3(0, 0, 0.27), k * Vector3(0, 0, 0.1), 0.016, leather)
	kit.tube_between(SOLID, k * Vector3(0, 0, -0.2), k * Vector3(0, 0, -0.235), 0.02, bronze)
	kit.bevel_box(GLOW, k * _at(Vector3(0, 0, -0.27)), Vector3(0.036, 0.046, 0.06), 0.012,
		_lit(WadeePalette.SUNGLASS, 2.0))
	for i in 3:
		var d := Vector3(cos(TAU * i / 3.0 + PI * 0.5), sin(TAU * i / 3.0 + PI * 0.5), 0) * 0.026
		kit.tube_between(SOLID, k * (d + Vector3(0, 0, -0.235)), k * (d * 0.6 + Vector3(0, 0, -0.305)), 0.004, bronze)
	kit.bevel_box(SOLID, k * _at(Vector3(0, 0, 0.305)), Vector3(0.03, 0.03, 0.02), 0.008, bronze)
	if charm:
		kit.bevel_box(SOLID, k * _at(Vector3(0, -0.024, -0.175)), Vector3(0.022, 0.018, 0.026), 0.006,
			_c(WadeePalette.TURQUOISE))
		kit.tube_between(SOLID, k * Vector3(0, 0, -0.165), k * Vector3(0, 0, -0.185), 0.0135, leather)

## A salvage item's glint (spec §10.4), a child of its look: a warm diamond
## flashing for GLINT_FLASH every 2-4 s, as if the item caught the sun. An
## unshaded billboard quad in LIGHT_WARM on the world's layer, a few pixels
## across at any distance, faded out by its visibility range between 50 and
## 60 m. `variety` (0..1) seeds how often it flashes and where in that it
## starts, so a cloud's items flash apart.
static func glint(parent: Node3D, variety: float) -> Glint:
	var g := Glint.new()
	g.name = "Glint"
	g.mesh = _glint_quad()
	g.material_override = _glint_look()
	g.layers = GLINT_LAYER
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Godot fades a range's end out from (end - margin) to (end + margin).
	g.visibility_range_end = (GLINT_FADE.x + GLINT_FADE.y) * 0.5
	g.visibility_range_end_margin = (GLINT_FADE.y - GLINT_FADE.x) * 0.5
	g.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	# Drawn bigger and nearer than the quad's own bounds say: never culled
	# while it still shows.
	g.extra_cull_margin = GLINT_FADE.y * (GLINT_LIFT + GLINT_SIZE)
	g.period = lerpf(GLINT_EVERY.x, GLINT_EVERY.y, fposmod(variety * 7.919, 1.0))
	g.advance(fposmod(variety * 3.301, 1.0) * g.period)
	parent.add_child(g)
	return g

## Lit for GLINT_FLASH at the start of every `period` seconds. Salvage counts
## its own time. A Glinter's glint (rock creatures spec §4.2) is read off the
## clock instead, through `clock_phase`, so a nest's Glinters flash together
## whenever each was built.
class Glint extends MeshInstance3D:
	var period := 3.0
	## null: this glint counts its own time (salvage). A float: it is lit while
	## the engine's clock, seconds, plus this falls in the first GLINT_FLASH of
	## a period.
	var clock_phase: Variant = null
	var _t := 0.0

	func _process(delta: float) -> void:
		if clock_phase is float:
			visible = lit_at(Time.get_ticks_msec() / 1000.0)
			return
		advance(delta)

	func advance(delta: float) -> void:
		_t = fposmod(_t + delta, period)
		visible = _t < GLINT_FLASH

	## Whether a clocked glint is lit at clock time `seconds`.
	func lit_at(seconds: float) -> bool:
		var phase: float = clock_phase if clock_phase is float else 0.0
		return fposmod(seconds + phase, period) < GLINT_FLASH

## One diamond, GLINT_LIFT toward the viewer, shared by every glint.
static func _glint_quad() -> ArrayMesh:
	if _glint_mesh == null:
		var h := GLINT_SIZE * 0.5
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(0, h, GLINT_LIFT), Vector3(h, 0, GLINT_LIFT),
			Vector3(0, -h, GLINT_LIFT), Vector3(-h, 0, GLINT_LIFT)])
		arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
		arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
		_glint_mesh = ArrayMesh.new()
		_glint_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return _glint_mesh

## Built in and unshaded, facing the camera and the same size on screen at
## any distance: no new shader (style guide §2.5).
static func _glint_look() -> StandardMaterial3D:
	if _glint_material == null:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = InteriorPalette.LIGHT_WARM
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.fixed_size = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.disable_fog = true
		_glint_material = m
	return _glint_material

## Scales a look designed at `designed` to `size`.
static func _scale(size: Vector3, designed: Vector3) -> Transform3D:
	return Transform3D(Basis.from_scale(size / designed), Vector3.ZERO)

static func _at(offset: Vector3) -> Transform3D:
	return InteriorKit.at(offset)

static func _c(color: Color) -> Color:
	return InteriorKit.solid(color)

static func _lit(color: Color, energy: float) -> Color:
	return InteriorKit.lit(color, energy)
