class_name KrampusState
extends RefCounted

## The siege's own run (docs/superpowers/specs/2026-12-17-krampus-design.md §7), saved with the game as the part
## "krampus"; the mission's stage is the village's (KerzentalState.mission). A siege is `none`, `active` (the waves
## are coming) or `done`. When it begins some of the villagers are caught outside: they are listed here by record id
## until each reaches the inn (`saved`) or is killed (`lost`), so the siege's count survives a save.

signal changed

enum Siege { NONE, ACTIVE, DONE }

var siege: Siege = Siege.NONE
## How many waves have been let loose (0 to 3), and how many sieges have begun (a lost one is tried again, and its
## stalkers are other records than the first try's dead).
var wave := 0
var attempt := 0
## Record ids of the people caught outside who are still out, and of those who reached the inn, and who died.
var outside: Array[StringName] = []
var saved: Array[StringName] = []
var lost: Array[StringName] = []

## The siege begins with `caught` out of doors. False if one is running or done.
func begin(caught: Array[StringName]) -> bool:
	if siege != Siege.NONE:
		return false
	siege = Siege.ACTIVE
	attempt += 1
	wave = 0
	outside = caught.duplicate()
	saved.clear()
	lost.clear()
	changed.emit()
	return true

func active() -> bool:
	return siege == Siege.ACTIVE

## The next wave goes out; the number of the wave that did.
func release_wave() -> int:
	if siege != Siege.ACTIVE:
		return 0
	wave += 1
	changed.emit()
	return wave

## `id` reached the inn alive. True if they were out.
func reach(id: StringName) -> bool:
	if siege != Siege.ACTIVE or not outside.has(id):
		return false
	outside.erase(id)
	saved.append(id)
	changed.emit()
	return true

## `id` was killed. True if they were out (anyone else's death is not the siege's to count).
func fall(id: StringName) -> bool:
	if siege != Siege.ACTIVE or not outside.has(id):
		return false
	outside.erase(id)
	lost.append(id)
	changed.emit()
	return true

## Whether `id` is still caught outside.
func is_out(id: StringName) -> bool:
	return siege == Siege.ACTIVE and outside.has(id)

## The siege is over: its last wave dead. Anyone still out was not caught, and is saved.
func finish() -> void:
	if siege == Siege.ACTIVE:
		siege = Siege.DONE
		saved.append_array(outside)
		outside.clear()
		changed.emit()

## The siege lost: back to the start, nothing out, so it can begin again.
func reset() -> void:
	if siege != Siege.ACTIVE:
		return
	siege = Siege.NONE
	wave = 0
	outside.clear()
	saved.clear()
	lost.clear()
	changed.emit()

func to_dict() -> Dictionary:
	return {"siege": int(siege), "wave": wave, "attempt": attempt, "outside": _names(outside), "saved": _names(saved), "lost": _names(lost)}

static func from_dict(d: Dictionary) -> KrampusState:
	var s := KrampusState.new()
	s.siege = clampi(int(d.get("siege", 0)), 0, int(Siege.DONE)) as Siege
	s.wave = clampi(int(d.get("wave", 0)), 0, 3)
	s.attempt = int(d.get("attempt", 0))
	for id: String in d.get("outside", []):
		s.outside.append(StringName(id))
	for id: String in d.get("saved", []):
		s.saved.append(StringName(id))
	for id: String in d.get("lost", []):
		s.lost.append(StringName(id))
	return s

static func _names(ids: Array[StringName]) -> Array:
	var out := []
	for id in ids:
		out.append(String(id))
	return out
