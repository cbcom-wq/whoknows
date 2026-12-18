extends KrampusHunt

## A Krampus springs (docs/superpowers/specs/2026-12-17-krampus-design.md §5): from LUNGE_FROM m, with
## you in sight, it crouches CROUCH s (the clip `Lunge` shows it) and leaps through where you stood at
## the end of it, SPRING s at LEAP times its top speed, about 5 m. A wound while it springs breaks it
## (it staggers), and it will not spring again for AGAIN s. A reflex: nothing holds a Krampus from it.

const CROUCH := 0.9
const SPRING := 0.55
const LEAP := 1.45
const AGAIN := 5.0
const SCORE := 0.9

var _last := -1000.0
var _aim: Variant = null

func _init() -> void:
	reflex = true
	threshold = 0.7
	min_time = CROUCH + SPRING

func score(ctx: NpcContext) -> float:
	var q: Variant = quarry(ctx)
	if q == null or ctx.need(&"fear") >= AFRAID or ctx.time - _last < AGAIN:
		return 0.0
	var d := flat_distance(ctx.position, q)
	if d > LUNGE_FROM or d < LUNGE_MIN or hunt_for(ctx) < 1.5:
		return 0.0
	return SCORE

func start(ctx: NpcContext) -> void:
	super(ctx)
	_last = ctx.time
	_aim = null

func think(ctx: NpcContext) -> Intent:
	var t: Variant = target(ctx)
	var at := running(ctx)
	if at < CROUCH:
		var crouch := Intent.idle(&"lunge")
		if t != null:
			crouch.face = t
		return crouch
	if _aim == null:
		var to: Vector3 = t if t != null else ctx.position + ctx.forward * 4.0
		var way := to - ctx.position
		way -= ctx.up * way.dot(ctx.up)
		_aim = to + way.normalized() * 1.0 if way.length() > 0.01 else to
	return Intent.go(_aim, LEAP, &"lunge")

func done(ctx: NpcContext) -> bool:
	if running(ctx) >= CROUCH + SPRING:
		return true
	# a wound after it has begun breaks it
	return running(ctx) > 0.3 and float(ctx.extra.get(&"hurt_ago", INF)) < 0.25
