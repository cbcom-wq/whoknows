class_name DeerPalette
extends RefCounted

## Kindl's deer's colours (docs/superpowers/specs/2026-12-13-kindl-wildlife-design.md §3), the one
## place a deer's colour is chosen. A deer is one mesh whose UVs point into a WIDTH x ROWS palette
## image (tools/blender/deer_rig.py): row BODY_ROW is the coat's ramp, one colour along t in 0..1
## where each vertex sits (the muzzle, the hooves, the dark lower legs, the back's stripe, the coat,
## the belly and throat, the rump patch), so the regions blend softly; ANTLER_ROW runs from the
## antler's dark base to its pale tips; EYE_ROW is the eye. The game builds the image for each deer
## from its seed, so every deer of a herd is a little different.
## Colours are sRGB, as an albedo texture reads them. The owner approved them as rendered, 2026-12-14.

const WIDTH := 64
const ROWS := 8
## Rows, top down in the image (the Blender script's ROW_*).
const BODY_ROW := 7
const ANTLER_ROW := 6
const EYE_ROW := 5

## The ramp's stops, t then colour: the same t as the Blender script's T_*.
const T_MUZZLE := 0.0
const T_HOOF := 0.1
const T_LEG := 0.22
const T_BACK := 0.34
const T_COAT := 0.5
const T_BELLY := 0.8
const T_RUMP := 1.0

const MUZZLE := Color("2a1f18")
const HOOF := Color("1d1712")
const LEG := Color("3d291b")
const BACK := Color("4f3523")
## Winter coats, from a cool grey-brown to a warm red-brown (Kindl is snow: a greyer coat than the
## red deer of the summer).
const COATS: Array[Color] = [Color("6b5240"), Color("6f4a30"), Color("74543a"), Color("5e4a3a")]
const BELLY := Color("c4b08c")
const RUMP := Color("d8c9a6")
const ANTLER_BASE := Color("5e4632")
const ANTLER_TIP := Color("d3c6a6")
const EYE := Color("120d09")
## A doe's coat is a shade lighter and yellower than a stag's, by this much toward DOE_TINT.
const DOE_TINT := Color("8a6a48")
const DOE_SHARE := 0.25

## The image for a deer of `seed`; a doe (`doe` true) wears the lighter coat.
static func image(seed: int, doe: bool) -> Image:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var coat: Color = COATS[rng.randi() % COATS.size()]
	if doe:
		coat = coat.lerp(DOE_TINT, DOE_SHARE)
	# a deer's coat is a little darker or lighter than the next
	coat = coat.lightened(rng.randf_range(-0.06, 0.06)) if rng.randf() < 0.5 else coat.darkened(rng.randf_range(0.0, 0.08))
	var stops: Array = [[T_MUZZLE, MUZZLE], [T_HOOF, HOOF], [T_LEG, LEG], [T_BACK, BACK], [T_COAT, coat],
		[T_BELLY, BELLY], [T_RUMP, RUMP]]
	var img := Image.create(WIDTH, ROWS, false, Image.FORMAT_RGB8)
	img.fill(Color.GRAY)
	for x in WIDTH:
		var t := float(x) / float(WIDTH - 1)
		img.set_pixel(x, BODY_ROW, _along(stops, t))
		img.set_pixel(x, ANTLER_ROW, ANTLER_BASE.lerp(ANTLER_TIP, t))
		img.set_pixel(x, EYE_ROW, EYE)
	return img

static func _along(stops: Array, t: float) -> Color:
	for i in range(1, stops.size()):
		var a: Array = stops[i - 1]
		var b: Array = stops[i]
		if t <= float(b[0]):
			var k := 0.0 if is_equal_approx(float(b[0]), float(a[0])) else (t - float(a[0])) / (float(b[0]) - float(a[0]))
			return (a[1] as Color).lerp(b[1] as Color, clampf(k, 0.0, 1.0))
	return (stops[stops.size() - 1] as Array)[1] as Color
