class_name AlarmSounds
extends RefCounted
## The sounds of the alarm of a shop, made in code: the soft beep of the countdown and the siren.

const RATE: int = 22050

static var _cache: Dictionary[String, AudioStreamWAV] = {}


## One short, soft beep.
static func get_beep() -> AudioStreamWAV:
	return _make("beep", false, 0.12, func(time: float) -> float:
		return sin(TAU * 1760.0 * time) * sin(PI * time / 0.12) * 0.5)


## Two tones that take turns, loops.
static func get_siren() -> AudioStreamWAV:
	return _make("siren", true, 1.0, func(time: float) -> float:
		var tone := 880.0 if fposmod(time, 0.5) < 0.25 else 660.0
		var edge := minf(fposmod(time, 0.25), 0.25 - fposmod(time, 0.25)) * 80.0
		return (0.6 * sin(TAU * tone * time) + 0.25 * sin(TAU * tone * 2.0 * time)) * minf(edge, 1.0))


static func _make(id: String, is_loop: bool, seconds: float, wave: Callable) -> AudioStreamWAV:
	if _cache.has(id):
		return _cache[id]
	var count := roundi(RATE * seconds)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for i in count:
		var value: float = wave.call(float(i) / RATE)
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
