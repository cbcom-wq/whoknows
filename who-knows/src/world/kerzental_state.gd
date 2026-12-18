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
## The mission's stages in order (docs/superpowers/specs/2026-12-17-krampus-design.md §7): they only move forward,
## except that a lost siege goes back to `bell_returned`. A stage a later design adds (evidence, lab, ...) is not
## listed here and counts as after them all.
const STAGES: Array[StringName] = [&"", &"later", &"accepted", &"bell_returned", &"siege", &"siege_won"]
## The bell, the one thing only the mayor takes.
const BELL := &"bell"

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
## How the siege went for the people caught outside when it began: how many reached the inn, how many were killed.
var saved := 0
var lost := 0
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

## Where `stage` stands in the mission: its place in STAGES, or past the end for a stage a later design adds.
static func rank(stage: StringName) -> int:
	var i := STAGES.find(stage)
	return i if i >= 0 else STAGES.size()

## Moves the mission on to `stage` if that is further than it is; true if it moved.
func advance(stage: StringName) -> bool:
	if rank(stage) <= rank(mission):
		return false
	mission = stage
	changed.emit()
	return true

## Whether the mayor would take a bell now: you have met her and the bell has not been returned.
func can_return_bell() -> bool:
	return met_mayor and rank(mission) < rank(&"bell_returned")

## The bell put in the mayor's hands: the village forgives you as for an offering, thinks it is over and relights
## (no longer under attack), and you are to sleep in the inn. False if she would not take it.
func return_bell() -> bool:
	if not can_return_bell():
		return false
	if hostile:
		hostile = false
		hits = 0
	advance(&"bell_returned")
	set_attack(false)
	return true

## You lie down in the inn and the siege comes: the village is under attack again. False unless the bell was returned.
func begin_siege() -> bool:
	if mission != &"bell_returned":
		return false
	saved = 0
	lost = 0
	advance(&"siege")
	set_attack(true)
	return true

## The siege lost (a key villager killed, you black out and wake at the ship): back to the bell returned, the town
## relit, so you may sleep again.
func reset_siege() -> void:
	if mission != &"siege":
		return
	mission = &"bell_returned"
	saved = 0
	lost = 0
	changed.emit()
	set_attack(false)

## The siege won: `saved` of the people caught outside reached the inn, `lost` were killed. A clean save earns
## their regard; the town relights.
func end_siege(p_saved: int, p_lost: int) -> void:
	if mission != &"siege":
		return
	saved = p_saved
	lost = p_lost
	if lost == 0 and saved > 0:
		regard = mini(regard + 1, REGARD_MAX)
	mission = &"siege_won"
	changed.emit()
	set_attack(false)

## How the rescue went, as lines read it: &"" until the siege is won; then all, most, some or none of them saved.
func rescue() -> StringName:
	if rank(mission) < rank(&"siege_won"):
		return &""
	if lost == 0:
		return &"all"
	if saved == 0:
		return &"none"
	return &"most" if saved > lost else &"some"

## Counts one more time `speaker` spoke; returns how many times before this.
func heard_from(speaker: StringName) -> int:
	var n := int(heard.get(speaker, 0))
	heard[speaker] = n + 1
	return n

## The facts lines are chosen by (KerzentalLines), as plain values.
func facts() -> Dictionary:
	return {"attack": attack, "hostile": hostile, "hits": hits, "met_mayor": met_mayor, "mission": String(mission), "regard": regard, "rescue": String(rescue())}

## What a line's `then` does to the village's state; false if it is not one of its own.
func apply(then: String) -> bool:
	match then:
		"met_mayor":
			met_mayor = true
		"mission_accepted":
			advance(&"accepted")
		"mission_later":
			advance(&"later")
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
	return {"attack": attack, "hits": hits, "hostile": hostile, "met_mayor": met_mayor, "regard": regard, "mission": String(mission), "saved": saved, "lost": lost, "heard": h}

static func from_dict(d: Dictionary) -> KerzentalState:
	var s := KerzentalState.new()
	s.attack = bool(d.get("attack", true))
	s.hits = int(d.get("hits", 0))
	s.hostile = bool(d.get("hostile", false))
	s.met_mayor = bool(d.get("met_mayor", false))
	s.regard = clampi(int(d.get("regard", 0)), 0, REGARD_MAX)
	s.mission = StringName(str(d.get("mission", "")))
	s.saved = int(d.get("saved", 0))
	s.lost = int(d.get("lost", 0))
	var h: Dictionary = d.get("heard", {})
	for k: String in h:
		s.heard[StringName(k)] = int(h[k])
	return s
