class_name SunClock
extends RefCounted

## The apparent sun (docs/superpowers/specs/2026-12-13-day-night-design.md §2, §2a).
##
## A world with a clock has an apparent sun: the true star's direction turned about the world's
## axis by the clock's angle. There is only ever one sun. As you leave, the turn closes on the true
## star (`turned_dir`: its axis tilts toward the star), `merge` being a smoothstep of your height over the world's sphere from its air's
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
## A warp holds the merge shut (the final review's I2: it leaves or arrives in the middle of the merge):
## the hold closes over the spool (WarpDrive.SPOOL) and opens again over HOLD_FALL seconds after the drop.
const HOLD_FALL := 20.0

## How far a warp holds the sun on the true star, 0 to 1 (ease_hold, ticked by the flight scene).
static var held := 0.0

## The turn of each clock world's apparent sun, radians, by world id; an absent or zero entry
## means no clock.
static var angles := {}

static func set_angle(world_id: StringName, angle: float) -> void:
	angles[world_id] = angle

static func clear() -> void:
	angles.clear()
	held = 0.0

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
	return maxf(smoothstep(top, MERGE_TO, focus.minus(b.point).length() - b.radius), smoothstep(0.0, 1.0, held))

## The hold `h` after `delta` s: closing over WarpDrive.SPOOL while the warp is `spinning` (spooling or
## travelling), opening over HOLD_FALL when it is not.
static func ease_hold(h: float, spinning: bool, delta: float) -> float:
	if spinning:
		return minf(h + delta / WarpDrive.SPOOL, 1.0)
	return maxf(h - delta / HOLD_FALL, 0.0)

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

## The star's direction from `body`'s centre, turned by its clock. `merge` (0 to 1) closes the turn on
## the true star: the turn keeps its whole angle but its axis tilts from Kindl's toward the star's own
## direction (at 1 a turn about the star's direction leaves it where it is). A whole turn about any axis is
## none, so the sun never jumps when the clock wraps from TAU to 0, and it closes the short way: never
## further off than on the ground (the final review's I1).
static func turned_dir(system: SystemRecipe, body: SystemBody, merge := 0.0) -> Vector3:
	var to_star := system.star.point.minus(body.point).normalized()
	var angle := float(angles.get(body.id, 0.0))
	if merge >= 1.0 or angle == 0.0:
		return to_star
	var r := (1.0 - clampf(merge, 0.0, 1.0)) * PI * 0.5
	var tilted := (to_star * cos(r) + axis(system, body) * sin(r)).normalized()
	return to_star.rotated(tilted, angle)

## Where the star is, for whoever asks what the sun is doing here: the true point, or, near a
## clock world, the same distance away in the turned direction, closed on the true star by the merge.
static func apparent_star(system: SystemRecipe, focus: UniversePoint) -> UniversePoint:
	var b := clock_world(system, focus)
	if b == null:
		return system.star.point
	var m := merge(system, focus)
	if m >= 1.0:
		return system.star.point
	var distance := system.star.point.minus(b.point).length()
	return b.point.plus(turned_dir(system, b, m) * distance)
