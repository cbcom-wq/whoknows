extends GutTest

## A world's ground (the world scale spec §4): the same for the same recipe,
## within its relief, altitude agreeing with height, and every colour from its
## palette.

func _recipe(seed: int, archetype := -1) -> WorldRecipe:
	var k := seed
	while true:
		var r := WorldRecipe.from_seed(k)
		if archetype < 0 or r.archetype == archetype:
			return r
		k += 1
	return null

static func _dir(rng: RandomNumberGenerator) -> Vector3:
	while true:
		var v := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))
		if v.length() > 0.1 and v.length() <= 1.0:
			return v.normalized()
	return Vector3.UP

func test_the_same_recipe_gives_the_same_ground():
	var r := _recipe(1337)
	var a := WorldTerrain.new(r)
	var b := WorldTerrain.new(r)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 50:
		var d := _dir(rng)
		assert_eq(a.height_at(d), b.height_at(d))
		assert_eq(a.colour_at(d, 0.1, 50.0), b.colour_at(d, 0.1, 50.0))

func test_heights_stay_within_the_relief_and_vary():
	for seed in [11, 12, 13, 14]:
		var t := WorldTerrain.new(_recipe(seed))
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		var lo := INF
		var hi := -INF
		for i in 1500:
			var h := t.height_at(_dir(rng))
			lo = minf(lo, h)
			hi = maxf(hi, h)
		assert_gte(lo, -t.relief * 0.5 - 0.001)
		assert_lte(hi, t.relief * 0.5 + 0.001)
		assert_gt(hi - lo, t.relief * 0.25, "seed %d: a world, not a ball" % seed)

func test_altitude_agrees_with_height():
	var t := WorldTerrain.new(_recipe(21))
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	for i in 50:
		var d := _dir(rng)
		var p := d * (t.radius + t.height_at(d) + 25.0)
		assert_almost_eq(t.altitude_of(p), 25.0, 0.05)

func test_every_colour_comes_from_the_palette():
	var r := _recipe(31)
	var t := WorldTerrain.new(r)
	var palette: Dictionary = SpacePalette.WORLDS[r.palette]
	var allowed: Array[Color] = []
	for key in [&"ground_low", &"ground_high", &"rock", &"dust"]:
		for k in SpacePalette.SHADES.size():
			allowed.append(SpacePalette.shade(palette[key], k))
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	for i in 200:
		var c := t.colour_at(_dir(rng), rng.randf_range(0.0, 1.2), rng.randf_range(10.0, 50000.0))
		assert_true(allowed.has(c), "a colour from outside the palette: %s" % c)

func test_steep_ground_is_bare_rock():
	var t := WorldTerrain.new(_recipe(41))
	assert_eq(t.ground_at(Vector3.UP, deg_to_rad(50.0)), &"rock")

func test_a_crater_seen_from_afar_is_a_real_bowl():
	var t := WorldTerrain.new(_recipe(51, WorldRecipe.Archetype.CRATERED))
	assert_gt(t.craters.size(), 0)
	var c: Array = t.craters[0]
	var centre: Vector3 = c[0]
	var size: float = c[1]
	var side := centre.cross(Vector3.UP if absf(centre.y) < 0.9 else Vector3.RIGHT).normalized()
	var rim := centre.rotated(side, size * (WorldTerrain.CRATER_FLOOR + 1.0) * 0.5)
	assert_lt(t.height_at(centre), t.height_at(rim), "the floor is below the rim")
	assert_eq(t.ground_at(centre, 0.0), &"rock", "and painted as the far pattern paints it")

func test_shades_come_in_patches_a_few_triangles_across():
	# Style guide §3.5: broad patches, never triangle by triangle. Walk a great
	# circle one triangle at a time; most steps keep the shade they had.
	var patch_m := 60.0
	for seed in [61, 62, 63]:
		var t := WorldTerrain.new(_recipe(seed))
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		var d := _dir(rng)
		var axis := d.cross(_dir(rng)).normalized()
		var step := (patch_m / WorldTerrain.PATCH_QUADS) / t.radius
		var same := 0
		var prev := t.colour_at(d, 0.0, patch_m)
		for i in 400:
			d = d.rotated(axis, step)
			var c := t.colour_at(d, 0.0, patch_m)
			if c == prev:
				same += 1
			prev = c
		var fraction := float(same) / 400.0
		gut.p("seed %d: %.3f of steps keep their colour" % [seed, fraction])
		assert_gt(fraction, 0.6, "seed %d: shades by the triangle, not in patches" % seed)

# The desert (the desert world spec §7.2): long dunes running one way and
# turning across the world, flat mesas with rock risers, rock towers where the
# terraces break up. A planned desert keeps this ground in its kept discs (the
# wadis land spec §5.6), so it is tested as a desert drawn as it always was.

## Today's desert ground everywhere: a desert recipe with its plan off.
func _desert(seed := 1) -> WorldTerrain:
	var r := _recipe(seed, WorldRecipe.Archetype.DUNES)
	r.planned = false
	return WorldTerrain.new(r)

## An open point on a desert's dunes: sand, off the talus, below where the
## dunes start to fade toward a mesa, and clear of the wind axis's poles.
static func _open_dune(t: WorldTerrain, rng: RandomNumberGenerator) -> Vector3:
	while true:
		var d := _dir(rng)
		if t.ground_at(d, 0.0) == &"ground_low" and not t.in_talus(d) \
				and t.continent_at(d) < WorldTerrain.MESA_FROM - WorldTerrain.MESA_EDGE \
				and absf(d.dot(t.wind_axis)) < WorldTerrain.DUNE_POLE:
			return d
	return Vector3.UP

## `d` moved `metres` along the great circle toward the tangent `toward`.
static func _walk(t: WorldTerrain, d: Vector3, toward: Vector3, metres: float) -> Vector3:
	return d.rotated(d.cross(toward).normalized(), metres / t.radius)

## Heights every 2 m along `toward` from `d`, over `metres`.
static func _profile(t: WorldTerrain, d: Vector3, toward: Vector3, metres: float) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	for i in int(metres / 2.0) + 1:
		out.append(t.height_at(_walk(t, d, toward, i * 2.0)))
	return out

static func _spread(heights: PackedFloat64Array) -> float:
	var lo := INF
	var hi := -INF
	for h in heights:
		lo = minf(lo, h)
		hi = maxf(hi, h)
	return hi - lo

func test_a_desert_stays_within_its_relief_planned_or_not():
	# Today's within today's relief; a planned desert's within its plan's,
	# which holds its seabed and its peaks.
	for seed in [1, 200]:
		var planned := WorldTerrain.new(_recipe(seed, WorldRecipe.Archetype.DUNES))
		assert_not_null(planned.plan, "seed %d: a desert has a plan" % seed)
		for t: WorldTerrain in [_desert(seed), planned]:
			var rng := RandomNumberGenerator.new()
			rng.seed = seed
			var lo := INF
			var hi := -INF
			for i in 2000:
				var h := t.height_at(_dir(rng))
				lo = minf(lo, h)
				hi = maxf(hi, h)
			gut.p("seed %d, %s: %.1f to %.1f m, relief %.1f m" % [seed,
				"planned" if t.plan != null else "today's", lo, hi, t.relief])
			assert_gte(lo, -t.relief * 0.5, "seed %d" % seed)
			assert_lte(hi, t.relief * 0.5, "seed %d" % seed)
		assert_eq(_desert(seed).relief, planned.recipe.relief_m, "seed %d: today's relief" % seed)

func test_the_windward_side_is_gentler_than_the_lee():
	for seed in [1, 200, 400]:
		var t := _desert(seed)
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		var d := _open_dune(t, rng)
		var heights := _profile(t, d, t.wind_at(d), WorldTerrain.DUNE_WAVE * 3.0)
		var rise := 0.0
		var rises := 0
		var fall := 0.0
		var falls := 0
		var steepest := 0.0
		for i in range(1, heights.size()):
			var s := (heights[i] - heights[i - 1]) / 2.0
			if s > 0.0:
				rise += s
				rises += 1
			elif s < 0.0:
				fall -= s
				falls += 1
				steepest = maxf(steepest, -s)
		rise /= maxf(rises, 1)
		fall /= maxf(falls, 1)
		gut.p("seed %d: windward %.1f°, lee %.1f°, steepest %.1f°" % [seed,
			rad_to_deg(atan(rise)), rad_to_deg(atan(fall)), rad_to_deg(atan(steepest))])
		assert_lt(rise, fall * 0.5, "seed %d: a soft windward side, a steeper lee" % seed)
		assert_lt(atan(steepest), WorldTerrain.ROCK_SLOPE, "seed %d: the lee is sand, not rock" % seed)

func test_ridges_run_across_the_wind():
	for seed in [1, 200, 400]:
		var t := _desert(seed)
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		var d := _open_dune(t, rng)
		var w := t.wind_at(d)
		var along := _spread(_profile(t, d, w, 200.0))
		var across := _spread(_profile(t, d, d.cross(w), 200.0))
		gut.p("seed %d: %.1f m along the wind, %.1f m across" % [seed, along, across])
		assert_gt(along, across * 4.0, "seed %d: ridges across the wind" % seed)

func test_the_wind_turns_across_the_world():
	var t := _desert()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var points: Array[Vector3] = []
	while points.size() < 50:
		var d := _open_dune(t, rng)
		if points.all(func(p: Vector3) -> bool: return p.angle_to(d) * t.radius >= 2000.0):
			points.append(d)
	var lo := INF
	var hi := -INF
	for d in points:
		var w := t.wind_at(d)
		assert_almost_eq(w.length(), 1.0, 1e-4)
		assert_almost_eq(w.dot(d), 0.0, 1e-4, "tangent to the ground")
		# Against the plain lines of d . axis: the warp's turn alone.
		var plain := (t.wind_axis - d * d.dot(t.wind_axis)).normalized()
		var angle := atan2(plain.cross(w).dot(d), plain.dot(w))
		lo = minf(lo, angle)
		hi = maxf(hi, angle)
	gut.p("the wind's turn: %.1f° to %.1f°" % [rad_to_deg(lo), rad_to_deg(hi)])
	assert_gt(hi - lo, deg_to_rad(20.0), "the ridges turn across the world")

func test_crests_are_as_far_apart_near_the_poles_as_at_the_equator():
	# Twenty waves along the wind, centred on an open point: twenty crests,
	# give or take the warp's few, near the axis's equator and near where the
	# dunes start to fade toward a pole.
	var t := _desert()
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var length := WorldTerrain.DUNE_WAVE * 20.0
	for band in [Vector2(0.0, 0.3), Vector2(0.8, 0.86)]:
		var d := _open_dune(t, rng)
		while absf(d.dot(t.wind_axis)) < band.x or absf(d.dot(t.wind_axis)) > band.y:
			d = _open_dune(t, rng)
		var w := t.wind_at(d)
		var heights := _profile(t, _walk(t, d, w, -length * 0.5), w, length)
		var crests := 0
		for i in range(1, heights.size() - 1):
			if heights[i] > heights[i - 1] and heights[i] >= heights[i + 1]:
				crests += 1
		gut.p("|d . axis| %.2f: %d crests in %.1f km" % [absf(d.dot(t.wind_axis)), crests, length / 1000.0])
		assert_between(crests, 15, 25, "crests DUNE_WAVE apart at |d . axis| %.2f" % absf(d.dot(t.wind_axis)))

func test_the_phase_s_crest_is_the_height_s_crest():
	# _desert_height writes the dune's phase and stand out; _phase and
	# _dune_stand (the colours, wind_at) keep them as functions. They agree:
	# where _phase_of crosses _CREST along the wind, the height peaks, within
	# the crest's rounding, and the lee falls away past it.
	var ease_m := WorldTerrain.DUNE_CREST_EASE * WorldTerrain.DUNE_WAVE
	var crests := 0
	for seed in [1, 200, 400]:
		var t := _desert(seed)
		var rng := RandomNumberGenerator.new()
		rng.seed = seed + 11
		for n in 5:
			var d := _open_dune(t, rng)
			var w := t.wind_at(d)
			# The first crossing of _CREST within a wave downwind, in 0.5 m steps.
			var at := -1.0
			var before := fposmod(t._phase_of(d), 1.0)
			var m := 0.5
			while m <= WorldTerrain.DUNE_WAVE * 1.2:
				var now := fposmod(t._phase_of(_walk(t, d, w, m)), 1.0)
				if before < WorldTerrain._CREST and now >= WorldTerrain._CREST:
					at = m
					break
				before = now
				m += 0.5
			assert_gt(at, 0.0, "seed %d: a crest within a wave" % seed)
			if at < 0.0:
				continue
			# The highest ground within 3 crest roundings either side.
			var best := 0.0
			var top := -INF
			var off := -3.0 * ease_m
			while off <= 3.0 * ease_m:
				var h := t.height_at(_walk(t, d, w, at + off))
				if h > top:
					top = h
					best = off
				off += 0.25
			assert_lt(absf(best), ease_m, "seed %d: the height peaks %.1f m from the phase's crest" % [seed, best])
			assert_gt(top - t.height_at(_walk(t, d, w, at + 3.0 * ease_m)), 0.5, "seed %d: the lee falls past it" % seed)
			assert_gt(top - t.height_at(_walk(t, d, w, at - 3.0 * ease_m)), 0.1, "seed %d: the windward rises to it" % seed)
			crests += 1
	gut.p("%d crests where the phase says" % crests)

func test_only_a_desert_has_wind_and_talus():
	var t := WorldTerrain.new(_recipe(105, WorldRecipe.Archetype.MESA))
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	for i in 50:
		var d := _dir(rng)
		assert_eq(t.wind_at(d), Vector3.ZERO)
		assert_false(t.in_talus(d))

func test_mesas_are_flat_steps_with_rock_risers():
	var t := _desert()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var high := WorldTerrain.MESA_FROM + 0.05
	var centre := _dir(rng)
	while t.continent_at(centre) < high:
		centre = _dir(rng)
	var side := centre.cross(_dir(rng)).normalized()
	var samples: Array[Vector3] = []
	while samples.size() < 400:
		var d := _walk(t, centre, side.rotated(centre, rng.randf() * TAU), sqrt(rng.randf()) * 600.0)
		if t.continent_at(d) >= high:
			samples.append(d)
	# Group the heights to within 2 m: the TERRACES + 1 biggest groups hold
	# most of them.
	var heights: Array[float] = []
	for d in samples:
		heights.append(t.height_at(d))
	heights.sort()
	var groups: Array[int] = [0]
	var start := heights[0]
	for h in heights:
		if h - start > 2.0:
			groups.append(0)
			start = h
		groups[-1] += 1
	groups.sort()
	groups.reverse()
	var flat := 0
	for i in mini(WorldTerrain.TERRACES + 1, groups.size()):
		flat += groups[i]
	gut.p("%d groups; the biggest %s" % [groups.size(), groups.slice(0, WorldTerrain.TERRACES + 1)])
	assert_gte(flat, 320, "flat steps")
	var tops := 0
	for d in samples.slice(0, 60):
		# Level both ways for 2 m: a terrace's top, not its riser.
		var h := t.height_at(d)
		if absf(t.height_at(_walk(t, d, side, 2.0)) - h) < 0.01 \
				and absf(t.height_at(_walk(t, d, side.rotated(d, PI * 0.5), 2.0)) - h) < 0.01:
			assert_eq(t.ground_at(d, 0.0), &"ground_high", "a mesa's top")
			tops += 1
	assert_gt(tops, 30, "most of a mesa is its tops")
	# Walk out from the centre until a riser turns up, steeper than rock; at
	# its steepest it is rock by rule, whatever the slope it is asked with.
	var riser := false
	for k in 16:
		var toward := side.rotated(centre, k * TAU / 16.0)
		for i in 1000:
			var a := _walk(t, centre, toward, i * 2.0)
			if t.continent_at(a) < WorldTerrain.MESA_FROM:
				break
			var b := _walk(t, centre, toward, i * 2.0 + 2.0)
			if atan(absf(t.height_at(b) - t.height_at(a)) / 2.0) > WorldTerrain.ROCK_SLOPE:
				var steepest := a
				var rise := 0.0
				for j in 8:
					var p := _walk(t, a, toward, j * 0.25)
					var q := _walk(t, a, toward, j * 0.25 + 0.25)
					var s := absf(t.height_at(q) - t.height_at(p))
					if s > rise:
						rise = s
						steepest = (p + q).normalized()
				assert_eq(t.ground_at(steepest, 0.0), &"rock", "a riser is rock")
				riser = true
				break
		if riser:
			break
	assert_true(riser, "risers between the steps")

func test_towers_stand_in_the_band_and_nowhere_else():
	var t := _desert()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var floor := WorldTerrain.MESA_FROM - WorldTerrain.TOWER_BAND
	var inside := 0
	var outside := 0
	var lines := 0
	while lines < 12:
		# A line 6 km long through a point in the band.
		var mid := _dir(rng)
		var z := t.continent_at(mid)
		if z < floor or z >= WorldTerrain.MESA_FROM:
			continue
		lines += 1
		var toward := mid.cross(_dir(rng)).normalized()
		var start := _walk(t, mid, toward, -3000.0)
		var a := start
		var ha := t.height_at(a)
		for i in 3000:
			var b := _walk(t, start, toward, i * 2.0 + 2.0)
			var hb := t.height_at(b)
			if absf(hb - ha) > 10.0:
				var za := t.continent_at(a)
				var zb := t.continent_at(b)
				if minf(za, zb) >= floor and maxf(za, zb) < WorldTerrain.MESA_FROM:
					inside += 1
				elif maxf(za, zb) < floor:
					outside += 1
			a = b
			ha = hb
	gut.p("cliffs: %d in the band, %d below it" % [inside, outside])
	assert_gt(inside, 0, "towers in the band")
	assert_eq(outside, 0, "and none on the open dunes")

func test_no_tower_is_cut():
	# From the centre of each tower top, half of them found near cube faces'
	# edges, the ground falls away on every side down a flank (TOWER_FOOT),
	# never by a cliff where a neighbouring cell or a face's edge slices it.
	# Each profile runs past the widest flank, so it covers the whole tower.
	var t := _desert()
	var rng := RandomNumberGenerator.new()
	rng.seed = 6
	var floor := WorldTerrain.MESA_FROM - WorldTerrain.TOWER_BAND
	var widest := WorldTerrain.TOWER_RADIUS.y * WorldTerrain.TOWER_FOOT
	var near_edge := WorldTerrain.TOWER_WAVE * 0.25
	var centres: Array[Vector3] = []
	var on_edges := 0
	var tries := 0
	while centres.size() < 30 and tries < 6000:
		tries += 1
		var edge := tries % 2 == 0
		var p := _dir(rng)
		if edge:
			p = _by_face_edge(t, p, rng.randf_range(10.0, near_edge))
		var z := t.continent_at(p)
		if z < floor or z >= WorldTerrain.MESA_FROM:
			continue
		var centre := _tower_centre_near(t, p)
		if centre == Vector3.ZERO \
				or centres.any(func(c: Vector3) -> bool: return c.angle_to(centre) * t.radius < widest):
			continue
		centres.append(centre)
		on_edges += 1 if edge else 0
	gut.p("%d towers, %d found from within %.0f m of a face's edge" % [centres.size(), on_edges, near_edge])
	assert_gte(centres.size(), 20, "towers to look round")
	assert_gte(on_edges, 5, "towers by the faces' edges among them")
	var cut := 0
	var fell := 0
	for centre in centres:
		var side := centre.cross(Vector3.UP if absf(centre.y) < 0.9 else Vector3.RIGHT).normalized()
		for k in 16:
			var heights := _profile_fine(t, centre, side.rotated(centre, k * TAU / 16.0), widest + 20.0)
			var fall := heights[0]
			var drop := 0.0
			for i in range(1, heights.size()):
				fall = minf(fall, heights[i])
				drop = maxf(drop, heights[i - 1] - heights[i])
			fall = heights[0] - fall
			if fall > 5.0:
				fell += 1
				if drop > fall * 0.35:
					cut += 1
	gut.p("%d of %d profiles fall over 5 m from the top; %d by a cliff" % [fell, centres.size() * 16, cut])
	assert_gte(fell, centres.size() * 16 * 3 / 4, "the profiles reach down the towers' flanks")
	assert_eq(cut, 0, "every tower's flank all the way round")

## Heights every 0.25 m along `toward` from `d`, over `metres`.
static func _profile_fine(t: WorldTerrain, d: Vector3, toward: Vector3, metres: float) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	for i in int(metres / 0.25) + 1:
		out.append(t.height_at(_walk(t, d, toward, i * 0.25)))
	return out

## A point `metres` in from the cube face edge nearest `d`, on `d`'s face.
static func _by_face_edge(t: WorldTerrain, d: Vector3, metres: float) -> Vector3:
	var a := d.abs()
	var big := a.max_axis_index()
	var second := (big + 1) % 3 if a[(big + 1) % 3] >= a[(big + 2) % 3] else (big + 2) % 3
	var on := d
	on[second] = signf(d[second]) * a[big]
	on = on.normalized()
	var axis := Vector3.ZERO
	axis[big] = signf(d[big])
	return _walk(t, on, (axis - on * on.dot(axis)).normalized(), metres)

## The centre of a tower near `p`, or ZERO: a point of rock below the mesa
## line (only a tower is that) on a grid as wide as the widest flank and as
## fine as half the narrowest top, then the middle of where its rock ends on
## 16 bearings, found again from there until it settles.
static func _tower_centre_near(t: WorldTerrain, p: Vector3) -> Vector3:
	var e1 := p.cross(Vector3.UP if absf(p.y) < 0.9 else Vector3.RIGHT).normalized()
	var e2 := p.cross(e1)
	var reach := WorldTerrain.TOWER_RADIUS.y * WorldTerrain.TOWER_FOOT
	var step := WorldTerrain.TOWER_RADIUS.x * 0.5
	var n := ceili(reach / step)
	for j in range(-n, n + 1):
		for i in range(-n, n + 1):
			var d := (p * t.radius + e1 * (i * step) + e2 * (j * step)).normalized()
			if t.ground_at(d, 0.0) != &"rock" or t.continent_at(d) >= WorldTerrain.MESA_FROM:
				continue
			for settle in 3:
				var feet := Vector3.ZERO
				for k in 16:
					var way := e1.rotated(d, k * TAU / 16.0)
					var m := 0.0
					while m < reach * 2.0 + 10.0 and t.ground_at(_walk(t, d, way, m), 0.0) == &"rock":
						m += 1.0
					feet += _walk(t, d, way, m)
				d = feet.normalized()
			return d
	return Vector3.ZERO

func test_dunes_change_little_between_details():
	var t := _desert()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var n := CubeSphere.QUADS
	var key := CubeSphere.key_for(_open_dune(t, rng), CubeSphere.depth_for(t.radius) - 3)
	var coarse := TerrainChunkData.build(t, key)
	var centre := Vector3(coarse.centre)
	var rect := CubeSphere.node_rect(key)
	# The finest grid is 8 x 8 times finer.
	var fine_step := rect.z / n / 8.0
	var close := 0
	var worst := 0.0
	for k in 200:
		var u := rng.randf() * n
		var v := rng.randf() * n
		var i := mini(floori(u), n - 1)
		var j := mini(floori(v), n - 1)
		var near := _on_quad(t, PackedVector3Array([
			coarse.grid[j * (n + 1) + i] + centre, coarse.grid[j * (n + 1) + i + 1] + centre,
			coarse.grid[(j + 1) * (n + 1) + i] + centre, coarse.grid[(j + 1) * (n + 1) + i + 1] + centre]),
			u - i, v - j)
		var fu := u * 8.0
		var fv := v * 8.0
		var i0 := floorf(fu)
		var j0 := floorf(fv)
		var corners := PackedVector3Array()
		for c in 4:
			var d := CubeSphere.direction(key.x, rect.x + (i0 + (c & 1)) * fine_step, rect.y + (j0 + (c >> 1)) * fine_step)
			corners.append(d * (t.radius + t.height_at(d)))
		var off := absf(near - _on_quad(t, corners, fu - i0, fv - j0))
		worst = maxf(worst, off)
		if off < 2.0:
			close += 1
	gut.p("%d of 200 within 2 m; the worst %.1f m" % [close, worst])
	assert_gte(close, 180, "the coarse ground is the fine ground, smoothed")

## The ground's height over radius at (fu, fv) within a quad of corners 00,
## 10, 01, 11, on its two triangles split along 00-11 as TerrainChunkData
## draws them.
static func _on_quad(t: WorldTerrain, corners: PackedVector3Array, fu: float, fv: float) -> float:
	var p: Vector3
	if fu >= fv:
		p = corners[0] + (corners[1] - corners[0]) * fu + (corners[3] - corners[1]) * fv
	else:
		p = corners[0] + (corners[2] - corners[0]) * fv + (corners[3] - corners[2]) * fu
	return p.length() - t.radius

func test_a_desert_looks_sandy_from_afar():
	for seed in [1, 200]:
		# A body of its own, not one from a SystemRecipe: reaching a recipe's
		# bodies from this script has Godot report leaked resources at exit.
		var body := SystemBody.new()
		body.recipe = _recipe(seed, WorldRecipe.Archetype.DUNES)
		var palette: Dictionary = SpacePalette.WORLDS[body.recipe.palette]
		var sandy: Array[Color] = []
		for key in [&"ground_low", &"dust"]:
			for k in SpacePalette.SHADES.size():
				sandy.append(SpacePalette.shade(palette[key], k))
		var colours: PackedColorArray = BodyLook.mesh(body, BodyLook.FAR_DETAIL).surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		var count := 0
		for i in range(0, colours.size(), 3):
			var c := colours[i]
			for a in sandy:
				# Vertex colours are kept to 8 bits a channel.
				if absf(a.r - c.r) < 0.004 and absf(a.g - c.g) < 0.004 and absf(a.b - c.b) < 0.004:
					count += 1
					break
		var share := float(count) / (colours.size() / 3.0)
		gut.p("seed %d: %.2f of the far faces are sand or dust" % [seed, share])
		assert_gte(share, 0.6, "seed %d: a desert from orbit" % seed)

## Pinned from main (3af7971) before the desert came, by a throwaway script
## drawing exactly as below: per seed, its archetype, then the sha256 of the
## 200 heights (64-bit floats) and of the 200 colours (PackedColorArray bytes).
const MAIN_GROUND := [
	[104, WorldRecipe.Archetype.CRATERED,
		"06e87bf9fb2d7c4e5a2f777863c4f27c84483373d435d8f7cc5c12fa39f1c7d2",
		"cecb405ce942887be2954593350b3903709da43ebfe20cf8d9d39b2867a8d8cd"],
	[103, WorldRecipe.Archetype.ROLLING,
		"9201007070ad2ded53c04525259896e38987dc15cfbedc324079f885f418a6ba",
		"a93f9d4a8af2b68ef5b386a1b0b39bf380d39c2716db42858f573ca0342afc56"],
	[100, WorldRecipe.Archetype.RIDGED,
		"eae2beb51f55f18ca9ba527db0199c7b15b7c8d9b951bc5ae13bc46160e84218",
		"d30ea784ed458d5b6714d7fa1d8d852194ecb76e08aab3c0fc1fc1eea2c207c1"],
	[105, WorldRecipe.Archetype.MESA,
		"ea63335fe281a44b145de267df0e911538b91eb2cdb9ad7663113f74a6809fa3",
		"92147fc6777334bcfe948989bd7e2cefb985414074fd508bacdcdbd18bd3e0cd"],
]

func test_other_worlds_are_untouched():
	for row: Array in MAIN_GROUND:
		var seed: int = row[0]
		var r := WorldRecipe.from_seed(seed)
		assert_eq(r.archetype, row[1], "seed %d keeps its archetype" % seed)
		var t := WorldTerrain.new(r)
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		var heights := PackedFloat64Array()
		var colours := PackedColorArray()
		for i in 200:
			var d := _dir(rng)
			heights.append(t.height_at(d))
			colours.append(t.colour_at(d, rng.randf_range(0.0, 1.2), rng.randf_range(10.0, 50000.0)))
		assert_eq(heights.to_byte_array().hex_encode().sha256_text(), row[2], "seed %d: main's heights" % seed)
		assert_eq(colours.to_byte_array().hex_encode().sha256_text(), row[3], "seed %d: main's colours" % seed)

# Detail by level (the wadis land spec §8.2): a coarse chunk asks for the ground
# at the detail its quads can show (height_at's and colour_at's quad_m); at
# quad_m 0, the default, it is today's to the bit (test_terrain_golden.gd).

## WADIS (1337's p3), its plan built once for all of these.
var _wadis_recipe: WorldRecipe

func _wadis() -> WorldTerrain:
	if _wadis_recipe == null:
		_wadis_recipe = SystemRecipe.from_seed(1337).body(&"p3").recipe
	return WorldTerrain.new(_wadis_recipe)

## One octave of `noise`'s fBm or ridged sum, the `i`th, as the whole noise sums
## it: a noise of its own on the octave's seed and frequency, weighted by the
## whole noise's fractal bounding (FastNoiseLite, gain 0.5).
static func _octave(noise: FastNoiseLite, i: int, p: Vector3) -> float:
	var one := FastNoiseLite.new()
	one.seed = noise.seed + i
	one.noise_type = noise.noise_type
	one.frequency = noise.frequency * pow(2.0, i)
	one.fractal_type = FastNoiseLite.FRACTAL_NONE
	var n := one.get_noise_3dv(p)
	if noise.fractal_type == FastNoiseLite.FRACTAL_RIDGED:
		n = 1.0 - 2.0 * absf(n)
	return n * pow(0.5, i) / (2.0 - pow(0.5, noise.fractal_octaves - 1))

func test_a_noise_with_fewer_octaves_is_the_whole_noise_s_first_octaves():
	# Scaled by the two noises' fractal bounding, the first octaves are the whole
	# noise's exactly, so the octaves left out are the only change; a ridged
	# noise's left out stand at their mean (RIDGED_MEAN).
	var rolling := WorldTerrain.new(_recipe(1, WorldRecipe.Archetype.ROLLING))
	var ridged := WorldTerrain.new(_recipe(1, WorldRecipe.Archetype.RIDGED))
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for t: WorldTerrain in [rolling, ridged]:
		var noise := t._hills
		var all := noise.fractal_octaves
		var is_ridged := noise.fractal_type == FastNoiseLite.FRACTAL_RIDGED
		for k in 40:
			var p := _dir(rng) * (t.radius / WorldTerrain.HILL_WAVE)
			for keep in range(0, all + 1):
				var rest := 0.0
				var mean := 0.0
				for i in range(keep, all):
					rest += _octave(noise, i, p)
					mean += WorldTerrain.RIDGED_MEAN * pow(0.5, i) / (2.0 - pow(0.5, all - 1))
				var first := t._first_octaves(noise, t._hills_fewer, keep, p)
				if is_ridged:
					first -= mean
				assert_almost_eq(first + rest, noise.get_noise_3dv(p), 2e-6,
					"%s, %d of %d octaves" % ["ridged" if is_ridged else "fBm", keep, all])

func test_octaves_are_left_out_only_where_a_quad_cannot_show_them():
	# The hills' finest octave is HILL_WAVE / 64 across: every chunk whose quads
	# are 1 / OCTAVE_KEEP of that or finer keeps all of them.
	var finest := WorldTerrain.HILL_WAVE / 64.0
	assert_eq(WorldTerrain._octaves_kept(WorldTerrain.HILL_WAVE, 7, finest / WorldTerrain.OCTAVE_KEEP, false), 7)
	assert_eq(WorldTerrain._octaves_kept(WorldTerrain.HILL_WAVE, 7, finest / WorldTerrain.OCTAVE_KEEP + 0.01, false), 6)
	assert_eq(WorldTerrain._octaves_kept(WorldTerrain.HILL_WAVE, 7, WorldTerrain.HILL_WAVE * 1.01 / WorldTerrain.OCTAVE_KEEP, false), 0)
	# A ridged octave goes sooner, at RIDGED_KEEP.
	assert_gt(WorldTerrain.RIDGED_KEEP, WorldTerrain.OCTAVE_KEEP)
	assert_eq(WorldTerrain._octaves_kept(WorldTerrain.HILL_WAVE, 7, finest / WorldTerrain.RIDGED_KEEP, true), 7)
	assert_eq(WorldTerrain._octaves_kept(WorldTerrain.HILL_WAVE, 7, finest / WorldTerrain.RIDGED_KEEP + 0.01, true), 6)

## Every metre out from a canyon's floor's edge along its walls, to `metres`,
## at path point `i` of WADIS's canyon `n`: [the direction there, metres past
## the floor's edge] each.
static func _across_walls(t: WorldTerrain, n: int, i: int, metres: float) -> Array:
	var c: Dictionary = t.plan.shapes.canyons[n]
	var path: PackedVector3Array = c.path
	var side := path[i].cross(path[i + 1] - path[i]).normalized()
	var axis := path[i].cross(side).normalized()
	var out := []
	for m in int(metres) + 1:
		var d := path[i].rotated(axis, (float(c.half_floor[i]) + m) / t.radius)
		out.append([d, float(m)])
	return out

## The first [canyon, path point] of WADIS's canyons, canyon by canyon, whose
## wall (out to half its run, past the floor's edge) shows both a rock riser and
## a ground_high ledge at full detail, off any kept disc; [] if none does. The
## ledges' look is read there, wherever on the world that is.
static func _ledged_wall(t: WorldTerrain) -> Array:
	for n in t.plan.shapes.canyons.size():
		var c: Dictionary = t.plan.shapes.canyons[n]
		var path: PackedVector3Array = c.path
		for i in range(1, path.size() - 1):
			if t.plan.keep_weight(path[i]) > 0.0:
				continue
			var kinds := {}
			for at: Array in _across_walls(t, n, i, float(c.rim[i]) * WorldPlan.CANYON_WALL_RUN * 0.5):
				if float(at[1]) > 0.0:
					kinds[t.ground_at(at[0], 0.0)] = true
			if kinds.has(&"rock") and kinds.has(&"ground_high"):
				return [n, i]
	return []

func test_a_coarse_chunk_draws_a_canyon_s_stepped_walls_as_their_ramp():
	# At full detail the walls climb in steps, risers twice as steep as the
	# straight wall; averaged over a step's run (a coarse chunk's quad) they are
	# the straight wall, never steeper than it by much (the wadis land spec §8.2;
	# Checkpoint 1's sawtooth risers from 300 m).
	var t := _wadis()
	var q := WorldPlan.CANYON_WALL_STEP * WorldPlan.CANYON_WALL_RUN
	# The point of any canyon with the tallest rim whose walk out (two steps,
	# under the rim, CANYON_DEPTH.x or more, where the walls are the ground) runs
	# straight across its wall: off a bend, where it would run along the floor
	# (as at canyon 0's tallest rim on WADIS's land of 2026-12-01), and off any
	# kept disc, where the kept ground, not the canyon's walls, is drawn.
	var n := -1
	var i := -1
	for at in t.plan.shapes.canyons.size():
		var path: PackedVector3Array = t.plan.shapes.canyons[at].path
		var rims: PackedFloat32Array = t.plan.shapes.canyons[at].rim
		for k in range(4, path.size() - 4):
			if (n >= 0 and rims[k] <= float(t.plan.shapes.canyons[n].rim[i])) or t.plan.keep_weight(path[k]) > 0.0:
				continue
			var out := _across_walls(t, at, k, minf(2.0 * q, rims[k] * WorldPlan.CANYON_WALL_RUN * 0.8))
			var straight := true
			for e: Array in out:
				var d: Vector3 = e[0]
				var parts := t.plan.shapes.canyon_parts_at(d, t.plan.map.cell_number(d))
				straight = straight and absf(parts.x - parts.y - float(e[1])) < 5.0
			if straight:
				n = at
				i = k
	assert_gt(n, -1, "a canyon point whose walk runs across its wall")
	if n < 0:
		return
	var c: Dictionary = t.plan.shapes.canyons[n]
	var walk := _across_walls(t, n, i, minf(2.0 * q, float(c.rim[i]) * WorldPlan.CANYON_WALL_RUN * 0.8))
	var steepest := 0.0
	var steepest_q := 0.0
	for k in range(1, walk.size()):
		var a: Vector3 = walk[k - 1][0]
		var b: Vector3 = walk[k][0]
		steepest = maxf(steepest, t.height_at(b) - t.height_at(a))
		steepest_q = maxf(steepest_q, t.height_at(b, q) - t.height_at(a, q))
	gut.p("canyon %d at point %d (rim %.0f m): steepest metre %.2f m at full detail, %.2f m on quads of %.0f m" % [
		n, i, float(c.rim[i]), steepest, steepest_q, q])
	var wall := 1.0 / WorldPlan.CANYON_WALL_RUN
	assert_gt(steepest, wall * 1.8, "steps at full detail")
	assert_lt(steepest_q, wall * 1.15, "their ramp on a coarse chunk")

## A sea cliff's face this tall or more, for the test below.
const FACE_TALL := 30.0

## A world whose plateau country meets the sea in cliffs (the recipe of seed 139, as
## test_world_plan.gd's cliff tests have it): WADIS's plateaus meet no sea since
## its design's dials (2026-12-01).
const PLATEAU_CLIFF_SEED := 139

## A point on one of `t`'s plateau sea cliffs whose face is FACE_TALL or more,
## and the way inland from it: [direction, inland tangent], or [] if none is
## found.
func _sea_cliff(t: WorldTerrain) -> Array:
	var p := t.plan
	var f := PackedFloat64Array()
	f.resize(WorldPlan.S_SIZE)
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	for index in CubeSphere.FACES * PlanMap.CELLS * PlanMap.CELLS:
		var key := PlanShapes.cell_key(index)
		var rr := CubeSphere.node_rect(key)
		var mid := CubeSphere.direction(key.x, rr.x + 0.5 * rr.z, rr.y + 0.5 * rr.z)
		p.sample(mid, f)
		if absf(f[WorldPlan.S_SHORE]) > 1500.0 or f[WorldPlan.S_PLATEAU] < 1.0 or f[WorldPlan.S_CANYON] < INF:
			continue
		for k in 20:
			var d := CubeSphere.direction(key.x, rr.x + rng.randf() * rr.z, rr.y + rng.randf() * rr.z)
			p.sample(d, f)
			var shore := f[WorldPlan.S_SHORE]
			if shore < 30.0 or shore > 300.0 or f[WorldPlan.S_KEEP] > 0.0 or f[WorldPlan.S_CANYON] < INF \
					or t._cliff_share(d, f) < 1.0:
				continue
			# Inland: up the shore's field, a metre either way.
			var e1 := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
			var e2 := d.cross(e1)
			var h := 1.0 / t.radius
			var g := e1 * (p.map.at(WorldPlan.S_SHORE, (d + e1 * h).normalized()) - p.map.at(WorldPlan.S_SHORE, (d - e1 * h).normalized())) \
				+ e2 * (p.map.at(WorldPlan.S_SHORE, (d + e2 * h).normalized()) - p.map.at(WorldPlan.S_SHORE, (d - e2 * h).normalized()))
			var inland := g.normalized()
			# Onto the line, then the face must be tall.
			var on := _walk(t, d, inland, (t._cliff_line(d) - shore) / maxf(g.length() * 0.5, 0.2))
			var top := t.height_at(_walk(t, on, inland, 20.0))
			var foot := t.height_at(_walk(t, on, inland, -20.0))
			if top - foot >= FACE_TALL:
				return [on, inland]
	return []

func test_a_coarse_chunk_draws_a_sheer_face_as_a_slope_a_quad_wide():
	# A sea cliff's face is CLIFF_RUN metres of S_SHORE at full detail: sheer.
	# On a chunk whose quads are q across it slopes over about q, never much
	# steeper than its height over a quad, so it is never slats point-sampled
	# from a 4 m face (Checkpoint 1's cliff coast from 1.2 km).
	var t := WorldTerrain.new(WorldRecipe.from_seed(PLATEAU_CLIFF_SEED))
	var at := _sea_cliff(t)
	assert_false(at.is_empty(), "a plateau sea cliff on seed %d" % PLATEAU_CLIFF_SEED)
	if at.is_empty():
		return
	var d: Vector3 = at[0]
	var inland: Vector3 = at[1]
	for q: float in [20.0, 40.0, 80.0]:
		var steepest := 0.0
		var steepest_q := 0.0
		var lo := INF
		var hi := -INF
		var m := -2.0 * q
		while m < 2.0 * q:
			var a := _walk(t, d, inland, m)
			var b := _walk(t, d, inland, m + 0.5)
			steepest = maxf(steepest, (t.height_at(b) - t.height_at(a)) / 0.5)
			steepest_q = maxf(steepest_q, (t.height_at(b, q) - t.height_at(a, q)) / 0.5)
			lo = minf(lo, t.height_at(a))
			hi = maxf(hi, t.height_at(a))
			m += 0.5
		var face := hi - lo
		gut.p("a %.0f m cliff: steepest %.1f at full detail, %.2f on quads of %.0f m (its height over a quad %.2f)" % [
			face, steepest, steepest_q, q, face / q])
		assert_gt(steepest, 4.0, "sheer at full detail")
		assert_lt(steepest_q, face / q * 1.6, "a slope about a quad wide on quads of %.0f m" % q)

## A spur's cross-section (PlanShapes.spur_rise: a ridge `over` metres over its
## flank at its line, falling `fall` a metre either side of it) on a coarse
## chunk is its mean over the quad across it, in closed form
## (PlanShapes.ridge_mean), here against a mean of 4000 points; with no width
## it is the ridge itself.
func test_a_coarse_chunk_draws_a_spur_as_its_mean_across_a_quad():
	for c: Array in [[0.0, 200.0, 0.6, 90.0], [150.0, 200.0, 0.6, 180.0], [300.0, 200.0, 0.6, 400.0],
			[40.0, 80.0, 1.2, 720.0], [500.0, 100.0, 0.5, 90.0], [190.0, 100.0, 0.5, 40.0]]:
		var x: float = c[0]
		var over: float = c[1]
		var fall: float = c[2]
		var w: float = c[3]
		var n := 4000
		var sum := 0.0
		for k in n:
			var y := x - w * 0.5 + (k + 0.5) * w / n
			sum += maxf(0.0, over - fall * absf(y))
		assert_almost_eq(PlanShapes.ridge_mean(x, over, fall, w), sum / n, 0.002 * over, "%s" % [c])
	assert_almost_eq(PlanShapes.ridge_mean(30.0, 200.0, 0.5, 0.0), 185.0, 1e-9, "no width: the ridge")
	assert_eq(PlanShapes.ridge_mean(500.0, 200.0, 0.5, 0.0), 0.0, "no width: none past its foot")

func test_coarse_colours_leave_out_bands_narrower_than_their_quads_can_show():
	# A dune's lee face (DUNE_LEE of DUNE_WAVE) is dust at full detail; on quads
	# over half its width it is left to the sand round it, ground_low.
	var t := _wadis()
	var rng := RandomNumberGenerator.new()
	rng.seed = 17
	var lee := WorldTerrain.DUNE_LEE * WorldTerrain.DUNE_WAVE
	var dust_full := 0
	var dust_fine := 0
	var dust_coarse := 0
	var on_dunes := 0
	while on_dunes < 600:
		var d := _dir(rng)
		if t.plan.land_at(d) != WorldPlan.Land.DUNES:
			continue
		on_dunes += 1
		dust_full += 1 if t.ground_at(d, 0.0) == &"dust" else 0
		dust_fine += 1 if t.ground_at(d, 0.0, lee / WorldTerrain.BAND_QUADS * 0.9) == &"dust" else 0
		dust_coarse += 1 if t.ground_at(d, 0.0, lee / WorldTerrain.BAND_QUADS * 1.1) == &"dust" else 0
	gut.p("of %d points on the dune seas, dust: %d at full detail, %d and %d on quads just under and over half a lee face" % [
		on_dunes, dust_full, dust_fine, dust_coarse])
	assert_gt(dust_full, 30, "lee faces at full detail")
	assert_gt(float(dust_fine), dust_full * 0.8, "and on quads that can show them")
	assert_eq(dust_coarse, 0, "none on quads that cannot")
	# A canyon's walls: risers rock and ledges ground_high, each half a step's
	# run; on quads over half that, all rock. Read where a wall has a ledge.
	var at_wall := _ledged_wall(t)
	assert_eq(at_wall.size(), 2, "some canyon wall has a ground_high ledge at full detail")
	if at_wall.size() != 2:
		return
	var n: int = at_wall[0]
	var i: int = at_wall[1]
	var c: Dictionary = t.plan.shapes.canyons[n]
	var band := WorldPlan.CANYON_WALL_STEP * WorldPlan.CANYON_WALL_RUN * WorldPlan.CANYON_WALL_LEDGE
	var kinds := {}
	var kinds_q := {}
	for at: Array in _across_walls(t, n, i, float(c.rim[i]) * WorldPlan.CANYON_WALL_RUN * 0.5):
		var d: Vector3 = at[0]
		kinds[t.ground_at(d, 0.0)] = true
		kinds_q[t.ground_at(d, 0.0, band / WorldTerrain.BAND_QUADS * 1.1)] = true
	gut.p("canyon walls: %s at full detail, %s on coarse quads" % [kinds.keys(), kinds_q.keys()])
	assert_true(kinds.has(&"rock") and kinds.has(&"ground_high"), "risers and ledges at full detail")
	assert_false(kinds_q.has(&"ground_high"), "no ledges on quads that cannot show them")

## _peak and _foothill ask the whole noise straight away where a quad keeps
## all its octaves (Task 14, for speed): the same to the bit as the octaves a
## quad can show, at every quad's size round the cut and far from it.
func test_the_peaks_and_foothills_by_level_are_their_kept_octaves_to_the_bit():
	var t := _wadis()
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	for k in 200:
		var d := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		for q in [0.0, 2.6, 10.5, 21.1, 39.7, 39.78, 39.8, 40.0, 42.2, 84.4, 168.8, 499.0, 500.0, 501.0, 2000.0]:
			var n := t._first_octaves(t._peaks, t._peaks_fewer,
				WorldTerrain._octaves_kept(WorldTerrain.MOUNTAIN_WAVE, WorldTerrain.MOUNTAIN_OCTAVES, q, true),
				d * (t.radius / WorldTerrain.MOUNTAIN_WAVE))
			var ridge := clampf((n + 1.0) * 0.5, 0.0, 1.0)
			assert_eq(t._peak(d, q), ridge * ridge * ridge, "peak at q %s" % q)
			var f := t._first_octaves(t._foothills, t._foothills_fewer,
				WorldTerrain._octaves_kept(WorldTerrain.FOOTHILL_WAVE, WorldTerrain.FOOTHILL_OCTAVES, q, false),
				d * (t.radius / WorldTerrain.FOOTHILL_WAVE))
			assert_eq(t._foothill(d, q), clampf(0.5 + WorldTerrain.FOOTHILL_SWING * f, 0.0, 1.0), "foothill at q %s" % q)

func test_a_coarse_height_keeps_within_the_ground_s_range():
	# What a coarse chunk draws is an average of the ground: never under its
	# lowest or over its highest.
	var t := _wadis()
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for k in 400:
		var d := _dir(rng)
		for q: float in [5.0, 40.0, 300.0, 3000.0]:
			var h := t.height_at(d, q)
			assert_true(h >= t.lowest - 0.01 and h <= t.highest + 0.01, "%.1f m at a quad of %.0f m" % [h, q])

## Green canyon floors (wadis land spec §9.1), pinned on WADIS's land as it
## stands since its six ranges came to stand in groups (2026-12-01; re-pinned
## twice that day, for the 27.5 km radius and then for the groups, each time
## because the land moved the canyons): five picks on canyons 1 and 2, each
## floor at its plan floor and each wall at that floor plus wall_rise of its
## metres past the edge (40, and 40.17 at canyon 2's point 12). Re-pinned a
## third time that day for the foothills and valleys: the five stand as they
## were, and a sixth pick has come (its floor as low as the first's; 40 m past
## its edge the ground stands under the wall's rise, so the point is the
## ground's). Re-pinned 2026-12-03 for the valleys' floors drawn to their
## width: the five stand as they were, and the sixth is gone again (its canyon
## point no longer one of _dry_floors'). Re-pinned 2026-12-03 for Wadoo's
## mountain (smaller WADIS spec §7), which moved the canyons: of WADIS's six dry
## floor points (canyons 1 and 4) one is a pick, canyon 1's point 6, its floor
## at its plan floor (86.023) and 40 m past its edge the ground's, under the
## wall's rise (139.356). Re-pinned 2026-12-04 on six picks again, spread over
## every third point of the green floors (_green_floors, the sea + 1 m floors
## too) of canyons 0 to 3: each floor at its plan floor (-39.0, green), each
## point 40 m past its edge its cut (floor plus wall_rise, rock) or the land
## under that (-3.484, 11.219), or past canyon 2's short walls the land (-33.982).
## Re-pinned 2026-12-04 for the lab's canyon (smaller WADIS spec §7), drawn last:
## its two green floor points lengthen the list (112 to 114), so the picks' stride
## moves, to [0, 3], [0, 60], [0, 117], [1, 21], [3, 6] and [3, 63], none on the lab
## canyon; each floor at its plan floor (-39.0), 40 m past its edge the land or the
## cut. With the lab canyon left out, the old picks give the old pins to the mm.
## Re-pinned 2026-12-04 for the lab's site (Task 10): its canyon moved to the gap
## beside the one facing Wadoo, hidden from the pad, and has one green floor point,
## not two (113), so the picks are [0, 3], [0, 57], [0, 114], [1, 18], [3, 3] and
## [3, 60], none on the lab canyon. The last pins' picks give the last pins to the mm.
const PINNED_HEIGHTS := [-39.0, 14.259, -39.0, -3.484, -39.0, 14.874, -39.0, -4.727, -39.0, 14.333, -39.0, 14.332]

## Each path point of WADIS's canyons whose floor is wide and lies clear of the
## sea's damp band: [canyon, point, the point's direction].
func _dry_floors(t: WorldTerrain) -> Array:
	var out := []
	for n in t.plan.shapes.canyons.size():
		var c: Dictionary = t.plan.shapes.canyons[n]
		var path: PackedVector3Array = c.path
		for i in range(2, path.size() - 2, 2):
			if float(c.half_floor[i]) > WorldTerrain.CANYON_FLOOR_SAND * 3.0 \
					and float(c.floor[i]) - t.plan.sea_level > WorldTerrain.DAMP_BAND.y + 5.0:
				out.append([n, i, path[i]])
	return out

func test_a_canyon_floor_is_green():
	var t := _wadis()
	var floors := _dry_floors(t)
	var seen := {}
	var green := 0
	var wrong := 0
	for f: Array in floors:
		var d: Vector3 = f[2]
		if t.plan.keep_weight(d) > 0.0:
			continue
		seen[f[0]] = true
		var g := t.ground_at(d, 0.0)
		if g == WorldTerrain.CANYON_GREEN:
			green += 1
		else:
			wrong += 1
	gut.p("%d floor points on %d canyons: %d grass, %d not" % [green + wrong, seen.size(), green, wrong])
	assert_gt(seen.size(), 1, "canyons with a dry, wide floor")
	assert_gt(green, 5)
	assert_eq(wrong, 0, "floor points not grass")
	# Its colour is a green, not the sand's.
	var d0: Vector3 = floors[0][2]
	var col := t.colour_at(d0, 0.0, 10.0)
	assert_gt(col.g, col.r, "green over red")

## A point `m` metres from path point `i` of canyon `n`, across the floor.
func _across(t: WorldTerrain, n: int, i: int, m: float) -> Vector3:
	var path: PackedVector3Array = t.plan.shapes.canyons[n].path
	var side := path[i].cross(path[i + 1] - path[i]).normalized()
	var axis := path[i].cross(side).normalized()
	return path[i].rotated(axis, m / t.radius)

func test_the_floor_meets_the_walls_in_sand():
	var t := _wadis()
	var sand := 0
	var middle := 0
	var checked := 0
	for f: Array in _dry_floors(t):
		var c: Dictionary = t.plan.shapes.canyons[f[0]]
		var half := float(c.half_floor[f[1]])
		var edge := _across(t, f[0], f[1], half - 1.0)
		if t.plan.keep_weight(edge) > 0.0 or t.plan.shapes.canyon_parts_at(edge, t.plan.map.cell_number(edge)).x >= INF:
			continue
		var parts := t.plan.shapes.canyon_parts_at(edge, t.plan.map.cell_number(edge))
		if parts.x - parts.y > 0.0 or parts.x - parts.y < -WorldTerrain.CANYON_FLOOR_SAND:
			continue
		checked += 1
		sand += 1 if t.ground_at(edge, 0.0) == &"ground_low" else 0
		middle += 1 if t.ground_at(f[2], 0.0) == WorldTerrain.CANYON_GREEN else 0
	gut.p("%d edge points: %d sand; %d centres green" % [checked, sand, middle])
	assert_gt(checked, 5)
	assert_eq(sand, checked, "edge points not sand")
	assert_eq(middle, checked, "centres not green")
	# On a coarse chunk whose band rule leaves the strip out, the floor is green to the wall's foot.
	var f2: Array = _dry_floors(t)[0]
	var half2 := float(t.plan.shapes.canyons[f2[0]].half_floor[f2[1]])
	var edge2 := _across(t, f2[0], f2[1], half2 - 1.0)
	var coarse: float = WorldTerrain.CANYON_FLOOR_SAND / WorldTerrain.BAND_QUADS * 1.1
	assert_eq(t.ground_at(edge2, 0.0, coarse), WorldTerrain.CANYON_GREEN, "no sand strip on coarse quads")
	var fine: float = WorldTerrain.CANYON_FLOOR_SAND / WorldTerrain.BAND_QUADS * 0.9
	assert_eq(t.ground_at(edge2, 0.0, fine), &"ground_low", "the strip on fine quads")

func test_a_canyon_mouth_on_the_beach_stays_damp():
	var t := _wadis()
	var beach := 0
	var wet := 0
	for n in t.plan.shapes.canyons.size():
		var c: Dictionary = t.plan.shapes.canyons[n]
		var path: PackedVector3Array = c.path
		for i in path.size():
			var d := path[i]
			if t.plan.keep_weight(d) > 0.0:
				continue
			var parts := t.plan.shapes.canyon_parts_at(d, t.plan.map.cell_number(d))
			if parts.x - parts.y > 0.0:
				continue
			var h := t.height_at(d)
			if h >= t.plan.sea_level - WorldTerrain.DAMP_BAND.x and h <= t.plan.sea_level + WorldTerrain.DAMP_BAND.y:
				beach += 1
				wet += 1 if t.ground_at(d, 0.0) == &"damp" else 0
	gut.p("%d canyon floor points on the beach, %d damp" % [beach, wet])
	assert_gt(beach, 0, "a canyon floor reaches the beach")
	assert_eq(wet, beach)

func test_the_walls_keep_their_colours():
	var t := _wadis()
	var at_wall := _ledged_wall(t)
	assert_eq(at_wall.size(), 2, "some canyon wall has a ground_high ledge at full detail")
	if at_wall.size() != 2:
		return
	var n: int = at_wall[0]
	var i: int = at_wall[1]
	var c: Dictionary = t.plan.shapes.canyons[n]
	var kinds := {}
	for at: Array in _across_walls(t, n, i, float(c.rim[i]) * WorldPlan.CANYON_WALL_RUN * 0.5):
		if float(at[1]) > 0.0:
			kinds[t.ground_at(at[0], 0.0)] = true
	gut.p("canyon wall colours: %s" % [kinds.keys()])
	assert_true(kinds.has(&"rock") and kinds.has(&"ground_high"))
	assert_false(kinds.has(WorldTerrain.CANYON_GREEN), "no green on the walls")

## Each path point of WADIS's canyons whose floor is wide and green (over the
## sea's damp band, DAMP_BAND.y, by 0.3 m more): [canyon, point, the point's
## direction]. A floor 1 m over the sea, as a canyon that heads on low ground
## has its whole length, is one.
func _green_floors(t: WorldTerrain) -> Array:
	var out := []
	for n in t.plan.shapes.canyons.size():
		var c: Dictionary = t.plan.shapes.canyons[n]
		var path: PackedVector3Array = c.path
		for i in range(3, path.size() - 2, 3):
			if float(c.half_floor[i]) > WorldTerrain.CANYON_FLOOR_SAND * 3.0 					and float(c.floor[i]) - t.plan.sea_level > WorldTerrain.DAMP_BAND.y + 0.3:
				out.append([n, i, path[i]])
	return out

func test_heights_are_unchanged():
	var t := _wadis()
	var got := []
	var floors := _green_floors(t)
	var picks := []
	for k in mini(6, floors.size()):
		picks.append(floors[k * floors.size() / mini(6, floors.size())])
	gut.p("PICKS %s" % [picks.map(func(f): return [f[0], f[1]])])
	for f: Array in picks:
		got.append(snappedf(t.height_at(f[2]), 0.001))
		got.append(snappedf(t.height_at(_across(t, f[0], f[1], float(t.plan.shapes.canyons[f[0]].half_floor[f[1]]) + 40.0)), 0.001))
	gut.p("PIN %s" % [got])
	assert_eq(got.size(), PINNED_HEIGHTS.size())
	for k in got.size():
		assert_almost_eq(float(got[k]), float(PINNED_HEIGHTS[k]), 0.002, "pinned height %d" % k)

func test_green_and_water_stay_well_under_a_quarter_of_wadis():
	var t := _wadis()
	var rng := RandomNumberGenerator.new(); rng.seed = 99
	var green := 0
	var wet := 0
	var n := 20000
	for k in n:
		var d := _dir(rng)
		green += 1 if t.ground_at(d, 0.0) == WorldTerrain.CANYON_GREEN else 0
		wet += 1 if t.plan.sea_level > t.height_at(d) else 0
	gut.p("WADIS green %.3f%%, under the sea %.1f%% of %d directions" % [100.0 * green / n, 100.0 * wet / n, n])
	assert_lt(float(green + wet) / n, 0.25)

## True if `c` is some shade (SpacePalette.SHADES) of `base`.
func _is_a_shade_of(c: Color, base: Color) -> bool:
	for k in SpacePalette.SHADES.size():
		if c.is_equal_approx(SpacePalette.shade(base, k)):
			return true
	return false

func test_a_wild_oasis_s_green_stamp_ground_is_the_straw_it_was():
	# As at edcb876: the green stamp's ground is `grass`, drawn from the desert
	# palette's straw (8f6420), not the canyons' green.
	var t := WorldTerrain.new(_wadis_recipe_for_wild())
	assert_gt(t.plan.wild.size(), 0)
	for o in t.plan.wild:
		var d: Vector3 = o.place.local_dir(0.0, 30.0, t.radius)
		assert_eq(t.ground_at(d, 0.0), &"grass")
		assert_true(_is_a_shade_of(t.colour_at(d, 0.0, 10.0), Color("8f6420")), "straw shade")

func _wadis_recipe_for_wild() -> WorldRecipe:
	return SystemRecipe.from_seed(1337).body(&"p3").recipe

func test_a_canyon_floor_is_the_oasis_s_green_as_the_oasis_renders_it():
	var t := _wadis()
	var floors := _dry_floors(t)
	var d: Vector3 = floors[0][2]
	assert_eq(t.ground_at(d, 0.0), WorldTerrain.CANYON_GREEN)
	assert_true(_is_a_shade_of(t.colour_at(d, 0.0, 10.0), OasisPalette.GREEN_PATCH.srgb_to_linear()),
		"the oasis kit's linearised green (InteriorKit.solid)")

func test_other_worlds_colours_are_their_palettes():
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	for seed_i in [1, 7, 42, 200, 1337]:
		var r := _recipe(seed_i)
		if r.archetype == WorldRecipe.Archetype.DUNES:
			continue
		var t := WorldTerrain.new(r)
		for k in 60:
			var d := _dir(rng)
			var g := t.ground_at(d, 0.0)
			assert_ne(g, WorldTerrain.CANYON_GREEN)
			assert_true(_is_a_shade_of(t.colour_at(d, 0.0, 10.0), t.palette[g]), "seed %d" % seed_i)

## The final review's T1: on a coarse chunk a plateau's terraces were averaged over
## a climb worked out as (top - base) / (1 - u), which runs away as u nears 1 where
## a plateau stands whole to the water (its base at the cliff's foot): at face 3,
## u 1/16, v 1/8, a depth-1 chunk's grid point on WADIS (quad 2680 m), the ground
## read -6.9e8 m. Every coarse chunk's ground stays within the terrain's bounds;
## that point among them, and the chunks' grid points over every face.
func test_a_coarse_chunk_s_plateau_stays_within_the_bounds():
	var t := _wadis()
	var depth_max := CubeSphere.depth_for(t.radius)
	var d := CubeSphere.direction(3, 1.0 / 16.0, 1.0 / 8.0)
	for depth in [1, 2, 3]:
		var h := t.height_at(d, TerrainChunkData.quad_m_of(t, depth))
		gut.p("face 3, u 1/16, v 1/8 at depth %d: %.2f m (the finest %.2f)" % [depth, h, t.height_at(d)])
		assert_between(h, t.lowest, t.highest, "within the bounds at depth %d" % depth)
	var worst := 0.0
	for face in CubeSphere.FACES:
		for i in 33:
			for j in 33:
				var at := CubeSphere.direction(face, -1.0 + i / 16.0, -1.0 + j / 16.0)
				for depth in [1, 2, 3, depth_max - 2]:
					var h := t.height_at(at, TerrainChunkData.quad_m_of(t, depth))
					worst = maxf(worst, maxf(t.lowest - h, h - t.highest))
	assert_lte(worst, 1.0, "no coarse ground past the bounds (worst %.1f m past)" % worst)

# Kindl's alpine ground (the snow moon spec §7.1, revised at Checkpoint B): broad
# winding ranges over rolling valley floors, frozen streams strung with lakes,
# lakes of their own and two lone volcanoes; rock only on its steepest faces.

## Kindl's terrain as its design makes it: SNOW, its ranges `relief` 600 m.
func _snow() -> WorldTerrain:
	return WorldTerrain.new(SystemRecipe.from_seed(1337).body(&"p3.m1").recipe)

## The mean of an 8 x 8 grid of full-detail heights over the `quad` metres square round `d`.
static func _quad_mean(t: WorldTerrain, d: Vector3, quad: float) -> float:
	var e1 := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	var e2 := d.cross(e1)
	var sum := 0.0
	for i in 8:
		for j in 8:
			var x := ((i + 0.5) / 8.0 - 0.5) * quad
			var y := ((j + 0.5) / 8.0 - 0.5) * quad
			sum += t.height_at((d + (e1 * x + e2 * y) / t.radius).normalized())
	return sum / 64.0

## The unit direction `m` metres from `d` along the bearing `angle` (radians) on the ground.
static func _off(t: WorldTerrain, d: Vector3, angle: float, m: float) -> Vector3:
	var e1 := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	var e2 := d.cross(e1)
	return (d + (e1 * cos(angle) + e2 * sin(angle)) * (m / t.radius)).normalized()

## Metres round the ground from `a` to `b`.
static func _apart(t: WorldTerrain, a: Vector3, b: Vector3) -> float:
	return a.angle_to(b) * t.radius

## True if `d` is within `margin` m of any seeded lake's shore.
static func _by_a_lake(t: WorldTerrain, d: Vector3, margin: float) -> bool:
	for lake: Dictionary in t.lakes():
		if _apart(t, d, lake.dir) < float(lake.radius) + margin:
			return true
	return false

## The ground's slope (radians) at `d`, by differences 2 m apart.
static func _slope(t: WorldTerrain, d: Vector3) -> float:
	var h := t.height_at(d)
	var gx := t.height_at(_off(t, d, 0.0, 2.0)) - h
	var gy := t.height_at(_off(t, d, PI * 0.5, 2.0)) - h
	return atan(sqrt(gx * gx + gy * gy) / 2.0)

## The narrowest run of `ice` through `d` over 16 bearings: Vector2(its length,
## m to 0.5 m, its bearing): across a stream, its width.
static func _ice_run(t: WorldTerrain, d: Vector3) -> Vector2:
	var least := Vector2(INF, 0.0)
	for b in 16:
		var angle := PI * float(b) / 16.0
		var run := 0.0
		for way in [1.0, -1.0]:
			var m := 0.5
			while m < 400.0 and t.ground_at(_off(t, d, angle, m * way), 0.0) == &"ice":
				m += 0.5
			run += m
		if run < least.x:
			least = Vector2(run, angle)
	return least

## Up to `most` points on frozen streams of Kindl, deep in a valley and at least
## 600 m from every seeded lake, from the seeded search `seed`.
static func _stream_points(t: WorldTerrain, seed: int, most: int) -> Array[Vector3]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var out: Array[Vector3] = []
	for i in 200000:
		var d := _dir(rng)
		if t.range_at(d) >= 0.03 or t.ground_at(d, 0.0) != &"ice" or _by_a_lake(t, d, 600.0):
			continue
		out.append(d)
		if out.size() >= most:
			break
	return out

func test_snow_heights_stay_in_bounds_and_average_cleanly():
	var t := _snow()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var out_of_bounds := 0
	var errors := PackedFloat64Array()
	var valley_worst := 0.0
	var range_worst := 0.0
	var valleys := 0
	for i in 200:
		var d := _dir(rng)
		var h := t.height_at(d)
		if h < t.lowest or h > t.highest:
			out_of_bounds += 1
		var err := absf(t.height_at(d, 64.0) - _quad_mean(t, d, 64.0))
		errors.append(err)
		if t.range_at(d) < 0.1:
			valleys += 1
			valley_worst = maxf(valley_worst, err)
		else:
			range_worst = maxf(range_worst, err)
	errors.sort()
	gut.p("snow, coarse (64 m) against the fine mean: median %.2f m, worst in a valley %.2f m (%d of 200), worst elsewhere %.2f m"
		% [errors[100], valley_worst, valleys, range_worst])
	assert_eq(out_of_bounds, 0, "heights outside lowest %.0f to highest %.0f" % [t.lowest, t.highest])
	assert_gt(valleys, 0, "some samples in a valley")
	# Over rng seeds 7 to 16 (Task 7b): a valley's worst 0.8 to 2.6 m (a channel
	# where a range's foot rises), elsewhere 8.6 to 20.5 m (the ridges' crests).
	assert_lt(valley_worst, 4.0, "a valley's coarse ground is its fine ground's mean")
	assert_lt(range_worst, 30.0, "a range's coarse ground is near its fine ground's mean")

func test_snow_has_broad_ranges_and_valleys():
	var t := _snow()
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var heights := PackedFloat64Array()
	var low := 0
	var floors := PackedFloat64Array()
	var highest := -INF
	var talus := 0
	var talus_off_band := 0
	for i in 2000:
		var d := _dir(rng)
		var h := t.height_at(d)
		heights.append(h)
		var on_volcano := false
		for v: Dictionary in t.volcanoes():
			on_volcano = on_volcano or _apart(t, d, v.dir) < float(v.radius)
		if not on_volcano:
			highest = maxf(highest, h)
		var m := t.range_at(d)
		if m < 0.05:
			low += 1
			floors.append(h)
		if t.in_talus(d):
			talus += 1
			if m < 0.05 or m >= 0.3:
				talus_off_band += 1
	heights.sort()
	var rise := highest - heights[1000]
	floors.sort()
	var over_floors := highest - floors[floors.size() / 2]
	gut.p("snow: %.1f%% valley floor, highest off the volcanoes %.0f m over the median %.0f m, %.0f m over the valley floors' median %.1f m, %d talus"
		% [low / 20.0, rise, heights[1000], over_floors, floors[floors.size() / 2], talus])
	assert_between(low, 240, 600, "12% to 30% valley floor")
	assert_between(over_floors, 450.0, 750.0, "peaks about 600 m over the valley floors")
	assert_gt(talus, 0, "boulders gather at the ranges' feet")
	assert_eq(talus_off_band, 0, "and only there")

func test_snow_has_streams_and_lakes():
	var t := _snow()
	var rng := RandomNumberGenerator.new()
	rng.seed = 17
	var ice := 0
	var ice_on_ranges := 0
	for i in 20000:
		var d := _dir(rng)
		if t.ground_at(d, 0.0) == &"ice":
			ice += 1
			if t.range_at(d) >= 0.2:
				ice_on_ranges += 1
	var points := _stream_points(t, 19, 30)
	var widths := PackedFloat64Array()
	for d in points:
		var w := _ice_run(t, d).x
		if w < 60.0:
			widths.append(w)
	widths.sort()
	var width := widths[widths.size() / 2] if not widths.is_empty() else NAN
	gut.p("snow: %.2f%% ice; a stream %.1f m wide (the median of %d crossings: %s)"
		% [ice / 200.0, width, widths.size(), widths])
	assert_between(ice, 120, 1000, "0.6% to 5% of Kindl is ice")
	assert_eq(ice_on_ranges, 0, "ice only on the valley floors")
	assert_gte(widths.size(), 5, "streams found away from the lakes")
	assert_between(width, 8.0, 30.0, "a stream's ice is about 14 m across")

func test_a_streams_ice_reads_on_coarse_chunks():
	var t := _snow()
	var streams := 0
	var missing := 0
	for d in _stream_points(t, 23, 16):
		var run := _ice_run(t, d)
		if run.x >= 60.0:
			continue
		streams += 1
		for q in [21.5, 86.0, 344.0]:
			for off in [0.0, 0.4 * q, -0.4 * q]:
				if t.ground_at(_off(t, d, run.y, off), 0.0, q) != &"ice":
					missing += 1
	assert_gte(streams, 4, "streams found")
	assert_eq(missing, 0, "a stream's ice widens with the quad across it, so it reads as a line")

func test_lakes_lie_flat_and_level():
	var t := _snow()
	var lakes := t.lakes()
	gut.p("snow: %d lakes, radii %s" % [lakes.size(), lakes.map(func(l: Dictionary) -> int: return roundi(l.radius))])
	assert_between(lakes.size(), 10, 14, "about 14 lakes")
	var off_level := 0
	var worst := 0.0
	for lake: Dictionary in lakes:
		var points: Array[Vector3] = [lake.dir]
		for r in [0.3, 0.6, 0.95]:
			for b in 12:
				points.append(_off(t, lake.dir, TAU * b / 12.0, r * float(lake.radius)))
		for d in points:
			var err := absf(t.base_height_at(d) - float(lake.level))
			worst = maxf(worst, err)
			if err > 0.5:
				off_level += 1
			if t.ground_at(d, 0.0) != &"ice":
				off_level += 1
		for other: Dictionary in lakes:
			if other != lake:
				assert_gte(_apart(t, lake.dir, other.dir), 1500.0, "lakes 1.5 km apart")
		for v: Dictionary in t.volcanoes():
			assert_gt(_apart(t, lake.dir, v.dir), float(v.radius) + float(lake.radius), "no lake on a volcano")
	assert_eq(off_level, 0, "a lake is flat ice at its level (worst %.2f m off)" % worst)

func test_two_lone_volcanoes():
	var t := _snow()
	var volcanoes := t.volcanoes()
	assert_eq(volcanoes.size(), 2)
	if volcanoes.size() != 2:
		return
	assert_gte(_apart(t, volcanoes[0].dir, volcanoes[1].dir), 9000.0, "at least 9 km apart")
	for v: Dictionary in volcanoes:
		assert_lt(t.range_at(v.dir), 0.05, "on a valley floor")
		var rim := 0.0
		for b in 24:
			rim += t.height_at(_off(t, v.dir, TAU * b / 24.0, float(v.crater)))
		rim /= 24.0
		var floor_h := t.height_at(v.dir)
		gut.p("volcano: rim %.0f m over the radius, crater floor %.0f m under it" % [rim, rim - floor_h])
		assert_between(rim, 550.0, 700.0, "the rim's height")
		assert_between(rim - floor_h, 60.0, 110.0, "the crater's depth")
		var flank := 0
		var basalt := 0
		var ice := 0
		for b in 24:
			for r in [0.3, 0.45, 0.6, 0.75]:
				var d := _off(t, v.dir, TAU * b / 24.0, r * float(v.radius))
				flank += 1
				if t.ground_at(d, _slope(t, d)) == &"basalt":
					basalt += 1
			for r in [0.0, 0.2, 0.5, 0.8, 0.95, 1.0]:
				if t.ground_at(_off(t, v.dir, TAU * b / 24.0, r * float(v.radius)), 0.0) == &"ice":
					ice += 1
		gut.p("volcano: basalt on %d of %d flank points" % [basalt, flank])
		assert_gte(basalt, flank / 4, "dark basalt on its slopes")
		assert_eq(ice, 0, "no stream or lake on it")

func test_rock_only_on_steep_faces():
	var t := _snow()
	var rng := RandomNumberGenerator.new()
	rng.seed = 13
	var bad_wind := 0
	var rock_at_55 := 0
	var not_rock_at_65 := 0
	var found := {}
	for i in 500:
		var d := _dir(rng)
		var w := t.wind_at(d)
		if absf(w.length() - 1.0) > 1e-4 or absf(w.dot(d)) > 1e-4:
			bad_wind += 1
		if t.ground_at(d, deg_to_rad(55.0)) == &"rock":
			rock_at_55 += 1
		if t.ground_at(d, deg_to_rad(65.0)) != &"rock":
			not_rock_at_65 += 1
		found[t.ground_at(d, 0.0)] = true
	assert_eq(bad_wind, 0, "the wind is a unit tangent")
	assert_eq(rock_at_55, 0, "ground at 55 degrees is never rock on snow")
	assert_eq(not_rock_at_65, 0, "ground over 60 degrees is rock")
	assert_true(found.has(&"dust"), "a drift's lee: %s" % [found.keys()])
	assert_true(found.has(&"ground_high"), "packed snow high on the ranges: %s" % [found.keys()])
	assert_true(found.has(&"ground_low"), "snow: %s" % [found.keys()])

func test_water_level_is_the_ice():
	var t := _snow()
	var points := _stream_points(t, 29, 3)
	for d in points:
		assert_almost_eq(t.water_level(d), t.height_at(d), 0.01, "a stream's ice")
	for lake: Dictionary in t.lakes():
		assert_almost_eq(t.water_level(lake.dir), float(lake.level), 0.01, "a lake's ice")
	assert_eq(t.water_level(t.volcanoes()[0].dir), -INF, "no water on a volcano")
	var dry := WorldTerrain.new(WorldRecipe.from_seed(1))
	assert_eq(dry.water_level(Vector3.UP), -INF, "no ice on any other world")

# Kindl's forests (the snow moon spec §7.3, revised; Task 13): dense firs by a noise of their
# own, more on the ranges' lower slopes than on the valley floors, under a ragged treeline, on
# gentle ground, never on ice, a stream's banks, a lake's shore or a stamp's flat.

## Kindl's landing's direction (its place `landing`).
static func _kindl_landing() -> Vector3:
	for p in SystemRecipe.from_seed(1337).places():
		if p.id == &"landing" and p.body_id == &"p3.m1":
			return p.dir()
	return Vector3.ZERO

func test_forest_only_on_snow():
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var worlds: Array[WorldTerrain] = []
	for seed in range(1, 9):
		worlds.append(WorldTerrain.new(WorldRecipe.from_seed(seed)))
	worlds.append(_wadis())
	var forest := 0
	for t in worlds:
		for i in 60:
			var d := _dir(rng)
			if t.in_forest(d, 0.0):
				forest += 1
			if t.ground_at(d, 0.0, WorldTerrain.FOREST_GROUND_QUAD * 2.0) == &"forest":
				forest += 1
	assert_eq(forest, 0, "no forest on any world but a snow one")

func test_forest_keeps_to_gentle_ground_under_the_treeline():
	var t := _snow()
	var rng := RandomNumberGenerator.new()
	rng.seed = 43
	var forest := 0
	var steep := 0
	var high := 0
	for i in 4000:
		var d := _dir(rng)
		if t.in_forest(d, WorldTerrain.FOREST_SLOPE + 0.01):
			steep += 1
		if t.in_forest(d, 0.0):
			forest += 1
			if t.height_at(d) >= WorldTerrain.TREELINE * 1.15:
				high += 1
	gut.p("forest: %d of 4000 at level" % forest)
	assert_gt(forest, 200, "forest somewhere")
	assert_eq(steep, 0, "none over FOREST_SLOPE")
	assert_eq(high, 0, "none over the treeline's highest")

func test_no_forest_on_the_landing_ground():
	var t := _snow()
	var land := _kindl_landing()
	assert_ne(land, Vector3.ZERO, "Kindl's landing")
	var inside := 0
	for r in [0.0, 15.0, 30.0, 45.0, 60.0]:
		for b in 24:
			var d := _off(t, land, TAU * b / 24.0, r)
			assert_true(t.stamp_clear(d), "on the landing's flat")
			if t.in_forest(d, 0.0):
				inside += 1
	assert_eq(inside, 0, "the landing ground is clear of trees")

## The landing keeps a forest in walking reach (the plan's Task 13): some of the
## ground 100 to 300 m off it is forest, as the firs stand (slope_at).
func test_forest_stands_within_300_m_of_the_landing():
	var t := _snow()
	var land := _kindl_landing()
	var forest := 0
	var nearest := INF
	for r in range(100, 301, 25):
		for b in 48:
			var d := _off(t, land, TAU * b / 48.0, float(r))
			if t.in_forest(d, t.slope_at(d)):
				forest += 1
				nearest = minf(nearest, float(r))
	gut.p("landing: %d of %d points 100-300 m off in forest, the nearest %.0f m" % [forest, 9 * 48, nearest])
	assert_gt(forest, 0, "a forest within 300 m of the landing")

func test_forest_covers_about_a_third_of_the_gentle_low_ground():
	var t := _snow()
	var rng := RandomNumberGenerator.new()
	rng.seed = 47
	var gentle := 0
	var forest := 0
	var floor_n := 0
	var floor_forest := 0
	var slope_n := 0
	var slope_forest := 0
	for i in 6000:
		var d := _dir(rng)
		var slope := _slope(t, d)
		if slope >= WorldTerrain.FOREST_SLOPE or t.height_at(d) >= WorldTerrain.TREELINE * 0.85:
			continue
		gentle += 1
		var f := t.in_forest(d, slope)
		forest += int(f)
		var m := t.range_at(d)
		if m < 0.02:
			floor_n += 1
			floor_forest += int(f)
		elif m > 0.1 and m < 0.5:
			slope_n += 1
			slope_forest += int(f)
	var share := float(forest) / maxf(gentle, 1)
	var floors := float(floor_forest) / maxf(floor_n, 1)
	var slopes := float(slope_forest) / maxf(slope_n, 1)
	gut.p("forest: %.1f%% of %d gentle dirs under the treeline; %.1f%% of %d on valley floors, %.1f%% of %d on the ranges' lower slopes"
		% [share * 100.0, gentle, floors * 100.0, floor_n, slopes * 100.0, slope_n])
	assert_between(share, 0.2, 0.6, "about a third")
	assert_gt(slopes, floors, "more on the ranges' slopes than on the valley floors")

func test_no_forest_within_25_m_of_ice():
	var t := _snow()
	var ice: Array[Vector3] = _stream_points(t, 53, 12)
	for lake: Dictionary in t.lakes():
		for b in 8:
			ice.append(_off(t, lake.dir, TAU * b / 8.0, float(lake.radius) - 1.0))
	assert_gt(ice.size(), 20, "ice to stand by")
	var near := 0
	for d in ice:
		for r in [0.0, 5.0, 10.0, 15.0, 20.0, 25.0]:
			for b in 12:
				if t.in_forest(_off(t, d, TAU * b / 12.0, r), 0.0):
					near += 1
	assert_eq(near, 0, "no tree within 25 m of a stream's or a lake's ice")

func test_the_ground_is_forest_only_on_coarse_chunks():
	var t := _snow()
	var rng := RandomNumberGenerator.new()
	rng.seed = 59
	var found := 0
	var coarse := 0
	var fine := 0
	for i in 3000:
		var d := _dir(rng)
		var slope := _slope(t, d)
		for q in [0.0, 5.0, WorldTerrain.FOREST_GROUND_QUAD - 0.01]:
			if t.ground_at(d, slope, q) == &"forest":
				fine += 1
		if not t.in_forest(d, slope):
			continue
		found += 1
		if t.ground_at(d, slope, WorldTerrain.FOREST_GROUND_QUAD) == &"forest":
			coarse += 1
	gut.p("forest: %d dirs in forest, %d forest-coloured at FOREST_GROUND_QUAD" % [found, coarse])
	assert_gt(found, 50)
	assert_eq(fine, 0, "no forest ground where single trees are drawn")
	assert_gt(coarse, found / 2, "the forest's own ground past them")

## From afar the forests are whole patches (Task 13 fix round 1: from orbit they were a confetti of
## a noise finer than the quads): along lines across Kindl, the far mesh's forest (forest_afar)
## changes far less often than the full-detail forest, over about the same share; and where the
## firs hand over to the forest ground (FOREST_GROUND_QUAD, and the quads of the coarsest chunks
## drawn under the far firs) the ground is still the firs' own forest.
func test_forests_read_as_whole_patches_from_afar():
	var t := _snow()
	var afar := _snow()
	afar.forest_afar = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 61
	var n := 0
	var fine_in := 0
	var afar_in := 0
	var fine_turns := 0
	var afar_turns := 0
	for line in 20:
		var d0 := _dir(rng)
		var ang := rng.randf() * TAU
		var was_fine := false
		var was_afar := false
		for i in 150:
			var d := _off(t, d0, ang, i * 100.0)
			# Level, so the patches are the forest's own, not the slope's (a coarse quad's is gentler).
			var f := t.in_forest(d, 0.0)
			var a := afar.ground_at(d, 0.0, WorldTerrain.FOREST_GROUND_QUAD) == &"forest"
			if i > 0:
				fine_turns += int(f != was_fine)
				afar_turns += int(a != was_afar)
			was_fine = f
			was_afar = a
			n += 1
			fine_in += int(f)
			afar_in += int(a)
	gut.p("afar: forest %d of %d (full detail %d); %d changes along the lines (full detail %d)" % [afar_in, n, fine_in, afar_turns, fine_turns])
	assert_lt(afar_turns, fine_turns / 2, "whole patches from afar")
	assert_between(float(afar_in), fine_in * 0.6, fine_in * 1.6, "about the same share")
	assert_eq(t._forest_afar(WorldTerrain.FOREST_GROUND_QUAD), 0.0, "the firs' own forest where they hand over")
	var depth := CubeSphere.depth_for(t.radius)
	while depth > 0 and TerrainChunkData.quad_m_of(t, depth) < WorldTerrain.FOREST_GROUND_QUAD:
		depth -= 1
	assert_eq(t._forest_afar(TerrainChunkData.quad_m_of(t, depth)), 0.0, "on the chunks drawn under the far firs too")
	assert_eq(t._forest_afar(WorldTerrain.FOREST_AFAR_QUAD.y), 1.0)

## The forest ground's decisions where the firs hand over to it, before Task 15d: ground_at at
## FOREST_GROUND_QUAD and at depth 4's quads (Kindl's coarsest chunks drawn under the far firs),
## at each dir's own slope and at level, 3000 seeded dirs (seed 71), one byte each.
## Re-recorded 2026-12-18 for Kerzental: its FOREST stamps (kesdra.json) deliberately add forest ground on Kindl.
const FOREST_HAND_OVER_DIGEST := "51a98a486c60ce00074e601400adf8ddd3d34de824b64e952d4212f9f9e405f3"

## Where the firs hand over to the forest ground the forest is exactly what it was (Task 15d): the
## bands from afar fade in only on coarser quads. Its share there is whole or nothing, and it is
## forest where ground_at says so.
func test_the_forest_where_the_firs_hand_over_is_unchanged():
	var t := _snow()
	var depth := CubeSphere.depth_for(t.radius)
	while depth > 0 and TerrainChunkData.quad_m_of(t, depth) < WorldTerrain.FOREST_GROUND_QUAD:
		depth -= 1
	var q4 := TerrainChunkData.quad_m_of(t, depth)
	var rng := RandomNumberGenerator.new()
	rng.seed = 71
	var bytes := PackedByteArray()
	var odd := 0
	for i in 3000:
		var d := _dir(rng)
		var slope := t.slope_at(d)
		for q in [WorldTerrain.FOREST_GROUND_QUAD, q4]:
			for s in [slope, 0.0]:
				var f := t.ground_at(d, s, q) == &"forest"
				bytes.append(int(f))
				if t.forest_share(d, s, q) != (1.0 if f else 0.0):
					odd += 1
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(bytes)
	assert_eq(ctx.finish().hex_encode(), FOREST_HAND_OVER_DIGEST, "the firs' own forest where they hand over")
	assert_eq(odd, 0, "whole or nothing there, and forest where ground_at says so")
	# One switch (fix round 1): the next depth coarser is wholly the bands, no mix of the two.
	assert_eq(t._forest_afar(q4), 0.0, "depth %d: the firs' own forest" % depth)
	assert_eq(t._forest_afar(TerrainChunkData.quad_m_of(t, depth - 1)), 1.0, "depth %d: wholly the bands" % (depth - 1))
	assert_eq(t.forest_share(Vector3.UP, 0.0, WorldTerrain.FOREST_GROUND_QUAD - 0.01), 0.0,
		"no forest ground where single trees are drawn")

## A far chunk hands forest_share the ground its height_at already worked out (forest_ground, the
## final review's I3b), and the share is the same to the bit as working it out again: at depths 2-4,
## 2000 seeded dirs (seed 73), at slope and at level. forest_ground is NAN for any other point or
## detail, and off snow.
func test_the_forest_share_from_a_known_ground_is_the_same():
	var t := _snow()
	var fresh := _snow()
	var depth := CubeSphere.depth_for(t.radius)
	while depth > 0 and TerrainChunkData.quad_m_of(t, depth) < WorldTerrain.FOREST_GROUND_QUAD:
		depth -= 1
	var rng := RandomNumberGenerator.new()
	rng.seed = 73
	var known := 0
	var some := 0
	for i in 2000:
		var d := _dir(rng)
		for k in 3:
			var q := TerrainChunkData.quad_m_of(t, depth - k)
			t.height_at(d, q)
			var g := t.forest_ground(d, q)
			assert_false(is_nan(g), "known right after height_at")
			if is_nan(g):
				continue
			known += 1
			for s in [t.slope_at(d), 0.0]:
				t.height_at(d, q)
				g = t.forest_ground(d, q)
				var share := t.forest_share(d, s, q, g)
				var want := fresh.forest_share(d, s, q)
				if share != want:
					assert_eq(share, want, "dir %s depth %d slope %.2f" % [d, depth - k, s])
				if want > 0.0:
					some += 1
	assert_gt(known, 5000)
	assert_gt(some, 500, "forest enough to compare")
	t.height_at(Vector3.UP, 100.0)
	assert_true(is_nan(t.forest_ground(Vector3.RIGHT, 100.0)), "another point")
	assert_true(is_nan(t.forest_ground(Vector3.UP, 200.0)), "another detail")
	var desert := WorldTerrain.new(SystemRecipe.from_seed(1337).body(&"p3").recipe)
	desert.height_at(Vector3.UP, 100.0)
	assert_true(is_nan(desert.forest_ground(Vector3.UP, 100.0)), "off snow")

## From afar Kindl's forests gather in dark bands on the ranges' lower slopes, as the conifers stand
## below the snow in the Alps (Task 15d, the owner on 2026-12-06): over 6000 seeded dirs, the far share
## (forest_afar) is at least 0.55 on the lower slopes (mask over 0.1, under 0.8 of TREELINE), at most
## 0.15 on the open valley floors (mask under 0.02), under the lower slopes' on the upper slopes (0.8
## to 1 of TREELINE), and under 0.01 over TREELINE; moon-wide it stays near what it was (0.25 to 0.37).
func test_far_forests_gather_on_the_ranges_lower_slopes():
	var t := _snow()
	var afar := _snow()
	afar.forest_afar = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 73
	var n := {"floor": 0, "low": 0, "upper": 0, "above": 0, "all": 0}
	var f := {"floor": 0.0, "low": 0.0, "upper": 0.0, "above": 0.0, "all": 0.0}
	for i in 6000:
		var d := _dir(rng)
		var m := t.range_at(d)
		var h := t.height_at(d)
		var share := afar.forest_share(d, t.slope_at(d), WorldTerrain.FOREST_GROUND_QUAD)
		var key := ""
		if h >= WorldTerrain.TREELINE:
			key = "above"
		elif m < 0.02:
			key = "floor"
		elif h >= WorldTerrain.TREELINE * 0.8:
			key = "upper"
		elif m > 0.1:
			key = "low"
		for k in [key, "all"]:
			if k != "":
				n[k] += 1
				f[k] += share
	var share_of := {}
	for k in n:
		share_of[k] = f[k] / maxf(n[k], 1)
	gut.p("far forest: %.1f%% moon-wide; %.1f%% of %d on the lower slopes, %.1f%% of %d on the floors, %.1f%% of %d on the upper slopes, %.1f%% of %d over the treeline" % [
		share_of["all"] * 100.0, share_of["low"] * 100.0, n["low"], share_of["floor"] * 100.0, n["floor"],
		share_of["upper"] * 100.0, n["upper"], share_of["above"] * 100.0, n["above"]])
	assert_gte(share_of["low"], 0.55, "a dark skirt on the ranges' lower slopes")
	assert_lte(share_of["floor"], 0.15, "the valley floors mostly open")
	assert_lt(share_of["upper"], share_of["low"], "thinning toward the treeline")
	assert_lt(share_of["above"], 0.01, "white tops")
	assert_between(share_of["all"], 0.25, 0.37, "near today's share moon-wide")

## WADIS's far mesh's colours, to the bit, before Task 13 (BodyLook passes a quad on snow only).
const WADIS_FAR_DIGEST := "f843664b487e1622124fd622de809835d065eff5210e28dd52388a050da20bd1"

## Kindl's far mesh shows its forests, blended per vertex (Task 15d: a corner wholly in a forest is
## its colour, and a face whose corners differ draws a soft edge); WADIS's is pinned to the bit.
func test_kindls_far_mesh_shows_its_forests_and_wadis_is_unchanged():
	var s := SystemRecipe.from_seed(1337)
	var kindl: PackedColorArray = BodyLook.mesh(s.body(&"p3.m1"), BodyLook.FAR_DETAIL).surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var forest: Color = SpacePalette.WORLDS[SpacePalette.SNOW_PALETTE][&"forest"]
	var shades: Array[Color] = []
	for k in SpacePalette.SHADES.size():
		shades.append(SpacePalette.shade(forest, k))
	var faces := 0
	var blended := 0
	for i in range(0, kindl.size(), 3):
		if shades.has(kindl[i]) or shades.has(kindl[i + 1]) or shades.has(kindl[i + 2]):
			faces += 1
		if kindl[i] != kindl[i + 1] or kindl[i] != kindl[i + 2]:
			blended += 1
	gut.p("Kindl's far mesh: %d of %d faces with a corner in forest, %d with corners that differ" % [
		faces, kindl.size() / 3, blended])
	assert_gt(faces, 20, "forests show from orbit")
	assert_gt(blended, 20, "the forest's edges blend across a face")
	var wadis: PackedColorArray = BodyLook.mesh(s.body(&"p3"), BodyLook.FAR_DETAIL).surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(var_to_bytes(wadis))
	assert_eq(ctx.finish().hex_encode(), WADIS_FAR_DIGEST, "WADIS's far mesh is unchanged")
