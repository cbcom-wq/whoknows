extends GutTest

## Wild oases (docs/superpowers/specs/2026-11-19-wadis-land-design.md §9): made
## from the plan's oasis sites, the same every time, green from afar, nobody
## there and no beacon.

func _wadis() -> WorldRecipe:
	return SystemRecipe.from_seed(1337).body(&"p3").recipe

func _a_site() -> PlanSite:
	return _wadis().plan().sites.filter(func(s): return s.kind == PlanSite.Kind.OASIS)[0]

func test_wadis_has_ten_wild_oases_the_same_every_time():
	var a := _wadis().plan().wild
	var b := WorldPlan.build(_wadis()).wild
	assert_eq(a.size(), 10)
	for i in a.size():
		assert_eq(a[i].place.lat, b[i].place.lat)
		assert_eq(a[i].layout, b[i].layout)

func test_about_one_in_three_has_ruins():
	var site: PlanSite = _wadis().plan().sites.filter(func(s): return s.kind == PlanSite.Kind.OASIS)[0]
	var with_ruins := 0
	for k in 300:
		if WildOasis.make(site, 1337, k, _wadis().radius_m).layout.has("rubble"):
			with_ruins += 1
	assert_between(with_ruins / 300.0, 0.25, 0.42)

func test_an_oasis_shows_green_from_afar():
	var t := WorldTerrain.new(_wadis())
	for o in t.plan.wild:
		var d: Vector3 = o.place.local_dir(0.0, 30.0, t.radius)   # inside the green, off the pool
		assert_eq(t.ground_at(d, 0.0), &"grass")

func test_no_wild_oasis_needs_a_level_worked_out_per_thread():
	for s in _wadis().plan().stamps:
		assert_false(s.has_level() and is_nan(s.level))

func test_a_wild_oasis_is_a_place_with_no_beacon_on_its_site():
	var p := _wadis().plan()
	var sites := p.sites.filter(func(s): return s.kind == PlanSite.Kind.OASIS)
	var ids := {}
	for o: Dictionary in p.wild:
		var place: PlaceDesign = o.place
		ids[place.id] = true
		assert_true(String(place.id).begins_with("wild_"))
		assert_false(place.beacon)
		assert_eq(place.layout(), o.layout, "its layout is the generated one")
		var on_a_site := sites.any(func(s): return s.dir.angle_to(place.dir()) * _wadis().radius_m < 1.0)
		assert_true(on_a_site, "%s stands on an oasis site" % place.id)
	assert_eq(ids.size(), p.wild.size(), "each its own id")

func test_a_wild_oasis_has_its_pieces_in_the_briefs_sizes():
	var site := _a_site()
	for k in 30:
		var o := WildOasis.make(site, 1337, k, _wadis().radius_m)
		var stamps: Array[TerrainStamp] = o.stamps
		var layout: Dictionary = o.layout
		assert_eq(stamps.size(), 4)
		var floor_stamp := stamps[0]
		var green := stamps[1]
		var pool := stamps[3]
		assert_eq(floor_stamp.kind, TerrainStamp.Kind.FLATTEN)
		assert_almost_eq(floor_stamp.keep, 0.35, 1e-9)
		assert_eq(green.kind, TerrainStamp.Kind.FLATTEN)
		assert_between(green.radius, 35.0, 60.0)
		assert_eq(green.raise, 0.0)
		assert_eq(green.ground, &"grass")
		assert_eq(pool.kind, TerrainStamp.Kind.BASIN)
		assert_between(pool.radius * 2.0, 8.0, 25.0)
		assert_eq(pool.ground, &"damp")
		# Nested, as stamps must be: each wholly inside the one before's flat part.
		for i in range(1, stamps.size()):
			assert_lt(stamps[i].reach(), stamps[i - 1].radius)
		assert_true(layout.has("pool") and layout.has("palms") and layout.has("grass_ring"))
		assert_false(layout.has("pad") or layout.has("wall") or layout.has("shells"), "no town")
		# The palms stand out of the water, on the green: past the pool's own rim
		# toward each (Task 27a: the rim is not round).
		var place: PlaceDesign = o.place
		for palm: Array in layout.palms:
			var m := Vector2(float(palm[0]), float(palm[1])).length()
			var toward := place.local_dir(float(palm[0]), float(palm[1]), _wadis().radius_m)
			assert_between(m, pool.flat_radius(toward) + WildOasis.PALM_WET, green.radius)

func test_wild_oases_stand_dry_of_the_sea():
	var t := WorldTerrain.new(_wadis())
	assert_gt(t.sea_level, -INF, "WADIS has a sea")
	for o: Dictionary in t.plan.wild:
		var place: PlaceDesign = o.place
		for north in [0.0, 30.0, 80.0]:
			var d := place.local_dir(0.0, north, t.radius)
			assert_gt(t.height_at(d), t.sea_level + 1.0, "%s at %s m" % [place.id, north])

func test_a_wild_oasis_changes_the_ground_only_near_it():
	# Past every stamp's reach the ground is the base, to the bit.
	var t := WorldTerrain.new(_wadis())
	var rng := RandomNumberGenerator.new(); rng.seed = 25
	for n in 200:
		var d := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		assert_eq(t.height_at(d), t.base_height_at(d))
	for o: Dictionary in t.plan.wild:
		var place: PlaceDesign = o.place
		var d := place.local_dir(0.0, 400.0, t.radius)
		assert_eq(t.height_at(d), t.base_height_at(d), "400 m from %s" % place.id)
		assert_ne(t.height_at(place.dir()), t.base_height_at(place.dir()), "at %s's pool" % place.id)

func test_generated_places_are_copies_and_leave_the_plan_alone():
	var w := _wadis()
	var before: Array[StringName] = []
	for o: Dictionary in w.plan().wild:
		before.append(o["place"].id)
		assert_eq(o["place"].body_id, &"", "the plan's own place has no body")
	var a := w.generated_places(&"p3")
	var b := w.generated_places(&"p3")
	assert_eq(a.size(), b.size())
	assert_eq(a.size(), w.plan().wild.size() + w.plan().groves.size(), "the wild oases, then the groves")
	for i in a.size():
		assert_eq(a[i].id, b[i].id, "the same id every call")
		if i >= w.plan().wild.size():
			continue
		assert_eq(a[i].id, StringName("wild_p3_%d" % i))
		assert_eq(a[i].body_id, &"p3")
		assert_eq(a[i].generated_layout, w.plan().wild[i]["place"].generated_layout)
		assert_eq(w.plan().wild[i]["place"].id, before[i], "the plan's id is unchanged")
		assert_eq(w.plan().wild[i]["place"].body_id, &"", "and its body")

## The rim of `pool` (a wild oasis's basin) on `n` bearings round `place`, m.
func _rims(pool: TerrainStamp, place: PlaceDesign, n: int) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	for k in n:
		var a := TAU * k / n
		out.append(pool.flat_radius(place.local_dir(sin(a), cos(a), _wadis().radius_m)))
	return out

## Task 27a (the owner, Checkpoint 4: "Make wild pools natural shapes"): every
## wild pool's basin is stretched and wobbled, its rim's longest bearing at least
## 1.25 times its shortest; the shore holds the whole of it; the palms keep out
## of it on every bearing; and the same seed makes the same shape.
func test_every_wild_pool_is_a_natural_shape():
	var plan := _wadis().plan()
	assert_eq(plan.wild.size(), 10)
	for o: Dictionary in plan.wild:
		var place: PlaceDesign = o.place
		var stamps: Array = o.stamps
		var shore: TerrainStamp = stamps[2]
		var pool: TerrainStamp = stamps[3]
		assert_eq(pool.kind, TerrainStamp.Kind.BASIN)
		assert_false(pool.is_round(), "%s's pool is not round" % place.id)
		var rims := _rims(pool, place, 360)
		var least := INF
		var most := 0.0
		for rim in rims:
			least = minf(least, rim)
			most = maxf(most, rim)
		gut.p("%s: rim %.1f to %.1f m (x%.2f), stretch %.2f, wobble %.2f" % [place.id, least, most, most / least, pool.stretch, pool.wobble])
		assert_gte(most / least, 1.25, "%s: its longest bearing 1.25 times its shortest" % place.id)
		assert_lte(most, pool.reach(), "its reach takes in its rim")
		assert_almost_eq(shore.radius, pool.reach() + WildOasis.SHORE_PAST, 1e-9, "the shore is sized from the basin's reach")
		assert_gte(SystemDesign.stamp_margin(shore, pool, _wadis().radius_m), 0.0, "the shore holds the whole basin")
		for palm: Array in o.layout.palms:
			var m := Vector2(float(palm[0]), float(palm[1])).length()
			var toward := place.local_dir(float(palm[0]), float(palm[1]), _wadis().radius_m)
			assert_gte(m, pool.flat_radius(toward) + WildOasis.PALM_WET, "%s: a palm out of the water" % place.id)

func test_the_same_seed_makes_the_same_pool():
	var site := _a_site()
	for k in 10:
		var a := WildOasis.make(site, 1337, k, _wadis().radius_m)
		var b := WildOasis.make(site, 1337, k, _wadis().radius_m)
		var pa: TerrainStamp = a.stamps[3]
		var pb: TerrainStamp = b.stamps[3]
		assert_eq([pa.stretch, pa.wobble, pa.axis, pa.heading], [pb.stretch, pb.wobble, pb.axis, pb.heading])
		assert_eq(_rims(pa, a.place, 48), _rims(pb, b.place, 48))
		assert_eq(a.layout, b.layout)

## Over many oases, not WADIS's six alone: the rim is never round, and the
## pool's water stands nearer its shore than Wadoo's, following it.
func test_wild_pools_are_shaped_whatever_the_draw():
	var site := _a_site()
	var worst := INF
	for k in 200:
		var o := WildOasis.make(site, 1337, k, _wadis().radius_m)
		var pool: TerrainStamp = o.stamps[3]
		var rims := _rims(pool, o.place, 72)
		var least := INF
		var most := 0.0
		for rim in rims:
			least = minf(least, rim)
			most = maxf(most, rim)
		worst = minf(worst, most / least)
		var pool_layout: Dictionary = o.layout.pool
		assert_true(bool(pool_layout.get("natural", false)), "its water follows the shore")
		assert_almost_eq(float(pool_layout.level), WildOasis.WATER_LEVEL, 1e-9)
	gut.p("the roundest of 200 wild pools: x%.2f" % worst)
	assert_gte(worst, 1.25, "none of them near round")
	assert_almost_eq(WildOasis.WATER_LEVEL, -0.12, 1e-9, "the water stands near the shore")

## The near oasis (smaller WADIS spec §8, `pins.oasis`): a wild oasis's middle
## within 5,000 m of Wadoo, outside its kept disc and off its mountain's flank;
## else within 8,000 m, with a give (rule 4) recorded.
func test_a_wild_oasis_stands_near_wadoo_or_the_give_is_recorded():
	var recipe := _wadis()
	var p := recipe.plan()
	var wadoo: Vector3 = recipe.pin_places[&"oasis"]
	var near := INF
	var near_at := Vector3.ZERO
	for o: Dictionary in p.wild:
		var place: PlaceDesign = o.place
		var m := wadoo.angle_to(place.dir()) * recipe.radius_m
		if m < near:
			near = m
			near_at = place.dir()
	gut.p("nearest wild oasis %.0f m from Wadoo; gives: %s" % [near, p.gives])
	assert_lte(near, 8000.0, "a wild oasis within 8 km of Wadoo")
	if near > 5000.0:
		assert_true(Array(p.gives).any(func(g: String): return g.begins_with("rule 4")), "past 5 km, a rule 4 give")
	assert_gt(near, 2400.0, "outside the kept disc and its blend")
	var f := PackedFloat64Array()
	f.resize(WorldPlan.S_SIZE)
	p.sample(near_at, f)
	assert_eq(f[WorldPlan.S_MOUNTAIN], 0.0, "not on the mountain")
	assert_eq(f[WorldPlan.S_LIFT], 0.0, "not lifted by a range")
	assert_eq(f[WorldPlan.S_FOOTHILL], 0.0, "not on the foothills")
