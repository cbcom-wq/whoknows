class_name NpcSite
extends RefCounted

## What a place tells its NPCs (docs/superpowers/specs/
## 2026-09-26-npc-foundation-design.md §4): its frame, its gravity, whether it
## still exists, where a record wakes, and the helpers its behaviours ask for.
## The only thing that knows the place: the brain and the locomotors ask the
## site.

var id: StringName

## Site-local to engine space.
func frame() -> Transform3D:
	return Transform3D.IDENTITY

## Engine-space gravity at a site-local point, m/s^2.
func gravity(_local: Vector3) -> Vector3:
	return Vector3.ZERO

## False once the place is gone (a rock out of detail, a ship torn down).
func alive() -> bool:
	return true

## Where `record` wakes at `time`, site-local, feet on the ground and up the
## way it stands.
func start_pose(record: NpcRecord, _time: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, record.home)

## The colour its NPCs take from it, if any: a skitter wears its rock's.
func tint() -> Color:
	return SpacePalette.UNTINTED

## Fills in what behaviours may ask of this place: mates, shelter, spots...
func fill(_ctx: NpcContext, _npc: Npc) -> void:
	pass

## Called by the body when `npc` dies for good (not when it is only knocked
## out), after the ledger is marked. A site with something to do on a death
## (a drop, a count) overrides it.
func died(_npc: Npc) -> void:
	pass

## Called by the body when `npc` comes up out of the ground.
func surfaced(_npc: Npc) -> void:
	pass

## Called by the body when a hit took `taken` hp from `npc` (a wound, not a
## miss): a place whose people remember who hurt them overrides it (Wadoo).
func wounded(_npc: Npc, _hit: Hit, _taken: float) -> void:
	pass

## Called by the body when its mind asks to shoot (intent action &"shoot"): the
## site sends the shot, as it knows the target and the world. Nothing here.
func shoot(_npc: Npc) -> void:
	pass

## Called by the body when it bites (Npc.bite): the creature, other than you, in reach of `middle` that this
## place lets it bite (a stalker's prey in a village); null for none.
func bite_prey(_npc: Npc, _middle: Vector3, _reach: float) -> Npc:
	return null

## QE/s the body may drain from this site's own store for `npc`, over `dt`
## seconds; 0 when the place has none.
func sip_source(_npc: Npc, _dt: float) -> float:
	return 0.0

## The seed of the group `record` belongs to; a site with no groups gives the
## record's own.
func group_seed(record: NpcRecord) -> int:
	return record.seed

## Who `record` is, for a look that draws people (WadeeLook.set_person): {model,
## seed, role, staff}. A site of creatures gives nothing.
func person(_record: NpcRecord) -> Dictionary:
	return {}

## Talking (NpcTalk, the &"talk" interaction): whether `npc` will talk to you now.
func can_talk(_npc: Npc) -> bool:
	return false

## The name `npc` is called by in the prompt ("Talk to <name>").
func talk_name(_npc: Npc) -> String:
	return ""

## What [F] says over `npc`: "Talk to <name>" unless the site has something
## else to offer (a gift to give, a wound to see to).
func talk_prompt(npc: Npc) -> String:
	return "Talk to %s" % talk_name(npc)

## You speak to `npc`: the site decides what is said and who shows it.
func talk(_npc: Npc, _actor: Node) -> void:
	pass
