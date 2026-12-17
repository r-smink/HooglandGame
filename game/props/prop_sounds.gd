class_name PropSounds
extends RefCounted
## Makes the short sounds of taken pickups from sine waves.

const RATE: int = 22050
## Start in seconds, length in seconds, pitch in hertz.
const TOOT_NOTES: Array[Vector3] = [Vector3(0.0, 0.11, 587.3), Vector3(0.13, 0.36, 784.0)]
const TOOT_OVERTONES: PackedFloat32Array = [1.0, 0.85, 0.6, 0.45, 0.28, 0.18, 0.1]


static func build_all() -> Dictionary[String, AudioStreamWAV]:
	return {"toot": _toot(), "click": _click()}


static func _toot() -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	samples.resize(ceili(0.5 * RATE))
	for note in TOOT_NOTES:
		var start := floori(note.x * RATE)
		for i in floori(note.y * RATE):
			var time := float(i) / RATE
			var volume := minf(time / 0.015, 1.0) * minf((note.y - time) / 0.06, 1.0)
			# The pitch slides up into the note and then trembles a little.
			var phase := note.z * (time - 0.002 * (1.0 - exp(-time / 0.02))) + 0.05 * sin(TAU * 7.0 * time)
			var value := 0.0
			for k in TOOT_OVERTONES.size():
				# Loud brass sounds brighter.
				value += TOOT_OVERTONES[k] * pow(volume, 1.0 + k * 0.4) * sin(TAU * (k + 1) * phase)
			samples[start + i] += value
	return _to_stream(samples, 0.5)


static func _click() -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	samples.resize(ceili(0.12 * RATE))
	for i in samples.size():
		var time := float(i) / RATE
		samples[i] = minf(time / 0.001, 1.0) * (sin(TAU * 1250.0 * time) * exp(-time / 0.012)
				+ 0.6 * sin(TAU * 620.0 * time) * exp(-time / 0.02))
		if time > 0.045:
			var later := time - 0.045
			samples[i] += 0.7 * minf(later / 0.001, 1.0) * sin(TAU * 1700.0 * later) * exp(-later / 0.01)
	return _to_stream(samples, 0.4)


static func _to_stream(samples: PackedFloat32Array, peak: float) -> AudioStreamWAV:
	var highest := 0.001
	for value in samples:
		highest = maxf(highest, absf(value))
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, roundi(samples[i] / highest * peak * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	return stream
