class_name BodyProxy
extends Node3D

## One star, planet or moon as you see it (the system skeleton spec §7): at
## its true place and size when within PROXY_AT of the focus, and beyond that
## along the same direction at PROXY_AT, scaled so its angular size is exact.
## From the cockpit it looks just as the real thing would, and no camera needs
## to see further than the rocks already make it.
##
## Within surface_at() of its centre a world is drawn by its WorldSurface, at
## its true place, and the far mesh gives way (the world scale spec §5.1). The
## surface is this proxy's sibling, under the same parent that never moves.
## The surface's own collision makes it solid where anything touches it (§5.5).
##
## The floating origin (CLAUDE.md): a member of Universe.EXTERIOR_SPACE whose
## parent never moves, placed afresh every physics tick from its
## UniversePoint.

## Beyond the giant rocks' fade and inside VIEW_FAR: a body farther than this
## is drawn here, along its true direction, scaled to its true angular size.
const PROXY_AT := 350000.0
## The cameras' far plane outside (the world scale spec §5.2). It must hold
## every proxy whole: its centre at PROXY_AT plus its drawn radius, which just
## past PROXY_AT is nearly the body's true one, at most the star's full radius
## (a proxy poking past the far plane is clipped away almost entirely). It
## must also hold a world's horizon, about 120 km from its warp limit.
## Godot 4.5's Forward+ draws with reversed depth, so this far costs no
## precision up close.
const VIEW_FAR := PROXY_AT + SystemRecipe.STAR_RADIUS.y + 50000.0
## Physics layer 4, `terrain` (Planetfall §4.2).
const LAYER := 8
## Render layer 6, `far_bodies`: every far mesh and its LimbGlow sit on this bit
## alone, never with 1 as well, since a light falls on anything sharing any of
## its bits. The sun's mask has it, so far bodies stay sunlit; PlanetShine's
## leaves it out, so WADIS-shine lights Kindl's ground and never WADIS itself.
## Every camera that sees layer 1 sees it too.
const FAR_VISUAL_LAYER := 32
## The far and near looks cross-fade over this, by the built-in visibility
## ranges.
const FADE_MARGIN := 500.0
## Within SURFACE_RADII radii of its centre, and never beyond SURFACE_MOST
## (inside the far plane), a world is drawn by its surface; it goes back to
## its far mesh SURFACE_HYSTERESIS times farther out.
const SURFACE_RADII := 10.0
const SURFACE_MOST := 300000.0
const SURFACE_HYSTERESIS := 1.1
## A surface wanted nearer than this share of surface_at() is built at once (the
## game starting on the ground, a save, a jump); from farther out its roots
## are built in stages, the far mesh standing in, so crossing into a world's
## reach is not a hitch.
const SURFACE_AT_ONCE := 0.5
## Within this of its surface it casts shadows; beyond, shadows reach nothing.
const SHADOW_WITHIN := AsteroidStream.SHADOW_REACH

var body: SystemBody
## How far the focus is from its centre, as of the last place().
var distance := INF
## While a warp carries you no surface starts (the world scale spec §5.1): a
## synchronous first build mid-warp would be a hitch, for a world gone in a
## second.
var frozen := false

var _universe: Universe
var _surface: WorldSurface
## A surface whose roots are still being built; the far mesh shows meanwhile.
var _pending: WorldSurface
var _far: MeshInstance3D
var _glow: LimbGlow

func setup(p_body: SystemBody) -> void:
	body = p_body
	name = String(body.id).replace(".", "_")
	add_to_group(Universe.EXTERIOR_SPACE)
	var star := body.kind == SystemBody.Kind.STAR
	_far = _look(BodyLook.STAR_DETAIL if star else BodyLook.FAR_DETAIL, star)
	_far.name = "Far"
	add_child(_far)
	if body.ring != null:
		var ring := RingLook.new()
		ring.setup(body)
		add_child(ring)
	if body.recipe != null and body.recipe.atmosphere != WorldRecipe.Atmosphere.NONE:
		_glow = LimbGlow.new()
		_glow.setup(body)
		add_child(_glow)

## Where the proxy goes and how big it is drawn, for a body at `point` seen
## from `focus`: [engine position, scale].
static func placement(point: UniversePoint, focus: UniversePoint, universe: Universe) -> Array:
	var off := point.minus(focus)
	var d := off.length()
	if d <= PROXY_AT:
		return [universe.to_engine(point), 1.0]
	var s := PROXY_AT / d
	return [universe.to_engine(focus) + off * s, s]

## Places it for `focus`, and swaps its look, collider and shadows for how
## near that is. `well_id` is the world whose well the focus is in (&"" in none):
## inside another world's well this one is only ever its far mesh (the snow
## moon spec §2, §8), so standing on Kindl never builds WADIS's ground.
func place(universe: Universe, focus: UniversePoint, well_id: StringName = &"") -> void:
	_universe = universe
	var at := placement(body.point, focus, universe)
	distance = body.point.minus(focus).length()
	var s: float = at[1]
	global_transform = Transform3D(Basis.from_scale(Vector3.ONE * s), at[0])
	if body.kind == SystemBody.Kind.STAR:
		return
	var elsewhere := well_id != &"" and well_id != body.id
	if elsewhere:
		_drop_surface()
	elif _pending != null:
		if distance > surface_at() * SURFACE_HYSTERESIS:
			_drop_surface()
		else:
			_pending.roots_step(Time.get_ticks_usec() + AsteroidStream.APPLY_BUDGET_USEC)
			if _pending.roots_ready():
				_surface = _pending
				_pending = null
	elif distance < surface_at() and _surface == null and not frozen:
		_make_surface(distance >= surface_at() * SURFACE_AT_ONCE)
	elif distance > surface_at() * SURFACE_HYSTERESIS and _surface != null:
		_drop_surface()
	if _surface != null:
		_surface.update(focus)
	_far.visible = _surface == null
	var height := distance - body.radius
	_far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if height < SHADOW_WITHIN \
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## Draws it `f` of the way in (the far bodies near a clock world, SunClock.far_fade): hidden at 0,
## its meshes see-through by what is left, whole at 1.
func set_fade(f: float) -> void:
	visible = f > 0.0
	for c: Node in get_children():
		if c is GeometryInstance3D:
			(c as GeometryInstance3D).transparency = 1.0 - clampf(f, 0.0, 1.0)

## Draws the glow round its edge for the eye at `eye_local` from its centre
## (true metres), the sun toward `sun_dir` and `air_here` where the eye is;
## nothing for a body with no air.
func place_air(eye_local: Vector3, sun_dir: Vector3, air_here: float) -> void:
	if _glow != null:
		_glow.place(eye_local, sun_dir, air_here)

## Where the surface takes over, metres from the centre.
func surface_at() -> float:
	return minf(body.radius * SURFACE_RADII, SURFACE_MOST)

## Its surface while it is near, else null.
func surface() -> WorldSurface:
	return _surface

func _look(detail: int, star: bool) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = BodyLook.mesh(body, detail)
	m.material_override = BodyLook.material(true) if star else BodyLook.far_material()
	m.scale = Vector3.ONE * body.radius
	m.layers = FAR_VISUAL_LAYER
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m

func _make_surface(staged: bool) -> void:
	var s := WorldSurface.new()
	s.setup(body, _universe)
	get_parent().add_child(s)
	if staged:
		s.start_roots()
		_pending = s
	else:
		s.build_roots()
		_surface = s

func _drop_surface() -> void:
	for s in [_surface, _pending]:
		if s != null:
			s.queue_free()
	_surface = null
	_pending = null

func _exit_tree() -> void:
	_drop_surface()
