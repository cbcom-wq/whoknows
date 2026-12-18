extends GutTest

## Guards the rules in docs/design/visual-style.md that a machine can check.
## If one fails, fix the code. A rule changes only with the owner's approval,
## in the guide and here together.

const SHADER_DIR := "res://data/materials/interior/"
const EXTERIOR_SHADER_DIR := "res://data/materials/exterior/"

## Code that paints: every colour must come from a palette -- InteriorPalette
## inside, HullPalette for the hull's outside (the airlock's hatch face),
## SpacePalette for space: rocks, worlds and stars, OasisPalette for the
## oasis's outside: palms, water, grass, brick (desert world phase 3),
## KerzentalPalette for Kerzental, Kindl's village: roofs, plaster, timber, lights.
## InteriorKit is exempt -- it packs data (screen modes, glow energy) into
## vertex colours rather than choosing colours.
const PAINTING_FILES := [
	"res://src/world/air_mood.gd",
	"res://src/world/star_halo.gd",
	"res://src/world/limb_glow.gd",
	"res://src/world/planet_shine.gd",
	"res://src/flight/entry_glow.gd",
	"res://src/ui/computer_overlay.gd",
	"res://src/habitat/link_panel.gd",
	"res://src/ship/interior/interior_props.gd",
	"res://src/ship/interior/interior_dressing.gd",
	"res://src/ship/interior/interior_materials.gd",
	"res://src/ship/interior/interior_layout.gd",
	"res://src/ship/hull/hull_props.gd",
	"res://src/ship/hull/hull_materials.gd",
	"res://src/ship/hull/hull_layout.gd",
	"res://src/ship/hull/hull_dressing.gd",
	"res://src/ship/interior/sliding_door.gd",
	"res://src/ship/interior/toilet_lid.gd",
	"res://src/ship/interior_builder.gd",
	"res://src/ship/ship_lights.gd",
	"res://src/ship/lights_panel.gd",
	"res://src/items/item_looks.gd",
	"res://src/avatar/glove.gd",
	"res://src/avatar/hands.gd",
	"res://src/avatar/avatar.gd",
	"res://src/items/impact_flash.gd",
	"res://src/items/plasma_bolt.gd",
	"res://src/combat/bolt.gd",
	"res://src/combat/phaser_bolt.gd",
	"res://src/combat/sun_bolt.gd",
	"res://src/items/sun_rod.gd",
	"res://src/combat/turret.gd",
	"res://src/combat/turret_look.gd",
	"res://src/items/hand_lamp.gd",
	"res://src/items/flare.gd",
	"res://src/items/datapad.gd",
	"res://src/ship/airlock/airlock.gd",
	"res://src/ship/airlock/airlock_alcove.gd",
	"res://src/ship/airlock/airlock_hatch.gd",
	"res://src/ship/airlock/airlock_panel.gd",
	"res://src/ship/airlock/airlock_room.gd",
	"res://src/ship/airlock/airlock_show.gd",
	"res://src/ship/airlock/landing_ramp.gd",
	"res://src/habitat/base_exterior.gd",
	"res://src/habitat/package_ghost.gd",
	"res://src/world/rock_mesh.gd",
	"res://src/world/asteroid_recipe.gd",
	"res://src/world/asteroid_stream.gd",
	"res://src/world/asteroid_bubble.gd",
	"res://src/world/asteroid_body.gd",
	"res://src/world/rock_detail.gd",
	"res://src/world/asteroid_detail.gd",
	"res://src/world/asteroid_details.gd",
	"res://src/world/puffs.gd",
	"res://src/world/world_recipe.gd",
	"res://src/world/system_recipe.gd",
	"res://src/world/body_look.gd",
	"res://src/world/world_terrain.gd",
	"res://src/world/terrain_chunk_data.gd",
	"res://src/world/ground_cover.gd",
	"res://src/world/cover_field.gd",
	"res://src/world/world_surface.gd",
	"res://src/world/body_proxy.gd",
	"res://src/world/star_system.gd",
	"res://src/world/place_field.gd",
	"res://src/world/kerzental_build.gd",
	"res://src/world/oasis_looks.gd",
	"res://src/world/brick_shell.gd",
	"res://src/world/town_house.gd",
	"res://src/world/town_landmarks.gd",
	"res://src/world/kerzental_rooms.gd",
	"res://src/world/christmas_looks.gd",
	"res://src/world/ring_look.gd",
	"res://src/world/belt_look.gd",
	"res://src/world/space_dust.gd",
	"res://src/world/blowing_sand.gd",
	"res://src/world/falling_snow.gd",
	"res://src/flight/rcs_show.gd",
	"res://src/flight/warp_arrival.gd",
	"res://src/ship/interior/readout_panel.gd",
	"res://src/quantum/quantum_core.gd",
	"res://src/quantum/quantum_machine.gd",
	"res://src/quantum/quantum_bay.gd",
	"res://src/quantum/charge_dock.gd",
	"res://src/quantum/quantum_show.gd",
	"res://src/npc/npc_looks.gd",
	"res://src/npc/droid_look.gd",
	"res://src/npc/skitter_look.gd",
	"res://src/npc/limpet_look.gd",
	"res://src/npc/glinter_look.gd",
	"res://src/npc/delver_look.gd",
	"res://src/npc/wadee_look.gd",
	"res://src/npc/krampus_look.gd",
	"res://src/npc/deer_look.gd",
	"res://src/world/edelweiss_field.gd",
	"res://src/world/wadoo_rooms.gd",
	"res://src/world/wadoo_door.gd",
	"res://src/ui/dialog_panel.gd",
	"res://src/ship/computer/holo_volume.gd",
	"res://src/ship/computer/ship_computer.gd",
	"res://src/ship/computer/map_page.gd",
	"res://src/ship/exterior_builder.gd",
	"res://src/ship/damage_show.gd",
	"res://src/ship/gas_vents.gd",
	"res://src/combat/core_blast.gd",
	"res://src/ship/ship_breakup.gd",
	"res://src/items/repair_torch.gd",
	"res://src/ui/hurt_edge.gd",
	"res://src/ui/hull_panel.gd",
	"res://src/ui/lost_screen.gd",
	"res://tools/space_sky/paint_space_sky.gd",
	# Not its .gdshader: this test reads GDScript colours only, and the painter's
	# shader holds numeric vectors that are not colours (noise offsets, directions).
	# Its colours come in as uniforms from SpacePalette (paint_space_sky.gd).
]

## The reusable asset library and what it builds with. Ships are generated
## from blueprints, so these must work from a frame alone -- never the grid.
const REUSABLE_FILES := [
	"res://src/ship/interior/interior_props.gd",
	"res://src/ship/hull/hull_props.gd",
	"res://src/combat/turret_look.gd",
	"res://src/ship/hull/hull_materials.gd",
	"res://src/ship/interior/interior_kit.gd",
	"res://src/ship/interior/sliding_door.gd",
	"res://src/ship/interior/toilet_lid.gd",
	"res://src/items/item_looks.gd",
	"res://src/items/item.gd",
	"res://src/avatar/glove.gd",
	"res://src/avatar/hands.gd",
	"res://src/ship/airlock/airlock_hatch.gd",
	"res://src/ship/airlock/airlock_panel.gd",
	"res://src/ship/airlock/airlock_show.gd",
	"res://src/ship/airlock/landing_ramp.gd",
	"res://src/world/puffs.gd",
	"res://src/ship/interior/readout_panel.gd",
	"res://src/quantum/quantum_core.gd",
	"res://src/quantum/quantum_bay.gd",
	"res://src/quantum/charge_dock.gd",
	"res://src/quantum/quantum_show.gd",
	"res://src/quantum/quantum_machine.gd",
	"res://src/npc/npc_looks.gd",
	"res://src/npc/droid_look.gd",
	"res://src/ship/computer/holo_volume.gd",
	"res://src/ship/computer/ship_computer.gd",
	"res://src/ship/computer/computer_station.gd",
	"res://src/world/brick_shell.gd",
	"res://src/world/town_house.gd",
	"res://src/world/town_landmarks.gd",
	"res://src/world/christmas_looks.gd",
]
const GRID_SIDE := ["ShipGrid", "BlockCatalog", "DeckGraph", "InteriorLayout", "InteriorBuilder",
	"InteriorDressing"]

## A script with its comments removed, so doc comments may name what the code
## itself must not use.
static func _code(path: String) -> String:
	var out := PackedStringArray()
	for line in FileAccess.get_file_as_string(path).split("\n"):
		var comment_at := line.find("#")
		out.append(line if comment_at < 0 else line.substr(0, comment_at))
	return "\n".join(out)

func test_colours_come_only_from_the_palette():
	var literal := RegEx.create_from_string("\\bColor8?\\s*\\(|\\bColor\\.[A-Z_]+\\b")
	for path in PAINTING_FILES:
		var hit := literal.search(_code(path))
		assert_null(hit, "%s names a colour directly (%s): add it to its palette class instead -- docs/design/visual-style.md §0, §2.2"
			% [path, hit.get_string() if hit != null else ""])

func test_the_asset_library_never_sees_the_grid():
	for path in REUSABLE_FILES:
		var code := _code(path)
		for ident in GRID_SIDE:
			var use := RegEx.create_from_string("\\b%s\\b" % ident)
			assert_null(use.search(code),
				"%s uses %s: props build from (kit, frame, variety) alone -- docs/design/visual-style.md §3" % [path, ident])

func test_the_interior_shader_budget_is_three():
	var shaders: Array = []
	for file in DirAccess.get_files_at(SHADER_DIR):
		if file.ends_with(".gdshader"):
			shaders.append(file)
	shaders.sort()
	assert_eq(shaders, ["canopy_window.gdshader", "glow.gdshader", "screen.gdshader"],
		"the space style's interior shader budget is three: a fourth needs a reason no geometry can meet and the owner's approval -- docs/design/visual-style.md §2.5")

## Each shader outside the ship, mapped to the style sheet that allows it (the
## guide, §8). A world's shader is named in its sheet, with the owner's approval.
const WORLD_SHADERS := {
	"ground_ease.gdshader": "docs/design/visual-style.md",
	"space_sky.gdshader": "docs/design/visual-style.md",
}

## File names of every .gdshader under dir, its subfolders included.
static func _shaders_under(dir: String) -> Array[String]:
	var out: Array[String] = []
	for file in DirAccess.get_files_at(dir):
		if file.ends_with(".gdshader"):
			out.append(file)
	for sub in DirAccess.get_directories_at(dir):
		out.append_array(_shaders_under(dir.path_join(sub)))
	return out

## A file of the repository (outside the Godot project), by its repo-relative path.
static func _repo_file(rel: String) -> String:
	return ProjectSettings.globalize_path("res://").path_join("..").path_join(rel).simplify_path()

func test_every_exterior_shader_is_allowed_by_a_style_sheet():
	for file in _shaders_under(EXTERIOR_SHADER_DIR):
		assert_true(WORLD_SHADERS.has(file),
			"%s is not in WORLD_SHADERS: a world's shader is named in its style sheet, with the owner's approval -- docs/design/visual-style.md §8" % file)
	for shader in WORLD_SHADERS:
		var sheet := _repo_file(WORLD_SHADERS[shader])
		assert_true(FileAccess.file_exists(sheet), "style sheet %s is missing" % sheet)
		assert_string_contains(FileAccess.get_file_as_string(sheet), shader)

## A canyon's green floor draws the oasis's green linearised as the oasis kit does
## (InteriorKit.solid), so it matches it (the guide, §2.2).
func test_a_canyon_floor_is_drawn_as_the_oasis_green() -> void:
	var t := WorldTerrain.new(SystemRecipe.from_seed(1337).body(&"p3").recipe)
	var c: Dictionary = t.plan.shapes.canyons[0]
	var path: PackedVector3Array = c.path
	for i in range(2, path.size() - 2):
		if t.ground_at(path[i], 0.0) == WorldTerrain.CANYON_GREEN:
			var col := t.colour_at(path[i], 0.0, 10.0)
			var linear := OasisPalette.GREEN_PATCH.srgb_to_linear()
			var ok := false
			for k in SpacePalette.SHADES.size():
				ok = ok or col.is_equal_approx(SpacePalette.shade(linear, k))
			assert_true(ok)
			return
	pending("canyon 0 has no green floor point")
