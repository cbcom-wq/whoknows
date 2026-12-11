class_name FallingSnow
extends GPUParticles3D

## Falling snow (the snow moon spec, Task 14): small pale flakes drifting down
## round the eye on Kindl, in thick air and low over the ground, leaning along
## the world's wind (WorldTerrain.wind_at). Full below FALL_LOW over the ground,
## gone by FALL_TOP (strength()), never in air under SNOW_AIR, never on any
## world but a SNOW one, and none under a roof (`sheltered`).
##
## Made by StarSystem beside BlowingSand and built the same way: one emitter,
## ticked each physics step from Whereabouts, a member of
## Universe.EXTERIOR_SPACE whose parent never moves, with local_coords, so the
## shift carries the node and its live flakes together. It is NOT in
## Universe.HOLDS_SHIFT (an emitter that never stops would hold the origin
## back). The node is put onto the focus, stood to the up there, only the first
## time, once the focus is FALL_RECENTRE off, or once the up under the focus has
## turned FALL_TILT from the node's (each such re-placement restarts the
## flakes); the box the flakes are born in, set relative to the node, follows
## the eye.
##
## Transparent and close to the camera (style guide §2.6): FALL_AMOUNT small
## quads, faded out within FADE_WHOLE of the eye. Their one colour is the snow
## palette's `flake`. No shader (§3.9).

## Whether the focus is under a roof: no flakes fall while it is.
var sheltered: Callable

## No snow in air thinner than this.
const SNOW_AIR := 0.3
## Full at or below this many metres over the ground; gone at or above FALL_TOP.
const FALL_LOW := 30.0
const FALL_TOP := 60.0
## The box flakes are born in round the eye, metres.
const FALL_BOX := Vector3(30.0, 20.0, 30.0)
const FALL_AMOUNT := 400
## A flake's size, metres.
const FALL_SIZE := Vector2(0.04, 0.065)
## How fast a flake moves along its heading, m/s; the heading is down, leaning
## toward the wind by FALL_LEAN (so the fall itself is 0.6 to 1.2 m/s).
const FALL_SPEED := Vector2(0.77, 1.54)
const FALL_LEAN := 0.6
## A flake's life, seconds: long enough to cross the box's height.
const FALL_LIFE := 20.0
## The box runs this far under the eye, m; the rest of its height is over it.
const FALL_UNDER := 1.0
## The node is stood to the up where it was put; it is put again once the up under
## the focus has turned this far from it (walking far round the moon), radians.
const FALL_TILT := 0.15
## The node is put back onto the focus once the focus is this far from it, m.
const FALL_RECENTRE := 8000.0
## Flakes fade out closer to the eye than FADE_WHOLE, gone by FADE_GONE.
const FADE_GONE := 2.0
const FADE_WHOLE := 7.0
## The world's render layer, as BlowingSand.
const LAYER := 1

var whereabouts: Whereabouts
var universe: Universe

var _placed := false

func _init() -> void:
	name = "FallingSnow"
	amount = FALL_AMOUNT
	lifetime = FALL_LIFE
	preprocess = FALL_LIFE
	local_coords = true
	emitting = false
	amount_ratio = 0.0
	layers = LAYER
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	draw_pass_1 = flake_mesh()
	process_material = _process_material()
	add_to_group(Universe.EXTERIOR_SPACE)

func setup(p_whereabouts: Whereabouts, p_universe: Universe) -> void:
	whereabouts = p_whereabouts
	universe = p_universe

## How strongly snow falls, 0 to 1, in `air` at `altitude` metres over the
## ground. Pure; the caller says it is on a snow world.
static func strength(air: float, altitude: float) -> float:
	if air < SNOW_AIR:
		return 0.0
	return 1.0 - smoothstep(FALL_LOW, FALL_TOP, altitude)

func _physics_process(_delta: float) -> void:
	tick()

## Sets how much snow falls, and where and which way, for the focus now.
func tick() -> void:
	var terrain: WorldTerrain = null
	var over: Whereabouts.Over = null
	var ratio := 0.0
	if whereabouts != null and universe != null and is_instance_valid(universe.focus) \
			and universe.focus.is_inside_tree():
		var body := whereabouts.well()
		if body != null:
			terrain = whereabouts.terrain_of(body)
		if terrain != null and terrain.archetype == WorldRecipe.Archetype.SNOW:
			over = whereabouts.over(body)
		if over != null:
			ratio = strength(over.air, over.altitude)
	if ratio > 0.0 and sheltered.is_valid() and sheltered.call():
		ratio = 0.0
	if ratio <= 0.0:
		if emitting or amount_ratio != 0.0:
			amount_ratio = 0.0
			emitting = false
		return
	var focus := universe.focus.global_position
	amount_ratio = ratio
	if not _placed or focus.distance_to(global_position) > FALL_RECENTRE \
			or global_basis.y.normalized().angle_to(over.up) > FALL_TILT:
		_placed = true
		global_transform = Transform3D(_standing(over.up), focus)
		restart()
	emitting = true
	_lay(focus, over.up, terrain)

## A basis whose Y axis is the unit `up`, so the box stands on the ground.
static func _standing(up: Vector3) -> Basis:
	var ref := Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT
	var x := ref.cross(up).normalized()
	return Basis(x, up, x.cross(up).normalized())

## Lays the box on `focus` (engine space), the flakes falling along `-up`,
## leaning along the wind there, less toward the wind axis's poles where the
## wind's way spins round the pole (WorldTerrain.pole_fade): there they fall
## straight down.
func _lay(focus: Vector3, up: Vector3, terrain: WorldTerrain) -> void:
	var wind := terrain.wind_at(up) * WorldTerrain.pole_fade(up.dot(terrain.wind_axis))
	var to_node := global_basis.inverse()
	var m := process_material as ParticleProcessMaterial
	var middle := to_local(focus)
	# The box runs from FALL_UNDER under the eye to FALL_BOX.y - FALL_UNDER over it.
	var centre := middle + (to_node * up) * (FALL_BOX.y * 0.5 - FALL_UNDER)
	m.emission_shape_offset = centre
	m.direction = (to_node * (-up + wind * FALL_LEAN)).normalized()
	# The box and what a flake travels in its life, round the middle.
	var reach := FALL_BOX.length() * 0.5 + FALL_SPEED.y * FALL_LIFE
	visibility_aabb = AABB(centre - Vector3.ONE * reach, Vector3.ONE * reach * 2.0)

## One flake: a small quad in the snow palette's `flake`, a billboard, unshaded,
## see-through and depth-tested, its alpha from each particle's (the fade).
static func flake_mesh() -> QuadMesh:
	var mesh := QuadMesh.new()
	mesh.size = Vector2.ONE
	var look := StandardMaterial3D.new()
	look.albedo_color = SpacePalette.WORLDS[SpacePalette.SNOW_PALETTE][&"flake"]
	look.albedo_texture = _soft_dot()
	look.vertex_color_use_as_albedo = true
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.billboard_keep_scale = true
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	look.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	look.distance_fade_min_distance = FADE_GONE
	look.distance_fade_max_distance = FADE_WHOLE
	mesh.material = look
	return mesh

static func _process_material() -> ParticleProcessMaterial:
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = FALL_BOX * 0.5
	m.direction = Vector3.DOWN
	m.spread = 8.0
	m.initial_velocity_min = FALL_SPEED.x
	m.initial_velocity_max = FALL_SPEED.y
	m.gravity = Vector3.ZERO
	m.scale_min = FALL_SIZE.x
	m.scale_max = FALL_SIZE.y
	m.alpha_curve = _fade()
	return m

## Clear at birth and death, whole between.
static func _fade() -> CurveTexture:
	var c := Curve.new()
	c.add_point(Vector2(0.0, 0.0))
	c.add_point(Vector2(0.1, 1.0))
	c.add_point(Vector2(0.9, 1.0))
	c.add_point(Vector2(1.0, 0.0))
	var tex := CurveTexture.new()
	tex.curve = c
	return tex

## A round speck, whole in the middle and clear at its edge: a flake is never a
## hard square.
static func _soft_dot() -> GradientTexture2D:
	var g := Gradient.new()
	var clear := SpacePalette.UNTINTED
	clear.a = 0.0
	g.set_color(0, SpacePalette.UNTINTED)
	g.set_color(1, clear)
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 32
	tex.height = 32
	return tex
