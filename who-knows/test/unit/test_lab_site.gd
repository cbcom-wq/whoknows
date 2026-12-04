extends GutTest

## The lab's site (smaller WADIS spec §7): on WADIS, by its own canyon, hidden from
## Wadoo's pad, a walk from Wadoo, and kept clear; and PlanReach, which sees and
## walks over the ground for it.

func _wadis() -> WorldRecipe:
	return SystemRecipe.from_seed(1337).body(&"p3").recipe

## Wadoo's pad: the middle of its &"pad" stamp.
func _pad(recipe: WorldRecipe) -> Vector3:
	for s: TerrainStamp in recipe.stamps:
		if s.id == &"pad":
			return s.centre.normalized()
	return Vector3.ZERO

## Metres from the head of `path`'s point nearest `d`.
func _along_of(path: PackedVector3Array, d: Vector3, radius: float) -> float:
	var best := INF
	var out := 0.0
	var walked := 0.0
	for s in path.size() - 1:
		var a := path[s]
		var ab := path[s + 1] - a
		var t := clampf((d - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var gap := d.angle_to((a + ab * t).normalized())
		var length := a.angle_to(path[s + 1]) * radius
		if gap < best:
			best = gap
			out = walked + t * length
		walked += length
	return out

## The point `metres` from `from` toward `to` (unit directions) on the great circle.
func _toward(from: Vector3, to: Vector3, metres: float, radius: float) -> Vector3:
	var way := (to - from * from.dot(to)).normalized()
	return (from * cos(metres / radius) + way * sin(metres / radius)).normalized()

## The wall stands LAB_WALL long and LAB_WALL_HEIGHT high over the floor at its
## foot, read off the ground as built; and the circle LAB_SKY across beside it is
## open floor: nothing in the plan stands over the floor there (a wall, a butte,
## a stamp).
func test_the_lab_site_has_its_wall_and_sky():
	var recipe := _wadis()
	var p := recipe.plan()
	var radius := recipe.radius_m
	var site := p.lab_site
	assert_not_null(site, "WADIS has the lab's site")
	if site == null:
		return
	assert_eq(site.kind, PlanSite.Kind.LAB)
	assert_true(p.sites.has(site), "it is one of the plan's sites")
	var length := site.wall_from.angle_to(site.wall_to) * radius
	gut.p("the lab's site: %.0f m from Wadoo, its wall %.0f m long and %.0f m high" % [
		site.dir.angle_to(recipe.pin_places[&"oasis"]) * radius, length, site.wall_height])
	assert_gte(length, 60.0)
	assert_gte(site.wall_height, 40.0)
	var t := WorldTerrain.new(recipe)
	var c: Dictionary = p.shapes.canyons[p.lab_canyon]
	# Out from the foot, away from the sky, the ground climbs 40 m over the foot
	# (within the walls' reach and a little past) at the wall's ends and middle.
	var reach: float = Array(c.rim).max() * WorldPlan.CANYON_WALL_RUN + 20.0
	for foot: Vector3 in [site.wall_from, site.dir, site.wall_to]:
		var away := _toward(site.sky_centre, foot, site.sky_centre.angle_to(foot) * radius + 1.0, radius)
		var top := -INF
		var m := 0.0
		while m <= reach:
			top = maxf(top, t.height_at(_toward(foot, away, m, radius)))
			m += 5.0
		assert_gte(top - t.height_at(foot), 40.0, "the wall stands 40 m over its foot")
	# The sky: every point within LAB_SKY / 2 of its middle is on the canyon's
	# floor, its ground no higher than the floor there and the ground's detail.
	var along := WorldPlan._along(c.path, radius)
	var at := _along_of(c.path, site.sky_centre, radius)
	var floor_h := maxf(PlanSites._at(along, c.floor, at - 0.5 * WorldPlan.LAB_SKY),
		PlanSites._at(along, c.floor, at + 0.5 * WorldPlan.LAB_SKY))
	var frame := SystemDesign.frame_at(site.sky_centre, 0.0)
	var highest := -INF
	for ring in range(0, 7):
		var r := ring * 0.5 * WorldPlan.LAB_SKY / 6.0
		for k in maxi(1, ring * 8):
			var a := TAU * k / maxi(1, ring * 8)
			var d := (site.sky_centre + (frame.x * sin(a) - frame.z * cos(a)) * (r / radius)).normalized()
			assert_eq(p.shapes.spur_rise(d, p.map.cell_number(d)), 0.0, "on no spur")
			highest = maxf(highest, t.height_at(d))
	gut.p("the sky's ground: at most %.1f m over the floor" % (highest - floor_h))
	assert_lte(highest, floor_h + 3.0, "nothing stands over the floor in the circle")

## The floor's centreline every 25 m for its first km, 1 m over the floor, is
## never in sight of an eye 1.6 m over Wadoo's pad: the ground hides it.
func test_the_lab_canyon_is_hidden_from_the_pad():
	var recipe := _wadis()
	var p := recipe.plan()
	if p.lab_canyon < 0:
		fail_test("no lab canyon")
		return
	var t := WorldTerrain.new(recipe)
	var pad := _pad(recipe)
	assert_ne(pad, Vector3.ZERO, "Wadoo's pad")
	var path: PackedVector3Array = p.shapes.canyons[p.lab_canyon].path
	var seen := 0
	for k in 41:
		if PlanReach.seen(t, pad, 1.6, PlanCanyons.path_at(path, k * 25.0, recipe.radius_m), 1.0):
			seen += 1
	assert_eq(seen, 0, "points of its first km in sight of the pad")

## From the edge of Wadoo's kept disc, on the bearing to the site, a walk on foot
## reaches the site's open floor, no more than 2.5 times the straight line.
func test_the_lab_is_a_walk_from_wadoo():
	var recipe := _wadis()
	var p := recipe.plan()
	var site := p.lab_site
	if site == null:
		fail_test("no lab site")
		return
	var radius := recipe.radius_m
	var wadoo: Vector3 = recipe.pin_places[&"oasis"]
	var keep: Dictionary = recipe.keeps[0]
	assert_lt(keep.dir.angle_to(wadoo) * radius, 1.0, "Wadoo's kept disc")
	var from := _toward(wadoo, site.sky_centre, keep.radius, radius)
	var t := WorldTerrain.new(recipe)
	var route := PlanReach.walk(t, from, site.sky_centre)
	assert_gt(route.size(), 1, "a walk")
	if route.size() < 2:
		return
	var walked := 0.0
	for k in range(1, route.size()):
		walked += route[k - 1].angle_to(route[k]) * radius
	var straight := from.angle_to(site.sky_centre) * radius
	gut.p("the walk: %.0f m for %.0f m straight (%.2f times)" % [walked, straight, walked / straight])
	assert_lte(walked, 2.5 * straight)
	assert_lt(route[-1].angle_to(site.sky_centre) * radius, PlanReach.WALK_GRID, "it ends at the site")

## Nothing is put down within LAB_CLEAR (100 m) of the site: no wild oasis, nor
## its palms and ruins (all within WildOasis.REACH of its middle), no boulder;
## and no canyon grove within LAB_GROVE_CLEAR (400 m).
func test_nothing_is_placed_within_100_m_of_the_lab():
	var recipe := _wadis()
	var p := recipe.plan()
	var site := p.lab_site
	if site == null:
		fail_test("no lab site")
		return
	var radius := recipe.radius_m
	var clear := site.radius + WorldPlan.LAB_CLEAR
	var off := func(d: Vector3) -> float: return d.angle_to(site.dir) * radius
	for o: Dictionary in p.wild:
		var place: PlaceDesign = o.place
		assert_gte(off.call(place.dir()), clear + WildOasis.REACH, "%s clear of the lab" % place.id)
		for palm: Array in o.layout.palms:
			assert_gte(off.call(place.local_dir(palm[0], palm[1], radius)), clear, "%s's palms" % place.id)
		for yard: Dictionary in o.layout.get("yards", []):
			for q: Array in yard.points:
				assert_gte(off.call(place.local_dir(q[0], q[1], radius)), clear, "%s's ruins" % place.id)
	var groves := 0
	for g: Dictionary in p.groves:
		var place: PlaceDesign = g.place
		assert_gte(off.call(place.dir()), site.radius + WorldPlan.LAB_GROVE_CLEAR, "%s clear of the lab" % place.id)
		for palm: Array in g.layout.palms:
			assert_gte(off.call(place.local_dir(palm[0], palm[1], radius)),
				site.radius + WorldPlan.LAB_GROVE_CLEAR, "%s's palms" % place.id)
		if g.canyon == p.lab_canyon:
			groves += 1
	gut.p("%d groves of %d in the lab's canyon, none near the site" % [groves, p.groves.size()])
	assert_gt(p.groves.size(), 0)
	# Boulders: the finest chunks round the site, scattered as the game does;
	# and with the plan forgetting the site, some lie there (the rule is what
	# keeps them off).
	var plan := WorldPlan.build(recipe)
	var t := WorldTerrain.new(recipe, plan)
	var depth := CubeSphere.depth_for(radius)
	var local := site.dir * (radius + t.height_at(site.dir))
	var keys := TerrainCollider.keys_near(t, depth, local, clear + 20.0, true)
	assert_gt(keys.size(), 0)
	var near := 0
	var stones := 0
	for k in keys:
		var centre := Vector3(TerrainChunkData.centre_of(t, k))
		for b: Array in GroundCover.scatter(t, k).boulders:
			stones += 1
			if off.call((centre + (b[0] as Transform3D).origin).normalized()) < clear:
				near += 1
	assert_eq(near, 0, "boulders within 100 m of the site")
	plan.lab_site = null
	var without := 0
	for k in keys:
		var centre := Vector3(TerrainChunkData.centre_of(t, k))
		for b: Array in GroundCover.scatter(t, k).boulders:
			if off.call((centre + (b[0] as Transform3D).origin).normalized()) < clear:
				without += 1
	gut.p("%d boulders round the site, %d of them within 100 m without the rule" % [stones, without])
	assert_gt(without, 0, "boulders would lie there but for the rule")

func test_the_lab_site_is_the_same_every_time():
	var a := WorldPlan.build(_wadis()).lab_site
	var b := WorldPlan.build(_wadis()).lab_site
	assert_not_null(a)
	if a == null or b == null:
		return
	assert_eq(a.dir, b.dir)
	assert_eq(a.wall_from, b.wall_from)
	assert_eq(a.wall_to, b.wall_to)
	assert_eq(a.wall_height, b.wall_height)
	assert_eq(a.sky_centre, b.sky_centre)
	assert_eq(a.radius, b.radius)
	assert_eq(a.heading, b.heading)
	assert_eq(a.level, b.level)

## Only a world with a lab canyon has a lab site.
func test_only_a_world_with_a_lab_canyon_has_a_lab_site():
	var p := WorldRecipe.from_seed(119).plan()
	assert_eq(p.lab_canyon, -1)
	assert_null(p.lab_site)
	assert_false(p.sites.any(func(s: PlanSite) -> bool: return s.kind == PlanSite.Kind.LAB))

# PlanReach over made-up ground: a flat world of WADIS's radius, its heights a
# function of metres `x` east and `y` north of a point.

const R := 27500.0

func _east(x: float, y: float) -> Vector3:
	return Vector3(sin(x / R), sin(y / R), cos(x / R) * cos(y / R)).normalized()

func _ground(f: Callable) -> Callable:
	return func(d: Vector3) -> float: return f.call(atan2(d.x, d.z) * R, asin(d.y) * R)

func test_a_ridge_hides_what_lies_behind_it():
	var eye := _east(0.0, 0.0)
	var at := _east(400.0, 0.0)
	var flat := _ground(func(_x: float, _y: float) -> float: return 0.0)
	var ridge := _ground(func(x: float, _y: float) -> float: return 6.0 if absf(x - 200.0) < 15.0 else 0.0)
	assert_lt(PlanReach.blocker(flat, R, eye, 1.6, at, 1.0), 0.0, "seen over flat ground")
	assert_almost_eq(PlanReach.blocker(ridge, R, eye, 1.6, at, 1.0), 200.0, 15.0, "the ridge hides it")
	# The world's curve hides a point past the horizon (some 530 m off for the two
	# heights), over flat ground.
	assert_gte(PlanReach.blocker(flat, R, eye, 1.6, _east(800.0, 0.0), 1.0), 0.0, "the horizon hides it")

func test_a_walk_takes_a_ramp_and_refuses_a_cliff():
	var from := _east(0.0, 0.0)
	var to := _east(600.0, 0.0)
	# A 10 m cliff across the way: no step climbs it.
	var cliff := _ground(func(x: float, _y: float) -> float: return 10.0 if x > 303.0 else 0.0)
	assert_eq(PlanReach.route(cliff, R, from, to).size(), 0, "no walk up a cliff")
	# A gentle ramp up it 40 m wide, 100 m off the straight line: walked round.
	var ramp := _ground(func(x: float, y: float) -> float:
		if absf(y - 100.0) < 20.0:
			return 10.0 * clampf((x - 260.0) / 80.0, 0.0, 1.0)
		return 10.0 if x > 303.0 else 0.0)
	var route := PlanReach.route(ramp, R, from, to)
	assert_gt(route.size(), 0, "a walk by the ramp")
	var by_ramp := false
	for d in route:
		by_ramp = by_ramp or absf(asin(d.y) * R - 100.0) < 20.0
	assert_true(by_ramp, "it goes by the ramp")
	# A slope too steep to walk even slantwise (a diagonal step climbs it at
	# 35 degrees) is no walk; a gentler one is.
	var steep := _ground(func(x: float, _y: float) -> float: return clampf(x - 300.0, 0.0, 40.0) * tan(deg_to_rad(45.0)))
	assert_eq(PlanReach.route(steep, R, from, to).size(), 0, "no walk up 45 degrees")
	var gentle := _ground(func(x: float, _y: float) -> float: return clampf(x - 300.0, 0.0, 40.0) * tan(deg_to_rad(25.0)))
	assert_gt(PlanReach.route(gentle, R, from, to).size(), 0, "a walk up 25 degrees")
	# A sheer 5 m face, inside one cell: a step's rise is gentle enough, but
	# its middle is not on the line between its ends.
	var face := _ground(func(x: float, _y: float) -> float: return 5.0 if x > 303.0 else 0.0)
	assert_eq(PlanReach.route(face, R, from, to).size(), 0, "no walk up a sheer face")
	# Nor one longer than the stretch: round a wall 1 km wide.
	var wall := _ground(func(x: float, y: float) -> float: return 50.0 if absf(x - 300.0) < 10.0 and absf(y) < 1000.0 else 0.0)
	assert_eq(PlanReach.route(wall, R, from, to).size(), 0, "no walk 2.5 times the straight line")
	assert_gt(PlanReach.route(wall, R, from, to, PlanReach.WALK_GRID, PlanReach.WALK_STEEPEST, 4.0).size(), 0,
		"but round it when it may be 4 times")
