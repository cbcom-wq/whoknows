class_name GroundTriangles
extends RefCounted

## PlaceField.ground_triangles worked out a piece at a time (the WADIS land plan's
## final review, I2): a wild oasis's green gathers some 10,000 to 27,000 of the
## ground's triangles, a quarter to three quarters of a second of heights on
## WADIS, far too much for one frame. Made with ground_triangles's arguments;
## each step(deadline) works, a grid point or a row at a time, until the clock
## (Time.get_ticks_usec) reaches `deadline`, always at least one piece, and says
## when it is done; `triangles` is then ground_triangles's answer to the bit,
## however the work was cut. Pure: it reads the terrain and makes no node.

## A deadline never reached: step(ALL) works to the end.
const ALL := 1 << 62

enum Stage { GRID, CORNERS, RAISE, INSIDE, OUT, DONE }

## Each a PackedVector3Array of three points, once done (ground_triangles).
var triangles: Array = []

var _terrain: WorldTerrain
var _depth := 0
var _face := 0
var _inverse := Basis.IDENTITY
var _origin := Vector3.ZERO
var _east := 0.0
var _north := 0.0
var _half := Vector2.ZERO
var _coarser := 0
var _qi0 := 0
var _qj0 := 0
var _qi1 := 0
var _qj1 := 0
var _ci0 := 0
var _cj0 := 0
var _w := 0
var _h := 0
var _us := PackedFloat64Array()
var _vs := PackedFloat64Array()
var _grid := PackedVector3Array()
var _raised := PackedVector3Array()
var _corners := PackedVector3Array()
var _inside := PackedByteArray()
var _stage := Stage.GRID
## The coarser level being worked (1 to _coarser), its quad (TerrainChunkData.quad_m_of)
## and the next grid point or row of the stage.
var _level := 1
var _quad := 0.0
var _next := 0

func _init(place: PlaceDesign, terrain: WorldTerrain, east: float, north: float, half: Vector2,
		coarser := 0) -> void:
	_terrain = terrain
	_east = east
	_north = north
	_half = half
	_coarser = coarser
	_depth = CubeSphere.depth_for(terrain.radius)
	var fuv := CubeSphere.face_uv(place.local_dir(east, north, terrain.radius))
	_face = int(fuv.x)
	var last := (1 << _depth) * CubeSphere.QUADS
	var step := 2.0 / last
	var gi := floori((fuv.y + 1.0) / step)
	var gj := floori((fuv.z + 1.0) / step)
	_inverse = place.frame().inverse()
	_origin = PlaceField.origin_of(place, terrain)
	# The rectangle in grid steps: one step along i and along j, in east and
	# north metres, inverted at the rectangle's corners (the grid is near
	# enough even over 100 m).
	var p0 := _grid_corner(gi, gj)
	var di := _grid_corner(gi + 1, gj) - p0
	var dj := _grid_corner(gi, gj + 1) - p0
	var to_grid := Transform2D(Vector2(di.x, -di.z), Vector2(dj.x, -dj.z), Vector2.ZERO).affine_inverse()
	var lo := Vector2(INF, INF)
	var hi := -lo
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var g := to_grid * Vector2(east + sx * half.x - p0.x, north + sy * half.y + p0.z)
			lo = lo.min(g)
			hi = hi.max(g)
	# The quads looked at, and every corner they and their coarser quads need,
	# in one flat grid (a coarser chunk's grid points are every 2nd, 4th... of
	# the finest's).
	var m_most := 1 << coarser
	_qi0 = maxi(gi + floori(lo.x) - 2, 0)
	_qj0 = maxi(gj + floori(lo.y) - 2, 0)
	_qi1 = mini(gi + ceili(hi.x) + 2, last)
	_qj1 = mini(gj + ceili(hi.y) + 2, last)
	_ci0 = floori(float(_qi0) / m_most) * m_most
	_cj0 = floori(float(_qj0) / m_most) * m_most
	_w = mini(ceili(float(_qi1 + 1) / m_most) * m_most, last) - _ci0 + 1
	_h = mini(ceili(float(_qj1 + 1) / m_most) * m_most, last) - _cj0 + 1
	for i in _w:
		_us.append(grid_uv(_depth, _ci0 + i))
	for j in _h:
		_vs.append(grid_uv(_depth, _cj0 + j))
	_grid.resize(_w * _h)

## Works until the clock reaches `deadline` (at least one piece); true when done.
func step(deadline: int) -> bool:
	while _stage != Stage.DONE:
		_piece()
		if Time.get_ticks_usec() >= deadline:
			break
	return _stage == Stage.DONE

## One piece of the work: a grid point's height, or a row.
func _piece() -> void:
	match _stage:
		Stage.GRID:
			var i := _next % _w
			var j := _next / _w
			var d := CubeSphere.direction(_face, _us[i], _vs[j])
			_grid[_next] = _inverse * (d * (_terrain.radius + _terrain.height_at(d)) - _origin)
			_next += 1
			if _next >= _w * _h:
				_raised = _grid.duplicate()
				_corners.resize(_w * _h)
				_start_level(1)
		Stage.CORNERS:
			# The coarser chunks' own corners, every m'th of the finest's, at the
			# detail they are drawn at (a coarser chunk leaves out detail its quads
			# cannot show).
			var m := 1 << _level
			var across := ceili(float(_w) / m)
			var a := (_next % across) * m
			var b := (_next / across) * m
			var d := CubeSphere.direction(_face, _us[a], _vs[b])
			_corners[b * _w + a] = _inverse * (d * (_terrain.radius + _terrain.height_at(d, _quad)) - _origin)
			_next += 1
			if _next >= across * ceili(float(_h) / m):
				_stage = Stage.RAISE
				_next = 0
		Stage.RAISE:
			_raise_row(_next)
			_next += 1
			if _next >= _h:
				_start_level(_level + 1)
		Stage.INSIDE:
			for k in range(_next * _w, (_next + 1) * _w):
				var c := _grid[k]
				_inside[k] = 1 if absf(c.x - _east) <= _half.x and absf(-c.z - _north) <= _half.y else 0
			_next += 1
			if _next >= _h:
				_stage = Stage.OUT
				_next = _qj0 - _cj0
		Stage.OUT:
			var j := _next
			if j < mini(_qj1 - _cj0, _h - 1):
				for i in range(_qi0 - _ci0, mini(_qi1 - _ci0, _w - 1)):
					var k := j * _w + i
					if _inside[k] + _inside[k + 1] + _inside[k + _w] + _inside[k + _w + 1] > 0:
						triangles.append(PackedVector3Array([_raised[k], _raised[k + 1], _raised[k + _w + 1]]))
						triangles.append(PackedVector3Array([_raised[k], _raised[k + _w + 1], _raised[k + _w]]))
			_next += 1
			if _next >= mini(_qj1 - _cj0, _h - 1):
				_stage = Stage.DONE

## Starts coarser level `level`'s corners, or, past the last, the rectangle's test.
func _start_level(level: int) -> void:
	_level = level
	_next = 0
	if level > _coarser:
		_inside.resize(_w * _h)
		_stage = Stage.INSIDE
		return
	_quad = TerrainChunkData.quad_m_of(_terrain, _depth - level)
	_stage = Stage.CORNERS

## Row `j`'s corners raised, where they must be, onto the ground drawn _level
## levels coarser: a coarser quad's diagonal runs along the finest's, so within a
## finest triangle the coarser ground is flat, and a triangle whose corners lie on
## or over it lies on or over it all through.
func _raise_row(j: int) -> void:
	var m := 1 << _level
	var w := _w
	for i in w:
		var a := floori(float(i) / m) * m
		var b := floori(float(j) / m) * m
		if a + m >= w or b + m >= _h:
			continue
		var p := _grid[j * w + i]
		var c00 := _corners[b * w + a]
		var c11 := _corners[(b + m) * w + a + m]
		var other := _corners[b * w + a + m] if i - a >= j - b else _corners[(b + m) * w + a]
		var normal := (c11 - c00).cross(other - c00)
		if absf(normal.y) > 1e-9:
			var y := c00.y - (normal.x * (p.x - c00.x) + normal.z * (p.z - c00.z)) / normal.y
			if y > _raised[j * w + i].y:
				_raised[j * w + i] = Vector3(p.x, y, p.z)

## Grid point `i`, `j` (counted over the whole face) of the finest chunks, in the
## place's frame, worked out as the chunk holding it does: its rect's start plus
## whole steps, at height_at.
func _grid_corner(i: int, j: int) -> Vector3:
	var d := CubeSphere.direction(_face, grid_uv(_depth, i), grid_uv(_depth, j))
	return _inverse * (d * (_terrain.radius + _terrain.height_at(d)) - _origin)

## The face coordinate of finest grid line `i` at `depth`, as its chunk works it out.
static func grid_uv(depth: int, i: int) -> float:
	var n := CubeSphere.QUADS
	var c := clampi(floori(float(i) / n), 0, (1 << depth) - 1)
	var rect := CubeSphere.node_rect(Vector4i(0, depth, c, 0))
	return rect.x + (i - c * n) * (rect.z / n)
