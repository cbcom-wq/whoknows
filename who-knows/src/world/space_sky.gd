class_name SpaceSky
extends RefCounted
## The outside's sky (space sky spec §5.2): the air as today's procedural sky
## drew it, and the sky beyond, the painted nebula the owner chose on
## 2026-12-10, fixed to the universe. AirMood writes its air colours, the sun's
## glow, how much of the nebula shows (nebula_show) and the sky's turn
## (universe_turn); this gives the material, with the picture bound.

const SHADER := preload("res://data/materials/exterior/space_sky.gdshader")
const PICTURE := preload("res://data/sky/space_sky.exr")

## How bright the nebula is drawn. The owner chose 0.25 in the concept, seen
## through ACES; space here is linear, so this is set from renders to match
## that look (space sky spec §5.2), and the owner settles it.
const NEBULA_ENERGY := 0.25

## The sky's material, with the picture and NEBULA_ENERGY; the air's colours
## start at today's space.
static func material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter(&"nebula", PICTURE)
	m.set_shader_parameter(&"nebula_energy", NEBULA_ENERGY)
	m.set_shader_parameter(&"nebula_show", 1.0)
	m.set_shader_parameter(&"universe_turn", Basis.IDENTITY)
	m.set_shader_parameter(&"sky_top_color", SpacePalette.SPACE_SKY_TOP)
	m.set_shader_parameter(&"sky_horizon_color", SpacePalette.SPACE_SKY_HORIZON)
	m.set_shader_parameter(&"ground_horizon_color", SpacePalette.SPACE_SKY_HORIZON)
	m.set_shader_parameter(&"ground_bottom_color", SpacePalette.SPACE_GROUND_BOTTOM)
	return m
