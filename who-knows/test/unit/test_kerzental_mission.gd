extends GutTest

## The mission's stages in Kerzental's state (docs/superpowers/specs/2026-12-17-krampus-design.md §7): the bell
## returned to the mayor, the siege begun, won or lost, and what the mayor says after.

func _lines() -> KerzentalLines:
	return KerzentalLines.from_file(KerzentalLines.PATH)

func _mayor() -> Dictionary:
	return KerzentalCast.person(KerzentalCast.index_of(&"kerzental:rosa"))

func _met() -> KerzentalState:
	var s := KerzentalState.new()
	s.met_mayor = true
	s.mission = &"accepted"
	return s

func test_only_the_mayor_takes_a_bell():
	for n in KerzentalCast.count():
		var takes: Array = KerzentalCast.PEOPLE[n].get("takes", [])
		assert_eq(takes.has(KerzentalState.BELL), KerzentalCast.PEOPLE[n]["id"] == "rosa", KerzentalCast.PEOPLE[n]["name"])

func test_stages_only_move_forward():
	var s := KerzentalState.new()
	assert_true(s.advance(&"accepted"))
	assert_false(s.advance(&"later"), "later does not undo accepted")
	assert_false(s.advance(&"accepted"))
	assert_true(s.apply("mission_accepted") == true)
	assert_eq(s.mission, &"accepted")
	s.apply("mission_later")
	assert_eq(s.mission, &"accepted", "a second thought does not take the mission back")
	assert_true(s.advance(&"siege_won"))
	assert_false(s.advance(&"bell_returned"))

func test_a_stage_a_later_design_adds_counts_as_after_them_all():
	var s := KerzentalState.new()
	s.mission = &"evidence"
	assert_gt(KerzentalState.rank(&"evidence"), KerzentalState.rank(&"siege_won"))
	assert_false(s.advance(&"siege_won"), "the arc never goes back to the siege")
	s.begin_siege()
	assert_eq(s.mission, &"evidence", "and a siege does not begin again")

func test_the_bell_needs_you_to_have_met_her():
	var s := KerzentalState.new()
	assert_false(s.can_return_bell())
	assert_false(s.return_bell())
	assert_true(s.attack)
	s.met_mayor = true
	assert_true(s.can_return_bell())

func test_the_bell_relights_the_town_and_forgives():
	var s := _met()
	s.hostile = true
	s.hits = 4
	assert_true(s.return_bell())
	assert_eq(s.mission, &"bell_returned")
	assert_false(s.attack, "the village thinks it is over")
	assert_false(s.hostile)
	assert_eq(s.hits, 0)
	assert_false(s.can_return_bell(), "one bell is enough")
	assert_false(s.return_bell())

func test_the_siege_begins_only_after_the_bell():
	var s := _met()
	assert_false(s.begin_siege(), "not before the bell")
	s.return_bell()
	assert_true(s.begin_siege())
	assert_eq(s.mission, &"siege")
	assert_true(s.attack, "under attack again, so the bed refuses")
	assert_false(s.begin_siege(), "once")

func test_a_lost_siege_goes_back_and_the_town_relights():
	var s := _met()
	s.return_bell()
	s.begin_siege()
	s.reset_siege()
	assert_eq(s.mission, &"bell_returned")
	assert_false(s.attack)
	assert_true(s.begin_siege(), "you may sleep and try again")

func test_a_won_siege_records_how_it_went():
	var s := _met()
	s.return_bell()
	s.begin_siege()
	s.end_siege(4, 0)
	assert_eq(s.mission, &"siege_won")
	assert_false(s.attack)
	assert_eq(s.rescue(), &"all")
	assert_eq(s.regard, 1, "a clean save earns regard")
	s.reset_siege()
	assert_eq(s.mission, &"siege_won", "a won siege is not reset")

func test_the_rescue_is_all_most_some_or_none():
	var cases := {[4, 0]: &"all", [3, 1]: &"most", [1, 3]: &"some", [2, 2]: &"some", [0, 4]: &"none"}
	for k: Array in cases:
		var s := _met()
		s.return_bell()
		s.begin_siege()
		s.end_siege(k[0], k[1])
		assert_eq(s.rescue(), cases[k], "%d saved, %d lost" % [k[0], k[1]])
	assert_eq(_met().rescue(), &"", "nothing to say before the siege is won")

func test_it_is_saved():
	var s := _met()
	s.return_bell()
	s.begin_siege()
	s.end_siege(3, 1)
	var back := KerzentalState.from_dict(s.to_dict())
	assert_eq(back.mission, &"siege_won")
	assert_eq(back.saved, 3)
	assert_eq(back.lost, 1)
	assert_eq(back.rescue(), &"most")

func test_the_mayor_says_each_stage():
	var s := _met()
	s.return_bell()
	var gave := _lines().pick(_mayor(), s, &"m1", {"gave": "bell"})
	assert_string_contains(" ".join(gave["pages"]), "bed made up", "thanks and sends you to sleep")
	var after := _lines().pick(_mayor(), s, &"m2")
	assert_string_contains(" ".join(after["pages"]), "Sleep", "and again later")
	s.begin_siege()
	var siege := _lines().pick(_mayor(), s, &"m3")
	assert_string_contains(" ".join(siege["pages"]), "still out there")
	var said := {}
	for pair in [[4, 0, "Every one"], [3, 1, "most of us"], [1, 3, "So many gone"], [0, 4, "did not come back"]]:
		var t := _met()
		t.return_bell()
		t.begin_siege()
		t.end_siege(pair[0], pair[1])
		said = _lines().pick(_mayor(), t, &"m4")
		assert_string_contains(" ".join(said["pages"]), pair[2], "%d saved %d lost" % [pair[0], pair[1]])
