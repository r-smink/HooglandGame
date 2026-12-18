class_name LaneRoute
extends RefCounted
## Finds the fastest route over the lanes, a few steps per call, so a long search never takes a whole frame.

## Speed for the guess of the time that is left. Lower searches less, but may miss a faster way over a main road.
const TOP_SPEED: float = 16.0
const MAX_STEPS: int = 5000

var graph: LaneGraph
## Every road counts as at least this fast, in m/s.
var slowest: float = 0.0
var is_busy: bool = false
var is_found: bool = false
## Lanes and links from a start to the goal, both included.
var path: Array[LaneGraph.Way] = []

var _goal: int = -1
var _goal_at: Vector2 = Vector2.ZERO
var _steps: int = 0
## Open ways as (-expected seconds, id), so the best one is at the back.
var _open: Array[Vector2] = []
var _seconds: Dictionary[int, float] = {}
var _from: Dictionary[int, int] = {}
var _done: Dictionary[int, bool] = {}
## A start that is also the goal only counts after a trip around.
var _starts: Dictionary[int, bool] = {}


func _init(lanes: LaneGraph) -> void:
	graph = lanes


## starts gives the seconds that it takes to leave each way where the search begins.
func start(starts: Dictionary[int, float], goal: int) -> void:
	_goal = goal
	_goal_at = graph.get_way(goal).points[0]
	_steps = 0
	_open.clear()
	_seconds.clear()
	_from.clear()
	_done.clear()
	_starts.clear()
	path.clear()
	is_found = false
	is_busy = true
	for id in starts:
		_starts[id] = true
		_seconds[id] = starts[id]
		_from[id] = -1
		_add(id)


func stop() -> void:
	is_busy = false


## Returns true when the search is over, see is_found.
func step(count: int) -> bool:
	for i in count:
		if not is_busy:
			return true
		if _open.is_empty() or _steps > MAX_STEPS:
			is_busy = false
			return true
		_steps += 1
		var id := int(_open.pop_back().y)
		if _done.has(id):
			continue
		if id == _goal and not _starts.has(id):
			_finish(id)
			return true
		_done[id] = true
		var way := graph.get_way(id)
		for next_id in way.next:
			if next_id == _goal and _starts.has(next_id):
				# Around the block and back at the start.
				_from[-2] = id
				_finish(-2)
				return true
			if _done.has(next_id):
				continue
			var next := graph.get_way(next_id)
			var seconds := _seconds[id] + next.length / maxf(next.speed, slowest)
			if seconds < _seconds.get(next_id, INF):
				_seconds[next_id] = seconds
				_from[next_id] = id
				_add(next_id)
	return not is_busy


func _add(id: int) -> void:
	var way := graph.get_way(id)
	var entry := Vector2(-(_seconds[id] + way.points[-1].distance_to(_goal_at) / TOP_SPEED), id)
	_open.insert(_open.bsearch(entry), entry)


func _finish(last: int) -> void:
	var id := last
	while id != -1:
		path.append(graph.get_way(_goal if id == -2 else id))
		id = _from[id]
	path.reverse()
	is_found = true
	is_busy = false
