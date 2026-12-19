extends KrampusHunt

## A Krampus rakes you (docs/superpowers/specs/2026-12-17-krampus-design.md §5): within CLAW_RANGE m of
## you and in sight it swings, the clip `Claw`, and the body delivers the bite (18 hp, a shove) a
## moment into the swing, once a SWING s. A reflex over lunge and fall_back.

const SWING := 1.1
const HITS_AT := 0.25
const SCORE := 0.95

var _next := -1000.0
var _bite_at := 0.0

func _init() -> void:
	reflex = true
	threshold = 0.8
	min_time = 0.6

func score(ctx: NpcContext) -> float:
	var q: Variant = quarry(ctx)
	if q == null:
		return 0.0
	return SCORE if flat_distance(ctx.position, q) <= CLAW_RANGE else 0.0

func start(ctx: NpcContext) -> void:
	super(ctx)
	_bite_at = 0.0

func think(ctx: NpcContext) -> Intent:
	var t: Variant = target(ctx)
	var i := Intent.idle(&"claw")
	if t != null:
		i.face = t
	if _bite_at > 0.0 and ctx.time >= _bite_at:
		_bite_at = 0.0
		i.action = &"bite"
	elif ctx.time >= _next:
		_next = ctx.time + SWING
		_bite_at = ctx.time + HITS_AT
		i.action = &"swipe"
	return i

func done(ctx: NpcContext) -> bool:
	return running(ctx) >= min_time and score(ctx) <= 0.0
