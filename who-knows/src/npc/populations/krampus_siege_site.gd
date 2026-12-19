class_name KrampusSiegeSite
extends KrampusSite

## The siege's ground (docs/superpowers/specs/2026-12-17-krampus-design.md §7): Kerzental's own frame (the village's
## place node and design), the moon's ground in it, and what the siege asks of the town. The stalkers' sightings are
## fed from the people caught outside before they are fed from you, so the pack goes for the nearest of them first
## (`prey`), and walks to the inn's door when it has no one to hunt (`march_to`). A stalker bites a villager
## in reach (`bite_prey`).

## A stalker knows of a person caught outside this far off, m (it hears and smells them in the dark).
const PREY_RANGE := 60.0

var town: KerzentalSite

func fill(ctx: NpcContext, npc: Npc) -> void:
	super.fill(ctx, npc)
	if town == null:
		return
	var inverse := frame().affine_inverse()
	var here := npc.global_position
	var near: Npc = null
	var near_d := PREY_RANGE
	for p: Npc in town.outsiders():
		var d := here.distance_to(p.global_position)
		if d < near_d:
			near_d = d
			near = p
	if near != null:
		var at: Vector3 = inverse * near.global_position
		sighted(at, ctx.time)
		ctx.extra[&"prey"] = at
		ctx.extra[&"pack_sees"] = at
		ctx.extra[&"hunt_for"] = ctx.time - _hunt_since
	var door := town.door_point()
	if door != Vector3.INF:
		ctx.extra[&"march_to"] = inverse * door

## The nearest villager still outside in reach of `middle` (to their feet), or null.
func bite_prey(_npc: Npc, middle: Vector3, reach: float) -> Npc:
	if town == null:
		return null
	var best: Npc = null
	var best_d := reach
	# only those still outside: whoever has reached the inn is safe in it, and the stalkers do not go in
	for p: Npc in town.outsiders():
		var d := middle.distance_to(p.global_position)
		if d <= best_d:
			best_d = d
			best = p
	return best
