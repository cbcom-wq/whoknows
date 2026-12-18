class_name KrampusSiege
extends RefCounted

## When the siege comes (docs/superpowers/specs/2026-12-17-krampus-design.md §7). You sleep in Kerzental after the
## bell is returned, and the siege comes at night, never in daylight: this is the SleepEvents provider that says when.
## The sleep carries on until that night if it must (SleepEvents `carry`), and if you lie down already in the dark it
## comes a short while into the sleep. Pure over the callables it is given, so it tests without a scene.

## The sun this far under the horizon is night, rad (-8 degrees: the sky is dark, the stars out).
const NIGHT_BELOW := -0.1396
## How long after the dark comes (or after you lie down in it) the siege is, as a share of the day.
const SETTLE := 0.03
## Lying down with less than this share of the day's dark to go, you sleep on to the next night.
const MIN_DARK := 0.15
## How finely the day is looked over, as a share of it, and how far ahead, in days.
const STEP := 1.0 / 96.0
const SEARCH := 2.0

## The people caught outside when it begins (docs: Korbinian the walker, Hans and Lena who walk the market ring,
## Josef at the tree); everyone else, the children and the rest, are already in the inn.
const OUTSIDE: Array[StringName] = [&"kerzental:korbinian", &"kerzental:hans", &"kerzental:lena", &"kerzental:josef"]

## The sun's height over the horizon at `up` (a unit direction from the world's middle) on `body`, at world time
## `seconds`, for a world whose day is `day` s: the star turned about the world's axis as the clock turns it.
static func sun_at(system: SystemRecipe, body: SystemBody, up: Vector3, day: float) -> Callable:
	var to_star := system.star.point.minus(body.point).normalized()
	var axis := SunClock.axis(system, body)
	return func(seconds: float) -> float:
		return asin(clampf(to_star.rotated(axis, TAU * fposmod(seconds, day) / day).dot(up), -1.0, 1.0))

var world_id: StringName
var village: KerzentalState
var run: KrampusState
## `(world_seconds: float) -> float`: the sun's height over the village's horizon then, radians.
var elevation: Callable
## `() -> float`: the world's day, seconds.
var day: Callable
## `() -> bool`: you are lying in a bed in Kerzental (not a ship's, not the Gasthof's elsewhere).
var in_village: Callable

func _init(p_world: StringName, p_village: KerzentalState, p_run: KrampusState, p_elevation: Callable, p_day: Callable, p_in_village: Callable) -> void:
	world_id = p_world
	village = p_village
	run = p_run
	elevation = p_elevation
	day = p_day
	in_village = p_in_village

## Registers this as a sleep event provider.
func register() -> void:
	SleepEvents.register(provide)

func is_dark(seconds: float) -> bool:
	return float(elevation.call(seconds)) <= NIGHT_BELOW

## When the siege would come for a sleeper who lies down at world time `from`, or -1.0 if no night is in reach.
## Always in the dark.
func at(from: float) -> float:
	var length := float(day.call())
	if length <= 0.0:
		return -1.0
	var step := length * STEP
	var limit := from + length * SEARCH
	var t := from
	if is_dark(from):
		var end := from
		while end < limit and is_dark(end):
			end += step
		if end - from >= length * MIN_DARK:
			return _in_the_dark(from + length * SETTLE)
		t = end
	while t < limit and not is_dark(t):
		t += step
	if t >= limit:
		return -1.0
	return _in_the_dark(t + length * SETTLE)

func _in_the_dark(seconds: float) -> float:
	return seconds if is_dark(seconds) else -1.0

## The SleepEvents provider: the siege, when the bell has been returned and the siege has not begun and you
## sleep in the village; {} otherwise.
func provide(p_world: StringName, from: float, _to: float) -> Dictionary:
	if p_world != world_id or village.mission != &"bell_returned" or run.siege != KrampusState.Siege.NONE:
		return {}
	if not in_village.is_valid() or not bool(in_village.call()):
		return {}
	var when := at(from)
	if when < 0.0:
		return {}
	return {"at": when, "what": &"siege", "data": {}, "carry": true}
