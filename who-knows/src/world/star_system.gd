class_name StarSystem
extends Node3D

## The star system as you see it (the system skeleton spec §3, §7): the only
## node that knows the system. It builds a BodyProxy per star, planet and
## moon, the star's StarHalo, a BeltLook per belt, the space dust and
## Whereabouts, places every one each physics tick for where the focus is, and
## aims the sun from the star. It makes the blowing sand too, which places
## itself.
##
## The floating origin (CLAUDE.md): this node and its `Bodies` holder sit at
## the identity and never move; each proxy is a member of
## Universe.EXTERIOR_SPACE of its own, placed afresh every tick anyway.

var recipe: SystemRecipe
var universe: Universe
## The scene's sun, re-aimed every tick; null to leave it alone.
var sun: DirectionalLight3D
var proxies: Array[BodyProxy] = []
var belts: Array[BeltLook] = []
var dust: SpaceDust
## The streaks of sand at a desert's ground (BlowingSand), which tick
## themselves from Whereabouts.
var sand: BlowingSand
## The flakes falling round the eye on a snow world (FallingSnow).
var snow: FallingSnow
var whereabouts: Whereabouts
## The star's glow seen through air, on the star's proxy (StarHalo); AirMood
## sets how strong it is.
var halo: StarHalo
## The apparent sun's disc near a world with a clock (SunClock; the day and night design §2a), in place
## of the star's own until the merge ends. Off when nothing has a clock.
var virtual_sun: MeshInstance3D
## The warp's streak for the dust (the warp spec §5.2), set every tick by
## whoever drives the warp; zero when there is none.
var streak := Vector3.ZERO

var _bodies: Node3D
var _by_id := {}

func setup(p_recipe: SystemRecipe, p_universe: Universe, p_sun: DirectionalLight3D = null) -> void:
	recipe = p_recipe
	universe = p_universe
	sun = p_sun
	_bodies = Node3D.new()
	_bodies.name = "Bodies"
	add_child(_bodies)
	# Every planned desert's plan builds at once on the workers, while the other
	# worlds' far meshes are made here; a desert's own mesh waits on its plan.
	var plan_tasks: Array[int] = []
	for b in recipe.bodies:
		if b.recipe != null:
			var task := b.recipe.start_plan()
			if task >= 0:
				plan_tasks.append(task)
	for b in recipe.bodies:
		var p := BodyProxy.new()
		p.setup(b)
		_bodies.add_child(p)
		proxies.append(p)
		_by_id[b.id] = p
	for task in plan_tasks:
		WorkerThreadPool.wait_for_task_completion(task)
	halo = StarHalo.new()
	halo.setup(SpacePalette.STARS[recipe.star.star_palette])
	proxy(recipe.star.id).add_child(halo)
	for k in recipe.belts.size():
		var look := BeltLook.new()
		look.name = "Belt%d" % k
		look.setup(recipe.belts[k], WorldSeed.sub(recipe.seed, StringName("belt_look_%d" % k)))
		add_child(look)
		belts.append(look)
	dust = SpaceDust.new()
	add_child(dust)
	whereabouts = Whereabouts.new()
	add_child(whereabouts)
	whereabouts.setup(recipe, universe)
	sand = BlowingSand.new()
	add_child(sand)
	sand.setup(whereabouts, universe)
	snow = FallingSnow.new()
	add_child(snow)
	snow.setup(whereabouts, universe)
	if sun != null:
		var palette: Dictionary = SpacePalette.STARS[recipe.star.star_palette]
		sun.light_color = palette[&"light"]
		sun.light_energy = palette[&"energy"]
		# Placed afresh every tick (_place_suns).
		virtual_sun = MeshInstance3D.new()
		virtual_sun.name = "ApparentSun"
		virtual_sun.mesh = BodyLook.mesh(recipe.star, BodyLook.STAR_DETAIL)
		virtual_sun.material_override = BodyLook.material(true)
		virtual_sun.scale = Vector3.ONE * recipe.star.radius
		virtual_sun.layers = BodyProxy.FAR_VISUAL_LAYER
		virtual_sun.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		virtual_sun.visible = false
		virtual_sun.add_to_group(Universe.EXTERIOR_SPACE)
		add_child(virtual_sun)
	place_all()

func proxy(id: StringName) -> BodyProxy:
	return _by_id.get(id)

func _physics_process(_delta: float) -> void:
	place_all()

## Places every body, and the sun, for where the focus is now.
func place_all() -> void:
	if universe == null or not is_instance_valid(universe.focus) or not universe.focus.is_inside_tree():
		return
	var focus := universe.to_universe(universe.focus.global_position)
	var well := Whereabouts.well_at(recipe, focus)
	var well_id: StringName = well.id if well != null else &""
	var star_at := SunClock.apparent_star(recipe, focus)
	var fade := SunClock.far_fade(recipe, focus)
	var near := SunClock.clock_world(recipe, focus)
	for p in proxies:
		p.place(universe, focus, well_id)
		var b := p.body
		p.place_air(focus.minus(b.point), star_at.minus(b.point).normalized(),
			whereabouts.air() if whereabouts.well() == b else 0.0)
		if b.kind != SystemBody.Kind.STAR:
			p.set_fade(1.0 if near == null or b == near or b.id == near.parent_id else fade)
	_place_suns(proxy(recipe.star.id), star_at, focus)
	for b in belts:
		b.visible = fade > 0.0
		b.place(universe, focus)
	dust.density = 1.0 if not streak.is_zero_approx() else whereabouts.dust()
	dust.streak = streak
	dust.place(universe, focus)
	if sun != null:
		aim_sun(sun, star_at, focus)

## The one sun's disc and halo: the star's own, or, near a clock world until the merge ends, the apparent
## disc at `star_at` with the star's own hidden. The star proxy's `Far` mesh is hidden, never the proxy:
## the halo is its child.
func _place_suns(star_proxy: BodyProxy, star_at: UniversePoint, focus: UniversePoint) -> void:
	var clocked := not star_at.is_equal_approx(recipe.star.point)
	var true_far := star_proxy.get_node("Far") as GeometryInstance3D
	var eye := universe.focus.global_position
	true_far.visible = not clocked
	if virtual_sun != null:
		virtual_sun.visible = clocked
	if clocked:
		var at := BodyProxy.placement(star_at, focus, universe)
		virtual_sun.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * float(at[1]) * recipe.star.radius), at[0])
		halo.place(at[0], eye)
	else:
		halo.place(star_proxy.global_position, eye)

## The belts' look while a warp carries you: every slab whole (§5.2); and no
## world starts its surface on the way past (the world scale spec §5.1).
func set_warp(on: bool) -> void:
	for b in belts:
		b.set_whole(on)
	for p in proxies:
		p.frozen = on

## Points `light` from the star at `star` towards `focus` (§7.6).
static func aim_sun(light: DirectionalLight3D, star: UniversePoint, focus: UniversePoint) -> void:
	var dir := focus.minus(star)
	if dir.is_zero_approx():
		return
	dir = dir.normalized()
	var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
	light.global_basis = Basis.looking_at(dir, up)
