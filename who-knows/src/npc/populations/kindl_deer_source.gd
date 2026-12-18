class_name KindlDeerSource
extends RefCounted

## The exterior director's source of Kindl's deer (docs/superpowers/specs/2026-12-13-kindl-wildlife-design.md
## §4): for each anchor (your ship, you on foot) near Kindl's surface, the herds (KindlHerds) of the
## cells within REACH of it, each on its own site (KindlDeerSite) with a marker node in
## Universe.EXTERIOR_SPACE carrying its frame. A cell is asked once what it holds and remembered;
## a herd's site is kept while an anchor is within KEEP of it and freed beyond.

## The world the deer live on: the one Kerzental stands on.
const PLACE := &"kerzental"
## Cells this near an anchor offer their records (a deer wakes within its live radius, 350 m; a cell is
## about CELL m across, so its middle may be this far and a deer of it still near).
const REACH := 800.0
## A site is freed once no anchor is within this of its cell's middle.
const KEEP := 1800.0
## How near the surface an anchor must be for deer to matter, m over the ground.
const NEAR_GROUND := 2500.0

var places: PlaceField
## Laying the venison a dead deer leaves: (kind, at, up, count), the flight scene's (KindlDeerSite.drop).
var drop: Callable
var _body: SystemBody
var _terrain: WorldTerrain
var _herds := {}    # Vector2i -> Dictionary (the herd, or {})
var _sites := {}    # Vector2i -> KindlDeerSite
var _records := {}  # Vector2i -> Array[NpcRecord]
var _marks := {}    # Vector2i -> Vector3, a cell's middle, universe axes from the body

func _init(p_places: PlaceField) -> void:
	places = p_places

## Every site made now, for tests and probes.
func sites() -> Array:
	return _sites.values()

func records(director: NpcDirector) -> Array:
	var out: Array = []
	if not _ready():
		return out
	var want := {}
	for a: Node3D in director.anchors():
		var offset := places.universe.to_universe(a.global_position).minus(_body.point)
		if offset.length() > _terrain.radius + NEAR_GROUND:
			continue
		var dir := offset.normalized()
		for cell in KindlHerds.cells_near(dir, REACH, _terrain.radius):
			want[cell] = true
	for cell: Vector2i in want:
		var herd := _herd(cell)
		if herd.is_empty():
			continue
		var site := _site(cell, herd, director)
		if site == null:
			continue
		site.director = director
		site.drop = drop
		if not _records.has(cell):
			_records[cell] = KindlHerds.records(herd, site.id)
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
	return _terrain != null and _terrain.archetype == WorldRecipe.Archetype.SNOW

func _herd(cell: Vector2i) -> Dictionary:
	if not _herds.has(cell):
		_herds[cell] = KindlHerds.herd(_terrain, cell.x, cell.y)
	return _herds[cell]

func _site(cell: Vector2i, herd: Dictionary, director: NpcDirector) -> KindlDeerSite:
	if _sites.has(cell):
		var have: KindlDeerSite = _sites[cell]
		if have.alive():
			return have
		_sites.erase(cell)
	var design := PlaceDesign.new()
	design.id = StringName("deer_%s" % herd["key"])
	design.body_id = _body.id
	design.lat = float(herd["lat"])
	design.lon = float(herd["lon"])
	var marker := Node3D.new()
	marker.name = "Deer_%s" % herd["key"]
	places.add_child(marker)
	marker.global_transform = Transform3D(design.frame(),
		places.universe.to_engine(PlaceField.ground_point(design, _body, _terrain)))
	marker.add_to_group(Universe.EXTERIOR_SPACE)
	var site := KindlDeerSite.new(marker, design, _terrain, KindlHerds.site_id(cell.x, cell.y))
	site.herd_key = herd["key"]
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
			var site: KindlDeerSite = _sites[cell]
			_sites.erase(cell)
			_records.erase(cell)
			_marks.erase(cell)
			if is_instance_valid(site.node):
				site.node.remove_from_group(Universe.EXTERIOR_SPACE)
				site.node.queue_free()
