extends "res://test/probes/land_render.gd"

# The ground's easing shader draws exactly what BodyLook.material(false) draws once
# eased (the wadis land spec §8.2, Task 15). Five of land_render.gd's views are each
# rendered twice from the same place with the same ground: once with the chunks'
# own material (WorldSurface.ground_material, every ease run out and every band
# set to WorldSurface.NO_BAND, so ease 1 wherever the eye is) and
# once with BodyLook.material(false), and the two PNGs compared: the mean absolute
# difference of each channel must be under MEAN_MAX/255 and no pixel's channel
# further than PIXEL_MAX/255 off. Run WITHOUT --headless:
#
#   godot --path who-knows --resolution 1280x720 \
#     --script res://test/probes/ground_shader_match.gd -- <abs out dir> views
#
# The PNGs are land_<view>_ease.png and land_<view>_standard.png.

const MATCH_VIEWS := ["shore_10km", "range_2km", "canyon_300m", "canyon_floor_1.6m", "wadoo_pad_1.6m"]
const MEAN_MAX := 1.0
const PIXEL_MAX := 4

var _matched := 0

func _is_matched(shot_name: String) -> bool:
	for w in MATCH_VIEWS:
		if shot_name.begins_with(w):
			return true
	return false

## Only the matched views are held and shot; the rest of land_render's are skipped.
func _view(shot_name: String, cam: Vector3, eye: float, target: Vector3, target_h: float, hold := 40.0, relit := false) -> void:
	if _is_matched(shot_name):
		await super._view(shot_name, cam, eye, target, target_h, hold, relit)

func _bare_shot(shot_name: String, pose: Transform3D) -> void:
	if not _is_matched(shot_name):
		return
	# Every ease run out first: the timer's, and by distance (the wadis land spec
	# §8.6) every chunk at ease 1 wherever the eye is, as a band that never ends.
	var waited := 0
	while not _surface._easing.is_empty() and waited < 600:
		await _frames(1)
		waited += 1
	_bands(true)
	_ground_with(WorldSurface.ground_material())
	await super._bare_shot(shot_name + "_ease", pose)
	_ground_with(BodyLook.material(false))
	await super._bare_shot(shot_name + "_standard", pose)
	_ground_with(WorldSurface.ground_material())
	_bands(false)
	var a := Image.load_from_file("%s/land_%s_ease.png" % [_out, shot_name])
	var b := Image.load_from_file("%s/land_%s_standard.png" % [_out, shot_name])
	a.convert(Image.FORMAT_RGB8)
	b.convert(Image.FORMAT_RGB8)
	var da := a.get_data()
	var db := b.get_data()
	var sum := PackedFloat64Array([0.0, 0.0, 0.0])
	var worst := 0
	var over := 0
	for i in da.size():
		var d := absi(da[i] - db[i])
		sum[i % 3] += d
		worst = maxi(worst, d)
		if d > PIXEL_MAX:
			over += 1
	var px := float(da.size() / 3)
	var line := "match   %s: mean abs diff R %.4f G %.4f B %.4f (of 255), worst channel %d, %d channels over %d" % [
		shot_name, sum[0] / px, sum[1] / px, sum[2] / px, worst, over, PIXEL_MAX]
	print(line)
	_matched += 1
	_check(da.size() == db.size() and a.get_size() == b.get_size(), "%s: the two renders are the same size" % shot_name)
	_check(sum[0] / px < MEAN_MAX and sum[1] / px < MEAN_MAX and sum[2] / px < MEAN_MAX, "%s: mean difference under %.0f/255" % [shot_name, MEAN_MAX])
	_check(worst <= PIXEL_MAX, "%s: no pixel over %d/255 (worst %d)" % [shot_name, PIXEL_MAX, worst])

## Each drawn chunk's own band, while _bands has set them aside: key -> band.
var _own_bands := {}

## Every drawn chunk's band WorldSurface.NO_BAND (`none`), or its own again.
func _bands(none: bool) -> void:
	for k: Vector4i in _surface._chunks:
		var m := _surface._chunks[k] as MeshInstance3D
		if none:
			_own_bands[k] = _surface.morph_band(k)
		var band: Vector2 = WorldSurface.NO_BAND if none else _own_bands.get(k, _surface.morph_band(k))
		m.set_instance_shader_parameter(WorldSurface.BAND_NEAR_PARAM, band.x)
		m.set_instance_shader_parameter(WorldSurface.BAND_FAR_PARAM, band.y)

## Every chunk drawn with `material`.
func _ground_with(material: Material) -> void:
	for c in _surface.get_children():
		if c is MeshInstance3D:
			(c as MeshInstance3D).material_override = material

func _flights() -> void:
	pass
