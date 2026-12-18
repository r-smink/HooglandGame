class_name TrafficSignal
extends RefCounted
## The traffic lights of one junction or crossing. The phases get green one after the other,
## at fixed moments of the game day, so the same time always shows the same lights.

enum Light { GREEN, YELLOW, RED }

const MAIN: int = 0
const SIDE: int = 1
## People cross, all cars wait.
const WALK: int = 2
const DAY_SECONDS: float = 2880.0

var at: Vector2
## Kind per phase.
var kinds: PackedInt32Array = []
## Per head: the lane, the stop line in meters from its start, the phase, and the pole (x, yaw, z).
var lanes: PackedInt32Array = []
var stops: PackedFloat32Array = []
var phases: PackedInt32Array = []
var poles: PackedVector3Array = []
## Whether a traffic light of the baked world stands at the pole.
var has_prop: PackedByteArray = []

var cycle: float = 60.0
var yellow: float = 3.5
var _starts: PackedFloat32Array = []
var _greens: PackedFloat32Array = []
var _shift: float = 0.0


static func from_data(data: Array) -> TrafficSignal:
	var result := TrafficSignal.new()
	result.at = Vector2(float(data[0]), float(data[1])) * 0.01
	for kind: float in data[2]:
		result.kinds.append(int(kind))
	var heads: Array = data[3]
	for i in range(0, heads.size(), 7):
		result.lanes.append(int(heads[i]))
		result.stops.append(float(heads[i + 1]) * 0.01)
		result.phases.append(int(heads[i + 2]))
		result.poles.append(Vector3(float(heads[i + 3]) * 0.01, float(heads[i + 5]) * 0.001, float(heads[i + 4]) * 0.01))
		result.has_prop.append(int(heads[i + 6]))
	result.setup(TrafficSettings.new())
	return result


## Sets the times. The cycle is stretched a little so it fits a whole number of times in a game day.
func setup(settings: TrafficSettings) -> void:
	yellow = settings.yellow_seconds
	_greens.clear()
	_starts.clear()
	var has_walk := WALK in kinds
	var total := 0.0
	var driving := 0
	for kind in kinds:
		var green := settings.green_main if kind == MAIN else settings.green_side
		if has_walk:
			green = settings.green_crossing
		_greens.append(0.0 if kind == WALK else green)
		total += settings.walk_seconds if kind == WALK else green + yellow + settings.clear_seconds
		driving += 0 if kind == WALK else 1
	cycle = DAY_SECONDS / maxf(roundf(DAY_SECONDS / total), 1.0)
	var start := 0.0
	for phase in kinds.size():
		_starts.append(start)
		if kinds[phase] == WALK:
			start += settings.walk_seconds
		else:
			_greens[phase] += (cycle - total) / driving
			start += _greens[phase] + yellow + settings.clear_seconds
	# Junctions do not all switch at the same moment.
	_shift = fposmod(at.x * 0.731 + at.y * 0.377, cycle)


## The light of a phase at a number of seconds since the start of the game day.
func get_light(phase: int, time: float) -> Light:
	if kinds[phase] == WALK:
		return Light.RED
	var since := fposmod(time + _shift - _starts[phase], cycle)
	if since < _greens[phase]:
		return Light.GREEN
	return Light.YELLOW if since < _greens[phase] + yellow else Light.RED


func get_green_seconds(phase: int) -> float:
	return _greens[phase]


## Seconds until the light of a phase is red. Zero when it is red.
func get_seconds_to_red(phase: int, time: float) -> float:
	if kinds[phase] == WALK:
		return 0.0
	return maxf(_greens[phase] + yellow - fposmod(time + _shift - _starts[phase], cycle), 0.0)
