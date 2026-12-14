class_name KerzentalState
extends RefCounted

## What state Kerzental, Kindl's village, is in (Kerzental plan, Task 11; spec
## docs/superpowers/specs/2026-12-11-kindl-village-design.md §6.4): under attack
## (dark houses, dead strings, the tree down) or restored. Saved with the game as
## the part "kerzental"; a save with none (an old one) starts under attack. Setting
## it emits `changed`, and KerzentalBuild.follow repaints the town's dressing.

signal changed
## The village has turned on you (`hostile`).
signal turned

## Wounds dealt by you that turn the village on you (spec §7: a couple only annoy them).
const TURN_AT := 3

## True while the village is under attack.
var attack := true
## Wounds you have dealt its people, and whether that was too many: they run from you, for good.
var hits := 0
var hostile := false

## One wound dealt by you: the third turns the village against you.
func annoy() -> void:
	hits += 1
	if hits >= TURN_AT and not hostile:
		hostile = true
		turned.emit()

## Puts the village under attack or restores it; `changed` only when it differs.
func set_attack(on: bool) -> void:
	if on == attack:
		return
	attack = on
	changed.emit()

func to_dict() -> Dictionary:
	return {"attack": attack, "hits": hits, "hostile": hostile}

static func from_dict(d: Dictionary) -> KerzentalState:
	var s := KerzentalState.new()
	s.attack = bool(d.get("attack", true))
	s.hits = int(d.get("hits", 0))
	s.hostile = bool(d.get("hostile", false))
	return s
