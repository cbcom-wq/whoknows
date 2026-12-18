class_name KrampusHunt
extends Behaviour

## What the Krampus behaviours share (docs/superpowers/specs/2026-12-17-krampus-design.md §5): who they
## hunt and how far, and their pace. A pack hunts as one: the target is the player in sight, or where
## any packmate last saw them (KrampusSite.pack_sees), so a pack that has seen you keeps hunting
## you for a few seconds after you step behind the trees.

## Where each pace goes, as a share of top speed (6 m/s): a prowl is 1.5 m/s, a stalk 2.4, a run 5.7.
const PROWL := 0.25
const STALK := 0.4
const RING := 0.55
const RUN := 0.95
## Past this the pack runs to catch up, m.
const CATCH_UP := 36.0
## The stalk circles at this range, m; the pack closes within RING_RANGE once it has its nerve.
const ORBIT := 22.0
const RING_RANGE := 26.0
## Each closes to this, m, from its own side.
const CLOSE := 7.0
## It springs from within this, m, and claws within CLAW_RANGE (flat; its reach is 2.6 m from its middle).
const LUNGE_FROM := 8.5
const LUNGE_MIN := 2.6
const CLAW_RANGE := 2.0
## Fear over this makes it fall back, and under CALM it stops.
const AFRAID := 0.6
const CALM := 0.35

## Whom it hunts: a villager caught outside (the siege site's `prey`), else you if it sees you, else where its pack last
## saw one of them; null with nobody.
static func target(ctx: NpcContext) -> Variant:
	var prey: Variant = ctx.extra.get(&"prey", null)
	if prey != null:
		return prey
	if ctx.player != null:
		return ctx.player
	return ctx.extra.get(&"pack_sees", null)

## Who it can strike or spring at now: its prey, else you in sight; null with neither.
static func quarry(ctx: NpcContext) -> Variant:
	var prey: Variant = ctx.extra.get(&"prey", null)
	return prey if prey != null else ctx.player

## How long it waits to see where the pack stands before closing, s: its own, 3 to 9.
static func nerve(ctx: NpcContext) -> float:
	if ctx.extra.has(&"prey"):
		return 0.0
	var seed := ctx.record.seed if ctx.record != null else 0
	return 3.0 + 6.0 * float(seed % 1000) / 999.0

## How long the pack has been hunting, s (0 with no hunt).
static func hunt_for(ctx: NpcContext) -> float:
	return float(ctx.extra.get(&"hunt_for", 0.0))

## The bearing, radians in [east, north], of `from` as seen from `about`.
static func bearing(about: Vector3, from: Vector3) -> float:
	return atan2(-(from.z - about.z), from.x - about.x)

## True when it hunts someone it can use (its fear is low enough to face them).
static func hunting(ctx: NpcContext) -> bool:
	return target(ctx) != null and ctx.need(&"fear") < AFRAID
