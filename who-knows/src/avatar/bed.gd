class_name Bed
extends StaticBody3D

## A bed you lie down in (docs/superpowers/specs/2026-12-13-day-night-design.md §4): the prompt, who may sleep,
## and the hand-off to the avatar's Sleeper. Like a Seat it is built in its fixture frame, an interactable
## box on layer 2. What the world says about it (which world it stands on, whether a hostile is near, whether
## its village is under attack) the flight scene hands it as callables, so a bed built in any ship or town
## is wired the same way (flight_test.gd `_wire_bed`); the default for each is "no".

## A bed's frame has its origin at the mattress top (where you lie), its length along x. The box reaches from the
## floor under it to a little over the mattress, so it stands clear of the solid bunk under it for the Interactor.
const BOX_SIZE := Vector3(1.9, 0.7, 0.9)
const BOX_AT := Vector3(0.0, -0.19, 0.0)
const HOSTILE_TEXT := "Not safe to sleep: something hostile is near"
const ATTACK_TEXT := "Kerzental is under attack"

## You lie down here (before the sleep begins): the scene notes which bed, for events that depend on where you sleep.
signal lay_down

## The clock of the world's day, handed over by the scene.
var clock: WorldClock
## `-> StringName`: the world this bed is on (&"" for none, as in a ship in space).
var world_id_of: Callable
## `-> bool`: a hostile within Sleeper.HOSTILE_RANGE of the bed.
var hostile_near: Callable
## `-> bool`: the bed's village is under attack (only Kerzental's beds; a ship's is false).
var under_attack: Callable

func _ready() -> void:
	add_to_group("interactable")

## Why this bed refuses you now, from the world's side.
func refusal() -> Sleeper.Refusal:
	return Sleeper.refusal(_asks(hostile_near), _asks(under_attack), false)

func prompt_text() -> String:
	match refusal():
		Sleeper.Refusal.UNDER_ATTACK:
			return ATTACK_TEXT
		Sleeper.Refusal.HOSTILE_NEAR:
			return HOSTILE_TEXT
	return "Sleep"

func interact(avatar: Avatar) -> void:
	if avatar == null or avatar.downed != null or avatar.sleeper != null or avatar.is_seated():
		return
	if refusal() != Sleeper.Refusal.NONE:
		return
	var world_id := &""
	if world_id_of.is_valid():
		world_id = StringName(world_id_of.call())
	lay_down.emit()
	avatar.begin_sleep(clock, world_id)

func _asks(question: Callable) -> bool:
	return question.is_valid() and bool(question.call())

## A bed at `frame` (its origin the mattress top): its box on the interactable layer (2).
static func build(frame: Transform3D, bed_name: String) -> Bed:
	var b := Bed.new()
	b.name = bed_name
	b.transform = frame
	b.collision_layer = 2
	b.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = BOX_SIZE
	shape.shape = box
	shape.position = BOX_AT
	b.add_child(shape)
	return b

## Whether `npc` would hurt a sleeper: a species that goes for the player (`hostile_to_player`: the glinters), and up.
## Every species has a bite number, so that is no marker; and the maintenance droids, the skitter herds (which
## only defend) and the Wadee sunguards (who fight only what attacks the town) are not hostile.
static func is_hostile(npc: Npc) -> bool:
	return npc != null and npc.species != null and npc.species.hostile_to_player and not npc.down

## Whether any of `npcs` is hostile within `range` metres of `from`.
static func hostile_within(npcs: Array, from: Vector3, reach: float) -> bool:
	for n: Variant in npcs:
		var npc := n as Npc
		if is_hostile(npc) and npc.is_inside_tree() and npc.global_position.distance_to(from) <= reach:
			return true
	return false
