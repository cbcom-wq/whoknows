extends GutTest
## The sky beyond's picture (space sky spec §5.1), painted once by
## tools/space_sky/paint_space_sky.gd: an equirectangular HDR picture with no
## seam where it wraps, one colour along each pole, and stars in it.

const PICTURE := "res://data/sky/space_sky.exr"

var _img: Image

func before_all():
	_img = Image.load_from_file(ProjectSettings.globalize_path(PICTURE))

func _lum(c: Color) -> float:
	return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b

func _mean(img: Image) -> float:
	var total := 0.0
	var n := 0
	for y in range(0, img.get_height(), 8):
		for x in range(0, img.get_width(), 8):
			total += _lum(img.get_pixel(x, y))
			n += 1
	return total / n

func test_the_picture_is_twice_as_wide_as_high():
	assert_not_null(_img, "no picture at %s: run the paint tool" % PICTURE)
	if _img == null:
		return
	assert_eq(_img.get_width(), 2 * _img.get_height())
	assert_gte(_img.get_width(), 4096)

func test_the_picture_wraps_without_a_seam():
	if _img == null:
		fail_test("no picture")
		return
	var w := _img.get_width()
	var diff := 0.0
	for y in _img.get_height():
		diff += absf(_lum(_img.get_pixel(0, y)) - _lum(_img.get_pixel(w - 1, y)))
	diff /= _img.get_height()
	assert_lt(diff, 0.02 * _mean(_img) + 0.002, "the wrap's columns differ by %f" % diff)

func test_the_poles_are_one_colour():
	if _img == null:
		fail_test("no picture")
		return
	for y in [0, _img.get_height() - 1]:
		var lo := INF
		var hi := -INF
		var total := 0.0
		for x in _img.get_width():
			var l := _lum(_img.get_pixel(x, y))
			lo = minf(lo, l)
			hi = maxf(hi, l)
			total += l
		var mean := total / _img.get_width()
		assert_lt(hi - lo, 0.05 * mean + 0.002, "row %d varies from %f to %f" % [y, lo, hi])

func test_the_picture_is_not_empty_or_blown():
	if _img == null:
		fail_test("no picture")
		return
	var mean := _mean(_img)
	assert_between(mean, 0.005, 0.5, "mean luminance %f" % mean)
	var bright := 0
	var bad := 0
	for y in _img.get_height():
		for x in _img.get_width():
			var l := _lum(_img.get_pixel(x, y))
			if is_nan(l) or is_inf(l):
				bad += 1
			elif l > 1.0:
				bright += 1
	assert_eq(bad, 0, "NaN or INF pixels")
	assert_gte(bright, 500, "only %d pixels brighter than 1.0: no stars?" % bright)
