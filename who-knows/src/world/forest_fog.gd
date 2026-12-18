class_name ForestFog
extends RefCounted

## The forest-ness Kindl's fog follows (docs/superpowers/specs/2026-12-17-kindl-forest-fog-design.md):
## how much of the ground round the eye stands in forest, 0 to 1, and how it eases in and out so
## walking over a forest's edge thickens or thins the fog over seconds and never in a snap.
## Pure: AirMood says where the forest is (an `inside` test of a unit direction) and when to look.

## The ring of points round the eye, metres out, and how many (the eye's own point is one more).
const RING := 60.0
const RING_POINTS := 6
## The time constant of the easing, seconds: after this long the fog has come 63% of the way.
const EASE_SECONDS := 4.0

## The fraction, 0 to 1, of the eye's own direction `up` and RING_POINTS points RING m round it, on a
## sphere of `radius`, for which `inside.call(dir: Vector3) -> bool` is true. The ring is laid in the
## tangent frame at `up` (as KindlHerds.herd lays its own), so it is round at a pole too.
static func share(inside: Callable, up: Vector3, radius: float) -> float:
	var dir := up.normalized()
	var hits := 1 if inside.call(dir) else 0
	var frame := SystemDesign.frame_at(dir, 0.0)
	var angle := RING / radius
	for k in RING_POINTS:
		var a := TAU * float(k) / float(RING_POINTS)
		var way := frame * Vector3(cos(a), 0.0, sin(a))
		if inside.call((dir * cos(angle) + way * sin(angle)).normalized()):
			hits += 1
	return float(hits) / float(RING_POINTS + 1)

## `current` moved toward `target` by the share 1 - exp(-delta / EASE_SECONDS) of the gap.
static func ease_toward(current: float, target: float, delta: float) -> float:
	return lerpf(current, target, 1.0 - exp(-delta / EASE_SECONDS))
