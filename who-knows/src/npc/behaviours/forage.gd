extends Behaviour

## A deer's day (docs/superpowers/specs/2026-12-13-kindl-wildlife-design.md §5): it walks to a new
## spot a few metres off and grazes there with its head down, then does it again, each deer on its own
## time, drifting about its herd's middle and never far from it. The default when nothing frightens it;
## every reflex (alert, bolt) pre-empts it.

## Walking pace as a share of top speed (about 1.1 m/s).
const WALK := 0.1
## How long it grazes at each spot, s.
const GRAZE := Vector2(7.0, 16.0)
## It is there within this of its spot, m.
const THERE := 1.5
## A deer this far from its herd's middle walks back toward it.
const STRAYED := 35.0
## Gives up reaching a spot after this long, s.
const MOST_WALK := 30.0

var _to: Variant = null
var _graze_until := 0.0
var _walked := 0.0
var _rng := RandomNumberGenerator.new()

func _init() -> void:
	min_time = 4.0

func score(ctx: NpcContext) -> float:
	return 0.4 * (1.0 - ctx.need(&"fear"))

func start(ctx: NpcContext) -> void:
	super(ctx)
	_rng.seed = (ctx.record.seed if ctx.record != null else 0) + int(ctx.time * 10.0)
	_to = null
	_graze_until = 0.0
	_walked = 0.0
	if not ctx.extra.has(&"wander_spot"):
		return
	var from := ctx.position
	var middle: Variant = _middle(ctx)
	# A deer that has strayed goes back toward its mates; else it goes about a short way.
	if middle != null and flat_distance(from, middle) > STRAYED:
		_to = (ctx.extra[&"wander_spot"] as Callable).call(middle, _rng.randi())
	elif _rng.randf() < 0.8:
		_to = (ctx.extra[&"wander_spot"] as Callable).call(from, _rng.randi())
	if _to != null and flat_distance(from, _to) < THERE:
		_to = null

func think(ctx: NpcContext) -> Intent:
	if _to != null:
		_walked += ctx.dt
		if flat_distance(ctx.position, _to) > THERE and _walked < MOST_WALK:
			return Intent.go(_to, WALK)
		_to = null
	if _graze_until <= 0.0:
		_graze_until = ctx.time + _rng.randf_range(GRAZE.x, GRAZE.y)
	return Intent.idle(&"graze")

func done(ctx: NpcContext) -> bool:
	return _to == null and _graze_until > 0.0 and ctx.time >= _graze_until

## The middle of its mates, or null with none.
static func _middle(ctx: NpcContext) -> Variant:
	if ctx.mates.is_empty():
		return null
	var sum := Vector3.ZERO
	for m: Vector3 in ctx.mates:
		sum += m
	return sum / float(ctx.mates.size())
