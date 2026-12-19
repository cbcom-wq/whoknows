extends GutTest

## The siege's run (KrampusState): who is caught outside, who reaches the inn, who falls, and that it is saved.

const A := &"kerzental:hans"
const B := &"kerzental:lena"
const C := &"kerzental:josef"

func _begun() -> KrampusState:
	var s := KrampusState.new()
	s.begin([A, B, C] as Array[StringName])
	return s

func test_it_starts_with_no_siege():
	var s := KrampusState.new()
	assert_false(s.active())
	assert_eq(s.release_wave(), 0, "no wave without a siege")
	assert_false(s.reach(A))
	assert_false(s.fall(A))

func test_a_siege_begins_once():
	var s := _begun()
	assert_true(s.active())
	assert_false(s.begin([A] as Array[StringName]), "not while one runs")
	s.finish()
	assert_false(s.begin([A] as Array[StringName]), "nor when it is done")

func test_waves_count_up():
	var s := _begun()
	assert_eq(s.release_wave(), 1)
	assert_eq(s.release_wave(), 2)
	assert_eq(s.wave, 2)

func test_a_person_is_saved_or_lost_once():
	var s := _begun()
	assert_true(s.is_out(A))
	assert_true(s.reach(A))
	assert_false(s.is_out(A))
	assert_false(s.reach(A), "once")
	assert_false(s.fall(A), "a saved one cannot then fall")
	assert_true(s.fall(B))
	assert_false(s.fall(&"kerzental:rosa"), "someone who was never out is not the siege's to count")
	assert_eq(s.saved, [A] as Array[StringName])
	assert_eq(s.lost, [B] as Array[StringName])
	assert_eq(s.outside, [C] as Array[StringName])

func test_a_reset_forgets_it_all_and_lets_it_begin_again():
	var s := _begun()
	s.release_wave()
	s.reach(A)
	s.reset()
	assert_false(s.active())
	assert_eq(s.wave, 0)
	assert_true(s.outside.is_empty() and s.saved.is_empty() and s.lost.is_empty())
	assert_true(s.begin([B] as Array[StringName]))

func test_a_finished_siege_is_not_reset():
	var s := _begun()
	s.finish()
	s.reset()
	assert_eq(s.siege, KrampusState.Siege.DONE)

func test_it_is_saved():
	var s := _begun()
	s.release_wave()
	s.reach(A)
	s.fall(B)
	var back := KrampusState.from_dict(s.to_dict())
	assert_eq(back.siege, KrampusState.Siege.ACTIVE)
	assert_eq(back.wave, 1)
	assert_eq(back.saved, [A] as Array[StringName])
	assert_eq(back.lost, [B] as Array[StringName])
	assert_eq(back.outside, [C] as Array[StringName])

func test_an_old_save_with_no_part_is_no_siege():
	var s := KrampusState.from_dict({})
	assert_eq(s.siege, KrampusState.Siege.NONE)
	assert_false(s.active())

func test_finishing_saves_whoever_is_still_out():
	var s := _begun()
	s.fall(A)
	s.finish()
	assert_eq(s.saved, [B, C] as Array[StringName], "alive when the last stalker fell")
	assert_eq(s.lost, [A] as Array[StringName])
	assert_true(s.outside.is_empty())

func test_each_try_is_numbered_so_the_dead_of_one_do_not_block_the_next():
	var s := _begun()
	assert_eq(s.attempt, 1)
	s.reset()
	s.begin([A] as Array[StringName])
	assert_eq(s.attempt, 2)
	assert_eq(KrampusState.from_dict(s.to_dict()).attempt, 2)
