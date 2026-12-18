extends Behaviour

## Hiding (docs/superpowers/specs/2026-12-13-kerzental-people-design.md §5, §7): while the village is
## under attack, or a scare is on them (a villager hurt near them, KerzentalSite.scare), a person runs
## to the inn, in at its door, and stands in the place the town gives them, crouched and watching the
## door (the key people stand, arms folded). They stay until the scare has been quiet for
## KerzentalSite.ALARM_FOR; kerzental_day then takes them out again.

## A run, of top speed (the look jogs past 2.4 m/s), and a walk inside.
const RUN := 0.9
const WALK := 0.35
const ARRIVED := 0.3

func _init() -> void:
	reflex = true
	threshold = 0.9
	min_time = 2.0

func score(ctx: NpcContext) -> float:
	var town := ctx.extra.get(&"town") as KerzentalSite
	if town == null or town.inn().is_empty():
		return 0.0
	return 0.95 if ctx.extra.get(&"attack", false) or ctx.extra.get(&"frightened", false) else 0.0

func think(ctx: NpcContext) -> Intent:
	var town := ctx.extra[&"town"] as KerzentalSite
	var inn := town.inn()
	var n: int = ctx.extra.get(&"index", 0)
	var here := KerzentalSite.flat(ctx.position)
	var door_in: Vector2 = inn["door_in"]
	var door_out: Vector2 = inn["door_out"]
	if not town.in_inn(here):
		# outside: to the mark before the door, then in
		if here.distance_to(door_out) > ARRIVED * 3.0 and not _at_door(town, here, door_out):
			return Intent.go(_at(ctx, door_out), RUN)
		return Intent.go(_at(ctx, door_in), WALK)
	if town.inn_depth(here) < town.inn_depth(door_in) - 0.3:
		return Intent.go(_at(ctx, door_in), WALK)
	var spot := town.inn_spot(n)
	if here.distance_to(spot) > ARRIVED:
		return Intent.go(_at(ctx, spot), WALK)
	var person: Dictionary = ctx.extra.get(&"person", {})
	var action: StringName = &"watch" if person.get("role", &"") == &"key" else &"cower"
	return Intent.idle(action).facing(_at(ctx, door_out))

## Whether `p` is in the doorway's line out the door (it has come to the door from the side).
func _at_door(town: KerzentalSite, p: Vector2, door_out: Vector2) -> bool:
	return p.distance_to(door_out) < 0.9 or town.inn_depth(p) > -1.0

static func _at(ctx: NpcContext, p: Vector2) -> Vector3:
	return Vector3(p.x, ctx.position.y, -p.y)
