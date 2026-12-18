class_name Synth
extends RefCounted

## Every sound the game has, synthesized in code (docs/superpowers/specs/
## 2026-09-24-airlock-design.md §6): noise, sines, one-pole filters and
## envelopes, from fixed seeds, so the same sound comes out every time. There
## are no sound files. The style is soft and warm, never harsh -- the ear's
## version of the chunky, warm look.
##
## build() makes one sound from scratch. warm_up() builds them all on a worker
## thread when a ship loads; sound() hands out the cached one, or null until it
## is ready, so nothing ever waits on it.

const MIX_RATE := 22050
## The warp's spool, seconds: WarpDrive.SPOOL, kept here so the two scripts do
## not load each other.
const WARP_SPOOL := 10.0
const NAMES: Array[StringName] = [
	&"hatch_motor", &"bolt_clunk", &"seal_thump", &"hiss_out", &"steam_in",
	&"panel_beep", &"warning_chime", &"ship_hum", &"breath", &"thruster_puff", &"hull_thump",
	&"rcs_puff", &"core_hum", &"convert", &"materialize", &"charge", &"droid_whir", &"droid_chirp",
	&"droid_beep", &"holo_hum", &"page", &"course_set", &"course_clear", &"course_arrived",
	&"warp_spool", &"warp_travel", &"warp_drop",
	&"light_switch",
	&"unfold", &"leg_stamp", &"drill_hum",
	&"hose_draw", &"hose_gulp",
	&"phaser_thrum", &"phaser_heavy", &"phaser_whine", &"phaser_crack",
	&"core_boom",
	&"wind", &"wind_hull",
	&"krampus_bell",
]
## Sounds that play as seamless loops.
const LOOPED: Array[StringName] = [&"ship_hum", &"breath", &"thruster_puff", &"core_hum", &"charge", &"droid_whir",
	&"holo_hum", &"warp_travel", &"drill_hum", &"hose_draw",
	&"wind", &"wind_hull"]

static var _cache: Dictionary = {}
static var _mutex := Mutex.new()
static var _warming := false

## Starts building every sound on a worker thread, once.
static func warm_up() -> void:
	_mutex.lock()
	var start := not _warming
	_warming = true
	_mutex.unlock()
	if start:
		WorkerThreadPool.add_task(_build_all)

static func _build_all() -> void:
	for sound_name in NAMES:
		var s := build(sound_name)
		_mutex.lock()
		_cache[sound_name] = s
		_mutex.unlock()

## The cached sound, or null while it is still being built.
static func sound(sound_name: StringName) -> AudioStreamWAV:
	_mutex.lock()
	var s: AudioStreamWAV = _cache.get(sound_name)
	_mutex.unlock()
	return s

static func is_warm() -> bool:
	_mutex.lock()
	var warm := _cache.size() == NAMES.size()
	_mutex.unlock()
	return warm

## Builds `sound_name` from scratch. Pure: the same bytes every time.
static func build(sound_name: StringName) -> AudioStreamWAV:
	var x: PackedFloat32Array
	match sound_name:
		&"hatch_motor":
			x = _hatch_motor()
		&"bolt_clunk":
			x = _bolt_clunk()
		&"light_switch":
			x = _light_switch()
		&"seal_thump":
			x = _seal_thump()
		&"hull_thump":
			x = _hull_thump()
		&"hiss_out":
			x = _hiss_out()
		&"steam_in":
			x = _steam_in()
		&"panel_beep":
			x = _tones([988.0, 1319.0], 0.15, 0.25)
		&"warning_chime":
			x = _tones([660.0, 440.0], 0.5, 0.25)
		&"ship_hum":
			x = _ship_hum()
		&"breath":
			x = _breath()
		&"wind":
			x = _wind()
		&"wind_hull":
			x = _wind_hull()
		&"thruster_puff":
			x = _thruster()
		&"rcs_puff":
			x = _rcs_puff()
		&"core_hum":
			x = _core_hum()
		&"convert":
			x = _convert()
		&"materialize":
			x = _materialize()
		&"charge":
			x = _charge()
		&"droid_whir":
			x = _droid_whir()
		&"droid_chirp":
			x = _tones([880.0, 1175.0], 0.14, 0.35)
		&"droid_beep":
			x = _droid_beep()
		&"holo_hum":
			x = _holo_hum()
		&"page":
			x = _tones([1760.0], 0.08, 0.15)
		&"course_set":
			x = _tones([660.0, 880.0], 0.3, 0.2)
		&"course_clear":
			x = _tones([880.0, 660.0], 0.3, 0.2)
		&"course_arrived":
			x = _tones([1047.0], 0.6, 0.2)
		&"warp_spool":
			x = _warp_spool()
		&"warp_travel":
			x = _warp_travel()
		&"warp_drop":
			x = _warp_drop()
		&"unfold":
			x = _unfold()
		&"leg_stamp":
			x = _leg_stamp()
		&"drill_hum":
			x = _drill_hum()
		&"hose_draw":
			x = _hose_draw()
		&"hose_gulp":
			x = _hose_gulp()
		&"phaser_thrum":
			x = _phaser_thrum()
		&"phaser_heavy":
			x = _phaser_heavy()
		&"phaser_whine":
			x = _phaser_whine()
		&"phaser_crack":
			x = _phaser_crack()
		&"core_boom":
			x = _core_boom()
		&"krampus_bell":
			x = _krampus_bell()
		_:
			push_error("Synth: no sound called %s" % sound_name)
			return null
	return _to_wav(x, LOOPED.has(sound_name))

# --- the sounds -------------------------------------------------------------

## A low whirr that rises a little as the leaves move.
static func _hatch_motor() -> PackedFloat32Array:
	var n := _len(0.9)
	var x := _lowpass(_noise(n, 11), 800.0)
	var phase := 0.0
	for i in n:
		var t := float(i) / MIX_RATE
		var f := lerpf(90.0, 120.0, t / 0.9)
		phase += TAU * f / MIX_RATE
		var tone := sin(phase) + 0.5 * sin(2.0 * phase) + 0.25 * sin(3.0 * phase)
		x[i] = (tone * 0.5 + x[i] * 0.6) * _ramp(t, 0.08, 0.9, 0.15)
	return _gain(_lowpass(x, 1200.0), 0.45)

## A light switch (ship exterior spec §7.3): a short soft click with a low
## knock under it.
static func _light_switch() -> PackedFloat32Array:
	var n := _len(0.12)
	var click := _highpass(_noise(n, 41), 1500.0)
	var x := PackedFloat32Array()
	x.resize(n)
	for i in n:
		var t := float(i) / MIX_RATE
		x[i] = click[i] * exp(-t / 0.003) * 0.6 + sin(TAU * 140.0 * t) * exp(-t / 0.025) * 0.5
	return _gain(x, 0.5)

## A bolt driving home: a dropping thump, a click and a short ring.
static func _bolt_clunk() -> PackedFloat32Array:
	var n := _len(0.3)
	var click := _highpass(_noise(n, 12), 2000.0)
	var x := PackedFloat32Array()
	x.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / MIX_RATE
		phase += TAU * lerpf(90.0, 55.0, minf(t / 0.12, 1.0)) / MIX_RATE
		x[i] = sin(phase) * exp(-t / 0.06) + click[i] * exp(-t / 0.004) * 0.8 \
			+ sin(TAU * 880.0 * t) * exp(-t / 0.05) * 0.15
	return _gain(x, 0.7)

## Leaves meeting: a deep, soft thump.
static func _seal_thump() -> PackedFloat32Array:
	var n := _len(0.35)
	var rumble := _lowpass(_noise(n, 13), 300.0)
	var x := PackedFloat32Array()
	x.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / MIX_RATE
		phase += TAU * lerpf(55.0, 40.0, minf(t / 0.2, 1.0)) / MIX_RATE
		x[i] = sin(phase) * exp(-t / 0.1) + rumble[i] * exp(-t / 0.05) * 2.0
	return _gain(x, 0.75)

## The hull struck: a deep, heavy thump through the structure, with a short
## metallic ring (asteroids spec §7.5).
static func _hull_thump() -> PackedFloat32Array:
	var n := _len(0.6)
	var rumble := _lowpass(_noise(n, 27), 250.0)
	var x := PackedFloat32Array()
	x.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / MIX_RATE
		phase += TAU * lerpf(48.0, 30.0, minf(t / 0.35, 1.0)) / MIX_RATE
		x[i] = sin(phase) * exp(-t / 0.18) + rumble[i] * exp(-t / 0.07) * 2.2 			+ sin(TAU * 173.0 * t) * exp(-t / 0.12) * 0.12
	return _gain(x, 0.8)

## Air going: a hiss whose brightness and loudness fall away with the pressure.
static func _hiss_out() -> PackedFloat32Array:
	var n := _len(2.8)
	var x := _sweep_lowpass(_highpass(_noise(n, 14), 400.0), 7000.0, 900.0)
	for i in n:
		var u := float(i) / n
		x[i] *= minf(u / 0.02, 1.0) * pow(1.0 - u, 1.5)
	return _gain(x, 0.9)

## Air coming: three sharp jets, then a roar that swells as the room fills.
static func _steam_in() -> PackedFloat32Array:
	var n := _len(2.8)
	var jets := _lowpass(_highpass(_noise(n, 15), 1500.0), 8000.0)
	var roar := _sweep_lowpass(_noise(n, 16), 500.0, 5000.0)
	var x := PackedFloat32Array()
	x.resize(n)
	for i in n:
		var t := float(i) / MIX_RATE
		var u := float(i) / n
		var burst := 0.0
		for start in [0.0, 0.28, 0.6]:
			if t >= start:
				burst += minf((t - start) / 0.01, 1.0) * exp(-(t - start) / 0.25)
		var swell := pow(u, 0.7) * _ramp(t, 0.0, 2.8, 0.3)
		x[i] = jets[i] * burst * 0.6 + roar[i] * swell * 1.2
	return _gain(x, 0.75)

## The bridge computer's holo table (bridge computer spec §9): a very soft,
## high shimmer, two close sines beating slowly. Whole cycles of both in 2 s,
## so it loops clean.
static func _holo_hum() -> PackedFloat32Array:
	var n := _len(2.0)
	var x := PackedFloat32Array()
	x.resize(n)
	for i in n:
		var t := float(i) / MIX_RATE
		x[i] = sin(TAU * 1320.0 * t) + sin(TAU * 1321.5 * t)
	return _gain(x, 0.12)

## A small brass bell struck once (a Krampus's belt, docs/superpowers/specs/2026-12-17-krampus-design.md):
## a bell's inharmonic partials, the higher ones dying first, with a tick of strike at the start.
static func _krampus_bell() -> PackedFloat32Array:
	var n := _len(1.4)
	var x := PackedFloat32Array()
	x.resize(n)
	var partials := [[1.0, 1.0, 3.2], [2.76, 0.55, 4.5], [5.4, 0.3, 7.0], [8.93, 0.14, 11.0]]
	for i in n:
		var t := float(i) / MIX_RATE
		var v := 0.0
		for p: Array in partials:
			v += float(p[1]) * sin(TAU * 880.0 * float(p[0]) * t) * exp(-t * float(p[2]))
		x[i] = v * minf(t / 0.002, 1.0)
	return _gain(x, 0.3)

## Soft sine notes one after another over `length` seconds.
static func _tones(freqs: Array, length: float, level: float) -> PackedFloat32Array:
	var n := _len(length)
	var x := PackedFloat32Array()
	x.resize(n)
	var each := length / freqs.size()
	for i in n:
		var t := float(i) / MIX_RATE
		var k := mini(int(t / each), freqs.size() - 1)
		var local := t - k * each
		var f: float = freqs[k]
		x[i] = sin(TAU * f * t) * _ramp(local, 0.008, each, each * 0.6)
	return _gain(x, level)

## The ship's air handling: a low mains hum and a breath of filtered air.
static func _ship_hum() -> PackedFloat32Array:
	var n := _len(2.0)
	var total := n + n / 10
	var air := _lowpass(_noise(total, 17), 400.0)
	var x := PackedFloat32Array()
	x.resize(total)
	for i in total:
		var t := float(i) / MIX_RATE
		x[i] = sin(TAU * 60.0 * t) * 0.3 + sin(TAU * 120.0 * t) * 0.15 + air[i] * 1.2
	return _gain(_loopable(x, n), 0.3)

## Wind through the helmet (desert world spec §6.4; style guide §2.9): white
## noise through a low-pass whose cutoff swings 350-1400 Hz on one 8 s sine,
## so it breathes and always ends where it began.
static func _wind() -> PackedFloat32Array:
	return _gain(_swung_noise(31, 350.0, 120.0), 0.5)

## The same wind heard through the hull: lower, 80-260 Hz, under a 38 Hz
## sine (304 whole cycles in 8 s, so it loops).
static func _wind_hull() -> PackedFloat32Array:
	var n := _len(8.0)
	var x := _swung_noise(32, 80.0, 0.0, 260.0 / 80.0)
	for i in n:
		x[i] += sin(TAU * 38.0 * float(i) / MIX_RATE) * 0.08
	return _gain(x, 0.5)

## 8 s of noise through a one-pole low-pass at `low` * 4^(0.5 + 0.5 sin(TAU t/8))
## Hz (`ratio` replaces 4), high-passed at `high` if above 0, made loopable.
static func _swung_noise(seed_value: int, low: float, high: float, ratio := 4.0) -> PackedFloat32Array:
	var n := _len(8.0)
	var total := n + n / 10
	var src := _noise(total, seed_value)
	var y := PackedFloat32Array()
	y.resize(total)
	var last := 0.0
	for i in total:
		var t := float(i) / MIX_RATE
		var cutoff := low * pow(ratio, 0.5 + 0.5 * sin(TAU * t / 8.0))
		var a := exp(-TAU * cutoff / MIX_RATE)
		last = (1.0 - a) * src[i] + a * last
		y[i] = last
	if high > 0.0:
		y = _highpass(y, high)
	return _loopable(y, n)

## Slow suit breathing: in, a pause, out, a pause.
static func _breath() -> PackedFloat32Array:
	var n := _len(4.0)
	var inhale := _lowpass(_highpass(_noise(n, 18), 150.0), 900.0)
	var exhale := _lowpass(_highpass(_noise(n, 19), 120.0), 600.0)
	var x := PackedFloat32Array()
	x.resize(n)
	for i in n:
		var t := float(i) / MIX_RATE
		var a := sin(PI * clampf(t / 1.4, 0.0, 1.0)) if t < 1.4 else 0.0
		var b := sin(PI * clampf((t - 1.9) / 1.8, 0.0, 1.0)) if t >= 1.9 and t < 3.7 else 0.0
		x[i] = inhale[i] * a * 1.2 + exhale[i] * b * 1.4
	return _gain(x, 0.6)

## The maintenance droid's wheels (NPC foundation spec §14.5): a soft motor
## under a breath of filtered noise, quiet, looping.
static func _droid_whir() -> PackedFloat32Array:
	var n := _len(1.0)
	var total := n + n / 10
	var air := _lowpass(_noise(total, 21), 600.0)
	var x := PackedFloat32Array()
	x.resize(total)
	for i in total:
		var t := float(i) / MIX_RATE
		x[i] = sin(TAU * 140.0 * t) * 0.35 + sin(TAU * 280.0 * t) * 0.1 + air[i] * 1.4
	return _gain(_loopable(x, n), 0.25)

## The droid startled (NPC foundation spec §14.5): two low notes, wobbling.
static func _droid_beep() -> PackedFloat32Array:
	var n := _len(0.2)
	var x := PackedFloat32Array()
	x.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / MIX_RATE
		var f := (520.0 if t < 0.1 else 440.0) * (1.0 + 0.03 * sin(TAU * 7.0 * t))
		phase += TAU * f / MIX_RATE
		var local := fmod(t, 0.1)
		x[i] = sin(phase) * _ramp(local, 0.008, 0.1, 0.06)
	return _gain(x, 0.4)

## A suit thruster: a soft, fluttering band of air.
static func _thruster() -> PackedFloat32Array:
	var n := _len(1.0)
	var total := n + n / 10
	var x := _lowpass(_highpass(_noise(total, 20), 250.0), 2500.0)
	for i in total:
		var t := float(i) / MIX_RATE
		x[i] *= 1.0 + 0.2 * sin(TAU * 7.0 * t)
	return _gain(_loopable(x, n), 0.55)

## An RCS thruster firing, heard aboard (flight controls spec §6.3): a short,
## soft hiss with a rounded tail -- warm, never a crack.
static func _rcs_puff() -> PackedFloat32Array:
	var n := _len(0.25)
	var x := _lowpass(_highpass(_noise(n, 28), 300.0), 3000.0)
	for i in n:
		var t := float(i) / MIX_RATE
		x[i] *= minf(t / 0.012, 1.0) * exp(-t / 0.07)
	return _gain(x, 0.6)

## The quantum core (quantum energy spec §13): two soft sines a hair apart,
## beating slowly, with a quieter octave beating along. Every partial fits a
## whole number of cycles into the loop, so it loops without a seam; softer
## than the ship's hum, so the bridge stays calm. The player lifts its pitch
## while boosting.
static func _core_hum() -> PackedFloat32Array:
	var n := _len(4.0)
	var x := PackedFloat32Array()
	x.resize(n)
	for i in n:
		var t := float(i) / MIX_RATE
		x[i] = sin(TAU * 110.0 * t) + sin(TAU * 110.5 * t) \
			+ 0.3 * (sin(TAU * 220.0 * t) + sin(TAU * 221.0 * t))
	return _gain(x, 0.22)

## The warp spooling (the warp spec §5.1): the core's two beating tones
## climbing two octaves over the ten seconds, and a breath of air rising under
## them.
static func _warp_spool() -> PackedFloat32Array:
	var n := _len(WARP_SPOOL)
	var air := _lowpass(_noise(n, 71), 900.0)
	var x := PackedFloat32Array()
	x.resize(n)
	var a := 0.0
	var b := 0.0
	for i in n:
		var t := float(i) / MIX_RATE
		var f := lerpf(55.0, 220.0, pow(t / WARP_SPOOL, 1.6))
		a += TAU * f / MIX_RATE
		b += TAU * f * 1.006 / MIX_RATE
		x[i] = ((sin(a) + sin(b)) * 0.5 + air[i] * lerpf(0.1, 0.7, t / WARP_SPOOL)) \
			* _ramp(t, 0.5, WARP_SPOOL, 0.3)
	return _gain(x, 0.4)

## At warp: a deep rush of filtered air over a low drone, looped.
static func _warp_travel() -> PackedFloat32Array:
	var n := _len(4.0)
	var over := _len(0.5)
	var rush := _lowpass(_noise(n + over, 73), 420.0)
	var x := PackedFloat32Array()
	x.resize(n + over)
	for i in n + over:
		var t := float(i) / MIX_RATE
		x[i] = rush[i] * 1.6 + 0.35 * sin(TAU * 41.0 * t) + 0.2 * sin(TAU * 61.5 * t)
	return _gain(_loopable(x, n), 0.35)

## Dropping out: a soft deep thump and the rush falling away.
static func _warp_drop() -> PackedFloat32Array:
	var n := _len(1.6)
	var rush := _lowpass(_noise(n, 79), 500.0)
	var x := PackedFloat32Array()
	x.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / MIX_RATE
		phase += TAU * lerpf(70.0, 32.0, minf(t / 0.5, 1.0)) / MIX_RATE
		x[i] = sin(phase) * exp(-t / 0.3) + rush[i] * exp(-t / 0.5) * 1.5
	return _gain(x, 0.6)

## A module unfolding (habitat modules spec §5.3, §8.5): three soft clunks as
## its walls fold up, under a shimmer rising to the end.
static func _unfold() -> PackedFloat32Array:
	var n := _len(2.0)
	var x := PackedFloat32Array()
	x.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / MIX_RATE
		phase += TAU * lerpf(300.0, 900.0, t / 2.0) / MIX_RATE
		x[i] = sin(phase) * 0.15 * minf(t / 1.5, 1.0) * exp(-maxf(t - 1.8, 0.0) / 0.05)
		for k in 3:
			var at := 0.2 + k * 0.6
			if t >= at:
				x[i] += sin(TAU * 70.0 * (t - at)) * exp(-(t - at) / 0.08)
	return _gain(x, 0.6)

## Legs punching into rock: a short, heavy stamp.
static func _leg_stamp() -> PackedFloat32Array:
	var n := _len(0.4)
	var rumble := _lowpass(_noise(n, 31), 300.0)
	var x := PackedFloat32Array()
	x.resize(n)
	for i in n:
		var t := float(i) / MIX_RATE
		x[i] = sin(TAU * 55.0 * t) * exp(-t / 0.1) + rumble[i] * exp(-t / 0.05) * 1.8
	return _gain(x, 0.7)

## A drill working (§6.2, §8.5): a low grinding loop, quieter than the air
## handler. 60 and 90 Hz both fit whole cycles in 3 s; the noise is run on
## past the loop and crossfaded into its start, so there is no seam.
static func _drill_hum() -> PackedFloat32Array:
	var n := _len(3.0)
	var total := n + n / 10
	var grind := _lowpass(_noise(total, 37), 180.0)
	var x := PackedFloat32Array()
	x.resize(total)
	for i in total:
		var t := float(i) / MIX_RATE
		x[i] = sin(TAU * 60.0 * t) * 0.5 + sin(TAU * 90.0 * t) * 0.25 + grind[i] * 1.2
	return _gain(_loopable(x, n), 0.18)

## The hose drawing (quantum energy spec §13): low filtered noise with a soft
## hum under it, looped while suction runs, on the Suit bus.
static func _hose_draw() -> PackedFloat32Array:
	var n := _len(1.0)
	var total := n + n / 10
	var rush := _lowpass(_noise(total, 71), 520.0)
	var x := PackedFloat32Array()
	x.resize(total)
	for i in total:
		var t := float(i) / MIX_RATE
		x[i] = rush[i] * 1.6 + sin(TAU * 140.0 * t) * 0.12
	return _gain(_loopable(x, n), 0.2)

## A swallow (§13): a short falling gulp.
static func _hose_gulp() -> PackedFloat32Array:
	var n := _len(0.25)
	var x := PackedFloat32Array()
	x.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / MIX_RATE
		phase += TAU * lerpf(420.0, 150.0, minf(t / 0.2, 1.0)) / MIX_RATE
		x[i] = sin(phase) * _ramp(t, 0.01, 0.25, 0.08)
	return _gain(x, 0.35)

## A light turret's bolt (ship weapons spec §9.3): a punchy falling thrum with a
## bright crack on its front.
static func _phaser_thrum() -> PackedFloat32Array:
	var n := _len(0.2)
	var crack := _highpass(_noise(n, 71), 1500.0)
	var x := PackedFloat32Array()
	x.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / MIX_RATE
		phase += TAU * lerpf(170.0, 70.0, minf(t / 0.12, 1.0)) / MIX_RATE
		x[i] = sin(phase) * exp(-t / 0.06) + crack[i] * exp(-t / 0.02) * 0.6
	return _gain(x, 0.7)

## The heavy turret's bolt: a deep whump.
static func _phaser_heavy() -> PackedFloat32Array:
	var n := _len(0.7)
	var rumble := _lowpass(_noise(n, 73), 300.0)
	var x := PackedFloat32Array()
	x.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / MIX_RATE
		phase += TAU * lerpf(95.0, 35.0, minf(t / 0.4, 1.0)) / MIX_RATE
		x[i] = sin(phase) * exp(-t / 0.22) + rumble[i] * exp(-t / 0.08) * 1.8
	return _gain(x, 0.9)

## The heavy turret recharging, at the weapons station: a soft rising whine.
static func _phaser_whine() -> PackedFloat32Array:
	var n := _len(3.0)
	var x := PackedFloat32Array()
	x.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / MIX_RATE
		phase += TAU * lerpf(300.0, 900.0, t / 3.0) / MIX_RATE
		x[i] = sin(phase) * _ramp(t, 0.1, 3.0, 0.3) * (0.8 + 0.2 * sin(TAU * 7.0 * t))
	return _gain(x, 0.25)

## A bolt landing, heard outside close by: a short sharp crack.
static func _phaser_crack() -> PackedFloat32Array:
	var n := _len(0.25)
	var crack := _highpass(_noise(n, 79), 900.0)
	var body := _lowpass(_noise(n, 83), 400.0)
	var x := PackedFloat32Array()
	x.resize(n)
	for i in n:
		var t := float(i) / MIX_RATE
		x[i] = crack[i] * exp(-t / 0.015) + body[i] * exp(-t / 0.07) * 1.5
	return _gain(x, 0.6)

## A ship's core going up (hostile ships spec §8.2): a deep boom -- a short
## crack, a sine falling to the bottom of hearing, and a long rumble rolling
## off -- soft-edged, never a bang.
static func _core_boom() -> PackedFloat32Array:
	var n := _len(2.8)
	var crack := _lowpass(_highpass(_noise(n, 89), 600.0), 3000.0)
	var rumble := _lowpass(_noise(n, 97), 180.0)
	var roll := _lowpass(_noise(n, 101), 70.0)
	var x := PackedFloat32Array()
	x.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / MIX_RATE
		phase += TAU * lerpf(58.0, 22.0, minf(t / 1.2, 1.0)) / MIX_RATE
		var onset := minf(t / 0.008, 1.0)
		x[i] = (sin(phase) * exp(-t / 0.55) + crack[i] * exp(-t / 0.03) * 0.5 			+ rumble[i] * exp(-t / 0.35) * 2.4 + roll[i] * _ramp(t, 0.15, 2.8, 1.6) * 3.0) * onset
	return _gain(x, 0.95)

## Converting (spec §13): a rising shimmer -- filtered noise swept up and a
## sine gliding up an octave and more over the convert's 1.2 s -- ending in a
## soft pop as the energy leaves.
static func _convert() -> PackedFloat32Array:
	var n := _len(1.4)
	var shimmer := _sweep_lowpass(_highpass(_noise(n, 29), 400.0), 700.0, 6000.0)
	var x := PackedFloat32Array()
	x.resize(n)
	var phase := 0.0
	var pop_phase := 0.0
	for i in n:
		var t := float(i) / MIX_RATE
		var rise := clampf(t / 1.2, 0.0, 1.0)
		phase += TAU * lerpf(220.0, 660.0, rise * rise) / MIX_RATE
		var swell := _ramp(t, 0.15, 1.2, 0.08) * (0.4 + 0.6 * rise)
		var pop := 0.0
		if t >= 1.18:
			var p := t - 1.18
			pop_phase += TAU * lerpf(520.0, 260.0, minf(p / 0.05, 1.0)) / MIX_RATE
			pop = sin(pop_phase) * minf(p / 0.004, 1.0) * exp(-p / 0.045)
		x[i] = (shimmer[i] * 0.5 + sin(phase) * 0.35) * swell + pop * 0.8
	return _gain(x, 0.5)

## Making (spec §13): the convert's shimmer falling -- noise swept down, a
## sine gliding down -- over the make's 1.5 s, ending in a soft thump as the
## item arrives.
static func _materialize() -> PackedFloat32Array:
	var n := _len(1.8)
	var shimmer := _sweep_lowpass(_highpass(_noise(n, 30), 300.0), 6000.0, 600.0)
	var rumble := _lowpass(_noise(n, 31), 250.0)
	var x := PackedFloat32Array()
	x.resize(n)
	var phase := 0.0
	var thump_phase := 0.0
	for i in n:
		var t := float(i) / MIX_RATE
		var fall := clampf(t / 1.5, 0.0, 1.0)
		phase += TAU * lerpf(660.0, 220.0, sqrt(fall)) / MIX_RATE
		var swell := _ramp(t, 0.1, 1.5, 0.1)
		var thump := 0.0
		if t >= 1.46:
			var p := t - 1.46
			thump_phase += TAU * lerpf(90.0, 50.0, minf(p / 0.15, 1.0)) / MIX_RATE
			thump = sin(thump_phase) * minf(p / 0.006, 1.0) * exp(-p / 0.09) + rumble[i] * exp(-p / 0.04) * 1.5
		x[i] = (shimmer[i] * 0.5 + sin(phase) * 0.35) * swell + thump * 0.9
	return _gain(x, 0.55)

## Charging the suit (spec §7.3, §13): a soft tone, a fifth with a faint
## octave, shimmering gently, looped while the charge runs. It rises because
## the plate's player lifts its pitch as the suit fills. Every partial and
## the shimmer fit a whole number of cycles into the loop, so it has no seam.
static func _charge() -> PackedFloat32Array:
	var n := _len(1.0)
	var x := PackedFloat32Array()
	x.resize(n)
	for i in n:
		var t := float(i) / MIX_RATE
		var shimmer := 1.0 + 0.25 * sin(TAU * 6.0 * t)
		x[i] = (sin(TAU * 330.0 * t) + 0.6 * sin(TAU * 495.0 * t) + 0.15 * sin(TAU * 660.0 * t)) * shimmer
	return _gain(x, 0.3)

# --- building blocks ----------------------------------------------------------

static func _len(seconds: float) -> int:
	return int(round(seconds * MIX_RATE))

## White noise in [-1, 1] from a fixed seed.
static func _noise(n: int, seed_value: int) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var x := PackedFloat32Array()
	x.resize(n)
	for i in n:
		x[i] = rng.randf_range(-1.0, 1.0)
	return x

static func _lowpass(x: PackedFloat32Array, cutoff: float) -> PackedFloat32Array:
	var a := exp(-TAU * cutoff / MIX_RATE)
	var y := PackedFloat32Array()
	y.resize(x.size())
	var last := 0.0
	for i in x.size():
		last = (1.0 - a) * x[i] + a * last
		y[i] = last
	return y

static func _highpass(x: PackedFloat32Array, cutoff: float) -> PackedFloat32Array:
	var low := _lowpass(x, cutoff)
	for i in x.size():
		low[i] = x[i] - low[i]
	return low

## A lowpass whose cutoff glides exponentially from `from` to `to` Hz.
static func _sweep_lowpass(x: PackedFloat32Array, from: float, to: float) -> PackedFloat32Array:
	var y := PackedFloat32Array()
	y.resize(x.size())
	var last := 0.0
	var n := x.size()
	for i in n:
		var cutoff := from * pow(to / from, float(i) / n)
		var a := exp(-TAU * cutoff / MIX_RATE)
		last = (1.0 - a) * x[i] + a * last
		y[i] = last
	return y

## 0 -> 1 over `attack`, holding to `length - release`, then back to 0.
static func _ramp(t: float, attack: float, length: float, release: float) -> float:
	var up := 1.0 if attack <= 0.0 else minf(t / attack, 1.0)
	var down := clampf((length - t) / release, 0.0, 1.0)
	return up * down

## Scales `x` so its loudest sample is `peak`.
static func _gain(x: PackedFloat32Array, peak: float) -> PackedFloat32Array:
	var most := 0.0
	for v in x:
		most = maxf(most, absf(v))
	if most <= 0.0:
		return x
	var k := peak / most
	for i in x.size():
		x[i] *= k
	return x

## The first `n` samples of `x`, looping without a seam: `x` runs on past `n`,
## and that overrun is crossfaded into the start, so the loop's last sample
## leads straight into its first.
static func _loopable(x: PackedFloat32Array, n: int) -> PackedFloat32Array:
	var fade := x.size() - n
	var y := x.slice(0, n)
	for i in fade:
		var w := float(i) / fade
		y[i] = x[i] * w + x[n + i] * (1.0 - w)
	return y

static func _to_wav(x: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(x.size() * 2)
	for i in x.size():
		data.encode_s16(i * 2, int(clampf(x[i], -1.0, 1.0) * 32766.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = MIX_RATE
	s.stereo = false
	s.data = data
	if loop:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = x.size()
	return s
