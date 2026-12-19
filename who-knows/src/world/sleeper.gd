class_name Sleeper
extends RefCounted

## Sleeping in a bed, as logic (docs/superpowers/specs/2026-12-13-day-night-design.md §4). A sleep passes
## SLEEP_DAY_SHARE of the world's day and heals in proportion, with Downed's fade out, black and wake. The time
## passes while the view is black, once. An event from SleepEvents can wake the sleeper early: only the time up
## to it passes, and only that share of the healing comes. Pure: the Avatar ticks it, a Bed starts it.

## Eight game hours of a 24-hour day.
const SLEEP_DAY_SHARE := 1.0 / 3.0
## A hostile this close (metres) stops you lying down.
const HOSTILE_RANGE := 40.0
## The fade timing is the black-out's.
const FADE := Downed.FADE
const BLACK := Downed.BLACK
const WAKE := Downed.WAKE
## An event that asks for the sleep to carry on until it (SleepEvents `carry`: the siege, which must come at night)
## may be this many days off.
const CARRY_MAX := 1.5
## A world with no clock heals as though its day were this long.
const NOMINAL_DAY := 1200.0

enum Refusal { NONE, HOSTILE_NEAR, UNDER_ATTACK, DOWNED }

## Emitted as the view comes back; `event` is what woke the sleeper early, or {} for a full night.
signal woke(event: Dictionary)

## The black-out's step names, reused: FADING, BLACK, WAKING, DONE.
var step: Downed.Step:
	get:
		return _downed.step if _downed != null else Downed.Step.DONE

var _downed: Downed
var _clock: WorldClock
var _world_id: StringName
var _health: Health
## The sleep as planned: how long it would last, and the event that cuts it, if any.
var _span := 0.0
var _slept := 0.0
var _event := {}

## Why you cannot sleep now, in order of what matters: downed, the village under attack, a hostile near.
static func refusal(hostile_near: bool, under_attack: bool, downed: bool) -> Refusal:
	if downed:
		return Refusal.DOWNED
	if under_attack:
		return Refusal.UNDER_ATTACK
	if hostile_near:
		return Refusal.HOSTILE_NEAR
	return Refusal.NONE

## Starts a sleep in `world_id` (&"" for none) for `health`'s owner. Plans the span from the clock now.
func begin(clock: WorldClock, world_id: StringName, health: Health) -> void:
	_clock = clock
	_world_id = world_id
	_health = health
	_event = {}
	var has_clock := clock != null and clock.has_clock(world_id)
	var day := clock.day_seconds(world_id) if has_clock else NOMINAL_DAY
	_span = day * SLEEP_DAY_SHARE
	_slept = _span
	if has_clock:
		var from := float(clock.seconds.get(world_id, 0.0))
		_event = SleepEvents.first(world_id, from, from + _span)
		if _event.is_empty():
			_event = SleepEvents.first(world_id, from, from + day * CARRY_MAX, true)
		if not _event.is_empty():
			_slept = float(_event["at"]) - from
	_downed = Downed.new()
	_downed.stepped.connect(_on_step)

func tick(delta: float) -> void:
	if _downed != null:
		_downed.tick(delta)

## How dark the view is, 0 to 1.
func darkness() -> float:
	return _downed.darkness() if _downed != null else 0.0

func _on_step(next: Downed.Step) -> void:
	match next:
		Downed.Step.BLACK:
			_pass_the_time()
		Downed.Step.WAKING:
			woke.emit(_event)

func _pass_the_time() -> void:
	if _clock != null and _clock.has_clock(_world_id):
		_clock.advance(_world_id, _slept)
	if _health != null and _span > 0.0:
		_health.heal(_health.max * minf(_slept / _span, 1.0))
