class_name Smoking
extends Node3D
## Smoking a cigarette from a pack. It calms a little: stamina comes back faster while standing still. It is unhealthy:
## every cigarette costs some health, and several in a short time give a cough and make sprinting cost more for a while.
## All numbers are in data/smoking.json. What must be kept is in GameState.extra["smoking"].

const ACTION: StringName = &"smoke"
const KEY: Key = KEY_K
const ITEM: StringName = &"cigarettes"
const FILE: String = "res://smoking/data/smoking.json"
const SAVE_KEY: String = "smoking"
## Cigarettes left in the pack that is open, 0 when no pack is open.
const OPEN: String = "open"
## How much was smoked lately: every cigarette adds 1.0, and it fades with time.
const LOAD: String = "load"
## Seconds of short breath that are left.
const BREATH: String = "breath"
const PEOPLE_CHECK_SECONDS: float = 0.5

var player: Player = null
var homes: HomeManager = null
var people: PeopleManager = null
## True when the player is inside where smoking is not done. Tests may replace it.
var is_indoors: Callable = Callable()
## Each returns true while the player is busy with something else: a dialogue, fishing, training.
var busy_checks: Array[Callable] = []

var _data: Dictionary = {}
var _seconds_left: float = 0.0
var _drag_time: float = INF
var _since_drag: float = 0.0
var _has_puffed: bool = true
var _cough_in: float = -1.0
var _comment_in: float = -1.0
var _since_people_check: float = 0.0
var _is_short_of_breath: bool = false
var _look: SmokingLook = null
var _sound: AudioStreamPlayer = null
var _hud: CanvasLayer = null
var _hud_label: Label = null


func setup(parts: GameParts) -> void:
	if parts == null:
		return
	player = parts.player
	homes = parts.homes
	people = parts.people
	is_indoors = _is_in_a_building
	if parts.missions != null:
		busy_checks.append(parts.missions.is_talking)
	_add_busy_check(parts.get_tree().get_first_node_in_group(Gym.GROUP) if parts.is_inside_tree() else null, &"is_training")
	_add_busy_check(parts.get_node_or_null("../Fishing"), &"is_active")


func _init() -> void:
	_data = JSON.parse_string(FileAccess.get_file_as_string(FILE))


func _ready() -> void:
	add_action()
	# After the player, whose body poses its arms in every step.
	process_physics_priority = 10
	_look = SmokingLook.new()
	add_child(_look)
	_sound = AudioStreamPlayer.new()
	_sound.volume_db = -9.0
	add_child(_sound)
	_build_hud()
	EventBus.player_entered_vehicle.connect(_on_player_entered_vehicle)


## The action gets its own key when the input settings do not know it yet.
static func add_action() -> void:
	if InputMap.has_action(ACTION):
		return
	InputMap.add_action(ACTION)
	var key := InputEventKey.new()
	key.physical_keycode = KEY
	InputMap.action_add_event(ACTION, key)


## A number of data/smoking.json.
func get_number(key: String) -> float:
	return float(_data[key])


func is_smoking() -> bool:
	return _seconds_left > 0.0


## Seconds that the lit cigarette still lasts.
func get_seconds_left() -> float:
	return _seconds_left


## All cigarettes in the pockets: full packs and the open one.
func get_cigarettes() -> int:
	var packs := floori(GameState.count_item(ITEM))
	if packs < 1:
		return 0
	var open := _get_open()
	var pack_size := roundi(get_number("pack_size"))
	return packs * pack_size if open <= 0 else (packs - 1) * pack_size + open


## How much was smoked lately. One cigarette is 1.0.
func get_load() -> float:
	return float(_get_state().get(LOAD, 0.0))


## True while sprinting costs more stamina, after a cough.
func is_short_of_breath() -> bool:
	return float(_get_state().get(BREATH, 0.0)) > 0.0


## The key of the text that says why no cigarette can be lit now. Empty when it can.
func get_refusal() -> String:
	if player == null or not player.can_act():
		return "SMOKE_BUSY"
	if player.is_driving():
		return "SMOKE_DRIVING"
	if get_cigarettes() < 1:
		# A pack that was put away is not open any more.
		_get_state()[OPEN] = 0
		return "SMOKE_NONE"
	if is_indoors.is_valid() and is_indoors.call():
		return "SMOKE_INDOORS"
	if _is_busy():
		return "SMOKE_BUSY"
	if _get_speed() > get_number("max_speed"):
		return "SMOKE_MOVING"
	if _is_child_near():
		return "SMOKE_CHILD"
	return ""


## Lights one when none is lit, puts it out when one is.
func toggle() -> void:
	if is_smoking():
		stop()
	else:
		light()


## Takes a cigarette from the pack and lights it. False with a message when that cannot be done now.
func light() -> bool:
	if is_smoking():
		return false
	var refusal := get_refusal()
	if not refusal.is_empty():
		EventBus.message_requested.emit(tr(refusal))
		return false
	var left := _take_cigarette()
	var state := _get_state()
	state[LOAD] = get_load() + 1.0
	var health := player.health
	health.hurt(clampf(health.current - get_number("lowest_health"), 0.0, get_number("health_cost")))
	_seconds_left = get_number("seconds")
	_drag_time = 0.0
	_since_drag = 0.0
	_has_puffed = false
	_cough_in = get_number("cough_delay") if get_load() >= get_number("cough_at") else -1.0
	_comment_in = get_number("comment_delay")
	_look.show_for(player)
	_play(SmokingSounds.get_lighter())
	_show_hud(true)
	EventBus.message_requested.emit(tr("SMOKE_LIT") % left if left > 0 else tr("SMOKE_LIT_LAST"))
	EventBus.game_event.emit(&"smoked", {})
	return true


## Puts the cigarette out. `message` is the key of what is told, empty for nothing.
func stop(message: String = "SMOKE_STOPPED") -> void:
	if not is_smoking():
		return
	_seconds_left = 0.0
	_cough_in = -1.0
	_comment_in = -1.0
	_drag_time = INF
	_look.hide_all()
	_show_hud(false)
	if not message.is_empty():
		EventBus.message_requested.emit(tr(message))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(ACTION):
		toggle()


func _physics_process(delta: float) -> void:
	advance(delta)
	_look.pose(delta)


## Moves time on by `delta` seconds: the cigarette burns, the smoke of earlier ones fades from the lungs.
func advance(delta: float) -> void:
	if player == null:
		return
	_recover(delta)
	if not is_smoking():
		return
	if player.is_driving() or not player.can_act() or _get_speed() > get_number("max_speed"):
		stop()
		return
	if (is_indoors.is_valid() and is_indoors.call()) or _is_busy():
		stop()
		return
	_since_people_check += delta
	if _since_people_check >= PEOPLE_CHECK_SECONDS:
		_since_people_check = 0.0
		if _is_child_near():
			stop("SMOKE_CHILD")
			return
	if _get_speed() < get_number("standing_speed"):
		_calm(delta)
	_update_drag(delta)
	if _cough_in >= 0.0:
		_cough_in -= delta
		if _cough_in < 0.0:
			_cough()
	if _comment_in >= 0.0:
		_comment_in -= delta
		if _comment_in < 0.0:
			_let_a_friend_comment()
	_seconds_left -= delta
	if _seconds_left <= 0.0:
		_seconds_left = 0.01
		stop("SMOKE_DONE")


## Stamina comes back faster than it does by itself, by the share that the data gives.
func _calm(delta: float) -> void:
	var stamina := player.stamina
	stamina.current = minf(stamina.current + stamina.recovery_rate * (get_number("calm_factor") - 1.0) * delta, stamina.capacity)
	if stamina.is_exhausted and stamina.get_ratio() >= stamina.restart_ratio:
		stamina.is_exhausted = false


## What was smoked fades, and so does the short breath. Sprinting costs more while it lasts.
func _recover(delta: float) -> void:
	var state := _get_state()
	if get_load() > 0.0:
		state[LOAD] = maxf(get_load() - delta / get_number("recover_seconds"), 0.0)
	var breath := float(state.get(BREATH, 0.0))
	if breath > 0.0:
		breath = maxf(breath - delta, 0.0)
		state[BREATH] = breath
		if breath <= 0.0:
			EventBus.message_requested.emit(tr("SMOKE_BREATH_BACK"))
	if (breath > 0.0) != _is_short_of_breath:
		_is_short_of_breath = breath > 0.0
		player.stamina.drain_rate = player.data.stamina_drain_rate * (get_number("short_breath_drain") if _is_short_of_breath else 1.0)


func _cough() -> void:
	var stamina := player.stamina
	stamina.current = maxf(stamina.current - get_number("cough_stamina"), 0.0)
	stamina.is_exhausted = stamina.is_exhausted or is_zero_approx(stamina.current)
	_get_state()[BREATH] = get_number("short_breath_seconds")
	_play(SmokingSounds.get_cough())
	var body := _get_body()
	if body != null:
		body.shake_head(0.9)
	EventBus.message_requested.emit(tr("SMOKE_COUGH"))


## Now and then the hand goes to the mouth: a drag, and a cloud when it comes down again.
func _update_drag(delta: float) -> void:
	var seconds := get_number("drag_seconds")
	_since_drag += delta
	if _drag_time >= seconds and _since_drag >= get_number("drag_interval"):
		_drag_time = 0.0
		_since_drag = 0.0
		_has_puffed = false
		_play(SmokingSounds.get_inhale())
	if _drag_time < seconds:
		_drag_time += delta
		var share := _drag_time / seconds
		_look.lift = smoothstep(0.0, 0.25, share) * (1.0 - smoothstep(0.75, 1.0, share))
		if share > 0.8 and not _has_puffed:
			_has_puffed = true
			_look.puff()
	else:
		_look.lift = 0.0


## A grown-up friend who stands close says something dry about it. Children never do: nobody smokes near them.
func _let_a_friend_comment() -> void:
	if people == null:
		return
	var nearest: StringName = &""
	var nearest_distance := get_number("comment_distance")
	for id in people.get_ids():
		if not people.is_around(id) or _is_child(id):
			continue
		var distance := people.get_person_position(id).distance_to(player.global_position)
		if distance < nearest_distance:
			nearest = id
			nearest_distance = distance
	if nearest.is_empty():
		return
	var line := 1 + randi() % roundi(get_number("comment_lines"))
	EventBus.message_requested.emit("%s: \"%s\"" % [people.get_display_name(nearest), tr("SMOKE_COMMENT_%d" % line)])


func _is_child_near() -> bool:
	if people == null:
		return false
	for id in people.get_ids():
		if _is_child(id) and people.is_around(id) \
				and people.get_person_position(id).distance_to(player.global_position) < get_number("child_distance"):
			return true
	return false


func _is_child(id: StringName) -> bool:
	return str(people.get_person(id).get("kind", "adult")) != "adult"


## Takes one cigarette, opening a new pack when needed. Returns how many are left in the open pack.
func _take_cigarette() -> int:
	var open := _get_open()
	if open <= 0:
		open = roundi(get_number("pack_size"))
	open -= 1
	_get_state()[OPEN] = open
	if open == 0:
		GameState.take_item(ITEM)
	return open


func _get_open() -> int:
	return roundi(float(_get_state().get(OPEN, 0)))


## The saved part. It is read from the game state every time, because a saved game is loaded after we are made.
func _get_state() -> Dictionary:
	if not GameState.extra.get(SAVE_KEY) is Dictionary:
		GameState.extra[SAVE_KEY] = {}
	return GameState.extra[SAVE_KEY]


func _get_speed() -> float:
	return Vector2(player.velocity.x, player.velocity.z).length()


func _is_busy() -> bool:
	for check in busy_checks:
		if check.is_valid() and check.call():
			return true
	return false


## At home the hero may do as he likes. In shops, gyms and the homes of friends it is not done.
func _is_in_a_building() -> bool:
	if homes == null or not homes.is_inside():
		return false
	return homes.get_current_home() != HomeManager.get_household(GameState.hero)


func _add_busy_check(node: Node, method: StringName) -> void:
	if node != null and node.has_method(method):
		busy_checks.append(Callable(node, method))


func _get_body() -> Boone:
	var visual := player.get_node_or_null(SmokingLook.BODY_PATH)
	if visual == null:
		return null
	for child in visual.get_children():
		if child is Boone:
			return child
	return null


func _on_player_entered_vehicle(_vehicle: RaycastVehicle) -> void:
	stop()


func _play(sound: AudioStream) -> void:
	_sound.stream = sound
	_sound.play()


func _build_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.layer = 2
	_hud.visible = false
	add_child(_hud)
	_hud_label = Label.new()
	_hud_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_hud_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_hud_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hud_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hud_label.position.y -= 150.0
	_hud_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_label.add_theme_font_size_override("font_size", 20)
	_hud_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.8))
	_hud_label.add_theme_constant_override("outline_size", 6)
	_hud.add_child(_hud_label)


func _show_hud(is_shown: bool) -> void:
	_hud.visible = is_shown
	if is_shown:
		_hud_label.text = tr("SMOKE_HUD") % [get_cigarettes(), OS.get_keycode_string(KEY)]
