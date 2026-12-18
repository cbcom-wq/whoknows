extends GutTest

## Kerzental's people, the base (docs/superpowers/specs/2026-12-13-kerzental-people-design.md): the cast
## is whole, each has a model file, and the species and the look they need exist.

func test_the_cast_is_eighteen_with_one_record_each():
	assert_eq(KerzentalCast.count(), 18)
	var ids := {}
	var records := KerzentalCast.records()
	for n in records.size():
		var r: NpcRecord = records[n]
		assert_false(ids.has(r.id), "%s is made twice" % r.id)
		ids[r.id] = true
		assert_eq(KerzentalCast.index_of(r.id), n, "%s finds itself" % r.id)

func test_everyone_has_a_rigged_model_and_a_place_in_the_square():
	for n in KerzentalCast.count():
		var p := KerzentalCast.person(n)
		assert_true(ResourceLoader.exists("res://assets/kerzental_folk/%s.glb" % p["model"]), "%s has a model" % p["name"])
		var at := KerzentalCast.start_of(n)
		assert_lt(at.distance_to(KerzentalCast.TREE), 20.0, "%s starts in the square" % p["name"])

func test_their_species_and_look_exist():
	var catalog := NpcCatalog.load_from_dir()
	var sp := catalog.get_def(KerzentalCast.species_of(&"villager"))
	assert_not_null(sp)
	assert_eq(sp.look, &"kerzental")
	var look := autofree(NpcLooks.build(sp.look, 0.5, false, SpacePalette.UNTINTED, sp.fade)) as Node3D
	assert_true(look is KerzentalLook)

func test_the_look_plays_the_clips_the_cast_asks_for():
	var look := KerzentalLook.new()
	add_child_autofree(look)
	look.build(0.5, Vector2.ZERO)
	look.set_person(KerzentalCast.person(KerzentalCast.index_of(&"kerzental:liesl")))
	assert_not_null(look.player, "the model loaded")
	for clip in [&"Idle_Relaxed", &"Idle_Hips", &"Idle_Talking", &"Idle_FoldArms", &"Yes", &"Consume", &"Walk", &"Walk_Carry", &"Jog_Fwd", &"Hit_Chest", &"Death01"]:
		assert_true(look.player.has_animation(clip), "has %s" % clip)
	for n in KerzentalCast.count():
		var action: StringName = KerzentalCast.PEOPLE[n].get("action", &"")
		assert_true(KerzentalLook.CLIPS.has(action), "%s's action %s has a clip" % [KerzentalCast.PEOPLE[n]["name"], action])

func test_harm_rules_of_the_state_and_species():
	var s := KerzentalState.new()
	s.annoy()
	s.annoy()
	assert_false(s.hostile, "two wounds only annoy")
	s.annoy()
	assert_true(s.hostile, "the third turns the village on you")
	var back := KerzentalState.from_dict(s.to_dict())
	assert_true(back.hostile and back.hits == 3, "and it is saved")
	var catalog := NpcCatalog.load_from_dir()
	assert_gt(catalog.get_def(&"kerzental_key").max_health, catalog.get_def(&"kerzental_villager").max_health)
	assert_gt(catalog.get_def(&"kerzental_child").max_health, 100000.0, "a child cannot be killed")
	for n in KerzentalCast.count():
		assert_true(catalog.has(KerzentalCast.species_of(KerzentalCast.PEOPLE[n]["role"])), "%s has a species" % KerzentalCast.PEOPLE[n]["name"])
