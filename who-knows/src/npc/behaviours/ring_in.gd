extends KrampusHunt

## The pack closes (docs/superpowers/specs/2026-12-17-krampus-design.md §5): once it has its nerve and is
## within RING_RANGE, each stalker takes its own side, an equal share of the way round, and walks in to
## CLOSE m, so what they hunt is surrounded and every one of them is the one it sees last. From CLOSE
## m, lunge takes over.

func _init() -> void:
	min_time = 1.0

func score(ctx: NpcContext) -> float:
	var t: Variant = target(ctx)
	if t == null or ctx.need(&"fear") >= AFRAID:
		return 0.0
	var d := flat_distance(ctx.position, t)
	if ctx.extra.has(&"prey"):
		return 0.7
	if d > RING_RANGE or hunt_for(ctx) < nerve(ctx):
		return 0.0
	return 0.7

func think(ctx: NpcContext) -> Intent:
	var t: Variant = target(ctx)
	if t == null or not ctx.extra.has(&"ring_spot"):
		return Intent.idle()
	if ctx.extra.has(&"prey"):
		# a villager running for the inn is not circled: it is run down
		return Intent.go(t, RUN, &"ring").facing(t)
	var size := maxi(int(ctx.extra.get(&"pack_size", 1)), 1)
	var slot := int(ctx.extra.get(&"pack_slot", 0))
	# the first slot comes from the way the pack already stands; the rest are spaced round
	var seed := ctx.record.seed if ctx.record != null else 0
	var b := float(seed % 628) / 100.0 + TAU * float(slot) / float(size)
	var spot: Vector3 = (ctx.extra[&"ring_spot"] as Callable).call(t, b, CLOSE)
	return Intent.go(spot, RING, &"ring").facing(t)
