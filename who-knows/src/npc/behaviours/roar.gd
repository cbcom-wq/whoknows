extends KrampusHunt

## A pack's first sight of you (docs/superpowers/specs/2026-12-17-krampus-design.md §5): each stalker
## stops and roars, the clip `Roar`, and so is known to be hunting. Once a minute at most.

const LASTS := 2.4
const AGAIN := 60.0
const WITHIN := 45.0

var _last := -1000.0

func _init() -> void:
	min_time = LASTS

func score(ctx: NpcContext) -> float:
	var t: Variant = target(ctx)
	if t == null or ctx.need(&"fear") >= AFRAID or ctx.time - _last < AGAIN:
		return 0.0
	if hunt_for(ctx) > 1.5 or flat_distance(ctx.position, t) > WITHIN:
		return 0.0
	return 0.8

func start(ctx: NpcContext) -> void:
	super(ctx)
	_last = ctx.time

func think(ctx: NpcContext) -> Intent:
	var i := Intent.idle(&"roar")
	var t: Variant = target(ctx)
	if t != null:
		i.face = t
	return i

func done(ctx: NpcContext) -> bool:
	return running(ctx) >= LASTS
