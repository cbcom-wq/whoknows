extends GutTest

## The oasis's beacon (desert world spec §8.2; phase 3 plan, Task 5): one contact
## on the ground at the place, shown only inside its world's well.

var _system: SystemRecipe
var _planet: SystemBody
var _contacts: PlaceContacts

func before_all() -> void:
	RockMesh.warm()
	GroundCover.grass_mesh()
	_system = SystemRecipe.from_seed(1337)
	_planet = _system.body(&"p3")
	_contacts = PlaceContacts.new(_system)

func after_all() -> void:
	_system = null
	_contacts = null

func _oasis() -> PlaceDesign:
	for p in _system.places():
		if p.id == &"oasis":
			return p
	return null

## A point `metres` from p3's centre, on the way to the entry (any side will do).
func _at(metres: float) -> UniversePoint:
	var away := _system.entry().minus(_planet.point).normalized()
	return _planet.point.plus(away * metres)

func test_one_beacon_for_the_oasis() -> void:
	var list := _contacts.contacts(_at(_planet.well_radius - 1.0), 100.0, 0.0)
	assert_eq(list.size(), 1)
	if list.is_empty():
		return
	var c := list[0]
	assert_eq(c.kind, PlaceContacts.KIND)
	assert_eq(c.label, "OASIS")
	assert_eq(c.precision, Contact.EXACT)
	var terrain := WorldTerrain.new(_planet.recipe)
	var ground := _planet.point.plus(_oasis().dir() * (_planet.radius + terrain.height_at(_oasis().dir())))
	assert_lt(absf(c.point.minus(ground).length() - 2.0), 3.0, "within 3 m of the ground")
	assert_eq(_contacts.contact(c.id, _at(0.0), 0.0), c)
	assert_true(String(c.id).begins_with(PlaceContacts.PREFIX))

func test_beacon_only_inside_the_well() -> void:
	var limit := _system.warp_target(&"p3").limit
	assert_eq(_contacts.contacts(_at(limit), 1.0e9, 0.0).size(), 0, "none at the warp limit")
	assert_eq(_contacts.contacts(_at(_planet.well_radius + 1.0), 1.0e9, 0.0).size(), 0, "none just outside the well")
	assert_eq(_contacts.contacts(_at(_planet.well_radius - 1.0), 1.0, 0.0).size(), 1, "one 1 m inside, whatever the range")
	var other := _system.planets()[0] if _system.planets()[0].id != &"p3" else _system.planets()[1]
	assert_eq(_contacts.contacts(other.point, 1.0e9, 0.0).size(), 0, "none in another world's well")

## The HUD marks the beacon from anywhere in the well, not only within the
## marker's 10 km RANGE, and beside the nearest MOST, never in their place: the
## owner flew low over WADIS 40 km off and saw nothing to steer by.
func test_the_hud_marks_the_beacon_from_far_off() -> void:
	var cam := Camera3D.new()
	add_child_autofree(cam)
	cam.current = true
	var universe := Universe.new()
	add_child_autofree(universe)
	var beacon := _contacts.contacts(_at(0.0), 1.0, 0.0)[0]
	var up := beacon.point.minus(_planet.point).normalized()
	var side := up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized()
	## 40 km round the curve from the oasis, 2 km up, looking at it.
	var dir := (up * cos(40000.0 / _planet.radius) + side * sin(40000.0 / _planet.radius)).normalized()
	universe.origin = _planet.point.plus(dir * (_planet.radius + 2000.0))
	universe.set_focus(cam)
	cam.look_at(universe.to_engine(beacon.point), dir)
	var sensors := ShipSensors.new()
	add_child_autofree(sensors)
	sensors.universe = universe
	sensors.add_source(_contacts)
	var marker := ContactMarker.new()
	marker.size = Vector2(1280, 720)
	add_child_autofree(marker)
	marker.set_camera(cam)
	marker.sensors = sensors
	marker.render(VehicleTelemetry.from_state(Basis.IDENTITY, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, true, false, 8.0))
	assert_eq(marker.marks.size(), 1, "the beacon is marked")
	if marker.marks.is_empty():
		return
	var m: Dictionary = marker.marks[0]
	assert_eq(m["kind"], PlaceContacts.KIND)
	assert_eq(m["mode"], VelocityMarker.Mode.ON_FRAME, "ahead, on screen")
	# Straight through, the chord from 2 km up to the beacon 40 km round the
	# curve: 37.9 km on the 27.5 km WADIS (re-pinned 2026-12-04 from 39-42 km,
	# which the 55 km world's chord gave).
	var a := _planet.radius + 2000.0
	var b := beacon.point.minus(_planet.point).length()
	var chord := sqrt(a * a + b * b - 2.0 * a * b * cos(40000.0 / _planet.radius)) / 1000.0
	var km := universe.to_engine(beacon.point).length() / 1000.0
	assert_almost_eq(km, chord, 0.05, "the chord to the beacon 40 km round the curve")
	assert_between(km, 37.0, 39.0, "about 38 km off on the 27.5 km WADIS")
	assert_eq(m["text"], "OASIS %d KM" % roundi(km))

func test_no_beacon_without_one() -> void:
	var plain := SystemRecipe.from_seed(4242, false)
	var planet := plain.planets()[0]
	var design := SystemDesign.from_data({"seed": 4242, "bodies": {str(planet.id): {
		"places": [{"id": "camp", "name": "CAMP", "lat": 10.0, "lon": 20.0, "heading": 0.0, "beacon": false}]}}}, "test")
	var system := SystemRecipe.with_design(4242, design)
	assert_eq(system.places().filter(func(p): return p.generated_layout.is_empty()).size(), 1, "the one designed place; wild oases and groves are generated")
	var none := PlaceContacts.new(system)
	assert_eq(none.contacts(system.body(planet.id).point, 1.0e9, 0.0).size(), 0)

func test_kerzental_has_a_beacon() -> void:
	var place: PlaceDesign = null
	for p in _system.places():
		if p.id == &"kerzental":
			place = p
	assert_not_null(place)
	if place == null:
		return
	assert_true(place.beacon)
	var kindl := _system.body(&"p3.m1")
	var c := _contacts.contact(PlaceContacts.id_of(place), kindl.point, 0.0)
	assert_not_null(c)
	if c == null:
		return
	assert_eq(c.label, "KERZENTAL")
	assert_eq(c.precision, Contact.EXACT)
	var terrain := WorldTerrain.new(kindl.recipe)
	var ground := kindl.point.plus(place.dir() * (kindl.radius + terrain.height_at(place.dir())))
	assert_lt(absf(c.point.minus(ground).length() - 2.0), 3.0, "within 3 m of the ground")
	var labels := []
	for k in _contacts.contacts(kindl.point, 100.0, 0.0):
		labels.append(k.label)
	assert_true(labels.has("KERZENTAL"), str(labels))
