class_name NavRoute
extends RefCounted
## Finds the shortest way over the roads between two positions, a few steps per call like LaneRoute. It counts
## meters instead of seconds and can go against the direction of a lane, for somebody on foot or on a bicycle.
##
## The search runs over the ends of the lanes: lane L starts in node 2L and ends in node 2L + 1. A link over a
## junction goes from the end of a lane to the start of the next one.

const GOAL: int = -1
const SEED: int = -2
const DIRECT: int = -3
const MAX_STEPS: int = 60000
## Lanes are looked for in a circle that grows over these sizes, in meters.
const SEARCH_RADII: Array[float] = [30.0, 90.0, 270.0, 800.0]
## Lanes this much farther away than the nearest one also count as a start or an end: the other side of the road.
const SIDE_MARGIN: float = 9.0
const MAX_ANCHORS: int = 6

var graph: LaneGraph
## Going against a lane counts this much longer. Below 1 it is not allowed at all.
var backward_factor: float = 1.08
var off_road_factor: float = 1.6
var is_busy: bool = false
var is_found: bool = false
## The route on the ground (x, z), from the start position to the goal position.
var points: PackedVector2Array = []
## Length of the route in meters.
var length: float = 0.0

var _incoming: Dictionary[int, PackedInt32Array] = {}
var _prepared: int = 0
var _from_at: Vector2 = Vector2.ZERO
var _to_at: Vector2 = Vector2.ZERO
## Per lane near the start or the goal: meters from the start of the lane (x) and meters next to it (y).
var _starts: Dictionary[int, Vector2] = {}
var _goals: Dictionary[int, Vector2] = {}
var _steps: int = 0
## Open nodes as (-expected meters, node), so the best one is at the back.
var _open: Array[Vector2] = []
var _cost: Dictionary[int, float] = {}
var _from: Dictionary[int, int] = {}
## The link that was taken to a node, or -1 when it was reached along its own lane.
var _via: Dictionary[int, int] = {}
var _done: Dictionary[int, bool] = {}
## Start lane of a route that stays on one lane.
var _direct_lane: int = -1
## The factor of this search, 0 when going against a lane is not allowed.
var _backward: float = 0.0


func _init(lanes: LaneGraph) -> void:
	graph = lanes


func is_prepared() -> bool:
	return graph == null or _prepared >= graph.lane_count


## Reads which links end in each lane, `count` lanes per call. Returns true when all of them are read.
func prepare(count: int) -> bool:
	if graph == null:
		return true
	var last := mini(_prepared + count, graph.lane_count)
	for lane in range(_prepared, last):
		for link_id in graph.get_way(lane).next:
			var target := graph.get_way(link_id).next[0]
			var links: PackedInt32Array = _incoming.get(target, PackedInt32Array())
			links.append(link_id)
			_incoming[target] = links
	_prepared = last
	return is_prepared()


## Starts a search. Without may_go_backward the route follows the direction of the lanes, as a car has to.
func start(from: Vector2, to: Vector2, may_go_backward: bool = true) -> void:
	_from_at = from
	_to_at = to
	_steps = 0
	_open.clear()
	_cost.clear()
	_from.clear()
	_via.clear()
	_done.clear()
	_direct_lane = -1
	points = PackedVector2Array()
	length = 0.0
	is_found = false
	is_busy = false
	if graph == null or graph.lane_count == 0:
		return
	prepare(graph.lane_count)
	_starts = _find_lanes(from)
	_goals = _find_lanes(to)
	if _starts.is_empty() or _goals.is_empty():
		return
	is_busy = true
	var back := backward_factor if may_go_backward else 0.0
	_backward = back
	for lane in _starts:
		var way := graph.get_way(lane)
		var along := _starts[lane].x
		var walk := _starts[lane].y * off_road_factor
		_relax(lane * 2 + 1, walk + way.length - along, SEED, -1)
		if back >= 1.0:
			_relax(lane * 2, walk + along * back, SEED, -1)
		if _goals.has(lane):
			var ahead := _goals[lane].x - along
			if ahead >= 0.0 or back >= 1.0:
				var meters := walk + (ahead if ahead >= 0.0 else -ahead * back) + _goals[lane].y * off_road_factor
				if meters < _cost.get(GOAL, INF):
					_direct_lane = lane
					_relax(GOAL, meters, DIRECT, -1)


## Searches until the end, for tests and short routes.
func find_now(from: Vector2, to: Vector2, may_go_backward: bool = true) -> bool:
	start(from, to, may_go_backward)
	while not step(1000):
		pass
	return is_found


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
		var node := int(_open.pop_back().y)
		if _done.has(node):
			continue
		if node == GOAL:
			_finish()
			return true
		_done[node] = true
		_expand(node)
	return not is_busy


func _expand(node: int) -> void:
	@warning_ignore("integer_division")
	var lane := node / 2
	var way := graph.get_way(lane)
	var meters := _cost[node]
	var back := _backward
	if node % 2 == 1:
		for link_id in way.next:
			var link := graph.get_way(link_id)
			_relax(link.next[0] * 2, meters + link.length, node, link_id)
		if back >= 1.0:
			_relax(lane * 2, meters + way.length * back, node, -1)
			if _goals.has(lane):
				_relax(GOAL, meters + (way.length - _goals[lane].x) * back + _goals[lane].y * off_road_factor, node, -1)
	else:
		_relax(lane * 2 + 1, meters + way.length, node, -1)
		if _goals.has(lane):
			_relax(GOAL, meters + _goals[lane].x + _goals[lane].y * off_road_factor, node, -1)
		if back >= 1.0:
			for link_id: int in _incoming.get(lane, PackedInt32Array()):
				var link := graph.get_way(link_id)
				_relax(link.source * 2 + 1, meters + link.length * back, node, link_id)


func _relax(node: int, meters: float, from: int, via: int) -> void:
	if _done.has(node) or meters >= _cost.get(node, INF):
		return
	_cost[node] = meters
	_from[node] = from
	_via[node] = via
	var guess := 0.0
	if node != GOAL:
		@warning_ignore("integer_division")
		var way := graph.get_way(node / 2)
		guess = way.points[-1 if node % 2 == 1 else 0].distance_to(_to_at)
	var entry := Vector2(-(meters + guess), node)
	_open.insert(_open.bsearch(entry), entry)


## Lanes near a position: lane to (meters from its start, meters next to it).
func _find_lanes(at: Vector2) -> Dictionary[int, Vector2]:
	var found: Dictionary[int, Vector2] = {}
	for radius in SEARCH_RADII:
		var nearest := INF
		for lane in graph.get_lanes_near(at, radius):
			var way := graph.get_way(lane)
			var along := way.project(at)
			var sample := way.sample(along)
			var beside := Vector2(sample.x, sample.y).distance_to(at)
			if beside <= radius:
				found[lane] = Vector2(along, beside)
				nearest = minf(nearest, beside)
		if found.is_empty():
			continue
		var lanes: Array[int] = found.keys()
		lanes.sort_custom(func(a: int, b: int) -> bool: return found[a].y < found[b].y)
		var kept: Dictionary[int, Vector2] = {}
		for lane in lanes:
			if found[lane].y <= nearest + SIDE_MARGIN and kept.size() < MAX_ANCHORS:
				kept[lane] = found[lane]
		return kept
	return found


func _finish() -> void:
	is_busy = false
	is_found = true
	# Nodes from the first one after the start to the last one before the goal.
	var nodes: PackedInt32Array = []
	var node := _from[GOAL]
	while node >= 0:
		nodes.append(node)
		node = _from[node]
	nodes.reverse()
	var line := PackedVector2Array([_from_at])
	if nodes.is_empty():
		var way := graph.get_way(_direct_lane)
		_add_part(line, way, _starts[_direct_lane].x, _goals[_direct_lane].x)
	else:
		@warning_ignore("integer_division")
		var first := nodes[0] / 2
		var first_way := graph.get_way(first)
		_add_part(line, first_way, _starts[first].x, first_way.length if nodes[0] % 2 == 1 else 0.0)
		for i in range(1, nodes.size()):
			var is_end := nodes[i] % 2 == 1
			if _via[nodes[i]] >= 0:
				var link := graph.get_way(_via[nodes[i]])
				# A link arrives at the start of a lane, or is walked back to the end of the lane before it.
				_add_part(line, link, link.length if is_end else 0.0, 0.0 if is_end else link.length)
			else:
				@warning_ignore("integer_division")
				var way := graph.get_way(nodes[i] / 2)
				_add_part(line, way, 0.0 if is_end else way.length, way.length if is_end else 0.0)
		@warning_ignore("integer_division")
		var last := nodes[-1] / 2
		var last_way := graph.get_way(last)
		_add_part(line, last_way, last_way.length if nodes[-1] % 2 == 1 else 0.0, _goals[last].x)
	line.append(_to_at)
	for i in line.size():
		if i == 0 or line[i].distance_squared_to(points[-1]) > 0.01:
			if not points.is_empty():
				length += line[i].distance_to(points[-1])
			points.append(line[i])


## Adds the part of a way between two distances from its start, in either direction.
static func _add_part(line: PackedVector2Array, way: LaneGraph.Way, from: float, to: float) -> void:
	var first := way.sample(clampf(from, 0.0, way.length))
	line.append(Vector2(first.x, first.y))
	if to >= from:
		for i in way.points.size():
			if way.at[i] > from and way.at[i] < to:
				line.append(way.points[i])
	else:
		for i in range(way.points.size() - 1, -1, -1):
			if way.at[i] < from and way.at[i] > to:
				line.append(way.points[i])
	var last := way.sample(clampf(to, 0.0, way.length))
	line.append(Vector2(last.x, last.y))
