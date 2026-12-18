class_name DeerLook
extends Node3D

## A deer of Kindl as drawn (docs/superpowers/specs/2026-12-13-kindl-wildlife-design.md §3): CDmir's CC0
## stag or doe (assets/deer/deer_<stag|doe>.glb, tools/blender/deer_rig.py), one skinned mesh with one
## material coloured from DeerPalette by the deer's seed, and the clips Idle, Look, Graze, Walk, Gallop
## and Die, picked from how fast its Npc moves and the action its mind asks for. Far off it is cheap: no
## shadow past SHADOW_WITHIN, and its motion stepped at FAR_RATE past FULL_RATE_WITHIN.
##
## Its origin is at the feet under its middle, facing -z as every NPC does (the models face +z).

const MODELS := ["stag", "doe"]
## Clips by the mind's action, standing.
const CLIPS := {&"": &"Idle", &"graze": &"Graze", &"alert": &"Look", &"look": &"Look", &"dead": &"Die"}
## Clips that loop (Godot drops nothing here: the library names carry no _Loop).
const LOOPING := [&"Idle", &"Look", &"Graze", &"Walk", &"Gallop"]
## Moving: walking over WALK_OVER m/s, galloping over RUN_OVER.
const WALK_OVER := 0.15
const RUN_OVER := 3.2
## How fast each model's clips carry it over the ground, m/s (a foot's stride over its stance:
## deer_rig.py's walk, and the author's gallop measured against the probe).
const WALK_PACE := {"stag": 1.16, "doe": 0.93}
const RUN_PACE := {"stag": 9.0, "doe": 7.5}
const BLEND := 0.3
## Into a fall: quicker than the usual blend.
const SNAP := 0.1
## Level of detail, by the distance to the camera drawing it, m.
const SHADOW_WITHIN := 40.0
const FULL_RATE_WITHIN := 50.0
const FAR_RATE := 12.0
const LOD_EVERY := 0.5

static var _scenes := {}
static var _images := {}

var model := "doe"
var seed := 0
## What the mind asks for, and the clip playing.
var action: StringName = &""
var clip: StringName = &""
var mesh: MeshInstance3D
var player: AnimationPlayer
var _body: Node3D
var _fade := Vector2.ZERO
var _lod_left := 0.0
var _near := true
var _step_left := 0.0
var _pending := 0.0

func build(variety: float, fade: Vector2) -> void:
	_fade = fade
	seed = int(variety * 65535.0)

## Becomes `person` ({model: "stag" or "doe", seed}), told by its site.
func set_person(person: Dictionary) -> void:
	model = str(person.get("model", model))
	seed = int(person.get("seed", seed))
	_load()

func _ready() -> void:
	if _body == null:
		_load()

func _load() -> void:
	if _body != null:
		remove_child(_body)
		_body.queue_free()
		_body = null
	var scene := _scene(model)
	if scene == null:
		return
	_body = scene.instantiate()
	_body.name = "Body"
	_body.rotation = Vector3(0.0, PI, 0.0)
	add_child(_body)
	mesh = _body.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	mesh.material_override = _material()
	if _fade.y > 0.0:
		mesh.visibility_range_end = _fade.y
	player = _body.find_child("AnimationPlayer", true, false) as AnimationPlayer
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	clip = &""
	_choose(true)

static func _scene(tag: String) -> PackedScene:
	if not _scenes.has(tag):
		var path := "res://assets/deer/deer_%s.glb" % tag
		var scene: PackedScene = load(path) if ResourceLoader.exists(path) else null
		_scenes[tag] = scene
		if scene != null:
			# the clips are the scene's own resources, shared by all its instances
			var probe := scene.instantiate()
			var p := probe.find_child("AnimationPlayer", true, false) as AnimationPlayer
			for name: StringName in LOOPING:
				if p != null and p.has_animation(name):
					p.get_animation(name).loop_mode = Animation.LOOP_LINEAR
			probe.free()
	return _scenes[tag]

func _material() -> StandardMaterial3D:
	var key := "%s:%d" % [model, seed]
	if not _images.has(key):
		_images[key] = ImageTexture.create_from_image(DeerPalette.image(seed, model == "doe"))
	var m := StandardMaterial3D.new()
	m.albedo_texture = _images[key]
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	m.roughness = 0.92
	return m

## What the mind asks for this think. Falling dead plays its clip once.
func act(p_action: StringName) -> void:
	var was := action
	action = p_action
	if player == null:
		return
	if action == &"dead" and was != &"dead" and player.has_animation(&"Die"):
		clip = &"Die"
		player.speed_scale = 1.0
		player.play(&"Die", SNAP)
		player.seek(0.0, false)

## A wound: nothing to show but the run it starts (Npc sees a look that poses itself and does not
## squash it).
func hurt(_share: float) -> void:
	pass

func _process(delta: float) -> void:
	if player == null or not is_visible_in_tree():
		return
	_lod_left -= delta
	if _lod_left <= 0.0:
		_lod_left = LOD_EVERY
		_lod()
	_choose(false)
	_pending += delta
	if _near:
		player.advance(_pending)
		_pending = 0.0
	else:
		_step_left -= delta
		if _step_left <= 0.0:
			_step_left = 1.0 / FAR_RATE
			player.advance(_pending)
			_pending = 0.0

## Shadows and a full rate of motion only near the camera.
func _lod() -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var d := global_position.distance_to(cam.global_position) if cam != null else 0.0
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if d <= SHADOW_WITHIN \
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_near = d <= FULL_RATE_WITHIN

## How fast its body moves over the ground, m/s.
func speed() -> float:
	var body := get_parent() as Node3D
	var v: Variant = body.get(&"velocity") if body != null else null
	if v == null:
		return 0.0
	var up := body.global_basis.y.normalized()
	var vel: Vector3 = v
	return (vel - up * vel.dot(up)).length()

## The clip for now: moving, by its speed; standing, by the action. A fall plays to its end and stays.
func _choose(at_once: bool) -> void:
	if action == &"dead":
		return
	var s := speed()
	var want: StringName = CLIPS.get(action, &"Idle")
	var pace := 0.0
	if s > RUN_OVER:
		want = &"Gallop"
		pace = RUN_PACE[model]
	elif s > WALK_OVER:
		want = &"Walk"
		pace = WALK_PACE[model]
	if not player.has_animation(want):
		want = &"Idle"
	player.speed_scale = clampf(s / pace, 0.5, 2.4) if pace > 0.0 else 1.0
	if want == clip:
		return
	clip = want
	player.play(clip, 0.0 if at_once else BLEND)
	if at_once or not clip in [&"Walk", &"Gallop"]:
		# each deer starts its clip at its own point, so a herd is not in step
		player.seek(fposmod(float(seed) * 0.0137, player.current_animation_length), false)
