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
const REGARD_MAX := 3
## What they take as an offering (items): a deer hunted in the forests, a flower from near a summit.
const OFFERINGS: Array[StringName] = [&"venison", &"edelweiss"]

## True while the village is under attack.
var attack := true
## Wounds you have dealt its people, and whether that was too many: they run from you, for good.
var hits := 0
var hostile := false
## You have heard Rosa Hagn's story, and what you told her of the mission (&"" none, &"later", &"accepted").
var met_mayor := false
## How well they think of you: one for each offering made while they are not against you, up to REGARD_MAX.
var regard := 0
var mission: StringName = &""
## How many times each speaker (a record id) has spoken to you, so one with several lines goes through them in turn.
var heard := {}

## An offering of `kind` taken from your hands: while the village is against you it is all forgiven (the wounds forgotten,
## nothing else); otherwise they think the better of you. False if it is not an offering.
func offer(kind: StringName) -> bool:
	if not OFFERINGS.has(kind):
		return false
	if hostile:
		hostile = false
		hits = 0
	else:
		regard = mini(regard + 1, REGARD_MAX)
	return true

## Counts one more time `speaker` spoke; returns how many times before this.
func heard_from(speaker: StringName) -> int:
	var n := int(heard.get(speaker, 0))
	heard[speaker] = n + 1
	return n

## The facts lines are chosen by (KerzentalLines), as plain values.
func facts() -> Dictionary:
	return {"attack": attack, "hostile": hostile, "hits": hits, "met_mayor": met_mayor, "mission": String(mission), "regard": regard}

## What a line's `then` does to the village's state; false if it is not one of its own.
func apply(then: String) -> bool:
	match then:
		"met_mayor":
			met_mayor = true
		"mission_accepted":
			mission = &"accepted"
		"mission_later":
			mission = &"later"
		_:
			return false
	return true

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
	var h := {}
	for k: StringName in heard:
		h[String(k)] = heard[k]
	return {"attack": attack, "hits": hits, "hostile": hostile, "met_mayor": met_mayor, "regard": regard, "mission": String(mission), "heard": h}

static func from_dict(d: Dictionary) -> KerzentalState:
	var s := KerzentalState.new()
	s.attack = bool(d.get("attack", true))
	s.hits = int(d.get("hits", 0))
	s.hostile = bool(d.get("hostile", false))
	s.met_mayor = bool(d.get("met_mayor", false))
	s.regard = clampi(int(d.get("regard", 0)), 0, REGARD_MAX)
	s.mission = StringName(str(d.get("mission", "")))
	var h: Dictionary = d.get("heard", {})
	for k: String in h:
		s.heard[StringName(k)] = int(h[k])
	return s
