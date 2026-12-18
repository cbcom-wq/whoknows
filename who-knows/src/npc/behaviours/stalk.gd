extends KrampusHunt

## A Krampus shadows what it hunts (docs/superpowers/specs/2026-12-17-krampus-design.md §5): it keeps
## to a ring ORBIT m off, circling a little each think, never straight in, until it has its nerve
## (its pack has hunted for nerve() s and it is within RING_RANGE), when ring_in takes over. A hunted
## one that runs gets chased: beyond CATCH_UP m it runs.

## How far it moves round the ring each think, radians.
const CIRCLE := 0.35

func _init() -> void:
	min_time = 1.0

func score(ctx: NpcContext) -> float:
	var t: Variant = target(ctx)
	if t == null or ctx.need(&"fear") >= AFRAID or ctx.extra.has(&"prey"):
		return 0.0
	var d := flat_distance(ctx.position, t)
	if d <= CLAW_RANGE + 3.0:
		return 0.0
	if d <= RING_RANGE and hunt_for(ctx) >= nerve(ctx):
		return 0.0
	return 0.6

func think(ctx: NpcContext) -> Intent:
	var t: Variant = target(ctx)
	if t == null or not ctx.extra.has(&"ring_spot"):
		return Intent.idle()
	var d := flat_distance(ctx.position, t)
	var side := 1.0 if (ctx.extra.get(&"pack_slot", 0) as int) % 2 == 0 else -1.0
	var b := bearing(t, ctx.position) + side * CIRCLE
	var spot: Vector3 = (ctx.extra[&"ring_spot"] as Callable).call(t, b, ORBIT)
	var pace := RUN if d > CATCH_UP else STALK
	return Intent.go(spot, pace, &"stalk").facing(t)
