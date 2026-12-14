extends GutTest

## What Kerzental's people say (data/kerzental/lines.json, KerzentalLines): every line is someone's, every
## `then` is real, everyone has something to say in each state, and the Bürgermeisterin's story leads to the mission.

func _lines() -> KerzentalLines:
	return KerzentalLines.from_file(KerzentalLines.PATH)

func _person(id: String) -> Dictionary:
	return KerzentalCast.person(KerzentalCast.index_of(StringName("kerzental:" + id)))

func test_every_line_is_someones_and_every_then_is_real():
	var names := []
	for p in KerzentalCast.PEOPLE:
		names.append(p["name"])
	var roles := ["@key", "@villager", "@child", "@visitor"]
	var probe := KerzentalState.new()
	for line: Dictionary in _lines().lines:
		var who := str(line["who"])
		assert_true(who == "*" or who in roles or who in names, "%s is not anyone" % who)
		var thens := [str(line.get("then", ""))]
		for a: Dictionary in (line.get("choice", {}) as Dictionary).get("answers", []):
			thens.append(str(a.get("then", "")))
		for t: String in thens:
			assert_true(t == "" or probe.apply(t), "%s: no such effect %s" % [who, t])

func test_everyone_has_something_to_say_in_each_state():
	for attack in [true, false]:
		for n in KerzentalCast.count():
			var s := KerzentalState.new()
			s.attack = attack
			var said := _lines().pick(KerzentalCast.person(n), s, StringName("who%d" % n))
			assert_false(said.is_empty(), "%s says nothing (attack %s)" % [KerzentalCast.PEOPLE[n]["name"], attack])

func test_the_mayors_story_hands_off_the_mission():
	var s := KerzentalState.new()
	var said := _lines().pick(_person("rosa"), s, &"kerzental:rosa")
	assert_eq((said["choice"]["answers"] as Array).size(), 2, "she ends on a choice")
	assert_eq(said["then"], "met_mayor")
	s.apply(said["then"])
	s.apply((said["choice"]["answers"] as Array)[0]["then"])
	assert_eq(s.mission, &"accepted")
	var again := _lines().pick(_person("rosa"), s, &"kerzental:rosa")
	assert_true((again["choice"] as Dictionary).is_empty(), "once told, she only reminds you")

func test_turned_on_you_they_will_not_look_at_you():
	var s := KerzentalState.new()
	s.hostile = true
	for n in KerzentalCast.count():
		assert_eq(_lines().pick(KerzentalCast.person(n), s, &"x")["pages"], ["They will not look at you."])

func test_what_they_heard_and_the_mission_are_saved():
	var s := KerzentalState.new()
	s.apply("met_mayor")
	s.apply("mission_accepted")
	s.heard_from(&"kerzental:rosa")
	var back := KerzentalState.from_dict(s.to_dict())
	assert_true(back.met_mayor)
	assert_eq(back.mission, &"accepted")
	assert_eq(back.heard_from(&"kerzental:rosa"), 1)
