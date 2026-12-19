class_name KrampusSource
extends RefCounted

## The exterior director's source of Kindl's Krampus packs (docs/superpowers/specs/2026-12-17-krampus-
## design.md §6): for each anchor (your ship, you on foot) near Kindl's surface, the packs
## (KrampusPacks) of the cells within REACH of it, each on its own site (KrampusSite) with a marker
## node in Universe.EXTERIOR_SPACE carrying its frame. As KindlDeerSource: a cell is asked once what
## it holds and remembered, a pack's site is kept while an anchor is within KEEP of it and freed
## beyond, and the village's own cells hold none (KrampusPacks.VILLAGE_CLEAR).

## The world the Krampus live on: the one Kerzental stands on.
const PLACE := &"kerzental"
## A stalker wakes within its live radius, 320 m, and a cell is CELL m across.
const REACH := 700.0
const KEEP := 1700.0
## How near the surface an anchor must be for them to matter, m over the ground.
const NEAR_GROUND := 2500.0

var places: PlaceField
## Laying what a dead stalker leaves: (kind, at, up, count), the flight scene's (KrampusSite.drop).
var drop: Callable
## Set false to leave the forest empty (a test, a probe, or the day the siege has not come).
var enabled := true
var _body: SystemBody
var _terrain: WorldTerrain
var _avoid: Array[Vector3] = []
var _packs := {}    # Vector2i -> Dictionary (the pack, or {})
var _sites := {}    # Vector2i -> KrampusSite
var _records := {}  # Vector2i -> Array[NpcRecord]
var _marks := {}    # Vector2i -> Vector3

func _init(p_places: PlaceField) -> void:
	places = p_places

## Every site made now, for tests and probes.
func sites() -> Array:
	return _sites.values()

func records(director: NpcDirector) -> Array:
	var out: Array = []
	if not enabled or not _ready():
		return out
	var want := {}
	for a: Node3D in director.anchors():
		var offset := places.universe.to_universe(a.global_position).minus(_body.point)
		if offset.length() > _terrain.radius + NEAR_GROUND:
			continue
		for cell in KrampusPacks.cells_near(offset.normalized(), REACH, _terrain.radius):
			want[cell] = true
	for cell: Vector2i in want:
		var data := _pack(cell)
		if data.is_empty():
			continue
		var site := _site(cell, data, director)
		if site == null:
			continue
		site.director = director
		site.drop = drop
		if not _records.has(cell):
			_records[cell] = KrampusPacks.records(data, site.id)
		for r: NpcRecord in _records[cell]:
			out.append([r, site])
	_free_far(director)
	return out

func _ready() -> bool:
	if _terrain != null and _body != null:
		return true
	if places == null or places.universe == null or places.system == null or places.whereabouts == null:
		return false
	var design := places.design(PLACE)
	if design == null:
		return false
	_body = places.system.body(design.body_id)
	if _body == null:
		return false
	_terrain = places.whereabouts.terrain_of(_body)
	if _terrain == null or _terrain.archetype != WorldRecipe.Archetype.SNOW:
		return false
	_avoid = [design.dir()]
	return true

func _pack(cell: Vector2i) -> Dictionary:
	if not _packs.has(cell):
		_packs[cell] = KrampusPacks.pack(_terrain, cell.x, cell.y, _avoid)
	return _packs[cell]

func _site(cell: Vector2i, data: Dictionary, director: NpcDirector) -> KrampusSite:
	if _sites.has(cell):
		var have: KrampusSite = _sites[cell]
		if have.alive():
			return have
		_sites.erase(cell)
	var design := PlaceDesign.new()
	design.id = StringName("krampus_%s" % data["key"])
	design.body_id = _body.id
	design.lat = float(data["lat"])
	design.lon = float(data["lon"])
	var marker := Node3D.new()
	marker.name = "Krampus_%s" % data["key"]
	places.add_child(marker)
	marker.global_transform = Transform3D(design.frame(),
		places.universe.to_engine(PlaceField.ground_point(design, _body, _terrain)))
	marker.add_to_group(Universe.EXTERIOR_SPACE)
	var site := KrampusSite.new(marker, design, _terrain, KrampusPacks.site_id(cell.x, cell.y))
	site.herd_key = data["key"]
	site.director = director
	_sites[cell] = site
	_marks[cell] = design.dir() * _terrain.radius
	return site

## Sites with no anchor within KEEP are freed (their records are asked again if an anchor comes back).
func _free_far(director: NpcDirector) -> void:
	if _sites.is_empty():
		return
	var anchors := director.anchors()
	for cell: Vector2i in _sites.keys():
		var near := false
		var mark: Vector3 = _marks[cell]
		for a: Node3D in anchors:
			var offset := places.universe.to_universe(a.global_position).minus(_body.point)
			if offset.distance_to(mark) < KEEP:
				near = true
				break
		if not near:
			var site: KrampusSite = _sites[cell]
			_sites.erase(cell)
			_records.erase(cell)
			_marks.erase(cell)
			if is_instance_valid(site.node):
				site.node.remove_from_group(Universe.EXTERIOR_SPACE)
				site.node.queue_free()
