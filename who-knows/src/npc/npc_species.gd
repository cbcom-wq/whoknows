class_name NpcSpecies
extends Resource

## One kind of NPC, as data (docs/superpowers/specs/
## 2026-09-26-npc-foundation-design.md §8): its body, senses, needs, mind and
## where it lives. A new creature is one of these, a look, and at most a
## behaviour or two. Ids name code: NpcBehaviours, Npc.make_locomotor and
## NpcLooks turn them into objects.

@export var id: StringName
@export var display_name: String
@export_group("Body")
## Its longest side, metres.
@export var size := 1.0
## Standing height and width, metres: with size, its body's box.
@export var height := 0.5
@export var width := 0.5
## For bumps, kg.
@export var mass := 25.0
## m/s at speed 1.0.
@export var top_speed := 2.0
## The first is the one it starts with.
@export var locomotors: Array[StringName] = []
@export var look: StringName
## A Synth sound that loops while it moves, aboard only; &"" for none.
@export var move_sound: StringName
@export_group("Health")
## hp (health and damage spec §6).
@export var max_health := 20.0
## Seconds it lies knocked out at 0 hp before it gets up; 0 means it dies.
@export var knocked_out_for := 0.0
## The share of max_health it gets up with.
@export var wake_health := 0.25
@export_group("Senses")
@export var sight_range := 20.0
@export var sight_cone_deg := 180.0
## Sight in the dark as a fraction of sight_range (outside only; inside is lit).
@export var dark_sight := 1.0
## Within this, metres, it notices the player all round, cone or no cone:
## something coming up behind it in a corridor.
@export var near_sense := 0.0
## 0 feels no vibration; 1 feels a stimulus to its full radius.
@export var feels_vibration := 0.0
@export var hears := 0.0
@export var feels_shake := 0.0
## -1 freezes or flees in light ... +1 is drawn to it.
@export var light_response := 0.0
@export_group("Needs")
## Need -> how fast it rises by itself, per second.
@export var needs: Dictionary = {}
## Need -> the range it starts in, Vector2(min, max).
@export var need_start: Dictionary = {}
@export_group("Mind")
@export var behaviours: Array[StringName] = []
## Behaviour -> weight; missing means 1.
@export var behaviour_weights: Dictionary = {}
@export_group("Bite and drain")
## A bite (health and damage spec §5.4): its hp, its shove, N·s, and how far
## from the middle of it you can be and still be bitten, m.
@export var bite_damage := 15.0
@export var bite_push := 40.0
@export var bite_reach := 1.6
## QE/s it drains from whatever it sips at, within drain_reach metres; 0 drains nothing.
@export var drain_rate := 0.0
@export var drain_reach := 0.0
## Whether a running drill scares it off.
@export var shy_of_drills := true
## Whether it can grip a base.
@export var grips_bases := false
@export_group("Disposition")
@export var fear_of_player := 0.0
## Whether it goes for the player on sight (a glinter), so nobody may lie down to sleep near it (Bed). Not a
## herd that only defends itself, nor a town's guard.
@export var hostile_to_player := false
@export var curiosity_about_player := 0.0
@export_group("World")
@export var population: StringName
## Live within this of an anchor (outside); 0 for a site-wide population.
@export var live_radius := 0.0
## Fully drawn within x, gone beyond y; (0, 0) for no fade (inside).
@export var fade := Vector2.ZERO
@export_group("Interactions")
## What the player can do to it. Empty in this build (spec §12.4).
@export var interactions: Array[StringName] = []
