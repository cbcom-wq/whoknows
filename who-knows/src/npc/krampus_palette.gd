class_name KrampusPalette
extends RefCounted

## The Krampus's colours (docs/superpowers/specs/2026-12-1x-krampus-design.md), the one
## place their colour is chosen. A Krampus is one mesh whose UVs point at the texels of a
## SLOTS x 1 palette (tools/blender/krampus_base.py SLOTS, same order); fur slots blend
## root to tip along a tuft because the texture is filtered linearly, and the horn slots
## blend dark base to pale tip. The eyes are a second surface of their own, glowing amber.
## Colours are sRGB, as an albedo texture reads them. Kindl's dusk and mist are dim and
## blue, so the fur's tips are a cold grey-blue that catches the light and the roots near
## black: it reads as a silhouette with a sheen, as in the owner's reference.

const SLOTS := 16
const FUR_ROOT := 0
const FUR_TIP := 1
const CORE := 2
const SKIN := 3
const HORN_BASE := 4
const HORN := 5
const HORN_TIP := 6
const CLAW := 7
const TOOTH := 8
const ROPE := 9
const BRASS := 10
const HOOF := 11
const PUPIL := 12
const NOSE := 13
const SPARE_1 := 14
const SPARE_2 := 15

const COLOURS: Array[Color] = [
	Color("1b1e2b"), Color("58648a"), Color("10121b"), Color("2b2623"),
	Color("3b332c"), Color("b3a68e"), Color("cfc4ac"), Color("3a342d"),
	Color("c8bfa6"), Color("5a4a35"), Color("b98a3a"), Color("2a2420"),
	Color("1a0d02"), Color("10121b"), Color("1b1e2b"), Color("1b1e2b"),
]
## The eyes: amber, driven above 1 so Kindl's bloom (threshold 1.0) lifts them out of the mist.
const EYE := Color("ffb040")
const EYE_ENERGY := 2.6
const ROUGH_FUR := 0.95
const ROUGH_HORN := 0.6
const ROUGH_BRASS := 0.35
const METAL_BRASS := 0.8

## The palette texture: SLOTS x 1, RGBA8.
static func image() -> Image:
	var img := Image.create(SLOTS, 1, false, Image.FORMAT_RGBA8)
	for k in SLOTS:
		img.set_pixel(k, 0, COLOURS[k])
	return img

## How each slot meets light: SLOTS x 1, its green the roughness and its blue the metal
## (StandardMaterial3D's channels).
static func surface() -> Image:
	var img := Image.create(SLOTS, 1, false, Image.FORMAT_RGBA8)
	for k in SLOTS:
		var rough := ROUGH_FUR
		var metal := 0.0
		match k:
			HORN_BASE, HORN, HORN_TIP, TOOTH, CLAW:
				rough = ROUGH_HORN
			BRASS:
				rough = ROUGH_BRASS
				metal = METAL_BRASS
		img.set_pixel(k, 0, Color(0.0, rough, metal, 1.0))
	return img
