class_name KrampusSiegeSource
extends RefCounted

## The exterior director's source of the siege's stalkers (docs/superpowers/specs/2026-12-17-krampus-design.md §7):
## nothing until `KrampusState` says a siege is active, then three waves (3, 3 and 2) on the village's own ground
## (KrampusSiegeSite), coming in along the track from the forest. The next wave is let go when the one before has at
## most LEFT_ALIVE alive; the siege ends when the last wave is dead: the run is `done` and the village `siege_won`.
## Records are `krampus:siege:<attempt>:<wave>:<n>`, so a lost siege tried again makes new ones.

const PLACE := &"kerzental"
const WAVES: Array[int] = [3, 3, 2]
const LEFT_ALIVE := 1
## Where a wave comes in: this far along the track from where it begins, m, spread this far apart, m.
const OUT_ALONG := 90.0
const SPREAD := 5.0

var places: PlaceField
var village: KerzentalState
var run: KrampusState
## Laying what a dead stalker leaves (KrampusSite.drop).
var drop: Callable
## `-> KerzentalSite` or null: the town's people, as the source of Kerzental's folk has them.
var town: Callable
var _site: KrampusSiegeSite
var _director: NpcDirector
var _made := {}   # "attempt:wave" -> Array[NpcRecord]

func _init(p_places: PlaceField, p_village: KerzentalState, p_run: KrampusState) -> void:
	places = p_places
	village = p_village
	run = p_run

func records(director: NpcDirector) -> Array:
	_director = director
	var out: Array = []
	if not run.active() or places == null:
		return out
	var node := places.loaded(PLACE)
	if node == null:
		return out
	if _site == null or _site.node != node:
		_site = _make_site(node)
		if _site == null:
			return out
	_site.director = director
	_site.drop = drop
	_site.town = town.call() if town.is_valid() else null
	_release()
	for w in run.wave:
		for r: NpcRecord in _wave(w):
			out.append([r, _site])
	if run.wave >= WAVES.size() and _alive() == 0:
		run.finish()
		village.end_siege(run.saved.size(), run.lost.size())
	return out

## The siege's stalkers awake now, as bodies.
func live() -> Array[Npc]:
	var out: Array[Npc] = []
	if _director == null or _site == null:
		return out
	for n: Variant in _director.live_npcs():
		var npc := n as Npc
		if npc != null and npc.site == _site and not npc.is_dead():
			out.append(npc)
	return out

func _release() -> void:
	if run.wave < WAVES.size() and (run.wave == 0 or _alive() <= LEFT_ALIVE):
		run.release_wave()

## How many of the stalkers let go so far are not dead.
func _alive() -> int:
	var n := 0
	for w in run.wave:
		for r: NpcRecord in _wave(w):
			if _director == null or not _director.ledger.is_dead(r.id):
				n += 1
	return n

func _wave(w: int) -> Array:
	var key := "%d:%d" % [run.attempt, w]
	if not _made.has(key):
		var recs: Array[NpcRecord] = []
		var from := _entry()
		for k in WAVES[w]:
			var id := StringName("krampus:siege:%d:%d:%d" % [run.attempt, w + 1, k])
			var side := (float(k) - (WAVES[w] - 1) * 0.5) * SPREAD
			var at := from + _across() * side
			recs.append(NpcRecord.make(id, &"krampus_stalker", _site.id, Vector3(at.x, 0.0, -at.y), hash(String(id)) & 0x7FFFFFFF, 0))
		_made[key] = recs
	return _made[key]

## Where the waves come in, [east, north]: out along the track from where it begins.
func _entry() -> Vector2:
	var track: Dictionary = places.design(PLACE).layout().get("track", {})
	var from := Vector2(float((track.get("from", [96.0, 60.0]) as Array)[0]), float((track.get("from", [96.0, 60.0]) as Array)[1]))
	var b := deg_to_rad(float(track.get("bearing", 60.0)))
	return from + Vector2(sin(b), cos(b)) * OUT_ALONG

func _across() -> Vector2:
	var track: Dictionary = places.design(PLACE).layout().get("track", {})
	var b := deg_to_rad(float(track.get("bearing", 60.0)))
	return Vector2(cos(b), -sin(b))

func _make_site(node: Node3D) -> KrampusSiegeSite:
	var design := places.design(PLACE)
	var terrain := places.terrain_of_place(PLACE)
	if design == null or terrain == null:
		return null
	var site := KrampusSiegeSite.new(node, design, terrain, &"kindl_krampus_siege")
	site.herd_key = "siege"
	return site
