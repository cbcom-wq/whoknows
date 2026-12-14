class_name KerzentalLook
extends Node3D

## A person of Kerzental as drawn (docs/superpowers/specs/2026-12-13-kerzental-people-design.md §11):
## their model (assets/kerzental_folk/<model>.glb, made by tools/blender/kerzental_rig.py from the
## concept page's cast), one mesh with the materials the page gave them, and the libraries' motions
## (Quaternius UAL, CC0), picked from how fast its Npc moves and the action its mind asks for.
## Built as WadeeLook is, for the same crowd's sake: far off it is cheap (no shadow past
## SHADOW_WITHIN, motion stepped at FAR_RATE past FULL_RATE_WITHIN).
##
## Its origin is at the feet, facing -z as every NPC does (the models face +z).

## Clips by the mind's action, standing. The library's own Idle is a hunched ready stance and reads as
## about to fight (the owner, 2026-12-13): standing is a relaxed one, hands on hips, arms folded.
const CLIPS := {&"": &"Idle_Relaxed", &"relaxed": &"Idle_Relaxed", &"hips": &"Idle_Hips", &"talk": &"Idle_Talking",
	&"watch": &"Idle_FoldArms", &"nod": &"Yes", &"drink": &"Consume", &"sit": &"Sitting_Idle",
	&"sit_talk": &"Sitting_Talking", &"crouch": &"Crouch_Idle", &"cower": &"Crouch_Idle", &"dead": &"Death01"}
## Clips that loop while their action lasts, though the library made them once-through.
const HELD := [&"Consume", &"Yes"]
## Moving: walking over WALK_OVER m/s, jogging over JOG_OVER.
const WALK_OVER := 0.2
const JOG_OVER := 2.4
## The library's pace (m/s at its hips' height, LIB_HIPS m).
const WALK_PACE := 1.05
const CARRY_PACE := 0.67
const JOG_PACE := 5.9
const LIB_HIPS := 0.917
const BLEND := 0.3
## Into a stagger, s.
const SNAP := 0.08
## Level of detail, by the distance to the camera drawing it, m.
const SHADOW_WITHIN := 25.0
const FULL_RATE_WITHIN := 30.0
const FAR_RATE := 15.0
const LOD_EVERY := 0.5

static var _scenes := {}

var model := ""
var seed := 0
## What the mind asks for, and the clip playing.
var action: StringName = &""
var clip: StringName = &""
var mesh: MeshInstance3D
var player: AnimationPlayer
## The model's hips over the ground at rest, m (sets its pace).
var hips := LIB_HIPS
var _body: Node3D
var _fade := Vector2.ZERO
var _lod_left := 0.0
var _near := true
var _step_left := 0.0
var _pending := 0.0

func build(_variety: float, fade: Vector2) -> void:
	_fade = fade

## Becomes `person` ({model, seed}); a look not told is nobody yet.
func set_person(person: Dictionary) -> void:
	model = str(person.get("model", model))
	seed = int(person.get("seed", seed))
	_load()

func _ready() -> void:
	if _body == null and model != "":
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
	if _fade.y > 0.0:
		mesh.visibility_range_end = _fade.y
	player = _body.find_child("AnimationPlayer", true, false) as AnimationPlayer
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var skel := skeleton()
	if skel != null and skel.find_bone("Hips") >= 0:
		hips = skel.get_bone_global_rest(skel.find_bone("Hips")).origin.y
	clip = &""
	_choose(true)

static func _scene(tag: String) -> PackedScene:
	if not _scenes.has(tag):
		var path := "res://assets/kerzental_folk/%s.glb" % tag
		var scene: PackedScene = load(path) if ResourceLoader.exists(path) else null
		_scenes[tag] = scene
		if scene != null:
			# the clips are the scene's own resources, shared by all its instances
			var probe := scene.instantiate()
			var p := probe.find_child("AnimationPlayer", true, false) as AnimationPlayer
			for name: StringName in HELD:
				if p != null and p.has_animation(name):
					p.get_animation(name).loop_mode = Animation.LOOP_LINEAR
			probe.free()
	return _scenes[tag]

func skeleton() -> Skeleton3D:
	if _body == null:
		return null
	var found := _body.find_children("*", "Skeleton3D", true, false)
	return found[0] as Skeleton3D if not found.is_empty() else null

## What the mind asks for this think.
func act(p_action: StringName) -> void:
	action = p_action

## A wound: a stagger, played through (nothing once dead).
func hurt(_share: float) -> void:
	if action == &"dead" or player == null or not player.has_animation(&"Hit_Chest"):
		return
	clip = &"Hit_Chest"
	player.speed_scale = 1.0
	player.play(clip, SNAP)
	player.seek(0.0, false)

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

## The clip for now: moving, by its speed; standing, by the action.
func _choose(at_once: bool) -> void:
	if action == &"dead" and clip == &"Death01":
		return
	# a stagger plays to its end
	if clip == &"Hit_Chest" and action != &"dead" and player.is_playing():
		return
	var s := speed()
	var want: StringName = CLIPS.get(action, &"Idle_Relaxed")
	var pace := 0.0
	if action != &"dead" and s > JOG_OVER:
		want = &"Jog_Fwd"
		pace = JOG_PACE
	elif action != &"dead" and s > WALK_OVER:
		want = &"Walk_Carry" if action == &"carry" else &"Walk"
		pace = CARRY_PACE if action == &"carry" else WALK_PACE
	if not player.has_animation(want):
		want = &"Idle_Relaxed" if player.has_animation(&"Idle_Relaxed") else &"Idle"
	player.speed_scale = clampf(s / (pace * hips / LIB_HIPS), 0.5, 2.0) if pace > 0.0 else 1.0
	if want == clip:
		return
	clip = want
	player.play(clip, 0.0 if at_once else BLEND)
