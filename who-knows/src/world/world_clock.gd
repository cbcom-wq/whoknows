class_name WorldClock
extends Node

## The clock of every world that has one (docs/superpowers/specs/2026-12-13-day-night-design.md §1):
## seconds elapsed per world, from a design's `day_seconds`. Its angle is the turn of that world's
## apparent sun (SunClock), and it is the one place time moves: `_physics_process` for the passing
## of real time, `advance` for a jump (sleep). Clock zero is today's fixed light, so a new game and
## any old save start exactly as the game always did. Saved as the part "clock".
##
## It remembers no position, so the floating origin has nothing to shift.

## The clock moved on: `from_seconds` to `to_seconds` of that world's elapsed time.
signal advanced(world_id: StringName, from_seconds: float, to_seconds: float)

## Seconds elapsed, by world id; only worlds with a clock are kept.
var seconds := {}

var _system: SystemRecipe

func setup(system: SystemRecipe) -> void:
	name = "WorldClock"
	_system = system
	_publish()

## True when `world_id` has a day (its design gave `day_seconds`).
func has_clock(world_id: StringName) -> bool:
	return day_seconds(world_id) > 0.0

## The world's day in seconds, 0 for none.
func day_seconds(world_id: StringName) -> float:
	var b := _system.body(world_id) if _system != null else null
	return b.recipe.day_seconds if b != null and b.recipe != null else 0.0

## The turn of the world's apparent sun, radians: a whole turn a day, 0 at clock zero.
func angle(world_id: StringName) -> float:
	var day := day_seconds(world_id)
	if day <= 0.0:
		return 0.0
	return TAU * fposmod(float(seconds.get(world_id, 0.0)), day) / day

## Moves the world's clock on by `delta` seconds. Nothing for a world with no clock.
func advance(world_id: StringName, delta: float) -> void:
	if not has_clock(world_id):
		return
	var from_seconds := float(seconds.get(world_id, 0.0))
	seconds[world_id] = from_seconds + delta
	SunClock.set_angle(world_id, angle(world_id))
	advanced.emit(world_id, from_seconds, from_seconds + delta)

func _physics_process(delta: float) -> void:
	for body in _system.bodies:
		if has_clock(body.id):
			advance(body.id, delta)

## Gives the light back to today's fixed sun when the clock goes (a scene dropped, a test over), but
## only the angles this clock itself last set: a newer clock's are left alone.
func _exit_tree() -> void:
	if _system == null:
		return
	SunClock.held = 0.0
	for body in _system.bodies:
		if has_clock(body.id) and is_equal_approx(float(SunClock.angles.get(body.id, 0.0)), angle(body.id)):
			SunClock.angles.erase(body.id)

## Tells SunClock where every clock stands (zero for a clock at zero).
func _publish() -> void:
	for body in _system.bodies:
		if has_clock(body.id):
			SunClock.set_angle(body.id, angle(body.id))

func to_dict() -> Dictionary:
	var out := {}
	for id: StringName in seconds:
		out[String(id)] = float(seconds[id])
	return {"seconds": out}

## A clock with what `d` saved; a missing or odd part is clock zero, a world that is gone or has
## no clock is ignored.
static func from_dict(d: Dictionary, system: SystemRecipe) -> WorldClock:
	var clock := WorldClock.new()
	clock.setup(system)
	var saved: Variant = d.get("seconds", {})
	if saved is Dictionary:
		for key: Variant in saved:
			var id := StringName(str(key))
			if clock.has_clock(id) and (saved[key] is float or saved[key] is int):
				clock.seconds[id] = float(saved[key])
	clock._publish()
	return clock
