extends "res://test/probes/kindl_deer.gd"

# Kindl's edelweiss in the real scene (docs/superpowers/specs/2026-12-13-kindl-wildlife-design.md §4):
# a patch near a summit stands as items, one flower picked is gone and grows again REGROW s later, and the
# frame rate at it. Run WITHOUT --headless, with no other windowed Godot running:
#
#   godot --path who-knows --resolution 1280x720 \
#     --script res://test/probes/kindl_edelweiss.gd -- <abs out dir> [patch=<n>]
#
# It lists the patches within 1.6 km of the village (EdelweissPlan), holds the starter 40 m off the nearest, waits
# for the flowers to stand, takes `edel_patch` (5 m, eye height), `edel_close` (1.5 m) and `edel_far` (30 m),
# takes one flower the way the hands do (`take`), checks it is gone, brings REGROW round and checks it is back.

const PATCH_DIST := 5.0

func _scenario() -> void:
	var field: EdelweissField = _scene.get("edelweiss")
	if field == null:
		_check(false, "edel the scene has an EdelweissField")
		return
	var here := _kz.dir()
	var found: Array = []
	for cell in KindlHerds.cells_near(here, 1600.0, _kindl.radius, EdelweissPlan.CELL):
		var patch := EdelweissPlan.patch(_terrain, cell.x, cell.y)
		if patch.is_empty():
			continue
		var d := SystemDesign.dir_of(float(patch["lat"]), float(patch["lon"]))
		found.append([acos(clampf(d.dot(here), -1.0, 1.0)) * _kindl.radius, cell, patch, d])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	print("edel    %d patches within 1.6 km of the village; summit from %.0f m (relief %.0f m)" % [found.size(),
		EdelweissPlan.summit_height(_terrain), _kindl.recipe.relief_m])
	for f: Array in found.slice(0, 6):
		print("edel      %s  %.0f m  %d flowers, ground %.0f m, slope %.2f" % [f[2]["key"], f[0], (f[2]["flowers"] as Array).size(),
			_terrain.height_at(f[3]), _terrain.slope_at(f[3])])
	if found.is_empty():
		_check(false, "edel there is edelweiss on Kindl")
		return
	var pick: Array = found[0]
	var patch: Dictionary = pick[2]
	var mid: Vector3 = pick[3]
	var way := mid.cross(Vector3.UP).normalized()
	await _hold_at(_step(mid, -way, 40.0), 3.0, way)
	var want := (patch["flowers"] as Array).size()
	print("edel    field: ", field.debug_line())
	var stood := await _until(func() -> bool: return field.standing() >= want, 15.0)
	print("edel    field: ", field.debug_line())
	_check(stood, "edel the patch's %d flowers stand (%d)" % [want, field.standing()])
	await _seconds(1.0)
	var items := _flowers()
	if items.is_empty():
		return
	_starter.exterior.visible = false
	var first: Item = items[0]
	var marker := first.get_parent() as Node3D
	var ground: Callable = PlaceField.ground_fn(_design_of(patch), _terrain)
	_ground_frame = marker.global_transform
	_ground_fn = func(p: Vector2) -> float: return (ground.call(p.x, p.y) as Vector3).y
	_aim_up = 0.12
	var centre := _flowers_centre(items)
	await _watch("edel_patch", centre, PATCH_DIST, 1.6, 0.0, 60.0)
	await _watch("edel_close", first.global_position, 1.2, 1.1, 0.0, 60.0)
	await _watch("edel_far", centre, 25.0, 1.6, 0.0, 60.0)
	await _reading("at an edelweiss patch (%d flowers)" % items.size())
	# one is picked, as the hands do it: the scene tells the field, and it frees the item
	var before := field.standing()
	field.take(first)
	first.queue_free()
	await _seconds(1.0)
	_check(field.standing() == before - 1, "edel a flower taken is gone from the patch (%d -> %d)" % [before, field.standing()])
	_check(field.picked_count() == 1, "edel one is marked picked")
	await _seconds(2.0)
	_check(field.standing() == before - 1, "edel and it does not come back at once (%d)" % field.standing())
	field.set("_clock", float(field.get("_clock")) + EdelweissField.REGROW + 1.0)
	await _seconds(2.0)
	_check(field.standing() == before, "edel it grows again after %.0f s (%d)" % [EdelweissField.REGROW, field.standing()])
	await _watch("edel_regrown", centre, PATCH_DIST, 1.6, 0.0, 60.0)
	_starter.exterior.visible = true

func _flowers() -> Array:
	var out: Array = []
	for item in get_nodes_in_group(Item.GROUP):
		if item is Item and (item as Item).definition != null and (item as Item).definition.id == EdelweissField.KIND and item.is_inside_tree() \
				and item.get_parent() != null and str(item.get_parent().name).begins_with("Edelweiss_"):
			out.append(item)
	return out

func _flowers_centre(items: Array) -> Vector3:
	var sum := Vector3.ZERO
	for i: Item in items:
		sum += i.global_position
	return sum / maxf(items.size(), 1)

func _design_of(patch: Dictionary) -> PlaceDesign:
	var d := PlaceDesign.new()
	d.id = &"edel_probe"
	d.body_id = _kindl.id
	d.lat = float(patch["lat"])
	d.lon = float(patch["lon"])
	return d
