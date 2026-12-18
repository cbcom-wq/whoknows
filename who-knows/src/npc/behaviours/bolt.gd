extends Behaviour

## A deer runs (docs/superpowers/specs/2026-12-13-kindl-wildlife-design.md §5): hit, or startled by you
## close, by a shot, or by a herd mate bolting that it sees. It gallops straight away from the thing,
## a little off the line so a herd fans out, 70-130 m over open ground, then stops where it is and
## stands alert. How close you may come before it runs depends on how you move: BOLT_MOVING m when you
## walk or run, BOLT_STILL m when you stand or creep (a crouch is under Perception.MOVED).

const SPEED := 1.0
## You startle it within this, m, moving, and standing still.
const BOLT_MOVING := 28.0
const BOLT_STILL := 12.0
## A shot or a mate's bolt it noticed this lately starts a run, s.
const FRESH := 0.6
const FAN := deg_to_rad(35.0)
const RUN := Vector2(70.0, 130.0)
## Stops this near its goal, m, and runs at most this long, s.
const ARRIVED := 3.0
const LASTS := 14.0

var _to: Variant = null

func _init() -> void:
	reflex = true
	threshold = 0.6
	min_time = 4.0

## How near `ctx`'s player must be to startle: BOLT_MOVING or BOLT_STILL.
static func startle_distance(ctx: NpcContext) -> float:
	return BOLT_MOVING if ctx.player_moving else BOLT_STILL

func score(ctx: NpcContext) -> float:
	var s := 0.0
	if float(ctx.extra.get(&"hurt_ago", INF)) < FRESH:
		s = 1.0
	if ctx.player != null and flat_distance(ctx.position, ctx.player) < startle_distance(ctx):
		s = maxf(s, 0.9)
	for kind in [Perception.MATE_BOLTED, Stimulus.SOUND, Stimulus.TOUCH]:
		var p := ctx.recent(kind, FRESH)
		if p != null:
			s = maxf(s, 0.8 * p.sure)
	# a scared deer that sees you at all keeps its distance
	if ctx.player != null and ctx.need(&"fear") > 0.6:
		s = maxf(s, 0.75)
	return s

func start(ctx: NpcContext) -> void:
	super(ctx)
	var source := ctx.position - ctx.forward
	var strongest := 0.0
	if ctx.player != null:
		source = ctx.player
		strongest = 1.0
	for kind in [Stimulus.TOUCH, Stimulus.SOUND, Perception.MATE_BOLTED]:
		var p := ctx.recent(kind, FRESH * 2.0)
		if p != null and p.sure > strongest:
			strongest = p.sure
			source = p.where
	var away := ctx.position - source
	away -= ctx.up * away.dot(ctx.up)
	if away.length() < 0.01:
		away = ctx.forward
	var seed := ctx.record.seed if ctx.record != null else 0
	var turn := (float(seed % 1000) / 999.0 * 2.0 - 1.0) * FAN
	away = away.normalized().rotated(ctx.up, turn)
	var run := lerpf(RUN.x, RUN.y, float((seed >> 10) % 1000) / 999.0)
	if ctx.extra.has(&"flee_spot"):
		_to = (ctx.extra[&"flee_spot"] as Callable).call(ctx.position, away, run)
	else:
		_to = ctx.position + away * run
	ctx.raise(&"fear", 0.6)

func think(_ctx: NpcContext) -> Intent:
	return Intent.go(_to, SPEED, &"bolt")

func done(ctx: NpcContext) -> bool:
	return running(ctx) >= LASTS or (_to != null and flat_distance(ctx.position, _to) < ARRIVED)
