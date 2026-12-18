class_name FishingSounds
extends RefCounted
## Short sounds, made once from sine waves and noise.

const RATE: int = 22050


## A plop: a tone that drops, with a bit of splash.
static func splash() -> AudioStreamWAV:
	return _make(0.28, func(time: float, share: float) -> float:
		return (sin(TAU * (420.0 - 260.0 * share) * time) * 0.6 + randf_range(-0.35, 0.35)) * pow(1.0 - share, 2.0))


## Two quick high notes.
static func bite() -> AudioStreamWAV:
	return _make(0.3, func(time: float, share: float) -> float:
		var note := 1320.0 if share < 0.5 else 1760.0
		return sin(TAU * note * time) * 0.5 * (1.0 - fmod(share * 2.0, 1.0)))


## One click of the reel.
static func click() -> AudioStreamWAV:
	return _make(0.03, func(time: float, share: float) -> float:
		return sin(TAU * 2400.0 * time) * 0.4 * (1.0 - share))


## The line breaks.
static func snap() -> AudioStreamWAV:
	return _make(0.18, func(time: float, share: float) -> float:
		return (randf_range(-0.6, 0.6) + sin(TAU * 900.0 * time) * 0.3) * pow(1.0 - share, 3.0))


static func _make(seconds: float, wave: Callable) -> AudioStreamWAV:
	var count := int(seconds * RATE)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for i: int in count:
		var value: float = wave.call(float(i) / RATE, float(i) / count)
		bytes.encode_s16(i * 2, int(clampf(value, -1.0, 1.0) * 32000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = bytes
	return stream
