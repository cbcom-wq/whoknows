extends GutTest

## A ship's bunks are beds you can lie in (docs/superpowers/specs/2026-12-13-day-night-design.md §4): one Bed per
## bunk the dressing drew, kept through every rebuild.

var _root: Node
var _ship: Ship

func before_each():
	_root = load("res://scenes/flight_test.tscn").instantiate()
	add_child_autofree(_root)
	await wait_process_frames(2)
	_ship = _root.aboard

## The bunk markers the dressing left: one per bunk it drew.
func _bunk_markers() -> Array:
	return _ship.interior_builder.dressing_markers("Bunk_")

func test_the_starter_has_a_bed_per_lower_bunk():
	var bunks := _bunk_markers()
	assert_gt(bunks.size(), 0, "the starter has a bunk room")
	assert_eq(_ship.beds().size(), bunks.size(), "one bed per bunk")
	for bed in _ship.beds():
		var near := false
		for m: Node3D in bunks:
			var mattress_top := m.transform * Vector3(0, 0, 0)
			if bed.transform.origin.distance_to(mattress_top) < 0.5:
				near = true
		assert_true(near, "%s lies where a bunk's mattress is" % bed.name)
		assert_true(bed.is_in_group("interactable"))
		assert_eq(bed.collision_layer, 2)

func test_the_bed_is_at_the_mattress_top():
	var bunk: Node3D = _bunk_markers()[0]
	var bed: Bed = _ship.beds()[0]
	var up := bunk.global_basis.y
	assert_almost_eq(bed.global_position.dot(up) - bunk.global_position.dot(up), 0.0, 0.05,
		"the bunk marker is the mattress top, and the bed lies on it")

func test_beds_survive_a_rebuild():
	var before := _ship.beds().duplicate()
	assert_gt(before.size(), 0)
	_ship.set_grid(_ship.grid, false)
	await wait_process_frames(2)
	var after := _ship.beds()
	assert_eq(after.size(), before.size(), "still one bed per bunk")
	for b in before:
		assert_true(after.has(b), "%s was moved, not rebuilt" % b.name)
	assert_eq(_ship.interior.find_children("Bed_*", "Bed", false, false).size(), before.size(), "no strays left behind")

func test_a_ship_bed_is_not_under_attack():
	var bed: Bed = _ship.beds()[0]
	assert_false(bed.under_attack.call(), "a ship's bunk is never the village")
	assert_eq(bed.prompt_text(), "Sleep")
	assert_same(bed.clock, _root.world_clock, "the scene wired it")
