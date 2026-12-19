class_name KrampusPacks
extends RefCounted

## Kindl's Krampus packs (docs/superpowers/specs/2026-12-17-krampus-design.md §6), as a pure recipe:
## the same world makes the same packs. Kindl is cut into cells of CELL m by KindlHerds' own bands (a
## cell's key and cell size give a pack its own salt), and a cell whose jittered middle stands well
## inside the forest holds a pack with chance PACK_CHANCE: two or three stalkers, each at home a few
## metres from the pack's middle. The Krampus roam any forest, so a cell the recipe fills is as good a
## place as any. The cells round the village (`avoid`) hold none: the village is safe until the siege.
## The one exception is placed by hand (`placed`): the woods along the track to the Badehaus lie inside
## VILLAGE_CLEAR, and the owner wants that walk hunted (2026-12-18). A member's id (`krampus:<cell>:<n>`) is stable for good: a stalker
## killed stays dead in the ledger.

const SITE_PREFIX := "kindl_krampus"
const SPECIES := &"krampus_stalker"
const CELL := 400.0
## The recipe's own dice (KindlHerds.unit's salt), so it never repeats the deer's cells.
const SALT := "krampus"
const PACK_CHANCE := 0.25
## A pack's middle and most of a ring of points round it stand in the forest.
const FOREST_RING := 90.0
const FOREST_RING_NEEDED := 3
const SIZE := Vector2i(2, 3)
## A member's home, m from its pack's middle.
const SPREAD := Vector2(3.0, 9.0)
## No pack's middle lies within this of a place in `avoid`, m.
const VILLAGE_CLEAR := 450.0

static func key_of(i: int, j: int) -> String:
	return KindlHerds.key_of(i, j)

static func site_id(i: int, j: int) -> StringName:
	return StringName("%s:%s" % [SITE_PREFIX, key_of(i, j)])

## Every cell whose middle may lie within `reach` m of `dir`.
static func cells_near(dir: Vector3, reach: float, radius: float) -> Array[Vector2i]:
	return KindlHerds.cells_near(dir, reach, radius, CELL)

## The pack of cell (i, j), or {} when it holds none: {key, lat, lon, members: [{species, seed, home}]}, homes
## flat in the pack's own frame (x east, z south, y 0). `avoid` is directions (unit, universe axes from the
## world's middle) to keep VILLAGE_CLEAR m from.
static func pack(terrain: WorldTerrain, i: int, j: int, avoid: Array[Vector3] = []) -> Dictionary:
	var at := KindlHerds.middle(i, j, terrain.radius, CELL, SALT)
	if absf(at.x) > KindlHerds.MAX_LAT or KindlHerds.unit(i, j, 2, SALT) >= PACK_CHANCE:
		return {}
	var dir := SystemDesign.dir_of(at.x, at.y)
	for a: Vector3 in avoid:
		if dir.angle_to(a) * terrain.radius < VILLAGE_CLEAR:
			return {}
	if not _forest(terrain, dir) or not terrain.dry_enough(dir):
		return {}
	var frame := SystemDesign.frame_at(dir, 0.0)
	var angle := FOREST_RING / terrain.radius
	var inside := 0
	for k in 4:
		var way := frame * Vector3(cos(TAU * k / 4.0), 0.0, sin(TAU * k / 4.0))
		if _forest(terrain, (dir * cos(angle) + way * sin(angle)).normalized()):
			inside += 1
	if inside < FOREST_RING_NEEDED:
		return {}
	var count := SIZE.x + int(KindlHerds.unit(i, j, 3, SALT) * float(SIZE.y - SIZE.x + 1))
	return {"key": key_of(i, j), "lat": at.x, "lon": at.y, "members": _members(count, i, j, SALT)}

## The packs a place's layout puts by hand, its "krampus" list ({id, at: [east, north] m from the place's
## middle, count, circuit}): each as `pack` gives one, with its own `circuit` (KrampusSite.circuit, m) and a
## key `<place>_<id>`. Placed without the recipe's dice or its village clearance; the layout chose the spot.
static func placed(design: PlaceDesign, world_radius: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Dictionary in design.layout().get("krampus", []):
		var at: Array = e["at"]
		var dir := design.local_dir(float(at[0]), float(at[1]), world_radius)
		var key := "%s_%s" % [design.id, e["id"]]
		out.append({"key": key, "lat": rad_to_deg(asin(dir.y)), "lon": rad_to_deg(atan2(-dir.z, dir.x)),
			"members": _members(int(e.get("count", SIZE.y)), 0, 0, "%s:%s" % [SALT, key]),
			"circuit": float(e.get("circuit", KrampusSite.CIRCUIT))})
	return out

## `count` stalkers, each at home SPREAD m from the middle, by the dice of (i, j, salt).
static func _members(count: int, i: int, j: int, salt: String) -> Array[Dictionary]:
	var members: Array[Dictionary] = []
	for k in count:
		var way := KindlHerds.unit(i, j, 10 + k * 3, salt) * TAU
		var far := lerpf(SPREAD.x, SPREAD.y, KindlHerds.unit(i, j, 11 + k * 3, salt))
		members.append({"species": SPECIES, "seed": int(KindlHerds.unit(i, j, 100 + k, salt) * 16777216.0),
			"home": Vector3(cos(way) * far, 0.0, -sin(way) * far)})
	return members

static func _forest(terrain: WorldTerrain, dir: Vector3) -> bool:
	return terrain.in_forest(dir, terrain.slope_at(dir))

## The pack's records for site id `site`; each one's id is `krampus:<cell key>:<n>`.
static func records(pack_data: Dictionary, site: StringName) -> Array[NpcRecord]:
	var out: Array[NpcRecord] = []
	var members: Array = pack_data.get("members", [])
	for k in members.size():
		var m: Dictionary = members[k]
		out.append(NpcRecord.make(StringName("krampus:%s:%d" % [pack_data["key"], k]), m["species"], site, m["home"],
			int(m["seed"]), 0))
	return out
