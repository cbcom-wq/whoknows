extends KrampusHunt

## The siege's march (docs/superpowers/specs/2026-12-17-krampus-design.md §7): with nobody to hunt, a stalker of the
## siege walks to the inn's door, where the village hides, running while it is far, and stands before it watching.
## Anything it can hunt (a villager caught outside, you) is stalk's, which scores above this.

const SCORE := 0.5
## It slows to a walk within this of the door, m, and stands within STAND of it.
const NEAR := 30.0
const STAND := 3.5
const WALK := 0.45

func _init() -> void:
	min_time = 2.0

func score(ctx: NpcContext) -> float:
	if not ctx.extra.has(&"march_to") or ctx.need(&"fear") >= AFRAID:
		return 0.0
	return SCORE

func think(ctx: NpcContext) -> Intent:
	var to: Vector3 = ctx.extra[&"march_to"]
	var d := flat_distance(ctx.position, to)
	if d <= STAND:
		return Intent.idle(&"stalk").facing(to)
	return Intent.go(to, RUN if d > NEAR else WALK, &"stalk").facing(to)
