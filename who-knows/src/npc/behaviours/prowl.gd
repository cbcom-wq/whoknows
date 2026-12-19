extends KrampusHunt

## A Krampus pack's ordinary hours (docs/superpowers/specs/2026-12-17-krampus-design.md §5): it walks to
## a spot 35-90 m off within its pack's circuit, stands a while there watching the trees, and goes on.
## Each stalker on its own time, so a pack drifts about the forest together without keeping step.
## Every reflex, and stalking, pre-empt it.

const WATCH := Vector2(3.0, 8.0)
const THERE := 1.5
const MOST_WALK := 60.0

var _to: Variant = null
var _watch_until := 0.0
var _walked := 0.0
var _face: Variant = null
var _rng := RandomNumberGenerator.new()

func _init() -> void:
	min_time = 4.0

func score(ctx: NpcContext) -> float:
	return 0.3 * (1.0 - ctx.need(&"fear"))

func start(ctx: NpcContext) -> void:
	super(ctx)
	_rng.seed = (ctx.record.seed if ctx.record != null else 0) + int(ctx.time * 10.0)
	_to = null
	_walked = 0.0
	_watch_until = 0.0
	_face = null
	if ctx.extra.has(&"prowl_spot"):
		_to = (ctx.extra[&"prowl_spot"] as Callable).call(ctx.position, _rng.randi())
		if flat_distance(ctx.position, _to) < THERE:
			_to = null

func think(ctx: NpcContext) -> Intent:
	if _to != null:
		_walked += ctx.dt
		if flat_distance(ctx.position, _to) > THERE and _walked < MOST_WALK:
			return Intent.go(_to, PROWL, &"prowl")
		_to = null
	if _watch_until <= 0.0:
		_watch_until = ctx.time + _rng.randf_range(WATCH.x, WATCH.y)
		var way := _rng.randf() * TAU
		_face = ctx.position + Vector3(cos(way), 0.0, sin(way)) * 10.0
	return Intent.idle().facing(_face)

func done(ctx: NpcContext) -> bool:
	return _to == null and _watch_until > 0.0 and ctx.time >= _watch_until
