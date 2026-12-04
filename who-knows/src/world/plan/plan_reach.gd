class_name PlanReach
extends RefCounted

## What can be seen and walked over a world's ground (the smaller WADIS spec §7:
## the lab's canyon is hidden from Wadoo's pad and a walk from it). Ground only:
## the heights a terrain gives, stamps and all, never palms, buildings or
## boulders. Each asks a WorldTerrain (seen, walk) or any function from a unit
## direction to metres above the radius (blocker, route): PlanCanyons' search asks
## the plan as it stands while it is built, with the candidate's own cut. Pure:
## from any thread.

## A line of sight is read every SIGHT_STEP metres along the great circle under it.
const SIGHT_STEP := 10.0
## A walk never steps across a sheer face hidden inside one cell: the ground at a
## step's middle stands no more than FACE_RISE metres off the straight line
## between its ends (a canyon wall's terrace, a butte's face, a riser).
const FACE_RISE := 2.0
## A walk's grid, metres, and the steepest step it takes (the spec's 30 degrees:
## the avatar stops at 45, and 30 keeps the walk comfortable).
const WALK_GRID := 10.0
const WALK_STEEPEST := deg_to_rad(30.0)
## A walk is looked for no longer than WALK_STRETCH times the straight line (the
## spec's 10-15 minutes): past that a route is no walk from there.
const WALK_STRETCH := 2.5
## A walk's A* weighs the distance still to go LEAN times over the distance come:
## a route is found in far fewer steps, not the shortest (but within the stretch).
const LEAN := 4.0
## The eight steps from a grid point, in half cells, and their runs in half cells.
const _STEP_I: Array[int] = [-2, -2, -2, 0, 0, 2, 2, 2]
const _STEP_J: Array[int] = [-2, 0, 2, -2, 2, -2, 0, 2]
const _STEP_RUN: Array[float] = [2.8284271, 2.0, 2.8284271, 2.0, 2.0, 2.8284271, 2.0, 2.8284271]
## A grid point's key: its half cells along and across, each offset by _OFF,
## packed _SPAN apart.
const _OFF := 1 << 14
const _SPAN := 1 << 15

## True if `at`, `at_height` metres over the ground there, is in line of sight
## from `eye`, `eye_height` metres over the ground there (unit directions on
## `terrain`'s world): no point of the ground blocks it (blocker).
static func seen(terrain: WorldTerrain, eye: Vector3, eye_height: float, at: Vector3, at_height: float) -> bool:
	return blocker(terrain.height_at, terrain.radius, eye, eye_height, at, at_height) < 0.0

## Metres from `eye` (along the ground) of a point of the ground, `height(d)`
## metres over `radius` at the unit direction d, that hides `at`, `at_height`
## metres over the ground there, from `eye`, `eye_height` metres over the ground
## there; -1 if none does. The straight line between the two, the world's curve and
## all, is read over the points SIGHT_STEP metres or so apart along the great
## circle between them (but its ends): a point blocks where its ground stands
## `spare` metres or more over the line. Every `stride`th point alone is read
## (from the eye, the first being the stride's), the one nearest `hint` metres
## from the eye first, then from `at` back toward the eye, since what hides a point
## mostly stands near it or where the last point's hider stood. With a stride or
## a spare, a point said hidden is hidden; one said seen may not be.
static func blocker(height: Callable, radius: float, eye: Vector3, eye_height: float, at: Vector3,
		at_height: float, stride := 1, spare := 0.0, hint := -1.0) -> float:
	var e := eye.normalized()
	var a := at.normalized()
	var theta := e.angle_to(a)
	var n := ceili(theta * radius / SIGHT_STEP)
	var last := (n - 1) / stride * stride
	if last < 1:
		return -1.0
	var from: float = radius + height.call(e) + eye_height
	var to: float = radius + height.call(a) + at_height
	var s := sin(theta)
	var step := theta * radius / n
	var first := -1
	if hint >= 0.0:
		first = clampi(roundi(hint / (step * stride)) * stride, stride, last)
		if _blocks(height, radius, e, a, theta, s, from, to, float(first) / n, spare):
			return first * step
	for k in range(last, 0, -stride):
		if k != first and _blocks(height, radius, e, a, theta, s, from, to, float(k) / n, spare):
			return k * step
	return -1.0

## Whether the ground at `t` of the way from `e` to `a` (`theta` radians apart,
## `s` its sine) stands `spare` or more over the line from `from` metres from the
## middle over `e` to `to` over `a`.
static func _blocks(height: Callable, radius: float, e: Vector3, a: Vector3, theta: float, s: float,
		from: float, to: float, t: float, spare: float) -> bool:
	var phi := theta * t
	var d := (e * (sin(theta - phi) / s) + a * (sin(phi) / s)).normalized()
	# The line's distance from the middle over d, in the plane of the two.
	var line := from * to * s / (from * sin(phi) + to * sin(theta - phi))
	return radius + float(height.call(d)) >= line + spare

## A walk on foot from `from` to `to` (unit directions on `terrain`'s world) over
## its heights: by route.
static func walk(terrain: WorldTerrain, from: Vector3, to: Vector3, grid := WALK_GRID,
		steepest := WALK_STEEPEST, stretch := WALK_STRETCH) -> PackedVector3Array:
	return route(terrain.height_at, terrain.radius, from, to, grid, steepest, stretch)

## As walk, the ground `height(d)` metres over `radius` at the unit direction d:
## an A* route over a grid `grid` metres square laid from `from` (its rows along
## the great circle to `to`, each point as far and on the bearing from `from` as
## on the flat), stepping to the eight cells round each, from `from` to the cell
## nearest `to`: the points of a short one (_search) whose every step's rise
## is at most tan(`steepest`) of its run and whose middle stands within FACE_RISE
## of the straight line between its ends, no longer than `stretch` times the
## straight line; empty if there is none. A step rising over FACE_RISE has its
## middle read as it is tried; the others', once a route is found, and a route
## crossing a face is looked for again without that step.
## With `most` over 0, empty too once that many cells have been stepped from
## (WorldPlan's search bounds its cost so).
static func route(height: Callable, radius: float, from: Vector3, to: Vector3, grid := WALK_GRID,
		steepest := WALK_STEEPEST, stretch := WALK_STRETCH, most := 0) -> PackedVector3Array:
	var ground := _Grid.new(height, radius, from.normalized(), to.normalized(), grid)
	ground.left = most if most > 0 else -1
	while true:
		var keys := _search(ground, stretch, tan(steepest))
		if keys.is_empty():
			return PackedVector3Array()
		var clear := true
		for n in keys.size() - 1:
			var a := keys[n]
			var b := keys[n + 1]
			var ai := a / _SPAN - _OFF
			var aj := a % _SPAN - _OFF
			var bi := b / _SPAN - _OFF
			var bj := b % _SPAN - _OFF
			var mid := ground.height((ai + bi) / 2, (aj + bj) / 2)
			if absf(mid - 0.5 * (ground.height(ai, aj) + ground.height(bi, bj))) > FACE_RISE:
				ground.faces[_edge(a, b)] = true
				clear = false
		if clear:
			var out := PackedVector3Array()
			for k in keys:
				out.append(ground.dir(k / _SPAN - _OFF, k % _SPAN - _OFF))
			return out
	return PackedVector3Array()

## One A* over `ground`, past its faces: the keys of the route's points from the
## start to the goal, or none. Runs are read on the flat grid (over a few km,
## within a fraction of a percent of the curve's), the distance still to go
## weighed LEAN times. A step is tried only when it comes off the open list, so
## only the points stepped to are read (and the middles of steps rising over
## FACE_RISE); a point reached shorter after it was stepped from is stepped from
## again, so no route within the stretch is missed for the weighing.
static func _search(ground: _Grid, stretch: float, climb: float) -> PackedInt32Array:
	var half := ground.half
	var straight := ground.origin.angle_to(ground.goal) * ground.radius
	var longest := stretch * straight
	var gi := 2 * roundi(straight / (2.0 * half))
	var goal := _key(gi, 0)
	var g := {}
	var parent := {}
	# The steps on the open list: the point each steps to, from (-1: none) and
	# the walk to it so.
	var to := PackedInt32Array([_key(0, 0)])
	var by := PackedInt32Array([-1])
	var walked := PackedFloat64Array([0.0])
	var open := _Heap.new()
	open.push(LEAN * half * gi, 0)
	while not open.is_empty():
		var e := open.pop()
		var here := to[e]
		var gh := walked[e]
		if gh >= float(g.get(here, INF)):
			continue
		var hi := here / _SPAN - _OFF
		var hj := here % _SPAN - _OFF
		var h := ground.height(hi, hj)
		var from := by[e]
		if from >= 0:
			var fi := from / _SPAN - _OFF
			var fj := from % _SPAN - _OFF
			var hf := ground.height(fi, fj)
			var rise := absf(h - hf)
			if rise > climb * half * (2.8284271 if fi != hi and fj != hj else 2.0):
				continue
			if rise > FACE_RISE and absf(ground.height((fi + hi) / 2, (fj + hj) / 2) - 0.5 * (h + hf)) > FACE_RISE:
				continue
			if not ground.faces.is_empty() and ground.faces.has(_edge(from, here)):
				continue
		if ground.left == 0:
			return PackedInt32Array()
		ground.left -= 1
		g[here] = gh
		parent[here] = from
		if here == goal:
			var keys := PackedInt32Array([goal])
			while parent[keys[-1]] >= 0:
				keys.append(parent[keys[-1]])
			keys.reverse()
			return keys
		for n in 8:
			var ni := hi + _STEP_I[n]
			var nj := hj + _STEP_J[n]
			var next := _key(ni, nj)
			var cost: float = gh + half * _STEP_RUN[n]
			var left := half * Vector2(gi - ni, nj).length()
			if cost + left > longest or cost >= float(g.get(next, INF)):
				continue
			to.append(next)
			by.append(here)
			walked.append(cost)
			open.push(cost + LEAN * left, to.size() - 1)
	return PackedInt32Array()
## The key of the grid point `i`, `j` half cells along and across.
static func _key(i: int, j: int) -> int:
	return (i + _OFF) * _SPAN + (j + _OFF)

## The key of the step between grid points keyed `a` and `b`, either way.
static func _edge(a: int, b: int) -> int:
	return mini(a, b) * (_SPAN * _SPAN) + maxi(a, b)

## A walk's grid: its points by half cells `i` along the great circle from
## `origin` to `goal` and `j` across it, their directions (as far and on the
## same bearing from the origin as on the flat) and their heights, each read
## once; the steps found to cross a face; and how many cells a search may still
## step from (-1: no end).
class _Grid:
	var _height: Callable
	var radius: float
	var origin: Vector3
	var goal: Vector3
	var along: Vector3
	var across: Vector3
	var half: float
	var faces := {}
	var left := -1
	var _heights := {}

	func _init(p_height: Callable, p_radius: float, p_origin: Vector3, p_goal: Vector3, grid: float) -> void:
		_height = p_height
		radius = p_radius
		origin = p_origin
		goal = p_goal
		along = (goal - origin * origin.dot(goal)).normalized()
		across = origin.cross(along)
		half = 0.5 * grid

	func dir(i: int, j: int) -> Vector3:
		if i == 0 and j == 0:
			return origin
		var x := i * half
		var y := j * half
		var m := sqrt(x * x + y * y)
		var a := m / radius
		return (origin * cos(a) + (along * (x / m) + across * (y / m)) * sin(a)).normalized()

	func height(i: int, j: int) -> float:
		var k := PlanReach._key(i, j)
		var h: Variant = _heights.get(k)
		if h == null:
			h = float(_height.call(dir(i, j)))
			_heights[k] = h
		return h

## A binary heap of int items by float keys, least first.
class _Heap:
	var _keys := PackedFloat64Array()
	var _items := PackedInt32Array()

	func is_empty() -> bool:
		return _keys.is_empty()

	func push(key: float, item: int) -> void:
		var k := _keys.size()
		_keys.append(key)
		_items.append(item)
		while k > 0:
			var up := (k - 1) >> 1
			if _keys[up] <= key:
				break
			_keys[k] = _keys[up]
			_items[k] = _items[up]
			k = up
		_keys[k] = key
		_items[k] = item

	func pop() -> int:
		var top := _items[0]
		var last := _keys.size() - 1
		var key := _keys[last]
		var item := _items[last]
		_keys.resize(last)
		_items.resize(last)
		if last == 0:
			return top
		var k := 0
		while true:
			var c := 2 * k + 1
			if c >= last:
				break
			if c + 1 < last and _keys[c + 1] < _keys[c]:
				c += 1
			if _keys[c] >= key:
				break
			_keys[k] = _keys[c]
			_items[k] = _items[c]
			k = c
		_keys[k] = key
		_items[k] = item
		return top
