class_name SmokingSounds
extends RefCounted
## The quiet sounds of a cigarette, made in code: the lighter, a drag and a cough.

const RATE: int = 22050

static var _cache: Dictionary[String, AudioStreamWAV] = {}


## Two dry clicks of the wheel and a short soft flame.
static func get_lighter() -> AudioStreamWAV:
	return _make("lighter", 0.7, func(time: float, random: RandomNumberGenerator) -> float:
		var value := 0.0
		for start: float in [0.0, 0.16]:
			var age := time - start
			if age >= 0.0 and age < 0.05:
				value += exp(-age * 120.0) * (0.6 * random.randf_range(-1.0, 1.0) + 0.4 * sin(TAU * 3400.0 * age))
		if time > 0.2:
			value += 0.06 * sin(PI * (time - 0.2) / 0.5) * random.randf_range(-1.0, 1.0)
		return value)


## A slow breath in: soft noise that swells and fades.
static func get_inhale() -> AudioStreamWAV:
	var last: Array[float] = [0.0]
	return _make("inhale", 1.1, func(time: float, random: RandomNumberGenerator) -> float:
		# A simple low pass keeps the hiss soft.
		last[0] = lerpf(last[0], random.randf_range(-1.0, 1.0), 0.18)
		return 0.5 * pow(sin(PI * time / 1.1), 2.0) * last[0])


## Three short coughs, each a bit weaker.
static func get_cough() -> AudioStreamWAV:
	var last: Array[float] = [0.0]
	return _make("cough", 1.2, func(time: float, random: RandomNumberGenerator) -> float:
		last[0] = lerpf(last[0], random.randf_range(-1.0, 1.0), 0.35)
		var value := 0.0
		for i in 3:
			var age := time - i * 0.34
			if age >= 0.0 and age < 0.26:
				var burst := exp(-age * 16.0) * (1.0 - 0.22 * i)
				value += burst * (0.75 * last[0] + 0.25 * sin(TAU * (190.0 - 30.0 * i) * age))
		return value * 1.4)


static func _make(id: String, seconds: float, wave: Callable) -> AudioStreamWAV:
	if _cache.has(id):
		return _cache[id]
	var count := roundi(RATE * seconds)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var random := RandomNumberGenerator.new()
	random.seed = hash(id)
	for i in count:
		var value: float = wave.call(float(i) / RATE, random)
		bytes.encode_s16(i * 2, roundi(clampf(value, -1.0, 1.0) * 0.6 * 32767.0))
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = RATE
	sound.data = bytes
	_cache[id] = sound
	return sound
