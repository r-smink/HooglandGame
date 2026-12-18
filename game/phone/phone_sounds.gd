class_name PhoneSounds
extends RefCounted
## The soft sounds of the phone, made in code: the ping of a notification and the tick of taking it out.

const RATE: int = 22050

static var _cache: Dictionary[String, AudioStreamWAV] = {}


## Two soft rising notes, like a marimba.
static func get_ping() -> AudioStreamWAV:
	return _make("ping", 0.75, func(time: float) -> float:
		var value := 0.0
		var notes: Array[float] = [783.99, 1174.66]
		for i in notes.size():
			var age := time - i * 0.14
			if age >= 0.0:
				var attack := minf(age * 250.0, 1.0)
				value += attack * exp(-age * 7.5) * (sin(TAU * notes[i] * age) + 0.25 * sin(TAU * notes[i] * 2.0 * age))
		return value * 0.45)


## A short soft tick for taking the phone out and putting it away.
static func get_tick() -> AudioStreamWAV:
	return _make("tick", 0.12, func(time: float) -> float:
		return minf(time * 600.0, 1.0) * exp(-time * 55.0) * sin(TAU * (520.0 + 900.0 * time) * time) * 0.5)


static func _make(id: String, seconds: float, wave: Callable) -> AudioStreamWAV:
	if _cache.has(id):
		return _cache[id]
	var count := roundi(RATE * seconds)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for i in count:
		var value: float = wave.call(float(i) / RATE)
		# Fades to silence, so it ends without a tick.
		value *= minf((count - i) / (RATE * 0.03), 1.0)
		bytes.encode_s16(i * 2, roundi(clampf(value, -1.0, 1.0) * 32767.0))
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = RATE
	sound.data = bytes
	_cache[id] = sound
	return sound
