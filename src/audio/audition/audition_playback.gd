class_name AuditionPlayback
extends RefCounted
## Dev scene playback uses authored durations and the admitted segments, not
## the fixed-duration diagnostic replay in AuditionPlan.run().

const RATE := 44100


static func plan(events: Array[Dictionary], duration: float) -> Dictionary:
	var lengths := {}
	for file: Dictionary in WeaponAudioProfile.MANIFEST.data.files:
		lengths[file.file] = float(file.duration)
	var budget := VoiceBudgetProbe.TrackedBudget.new()
	var slots: Array[Array] = []
	for i in VoiceBudget.DEFAULT_MAX_VOICES:
		slots.append([])
	var voices := {}
	var denied := 0
	var coalesced := 0
	for event in events:
		var filename := "%s__%s__v%d.wav" % [event.recipe, event.layer, event.variation]
		var key := "%s:%s" % [event.recipe, event.layer]
		var now := float(event.t)
		var length := float(lengths[filename])
		var decision := budget.request(key, event.tier, now, key, length)
		if not decision.play:
			if decision.coalesced_count > 0:
				coalesced += 1
			else:
				denied += 1
			continue
		var victim: Dictionary = voices.get(decision.steal_voice_id, {})
		var slot := -1
		if not victim.is_empty():
			slot = int(victim.slot)
			victim.fade = now
			victim.end = now if victim.start > now else minf(victim.end, now + SfxMix.STEAL_FADE_S)
		var earliest := INF
		for i in slots.size():
			while not slots[i].is_empty() and slots[i][0].end <= now:
				slots[i].pop_front()
			if not victim.is_empty():
				continue
			var available := now if slots[i].is_empty() else float(slots[i].back().end)
			if available < earliest:
				earliest = available
				slot = i
		var start := now
		for prior: Dictionary in slots[slot]:
			start = maxf(start, prior.end)
		var segment := {"file": filename, "slot": slot, "start": start,
			"end": start + length, "fade": INF, "gain": event.gain}
		slots[slot].append(segment)
		voices[decision.voice_id] = segment
	var windows: Array[int] = []
	var peak := 0
	for i in ceili(duration / AuditionPlan.WINDOW_S):
		var t := float(i + 1) * AuditionPlan.WINDOW_S
		var count := 0
		for voice: Dictionary in voices.values():
			if voice.start <= t and t < voice.end:
				count += 1
		peak = maxi(peak, count)
		windows.append(count)
	return {"segments": voices.values(), "voices_per_window": windows, "max_voices": peak,
		"duration": duration, "played": voices.size(), "coalesced": coalesced, "denied": denied}


## One sample-accurate preview stream. Never fire rejected layers or ask the
## frame clock to retrigger a player several times in the same frame.
static func render(report: Dictionary, directory: String) -> AudioStreamWAV:
	var mix := PackedFloat64Array()
	mix.resize(roundi(report.duration * RATE))
	var cache := {}
	for segment: Dictionary in report.segments:
		if segment.end <= segment.start:
			continue
		if not cache.has(segment.file):
			var stream := AudioStreamWAV.load_from_file(directory.path_join(segment.file))
			if stream == null or stream.mix_rate != RATE or stream.stereo or stream.format != AudioStreamWAV.FORMAT_16_BITS:
				return null
			cache[segment.file] = stream.data
		var samples: PackedByteArray = cache[segment.file]
		var start := roundi(segment.start * RATE)
		var end := mini(mix.size(), roundi(segment.end * RATE))
		end = mini(end, start + (samples.size() >> 1))
		for i in range(start, end):
			var gain := float(segment.gain)
			var t := float(i) / RATE
			if t >= segment.fade:
				gain *= clampf((segment.end - t) / maxf(segment.end - segment.fade, 1e-9), 0.0, 1.0)
			mix[i] += float(samples.decode_s16((i - start) * 2)) * gain
	return _master(mix, report)


static func _master(mix: PackedFloat64Array, report: Dictionary) -> AudioStreamWAV:
	var loudness: Dictionary = WeaponAudioProfile.MANIFEST.data.loudness
	var ceiling := floorf(db_to_linear(loudness.peak_dbfs) * 32767.0)
	var alpha := 1.0 - exp(-1000.0 / (RATE * loudness.limiter_release_ms))
	var gain := 1.0
	var peak := 0.0
	var clipped := 0
	var pcm := PackedByteArray()
	pcm.resize(mix.size() * 2)
	for i in mix.size():
		var magnitude := absf(mix[i])
		if magnitude > 32768.0:
			clipped += 1
		var needed := ceiling / magnitude if magnitude > ceiling else 1.0
		gain = minf(needed, gain + (1.0 - gain) * alpha)
		var sample := roundi(mix[i] * gain)
		peak = maxf(peak, absf(sample))
		pcm.encode_s16(i * 2, sample)
	report.peak = peak / 32768.0
	report.raw_clips = clipped
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = pcm
	return stream
