class_name Navigation
extends Node3D
## Navigation to the waypoint of the phone. While PhoneState has a waypoint it finds the way over the roads,
## shows it on the minimap and the map of the phone, counts down the distance and puts a beam on the spot.
## On arrival the waypoint clears itself.

## A new route was found, or the route is gone. The part that is left changes all the time: ask get_route().
signal route_changed

const GROUP: StringName = &"navigation"
## GameState.extra[KEY] is {"off": true} while the hero switched the route off.
const KEY: String = "navigation"
const BLIP: StringName = &"waypoint"
## Start option for a look without playing: --waypoint=x,z and --waypoint=x,z,map to open the map of the phone.
const DEMO_OPTION: String = "--waypoint="
const HUD_LAYER: int = 2

var settings: NavigationSettings = preload("res://navigation/data/navigation.tres")
var player: Player = null
var graph: LaneGraph = null

var _parts: GameParts = null
var _search: NavRoute = null
## The waypoint that the route and the marks belong to, infinite for none.
var _goal: Vector3 = Vector3.INF
var _was_on: bool = true
## The whole route that was found, and the distance from its start per point.
var _path: PackedVector3Array = []
var _path_at: PackedFloat32Array = []
## The part that is left, from the hero.
var _route: PackedVector3Array = []
var _distance: float = 0.0
var _segment: int = 0
var _may_go_backward: bool = true
var _since_update: float = INF
var _off_seconds: float = 0.0
var _wait: float = 0.0
var _marker: MissionMarker = null
var _layer: CanvasLayer = null
var _panel: PanelContainer = null
var _label: Label = null
var _minimap: Minimap = null
var _demo_frames: int = -1


static func find(from: Node) -> Navigation:
	return from.get_tree().get_first_node_in_group(GROUP) as Navigation if from.is_inside_tree() else null


## Called once, before the node enters the tree.
func setup(parts: GameParts) -> void:
	_parts = parts
	player = parts.player
	if parts.traffic != null:
		graph = parts.traffic.graph


func _ready() -> void:
	add_to_group(GROUP)
	if graph == null:
		graph = LaneGraph.load_from()
	_search = NavRoute.new(graph)
	_search.backward_factor = settings.backward_factor
	_search.off_road_factor = settings.off_road_factor
	_build_hud()
	for option in OS.get_cmdline_user_args():
		if option.begins_with(DEMO_OPTION):
			var values := option.trim_prefix(DEMO_OPTION).split(",")
			if values.size() >= 2:
				PhoneState.set_waypoint(Vector3(values[0].to_float(), 0.0, values[1].to_float()))
				_demo_frames = 20 if values.size() > 2 else -1


func _exit_tree() -> void:
	if _goal.is_finite():
		EventBus.blip_changed.emit(BLIP, Vector3.INF, Color.WHITE)
	if is_instance_valid(_minimap):
		_minimap.set_route(PackedVector3Array(), settings.route_color)


## Puts the waypoint on a spot. The same as PhoneState.set_waypoint, and switches the route on.
func set_goal(at: Vector3) -> void:
	set_on(true)
	PhoneState.set_waypoint(at)


func clear_goal() -> void:
	PhoneState.clear_waypoint()


## The route is shown. Off keeps the waypoint and its marks, without the line and the distance.
static func is_on() -> bool:
	var state: Variant = GameState.extra.get(KEY)
	return not (state is Dictionary and (state as Dictionary).get("off") == true)


static func set_on(is_wanted: bool) -> void:
	if is_wanted:
		GameState.extra.erase(KEY)
	else:
		GameState.extra[KEY] = {"off": true}


## The part of the route that is left, from the hero to the waypoint, on the ground. Empty without a route.
func get_route() -> PackedVector3Array:
	return _route


## Meters left over the route, or in a straight line while there is no route. 0 without a waypoint.
func get_distance() -> float:
	return _distance


func has_route() -> bool:
	return _route.size() >= 2


## Where the hero is, also in a vehicle. Infinite without a hero.
func get_hero_position() -> Vector3:
	return player.global_position if is_instance_valid(player) and player.is_inside_tree() else Vector3.INF


## Meters as text, for example "350 m" or "1,2 km".
static func format_distance(meters: float) -> String:
	if meters < 1000.0:
		return String(TranslationServer.translate("NAV_METERS")) % (roundi(meters / 10.0) * 10 if meters > 100.0 else roundi(meters))
	return String(TranslationServer.translate("NAV_KILOMETERS")) % DutchFormat.number(meters / 1000.0, 1)


func _process(delta: float) -> void:
	if _demo_frames > 0:
		_demo_frames -= 1
		if _demo_frames == 0 and _parts != null and _parts.phone != null:
			_parts.phone.open(&"map")
	if not _search.is_prepared():
		_search.prepare(settings.prepare_per_frame)
	elif _search.is_busy and _search.step(settings.steps_per_frame):
		_use_search()
	_since_update += delta
	if _since_update >= settings.update_interval:
		update(_since_update)
		_since_update = 0.0


## One look at the waypoint and the hero. Called a few times per second; tests call it themselves.
func update(seconds: float) -> void:
	var waypoint := PhoneState.get_waypoint()
	var is_wanted := is_on()
	if not waypoint.is_equal_approx(_goal) and (waypoint.is_finite() or _goal.is_finite()):
		_change_goal(waypoint)
	elif is_wanted != _was_on:
		_wait = 0.0
		_clear_route()
	_was_on = is_wanted
	if not _goal.is_finite():
		return
	var hero := get_hero_position()
	if not hero.is_finite():
		return
	var straight := Vector2(hero.x - _goal.x, hero.z - _goal.z).length()
	if straight <= settings.arrive_radius:
		PhoneState.clear_waypoint()
		_change_goal(Vector3.INF)
		EventBus.message_requested.emit(tr("NAV_ARRIVED"))
		return
	if not is_wanted:
		_distance = straight
		_show_distance(false)
		return
	_wait = maxf(_wait - seconds, 0.0)
	var may_go_backward := not player.is_driving() or player.vehicle is Bicycle
	if _path.is_empty():
		_distance = straight
		if not _search.is_busy and _wait <= 0.0 and _search.is_prepared():
			_start_search(hero, may_go_backward)
	else:
		var beside := _follow(hero)
		_off_seconds = _off_seconds + seconds if beside > settings.leave_distance else 0.0
		if (_off_seconds > settings.leave_seconds or may_go_backward != _may_go_backward) and not _search.is_busy \
				and _wait <= 0.0 and _search.is_prepared():
			_start_search(hero, may_go_backward)
	_show_distance(true)
	_show_on_minimap()


## Searches now instead of over a few frames. For tests.
func find_now() -> void:
	_search.prepare(graph.lane_count)
	if not _search.is_busy:
		update(0.0)
	while _search.is_busy:
		if _search.step(1000):
			_use_search()


func _start_search(hero: Vector3, may_go_backward: bool) -> void:
	_may_go_backward = may_go_backward
	_off_seconds = 0.0
	_search.start(Vector2(hero.x, hero.z), Vector2(_goal.x, _goal.z), may_go_backward)
	if not _search.is_busy:
		_wait = settings.retry_seconds


func _use_search() -> void:
	if not _search.is_found and not _may_go_backward:
		# A car that stands the wrong way in a one-way street still gets a line.
		_search.start(_search_from(), Vector2(_goal.x, _goal.z), true)
		_may_go_backward = true
		if _search.is_busy:
			return
	if not _search.is_found or _search.points.size() < 2 or not _goal.is_finite():
		_wait = settings.retry_seconds
		return
	_path = PackedVector3Array()
	_path_at = PackedFloat32Array()
	var meters := 0.0
	for point in _search.points:
		var at := Vector3(point.x, 0.0, point.y)
		if not _path.is_empty():
			meters += at.distance_to(_path[-1])
		_path.append(at)
		_path_at.append(meters)
	_segment = 0
	_off_seconds = 0.0
	# A route that starts far from the hero would be left at once: wait a moment before the next search.
	_wait = settings.leave_seconds
	var hero := get_hero_position()
	if hero.is_finite():
		_follow(hero)
	_show_on_minimap()
	route_changed.emit()


func _search_from() -> Vector2:
	var hero := get_hero_position()
	return Vector2(hero.x, hero.z) if hero.is_finite() else Vector2.ZERO


## Finds where the hero is along the route and cuts off what is behind. Returns the meters next to the route.
func _follow(hero: Vector3) -> float:
	var flat := Vector3(hero.x, 0.0, hero.z)
	var best := INF
	var best_spot := flat
	var best_segment := _segment
	# The hero only goes on, or back a little: a few segments around the last one are enough.
	var first := maxi(_segment - 2, 0)
	var last := mini(_segment + 12, _path.size() - 2)
	for i in range(first, last + 1):
		var spot := Geometry3D.get_closest_point_to_segment(flat, _path[i], _path[i + 1])
		var beside := spot.distance_squared_to(flat)
		if beside < best:
			best = beside
			best_spot = spot
			best_segment = i
	_segment = best_segment
	_route = PackedVector3Array([best_spot])
	_route.append_array(_path.slice(_segment + 1))
	_distance = _path_at[-1] - _path_at[_segment] - best_spot.distance_to(_path[_segment])
	return sqrt(best)


func _change_goal(waypoint: Vector3) -> void:
	_goal = waypoint
	_wait = 0.0
	_clear_route()
	EventBus.blip_changed.emit(BLIP, waypoint, settings.waypoint_color)
	if waypoint.is_finite():
		if _marker == null:
			_marker = MissionMarker.create(settings.waypoint_color, settings.marker_radius, false)
			add_child(_marker)
		_marker.global_position = waypoint
		_marker.show()
	else:
		if _marker != null:
			_marker.hide()
		_distance = 0.0
		_show_distance(false)


func _clear_route() -> void:
	_search.stop()
	var had_route := not _path.is_empty()
	_path = PackedVector3Array()
	_path_at = PackedFloat32Array()
	_route = PackedVector3Array()
	_segment = 0
	_off_seconds = 0.0
	_show_on_minimap()
	if had_route:
		route_changed.emit()


func _show_on_minimap() -> void:
	if not is_instance_valid(_minimap):
		_minimap = Minimap.find(self)
	if _minimap != null:
		_minimap.set_route(_route, settings.route_color)


func _build_hud() -> void:
	_layer = CanvasLayer.new()
	_layer.name = "NavigationHud"
	# Above the HUD, so the minimap does not cover the distance.
	_layer.layer = HUD_LAYER
	add_child(_layer)
	_panel = PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.02, 0.03, 0.03, 0.85)
	box.set_corner_radius_all(12)
	box.content_margin_left = 12.0
	box.content_margin_right = 12.0
	box.content_margin_top = 2.0
	box.content_margin_bottom = 2.0
	box.border_color = settings.route_color
	box.set_border_width_all(2)
	_panel.add_theme_stylebox_override(&"panel", box)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label = Label.new()
	_label.add_theme_font_size_override(&"font_size", 20)
	_panel.add_child(_label)
	_panel.hide()
	_layer.add_child(_panel)


## The distance sits on the lower edge of the minimap.
func _show_distance(is_shown: bool) -> void:
	_panel.visible = is_shown
	if not is_shown:
		return
	_label.text = format_distance(_distance)
	_panel.reset_size()
	var area := _panel.get_viewport_rect()
	var anchor := Vector2(area.position.x + 180.0, area.end.y - 90.0)
	if is_instance_valid(_minimap):
		var map := _minimap.get_global_rect()
		anchor = Vector2(map.get_center().x, map.end.y - 10.0)
	_panel.position = anchor - Vector2(_panel.size.x * 0.5, _panel.size.y)
