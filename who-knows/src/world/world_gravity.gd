class_name WorldGravity
extends RefCounted

## What pulls where (desert-world spec §5.1). This is the one source: the
## flight computer, the avatar, loose items and the hostile pilot all ask it,
## and interiors never do. Only a world pulls (a body with a recipe); the
## star does not. A ring is not ground: inside a well but far above the air
## top, so a ship there feels the pull and nothing on foot does.
##
## The statics take a [UniversePoint]; the instance takes engine positions and
## converts them through the [Universe], so it survives the floating origin.

var system: SystemRecipe
var universe: Universe
var whereabouts: Whereabouts

func setup(p_system: SystemRecipe, p_universe: Universe, p_whereabouts: Whereabouts) -> void:
	system = p_system
	universe = p_universe
	whereabouts = p_whereabouts

## m/s², toward the well's centre: surface_gravity × (R / max(r, R))² inside a
## world's well; zero outside every well and in the star's.
static func vector(sys: SystemRecipe, u: UniversePoint) -> Vector3:
	var b := _world_at(sys, u)
	if b == null:
		return Vector3.ZERO
	var to_centre := b.point.minus(u)
	var r := to_centre.length()
	if r < 0.0001:
		return Vector3.ZERO
	var k := b.radius / maxf(r, b.radius)
	return to_centre / r * b.recipe.surface_gravity * k * k

## In a world's well and below its air top: where feet, loose items and NPCs
## feel gravity.
static func on_world(sys: SystemRecipe, u: UniversePoint) -> bool:
	var b := _world_at(sys, u)
	if b == null:
		return false
	return u.minus(b.point).length() - b.radius < b.recipe.air_top()

## The world whose well holds `u`, or null (the star's well counts as null).
static func _world_at(sys: SystemRecipe, u: UniversePoint) -> SystemBody:
	for b in sys.bodies:
		if b.recipe != null and u.minus(b.point).length() <= b.well_radius:
			return b
	return null

## The world whose well holds engine point `p`; null outside every well, and
## null before setup() (no system or universe yet), so the air and drag that
## ask it every frame read none instead of crashing.
func body_at(p: Vector3) -> SystemBody:
	if system == null or universe == null:
		return null
	return _world_at(system, universe.to_universe(p))

func at(p: Vector3) -> Vector3:
	return vector(system, universe.to_universe(p))

func on_world_at(p: Vector3) -> bool:
	return on_world(system, universe.to_universe(p))

## Away from the centre; zero outside a world's well.
func up_at(p: Vector3) -> Vector3:
	var u := universe.to_universe(p)
	var b := _world_at(system, u)
	if b == null:
		return Vector3.ZERO
	return u.minus(b.point).normalized()

## Over the surface, as [method Whereabouts.altitude] reads it: the water over a
## sea, the ground elsewhere (the wadis land spec §7.3). What flies asks this:
## the speed limit, the air, the landing aid, the hostile pilot. INF outside a
## world's well.
func altitude_at(p: Vector3) -> float:
	var u := universe.to_universe(p)
	var b := _world_at(system, u)
	if b == null:
		return INF
	var local := u.minus(b.point)
	var t := whereabouts.terrain_of(b) if whereabouts != null else null
	return t.surface_altitude_of(local) if t != null else local.length() - b.radius

## Over the ground, under any water: what stands on it asks this (loose items).
## On a world with no sea it is altitude_at's.
func ground_altitude_at(p: Vector3) -> float:
	var u := universe.to_universe(p)
	var b := _world_at(system, u)
	if b == null:
		return INF
	var local := u.minus(b.point)
	var t := whereabouts.terrain_of(b) if whereabouts != null else null
	return t.altitude_of(local) if t != null else local.length() - b.radius

## The sea at `p` (the wadis land spec §7.3), in one lookup of the ground:
## x is the depth of the water over the ground under it, m (0 where there is no
## sea, on a world with none and outside every well), y how far `p` is over the
## water's surface, m (negative under it; 0 where there is no sea). What stands
## in the sea asks this (SeaWater).
func sea_at(p: Vector3) -> Vector2:
	if system == null or universe == null:
		return Vector2.ZERO
	var u := universe.to_universe(p)
	var b := _world_at(system, u)
	if b == null:
		return Vector2.ZERO
	var t := whereabouts.terrain_of(b) if whereabouts != null else null
	if t == null or t.sea_level == -INF:
		return Vector2.ZERO
	var local := u.minus(b.point)
	if local.is_zero_approx():
		return Vector2.ZERO
	var ground := t.height_at(local)
	return Vector2(maxf(t.sea_level - ground, 0.0), local.length() - (t.radius + maxf(ground, t.sea_level)))

## Over the ground the collision has (TerrainChunkData.solid_altitude_of: the
## finest chunk's triangle under `p`), which at a mesa's or a tower's lip sits
## metres under the analytic ground altitude_at reads (final review I1); INF
## outside a world's well. Before setup(), altitude_at's.
func solid_altitude_at(p: Vector3) -> float:
	if system == null or universe == null:
		return altitude_at(p)
	var u := universe.to_universe(p)
	var b := _world_at(system, u)
	if b == null:
		return INF
	var local := u.minus(b.point)
	var t := whereabouts.terrain_of(b) if whereabouts != null else null
	return TerrainChunkData.solid_altitude_of(t, local) if t != null else local.length() - b.radius

## The drawn ground (WorldSurface) of the world whose well holds `p`, or
## null: outside every well, before setup(), or while that world is drawn
## far off.
func surface_at(p: Vector3) -> WorldSurface:
	var b := body_at(p)
	return whereabouts.surface_of(b) if b != null and whereabouts != null else null

## How thick the air is at `p`, 0 to 1; 0 outside a world's well (spec §6.1).
func air_at(p: Vector3) -> float:
	var b := body_at(p)
	return b.recipe.air_at(altitude_at(p)) if b != null else 0.0

func surface_gravity_at(p: Vector3) -> float:
	var b := _world_at(system, universe.to_universe(p))
	return b.recipe.surface_gravity if b != null else 0.0

## Air drag's constant (desert-world spec §6.5): an acceleration of
## DRAG_K x air x |v| x v against the velocity. The spec's two targets pull
## apart: 120 to 20 m/s in 30 s in thick air wants 1/720, and that caps the
## starter's unboosted top speed near thick ground at about 101 m/s
## (sqrt(14.2 x 720)); higher up the cap fades with the air. This is the
## number to tune.
const DRAG_K := 1.0 / 720.0

## m/s², against `v`, in air of thickness `air` (0 to 1).
static func drag(air: float, v: Vector3) -> Vector3:
	return -DRAG_K * air * v.length() * v

## The air hold's constant (1/m): past the limit, thick air pushes back with
## HOLD_K x air x (speed - limit)^2, so a hull with the assist off settles near
## the limit instead of running on (desert-world spec §8.5).
const HOLD_K := 1.0

## m/s², against `v`, past `limit`, in air of thickness `air`; zero under the
## limit. Never more than the excess speed per tick (`dt` seconds), so it can
## slow a body to the limit but never push it back past it. It holds the
## avatar and loose items in air as well as hulls: drag_at adds it for all.
static func hold(air: float, v: Vector3, limit: float, dt: float) -> Vector3:
	var speed := v.length()
	var excess := speed - limit
	if air <= 0.0 or excess <= 0.0 or speed <= 0.0:
		return Vector3.ZERO
	var push := minf(HOLD_K * air * excess * excess, excess / dt)
	return -v / speed * push

## The drag on a body at engine position `p` moving at `v`, plus the air hold
## past the speed limit where there is air. Hulls, the avatar and loose items
## in air all take it (each asks here every physics tick). With no world's well
## there is no air and so no drag and no hold, found by the one scan body_at
## makes. (body_at only returns a body with a recipe, so a body without one is
## a test stand-in's: it gives the drag of the air_at it overrides.)
func drag_at(p: Vector3, v: Vector3) -> Vector3:
	var b := body_at(p)
	if b == null:
		return Vector3.ZERO
	if b.recipe == null:
		return drag(air_at(p), v)
	var alt := altitude_at(p)
	var air := b.recipe.air_at(alt)
	if air <= 0.0:
		return Vector3.ZERO
	var limit := FlightComputer.speed_limit(alt, b.well_radius - b.radius)
	return drag(air, v) + hold(air, v, limit, 1.0 / Engine.physics_ticks_per_second)
