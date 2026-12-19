class_name Npc
extends CharacterBody3D

## One live NPC (docs/superpowers/specs/2026-09-26-npc-foundation-design.md
## §5): a body, its look, its locomotors, and -- from Tasks 5 and 6 -- its
## senses and its brain. Pooled: a director hands one node record after
## record, and setup() makes it that NPC.
##
## Its origin is at its feet, on the ground it stands on; its up is its local
## +y. Outside it is moved by the floating origin itself (it is a member of
## Universe.EXTERIOR_SPACE, under a holder that never moves); inside it is
## under the interior, which never moves at all.

const LAYER := 128
## The Interactor's group: a species with interactions joins it on setup.
const INTERACTABLE := &"interactable"
## The hull, the avatar, items and rocks.
const MASK_OUTSIDE := 1 | 4 | 32 | 64
## The interior's geometry, the avatar and items.
const MASK_INSIDE := 2 | 4 | 32
## A body this much longer than it is tall lies along its z.
const LONG := 1.3

var record: NpcRecord
var species: NpcSpecies
var site: NpcSite
var inside := false
## The director that made it live, and its space's stimulus bus.
var director: Node
var bus: Node
var intent: Intent = Intent.idle()
## id -> Locomotor, and the one in charge.
var locomotors := {}
var active: Locomotor
var look: Node3D
## Its mind, its senses and what they remember (spec §6, §7). Plain objects,
## so each can be tested without a scene.
var brain: Brain
var perception: Perception
var memory: NpcMemory
## Feels touches: a kinematic body is never pushed by a rigid one, so this is
## how it knows something ran into it (spec §6.1).
var skin: Area3D
## The last think's context, for the overlay.
var last_context: NpcContext
## Level of detail, set by its director from how near a camera is: it moves
## every `move_every` physics ticks (with their time added up) and thinks on
## one in `think_every` of its turns. 1 near a camera.
var move_every := 1
var think_every := 1
## Which physics tick of its director's round it thinks on (NpcDirector).
var think_group := 0
var _move_tick := 0
var _move_time := 0.0
var _think_turn := 0

var _shape: CollisionShape3D
var _skin_shape: CollisionShape3D
## Its voice and its wheels' whir, aboard only: outside is silent (style
## guide §2.9).
var _voice: AudioStreamPlayer3D
var _whir: AudioStreamPlayer3D
## Moving faster than this, m/s, its whir plays.
const WHIRS_OVER := 0.1
## A thing moving at least this fast against it is a touch, m/s.
const TOUCH_SPEED := 1.0
## Health and damage (docs/superpowers/specs/
## 2026-09-29-health-and-damage-design.md §6): a live NPC heals this, hp/s,
## once calm for HEAL_AFTER; a dead one lies still for CORPSE_FOR, shrinking
## away over its last CORPSE_SHRINK, then goes.
const HEAL_RATE := 0.1
const HEAL_AFTER := 10.0
const CORPSE_FOR := 20.0
const CORPSE_SHRINK := 1.0
## How far a knocked-out NPC slumps, and a flinch's squash and length.
const SLUMP := deg_to_rad(70.0)
const FLINCH := 0.8
const FLINCH_FOR := 0.15

## How hurt it is. Made from its species on setup; its director gives it the
## ledger's value for its record.
var health: Health
## Down: dead, or knocked out until `down_left` runs out.
var down := false
var down_left := 0.0
var _flinch_left := 0.0
## QE it has drained since it woke (a Limpet's sips, rock creatures spec §6.4).
var sipped := 0.0
## The look's scale as built, which its pose keeps.
var _look_scale := 1.0
## When it last came up out of the ground, or woke: the director's clock,
## seconds (rock creatures spec §5.2). think() hands the mind how long ago.
var surfaced_at := 0.0
## How far the look has sunk below its feet, metres: a burrower going under.
var look_drop := 0.0

func _init() -> void:
	collision_layer = LAYER
	motion_mode = MOTION_MODE_FLOATING
	_shape = CollisionShape3D.new()
	_shape.name = "Body"
	_shape.shape = CapsuleShape3D.new()
	add_child(_shape)
	skin = Area3D.new()
	skin.name = "Skin"
	skin.collision_layer = 0
	skin.monitorable = false
	_skin_shape = CollisionShape3D.new()
	_skin_shape.shape = CapsuleShape3D.new()
	skin.add_child(_skin_shape)
	add_child(skin)
	skin.body_entered.connect(_on_skin_touched)

## Becomes `p_record`, at home in `p_site`, standing as `pose` (site-local).
func setup(p_record: NpcRecord, p_species: NpcSpecies, p_site: NpcSite, p_inside: bool,
		pose: Transform3D) -> void:
	record = p_record
	species = p_species
	site = p_site
	inside = p_inside
	name = String(record.id).validate_node_name()
	collision_mask = MASK_INSIDE if inside else MASK_OUTSIDE
	skin.collision_mask = (4 | 32) if inside else (4 | 32 | 64)
	if inside:
		if is_in_group(Universe.EXTERIOR_SPACE):
			remove_from_group(Universe.EXTERIOR_SPACE)
	else:
		add_to_group(Universe.EXTERIOR_SPACE)
	_fit_body()
	if species.interactions.is_empty():
		if is_in_group(INTERACTABLE):
			remove_from_group(INTERACTABLE)
	else:
		add_to_group(INTERACTABLE)
	if active != null:
		active.exit(self)
	active = null
	locomotors.clear()
	for id: StringName in species.locomotors:
		var loco := make_locomotor(id)
		if loco != null:
			locomotors[id] = loco
	if not species.locomotors.is_empty() and locomotors.has(species.locomotors[0]):
		active = locomotors[species.locomotors[0]]
	_build_look()
	_set_up_sound()
	var rng := RandomNumberGenerator.new()
	rng.seed = record.seed
	brain = Brain.new()
	brain.setup(species, rng)
	perception = Perception.new()
	memory = NpcMemory.new()
	last_context = null
	intent = Intent.idle()
	velocity = Vector3.ZERO
	global_transform = site.frame() * pose
	health = Health.make(species.max_health, HEAL_AFTER, HEAL_RATE)
	health.emptied.connect(_go_down)
	down = false
	down_left = 0.0
	_flinch_left = 0.0
	sipped = 0.0
	# A node demoted under a rock comes back solid and drawn.
	look_drop = 0.0
	set_solid(true)
	look.visible = true
	surfaced_at = _clock()
	_pose_look()
	if active != null:
		active.enter(self)

## The locomotor called `id`, or null.
static func make_locomotor(id: StringName) -> Locomotor:
	var loco: Locomotor = null
	match id:
		&"deck_walker":
			loco = DeckWalker.new()
		&"surface_crawler":
			loco = SurfaceCrawler.new()
		&"burrower":
			loco = Burrower.new()
		&"ground_walker":
			loco = GroundWalker.new()
		&"zero_g_drift":
			loco = ZeroGDrift.new()
		_:
			loco = null
	if loco == null:
		push_error("Npc: no locomotor called %s" % id)
		return null
	loco.id = id
	return loco

## Hands over from the active locomotor to the one called `id`.
func switch_to(id: StringName) -> void:
	if not locomotors.has(id) or locomotors[id] == active:
		return
	if active != null:
		active.exit(self)
	active = locomotors[id]
	active.enter(self)

func _physics_process(delta: float) -> void:
	if health != null:
		health.tick(delta)
	if _flinch_left > 0.0:
		_flinch_left = maxf(_flinch_left - delta, 0.0)
		_pose_look()
	if down:
		_tick_down(delta)
		return
	# A place gone all at once (a rock out of detail after a jump) waits on the
	# director's next review to demote its NPCs: until then nothing steps on it.
	if active == null or site == null or not site.alive():
		return
	_move_time += delta
	_move_tick += 1
	if _move_tick < move_every:
		return
	var step_time := _move_time
	_move_tick = 0
	_move_time = 0.0
	active.step(self, intent, step_time)
	var next := active.handover(self)
	if next != &"":
		switch_to(next)

## Says `sound` (a Synth sound: &"droid_chirp", &"droid_beep"), if it can be
## heard where it is.
func voice(sound: StringName) -> void:
	if _voice == null or not inside:
		return
	var s := Synth.sound(sound)
	if s == null:
		return
	_voice.stream = s
	_voice.play()

func _process(_delta: float) -> void:
	if _whir == null:
		return
	var moving := inside and species.move_sound != &"" and Vector2(velocity.x, velocity.z).length() > WHIRS_OVER
	if moving and not _whir.playing:
		var s := Synth.sound(species.move_sound)
		if s != null:
			_whir.stream = s
			_whir.play()
	elif not moving and _whir.playing:
		_whir.stop()

func _set_up_sound() -> void:
	if not inside:
		for p in [_voice, _whir]:
			if p != null:
				p.stop()
		return
	if _voice == null:
		_voice = _player("Voice", -8.0)
		_whir = _player("Whir", -20.0)

func _player(label: String, db: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.name = label
	p.bus = AudioBuses.SHIP
	p.volume_db = db
	p.unit_size = 2.0
	p.position = Vector3(0, species.height * 0.6, 0)
	add_child(p)
	return p

## Its position in its site's frame.
func local_position() -> Vector3:
	return site.frame().affine_inverse() * global_position

## Its transform in its site's frame.
func local_transform() -> Transform3D:
	return site.frame().affine_inverse() * global_transform

## Senses, decides, and sets the intent its locomotor follows (spec §7).
## Called by its director a few times a second.
func think(time: float, dt: float) -> void:
	if site == null or not site.alive() or brain == null or down:
		return
	_think_turn += 1
	if _think_turn < think_every:
		return
	dt *= _think_turn
	_think_turn = 0
	var ctx := NpcContext.new()
	ctx.record = record
	ctx.species = species
	ctx.memory = memory
	ctx.time = time
	ctx.dt = dt
	ctx.extra[&"surfaced_ago"] = time - surfaced_at
	var local := local_transform()
	ctx.position = local.origin
	ctx.forward = -local.basis.z.normalized()
	ctx.up = local.basis.y.normalized()
	ctx.grounded = active.grounded() if active != null else true
	perception.sense(self, ctx, bus as StimulusBus, time)
	site.fill(ctx, self)
	ctx.extra[&"hurt_ago"] = health.since_hurt if health != null else INF
	intent = brain.think(ctx)
	if intent.action == &"bite":
		bite()
	elif intent.action == &"sip":
		sip(dt)
	elif intent.action == &"shoot":
		site.shoot(self)
	last_context = ctx
	if look != null and look.has_method(&"act"):
		look.call(&"act", intent.action)
	if ctx.voice != &"":
		voice(ctx.voice)

## A hit from a bolt or a thrown thing (hands-and-items spec §9.3): a touch,
## a shove, and the damage (health and damage spec §6): it flinches, and its
## fear rises by the share of its health it lost. A wound is told to its site.
func receive_hit(hit: Hit) -> void:
	if perception != null:
		perception.touched(hit.position, 1.0, hit.source.get_instance_id() if is_instance_valid(hit.source) else 0)
	shove(hit.impulse)
	var taken := take_damage(hit.damage)
	if taken > 0.0 and site != null:
		site.wounded(self, hit, taken)

## Takes `amount` hp; returns what it took. Nothing more happens to it down.
## A look that poses itself (a person: WadeeLook.hurt) staggers by its own
## motion instead of the squash.
func take_damage(amount: float) -> float:
	if down or health == null or amount <= 0.0:
		return 0.0
	var taken := health.take(amount)
	if taken > 0.0:
		if brain != null and brain.needs.has(&"fear"):
			brain.needs[&"fear"] = clampf(brain.needs[&"fear"] + taken / health.max, 0.0, 1.0)
		if _poses_itself():
			if not down:
				look.call(&"hurt", taken / health.max)
		else:
			_flinch_left = FLINCH_FOR
			_pose_look()
	return taken

## A look that moves as a person does (falls, staggers) by its own clips, rather
## than being turned and squashed whole (WadeeLook).
func _poses_itself() -> bool:
	return look != null and look.has_method(&"hurt")

## Bites whoever is within the species' bite_reach (the defend behaviour asks for it):
## a hit that hurts and shoves them away. Returns whether it landed.
func bite() -> bool:
	if not is_inside_tree():
		return false
	var avatar := get_tree().get_first_node_in_group(Avatar.GROUP) as Node3D
	var middle := global_position + global_basis.y * species.height * 0.5
	# whom it bites: you, or what its place lets it bite (a villager), whichever is nearer and in reach
	var victim: Node3D = null
	var to := Vector3.ZERO
	if avatar != null:
		to = avatar.global_position - middle
		if to.length() <= species.bite_reach:
			victim = avatar
	var prey: Npc = site.bite_prey(self, middle, species.bite_reach) if site != null else null
	if prey != null and (victim == null or (prey.global_position - middle).length() < to.length()):
		victim = prey
		to = prey.global_position + prey.global_basis.y * prey.species.height * 0.5 - middle
	if victim == null:
		return false
	var dir := to.normalized() if to.length() > 0.01 else -global_basis.z
	var hit := Hit.make(victim.global_position, -dir, dir, dir * species.bite_push, self)
	hit.damage = species.bite_damage
	hit.kind = &"bite"
	Hit.deliver(victim, hit)
	if look != null and look.has_method(&"act"):
		look.call(&"act", &"bite")
	return true

## Sips for `dt` seconds (rock creatures spec §6.1; the sip behaviour asks for
## it): from the avatar's suit if it is within the species' drain_reach of its
## middle, else from its place's own store (a base's, through the site). Adds
## what it got to `sipped` and returns that running total.
func sip(dt: float) -> float:
	if not is_inside_tree():
		return sipped
	var got := 0.0
	var avatar := get_tree().get_first_node_in_group(Avatar.GROUP) as Node3D
	var middle := global_position + global_basis.y * species.height * 0.5
	if avatar != null and avatar.global_position.distance_to(middle) <= species.drain_reach:
		var to := avatar.global_position - middle
		var dir := to.normalized() if to.length() > 0.01 else -global_basis.z
		var hit := Hit.make(avatar.global_position, -dir, dir, Vector3.ZERO, self)
		hit.drain = species.drain_rate * dt
		hit.kind = &"sip"
		Hit.deliver(avatar, hit)
		got = hit.drained
	elif site != null:
		got = site.sip_source(self, dt)
	sipped += got
	return sipped

func is_dead() -> bool:
	return down and species != null and species.knocked_out_for <= 0.0

## Dead, and still lying where they fell (Wadoo spec §9): a person until their
## place sleeps (their down_left is INF), any other dead one until its CORPSE_FOR
## has run out. Past that the director demotes it, and the ledger keeps it dead.
func lies_where_fell() -> bool:
	return is_dead() and down_left > 0.0

## Gets up now, at `fraction` of its health (the torch, health and damage
## spec §8.2). Only one knocked out can; the dead stay dead.
func revive(fraction := -1.0) -> void:
	if not down or is_dead():
		return
	down = false
	down_left = 0.0
	health.current = health.max * (species.wake_health if fraction < 0.0 else fraction)
	health.since_hurt = 0.0
	_pose_look()

## At 0 hp: knocked out for its species' while, or dead for good.
func _go_down() -> void:
	down = true
	intent = Intent.idle()
	velocity = Vector3.ZERO
	# Brought down going under or coming up: it lies where it is, drawn and solid.
	if active is Burrower:
		active.exit(self)
	if species.knocked_out_for > 0.0:
		down_left = species.knocked_out_for
		if look != null and look.has_method(&"act"):
			look.call(&"act", &"knocked_out")
	else:
		down_left = CORPSE_FOR
		if _poses_itself():
			# a person falls by their own motion and lies where they fell until
			# their place sleeps; you no longer walk into them
			down_left = INF
			set_solid(false)
		if director != null and director.get(&"ledger") != null:
			director.ledger.mark_dead(record.id)
		if site != null:
			site.died(self)
		if look != null and look.has_method(&"act"):
			look.call(&"act", &"dead")
	_pose_look()

func _tick_down(delta: float) -> void:
	down_left -= delta
	if is_dead():
		_pose_look()
		if down_left <= 0.0 and director != null and director.has_method(&"demote"):
			director.demote(self)
	elif down_left <= 0.0:
		revive()

## The look's pose for how it is: slumped on its side knocked out, on its
## back dead (shrinking away at the end), squashed for a moment in a flinch.
func _pose_look() -> void:
	if look == null:
		return
	if _poses_itself():
		look.transform = Transform3D(Basis.from_scale(Vector3.ONE * _look_scale), Vector3(0.0, -look_drop, 0.0))
		return
	var basis := Basis.IDENTITY
	var lift := 0.0
	var scale := _look_scale
	if down:
		if is_dead():
			# On its back, lifted by its height so it lies on the ground.
			basis = Basis(Vector3.BACK, PI)
			lift = species.height
			scale *= clampf(down_left / CORPSE_SHRINK, 0.0, 1.0)
		else:
			basis = Basis(Vector3.BACK, SLUMP)
	var squash := Vector3.ONE
	if _flinch_left > 0.0 and not down:
		squash = Vector3(1.0 / FLINCH, FLINCH, 1.0 / FLINCH)
	look.transform = Transform3D(basis * Basis.from_scale(squash * maxf(scale, 0.001)),
		Vector3(0.0, lift - look_drop, 0.0))

## Its body and its skin feel things, or not: a burrower under the rock has
## neither (rock creatures spec §5.2).
func set_solid(on: bool) -> void:
	_shape.disabled = not on
	_skin_shape.disabled = not on

## The look sunk `depth` metres below its feet (a burrower going under or
## coming up); 0 is standing.
func sink_look(depth: float) -> void:
	look_drop = depth
	_pose_look()

## It has just come up out of the ground (rock creatures spec §5.2): the mind
## hears how long ago, its place is told, and the look comes up with a flourish.
func surfaced() -> void:
	surfaced_at = _clock()
	if site != null:
		site.surfaced(self)
	if look != null and look.has_method(&"act"):
		look.call(&"act", &"emerge")

## Its director's clock, or 0 when it has none.
func _clock() -> float:
	var t: Variant = director.get(&"time") if director != null else null
	return float(t) if t != null else 0.0

## An impulse, N·s: each locomotor decides what it does to its grip.
func shove(impulse: Vector3) -> void:
	var dv := impulse / maxf(species.mass, 0.1) if species != null else impulse
	if active != null:
		active.shoved(self, dv)
	else:
		velocity += dv

## The interaction seam (spec §12.4): the Interactor's contract, routed to
## the species' interactions. The one there is: &"talk" (NpcTalk, the Wadees).
## A species with none is not in group "interactable".
func can_interact(actor: Node) -> bool:
	if species == null or site == null or is_dead():
		return false
	if species.interactions.has(NpcTalk.ID):
		return NpcTalk.can(self, actor)
	return false

func prompt_text() -> String:
	if species != null and species.interactions.has(NpcTalk.ID):
		return NpcTalk.prompt(self)
	return ""

func interact(actor: Node) -> void:
	if can_interact(actor) and species.interactions.has(NpcTalk.ID):
		NpcTalk.run(self, actor)

## Sizes the collider to the species: upright if it is about as tall as it is
## long, lying along z if it is longer.
func _fit_body() -> void:
	var capsule := _shape.shape as CapsuleShape3D
	if species.size > species.height * LONG:
		capsule.radius = species.height * 0.5
		capsule.height = maxf(species.size, species.height)
		_shape.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, capsule.radius, 0))
	else:
		capsule.radius = species.width * 0.5
		capsule.height = maxf(species.height, species.width)
		_shape.transform = Transform3D(Basis.IDENTITY, Vector3(0, capsule.height * 0.5, 0))
	var around := _skin_shape.shape as CapsuleShape3D
	around.radius = capsule.radius + 0.12
	around.height = capsule.height + 0.24
	_skin_shape.transform = _shape.transform

## Something ran into it: the avatar, or a thing moving against it fast
## enough to count.
func _on_skin_touched(body: Node3D) -> void:
	if body == self or perception == null:
		return
	var strength := 0.0
	if body.is_in_group(Avatar.GROUP):
		strength = 0.7
	elif body is RigidBody3D:
		var rel := ((body as RigidBody3D).linear_velocity - velocity).length()
		if rel >= TOUCH_SPEED:
			strength = clampf(rel / 4.0, 0.3, 1.0)
	if strength > 0.0:
		perception.touched(body.global_position, strength, body.get_instance_id())

func _build_look() -> void:
	if look != null:
		remove_child(look)
		look.free()
		look = null
	look = NpcLooks.build(species.look, float(record.seed & 0xFFFF) / 65535.0, inside, site.tint(), species.fade)
	look.name = "Look"
	# A group's creatures share one thing about how they look (a nest's glint
	# flashes on one beat): only a look that has such a thing is told.
	if look.has_method(&"set_group_seed"):
		look.call(&"set_group_seed", site.group_seed(record))
	# A person is told who they are (Wadoo spec §11): their model, colours, gear.
	if look.has_method(&"set_person"):
		look.call(&"set_person", site.person(record))
	var built := NpcLooks.built_size(species.look)
	_look_scale = species.size / built if built > 0.0 else 1.0
	look.scale = Vector3.ONE * _look_scale
	add_child(look)
