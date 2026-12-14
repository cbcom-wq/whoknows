extends SceneTree
## Paints the sky beyond (space sky spec §5.1) into res://data/sky/space_sky.exr:
## the "Nebula clouds" the owner chose from the concept on 2026-12-10, painted
## once, at full strength (the sky shader's NEBULA_ENERGY dims it). Re-running
## it paints the same picture.
##
## Run with the real renderer (headless cannot render), then re-import:
##   godot --path who-knows -s res://tools/space_sky/paint_space_sky.gd
##   godot --path who-knows --headless --import
##
## It paints in strips, so no single draw runs long enough to stall the GPU.
## Colours come from SpacePalette, linearised as the concept page had them.

const OUT := "res://data/sky/space_sky.exr"
const WIDTH := 4096
const HEIGHT := 2048
const STRIP := 128

func _initialize() -> void:
	_paint.call_deferred()

func _paint() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(WIDTH, STRIP)
	vp.use_hdr_2d = true
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var rect := ColorRect.new()
	rect.size = Vector2(WIDTH, STRIP)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://tools/space_sky/paint_space_sky.gdshader")
	mat.set_shader_parameter(&"size", Vector2(WIDTH, HEIGHT))
	mat.set_shader_parameter(&"base_col", _lin(SpacePalette.NEBULA_BASE))
	mat.set_shader_parameter(&"col_a", _lin(SpacePalette.NEBULA_A))
	mat.set_shader_parameter(&"col_b", _lin(SpacePalette.NEBULA_B))
	mat.set_shader_parameter(&"col_c", _lin(SpacePalette.NEBULA_C))
	mat.set_shader_parameter(&"core_col", _lin(SpacePalette.NEBULA_CORE))
	mat.set_shader_parameter(&"star_warm", _raw(SpacePalette.NEBULA_STAR_WARM))
	mat.set_shader_parameter(&"star_white", _raw(SpacePalette.NEBULA_STAR_WHITE))
	mat.set_shader_parameter(&"star_cool", _raw(SpacePalette.NEBULA_STAR_COOL))
	mat.set_shader_parameter(&"haze_white", _raw(SpacePalette.NEBULA_HAZE_WHITE))
	rect.material = mat
	vp.add_child(rect)
	root.add_child(vp)

	var picture := Image.create_empty(WIDTH, HEIGHT, false, Image.FORMAT_RGBAH)
	var strips := HEIGHT / STRIP
	for s in strips:
		mat.set_shader_parameter(&"strip", Vector2(float(s * STRIP) / HEIGHT, float(STRIP) / HEIGHT))
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		img.convert(Image.FORMAT_RGBAH)
		picture.blit_rect(img, Rect2i(0, 0, WIDTH, STRIP), Vector2i(0, s * STRIP))
		print("painted strip %d of %d" % [s + 1, strips])
	picture.convert(Image.FORMAT_RGBH)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT.get_base_dir()))
	var err := picture.save_exr(ProjectSettings.globalize_path(OUT), false)
	print("saved %s: %s" % [OUT, error_string(err)])
	quit(0 if err == OK else 1)

## A palette colour as the concept page used it: its hex taken as sRGB and
## linearised, as an rgb vector for the shader.
## A palette colour as the numbers it holds (the star tints, as the concept used them).
static func _raw(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)

static func _lin(c: Color) -> Vector3:
	var l := c.srgb_to_linear()
	return Vector3(l.r, l.g, l.b)
