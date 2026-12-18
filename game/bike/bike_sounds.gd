class_name BikeSounds
extends RefCounted
## The quiet sounds of a bicycle, made in code: the ticking chain, the bell, a rattling mudguard, the motor of an electric bike and the repair.

const RATE: int = 22050

static var _cache: Dictionary[String, AudioStreamWAV] = {}


## One second of soft ticks of the freewheel, loops.
static func get_ticking() -> AudioStreamWAV:
	return _make("ticking", true, 1.0, func(time: float, random: RandomNumberGenerator) -> float:
		var phase := fposmod(time * 14.0, 1.0)
		return exp(-phase * 30.0) * (0.6 * sin(TAU * 3100.0 * time) + 0.4 * random.randf_range(-1.0, 1.0)))


## Tring-tring: two strokes of a bell with a quick trill.
static func get_bell() -> AudioStreamWAV:
	return _make("bell", false, 1.1, func(time: float, _random: RandomNumberGenerator) -> float:
		var value := 0.0
		for start: float in [0.0, 0.3]:
			var age := time - start
			if age < 0.0:
				continue
			var trill := 0.6 + 0.4 * absf(sin(TAU * 13.0 * age)) if age < 0.22 else 1.0
			var tone := sin(TAU * 2350.0 * age) + 0.55 * sin(TAU * 5420.0 * age) + 0.3 * sin(TAU * 3890.0 * age)
			value += tone * trill * exp(-age * 5.5) * 0.4
		return value)


## One second of a loose mudguard: uneven metal knocks, loops.
static func get_rattle() -> AudioStreamWAV:
	var knocks: Array[float] = [0.0, 0.13, 0.22, 0.41, 0.52, 0.71, 0.78, 0.9]
	return _make("rattle", true, 1.0, func(time: float, random: RandomNumberGenerator) -> float:
		var value := 0.0
		for i in knocks.size():
			var age := time - knocks[i]
			if age >= 0.0 and age < 0.09:
				var strength := 0.5 + 0.5 * float((i * 7) % 4) / 3.0
				value += strength * exp(-age * 55.0) * (
						0.5 * sin(TAU * (640.0 + 90.0 * (i % 3)) * age) + 0.5 * random.randf_range(-1.0, 1.0))
		return value)


## One second of the soft hum of a motor in the wheel, loops. Every tone fits a whole number of times.
static func get_motor() -> AudioStreamWAV:
	return _make("motor", true, 1.0, func(time: float, _random: RandomNumberGenerator) -> float:
		var waver := 1.0 + 0.08 * sin(TAU * 7.0 * time)
		return waver * (0.3 * sin(TAU * 190.0 * time) + 0.14 * sin(TAU * 380.0 * time) + 0.07 * sin(TAU * 570.0 * time)
				+ 0.04 * sin(TAU * 1140.0 * time)))


## Three seconds of work on a bike: a ratchet, a few taps of a hammer and a pump.
static func get_tinkering() -> AudioStreamWAV:
	return _make("tinkering", false, 3.0, func(time: float, random: RandomNumberGenerator) -> float:
		var value := 0.0
		# Ratchet in two bursts.
		if time < 0.7 or (time > 1.5 and time < 2.0):
			var phase := fposmod(time * 22.0, 1.0)
			value += 0.5 * exp(-phase * 14.0) * (0.5 * sin(TAU * 1800.0 * time) + 0.5 * random.randf_range(-1.0, 1.0))
		for tap: float in [0.85, 1.05, 1.25]:
			var age := time - tap
			if age >= 0.0:
				value += 0.7 * exp(-age * 22.0) * (sin(TAU * 1250.0 * age) + 0.4 * sin(TAU * 2930.0 * age))
		# Three strokes of the pump.
		if time > 2.1:
			var stroke := fposmod((time - 2.1) / 0.3, 1.0)
			value += 0.35 * sin(PI * stroke) * random.randf_range(-1.0, 1.0) * (1.0 if stroke < 0.6 else 0.2)
		return value)


static func _make(id: String, is_loop: bool, seconds: float, wave: Callable) -> AudioStreamWAV:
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
	if is_loop:
		sound.loop_mode = AudioStreamWAV.LOOP_FORWARD
		sound.loop_end = count
	sound.data = bytes
	_cache[id] = sound
	return sound
