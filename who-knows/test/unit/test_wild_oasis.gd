extends GutTest

## Wild oases (docs/superpowers/specs/2026-11-19-wadis-land-design.md §9): made
## from the plan's oasis sites, the same every time, green from afar, nobody
## there and no beacon.

func _wadis() -> WorldRecipe:
	return SystemRecipe.from_seed(1337).body(&"p3").recipe

func _a_site() -> PlanSite:
	return _wadis().plan().sites.filter(func(s): return s.kind == PlanSite.Kind.OASIS)[0]

func test_wadis_has_six_wild_oases_the_same_every_time():
	var a := _wadis().plan().wild
	var b := WorldPlan.build(_wadis()).wild
	assert_eq(a.size(), 6)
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
		# The palms stand out of the water, on the green.
		for palm: Array in layout.palms:
			var m := Vector2(float(palm[0]), float(palm[1])).length()
			assert_between(m, pool.radius + 1.0, green.radius)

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
