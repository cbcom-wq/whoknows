class_name CanyonGrove
extends RefCounted

## Palms along a desert canyon's green floor
## (docs/superpowers/specs/2026-11-19-wadis-land-design.md §9.1): clusters of
## palms (OasisLooks' palms, PlaceField's `palms` key) a few hundred metres apart
## down the canyon's path, thicker where the floor is wider, none where the floor
## is too narrow to stand a cluster clear of its walls, and none in the sea, a wild
## oasis, a kept disc or near the lab's site. Each cluster is a generated place with
## no beacon. They add no terrain stamps: a palm stands on the ground's own height.
## Pure: every roll is the canyon's own, so it is the same every visit and on every
## thread, and it reads the plan only (shapes.canyon_parts_at is safe from any thread).
##
## There are no reed pieces yet: PlaceField has no reed key, and the green under the
## palms is the floor's own grass (CoverField).

## A cluster every GROVE_EVERY.x to .y metres along the path (drawn each time); one
## that finds the floor too narrow, wet or taken is tried again GROVE_RETRY metres on.
const GROVE_EVERY := Vector2(250.0, 600.0)
const GROVE_RETRY := 100.0
## The floor's half width, metres, a cluster's middle needs at least.
const GROVE_MIN_HALF := 15.0
## Palms in a cluster: GROVE_PALMS.x on the narrowest floor allowed, .y on one
## GROVE_WIDE half width, plus or minus one, kept within the range.
const GROVE_PALMS := Vector2i(3, 8)
const GROVE_WIDE := 150.0
## A cluster reaches GROVE_ALONG metres along the canyon either way of its middle
## and across it as far as the floor lets it, at most GROVE_ACROSS either side.
const GROVE_ALONG := 22.0
const GROVE_ACROSS := 26.0
## A palm stands at least GROVE_WALL metres from the floor's edge (more than the
## sand strip at the walls' foot), GROVE_APART from another, and a floor's height at
## least GROVE_DRY over the sea. It is left out after GROVE_TRIES draws that fail.
const GROVE_WALL := 6.0
const GROVE_APART := 3.0
const GROVE_DRY := 0.9
const GROVE_TRIES := 10
## Only a floor lower than this over the sea has its ground read (_stands): detail lifts
## or lowers a floor by a metre or two, so higher up it is green and dry for certain.
const GROVE_LOOK := 12.0
## Clear of a wild oasis's floor by GROVE_CLEAR, and of a kept disc's blend likewise.
const GROVE_CLEAR := 20.0
## A cluster's palms stand within this of its middle, so its middle keeps clear of those
## by GROVE_CLEAR plus this and no palm is looked at again.
const GROVE_REACH := 50.0
## A grove is built when the focus is this near, m (PlaceDesign.load_within): there are
## hundreds, so far fewer than the oases' 8 km, or flying a canyon builds too many.
const LOAD_WITHIN := 1200.0

## The groves of canyon number `canyon` of `plan`, made from world seed
## `world_seed`, from head to mouth: [{"place": PlaceDesign (id `grove_<canyon>_<n>`,
## no beacon, its layout generated), "layout": Dictionary (`palms`, [east, north]
## metres each in the place's frame), "canyon": int}]. Reads the plan after
## WorldPlan has made its wild oases. With a `terrain` (one of the caller's own, of
## the plan as it stands), each palm's ground is read as well, so none stands on a
## waterline's wet sand where the floor runs down to the sea.
static func make(plan: WorldPlan, canyon: int, world_seed: int, terrain: WorldTerrain = null) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var rng := WorldSeed.rng(WorldSeed.sub(world_seed, &"canyon_grove"), StringName("c%d" % canyon))
	var c: Dictionary = plan.shapes.canyons[canyon]
	var path: PackedVector3Array = c.path
	var half: PackedFloat32Array = c.half_floor
	var bed: PackedFloat32Array = c.floor
	var radius := plan.shapes.radius_m
	var next := rng.randf_range(GROVE_EVERY.x, GROVE_EVERY.y)
	var walked := 0.0
	for s in path.size() - 1:
		var a := path[s]
		var b := path[s + 1]
		var length := a.angle_to(b) * radius
		while next <= walked + length:
			var t := (next - walked) / length if length > 0.0 else 0.0
			var w := lerpf(half[s], half[s + 1], t)
			var f := lerpf(bed[s], bed[s + 1], t)
			var at := a.lerp(b, t).normalized()
			if w >= GROVE_MIN_HALF and _open(plan, at, f, GROVE_REACH):
				var tangent := (b - a).normalized()
				var made := _cluster(plan, terrain, rng, canyon, out.size(), at, tangent, w)
				if not made.is_empty():
					out.append(made)
					next += rng.randf_range(GROVE_EVERY.x, GROVE_EVERY.y)
					continue
			next += GROVE_RETRY
		walked += length
	return out

## Whether a floor `floor_h` metres over the radius is GROVE_DRY or more over the sea.
static func _dry(plan: WorldPlan, floor_h: float) -> bool:
	return plan.sea_level == -INF or floor_h >= plan.sea_level + GROVE_DRY

## Whether a floor at `d`, `floor_h` metres over the radius, is dry and clear of the
## wild oases' floors, the kept discs and, by WorldPlan.LAB_GROVE_CLEAR, the lab's
## site (its ground stays bare rock and sand: the smaller WADIS spec §7).
static func _open(plan: WorldPlan, d: Vector3, floor_h: float, reach := 0.0) -> bool:
	if not _dry(plan, floor_h):
		return false
	var radius := plan.shapes.radius_m
	var lab := plan.lab_site
	if lab != null and d.angle_to(lab.dir) * radius < lab.radius + WorldPlan.LAB_GROVE_CLEAR + reach:
		return false
	for o: Dictionary in plan.wild:
		var stamps: Array[TerrainStamp] = o["stamps"]
		var near: float = stamps[0].radius + WildOasis.FLOOR_EDGE + GROVE_CLEAR + reach
		if d.angle_to((o["place"] as PlaceDesign).dir()) * radius < near:
			return false
	for k in plan._keep_dirs.size():
		var near: float = plan._keep_radius[k] + plan._keep_blend[k] + GROVE_CLEAR + reach
		if d.angle_to(plan._keep_dirs[k]) * radius < near:
			return false
	return true

## Whether a palm may stand at `d`: the floor's own green or its sand, not the wet
## sand of a waterline nor the sea.
static func _stands(terrain: WorldTerrain, d: Vector3) -> bool:
	var ground := terrain.ground_at(d, 0.0)
	return ground == WorldTerrain.CANYON_GREEN or (ground == &"ground_low" and terrain.dry_enough(d))

## One cluster at path point `at` (heading `tangent`, floor half width `w`), or {} if
## fewer than GROVE_PALMS.x palms found room.
static func _cluster(plan: WorldPlan, terrain: WorldTerrain, rng: RandomNumberGenerator, canyon: int, n: int, at: Vector3,
		tangent: Vector3, w: float) -> Dictionary:
	var place := PlaceDesign.new()
	place.id = StringName("grove_%d_%d" % [canyon, n])
	place.lat = rad_to_deg(asin(clampf(at.y, -1.0, 1.0)))
	place.lon = rad_to_deg(atan2(-at.z, at.x))
	place.heading = 0.0
	place.beacon = false
	place.load_within = LOAD_WITHIN
	var radius := plan.shapes.radius_m
	var frame := place.frame()
	var across_dir := at.cross(tangent).normalized()
	var width := clampf((w - GROVE_MIN_HALF) / (GROVE_WIDE - GROVE_MIN_HALF), 0.0, 1.0)
	var count := clampi(roundi(lerpf(GROVE_PALMS.x, GROVE_PALMS.y, width)) + rng.randi_range(-1, 1),
		GROVE_PALMS.x, GROVE_PALMS.y)
	var reach_across := minf(w - GROVE_WALL, GROVE_ACROSS)
	var palms := []
	for i in count:
		for tries in GROVE_TRIES:
			var along := rng.randf_range(-GROVE_ALONG, GROVE_ALONG)
			var across := rng.randf_range(-reach_across, reach_across)
			var offset := tangent * along + across_dir * across
			var east := offset.dot(frame.x)
			var north := -offset.dot(frame.z)
			var spot := Vector2(east, north)
			var crowded := false
			for p: Array in palms:
				if spot.distance_to(Vector2(p[0], p[1])) < GROVE_APART:
					crowded = true
					break
			if crowded:
				continue
			var offset_m := frame * Vector3(east, 0.0, -north)
			var angle := offset_m.length() / radius
			var d := (at * cos(angle) + offset_m.normalized() * sin(angle)).normalized()
			var parts := plan.shapes.canyon_parts_at(d, plan.map.cell_of_number(d))
			if parts.x == INF or parts.x > parts.y - GROVE_WALL or not _dry(plan, parts.z):
				continue
			if terrain != null and parts.z < plan.sea_level + GROVE_LOOK and not _stands(terrain, d):
				continue
			palms.append([east, north])
			break
	if palms.size() < GROVE_PALMS.x:
		return {}
	var layout := {"palms": palms}
	place.generated_layout = layout
	return {"place": place, "layout": layout, "canyon": canyon}
