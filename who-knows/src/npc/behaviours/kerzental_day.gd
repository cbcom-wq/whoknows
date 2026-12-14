extends Behaviour

## A Kerzental person's day, as the base has it (docs/superpowers/specs/
## 2026-12-13-kerzental-people-design.md §5): a walker goes round the market tree on their ring, a
## stander keeps their spot in the square facing who they talk to, doing what their entry says
## (KerzentalLook plays it). The days of the inn, the shops and the church come later.

## Walking, as a fraction of the species' top speed: a walk, a walk with a load, a child's run.
const PACES := {&"walk": 0.35, &"carry": 0.22, &"jog": 0.9}
## A walker heads for a point this far ahead on their ring, rad.
const AHEAD := 0.45
const ARRIVED := 0.3

func _init() -> void:
	min_time = 2.0

func score(ctx: NpcContext) -> float:
	var p: Dictionary = ctx.extra.get(&"person", {})
	return 0.5 if ctx.extra.get(&"town") != null and not p.is_empty() else 0.0

func think(ctx: NpcContext) -> Intent:
	var p: Dictionary = ctx.extra[&"person"]
	if p.has("ring"):
		return _walk(ctx, p)
	var s: Array = p["spot"]
	var at := Vector3(float(s[0]), ctx.position.y, -float(s[1]))
	if flat_distance(ctx.position, at) > ARRIVED:
		return Intent.go(at, PACES[&"walk"])
	var face := KerzentalCast.facing(p)
	var i := Intent.idle(p.get("action", &""))
	if face != Vector2.ZERO:
		i.facing(Vector3(at.x + face.x, at.y, at.z - face.y))
	return i

## On from where they are round their ring, in the way they go.
func _walk(ctx: NpcContext, p: Dictionary) -> Intent:
	var ring: Array = p["ring"]
	var way := float(ring[2])
	var here := Vector2(ctx.position.x, -ctx.position.z) - KerzentalCast.TREE
	var bearing := rad_to_deg(atan2(here.x, here.y)) + way * rad_to_deg(AHEAD)
	var to := KerzentalCast.ring_point(float(ring[0]), bearing)
	var pace: StringName = p.get("pace", &"walk")
	return Intent.go(Vector3(to.x, ctx.position.y, -to.y), PACES.get(pace, 0.35), &"carry" if pace == &"carry" else &"")
