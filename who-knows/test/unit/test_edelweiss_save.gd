extends GutTest

## What is picked of Kindl's edelweiss is saved as the time each flower has left (EdelweissField.to_dict).

func _field() -> EdelweissField:
	var f := EdelweissField.new()
	add_child_autofree(f)
	return f

func test_nothing_picked_saves_nothing():
	assert_eq(_field().to_dict(), {})

func test_a_picked_flower_keeps_the_time_it_has_left():
	var f := _field()
	f.from_dict({"a": 250.0})
	assert_eq(f.picked_count(), 1)
	assert_almost_eq(float(f.to_dict()["a"]), 250.0, 0.001)

func test_the_clock_running_wears_the_time_down():
	var f := _field()
	f.from_dict({"a": 250.0})
	f._clock += 100.0
	assert_almost_eq(float(f.to_dict()["a"]), 150.0, 0.001)
	f._clock += 200.0
	assert_false(f.to_dict().has("a"), "a flower past its time is not saved")

func test_odd_data_is_dropped_and_a_long_wait_is_capped():
	var f := _field()
	f.from_dict({"a": "soon", "b": -3.0, "c": 99999.0})
	assert_eq(f.picked_count(), 1)
	assert_almost_eq(float(f.to_dict()["c"]), EdelweissField.REGROW, 0.001)

func test_the_round_trip_is_the_same():
	var f := _field()
	f.from_dict({"a": 10.0, "b": 590.0})
	var g := _field()
	g.from_dict(f.to_dict())
	assert_eq(g.to_dict(), f.to_dict())
