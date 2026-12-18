extends Behaviour

## A deer that has seen you but is not yet frightened (docs/superpowers/specs/2026-12-13-kindl-wildlife-
## design.md §5): it stops grazing, lifts its head and watches you, turning to keep you in front of it,
## until you go or come close enough to make it run (bolt). You can hold still and wait for it to
## settle, or creep closer; walk at it and it goes. This is what makes a hunt a stalk.

## It notices you from this far, m, if you move, and if you stand still.
const WATCH_MOVING := 65.0
const WATCH_STILL := 40.0
## Stays alert this long after it last saw you, s.
const MEMORY := 4.0
const SCORE := 0.55

func _init() -> void:
	reflex = true
	threshold = 0.5
	min_time = 3.0

func score(ctx: NpcContext) -> float:
	var at: Variant = player_at(ctx, MEMORY)
	if at == null:
		return 0.0
	var reach := WATCH_MOVING if ctx.player_moving else WATCH_STILL
	if ctx.player == null:
		# only remembered: it stays alert a moment, whatever the reach
		return SCORE
	return SCORE if flat_distance(ctx.position, at) <= reach else 0.0

func think(ctx: NpcContext) -> Intent:
	var at: Variant = player_at(ctx, MEMORY)
	var i := Intent.idle(&"alert")
	if at != null:
		i.face = at
	return i

func done(ctx: NpcContext) -> bool:
	return running(ctx) >= min_time and score(ctx) <= 0.0
