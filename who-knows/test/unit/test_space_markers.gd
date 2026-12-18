extends GutTest

## The owner's rule (2026-12-17): on a world, the HUD marks nothing in space. The bodies, the belts' clusters and a
## course to one of them show only out of every world's well, and near Kindl only once its far bodies are back
## (SunClock.far_fade). A course to a place on the world, and contacts like ships, are not space objects: they stay.

const KINDL := &"p3.m1"

class FakePlaces extends RefCounted:
	var list: Array[Contact] = []
	func contacts(_focus: UniversePoint, _range_m: float, _time: float) -> Array[Contact]:
		return list
	func contact(id: StringName, _focus: UniversePoint, _time: float) -> Contact:
		for c in list:
			if c.id == id:
				return c
		return null

var _system: SystemRecipe
var _cam: Camera3D
var _universe: Universe
var _sensors: ShipSensors
var _bodies: BodyContacts
var _marker: BodyMarker
var _course: CourseMarker

func before_each():
	SunClock.clear()
	_system = SystemRecipe.from_seed(1337)
	_cam = Camera3D.new()
	add_child_autofree(_cam)
	_cam.current = true
	_universe = Universe.new()
	add_child_autofree(_universe)
	_universe.set_focus(_cam)
	_sensors = ShipSensors.new()
	add_child_autofree(_sensors)
	_sensors.universe = _universe
	_bodies = BodyContacts.new(_system)
	_sensors.add_source(_bodies)
	_marker = BodyMarker.new()
	_marker.size = Vector2(1280, 720)
	add_child_autofree(_marker)
	_marker.set_camera(_cam)
	_marker.sensors = _sensors
	_course = CourseMarker.new()
	_course.size = Vector2(1280, 720)
	add_child_autofree(_course)
	_course.set_camera(_cam)
	_course.bind(_sensors)

func after_each():
	SunClock.clear()

func _telemetry() -> VehicleTelemetry:
	return VehicleTelemetry.from_state(Basis.IDENTITY, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, true, false, 8.0)

## The camera at `at`, looking at WADIS.
func _stand(at: UniversePoint) -> void:
	_universe.origin = at
	_cam.global_position = Vector3.ZERO
	var to := _system.body(&"p3").point.minus(at).normalized()
	_cam.look_at(to * 100.0, Vector3.UP if absf(to.y) < 0.9 else Vector3.RIGHT)

## `h` metres over Kindl's sphere, on the side facing WADIS (WADIS overhead); `away` the far side, out of WADIS's
## well (109 km across from its centre, Kindl 180 km off).
func _over_kindl(h: float, away := false) -> UniversePoint:
	var k := _system.body(KINDL)
	var to_wadis := _system.body(&"p3").point.minus(k.point).normalized()
	return k.point.plus(to_wadis * (k.radius + h) * (-1.0 if away else 1.0))

func test_in_space_the_bodies_are_marked():
	var k := _system.body(KINDL)
	_stand(_over_kindl(SunClock.MERGE_TO + 20000.0, true))
	assert_false(_bodies.out_of_sight(_universe.to_universe(_cam.global_position)))
	_marker.render(_telemetry())
	var ids := _marker.marks.map(func(m: Dictionary) -> StringName: return m["id"])
	assert_has(ids, BodyContacts.id_of(_system.body(&"p3")), "WADIS is marked out in space")
	assert_gt(k.radius, 0.0)

func test_on_a_world_nothing_in_space_is_marked():
	_stand(_over_kindl(2.0))
	assert_true(_bodies.out_of_sight(_universe.to_universe(_cam.global_position)), "on Kindl's ground")
	_marker.render(_telemetry())
	assert_eq(_marker.marks.size(), 0, "no body, moon or cluster marked from a world's ground")

func test_on_a_world_with_no_clock_too():
	var w := _system.body(&"p3")
	var up := _system.body(KINDL).point.minus(w.point).normalized()
	_universe.origin = w.point.plus(up * (w.radius + 5000.0))
	_cam.global_position = Vector3.ZERO
	_cam.look_at(up * 100.0, Vector3.RIGHT)
	assert_true(_bodies.out_of_sight(_universe.to_universe(_cam.global_position)), "inside WADIS's well")
	_marker.render(_telemetry())
	assert_eq(_marker.marks.size(), 0, "Kindl is not marked from WADIS")

func test_near_kindl_the_marks_wait_for_the_far_bodies():
	SunClock.set_angle(KINDL, PI)
	var k := _system.body(KINDL)
	var past_well := k.well_radius - k.radius + 1000.0
	var at := _over_kindl(past_well, true)
	assert_lt(SunClock.far_fade(_system, at), 1.0)
	assert_true(_bodies.out_of_sight(at), "out of the well but the far bodies are still hidden")
	assert_false(_bodies.out_of_sight(_over_kindl(SunClock.MERGE_TO + 1.0, true)), "back with them")

func test_a_course_to_a_world_hides_on_a_world_and_one_to_a_place_stays():
	_stand(_over_kindl(2.0))
	_sensors.set_course(BodyContacts.id_of(_system.body(&"p3")))
	_course.render(_telemetry())
	assert_false(_course.shown, "a course to WADIS is not marked from Kindl's ground")
	_stand(_over_kindl(SunClock.MERGE_TO + 20000.0, true))
	_course.render(_telemetry())
	assert_true(_course.shown, "out in space it is")
	# A beacon on Kindl, ahead of the camera standing on Kindl.
	_stand(_over_kindl(2.0))
	var places := FakePlaces.new()
	var c := Contact.new()
	c.id = &"place:landing"
	c.kind = PlaceContacts.KIND
	c.label = "KINDL LANDING"
	c.point = _universe.to_universe(-_cam.global_basis.z * 500.0)
	c.precision = Contact.EXACT
	places.list = [c]
	_sensors.add_source(places)
	_sensors.set_course(&"place:landing")
	_course.render(_telemetry())
	assert_true(_course.shown, "a course to a place on the world stays")
