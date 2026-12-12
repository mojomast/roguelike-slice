class_name SfxSynth
extends RefCounted
## Tiny procedural synth: builds AudioStreamWAV blips in code so the game has
## sound with zero audio assets. Deterministic (noise uses a fixed seed).
## AudioDirector only uses these when a rendered assets/audio file is missing.

const MIX_RATE := 22050
## One-pole low-pass coefficient (about 4 kHz at MIX_RATE).
const SMOOTH := 0.68


## notes: Array of [start_s, freq_from, freq_to, duration_s]
static func make(notes: Array, wave: String = "square", volume: float = 0.35, noise: float = 0.0) -> AudioStreamWAV:
	var total := 0.0
	for n in notes:
		total = maxf(total, float(n[0]) + float(n[3]))
	var frames := int(total * MIX_RATE) + 1
	var buf := PackedFloat32Array()
	buf.resize(frames)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	for n in notes:
		var start := int(float(n[0]) * MIX_RATE)
		var length := int(float(n[3]) * MIX_RATE)
		var phase := 0.0
		for i in length:
			var t := float(i) / maxf(1.0, length)
			var freq := lerpf(float(n[1]), float(n[2]), t)
			phase += freq / MIX_RATE
			var env := minf(1.0, t * 40.0) * pow(1.0 - t, 1.6)
			var s := _osc(wave, phase)
			if noise > 0.0:
				s = lerpf(s, rng.randf_range(-1.0, 1.0), noise)
			var idx := start + i
			if idx < frames:
				buf[idx] += s * env * volume
	# One-pole low-pass and a soft clip take the fizz off raw squares and saws.
	var lp := 0.0
	var data := PackedByteArray()
	data.resize(frames * 2)
	for i in frames:
		lp += (buf[i] - lp) * SMOOTH
		data.encode_s16(i * 2, int(tanh(lp * 1.2) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = data
	return wav


static func _osc(wave: String, phase: float) -> float:
	var p := fmod(phase, 1.0)
	match wave:
		"sine":
			return sin(p * TAU)
		"saw":
			return p * 2.0 - 1.0
		"tri":
			return 1.0 - 4.0 * absf(p - 0.5)
		_:
			return 1.0 if p < 0.5 else -1.0
