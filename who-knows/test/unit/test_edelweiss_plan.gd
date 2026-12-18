extends GutTest

## Kindl's edelweiss patches (docs/superpowers/specs/2026-12-13-kindl-wildlife-design.md §6): a pure
## recipe over the moon's summits. The same cell gives the same patch; a patch stands high, on ground
## a flower can hold, dry; its flowers lie close to its middle and carry stable unique ids.

var _terrain: WorldTerrain
var _kindl: SystemBody

func before_all():
	_kindl = SystemRecipe.from_seed(1337).body(&"p3.m1")
	_terrain = WorldTerrain.new(_kindl.recipe)

## Patches in the cells round the village (61.2 N, -37.4 E) out to `reach` m.
func _patches(reach: float) -> Array:
	var here := SystemDesign.dir_of(61.233, -37.358)
	var out: Array = []
	for c in KindlHerds.cells_near(here, reach, _kindl.radius, EdelweissPlan.CELL):
		var p := EdelweissPlan.patch(_terrain, c.x, c.y)
		if not p.is_empty():
			out.append([c, p])
	return out

func test_the_summit_is_over_the_trees_and_most_of_the_relief():
	var h := EdelweissPlan.summit_height(_terrain)
	assert_gte(h, WorldTerrain.TREELINE)
	assert_lte(h, maxf(_terrain.recipe.relief_m, WorldTerrain.TREELINE) + 0.001)

func test_a_cell_gives_the_same_patch_every_time():
	var found := _patches(9000.0)
	assert_gt(found.size(), 0, "Kindl has edelweiss within 9 km of the village")
	for f: Array in found.slice(0, 5):
		assert_eq(EdelweissPlan.patch(_terrain, f[0].x, f[0].y), f[1])

func test_every_patch_stands_on_a_summit_on_dry_ground_a_flower_can_hold():
	for f: Array in _patches(9000.0):
		var p: Dictionary = f[1]
		var dir := SystemDesign.dir_of(float(p["lat"]), float(p["lon"]))
		assert_gte(_terrain.height_at(dir), EdelweissPlan.summit_height(_terrain) - 0.001)
		assert_lte(_terrain.slope_at(dir), EdelweissPlan.STEEPEST + 0.001)
		assert_true(_terrain.dry_enough(dir))
		assert_false(_terrain.in_forest(dir, _terrain.slope_at(dir)), "above the trees")

func test_flowers_lie_close_to_the_middle_and_ids_are_unique():
	var ids := {}
	for f: Array in _patches(9000.0):
		var p: Dictionary = f[1]
		var flowers: Array = p["flowers"]
		assert_between(flowers.size(), EdelweissPlan.PATCH.x, EdelweissPlan.PATCH.y)
		for n in flowers.size():
			assert_lte((flowers[n] as Vector2).length(), EdelweissPlan.SPREAD.y + 0.001)
			var id := EdelweissPlan.flower_id(str(p["key"]), n)
			assert_false(ids.has(id), id)
			ids[id] = true
