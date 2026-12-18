class_name SleepEvents
extends RefCounted

## Things that can wake a sleeper before the night is out (docs/superpowers/specs/2026-12-13-day-night-design.md
## §4): the Krampus's visit on Kindl, a raid. A provider is asked, when a sleep begins, whether anything is
## due between the clock's `from_seconds` and `to_seconds`:
##
##   func(world_id: StringName, from_seconds: float, to_seconds: float) -> Dictionary
##
## and answers {} for nothing, or {"at": float, "what": StringName, "data": Dictionary} with `at` in that span.
## The earliest `at` wins; a tie goes to the provider registered first. An answer may add `"carry": true`: the
## sleep is to carry on until it, however far off (Sleeper.CARRY_MAX), where any other event can only cut a sleep
## short. A provider ignores the `to` it is asked, and answers from `from` alone. Static: whoever owns an event
## registers once at start-up and `clear()`s in tests.

static var _providers: Array[Callable] = []

static func register(provider: Callable) -> void:
	_providers.append(provider)

static func clear() -> void:
	_providers.clear()

## Takes a provider back (a scene that registered one and is going).
static func unregister(provider: Callable) -> void:
	_providers.erase(provider)

## The earliest event due in from_seconds..to_seconds on `world_id`, or {}. An answer whose `at` is
## outside the span, or has no `at`, is not an event.
static func first(world_id: StringName, from_seconds: float, to_seconds: float, carrying_only := false) -> Dictionary:
	var best := {}
	for provider in _providers:
		var got: Variant = provider.call(world_id, from_seconds, to_seconds)
		if not (got is Dictionary) or not (got as Dictionary).has("at"):
			continue
		if carrying_only and not bool((got as Dictionary).get("carry", false)):
			continue
		var at := float(got["at"])
		if at < from_seconds or at > to_seconds:
			continue
		if best.is_empty() or at < float(best["at"]):
			best = got
	return best
