extends GutTest
## Kerzental's palette (the Kindl village): the bulbs are saturated, and the
## plaster picker always lands on one of the six wall colours.

func test_bulbs_are_seven_saturated_colours() -> void:
	assert_eq(KerzentalPalette.BULBS.size(), 7)
	for c in KerzentalPalette.BULBS:
		assert_gt((c as Color).s, 0.6, "bulb %s is saturated" % [c])


func test_plaster_picks_from_the_six() -> void:
	assert_eq(KerzentalPalette.PLASTER.size(), 6)
	for i in 21:
		var v := float(i) / 20.0
		assert_true(KerzentalPalette.PLASTER.has(KerzentalPalette.plaster(v)), "variety %s" % v)
	assert_true(KerzentalPalette.PLASTER.has(KerzentalPalette.plaster(-0.5)))
	assert_true(KerzentalPalette.PLASTER.has(KerzentalPalette.plaster(3.0)))
