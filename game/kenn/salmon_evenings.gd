class_name SalmonEvenings
extends Node3D
## Kenn asks the hero by message to come and smoke salmon and drink a beer in his back garden. The invite holds for
## that evening. Smoking is a small game; after it they drink one beer and eat the fish, and Kenn says what he thinks
## of it. After enough good evenings he buys the fish that the hero catches, at his own prices.
## When the hero is Kenn himself, Alesha asks him into their own garden, and nobody new buys fish.

## The smoking is over. `rating` is "great", "fine", "burnt" or "cold".
signal evening_finished(score: float, rating: String)

const FILE: String = "res://kenn/salmon_evenings.json"
## GameState.extra[KEY] is {"evenings": 3, "good": 2, "invites": 4, "invite_day": 12, "rolled_day": 12,
## "status": "invited"}.
const KEY: String = "salmon_evenings"
const KENN: StringName = &"kenn"
const HOST_POINT: StringName = &"kenn_garden_host"
const BLIP: StringName = &"SalmonEvening"
## Sent through EventBus.game_event. An evening is over: {"score", "rating", "good", "host"}.
const EVENT: StringName = &"salmon_smoked"
## Kenn buys fish from now on: {}.
const EVENT_BUYS_FISH: StringName = &"kenn_buys_fish"
const INVITED: String = "invited"
const DONE: String = "done"
const GREAT: String = "great"
const FINE: String = "fine"
const BURNT: String = "burnt"
const COLD: String = "cold"
const RESULT_TITLES: Dictionary[String, String] = {
	GREAT: "SALMON_RESULT_GREAT", FINE: "SALMON_RESULT_FINE", BURNT: "SALMON_RESULT_BURNT", COLD: "SALMON_RESULT_COLD"}
const INVITE_TAG: String = "salmon_invite_%d"
const MISSED_TAG: String = "salmon_missed_%d"
const BUYS_FISH_TAG: String = "kenn_buys_fish"
const UPDATE_INTERVAL: float = 0.5
const BLIP_COLOR := Color(0.98, 0.55, 0.4)
## The camera looks over the shoulder of the hero at the smoker.
const CAMERA_TURN: float = 0.6
const CAMERA_PITCH: float = -0.25
## The player was moved by something else when it is further than this from the smoker.
const MOVED_DISTANCE: float = 0.5
## Further away than this the game itself is moving the player, and wakes the player up again.
const TRAVEL_DISTANCE: float = 20.0
## The props are removed this much further away than they are created.
const REMOVE_FACTOR: float = 1.2

static var _data: Dictionary = {}

var player: Player = null
var people: PeopleManager = null
var missions: Missions = null
var hud: SalmonHud = null
## Decides on which days an invite comes. A test may give it a seed.
var random := RandomNumberGenerator.new()

var _garden: SalmonGarden = null
var _game: SalmonGame = null
var _spot: Vector3 = Vector3.ZERO
var _placed: StringName = &""
var _has_blip: bool = false
var _has_sale_prompt: bool = false
var _since_update: float = INF


# --- Data and state ---------------------------------------------------------------------------

## Everything in salmon_evenings.json.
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


## What is saved. A damaged save gives an empty state.
static func get_state() -> Dictionary:
	var stored: Variant = GameState.extra.get(KEY)
	if stored is Dictionary:
		return stored
	var state := {}
	GameState.extra[KEY] = state
	return state


## Evenings that the hero smoked, good or not.
static func get_evenings() -> int:
	return _get_count("evenings")


static func get_good_evenings() -> int:
	return mini(_get_count("good"), get_evenings())


## Good evenings that Kenn wants to see before he buys fish.
static func get_goal() -> int:
	return maxi(roundi(get_number("evenings_for_fish")), 1)


## Who asks the hero over and stands at the smoker: Kenn, or Alesha when the hero is Kenn himself.
static func get_host() -> StringName:
	return StringName(str(get_data().get("host_when_hero" if GameState.hero == KENN else "host", KENN)))


## The hero knows Kenn: from then on invites may come.
static func is_started() -> bool:
	return GameState.is_finished(StringName(str(get_data().get("start_after", ""))))


## An invite for tonight that the hero has not used yet. It ends when the evening does.
static func is_invited() -> bool:
	return _get_status() == INVITED and _get_invite_day() == DayNight.get_day() \
			and DayNight.get_hour() < get_number("evening_until")


## The invite holds and the fire burns: the hero can start smoking.
static func is_evening_on() -> bool:
	return is_invited() and DayNight.get_hour() >= get_number("evening_from")


## Kenn takes the fish of the hero. Never when the hero is Kenn.
static func buys_fish() -> bool:
	var flag := FishTrade.get_buyer_flag(KENN)
	return GameState.hero != KENN and not flag.is_empty() and GameState.has_flag(flag)


static func _get_count(key: String) -> int:
	var value: Variant = get_state().get(key)
	return maxi(int(value), 0) if value is float or value is int else 0


static func _get_status() -> String:
	var status: Variant = get_state().get("status")
	return str(status) if status is String else ""


## The day of the last invite, never later than today.
static func _get_invite_day() -> int:
	return mini(_get_count("invite_day"), DayNight.get_day())


## The host is still in the garden after the smoking, until the evening ends.
static func _is_after_smoking() -> bool:
	return _get_status() == DONE and _get_invite_day() == DayNight.get_day() \
			and DayNight.get_hour() < get_number("evening_until")


# --- Part of the game -------------------------------------------------------------------------

func setup(parts: GameParts) -> void:
	player = parts.player
	people = parts.people
	missions = parts.missions


func _ready() -> void:
	WorldPoints.register(HOST_POINT, SalmonGarden.get_host_place())
	hud = SalmonHud.new()
	hud.name = "Hud"
	add_child(hud)
	if missions != null:
		missions.talk_handlers.append(try_talk)
	EventBus.time_changed.connect(_on_time_changed)
	EventBus.mission_started.connect(_on_mission_changed)
	EventBus.mission_finished.connect(_on_mission_changed)
	EventBus.mission_failed.connect(_on_mission_failed)


func _exit_tree() -> void:
	if is_smoking():
		_release()
	if missions != null:
		missions.talk_handlers.erase(try_talk)
	if people != null and not _placed.is_empty():
		people.clear_place(_placed)
	if _has_blip:
		EventBus.blip_changed.emit(BLIP, Vector3.INF, BLIP_COLOR)


func _process(delta: float) -> void:
	_since_update += delta
	if _since_update >= UPDATE_INTERVAL:
		update()


func _physics_process(delta: float) -> void:
	if not is_smoking():
		return
	if player != null and (player.process_mode != Node.PROCESS_MODE_DISABLED
			or player.global_position.distance_to(_spot) > MOVED_DISTANCE):
		# Somebody else took the player away, for example Robert. The invite still holds.
		_release()
		update()
		return
	# The button that ends the talk before it is not a turn of the fish.
	var can_turn := _game.elapsed >= float(_game.numbers.get("grace", 0.0))
	_game.update(delta, Input.is_action_just_pressed("jump"), Input.is_action_pressed("sprint"),
			can_turn and Input.is_action_just_pressed("interact"))
	if _game.is_over():
		var score := _game.get_score()
		var is_hot := _game.is_mostly_hot()
		_release()
		finish_evening(score, is_hot)


func is_smoking() -> bool:
	return _game != null


## The running game, or null.
func get_game() -> SalmonGame:
	return _game


## The props of the garden, or null when the player is far away.
func get_garden() -> SalmonGarden:
	return _garden


## Looks at the clock: sends an invite, ends one that was not used, and puts the host and the props in the garden.
func update() -> void:
	_since_update = 0.0
	_end_old_invite()
	_try_invite()
	_update_host()
	_update_garden()
	_update_blip()
	_update_sale_prompt()


# --- Invites ----------------------------------------------------------------------------------

## Asks the hero over for tonight. Returns false when today already has an invite.
func invite() -> bool:
	var day := DayNight.get_day()
	var tag := INVITE_TAG % day
	if PhoneState.has_message(tag) or (_get_status() == INVITED and _get_invite_day() == day):
		return false
	var state := get_state()
	var hours := {"from": roundi(get_number("evening_from")), "until": roundi(get_number("evening_until"))}
	PhoneState.receive(get_host(), _pick("invites", _get_count("invites")).format(hours), tag)
	state["invites"] = _get_count("invites") + 1
	state["invite_day"] = day
	state["status"] = INVITED
	return true


## Once per day, in the afternoon: the dice decide whether Kenn feels like smoking.
func _try_invite() -> void:
	var day := DayNight.get_day()
	var hour := DayNight.get_hour()
	if not is_started() or _get_status() == INVITED or _get_count("rolled_day") == day or _is_mission_running():
		return
	if hour < get_number("invite_from") or hour >= get_number("invite_until"):
		return
	var state := get_state()
	var is_first := _get_count("invites") == 0
	state["rolled_day"] = day
	var is_often := not buys_fish() and get_good_evenings() < get_goal()
	var gap := get_number("gap_days" if is_often else "gap_days_after")
	if not is_first and day - _get_invite_day() < gap:
		return
	var chance := get_number("first_chance") if is_first else get_number("chance" if is_often else "chance_after")
	if random.randf() < chance:
		invite()


## An invite that was not used ends with a friendly message. Nothing is lost.
func _end_old_invite() -> void:
	var status := _get_status()
	if status.is_empty() or is_smoking() or is_invited() or _is_after_smoking():
		return
	var state := get_state()
	state["status"] = ""
	if status != INVITED or _get_invite_day() <= 0:
		return
	var tag := MISSED_TAG % _get_invite_day()
	if not PhoneState.has_message(tag):
		PhoneState.receive(get_host(), _pick("missed", _get_count("invites")), tag)


func _is_mission_running() -> bool:
	return missions != null and missions.run != null


# --- The garden -------------------------------------------------------------------------------

## The host waits at the smoker on such an evening, and goes back as soon as a mission needs somebody.
func _update_host() -> void:
	if people == null:
		return
	var host := get_host()
	var is_wanted := (is_evening_on() or _is_after_smoking() or is_smoking()) and not _is_mission_running()
	if not _placed.is_empty() and (not is_wanted or _placed != host):
		people.clear_place(_placed)
		_placed = &""
	if is_wanted and _placed.is_empty():
		people.set_place(host, HOST_POINT)
		_placed = host


## The props are only there while the player is near.
func _update_garden() -> void:
	var place := SalmonGarden.get_place().origin
	var reach := get_number("props_distance")
	var distance := INF
	if player != null and place.is_finite():
		distance = Vector2(player.global_position.x - place.x, player.global_position.z - place.z).length()
	if _garden == null and distance < reach:
		_garden = SalmonGarden.new()
		_garden.name = "Garden"
		add_child(_garden)
		_garden.zone.interacted.connect(func(_who: Player) -> void: start_evening())
	elif _garden != null and distance > reach * REMOVE_FACTOR and not is_smoking():
		_garden.queue_free()
		_garden = null
	if _garden != null:
		_garden.zone.enabled = is_evening_on() and not is_smoking() and not _is_mission_running()
		_garden.set_smoke(is_evening_on() or is_smoking() or _is_after_smoking(), is_smoking())


func _update_blip() -> void:
	var is_shown := is_invited() and not is_smoking()
	if is_shown == _has_blip:
		return
	_has_blip = is_shown
	EventBus.blip_changed.emit(BLIP, SalmonGarden.get_place().origin if is_shown else Vector3.INF, BLIP_COLOR)


# --- The evening ------------------------------------------------------------------------------

## Asked by Missions when the hero talks to somebody. True means: the talk was about salmon or fish.
func try_talk(person: StringName) -> bool:
	if is_smoking():
		return true
	if person == get_host() and is_evening_on() and not _is_mission_running():
		return start_evening()
	return try_sell_fish(person)


## Starts the evening: a few words, then the smoking. Returns false when there is no evening or the hero cannot now.
func start_evening() -> bool:
	if is_smoking() or not is_evening_on() or _is_mission_running():
		return false
	if player != null and (player.is_driving() or not player.can_act()):
		return false
	if missions == null:
		_begin_game()
		return true
	return missions.say_lines(_pick_lines("intro", get_evenings()), _begin_game)


func _begin_game() -> void:
	if is_smoking() or not is_evening_on():
		return
	_game = SalmonGame.new(get_data().get("game", {}))
	hud.game = _game
	if player != null:
		var place := SalmonGarden.get_place()
		var at := place * SalmonGarden.HERO
		var yaw := place.basis.get_euler().y
		_spot = Vector3(at.x, player.global_position.y, at.z)
		# The player stands still and cannot be pushed.
		player.process_mode = Node.PROCESS_MODE_DISABLED
		player.teleport(_spot, yaw)
		if player.camera != null:
			player.camera.yaw = wrapf(yaw + CAMERA_TURN, -PI, PI)
			player.camera.pitch = CAMERA_PITCH
	EventBus.interaction_prompt_changed.emit("")
	update()


func _release() -> void:
	_game = null
	hud.game = null
	if is_instance_valid(player) and player.process_mode == Node.PROCESS_MODE_DISABLED \
			and player.global_position.distance_to(_spot) < TRAVEL_DISTANCE:
		player.process_mode = Node.PROCESS_MODE_INHERIT


## The fish is done: a beer and a plate at the table, an hour later, and what the host thinks of it.
## `is_hot` tells a failed fish apart: burnt, or not smoked at all.
func finish_evening(score: float, is_hot: bool) -> void:
	var is_good := score >= get_number("good_from")
	var rating := GREAT if score >= get_number("great_from") else (FINE if is_good else (BURNT if is_hot else COLD))
	var host := get_host()
	var state := get_state()
	var lines: Array = []
	state["evenings"] = get_evenings() + 1
	if is_good:
		state["good"] = get_good_evenings() + 1
	state["status"] = DONE
	# Somebody who had enough already gets the fish without the glass.
	if not Drunk.is_cut_off():
		lines.append_array(_pick_lines("cheers", get_evenings()))
		EventBus.game_event.emit(&"drank", {"item": str(get_data().get("beer_item", "beer")),
				"alcohol": get_number("beer_glasses"), "shop": String(SalmonGarden.POINT)})
	_eat()
	DayNight.advance(get_number("clock_seconds"))
	lines.append({"who": String(host), "text": _pick(rating, get_evenings())})
	var is_new_buyer := is_good and host == KENN and get_good_evenings() >= get_goal() and not buys_fish()
	if is_new_buyer:
		lines.append_array(_get_pool("unlock"))
		_let_kenn_buy_fish()
	EventBus.game_event.emit(EVENT, {"score": score, "rating": rating, "good": is_good, "host": String(host)})
	hud.show_result(tr(RESULT_TITLES[rating]), tr("SALMON_EFFECT"), _get_count_text(), get_number("result_seconds"))
	if missions != null:
		missions.say_lines(lines)
	evening_finished.emit(score, rating)
	update()


func _eat() -> void:
	if player == null:
		return
	player.health.heal(get_number("health"))
	var stamina := player.stamina
	stamina.current = minf(stamina.current + get_number("stamina"), stamina.capacity)
	stamina.is_exhausted = stamina.is_exhausted and stamina.get_ratio() < stamina.restart_ratio
	EventBus.stamina_changed.emit(stamina.get_ratio())
	EventBus.health_changed.emit(player.health.get_ratio())


func _get_count_text() -> String:
	if get_host() != KENN or (buys_fish() and get_good_evenings() > get_goal()):
		return tr("SALMON_COUNT_FREE") % get_good_evenings()
	return tr("SALMON_COUNT") % [mini(get_good_evenings(), get_goal()), get_goal()]


# --- Selling fish to Kenn ---------------------------------------------------------------------

func _let_kenn_buy_fish() -> void:
	GameState.set_flag(FishTrade.get_buyer_flag(KENN))
	var message := str(get_data().get("unlock_message", ""))
	if not message.is_empty() and not PhoneState.has_message(BUYS_FISH_TAG):
		PhoneState.receive(KENN, message, BUYS_FISH_TAG)
	EventBus.message_requested.emit(tr("KENN_BUYS_FISH") % _get_name(KENN))
	EventBus.game_event.emit(EVENT_BUYS_FISH, {})


## Kenn takes fish at any time, except while the hero works for him: then the catch may be for the mission.
func can_sell_fish() -> bool:
	if not buys_fish() or FishTrade.get_worth(KENN) <= 0.0 or (missions != null and missions.is_talking()):
		return false
	return not _is_mission_running() or StringName(str(missions.run.mission["start"].get("person", ""))) != KENN


## Sells all the fish in the pockets to Kenn when it is him and he buys. Returns false when nothing was sold.
func try_sell_fish(person: StringName) -> bool:
	if person != KENN or not can_sell_fish():
		return false
	var sale := FishTrade.sell_all(KENN)
	EventBus.message_requested.emit(tr("KENN_FISH_SOLD") % [
			_get_name(KENN), DutchFormat.number(sale["kilos"], 1), DutchFormat.euros(sale["euros"])])
	return true


## The prompt at Kenn tells what E does.
func _update_sale_prompt() -> void:
	var kenn := people.get_present(KENN) if people != null else null
	var is_selling := kenn != null and can_sell_fish() and not (get_host() == KENN and is_evening_on())
	if kenn != null and (is_selling or _has_sale_prompt):
		(kenn.get_node("%Talk") as Interactable).prompt_key = "PROMPT_SELL_FISH" if is_selling else "PROMPT_TALK"
	_has_sale_prompt = is_selling


func _get_name(person: StringName) -> String:
	var shown := people.get_display_name(person) if people != null else ""
	return shown if not shown.is_empty() else String(person).capitalize()


# --- Texts ------------------------------------------------------------------------------------

## A pool of the host: lines, or small dialogues.
func _get_pool(pool: String) -> Array:
	var hosts: Variant = get_data().get("hosts")
	var host: Variant = (hosts as Dictionary).get(String(get_host())) if hosts is Dictionary else null
	var found: Variant = (host as Dictionary).get(pool) if host is Dictionary else null
	return found if found is Array else []


## The texts take turns, so the same one does not come twice in a row.
func _pick(pool: String, turn: int) -> String:
	var texts := _get_pool(pool)
	return str(texts[turn % texts.size()]) if not texts.is_empty() else ""


func _pick_lines(pool: String, turn: int) -> Array:
	var talks := _get_pool(pool)
	if talks.is_empty():
		return []
	var talk: Variant = talks[turn % talks.size()]
	return talk if talk is Array else []


# --- Signals ----------------------------------------------------------------------------------

func _on_time_changed(_hour: float) -> void:
	update()


func _on_mission_changed(_mission: StringName) -> void:
	update.call_deferred()


func _on_mission_failed(_mission: StringName, _reason: String) -> void:
	update.call_deferred()
