class_name KerzentalLines
extends RefCounted

## What Kerzental's people say to you (docs/superpowers/specs/2026-12-13-kerzental-people-design.md §7), from
## data/kerzental/lines.json, picked by the Wadees' rules (WadooLines): the most specific line whose conditions
## hold (a name over a role over anyone, then the one with more conditions); a speaker with several equals goes
## through them in turn. The facts are KerzentalState.facts() and you's.

const PATH := "res://data/kerzental/lines.json"

static var _loaded: KerzentalLines

var lines: Array = []

static func shared() -> KerzentalLines:
	if _loaded == null:
		_loaded = from_file(PATH)
	return _loaded

static func from_file(path: String) -> KerzentalLines:
	var out := KerzentalLines.new()
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		push_error("KerzentalLines: %s will not parse" % path)
		return out
	out.lines = (json.data as Dictionary).get("lines", [])
	return out

## What `person` (KerzentalCast.person) says now: {pages, choice, then}, counted as heard; {} for nothing.
func pick(person: Dictionary, state: KerzentalState, speaker: StringName, you := {}) -> Dictionary:
	var facts := state.facts()
	facts.merge(you, true)
	var best: Array = []
	var best_rank := -1
	for line: Dictionary in lines:
		var r := WadooLines.rank(line, person)
		if r < 0 or not WadooLines.holds(line.get("when", {}), facts):
			continue
		r += (line.get("when", {}) as Dictionary).size()
		if r > best_rank:
			best = [line]
			best_rank = r
		elif r == best_rank:
			best.append(line)
	if best.is_empty():
		return {}
	var line: Dictionary = best[state.heard_from(speaker) % best.size()]
	var pages: Array[String] = []
	for p: String in line.get("pages", []):
		pages.append(WadooLines.fill(p, person, facts))
	var choice: Dictionary = (line.get("choice", {}) as Dictionary).duplicate(true)
	if not choice.is_empty():
		choice["ask"] = WadooLines.fill(str(choice.get("ask", "")), person, facts)
	return {"pages": pages, "choice": choice, "then": str(line.get("then", ""))}
