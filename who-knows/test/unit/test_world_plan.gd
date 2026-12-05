extends GutTest

## Open ground is read this far from any shore: past the sea, its beach and
## every cell that reaches the beach.
const AWAY_FROM_SEA := 2.0 * WorldPlan.PUDDLE_FROM

var _wadis_terrain: WorldTerrain

func _wadis() -> WorldRecipe:
	return SystemRecipe.from_seed(1337).body(&"p3").recipe

func test_wadis_dials():
	var d := _wadis().plan().dials
	assert_eq(d.ranges, 6)
	assert_eq(d.oases, 10)
	assert_eq(d.canyons, 4)
	assert_eq(d.peak, 3000.0)
	assert_almost_eq(d.open_share(), 0.40, 1e-9)

func test_wadis_has_one_sea_of_its_share():
	var p := _wadis().plan()
	assert_eq(p.shapes.seas.size(), 1)
	assert_eq(_components(p, WorldPlan.Land.SEA), 1)
	var under := _share(func(d): return _ground(d) < p.sea_level, 20000)
	assert_between(under, 0.12, 0.18)

func test_the_sea_is_in_view_from_wadoo():
	var p := _wadis().plan()
	var shore := p.nearest_shore_m(SystemDesign.dir_of(-2.16, -171.97))
	assert_between(shore, 10000.0, 20000.0)

func test_a_desert_with_no_sea_has_no_sea_level():
	var r := _desert_with(func(d: PlanDials): return d.sea == 0.0)
	assert_eq(r.plan().sea_level, -INF)

func test_a_desert_with_no_sea_has_no_shore():
	var p := _desert_with(func(d: PlanDials): return d.sea == 0.0).plan()
	assert_eq(p.shapes.seas.size(), 0)
	var rng := RandomNumberGenerator.new(); rng.seed = 11
	var wet := 0
	for k in 500:
		var d := _dir(rng)
		if p.nearest_shore_m(d) != INF or p.land_at(d) == WorldPlan.Land.SEA:
			wet += 1
	assert_eq(wet, 0, "no shore and no sea anywhere")

func test_two_seas_grow_apart_to_their_share():
	var p := _desert_with(func(d: PlanDials): return d.sea >= 0.1 and d.seas == 2).plan()
	assert_eq(p.shapes.seas.size(), 2)
	assert_eq(_components(p, WorldPlan.Land.SEA), 2)
	var under := _share(func(d): return p.map.at(WorldPlan.S_BASE, d) < p.sea_level, 20000)
	assert_almost_eq(under, p.dials.sea, 0.03)

func test_the_shore_is_the_great_circle_to_the_seas_outline():
	var p := _wadis().plan()
	var radius := _wadis().radius_m
	var sea := _sea_cells(p)
	var outline := _outline(p, sea)
	assert_gt(outline.size(), 100)
	var rng := RandomNumberGenerator.new(); rng.seed = 12
	# At the map's corners, where the front ran.
	var worst := 0.0
	for k in 300:
		var face := rng.randi_range(0, CubeSphere.FACES - 1)
		var i := rng.randi_range(0, PlanMap.CELLS)
		var j := rng.randi_range(0, PlanMap.CELLS)
		var near := _nearest(p.map.corner_dir(face, i, j), outline) * radius
		var got := p.map.corner(WorldPlan.S_SHORE, face, i, j)
		worst = maxf(worst, absf(absf(got) - near) - 0.01 * near)
	assert_lt(worst, 100.0, "a corner within 100 m and 1% of the nearest outline corner")
	# Anywhere, read between the corners: within a cell of it, and on the
	# right side of the water.
	var edge := CubeSphere.edge_m(radius, PlanMap.PLAN_DEPTH)
	worst = 0.0
	var wrong_side := 0
	for k in 300:
		var d := _dir(rng)
		var near := _nearest(d, outline) * radius
		var got := p.nearest_shore_m(d)
		worst = maxf(worst, absf(absf(got) - near))
		if near > edge and (got < 0.0) != sea.has(p.map.cell_of(d)):
			wrong_side += 1
	assert_lt(worst, edge, "within a cell of the nearest outline corner")
	assert_eq(wrong_side, 0, "negative in the sea's cells, positive out of them")

func test_no_sea_or_land_is_one_cell_thin():
	# A corner-held field can't show a one-cell feature: a sea cell whose
	# corners are all on the outline is water with no depth, and a land cell
	# with three sides at sea is a notch or spit that reads as sea.
	var plans: Array[WorldPlan] = [_wadis().plan()]
	for s in 200:
		var r := WorldRecipe.from_seed(s)
		if r.is_desert() and PlanDials.roll(r.seed, r.radius_m).sea > 0.0:
			plans.append(r.plan())
			if plans.size() == 4:
				break
	assert_eq(plans.size(), 4)
	for p in plans:
		var sea := _sea_cells(p)
		var outline := {}
		for d in _outline(p, sea):
			outline[d] = true
		var thin_sea := 0
		var sea_sided := {}
		for c: Vector4i in sea:
			var on := 0
			for corner in 4:
				if outline.has(p.map.corner_dir(c.x, c.z + (corner & 1), c.w + (corner >> 1))):
					on += 1
			if on == 4:
				thin_sea += 1
			for o in p.map.neighbours(c):
				if not sea.has(o) and p.map.neighbours(o).filter(func(n): return sea.has(n)).size() >= 3:
					sea_sided[o] = true
		assert_gt(sea.size(), 0)
		assert_eq(thin_sea, 0, "no sea cell with all four corners on the outline")
		assert_eq(sea_sided.size(), 0, "no land cell with three or more sea neighbours")

func test_the_seabed_falls_from_the_shore_through_the_shelf():
	var p := _wadis().plan()
	var m := p.map
	var bad := {}
	var deep := 0
	for face in CubeSphere.FACES:
		for j in PlanMap.SIDE:
			for i in PlanMap.SIDE:
				var s := m.corner(WorldPlan.S_SHORE, face, i, j)
				var h := m.corner(WorldPlan.S_BASE, face, i, j)
				if s == 0.0 and h != p.sea_level:
					bad["the water's edge is at sea level"] = h
				if s < 0.0 and (h >= p.sea_level or h < p.sea_level - WorldPlan.SEA_DEEP):
					bad["the seabed is under the water, over the deep floor"] = h
				if s < 0.0 and s >= -WorldPlan.SHELF_WIDTH and h < p.sea_level - WorldPlan.SHELF_DEPTH:
					bad["the shelf is shallow"] = h
				if s <= -WorldPlan.SHELF_WIDTH - WorldPlan.SLOPE_WIDTH:
					deep += 1
					if h != p.sea_level - WorldPlan.SEA_DEEP:
						bad["past the slope lies the deep floor"] = h
				if s > 0.0 and h <= p.sea_level:
					bad["land is over the water"] = h
				if s >= WorldPlan.PUDDLE_FROM and h < p.sea_level + WorldPlan.LAND_ABOVE:
					bad["past the beach, land stands LAND_ABOVE over the water"] = h
	assert_eq(bad, {})
	assert_gt(deep, 100, "a deep floor")

func test_a_sea_keeps_off_a_kept_disc():
	var r := _desert_with(func(d: PlanDials): return d.sea >= 0.1)
	var first := WorldPlan.build(r)
	var here: Vector3 = first.shapes.seas[0].centre
	r.keeps.append({"place": &"here", "dir": here, "radius": 2000.0, "blend": 1500.0})
	var p := WorldPlan.build(r)
	assert_eq(p.shapes.seas.size(), first.shapes.seas.size())
	assert_gte(p.nearest_shore_m(here), 3500.0)
	var nearest := INF
	for sea: Dictionary in p.shapes.seas:
		for c: int in sea.cells:
			var key := PlanShapes.cell_key(c)
			for corner in 4:
				var d := p.map.corner_dir(key.x, key.z + (corner & 1), key.w + (corner >> 1))
				nearest = minf(nearest, d.angle_to(here) * r.radius_m)
	assert_gte(nearest, 3500.0, "no sea cell within the disc's radius and blend")

func test_the_same_seed_builds_the_same_plan_on_any_thread():
	var a := WorldPlan.build(_wadis())
	# A lambda captures locals by value, so the worker's plan comes back in a box.
	var box := [null]
	var id := WorkerThreadPool.add_task(func(): box[0] = WorldPlan.build(_wadis()))
	WorkerThreadPool.wait_for_task_completion(id)
	var b: WorldPlan = box[0]
	var oa := PackedFloat64Array(); oa.resize(WorldPlan.S_SIZE)
	var ob := oa.duplicate()
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	for k in 2000:
		var d := _dir(rng)
		a.sample(d, oa); b.sample(d, ob)
		assert_eq(oa, ob)
	# Its canyons too, which few of those fall in: the shapes, and the samples
	# down every canyon's floor.
	assert_eq(a.shapes.canyons.size(), b.shapes.canyons.size())
	var floors := 0
	for i in mini(a.shapes.canyons.size(), b.shapes.canyons.size()):
		var ca: Dictionary = a.shapes.canyons[i]
		var cb: Dictionary = b.shapes.canyons[i]
		for key in ["path", "floor", "half_floor", "rim", "mouth", "joins"]:
			assert_eq(ca.get(key), cb.get(key), "canyon %d's %s" % [i, key])
		for d: Vector3 in ca.path:
			a.sample(d, oa); b.sample(d, ob)
			assert_lte(oa[WorldPlan.S_CANYON], 1.0, "a point of a canyon's path is on its floor")
			assert_eq(oa, ob)
			floors += 1
	# WADIS's canyons ran 347 points with 3 ranges, 259 with its 6 in groups
	# (2026-12-01): its land, not this test's subject, sets the count.
	assert_gt(floors, 200)
	# And its buttes, every key of each.
	assert_eq(a.shapes.buttes.size(), b.shapes.buttes.size())
	assert_gt(a.shapes.buttes.size(), 0)
	for i in mini(a.shapes.buttes.size(), b.shapes.buttes.size()):
		var ba: Dictionary = a.shapes.buttes[i]
		var bb: Dictionary = b.shapes.buttes[i]
		assert_eq(ba.keys(), bb.keys())
		for key in ba:
			assert_eq(ba[key], bb.get(key), "butte %d's %s" % [i, key])

func test_samples_are_continuous_across_every_face_edge():
	var p := _wadis().plan()
	var out := PackedFloat64Array(); out.resize(WorldPlan.S_SIZE)
	var across := PackedFloat64Array(); across.resize(WorldPlan.S_SIZE)
	for edge_dir in _face_edge_points(400):   # points on edges and the 8 corners
		var e: Vector3 = edge_dir[0]; var step: Vector3 = edge_dir[1]   # tangent across the edge
		p.sample((e + step * 1e-6).normalized(), out)
		p.sample((e - step * 1e-6).normalized(), across)
		assert_almost_eq(out[WorldPlan.S_BASE], across[WorldPlan.S_BASE], 0.1)

func test_the_bounds_hold_the_coast_where_ranges_and_plateaus_meet_it():
	var p := _wadis().plan()
	var rng := RandomNumberGenerator.new(); rng.seed = 12
	var reach: Dictionary = WorldPlan.DETAIL_REACH
	var f := PackedFloat64Array(); f.resize(WorldPlan.S_SIZE)
	var checked := 0
	for k in 60000:
		var d := _dir(rng)
		if absf(p.nearest_shore_m(d)) > 3000.0:
			continue
		p.sample(d, f)
		if f[WorldPlan.S_MOUNTAIN] <= 0.0 and f[WorldPlan.S_PLATEAU] <= 0.0:
			continue
		checked += 1
		var b := p.bounds_of(CubeSphere.key_for(d, 8))
		var land := WorldPlan.land_in(f)
		assert_gte(f[WorldPlan.S_BASE] - reach[land], b.x - 1e-3)
		assert_lte(f[WorldPlan.S_BASE] + reach[land], b.y + 1e-3)
	assert_gt(checked, 0, "some coast has a range or plateau on it")

func test_building_wadis_takes_well_under_a_second():
	# Spec §5.1: well under a second, and never a hitch, since the first build
	# moves to a worker at load. 800 ms, raised from 500 when the canyons came.
	var times: Array[int] = []
	for n in 5:
		var t := Time.get_ticks_usec()
		WorldPlan.build(_wadis())
		times.append(Time.get_ticks_usec() - t)
	times.sort()
	gut.p("WADIS plan build, median of 5: %.0f ms (%s us)" % [times[2] / 1000.0, times])
	assert_lt(times[2], 800000)

## The map's shared tables (Task 14, for the build's speed): every cell's middle
## and area are _cell_centre's and _cell_area's to the bit, every map reads the
## same corners, and an edge corner's copies share its direction.
func test_the_map_s_cell_tables_are_the_cell_helpers_to_the_bit():
	var map := PlanMap.new(1)
	var dirs := map.corner_dirs()
	var centres := map.cell_centres()
	var areas := map.cell_areas()
	assert_eq(centres.size(), CubeSphere.FACES * PlanMap.CELLS * PlanMap.CELLS)
	assert_eq(areas.size(), centres.size())
	var off := 0
	for c in centres.size():
		if centres[c] != WorldPlan._cell_centre(c, dirs) or areas[c] != WorldPlan._cell_area(c, dirs):
			off += 1
	assert_eq(off, 0, "cells whose middle or area is not the helpers'")
	assert_eq(PlanMap.new(3).corner_dirs(), dirs, "a second map's corners")
	var copies := map.corner_copies()
	var split := 0
	for k: int in copies:
		for c: int in copies[k]:
			if dirs[c] != dirs[k]:
				split += 1
	assert_gt(copies.size(), 0)
	assert_eq(split, 0, "edge corners whose copies point apart")

func test_the_edge_points_cross_their_edges():
	var points := _face_edge_points(400)
	assert_gte(points.size(), 400)
	var corners := {}
	var distinct := {}
	for edge_dir in points:
		var e: Vector3 = edge_dir[0]; var step: Vector3 = edge_dir[1]
		distinct[Vector3i((e * 1e5).round())] = true
		assert_ne(CubeSphere.face_of((e + step * 1e-6).normalized()),
			CubeSphere.face_of((e - step * 1e-6).normalized()))
		var a := e.abs()
		if is_equal_approx(a.x, a.y) and is_equal_approx(a.y, a.z):
			corners[e.sign()] = true
	assert_eq(corners.size(), 8, "all eight cube corners")
	# Spread along each edge, not just its ends and middle: every point but the
	# corners (shared by three edges) is its own.
	var per := points.size() / 12
	assert_gt(distinct.size(), 20)
	assert_eq(distinct.size(), 12 * (per - 2) + 8, "points spread along every edge")

## Open ground (no range's or plateau's weight, no range lifting it: off a
## valley's sides, _lifted_at) rolls gently.
func test_open_ground_is_a_gentle_roll_of_dunes_and_plains():
	var p := _wadis().plan()
	assert_eq(p.sea_level, WorldPlan.SEA_LEVEL, "WADIS has a sea")
	var out := PackedFloat64Array(); out.resize(WorldPlan.S_SIZE)
	var rng := RandomNumberGenerator.new(); rng.seed = 9
	var dunes := 0
	for k in 2000:
		var d := _dir(rng)
		p.sample(d, out)
		if out[WorldPlan.S_SHORE] < AWAY_FROM_SEA or out[WorldPlan.S_MOUNTAIN] > 0.0 or out[WorldPlan.S_PLATEAU] > 0.0 or p.keep_weight(d) > 0.0 \
				or _lifted_at(p, d):
			continue
		assert_between(out[WorldPlan.S_BASE], -WorldPlan.BASE_ROLL, WorldPlan.BASE_ROLL)
		assert_between(out[WorldPlan.S_DUNES], 0.0, 1.0)
		assert_eq(out[WorldPlan.S_KEEP], 0.0)
		var land := p.land_at(d)
		assert_eq(land, WorldPlan.Land.DUNES if out[WorldPlan.S_DUNES] >= 0.5 else WorldPlan.Land.PLAINS)
		if land == WorldPlan.Land.DUNES:
			dunes += 1
	# WADIS now keeps 0.40 open (was 0.70), so fewer samples land on open ground.
	assert_between(dunes, 200, 1600, "both dune seas and plains")

## Whether a range lifts the base at any corner of the cell `d` falls in (a
## flank, or a valley's side past it: WorldPlan.S_LIFT).
func _lifted_at(p: WorldPlan, d: Vector3) -> bool:
	var k := WorldPlan._first_corner(p.map.cell_number(d))
	var up := PlanMap.SIDE
	for corner in [k, k + 1, k + up, k + up + 1]:
		if p.map.corner(WorldPlan.S_LIFT, corner / (up * up), corner % up, (corner / up) % up) > 0.0:
			return true
	return false

func test_plateaus_no_longer_all_stand_at_one_height():
	var tops := {}
	for r in _wadis().plan().shapes.plateaus:
		assert_between(r.top, 100.0, 400.0)
		tops[snappedf(r.top, 10.0)] = true
	assert_gt(tops.size(), 1)

func test_dunes_and_plains_keep_at_least_half_the_world():
	var p := _wadis().plan()
	var open := _share(func(d): var l := p.land_at(d); return l == WorldPlan.Land.DUNES or l == WorldPlan.Land.PLAINS, 20000)
	assert_gt(open, 0.5)
	assert_between(_share(func(d): return p.land_at(d) == WorldPlan.Land.PLATEAU, 20000), 0.07, 0.13)

func test_plateaus_stand_on_their_tops_and_keep_off_ranges_and_keeps():
	var r := _wadis()
	var p := r.plan()
	var m := p.map
	var lifted := 0
	for face in CubeSphere.FACES:
		for j in PlanMap.SIDE:
			for i in PlanMap.SIDE:
				var w := m.corner(WorldPlan.S_PLATEAU, face, i, j)
				assert_between(w, 0.0, 1.0)
				if w <= 0.0:
					continue
				assert_eq(m.corner(WorldPlan.S_MOUNTAIN, face, i, j), 0.0, "no plateau on a range's flank")
				# A region may stand whole to the water's edge (its cliff's foot,
				# at sea level), never out at sea.
				var shore := m.corner(WorldPlan.S_SHORE, face, i, j)
				assert_gte(shore, 0.0, "no plateau at sea")
				var top := m.corner(WorldPlan.S_PLATEAU_TOP, face, i, j)
				assert_between(top, 100.0, 400.0)
				if w == 1.0 and shore > 0.0:
					lifted += 1
					assert_almost_eq(m.corner(WorldPlan.S_BASE, face, i, j), top, 0.01)
				var d := m.corner_dir(face, i, j)
				for keep: Dictionary in r.keeps:
					assert_gt(d.angle_to(keep.dir) * r.radius_m, keep.radius + keep.blend)
	assert_gt(lifted, 100)
	assert_gt(p.shapes.plateaus.size(), 1)

func test_wadis_has_six_ranges_to_three_km():
	var p := _wadis().plan()
	assert_eq(p.shapes.ranges.size(), 6)
	var top := 0.0
	for r in p.shapes.ranges:
		top = maxf(top, Array(r.height).max())
	assert_between(top, 2700.0, 3000.0)

## Every range but Wadoo's mountain keeps its flanks out of Wadoo's disc and
## blend, with room to spare (WorldPlan._clearance).
func test_every_range_but_wadoos_mountain_keeps_off_its_disc():
	var p := _wadis().plan()
	var wadoo := SystemDesign.dir_of(-2.16, -171.97)
	for i in p.shapes.ranges.size():
		if i == p.mountain_range:
			continue
		var r: Dictionary = p.shapes.ranges[i]
		var spine_m := _nearest_on(r.spine, wadoo).x * p.shapes.radius_m
		assert_gte(spine_m, 3500.0 + r.half_width, "range %d's flanks stay out of keep + blend" % i)

## Wadoo's mountain (smaller WADIS spec §7, `pins.mountain`): the first range of
## a group, 4-5 km in half-width, its flank's foot the pin's 2,400 m from Wadoo's
## middle (2.0-3.0 km keeps the rule, spec §7: never in the 2 km disc; held
## to it 2026-12-04, from 1.8 km), so its nearest spine stands 6-8 km
## off, nearer than any other range's; it faces Wadoo with an escarpment, no
## foothill band on that side.
func test_wadoos_mountain_is_a_groups_first_range_facing_it():
	var recipe := _wadis()
	var p := recipe.plan()
	var radius := p.shapes.radius_m
	var wadoo: Vector3 = recipe.pin_places[&"oasis"]
	assert_between(p.mountain_range, 0, p.shapes.ranges.size() - 1, "a range is Wadoo's mountain")
	if p.mountain_range < 0:
		return
	var g: Dictionary = p.shapes.ranges[p.mountain_range]
	assert_eq(g.beside, -1, "its group's first range")
	assert_between(g.half_width, 4000.0, 5000.0)
	assert_eq(g.get("escarpment_toward"), wadoo, "its escarpment faces Wadoo")
	var spine_m := _nearest_on(g.spine, wadoo).x * radius
	gut.p("Wadoo's mountain: range %d, nearest spine %.0f m, half-width %.0f m, foot %.0f m" % [
		p.mountain_range, spine_m, g.half_width, spine_m - g.half_width])
	assert_between(spine_m, 6000.0, 8000.0, "the nearest spine")
	assert_between(spine_m - g.half_width, 2000.0, 3000.0, "its flank's foot")
	for i in p.shapes.ranges.size():
		if i != p.mountain_range:
			assert_gt(_nearest_on(p.shapes.ranges[i].spine, wadoo).x * radius, spine_m, "range %d is farther" % i)
	# No foothills on its face toward Wadoo: none from the disc's edge to its spine.
	var top := _foot(g.spine, wadoo)
	var f := PackedFloat64Array(); f.resize(WorldPlan.S_SIZE)
	var hills := 0
	for m in range(2000, int(spine_m), 50):
		p.sample(wadoo.slerp(top, m / spine_m), f)
		if f[WorldPlan.S_FOOTHILL] > 0.0:
			hills += 1
	assert_eq(hills, 0, "no foothills between Wadoo and its mountain")

## The ground first rises out of the kept blend toward the mountain at 2.0-3.0
## km from Wadoo's middle, a ten-minute walk at 4 m/s (spec §7): along the
## great circle to the nearest spine point, the first point standing RISE_OVER
## metres over the ground at the disc's edge (its radius, 2,000 m).
const RISE_OVER := 20.0

func test_the_ground_rises_to_wadoos_mountain_a_ten_minute_walk_away():
	var recipe := _wadis()
	var t := WorldTerrain.new(recipe)
	var p := t.plan
	if p.mountain_range < 0:
		fail_test("no mountain")
		return
	var wadoo: Vector3 = recipe.pin_places[&"oasis"]
	var g: Dictionary = p.shapes.ranges[p.mountain_range]
	var spine_m := _nearest_on(g.spine, wadoo).x * p.shapes.radius_m
	var top := _foot(g.spine, wadoo)
	var level := t.height_at(wadoo.slerp(top, 2000.0 / spine_m))
	var first := INF
	var profile := PackedStringArray()
	for m in range(2000, int(spine_m), 10):
		var h := t.height_at(wadoo.slerp(top, m / spine_m)) - level
		if m % 200 == 0:
			profile.append("%d:%.0f" % [m, h])
		if h > RISE_OVER and first == INF:
			first = m
	gut.p("over the disc's edge, toward the mountain (m: metres over): %s" % [" ".join(profile)])
	gut.p("the ground first stands %.0f m over the disc's edge %.0f m from Wadoo" % [RISE_OVER, first])
	assert_between(first, 2000.0, 3000.0)

## The mountain's summit seen from the pad (spec §7): from an eye 1.6 m over
## the pad, the highest spine point (by the ground there) within SUMMIT_SEEN of
## it stands 15-25 degrees over the eye's level, the curve of WADIS and all.
const SUMMIT_SEEN := 12000.0

func test_wadoos_mountain_stands_high_over_the_pad():
	var recipe := _wadis()
	var t := WorldTerrain.new(recipe)
	var p := t.plan
	var radius := p.shapes.radius_m
	var pad := Vector3.ZERO
	for s: TerrainStamp in recipe.stamps:
		if s.id == &"pad":
			pad = s.centre.normalized()
	assert_ne(pad, Vector3.ZERO, "Wadoo's pad")
	var eye := pad * (radius + t.height_at(pad) + 1.6)
	var best := Vector3.ZERO
	var best_h := -INF
	for r: Dictionary in p.shapes.ranges:
		for d: Vector3 in r.spine:
			if d.angle_to(pad) * radius <= SUMMIT_SEEN:
				var h := t.height_at(d)
				if h > best_h:
					best_h = h
					best = d
	assert_gt(best_h, -INF, "a spine point within %.0f m" % SUMMIT_SEEN)
	if best_h == -INF:
		return
	var angle := rad_to_deg(asin((best * (radius + best_h) - eye).normalized().dot(pad)))
	gut.p("the summit: %.0f m high, %.0f m from the pad, %.1f degrees over the eye's level" % [
		best_h, best.angle_to(pad) * radius, angle])
	assert_between(angle, 15.0, 25.0)

## The lab's canyon (smaller WADIS spec §7, `pins.lab_canyon`): a canyon of its
## own, besides the dial's, its head cut into Wadoo's mountain's flank between two
## spurs on Wadoo's side, within the pin's 5 km of Wadoo's middle.
func test_the_lab_canyon_heads_into_wadoos_mountain_within_5_km():
	var recipe := _wadis()
	var p := recipe.plan()
	var radius := p.shapes.radius_m
	var wadoo: Vector3 = recipe.pin_places[&"oasis"]
	assert_between(p.lab_canyon, 0, p.shapes.canyons.size() - 1, "WADIS has the lab's canyon")
	if p.lab_canyon < 0 or p.mountain_range < 0:
		return
	var c: Dictionary = p.shapes.canyons[p.lab_canyon]
	assert_eq(c.get("lab"), true)
	var head: Vector3 = c.path[0]
	gut.p("the lab canyon: %d points, head %.0f m from Wadoo at %.0f m, mouth %.0f m from Wadoo at %.0f m" % [
		c.path.size(), head.angle_to(wadoo) * radius, c.floor[0], c.path[-1].angle_to(wadoo) * radius, c.floor[-1]])
	assert_lte(head.angle_to(wadoo) * radius, 5000.0, "its head within 5 km of Wadoo")
	var g: Dictionary = p.shapes.ranges[p.mountain_range]
	var f := PackedFloat64Array(); f.resize(WorldPlan.S_SIZE)
	p.sample(head, f)
	assert_gt(f[WorldPlan.S_MOUNTAIN], 0.0, "on the mountain's flank")
	# Between two spurs on Wadoo's side, on none of them.
	var spine: PackedVector3Array = g.spine
	var at := _nearest_on(spine, head)
	var s := int(at.y)
	var along := WorldPlan._along(spine, radius)
	var head_along := lerpf(along[s], along[s + 1], at.z)
	var side := 1 if wadoo.dot(spine[s].cross(spine[s + 1] - spine[s])) > 0.0 else -1
	var before := false
	var after := false
	for spur: Dictionary in p.shapes.spurs:
		if spur.range == p.mountain_range and spur.side == side:
			before = before or spur.along < head_along
			after = after or spur.along > head_along
	assert_true(before and after, "a spur on Wadoo's side either way of its head along the spine")
	assert_eq(p.shapes.spur_rise(head, p.map.cell_number(head)), 0.0, "on no spur")

## Its mouth (spec §7): a dry basin, on land all its length, never down at the
## sea, and its walls and all clear of Wadoo's kept disc and blend; and no branch
## joins it.
func test_the_lab_canyon_opens_on_a_dry_basin_outside_the_kept_disc():
	var recipe := _wadis()
	var p := recipe.plan()
	var radius := p.shapes.radius_m
	var wadoo: Vector3 = recipe.pin_places[&"oasis"]
	if p.lab_canyon < 0:
		fail_test("no lab canyon")
		return
	var c: Dictionary = p.shapes.canyons[p.lab_canyon]
	var path: PackedVector3Array = c.path
	assert_eq(c.mouth, &"basin")
	assert_false(c.has("joins"))
	for d in path:
		assert_gt(p.nearest_shore_m(d), 0.0, "on land")
	assert_gt(c.floor[-1], p.sea_level + WorldPlan.CANYON_LAND_FLOOR + 1e-3, "its mouth's floor not held at the sea's level")
	var f := PackedFloat64Array(); f.resize(WorldPlan.S_SIZE)
	p.sample(path[-1], f)
	assert_lte(f[WorldPlan.S_MOUNTAIN], WorldPlan.LAB_MOUTH, "its mouth at the mountain's foot")
	assert_eq(f[WorldPlan.S_PLATEAU], 0.0, "off any plateau")
	var keep: Dictionary = recipe.keeps[0]
	var nearest := INF
	for s in path.size() - 1:
		var reach := maxf(c.half_floor[s] + c.rim[s] * WorldPlan.CANYON_WALL_RUN,
			c.half_floor[s + 1] + c.rim[s + 1] * WorldPlan.CANYON_WALL_RUN)
		nearest = minf(nearest, _segment_rad(path, s, wadoo) * radius - reach)
	gut.p("its walls come within %.0f m of Wadoo's middle" % nearest)
	assert_gt(path[-1].angle_to(wadoo) * radius, keep.radius + keep.blend, "its mouth outside the disc and blend")
	assert_gte(nearest, keep.radius + keep.blend, "and its walls")
	for o: Dictionary in p.shapes.canyons:
		assert_ne(o.get("joins", -1), p.lab_canyon, "no branch joins it")

## Its floor (spec §7): never climbing toward its mouth, and falling at most
## 30 degrees, a walkable slope, from its head; as wide as any canyon's.
func test_the_lab_canyon_floor_falls_at_most_30_degrees():
	var p := _wadis().plan()
	if p.lab_canyon < 0:
		fail_test("no lab canyon")
		return
	var c: Dictionary = p.shapes.canyons[p.lab_canyon]
	var path: PackedVector3Array = c.path
	var bed: PackedFloat32Array = c.floor
	var steepest := 0.0
	for i in range(1, path.size()):
		var run := path[i - 1].angle_to(path[i]) * p.shapes.radius_m
		assert_lte(bed[i], bed[i - 1] + 1e-3, "its floor climbs toward its mouth")
		steepest = maxf(steepest, (bed[i - 1] - bed[i]) / run)
	gut.p("its floor falls %.0f m, at most %.1f degrees" % [bed[0] - bed[-1], rad_to_deg(atan(steepest))])
	assert_lte(steepest, tan(deg_to_rad(30.0)) + 1e-3)
	assert_gte(Array(c.half_floor).min() * 2.0, WorldPlan.CANYON_FLOOR_WIDTH.x - 1e-3)

func test_the_same_seed_gives_the_same_lab_canyon():
	var a := _wadis().plan()
	var b := WorldPlan.build(_wadis())
	assert_eq(a.lab_canyon, b.lab_canyon)
	if a.lab_canyon < 0 or b.lab_canyon < 0:
		return
	var ca: Dictionary = a.shapes.canyons[a.lab_canyon]
	var cb: Dictionary = b.shapes.canyons[b.lab_canyon]
	assert_eq(ca.path, cb.path)
	assert_eq(ca.floor, cb.floor)
	assert_eq(ca.half_floor, cb.half_floor)
	assert_eq(ca.rim, cb.rim)

## Only a design that pins one has a lab canyon; its path is the best of at least
## 200 candidates (spec §7: a few hundred bearings and lengths).
func test_only_a_world_pinning_it_has_a_lab_canyon():
	assert_gte(WorldPlan.LAB_BEARINGS * WorldPlan.LAB_LENGTHS, 200)
	var p := WorldRecipe.from_seed(119).plan()
	assert_eq(p.lab_canyon, -1)
	assert_false(p.shapes.canyons.any(func(c: Dictionary) -> bool: return c.has("lab")))
	assert_eq(WorldPlan._lab_canyon_pin(WorldRecipe.from_seed(119)), {})
	var pin := WorldPlan._lab_canyon_pin(_wadis())
	assert_eq(pin.get("within"), 5000.0)
	assert_eq(pin.get("dir"), _wadis().pin_places[&"oasis"])

func test_some_range_reaches_the_coast():
	var p := _wadis().plan()
	assert_true(p.shapes.ranges.any(func(r):
		return absf(p.nearest_shore_m(r.spine[0])) < 2000.0 or absf(p.nearest_shore_m(r.spine[-1])) < 2000.0))

## Ranges stand in groups (smaller WADIS spec §6): WADIS's six form
## WorldPlan.RANGE_GROUPS groups of 2 or 3, numbered from 0.
func test_wadis_s_six_ranges_stand_in_two_or_three_groups():
	var groups := _range_groups(_wadis().plan())
	assert_between(groups.size(), WorldPlan.RANGE_GROUPS.x, WorldPlan.RANGE_GROUPS.y)
	var count := 0
	for g in groups.size():
		assert_true(groups.has(g), "groups are numbered from 0")
		assert_between(groups.get(g, []).size(), 2, 3, "group %d" % g)
		count += groups.get(g, []).size()
	assert_eq(count, 6)

## Neighbours in a group run side by side: over at least half the shorter's
## length, each spine stands GROUP_APART of the pair's mean half-width from the
## other, and over its middle half the shorter heads within GROUP_TURN of the
## other's stretch across from it.
func test_neighbours_in_a_group_run_side_by_side():
	var p := _wadis().plan()
	var radius := p.shapes.radius_m
	var pairs := _neighbour_pairs(p)
	assert_gte(pairs.size(), 3, "6 ranges in 2 or 3 groups have 3 or 4 neighbour pairs")
	for pair: Vector2i in pairs:
		var a: Dictionary = p.shapes.ranges[pair.x]
		var b: Dictionary = p.shapes.ranges[pair.y]
		var mean: float = 0.5 * (a.half_width + b.half_width)
		var short := minf(_along(a.spine, radius)[-1], _along(b.spine, radius)[-1])
		for way: Array in [[a, b], [b, a]]:
			var from: PackedVector3Array = way[0].spine
			var to: PackedVector3Array = way[1].spine
			var along := _along(from, radius)
			var inside := 0.0
			for k in from.size() - 1:
				var m0 := _nearest_on(to, from[k]).x * radius / mean
				var m1 := _nearest_on(to, from[k + 1]).x * radius / mean
				if m0 >= WorldPlan.GROUP_APART.x and m0 <= WorldPlan.GROUP_APART.y \
						and m1 >= WorldPlan.GROUP_APART.x and m1 <= WorldPlan.GROUP_APART.y:
					inside += along[k + 1] - along[k]
			gut.p("ranges %d and %d: %.0f of %.0f m within GROUP_APART" % [pair.x, pair.y, inside, short])
			assert_gte(inside, 0.5 * short, "ranges %d and %d stand GROUP_APART apart over half their length" % [pair.x, pair.y])
		var shorter: PackedVector3Array = a.spine if _along(a.spine, radius)[-1] <= _along(b.spine, radius)[-1] else b.spine
		var other: PackedVector3Array = b.spine if shorter == a.spine else a.spine
		var n := shorter.size()
		var q1 := shorter[n / 4]
		var q3 := shorter[(3 * n) / 4]
		var mid := shorter[n / 2]
		var own := q3 - q1
		var theirs := _foot(other, q3) - _foot(other, q1)
		own = (own - mid * mid.dot(own)).normalized()
		theirs = (theirs - mid * mid.dot(theirs)).normalized()
		var turn := own.angle_to(theirs)
		turn = minf(turn, PI - turn)
		gut.p("ranges %d and %d: headings %.1f degrees apart" % [pair.x, pair.y, rad_to_deg(turn)])
		assert_lte(turn, WorldPlan.GROUP_TURN, "ranges %d and %d head within GROUP_TURN" % [pair.x, pair.y])

## Passes (spec §6): every range dips to PASS_DEPTH of its spine's height in
## one or two places, measured against the higher of the summits within
## SUMMIT_REACH metres along the spine either way.
const SUMMIT_REACH := 3000.0

func test_every_range_has_one_or_two_passes():
	for r: WorldRecipe in _pass_worlds():
		var p := r.plan()
		var radius := p.shapes.radius_m
		for i in p.shapes.ranges.size():
			var g: Dictionary = p.shapes.ranges[i]
			var passes: PackedInt32Array = g.passes
			var tall: PackedFloat32Array = g.height
			assert_between(passes.size(), 1, 2, "%s range %d's passes" % [r.name, i])
			var along := _along(g.spine, radius)
			for at in passes:
				assert_between(at, 1, tall.size() - 2, "a pass stands between a range's ends")
				if at < 1 or at > tall.size() - 2:
					continue
				var summit := 0.0
				for k in tall.size():
					if k != at and absf(along[k] - along[at]) <= SUMMIT_REACH:
						summit = maxf(summit, tall[k])
				var depth := tall[at] / summit
				gut.p("%s range %d: a pass at point %d of %d, %.0f m under summits of %.0f m (%.2f)" % [
					r.name, i, at, tall.size(), tall[at], summit, depth])
				assert_between(depth, WorldPlan.PASS_DEPTH.x - 1e-4, WorldPlan.PASS_DEPTH.y + 1e-4,
					"%s range %d: the pass's depth" % [r.name, i])
				# A pass is a low of its spine, never a point raised over the
				# ground either side of it.
				assert_lte(tall[at], tall[at - 1], "%s range %d: the pass at %d is a low" % [r.name, i, at])
				assert_lte(tall[at], tall[at + 1], "%s range %d: the pass at %d is a low" % [r.name, i, at])

## A path through every group (spec §6): each two neighbours in a group have a
## pass each within PASS_ALIGN of the other, measured across the valley (from
## the one pass to the nearest point of the other range's spine, then along it).
func test_a_group_s_passes_line_up_across_its_valleys():
	for r: WorldRecipe in _pass_worlds():
		var p := r.plan()
		var radius := p.shapes.radius_m
		for pair: Vector2i in _neighbour_pairs(p):
			var nearest := INF
			for way: Vector2i in [pair, Vector2i(pair.y, pair.x)]:
				var a: Dictionary = p.shapes.ranges[way.x]
				var b: Dictionary = p.shapes.ranges[way.y]
				for pa in a.passes:
					var foot := _foot(b.spine, a.spine[pa])
					for pb in b.passes:
						nearest = minf(nearest, foot.angle_to(b.spine[pb]) * radius)
			gut.p("%s ranges %d and %d: passes %.0f m apart across the valley" % [r.name, pair.x, pair.y, nearest])
			assert_lte(nearest, WorldPlan.PASS_ALIGN, "%s ranges %d and %d: passes across their valley" % [r.name, pair.x, pair.y])

## A pass dips its spine and never raises it, even where a point of its notch
## already stands under the depth: the pass is then the notch's low.
func test_a_pass_dips_and_never_raises_its_spine():
	var tall := PackedFloat64Array([1000, 1000, 1000, 380, 400, 1000, 1000, 1000, 1000])
	var along := PackedFloat64Array()
	for k in tall.size():
		along.append(1000.0 * k)
	var was := tall.duplicate()
	WorldPlan._notch(tall, along, 4, 0.6)
	gut.p("dipped: %s" % [tall])
	for k in tall.size():
		assert_lte(tall[k], was[k], "point %d not raised" % k)
	assert_lte(tall[4], tall[3], "the pass is the low")
	assert_lte(tall[4], tall[5], "the pass is the low")

## In a row of three whose first range stands in the middle, only a narrow
## stretch of it has room for a pass on both its neighbours (points 11 and 12
## of 41): the pass line finds it, and each neighbour's pass stands across its
## valley from the middle one's.
func test_a_pass_line_crosses_every_valley_of_a_row():
	var radius := 27500.0
	var members: Array[Dictionary] = [_straight(0.0, 0, 40, radius, -1), _straight(15000.0, 0, 16, radius, 10),
		_straight(-15000.0, 6, 28, radius, 10)]
	var rises: Array[PackedFloat64Array] = []
	var alongs: Array[PackedFloat64Array] = []
	for m: Dictionary in members:
		var rise := PackedFloat64Array()
		for d in m.spine:
			rise.append(1000.0)
		rises.append(rise)
		alongs.append(WorldPlan._along(m.spine, radius))
	for seed in 20:
		var rng := RandomNumberGenerator.new(); rng.seed = seed
		var line := WorldPlan._pass_line(members, 10, rises, alongs, rng)
		assert_between(line[0], 11, 12, "the middle range's pass")
		for m in 3:
			assert_true(WorldPlan._pass_room(rises[m], alongs[m], line[m]), "room for range %d's pass" % m)
		var middle: Vector3 = members[0].spine[line[0]]
		for m in [1, 2]:
			var passes := WorldPlan._passes(line[m], rises[m], alongs[m], rng)
			var foot := _foot(members[m].spine, middle)
			var near := INF
			for at in passes:
				near = minf(near, foot.angle_to(members[m].spine[at]) * radius)
			assert_lte(near, WorldPlan.PASS_ALIGN, "range %d's pass across its valley" % m)

## A range record (as WorldPlan keeps them) whose spine runs straight along a
## parallel `off` metres north of the equator, from `from` to `to` km east of
## its start a point a km, drawn beside range `beside`.
static func _straight(off: float, from: int, to: int, radius: float, beside: int) -> Dictionary:
	var spine := PackedVector3Array()
	for km in range(from, to + 1):
		var lat := off / radius
		var lon := km * 1000.0 / radius
		spine.append(Vector3(cos(lat) * cos(lon), sin(lat), cos(lat) * sin(lon)))
	return {"spine": spine, "half_width": 5000.0, "group": 0, "beside": beside, "passes": PackedInt32Array()}

## WADIS, and rolled worlds with 4 or 5 ranges in groups.
func _pass_worlds() -> Array[WorldRecipe]:
	var out: Array[WorldRecipe] = [_wadis()]
	for s in [119, 139, 248]:
		out.append(WorldRecipe.from_seed(s))
	return out

func test_the_same_seed_gives_the_same_groups_and_passes():
	var a := WorldPlan.build(_wadis())
	var b := WorldPlan.build(_wadis())
	assert_eq(a.shapes.ranges.size(), b.shapes.ranges.size())
	for i in a.shapes.ranges.size():
		var x: Dictionary = a.shapes.ranges[i]
		var y: Dictionary = b.shapes.ranges[i]
		assert_eq(x.group, y.group)
		assert_eq(x.passes, y.passes)
		assert_eq(x.spine, y.spine)
		assert_eq(x.height, y.height)

func test_ranges_raise_their_flanks_and_never_the_sea():
	var p := _wadis().plan()
	var m := p.map
	var bad := {}
	for face in CubeSphere.FACES:
		for j in PlanMap.SIDE:
			for i in PlanMap.SIDE:
				var w := m.corner(WorldPlan.S_MOUNTAIN, face, i, j)
				if w < 0.0 or w > 1.0:
					bad["a weight is 0 to 1"] = w
				if m.corner(WorldPlan.S_SHORE, face, i, j) <= 0.0 and w != 0.0:
					bad["no weight at sea or at the water's edge"] = w
				if w > 0.0 and m.corner(WorldPlan.S_RIDGE, face, i, j) >= WorldPlan.RANGE_HALF_WIDTH.y:
					bad["weight only within a half-width of a spine"] = w
	assert_eq(bad, {})
	var edge := CubeSphere.edge_m(_wadis().radius_m, PlanMap.PLAN_DEPTH)
	var high := 0
	for r: Dictionary in p.shapes.ranges:
		for k in r.spine.size():
			var d: Vector3 = r.spine[k]
			if p.nearest_shore_m(d) > 2.0 * edge:
				assert_gt(m.at(WorldPlan.S_BASE, d), 0.2 * r.height[k], "the base stands high on the spine")
				high += 1
	assert_gt(high, 25)
	assert_between(_share(func(d): return m.at(WorldPlan.S_MOUNTAIN, d) > 0.0, 20000), 0.28, 0.42,
		"the flanks cover about the mountains dial's share")
	assert_gt(_share(func(d): return p.land_at(d) == WorldPlan.Land.MOUNTAINS, 20000), 0.02)

func test_ridge_m_is_the_way_to_the_nearest_spine():
	var p := _wadis().plan()
	var radius := _wadis().radius_m
	var rng := RandomNumberGenerator.new(); rng.seed = 14
	var flanks := 0
	for i in p.shapes.ranges.size():
		var r: Dictionary = p.shapes.ranges[i]
		var spine: PackedVector3Array = r.spine
		for k in 200:
			# Within the range's half-width of one of its spine's points.
			var at := spine[rng.randi_range(0, spine.size() - 1)]
			var d := _off(at, rng.randf() * r.half_width / radius, rng)
			var cell := p.map.cell_of(d)
			assert_true(p.shapes.near(cell).has(PlanShapes.RANGE * PlanShapes.SHAPES + i), "near names the range")
			var want := _nearest_spine(p, d)
			if want.x * radius < want.z:
				var got := p.shapes.ridge_m(d, cell)
				assert_almost_eq(got.x, want.x * radius, 0.5)
				assert_almost_eq(got.y, want.y, 0.5)
				flanks += 1
	assert_gt(flanks, 400)
	var edge := CubeSphere.edge_m(radius, PlanMap.PLAN_DEPTH)
	var far := 0
	for k in 1000:
		var d := _dir(rng)
		if _nearest_spine(p, d).x * radius > WorldPlan.RANGE_HALF_WIDTH.y + 2.0 * edge:
			assert_eq(p.shapes.ridge_m(d, p.map.cell_of(d)), Vector2(INF, 0.0))
			far += 1
	# 450 of the 1000 lie that far from every spine with WADIS's 6 ranges, its
	# mountains a third of it (2026-12-01).
	assert_gt(far, 400)

## Spurs (smaller WADIS spec §6): on WADIS every range has spurs on both its
## flanks; on it and on rolled worlds each spur leaves its range's flank where
## the flank stands SPUR_HEIGHT of the spine beside it, runs SPUR_LENGTH out
## toward the flank's foot, ever farther from the spine and never past the
## foot, its crest never climbing; it stands SPUR_PASS_CLEAR or more along the
## spine from every pass, its sides reaching less than that (beside a pass,
## never across its line); and the spurs
## of a flank stand SPUR_EVERY apart along the spine, but where the flank nears
## the water (within SPUR_SHORE of a spur's length past its foot), where none
## stand.
func test_every_range_has_spurs_on_both_flanks():
	var worlds := _pass_worlds()
	for w in worlds.size():
		var r := worlds[w]
		var p := r.plan()
		var radius := p.shapes.radius_m
		for i in p.shapes.ranges.size():
			var g: Dictionary = p.shapes.ranges[i]
			var spine: PackedVector3Array = g.spine
			var along := _along(spine, radius)
			var half: float = g.half_width
			# No spur stands across a pass's line, straight out from it to the feet.
			for at: int in g.passes:
				var across := spine[at].cross(spine[at + 1] - spine[at - 1]).normalized()
				var m := -half
				while m <= half:
					var d := (spine[at] * cos(m / radius) + across * sin(m / radius)).normalized()
					assert_eq(p.shapes.spur_rise(d, p.map.cell_number(d)), 0.0,
						"%s range %d: no spur on its pass's line %.0f m out" % [r.name, i, m])
					m += 50.0
			for side: int in [-1, 1]:
				var mine := p.shapes.spurs.filter(func(s): return s.range == i and s.side == side)
				mine.sort_custom(func(a, b): return a.along < b.along)
				gut.p("%s range %d side %d: %d spurs at %s m along its %.0f m" % [r.name, i, side, mine.size(),
					mine.map(func(s): return snappedf(s.along, 1.0)), along[-1]])
				if w == 0:
					assert_gt(mine.size(), 0, "%s range %d has spurs on side %d" % [r.name, i, side])
				for s: Dictionary in mine:
					_check_spur(p, g, along, s, "%s range %d side %d spur at %.0f m" % [r.name, i, side, s.along])
				for k in range(1, mine.size()):
					var gap: float = mine[k].along - mine[k - 1].along
					assert_gte(gap, WorldPlan.SPUR_EVERY.x - 1e-3, "%s range %d side %d: spurs %d apart" % [r.name, i, side, k])
					if gap <= WorldPlan.SPUR_EVERY.y + 1e-3:
						continue
					# A longer gap only where the flank between them nears the water.
					var wet := false
					for e in spine.size():
						if along[e] > mine[k - 1].along and along[e] < mine[k].along \
								and p.nearest_shore_m(spine[e]) < WorldPlan.SPUR_SHORE + half + WorldPlan.SPUR_LENGTH.y:
							wet = true
					gut.p("  a gap of %.0f m, %s" % [gap, "by the water" if wet else "dry"])
					assert_true(wet, "%s range %d side %d: spurs %d and %d within SPUR_EVERY" % [r.name, i, side, k - 1, k])

## One spur's rules, `s` of range `g` (`along` its spine's metres by point).
func _check_spur(p: WorldPlan, g: Dictionary, along: PackedFloat64Array, s: Dictionary, what: String) -> void:
	var radius := p.shapes.radius_m
	var path: PackedVector3Array = s.path
	var tall: PackedFloat32Array = s.height
	assert_eq(path.size(), tall.size(), what)
	var length := 0.0
	for k in range(1, path.size()):
		length += path[k - 1].angle_to(path[k]) * radius
	assert_between(length, WorldPlan.SPUR_LENGTH.x - 1.0, WorldPlan.SPUR_LENGTH.y + 1.0, what + ": its length")
	var root := _spine_foot(g, path[0])
	# The spine's height where the spur leaves it, `along` metres along.
	var seg := 0
	while seg < along.size() - 2 and along[seg + 1] <= s.along:
		seg += 1
	var spine_h := lerpf(g.height[seg], g.height[seg + 1], (s.along - along[seg]) / (along[seg + 1] - along[seg]))
	assert_between(tall[0] / spine_h, WorldPlan.SPUR_HEIGHT.x - 1e-4, WorldPlan.SPUR_HEIGHT.y + 1e-4,
		what + ": its height where it leaves the spine")
	for k: int in [s.from - 1, s.from + 1]:
		if k >= 0 and k < along.size():
			assert_lte(absf(along[s.from] - s.along), absf(along[k] - s.along), what + ": from, the nearest point")
	var was := root.x
	for k in range(1, path.size()):
		assert_lte(tall[k], tall[k - 1] + 1e-3, what + ": its crest falls")
		var out := _spine_foot(g, path[k]).x
		assert_gt(out, was, what + ": it runs away from the spine")
		was = out
	assert_lte(was * radius, g.half_width, what + ": it ends on its flank")
	for at: int in g.passes:
		assert_gte(absf(s.along - along[at]), WorldPlan.SPUR_PASS_CLEAR - 1e-3, what + ": clear of the pass at %d" % at)
	# Its sides keep off a pass's line, SPUR_PASS_CLEAR off along the spine.
	assert_lt(s.reach, WorldPlan.SPUR_PASS_CLEAR - 200.0, what + ": its sides' reach")

## Vector2(radians from `d` to the nearest point of range `g`'s spine, the
## spine's height there).
func _spine_foot(g: Dictionary, d: Vector3) -> Vector2:
	var spine: PackedVector3Array = g.spine
	var at := _nearest_on(spine, d)
	var s := int(at.y)
	return Vector2(at.x, lerpf(g.height[s], g.height[s + 1], at.z))

## A flank cut into spurs and side valleys (spec §6): walked along each range
## of WADIS half its half-width out (where its mountains end, S_MOUNTAIN at
## MOUNTAINS_FROM), on either side, PASS_FROM of its length or more from its
## ends, its ground rises and falls in ridges. Each stretch the walk makes
## unbroken has a crest standing SPUR_RELIEF or more over the hollow on either
## side of it for every SPUR_EVERY.y of its length (one a 5 km). A canyon's
## walls, a kept disc and the coast's cliffs (WorldTerrain.CLIFF_LOOK) break it.
const SPUR_RELIEF := 80.0
const CROSS_STEP := 100.0

func test_spurs_cut_a_flank_into_ridges_and_hollows():
	var t := WorldTerrain.new(_wadis())
	var p := t.plan
	var radius := t.radius
	for i in p.shapes.ranges.size():
		var g: Dictionary = p.shapes.ranges[i]
		var spine: PackedVector3Array = g.spine
		var along := _along(spine, radius)
		var out: float = 0.5 * g.half_width / radius
		for side: float in [-1.0, 1.0]:
			var runs: Array[PackedFloat64Array] = [PackedFloat64Array()]
			var m := WorldPlan.PASS_FROM * along[-1]
			var s := 0
			while m <= (1.0 - WorldPlan.PASS_FROM) * along[-1]:
				while along[s + 1] < m:
					s += 1
				var q := spine[s].lerp(spine[s + 1], (m - along[s]) / (along[s + 1] - along[s])).normalized()
				var across := q.cross(spine[s + 1] - spine[s]).normalized() * side
				var d := (q * cos(out) + across * sin(out)).normalized()
				m += CROSS_STEP
				if p.keep_weight(d) > 0.0 or p.nearest_shore_m(d) < WorldTerrain.CLIFF_LOOK \
						or p.shapes.canyon_at(d, p.map.cell_number(d)).x < INF:
					if not runs[-1].is_empty():
						runs.append(PackedFloat64Array())
					continue
				runs[-1].append(t.height_at(d))
			var need := 0
			var crests := 0
			var metres := 0.0
			for run in runs:
				need += floori(run.size() * CROSS_STEP / WorldPlan.SPUR_EVERY.y)
				crests += _crests(run, SPUR_RELIEF)
				metres += run.size() * CROSS_STEP
			gut.p("range %d side %d: %d crests over %.0f m of flank (%d runs), %d wanted" % [i, side, crests, metres, runs.size(), need])
			assert_gte(crests, need, "range %d side %d: a crest a SPUR_EVERY.y" % [i, side])
			assert_gt(crests, 0, "range %d side %d has a crest" % [i, side])

## How many of `heights`' local highs stand `relief` or more over the lowest
## ground on either side of them before the ground rises higher (or the run
## ends).
static func _crests(heights: PackedFloat64Array, relief: float) -> int:
	var count := 0
	for k in range(1, heights.size() - 1):
		var h := heights[k]
		if h < heights[k - 1] or h <= heights[k + 1]:
			continue
		var low_left := h
		var e := k - 1
		while e >= 0 and heights[e] <= h:
			low_left = minf(low_left, heights[e])
			e -= 1
		var low_right := h
		e = k + 1
		while e < heights.size() and heights[e] <= h:
			low_right = minf(low_right, heights[e])
			e += 1
		if h - low_left >= relief and h - low_right >= relief:
			count += 1
	return count

## spur_m is the way to the nearest spur's centreline and its crest's height
## there, against every segment of every spur tried, at 200 points by a range
## within their nearest spur's reach (where its listing promises it).
func test_spur_m_is_the_way_to_the_nearest_spur():
	var p := _wadis().plan()
	var radius := p.shapes.radius_m
	assert_gt(p.shapes.spurs.size(), 0, "WADIS has spurs")
	var rng := RandomNumberGenerator.new(); rng.seed = 31
	var checked := 0
	var tries := 0
	while checked < 200 and tries < 20000 and not p.shapes.spurs.is_empty():
		tries += 1
		var g: Dictionary = p.shapes.ranges[rng.randi() % p.shapes.ranges.size()]
		var at: Vector3 = g.spine[rng.randi() % g.spine.size()]
		var d := _off(at, rng.randf() * g.half_width / radius, rng)
		var want := _nearest_spur(p, d)
		if want.x * radius > want.z:
			continue
		var got := p.shapes.spur_m(d, p.map.cell_of(d))
		assert_almost_eq(got.x, want.x * radius, 1.0, "metres to the nearest spur")
		assert_almost_eq(got.y, want.y, 1.0, "its crest's height there")
		checked += 1
	gut.p("%d points within a spur's reach of %d tried" % [checked, tries])
	assert_eq(checked, 200)

## Vector3(radians from `d` to the nearest point of any spur's path, its crest's
## height there, that spur's reach), every segment tried.
func _nearest_spur(p: WorldPlan, d: Vector3) -> Vector3:
	var out := Vector3(INF, 0.0, 0.0)
	for s: Dictionary in p.shapes.spurs:
		var at := _nearest_on(s.path, d)
		if at.x < out.x:
			var k := int(at.y)
			out = Vector3(at.x, lerpf(s.height[k], s.height[k + 1], at.z), s.reach)
	return out

## Foothills (smaller WADIS spec §6), on every planned world with ranges
## (_land_worlds): out from each range along the normal of each point of its
## spine, each way, on every line clear of the rest (_foothill_line): from the
## flank's foot over WorldTerrain.FOOTHILL_BAND.x the ground stands over the
## base by at most FOOTHILL_MOST of the spine's height there and the land's
## detail (DETAIL_REACH), and on FOOTHILL_SHOWN of each group's lines or more
## by FOOTHILL_SHOW of that or more somewhere; the plan lets the hills stand
## FOOTHILL_FOOT of that at the foot of every line; and FOOTHILL_BAND.y past
## the foot they are gone, the ground
## within its land's detail of the base. Foothills ring every group with
## FOOTHILL_LINES clear lines or more (the rest face the sea, plateaus,
## canyons or kept discs too closely to test); and none stand in its valleys.
## The ground's hills are a noise FOOTHILL_WAVE across under the plan's
## height, so one trough can lie over several neighbouring lines: on TAROR-91
## (2026-12-03) group 0 shows on 8 of its 12, the 4 that do not side by side
## (range 0's points 12 to 16), the plan letting 0.7 to 0.85 of the most stand
## at each foot; every other group shows on 0.84 of its lines or more
## (test_valleys_lie_between_a_group_s_ranges_on_open_floors).
const FOOTHILL_STEP := 50.0
const FOOTHILL_SHOW := 0.3
const FOOTHILL_FOOT := 0.5
const FOOTHILL_LINES := 5
const FOOTHILL_SHOWN := 0.6

func test_foothills_ring_a_group_s_outer_flanks():
	var groups := 0
	for r in _land_worlds():
		groups += _foothills_ring(r)
	assert_gt(groups, 0, "groups with clear lines out from their outer flanks")

## The foothill test on world `w`; the number of its groups with
## FOOTHILL_LINES clear lines or more (each is judged).
func _foothills_ring(w: WorldRecipe) -> int:
	var p := w.plan()
	var radius := p.shapes.radius_m
	var reach: Dictionary = WorldPlan.DETAIL_REACH
	var f := PackedFloat64Array(); f.resize(WorldPlan.S_SIZE)
	var band := WorldTerrain.FOOTHILL_BAND
	var lines := {}
	var shown := {}
	var low_feet := 0
	var over := 0
	var left := 0
	var worst := 0.0
	for i in p.shapes.ranges.size():
		var r: Dictionary = p.shapes.ranges[i]
		var spine: PackedVector3Array = r.spine
		var half: float = r.half_width
		for k in range(2, spine.size() - 2):
			var normal := spine[k].cross(WorldPlan._heading_at(spine, k))
			for side: float in [-1.0, 1.0]:
				var way := normal * side
				if not _foothill_line(p, i, k, way):
					continue
				lines[r.group] = lines.get(r.group, 0) + 1
				var tall: float = WorldTerrain.FOOTHILL_MOST * r.height[k]
				var foot := _out_along(spine[k], way, half, radius)
				p.sample(foot, f)
				if f[WorldPlan.S_FOOTHILL] < FOOTHILL_FOOT * tall:
					low_feet += 1
				var most := -INF
				var m := 0.0
				while m <= band.x:
					var d := _out_along(spine[k], way, half + m, radius)
					p.sample(d, f)
					var rise := _ground_on(w, d) - f[WorldPlan.S_BASE]
					most = maxf(most, rise)
					worst = maxf(worst, rise / r.height[k])
					if rise > tall + reach[WorldPlan.land_in(f)]:
						over += 1
					m += FOOTHILL_STEP
				if most >= FOOTHILL_SHOW * tall:
					shown[r.group] = shown.get(r.group, 0) + 1
				var far := _out_along(spine[k], way, half + band.y, radius)
				p.sample(far, f)
				if f[WorldPlan.S_FOOTHILL] != 0.0 or _ground_on(w, far) - f[WorldPlan.S_BASE] > reach[WorldPlan.land_in(f)]:
					left += 1
	gut.p("%s: foothill lines by group %s, showing hills of %.1f%% of the spine's height or more %s, the tallest %.3f of it; %d feet under %.1f%%, %d over the most, %d left at the band's edge" % [
		w.name, str(lines), 100.0 * FOOTHILL_SHOW * WorldTerrain.FOOTHILL_MOST, str(shown), worst, low_feet,
		100.0 * FOOTHILL_FOOT * WorldTerrain.FOOTHILL_MOST, over, left])
	assert_eq(low_feet, 0, "%s: the plan lets the hills stand at every outer flank's foot" % w.name)
	assert_eq(over, 0, "%s: points where the hills stand over FOOTHILL_MOST of the spine's height" % w.name)
	assert_eq(left, 0, "%s: lines with hills left at the band's far edge" % w.name)
	var judged := 0
	for g: int in lines:
		if lines[g] < FOOTHILL_LINES:
			continue
		judged += 1
		assert_gte(float(shown.get(g, 0)), FOOTHILL_SHOWN * lines[g],
			"%s: the hills show on three lines in five of group %d's" % [w.name, g])
	# On WADIS 59 lines and 9 (2026-12-01): most of the second group's outer
	# flanks face the sea, a plateau, a canyon or Wadoo; but both are judged.
	if w == _land_worlds()[0]:
		assert_eq(judged, _range_groups(p).size(), "WADIS: every group has FOOTHILL_LINES clear lines or more")
	return judged

## `d` moved `metres` along `way` (a direction at right angles to it).
func _out_along(d: Vector3, way: Vector3, metres: float, radius: float) -> Vector3:
	var a := metres / radius
	return (d * cos(a) + way.normalized() * sin(a)).normalized()

## True if the line out from point `k` of range `i`'s spine along `way`, from
## half its half-width to FOOTHILL_BAND.y and a cell past its foot, is clear of
## the rest: that range's spine is the nearest of its own (no bend folds back
## on it); every other range's spine is its half-width, the band and a cell
## more away (no other range's flank, valley or foothills), and the point is
## past the end of every other range of its group on that side by
## FOOTHILL_BAND.y and that range's half-width or more (a valley's mouth opens
## before the hills begin, WorldPlan._flank_sides); and it lies on land
## a beach, FOOTHILL_SHORE and a cell from the water, with no plateau, canyon
## or kept disc's weight, and a kept disc's radius, blend and FOOTHILL_KEEP.y
## cells and a half from its place; and it is not a place's mountain's
## escarpment.
func _foothill_line(p: WorldPlan, i: int, k: int, way: Vector3) -> bool:
	var radius := p.shapes.radius_m
	var edge := CubeSphere.edge_m(radius, PlanMap.PLAN_DEPTH)
	var r: Dictionary = p.shapes.ranges[i]
	var half: float = r.half_width
	var band := WorldTerrain.FOOTHILL_BAND
	var f := PackedFloat64Array(); f.resize(WorldPlan.S_SIZE)
	var from: Vector3 = r.spine[k]
	# A place's mountain's face toward the place is an escarpment, with no
	# foothills (smaller WADIS spec §7; test_wadoos_mountain_is_a_groups_first_range_facing_it).
	if r.has("escarpment_toward"):
		var toward: Vector3 = r.escarpment_toward
		var scarp := signf(toward.dot(WorldPlan._flank_normal(r.spine, WorldPlan._nearest_point(r.spine, toward))))
		if signf(way.dot(WorldPlan._flank_normal(r.spine, k))) == scarp:
			return false
	for j in p.shapes.ranges.size():
		var o: Dictionary = p.shapes.ranges[j]
		if j == i or o.group != r.group:
			continue
		var spine: PackedVector3Array = o.spine
		var at := _nearest_on(spine, from)
		if (_foot(spine, from) - from).dot(way) <= 0.0:
			continue
		var last := spine.size() - 1
		var tip := -1
		if at.y == 0.0 and at.z == 0.0:
			tip = 0
		elif at.y == last - 1 and at.z == 1.0:
			tip = last
		if tip < 0:
			return false
		var out := WorldPlan._heading_at(spine, tip) * (1.0 if tip == last else -1.0)
		if (from - spine[tip]).dot(out) * radius < band.y + o.half_width:
			return false
	var ends: Array[float] = [half * 0.5, half, half + band.y * 0.5, half + band.y + edge]
	for m in ends:
		var d := _out_along(r.spine[k], way, m, radius)
		if _nearest_on(r.spine, d).x * radius < m - 50.0:
			return false
		for j in p.shapes.ranges.size():
			if j != i and _nearest_on(p.shapes.ranges[j].spine, d).x * radius < p.shapes.ranges[j].half_width + band.y + edge:
				return false
		p.sample(d, f)
		if f[WorldPlan.S_SHORE] < WorldPlan.BEACH_WIDTH + WorldPlan.FOOTHILL_SHORE + edge or f[WorldPlan.S_PLATEAU] > 0.0 \
				or f[WorldPlan.S_CANYON] < INF or f[WorldPlan.S_KEEP] > 0.0:
			return false
		for n in p._keep_dirs.size():
			if d.angle_to(p._keep_dirs[n]) * radius < p._keep_radius[n] + p._keep_blend[n] + (WorldPlan.FOOTHILL_KEEP.y + 1.5) * edge:
				return false
	return true

## Valleys (smaller WADIS spec §6), on every planned world with groups
## (_land_worlds): between each pair of neighbours in a group, at
## VALLEY_STATIONS points of the shorter's spine spread over where the
## other's lies across from it (its nearest point not one of its ends), across
## from spine to spine every VALLEY_STEP: the lowest base is open ground
## (plains or dunes), the ground there over sea level and LAND_ABOVE, on a
## floor VALLEY_WIDE across (the run round its least lifted point where the
## ranges lift the base, S_LIFT, under WorldPlan.VALLEY_FLAT: the floor the
## plan draws, VALLEY_FLOOR or VALLEY_FLOOR_CELLS cells across); and no foothills stand anywhere across it (none
## over VALLEY_HILLS metres: by the stations at a valley's mouth, the last of a
## cap's foothills fading out may blend into a cell).
const VALLEY_STATIONS := 20
const VALLEY_STEP := 25.0
const VALLEY_WIDE := Vector2(500.0, 3000.0)
const VALLEY_HILLS := 1.0

func test_valleys_lie_between_a_group_s_ranges_on_open_floors():
	var pairs := 0
	var bad := {}
	for w in _land_worlds():
		pairs += _valleys_lie(w, bad)
	assert_gte(pairs, 3, "valleys between neighbours")
	for k: String in bad:
		gut.p("%s: %d" % [k, bad[k]])
	assert_eq(bad, {})

## The valley test on world `w`, its faults counted into `bad` by kind; the
## number of its neighbour pairs.
func _valleys_lie(w: WorldRecipe, bad: Dictionary) -> int:
	var p := w.plan()
	var radius := p.shapes.radius_m
	var f := PackedFloat64Array(); f.resize(WorldPlan.S_SIZE)
	var pairs := _neighbour_pairs(p)
	if w == _land_worlds()[0]:
		assert_gte(pairs.size(), 3, "WADIS's valleys")
	for pair: Vector2i in pairs:
		var a: PackedVector3Array = p.shapes.ranges[pair.x].spine
		var b: PackedVector3Array = p.shapes.ranges[pair.y].spine
		var shorter := a if _along(a, radius)[-1] <= _along(b, radius)[-1] else b
		var other := b if shorter == a else a
		# Its points across from the other's (whose nearest point is not one
		# of its ends) and a half-width or more from its own ends, whose caps
		# open the valley's mouths.
		var cap: float = p.shapes.ranges[pair.x if shorter == a else pair.y].half_width
		var along := _along(shorter, radius)
		var across: Array[int] = []
		for k in range(1, shorter.size() - 1):
			var at := _nearest_on(other, shorter[k])
			if (at.y > 0.0 or at.z > 0.0) and (at.y < other.size() - 2 or at.z < 1.0) 					and along[k] >= cap and along[k] <= along[-1] - cap:
				across.append(k)
		assert_gte(across.size(), 2, "%s: ranges %d and %d lie across from each other" % [w.name, pair.x, pair.y])
		if across.size() < 2:
			continue
		var widths := PackedFloat64Array()
		var mouths := 0
		for n in VALLEY_STATIONS:
			# Spread evenly over the points across, between them where the
			# spine has fewer.
			var at := lerpf(across[0], across[-1], n / float(VALLEY_STATIONS - 1))
			var seg := mini(floori(at), shorter.size() - 2)
			var from := shorter[seg].slerp(shorter[seg + 1], at - seg).normalized()
			var to := _foot(other, from)
			var span := from.angle_to(to) * radius
			var axis := from.cross(to).normalized()
			var bases := PackedFloat64Array()
			var lifts := PackedFloat64Array()
			var points := PackedVector3Array()
			var m := 0.0
			while m <= span:
				var d := from.rotated(axis, m / radius)
				p.sample(d, f)
				if f[WorldPlan.S_FOOTHILL] > VALLEY_HILLS:
					bad["%s: foothills in a valley" % w.name] = bad.get("%s: foothills in a valley" % w.name, 0) + 1
				points.append(d)
				bases.append(f[WorldPlan.S_BASE])
				lifts.append(f[WorldPlan.S_LIFT])
				m += VALLEY_STEP
			# The floor: the run round the least lifted point (the middle of
			# the least, if it is a run) where the lift is under VALLEY_FLAT.
			var least := 0
			for e in lifts.size():
				if lifts[e] < lifts[least]:
					least = e
			var last := least
			while last < lifts.size() - 1 and lifts[last + 1] == lifts[least]:
				last += 1
			least = (least + last) / 2
			var lo := least
			while lo > 0 and lifts[lo - 1] < WorldPlan.VALLEY_FLAT:
				lo -= 1
			var hi := least
			while hi < lifts.size() - 1 and lifts[hi + 1] < WorldPlan.VALLEY_FLAT:
				hi += 1
			var low := lo
			for e in range(lo, hi + 1):
				if bases[e] < bases[low]:
					low = e
			p.sample(points[low], f)
			if f[WorldPlan.S_SHORE] < WorldPlan.BEACH_WIDTH:
				# A valley's mouth on the coast: the sea or its beach in the
				# floor, judged inland.
				mouths += 1
				continue
			var land := p.land_at(points[low])
			if land != WorldPlan.Land.PLAINS and land != WorldPlan.Land.DUNES:
				bad["%s: a floor not open ground" % w.name] = bad.get("%s: a floor not open ground" % w.name, 0) + 1
			if bases[low] <= p.sea_level + WorldPlan.LAND_ABOVE:
				bad["%s: a floor under sea level and LAND_ABOVE" % w.name] = bad.get("%s: a floor under sea level and LAND_ABOVE" % w.name, 0) + 1
			var wide := (hi - lo) * VALLEY_STEP
			widths.append(wide)
			if wide < VALLEY_WIDE.x or wide > VALLEY_WIDE.y:
				bad["%s: a floor not VALLEY_WIDE across" % w.name] = bad.get("%s: a floor not VALLEY_WIDE across" % w.name, 0) + 1
		gut.p("%s (peak %.0f m, radius %.0f m, cells %.0f m): ranges %d and %d: floors %s m across, %d stations at a mouth on the coast" % [
			w.name, p.dials.peak, radius, CubeSphere.edge_m(radius, PlanMap.PLAN_DEPTH), pair.x, pair.y, str(Array(widths)), mouths])
	return pairs.size()

## The planned worlds the land's rules are tried on: WADIS, the first five
## rolled planned deserts, and seeds 139, 248 and 119's (as fp_*.txt's
## fingerprints were taken on), built once.
func _land_worlds() -> Array[WorldRecipe]:
	if _land.is_empty():
		_land.append(_wadis())
		for sd in 10000:
			var r := WorldRecipe.from_seed(sd)
			if r.is_desert() and r.plan() != null:
				_land.append(r)
				if _land.size() == 6:
					break
		for sd in [139, 248, 119]:
			var r := WorldRecipe.from_seed(sd)
			if r.is_desert() and r.plan() != null:
				_land.append(r)
	return _land

var _land: Array[WorldRecipe] = []

## The ground's height at `d` on world `w` (a terrain each, kept).
func _ground_on(w: WorldRecipe, d: Vector3) -> float:
	if w == _land_worlds()[0]:
		return _ground(d)
	if not _terrains.has(w.seed):
		_terrains[w.seed] = WorldTerrain.new(w)
	return (_terrains[w.seed] as WorldTerrain).height_at(d)

var _terrains := {}

func test_every_canyon_reaches_the_sea_or_a_basin_and_never_climbs():
	var p := _wadis().plan()
	# The dial's 4; the lab's canyon (a basin too) is its own (2026-12-04).
	assert_eq(p.shapes.canyons.filter(func(c): return not c.has("joins") and not c.has("lab")).size(), 4)
	for c in p.shapes.canyons:
		var f: PackedFloat32Array = c.floor
		for i in range(1, f.size()):
			assert_true(f[i] <= f[i - 1] + 1e-3, "a canyon's floor climbs toward its mouth")
		assert_true(c.mouth == &"beach" or c.mouth == &"basin" or c.has("joins"))

func test_a_canyon_ends_on_a_beach():
	assert_true(_wadis().plan().shapes.canyons.any(func(c): return c.mouth == &"beach"))

func test_every_canyon_floor_takes_the_starter():
	for c in _wadis().plan().shapes.canyons:
		assert_gte(Array(c.half_floor).min() * 2.0, 150.0)

func test_canyon_floors_stay_over_the_sea_until_their_mouth():
	var p := _wadis().plan()
	var bad := {}
	for c: Dictionary in p.shapes.canyons:
		var path: PackedVector3Array = c.path
		var f: PackedFloat32Array = c.floor
		var n := path.size()
		for i in n:
			var w := Vector2(c.half_floor[i] * 2.0, c.rim[i])
			if w.x < WorldPlan.CANYON_FLOOR_WIDTH.x - 1e-3 or w.x > WorldPlan.CANYON_FLOOR_WIDTH.y + 1e-3:
				bad["the floor's width is within CANYON_FLOOR_WIDTH"] = w.x
			if w.y <= 0.0:
				bad["the walls stand over the floor"] = w.y
			var mouth: bool = i == n - 1 and c.mouth == &"beach"
			if not mouth and f[i] < p.sea_level + WorldPlan.CANYON_LAND_FLOOR - 1e-3:
				bad["over the sea until the mouth"] = f[i]
			if not mouth and p.nearest_shore_m(path[i]) <= 0.0:
				bad["on land until the mouth"] = i
		if c.mouth == &"beach":
			assert_lte(p.nearest_shore_m(path[-1]), 0.0, "a beach's mouth is at the water")
			assert_almost_eq(f[-1], p.sea_level, 1e-3, "and its floor at sea level")
	assert_eq(bad, {})

func test_some_canyon_opens_on_open_ground_by_the_sea():
	# A beach, not a cliff: no range's flank and no plateau at its mouth.
	var p := _wadis().plan()
	assert_true(p.shapes.canyons.any(func(c): return c.mouth == &"beach" \
			and p.map.at(WorldPlan.S_MOUNTAIN, c.path[-2]) == 0.0 and p.map.at(WorldPlan.S_PLATEAU, c.path[-2]) == 0.0))

func test_with_no_canyon_on_a_beach_the_nearest_is_rerouted_to_one():
	# WADIS's first draw opens on its beaches, so take those canyons away: the
	# reroute must then bring one of the rest to a beach, in its place.
	var r := _wadis()
	var p := WorldPlan.build(r)
	var rest := p.shapes.canyons.filter(func(c): return not c.has("joins") and not p._on_beach(c))
	assert_gt(rest.size(), 0)
	p.shapes.canyons.assign(rest)
	var draw := PlanCanyons.new(p, r, p._corner_dirs())
	for i in rest.size():
		draw.mark(i)
	draw.to_beach()
	assert_eq(p.shapes.canyons.size(), rest.size(), "rerouted in place, not added")
	assert_true(p.shapes.canyons.any(func(c): return p._on_beach(c)))
	for c in p.shapes.canyons:
		var f: PackedFloat32Array = c.floor
		for i in range(1, f.size()):
			assert_true(f[i] <= f[i - 1] + 1e-3, "a rerouted floor climbs toward its mouth")
		assert_gte(Array(c.half_floor).min() * 2.0, WorldPlan.CANYON_FLOOR_WIDTH.x)

func test_one_or_two_branches_meet_their_parents_floor():
	var p := _wadis().plan()
	var radius := _wadis().radius_m
	var branches := p.shapes.canyons.filter(func(c): return c.has("joins"))
	assert_between(branches.size(), 1, 2)
	for b: Dictionary in branches:
		assert_eq(b.mouth, &"")
		var parent: Dictionary = p.shapes.canyons[b.joins]
		assert_false(parent.has("joins"), "a branch joins a canyon, not a branch")
		var end: Vector3 = b.path[-1]
		var at := _nearest_on(parent.path, end)
		assert_lt(at.x * radius, 0.5, "its last point is on its parent's path")
		assert_almost_eq(b.floor[-1], lerpf(parent.floor[int(at.y)], parent.floor[int(at.y) + 1], at.z), 0.01,
			"and its floor is its parent's there")

func test_canyon_at_is_the_nearest_canyon_whose_walls_reach():
	var p := _wadis().plan()
	var radius := _wadis().radius_m
	var out := PackedFloat64Array(); out.resize(WorldPlan.S_SIZE)
	var rng := RandomNumberGenerator.new(); rng.seed = 15
	var inside := 0
	var outside := 0
	for k in 600:
		var d: Vector3
		if k % 5 == 4:
			d = _dir(rng)
		else:
			# Within one and a half reaches of a canyon's point.
			var c: Dictionary = p.shapes.canyons[rng.randi_range(0, p.shapes.canyons.size() - 1)]
			var i := rng.randi_range(0, c.path.size() - 1)
			var reach: float = c.half_floor[i] + c.rim[i] * WorldPlan.CANYON_WALL_RUN
			d = _off(c.path[i], rng.randf() * 1.5 * reach / radius, rng)
		var want := _brute_canyon(p, d)
		var got := p.shapes.canyon_at(d, PlanShapes.cell_index(p.map.cell_of(d)))
		# sample() fills the canyon's fields from canyon_at (a direction is
		# good to a few millimetres in single precision).
		p.sample(d, out)
		var filled := Vector3(out[WorldPlan.S_CANYON], out[WorldPlan.S_CANYON_FLOOR], out[WorldPlan.S_CANYON_RIM])
		if is_inf(got.x):
			assert_eq(filled, got)
		else:
			assert_almost_eq(filled, got, Vector3(1e-4, 1e-3, 1e-3))
		if is_inf(want.x):
			assert_eq(got, Vector3(INF, 0.0, 0.0))
			outside += 1
		else:
			assert_almost_eq(got.x, want.x, 1e-3)
			assert_almost_eq(got.y, want.y, 0.01)
			assert_almost_eq(got.z, want.z, 0.01)
			inside += 1
	assert_gt(inside, 300)
	assert_gt(outside, 100)

func test_a_canyons_walls_top_the_ground_and_its_detail_where_they_end():
	# Leaving a canyon's reach makes no seam: there, either side of every point
	# of its path, its walls stand over the base and the most detail the land
	# there may add (DETAIL_REACH), so close-up detail cannot open one.
	# Both sides of each of the canyons' path points: some 400 points with the
	# plateau regions WorldPlan.PLATEAU_REGIONS draws.
	var walls := _walls_short(_wadis().plan())
	# 694 with 3 ranges, 518 with WADIS's 6 in groups (2026-12-01): its
	# canyons are shorter where the ranges fill more of the land.
	assert_gt(walls.y, 400)
	assert_eq(walls.x, 0, "walls under the ground and its detail where they end")

func test_every_rim_settles_on_wadis_and_a_handful_of_worlds():
	# The rim is looked for out to where the walls end, at most
	# CANYON_RIM_LOOKS times; on these (ranges' flanks among them) every one
	# settles, with no error, and its walls top the ground and its detail.
	var recipes: Array[WorldRecipe] = [_wadis()]
	for s in [119, 139, 141, 248]:
		recipes.append(WorldRecipe.from_seed(s))
	for r in recipes:
		assert_true(r.is_desert())
		var walls := _walls_short(WorldPlan.build(r))
		assert_gt(walls.y, 200, r.name)
		assert_eq(walls.x, 0, "%s: walls under the ground and its detail where they end" % r.name)
	assert_push_error(0, "every rim settles, and nothing else goes wrong")

## Plans that once logged an error, and plenty of others: WADIS and 20 rolled
## deserts (ZEKES-59, seed 458, kept a branch that fell short of its parent's
## floor when its ranges came to stand in groups). Each builds with no error,
## its canyons (if any) with a branch. About 10 s.
func test_rolled_deserts_plan_without_errors():
	var recipes: Array[WorldRecipe] = [_wadis()]
	for s in [458, 119, 139, 248, 8, 71, 77, 95, 102, 107, 116, 135, 147, 296, 348, 375, 461, 501, 618, 675]:
		recipes.append(WorldRecipe.from_seed(s))
	var t := Time.get_ticks_msec()
	for r in recipes:
		assert_true(r.is_desert(), r.name)
		var p := WorldPlan.build(r)
		var branches := p.shapes.canyons.filter(func(c: Dictionary) -> bool: return c.has("joins")).size()
		if not p.shapes.canyons.is_empty():
			assert_gt(branches, 0, "%s: a branch" % r.name)
	gut.p("%d plans in %d ms" % [recipes.size(), Time.get_ticks_msec() - t])
	var said := []
	for e in get_errors():
		said.append("%s %s" % [e.code, e.rationale])
	assert_push_error(0, "no plan logs an error: %s" % [said])
	assert_engine_error(0, "and no engine error")

## The dial's canyons keep CANYON_KEEP_CLEAR's room past Wadoo's disc, walls and
## all; the lab's canyon is exempt (smaller WADIS spec §7) and keeps out of the
## disc and its blend alone (test_the_lab_canyon_opens_on_a_dry_basin_outside_the_kept_disc,
## and test_nothing_planned_comes_near_wadoo's samples).
func test_no_canyon_reaches_wadoos_disc():
	var p := _wadis().plan()
	var radius := _wadis().radius_m
	var wadoo := SystemDesign.dir_of(-2.16, -171.97)
	var nearest := INF
	for c: Dictionary in p.shapes.canyons:
		if c.has("lab"):
			continue
		var path: PackedVector3Array = c.path
		for s in path.size() - 1:
			var reach := maxf(c.half_floor[s] + c.rim[s] * WorldPlan.CANYON_WALL_RUN,
				c.half_floor[s + 1] + c.rim[s + 1] * WorldPlan.CANYON_WALL_RUN)
			nearest = minf(nearest, _segment_rad(path, s, wadoo) * radius - reach)
	assert_gte(nearest, 3500.0, "the walls and all keep out of the kept disc and its blend")
	var out := PackedFloat64Array(); out.resize(WorldPlan.S_SIZE)
	var rng := RandomNumberGenerator.new(); rng.seed = 16
	for k in 300:
		var d := _off(wadoo, sqrt(rng.randf()) * 3500.0 / radius, rng)
		p.sample(d, out)
		assert_true(is_inf(out[WorldPlan.S_CANYON]) or _cut_by_lab(p, d))

## True if the lab's canyon's walls reach `d`.
func _cut_by_lab(p: WorldPlan, d: Vector3) -> bool:
	if p.lab_canyon < 0:
		return false
	var c: Dictionary = p.shapes.canyons[p.lab_canyon]
	var path: PackedVector3Array = c.path
	for s in path.size() - 1:
		var reach := maxf(c.half_floor[s] + c.rim[s] * WorldPlan.CANYON_WALL_RUN,
			c.half_floor[s + 1] + c.rim[s + 1] * WorldPlan.CANYON_WALL_RUN)
		if _segment_rad(path, s, d) * p.shapes.radius_m <= reach:
			return true
	return false

func test_a_desert_with_no_sea_digs_its_canyons_basins():
	var p := _desert_with(func(d: PlanDials): return d.sea == 0.0 and d.canyons >= 2).plan()
	var mains := p.shapes.canyons.filter(func(c): return not c.has("joins"))
	assert_eq(mains.size(), p.dials.canyons)
	for c in mains:
		assert_eq(c.mouth, &"basin")

func test_a_corner_on_a_face_edge_is_one_corner():
	var m := PlanMap.new(2)
	var n := PlanMap.CELLS
	# Face 0's edge u = 1 is face 5's edge u = -1.
	m.set_corner(1, 0, n, 17, 3.5)
	assert_eq(m.corner(1, 5, 0, 17), 3.5)
	assert_eq(m.corner(0, 5, 0, 17), 0.0, "and no other field")
	# Every corner on a face's edge, grouped by its direction: one value set on
	# one copy is what every copy holds.
	var groups := {}
	for face in CubeSphere.FACES:
		for j in PlanMap.SIDE:
			for i in PlanMap.SIDE:
				if i % n == 0 or j % n == 0:
					var d := m.corner_dir(face, i, j)
					if not groups.has(d):
						groups[d] = []
						m.set_corner(0, face, i, j, groups.size())
					groups[d].append(Vector3i(face, i, j))
	assert_eq(groups.size(), 12 * (n - 1) + 8, "each edge's corners and the cube's, once")
	var threes := 0
	for d: Vector3 in groups:
		var copies: Array = groups[d]
		var first: Vector3i = copies[0]
		threes += 1 if copies.size() == 3 else 0
		for c: Vector3i in copies:
			assert_eq(m.corner(0, c.x, c.y, c.z), m.corner(0, first.x, first.y, first.z))
			assert_true(d.is_equal_approx(CubeSphere.direction(c.x, -1.0 + 2.0 * c.y / n, -1.0 + 2.0 * c.z / n)))
	assert_eq(threes, 8, "the cube's corners are shared by three faces")

func test_a_cell_is_the_quadtree_node_at_plan_depth():
	var m := PlanMap.new(1)
	var rng := RandomNumberGenerator.new(); rng.seed = 3
	for k in 3000:
		var d := _dir(rng)
		assert_eq(m.cell_of(d), CubeSphere.key_for(d, PlanMap.PLAN_DEPTH))

func test_at_is_bilinear_in_the_cell():
	var m := PlanMap.new(1)
	m.set_corner(0, 3, 10, 20, 1.0)
	m.set_corner(0, 3, 11, 20, 2.0)
	m.set_corner(0, 3, 10, 21, 3.0)
	m.set_corner(0, 3, 11, 21, 4.0)
	var r := CubeSphere.node_rect(Vector4i(3, PlanMap.PLAN_DEPTH, 10, 20))
	var d := CubeSphere.direction(3, r.x + r.z * 0.25, r.y + r.z * 0.5)
	assert_almost_eq(m.at(0, d), 1.0 * 0.375 + 2.0 * 0.125 + 3.0 * 0.375 + 4.0 * 0.125, 1e-4)

func test_a_sample_is_at_and_cell_number_to_the_bit():
	# sample() writes out where a direction falls (_locate): it gives every field
	# as at() does and its cell as cell_number does, for directions of any length,
	# on every face and on the faces' edges and corners.
	var p := _wadis().plan()
	var out := PackedFloat64Array(); out.resize(WorldPlan.S_SIZE)
	var rng := RandomNumberGenerator.new(); rng.seed = 41
	var dirs: Array[Vector3] = []
	for k in 2000:
		dirs.append(_dir(rng) * (1.0 if k % 2 == 0 else 3.7))
	for e: Array in _face_edge_points(120):
		dirs.append(e[0])
	for d in dirs:
		assert_eq(p.map.sample(d, out), p.map.cell_number(d))
		for f in WorldPlan.S_SIZE:
			assert_eq(out[f], p.map.at(f, d), "field %d" % f)

func test_every_cell_has_four_neighbours_that_name_it_back():
	var m := PlanMap.new(1)
	var n := PlanMap.CELLS
	var rng := RandomNumberGenerator.new(); rng.seed = 4
	var cells: Array[Vector4i] = []
	for face in CubeSphere.FACES:
		for k in n:
			cells.append_array([Vector4i(face, PlanMap.PLAN_DEPTH, k, 0), Vector4i(face, PlanMap.PLAN_DEPTH, k, n - 1),
				Vector4i(face, PlanMap.PLAN_DEPTH, 0, k), Vector4i(face, PlanMap.PLAN_DEPTH, n - 1, k)])
		for k in 50:
			cells.append(Vector4i(face, PlanMap.PLAN_DEPTH, rng.randi_range(0, n - 1), rng.randi_range(0, n - 1)))
	for c in cells:
		var near := m.neighbours(c)
		assert_eq(near.size(), 4)
		var centre := _centre(c)
		for o in near:
			assert_true(m.neighbours(o).has(c), "%s and %s" % [c, o])
			assert_almost_eq(centre.angle_to(_centre(o)), PI * 0.5 / n, 0.3 * PI * 0.5 / n)

func test_bounds_of_a_node_span_the_cells_under_it():
	var m := PlanMap.new(1)
	var cells := 6 * PlanMap.CELLS * PlanMap.CELLS
	var low := PackedFloat32Array(); low.resize(cells)
	var high := PackedFloat32Array(); high.resize(cells)
	var rng := RandomNumberGenerator.new(); rng.seed = 6
	for k in cells:
		low[k] = rng.randf_range(-100.0, 0.0)
		high[k] = low[k] + rng.randf_range(0.0, 100.0)
	m.set_bounds(low, high)
	var deep := Vector4i(4, 9, 300, 17)
	var cell := (4 * PlanMap.CELLS + (17 >> 3)) * PlanMap.CELLS + (300 >> 3)
	assert_eq(m.bounds_of(deep), Vector2(low[cell], high[cell]))
	for key: Vector4i in [Vector4i(2, 0, 0, 0), Vector4i(5, 3, 6, 1), Vector4i(1, 5, 31, 12)]:
		var want := Vector2(INF, -INF)
		var span := 1 << (PlanMap.PLAN_DEPTH - key.y)
		for y in range(key.w * span, (key.w + 1) * span):
			for x in range(key.z * span, (key.z + 1) * span):
				var k := (key.x * PlanMap.CELLS + y) * PlanMap.CELLS + x
				want = Vector2(minf(want.x, low[k]), maxf(want.y, high[k]))
		assert_eq(m.bounds_of(key), want)

func test_the_plan_bounds_hold_its_base():
	var p := _wadis().plan()
	var rng := RandomNumberGenerator.new(); rng.seed = 8
	for k in 2000:
		var d := _dir(rng)
		var b := p.bounds_of(CubeSphere.key_for(d, 8))
		var h := p.map.at(WorldPlan.S_BASE, d)
		assert_between(h, b.x - 1e-3, b.y + 1e-3)
		var top := p.bounds_of(CubeSphere.key_for(d, 2))
		assert_true(top.x <= b.x and top.y >= b.y)

func test_oasis_sites_are_low_level_dry_and_spaced():
	var p := _wadis().plan()
	var oases := p.sites.filter(func(s): return s.kind == PlanSite.Kind.OASIS)
	assert_gte(oases.size(), 6)
	assert_gte(oases.size(), p.dials.oases)
	for s in oases:
		assert_gt(p.nearest_shore_m(s.dir), 0.0)
		assert_eq(p.keep_weight(s.dir), 0.0)
		assert_lt(s.level, 0.3)
		for o in oases:
			if o != s:
				assert_gte(s.dir.angle_to(o.dir) * _wadis().radius_m, WorldPlan.OASIS_SPACING)

## The plan's rules meant in metres keep their metres on a smaller world (the
## smaller WADIS spec §5): WADIS's seed and design at 27,500 m and at 55,000 m reads
## a dune oasis's hollow OASIS_HOLLOW_REACH off (in whole cells, so to within half
## of one) on both. The rules meant in cells (KEEP_CLEAR_CELLS,
## PLATEAU_INLAND_CELLS, PLATEAU_EDGE_CELLS, WorldTerrain.bay_depth and the rest
## their doc comments name) halve in metres with the cell, as they are meant to.
func test_the_plans_metre_rules_keep_their_metres_on_a_smaller_world():
	var metres: Array[float] = []
	for radius: float in [27500.0, 55000.0]:
		var r := _wadis_at_radius(radius)
		assert_eq(r.radius_m, radius)
		var edge := CubeSphere.edge_m(r.radius_m, PlanMap.PLAN_DEPTH)
		metres.append(PlanSites.hollow_cells(r.radius_m) * edge)
		assert_almost_eq(metres[-1], WorldPlan.OASIS_HOLLOW_REACH, 0.5 * edge, "the hollow's reach at %.0f m" % radius)
	assert_almost_eq(metres[0], metres[1], CubeSphere.edge_m(27500.0, PlanMap.PLAN_DEPTH), "the same metres on both")

## Every dune candidate gets the hollow rule, near a face's edge too: there its
## hollow is read through the map, over the edge (PlanSites._around_over_edges).
## Wherever the face's own corners reach, that read agrees with them: on WADIS's
## open dune ground (no range's, plateau's or beach's corners among the five), by
## the corners every SITE_STRIDEth cell, to within HOLLOW_READS_AGREE metres.
## The map's points stand 50 to 100 m from the face's corners (its grid lines are
## not great circles), and the base's roll barely bends between them. A read
## differs more only where a range's or plateau's raised corner (a range's
## weight, or its lift on a valley's stretched flank, S_LIFT) shares a read
## point's cell, and such reads are left out: their share follows the layout (on
## WADIS 5 of 493 with 3 ranges; 17 of 371, up to 6.6 m, with its 6 ranges in
## groups, 2026-12-01), and every other read agreed on both.
const HOLLOW_READS_AGREE := 0.5

func test_a_hollow_read_over_a_face_edge_agrees_with_the_faces_own():
	var p := _wadis().plan()
	var dirs := p._corner_dirs()
	var sites := PlanSites.new(p)
	var hollow := PlanSites.hollow_cells(_wadis().radius_m)
	var up := PlanMap.SIDE
	var base := p.map.values_of(WorldPlan.S_BASE)
	var dunes := p.map.values_of(WorldPlan.S_DUNES)
	var shore := p.map.values_of(WorldPlan.S_SHORE)
	var raised := p.map.values_of(WorldPlan.S_MOUNTAIN)
	var lifted := p.map.values_of(WorldPlan.S_LIFT)
	var plateau := p.map.values_of(WorldPlan.S_PLATEAU)
	var worst := 0.0
	var read := 0
	var apart := 0
	var skipped := 0
	for face in CubeSphere.FACES:
		for j in range(hollow, PlanMap.CELLS - hollow, WorldPlan.SITE_STRIDE):
			for i in range(hollow, PlanMap.CELLS - hollow, WorldPlan.SITE_STRIDE):
				var k := (face * up + j) * up + i
				if dunes[k] < WorldPlan.DUNES_FROM or shore[k] < WorldPlan.BEACH_WIDTH:
					continue
				var open := true
				for at in [k, k - hollow, k + hollow, k - hollow * up, k + hollow * up]:
					open = open and raised[at] == 0.0 and lifted[at] == 0.0 and plateau[at] == 0.0 and shore[at] >= WorldPlan.BEACH_WIDTH
				if not open:
					continue
				# The points read, as _around_over_edges takes them: none in a
				# cell with a raised corner.
				var at := dirs[k]
				for next: Vector3 in [dirs[k + 1], dirs[k + up]]:
					var way := (next - at * at.dot(next)).normalized()
					var angle := hollow * at.angle_to(next)
					for side: float in [-1.0, 1.0]:
						var q := (at * cos(angle) + way * (side * sin(angle))).normalized()
						open = open and p.map.at(WorldPlan.S_MOUNTAIN, q) == 0.0 and p.map.at(WorldPlan.S_LIFT, q) == 0.0 								and p.map.at(WorldPlan.S_PLATEAU, q) == 0.0
				if not open:
					skipped += 1
					continue
				var own := 0.25 * (base[k - hollow] + base[k + hollow] + base[k - hollow * up] + base[k + hollow * up])
				var diff := absf(sites._around_over_edges(dirs, k, hollow) - own)
				worst = maxf(worst, diff)
				read += 1
				if diff > HOLLOW_READS_AGREE:
					apart += 1
	gut.p("%d dune corners (%d more by a raised corner left out), %d of them read more than %.1f m apart, the most %.2f m" % [
		read, skipped, apart, HOLLOW_READS_AGREE, worst])
	assert_gt(read, 100, "dune corners read")
	assert_eq(apart, 0, "reads that disagree")

## WADIS's seed and design with its radius tweaked to `radius`.
func _wadis_at_radius(radius: float) -> WorldRecipe:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/systems/kesdra.json"))
	data["bodies"]["p3"]["tweak"]["radius"] = radius
	var r := WorldRecipe.from_seed(_wadis().seed, WorldRecipe.Kind.PLANET)
	SystemDesign.from_data(data).apply_to(r, &"p3")
	return r

func test_a_world_lists_at_least_its_dials_oases():
	# WADIS, the first three deserts by seed, and the smallest of the first twelve.
	var worlds: Array[WorldRecipe] = [_wadis()]
	var small: WorldRecipe = null
	var found := 0
	for sd in 2000:
		var r := WorldRecipe.from_seed(sd)
		if not r.is_desert():
			continue
		found += 1
		if found <= 3:
			worlds.append(r)
		if found <= 12 and (small == null or r.radius_m < small.radius_m):
			small = r
		if found == 12:
			break
	worlds.append(small)
	assert_eq(found, 12, "enough deserts among the seeds")
	for r in worlds:
		var p := r.plan()
		var oases := p.sites.filter(func(s): return s.kind == PlanSite.Kind.OASIS)
		assert_gte(oases.size(), p.dials.oases, "%s (radius %.0f km) lists its dial's oases" % [r.name, r.radius_m / 1000.0])

func test_sites_are_listed_best_first_within_their_kind():
	var p := _wadis().plan()
	for kind in [PlanSite.Kind.OASIS, PlanSite.Kind.SHORE]:
		var last := -INF
		for s in p.sites.filter(func(s): return s.kind == kind):
			assert_gte(s.rank, last)
			last = s.rank
	var kept := p.sites.filter(func(s): return s.kind == PlanSite.Kind.KEPT)
	assert_eq(kept.size(), _wadis().keeps.size())
	assert_eq(kept[0].radius, _wadis().keeps[0].radius)

func test_the_same_seed_plans_the_same_sites():
	var a := _wadis().plan()
	var b := WorldPlan.build(_wadis())
	assert_eq(a.sites.size(), b.sites.size())
	for n in mini(a.sites.size(), b.sites.size()):
		assert_eq(a.sites[n].dir, b.sites[n].dir)
		assert_eq(a.sites[n].heading, b.sites[n].heading)

func test_shore_sites_lie_by_the_water():
	var p := _wadis().plan()
	for s in p.sites.filter(func(s): return s.kind == PlanSite.Kind.SHORE):
		assert_between(p.nearest_shore_m(s.dir), 0.0, 400.0)
		assert_eq(p.keep_weight(s.dir), 0.0)

func test_nothing_planned_comes_near_wadoo():
	var p := _wadis().plan()
	var wadoo := SystemDesign.dir_of(-2.16, -171.97)
	var out := PackedFloat64Array(); out.resize(WorldPlan.S_SIZE)
	# Wadoo's mountain's flank alone comes up to its blend's edge (spec §7), and
	# its weight, read between the map's corners, leaks in by a cell at most:
	# on its side of Wadoo, as much as its flank's a cell in from its foot.
	var g: Dictionary = p.shapes.ranges[p.mountain_range]
	var toward := _foot(g.spine, wadoo) - wadoo
	var leak: float = 1.5 * CubeSphere.edge_m(_wadis().radius_m, PlanMap.PLAN_DEPTH) / g.half_width
	for d in _disc_points(wadoo, 2400.0, 1000):
		p.sample(d, out)
		if (d - wadoo).dot(toward) <= 0.0:
			assert_eq(out[WorldPlan.S_MOUNTAIN], 0.0)
		else:
			assert_lte(out[WorldPlan.S_MOUNTAIN], leak)
		assert_eq(out[WorldPlan.S_PLATEAU], 0.0)
		assert_true(is_inf(out[WorldPlan.S_CANYON]))   # no canyon reaches it, walls and all
		assert_gt(out[WorldPlan.S_SHORE], 0.0)
	for s in p.sites:
		if s.kind != PlanSite.Kind.KEPT:
			assert_gt(s.dir.angle_to(wadoo) * _wadis().radius_m, 2400.0)

func test_keep_weight_is_one_in_the_disc_and_eases_to_nothing_over_the_blend():
	var p := _wadis().plan()
	var radius := _wadis().radius_m
	var wadoo := SystemDesign.dir_of(-2.16, -171.97)
	var keep: Dictionary = _wadis().keeps[0]
	var out := PackedFloat64Array(); out.resize(WorldPlan.S_SIZE)
	for metres in [0.0, 1000.0, 2000.0]:
		assert_eq(p.keep_weight(_off_by(wadoo, metres, 0.7, radius)), 1.0)
	for metres in [2400.0, 2500.0, 20000.0]:
		assert_eq(p.keep_weight(_off_by(wadoo, metres, 2.1, radius)), 0.0)
	var d := _off_by(wadoo, 2200.0, 4.0, radius)
	assert_almost_eq(p.keep_weight(d), 0.5, 1e-3, "halfway over the blend")
	p.sample(d, out)
	assert_eq(out[WorldPlan.S_KEEP], p.keep_weight(d))
	assert_eq(keep.radius, 2000.0)

func test_the_bounds_hold_the_base_less_and_plus_its_detail_the_canyons_and_the_kept_range():
	var p := _wadis().plan()
	var radius := _wadis().radius_m
	var rng := RandomNumberGenerator.new(); rng.seed = 9
	var reach: Dictionary = WorldPlan.DETAIL_REACH
	for k in 3000:
		var d := _dir(rng)
		var b := p.bounds_of(CubeSphere.key_for(d, 7))
		var f := PackedFloat64Array(); f.resize(WorldPlan.S_SIZE)
		p.sample(d, f)
		var land := WorldPlan.land_in(f)
		assert_gte(f[WorldPlan.S_BASE] - reach[land], b.x - 1e-3)
		assert_lte(f[WorldPlan.S_BASE] + reach[land], b.y + 1e-3)
		if not is_inf(f[WorldPlan.S_CANYON]):
			assert_gte(f[WorldPlan.S_CANYON_FLOOR], b.x - 1e-3)
	var wadoo := SystemDesign.dir_of(-2.16, -171.97)
	for d in _disc_points(wadoo, 2400.0, 200):
		var b := p.bounds_of(CubeSphere.key_for(d, 9))
		assert_lte(b.x, -60.0)
		assert_gte(b.y, 300.0)
	assert_lte(p.bounds_of(CubeSphere.key_for(wadoo, 12)).x, -60.0)

## WADIS half across keeps Wadoo's disc as it always was, on the world as the
## seed rolled its size (WorldRecipe.ground_recipe: today's ground, no plan), read
## the same metres east and north of Wadoo (WorldTerrain.ground_dir; the smaller
## WADIS spec §9): heights, stamps and colours to the bit.
func test_wadoos_disc_is_todays_ground_to_the_bit():
	var planned := WorldTerrain.new(_wadis())
	var today := WorldTerrain.new(_wadis().ground_recipe())
	assert_eq(today.radius, _wadis().ground_radius_m)
	for d in _disc_points(SystemDesign.dir_of(-2.16, -171.97), 2000.0, 2000):
		var g := planned.ground_dir(d)
		assert_eq(planned.height_at(d), today.height_at(g))
		assert_eq(planned.colour_at(d, 0.2, 8.0), today.colour_at(g, 0.2, 8.0))
		assert_eq(planned.ground_at(d, 0.2), today.ground_at(g, 0.2))
		assert_eq(planned.in_talus(d), today.in_talus(g))

func test_the_kept_disc_eases_out_without_a_step():
	# today's ground has its own cliffs (towers), so the weight is what is checked
	var p := _wadis().plan()
	var wadoo := SystemDesign.dir_of(-2.16, -171.97)
	var radius := _wadis().radius_m
	for bearing in 36:
		var last := NAN
		for m in range(1900, 2600):
			var w := p.keep_weight(_at(wadoo, float(m), deg_to_rad(bearing * 10.0), radius))
			if m <= 2000: assert_eq(w, 1.0)
			if m >= 2400: assert_eq(w, 0.0)
			if not is_nan(last):
				# smoothstep's steepest over a metre, and the half percent a metre's 32-bit
				# directions are out by on a 400 m blend
				assert_lte(absf(w - last), 1.5 / 400.0 * 1.005)
			last = w

## keep_weight answers 1 by the dot alone KEEP_INSIDE inside the radius (Task
## 14, for speed): across that cut, centimetre by centimetre, it is still 1 at
## every point the 64-bit great-circle metres put within the radius.
func test_the_keep_weight_s_inside_cut_answers_as_the_metres_do():
	var p := _wadis().plan()
	var wadoo := SystemDesign.dir_of(-2.16, -171.97)
	var radius := _wadis().radius_m
	var k := wadoo.normalized()
	for bearing in 12:
		for c in range(199700, 200050, 7):
			var d := _at(wadoo, c / 100.0, deg_to_rad(bearing * 30.0 + 5.0), radius)
			var cx := d.y * k.z - d.z * k.y
			var cy := d.z * k.x - d.x * k.z
			var cz := d.x * k.y - d.y * k.x
			var dot := d.x * k.x + d.y * k.y + d.z * k.z
			var metres := atan2(sqrt(cx * cx + cy * cy + cz * cz), dot) * radius
			if metres <= 2000.0:
				assert_eq(p.keep_weight(d), 1.0, "%.2f m off" % metres)

func test_a_planned_desert_reaches_its_peaks_and_its_seabed():
	var t := WorldTerrain.new(_wadis())
	var hs := _heights(t, 20000)
	assert_lt(hs.min(), t.plan.sea_level - 100.0)
	assert_gt(hs.max(), 1000.0)

## Review fix 1: a dune sea's dunes are today's, whole across its interior.
## They rise over its edge only (WorldPlan.DUNES_EDGE of S_DUNES past
## DUNES_FROM). Faded over all of S_DUNES's range they stood at about half
## height at the median. On WADIS's dune seas (land DUNES, outside the kept
## disc), at least SEA_WHOLE of the ground has the plan's dunes
## (WorldTerrain._plan_dunes) whole, at WHOLE or more. The fade toward the
## wind axis's poles is today's own, the same on planned ground and today's,
## so it is printed beside them, not judged.
const SEA_WHOLE := 0.5
const WHOLE := 0.999

func test_a_dune_sea_stands_its_dunes_whole_off_its_edges():
	var t := WorldTerrain.new(_wadis())
	var f := PackedFloat64Array(); f.resize(WorldPlan.S_SIZE)
	var rng := RandomNumberGenerator.new(); rng.seed = 27
	var plan: Array[float] = []
	var poled: Array[float] = []
	while plan.size() < 40000:
		var d := _dir(rng)
		t.plan.sample(d, f)
		if f[WorldPlan.S_KEEP] > 0.0 or WorldPlan.land_in(f) != WorldPlan.Land.DUNES:
			continue
		var s := t._plan_dunes(f)
		plan.append(s)
		poled.append(s * WorldTerrain.pole_fade(d.dot(t.wind_axis)))
	var a := _stand_spread(plan)
	var b := _stand_spread(poled)
	gut.p("the plan's dunes over 40000 points of dune sea: median %.3f, mean %.3f, whole %.3f, under a quarter %.3f" % a)
	gut.p("with the pole fade too: median %.3f, mean %.3f, whole %.3f, under a quarter %.3f" % b)
	assert_gte(a[0], WHOLE, "whole at the median")
	assert_gte(a[2], SEA_WHOLE, "whole across most of the dune seas")
	assert_lt(a[3], 0.25, "few points where under a quarter of the dunes stands")

## [median, mean, share at WHOLE or more, share under 0.25] of `stands`.
static func _stand_spread(stands: Array[float]) -> Array:
	var sorted := stands.duplicate()
	sorted.sort()
	var sum := 0.0
	var whole := 0
	var low := 0
	for s in stands:
		sum += s
		if s >= WHOLE:
			whole += 1
		if s < 0.25:
			low += 1
	var n := float(stands.size())
	return [sorted[stands.size() / 2], sum / n, whole / n, low / n]

## The edge a dune sea's dunes rise over is hundreds of metres wide, so whole
## 40 m dunes rise gently and never in a step. In every plan cell that
## S_DUNES's band (DUNES_FROM to DUNES_FROM + DUNES_EDGE) crosses, S_DUNES at
## its steepest climbs the band over EDGE_LEAST metres or more. The steepest
## is found at the cell's corners, as the cell is bilinear. At EDGE_LEAST the
## dunes' height grows at most 1.5 x 40 m / 300 m, a fifth of a metre a metre:
## half a dune's own lee face.
const EDGE_LEAST := 300.0

func test_a_dune_seas_edge_is_hundreds_of_metres_wide():
	var p := _wadis().plan()
	var radius := _wadis().radius_m
	var m := p.map
	var s := WorldPlan.S_DUNES
	var low := WorldPlan.DUNES_FROM
	var high := WorldPlan.DUNES_FROM + WorldPlan.DUNES_EDGE
	var narrowest := INF
	var widths: Array[float] = []
	for face in CubeSphere.FACES:
		for j in PlanMap.CELLS:
			for i in PlanMap.CELLS:
				var c00 := m.corner(s, face, i, j)
				var c10 := m.corner(s, face, i + 1, j)
				var c01 := m.corner(s, face, i, j + 1)
				var c11 := m.corner(s, face, i + 1, j + 1)
				if maxf(maxf(c00, c10), maxf(c01, c11)) < low or minf(minf(c00, c10), minf(c01, c11)) > high:
					continue
				var d00 := m.corner_dir(face, i, j)
				var d10 := m.corner_dir(face, i + 1, j)
				var d01 := m.corner_dir(face, i, j + 1)
				var d11 := m.corner_dir(face, i + 1, j + 1)
				var u0 := (c10 - c00) / (d00.angle_to(d10) * radius)
				var u1 := (c11 - c01) / (d01.angle_to(d11) * radius)
				var v0 := (c01 - c00) / (d00.angle_to(d01) * radius)
				var v1 := (c11 - c10) / (d10.angle_to(d11) * radius)
				var steepest := sqrt(maxf(u0 * u0, u1 * u1) + maxf(v0 * v0, v1 * v1))
				var width := WorldPlan.DUNES_EDGE / maxf(steepest, 1e-12)
				narrowest = minf(narrowest, width)
				widths.append(width)
	widths.sort()
	gut.p("%d cells on a dune sea's edge: narrowest %.0f m, 1%% %.0f m, median %.0f m" % [widths.size(), narrowest,
		widths[widths.size() / 100], widths[widths.size() / 2]])
	assert_gt(widths.size(), 100, "cells on the edge")
	assert_gte(narrowest, EDGE_LEAST)

## The planned ground is the same on every thread: several WorldTerrains of
## WADIS, each built and read on a worker of its own, give the main thread's
## heights to the bit at THREADED_POINTS points outside the kept disc and on
## every butte (_butte_spots). Each
## terrain's _fields is its own, and nothing they share is written.
const THREADED_POINTS := 3000
const WORKERS := 4

func test_planned_heights_on_workers_are_the_main_thread_s_to_the_bit():
	var recipe := _wadis()
	var main := WorldTerrain.new(recipe)
	var rng := RandomNumberGenerator.new(); rng.seed = 41
	var points: Array[Vector3] = []
	var want := PackedFloat64Array()
	while points.size() < THREADED_POINTS:
		var d := _dir(rng)
		if main.plan.keep_weight(d) > 0.0:
			continue
		points.append(d)
	# And on every butte: its top, its face and its apron.
	for b: Dictionary in main.plan.shapes.buttes:
		points.append_array(_butte_spots(b, recipe.radius_m))
	for d in points:
		want.append(main.height_at(d))
	# A lambda captures locals by value, so each worker's heights come back in
	# a box of its own.
	var boxes: Array = []
	var ids: Array[int] = []
	for w in WORKERS:
		var box := [null]
		boxes.append(box)
		ids.append(WorkerThreadPool.add_task(func() -> void:
			var t := WorldTerrain.new(recipe)
			var got := PackedFloat64Array()
			for d in points:
				got.append(t.height_at(d))
			box[0] = got))
	for id in ids:
		WorkerThreadPool.wait_for_task_completion(id)
	for w in WORKERS:
		var got: PackedFloat64Array = boxes[w][0]
		assert_eq(got.size(), points.size(), "worker %d's heights" % w)
		var differ := 0
		for k in mini(got.size(), want.size()):
			if got[k] != want[k]:
				differ += 1
		assert_eq(differ, 0, "worker %d: heights unlike the main thread's" % w)

# The land close up (the wadis land spec §6): each kind's own detail on the
# plan's base, within the plan's bounds, with canyon floors to land on and no
# puddle away from the sea.

func test_canyon_floors_are_level_enough_to_land_on():
	var t := WorldTerrain.new(_wadis())
	for d in _canyon_floor_points(t.plan, 400, false):
		assert_lt(_slope(t, d, 5.0), deg_to_rad(10.0))

func test_ground_stays_within_the_plans_bounds():
	var t := WorldTerrain.new(_wadis())
	for k in _keys_at_depths(t, [4, 6, 8, 10], 200):
		var b := t.plan.bounds_of(k)
		for d in _points_in(k, 25):
			var h := t.height_at(d)
			assert_true(h >= b.x - 0.01 and h <= b.y + 0.01, "%s outside %s" % [h, b])

## What a coarse chunk draws (height_at at the quad_m its build passes,
## TerrainChunkData.quad_m_of) keeps to its node's bounds too (detail by level,
## the wadis land spec §8.2), where it differs most from full detail: across a
## sea cliff's bay, whose face a coarse chunk widens, through the bay's depth
## (WorldTerrain.bay_depth) and on inland of it; on canyon floors, whose walls it
## averages; and on butte tops, whose faces it averages.
func test_coarse_ground_stays_within_the_plans_bounds():
	var t := WorldTerrain.new(_wadis())
	var p := t.plan
	var bay := WorldTerrain.bay_depth(t.radius)
	var spots: Array[Vector3] = []
	var bays := 0
	for d in _cliff_spots(t, SPOTS * 4):
		if t._cliff_line(d) < bay - 50.0:
			continue
		bays += 1
		var fall := _shore_fall(p, d, t.radius)
		var shore := p.map.at(WorldPlan.S_SHORE, d)
		for m in range(-30, 121, 5):
			spots.append(_across(d, fall, shore - (bay + m), t.radius))
	assert_gt(bays, 4, "spots by the back of a bay")
	spots.append_array(_canyon_floor_points(p, SPOTS))
	for i in mini(SPOTS, p.shapes.buttes.size()):
		var b: Dictionary = p.shapes.buttes[i]
		spots.append(b.dir)
		spots.append_array(_butte_spots(b, t.radius))
	var outside := 0
	for depth in [6, 8, 10]:
		var q := TerrainChunkData.quad_m_of(t, depth)
		for d in spots:
			var b := p.bounds_of(CubeSphere.key_for(d, depth))
			var h := t.height_at(d, q)
			if h < b.x - 0.01 or h > b.y + 0.01:
				outside += 1
				if outside <= 5:
					gut.p("depth %d: %.2f m outside %s, S_SHORE %.1f" % [depth, h, b, p.map.at(WorldPlan.S_SHORE, d)])
	gut.p("%d spots (%d by bays) at depths 6, 8 and 10: %d outside their bounds" % [spots.size(), bays, outside])
	assert_eq(outside, 0, "coarse ground outside its node's bounds")

func test_no_puddles_away_from_the_sea():
	var t := WorldTerrain.new(_wadis())
	for d in _dirs(20000):
		if t.height_at(d) < t.plan.sea_level:
			assert_lt(t.plan.nearest_shore_m(d), WorldPlan.PUDDLE_FROM)

func test_from_300_m_something_stands_on_the_horizon():
	# §3's anti-goal: from 300 m over open ground, a range, a plateau's edge, a canyon or the sea
	var t := WorldTerrain.new(_wadis())
	var hits := 0
	var spots := _open_ground(t, 200)
	for d in spots:
		if _horizon_feature(t, d, 300.0):
			hits += 1
	gut.p("%d of %d spots over open ground see something on the horizon from 300 m" % [hits, spots.size()])
	assert_gt(float(hits) / spots.size(), 0.8)

# Buttes and small mesas on open ground (the wadis land spec §6, Checkpoint 1).

func test_buttes_stand_only_on_open_ground():
	# Every butte's ground, out past its reach by BUTTE_CLEAR, is dunes or plains
	# with no range's or plateau's weight, no foothills, no range's lift (a
	# valley's side), no canyon's walls, BUTTE_SHORE or more
	# from the water, and clear of every kept disc by its radius and blend too.
	var f := PackedFloat64Array(); f.resize(WorldPlan.S_SIZE)
	for r in _butte_worlds():
		var p := r.plan()
		var points := 0
		var off := 0
		var kept := 0
		for b: Dictionary in p.shapes.buttes:
			var dir: Vector3 = b.dir
			var out: float = b.reach + WorldPlan.BUTTE_CLEAR
			for keep: Dictionary in r.keeps:
				if dir.angle_to(keep.dir) * r.radius_m < keep.radius + keep.blend + out:
					kept += 1
			for q in _butte_points(dir, out, r.radius_m):
				p.sample(q, f)
				points += 1
				var land := WorldPlan.land_in(f)
				if (land != WorldPlan.Land.DUNES and land != WorldPlan.Land.PLAINS) or f[WorldPlan.S_MOUNTAIN] != 0.0 \
						or f[WorldPlan.S_FOOTHILL] != 0.0 or f[WorldPlan.S_PLATEAU] != 0.0 or f[WorldPlan.S_CANYON] < INF \
						or f[WorldPlan.S_SHORE] < WorldPlan.BUTTE_SHORE or f[WorldPlan.S_LIFT] != 0.0:
					off += 1
		gut.p("%s: %d buttes, %d points round them" % [r.name, p.shapes.buttes.size(), points])
		assert_gt(p.shapes.buttes.size(), 0, "%s has buttes" % r.name)
		assert_eq(off, 0, "%s: points of a butte's ground not open, or near a range, its lift, a plateau, canyon or the sea" % r.name)
		assert_eq(kept, 0, "%s: buttes near a kept disc" % r.name)

## A butte's top is level to TOP_LEVEL metres, and its face falls FACE_FALL of its
## height within a third of its radius.
const TOP_LEVEL := 2.0
const FACE_FALL := 0.8
const FACE_BEARINGS := 8

func test_a_butte_has_a_flat_top_and_sheer_rock_sides():
	# For each of WADIS's buttes: over the inner half of its top (half its nearest
	# corner's radius) the ground is its top and ground_high; along FACE_BEARINGS
	# bearings, out from its top's edge (where the ground first falls under its
	# top), the ground falls FACE_FALL of its height within a third of its radius,
	# and halfway down that fall it is rock, steeper than ROCK_SLOPE; past the fall,
	# half BUTTE_TALUS of its height on, its foot is talus, and its top and face are
	# not.
	var t := WorldTerrain.new(_wadis())
	var radius := t.radius
	var tops := 0
	var off_top := 0
	var faces := 0
	var slow := 0
	var not_rock := 0
	var bare := 0
	var falls: Array[float] = []
	for b: Dictionary in t.plan.shapes.buttes:
		var dir: Vector3 = b.dir
		var top: float = b.top
		var height: float = b.height
		var inner := INF
		for c: Vector2 in b.outline:
			inner = minf(inner, c.length())
		inner *= 0.5
		for k in 13:
			var q := dir if k == 0 else _at(dir, inner, k * TAU / 12.0, radius)
			tops += 1
			if absf(t.height_at(q) - top) > TOP_LEVEL or t.ground_at(q, 0.0) != &"ground_high" or t.in_talus(q):
				off_top += 1
		for k in FACE_BEARINGS:
			var bearing := (k + 0.5) * TAU / FACE_BEARINGS
			var lo := inner
			var hi: float = b.reach
			for i in 30:
				var mid := 0.5 * (lo + hi)
				if t.height_at(_at(dir, mid, bearing, radius)) >= top - 0.01:
					lo = mid
				else:
					hi = mid
			faces += 1
			var fall := -1.0
			var m := 0.0
			while m <= b.radius / 3.0:
				if t.height_at(_at(dir, lo + m, bearing, radius)) <= top - FACE_FALL * height:
					fall = m
					break
				m += 0.5
			if fall < 0.0:
				slow += 1
				continue
			falls.append(fall / height)
			var face := _at(dir, lo + 0.5 * fall, bearing, radius)
			if t.ground_at(face, 0.0) != &"rock" or _slope(t, face, 1.0) <= WorldTerrain.ROCK_SLOPE or t.in_talus(face):
				not_rock += 1
			if not t.in_talus(_at(dir, lo + fall + 0.5 * WorldPlan.BUTTE_TALUS * height, bearing, radius)):
				bare += 1
	falls.sort()
	if not falls.is_empty():
		gut.p("%d butte faces: each falls %.0f%% of its height within %.3f to %.3f of the height (median %.3f)" % [
			faces, 100.0 * FACE_FALL, falls[0], falls[-1], falls[falls.size() / 2]])
	assert_gt(faces, 100)
	assert_eq(off_top, 0, "of %d points on tops, not level, not ground_high or talus" % tops)
	assert_eq(slow, 0, "faces that fall too slowly")
	assert_eq(not_rock, 0, "faces not rock, not steep or talus")
	assert_eq(bare, 0, "feet with no talus")

## Where a butte gives the ground back there is no seam: across its apron's end
## and its reach's edge, along SEAM_BEARINGS bearings, the ground between points
## SEAM_STEP apart never rises or falls SEAM_JUMP. A step in the ground shows
## whole between two points however close; a slope shows in proportion to their
## gap. Open ground off the plateaus' edge bands and the canyons, all a butte
## stands on, climbs 0.47 m a metre at its steepest (a dune's lee face), 0.12 m
## a SEAM_STEP: it would take a slope of 1 (45 degrees) to rise SEAM_JUMP, and a
## step of SEAM_JUMP or more fails however gentle the ground round it.
const SEAM_BEARINGS := 8
const SEAM_STEP := 0.25
const SEAM_JUMP := 0.25

func test_a_butte_gives_the_ground_back_without_a_seam():
	# For each of WADIS's buttes, along SEAM_BEARINGS bearings: out from its top's
	# edge (found as test_a_butte_has_a_flat_top_and_sheer_rock_sides finds it), a
	# point every SEAM_STEP from 5 m inside its apron's end (its face's run and
	# BUTTE_APRON of its height past the edge) to 30 m past it, and from 30 m
	# inside its reach to 10 m past it.
	var t := WorldTerrain.new(_wadis())
	var radius := t.radius
	var runs := 0
	var seams := 0
	var worst := 0.0
	for b: Dictionary in t.plan.shapes.buttes:
		var dir: Vector3 = b.dir
		var top: float = b.top
		var reach: float = b.reach
		var inner := INF
		for c: Vector2 in b.outline:
			inner = minf(inner, c.length())
		inner *= 0.5
		for k in SEAM_BEARINGS:
			var bearing := (k + 0.25) * TAU / SEAM_BEARINGS
			var lo := inner
			var hi := reach
			for i in 30:
				var mid := 0.5 * (lo + hi)
				if t.height_at(_at(dir, mid, bearing, radius)) >= top - 0.01:
					lo = mid
				else:
					hi = mid
			var foot: float = lo + b.face + WorldPlan.BUTTE_APRON * b.height
			for run: Vector2 in [Vector2(foot - 5.0, foot + 30.0), Vector2(reach - 30.0, reach + 10.0)]:
				runs += 1
				var was := t.height_at(_at(dir, run.x, bearing, radius))
				var jump := 0.0
				var m := run.x + SEAM_STEP
				while m <= run.y:
					var h := t.height_at(_at(dir, m, bearing, radius))
					jump = maxf(jump, absf(h - was))
					was = h
					m += SEAM_STEP
				worst = maxf(worst, jump)
				if jump >= SEAM_JUMP:
					seams += 1
	gut.p("%d runs across buttes' apron ends and reach edges: a %.2f m step rises or falls %.3f m at most, %.3f m under %.2f" % [
		runs, SEAM_STEP, worst, SEAM_JUMP - worst, SEAM_JUMP])
	assert_gt(runs, 250)
	assert_eq(seams, 0, "runs with a seam")
	# And on any world: by a butte's reach (BUTTE_SAND or more past its face) the
	# bank the dunes are cut to stands over the tallest dune, and its roll's few
	# metres more, so they are whole there.
	assert_gt(WorldPlan.BUTTE_BANK * WorldPlan.BUTTE_SAND, WorldTerrain.DUNE_HEIGHT + 5.0, "the bank over the dunes by a butte's reach")

## The `buttes` dial (§5.2) is how many buttes and small mesas stand per 1,000 km²
## of open desert, the dials' open share of the sphere. The plan stands that many
## rounded to a whole one, so where there is room the count per 1,000 km² is the
## dial to within half a butte's share of the open desert: 500 over its km² (0.024
## on WADIS). On the rolled worlds of _butte_worlds and on WADIS pinned at 1 and 6.
func test_butte_density_follows_the_dial():
	var worlds := _butte_worlds()
	for dial in [1.0, 6.0]:
		var pinned := _wadis()
		pinned.plan_pins["buttes"] = dial
		worlds.append(pinned)
	for r in worlds:
		var p := r.plan()
		var open_km2 := p.dials.open_share() * 4.0 * PI * r.radius_m * r.radius_m / 1e6
		var per := p.shapes.buttes.size() * 1000.0 / open_km2
		gut.p("%s: %d buttes on %.0f km² of open desert, %.3f per 1,000 km² for a dial of %.3f" % [
			r.name, p.shapes.buttes.size(), open_km2, per, p.dials.buttes])
		assert_almost_eq(per, p.dials.buttes, 500.0 / open_km2 + 1e-9, "%s's buttes by its dial" % r.name)

func test_sites_keep_clear_of_buttes():
	# No oasis's or shore's site comes within its SITE_RADIUS and BUTTE_SITE_CLEAR
	# of a butte's reach. Oases seldom fall by buttes anyway (they favour ground
	# by ranges, coasts and canyons, which buttes keep clear of), so the close look
	# that picks them (PlanSites._site_at) is asked too: an oasis on any butte's
	# middle, or a metre inside that clearance off its reach, is turned down.
	var f := PackedFloat64Array()
	f.resize(WorldPlan.S_SIZE)
	for r in _butte_worlds():
		var p := r.plan()
		var sites := 0
		var near := 0
		for s in p.sites:
			if s.kind == PlanSite.Kind.KEPT:
				continue
			sites += 1
			for b: Dictionary in p.shapes.buttes:
				if s.dir.angle_to(b.dir) * r.radius_m < b.reach + WorldPlan.SITE_RADIUS + WorldPlan.BUTTE_SITE_CLEAR:
					near += 1
		assert_gt(sites, 0, "%s has sites" % r.name)
		assert_gt(p.shapes.buttes.size(), 0, "%s has buttes" % r.name)
		assert_eq(near, 0, "%s: sites near a butte" % r.name)
		var look := PlanSites.new(p)
		var taken := 0
		for b: Dictionary in p.shapes.buttes:
			for m: float in [0.0, b.reach + WorldPlan.SITE_RADIUS + WorldPlan.BUTTE_SITE_CLEAR - 1.0]:
				var d: Vector3 = b.dir if m == 0.0 else _at(b.dir, m, 0.0, r.radius_m)
				if look._site_at(d, p.map.cell_number(d), PlanSite.Kind.OASIS, r.radius_m, f) >= 0.0:
					taken += 1
		assert_eq(taken, 0, "%s: oases a close look would take on or by a butte" % r.name)

## WADIS (its dial pinned) and the first two deserts by seed (theirs rolled).
func _butte_worlds() -> Array[WorldRecipe]:
	var out: Array[WorldRecipe] = [_wadis()]
	for sd in 2000:
		var r := WorldRecipe.from_seed(sd)
		if r.is_desert():
			out.append(r)
			if out.size() == 3:
				break
	return out

## Points round `dir` out to `out` metres on a world of `radius`: it, and rings
## at a quarter, half, three quarters and all of `out`, 24 points each.
func _butte_points(dir: Vector3, out: float, radius: float) -> Array[Vector3]:
	var points: Array[Vector3] = [dir]
	for ring in [0.25, 0.5, 0.75, 1.0]:
		for k in 24:
			points.append(_at(dir, out * ring, k * TAU / 24.0, radius))
	return points

## Points on butte `b` (a PlanShapes.buttes entry) on a world of `radius`: its
## middle, on its top, and out along the bearing of each of its corners (where
## its top's edge is that corner) halfway down its face and halfway out its apron.
func _butte_spots(b: Dictionary, radius: float) -> Array[Vector3]:
	var dir: Vector3 = b.dir
	var east: Vector3 = b.east
	var north: Vector3 = b.north
	var face: float = b.face
	var out: Array[Vector3] = [dir]
	for c: Vector2 in b.outline:
		var way := (east * c.x + north * c.y).normalized()
		var corner := c.length()
		for m: float in [corner + 0.5 * face, corner + face + 0.5 * WorldPlan.BUTTE_APRON * b.height]:
			out.append((dir * cos(m / radius) + way * sin(m / radius)).normalized())
	return out

## A range's peaks stand sharp (the wadis land spec §6): of the ground within a
## third of a range's half-width of its spine, at least ROCK_SHARE is past
## ROCK_SLOPE, so rock; and its spine is a crest standing clear of its flanks,
## at four spine points in five at least CREST_CLEAR metres over the mean of the
## ground CREST_LOOK metres either side across it.
const ROCK_SHARE := 0.25
const CREST_CLEAR := 15.0
const CREST_LOOK := 150.0

func test_a_range_s_peaks_stand_sharp_with_rock_faces():
	var t := WorldTerrain.new(_wadis())
	var p := t.plan
	var radius := t.radius
	var f := PackedFloat64Array(); f.resize(WorldPlan.S_SIZE)
	var rng := RandomNumberGenerator.new(); rng.seed = 97
	var points := 0
	var steep := 0
	while points < 400:
		var d := _dir(rng)
		p.sample(d, f)
		if f[WorldPlan.S_KEEP] > 0.0 or f[WorldPlan.S_CANYON] < INF or f[WorldPlan.S_SHORE] < 400.0 \
				or WorldPlan.land_in(f) != WorldPlan.Land.MOUNTAINS:
			continue
		var cell := p.map.cell_of(d)
		var spine := p.shapes.ridge_m(d, cell)
		var half: float = p.shapes.ranges[_nearest_range(p, d)].half_width
		if spine.x > half / 3.0:
			continue
		points += 1
		if _slope(t, d, 5.0) > WorldTerrain.ROCK_SLOPE:
			steep += 1
	gut.p("%d of %d points by a spine past ROCK_SLOPE" % [steep, points])
	assert_gt(float(steep) / points, ROCK_SHARE, "a range's ground near its spine is rock")
	var clear: Array[float] = []
	for r: Dictionary in p.shapes.ranges:
		var path: PackedVector3Array = r.spine
		for k in range(1, path.size() - 2):
			var q := path[k].lerp(path[k + 1], rng.randf()).normalized()
			if p.keep_weight(q) > 0.0 or p.nearest_shore_m(q) < 1000.0 or p.shapes.canyon_at(q, p.map.cell_number(q)).x < INF:
				continue
			var across := q.cross(path[k + 1] - path[k]).normalized()
			var side := 0.5 * (t.height_at(_across(q, across, CREST_LOOK, radius)) \
				+ t.height_at(_across(q, across, -CREST_LOOK, radius)))
			clear.append(t.height_at(q) - side)
	clear.sort()
	gut.p("crests over their flanks %.0f m either side: a fifth under %.1f m, the median %.1f m" \
		% [CREST_LOOK, clear[clear.size() / 5], clear[clear.size() / 2]])
	assert_gt(clear.size(), 25)
	assert_gt(clear[clear.size() / 5], CREST_CLEAR, "a range's spine stands clear of its flanks")

## The index of the range whose spine passes nearest `d`.
func _nearest_range(p: WorldPlan, d: Vector3) -> int:
	var best := INF
	var at := 0
	for i in p.shapes.ranges.size():
		var path: PackedVector3Array = p.shapes.ranges[i].spine
		for k in path.size():
			var a := d.angle_to(path[k])
			if a < best:
				best = a
				at = i
	return at

## A plateau's top stands flat at its own top, ground_high, but for where it
## meets the sea: from its cliff line (WorldTerrain._cliff_line) to the water.
func test_a_plateau_s_top_stands_flat_at_its_own_top():
	var t := WorldTerrain.new(_wadis())
	var f := PackedFloat64Array(); f.resize(WorldPlan.S_SIZE)
	var tops := 0
	var off := 0
	for d in _dirs(20000):
		t.plan.sample(d, f)
		if f[WorldPlan.S_PLATEAU] < 1.0 or f[WorldPlan.S_CANYON] < INF or f[WorldPlan.S_KEEP] > 0.0 \
				or f[WorldPlan.S_SHORE] < t._cliff_line(d):
			continue
		tops += 1
		if t.height_at(d) != f[WorldPlan.S_PLATEAU_TOP] or t.ground_at(d, 0.0) != &"ground_high":
			off += 1
	assert_gt(tops, 1000)
	assert_eq(off, 0, "points on a top not at its top, or not ground_high")

func test_boulders_gather_at_the_feet_of_ranges_and_plateaus():
	var t := WorldTerrain.new(_wadis())
	var f := PackedFloat64Array(); f.resize(WorldPlan.S_SIZE)
	var feet := 0
	var bare := 0
	var open := 0
	var strewn := 0
	for d in _dirs(20000):
		t.plan.sample(d, f)
		if f[WorldPlan.S_KEEP] > 0.0:
			continue
		var mountain := f[WorldPlan.S_MOUNTAIN]
		var plateau := f[WorldPlan.S_PLATEAU]
		if f[WorldPlan.S_SHORE] > 0.0 and plateau < WorldPlan.PLATEAU_FROM \
				and (plateau > 0.0 or (mountain >= WorldTerrain.MOUNTAIN_TALUS.x and mountain < WorldTerrain.MOUNTAIN_TALUS.y)):
			if plateau > 0.0 and t._tower_stand(d) > 0.0:
				continue
			feet += 1
			if not t.in_talus(d):
				bare += 1
		elif mountain == 0.0 and plateau == 0.0 and t.plan.shapes.butte_at(d, t.plan.map.cell_number(d)).x == INF:
			# Off every butte's reach too: a butte's foot is talus
			# (test_a_butte_has_a_flat_top_and_sheer_rock_sides).
			open += 1
			if t.in_talus(d):
				strewn += 1
	assert_gt(feet, 500)
	assert_eq(bare, 0, "points at a foot with no boulders")
	assert_gt(open, 5000)
	assert_eq(strewn, 0, "points away from every foot with boulders")

func test_the_planned_ground_wears_the_desert_s_colours_and_its_waterline_is_damp():
	var t := WorldTerrain.new(_wadis())
	var palette: Dictionary = SpacePalette.WORLDS[SpacePalette.DESERT_PALETTE]
	var f := PackedFloat64Array(); f.resize(WorldPlan.S_SIZE)
	var seen := {}
	for d in _dirs(20000):
		if t.plan.keep_weight(d) == 0.0:
			var g := t.ground_at(d, 0.0)
			seen[g] = seen.get(g, 0) + 1
	gut.p("colours over the planned ground: %s" % seen)
	for g: StringName in seen:
		assert_true(palette.has(g) or g == WorldTerrain.CANYON_GREEN, "%s is the desert palette's" % g)
	for g in [&"ground_low", &"ground_high", &"dust", &"damp"]:
		assert_true(seen.has(g), "some ground is %s" % g)
	# Along the coast the ground is damp where it stands in the band by the water
	# (on the beaches: a cliff's face and a canyon's own colours come first).
	var rng := RandomNumberGenerator.new(); rng.seed = 83
	var coast := 0
	var damp := 0
	var dry := 0
	while coast < 400:
		var d := _dir(rng)
		t.plan.sample(d, f)
		if f[WorldPlan.S_KEEP] > 0.0 or absf(f[WorldPlan.S_SHORE]) >= 150.0 or f[WorldPlan.S_CANYON] < INF \
				or f[WorldPlan.S_MOUNTAIN] > 0.0 or f[WorldPlan.S_PLATEAU] > 0.0:
			continue
		coast += 1
		var h := t.height_at(d) - t.plan.sea_level
		var in_band := h >= -WorldTerrain.DAMP_BAND.x and h <= WorldTerrain.DAMP_BAND.y
		var wet := t.ground_at(d, 0.0) == &"damp"
		if wet:
			damp += 1
		if wet != in_band:
			dry += 1
	gut.p("%d of %d points on the coast damp" % [damp, coast])
	assert_gt(damp, 100)
	assert_eq(dry, 0, "points damp out of the band by the water, or in it and not")

## Where a branch joins its parent, the ground is never over the lowest of every
## canyon's floor and stepped walls (worked out by brute force), and is that
## floor where it is one: no canyon's riser stands on another's floor. The
## branch's floor runs level onto its parent's. Within JOIN_SLACK metres: the
## terrain's canyon parts are 32-bit floats.
const JOIN_REACH := 1500.0
const JOIN_SLACK := 0.01

func test_where_canyons_meet_the_ground_is_their_lowest_cut():
	var t := WorldTerrain.new(_wadis())
	var p := t.plan
	var radius := t.radius
	var rng := RandomNumberGenerator.new(); rng.seed = 101
	var joins := 0
	var floors := 0
	for c: Dictionary in p.shapes.canyons:
		if not c.has("joins"):
			continue
		joins += 1
		var path: PackedVector3Array = c.path
		var end := path[path.size() - 1]
		var over := 0
		var off_floor := 0
		for k in 600:
			var d := _off(end, sqrt(rng.randf()) * JOIN_REACH / radius, rng)
			if p.keep_weight(d) > 0.0:
				continue
			var cut := _brute_cut(p, d)
			if cut.x == INF:
				continue
			var h := t.height_at(d)
			if h > cut.x + JOIN_SLACK:
				over += 1
			# Under the water a floor's mouth has run out onto the seabed, which
			# lies lower: since Wadoo's mountain moved WADIS's canyons (2026-12-03)
			# a branch joins its parent at the parent's mouth.
			if cut.y <= 0.0 and h >= p.sea_level:
				floors += 1
				if absf(h - cut.x) > JOIN_SLACK:
					off_floor += 1
		assert_eq(over, 0, "points by a join over the lowest cut")
		assert_eq(off_floor, 0, "points on a floor by a join not at that floor")
		var parent_floor := _brute_cut(p, end)
		assert_almost_eq(t.height_at(end), parent_floor.x, JOIN_SLACK, "the join is at its parent's floor")
		# The branch's last JOIN_REACH metres along its centreline, level enough.
		var along := 0.0
		for s in range(path.size() - 1, 0, -1):
			along += path[s].angle_to(path[s - 1]) * radius
			if along > JOIN_REACH:
				break
			if p.keep_weight(path[s - 1]) == 0.0:
				assert_lt(_slope(t, path[s - 1], 5.0), deg_to_rad(10.0), "the branch's floor by its join")
	assert_gt(joins, 0, "the world's canyons have a branch")
	assert_gt(floors, 50)

## Vector2(the lowest cut of every canyon at `d`: of each canyon, at the nearest
## point of its path whose walls reach `d`, its floor plus its stepped walls'
## rise, by every segment of every canyon; the metres past that canyon's floor's
## edge), or Vector2(INF, 0) where no canyon's walls reach.
func _brute_cut(p: WorldPlan, d: Vector3) -> Vector2:
	var radius := p.shapes.radius_m
	var lowest := Vector2(INF, 0.0)
	for c: Dictionary in p.shapes.canyons:
		var path: PackedVector3Array = c.path
		var best := INF
		var cut := Vector2(INF, 0.0)
		for s in path.size() - 1:
			var a := path[s]
			var ab := path[s + 1] - a
			var t := clampf((d - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
			var chord := d.distance_to(a + ab * t)
			var metres := d.angle_to(a + ab * t) * radius
			var half := lerpf(c.half_floor[s], c.half_floor[s + 1], t)
			var rim := lerpf(c.rim[s], c.rim[s + 1], t)
			if chord < best and metres <= half + rim * WorldPlan.CANYON_WALL_RUN:
				best = chord
				var bed := lerpf(c.floor[s], c.floor[s + 1], t)
				cut = Vector2(bed + PlanShapes.wall_rise(metres - half), metres - half)
		if cut.x < lowest.x:
			lowest = cut
	return lowest

## Where a range or a plateau meets the sea it ends in a cliff: walking to the
## water from CLIFF_SPOTS seeded spots on each kind of such coast, the ground
## falls from the cliff line (WorldTerrain._cliff_line, where the walk crosses
## it) at least CLIFF_DROP metres to within a metre of sea level over at most
## CLIFF_RUN_MOST metres, its face rock.
const CLIFF_SPOTS := 40
const CLIFF_DROP := 50.0
const CLIFF_RUN_MOST := 30.0
## The cliff tests walk WADIS's range cliffs, and a plateau's on ALLOROR-29 (this
## seed, 60 km across): WADIS's plateau country meets no sea. Its design's dials
## (plateaus 0.10 in seven regions, mountains 0.35) leave no region a cell beside
## a sea's at 27.5 km or at 55 km, where with the dials it had before (0.20 and
## 0.10) 63 and 46 of their cells were.
const PLATEAU_CLIFF_SEED := 139

func test_ranges_and_plateaus_meet_the_sea_in_cliffs():
	for kind: StringName in [&"range", &"plateau"]:
		var t := _cliff_terrain(kind)
		_cliffs_stand_sheer(t, _cliff_spots(t, CLIFF_SPOTS, kind))

## The terrain whose cliffs of `kind` the cliff tests walk (PLATEAU_CLIFF_SEED).
func _cliff_terrain(kind: StringName) -> WorldTerrain:
	return WorldTerrain.new(_wadis() if kind == &"range" else WorldRecipe.from_seed(PLATEAU_CLIFF_SEED))

## From each of `spots` down the shore's fall to past the cliff's foot: the cliff
## stands over the water, its foot at it, falls sheer and its face is rock.
func _cliffs_stand_sheer(t: WorldTerrain, spots: Array[Vector3]) -> void:
	var p := t.plan
	var radius := t.radius
	for d in spots:
		# Down the shore's fall, half a metre at a time, to past the cliff's foot.
		var fall := _shore_fall(p, d, radius)
		var top := Vector3.ZERO
		var top_m := 0.0
		var foot := Vector3.ZERO
		var foot_m := 0.0
		var m := 0.0
		while m < CLIFF_LOOK_M:
			var q := _across(d, fall, m, radius)
			var shore := p.map.at(WorldPlan.S_SHORE, q)
			var line := t._cliff_line(q)
			if shore >= line + 0.5:
				top = q
				top_m = m
			elif shore <= line - WorldTerrain.CLIFF_RUN - 0.5:
				foot = q
				foot_m = m
				break
			m += 0.5
		assert_ne(foot, Vector3.ZERO, "the walk reaches the cliff's foot")
		if foot == Vector3.ZERO:
			continue
		var high := t.height_at(top)
		var low := t.height_at(foot)
		assert_gt(high - p.sea_level, CLIFF_DROP, "the cliff stands over the water")
		assert_between(low, p.sea_level - 0.001, p.sea_level + 1.0, "its foot is at the water")
		assert_lt(foot_m - top_m, CLIFF_RUN_MOST, "it falls sheer")
		var face := _across(d, fall, 0.5 * (top_m + foot_m), radius)
		assert_eq(t.ground_at(face, 0.0), &"rock", "its face is rock")

## `n` seeded spots 10 to 150 metres (of S_SHORE) inland of the cliff line
## (WorldTerrain._cliff_line) on coasts where a range (its mountains' weight held
## to the water, PlanMap.held, half or more) or a plateau's top meets the sea, out
## of the kept discs and the canyons: drawn from the cells within 1.5 km of the
## water with either near. Only a range's coast if `kind` is &"range", a
## plateau's if &"plateau".
func _cliff_spots(t: WorldTerrain, n: int, kind := &"") -> Array[Vector3]:
	var p := t.plan
	var f := PackedFloat64Array(); f.resize(WorldPlan.S_SIZE)
	var cells: Array[Vector4i] = []
	for index in CubeSphere.FACES * PlanMap.CELLS * PlanMap.CELLS:
		var key := PlanShapes.cell_key(index)
		var r := CubeSphere.node_rect(key)
		var mid := CubeSphere.direction(key.x, r.x + 0.5 * r.z, r.y + 0.5 * r.z)
		p.sample(mid, f)
		var plateau := f[WorldPlan.S_PLATEAU] > 0.0 and kind != &"range"
		var range_near := f[WorldPlan.S_MOUNTAIN] > 0.0 and kind != &"plateau"
		if absf(f[WorldPlan.S_SHORE]) < 1500.0 and (plateau or range_near):
			cells.append(key)
	var rng := RandomNumberGenerator.new(); rng.seed = 103
	var out: Array[Vector3] = []
	var tries := 0
	while out.size() < n and tries < 200000 and not cells.is_empty():
		tries += 1
		var key := cells[rng.randi_range(0, cells.size() - 1)]
		var r := CubeSphere.node_rect(key)
		var d := CubeSphere.direction(key.x, r.x + rng.randf() * r.z, r.y + rng.randf() * r.z)
		p.sample(d, f)
		var shore := f[WorldPlan.S_SHORE]
		if shore > WorldTerrain.CLIFF_BAY + 150.0 or f[WorldPlan.S_KEEP] > 0.0 or f[WorldPlan.S_CANYON] < INF:
			continue
		var line := t._cliff_line(d)
		if shore < line + 10.0 or shore > line + 150.0:
			continue
		var on_top := f[WorldPlan.S_PLATEAU] >= 1.0
		if on_top and kind != &"range" \
				or not on_top and kind != &"plateau" and p.map.held(WorldPlan.S_MOUNTAIN, WorldPlan.S_SHORE, d) >= 0.5:
			out.append(d)
	assert_eq(out.size(), n, "spots on cliff coasts %s" % kind)
	return out

## The unit tangent at `d` down which the plan's S_SHORE falls fastest: toward
## the water.
func _shore_fall(p: WorldPlan, d: Vector3, radius: float) -> Vector3:
	var e1 := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	var e2 := d.cross(e1)
	var gx := p.map.at(WorldPlan.S_SHORE, _across(d, e1, 1.0, radius)) - p.map.at(WorldPlan.S_SHORE, _across(d, e1, -1.0, radius))
	var gy := p.map.at(WorldPlan.S_SHORE, _across(d, e2, 1.0, radius)) - p.map.at(WorldPlan.S_SHORE, _across(d, e2, -1.0, radius))
	return -(e1 * gx + e2 * gy).normalized()

## A cliff's line wanders along the coast (the wadis land spec §6, Checkpoint 1):
## headlands where it stands at the water, bays where it steps back behind a
## beach, never a ruler-straight wall. Along WANDER_WALKS seeded walks of each kind
## of cliff coast (_cliff_walks), the line's distance inland of the water
## (_cliff_line_from) spreads at least WANDER_SPREAD metres, farthest less nearest,
## in every WANDER_WINDOW metres of the walk, and somewhere along each walk it is
## within HEADLAND_MOST metres of the water.
const WANDER_WALKS := 3
const WANDER_WALK := 5000.0
const WANDER_STEP := 100.0
const WANDER_WINDOW := 3000.0
const WANDER_SPREAD := 150.0
const HEADLAND_MOST := 60.0

func test_sea_cliffs_wander_in_headlands_and_bays():
	var window := int(WANDER_WINDOW / WANDER_STEP) + 1
	for kind: StringName in [&"range", &"plateau"]:
		var t := _cliff_terrain(kind)
		var walks := _cliff_walks(t, kind, WANDER_WALKS)
		assert_eq(walks.size(), WANDER_WALKS, "walks along %s cliffs" % kind)
		for walk: Array in walks:
			var inland: Array[float] = []
			for q: Vector3 in walk:
				inland.append(float(_cliff_line_from(t, q)[0]))
			var least := INF
			var flat := 0
			for a in inland.size() - window + 1:
				var part := inland.slice(a, a + window)
				var spread: float = part.max() - part.min()
				least = minf(least, spread)
				if spread < WANDER_SPREAD:
					flat += 1
			gut.p("%s cliff: the line %.0f to %.0f m inland, the least spread over %.0f m %.0f m" % [
				kind, inland.min(), inland.max(), WANDER_WINDOW, least])
			assert_lt(inland.max(), INF, "%s cliff: a face found from every point of the walk" % kind)
			assert_eq(flat, 0, "%s cliff: windows where the line wanders under %.0f m" % [kind, WANDER_SPREAD])
			assert_lte(inland.min(), HEADLAND_MOST, "a headland on the %s cliff" % kind)

## A bay has a beach (spec §6, Checkpoint 1): from each point of the walks where
## the cliff line stands BAY_FROM metres or more inland, up the way to its nearest
## face a metre at a time to the face's foot (where the ground first rises a metre
## in one), the ground never stands under sea level, is never rock short of the
## foot's last BAY_FOOT_SLACK metres, and at the foot stands BAY_FOOT.x to
## BAY_FOOT.y metres over the sea: never flat ground at the water's level, where
## the sea's water will lie.
const BAY_FROM := 150.0
const BAY_FOOT := Vector2(0.5, 4.0)
const BAY_FOOT_SLACK := 2.0
const BAY_POINTS_LEAST := 20

func test_a_bay_has_a_beach_between_the_cliff_and_the_water():
	var bays := 0
	for kind: StringName in [&"range", &"plateau"]:
		var t := _cliff_terrain(kind)
		var p := t.plan
		var radius := t.radius
		for walk: Array in _cliff_walks(t, kind, WANDER_WALKS):
			for q: Vector3 in walk:
				var line := _cliff_line_from(t, q)
				var line_m: float = line[0]
				if line_m < BAY_FROM or line_m == INF:
					continue
				bays += 1
				var way: Vector3 = line[1]
				var heights: Array[float] = [t.height_at(q)]
				while heights.size() < line_m + 1.0:
					var next := t.height_at(_across(q, way, heights.size(), radius))
					if next - heights[-1] >= 1.0:
						break
					heights.append(next)
				var foot := heights.size() - 1
				var under := 0
				var rock := 0
				for m in heights.size():
					if heights[m] < p.sea_level:
						under += 1
					if m < foot - BAY_FOOT_SLACK and t.ground_at(_across(q, way, m, radius), 0.0) == &"rock":
						rock += 1
				assert_eq(under, 0, "%s bay: beach points under the sea" % kind)
				assert_eq(rock, 0, "%s bay: beach points of rock" % kind)
				assert_between(heights[foot] - p.sea_level, BAY_FOOT.x, BAY_FOOT.y, "%s bay: the beach at the foot, %.0f m in" % [kind, foot])
	gut.p("%d bay points" % bays)
	assert_gt(bays, BAY_POINTS_LEAST, "bay points along the walks")

## A cliff stands once: up the shore's rise from the water the ground crosses the
## cliff line (WorldTerrain._cliff_line) once, onto the top, and never falls back
## under it into a pit behind. The line is read at the water's edge a point faces
## (_shore_point), and by a convex corner of the water's edge (a coastal cell with
## three corners on the water, where S_SHORE is a product and rises slowly) that
## point slides along the coast as one goes inland, so the line can outrun the
## shore there, most near the corner, where the shore rises slowest (with one
## Newton step ALLOROR-29, seed 139, had a pit behind a strip of top 250 m wide,
## up from 50 m of coast some 200 m from a corner). From every FOLD_SPACING metres
## of each water side of every such cell, out to FOLD_NEAR from its corner, on a
## cliff coast (its share CLIFF_SHARE_LEAST or more) of WADIS and of the worlds of
## FOLD_SEEDS, FOLD_STEP metres at a time to S_SHORE CLIFF_BAY.
const FOLD_SEEDS := [139]
const FOLD_SPACING := 15.0
const FOLD_NEAR := 450.0
const FOLD_STEP := 12.0
const FOLD_LOOK := 3000.0
const CLIFF_SHARE_LEAST := 0.05

func test_a_cliff_top_has_no_pit_behind_it():
	var recipes: Array[WorldRecipe] = [_wadis()]
	for s: int in FOLD_SEEDS:
		recipes.append(WorldRecipe.from_seed(s))
	for r in recipes:
		var t := WorldTerrain.new(r)
		var p := t.plan
		var radius := t.radius
		var f := PackedFloat64Array(); f.resize(WorldPlan.S_SIZE)
		var corners := 0
		var walks := 0
		var folds := 0
		for index in CubeSphere.FACES * PlanMap.CELLS * PlanMap.CELLS:
			var key := PlanShapes.cell_key(index)
			var rr := CubeSphere.node_rect(key)
			var wet: Array[Vector3] = []
			var dry := Vector3.ZERO
			for c in 4:
				var at := CubeSphere.direction(key.x, rr.x + (c & 1) * rr.z, rr.y + (c >> 1) * rr.z)
				if absf(p.map.at(WorldPlan.S_SHORE, at)) < 0.01:
					wet.append(at)
				elif p.map.at(WorldPlan.S_SHORE, at) > 0.0:
					dry = at
			if wet.size() != 3 or dry == Vector3.ZERO:
				continue
			# The water's corner across from the dry one, and its two water sides.
			var tip := wet[0]
			for w in wet:
				if w.angle_to(dry) > tip.angle_to(dry):
					tip = w
			var counted := false
			for w in wet:
				if w == tip:
					continue
				for k in int(FOLD_NEAR / FOLD_SPACING):
					var q := _onto_shore(p, tip.slerp(w, (k + 0.5) * FOLD_SPACING / (tip.angle_to(w) * radius)), radius)
					p.sample(q, f)
					if f[WorldPlan.S_KEEP] > 0.0 or f[WorldPlan.S_CANYON] < INF or t._cliff_share(q, f) < CLIFF_SHARE_LEAST:
						continue
					if not counted:
						corners += 1
						counted = true
					walks += 1
					var above := false
					var crossings := 0
					var m := 0.0
					while m < FOLD_LOOK:
						var shore := p.map.at(WorldPlan.S_SHORE, q)
						if shore >= WorldTerrain.CLIFF_BAY:
							break
						if (shore >= t._cliff_line(q)) != above:
							above = not above
							crossings += 1
						var rise := _shore_rise(p, q, radius)
						if rise.length_squared() < 1e-8:
							break
						q = _across(q, rise.normalized(), FOLD_STEP, radius)
						m += FOLD_STEP
					if crossings > 1:
						folds += 1
		gut.p("%s: %d walks up from %d convex corners of cliff coast, %d folded" % [r.name, walks, corners, folds])
		assert_gt(walks, 0, "%s: walks from convex corners of its cliff coasts" % r.name)
		assert_eq(folds, 0, "%s: walks that fall back under the cliff line" % r.name)

## A cliff coast is seamless: where a cell's edge or a cube face's edge crosses a
## cliff's face, and along the coast where the line turns between headland and
## bay, the ground's step from one metre to the next is off the ground's own slope
## there (the mean of the steps either side) by no more than the face's own fall
## over those metres allows: the cliff's height over the sea (the most along the
## way) times what S_SHORE and the line (WorldTerrain._cliff_line) move in the
## metre, over CLIFF_RUN, and the mean of that over the metres either side; and
## SEAM_SLACK more. A seam is a step the metres beside it do not take. (On WADIS a
## range's base held to the water, PlanMap.held, sweeps 170 m round a cell's lone
## corner on the water, rising evenly 2.7 m a metre along the cliff top 44 m from
## it: the ground's slope, not a seam, but over SEAM_SLACK where the line turns
## and allows no fall, when the step alone was measured.) And the line,
## read at the water's edge each point faces (WorldTerrain._shore_point), moves
## no more than LINE_STEP_MOST in a metre, so no Newton step there overshoots to
## another shore's bays; S_SHORE no more than SHORE_STEP_MOST (the plan's field,
## drawn out over a cell: 1.62 by a cube's corner on TOMERKA-79). On the cliff
## coasts (_on_cliff_coast) of WADIS and the worlds of SEAM_SEEDS (WADIS's coasts
## never cross a face's edge; theirs do, SEAM_FACE_EDGES_LEAST times or more; and
## TOMERKA-79's and KASEN-88's cells are under CLIFF_BAY, WorldTerrain.bay_depth),
## from every point where a cell's edge crosses the line (_seam_crossings),
## SEAM_HALF metres either way at 1 m across the edge and down the shore's fall;
## and along the coast, the contour of S_SHORE through every SEAM_ALONG-th of
## them, SEAM_HALF_ALONG metres either way. (The line moves up to 6.6 m in a
## metre on TAROR-91, where it slides round a convex corner, and 6.9 on KASEN-88;
## a Newton step of twice its length moved it 15 to 106 m, a beach a twentieth
## short of whole within CLIFF_IN less CLIFF_RUN of the water stepped 2.9 m over
## the face's fall, and bays CLIFF_BAY deep moved it 32.6 on TOMERKA-79 and 145
## on KASEN-88, 0.8 of a cell deep 20.9 on KASEN-88.)
const SEAM_SEEDS := [139, 248, 71, 1812]
const SEAM_HALF := 30
const SEAM_ALONG := 5
const SEAM_HALF_ALONG := 150
const SEAM_SLACK := 1.0
const LINE_STEP_MOST := 10.0
const SHORE_STEP_MOST := 1.8
const SEAM_FACE_EDGES_LEAST := 3

func test_a_cliff_coast_is_seamless_over_cell_and_face_edges():
	var recipes: Array[WorldRecipe] = [_wadis()]
	for s: int in SEAM_SEEDS:
		recipes.append(WorldRecipe.from_seed(s))
	var face_edges := 0
	for r in recipes:
		var seams := _seams(WorldTerrain.new(r))
		var most: Array = seams[3]
		face_edges += seams[1]
		gut.p("%s: %d crossings of the cliff line with cell edges (%d on face edges), the face crossed %d times along the coast; the line moves up to %.2f m in a metre, S_SHORE %.2f, the ground off its own slope over the face's fall by %.2f m" % [
			r.name, seams[0], seams[1], seams[2], most[0], most[1], most[2]])
		assert_gt(seams[0], 0, "%s: cell edges crossing its cliff lines" % r.name)
		assert_gt(seams[2], 0, "%s: the face crossed along the coast" % r.name)
		assert_eq(seams[4], 0, "%s: metre steps by cliff lines over the face's fall, LINE_STEP_MOST or SHORE_STEP_MOST" % r.name)
	assert_gte(face_edges, SEAM_FACE_EDGES_LEAST, "cube face edges crossing cliff lines")

## test_a_cliff_coast_is_seamless's walks over `t`'s cliff coasts: [crossings,
## those on face edges, the face's crossings along the coast, [the line's largest
## metre step, S_SHORE's, the ground's most over the face's fall], the steps
## that break its bounds]. Each walk keeps to the cliff coast (_on_cliff_coast,
## either kind) about its crossing: off it, a plateau's edge band steps down in
## its own sheer terraces.
func _seams(t: WorldTerrain) -> Array:
	var p := t.plan
	var radius := t.radius
	var f := PackedFloat64Array(); f.resize(WorldPlan.S_SIZE)
	var on_coast := func(d: Vector3) -> bool:
		return _on_cliff_coast(p, d, &"range", f) or _on_cliff_coast(p, d, &"plateau", f)
	var crossings := _seam_crossings(t)
	var most := [0.0, 0.0, -INF]
	var bad := 0
	var turns := 0
	var on_faces := 0
	for i in crossings.size():
		var q: Vector3 = crossings[i][0]
		if crossings[i][2]:
			on_faces += 1
		for way: Vector3 in [q.cross(crossings[i][1]).normalized(), _shore_fall(p, q, radius)]:
			var path: Array[Vector3] = [q]
			for side in [-1, 1]:
				for m in range(1, SEAM_HALF + 1):
					var at := _across(q, way, side * m, radius)
					if not on_coast.call(at):
						break
					if side < 0:
						path.push_front(at)
					else:
						path.append(at)
			bad += _seam_steps(t, path, most)
		if i % SEAM_ALONG != 0:
			continue
		# Along the coast: the contour through q, back then on.
		var shore := p.map.at(WorldPlan.S_SHORE, q)
		var coast: Array[Vector3] = [q]
		for side: float in [-1.0, 1.0]:
			var at := q
			for m in SEAM_HALF_ALONG:
				var along := at.cross(_shore_rise(p, at, radius)).normalized() * side
				at = _onto_shore(p, _across(at, along, 1.0, radius), radius, shore)
				if not on_coast.call(at):
					break
				if side < 0.0:
					coast.push_front(at)
				else:
					coast.append(at)
		for k in coast.size() - 1:
			if (p.map.at(WorldPlan.S_SHORE, coast[k]) >= t._cliff_line(coast[k])) \
					!= (p.map.at(WorldPlan.S_SHORE, coast[k + 1]) >= t._cliff_line(coast[k + 1])):
				turns += 1
		bad += _seam_steps(t, coast, most)
	return [crossings.size(), on_faces, turns, most, bad]

## [point, the edge's unit tangent there, whether the edge is a cube face's]:
## where a cell's edge crosses the cliff line (S_SHORE at WorldTerrain._cliff_line)
## on a cliff coast of either kind (_on_cliff_coast), to a few millimetres. Over
## the edges of cells within 1.5 km of the water with a range or plateau near
## (as _cliff_spots draws from) whose corners' S_SHORE spans CLIFF_IN to
## CLIFF_BAY in part, each edge once, tried at sixteen points along it.
func _seam_crossings(t: WorldTerrain) -> Array:
	var p := t.plan
	var f := PackedFloat64Array(); f.resize(WorldPlan.S_SIZE)
	var off_line := func(d: Vector3) -> float: return p.map.at(WorldPlan.S_SHORE, d) - t._cliff_line(d)
	var out := []
	var seen := {}
	for index in CubeSphere.FACES * PlanMap.CELLS * PlanMap.CELLS:
		var key := PlanShapes.cell_key(index)
		var rr := CubeSphere.node_rect(key)
		p.sample(CubeSphere.direction(key.x, rr.x + 0.5 * rr.z, rr.y + 0.5 * rr.z), f)
		if absf(f[WorldPlan.S_SHORE]) >= 1500.0 or f[WorldPlan.S_PLATEAU] <= 0.0 and f[WorldPlan.S_MOUNTAIN] <= 0.0:
			continue
		for e: Array in [[0, 1], [2, 3], [0, 2], [1, 3]]:
			var a := Vector2(rr.x + (e[0] & 1) * rr.z, rr.y + (e[0] >> 1) * rr.z)
			var b := Vector2(rr.x + (e[1] & 1) * rr.z, rr.y + (e[1] >> 1) * rr.z)
			var da := CubeSphere.direction(key.x, a.x, a.y)
			var db := CubeSphere.direction(key.x, b.x, b.y)
			var sa := p.map.at(WorldPlan.S_SHORE, da)
			var sb := p.map.at(WorldPlan.S_SHORE, db)
			if minf(sa, sb) >= WorldTerrain.CLIFF_BAY or maxf(sa, sb) <= WorldTerrain.CLIFF_IN:
				continue
			var mid := (da + db).normalized()
			var id := Vector3i(roundi(mid.x * 1e6), roundi(mid.y * 1e6), roundi(mid.z * 1e6))
			if seen.has(id):
				continue
			seen[id] = true
			var on_face := a.x == b.x and absf(a.x) == 1.0 or a.y == b.y and absf(a.y) == 1.0
			var tangent := db - da
			var prev: float = off_line.call(da)
			for k in range(1, 17):
				var now: float = off_line.call(CubeSphere.direction(key.x, lerpf(a.x, b.x, k / 16.0), lerpf(a.y, b.y, k / 16.0)))
				if (prev > 0.0) != (now > 0.0):
					var lo := (k - 1) / 16.0
					var hi := k / 16.0
					var low_above := prev > 0.0
					for i in 30:
						var half_way := 0.5 * (lo + hi)
						if (off_line.call(CubeSphere.direction(key.x, lerpf(a.x, b.x, half_way), lerpf(a.y, b.y, half_way))) > 0.0) == low_above:
							lo = half_way
						else:
							hi = half_way
					var w := 0.5 * (lo + hi)
					var q := CubeSphere.direction(key.x, lerpf(a.x, b.x, w), lerpf(a.y, b.y, w))
					if _on_cliff_coast(p, q, &"range", f) or _on_cliff_coast(p, q, &"plateau", f):
						out.append([q, (tangent - q * q.dot(tangent)).normalized(), on_face])
				prev = now
	return out

## How many of the metre steps along `path` break test_a_cliff_coast_is_seamless's
## bounds; `most` keeps [the line's largest step, S_SHORE's, and the ground's most
## off its own slope over the face's fall]. The cliff's height is the highest ground along the way:
## each runs through a crossing, where the ground stands at the cliff's top. The
## line and S_SHORE are read where height_at reads the ground, `d` normalised once
## more: on a face a few millimetres' rounding is a metre or more of height.
func _seam_steps(t: WorldTerrain, path: Array[Vector3], most: Array) -> int:
	var p := t.plan
	var heights: Array[float] = []
	var lines: Array[float] = []
	var shores: Array[float] = []
	for d in path:
		heights.append(t.height_at(d))
		lines.append(t._cliff_line(d.normalized()))
		shores.append(p.map.at(WorldPlan.S_SHORE, d.normalized()))
	return _seam_count(heights, lines, shores, heights.max() - p.sea_level, most)

## _seam_steps's count over the ground's `heights` along a path, the cliff line
## and S_SHORE there, and the cliff's height over the sea, `face`.
func _seam_count(heights: Array[float], lines: Array[float], shores: Array[float], face: float, most: Array) -> int:
	var steps := heights.size() - 1
	# By step: the line's move, S_SHORE's, the ground's rise, and the face's fall
	# those moves allow.
	var line := PackedFloat64Array()
	var shore := PackedFloat64Array()
	var rise := PackedFloat64Array()
	var fall := PackedFloat64Array()
	for k in steps:
		line.append(absf(lines[k + 1] - lines[k]))
		shore.append(absf(shores[k + 1] - shores[k]))
		rise.append(heights[k + 1] - heights[k])
		fall.append(face * (line[k] + shore[k]) / WorldTerrain.CLIFF_RUN)
	var bad := 0
	for k in steps:
		# The ground's own slope: the mean of the steps either side (the one
		# there is, at an end), and the mean of the face's fall they allow.
		var own := 0.0
		var own_fall := 0.0
		var beside := 0
		for j in [k - 1, k + 1]:
			if j >= 0 and j < steps:
				own += rise[j]
				own_fall += fall[j]
				beside += 1
		if beside > 0:
			own /= beside
			own_fall /= beside
		var step := absf(rise[k] - own) - fall[k] - own_fall
		most[0] = maxf(most[0], line[k])
		most[1] = maxf(most[1], shore[k])
		most[2] = maxf(most[2], step)
		if line[k] > LINE_STEP_MOST or shore[k] > SHORE_STEP_MOST or step > SEAM_SLACK:
			bad += 1
	return bad

## The seam test's measure tells a step from a slope: along a cliff top whose line
## stands still, an even rise of 2.7 m a metre (WADIS's held fan) is no seam, and
## a 2 m step on level ground or on that rise is one, at a path's end too.
func test_the_seam_measure_tells_a_step_from_a_slope():
	var lines: Array[float] = []
	var shores: Array[float] = []
	var slope: Array[float] = []
	for k in 21:
		lines.append(41.5)
		shores.append(44.4)
		slope.append(560.0 + 2.7 * k)
	assert_eq(_seam_count(slope, lines, shores, 700.0, [0.0, 0.0, -INF]), 0, "an even slope")
	for at in [10, 20]:
		var level: Array[float] = []
		var sloped: Array[float] = []
		for k in 21:
			level.append(560.0 + (2.0 if k >= at else 0.0))
			sloped.append(slope[k] + (2.0 if k >= at else 0.0))
		assert_gt(_seam_count(level, lines, shores, 700.0, [0.0, 0.0, -INF]), 0, "a step on level ground, at %d" % at)
		assert_gt(_seam_count(sloped, lines, shores, 700.0, [0.0, 0.0, -INF]), 0, "a step on the slope, at %d" % at)

## A sea cliff's bay lays its beach a little over sea level up to the world's bay
## depth (WorldTerrain.bay_depth) of S_SHORE inland of the water
## (WorldTerrain._beach), and where a world's cells are small a cell can lie all
## on land within it: PlanBounds holds every cell with a corner under the bay
## depth down to sea level. With bays CLIFF_BAY deep, 53 such cells of
## TOMERKA-79 (BAY_BOUNDS_SEED, 15.7 km across, cells of 386 m) stood over it
## without that; with bays no deeper than its cells allow, none on it or on
## fifteen more worlds of 15 to 55 km, so this holds the beach to the bounds
## however PlanBounds comes to.
const BAY_BOUNDS_SEED := 71

func test_the_bounds_hold_a_bays_beach_where_cells_are_small():
	var r := WorldRecipe.from_seed(BAY_BOUNDS_SEED)
	var p := r.plan()
	var bay := WorldTerrain.bay_depth(r.radius_m)
	var nearest := PackedFloat32Array()
	var farthest := PackedFloat32Array()
	p.map.cell_range(WorldPlan.S_SHORE, nearest, farthest)
	var near := 0
	var dry := 0
	var over := 0
	for index in nearest.size():
		if nearest[index] >= bay:
			continue
		near += 1
		if nearest[index] >= 0.0:
			dry += 1
		if p.bounds_of(PlanShapes.cell_key(index)).x > p.sea_level:
			over += 1
	gut.p("%d cells with a corner within %.0f m of the water, %d of them all on land" % [near, bay, dry])
	assert_gt(dry, 0, "cells all on land within the bay depth of the water")
	assert_eq(over, 0, "cells within the bay depth of the water whose low bound stands over sea level")

## On land, just off the water: the S_SHORE a walk along a coast keeps to.
const WALK_SHORE := 2.0
## A walk's steps between its points, and the most it looks for a cliff's face.
const WALK_STRIDE := 10.0
const CLIFF_LOOK_M := 1500.0

## Up to `n` walks along coasts of `kind` (&"range" or &"plateau") where the land
## meets the sea in a cliff: each from a seeded spot of _cliff_spots, set on its
## water's edge, WANDER_WALK metres along the coast with a point every
## WANDER_STEP, the land on its left or, if that way leaves the cliff coast before
## the end, on its right; a spot whose walk leaves it both ways is passed over.
func _cliff_walks(t: WorldTerrain, kind: StringName, n: int) -> Array:
	var out := []
	for d in _cliff_spots(t, CLIFF_SPOTS, kind):
		var walk := _coast_walk(t, d, 1.0, kind)
		if walk.is_empty():
			walk = _coast_walk(t, d, -1.0, kind)
		if not walk.is_empty():
			out.append(walk)
			if out.size() == n:
				break
	return out

## A walk along the water's edge (S_SHORE at WALK_SHORE) from `d`, WALK_STRIDE
## metres at a time, the land on its left if `way` is 1 and on its right if -1: a
## point every WANDER_STEP over WANDER_WALK, each on a cliff coast of `kind`
## (_on_cliff_coast); empty if it leaves one first.
func _coast_walk(t: WorldTerrain, d: Vector3, way: float, kind: StringName) -> Array[Vector3]:
	var p := t.plan
	var radius := t.radius
	var f := PackedFloat64Array(); f.resize(WorldPlan.S_SIZE)
	var q := _onto_shore(p, d, radius)
	var out: Array[Vector3] = [q]
	var gone := 0.0
	while out.size() <= int(WANDER_WALK / WANDER_STEP):
		var along := q.cross(_shore_rise(p, q, radius)).normalized() * way
		q = _onto_shore(p, _across(q, along, WALK_STRIDE, radius), radius)
		gone += WALK_STRIDE
		if gone >= out.size() * WANDER_STEP - 0.5 * WALK_STRIDE:
			if not _on_cliff_coast(p, q, kind, f):
				return []
			out.append(q)
	return out

## Whether `d` is on a coast of `kind` where the land meets the sea in a cliff,
## as _cliff_spots counts one (a plateau's top, or a range's weight held to the
## water half or more), out of the kept discs and the canyons.
func _on_cliff_coast(p: WorldPlan, d: Vector3, kind: StringName, f: PackedFloat64Array) -> bool:
	p.sample(d, f)
	if f[WorldPlan.S_KEEP] > 0.0 or f[WorldPlan.S_CANYON] < INF:
		return false
	if kind == &"plateau":
		return f[WorldPlan.S_PLATEAU] >= 1.0
	return p.map.held(WorldPlan.S_MOUNTAIN, WorldPlan.S_SHORE, d) >= 0.5

## `d` moved along the shore's rise to where S_SHORE is `shore` (WALK_SHORE).
func _onto_shore(p: WorldPlan, d: Vector3, radius: float, shore := WALK_SHORE) -> Vector3:
	for i in 8:
		var off := p.map.at(WorldPlan.S_SHORE, d) - shore
		if absf(off) < 0.01:
			break
		var rise := _shore_rise(p, d, radius)
		if rise.length_squared() < 1e-8:
			break
		d = _across(d, rise.normalized(), -off / rise.length(), radius)
	return d

## The plan's S_SHORE's rise at `d`, per metre, as a tangent: inland.
func _shore_rise(p: WorldPlan, d: Vector3, radius: float) -> Vector3:
	var e1 := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	var e2 := d.cross(e1)
	var gx := p.map.at(WorldPlan.S_SHORE, _across(d, e1, 1.0, radius)) - p.map.at(WorldPlan.S_SHORE, _across(d, e1, -1.0, radius))
	var gy := p.map.at(WorldPlan.S_SHORE, _across(d, e2, 1.0, radius)) - p.map.at(WorldPlan.S_SHORE, _across(d, e2, -1.0, radius))
	return (e1 * gx + e2 * gy) * 0.5

## [metres, unit tangent at `q`]: how far from `q`, on the water's edge, the
## nearest point of a cliff's face stands, and the way to it. Over a fan of rays
## round the shore's rise, 75° either way in 15° steps (nearest the rise first),
## the first point each reaches, to half a metre, where the ground stands half
## CLIFF_DROP over the sea; INF if none within CLIFF_LOOK_M.
func _cliff_line_from(t: WorldTerrain, q: Vector3) -> Array:
	var p := t.plan
	var radius := t.radius
	var up := _shore_rise(p, q, radius).normalized()
	var side := q.cross(up).normalized()
	var over := p.sea_level + 0.5 * CLIFF_DROP
	var best := INF
	var best_way := up
	for k in 11:
		var a := deg_to_rad(15.0 * ((k + 1) >> 1) * (1.0 if k % 2 == 1 else -1.0))
		var way := (up * cos(a) + side * sin(a)).normalized()
		var m := 0.0
		while m <= minf(best, CLIFF_LOOK_M):
			if t.height_at(_across(q, way, m, radius)) >= over:
				var lo := maxf(m - 5.0, 0.0)
				var hi := m
				while hi - lo > 0.5:
					var mid := 0.5 * (lo + hi)
					if t.height_at(_across(q, way, mid, radius)) >= over:
						hi = mid
					else:
						lo = mid
				if hi < best:
					best = hi
					best_way = way
				break
			m += 5.0
	return [best, best_way]

func test_canyon_walls_step_up_and_meet_the_ground_with_no_seam():
	var t := WorldTerrain.new(_wadis())
	var p := t.plan
	var radius := t.radius
	var rng := RandomNumberGenerator.new(); rng.seed = 89
	var kinds := {}
	var walls := 0
	var profiles := 0
	while profiles < 120:
		# Half the profiles from a point of a path, half from between two, where
		# the floor and rim are lerped.
		var c: Dictionary = p.shapes.canyons[rng.randi_range(0, p.shapes.canyons.size() - 1)]
		var path: PackedVector3Array = c.path
		var i := rng.randi_range(1, path.size() - 2)
		var along := 0.0 if profiles % 2 == 0 else rng.randf()
		var at := path[i].lerp(path[i + 1], along).normalized()
		var ahead := path[i + 1] - path[i - 1] if along == 0.0 else path[i + 1] - path[i]
		var across := at.cross(ahead).normalized()
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var reach: float = lerpf(c.half_floor[i], c.half_floor[i + 1], along) \
			+ lerpf(c.rim[i], c.rim[i + 1], along) * WorldPlan.CANYON_WALL_RUN
		if p.keep_weight(at) > 0.0:
			continue
		profiles += 1
		var inside := _across(at, across, side * (reach - 0.05), radius)
		var outside := _across(at, across, side * (reach + 0.05), radius)
		assert_almost_eq(t.height_at(inside), t.height_at(outside), 0.25, "the ground where the walls end")
		var m: float = lerpf(c.half_floor[i], c.half_floor[i + 1], along) + 1.0
		while m < reach - 1.0:
			var g := t.ground_at(_across(at, across, side * m, radius), 0.0)
			kinds[g] = kinds.get(g, 0) + 1
			walls += 1
			m += 2.0
	gut.p("colours across canyon walls: %s" % kinds)
	assert_gt(kinds.get(&"rock", 0), walls / 10, "the walls' risers are rock")
	assert_gt(kinds.get(&"ground_high", 0), walls / 10, "their ledges ground_high")

## The heights of `t` at `n` seeded directions, even over the sphere.
func _heights(t: WorldTerrain, n: int) -> Array[float]:
	var rng := RandomNumberGenerator.new(); rng.seed = 27
	var out: Array[float] = []
	for k in n:
		out.append(t.height_at(_dir(rng)))
	return out

## `n` seeded points in the disc of `radius_m` round `centre`, even over its area.
func _disc_points(centre: Vector3, radius_m: float, n: int) -> Array[Vector3]:
	var rng := RandomNumberGenerator.new(); rng.seed = 33
	var radius := _wadis().radius_m
	var out: Array[Vector3] = []
	for k in n:
		out.append(_off_by(centre, sqrt(rng.randf()) * radius_m, rng.randf() * TAU, radius))
	return out

## As _off_by, `m` metres from `centre` on bearing `bearing` on a world of
## `radius`, but worked out in 64-bit floats and only then made a Vector3: so
## points a metre apart are a metre apart to under a millimetre (_off_by turns
## 32-bit vectors, a few millimetres out on WADIS).
func _at(centre: Vector3, m: float, bearing: float, radius: float) -> Vector3:
	var n := sqrt(centre.x * centre.x + centre.y * centre.y + centre.z * centre.z)
	var cx := centre.x / n
	var cy := centre.y / n
	var cz := centre.z / n
	# East, centre x UP (or x RIGHT at a pole), then north, centre x east.
	var ex := -cz
	var ey := 0.0
	var ez := cx
	if ex * ex + ez * ez < 1e-6:
		ex = 0.0; ey = cz; ez = -cy
	var en := sqrt(ex * ex + ey * ey + ez * ez)
	ex /= en; ey /= en; ez /= en
	var nx := cy * ez - cz * ey
	var ny := cz * ex - cx * ez
	var nz := cx * ey - cy * ex
	var tx := ex * cos(bearing) + nx * sin(bearing)
	var ty := ey * cos(bearing) + ny * sin(bearing)
	var tz := ez * cos(bearing) + nz * sin(bearing)
	var a := m / radius
	return Vector3(cx * cos(a) + tx * sin(a), cy * cos(a) + ty * sin(a), cz * cos(a) + tz * sin(a))

## The direction `metres` from `from` on a world of `radius`, on bearing `bearing`.
func _off_by(from: Vector3, metres: float, bearing: float, radius: float) -> Vector3:
	return WorldPlan._toward(from, metres / radius, bearing)

## A random unit direction, even over the sphere.
func _dir(rng: RandomNumberGenerator) -> Vector3:
	var z := rng.randf_range(-1.0, 1.0)
	var a := rng.randf() * TAU
	var r := sqrt(1.0 - z * z)
	return Vector3(r * cos(a), r * sin(a), z)

## About `n` points spread along the cube's 12 edges, its 8 corners among them,
## each as [the point, a unit tangent there that crosses the edge].
func _face_edge_points(n: int) -> Array:
	var out := []
	var per := ceili(n / 12.0)
	for a in CubeSphere.FACES:
		for b in range(a + 1, CubeSphere.FACES):
			var na: Vector3 = CubeSphere.AXES[a][0]
			var nb: Vector3 = CubeSphere.AXES[b][0]
			if na.dot(nb) != 0.0:
				continue   # opposite faces share no edge
			var along := na.cross(nb)
			var eu: Vector3 = CubeSphere.AXES[a][1]
			var ev: Vector3 = CubeSphere.AXES[a][2]
			for k in per:
				var p := na + nb + along * (-1.0 + 2.0 * float(k) / float(per - 1))
				var e := CubeSphere.direction(a, p.dot(eu), p.dot(ev))
				var across := (nb - na) - e * e.dot(nb - na)
				out.append([e, across.normalized()])
	return out

func _centre(cell: Vector4i) -> Vector3:
	var r := CubeSphere.node_rect(cell)
	return CubeSphere.direction(cell.x, r.x + r.z * 0.5, r.y + r.z * 0.5)

## WADIS's ground at `d`, as its terrain draws it.
func _ground(d: Vector3) -> float:
	if _wadis_terrain == null:
		_wadis_terrain = WorldTerrain.new(_wadis())
	return _wadis_terrain.height_at(d)

## The share of `n` seeded directions, even over the sphere, where `pred` holds.
func _share(pred: Callable, n: int) -> float:
	var rng := RandomNumberGenerator.new(); rng.seed = 21
	var hits := 0
	for k in n:
		if pred.call(_dir(rng)):
			hits += 1
	return float(hits) / n

## How many separate bodies of `land` the plan has: land_at at every cell's
## centre, flooded through the map's neighbours.
func _components(p: WorldPlan, land: WorldPlan.Land) -> int:
	var of := {}
	for face in CubeSphere.FACES:
		for j in PlanMap.CELLS:
			for i in PlanMap.CELLS:
				var c := Vector4i(face, PlanMap.PLAN_DEPTH, i, j)
				if p.land_at(_centre(c)) == land:
					of[c] = true
	var bodies := 0
	var seen := {}
	for c: Vector4i in of:
		if seen.has(c):
			continue
		bodies += 1
		seen[c] = true
		var todo: Array[Vector4i] = [c]
		while not todo.is_empty():
			for o in p.map.neighbours(todo.pop_back()):
				if of.has(o) and not seen.has(o):
					seen[o] = true
					todo.append(o)
	return bodies

## The first desert world, by seed, whose rolled dials meet `cond`.
func _desert_with(cond: Callable) -> WorldRecipe:
	for s in 10000:
		var r := WorldRecipe.from_seed(s)
		if r.is_desert() and cond.call(PlanDials.roll(r.seed, r.radius_m)):
			return r
	return null

## Every cell of every sea, as the quadtree's node keys.
func _sea_cells(p: WorldPlan) -> Dictionary:
	var out := {}
	for sea: Dictionary in p.shapes.seas:
		for c: int in sea.cells:
			out[PlanShapes.cell_key(c)] = true
	return out

## The direction of every corner shared by a sea's cell and a land cell.
func _outline(p: WorldPlan, sea: Dictionary) -> Array[Vector3]:
	var wet := {}
	var dry := {}
	for face in CubeSphere.FACES:
		for j in PlanMap.CELLS:
			for i in PlanMap.CELLS:
				var into: Dictionary = wet if sea.has(Vector4i(face, PlanMap.PLAN_DEPTH, i, j)) else dry
				for corner in 4:
					into[p.map.corner_dir(face, i + (corner & 1), j + (corner >> 1))] = true
	var out: Array[Vector3] = []
	for d: Vector3 in wet:
		if dry.has(d):
			out.append(d)
	return out

## The direction `angle` radians from `d`, on a seeded bearing.
func _off(d: Vector3, angle: float, rng: RandomNumberGenerator) -> Vector3:
	var across := _dir(rng)
	across = (across - d * d.dot(across)).normalized()
	return (d * cos(angle) + across * sin(angle)).normalized()

## Vector3(radians from `d` to the nearest point of any range's spine, the
## spine's height there, that range's half-width), every segment tried.
func _nearest_spine(p: WorldPlan, d: Vector3) -> Vector3:
	var out := Vector3(INF, 0.0, 0.0)
	for r: Dictionary in p.shapes.ranges:
		var spine: PackedVector3Array = r.spine
		for s in spine.size() - 1:
			var a := spine[s]
			var ab := spine[s + 1] - a
			var t := clampf((d - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
			var angle := d.angle_to(a + ab * t)
			if angle < out.x:
				out = Vector3(angle, lerpf(r.height[s], r.height[s + 1], t), r.half_width)
	return out

## By group, the indices of its ranges.
func _range_groups(p: WorldPlan) -> Dictionary:
	var out := {}
	for i in p.shapes.ranges.size():
		var g: int = p.shapes.ranges[i].group
		if not out.has(g):
			out[g] = []
		out[g].append(i)
	return out

## Each pair of neighbours in a group (Vector2i, the lower index first): each
## range and the range of its group whose spine comes nearest its own.
func _neighbour_pairs(p: WorldPlan) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for members: Array in _range_groups(p).values():
		for i: int in members:
			var best := -1
			var best_m := INF
			for j: int in members:
				if j == i:
					continue
				var near := INF
				for d: Vector3 in p.shapes.ranges[i].spine:
					near = minf(near, _nearest_on(p.shapes.ranges[j].spine, d).x)
				if near < best_m:
					best_m = near
					best = j
			if best >= 0:
				var pair := Vector2i(mini(i, best), maxi(i, best))
				if not out.has(pair):
					out.append(pair)
	return out

## Metres along `spine` to each of its points, from its first.
func _along(spine: PackedVector3Array, radius: float) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	out.resize(spine.size())
	out[0] = 0.0
	for k in range(1, spine.size()):
		out[k] = out[k - 1] + spine[k - 1].angle_to(spine[k]) * radius
	return out

## The nearest point of `path` to `d`.
func _foot(path: PackedVector3Array, d: Vector3) -> Vector3:
	var at := _nearest_on(path, d)
	var s := int(at.y)
	return path[s].lerp(path[s + 1], at.z).normalized()

# Vector2i(where a canyon's walls end below the base, the foothills and the
# DETAIL_REACH of the land there, the places tried): either side of every point of every
# canyon's path of `p`, across it as the plan draws its rim.
func _walls_short(p: WorldPlan) -> Vector2i:
	var radius := p.shapes.radius_m
	var out := Vector2i.ZERO
	for c: Dictionary in p.shapes.canyons:
		var path: PackedVector3Array = c.path
		var n := path.size()
		for i in n:
			var across := path[i].cross(path[mini(i + 1, n - 1)] - path[maxi(i - 1, 0)]).normalized()
			var reach: float = (c.half_floor[i] + c.rim[i] * WorldPlan.CANYON_WALL_RUN) / radius
			for side: float in [-1.0, 1.0]:
				var d := (path[i] * cos(reach) + across * side * sin(reach)).normalized()
				var need: float = p.map.at(WorldPlan.S_BASE, d) + p.map.at(WorldPlan.S_FOOTHILL, d) + WorldPlan.DETAIL_REACH[p.land_at(d)]
				if need > c.floor[i] + c.rim[i] + 0.01:
					out.x += 1
				out.y += 1
	return out

## Radians from `d` to the nearest point of segment `s` of `path`.
func _segment_rad(path: PackedVector3Array, s: int, d: Vector3) -> float:
	var a := path[s]
	var ab := path[s + 1] - a
	return d.angle_to(a + ab * clampf((d - a).dot(ab) / ab.length_squared(), 0.0, 1.0))

## Vector3(radians from `d` to the nearest point of `path`, its segment, how
## far along it), every segment tried.
func _nearest_on(path: PackedVector3Array, d: Vector3) -> Vector3:
	var out := Vector3(INF, 0.0, 0.0)
	for s in path.size() - 1:
		var a := path[s]
		var ab := path[s + 1] - a
		var t := clampf((d - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var angle := d.angle_to(a + ab * t)
		if angle < out.x:
			out = Vector3(angle, s, t)
	return out

## What canyon_at should give at `d`, every segment of every canyon tried: of
## each canyon, the nearest point of its path whose walls reach `d` (its floor's
## half-width and CANYON_WALL_RUN times its rim); of those, the one whose cut
## stands lowest at `d` (its floor, and its stepped walls' rise past the
## floor's edge, PlanShapes.wall_rise).
## Nearest by the chord, as canyon_at measures, so where two points of a path
## are as near as makes no odds (inside a bend) both pick the same.
func _brute_canyon(p: WorldPlan, d: Vector3) -> Vector3:
	var radius := p.shapes.radius_m
	var out := Vector3(INF, 0.0, 0.0)
	var lowest := INF
	for c: Dictionary in p.shapes.canyons:
		var path: PackedVector3Array = c.path
		var best := INF
		var got := Vector3.ZERO
		var cut := INF
		for s in path.size() - 1:
			var a := path[s]
			var ab := path[s + 1] - a
			var t := clampf((d - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
			var chord := d.distance_to(a + ab * t)
			var metres := d.angle_to(a + ab * t) * radius
			var half := lerpf(c.half_floor[s], c.half_floor[s + 1], t)
			var rim := lerpf(c.rim[s], c.rim[s + 1], t)
			if chord < best and metres <= half + rim * WorldPlan.CANYON_WALL_RUN:
				best = chord
				var bed := lerpf(c.floor[s], c.floor[s + 1], t)
				got = Vector3(metres / half, bed, rim)
				cut = bed + PlanShapes.wall_rise(metres - half)
		if cut < lowest:
			lowest = cut
			out = got
	return out

## Radians from `d` to the nearest of `points`.
func _nearest(d: Vector3, points: Array[Vector3]) -> float:
	var near := INF
	for o in points:
		near = minf(near, d.angle_to(o))
	return near

## `n` seeded directions, even over the sphere.
func _dirs(n: int) -> Array[Vector3]:
	var rng := RandomNumberGenerator.new(); rng.seed = 61
	var out: Array[Vector3] = []
	for k in n:
		out.append(_dir(rng))
	return out

## Points on a canyon's floor are no nearer its edge than this share of its
## half-width (at least 11 m on the narrowest floor: past a 5 m slope's reach).
const FLOOR_IN := 0.85

## `n` seeded points on `p`'s canyon floors: each a seeded point of a seeded
## canyon's path moved across it up to FLOOR_IN of its floor's half-width, kept
## where the plan has it on a floor (S_CANYON FLOOR_IN or less), out of every
## kept disc. Without `lab`, none on the lab's canyon (smaller WADIS spec §7),
## whose floor falls at a walk's slope, not a landing's.
func _canyon_floor_points(p: WorldPlan, n: int, lab := true) -> Array[Vector3]:
	var rng := RandomNumberGenerator.new(); rng.seed = 71
	var radius := p.shapes.radius_m
	var f := PackedFloat64Array(); f.resize(WorldPlan.S_SIZE)
	var out: Array[Vector3] = []
	while out.size() < n:
		var c: Dictionary = p.shapes.canyons[rng.randi_range(0, p.shapes.canyons.size() - 1)]
		if c.has("lab") and not lab:
			continue
		var path: PackedVector3Array = c.path
		var s := rng.randi_range(0, path.size() - 2)
		var t := rng.randf()
		var q := path[s].lerp(path[s + 1], t).normalized()
		var across := q.cross(path[s + 1] - path[s]).normalized()
		var off: float = rng.randf_range(-FLOOR_IN, FLOOR_IN) * lerpf(c.half_floor[s], c.half_floor[s + 1], t) / radius
		var d := (q * cos(off) + across * sin(off)).normalized()
		p.sample(d, f)
		if f[WorldPlan.S_CANYON] <= FLOOR_IN and f[WorldPlan.S_KEEP] == 0.0:
			out.append(d)
	return out

## The slope of `t`'s ground at `d`, radians: from its heights `step` metres
## either way along two bearings at right angles.
func _slope(t: WorldTerrain, d: Vector3, step: float) -> float:
	var r := t.radius
	var gx := (t.height_at(_at(d, step, 0.0, r)) - t.height_at(_at(d, step, PI, r))) / (2.0 * step)
	var gy := (t.height_at(_at(d, step, 0.5 * PI, r)) - t.height_at(_at(d, step, 1.5 * PI, r))) / (2.0 * step)
	return atan(sqrt(gx * gx + gy * gy))

## The unit direction `metres` from the unit direction `at` along the great
## circle toward the unit tangent `across` (backward for negative metres), on a
## world of `radius` metres.
func _across(at: Vector3, across: Vector3, metres: float, radius: float) -> Vector3:
	return (at * cos(metres / radius) + across * sin(metres / radius)).normalized()

## Quadtree nodes of `t`'s world to hold its ground to the plan's bounds: `n`
## seeded ones spread over `depths`, and at depths 8 and 10 the nodes round
## SPOTS seeded points of each kind where the detail is most or the land changes:
## on the coast (where the water's edge crosses a cell), on a coast where a range
## or plateau meets the sea, across a canyon's walls, on a plateau's edge band and
## on a range's flanks; and on SPOTS buttes, their tops, and their faces and
## aprons on every corner's bearing.
const SPOTS := 40

func _keys_at_depths(t: WorldTerrain, depths: Array, n: int) -> Array[Vector4i]:
	var rng := RandomNumberGenerator.new(); rng.seed = 73
	var p := t.plan
	var radius := t.radius
	var out: Array[Vector4i] = []
	for k in n:
		out.append(CubeSphere.key_for(_dir(rng), depths[k % depths.size()]))
	var f := PackedFloat64Array(); f.resize(WorldPlan.S_SIZE)
	var kinds := {
		"coast": func() -> bool: return absf(f[WorldPlan.S_SHORE]) < 300.0,
		"cliff": func() -> bool: return absf(f[WorldPlan.S_SHORE]) < 1500.0 \
			and (f[WorldPlan.S_MOUNTAIN] > 0.0 or f[WorldPlan.S_PLATEAU] > 0.0),
		"plateau edge": func() -> bool: return f[WorldPlan.S_PLATEAU] > 0.0 and f[WorldPlan.S_PLATEAU] < 1.0,
		"flanks": func() -> bool: return f[WorldPlan.S_MOUNTAIN] > 0.3,
	}
	var spots: Array[Vector3] = []
	for kind: String in kinds:
		var found := 0
		for k in 200000:
			var d := _dir(rng)
			p.sample(d, f)
			if f[WorldPlan.S_KEEP] == 0.0 and kinds[kind].call():
				spots.append(d)
				found += 1
				if found == SPOTS:
					break
		assert_eq(found, SPOTS, "spots on the %s" % kind)
	# Across canyon walls: out from the floor's edge to the walls' end.
	for k in SPOTS:
		var c: Dictionary = p.shapes.canyons[rng.randi_range(0, p.shapes.canyons.size() - 1)]
		var i := rng.randi_range(1, c.path.size() - 2)
		var at: Vector3 = c.path[i]
		var across: Vector3 = at.cross(c.path[i + 1] - c.path[i - 1]).normalized()
		var out_m: float = rng.randf_range(c.half_floor[i], c.half_floor[i] + c.rim[i] * WorldPlan.CANYON_WALL_RUN)
		var off := (1.0 if rng.randf() < 0.5 else -1.0) * out_m / radius
		spots.append((at * cos(off) + across * sin(off)).normalized())
	# On the cliff line itself, and over its face; and where the line stands
	# BAY_FROM or more inland, on the bay's beach, halfway to the water and by
	# the cliff's foot.
	var bays := 0
	for d in _cliff_spots(t, SPOTS):
		var fall := _shore_fall(p, d, radius)
		var shore := p.map.at(WorldPlan.S_SHORE, d)
		var line := t._cliff_line(d)
		spots.append(d)
		spots.append(_across(d, fall, shore - line + 5.0, radius))
		if line >= BAY_FROM:
			bays += 1
			var foot := line - WorldTerrain.CLIFF_RUN
			spots.append(_across(d, fall, shore - 0.5 * foot, radius))
			spots.append(_across(d, fall, shore - foot + 2.0, radius))
	assert_gt(bays, 4, "spots behind a bay")
	# On buttes: their tops, faces and aprons.
	assert_gt(p.shapes.buttes.size(), SPOTS / 4, "buttes to look at")
	for i in mini(SPOTS, p.shapes.buttes.size()):
		spots.append_array(_butte_spots(p.shapes.buttes[i], radius))
	for d in spots:
		for depth in [8, 10]:
			out.append(CubeSphere.key_for(d, depth))
	return out

## `n` points inside the quadtree node `key`, in an even grid off its edges.
func _points_in(key: Vector4i, n: int) -> Array[Vector3]:
	var r := CubeSphere.node_rect(key)
	var side := roundi(sqrt(float(n)))
	var out: Array[Vector3] = []
	for j in side:
		for i in side:
			out.append(CubeSphere.direction(key.x, r.x + (i + 0.5) / side * r.z, r.y + (j + 0.5) / side * r.z))
	return out

## `n` seeded spots over `t`'s open ground (dunes or plains), out of the kept discs.
func _open_ground(t: WorldTerrain, n: int) -> Array[Vector3]:
	var rng := RandomNumberGenerator.new(); rng.seed = 79
	var out: Array[Vector3] = []
	while out.size() < n:
		var d := _dir(rng)
		var land := t.plan.land_at(d)
		if (land == WorldPlan.Land.DUNES or land == WorldPlan.Land.PLAINS) and t.plan.keep_weight(d) == 0.0:
			out.append(d)
	return out

## Metres between the samples _horizon_feature takes along a bearing.
const HORIZON_STEP := 250.0

## True if, from `altitude` metres over the ground at `d`, something can be
## seen on one of 36 bearings: a sample, every HORIZON_STEP out to as far as the
## plan's highest ground could show over the curve, whose land is not open
## ground (a range, a plateau or the sea, its water at sea level), that a
## canyon's walls reach, or whose ground stands 60 m over the spot's, and whose
## elevation from the eye is HORIZON_CLEAR or more over every nearer sample's.
const HORIZON_CLEAR := 0.05

func _horizon_feature(t: WorldTerrain, d: Vector3, altitude: float) -> bool:
	var p := t.plan
	var r := t.radius
	var here := t.height_at(d)
	var eye := r + here + altitude
	var highest := -INF
	for face in CubeSphere.FACES:
		highest = maxf(highest, p.bounds_of(Vector4i(face, 0, 0, 0)).y)
	var reach := sqrt(2.0 * r * altitude) + sqrt(2.0 * r * maxf(highest - here, 0.0))
	var clear := deg_to_rad(HORIZON_CLEAR)
	var f := PackedFloat64Array(); f.resize(WorldPlan.S_SIZE)
	for b in 36:
		var over := -INF
		var m := HORIZON_STEP
		while m <= reach:
			var q := _at(d, m, deg_to_rad(b * 10.0), r)
			p.sample(q, f)
			var land := WorldPlan.land_in(f)
			var h := t.height_at(q)
			if land == WorldPlan.Land.SEA:
				h = maxf(h, p.sea_level)
			var angle := m / r
			var rise := atan2((r + h) * cos(angle) - eye, (r + h) * sin(angle))
			var feature := (land != WorldPlan.Land.DUNES and land != WorldPlan.Land.PLAINS) \
				or f[WorldPlan.S_CANYON] < INF or h > here + 60.0
			if feature and rise >= over + clear:
				return true
			over = maxf(over, rise)
			m += HORIZON_STEP
	return false



## The give-way order near Wadoo (smaller WADIS spec §7): WorldPlan.gives holds a
## line "rule N: ..." for each rule that gave way. Dune sea (rule 5): dune ground
## from the kept disc's edge out on the way opposite the mountain runs 4,000 m, or
## 3,000 m with a rule 5 give.
func _dune_run(p: WorldPlan, recipe: WorldRecipe) -> float:
	var wadoo: Vector3 = recipe.pin_places[&"oasis"]
	var radius := p.shapes.radius_m
	var g: Dictionary = p.shapes.ranges[p.mountain_range]
	var top := _foot(g.spine, wadoo)
	var toward := (top - wadoo * wadoo.dot(top)).normalized()
	var disc := 2000.0
	var m := disc
	while m < 20000.0:
		var a := m / radius
		var d := (wadoo * cos(a) - toward * sin(a)).normalized()
		if p.map.at(WorldPlan.S_DUNES, d) < WorldPlan.DUNES_FROM or p.nearest_shore_m(d) <= 0.0:
			break
		m += 50.0
	return m - disc

func test_a_dune_sea_lies_away_from_wadoos_mountain():
	var recipe := _wadis()
	var p := recipe.plan()
	var run := _dune_run(p, recipe)
	gut.p("dune ground %.0f m from the disc's edge, away from the mountain; gives: %s" % [run, p.gives])
	assert_gte(run, 3000.0, "never under 3 km")
	if run < 4000.0:
		assert_true(Array(p.gives).any(func(g: String): return g.begins_with("rule 5")), "under 4 km, a rule 5 give")

func test_the_sea_is_10_to_20_km_off_or_25_with_a_give():
	var recipe := _wadis()
	var p := recipe.plan()
	var shore := p.nearest_shore_m(recipe.pin_places[&"oasis"])
	gut.p("the sea's nearest shore %.0f m; gives: %s" % [shore, p.gives])
	assert_lte(shore, 25000.0)
	if shore < 10000.0 or shore > 20000.0:
		assert_true(Array(p.gives).any(func(g: String): return g.begins_with("rule 6")), "off 10-20 km, a rule 6 give")

func test_wadis_gives_only_rules_4_to_7():
	var p := _wadis().plan()
	var early := 0
	for g: String in p.gives:
		if g.begins_with("rule 1") or g.begins_with("rule 2") or g.begins_with("rule 3"):
			early += 1
	assert_eq(early, 0, "no give on rules 1-3")
	for g: String in p.gives:
		assert_true(g.begins_with("rule 4") or g.begins_with("rule 5") or g.begins_with("rule 6") or g.begins_with("rule 7"),
			"WADIS gave way on rules 1-3: %s" % g)

func test_a_world_with_no_pins_gives_nothing():
	var r := _desert_with(func(d: PlanDials): return d.sea > 0.0)
	assert_eq(r.plan().gives.size(), 0)
