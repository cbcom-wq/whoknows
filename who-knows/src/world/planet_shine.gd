class_name PlanetShine
extends DirectionalLight3D

## WADIS-shine (docs/superpowers/specs/2026-11-29-snow-moon-design.md): on a
## moon's night side the planet hanging in its sky lights the ground, so Kindl's
## night is never black. A second directional light, aimed from the planet's
## centre at the focus, in the planet's ground colour times the star's light,
## as strong as strength() says: by how much of the planet's face is lit, how
## high it stands, how far the sun is down, and how far out you are.
##
## It works for the moon nearest the focus while the focus is within the reach
## where that moon's surface is drawn (BodyProxy.surface_at(): Kindl's is 70 km),
## and fades out by the edge of it, so it has gone before the far mesh takes over;
## it never lights a far mesh (its mask leaves out BodyProxy.FAR_VISUAL_LAYER)
## and never the interior (the sun's mask, which it copies, has none). Hidden
## anywhere else, or at strength 0. No shadows: one shadowed sun is the budget.
## It is kept out of the sky's own drawing (SKY_MODE_LIGHT_ONLY), so no second
## sun disc shows where the planet is.
##
## The floating origin (CLAUDE.md): in Universe.EXTERIOR_SPACE like the sun; it
## remembers no engine position, only a direction, worked out afresh each tick.

## Its strength at most, of the star's energy, with the planet's face all lit.
const SHINE := 0.8
## How much of the planet's own ground saturation its light keeps, so WADIS's rust reads as
## dim moonlight, not a red lamp.
const SHINE_TINT := 0.2
## It comes in as the planet rises over its first SHINE_RISE_DEG degrees.
const SHINE_RISE_DEG := 10.0

var _where: Whereabouts
var _system: SystemRecipe
var _sun: DirectionalLight3D
var _since := 0.0

func setup(whereabouts: Whereabouts, system: SystemRecipe, sun: DirectionalLight3D) -> void:
	_where = whereabouts
	_system = system
	_sun = sun
	name = "PlanetShine"
	add_to_group(Universe.EXTERIOR_SPACE)
	shadow_enabled = false
	sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	_copy_mask()
	visible = false
	tick()

## How strong the shine is, of the star's energy: `lit` of the planet's face
## toward you lit, the planet `planet_up_deg` over your horizon, the sun's height
## `sun_up` (sine, as AirMood's), and `reach` the share of the way out to where
## the moon's surface gives way to its far mesh.
static func strength(lit: float, planet_up_deg: float, sun_up: float, reach: float) -> float:
	return SHINE * lit * smoothstep(0.0, SHINE_RISE_DEG, planet_up_deg) \
		* (1.0 - smoothstep(AirMood.DAY_FROM, AirMood.DAY_TO, sun_up)) \
		* (1.0 - smoothstep(0.5, 1.0, reach))

func _physics_process(delta: float) -> void:
	if _where == null:
		return
	_since += delta
	if _since < AirMood.APPLY_EVERY:
		return
	_since = 0.0
	tick()

## Aims, colours and sizes it for where the focus is now; hides it where it
## has nothing to light.
func tick() -> void:
	_copy_mask()
	var focus := _focus_point()
	var moon := _nearest_moon(focus) if focus != null else null
	var planet := _system.body(moon.parent_id) if moon != null else null
	if planet == null or planet.recipe == null:
		visible = false
		return
	var off := focus.minus(moon.point)
	var reach_at := minf(moon.radius * BodyProxy.SURFACE_RADII, BodyProxy.SURFACE_MOST)
	var reach := off.length() / reach_at
	if reach >= 1.0:
		visible = false
		return
	var up := off.normalized()
	var star := _system.star
	var s := strength(SkyGeometry.lit_share(focus, planet.point, star.point),
		SkyGeometry.elevation_deg(up, planet.point.minus(focus)),
		up.dot(star.point.minus(focus).normalized()), reach)
	if s <= 0.0:
		visible = false
		return
	var star_look: Dictionary = SpacePalette.STARS[maxi(star.star_palette, 0)]
	var ground: Color = SpacePalette.WORLDS[planet.recipe.palette][&"ground_low"]
	ground.s *= SHINE_TINT
	light_color = ground * (star_look[&"light"] as Color)
	light_energy = s * float(star_look[&"energy"])
	StarSystem.aim_sun(self, planet.point, focus)
	visible = true

## The sun's mask without the far bodies.
func _copy_mask() -> void:
	if _sun != null:
		light_cull_mask = _sun.light_cull_mask & ~BodyProxy.FAR_VISUAL_LAYER

func _focus_point() -> UniversePoint:
	var u := _where.universe if _where != null else null
	if u == null or not is_instance_valid(u.focus) or not u.focus.is_inside_tree():
		return null
	return u.to_universe(u.focus.global_position)

## The moon with a world (a recipe) whose centre is nearest `focus`, or null.
func _nearest_moon(focus: UniversePoint) -> SystemBody:
	var best: SystemBody = null
	var best_d := INF
	for b in _system.bodies:
		if b.kind != SystemBody.Kind.MOON or b.recipe == null:
			continue
		var d := focus.minus(b.point).length()
		if d < best_d:
			best_d = d
			best = b
	return best
