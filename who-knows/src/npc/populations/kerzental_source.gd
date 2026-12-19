class_name KerzentalSource
extends RefCounted

## The exterior director's source of Kerzental's people (docs/superpowers/specs/
## 2026-12-13-kerzental-people-design.md §11), as WadooSource is Wadoo's: the cast, offered while the
## village is loaded and an anchor (your ship, you on foot) is within NEAR_ENOUGH of it. Under attack
## they are all in the inn (KerzentalSite.inn, once the town has built its room).

const PLACE := &"kerzental"
const NEAR_ENOUGH := 1500.0

var places: PlaceField
## You: they keep a little room from you.
var avatar: Node3D
var site: KerzentalSite
## What the village has against you, and what killing one of them costs you (see KerzentalSite).
var state: KerzentalState
var reset: Callable
## Showing what they say, and what of you their lines read (KerzentalSite.on_talk, you).
var on_talk: Callable
var you: Callable
var on_give: Callable
## The siege's run and where its stalkers are (KerzentalSite.run, threats).
var run: KrampusState
var threats: Callable
var _records: Array[NpcRecord] = []

func _init(p_places: PlaceField) -> void:
	places = p_places

func records(director: NpcDirector) -> Array:
	var out: Array = []
	var node := places.loaded(PLACE) if places != null else null
	if node == null:
		site = null
		return out
	if site == null or site.node != node:
		if not _near(director, node):
			return out
		site = _make_site(node)
		if site == null:
			return out
	site.director = director
	site.avatar = avatar
	site.attack = places.kerzental.attack
	site.state = state if state != null else places.kerzental
	site.reset = reset
	site.on_talk = on_talk
	site.you = you
	site.on_give = on_give
	site.run = run
	site.threats = threats
	if site.sheltering() and site.inn().is_empty():
		return out
	if _records.is_empty():
		_records = KerzentalCast.records()
	for r in _records:
		out.append([r, site])
	return out

func _make_site(node: Node3D) -> KerzentalSite:
	var design := places.design(PLACE)
	var terrain := places.terrain_of_place(PLACE)
	if design == null or terrain == null:
		return null
	return KerzentalSite.new(node, design.layout(), PlaceField.ground_fn(design, terrain),
		design.frame().inverse() * -PlaceField.origin_of(design, terrain))

func _near(director: NpcDirector, node: Node3D) -> bool:
	for a: Node3D in director.anchors():
		if a.global_position.distance_to(node.global_position) < NEAR_ENOUGH:
			return true
	return false
