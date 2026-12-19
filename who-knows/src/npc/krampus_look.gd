class_name KrampusLook
extends Node3D

## A Krampus stalker as drawn (docs/concepts/krampus, look B "Folk tale"): the Blender model
## assets/krampus/krampus_stalker.glb (tools/blender/krampus_base.py), one mesh of fur tufts
## coloured from KrampusPalette, and its own clips: Idle, Prowl, Run, Lunge, Roar, Hit, Death.
## Its origin is at the feet, facing -z as every NPC does (the model faces +z).
##
## Cheap by design (as WadeeLook): one mesh and two surfaces, shadows only near, motion
## stepped at FAR_RATE past FULL_RATE_WITHIN.

const PATH := "res://assets/krampus/krampus_stalker.glb"
## Clips by the mind's action, standing and moving.
const CLIPS := {&"": &"Idle", &"prowl": &"Prowl", &"run": &"Run", &"lunge": &"Lunge", &"roar": &"Roar",
	&"dead": &"Death", &"hurt": &"Hit", &"swipe": &"Claw"}
## Played once to their end whatever the mind asks meanwhile; only death cuts one short.
const ONCE := [&"Lunge", &"Roar", &"Hit", &"Claw"]
## Moving: prowling over PROWL_OVER m/s, running over RUN_OVER.
const PROWL_OVER := 0.3
const RUN_OVER := 3.2
## The clips' own pace, m/s of ground per second of clip (measured from the baked hips by
## the probe; the concept's gait, 1.5 s a double step and 0.8 s a run).
const PROWL_PACE := 1.4
const RUN_PACE := 5.6
const BLEND := 0.25
const SNAP := 0.08
const SHADOW_WITHIN := 25.0
const FULL_RATE_WITHIN := 30.0
const FAR_RATE := 15.0
const LOD_EVERY := 0.5
## The belt's bells ring once a step (a stride is about STRIDE_PROWL m prowling, STRIDE_RUN running) when
## its camera is within BELLS_WITHIN m: heard that far through the air (design §3, 13).
const STRIDE_PROWL := 1.05
const STRIDE_RUN := 2.24
const BELLS_WITHIN := 90.0
const BELL_DB := -8.0

static var _scene: PackedScene
static var _loaded := false
static var _fur: ImageTexture
static var _surface: ImageTexture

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
var _bell_left := 0.0
var _bells: AudioStreamPlayer3D
var _rng := RandomNumberGenerator.new()

func build(_variety: float, fade: Vector2) -> void:
	_fade = fade

func _ready() -> void:
	if _body == null:
		_load()

func _load() -> void:
	var scene := _packed()
	if scene == null:
		return
	_body = scene.instantiate()
	_body.name = "Body"
	_body.rotation = Vector3(0.0, PI, 0.0)
	add_child(_body)
	mesh = _body.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	# a fur tuft is a thin pyramid seen from every side: never culled by its back faces
	mesh.set_surface_override_material(0, _fur_material())
	mesh.set_surface_override_material(1, _eye_material())
	if _fade.y > 0.0:
		mesh.visibility_range_end = _fade.y
	player = _body.find_child("AnimationPlayer", true, false) as AnimationPlayer
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for name: StringName in [&"Idle", &"Prowl", &"Run"]:
		if player.has_animation(name):
			player.get_animation(name).loop_mode = Animation.LOOP_LINEAR
	clip = &""
	_choose(true)

static func _packed() -> PackedScene:
	if not _loaded:
		_loaded = true
		_scene = load(PATH) if ResourceLoader.exists(PATH) else null
	return _scene

static func _fur_material() -> StandardMaterial3D:
	if _fur == null:
		_fur = ImageTexture.create_from_image(KrampusPalette.image())
		_surface = ImageTexture.create_from_image(KrampusPalette.surface())
	var m := StandardMaterial3D.new()
	m.albedo_texture = _fur
	# linear and unmipped: the gradient from a tuft's root to its tip is the filter's work
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	m.roughness_texture = _surface
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.metallic_texture = _surface
	m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	m.metallic = 1.0
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

static func _eye_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = KrampusPalette.EYE
	m.emission_enabled = true
	m.emission = KrampusPalette.EYE
	m.emission_energy_multiplier = KrampusPalette.EYE_ENERGY
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m

func skeleton() -> Skeleton3D:
	if _body == null:
		return null
	var found := _body.find_children("*", "Skeleton3D", true, false)
	return found[0] as Skeleton3D if not found.is_empty() else null

## What the mind asks for this think.
func act(p_action: StringName) -> void:
	var was := action
	action = p_action
	if player == null:
		return
	if action == &"dead" and was != &"dead":
		_once(CLIPS[&"dead"])
	elif action in [&"lunge", &"roar", &"swipe"] and action != was:
		_once(CLIPS[action])

## A wound of `share` of their health: a stagger. Nothing once dead.
func hurt(_share: float) -> void:
	if action == &"dead" or player == null:
		return
	_once(&"Hit")

func _once(name: StringName) -> void:
	if not player.has_animation(name):
		return
	clip = name
	player.speed_scale = 1.0
	player.play(name, SNAP)
	player.seek(0.0, false)

func _process(delta: float) -> void:
	if player == null or not is_visible_in_tree():
		return
	_lod_left -= delta
	if _lod_left <= 0.0:
		_lod_left = LOD_EVERY
		_lod()
	_choose(false)
	_ring(delta)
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

## The bells, once a step while it walks or runs, and none standing or down.
func _ring(delta: float) -> void:
	var s := speed()
	if action == &"dead" or s < PROWL_OVER:
		_bell_left = 0.0
		return
	_bell_left -= delta
	if _bell_left > 0.0:
		return
	_bell_left = (STRIDE_RUN if s > RUN_OVER else STRIDE_PROWL) / s
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null or global_position.distance_to(cam.global_position) > BELLS_WITHIN:
		return
	var bell := Synth.sound(&"krampus_bell")
	if bell == null:
		return
	if _bells == null:
		AudioBuses.ensure()
		_bells = AudioStreamPlayer3D.new()
		_bells.name = "Bells"
		_bells.bus = AudioBuses.SHIP
		_bells.max_distance = BELLS_WITHIN
		_bells.unit_size = 5.0
		_bells.max_polyphony = 3
		_bells.volume_db = BELL_DB
		_bells.position = Vector3(0.0, 1.2, 0.0)
		_rng.randomize()
		add_child(_bells)
	_bells.stream = bell
	_bells.pitch_scale = _rng.randf_range(0.92, 1.08)
	_bells.play()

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

## The clip for now: moving, by its speed; standing, by the action.
func _choose(at_once: bool) -> void:
	if player.is_playing() and player.current_animation != "":
		clip = StringName(player.current_animation)
	if action == &"dead" or (clip in ONCE and player.is_playing()):
		return
	var s := speed()
	var want: StringName = CLIPS.get(action, &"Idle")
	var pace := 0.0
	if s > RUN_OVER:
		want = &"Run"
		pace = RUN_PACE
	elif s > PROWL_OVER:
		want = &"Prowl"
		pace = PROWL_PACE
	if not player.has_animation(want):
		want = &"Idle"
	player.speed_scale = clampf(s / pace, 0.5, 2.0) if pace > 0.0 else 1.0
	if want == clip:
		return
	clip = want
	player.play(clip, 0.0 if at_once else BLEND)
