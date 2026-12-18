class_name Festival
extends Node3D
## The Dorpsfeest Hoogland: the terrain on the field by Park Schothorst-Noord and the two festival nights.
## - The terrain follows the flags: nothing before fest_storm, a blown-down tent with fest_storm, the whole festival
##   with fest_built. It is only built while the player is within "build_distance".
## - story_fest1 (night 1, the hero is a guard): the clock goes to the evening, the people take their places, the hero
##   wears a yellow vest, Willem walks along, Kenn dances on a table, and the step with "escort" lets him follow the
##   hero to the exit, wobbling. A glass of alcohol fails the mission.
## - story_fest2 (night 2, the hero is a guest): the same places with all the friends, and Kenn may dance this time.
##   Passing out does not fail it: the story is finished anyway. Credits roll at sunrise afterwards.
## Numbers, places and lines are in festival/data/festival.json.

## Kenn (or who plays him) stood at the exit with the hero: {"person": id}.
const ESCORTED_EVENT: StringName = &"kenn_escorted"
const FILE: String = "res://festival/data/festival.json"
const DANCE: String = "dance"
const FOLLOW: String = "follow"
const CALM_GAME: String = "calm_down"
const BAR_SHOP: String = "dorpsfeest"
const VISUAL: String = "Visual"
const PERSON_SCENE: PackedScene = preload("res://people/person_visual.tscn")
## Where the escorted person waits at the cargo bike, in the layout of the terrain.
const TAXI_SPOT := Vector3(-44.2, 0, -5.2)
const TAXI_YAW: float = -90.0

static var _data: Dictionary = {}

var player: Player = null
var people: PeopleManager = null
var missions: Missions = null
## The terrain, null when the player is far away or before the storm.
var grounds: FestivalGrounds = null
## The credits while they roll, else null.
var credits: FestivalCredits = null

var _mission_id: StringName = &""
var _mission: Dictionary = {}
var _placed: Array[StringName] = []
var _leaving: Array[StringName] = []
var _dancer: StringName = &""
var _guard_id: StringName = &""
var _guard: FestivalEscort = null
var _escort_id: StringName = &""
var _escort: FestivalEscort = null
var _is_escort_started: bool = false
var _is_escort_done: bool = false
var _is_finishing_anyway: bool = false
var _crowd: Node3D = null
var _incident: Node3D = null
var _incident_case: String = ""
var _time: float = 0.0
var _since_wave: float = 0.0
var _since_update: float = INF
var _shout_turn: int = 0
var _step_index: int = -1


# --- Data ------------------------------------------------------------------------------------

static func get_data() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		if parsed is Dictionary:
			_data = parsed
		else:
			push_error("Not a data file: " + FILE)
	return _data


static func get_number(key: String) -> float:
	return float(get_data().get(key, 0.0))


static func get_section(key: String) -> Dictionary:
	var section: Variant = get_data().get(key)
	return section if section is Dictionary else {}


## True for the hours of a festival night.
static func is_night_hour(hour: float) -> bool:
	return hour >= get_number("night_from") or hour < get_number("night_until")


## Who plays a role on the festival: somebody else when the role is the hero, see "stand_ins".
static func get_actor(role: StringName) -> StringName:
	var hero := String(Cast.get_hero())
	var stand_ins: Dictionary = get_section("stand_ins").get(hero, {})
	return StringName(str(stand_ins.get(String(role), role)))


## Who stands where during a mission: actor id to a spot ([x, z, yaw]), "dance" or "follow". The hero is never in it.
static func get_plan(mission_id: StringName) -> Dictionary[StringName, Variant]:
	var plan: Dictionary[StringName, Variant] = {}
	var places: Dictionary = get_section("people").get(String(mission_id), {})
	var hero := Cast.get_hero()
	# Somebody who stands in for another role leaves the own spot for that role.
	for is_stand_in: bool in [false, true]:
		for role: String in places:
			var actor := get_actor(StringName(role))
			if (actor != StringName(role)) != is_stand_in or actor == hero:
				continue
			plan[actor] = places[role]
	return plan


static func is_festival_mission(mission_id: StringName) -> bool:
	return (get_data().get("missions", []) as Array).has(String(mission_id))


# --- Part of the game ------------------------------------------------------------------------

func setup(parts: GameParts) -> void:
	player = parts.player
	people = parts.people
	missions = parts.missions


func _ready() -> void:
	EventBus.flag_set.connect(_on_flag_set)
	EventBus.mission_started.connect(_on_mission_started)
	EventBus.mission_finished.connect(_on_mission_finished)
	EventBus.mission_failed.connect(_on_mission_failed)
	EventBus.game_event.connect(_on_game_event)
	EventBus.time_changed.connect(_on_time_changed)


func _exit_tree() -> void:
	if not is_instance_valid(player):
		player = null
	if not is_instance_valid(people):
		people = null
	if not _mission_id.is_empty():
		_end_mission()
	for id in _leaving:
		if people != null:
			people.clear_place(id)
	_leaving.clear()


func _process(delta: float) -> void:
	_time += delta
	_since_update += delta
	if _since_update >= get_number("update_interval"):
		update()
	if not _mission_id.is_empty():
		update_mission(delta)
	_animate_figures(delta)


## Builds or removes the terrain by distance and flags, and switches the lamps.
func update() -> void:
	_since_update = 0.0
	_send_people_home()
	var look := FestivalGrounds.get_state_for_flags()
	var distance := _get_distance()
	var reach := get_number("build_distance")
	if grounds != null and (grounds.state != look or distance > reach * get_number("remove_factor")):
		_remove_grounds()
	if grounds == null and look != FestivalGrounds.State.NONE and distance < reach:
		grounds = FestivalGrounds.new(look, get_section("signs"))
		grounds.name = "Grounds"
		add_child(grounds)
		var tap := grounds.get_tap()
		if tap != null:
			tap.interacted.connect(func(_who: Player) -> void: buy_beer())
	if grounds != null:
		grounds.set_lights(DayNight.get_lamp_power())
		_update_crowd()


func get_mission_id() -> StringName:
	return _mission_id


func get_dancer() -> StringName:
	return _dancer


func get_guard() -> FestivalEscort:
	return _guard


## The running escort, null when nobody is being escorted.
func get_escort() -> FestivalEscort:
	return _escort


func is_escort_done() -> bool:
	return _is_escort_done


func _get_distance() -> float:
	if player == null:
		return INF
	var place := FestivalGrounds.get_place().origin
	if not place.is_finite():
		return INF
	return Vector2(player.global_position.x - place.x, player.global_position.z - place.z).length()


func _remove_grounds() -> void:
	_crowd = null
	_incident = null
	_incident_case = ""
	remove_child(grounds)
	grounds.queue_free()
	grounds = null


func _get_ground_y() -> float:
	if grounds != null:
		return grounds.global_position.y
	return player.global_position.y if player != null else 0.0


# --- The bar ---------------------------------------------------------------------------------

## A beer at the bar of the festival. Returns false when the bar says no.
func buy_beer() -> bool:
	var bar := get_section("bar")
	if Drunk.is_cut_off():
		EventBus.message_requested.emit(tr("FEST_BAR_ENOUGH"))
		return false
	var price := float(bar.get("price", 3.0))
	if not GameState.pay(price, tr("FEST_BAR_REASON")):
		EventBus.message_requested.emit(tr("FEST_BAR_NO_MONEY"))
		return false
	EventBus.game_event.emit(&"drank", {"item": str(bar.get("item", "beer")), "alcohol": float(bar.get("alcohol", 1.0)),
			"shop": BAR_SHOP})
	EventBus.message_requested.emit(tr("FEST_BAR_SERVED"))
	return true


# --- The missions ----------------------------------------------------------------------------

func _on_mission_started(mission_id: StringName) -> void:
	if not is_festival_mission(mission_id):
		return
	if not _mission_id.is_empty():
		_end_mission()
	_mission_id = mission_id
	_mission = missions.run.mission if missions != null and missions.run != null else {}
	_is_escort_started = false
	_is_escort_done = false
	_step_index = -1
	if not is_night_hour(DayNight.get_hour()):
		DayNight.set_hour(get_number("night_hour"))
	_place_people()
	if _is_on_duty() and player != null:
		FestivalVest.put_on(player)
	update()


func _on_mission_finished(mission_id: StringName) -> void:
	if mission_id != _mission_id:
		return
	var is_party := mission_id == StringName(str(get_data().get("party_mission", "")))
	_end_mission()
	if is_party:
		show_credits(_is_finishing_anyway)
	_is_finishing_anyway = false


func _on_mission_failed(mission_id: StringName, reason: String) -> void:
	if mission_id != _mission_id:
		return
	var is_party := mission_id == StringName(str(get_data().get("party_mission", "")))
	if is_party and reason == str(get_data().get("passed_out_reason", "")):
		# Nine glasses on the last night: the hero wakes up at home, and the story is done anyway.
		finish_anyway()
		return
	_end_mission()


## Ends the party mission as finished after it failed by passing out. Does what Missions does when it finishes.
func finish_anyway() -> void:
	var id := _mission_id
	var mission := _mission
	if mission.is_empty() or GameState.is_finished(id):
		_end_mission()
		return
	var reward: Dictionary = MissionBook.get_reward(mission) if mission.has("reward") else {}
	var euros := float(reward.get("euros", 0.0))
	GameState.finished_missions[id] = true
	MissionBook.note_finished(mission)
	var items: Dictionary = reward.get("items", {})
	for item: String in items:
		GameState.add_item(StringName(item), float(items[item]))
	for flag: String in reward.get("flags", []):
		GameState.set_flag(StringName(flag))
	GameState.earn(euros, str(mission.get("title", "")))
	if missions != null:
		missions.hud.show_result(tr("MISSION_DONE"), missions.get_text(str(mission.get("title", "")), mission))
	_is_finishing_anyway = true
	EventBus.mission_finished.emit(id)


func _on_game_event(event: StringName, data: Dictionary) -> void:
	if event != &"drank" or not _is_on_duty() or float(data.get("alcohol", 0.0)) <= 0.0:
		return
	# Robert smells it.
	if missions != null:
		missions.fail(str(get_data().get("drank_reason", "")))


func _is_on_duty() -> bool:
	return not _mission_id.is_empty() and _mission_id == StringName(str(get_data().get("duty_mission", "")))


func _place_people() -> void:
	if people == null:
		return
	var plan := get_plan(_mission_id)
	_dancer = &""
	_guard_id = &""
	_guard = null
	for actor in plan:
		var spot: Variant = plan[actor]
		_leaving.erase(actor)
		if not _placed.has(actor):
			_placed.append(actor)
		if spot is String and spot == DANCE:
			_dancer = actor
			var table := FestivalGrounds.to_world(FestivalGrounds.KENN_TABLE)
			people.set_place(actor, [table.x, table.z, 180.0])
		elif spot is String and spot == FOLLOW:
			_guard_id = actor
			var gate := FestivalGrounds.to_world(FestivalGrounds.SPOTS[&"fest_gate"] + Vector2(-2.5, 1.5))
			people.set_place(actor, [gate.x, gate.z, 0.0])
		elif spot is Array:
			people.set_place(actor, spot)


func _end_mission() -> void:
	_stop_dance()
	_release(_guard_id)
	_release(_escort_id)
	_guard = null
	_escort = null
	_guard_id = &""
	_escort_id = &""
	if player != null:
		FestivalVest.take_off(player)
	_remove_incident()
	if _crowd != null:
		_crowd.queue_free()
		_crowd = null
	for id in _placed:
		if not _leaving.has(id):
			_leaving.append(id)
	_placed.clear()
	_dancer = &""
	_mission_id = &""
	_mission = {}


## People of a night that is over go back to their own place when the player cannot see it.
func _send_people_home() -> void:
	if people == null:
		return
	for id: StringName in _leaving.duplicate():
		var at := people.get_person_position(id)
		if player == null or not at.is_finite() or player.global_position.distance_to(at) > PeopleManager.REMOVE_DISTANCE:
			people.clear_place(id)
			_leaving.erase(id)


## Puts a body back in the hands of the people manager.
func _release(id: StringName) -> void:
	if id.is_empty() or people == null:
		return
	var person := people.get_present(id)
	if person != null:
		person.set_physics_process(true)
		var visual := person.get_node_or_null(VISUAL) as Node3D
		if visual != null:
			visual.rotation.z = 0.0


## One step of a running festival night.
func update_mission(delta: float) -> void:
	var step := missions.run.get_step() if missions != null and missions.run != null else {}
	if step.has("escort"):
		_is_escort_started = true
	if missions != null and missions.run != null and missions.run.step_index != _step_index:
		_step_index = missions.run.step_index
		_move_for_step(_step_index)
	_update_dance(delta)
	_update_guard(delta)
	if step.has("escort") and not _is_escort_done:
		_update_escort(delta, step)
	_update_incident(step)


## Somebody who goes elsewhere for a step, for example Henk to the stage for his speech ("step_places").
func _move_for_step(index: int) -> void:
	var steps: Dictionary = get_section("step_places").get(String(_mission_id), {})
	var moves: Dictionary = steps.get(str(index), {})
	for role: String in moves:
		var actor := get_actor(StringName(role))
		if actor != Cast.get_hero() and people != null:
			people.set_place(actor, moves[role])
			if not _placed.has(actor):
				_placed.append(actor)


# --- Kenn on the table -----------------------------------------------------------------------

## Kenn dances on night 2, and on night 1 until the hero takes him outside.
func is_dancing() -> bool:
	return not _dancer.is_empty() and not _mission_id.is_empty() and (not _is_on_duty() or not _is_escort_started)


func _update_dance(delta: float) -> void:
	if _dancer.is_empty() or people == null:
		return
	var person := people.get_present(_dancer)
	if person == null:
		return
	var visual := person.get_node_or_null(VISUAL) as PersonVisual
	if visual == null:
		return
	if not is_dancing():
		_stop_dance()
		return
	var moves := get_section("table_dance")
	var bob := absf(sin(_time * float(moves.get("bob_speed", 7.0)))) * float(moves.get("bob_height", 0.1))
	visual.position.y = FestivalGrounds.get_table_top() + bob
	visual.rotation.y = sin(_time * float(moves.get("turn_speed", 2.3))) * deg_to_rad(float(moves.get("turn_degrees", 40.0)))
	_since_wave += delta
	if _since_wave >= float(moves.get("wave_every", 3.5)):
		_since_wave = 0.0
		visual.wave(1.6)


func _stop_dance() -> void:
	if _dancer.is_empty() or people == null:
		return
	var person := people.get_present(_dancer)
	var visual := person.get_node_or_null(VISUAL) as Node3D if person != null else null
	if visual != null:
		visual.position = Vector3.ZERO
		visual.rotation.y = 0.0


# --- Walking along ---------------------------------------------------------------------------

## Willem walks with the hero as second guard on night 1.
func _update_guard(delta: float) -> void:
	if _guard_id.is_empty() or player == null or people == null:
		return
	if _guard == null:
		var person := people.get_present(_guard_id)
		if person == null:
			return
		_guard = FestivalEscort.new(person.global_position, get_section("follow"))
	_guard.update(delta, player.global_position)
	_move_body(_guard_id, _guard, delta)


func _update_escort(delta: float, step: Dictionary) -> void:
	if player == null:
		return
	var id := StringName(str(step["escort"]))
	if _escort == null or _escort_id != id:
		var start := Vector3.INF
		var person := people.get_present(id) if people != null else null
		if person != null:
			start = person.global_position
		elif people != null:
			start = people.get_person_position(id)
		if not start.is_finite():
			return
		_stop_dance()
		_escort_id = id
		_escort = FestivalEscort.new(start, get_section("escort"))
		_escort.goal = WorldPoints.resolve(step.get("at", "fest_exit")).origin
		_escort.home = FestivalGrounds.to_world(FestivalGrounds.KENN_TABLE)
		_escort.shouted.connect(_shout)
		_escort.drifted.connect(_shout)
	_escort.update(delta, player.global_position)
	_move_body(_escort_id, _escort, delta)
	if _escort.is_there():
		_hand_over()


## Kenn is outside: the event for the mission, and Alesha puts him in the cargo bike.
func _hand_over() -> void:
	_is_escort_done = true
	var id := _escort_id
	_escort = null
	_escort_id = &""
	EventBus.game_event.emit(ESCORTED_EVENT, {"person": String(id)})
	if people == null:
		return
	var spot := FestivalGrounds.get_place() * TAXI_SPOT
	people.set_place(id, [spot.x, spot.z, TAXI_YAW])
	if not _placed.has(id):
		_placed.append(id)
	var taxi := get_actor(StringName(str(get_data().get("taxi", "alesha"))))
	EventBus.message_requested.emit(tr("FEST_TAXI") % [_get_name(taxi), _get_name(id)])


## The body of somebody who walks along goes where the escort says, with the walk of a person.
func _move_body(id: StringName, walker: FestivalEscort, delta: float) -> void:
	var person := people.get_present(id) if people != null else null
	if person == null:
		return
	person.set_physics_process(false)
	person.global_position = Vector3(walker.position.x, _get_ground_y(), walker.position.z)
	if walker.speed > 0.05:
		person.rotation.y = lerp_angle(person.rotation.y, walker.heading, 1.0 - exp(-8.0 * delta))
	var visual := person.get_node_or_null(VISUAL) as PersonVisual
	if visual != null:
		visual.animate(minf(walker.speed, 4.0), delta)
		visual.rotation.z = sin(_time * 1.7) * 0.08 * clampf(walker.get_number("wobble_width") * 2.0, 0.0, 1.0)


## Something Kenn calls out on the way, cheerful.
func _shout() -> void:
	var key := "kenn_shouts_if_hero" if _escort_id != StringName(str(get_data().get("dancer", "kenn"))) else "kenn_shouts"
	var lines: Array = get_data().get(key, [])
	if lines.is_empty():
		return
	var line := str(lines[_shout_turn % lines.size()])
	_shout_turn += 1
	EventBus.message_requested.emit("%s: %s" % [_get_name(_escort_id), line])


func _get_name(id: StringName) -> String:
	var shown := people.get_display_name(id) if people != null else ""
	return shown if not shown.is_empty() else String(id).capitalize()


# --- Festival-goers --------------------------------------------------------------------------

## A crowd on the terrain while a festival night runs.
func _update_crowd() -> void:
	var is_wanted := not _mission_id.is_empty() and grounds != null and grounds.state == FestivalGrounds.State.BUILT
	if is_wanted and _crowd == null:
		_crowd = Node3D.new()
		_crowd.name = "Crowd"
		grounds.add_child(_crowd)
		var crowd := get_section("crowd")
		var spots: Array = crowd.get("spots", [])
		var random := RandomNumberGenerator.new()
		random.seed = 41
		for index in mini(int(crowd.get("count", 0)), spots.size()):
			var spot: Array = spots[index]
			_add_figure(_crowd, Vector3(float(spot[0]), 0, float(spot[1])), deg_to_rad(float(spot[2])), random)
	elif not is_wanted and _crowd != null:
		_crowd.queue_free()
		_crowd = null


func get_crowd_size() -> int:
	return _crowd.get_child_count() if _crowd != null else 0


## The people of a calm_down step: two men and a beer, somebody in the tent pole, a group at the back fence,
## or two neighbours with their signs. They are there while the step runs.
func _update_incident(step: Dictionary) -> void:
	var wanted := ""
	if str(step.get("minigame", "")) == CALM_GAME and grounds != null:
		wanted = str((step.get("params", {}) as Dictionary).get("case", ""))
	if wanted == _incident_case:
		return
	_remove_incident()
	_incident_case = wanted
	var figures: Array = get_section("incidents").get(wanted, [])
	if figures.is_empty():
		return
	_incident = Node3D.new()
	_incident.name = "Incident"
	grounds.add_child(_incident)
	var random := RandomNumberGenerator.new()
	random.seed = hash(wanted)
	for figure: Array in figures:
		var pose := str(figure[3])
		var body := _add_figure(_incident, Vector3(float(figure[0]), 0, float(figure[1])), deg_to_rad(float(figure[2])), random)
		body.set_meta(&"pose", pose)
		if pose == "climb":
			body.position.y = 1.9
		elif pose.begins_with("sign_"):
			body.hold(_make_sign(str(get_section("signs").get(pose, ""))))


func get_incident_case() -> String:
	return _incident_case


func _remove_incident() -> void:
	if _incident != null:
		_incident.queue_free()
		_incident = null
	_incident_case = ""


func _add_figure(parent: Node3D, at: Vector3, yaw: float, random: RandomNumberGenerator) -> PersonVisual:
	var crowd := get_section("crowd")
	var body: PersonVisual = PERSON_SCENE.instantiate()
	var look := {
		"skin": _pick(crowd.get("skins", []), random, "e0ae88"),
		"hair": _pick(crowd.get("hairs", []), random, "5a4030"),
		"top": _pick(crowd.get("tops", []), random, "4f7a94"),
		"bottom": _pick(crowd.get("bottoms", []), random, "35455c"),
		"height": random.randf_range(1.62, 1.92),
		"build": ["slim", "regular", "broad"][random.randi_range(0, 2)],
		"hair_style": ["short", "ponytail", "long", "curly", "bun"][random.randi_range(0, 4)],
		"hat": ["none", "none", "none", "cap"][random.randi_range(0, 3)],
	}
	body.setup(look)
	body.position = at
	body.rotation.y = yaw
	parent.add_child(body)
	return body


static func _pick(colors: Array, random: RandomNumberGenerator, fallback: String) -> String:
	return str(colors[random.randi_range(0, colors.size() - 1)]) if not colors.is_empty() else fallback


## A sign on a stick with the name of a part of the town.
func _make_sign(text: String) -> Node3D:
	var sign_node := Node3D.new()
	var stick := MeshInstance3D.new()
	var stick_mesh := BoxMesh.new()
	stick_mesh.size = Vector3(0.04, 0.9, 0.04)
	stick.mesh = stick_mesh
	stick.position.y = 0.3
	sign_node.add_child(stick)
	var board := MeshInstance3D.new()
	var board_mesh := BoxMesh.new()
	board_mesh.size = Vector3(0.9, 0.35, 0.03)
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.95, 0.95, 0.95)
	board_mesh.material = white
	board.mesh = board_mesh
	board.position.y = 0.85
	sign_node.add_child(board)
	for facing: float in [0.0, PI]:
		var label := Label3D.new()
		label.text = text
		label.font_size = 18
		label.pixel_size = 0.01
		label.modulate = Color(0.1, 0.3, 0.6)
		label.double_sided = false
		label.transform = Transform3D(Basis(Vector3.UP, facing), Vector3(0, 0.85, 0.02 if facing == 0.0 else -0.02))
		sign_node.add_child(label)
	return sign_node


func _animate_figures(delta: float) -> void:
	if grounds == null or player == null:
		return
	var reach := float(get_section("crowd").get("animate_distance", 45.0))
	if _get_distance() > reach + 60.0:
		return
	for group: Node3D in [_crowd, _incident]:
		if group == null:
			continue
		for child in group.get_children():
			var body := child as PersonVisual
			if body == null:
				continue
			var pose := str(body.get_meta(&"pose", ""))
			if pose == "fist" and not body.is_waving() and fmod(_time + body.position.x, 2.5) < delta:
				body.shake_fist(1.6)
			elif pose == "wave" and fmod(_time + body.position.x, 3.0) < delta:
				body.wave(1.5)
			elif pose == "talk" and fmod(_time, 2.0) < delta:
				body.talk(1.8)
			body.animate(0.0, delta)


# --- The end ---------------------------------------------------------------------------------

## Credits over the terrain at sunrise. With `is_passed_out` Henk adds a line about water.
func show_credits(is_passed_out: bool = false) -> FestivalCredits:
	var settings := get_section("credits")
	if credits != null:
		credits.close()
	DayNight.skip_to(float(settings.get("sunrise_hour", 6.0)))
	var lines: Array = (settings.get("lines", []) as Array).duplicate(true)
	if is_passed_out:
		var extra: Array = settings.get("passed_out_line", [])
		if extra.size() >= 2:
			lines.insert(1, ["line", "%s: %s" % [_get_name(StringName(str(extra[0]))), str(extra[1])]])
	credits = FestivalCredits.new(lines, float(settings.get("seconds", 30.0)))
	credits.name = "Credits"
	credits.closed.connect(func() -> void: credits = null)
	add_child(credits)
	return credits


# --- Signals ---------------------------------------------------------------------------------

func _on_flag_set(_flag: StringName) -> void:
	update.call_deferred()


func _on_time_changed(_hour: float) -> void:
	if grounds != null:
		grounds.set_lights(DayNight.get_lamp_power())
