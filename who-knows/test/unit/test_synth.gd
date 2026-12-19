extends GutTest

## The game's first sound (docs/superpowers/specs/2026-09-24-airlock-design.md
## §6): every sound synthesized in code, deterministically.

const LENGTHS := {
	&"hatch_motor": 0.9, &"bolt_clunk": 0.3, &"seal_thump": 0.35, &"hiss_out": 2.8, &"steam_in": 2.8,
	&"panel_beep": 0.15, &"warning_chime": 0.5, &"ship_hum": 2.0, &"breath": 4.0, &"thruster_puff": 1.0,
	&"hull_thump": 0.6, &"rcs_puff": 0.25, &"core_hum": 4.0, &"convert": 1.4, &"materialize": 1.8,
	&"charge": 1.0, &"droid_whir": 1.0, &"droid_chirp": 0.14, &"droid_beep": 0.2,
	&"holo_hum": 2.0, &"page": 0.08, &"course_set": 0.3, &"course_clear": 0.3, &"course_arrived": 0.6,
	&"warp_spool": 10.0, &"warp_travel": 4.0, &"warp_drop": 1.6,
	&"light_switch": 0.12,
	&"unfold": 2.0, &"leg_stamp": 0.4, &"drill_hum": 3.0,
	&"hose_draw": 1.0, &"hose_gulp": 0.25,
	&"phaser_thrum": 0.2, &"phaser_heavy": 0.7, &"phaser_whine": 3.0, &"phaser_crack": 0.25,
	&"core_boom": 2.8,
	&"wind": 8.0, &"wind_hull": 8.0,
	&"krampus_bell": 1.4,
}

func test_every_sound_builds_at_its_length():
	assert_eq(Synth.NAMES.size(), LENGTHS.size())
	for sound_name: StringName in Synth.NAMES:
		var s := Synth.build(sound_name)
		assert_not_null(s, sound_name)
		assert_eq(s.format, AudioStreamWAV.FORMAT_16_BITS)
		assert_eq(s.mix_rate, Synth.MIX_RATE)
		assert_false(s.stereo)
		assert_almost_eq(s.get_length(), LENGTHS[sound_name], 0.01, sound_name)

func test_sounds_are_the_same_every_time():
	for sound_name in [&"hiss_out", &"bolt_clunk", &"breath", &"core_hum", &"convert", &"materialize", &"charge", &"hose_draw"]:
		assert_eq(Synth.build(sound_name).data, Synth.build(sound_name).data, sound_name)

func test_every_sound_is_audible_and_never_clips():
	for sound_name: StringName in Synth.NAMES:
		var data := Synth.build(sound_name).data
		var n := data.size() / 2
		var sum := 0.0
		var peak := 0
		for i in n:
			var v := data.decode_s16(i * 2)
			sum += float(v) * float(v)
			peak = maxi(peak, absi(v))
		var rms := sqrt(sum / n) / 32768.0
		assert_gt(rms, 0.01, "%s is audible" % sound_name)
		assert_lt(peak, 32767, "%s never clips" % sound_name)

func test_ambient_sounds_loop():
	for sound_name in Synth.LOOPED:
		var s := Synth.build(sound_name)
		assert_eq(s.loop_mode, AudioStreamWAV.LOOP_FORWARD, sound_name)
		assert_eq(s.loop_end, s.data.size() / 2)
	assert_eq(Synth.build(&"bolt_clunk").loop_mode, AudioStreamWAV.LOOP_DISABLED)

## Quantum energy spec §13: the core hums in a seamless loop; converting and
## making are one-shots at the bay.
func test_the_quantum_sounds():
	assert_true(Synth.LOOPED.has(&"core_hum"))
	for sound_name in [&"convert", &"materialize"]:
		assert_true(Synth.NAMES.has(sound_name))
		assert_eq(Synth.build(sound_name).loop_mode, AudioStreamWAV.LOOP_DISABLED, sound_name)

## Spec §7.3, §13: charging the suit is a tone looped while it charges (its
## player lifts the pitch as the suit fills), seamless across the loop.
func test_the_charge_tone_loops_without_a_seam():
	assert_true(Synth.NAMES.has(&"charge"))
	assert_true(Synth.LOOPED.has(&"charge"))
	var data := Synth.build(&"charge").data
	var n := data.size() / 2
	var last := data.decode_s16((n - 1) * 2)
	var first := data.decode_s16(0)
	var step := absi(data.decode_s16(2) - first)
	assert_lt(absi(first - last), step + 400, "the last sample leads into the first")

## The core's hum sits under the bridge, softer than the ship's own hum.
func test_the_core_hum_is_softer_than_the_ship_hum():
	assert_lt(_peak(&"core_hum"), _peak(&"ship_hum"))

## Bridge computer spec §9: the holo table's shimmer is quieter than the
## core's hum, loops, and the course's notes are one-shots.
func test_the_bridge_computer_sounds():
	assert_true(Synth.LOOPED.has(&"holo_hum"))
	assert_lt(_peak(&"holo_hum"), _peak(&"core_hum"))
	for sound_name in [&"page", &"course_set", &"course_clear", &"course_arrived"]:
		assert_eq(Synth.build(sound_name).loop_mode, AudioStreamWAV.LOOP_DISABLED, sound_name)
	assert_ne(Synth.build(&"course_set").data, Synth.build(&"course_clear").data, "rising, then falling")

func _peak(sound_name: StringName) -> int:
	var data := Synth.build(sound_name).data
	var peak := 0
	for i in data.size() / 2:
		peak = maxi(peak, absi(data.decode_s16(i * 2)))
	return peak

func test_the_cache_hands_out_one_stream_per_sound():
	Synth.warm_up()
	var deadline := Time.get_ticks_msec() + 20000
	while not Synth.is_warm() and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	assert_true(Synth.is_warm())
	assert_same(Synth.sound(&"panel_beep"), Synth.sound(&"panel_beep"))
