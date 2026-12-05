class_name SkyGeometry
extends RefCounted

## What a body looks like from a place: how high, which way, how much of it the
## sun lights and how wide. Static and pure (docs/superpowers/specs/2026-11-29-snow-moon-design.md §2, §5).

## Degrees above the horizon of the direction `to`, seen where `up` is up.
static func elevation_deg(up: Vector3, to: Vector3) -> float:
	var c := clampf(up.normalized().dot(to.normalized()), -1.0, 1.0)
	return rad_to_deg(asin(c))

## Degrees clockwise from north (0 north, 90 east) of `to`, seen where `up` is up;
## north and east are SystemDesign.frame_at's (x east, z south).
static func bearing_deg(up: Vector3, to: Vector3) -> float:
	var frame := SystemDesign.frame_at(up.normalized(), 0.0)
	var east := to.dot(frame.x)
	var north := -to.dot(frame.z)
	return fposmod(rad_to_deg(atan2(east, north)), 360.0)

## The share of `target`'s face toward `eye` that `sun` lights: (1 + cos phase) / 2,
## phase the angle at the target between the eye and the sun.
static func lit_share(eye: UniversePoint, target: UniversePoint, sun: UniversePoint) -> float:
	var to_eye := eye.minus(target).normalized()
	var to_sun := sun.minus(target).normalized()
	return (1.0 + to_eye.dot(to_sun)) / 2.0

## How wide, in degrees, a sphere of `radius` at `target` looks from `eye`.
static func across_deg(eye: UniversePoint, target: UniversePoint, radius: float) -> float:
	var distance := target.minus(eye).length()
	return rad_to_deg(2.0 * asin(clampf(radius / distance, 0.0, 1.0)))
