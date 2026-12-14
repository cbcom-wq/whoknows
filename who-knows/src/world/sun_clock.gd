class_name SunClock
extends RefCounted

## The apparent sun (docs/superpowers/specs/2026-12-13-day-night-design.md §2, §3).
##
## A world with a clock has an apparent sun: the true star's direction turned about the
## world's axis by the clock's angle, seen only from inside that world's well. From the ground
## the sun is the apparent one alone. From HAND_FROM to HAND_TO of the air's top (metres over
## the ground) the true star's light and disc come in as the apparent ones go out; above that,
## and outside the well, the true star is the sun, as it always was. Nothing on or under the
## ground moves: only the light turns.
##
## WorldClock (the node) keeps the angles; everything that asks what the sun is doing asks here.

## Where the true star starts to come in, and where it has all come in, as shares of the air's
## top (the probe of 2026-12-13: a band of 0.55 to 0.95 popped, this one is a steady brightening).
const HAND_FROM := 0.1
const HAND_TO := 2.2

## The turn of each clock world's apparent sun, radians, by world id; an absent or zero entry
## means no clock.
static var angles := {}
## The star's full light as AirMood last worked it out, before the crossfade took a share:
## the true star's light is this times its share.
static var full_energy := 1.0

static func set_angle(world_id: StringName, angle: float) -> void:
	angles[world_id] = angle

static func clear() -> void:
	angles.clear()
	full_energy = 1.0

## The world whose well holds `focus` and has a clock turned off zero, or null.
static func clock_world(system: SystemRecipe, focus: UniversePoint) -> SystemBody:
	if focus == null or system == null or angles.is_empty():
		return null
	var b := Whereabouts.well_at(system, focus)
	if b == null or float(angles.get(b.id, 0.0)) == 0.0:
		return null
	return b

## The turn's axis: perpendicular to the ways from `body` to its planet and to the star, as a
## tidally locked moon's orbit would be.
static func axis(system: SystemRecipe, body: SystemBody) -> Vector3:
	var planet := system.body(body.parent_id)
	var to_planet := planet.point.minus(body.point).normalized()
	var to_star := system.star.point.minus(body.point).normalized()
	return to_planet.cross(to_star).normalized()

## The star's direction from `body`'s centre, turned by its clock.
static func turned_dir(system: SystemRecipe, body: SystemBody) -> Vector3:
	var to_star := system.star.point.minus(body.point).normalized()
	return to_star.rotated(axis(system, body), float(angles.get(body.id, 0.0)))

## Where the star is, for whoever asks what the sun is doing here: the true point, or, inside a
## clock world's well, the same distance away in the turned direction.
static func apparent_star(system: SystemRecipe, focus: UniversePoint) -> UniversePoint:
	var b := clock_world(system, focus)
	if b == null:
		return system.star.point
	var distance := system.star.point.minus(b.point).length()
	return b.point.plus(turned_dir(system, b) * distance)

## How much of the sun is the true star at the focus: 0 where the apparent sun alone shines (the
## ground, and everywhere outside a clock's well or with no clock), 1 above the handoff band.
static func true_share(where: Whereabouts) -> float:
	var u := where.universe
	if u == null or not is_instance_valid(u.focus) or not u.focus.is_inside_tree():
		return 0.0
	var b := clock_world(where.recipe, u.to_universe(u.focus.global_position))
	if b == null or b.recipe == null:
		return 0.0
	var top := b.recipe.air_top()
	return smoothstep(HAND_FROM * top, HAND_TO * top, where.altitude())
