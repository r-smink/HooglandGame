class_name JorbenVisits
extends Node3D
## Jorben (nickname Norbert) comes over from Brabant four times during the story to go drinking with the hero.
## Each visit is a mission of the chain "jorben" that starts with his message. While a visit is open his car is
## parked near the bar and he waits beside it. In the bar each glass with alcohol that the hero drinks there counts
## for the drinking step; afterwards Jorben gets into his car and drives off along the road until he is gone.
##
## A visit opens after a story mission and is gone for good when the next story mission is finished first. That is
## worked out from the finished missions alone, so it holds after loading any save: a missed visit leaves the chain,
## sets flag "jorben_missed" and Jorben sends a message. All four visits without a miss set flag "jorben_trailer".

const FILE: String = "res://jorben/jorben_visits.json"
const CHAIN: String = "jorben"
## GameState.extra[KEY] is {"told": ["jorben_01"]}: missed visits that Jorben has sent a message about.
const KEY: String = "jorben_visits"
const MISSED_TAG: String = "jorben_missed_%s"
const TRAILER_TAG: String = "jorben_trailer"
const DRANK_EVENT: StringName = &"drank"
const UPDATE_INTERVAL: float = 0.5

static var _data: Dictionary = {}

var player: Player = null
var people: PeopleManager = null
var missions: Missions = null
var traffic: Traffic = null

var _car: JorbenCar = null
## The car point of the visit that the car stands for.
var _car_point: String = ""
## Where Jorben was put with set_place(), null when he is not placed.
var _placed: Variant = null
## Where the running visit wants Jorben now: the last "jorben_at" of its steps.
var _run_place: Variant = null
## The mission id and step of the running visit that were handled last.
var _step_key: String = ""
## The running visit whose car has driven off.
var _driven: String = ""
var _since_update: float = INF


# --- Data and state ---------------------------------------------------------------------------

static func get_data() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		if parsed is Dictionary:
			_data = parsed
		else:
			push_error("Not a data file: " + FILE)
	return _data


static func get_person() -> StringName:
	return StringName(str(get_data().get("person", "jorben")))


static func get_visits() -> Array[Dictionary]:
	var visits: Array[Dictionary] = []
	for visit: Variant in get_data().get("visits", []):
		if visit is Dictionary:
			visits.append(visit)
	return visits


## The visit of a mission, empty when the mission is not a visit.
static func get_visit(mission_id: String) -> Dictionary:
	for visit in get_visits():
		if str(visit["mission"]) == mission_id:
			return visit
	return {}


static func is_done(visit: Dictionary) -> bool:
	return GameState.is_finished(StringName(str(visit["mission"])))


## The next story mission was finished before the visit: it is gone for good.
static func is_missed(visit: Dictionary) -> bool:
	return GameState.is_finished(StringName(str(visit["closes_with"]))) and not is_done(visit)


static func is_open(visit: Dictionary) -> bool:
	return GameState.is_finished(StringName(str(visit["opens_after"]))) and not is_done(visit) and not is_missed(visit)


## The visit that can be played now, empty when there is none.
static func get_open_visit() -> Dictionary:
	for visit in get_visits():
		if is_open(visit):
			return visit
	return {}


## All four visits were done, and none was missed.
static func earns_trailer() -> bool:
	for visit in get_visits():
		if not is_done(visit):
			return false
	return not get_visits().is_empty() and not GameState.has_flag(_get_flag("flag_missed"))


static func _get_flag(key: String) -> StringName:
	return StringName(str(get_data().get(key, "")))


static func _get_told() -> Array:
	var stored: Variant = GameState.extra.get(KEY)
	if not stored is Dictionary:
		stored = {}
		GameState.extra[KEY] = stored
	var state: Dictionary = stored
	if not state.get("told") is Array:
		state["told"] = []
	return state["told"]


## The step of a mission is the drinking or the drive: an event step that waits for that relay.
static func is_relay_step(step: Dictionary, key: String) -> bool:
	var wanted: Variant = step.get("match", {})
	return str(step.get("type", "")) == "event" and str(step.get("event", "")) == "minigame_won" \
			and wanted is Dictionary and str((wanted as Dictionary).get("game", "")) == str(get_data().get(key, ""))


## The route of the drive: from the car onto the nearest lane in its direction and along the lanes towards the
## goal, about `meters` long. Without lanes nearby it is a straight line to the goal.
static func build_route(graph: LaneGraph, from: Transform3D, goal: Vector3, meters: float, search: float,
		arrive: float) -> PackedVector3Array:
	var start := Vector3(from.origin.x, 0.0, from.origin.z)
	var end := Vector3(goal.x, 0.0, goal.z)
	var route := PackedVector3Array([start])
	var way := _find_lane(graph, from, search) if graph != null else null
	if way == null:
		route.append(end)
		return route
	var length := 0.0
	var begin := way.project(Vector2(start.x, start.z))
	var guard := 0
	while guard < 60:
		guard += 1
		for index in way.points.size():
			if way.at[index] <= begin + 0.5:
				continue
			var point := Vector3(way.points[index].x, 0.0, way.points[index].y)
			length += route[-1].distance_to(point)
			route.append(point)
			if length >= meters or point.distance_to(end) <= arrive:
				return route
		if way.next.is_empty():
			break
		way = _choose_next(graph, way, end)
		begin = -1.0
	return route


static func _find_lane(graph: LaneGraph, from: Transform3D, search: float) -> LaneGraph.Way:
	var at := Vector2(from.origin.x, from.origin.z)
	var forward := Vector2(-from.basis.z.x, -from.basis.z.z).normalized()
	var best: LaneGraph.Way = null
	var best_distance := search
	for id in graph.get_lanes_near(at, search):
		var way := graph.get_way(id)
		var pose := way.sample(way.project(at))
		var distance := Vector2(pose.x, pose.y).distance_to(at)
		if distance < best_distance and Vector2(pose.z, pose.w).normalized().dot(forward) > 0.3:
			best = way
			best_distance = distance
	return best


## The way after a lane or link that ends closest to the goal.
static func _choose_next(graph: LaneGraph, way: LaneGraph.Way, goal: Vector3) -> LaneGraph.Way:
	var best: LaneGraph.Way = null
	var best_distance := INF
	for id in way.next:
		var next := graph.get_way(id)
		var last := next
		if next.is_link and not next.next.is_empty():
			last = graph.get_way(next.next[0])
		var end := last.points[-1]
		var distance := end.distance_to(Vector2(goal.x, goal.z))
		if distance < best_distance:
			best = next
			best_distance = distance
	return best


# --- Part of the game -------------------------------------------------------------------------

func setup(parts: GameParts) -> void:
	player = parts.player
	people = parts.people
	missions = parts.missions
	traffic = parts.traffic


func _ready() -> void:
	EventBus.game_event.connect(_on_game_event)
	EventBus.mission_started.connect(_on_mission_started)
	EventBus.mission_finished.connect(_on_mission_finished)
	EventBus.mission_failed.connect(_on_mission_failed)
	# Before the missions send their first messages: a missed visit sends none.
	refresh()


func _exit_tree() -> void:
	clear_prices()
	if people != null and _placed != null:
		people.clear_place(get_person())
	_placed = null


func _process(delta: float) -> void:
	_check_step()
	_since_update += delta
	if _since_update >= UPDATE_INTERVAL:
		update()


func update() -> void:
	_since_update = 0.0
	refresh()
	_check_step()
	_update_prices()
	_check_money()
	_check_cut_off()
	_update_place()
	_update_car()


## Applies the rule of missed visits and the trailer. Safe to call at any time, it only changes what is new.
func refresh() -> void:
	var told := _get_told()
	var newly: Array[Dictionary] = []
	for visit in get_visits():
		if not is_missed(visit):
			continue
		_drop_from_chain(str(visit["mission"]))
		GameState.set_flag(_get_flag("flag_missed"))
		if not told.has(str(visit["mission"])):
			newly.append(visit)
			told.append(str(visit["mission"]))
	if not newly.is_empty():
		# After loading an old save several may be missed at once: one message is enough.
		var last := newly[-1]
		var lines: Array = get_data().get("missed", [])
		var index := get_visits().find(last)
		var tag := MISSED_TAG % str(last["mission"])
		if not lines.is_empty() and not PhoneState.has_message(tag):
			PhoneState.receive(get_person(), str(lines[clampi(index, 0, lines.size() - 1)]), tag)
	var trailer := _get_flag("flag_trailer")
	if earns_trailer() and not GameState.has_flag(trailer):
		GameState.set_flag(trailer)
		if not PhoneState.has_message(TRAILER_TAG):
			PhoneState.receive(get_person(), str(get_data().get("trailer", "")), TRAILER_TAG)


## A missed visit can never be played: it leaves the chain, so the next visit can follow.
func _drop_from_chain(mission_id: String) -> void:
	if missions == null or missions.book == null or not missions.book.chains.has(CHAIN):
		return
	var chain: Array = missions.book.chains[CHAIN]
	for index in range(chain.size() - 1, -1, -1):
		if str((chain[index] as Dictionary).get("id", "")) == mission_id:
			chain.remove_at(index)


## The running visit, empty when no visit runs.
func get_running_visit() -> Dictionary:
	if missions == null or missions.run == null:
		return {}
	return get_visit(str(missions.run.mission.get("id", "")))


func get_car() -> JorbenCar:
	return _car


# --- Steps of a running visit -----------------------------------------------------------------

func _check_step() -> void:
	var visit := get_running_visit()
	if visit.is_empty():
		_step_key = ""
		return
	var key := "%s:%d" % [visit["mission"], missions.run.step_index]
	if key == _step_key:
		return
	_step_key = key
	var step := missions.run.get_step()
	if step.has("jorben_at"):
		_run_place = step["jorben_at"]
	_update_prices()
	if is_relay_step(step, "drink_game"):
		_treat()
	elif is_relay_step(step, "drive_game"):
		start_drive()
	_update_place()


## Who has too little money for the rounds gets some from Jorben, so the evening never gets stuck. The rounds that
## are left are counted at the price of the evening, so with Menno's tab on top.
func _treat() -> void:
	var euros := get_rounds_euros()
	if not GameState.can_pay(euros):
		GameState.earn(euros - GameState.get_euros(), str(get_data().get("treat", "")))
		EventBus.message_requested.emit(str(get_data().get("treat", "")))


## What the glasses that are left in the drinking step cost at the cheapest drink of the bar, at least
## "treat_euros". Zero when no drinking step runs.
func get_rounds_euros() -> float:
	var visit := get_running_visit()
	if visit.is_empty() or not is_relay_step(missions.run.get_step(), "drink_game"):
		return 0.0
	var left := maxf(missions.run.get_target() - missions.run.progress, 0.0)
	return maxf(float(get_data().get("treat_euros", 0.0)), get_glass_price(StringName(str(visit["bar"]))) * left)


## The cheapest drink with alcohol of a bar, at the price of now.
static func get_glass_price(bar: StringName) -> float:
	var cheapest := INF
	for item in PriceList.get_shop_goods(bar):
		if PriceList.is_alcohol(item):
			cheapest = minf(cheapest, PriceList.get_shop_price(bar, item))
	return cheapest if is_finite(cheapest) else 0.0


## Spent the money for the rounds on something else halfway: Jorben helps again as soon as a glass is too dear.
func _check_money() -> void:
	var visit := get_running_visit()
	if visit.is_empty() or not is_relay_step(missions.run.get_step(), "drink_game"):
		return
	if not GameState.can_pay(get_glass_price(StringName(str(visit["bar"])))):
		_treat()


# --- Menno's tab --------------------------------------------------------------------------------

## While a visit runs, everything in its bar costs "price_factor" times as much: Menno, a regular nobody ever sees,
## puts everything on the tab of the friends of Jorben. The barman tells the hero at the end of the evening.
func _update_prices() -> void:
	var running := get_running_visit()
	var factor := float(get_data().get("price_factor", 1.0))
	for visit in get_visits():
		var bar := StringName(str(visit["bar"]))
		if running.is_empty() or str(running["bar"]) != String(bar):
			PriceList.set_shop_factor(bar, 1.0)
	if not running.is_empty():
		PriceList.set_shop_factor(StringName(str(running["bar"])), factor)


## Every bar of the visits back to its usual prices.
static func clear_prices() -> void:
	for visit in get_visits():
		PriceList.set_shop_factor(StringName(str(visit["bar"])), 1.0)


## The bar serves the hero no more: Jorben drinks the rest of the rounds, the step is done.
func _check_cut_off() -> void:
	var visit := get_running_visit()
	if visit.is_empty() or not is_relay_step(missions.run.get_step(), "drink_game") or not Drunk.is_cut_off():
		return
	EventBus.message_requested.emit(str(get_data().get("cut_off", "")))
	var left := ceili(missions.run.get_target() - missions.run.progress)
	var id := str(visit["mission"])
	for _glass in left:
		# The step may already be over when the runner went on.
		if missions.run == null or str(missions.run.mission["id"]) != id \
				or not is_relay_step(missions.run.get_step(), "drink_game"):
			break
		_send_relay("drink_game")


func _on_game_event(event: StringName, data: Dictionary) -> void:
	if event != DRANK_EVENT or float(data.get("alcohol", 0.0)) <= 0.0:
		return
	var visit := get_running_visit()
	if visit.is_empty() or not is_relay_step(missions.run.get_step(), "drink_game"):
		return
	if str(data.get("shop", "")) == str(visit["bar"]):
		_send_relay("drink_game")


func _send_relay(key: String) -> void:
	EventBus.game_event.emit(&"minigame_won", {"game": str(get_data().get(key, ""))})


func _on_mission_started(id: StringName) -> void:
	var visit := get_visit(String(id))
	if visit.is_empty():
		return
	_run_place = visit["stand"]
	_driven = ""
	_step_key = ""
	PriceList.set_shop_factor(StringName(str(visit["bar"])), float(get_data().get("price_factor", 1.0)))


func _on_mission_finished(id: StringName) -> void:
	if not get_visit(String(id)).is_empty():
		_end_run()
	refresh()
	update()


func _on_mission_failed(id: StringName, _reason: String) -> void:
	if get_visit(String(id)).is_empty():
		return
	_end_run()
	update()


func _end_run() -> void:
	clear_prices()
	_run_place = null
	_driven = ""
	_step_key = ""
	_remove_car()


# --- Jorben himself ---------------------------------------------------------------------------

## Where Jorben should be now: null when he is not in Hoogland.
func get_wanted_place() -> Variant:
	var visit := get_running_visit()
	if not visit.is_empty():
		if _driven == str(visit["mission"]) or (_car != null and _car.is_driving()):
			return null
		return _run_place
	visit = get_open_visit()
	return null if visit.is_empty() else visit["stand"]


func _update_place() -> void:
	if people == null:
		return
	var wanted: Variant = get_wanted_place()
	if wanted == null:
		if _placed != null:
			people.clear_place(get_person())
			_placed = null
		return
	if _placed != null and typeof(_placed) == typeof(wanted) and _placed == wanted:
		return
	# In the bar and outside he goes along with the hero: he never vanishes before the eyes of the hero.
	if not get_running_visit().is_empty() and _placed != null and player != null:
		var is_inside := WorldPoints.resolve(wanted).origin.y > Missions.INDOOR_HEIGHT
		if is_inside != (player.global_position.y > Missions.INDOOR_HEIGHT):
			return
	people.set_place(get_person(), wanted)
	_placed = wanted


# --- The car ----------------------------------------------------------------------------------

## The car stands while a visit is open or runs, near the player, until it has driven off.
func _update_car() -> void:
	if _car != null and _car.is_driving():
		return
	var visit := get_running_visit()
	if visit.is_empty():
		visit = get_open_visit()
	if visit.is_empty() or _driven == str(visit["mission"]):
		_remove_car()
		return
	var point := str(visit["car"])
	if _car != null and _car_point != point:
		_remove_car()
	var at := WorldPoints.resolve(point)
	if not at.origin.is_finite() or player == null:
		return
	var distance := Vector2(player.global_position.x - at.origin.x, player.global_position.z - at.origin.z).length()
	var reach := float(get_data().get("car_distance", 160.0))
	if _car == null and distance < reach:
		_place_car(point)
	elif _car != null and distance > reach * float(get_data().get("remove_factor", 1.2)):
		_remove_car()


func _place_car(point: String) -> void:
	var type: CarType = load(str(get_data().get("car_type", "")))
	if type == null:
		return
	_car = JorbenCar.new()
	_car.name = "JorbenCar"
	_car.setup(type, Color.from_string(str(get_data().get("car_color", "")), Color.RED))
	_car.gone.connect(_on_car_gone)
	add_child(_car)
	_car.park(WorldPoints.resolve(point))
	_car_point = point
	_free_parking_spot(_car.global_position)


## A parked car of the traffic that stands on the same spot goes away.
func _free_parking_spot(at: Vector3) -> void:
	if traffic == null or traffic.graph == null or traffic.parked == null:
		return
	var spots := traffic.graph.spots
	for first in range(0, spots.size() - 3, 4):
		var number := roundi(first / 4.0)
		var spot := Vector2(float(spots[first]) * 0.01, float(spots[first + 1]) * 0.01)
		if spot.distance_to(Vector2(at.x, at.z)) < 3.0 and traffic.parked.is_occupied(number):
			traffic.parked.take(number)


func _remove_car() -> void:
	if _car == null:
		return
	_car.queue_free()
	_car = null
	_car_point = ""


## Jorben gets in and drives off along the road. When he is gone, the step of the mission is done.
func start_drive() -> void:
	var visit := get_running_visit()
	if visit.is_empty():
		return
	if _car == null:
		_place_car(str(visit["car"]))
	if _car == null:
		_on_car_gone()
		return
	if _car.is_driving():
		return
	var numbers: Dictionary = get_data().get("drive", {})
	var graph: LaneGraph = traffic.graph if traffic != null else null
	var route := build_route(graph, _car.global_transform, WorldPoints.resolve(visit["away"]).origin,
			float(numbers.get("meters", 120.0)), float(numbers.get("lane_search", 24.0)), float(numbers.get("arrive", 6.0)))
	_car.drive(route, numbers)
	_update_place()


func _on_car_gone() -> void:
	var visit := get_running_visit()
	if visit.is_empty():
		_remove_car()
		return
	_driven = str(visit["mission"])
	_remove_car()
	_update_place()
	if is_relay_step(missions.run.get_step(), "drive_game"):
		_send_relay("drive_game")
