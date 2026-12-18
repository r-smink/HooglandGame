class_name Missions
extends Node3D
## Offers the missions, runs the active one and shows its markers.

const GROUP: StringName = &"missions"
const START_COLORS: Dictionary[String, Color] = {"story": Color(1.0, 0.8, 0.2), "side": Color(0.35, 0.75, 1.0)}
const FRIEND_COLOR: Color = Color(0.95, 0.45, 0.8)
const GOAL_COLOR: Color = Color(1.0, 0.5, 0.15)
const PICKUP_REACH: float = 2.0
const PICKUP_REACH_DRIVING: float = 4.0
const INDOOR_HEIGHT: float = 100.0
const HEIGHT_TOLERANCE: float = 2.5
## Where the player can make an event happen.
const EVENT_PLACES: Dictionary[String, String] = {
	"cow_milked": "meadow_cows", "grass_mown": "field_grass", "fuel_bought": "peut_pump", "bought": "supermarket_door",
}

@export var player: Player
@export var people: PeopleManager
@export var homes: HomeManager
@export var vehicles: Array[RaycastVehicle] = []

var book: MissionBook = null
var run: MissionRun = null

var _offers: Dictionary[String, MissionMarker] = {}
var _offer_blips: Array[StringName] = []
var _goal: MissionMarker = null
var _pickups: Array[Pickup] = []
var _goal_position: Vector3 = Vector3.INF
## Mission goods that were picked up and not delivered yet.
var _carried: Dictionary[StringName, float] = {}
var _is_talking: bool = false
var _entrances: Array[Vector3] = []
var _was_wrong_vehicle: bool = false
## Last known place of the person of a talk step. Somebody who still has to appear does so near the player.
var _talk_position: Vector3 = Vector3.INF
## Missions that play with the two names of the hero, filled when needed.
var _name_jokes: Dictionary[StringName, bool] = {}

@onready var hud: MissionHud = %MissionHud


func _ready() -> void:
	add_to_group(GROUP)
	book = MissionBook.load_all()
	book.use_own_versions(Cast.get_hero())
	for household in HomeManager.load_homes():
		_entrances.append(homes.get_entrance(household))
	EventBus.person_talked.connect(_on_person_talked)
	EventBus.game_event.connect(_on_game_event)
	if player != null:
		player.passed_out.connect(_on_player_passed_out)
	EventBus.flag_set.connect(func(_flag: StringName) -> void: _update_offers.call_deferred())
	EventBus.money_changed.connect(func(_euros: float, _change: float, _reason: String) -> void: _try_to_pay.call_deferred())
	_update_offers.call_deferred()


func _process(delta: float) -> void:
	_update_offer_blips()
	if run == null:
		_update_fish_buyer()
		return
	if not _is_talking:
		run.tick(delta)
	if run != null and not _is_talking:
		_check_step(delta)
	if run != null:
		_update_goal_blip()
		hud.show_goal(run, _get_goal_text(), _get_goal_distance())
	_update_fish_buyer()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("mission_log"):
		hud.toggle_log(_get_log_lines())
	elif event.is_action_pressed("cancel_mission") and run != null:
		_fail("MISSION_CANCELLED")


## The targets that the step needs, see AirgunTargets. Empty when there are none.
func get_spawn() -> Dictionary:
	return run.get_step().get("spawn", {}) if run != null else {}


## How many of an item the player carries for the running mission: picked up or lent, and not delivered yet.
func get_carried(item: StringName) -> float:
	return minf(_carried.get(item, 0.0), GameState.count_item(item))


func is_talking() -> bool:
	return _is_talking or hud.dialogue.visible


func get_display_name(who: String, mission: Dictionary = {}) -> String:
	if MissionBook.is_own(mission) and StringName(who) == Cast.get_hero():
		who = Cast.BOONE
	var person_name := people.get_display_name(StringName(who))
	return person_name if not person_name.is_empty() else get_text(who)


## A text from the data with the names of who plays which role. People get the same names in a whole mission.
func get_text(text: String, mission: Dictionary = {}) -> String:
	# In the own version of a hero everybody already has the right name.
	if not Cast.is_swapped() or MissionBook.is_own(mission):
		return text
	var hero_names := people.get_hero_names()
	return Cast.swap_names(text, hero_names, _has_name_joke(mission, hero_names))


func _get_title(mission: Dictionary) -> String:
	return get_text(str(mission["title"]), mission)


func _has_name_joke(mission: Dictionary, hero_names: PackedStringArray) -> bool:
	if mission.is_empty():
		return false
	var id := StringName(str(mission["id"]))
	if not _name_jokes.has(id):
		var lines: Array = mission["intro"] + mission["outro"]
		for step: Dictionary in mission["steps"]:
			lines.append_array(step.get("lines", []))
		_name_jokes[id] = lines.any(func(line: Dictionary) -> bool:
			return Cast.uses_two_names(str(line["text"]), hero_names))
	return _name_jokes[id]


# Offers

func _update_offers() -> void:
	for marker: MissionMarker in _offers.values():
		marker.queue_free()
	_offers.clear()
	for id in _offer_blips:
		EventBus.blip_changed.emit(id, Vector3.INF, Color.WHITE)
	_offer_blips.clear()
	if run != null:
		return
	for mission in book.get_available():
		var id := str(mission["id"])
		_offer_blips.append(StringName("offer_" + id))
		var start: Dictionary = mission["start"]
		if start.has("at"):
			var at := WorldPoints.resolve(start["at"]).origin
			var marker := MissionMarker.create(_get_color(mission), 1.2, at.y > INDOOR_HEIGHT,
					tr("PROMPT_START_MISSION") % _get_title(mission))
			add_child(marker)
			marker.global_position = at
			marker.used.connect(start_mission.bind(mission))
			_offers[id] = marker


func _update_offer_blips() -> void:
	for blip in _offer_blips:
		var mission := book.by_id[StringName(str(blip).trim_prefix("offer_"))]
		EventBus.blip_changed.emit(blip, _get_reachable(_get_start_position(mission)), _get_color(mission))


func _get_color(mission: Dictionary) -> Color:
	return START_COLORS.get(str(mission["chain"]), FRIEND_COLOR)


func _get_start_position(mission: Dictionary) -> Vector3:
	var start: Dictionary = mission["start"]
	if start.has("person"):
		return people.get_person_position(StringName(str(start["person"])))
	return WorldPoints.resolve(start["at"]).origin


## Targets inside a home are shown at its front door as long as the player is outside.
func _get_reachable(at: Vector3) -> Vector3:
	if not at.is_finite() or at.y < INDOOR_HEIGHT or player.global_position.y > INDOOR_HEIGHT:
		return at
	var nearest := Vector3.INF
	for entrance in _entrances:
		if entrance.distance_squared_to(Vector3(at.x, 0.0, at.z)) < nearest.distance_squared_to(Vector3(at.x, 0.0, at.z)):
			nearest = entrance
	return nearest


func _get_log_lines() -> PackedStringArray:
	var lines := PackedStringArray()
	for mission in book.get_available():
		var distance := player.global_position.distance_to(_get_reachable(_get_start_position(mission)))
		lines.append("%s (%d m)\n   %s" % [
				_get_title(mission), roundi(distance), get_text(str(mission["summary"]), mission)])
	return lines


# Running

func start_mission(mission: Dictionary) -> void:
	if run != null:
		return
	mission = MissionBook.get_version(mission)
	run = MissionRun.new(mission)
	run.step_started.connect(_on_step_started)
	run.finished.connect(_on_steps_done)
	run.failed.connect(_fail)
	_carried.clear()
	_update_offers()
	EventBus.mission_started.emit(StringName(str(mission["id"])))
	hud.show_title(_get_title(mission))
	_say(mission["intro"], run.next_step)


func _say(lines: Array, then: Callable) -> void:
	if lines.is_empty():
		then.call()
		return
	_is_talking = true
	var named: Array[Dictionary] = []
	for line: Dictionary in lines:
		named.append({"who": get_display_name(str(line["who"]), run.mission), "text": get_text(str(line["text"]), run.mission)})
	var speaker := run
	hud.dialogue.say(named, func() -> void:
		_is_talking = false
		if run == speaker:
			then.call())


func _on_step_started(step: Dictionary) -> void:
	_clear_goal()
	_lend(step.get("give", {}))
	_give(step.get("gift", {}))
	var type := run.get_type()
	if type == "talk":
		_talk_position = player.global_position
		return
	_show_goal(type)
	if step.has("lines"):
		_say(step["lines"], _begin_step)
	else:
		_begin_step()


## Items that somebody lends for the mission. What is left goes back when the mission ends.
func _lend(goods: Dictionary) -> void:
	for item: String in goods:
		GameState.add_item(StringName(item), float(goods[item]))
		_carried[StringName(item)] = _carried.get(StringName(item), 0.0) + float(goods[item])


## Things somebody gives for keeps. The player never gets more than this count, also not by starting again.
func _give(goods: Dictionary) -> void:
	for item: String in goods:
		var missing := float(goods[item]) - GameState.count_item(StringName(item))
		if missing > 0.0:
			GameState.add_item(StringName(item), missing)


## Hands over what a talk step asks for. Returns false and takes nothing when something is missing.
func _take(goods: Dictionary) -> bool:
	for item: String in goods:
		if GameState.count_item(StringName(item)) + 0.0001 < float(goods[item]):
			EventBus.message_requested.emit(tr("NOT_ENOUGH_ITEMS") % [GameState.count_item(StringName(item)), goods[item]])
			return false
	for item: String in goods:
		GameState.take_item(StringName(item), float(goods[item]))
		_carried[StringName(item)] = maxf(_carried.get(StringName(item), 0.0) - float(goods[item]), 0.0)
	return true


func _begin_step() -> void:
	_try_to_pay()
	if run == null or run.get_type() != "event":
		return
	# The player may already be where the step wants to go.
	if player.is_driving():
		run.report_event(&"vehicle_entered", {"vehicle": player.vehicle.data.type_id})
	elif homes.is_inside():
		run.report_event(&"home_entered", {"home": homes.get_current_home()})


func _show_goal(type: String) -> void:
	var step := run.get_step()
	if type == "collect":
		var points := run.get_points()
		for index in points.size():
			var pickup := Pickup.new()
			pickup.index = index
			pickup.item = StringName(str(step["item"]))
			pickup.position = WorldPoints.resolve(points[index]).origin
			add_child(pickup)
			_pickups.append(pickup)
	elif type == "race":
		_place_goal(WorldPoints.resolve(run.get_points()[int(run.progress)]).origin, float(step.get("radius", 9.0)))
	elif step.has("at"):
		_place_goal(WorldPoints.resolve(step["at"]).origin, float(step.get("radius", _get_default_radius(type))))


func _get_default_radius(type: String) -> float:
	match type:
		"deliver":
			return 4.0
		"work":
			return 3.0
	return 5.0


func _place_goal(at: Vector3, radius: float) -> void:
	_goal_position = at
	_goal = MissionMarker.create(GOAL_COLOR, radius, at.y > INDOOR_HEIGHT)
	add_child(_goal)
	_goal.global_position = at


func _clear_goal() -> void:
	if _goal != null:
		_goal.queue_free()
		_goal = null
	for pickup in _pickups:
		pickup.queue_free()
	_pickups.clear()
	_goal_position = Vector3.INF
	_was_wrong_vehicle = false
	hud.show_work(0.0)


func _check_step(delta: float) -> void:
	var step := run.get_step()
	match run.get_type():
		"goto":
			if _is_at_goal(float(step.get("radius", 5.0))) and _has_vehicle(step):
				run.advance()
		"race":
			if _is_at_goal(float(step.get("radius", 9.0))) and _has_vehicle(step):
				run.pass_checkpoint()
				_move_checkpoint()
			elif run.progress == 0.0:
				_move_checkpoint()
		"deliver":
			if _is_at_goal(float(step.get("radius", 4.0))):
				_deliver(step)
		"collect":
			_take_pickups(step)
		"work":
			var is_working := _is_at_goal(float(step.get("radius", 3.0))) and not player.is_driving() \
					and Input.is_action_pressed("interact")
			if is_working:
				EventBus.effort_spent.emit(player.data.work_effort_rate * delta)
				run.advance(delta * player.get_work_pace())
			if run != null and run.get_type() == "work":
				hud.show_work(run.progress / run.get_target())


func _move_checkpoint() -> void:
	if run == null or run.get_type() != "race":
		return
	var next := WorldPoints.resolve(run.get_points()[int(run.progress)]).origin
	if next != _goal_position:
		_clear_goal()
		_place_goal(next, float(run.get_step().get("radius", 9.0)))


func _is_at_goal(radius: float) -> bool:
	var at := player.global_position
	var distance := Vector2(at.x - _goal_position.x, at.z - _goal_position.z).length()
	return distance <= radius and absf(at.y - _goal_position.y) < HEIGHT_TOLERANCE


func _has_vehicle(step: Dictionary) -> bool:
	var fits := true
	var wanted := str(step.get("vehicle", "any"))
	if wanted == "foot":
		fits = not player.is_driving()
	elif wanted != "any":
		fits = player.is_driving() and player.vehicle.data.type_id == StringName(wanted)
	if not fits and not _was_wrong_vehicle:
		EventBus.message_requested.emit(tr("NEED_" + str(step["vehicle"]).to_upper()))
	_was_wrong_vehicle = not fits
	return fits


func _deliver(step: Dictionary) -> void:
	var item := StringName(str(step["item"]))
	var count := float(step.get("count", 1))
	if GameState.take_item(item, count):
		_carried[item] = maxf(_carried.get(item, 0.0) - count, 0.0)
		run.advance(count)
	elif not _was_wrong_vehicle:
		_was_wrong_vehicle = true
		EventBus.message_requested.emit(tr("NOT_ENOUGH_ITEMS") % [GameState.count_item(item), count])


func _take_pickups(step: Dictionary) -> void:
	var reach := PICKUP_REACH_DRIVING if player.is_driving() else PICKUP_REACH
	for pickup: Pickup in _pickups.duplicate():
		var offset := player.global_position - pickup.global_position
		if Vector2(offset.x, offset.z).length() > reach or absf(offset.y) > HEIGHT_TOLERANCE:
			continue
		var item := StringName(str(step["item"]))
		GameState.add_item(item)
		_carried[item] = _carried.get(item, 0.0) + 1.0
		_pickups.erase(pickup)
		pickup.queue_free()
		Pickup.play_taken(self, item)
		run.take_pickup(pickup.index)
		return


func _try_to_pay() -> void:
	if run == null or _is_talking or run.get_type() != "pay":
		return
	if GameState.pay(float(run.get_step()["euros"]), _get_title(run.mission)):
		run.advance()


func _on_game_event(event: StringName, data: Dictionary) -> void:
	if event == &"fish_caught":
		FishTrade.note_catch(StringName(str(data.get("fish", ""))), float(data.get("kilos", 0.0)))
	if run != null:
		run.report_event(event, data)


func _on_person_talked(id: StringName) -> void:
	if _is_talking:
		return
	if run != null and run.get_type() == "talk" and StringName(str(run.get_step()["person"])) == id:
		if _take(run.get_step().get("take", {})):
			_say(run.get_step().get("lines", []), run.advance)
		return
	if id == FishTrade.get_buyer() and _can_sell_fish():
		_sell_fish()
		return
	if run == null:
		for mission in book.get_available():
			if StringName(str(mission["start"].get("person", ""))) == id:
				start_mission(mission)
				return
	hud.dialogue.say([{"who": people.get_display_name(id), "text": get_text(people.get_chatter(id))}], Callable())


func _on_steps_done() -> void:
	_clear_goal()
	_say(run.mission["outro"], _finish)


func _finish() -> void:
	var mission := run.mission
	var reward := MissionBook.get_reward(mission)
	var euros := float(reward.get("euros", 0.0))
	var rates: Dictionary = reward.get("euros_per", {})
	for field: String in rates:
		euros += float(rates[field]) * run.tallies.get(field, 0.0)
	_end_run()
	# Finished first: the reward may be something that only the finished mission unlocks.
	GameState.finished_missions[StringName(str(mission["id"]))] = true
	MissionBook.note_finished(mission)
	var items: Dictionary = reward.get("items", {})
	for item: String in items:
		GameState.add_item(StringName(item), float(items[item]))
	for flag: String in reward.get("flags", []):
		GameState.set_flag(StringName(flag))
	GameState.earn(euros, _get_title(mission))
	hud.show_result(tr("MISSION_DONE"), _get_title(mission))
	EventBus.mission_finished.emit(StringName(str(mission["id"])))
	_update_offers()


## Ends the active mission as failed, for example after an arrest.
func fail(reason_key: String) -> void:
	if run != null:
		_fail(reason_key)


func _fail(reason_key: String) -> void:
	var mission := run.mission
	_end_run()
	hud.show_result(tr("MISSION_FAILED"), tr(reason_key))
	EventBus.mission_failed.emit(StringName(str(mission["id"])), reason_key)
	_update_offers()


func _on_player_passed_out() -> void:
	if run != null:
		_fail("MISSION_PASSED_OUT")


func _end_run() -> void:
	for item in _carried:
		GameState.take_item(item, minf(_carried[item], GameState.count_item(item)))
	_carried.clear()
	run = null
	_is_talking = false
	_clear_goal()
	hud.dialogue.clear()
	hud.hide_goal()
	EventBus.blip_changed.emit(&"goal", Vector3.INF, GOAL_COLOR)


# Selling fish

## The buyer takes fish at any time, except while the player works for him: then the catch is for the mission.
func _can_sell_fish() -> bool:
	if _is_talking or FishTrade.get_worth() <= 0.0:
		return false
	return run == null or StringName(str(run.mission["start"].get("person", ""))) != FishTrade.get_buyer()


func _sell_fish() -> void:
	var sale := FishTrade.sell_all()
	EventBus.message_requested.emit(tr("FISH_SOLD") % [
			DutchFormat.number(sale["kilos"], 1), DutchFormat.euros(sale["euros"])])


## The prompt at the buyer tells what E does.
func _update_fish_buyer() -> void:
	var buyer := people.get_present(FishTrade.get_buyer()) if people != null else null
	if buyer != null:
		(buyer.get_node("%Talk") as Interactable).prompt_key = "PROMPT_SELL_FISH" if _can_sell_fish() else "PROMPT_TALK"


# Goal on screen

func _get_goal_at() -> Vector3:
	if run == null:
		return Vector3.INF
	if run.get_type() == "talk":
		var at := people.get_person_position(StringName(str(run.get_step()["person"])))
		if at.is_finite():
			_talk_position = at
		return _talk_position
	if run.get_type() == "collect":
		var nearest := Vector3.INF
		for pickup in _pickups:
			if player.global_position.distance_to(pickup.global_position) < player.global_position.distance_to(nearest):
				nearest = pickup.global_position
		return nearest
	if run.get_type() == "event":
		return _get_event_place(run.get_step())
	return _goal_position


func _get_event_place(step: Dictionary) -> Vector3:
	var event := str(step["event"])
	var wanted: Dictionary = step.get("match", {})
	if step.has("spawn"):
		return WorldPoints.resolve(step["spawn"]["at"]).origin
	if step.has("at"):
		return WorldPoints.resolve(step["at"]).origin
	match event:
		"home_entered":
			return homes.get_entrance(StringName(str(wanted.get("home", ""))))
		"vehicle_entered":
			for vehicle in vehicles:
				if vehicle.data.type_id == StringName(str(wanted.get("vehicle", "car"))):
					return vehicle.global_position
		"crop_harvested":
			return WorldPoints.resolve("field_" + str(wanted.get("crop", "maize"))).origin
		"sold":
			return WorldPoints.resolve("farm_milk_tank" if wanted.get("item", "") == "milk" else "coop").origin
	return WorldPoints.resolve(EVENT_PLACES.get(event, "")).origin


func _update_goal_blip() -> void:
	EventBus.blip_changed.emit(&"goal", _get_reachable(_get_goal_at()), GOAL_COLOR)


func _get_goal_distance() -> float:
	return player.global_position.distance_to(_get_reachable(_get_goal_at()))


func _get_goal_text() -> String:
	var step := run.get_step()
	if step.is_empty():
		return ""
	var text := get_text(str(step["text"]), run.mission)
	var target := run.get_target()
	if run.get_type() in ["collect", "race", "event"] and target > 1.0:
		text += " (%d/%d)" % [floori(run.progress), roundi(target)]
	return text
