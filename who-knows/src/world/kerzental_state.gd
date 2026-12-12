class_name KerzentalState
extends RefCounted

## What state Kerzental, Kindl's village, is in (Kerzental plan, Task 11; spec
## docs/superpowers/specs/2026-12-11-kindl-village-design.md §6.4): under attack
## (dark houses, dead strings, the tree down) or restored. Saved with the game as
## the part "kerzental"; a save with none (an old one) starts under attack. Setting
## it emits `changed`, and KerzentalBuild.follow repaints the town's dressing.

signal changed

## True while the village is under attack.
var attack := true

## Puts the village under attack or restores it; `changed` only when it differs.
func set_attack(on: bool) -> void:
	if on == attack:
		return
	attack = on
	changed.emit()

func to_dict() -> Dictionary:
	return {"attack": attack}

static func from_dict(d: Dictionary) -> KerzentalState:
	var s := KerzentalState.new()
	s.attack = bool(d.get("attack", true))
	return s
