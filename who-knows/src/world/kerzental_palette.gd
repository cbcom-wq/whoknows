class_name KerzentalPalette
extends RefCounted

## Kerzental's colours (the Kindl village, docs/design/worlds/kindl.md): every
## colour the town's houses, landmarks and lights are painted in. Values are
## sRGB, from the approved concept (docs/concepts/kindl-village/index.html).

const TILE := Color("6e3428")
const TIMBER := Color("4a2a1e")
const STONE := Color("8a7e74")
## Wall plaster, painted per house: ochre, cream, salmon, sage, white, sky.
const PLASTER := [
	Color("d9a441"), Color("e6d8b8"), Color("d98e72"),
	Color("a3b28c"), Color("e9e5dc"), Color("a3b8c8"),
]
const WOOD := Color("5a3a26")
## Shutters: green, red.
const SHUTTER := [Color("3f5a46"), Color("a8302a")]
const GOLD := Color("c9a24a")
const COPPER := Color("5f8a78")
const COBBLE := Color("6a625c")
const DARK := Color("1e1a1c")
## Not in the concept: dark, a hair lighter than DARK.
const IRON := Color("2b2a2c")
## Garlands and wreaths.
const GARLAND := Color("2d4a32")
## A window that is lit, and a street lamp: the concept's WARM.
const WINDOW_GLOW := Color(1, 0.76, 0.42)
const LAMP_GLOW := Color(1, 0.76, 0.42)
## The market tree's green: the friendly fir's, as Kindl's firs were painted before
## its forests went to a darker spruce (the concept's `xfir`).
const XFIR := Color("1f3a2a")
## The Badehaus's pine (a sauna's benches and walls, the deck): light and dark, and the pools' water.
const PINE := Color("c09058")
const PINE_DARK := Color("a97a46")
const WATER := Color("5f9aa8")
## Steam over the Badehaus's pools: soft warm white, and the same clear (a puff's edge and its ends).
const STEAM := Color(0.93, 0.9, 0.86, 0.22)
## The steam's thin end, higher up a wisp.
const STEAM_THIN := Color(0.93, 0.9, 0.86, 0.1)
const STEAM_SOLID := Color(0.93, 0.9, 0.86, 1.0)
const STEAM_CLEAR := Color(0.93, 0.9, 0.86, 0.0)
## A window that is dark.
const DEAD_GLASS := Color("0c0f1c")
## Festive bulbs: red, gold, green, blue, pink, teal, orange.
const BULBS := [
	Color(1, 0.1, 0.07), Color(1, 0.62, 0.08), Color(0.1, 1, 0.25), Color(0.2, 0.4, 1),
	Color(1, 0.2, 0.65), Color(0.1, 0.95, 0.85), Color(1, 0.38, 0.05),
]


## A plaster colour for `variety` in 0..1 (clamped; 1.0 is the last colour).
static func plaster(variety: float) -> Color:
	var i := int(floor(clampf(variety, 0.0, 1.0) * PLASTER.size()))
	return PLASTER[mini(i, PLASTER.size() - 1)]
