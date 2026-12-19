extends Node3D

## Builds the starter shuttle from the ship library (data/ships/starter.json;
## docs/superpowers/specs/2026-10-02-ship-library-design.md §3), so
## flight_test.tscn always has a ship.
##
## It also keeps the one saved game (docs/superpowers/specs/
## 2026-09-26-saving-design.md): a launch resumes it, and it saves itself in
## calm moments. This is the one place that knows every part of the game, so
## capture() and restore here gather and hand out each part's dictionary.

## The ship you are aboard changed (many ships spec §4.1).
signal aboard_changed(ship: Ship)
## Where you are changed (habitat modules spec §5.5): a ship or a base.
signal home_changed(home: GridHome)
## You died with nowhere to wake (hostile ships spec §8.3): SHIP LOST or SUIT
## LOST is on the screen, and the game goes back to the last save after it.
signal lost(text: String)

@onready var _starter: Ship = $Ship
@onready var _hud: HudRoot = $HudRoot
@onready var _director: CameraDirector = $CameraDirector
@onready var _prompt: Label = $Prompt/Label
@onready var _interactor: Interactor = $Ship/Interior/Avatar/Head/Interactor
@onready var _avatar: Avatar = $Ship/Interior/Avatar
@onready var _universe: Universe = $Universe
@onready var _stream: AsteroidStream = $AsteroidStream

## Every ship in the world (many ships spec §5), and the one you are in, or
## the one your suit belongs to outside (§3.4).
var fleet: Fleet
var aboard: Ship
## Where you are (habitat modules spec §5.5): the ship you are aboard or the
## base you are in, or the one your suit belongs to outside. A ship
## here is always `aboard`.
var home: GridHome
## The base a loaded game had you in (habitat modules spec §11.2): woken in
## _restore_places, boarded at the end of _ready; null aboard a ship.
var _loaded_home: Base
## On a spacewalk, which ship your suit belongs to (§4.3).
var suit_tie: SuitTie
## Every base (habitat modules spec §9.1).
var bases: Bases
## Every ship the game can build, from data/ships (ship library spec §3.2):
## loaded first in _ready, or by _starter_grid() on a bare instance.
var library: ShipLibrary
## Which ship you start aboard (ship designer spec §7.2): a library id, or a
## res:// or absolute path to a ship file. Anything but the starter is for a
## probe or a render, so it turns saving off: the owner's game is never
## touched. Set before the scene enters the tree.
var starter_ship := String(ShipLibrary.STARTER)
## A test that saves aboard another ship sets this, with a save_path of its own
## (ship bridge spec §3.5): starter_ship then leaves saving as it is.
var keep_saving := false

## The star system the flight is in (the system skeleton spec §4), from the
## world seed, and the node that draws its star, planets and moons.
var system: SystemRecipe
var star_system: StarSystem
## The outside's sky, haze and light by the air (desert-world spec §6.2-§6.3).
var air_mood: AirMood
## WADIS-shine on a moon's night side (PlanetShine), beside the sun.
var planet_shine: PlanetShine
var wind_sound: WindSound
## What pulls where, one for every ship (desert-world spec §5.1); built in _wire_star_system (which _wire_universe calls).
var world_gravity: WorldGravity
## Every salvage cloud, under Outside (quantum energy spec §10.2).
var salvage: SalvageField
## Every stray item adrift outside (saving spec §7), under Outside.
var strays: StrayField
## The system's named places, under Outside (the oasis).
var places: PlaceField

## Saving (saving spec §9): on in the real game, off in headless runs. A test
## turns it on, with a path of its own, before the scene enters the tree.
var save_enabled := SaveGame.enabled_by_default()
var save_path := SaveGame.DEFAULT_PATH
var save_game: SaveGame
var save_gate := SaveGate.new()
## Seconds of play in this game, across every session of it.
var play_time := 0.0
## True when this session resumed a saved game rather than starting a new one.
var resumed := false
## Seconds since a hostile bolt last hit a ship you were aboard (hostile
## ships spec §8.4): it runs on when you board another, so boarding mid-fight
## opens no save.
var since_fired_on := INF
## The end of a life (§8.3): the white, the black and the line, then `reload`,
## which goes back to the last save as a launch does. A test injects its own.
var lost_screen: LostScreen
var reload: Callable
var _lost := false
## Set on the tree by the reload after a death, which keeps it, so a game
## launched with --new-game resumes the save it lost back to rather than
## setting it aside again.
const BACK_TO_SAVE := &"back_to_save"
## Set by the dev reset (F9) before its reload: the new game begins over Wadoo's
## oasis rather than in space at the entry (the owner's request, 2026-11-22).
const START_AT_WADOO := &"start_at_wadoo"

var _reticle: Reticle
var _interact_prompt := ""
var _grasp_prompt := ""
## The computer mode (computer mode spec §3.3, §5): its input and its overlay.
var computer_input: ComputerModeInput
var computer_overlay: ComputerOverlay
var _universe_readout: Label
var _saved_tag: SavedTag
var npc_debug: NpcDebug
var npc_bus: StimulusBus
var exterior_npcs: NpcDirector
## The exterior director's source of rock creatures, kept for the dev spawner.
var rock_life: RockLifeSource
## The exterior director's source of Wadoo's people (Wadoo spec §4, §12).
var wadoo: WadooSource
var kerzental_folk: KerzentalSource
## Kindl's deer, a herd on every forest cell near you (the Kindl wildlife spec §4).
var deer_herds: KindlDeerSource
## Kindl's Krampus packs, prowling every forest away from the village (the Krampus design §6).
var krampus_packs: KrampusSource
var krampus_siege_source: KrampusSiegeSource
## Kindl's edelweiss: patches near the summits that grow again once picked (EdelweissField).
var edelweiss: EdelweissField
## What Wadoo knows of you (Wadoo spec §6), saved as the part "wadoo".
var wadoo_state := WadooState.new()
## What state Kerzental is in (Kerzental plan, Task 11), saved as the part "kerzental";
## F5 flips it. A new game, or an old save, finds the village under attack.
var kerzental_state := KerzentalState.new()
## The siege's own run, saved as the part "krampus" (Krampus design §7), and what tells the sleep when it comes.
var krampus_state := KrampusState.new()
var krampus_siege: KrampusSiege
var _sleeping_in_village := false
## The clock of every world with a day (Kindl's), and what a resumed game saved of it (read before the
## system exists, handed over in _wire_air).
var world_clock: WorldClock
var _saved_clock := {}
## The saved picks of Kindl's edelweiss, handed to the field when it is made (`_wire_places`).
var _edelweiss_saved := {}
## The panel you talk to a Wadee in, and who you are talking with: {npc, said}.
var dialog: DialogPanel
var _talking := {}
## What F10 made, one per director (rock creatures spec §7.2): the exterior's
## and each ship's.
var dev_creatures := {}
## The dead and the wounded, for every director (health and damage spec §6).
var npc_ledger := NpcLedger.new()
var contact_markers: Array[ContactMarker] = []
## The course on the HUD, one per view (bridge computer spec §6.1, §8).
var course_markers: Array[CourseMarker] = []
var course_chime: AudioStreamPlayer
## The warp on the HUD (the warp spec §7.3): its panel in the band, and a
## bracket per world, one per view.
var warp_panel: WarpPanel
## The spawn panel (ship library spec §5): F6.
var spawn_panel: SpawnPanel
## The creature panel (rock creatures spec §7.2): F10.
var creature_panel: CreaturePanel
## The pilot readout (hostile ships spec §10.2): F2.
var pilot_readout: PilotReadout
## The side of your nose the next hostile comes from, +1 or -1: it alternates
## (hostile ships spec §10.1).
var _hostile_side := 1.0
## A hostile's skill is drawn from this.
var _hostile_rng := RandomNumberGenerator.new()
var body_markers: Array[BodyMarker] = []
## Every turret bolt (ship weapons spec §6.3), under Outside.
var bolt_pool: BoltPool
## The marked targets on the HUD, one per view (spec §9.2), and the weapons on the band.
var target_brackets: Array[TargetBrackets] = []
var weapons_strip: WeaponsStrip
## Which body the debug hop last put you by (F7), in the system's order.
var hop_index := -1
## The debug hop leaves you this far off a body's surface, or nearer a small
## moon, so you are near it.
const HOP_OFF := 3000.0
const HOP_INSIDE := 200.0
## A new game starts this far over the oasis's floor (Wadoo), m: near enough to
## see the village, and clear of its walls and palms.
const WADOO_START_OFF := 150.0
## A save from another world generator brings every ship along, lined up this
## far apart beside the starter (many ships spec §6.3).
const RESTART_ROW := 300.0
## The dev reset (F9) asks twice: a second F9 inside this many seconds starts
## a new game.
const RESET_WINDOW := 3.0
var _reset_armed_at := -INF
## Why a save waits on a fight (hostile ships spec §8.4).
const UNDER_ATTACK := "under attack"

## The interior's own mood (spec §3.3): dim and warm, with bloom turning the
## thin lit strips into light. It goes on the interior camera, not the world,
## so the chase view and the canopy feed keep the WorldEnvironment's look.
const INTERIOR_ENVIRONMENT: Environment = preload("res://data/environments/ship_interior.tres")

## The outside's mood (ship exterior spec §6.3): a near-black ambient, so the
## sun's side of a rock reads as it did and its night side waits for your
## lights, and a gentle bloom on lenses, windows and strips. Tuned at the
## renders.
const OUTSIDE_AMBIENT_ENERGY := AirMood.SPACE_AMBIENT_ENERGY
const OUTSIDE_GLOW_INTENSITY := AirMood.TODAY_GLOW
const OUTSIDE_GLOW_BLOOM := AirMood.SPACE_BLOOM
## Screen, not the engine's default soft light: soft light on a near-black
## night draws no visible halo round a lens, however strong the light is.
## AirMood's today look, which it gives back when the filmic look ends.
const OUTSIDE_GLOW_BLEND := AirMood.TODAY_GLOW_BLEND

func _ready() -> void:
	_load_library()
	if starter_ship != String(ShipLibrary.STARTER) and not keep_saving:
		save_enabled = false
	var saved := _read_save()
	var starter_part := _part_named(saved, Fleet.STARTER)
	var layout := Ship.layout_of(starter_part) if resumed else null
	if resumed and (layout == null or layout.coords().is_empty()):
		push_error("FlightTest: the saved starter has no blocks; starting a new game")
		resumed = false
		saved = {}
		starter_part = {}
	if resumed:
		_starter.launch_blueprint = Ship.launch_of(starter_part)
		npc_ledger.from_dict(saved.get("npcs", {}))
		wadoo_state = WadooState.from_dict(saved.get("wadoo", {}))
		kerzental_state = KerzentalState.from_dict(saved.get("kerzental", {}))
		krampus_state = KrampusState.from_dict(saved.get("krampus", {}))
		_saved_clock = saved.get("clock", {})
		_edelweiss_saved = saved.get("edelweiss", {})
	var chosen := {} if resumed else _starter_file()
	if not resumed and starter_ship != String(ShipLibrary.STARTER):
		_starter.launch_blueprint = ShipBlueprint.from_grid(chosen["grid"], chosen["name"])
	_starter.set_grid(layout if resumed else chosen["grid"], not resumed)
	if resumed:
		_starter.restore_aboard(starter_part)
	_make_fleet()
	_make_bases()
	_make_suit_tie()
	_place_avatar_on_deck()
	# A target to hostiles outside, on a spacewalk or on foot on a world
	# (hostile ships spec §4.2); Weapons keeps you out while aboard, and
	# TargetContacts never lists the kind.
	Weapons.join(_avatar, Weapons.YOU)
	_set_interior_mood()
	_set_outside_mood()
	_wire_hud()
	_wire_other_marker()
	_wire_prompt()
	_wire_computer_mode()
	_wire_hands()
	_wire_hurt()
	_wire_universe(saved)
	_wire_npcs()
	_wire_sensors()
	_wire_warp()
	_wire_weapons()
	_wire_spawn()
	_wire_saving()
	_wire_lost()
	for ship in fleet.ships():
		_wire_ship(ship)
	fleet.joined.connect(_wire_ship)
	fleet.left.connect(_on_ship_left)
	board(aboard, true)
	if _loaded_home != null:
		board_base(_loaded_home, true)
	air_mood.snap()
	planet_shine.tick()

## The ship library (ship library spec §3.2). A file that would not load is an
## error in the output, and left out.
func _load_library() -> void:
	library = ShipLibrary.load_from_dir()
	for e in library.errors:
		push_error("ShipLibrary: " + e)

## Every ship in the world (many ships spec §5): the starter first, aboard.
func _make_fleet() -> void:
	fleet = Fleet.new()
	fleet.name = "Fleet"
	fleet.home = self
	fleet.outside = $Outside
	fleet.universe = _universe
	# In a base you are aboard no ship, so yours may sleep (habitat modules
	# spec §9.3).
	fleet.aboard = func() -> Ship: return aboard if home == aboard else null
	add_child(fleet)
	fleet.adopt(_starter)
	aboard = _starter
	home = _starter

## Every base (habitat modules spec §9.3): sharing the fleet's interior slots,
## and play time as the drills' clock. Its system is set in _wire_universe,
## once the system exists.
func _make_bases() -> void:
	bases = Bases.new()
	bases.name = "Bases"
	bases.home = self
	bases.outside = $Outside
	bases.universe = _universe
	bases.slots = fleet.slots
	bases.clock = func() -> float: return play_time
	bases.inside = func() -> Base: return home as Base
	bases.ship_near = func(p: Vector3) -> Ship: return fleet.nearest(p)
	bases.joined.connect(_wire_base)
	add_child(bases)

## In through a base's airlock, you are in it.
func _wire_base(base: Base) -> void:
	base.airlock_crossed.connect(func(_who: Avatar, outward: bool) -> void:
		if not outward:
			board_base(base))
	base.set_own(base == home)

## Everything one ship needs from the game, once (many ships spec §5.2): every
## ship at the end of _ready, and each the fleet takes in after.
func _wire_ship(ship: Ship) -> void:
	# The ship's scene cannot reach the game's director by path (§3.2).
	ship.seat.director = _director
	ship.pilot.bind_director(_director)
	ship.pilot.lights = ship.lights
	# Godot's cameras stop drawing at 4 km; a world's horizon is about 120 km
	# off (the world scale spec §5.2).
	for cam: Camera3D in [ship.chase_camera, ship.canopy_camera]:
		cam.far = BodyProxy.VIEW_FAR
	# Hurt (health and damage spec §7.4, §8.1): a hole where you stand puts you
	# outside; a shed plate is a stray.
	ship.blocks_lost.connect(_on_blocks_lost.bind(ship))
	ship.plate_shed.connect(func(item: Item) -> void: strays.adopt(item))
	# A hit it takes knocks your view if you are in it (hostile ships spec §6.1).
	ship.felt_hit.connect(_on_felt_hit.bind(ship))
	# HOLD while a hostile is out for it warns on the band (hostile ships spec §4.3).
	ship.flight_computer.hostile_engaging = _hostile_engaging.bind(ship)
	# Its crew answers to the game's ledger, and shows on F4. The crew woke
	# with the ship, before it had the ledger.
	ship.npc_director.ledger = npc_ledger
	var dev := DevCreatures.new()
	dev_creatures[ship.npc_director] = dev
	ship.npc_director.sources.append(dev)
	for npc: Npc in ship.npc_director.live_npcs():
		npc.health.current = npc_ledger.health_of(npc.record.id, npc.health.max)
	npc_debug.directors.append(ship.npc_director)
	# Its sensors (NPC foundation spec §22; the system skeleton spec §8, §10):
	# signs of life, big rocks to 30 km, the star, planets and moons.
	ship.sensors.universe = _universe
	ship.sensors.add_source(LifeContacts.new(_stream, exterior_npcs, _universe))
	ship.sensors.add_source(RockContacts.new(_stream.seed, _stream.recipe.start, _stream.shapes))
	ship.sensors.add_source(BodyContacts.new(system))
	ship.sensors.add_source(PlaceContacts.new(system))
	ship.sensors.add_source(TargetContacts.new(ship.exterior, _universe))
	ship.sensors.system = system
	ship.sensors.whereabouts = star_system.whereabouts
	ship.sensors.course_arrived.connect(_on_course_arrived.bind(ship))
	# Only the ship you are aboard scans (§5.2); board() moves it after.
	ship.sensors.process_mode = Node.PROCESS_MODE_INHERIT if ship == aboard else Node.PROCESS_MODE_DISABLED
	# The speed limit climbs with altitude in a world's well (the world scale
	# spec §6).
	ship.flight_computer.whereabouts = star_system.whereabouts
	ship.flight_computer.gravity = world_gravity
	# Its warp (the warp spec §5): J at its helm engages it.
	ship.warp.bind(system, _universe, star_system.whereabouts, ship.sensors, _stream.recipe,
		warp_busy_for.bind(ship))
	ship.pilot.warp_pressed.connect(ship.warp.engage)
	ship.warp.travel_started.connect(_on_warp_started)
	ship.warp.travel_ended.connect(_on_warp_ended)
	# In through its airlock, you are aboard it (§4.3).
	ship.airlock_crossed.connect(_on_airlock_crossed.bind(ship))
	# At 0% HULL it goes, and everyone aboard (hostile ships spec §8.2).
	ship.destroyed.connect(_on_ship_destroyed)
	# A hard landing is a warning and a thud, no damage yet (desert-world spec
	# §5.2): the thud is the one the hull already has, heard only aboard.
	ship.landing.hard_landing.connect(_on_hard_landing.bind(ship))

func _on_hard_landing(speed: float, ship: Ship) -> void:
	ship.hull_struck(speed)
	if ship == aboard and warp_panel != null:
		warp_panel.toast("HARD LANDING · %.1f M/S" % speed)

## A ship at 0% HULL (hostile ships spec §8.2): its core goes up and it
## breaks apart, everyone aboard it dies, in the ledger so they never wake,
## the items aboard are lost, and the fleet lets it go a frame later. A
## neighbour the blast destroys runs all of this itself, at once and once:
## Ship.destroyed is said only the first time.
##
## You aboard it die with it (§8.3): SHIP LOST, first, so the white comes with
## the flash. That ship is never let go: freeing its interior would free you,
## and the game goes back to the last save anyway.
func _on_ship_destroyed(ship: Ship) -> void:
	var you_too := you_aboard(ship)
	if you_too:
		lose("SHIP LOST")
	_blow_up(ship)
	_kill_aboard(ship)
	if you_too:
		return
	_out_of_your_ship(ship)
	fleet.destroy.call_deferred(ship)

## Whether you are aboard `ship` (§8.2 step 3): walking or seated in its
## interior -- at its weapons station's gun camera you are still in its seat --
## or in one of its airlocks, an alcove's too.
func you_aboard(ship: Ship) -> bool:
	if ship == null or _avatar == null:
		return false
	if _avatar.mode == Avatar.Mode.PLATING:
		return _avatar.get_parent() == ship.interior
	for airlock: Airlock in ship.airlocks.values():
		if not airlock.occupancy()["room_empty"]:
			return true
	return false

## Your ship destroyed while you are out of it, on a spacewalk or in a base
## (§8.3): the starter, never freed, stands in as `aboard`, so nothing holds a
## freed ship; and outside you have nowhere to wake until your suit belongs to
## another ship (SuitTie), so blacking out loses the game (_rescue).
func _out_of_your_ship(ship: Ship) -> void:
	# Your suit's speed is no longer relative to a hull that is gone.
	if _avatar.hull == ship.exterior:
		_avatar.hull = null
	if ship != aboard:
		return
	var base := home as Base
	if ship != _starter:
		board(_starter, true)
		if base != null:
			board_base(base, true)
	if base == null:
		home = null

## The end (§8.3), once: nothing more is saved in this scene, you let go of
## the controls, the screen whites out and goes black with `text`, and then
## the game goes back to the last save, as a launch would. Never F9's
## new_game: the save is not set aside.
func lose(text: String) -> void:
	if _lost:
		return
	_lost = true
	save_enabled = false
	_avatar.set_control_enabled(false)
	# Frozen as you were, so a blackout under the screen never wakes you.
	_avatar.process_mode = Node.PROCESS_MODE_DISABLED
	set_process_unhandled_key_input(false)
	lost_screen.play(text)
	lost.emit(text)

## The screen over everything, and the way back to the save.
func _wire_lost() -> void:
	var layer := CanvasLayer.new()
	layer.name = "Lost"
	layer.layer = 128
	add_child(layer)
	lost_screen = LostScreen.new()
	lost_screen.name = "LostScreen"
	layer.add_child(lost_screen)
	lost_screen.finished.connect(func() -> void: reload.call())
	if not reload.is_valid():
		reload = _back_to_last_save

## Only as the game's own scene: under a test or a probe the current scene is
## theirs, and reloading it would start them over.
func _back_to_last_save() -> void:
	if get_tree().current_scene != self:
		push_warning("FlightTest: lost, but not the current scene; no reload")
		return
	get_tree().set_meta(BACK_TO_SAVE, true)
	get_tree().reload_current_scene()

## The core goes up, and the ship breaks into chunks (§8.2 steps 1 and 2).
func _blow_up(ship: Ship) -> void:
	CoreBlast.go(fleet.outside, CoreBlast.core_of(ship), CoreBlast.scale_of(ship), ship)
	ShipBreakup.go(ship, fleet.outside)

## Everyone aboard dies, and the items aboard are lost (§8.2 step 3).
func _kill_aboard(ship: Ship) -> void:
	var director := ship.npc_director
	for npc: Npc in director.live_npcs():
		npc_ledger.mark_dead(npc.record.id)
	for source in director.sources:
		for entry: Array in source.records(director):
			npc_ledger.mark_dead((entry[0] as NpcRecord).id)
	# A spawned ship's go with it; the starter is held, so its own are freed.
	for node in ship.items.get_children():
		var item := node as Item
		if item != null and item.state != Item.State.HELD:
			item.queue_free()

func _on_ship_left(ship: Ship) -> void:
	dev_creatures.erase(ship.npc_director)
	npc_debug.directors.erase(ship.npc_director)

## On a spacewalk, your suit belongs to the nearest ship or base (many ships
## spec §4.3; habitat modules spec §5.5).
func _make_suit_tie() -> void:
	suit_tie = SuitTie.new()
	suit_tie.name = "SuitTie"
	suit_tie.fleet = fleet
	suit_tie.bases = bases
	suit_tie.avatar = _avatar
	suit_tie.current = func() -> GridHome: return home
	suit_tie.tied.connect(_tie_suit)
	add_child(suit_tie)

## Your suit is `to`'s now: speed relative to its hull, home its nearest
## airlock, and you are its.
func _tie_suit(to: GridHome) -> void:
	_avatar.hull = to.exterior
	var lock := _nearest_airlock(to, _avatar.global_position)
	if lock != null:
		_avatar.beacon_source = lock.beacon
		_avatar.home_source = lock.home
	if to is Ship:
		board(to)
	else:
		board_base(to as Base)

## `to`'s airlock with a hatch on the hull nearest `p`, or null.
static func _nearest_airlock(to: GridHome, p: Vector3) -> Airlock:
	var best: Airlock = null
	for lock: Airlock in to.airlocks.values():
		if not is_instance_valid(lock.alcove):
			continue
		if best == null or lock.beacon().distance_to(p) < best.beacon().distance_to(p):
			best = lock
	return best

## In through any ship's airlock: you are aboard it.
func _on_airlock_crossed(_who: Avatar, outward: bool, ship: Ship) -> void:
	if not outward:
		board(ship)

## Hands you to `ship` (many ships spec §4.1): its hull drawn as your own and
## its interior shown, the other's not; the views, the HUD's markers, the warp
## panel, your hands and the origin's focus all follow it, and only its
## sensors scan. Boarding the ship you are aboard does nothing unless `force`,
## or unless you are in a base: your ship stays `aboard` there, and coming
## back to it makes it `home` again (habitat modules spec §5.5).
func board(ship: Ship, force := false) -> void:
	if ship == null or (ship == aboard and ship == home and not force):
		return
	aboard = ship
	home = ship
	# Every other ship lets go, not only the last one aboard: a loaded game
	# sets `aboard` before it first boards, and a ship starts as its own.
	for other in fleet.ships():
		if other != ship and other.own:
			other.set_own(false)
			for m in _cockpit_markers(other):
				_hud.unregister_element(m)
	if bases != null:
		for b in bases.awake():
			b.set_own(false)
	ship.set_own(true)
	for m in _cockpit_markers(ship):
		_hud.register_element(m)
	_director.bind(ship)
	($HudRoot/Screen/ChaseMarker as VelocityMarker).set_camera(ship.chase_camera)
	($HudRoot/Screen/HeadingChaseMarker as HeadingMarker).set_camera(ship.chase_camera)
	_rebind_markers(ship)
	if warp_panel != null:
		warp_panel.drive = ship.warp
	_avatar.set_aboard_root(ship.items)
	if exterior_npcs != null:
		exterior_npcs.cameras = [ship.chase_camera, ship.canopy_camera, _avatar.camera]
	for s in fleet.ships():
		s.sensors.process_mode = Node.PROCESS_MODE_INHERIT if s == ship else Node.PROCESS_MODE_DISABLED
	_universe.set_focus(_avatar if _avatar.is_outside() else ship.exterior)
	aboard_changed.emit(ship)
	home_changed.emit(ship)

## Puts you in `base` (habitat modules spec §5.5): its interior shown and its
## hull your own, no ship's; what you put down stays in it; the origin follows
## it, or you outside; and your ship may sleep. Your ship stays `aboard`: its
## helm, warp and sensors are still the ones you use.
func board_base(base: Base, force := false) -> void:
	if base == null or (base == home and not force):
		return
	home = base
	for s in fleet.ships():
		if s.own:
			s.set_own(false)
	for b in bases.awake():
		b.set_own(b == base)
	_avatar.set_aboard_root(base.items)
	_avatar.external_accel = Vector3.ZERO
	_universe.set_focus(_avatar if _avatar.is_outside() else base.exterior)
	home_changed.emit(base)

## The cockpit's own markers, in `ship`'s canopy view: the HUD feeds them while
## it is the ship you are aboard.
static func _cockpit_markers(ship: Ship) -> Array[HudElement]:
	var out: Array[HudElement] = []
	for marker_name in ["CockpitMarker", "HeadingCockpitMarker"]:
		var m := ship.canopy_overlay.get_node_or_null(marker_name) as HudElement
		if m != null:
			out.append(m)
	return out

## The contact, course and body markers onto `ship` (bridge computer spec §8):
## the cockpit's into its canopy view, the chase view's through its chase
## camera, all reading its sensors.
func _rebind_markers(ship: Ship) -> void:
	for group: Array in [contact_markers, course_markers, body_markers, target_brackets]:
		for m: WorldMarker in group:
			if String(m.name).ends_with("Cockpit"):
				if m.get_parent() != ship.canopy_overlay:
					m.reparent(ship.canopy_overlay, false)
				m.set_camera(ship.canopy_camera)
			elif String(m.name).ends_with("Chase"):
				m.set_camera(ship.chase_camera)
	for m in contact_markers:
		(m as ContactMarker).sensors = ship.sensors
	for m in course_markers:
		(m as CourseMarker).bind(ship.sensors)
		(m as CourseMarker).warp = ship.warp
	for m in body_markers:
		(m as BodyMarker).sensors = ship.sensors
	for m in target_brackets:
		m.fire_control = ship.fire_control

## F8, debug (many ships spec §4.3): seats you at the helm of the nearest other
## awake ship. False, with a toast saying why, when it can't. Measured from
## the ship you are in: in a base yours may be asleep far off, so it refuses.
func board_nearest() -> bool:
	var why := _board_refusal()
	var target: Ship = null
	if why == "":
		target = fleet.nearest(aboard.exterior.global_position, aboard)
		why = "NO OTHER SHIP NEAR" if target == null else _board_refusal(target)
	if why != "":
		if warp_panel != null:
			warp_panel.toast(why)
		return false
	board_at_helm(target)
	return true

## Why F8 must wait, or "": outside (on a spacewalk or on a world), in a base,
## at a computer, mid-sit, during a warp, or while an airlock of the ship you
## are aboard cycles; or why it may not board `target`: a hostile (hostile
## ships spec §4.3; boarding a live enemy is the disable project's).
func _board_refusal(target: Ship = null) -> String:
	if target != null and target.side == Sides.HOSTILE:
		return "HOSTILE SHIP"
	if _avatar.is_outside():
		return "NOT ON A SPACEWALK" if _avatar.mode == Avatar.Mode.SUIT else "NOT ON FOOT"
	if home != aboard:
		return "IN A BASE"
	if _director.is_at_station:
		return "AT THE COMPUTER"
	if _director.is_moving():
		return "SITTING DOWN"
	for ship in fleet.ships():
		if ship.warp.is_spinning():
			return "WARP ENGAGED"
	for airlock: Airlock in aboard.airlocks.values():
		if airlock.busy() != "":
			return "AIRLOCK CYCLING"
	return ""

## Seats you at `ship`'s helm at once (many ships spec §4.3): up out of your own
## chair, across to its deck, aboard it, and down into its seat.
func board_at_helm(ship: Ship) -> void:
	_director.stand_now()
	_avatar.move_aboard(ship.interior, ship.interior.global_transform * _deck_spot(ship))
	board(ship)
	_director.sit_now(ship.seat)

## The interior camera is also the seated camera -- CameraDirector moves it
## between head and seat -- so one assignment covers walking and flying.
func _set_interior_mood() -> void:
	var cam: Camera3D = $Ship/Interior/Avatar/Head/Camera3D
	cam.environment = INTERIOR_ENVIRONMENT

## The world environment is the outside's (the chase view and the canopy
## feed): dark until a light reaches it, and lights bloom. Its sky is
## SpaceSky's, the sky beyond in it, whose light reaches the shade (space sky
## spec §5.2); AirMood takes both from here.
func _set_outside_mood() -> void:
	var env: Environment = $WorldEnvironment.environment
	env.sky.sky_material = SpaceSky.material()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 1.0
	env.ambient_light_color = SpacePalette.AMBIENT
	env.ambient_light_energy = OUTSIDE_AMBIENT_ENERGY
	env.glow_enabled = true
	env.glow_intensity = OUTSIDE_GLOW_INTENSITY
	env.glow_bloom = OUTSIDE_GLOW_BLOOM
	env.glow_blend_mode = OUTSIDE_GLOW_BLEND

## Shows what the avatar is looking at. Interactor has emitted this since it
## was written, with nothing listening: the seat was an invisible collider
## that answered an unadvertised keypress, which is no way to find a chair.
## While you hold something a drop would stow, the stow prompt wins.
func _wire_prompt() -> void:
	_prompt.text = ""
	_interactor.prompt_changed.connect(
		func(text: String) -> void:
			_interact_prompt = text
			_show_prompt()
	)
	_avatar.grasp.prompt_changed.connect(
		func(text: String) -> void:
			_grasp_prompt = text
			_show_prompt()
	)
	# The prompt belongs to the avatar, not the pilot. Sitting down hands the
	# view to the seat, so anything the raycast still reports is stale -- in any
	# seat, not only the helm (ship bridge spec §3.2): every sit changes the view.
	_director.view_changed.connect(
		func(_view: CameraDirector.View, _moving: bool) -> void:
			if _director.is_seated:
				_interact_prompt = ""
				_grasp_prompt = ""
				_show_prompt()
	)

func _show_prompt() -> void:
	_prompt.text = _grasp_prompt if _grasp_prompt != "" else _interact_prompt

## The computer mode (docs/superpowers/specs/2026-09-30-computer-mode-design.md):
## the mouse and keys at a station, and the on-foot prompt cleared while you
## are there. Wired here so src/ship/computer never learns about the scene.
func _wire_computer_mode() -> void:
	computer_input = ComputerModeInput.new()
	computer_input.name = "ComputerModeInput"
	computer_input.director = _director
	add_child(computer_input)
	computer_overlay = ComputerOverlay.new()
	computer_overlay.name = "ComputerOverlay"
	add_child(computer_overlay)
	_director.station_changed.connect(_on_station_changed)

func _on_station_changed(station: ComputerStation) -> void:
	_interact_prompt = ""
	_grasp_prompt = ""
	_show_prompt()
	computer_overlay.show_for(station)

## Health and damage (docs/superpowers/specs/
## 2026-09-29-health-and-damage-design.md §7): the view's red edge and the
## blackout; the helm keeping you from harm; waking aboard at the ship's
## cost; what you drop outside adrift as a stray; and a hole under you
## putting you outside. Wired here so src/avatar never learns about Ship.
func _wire_hurt() -> void:
	var edge := HurtEdge.new()
	edge.name = "HurtEdge"
	$Prompt.add_child(edge)
	$Prompt.move_child(edge, 0)
	edge.bind(_avatar)
	_avatar.seated_source = func() -> bool: return _director.is_seated
	_avatar.rescue = _rescue
	_avatar.rescue_cost = func(n: int) -> int:
		if not _can_wake() or home.quantum.store == null:
			return 0
		return home.quantum.store.drain(n, &"rescue")
	# Also every grasp.let_go, which the avatar passes on as let_fall(item,
	# true): EVA cargo let go on a spacewalk, and anything dropped or thrown on
	# foot on a world (desert world spec §5.5) -- already in space, so a stray.
	_avatar.let_fall.connect(func(item: Item, outside: bool) -> void:
		if outside and strays != null:
			strays.adopt(item))

## Puts a blacked-out `avatar` in where it fits first (§7.2): the ship you are
## aboard, or the base you are in (habitat modules spec §11.3). With nowhere
## to wake -- your ship gone, or the starter held destroyed -- it is the end
## (hostile ships spec §8.3).
func _rescue(avatar: Avatar) -> void:
	if not _can_wake():
		lose("SUIT LOST")
		return
	for pose in home.wake_spots():
		if not avatar.can_stand_at(pose) and avatar.mode == Avatar.Mode.PLATING:
			continue
		if avatar.is_outside():
			avatar.enter_plating(home.interior, pose, 0.0, Vector3.ZERO, Quaternion.IDENTITY)
		else:
			avatar.place(pose)
		return

## Whether there is somewhere for you to wake: a ship or base, not freed, and
## not a ship destroyed.
func _can_wake() -> bool:
	if not is_instance_valid(home):
		return false
	var ship := home as Ship
	return ship == null or not (ship.is_destroyed() or fleet.is_destroyed(ship))

## A hit on `ship` knocks the view you see through if you are in its cabin
## (hostile ships spec §6.1), walking or seated; the gun camera takes its own.
func _on_felt_hit(strength: float, from: Vector3, ship: Ship) -> void:
	if _avatar.get_parent() == ship.interior:
		_avatar.knock(strength, from)

## A hole where you stand puts you outside, moving as you were (health and
## damage spec §7.4): only a hole in the ship you stand in. On a ship landed on
## a world that is on your feet on the world (desert world spec §5.5), as its
## airlock would put you; anywhere else -- flying low over a world included --
## a spacewalk, so you can fly back in: on foot you would fall to the ground
## with your ship hovering on above you and no ramp down (final review I2).
func _on_blocks_lost(_coords: Array[Vector3i], ship: Ship) -> void:
	if _avatar.mode != Avatar.Mode.PLATING or _avatar.get_parent() != ship.interior:
		return
	var local := ship.interior.to_local(_avatar.global_position + _avatar.global_basis.y * 0.1)
	var cell := ShipCells.interior_cell_at(local)
	if ship.grid.has_block(cell):
		return
	var world := Threshold.to_world(ship.interior.global_transform, ship.exterior.global_transform,
		_avatar.global_transform, InteriorBuilder.storey_offset(cell.y))
	var v := Threshold.carry_velocity_out(ship.exterior.linear_velocity, ship.exterior.global_basis,
		_avatar.velocity)
	if ship.on_world() and ship.landing.is_landed():
		_avatar.enter_field(ship.outside, world, v, ship.exterior)
	else:
		_avatar.enter_suit(ship.outside, world, v, ship.exterior)
	for airlock: Airlock in ship.airlocks.values():
		_avatar.beacon_source = airlock.beacon
		_avatar.home_source = airlock.home
		break

## Hands and items (docs/superpowers/specs/2026-09-23-hands-and-items-design.md
## §7, §8, §10): what you let go of lands aboard this ship, and the reticle
## follows the view. Wired here so src/avatar and src/ui never learn about
## CameraDirector or Ship. A stray taken into your hands -- on foot on a world
## (desert world spec §5.5) -- is a stray no more: it rides your hands, which
## the origin already moves.
func _wire_hands() -> void:
	_avatar.set_aboard_root(aboard.items)
	_avatar.grasp.taken.connect(func(item: Item, _from: Transform3D) -> void:
		if places != null:
			places.take(item)
		if edelweiss != null:
			edelweiss.take(item)
		if strays != null:
			strays.let_go(item))
	_reticle = Reticle.new()
	_reticle.name = "Reticle"
	$Prompt.add_child(_reticle)
	var toast := QuantumToast.new()
	toast.name = "QuantumToast"
	$Prompt.add_child(toast)
	_avatar.toast.connect(toast.say)
	_director.view_changed.connect(_on_view_changed)
	_on_view_changed(_director.view, false)

## The help card shows the keys of where you are: at the helm, on foot, or in
## the suit. A seat that does not fly (a bridge station, the captain's chair)
## takes none of the pilot's keys, so it shows the on-foot card.
func _refresh_controls_card() -> void:
	var card: ControlsCard = $HudRoot/Screen/ControlsCard
	card.show_card(ControlsCard.card_for(_director.piloting(), _avatar.mode))

func _on_view_changed(view: CameraDirector.View, moving: bool) -> void:
	_refresh_controls_card()
	var first_person := view == CameraDirector.View.FOOT_FIRST
	_avatar.grasp.first_person = first_person
	_avatar.hands.shown = first_person and not moving
	_reticle.visible = first_person and not moving

## The floating origin (asteroids spec §4) follows whoever is outside: the
## hull, or you when you are out there. Wired here so neither Ship nor Avatar
## needs to know about Universe. F3 shows where you are in the universe.
##
## A resumed game puts the origin where you were, then the hull and you back
## where the save had you, before the rocks load (saving spec §6.1). A save
## from another asteroid generator starts the world over at the start, with
## your ship, its store and everything aboard (§8.1).
func _wire_universe(saved: Dictionary) -> void:
	_universe.set_focus(aboard.exterior)
	var world: Dictionary = saved.get("world", {})
	if world.has("seed"):
		_stream.seed = int(world["seed"])
	# The seed makes a star system, and its rocks lie in its belts and rings
	# (the system skeleton spec §4, §6). The flight starts at its entry, by the
	# first belt's first group: the universe's origin goes there, and the
	# rocks around it load before the first frame.
	system = SystemRecipe.from_seed(_stream.seed)
	bases.system = system.seed
	_stream.shapes = system.asteroid_shapes()
	var start := system.entry()
	var same_world := resumed and _same_generator(saved, "asteroids") and _same_generator(saved, "system")
	if resumed and not same_world:
		var lost: Array = saved.get("bases", {}).get("sites", [])
		push_warning("FlightTest: the save's asteroids are another version; back to the start%s"
			% ("; its bases are dropped" if not lost.is_empty() else ""))
	if same_world:
		# The bases first, before anything wakes; a world started over drops
		# them, as it drops strays: their rocks are gone (habitat modules spec
		# §11).
		bases.from_dict(saved.get("bases", {}))
		_restore_places(saved)
	else:
		_universe.origin = start
		if resumed:
			_restore_fleet(saved, false)
			_restore_you(saved.get("avatar", {}), false)
	_stream.start(_universe, start)
	_wire_star_system()
	# Only the dev reset asks for it (START_AT_WADOO); a launch keeps the entry.
	var at_oasis := bool(get_tree().get_meta(START_AT_WADOO, false))
	get_tree().remove_meta(START_AT_WADOO)
	if at_oasis and not resumed:
		_start_by_wadoo()
	if same_world:
		places.from_dict(saved.get("places", {}))
	_wire_salvage(saved if same_world else {}, _same_generator(saved, "salvage"))
	_wire_strays(saved.get("strays", {}) if same_world else {})
	# Godot's cameras stop drawing at 4 km; a world's horizon is about 120 km off
	# and every proxy sits at 350 km (the world scale spec §5.2). Each ship's
	# cameras get the same in _wire_ship.
	_avatar.camera.far = BodyProxy.VIEW_FAR
	# The sun's shadows stopped at 100 m, so nothing on a big rock cast one.
	$DirectionalLight3D.directional_shadow_max_distance = AsteroidStream.SHADOW_REACH
	# Outside, your hands and what they hold are on their own layer, which the
	# head lamp leaves out (Avatar.HANDS_LAYER): the sun lights it, or they are
	# black against a sunlit world (final review I1). Set here, not in the .tscn.
	# The far bodies sit on their own layer (BodyProxy.FAR_VISUAL_LAYER), which
	# the sun lights and WADIS-shine leaves out.
	$DirectionalLight3D.light_cull_mask |= Avatar.HANDS_LAYER | BodyProxy.FAR_VISUAL_LAYER
	planet_shine.tick()
	_avatar.mode_changed.connect(
		func(_mode: Avatar.Mode) -> void:
			_universe.set_focus(_avatar if _avatar.is_outside() else home.exterior)
	)
	_universe_readout = Label.new()
	_universe_readout.name = "UniverseReadout"
	_universe_readout.position = Vector2(16, 16)
	_universe_readout.visible = false
	$Prompt.add_child(_universe_readout)

## The star, planets and moons (the system skeleton spec §7), placed for the
## focus before the first frame, and the sun aimed from the star.
func _wire_star_system() -> void:
	star_system = StarSystem.new()
	star_system.name = "StarSystem"
	add_child(star_system)
	star_system.setup(system, _universe, $DirectionalLight3D)
	world_gravity = WorldGravity.new()
	world_gravity.setup(system, _universe, star_system.whereabouts)
	# You feel it only on foot on a world (desert world spec §5.5). A game
	# loaded there has stepped you out already (_restore_places, before this):
	# the first tick finds it set.
	_avatar.gravity = world_gravity
	_wire_places()
	_wire_air()

## The system's named places (the oasis), made real near you: the field under
## Outside at the identity, which steps itself each physics tick.
func _wire_places() -> void:
	places = PlaceField.new()
	places.name = "PlaceField"
	places.kerzental = kerzental_state
	$Outside.add_child(places)
	places.setup(_universe, system, star_system.whereabouts, _starter.item_catalog)
	edelweiss = EdelweissField.new()
	edelweiss.name = "Edelweiss"
	$Outside.add_child(edelweiss)
	edelweiss.setup(places, _avatar)
	edelweiss.from_dict(_edelweiss_saved)
	# The sea under your feet (a plain Node: nothing for the floating origin).
	var sea := SeaWater.new()
	sea.name = "SeaWater"
	$Outside.add_child(sea)
	sea.setup(_avatar, world_gravity)

## The sky, haze and light follow the air (desert-world spec §6.2-§6.3), and
## the star's halo with them.
## Hands a bed what the world says about it (Bed): the clock, the world it is on (the well the focus is in), a
## hostile within Sleeper.HOSTILE_RANGE (a biting NPC of the open ground or of any ship), and Kerzental under
## attack (only for a bed inside the village's place: a ship parked there is not the village).
func _wire_bed(bed: Bed) -> void:
	bed.clock = world_clock
	bed.world_id_of = func() -> StringName:
		var well := star_system.whereabouts.well() if star_system != null and star_system.whereabouts != null else null
		return well.id if well != null else &""
	bed.hostile_near = func() -> bool:
		var npcs: Array = exterior_npcs.live_npcs() if exterior_npcs != null else []
		for ship in fleet.ships():
			if ship.npc_director != null:
				npcs.append_array(ship.npc_director.live_npcs())
		return Bed.hostile_within(npcs, bed.global_position, Sleeper.HOSTILE_RANGE)
	bed.lay_down.connect(func() -> void:
		var village := places.loaded(&"kerzental") if places != null else null
		_sleeping_in_village = village != null and village.is_ancestor_of(bed))
	bed.under_attack = func() -> bool:
		var village := places.loaded(&"kerzental") if places != null else null
		return kerzental_state.attack and village != null and village.is_ancestor_of(bed)

## The siege comes of a sleep in Kerzental's inn after the bell is returned, and at night (KrampusSiege): its
## provider is asked when a sleep begins, and `Avatar.woke_from_sleep` says when it has come.
func _wire_siege() -> void:
	var village: PlaceDesign = null
	for p in system.places():
		if p.id == &"kerzental":
			village = p
	if village == null:
		return
	var body := system.body(village.body_id)
	if body == null or body.recipe == null or body.recipe.day_seconds <= 0.0:
		return
	var day := body.recipe.day_seconds
	krampus_siege = KrampusSiege.new(body.id, kerzental_state, krampus_state,
		KrampusSiege.sun_at(system, body, village.dir(), day), func() -> float: return day,
		func() -> bool: return _sleeping_in_village)
	krampus_siege.register()

## What woke you from a sleep: the siege, if that is what came.
func _on_woke_from_sleep(event: Dictionary) -> void:
	if event.get("what", &"") == &"siege" and kerzental_state.begin_siege():
		krampus_state.begin(KrampusSiege.OUTSIDE.duplicate())

func _exit_tree() -> void:
	if krampus_siege != null:
		SleepEvents.unregister(krampus_siege.provide)

func _wire_air() -> void:
	# The world clock first: it tells SunClock where each sun stands before AirMood looks.
	world_clock = WorldClock.from_dict(_saved_clock, system)
	add_child(world_clock)
	_wire_siege()
	# Every bed, built whenever and wherever (a ship's bunk, the Gasthof's room), is wired as it joins the tree.
	get_tree().node_added.connect(func(n: Node) -> void:
		if n is Bed:
			_wire_bed(n))
	for n in get_tree().get_nodes_in_group("interactable"):
		if n is Bed:
			_wire_bed(n)
	air_mood = AirMood.new()
	air_mood.name = "AirMood"
	add_child(air_mood)
	air_mood.setup($WorldEnvironment.environment, $DirectionalLight3D, star_system.whereabouts, system,
		star_system.halo)
	# A moon's night side lit by its planet, on AirMood's beat; a sibling of
	# the sun, which never moves (CLAUDE.md, the floating origin).
	planet_shine = PlanetShine.new()
	add_child(planet_shine)
	planet_shine.setup(star_system.whereabouts, system, $DirectionalLight3D)
	wind_sound = WindSound.new()
	wind_sound.name = "WindSound"
	add_child(wind_sound)

## Salvage (quantum energy spec §10.2, §14): the field under Outside, at the
## identity, with the same world seed as the rocks; and the near cloud out of
## the starter's airlock, behind its stern, fixed in the universe now.
## A resumed game takes its clouds and ledger from the save instead; a save
## from another salvage generator keeps its clouds but not its ledger, whose
## indices would name other items (saving spec §8.1).
func _wire_salvage(saved: Dictionary, same_salvage: bool) -> void:
	salvage = SalvageField.new()
	salvage.name = "SalvageField"
	$Outside.add_child(salvage)
	salvage.setup(_universe, _starter.item_catalog, _stream.seed)
	var part: Dictionary = saved.get("salvage", {})
	if part.get("centres", {}).is_empty():
		salvage.add_near_cloud(_stern())
		return
	if not same_salvage:
		push_warning("FlightTest: the save's salvage is another version; what was taken is forgotten")
	salvage.from_dict(part, same_salvage)

func _wire_strays(saved: Dictionary) -> void:
	strays = StrayField.new()
	strays.name = "StrayField"
	$Outside.add_child(strays)
	strays.setup(_universe, _starter.item_catalog)
	strays.gravity = world_gravity
	if not saved.is_empty():
		strays.from_dict(saved)

## A frame on the hull at the middle of the airlock's outer hatch, +z pointing
## out of it along the airlock's line: aft, on the starter.
func _stern() -> Transform3D:
	for airlock: Airlock in _starter.airlocks.values():
		if not is_instance_valid(airlock.alcove):
			continue
		var hatch := airlock.alcove.outer_hatch.global_transform
		var out := -hatch.basis.z.normalized()
		return Transform3D(Basis.looking_at(-out, hatch.basis.y), airlock.beacon())
	return _starter.exterior.global_transform

## NPCs (docs/superpowers/specs/2026-09-26-npc-foundation-design.md): the
## overlay (F4) watches every director.
func _wire_npcs() -> void:
	# Outside: skitters on the big rocks near you, live within 350 m of the hull
	# or of you on a spacewalk. The bus and the holder never move; each live
	# skitter is shifted by the floating origin itself.
	npc_bus = StimulusBus.new()
	npc_bus.name = "StimulusBus"
	add_child(npc_bus)
	npc_bus.setup(self, _universe)
	var holder := Node3D.new()
	holder.name = "Npcs"
	add_child(holder)
	exterior_npcs = NpcDirector.new()
	exterior_npcs.name = "NpcDirector"
	exterior_npcs.rule = NpcDirector.Rule.BY_DISTANCE
	# The rocks' creatures near you, or Wadoo's twenty-five and a few more.
	exterior_npcs.max_live = 48
	exterior_npcs.holder = holder
	exterior_npcs.catalog = _starter.npc_director.catalog
	exterior_npcs.bus = npc_bus
	exterior_npcs.cameras = [aboard.chase_camera, aboard.canopy_camera, _avatar.camera]
	var life := RockLifeSource.new(_stream, exterior_npcs.catalog)
	life.quiet = bases.quiet
	life.base_place = bases.place_of
	life.base_sip = bases.sip
	life.drop = _drop
	# The salvage field is made after the NPCs (_wire_salvage), and again when a
	# save is loaded: asked at the time, it is looked up then.
	life.place_salvage = func(cloud_id: StringName, centre: Vector3, entries: Array[Dictionary]) -> void:
		if salvage != null:
			salvage.add_placed_cloud(cloud_id, centre, entries)
	life.count_near = func(kind: StringName, at: Vector3, radius: float) -> int:
		return strays.count_of(kind, at, radius) if strays != null else 0
	rock_life = life
	DevCreatures.restart()
	var dev := DevCreatures.new()
	dev_creatures[exterior_npcs] = dev
	# Wadoo's people, while the oasis is loaded and you are near it.
	wadoo = WadooSource.new(places)
	wadoo.avatar = _avatar
	wadoo.state = wadoo_state
	wadoo.on_talk = _talk_with
	wadoo.you = _you_to_wadoo
	wadoo.on_give = _give_held
	# Kerzental's people, once the village is restored and you are near it.
	kerzental_folk = KerzentalSource.new(places)
	kerzental_folk.avatar = _avatar
	kerzental_folk.state = kerzental_state
	kerzental_folk.you = _you_to_wadoo
	kerzental_folk.on_give = _give_held
	kerzental_folk.run = krampus_state
	kerzental_folk.threats = func() -> Array:
		var out := []
		if krampus_siege_source != null:
			for n in krampus_siege_source.live():
				out.append(n.global_position)
		return out
	kerzental_folk.on_talk = func(npc: Npc, person: Dictionary, said: Dictionary) -> void: _talk_with(npc, person, said, true)
	# killing one of them, or losing a key one, costs what dying does: you black out and wake
	kerzental_folk.reset = func() -> void:
		# a lost siege starts over: the village goes back to the bell returned, so you may sleep and try again
		if krampus_state.active():
			kerzental_state.reset_siege()
			krampus_state.reset()
		_avatar.take_damage(_avatar.health.max * 2.0)
	_avatar.woke_from_sleep.connect(_on_woke_from_sleep)
	# Kindl's deer: herds in every forest near you; a dead one leaves its venison.
	deer_herds = KindlDeerSource.new(places)
	deer_herds.drop = _drop
	# the Krampus: packs in every forest away from the village; a dead stalker leaves its belt bell
	krampus_packs = KrampusSource.new(places)
	krampus_packs.drop = _drop
	krampus_siege_source = KrampusSiegeSource.new(places, kerzental_state, krampus_state)
	krampus_siege_source.drop = _drop
	krampus_siege_source.town = func() -> KerzentalSite: return kerzental_folk.site
	exterior_npcs.sources = [life, dev, wadoo, kerzental_folk, deer_herds, krampus_packs, krampus_siege_source]
	star_system.sand.sheltered = _indoors
	star_system.snow.sheltered = _indoors
	dialog = DialogPanel.new()
	dialog.name = "Dialog"
	add_child(dialog)
	dialog.finished.connect(_talk_done)
	# the queen's hall's door opens once they think well of you (Wadoo spec §8);
	# the pump works once fitted, the lilies lie where they were laid, and what
	# the Wadees make is made again when none is about (§7)
	places.place_built.connect(func(id: StringName, _node: Node3D) -> void:
		if id == WadooSource.PLACE:
			_lily_wait = LILY_REGROW
		_sync_hall(true))
	wadoo_state.changed.connect(_sync_hall)
	var restock := Timer.new()
	restock.name = "WadooRestock"
	restock.wait_time = RESTOCK_EVERY
	restock.autostart = true
	restock.timeout.connect(func() -> void: _restock(RESTOCK_EVERY))
	add_child(restock)
	exterior_npcs.ledger = npc_ledger
	add_child(exterior_npcs)
	npc_debug = NpcDebug.new()
	npc_debug.name = "NpcDebug"
	add_child(npc_debug)
	npc_debug.directors.append(exterior_npcs)

## Whether you stand inside a Wadee room (Wadoo spec §10): no sand blows there.
func _indoors() -> bool:
	var site: WadooSite = wadoo.site if wadoo != null else null
	if site == null or not site.alive() or not _avatar.is_outside():
		return false
	return site.room_at(WadooSite.flat(site.frame().affine_inverse() * _avatar.global_position)) != ""

## You speak to a Wadee (Wadoo spec §6): you stand still, the panel shows what
## they say, and they face you until it shuts (WadooSite.talk, through
## WadooSource.on_talk).
func _talk_with(npc: Npc, person: Dictionary, said: Dictionary, kerzental := false) -> void:
	if dialog == null or dialog.is_open():
		return
	_talking = {"npc": npc, "said": said, "kerzental": kerzental}
	_avatar.set_control_enabled(false)
	_avatar.set_at_station(true)
	dialog.open(str(person.get("title", person.get("name", ""))), said.get("pages", []), said.get("choice", {}))

## The panel shut: what was said, and the answer picked, take effect.
func _talk_done(answer: int) -> void:
	var said: Dictionary = _talking.get("said", {})
	var kerzental: bool = _talking.get("kerzental", false)
	_talking = {}
	var effect := func(then: String) -> void:
		if kerzental:
			if not kerzental_state.apply(then) and then == "heal" and _avatar.health != null:
				_avatar.health.heal(_avatar.health.max)
		else:
			_wadoo_effect(then)
	effect.call(str(said.get("then", "")))
	var answers: Array = (said.get("choice", {}) as Dictionary).get("answers", [])
	if answer >= 0 and answer < answers.size():
		effect.call(str((answers[answer] as Dictionary).get("then", "")))
	if kerzental:
		if kerzental_folk != null and kerzental_folk.site != null:
			kerzental_folk.site.end_talk()
	elif wadoo != null and wadoo.site != null:
		wadoo.site.end_talk()
	_avatar.set_at_station(false)
	if _avatar.downed == null:
		_avatar.set_control_enabled(true)

## The town's pieces as WadooState has them: the queen's hall's door open or
## shut (WadooState.door_open), the sun pump working once fitted, the lilies
## laid at the memorial (Wadoo spec §7, §8): at once when the oasis is built
## (the garden already green), swung and grown otherwise. Then what the Wadees
## make is made again if none is about (_restock).
func _sync_hall(at_once := false) -> void:
	var node := places.loaded(WadooSource.PLACE) if places != null else null
	if node == null:
		return
	var door := node.find_child(WadooDoor.NAME, false, false) as WadooDoor
	if door != null:
		door.set_open(wadoo_state.door_open(), at_once)
	var pump := node.find_child(SunPump.NAME, false, false) as SunPump
	if pump != null:
		if not pump.fitted.is_connected(_on_pump_fitted):
			pump.fitted.connect(_on_pump_fitted)
		if pump.working != wadoo_state.did(&"pump"):
			pump.set_working(wadoo_state.did(&"pump"), at_once)
	var lilies := node.find_child(MemorialLilies.NAME, false, false) as MemorialLilies
	if lilies != null:
		if not lilies.laid.is_connected(_on_lily_laid):
			lilies.laid.connect(_on_lily_laid)
		lilies.set_count(int(wadoo_state.tasks.get(&"lilies", 0)))
	_restock(0.0)

## A line's `then`: the village's own (WadooState.apply), or the scene's:
## "heal", Wenna sees to your wounds (Wadoo spec §7).
func _wadoo_effect(then: String) -> void:
	if then == "":
		return
	if wadoo_state.apply(then):
		if then == "hunt_accepted":
			_give_rod()
		return
	match then:
		"heal":
			if _avatar.health != null:
				_avatar.health.heal(_avatar.health.max)
		_:
			push_warning("Wadoo: no such effect %s" % then)

## The queen gives you her sun-rod (Wadoo spec §8), once: with the water-stone
## charm if you did all three things. Into your hands if they are empty, else at
## your feet.
func _give_rod() -> void:
	var site: WadooSite = wadoo.site if wadoo != null else null
	if site == null or not wadoo_state.give_rod():
		return
	var kind := SunRod.CHARMED_ID if wadoo_state.tasks_done() == WadooState.TASKS.size() else &"sun_rod"
	var at := WadooSite.flat(site.frame().affine_inverse() * _avatar.global_position)
	var ahead := WadooSite.flat(site.frame().basis.inverse() * -_avatar.global_basis.z).normalized()
	var item := places.lay_at(WadooSource.PLACE, "sun_rod_gift", kind, site.ground(at + ahead * 0.6),
		rad_to_deg(atan2(ahead.x, ahead.y)))
	if item != null and _avatar.grasp.item == null:
		_avatar.take_item(item)

## What Wadoo sees of you (WadooSite.you): what you hold, whether you are hurt,
## and for a fight (§9) whether you are on your feet on the ground, down, holding
## a gun, where your eye is and looks, and how you move.
func _you_to_wadoo() -> Dictionary:
	var held := _avatar.grasp.item if _avatar.grasp != null else null
	return {"holding": String(Grasp.kind_in(_avatar)),
		"hurt": _avatar.health != null and _avatar.health.current < _avatar.health.max,
		"on_foot": _avatar.mode == Avatar.Mode.FIELD, "down": _avatar.downed != null,
		"armed": held != null and held.use_node != null and held.use_node.recoil() > 0.0,
		"eye": _avatar.camera.global_transform, "velocity": _avatar.velocity}

## Takes the item of `kind` out of your hands and uses it up (a gift given, a
## cell fitted, a lily laid): true if you held one.
func _give_held(kind: StringName) -> bool:
	if Grasp.kind_in(_avatar) != kind:
		return false
	Item.consume(_avatar.grasp.item, true)
	return true

## You fit the sun cell you hold into Halla's pump (Wadoo spec §7).
func _on_pump_fitted(_actor: Node) -> void:
	if _give_held(SunPump.CELL):
		wadoo_state.do_task(&"pump")

## You lay the sun-lily you hold at the memorial (Wadoo spec §7).
func _on_lily_laid(_actor: Node) -> void:
	if _give_held(MemorialLilies.LILY):
		wadoo_state.do_task(&"lilies")

## How often what the Wadees make is looked to, s; a sun-lily grows again this
## long after the last was picked; things of theirs this near the town count as
## about (strays: dropped or thrown), m.
const RESTOCK_EVERY := 2.0
const LILY_REGROW := 30.0
const TOWN_REACH := 150.0
## How long no sun-lily has been about, s.
var _lily_wait := 0.0

## What the Wadees make, made again when none is about (Wadoo spec §7), never
## once the village is hostile: Daro's sun cell by the Glassworks door while the
## pump still wants one, once he has made it (WadooState.cell_made); a sun-lily
## at the edge of garden_1 while a memorial stone is bare, LILY_REGROW s after
## none was about. Where: the layout's `makes`.
func _restock(elapsed: float) -> void:
	var node := places.loaded(WadooSource.PLACE) if places != null else null
	if node == null or wadoo_state.hostile:
		return
	if wadoo_state.cell_made and not wadoo_state.did(&"pump") and _out(SunPump.CELL) == 0:
		_make(SunPump.CELL)
	if int(wadoo_state.tasks.get(&"lilies", 0)) >= WadooState.LILIES_MAX or _out(MemorialLilies.LILY) > 0:
		_lily_wait = 0.0
		return
	_lily_wait += elapsed
	if _lily_wait >= LILY_REGROW:
		_make(MemorialLilies.LILY)
		_lily_wait = 0.0

## How many of `kind` are about: in your hands, lying in the town, or strays
## near it.
func _out(kind: StringName) -> int:
	var n := places.lying(WadooSource.PLACE, kind)
	if Grasp.kind_in(_avatar) == kind:
		n += 1
	var node := places.loaded(WadooSource.PLACE)
	if strays != null and node != null:
		n += strays.count_of(kind, node.global_position, TOWN_REACH)
	return n

## Lays a new `kind` where the layout's `makes` says, called `<kind>_<n>` for the
## first n not yet taken.
func _make(kind: StringName) -> void:
	var makes: Dictionary = places.design(WadooSource.PLACE).layout().get("makes", {})
	var spot: Dictionary = makes.get(String(kind), {})
	if spot.is_empty():
		return
	var n := 0
	while places.is_taken(WadooSource.PLACE, "%s_%d" % [kind, n]):
		n += 1
	var at: Array = spot["at"]
	places.lay(WadooSource.PLACE, "%s_%d" % [kind, n], kind, Vector2(float(at[0]), float(at[1])),
		float(spot.get("yaw", 0.0)))

## Drops `count` of the item `kind` as strays round `at`, which is on a surface
## with the normal `up`: each 0.15 m up it, 0.3 m apart on a ring about `at`, at
## rest (rock creatures spec §6.4). A kind the catalogue lacks drops nothing.
func _drop(kind: StringName, at: Vector3, up: Vector3, count: int) -> void:
	if strays == null or _starter.item_catalog.get_def(kind) == null:
		return
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK).normalized()
	# On a ring whose neighbours are 0.3 m apart; a lone item is at the centre.
	var ring := 0.3 / (2.0 * sin(PI / count)) if count > 1 else 0.0
	for i in count:
		var item := Item.new()
		item.setup(_starter.item_catalog.get_def(kind), fmod(i * 0.37, 1.0))
		item.set_space(true)
		strays.add_child(item)
		item.global_position = at + up * 0.15 + side.rotated(up, TAU * i / maxf(count, 1)) * ring
		item.linear_velocity = Vector3.ZERO
		strays.adopt(item)

## The sensors' contacts, and the course the bridge computer sets (NPC
## foundation spec §22), show on the HUD three ways, like the velocity marker:
## through the canopy, in chase view, and on a spacewalk. They read the ship
## you are aboard; each ship's sensors get their sources in _wire_ship.
func _wire_sensors() -> void:
	contact_markers.clear()
	for m in _mount_per_view(func() -> WorldMarker: return ContactMarker.new(), "Contacts"):
		(m as ContactMarker).sensors = aboard.sensors
		contact_markers.append(m)
	course_markers.clear()
	for m in _mount_per_view(func() -> WorldMarker: return CourseMarker.new(), "Course"):
		(m as CourseMarker).bind(aboard.sensors)
		course_markers.append(m)
	_wire_course_chime()

## Mounts a world marker once per view (bridge computer spec §8): in the canopy
## overlay with CanopyCam, on the HUD screen with ChaseCamera, and on the HUD
## screen with no camera of its own, for a spacewalk. `make` returns a fresh
## marker; each is named `prefix` and its view.
func _mount_per_view(make: Callable, prefix: String) -> Array[WorldMarker]:
	var out: Array[WorldMarker] = []
	for mount: Array in [[aboard.canopy_overlay, aboard.canopy_camera, "Cockpit"],
			[$HudRoot/Screen, aboard.chase_camera, "Chase"], [$HudRoot/Screen, null, "Spacewalk"]]:
		var marker: WorldMarker = make.call()
		marker.name = prefix + mount[2]
		marker.set_anchors_preset(Control.PRESET_FULL_RECT)
		(mount[0] as Node).add_child(marker)
		marker.set_camera(mount[1])
		# HudRoot finds its own descendants; the canopy's is in the ship's
		# SubViewport, so it is registered.
		if not _hud.is_ancestor_of(marker):
			_hud.register_element(marker)
		out.append(marker)
	return out

## The chime a course makes when it clears by arriving (_on_course_arrived).
func _wire_course_chime() -> void:
	course_chime = AudioStreamPlayer.new()
	course_chime.name = "CourseChime"
	add_child(course_chime)

## A soft chime when the course of the ship you are aboard clears by arriving
## (bridge computer spec §9): through the suit outside, else the ship.
func _on_course_arrived(_id: StringName, ship: Ship) -> void:
	if ship != aboard:
		return
	var s := Synth.sound(&"course_arrived")
	if s == null:
		return
	course_chime.bus = AudioBuses.SUIT if _avatar.is_outside() else AudioBuses.SHIP
	course_chime.stream = s
	course_chime.play()

## The warp (docs/superpowers/specs/2026-09-28-warp-design.md §5) on the HUD:
## its panel, the toasts at a limit and a bracket per world. Each ship's drive
## is bound in _wire_ship. While one travels the rocks and salvage wait and the
## belts show whole; after, everything near is loaded before the next frame,
## as the hop does.
func _wire_warp() -> void:
	warp_panel = WarpPanel.new()
	warp_panel.name = "WarpPanel"
	warp_panel.drive = aboard.warp
	$HudRoot/Screen/Band/Row.add_child(warp_panel)
	star_system.whereabouts.limit_entered.connect(_on_limit_entered)
	star_system.whereabouts.limit_left.connect(_on_limit_left)
	body_markers.clear()
	for m in _mount_per_view(func() -> WorldMarker: return BodyMarker.new(), "Bodies"):
		(m as BodyMarker).sensors = aboard.sensors
		body_markers.append(m)
	for m in course_markers:
		m.warp = aboard.warp

## The weapons (ship weapons spec §5, §9): the bolt pool outside, the strip on
## the band, a bracket per view on the ship you are aboard; exterior NPCs are
## targets.
func _wire_weapons() -> void:
	bolt_pool = BoltPool.new()
	bolt_pool.name = "BoltPool"
	$Outside.add_child(bolt_pool)
	weapons_strip = WeaponsStrip.new()
	weapons_strip.name = "WeaponsStrip"
	$HudRoot/Screen/Band/Row.add_child(weapons_strip)
	target_brackets.clear()
	for m in _mount_per_view(func() -> WorldMarker: return TargetBrackets.new(), "Targets"):
		(m as TargetBrackets).fire_control = aboard.fire_control
		(m as TargetBrackets).hostiles = _hostiles_in_contact
		target_brackets.append(m)
	exterior_npcs.targets = true

## A toast as you cross a warp limit (the warp spec §7.3).
func _on_limit_entered(place: Whereabouts.Place) -> void:
	warp_panel.toast("ENTERING %s" % place.name)

func _on_limit_left(place: Whereabouts.Place) -> void:
	var clear := star_system.whereabouts.warp_clear()
	warp_panel.toast("LEAVING %s · WARP CLEAR" % place.name if clear else "LEAVING %s" % place.name)

## Why the warp of the ship you are aboard must wait for the crew.
func warp_busy() -> StringName:
	return warp_busy_for(aboard)

## Why `ship`'s warp must wait for the crew: &"crew" while you are outside,
## &"airlock" while one of its airlocks cycles or stands open to space, else
## &"".
func warp_busy_for(ship: Ship) -> StringName:
	if _avatar.is_outside():
		return &"crew"
	for airlock: Airlock in ship.airlocks.values():
		if airlock.busy() != "" or airlock.cycle.open_side() == AirlockCycle.Door.OUTER:
			return &"airlock"
	return &""

## The spawn panel (ship library spec §5): F6 lists the library; a number
## spawns that ship ahead of you, arriving out of warp; Delete removes the
## nearest spawned one.
func _wire_spawn() -> void:
	spawn_panel = SpawnPanel.new()
	spawn_panel.name = "SpawnPanel"
	var lines: Array[String] = []
	for id in library.ids():
		lines.append("%s   %s" % [library.name_of(id), library.description_of(id)])
	spawn_panel.entries = lines
	spawn_panel.spawn_asked.connect(func(i: int) -> void:
		spawn_panel.say(spawn_from_library(library.ids()[i])))
	spawn_panel.hostile_asked.connect(func(i: int) -> void:
		spawn_panel.say(spawn_hostile(library.ids()[i])))
	spawn_panel.remove_asked.connect(func() -> void: spawn_panel.say(remove_nearest_spawned()))
	$Prompt.add_child(spawn_panel)
	_wire_creatures()
	_wire_pilot_readout()

## The creature panel (rock creatures spec §7.2): F10 lists the species the
## catalog has, in CreaturePanel.ORDER; a number makes one at the crosshair.
func _wire_creatures() -> void:
	creature_panel = CreaturePanel.new()
	creature_panel.name = "CreaturePanel"
	var species: Array[StringName] = []
	var lines: Array[String] = []
	for id in CreaturePanel.ORDER:
		var def := exterior_npcs.catalog.get_def(id)
		if def != null:
			species.append(id)
			lines.append(def.display_name)
	creature_panel.entries = lines
	creature_panel.creature_asked.connect(func(i: int) -> void:
		creature_panel.say(spawn_creature(species[i])))
	$Prompt.add_child(creature_panel)

## How many of a species F10 makes at once; any other is one.
const DEV_COUNTS := {&"skitter": 3, &"glinter": 4, &"limpet": 6}
## F10's ray reaches this far, metres.
const DEV_REACH := 60.0

## Makes `species` where you look, for this session only (rock creatures spec
## §7.2), as the panel's number keys do: a group on the rock at the crosshair,
## or the droid on the deck of the ship you are aboard. Says what it did, or
## why not.
func spawn_creature(species: StringName) -> String:
	var def := exterior_npcs.catalog.get_def(species)
	if def == null:
		return "no creature called %s" % species
	var count: int = int(DEV_COUNTS.get(species, 1))
	if species == ShipCrew.SPECIES:
		return _spawn_droid(def)
	var cam := _view_camera()
	if cam == null:
		return "needs a big rock in view"
	var from := cam.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from - cam.global_basis.z * DEV_REACH, AsteroidBody.LAYER)
	var hit := cam.get_world_3d().direct_space_state.intersect_ray(q)
	var detail: AsteroidDetail = hit.get("collider") as AsteroidDetail if not hit.is_empty() else null
	var site: RockSite = rock_life.site_for(detail.rock) if detail != null else null
	if site == null:
		return "needs a big rock in view"
	var dir := site.data.dir_of(site.frame().affine_inverse() * (hit["position"] as Vector3))
	var dev: DevCreatures = dev_creatures[exterior_npcs]
	var ids: Array[StringName] = []
	for n in count:
		ids.append(_new_dev_id(dev, species))
	for record in site.add_group(species, dir, count, ids):
		dev.add(record, site)
	return "%s x%d on the rock" % [def.display_name, count]

## The droid, on the deck cell you look at, aboard the ship you are in.
func _spawn_droid(def: NpcSpecies) -> String:
	var ship := aboard
	if _avatar.mode != Avatar.Mode.PLATING or home != ship or ship == null or ship.crew_site == null or ship.crew_site.paths == null:
		return "needs to be aboard"
	var site := ship.crew_site
	var cam := _view_camera()
	if cam == null:
		return "needs the deck in view"
	var from := cam.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from - cam.global_basis.z * DEV_REACH, 2)
	var hit := cam.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return "needs the deck in view"
	var local := site.frame().affine_inverse() * ((hit["position"] as Vector3) + (hit["normal"] as Vector3) * 0.1)
	var cell := DeckPaths.cell_at(local)
	if not site.paths.has(cell):
		return "needs the deck in view"
	var dev: DevCreatures = dev_creatures[ship.npc_director]
	var record := NpcRecord.make(_new_dev_id(dev, def.id), def.id, site.id, DeckPaths.floor_point(cell), randi())
	dev.add(record, site)
	return "%s x1 aboard" % def.display_name

## The next dev id of `species` that the ledger knows nothing of, dead or
## hurt: the ledger is saved, a session's counter is not.
func _new_dev_id(dev: DevCreatures, species: StringName) -> StringName:
	var id := dev.next_id(species)
	while npc_ledger.is_dead(id) or npc_ledger.health_of(id, -1.0) != -1.0:
		id = dev.next_id(species)
	return id

## The camera you are looking through.
func _view_camera() -> Camera3D:
	var cam := get_viewport().get_camera_3d()
	return cam if cam != null else _avatar.camera

## Spawns library ship `id` ahead of you, arriving out of warp (§5, §6), as the
## panel's number keys do: ahead of where you will be when it lands, and clear
## of the way you are going, so a spawn while cruising is not parked in your
## path. Says what it did, or why not.
func spawn_from_library(id: StringName) -> String:
	var why := _spawn_refusal(id)
	if why != "":
		return why
	var view := _spawn_view()
	var others: Array[Vector3] = []
	for ship in fleet.awake():
		others.append(ship.exterior.global_position)
	var v := _spawn_velocity()
	var grid := library.grid(id)
	var spot: Variant = SpawnSpot.find(view.translated(v * WarpArrival.DURATION), others, _rock_near, v,
		_clear_of_ground.bind(Ship.anchor_radius_of(grid)))
	if spot == null:
		return "NO CLEAR SPOT NEAR"
	var place: Transform3D = spot
	var ship := fleet.spawn(grid, place, true, "", ShipBlueprint.from_grid(grid, library.name_of(id)))
	if ship == null:
		return "NO BERTH FREE"
	WarpArrival.play(ship.exterior, place, Vector3.ZERO, SpawnSpot.arrival_line(place))
	return "SPAWNED %s · %s · %d m away" % [ship.name, library.name_of(id), roundi(view.origin.distance_to(place.origin))]

## Why library ship `id` cannot be spawned now, or "".
func _spawn_refusal(id: StringName) -> String:
	if not library.has(id):
		return "NO SHIP CALLED %s" % id
	for ship in fleet.ships():
		if ship.warp.is_spinning():
			return "WARP ENGAGED"
	if fleet.busy() != "":
		return "A SHIP IS ARRIVING"
	if fleet.ships().size() >= fleet.max_ships:
		return "THE FLEET IS FULL"
	# Bases hold interior slots too (habitat modules spec §9.3).
	if fleet.slots.free_count() == 0:
		return "NO BERTH FREE"
	return ""

## The angles off your nose a hostile tries, degrees: its own side first, then
## the other, nearest the nose first (hostile ships spec §10.1).
const HOSTILE_ANGLES: Array[float] = [30.0, 60.0, 90.0]

## Spawns library ship `id` as a hostile, as Shift and the panel's number keys
## do (hostile ships spec §10.1): PilotValues.SPAWN_RANGE off, 30° to one side
## of your nose (the sides alternate), facing you, at rest and already there,
## with a random skill, its style left to it, and out for you. Says what came,
## or why not.
func spawn_hostile(id: StringName) -> String:
	var why := _spawn_refusal(id)
	if why != "":
		return why
	var grid := library.grid(id)
	var spot: Variant = _hostile_spot(_spawn_view(), Ship.anchor_radius_of(grid))
	if spot == null:
		return "NO CLEAR SPOT NEAR"
	var ship := fleet.spawn(grid, spot, true, "", ShipBlueprint.from_grid(grid, library.name_of(id)))
	if ship == null:
		return "NO BERTH FREE"
	ship.side = Sides.HOSTILE
	var pilot := ship.ship_pilot
	pilot.skill = _hostile_rng.randf_range(PilotValues.SPAWN_SKILL.x, PilotValues.SPAWN_SKILL.y)
	pilot.style_choice = ShipPilot.Style.AUTO
	pilot.engage(_hostile_target())
	return "HOSTILE %s · SKILL %.1f · AUTO" % [library.name_of(id).to_upper(), pilot.skill]

## Where a hostile comes from `view`: SPAWN_RANGE off at the first of
## HOSTILE_ANGLES, either side, clear of rocks as a warp's drop-out is and
## SpawnSpot.CLEAR of every hull, lifted clear of a world's ground for a ship
## reaching `radius`; null when none is.
func _hostile_spot(view: Transform3D, radius := 0.0) -> Variant:
	var up := view.basis.y.normalized()
	var ahead := -view.basis.z.normalized()
	var side := _hostile_side
	_hostile_side = -_hostile_side
	for angle in HOSTILE_ANGLES:
		for s: float in [side, -side]:
			var dir := ahead.rotated(up, deg_to_rad(angle * s))
			var p := _clear_of_ground(view.origin + dir * PilotValues.SPAWN_RANGE, radius)
			if _rock_near(p) or _near_a_hull(p):
				continue
			return Transform3D(Basis.looking_at(-dir, up), p)
	return null

## `p` lifted clear of the ground of the world whose well holds it
## (SpawnSpot.clear_of_ground, final review M4), for a ship reaching `radius`;
## unchanged outside every well.
func _clear_of_ground(p: Vector3, radius: float) -> Vector3:
	var body := world_gravity.body_at(p) if world_gravity != null else null
	var terrain := star_system.whereabouts.terrain_of(body) if body != null else null
	if terrain == null:
		return p
	return SpawnSpot.clear_of_ground(p, _universe.to_engine(body.point), terrain, radius)

func _near_a_hull(p: Vector3) -> bool:
	for ship in fleet.awake():
		if ship.exterior.global_position.distance_to(p) < SpawnSpot.CLEAR:
			return true
	return false

## What a hostile goes for: the ship you are aboard, or you when it is asleep
## far off.
func _hostile_target() -> StringName:
	return Weapons.ship_id(aboard) if aboard != null and not fleet.sleeping(aboard) else Weapons.YOU

## Every other awake ship within contact range of the ship you are aboard
## (WeaponValues.CONTACT_RANGE), nearest first.
func _ships_in_contact() -> Array[Ship]:
	var out: Array[Ship] = []
	if aboard == null or fleet.sleeping(aboard):
		return out
	var here := aboard.exterior.global_position
	for ship in fleet.awake():
		if ship != aboard and ship.exterior.global_position.distance_to(here) <= WeaponValues.CONTACT_RANGE:
			out.append(ship)
	out.sort_custom(func(a: Ship, b: Ship) -> bool:
		return a.exterior.global_position.distance_to(here) < b.exterior.global_position.distance_to(here))
	return out

## The hulls of the hostiles in contact, for the brackets (hostile ships spec
## §4.3).
func _hostiles_in_contact() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for ship in _ships_in_contact():
		if Weapons.is_hostile(aboard, ship):
			out.append(ship.exterior)
	return out

## Whether a hostile's pilot is out for `ship`, or for you on a spacewalk from
## it.
func _hostile_engaging(ship: Ship) -> bool:
	for other in fleet.awake():
		if other == ship or other.ship_pilot == null or not Weapons.is_hostile(other, ship):
			continue
		if other.ship_pilot.targets(ship) or (ship == aboard and other.ship_pilot.targets(_avatar)):
			return true
	return false

## The pilot readout (hostile ships spec §10.2): F2 shows every ship in contact
## with its pilot's reading, and sets a selected one's style, skill and side.
func _wire_pilot_readout() -> void:
	_hostile_rng.randomize()
	pilot_readout = PilotReadout.new()
	pilot_readout.name = "PilotReadout"
	pilot_readout.rows = _pilot_rows
	pilot_readout.style_asked.connect(func(id: StringName) -> void:
		var pilot := _ship_called(id).ship_pilot
		pilot.style_choice = wrapi(pilot.style_choice + 1, 0, ShipPilot.Style.size()) as ShipPilot.Style)
	pilot_readout.skill_asked.connect(func(id: StringName, step: float) -> void:
		var pilot := _ship_called(id).ship_pilot
		pilot.skill = clampf(pilot.skill + step, 0.0, 1.0))
	pilot_readout.side_asked.connect(_flip_side)
	$Prompt.add_child(pilot_readout)

## The readout's rows: one per ship in contact.
func _pilot_rows() -> Array:
	var rows := []
	var here := aboard.exterior.global_position
	for ship in _ships_in_contact():
		var pilot := ship.ship_pilot
		var reading: Dictionary = pilot.last_reading
		var store := ship.quantum.store if ship.quantum != null else null
		rows.append({"id": Weapons.ship_id(ship), "name": Weapons.label_of(ship.exterior), "side": ship.side,
			"style": ShipPilot.Style.keys()[pilot.style], "style_choice": ShipPilot.Style.keys()[pilot.style_choice],
			"skill": pilot.skill, "preferred": float(reading.get("preferred", 0.0)),
			"range": ship.exterior.global_position.distance_to(here), "intent": pilot.intent,
			"qe": store.amount if store != null else 0, "qe_max": store.capacity if store != null else 0,
			"hull": ship.hull_whole(), "score": float(reading.get("score", 0.0))})
	return rows

func _ship_called(id: StringName) -> Ship:
	for ship in fleet.ships():
		if Weapons.ship_id(ship) == id:
			return ship
	return null

## H on the readout: a hostile turns crew and its pilot lets go; a crew ship
## turns hostile and goes for you.
func _flip_side(id: StringName) -> void:
	var ship := _ship_called(id)
	if ship == null:
		return
	if ship.side == Sides.HOSTILE:
		ship.side = Sides.CREW
		ship.ship_pilot.on = false
	else:
		ship.side = Sides.HOSTILE
		ship.ship_pilot.engage(_hostile_target())

## Removes the nearest spawned ship (any but the starter, awake and arrived)
## other than the one you are aboard, as the panel's Delete does (§5). Says
## what it did, or why not.
func remove_nearest_spawned() -> String:
	var here := _spawn_view().origin
	var spawned := 0
	var best: Ship = null
	for ship in fleet.awake():
		if ship.name == Fleet.STARTER or fleet.arriving(ship):
			continue
		spawned += 1
		if ship == aboard:
			continue
		if best == null or here.distance_to(ship.exterior.global_position) < here.distance_to(best.exterior.global_position):
			best = ship
	if spawned == 0:
		return "NO SPAWNED SHIP"
	if best == null:
		return "YOU ARE ABOARD IT"
	var what := "%s · %s" % [best.name, best.launch_blueprint.ship_name]
	fleet.remove(best)
	return "REMOVED " + what

## Where you look from: the hull you are in, a ship's or a base's, or your
## view outside. Never `aboard`'s in a base: your ship may be asleep there, its
## engine place stale (habitat modules spec §9.3).
func _spawn_view() -> Transform3D:
	return _avatar.camera.global_transform if _avatar.is_outside() else home.exterior.global_transform

## How you move: a base stands still.
func _spawn_velocity() -> Vector3:
	if _avatar.is_outside():
		return _avatar.velocity
	return Vector3.ZERO if home is Base else home.exterior.linear_velocity

## True when a rock is too near `p` for a ship to arrive there, as for a
## warp's drop-out (§5).
func _rock_near(p: Vector3) -> bool:
	return WarpPlan.rock_near(_stream.recipe, _universe.to_universe(p))

## Why a save must wait on any ship (many ships spec §6.4), or "". Not a
## sleeping one: frozen mid-cycle, it would hold the save forever.
func _fleet_busy() -> String:
	var arriving := fleet.busy()
	if arriving != "":
		return arriving
	for ship in fleet.awake():
		var why := ship.busy()
		if why != "":
			return why
	return ""

func _on_warp_started() -> void:
	_stream.suspended = true
	salvage.process_mode = Node.PROCESS_MODE_DISABLED
	star_system.set_warp(true)

func _on_warp_ended() -> void:
	star_system.set_warp(false)
	star_system.streak = Vector3.ZERO
	star_system.place_all()
	star_system.whereabouts.look()
	salvage.process_mode = Node.PROCESS_MODE_INHERIT
	_stream.resume()

func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_F3:
			_universe_readout.visible = not _universe_readout.visible
		KEY_F7:
			hop(-1 if key.shift_pressed else 1)
		KEY_F8:
			board_nearest()
		KEY_F5:
			kerzental_state.set_attack(not kerzental_state.attack)
			if _saved_tag != null:
				_saved_tag.say("KERZENTAL: %s" % ("UNDER ATTACK" if kerzental_state.attack else "RESTORED"), 2.0)
		KEY_F9:
			_ask_reset()

## The dev reset: the first F9 asks, a second inside RESET_WINDOW starts over.
func _ask_reset() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _reset_armed_at > RESET_WINDOW:
		_reset_armed_at = now
		if _saved_tag != null:
			_saved_tag.say("F9 AGAIN: NEW GAME", RESET_WINDOW)
		return
	new_game()
	get_tree().set_meta(START_AT_WADOO, true)
	get_tree().reload_current_scene.call_deferred()

## Starts over, as a launch with `-- --new-game` would: the save is set aside
## as .old (never deleted), and this scene saves nothing more, so the reload
## that follows finds no save.
func new_game() -> void:
	if save_enabled:
		if save_game == null:
			save_game = SaveGame.new(save_path)
		save_game.set_aside()
	save_enabled = false

## How far off `b`'s surface the hop leaves you.
static func hop_off(b: SystemBody) -> float:
	return minf(HOP_OFF, b.neighbourhood - b.radius - HOP_INSIDE)

## The debug hop (the system skeleton spec §10): puts the ship at rest HOP_OFF
## off the surface of the next body in the system's order (star, then each
## planet and its moons), or the previous for `step` -1, on its sunward side
## and facing it. A system is 15,000 km across; this is the debug way round
## it. Refused outside, in a base (it would move your parked ship and strand
## you), while an airlock cycles, and while a warp spools or travels. True if
## it hopped.
func hop(step: int) -> bool:
	if home != aboard:
		return false
	if aboard.warp.is_spinning():
		return false
	if _avatar.is_outside():
		return false
	for airlock: Airlock in aboard.airlocks.values():
		if airlock.busy() != "":
			return false
	hop_index = posmod(hop_index + step, system.bodies.size())
	var b := system.bodies[hop_index]
	var out := Vector3.BACK if b == system.star else system.star.point.minus(b.point).normalized()
	_put_hull(b.point.plus(out * (b.radius + hop_off(b))), out)
	return true

## A new game begins over Wadoo's oasis (the owner's request): the ship at rest
## WADOO_START_OFF over the oasis's floor, nose down at it, as hop() puts it over
## a body. Left alone when the system has no oasis, so the start stays the entry.
func _start_by_wadoo() -> void:
	var place := places.design(WadooSource.PLACE) if places != null else null
	if place == null:
		return
	var body := system.body(place.body_id)
	if body == null or body.recipe == null:
		return
	var floor_point := PlaceField.ground_point(place, body, star_system.whereabouts.terrain_of(body))
	var out := place.dir()
	_put_hull(floor_point.plus(out * WADOO_START_OFF), out)

## Puts the ship's hull at rest at `at` (universe), nose down along `-out`, and
## lets the origin, rocks, worlds and air follow at once, as at the start.
func _put_hull(at: UniversePoint, out: Vector3) -> void:
	var hull := aboard.exterior
	hull.linear_velocity = Vector3.ZERO
	hull.angular_velocity = Vector3.ZERO
	var up := Vector3.UP if absf(out.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
	hull.global_transform = Transform3D(Basis.looking_at(-out, up), _universe.to_engine(at))
	# The origin follows at once, and the rocks and worlds there are ready
	# before the next frame, as at the start.
	_universe.check()
	star_system.place_all()
	star_system.whereabouts.look()
	_stream.update(0.0, true)
	air_mood.snap()
	planet_shine.tick()

func _process(_delta: float) -> void:
	if not _universe_readout.visible or _universe.focus == null:
		return
	var u := _universe.to_universe(_universe.focus.global_position)
	_universe_readout.text = "%s   seed %d
universe %.3f, %.3f, %.3f km   origin shifts %d
rock cells %d / %d / %d   bodies %d   late cells %d
save %s   last %ds ago   strays %d" % [
		star_system.whereabouts.text(), system.seed,
		(u.x + u.fx) / 1000.0, (u.y + u.fy) / 1000.0, (u.z + u.fz) / 1000.0, _universe.shifts,
		_stream.loaded_count(0), _stream.loaded_count(1), _stream.loaded_count(2), _stream.bubble.live.size(),
		_stream.late_cells, _save_readout(), int(save_gate.since_save), strays.count() if strays != null else 0]

## The save's state for F3: off, calm, or what it is waiting on.
func _save_readout() -> String:
	if not save_enabled:
		return "off"
	if save_gate.reason != "":
		return "waiting: " + save_gate.reason
	return "calm" if save_gate.is_calm() else "calming"

# --- saving (docs/superpowers/specs/2026-09-26-saving-design.md) -------------

## Reads the save, unless saving is off or a new game was asked for. Sets
## `resumed`; {} for a new game.
func _read_save() -> Dictionary:
	resumed = false
	var back := bool(get_tree().get_meta(BACK_TO_SAVE, false)) if is_inside_tree() else false
	if is_inside_tree():
		get_tree().remove_meta(BACK_TO_SAVE)
	if not save_enabled:
		return {}
	save_game = SaveGame.new(save_path)
	if SaveGame.new_game_asked() and not back:
		save_game.set_aside()
		return {}
	var data := save_game.read()
	if data.is_empty():
		return {}
	resumed = true
	play_time = float(data.get("play_time", 0.0))
	return data

## The gate's sources (§5), the SAVED tag, and a settling spell after the
## game begins.
func _wire_saving() -> void:
	save_gate.add_source(_under_attack)
	# A save adrift with nowhere to wake would come back to the same end.
	save_gate.add_source(func() -> String: return "" if _can_wake() else "nowhere to wake")
	save_gate.add_source(func() -> String: return "sitting" if _director.is_moving() else "")
	save_gate.add_source(_fleet_busy)
	save_gate.add_source(_avatar.busy)
	save_gate.add_source(func() -> String: return bases.busy())
	save_gate.add_source(func() -> String: return "talking" if dialog != null and dialog.is_open() else "")
	save_gate.settle()
	_saved_tag = SavedTag.new()
	_saved_tag.name = "SavedTag"
	$Prompt.add_child(_saved_tag)
	if save_game != null and save_game.locked:
		_saved_tag.show_locked()

## Why a save must wait on a fight (hostile ships spec §8.4), or "": a
## hostile's pilot out for you, or for any crew ship within contact of you --
## fighting or pursuing, so boarding another ship mid-fight opens no save --
## or a hostile bolt on a ship you were aboard less than ENGAGED_CALM ago.
## Once every pursuer gives up, or the last hostile is gone, the calm after
## lets saving resume.
func _under_attack() -> String:
	var calm := since_fired_on
	if is_instance_valid(aboard):
		calm = minf(calm, aboard.since_hostile_fire)
	if calm < PilotValues.ENGAGED_CALM:
		return UNDER_ATTACK
	var here := _you_at()
	var near: Array[Ship] = []
	for ship in fleet.awake():
		if ship.side == Sides.CREW and ship.exterior.global_position.distance_to(here) <= WeaponValues.CONTACT_RANGE:
			near.append(ship)
	for ship in fleet.awake():
		var pilot := ship.ship_pilot
		if ship.side != Sides.HOSTILE or ship.is_destroyed() or pilot == null or not pilot.on:
			continue
		if pilot.targets(_avatar):
			return UNDER_ATTACK
		for crew in near:
			if pilot.targets(crew):
				return UNDER_ATTACK
	return ""

## Where you are outside: you when you are out there, else the hull you are in.
func _you_at() -> Vector3:
	if _avatar.is_outside() or not is_instance_valid(home):
		return _avatar.global_position
	return home.exterior.global_position

func _physics_process(delta: float) -> void:
	if star_system != null:
		star_system.streak = aboard.warp.streak()
		SunClock.held = SunClock.ease_hold(SunClock.held, aboard.warp.is_spinning(), delta)
	since_fired_on = minf(since_fired_on + delta, aboard.since_hostile_fire)
	play_time += delta
	_tick_wind(delta)
	if not save_enabled:
		return
	if save_gate.tick(delta):
		save_now()

## Wind (desert world spec §6.4): through the hull at the ship's speed when you
## are in it, in the helmet at your own on foot on a world.
func _tick_wind(delta: float) -> void:
	if wind_sound == null or aboard == null or _avatar == null:
		return
	var in_ship := _avatar.get_parent() == aboard.interior
	var which := WindSound.ear(_avatar.mode, in_ship)
	var speed := 0.0
	if which == WindSound.Ear.HULL:
		speed = aboard.exterior.linear_velocity.length()
	elif which == WindSound.Ear.HELMET:
		speed = _avatar.velocity.length()
	wind_sound.tick(star_system.whereabouts.air(), speed, which, delta)

## Writes the game, now, whatever the gate says: the gate decides when. True
## if it was written.
func save_now() -> bool:
	if not save_enabled:
		return false
	if save_game == null:
		save_game = SaveGame.new(save_path)
	var err := save_game.write(capture(), play_time)
	save_gate.saved()
	if err != OK:
		if not save_game.locked:
			push_error("FlightTest: could not save (%s)" % error_string(err))
		return false
	if _saved_tag != null:
		_saved_tag.flash()
	return true

## On quit: save if it is calm; otherwise the last save stands (§4).
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and save_enabled and save_gate.is_calm():
		save_now()

## Every part of the game as plain data (§3).
func capture() -> Dictionary:
	return {
		"world": {"seed": _stream.seed},
		"ships": fleet.capture(_universe),
		"aboard": String(aboard.name),
		"fleet": fleet.to_dict(),
		"avatar": _capture_you(),
		"salvage": salvage.to_dict(),
		"strays": strays.to_dict(),
		"places": places.to_dict(),
		"npcs": _capture_npcs(),
		"wadoo": wadoo_state.to_dict(),
		"kerzental": kerzental_state.to_dict(),
		"krampus": krampus_state.to_dict(),
		"clock": world_clock.to_dict(),
		"edelweiss": edelweiss.to_dict() if edelweiss != null else {},
		"bases": bases.to_dict(),
		"home": {"base": String(home.name)} if home is Base else {},
	}

## The dead, and the health of every NPC awake now and asleep (health and
## damage spec §10): the awake ones are written into the ledger first.
func _capture_npcs() -> Dictionary:
	var directors: Array = fleet.ships().map(func(s: Ship) -> NpcDirector: return s.npc_director)
	directors.append(exterior_npcs)
	for director: NpcDirector in directors:
		if director == null:
			continue
		for npc: Npc in director.live_npcs():
			if npc.health != null and not npc.is_dead():
				npc_ledger.set_health(npc.record.id, npc.health.current, npc.health.max)
	return npc_ledger.to_dict()

## You: walking, seated, on a spacewalk or on foot on a world, where, which
## way, your suit and what is in your hand (§6.3). Outside, both are kept the
## same way, by the mode's name: "suit" or "field".
func _capture_you() -> Dictionary:
	var d := {
		"suit": _avatar.suit_cell.to_dict(),
		"suit_assist": _avatar.suit_assist,
		"pitch": _avatar.head_pitch(),
		"health": _avatar.health.to_dict(),
	}
	if _avatar.is_outside():
		d["mode"] = "field" if _avatar.mode == Avatar.Mode.FIELD else "suit"
		d["at"] = SaveCodec.upoint(_universe.to_universe(_avatar.global_position))
		d["turn"] = SaveCodec.basis(_avatar.global_basis)
		d["v"] = SaveCodec.vec3(_avatar.velocity)
		var airlock := _avatar.beacon_source.get_object() as Airlock if _avatar.beacon_source.is_valid() else null
		if airlock != null:
			d["airlock"] = SaveCodec.cell_key(airlock.coord)
	else:
		d["mode"] = "seated" if _director.is_seated else "walking"
		if _director.is_seated:
			d["seat"] = SaveCodec.cell_key(_director.seat().cell)
		d["place"] = SaveCodec.transform(home.interior.global_transform.affine_inverse() * _avatar.global_transform)
	if _avatar.grasp.item != null:
		d["held"] = _avatar.grasp.item.to_dict(Transform3D.IDENTITY)
	return d

## True when the save's generator `which` made the world this game makes.
static func _same_generator(saved: Dictionary, which: String) -> bool:
	var theirs: Dictionary = saved.get("generators", {})
	return int(theirs.get(which, -1)) == int(SaveGame.generators()[which])

## The origin near where you were, then every ship, the base you were in, and
## you (§6.1; many ships spec §6.3; habitat modules spec §11.2).
func _restore_places(saved: Dictionary) -> void:
	var you: Dictionary = saved.get("avatar", {})
	var first := _part_named(saved, String(saved.get("aboard", Fleet.STARTER)))
	if first.is_empty():
		first = _part_named(saved, Fleet.STARTER)
	var focus := SaveCodec.to_upoint(first.get("hull", {}).get("at"))
	var outside := _saved_outside(you)
	if outside:
		focus = SaveCodec.to_upoint(you.get("at"))
	# In a base, the origin goes to it: your ship may be far off, asleep.
	var in_base := String(saved.get("home", {}).get("base", ""))
	var site := bases.site_named(StringName(in_base)) if in_base != "" else null
	if site != null and not outside:
		focus = site.at
	_universe.origin = UniversePoint.at(
		roundi(focus.x / Universe.STEP) * int(Universe.STEP),
		roundi(focus.y / Universe.STEP) * int(Universe.STEP),
		roundi(focus.z / Universe.STEP) * int(Universe.STEP))
	_restore_fleet(saved, true)
	if site != null:
		_loaded_home = bases.wake(site.id)
		# The rocks round the base, not round your far ship, load before the
		# first frame (_stream.start); a spacewalk's focus is you, below.
		if _loaded_home != null:
			_universe.set_focus(_loaded_home.exterior)
	_restore_you(you, true)

## Every saved ship but the starter, spawned under its own name, unstocked,
## with everything aboard, and the ship you were aboard (many ships spec
## §6.3). `in_place` false (the world started over) lines them up RESTART_ROW
## apart beside the starter instead of where they were.
func _restore_fleet(saved: Dictionary, in_place: bool) -> void:
	fleet.from_dict(saved.get("fleet", {}))
	var starter_part := _part_named(saved, Fleet.STARTER)
	if in_place:
		# Through the fleet, as every other ship: a starter left far off (you
		# were in a base, or aboard another ship) is held asleep there, never
		# put in engine space 25 km out for a second. One saved destroyed is
		# held destroyed (hostile ships spec §8.2).
		fleet.restore_hull(_starter, starter_part)
	elif starter_part.get("destroyed", false):
		fleet.destroy(_starter)
	var row := 0
	for part in saved.get("ships", []):
		if not (part is Dictionary) or String(part.get("name", "")) == Fleet.STARTER:
			continue
		var grid := Ship.layout_of(part)
		if grid.coords().is_empty():
			push_error("FlightTest: the saved ship %s has no blocks; it is left out" % part.get("name", "?"))
			continue
		row += 1
		var place := _starter.exterior.global_transform.translated(Vector3(RESTART_ROW * row, 0, 0))
		var ship := fleet.spawn(grid, place, false, String(part["name"]), Ship.launch_of(part))
		if ship == null:
			continue
		ship.restore_aboard(part)
		if in_place:
			fleet.restore_hull(ship, part)
	var named := fleet.named(StringName(saved.get("aboard", Fleet.STARTER)))
	aboard = named if named != null else _starter
	# The ship you were aboard left out, and the starter held destroyed: any
	# ship still standing (hostile ships spec §8.2).
	if named == null and fleet.is_destroyed(_starter):
		for ship in fleet.ships():
			if not fleet.is_destroyed(ship) and ship.side == Sides.CREW:
				aboard = ship
				break
	home = aboard

## The saved ship called `ship_name`, or {}.
static func _part_named(saved: Dictionary, ship_name: String) -> Dictionary:
	for part in saved.get("ships", []):
		if part is Dictionary and String(part.get("name", "")) == ship_name:
			return part
	return {}

## Whether the saved you `d` was outside: on a spacewalk or on a world.
static func _saved_outside(d: Dictionary) -> bool:
	var mode := String(d.get("mode", ""))
	return mode == "suit" or mode == "field"

## You as the save had you (§6.3). With `outside_too` false -- the world
## started over -- a spacewalk or a walk on a world comes back aboard,
## standing.
func _restore_you(d: Dictionary, outside_too: bool) -> void:
	var where: GridHome = _loaded_home if _loaded_home != null else aboard
	_avatar.suit_cell.from_dict(d.get("suit", {}))
	_avatar.suit_assist = bool(d.get("suit_assist", true))
	_avatar.health.from_dict(d.get("health", {}))
	var mode := String(d.get("mode", "walking"))
	if not _saved_outside(d):
		# Into the ship you were aboard or the base you were in (many ships
		# spec §6.3; habitat modules spec §11.2), where you stood, or
		# somewhere to stand in it if that is no place to stand any more.
		var pose := where.interior.global_transform * SaveCodec.to_transform(d.get("place"))
		if _can_stand(pose, where):
			pose = Transform3D(Basis(Vector3.UP, pose.basis.get_euler().y), pose.origin)
		else:
			pose = _stand_spot(where)
		_avatar.move_aboard(where.interior, pose)
		_avatar.set_head_pitch(float(d.get("pitch", 0.0)))
	elif not outside_too:
		_avatar.move_aboard(where.interior, _stand_spot(where))
	# Hands work only aboard and standing, so the held item is taken first.
	var held: Variant = d.get("held")
	if held is Dictionary:
		var item := where.restore_item(held)
		if item != null and not _avatar.grasp.take(item):
			item.set_loose()
	if mode == "seated":
		# The seat you sat in (ship bridge spec §3.5), or the helm if it is gone.
		var seat: Seat = null
		if d.has("seat"):
			seat = aboard.seat_at(SaveCodec.to_cell(String(d["seat"])))
		_director.sit_now(seat if seat != null else aboard.seat)
	elif _saved_outside(d) and outside_too:
		_restore_spacewalk(d)

## You back outside where the save had you: on a spacewalk, or on your feet on
## a world (desert world spec §5.5) -- each the way its airlock puts you
## there. The world's gravity is handed over just after (_wire_star_system),
## before the first tick.
func _restore_spacewalk(d: Dictionary) -> void:
	var where: GridHome = _loaded_home if _loaded_home != null else aboard
	var airlock: Airlock = where.airlocks.get(SaveCodec.to_cell(String(d.get("airlock", ""))))
	if airlock == null or not is_instance_valid(airlock.alcove):
		for a: Airlock in where.airlocks.values():
			if is_instance_valid(a.alcove):
				airlock = a
				break
	var pose := Transform3D(SaveCodec.to_basis(d.get("turn")), _universe.to_engine(SaveCodec.to_upoint(d.get("at"))))
	if String(d.get("mode", "")) == "field":
		_avatar.enter_field(where.outside, pose, SaveCodec.to_vec3(d.get("v")), where.exterior)
	else:
		_avatar.enter_suit(where.outside, pose, SaveCodec.to_vec3(d.get("v")), where.exterior)
	_avatar.set_head_pitch(float(d.get("pitch", 0.0)))
	if airlock != null:
		_avatar.beacon_source = airlock.beacon
		_avatar.home_source = airlock.home
	_universe.set_focus(_avatar)

## Whether a saved standing place in `where` is still somewhere to stand: a
## walkable block under it, so a changed layout never leaves you in a wall
## (§6.3).
func _can_stand(pose: Transform3D, where: GridHome) -> bool:
	var local := where.interior.global_transform.affine_inverse() * pose.origin
	var cell := Vector3i(roundi(local.x / ShipGrid.CELL_SIZE),
		roundi((local.y - InteriorBuilder.floor_y(Vector3i.ZERO)) / InteriorBuilder.STOREY_HEIGHT),
		roundi(local.z / ShipGrid.CELL_SIZE))
	if not where.grid.has_block(cell):
		return false
	var def := where.catalog.get_def(where.grid.get_block(cell).block_id)
	return def != null and def.is_walkable()

## Somewhere to stand in `where`: a ship's deck by the helm, a base's first
## wake spot.
func _stand_spot(where: GridHome) -> Transform3D:
	if where is Ship:
		return where.interior.global_transform * _deck_spot(where as Ship)
	return where.wake_spots()[0]

## The ship starter_ship names, {id, name, description, grid}; the starter's,
## with an error in the output, when it names none. The starter's file is
## data/ships/starter.json, why each block is where it is data/ships/starter.md.
## Most tests call _starter_grid() on a flight_test.gd that never entered the
## tree, so it loads the library itself.
func _starter_file() -> Dictionary:
	if library == null:
		library = ShipLibrary.load_from_dir()
	var found := ShipLibrary.resolve(starter_ship, library)
	if found.has("error"):
		push_error("FlightTest: %s; starting in the starter" % found["error"])
		found = ShipLibrary.resolve(String(ShipLibrary.STARTER), library)
	return found

func _starter_grid() -> ShipGrid:
	return _starter_file()["grid"]

## Stands you on the starter's deck to begin with (see _deck_spot). The
## avatar's scene position was authored for the hand-built room; deriving it
## from the grid survives blueprint edits. The seat places itself
## (Ship._place_seat).
func _place_avatar_on_deck() -> void:
	if _starter.helm_cell() == null:
		return
	_avatar.position = _deck_spot(_starter).origin

## Where you stand on `ship`'s deck to start, in its interior's frame: the first
## walkable cell aft of its helm that holds no fixture, or the helm's own cell
## (quantum energy spec §5.3, §6.1). A MOUNT block, like the quantum core,
## still fills its cell's floor though the cell is walkable.
func _deck_spot(ship: Ship) -> Transform3D:
	var helm: Variant = ship.helm_cell()
	if helm == null:
		return Transform3D.IDENTITY
	var cell: Vector3i = helm
	var probe: Vector3i = cell + Vector3i(0, 0, 1)
	while ship.grid.has_block(probe):
		var def := ship.catalog.get_def(ship.grid.get_block(probe).block_id)
		if def != null and def.is_walkable() and def.occupancy != BlockDefinition.Occupancy.MOUNT:
			cell = probe
			break
		probe += Vector3i(0, 0, 1)
	var centre := ShipGrid.cell_center(cell)
	return Transform3D(Basis.IDENTITY, Vector3(centre.x, InteriorBuilder.floor_y(cell) + 0.05, centre.z))

## Connects the HUD to this scene's ship.
##
## Done here rather than inside HudRoot on purpose: it keeps src/ui ignorant
## of Ship, CameraDirector and FlightComputer, which is what makes the HUD
## reusable for any future vehicle. The bootstrap is the only place that
## knows both halves.
func _wire_hud() -> void:
	# The cockpit's markers live in a ship's SubViewport, so they cannot be
	# discovered as HudRoot's descendants: board() registers those of the ship
	# you are aboard.
	# The hull (health and damage spec §11), in the band beside the store.
	var hull := HullPanel.new()
	hull.name = "HullPanel"
	$HudRoot/Screen/Band/Row.add_child(hull)
	_hud.register_element(hull)
	# The bootstrap is the one place that legitimately knows both halves of
	# this: the HUD's fade-in and the seat transition it is timed against.
	_hud.fade_in = CameraDirector.SIT_DURATION
	_director.piloting_changed.connect(_on_piloting_changed)
	# On a spacewalk the suit is the vehicle the HUD reports (airlock spec
	# §8.3): speed relative to the ship, and the way home.
	_avatar.mode_changed.connect(_on_avatar_mode_changed)

## The second airlock marker on a spacewalk (habitat modules spec §5.5): your
## ship's when your suit is a base's, the nearest base's when it is a ship's.
func _wire_other_marker() -> void:
	var marker := AirlockMarker.new()
	marker.name = "OtherAirlockMarker"
	marker.other = true
	marker.set_anchors_preset(Control.PRESET_FULL_RECT)
	$HudRoot/Screen.add_child(marker)
	_avatar.other_beacon_source = func() -> Dictionary:
		var to: GridHome = aboard if home is Base else bases.nearest(_avatar.global_position)
		if to == null or (to is Ship and fleet.sleeping(to)):
			return {}
		var lock := _nearest_airlock(to, _avatar.global_position)
		if lock == null:
			return {}
		return {"at": lock.beacon(), "label": "SHIP" if to is Ship else "BASE"}

## The pilot's controls of the ship whose seat you took report the flight
## computer's telemetry plus the stick and the pointer (flight controls spec
## §7).
func _on_piloting_changed(piloting: bool) -> void:
	var ship := _director.seat_ship()
	_hud.set_active_vehicle(ship.pilot if piloting and ship != null else null)

func _on_avatar_mode_changed(_mode: Avatar.Mode) -> void:
	_refresh_controls_card()
	if _avatar.is_outside():
		_hud.set_active_vehicle(_avatar)
	elif not _director.is_seated:
		_hud.set_active_vehicle(null)
