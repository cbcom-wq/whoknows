class_name SunClock
extends RefCounted

## The apparent sun (docs/superpowers/specs/2026-12-13-day-night-design.md §2, §2a).
##
## A world with a clock has an apparent sun: the true star's direction turned about the world's
## axis by the clock's angle. There is only ever one sun. As you leave, the turn unwinds: it is
## `angle * (1 - merge)`, `merge` a smoothstep of your height over the world's sphere from its air's
## top to MERGE_TO, so far out the apparent sun sits on the true star and the sky is today's. While
## the merge is under FAR_FROM the system's other bodies are hidden (they would sit round a sun that
## is not there), and they fade back in by its end (`far_fade`). Nothing on or under the ground
## moves: only the light turns.
##
## WorldClock (the node) keeps the angles; everything that asks what the sun is doing asks here.

## Where the merge ends, metres over the clock world's sphere (the owner, 2026-12-17: slow enough
## that the sun's swing is not obvious, about 0.55°/s at worst at cruise).
const MERGE_TO := 60000.0
## The share of the merge from which the far bodies fade back in.
const FAR_FROM := 0.9

## The turn of each clock world's apparent sun, radians, by world id; an absent or zero entry
## means no clock.
static var angles := {}

static func set_angle(world_id: StringName, angle: float) -> void:
	angles[world_id] = angle

static func clear() -> void:
	angles.clear()

## The world with a clock turned off zero whose sphere is within MERGE_TO of `focus`, or null.
static func clock_world(system: SystemRecipe, focus: UniversePoint) -> SystemBody:
	if focus == null or system == null or angles.is_empty():
		return null
	for id: StringName in angles:
		if float(angles[id]) == 0.0:
			continue
		var b := system.body(id)
		if b != null and focus.minus(b.point).length() - b.radius < MERGE_TO:
			return b
	return null

## How far the apparent sun has merged into the true star at `focus`: 0 up to the clock world's
## air top, 1 at MERGE_TO and anywhere with no clock world near.
static func merge(system: SystemRecipe, focus: UniversePoint) -> float:
	var b := clock_world(system, focus)
	if b == null:
		return 1.0
	var top := b.recipe.air_top() if b.recipe != null else 0.0
	return smoothstep(top, MERGE_TO, focus.minus(b.point).length() - b.radius)

## How much of the system's far bodies (all but the clock world and its planet) is drawn at `focus`:
## 0 while the merge is under FAR_FROM, 1 at its end.
static func far_fade(system: SystemRecipe, focus: UniversePoint) -> float:
	return smoothstep(FAR_FROM, 1.0, merge(system, focus))

## The turn's axis: perpendicular to the ways from `body` to its planet and to the star, as a
## tidally locked moon's orbit would be.
static func axis(system: SystemRecipe, body: SystemBody) -> Vector3:
	var planet := system.body(body.parent_id)
	var to_planet := planet.point.minus(body.point).normalized()
	var to_star := system.star.point.minus(body.point).normalized()
	return to_planet.cross(to_star).normalized()

## The star's direction from `body`'s centre, turned by its clock (times `share` of it: what is left
## of the turn as the merge unwinds it).
static func turned_dir(system: SystemRecipe, body: SystemBody, share := 1.0) -> Vector3:
	var to_star := system.star.point.minus(body.point).normalized()
	return to_star.rotated(axis(system, body), float(angles.get(body.id, 0.0)) * share)

## Where the star is, for whoever asks what the sun is doing here: the true point, or, near a
## clock world, the same distance away in the turned direction, unwound by the merge.
static func apparent_star(system: SystemRecipe, focus: UniversePoint) -> UniversePoint:
	var b := clock_world(system, focus)
	if b == null:
		return system.star.point
	var left := 1.0 - merge(system, focus)
	if left <= 0.0:
		return system.star.point
	var distance := system.star.point.minus(b.point).length()
	return b.point.plus(turned_dir(system, b, left) * distance)
