extends GutTest

## KrampusLook (docs/concepts/krampus, tools/blender/krampus_base.py): the model faces -z,
## is one mesh of two surfaces (fur from KrampusPalette, glowing eyes), has all seven clips,
## picks one by speed and action, and is a modest triangle count.

const CLIP_NAMES := [&"Idle", &"Prowl", &"Run", &"Lunge", &"Roar", &"Hit", &"Death", &"Claw"]
const MAX_TRIANGLES := 40000

var _body: CharacterBody3D
var _look: KrampusLook

func _make() -> KrampusLook:
	_body = CharacterBody3D.new()
	add_child_autofree(_body)
	_look = KrampusLook.new()
	_look.build(0.5, Vector2(330, 380))
	_body.add_child(_look)
	return _look

func test_the_palette_has_a_colour_for_each_slot():
	assert_eq(KrampusPalette.COLOURS.size(), KrampusPalette.SLOTS)
	assert_eq(KrampusPalette.image().get_width(), KrampusPalette.SLOTS)
	assert_eq(KrampusPalette.surface().get_width(), KrampusPalette.SLOTS)

func test_one_mesh_with_fur_and_eyes():
	var look := _make()
	assert_eq(look.find_children("*", "MeshInstance3D", true, false).size(), 1)
	assert_eq(look.mesh.mesh.get_surface_count(), 2, "fur and eyes")
	var fur := look.mesh.get_surface_override_material(0) as StandardMaterial3D
	assert_eq(fur.cull_mode, BaseMaterial3D.CULL_DISABLED)
	var img := fur.albedo_texture.get_image()
	assert_true(img.get_pixel(KrampusPalette.FUR_TIP, 0).is_equal_approx(KrampusPalette.COLOURS[KrampusPalette.FUR_TIP]))
	var eye := look.mesh.get_surface_override_material(1) as StandardMaterial3D
	assert_gt(eye.emission_energy_multiplier, 1.0, "bright enough for Kindl's bloom")

func test_it_is_a_modest_mesh():
	var look := _make()
	var arrays := look.mesh.mesh.surface_get_arrays(0)
	var tris := (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	assert_lt(tris, MAX_TRIANGLES)

func test_it_has_every_clip():
	var look := _make()
	for name in CLIP_NAMES:
		assert_true(look.player.has_animation(name), "clip %s" % name)
	assert_eq(look.player.get_animation(&"Prowl").loop_mode, Animation.LOOP_LINEAR)
	assert_eq(look.player.get_animation(&"Death").loop_mode, Animation.LOOP_NONE)

func test_it_faces_minus_z():
	var look := _make()
	var skel := look.skeleton()
	var head := look.to_local(skel.global_transform * skel.get_bone_global_rest(skel.find_bone("Jaw")).origin)
	var hoof := look.to_local(skel.global_transform * skel.get_bone_global_rest(skel.find_bone("HoofL")).origin)
	assert_lt(head.z, hoof.z - 0.05, "its head is forward of its feet, along -z")

func test_it_picks_the_clip_for_its_speed():
	var look := _make()
	await get_tree().process_frame
	assert_eq(look.clip, &"Idle")
	_body.velocity = Vector3(0.0, 0.0, -1.4)
	look._choose(true)
	assert_eq(look.clip, &"Prowl")
	_body.velocity = Vector3(0.0, 0.0, -5.0)
	look._choose(true)
	assert_eq(look.clip, &"Run")

func test_a_wound_staggers_and_death_stays_down():
	var look := _make()
	look.hurt(0.2)
	assert_eq(look.clip, &"Hit")
	look.act(&"dead")
	assert_eq(look.clip, &"Death")
	_body.velocity = Vector3(0.0, 0.0, -5.0)
	look._choose(false)
	assert_eq(look.clip, &"Death", "the dead do not run")
