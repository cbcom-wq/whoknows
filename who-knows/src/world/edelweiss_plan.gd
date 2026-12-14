class_name EdelweissPlan
extends RefCounted

## Where Kindl's edelweiss grows (docs/superpowers/specs/2026-12-13-kindl-wildlife-design.md §6), as a
## pure recipe: the same world makes the same patches. The moon is cut into cells of CELL m (the same
## latitude/longitude bands the deer's herds use, KindlHerds), and a cell whose jittered middle stands
## near a summit (SUMMIT_SHARE of the world's relief and over, not too steep, dry, above the trees)
## holds a patch with chance CHANCE: PATCH flowers within SPREAD m of its middle. Each patch is its own
## small frame (EdelweissField), so nothing here is an engine position.
## A flower's id is `edel:<cell key>:<n>`, stable: the field keeps what was picked by it.

const SALT := "edelweiss"
const CELL := 60.0
const MAX_LAT := 84.0
## The ground this share of the world's relief over its radius, and higher, is "near the top".
const SUMMIT_SHARE := 0.72
## Ground steeper than this (radians) grows none: a flower needs a ledge to stand on.
const STEEPEST := 0.75
const CHANCE := 0.45
const PATCH := Vector2i(3, 7)
## A flower's distance from its patch's middle, m.
const SPREAD := Vector2(0.6, 5.5)

## The height over the radius, m, from which ground counts as a summit on `terrain`.
static func summit_height(terrain: WorldTerrain) -> float:
	return maxf(terrain.recipe.relief_m * SUMMIT_SHARE, WorldTerrain.TREELINE)

static func key_of(i: int, j: int) -> String:
	return "%d_%d" % [i, j]

static func flower_id(key: String, n: int) -> String:
	return "edel:%s:%d" % [key, n]

## The patch of cell (i, j), or {} when it holds none: {key, lat, lon, flowers: [Vector2 (east, north) m]}.
static func patch(terrain: WorldTerrain, i: int, j: int) -> Dictionary:
	var at := KindlHerds.middle(i, j, terrain.radius, CELL, SALT)
	if absf(at.x) > MAX_LAT or KindlHerds.unit(i, j, 2, SALT) >= CHANCE:
		return {}
	var dir := SystemDesign.dir_of(at.x, at.y)
	if terrain.height_at(dir) < summit_height(terrain) or terrain.slope_at(dir) > STEEPEST or not terrain.dry_enough(dir):
		return {}
	var count := PATCH.x + int(KindlHerds.unit(i, j, 3, SALT) * float(PATCH.y - PATCH.x + 1))
	var flowers: Array[Vector2] = []
	for k in count:
		var way := KindlHerds.unit(i, j, 10 + k * 2, SALT) * TAU
		var far := lerpf(SPREAD.x, SPREAD.y, KindlHerds.unit(i, j, 11 + k * 2, SALT))
		flowers.append(Vector2(cos(way), sin(way)) * far)
	return {"key": key_of(i, j), "lat": at.x, "lon": at.y, "flowers": flowers}
