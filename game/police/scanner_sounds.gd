class_name ScannerSounds
extends RefCounted
## The small sounds of the police scanner and the hack, made in code.

const RATE: int = 22050

static var _cache: Dictionary[String, AudioStreamWAV] = {}


## A soft click and a breath of static: somebody presses the button of a radio.
static func get_click() -> AudioStreamWAV:
	return _make("click", 0.32, func(time: float, random: RandomNumberGenerator) -> float:
		var click := exp(-time * 260.0) * sin(TAU * 1500.0 * time)
		var hiss := random.randf_range(-1.0, 1.0) * 0.22 * exp(-absf(time - 0.12) * 22.0)
		var close := exp(-absf(time - 0.27) * 300.0) * sin(TAU * 1100.0 * time) * 0.5
		return (click + hiss + close) * 0.6)


## A lock opens: a short high tick.
static func get_hit() -> AudioStreamWAV:
	return _make("hit", 0.16, func(time: float, _random: RandomNumberGenerator) -> float:
		return exp(-time * 34.0) * (0.6 * sin(TAU * 1320.0 * time) + 0.3 * sin(TAU * 1980.0 * time)))


## A press beside the opening: a low buzz.
static func get_miss() -> AudioStreamWAV:
	return _make("miss", 0.22, func(time: float, _random: RandomNumberGenerator) -> float:
		return exp(-time * 12.0) * signf(sin(TAU * 140.0 * time)) * 0.4)


## The hack worked: three tones going up.
static func get_win() -> AudioStreamWAV:
	return _make("win", 0.6, func(time: float, _random: RandomNumberGenerator) -> float:
		var note := mini(floori(time / 0.14), 2)
		var tone: float = [660.0, 880.0, 1320.0][note]
		return exp(-(time - note * 0.14) * 7.0) * sin(TAU * tone * time) * 0.6)


## The trace is complete: two tones going down.
static func get_lose() -> AudioStreamWAV:
	return _make("lose", 0.6, func(time: float, _random: RandomNumberGenerator) -> float:
		var tone := 330.0 if time < 0.25 else 220.0
		return exp(-fposmod(time, 0.25) * 5.0) * signf(sin(TAU * tone * time)) * 0.35)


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
