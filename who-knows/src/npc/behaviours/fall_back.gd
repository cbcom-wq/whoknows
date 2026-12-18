extends KrampusHunt

## A Krampus gives ground (docs/superpowers/specs/2026-12-17-krampus-design.md §5): hurt, or a packmate
## dead, its fear rises (KrampusSite.FALL_FEAR); over AFRAID it backs off 20 m from what it hunts, walking
## and watching, and goes on hunting only when its fear has fallen to CALM. It never flees for good.

const SCORE := 0.85
const BACK := 20.0
const ARRIVED := 3.0

var _to: Variant = null

func _init() -> void:
	reflex = true
	threshold = 0.6
	min_time = 3.0

func score(ctx: NpcContext) -> float:
	return SCORE if ctx.need(&"fear") >= AFRAID and target(ctx) != null else 0.0

func start(ctx: NpcContext) -> void:
	super(ctx)
	var t: Variant = target(ctx)
	var from: Vector3 = t if t != null else ctx.position - ctx.forward
	var away := ctx.position - from
	away -= ctx.up * away.dot(ctx.up)
	if away.length() < 0.01:
		away = ctx.forward
	away = away.normalized()
	if ctx.extra.has(&"flee_spot"):
		_to = (ctx.extra[&"flee_spot"] as Callable).call(ctx.position, away, BACK)
	else:
		_to = ctx.position + away * BACK

func think(ctx: NpcContext) -> Intent:
	var i: Intent
	if _to != null and flat_distance(ctx.position, _to) > ARRIVED:
		i = Intent.go(_to, STALK, &"fall_back")
	else:
		i = Intent.idle()
	var t: Variant = target(ctx)
	if t != null:
		i.face = t
	return i

func done(ctx: NpcContext) -> bool:
	return running(ctx) >= min_time and ctx.need(&"fear") <= CALM
