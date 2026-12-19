class_name KrampusSite
extends KindlDeerSite

## One Krampus pack's ground on Kindl (docs/superpowers/specs/2026-12-17-krampus-design.md §5, §6): the
## deer's own site (a tangent frame at the pack's middle, the moon's ground in it, where one may stand)
## with what a pack of hunters asks of its place: a circuit to prowl, where the pack last saw you (any
## one's sight is all of theirs; so is a shot that hurt one), a spot to circle you from and a side to
## close on, and what a dead one leaves (its belt bell) and does to the others (they fear).
## Everything here is site-local; nothing holds an engine position.

## The pack prowls within this of its middle, m, and goes about this far at a time.
const CIRCUIT := 170.0
const LEG := Vector2(35.0, 90.0)
## This pack's own circuit, m: CIRCUIT, or less for a pack placed near the village (KrampusPacks.placed).
var circuit := CIRCUIT
## The pack remembers where it saw you this long, s.
const SEEN_FOR := 7.0
## A packmate's death frightens the rest by this much, 0-1.
const FALL_FEAR := 0.45
## How many bells a stalker leaves.
const BELLS := 1

var _seen: Variant = null
var _seen_at := -1000.0
var _hunt_since := -1000.0
var _now := 0.0

## Who `record` is: a Krampus has no model of its own to pick.
func person(_record: NpcRecord) -> Dictionary:
	return {}

## A spot to prowl to from `near`: 35-90 m off, open ground, never past the circuit; a salt picks it.
func prowl_spot(near: Vector3, salt: int) -> Vector3:
	var here := flat(near)
	var rng := RandomNumberGenerator.new()
	rng.seed = salt
	for k in 10:
		var p := here + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(LEG.x, LEG.y)
		if p.length() <= circuit and open(p):
			return ground(p)
	# none found: back toward the middle
	var home := here * 0.5
	return ground(home) if open(home) else near

## A spot `dist` m from `target` on the bearing `bearing` (radians, about it), or the nearest open one
## along the line to it: where a stalker circles or closes from.
func ring_spot(target: Vector3, bearing: float, dist: float) -> Vector3:
	var t := flat(target)
	for scale: float in [1.0, 0.8, 0.6, 1.25]:
		var p := t + Vector2.from_angle(bearing) * dist * scale
		if open(p):
			return ground(p)
	return target

## The pack saw you at `at` (site-local): a hunt begins if it was not already on one.
func sighted(at: Vector3, time: float) -> void:
	if _seen == null or time - _seen_at > SEEN_FOR:
		_hunt_since = time
	_seen = at
	_seen_at = time

## Where the pack last saw you, or null once it has been SEEN_FOR s.
func pack_sees(time: float) -> Variant:
	return _seen if _seen != null and time - _seen_at <= SEEN_FOR else null

## What a stalker asks of the place: the deer's (the pack's spots, open ground, mates) and the pack's.
func fill(ctx: NpcContext, npc: Npc) -> void:
	super.fill(ctx, npc)
	_now = ctx.time
	ctx.extra[&"prowl_spot"] = prowl_spot
	ctx.extra[&"ring_spot"] = ring_spot
	var inverse := frame().affine_inverse()
	var slot := 0
	var mates := 0
	for other: Npc in _herd(npc):
		if not is_instance_valid(other) or other.is_dead():
			continue
		mates += 1
		if other == npc:
			slot = mates - 1
		if other.last_context != null and other.last_context.player != null:
			sighted(other.last_context.player, ctx.time)
	if ctx.player != null:
		sighted(ctx.player, ctx.time)
	ctx.extra[&"pack_slot"] = slot
	ctx.extra[&"pack_size"] = maxi(mates, 1)
	var sees: Variant = pack_sees(ctx.time)
	if sees != null:
		ctx.extra[&"pack_sees"] = sees
		ctx.extra[&"hunt_for"] = ctx.time - _hunt_since

## A wound that took health tells the pack where it came from: the shooter.
func wounded(npc: Npc, hit: Hit, _taken: float) -> void:
	if is_instance_valid(hit.source) and hit.source is Node3D:
		sighted(frame().affine_inverse() * (hit.source as Node3D).global_position, _now)

## A stalker dies: it leaves its belt bell where it fell, and the pack is afraid.
func died(npc: Npc) -> void:
	for other: Npc in _herd(npc):
		if is_instance_valid(other) and other != npc and not other.is_dead() and other.brain != null \
				and other.brain.needs.has(&"fear"):
			other.brain.needs[&"fear"] = clampf(other.brain.needs[&"fear"] + FALL_FEAR, 0.0, 1.0)
	if drop.is_valid():
		drop.call(&"bell", npc.global_position + npc.global_basis.y * 0.1, npc.global_basis.y.normalized(), BELLS)
