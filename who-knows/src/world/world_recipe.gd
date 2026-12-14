class_name WorldRecipe
extends RefCounted

## What a seed decides about one world, a planet or a moon
## (docs/superpowers/specs/2026-09-23-planetfall-design.md §5.2; the system
## skeleton spec §4.1). Pure: no nodes, any thread, the same on every machine.
## Each field draws from its own sub-seed (WorldSeed), so a field added later
## never changes the others.
##
## Built by the system skeleton ahead of Planetfall, which adds terrain,
## boulders and sites under sub-seeds of their own.
##
## DUNES is the one archetype the terrain draw never reaches: a planet with air
## becomes a desert by its own roll (DESERT_SHARE, sub-seed "desert"), so every
## other world keeps the archetype and palette it always had. SNOW (the snow moon
## spec §7.1) is never drawn either: only a design's `archetype` tweak gives it.

enum Kind { PLANET, MOON }
enum Archetype { CRATERED, ROLLING, RIDGED, MESA, DUNES, SNOW }
enum Atmosphere { NONE, THIN, THICK }

## Part of a world's identity: bumped whenever a seed's world changes.
## 3: a quarter of planets with air became deserts (desert world spec §7.4).
## 4: desert worlds get a plan, so their ground may change (wadis land spec).
## 5: WADIS is 27.5 km across with mountain country, so its stored places moved
## (the smaller WADIS spec §5; OldWadisSave).
const GENERATOR_VERSION := 5
## The archetypes the terrain draw can pick: all but DUNES and SNOW.
const DRAWN_ARCHETYPES := 4
## The share of planets with air that are deserts.
const DESERT_SHARE := 0.25
## Radius, metres, by kind: uniform. Worlds you fly down into, not balls you
## orbit (the world scale spec §3.1).
const RADIUS: Array[Vector2] = [Vector2(15000.0, 60000.0), Vector2(4000.0, 15000.0)]
## Surface gravity, m/s2, by kind: capped so every library ship lifts off the
## heaviest planet with ShipRules.LIFT_MARGIN to spare (the desert world spec
## §5.4); the starter's two-way vertical is 9.5 m/s2.
const GRAVITY: Array[Vector2] = [Vector2(2.0, 7.0), Vector2(1.0, 4.0)]
## Where the air ends, as a share of the rolled radius (scale_m) above the surface, by Atmosphere
## (NONE / THIN / THICK): the "ground" the gravity hold stops at.
const AIR_TOP: Array[float] = [0.15, 0.12, 0.20]
## Peak-to-trough terrain, as a share of radius, and never more than
## RELIEF_MAX metres: real mountains to fly between. A design's `relief` tweak
## may set any relief up to RELIEF_MAX (SystemDesign).
const RELIEF := Vector2(0.01, 0.025)
const RELIEF_MAX := 1200.0
## Atmosphere weights, NONE / THIN / THICK, by kind: moons are mostly bare.
const ATMOSPHERE_WEIGHTS := [[0.40, 0.35, 0.25], [0.80, 0.20, 0.0]]
## A world's well reaches this many radii: its edge is a radius above the
## ground (the world scale spec §3.1).
const WELL_RADII := 2.0

var seed: int
var kind: Kind
var name: String
var radius_m: float
## The radius the seed rolled, before a design's tweak (SystemDesign.apply_to
## sets it before its "radius" overrides radius_m): radius_m when nothing
## overrides it. A kept disc's ground is drawn as on a world this size, so it
## stays the same metres east and north of its place (WorldTerrain; the smaller
## WADIS spec §5, §9). 0 on a recipe made by hand, read as radius_m.
var ground_radius_m: float
## The design's stamps placed on a world of ground_radius_m, as `stamps` are on
## one of radius_m: a kept disc's own (WorldTerrain). Empty when the radius was
## not tweaked.
var ground_stamps: Array[TerrainStamp] = []
var surface_gravity: float
var archetype: Archetype
var relief_m: float
## Seconds in this world's day, or 0 for no clock: only a design's `day_seconds` tweak sets it, so no rolled
## world has one and the light stays fixed (the day and night design, §1).
var day_seconds: float
## An index into SpacePalette.WORLDS.
var palette: int
var atmosphere: Atmosphere
## Hand-made shapes in the ground (TerrainStamp), in the order they apply, outer
## first. Empty unless a design fills it; read-only once built, since every
## thread's terrain reads it.
var stamps: Array[TerrainStamp] = []
## The design's `plan` section, raw (SystemDesign): dial pins, `keep` and `pins`.
var plan_pins := {}
## Discs where the ground stays as it always was: {"place", "dir", "radius", "blend"}.
var keeps: Array[Dictionary] = []
## Every designed place's unit direction, by place id.
var pin_places := {}
## False: a desert draws its old ground everywhere, as inside a kept disc.
var planned := true

var _plan_lock := Mutex.new()
var _plan: WorldPlan

static func from_seed(p_seed: int, p_kind := Kind.PLANET) -> WorldRecipe:
	var r := WorldRecipe.new()
	r.seed = p_seed
	r.kind = p_kind
	r.name = WorldNames.world(WorldSeed.rng(p_seed, &"name"))
	var size := WorldSeed.rng(p_seed, &"size")
	r.radius_m = size.randf_range(RADIUS[p_kind].x, RADIUS[p_kind].y)
	r.ground_radius_m = r.radius_m
	r.surface_gravity = WorldSeed.rng(p_seed, &"gravity").randf_range(GRAVITY[p_kind].x, GRAVITY[p_kind].y)
	var terrain := WorldSeed.rng(p_seed, &"terrain")
	r.archetype = terrain.randi_range(0, DRAWN_ARCHETYPES - 1) as Archetype
	r.relief_m = minf(r.radius_m * terrain.randf_range(RELIEF.x, RELIEF.y), RELIEF_MAX)
	r.palette = WorldSeed.rng(p_seed, &"palette").randi_range(0, SpacePalette.DRAWN_PALETTES - 1)
	r.atmosphere = WorldSeed.rng(p_seed, &"atmosphere").rand_weighted(PackedFloat32Array(ATMOSPHERE_WEIGHTS[p_kind])) as Atmosphere
	if p_kind == Kind.PLANET and r.atmosphere != Atmosphere.NONE \
			and WorldSeed.rng(p_seed, &"desert").randf() < DESERT_SHARE:
		r.archetype = Archetype.DUNES
		r.palette = SpacePalette.DESERT_PALETTE
	return r

func is_desert() -> bool:
	return archetype == Archetype.DUNES

## This world as the seed rolled its size: ground_radius_m across, with
## ground_stamps, drawn as it always was (no plan). What a kept disc's ground is
## read from when a tweak changed the radius (WorldTerrain). A new recipe each
## call, sharing only what is read-only once built.
func ground_recipe() -> WorldRecipe:
	var r := WorldRecipe.new()
	r.seed = seed
	r.kind = kind
	r.name = name
	r.radius_m = ground_radius_m
	r.ground_radius_m = ground_radius_m
	r.surface_gravity = surface_gravity
	r.archetype = archetype
	r.relief_m = relief_m
	r.day_seconds = day_seconds
	r.palette = palette
	r.atmosphere = atmosphere
	r.stamps = ground_stamps
	r.pin_places = pin_places
	r.planned = false
	return r

## This world's plan: null unless it is a planned desert. Built on the first
## call, from any thread; every later call returns the same object.
func plan() -> WorldPlan:
	if not is_desert() or not planned:
		return null
	_plan_lock.lock()
	if _plan == null:
		_plan = WorldPlan.build(self)
	var out := _plan
	_plan_lock.unlock()
	return out

## The places this world's plan makes for itself: the wild oases (WorldPlan.wild),
## best site first, then the canyon groves (WorldPlan.groves); empty when it has
## no plan. They are copies, on the body `body_id`, with the
## body in the id (the plan's `wild_0` is `wild_p3_0` here), so ids stay unique
## across a system's desert worlds and the same every run (the hands' `taken`
## is saved by place id), and the built plan is never written.
func generated_places(body_id: StringName) -> Array[PlaceDesign]:
	var out: Array[PlaceDesign] = []
	var p := plan()
	if p == null:
		return out
	for o: Dictionary in p.wild:
		var made: PlaceDesign = o["place"]
		var place := PlaceDesign.new()
		place.id = StringName(String(made.id).replace("wild_", "wild_%s_" % body_id))
		place.name = made.name
		place.body_id = body_id
		place.lat = made.lat
		place.lon = made.lon
		place.heading = made.heading
		place.beacon = made.beacon
		place.generated_layout = made.generated_layout
		out.append(place)
	for g: Dictionary in p.groves:
		var made: PlaceDesign = g["place"]
		var place := PlaceDesign.new()
		place.id = StringName(String(made.id).replace("grove_", "grove_%s_" % body_id))
		place.name = made.name
		place.body_id = body_id
		place.lat = made.lat
		place.lon = made.lon
		place.heading = made.heading
		place.beacon = made.beacon
		place.generated_layout = made.generated_layout
		place.load_within = made.load_within
		out.append(place)
	return out

## Starts building this world's plan on a worker thread, and returns the task
## to wait on (WorkerThreadPool.wait_for_task_completion), or -1 when there is
## nothing to start: not a planned desert, or its plan is already built. The
## build is plan() itself, so a caller arriving mid-build waits on the lock and
## gets the same object, and nothing is built twice. Whoever starts a task waits
## for it before the world can be freed.
func start_plan() -> int:
	if not is_desert() or not planned:
		return -1
	_plan_lock.lock()
	var built := _plan != null
	_plan_lock.unlock()
	if built:
		return -1
	return WorkerThreadPool.add_task(plan, false, "world plan")

## The radius this world's air and well are sized by: the one the seed rolled
## (ground_radius_m), so a design that changes the ground's radius leaves its
## gravity, air and orbit as they are (the smaller WADIS spec §5). radius_m on
## a recipe made by hand.
func scale_m() -> float:
	return ground_radius_m if ground_radius_m > 0.0 else radius_m

## Metres above `radius_m` where this world's air ends: below it gravity holds
## the avatar, loose items and NPCs (the desert world spec §5.1, §6.1). Ships
## feel the whole well, out to well_radius(). Sized by scale_m().
func air_top() -> float:
	return scale_m() * AIR_TOP[atmosphere]

## How much air a world holds at its ground, by Atmosphere: none, thin, thick
## (the desert world spec §6.1, call 1).
const AIR_GROUND: Array[float] = [0.0, 0.35, 1.0]

## How thick the air is `altitude` metres over the ground, 0 to 1. This is the
## one place air is worked out (spec §6.1, call 1): the ground's value falls
## to nothing at air_top() as the square of the way up, so it thins faster
## near the ground. Thin air tops out at 0.35, not 1.
func air_at(altitude: float) -> float:
	var s := clampf(1.0 - altitude / air_top(), 0.0, 1.0)
	return AIR_GROUND[atmosphere] * s * s

## Where this world's well ends, metres from its centre: WELL_RADII of
## scale_m(), so it stays where the seed put it whatever a design does to the
## ground's radius.
func well_radius() -> float:
	return scale_m() * WELL_RADII
