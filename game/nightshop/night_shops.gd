class_name NightShops
extends Node
## Shops, bars and gyms close for the night. Their doors stay shut, and who is inside at closing time is walked
## out. With the app from Rick the hero opens a closed door with the phone. Then the alarm counts down until
## the app switches it off, or the siren goes.
## While a mission runs every place is open: missions come first.

signal alarm_started(shop: StringName, seconds: float)
## The app switched the alarm off.
signal alarm_stopped(shop: StringName)
## The countdown ended: the siren goes.
signal alarm_triggered(shop: StringName)

const DATA: NightShopData = preload("res://nightshop/data/night_shops.tres")
const GROUP: StringName = &"night_shops"
## The app that Rick installs, see PhoneState.
const RICK_APP: StringName = &"rick"
const DOORS_APP: StringName = &"rick_doors"
const CHECK_SECONDS: float = 0.25
const OFFER_SECONDS: float = 2.0
const TILL_ZONE := Vector3(2.4, 2.0, 2.0)
const FLASH_HEIGHT: float = 2.6
## From this far the siren is heard, and from this near it is loud. Meters from the door on the street.
const SIREN_FAR: float = 140.0
const SIREN_NEAR: float = 25.0
## Sent through EventBus.game_event, all with {"shop"}. The hero opened a closed door with the phone.
const EVENT_OPENED: StringName = &"night_shop_opened"
## The countdown started: also {"seconds"}.
const EVENT_ALARM: StringName = &"alarm_started"
const EVENT_ALARM_OFF: StringName = &"alarm_stopped"
const EVENT_ALARM_TRIGGERED: StringName = &"alarm_triggered"
## The till or the shelves were emptied: also {"euros"} and {"items": {item: count}}.
const EVENT_BURGLED: StringName = &"shop_burgled"

var homes: HomeManager = null
var player: Player = null
var missions: Missions = null
var people: PeopleManager = null
var economy: Economy = null
var police: Police = null
var phone: Phone = null

## Every place that closes, with its opening and closing hour.
var _places: Dictionary[StringName, Vector2i] = {}
var _signs: Dictionary[StringName, String] = {}
## Whether the door was open at the last check.
var _door_open: Dictionary[StringName, bool] = {}
var _since_check: float = INF
## Places where somebody inside has a story to start: they stay open.
var _offer_places: Dictionary[StringName, bool] = {}
var _since_offers: float = INF
## The closing place the player is in, or empty.
var _inside: StringName = &""
var _was_open: bool = true
var _is_warned: bool = false
var _has_night_look: bool = false
## Something was taken during this visit.
var _has_loot: bool = false
var _count_shop: StringName = &""
var _count_left: float = 0.0
var _count_total: float = 0.0
var _since_beep: float = 0.0
var _siren_shop: StringName = &""
var _siren_left: float = 0.0
var _time: float = 0.0
## NightShopState.TILL or GOODS while the button is held at the till, or empty.
var _hold: String = ""
var _hold_seconds: float = 0.0
var _zone: Interactable = null
var _moon: OmniLight3D = null
var _flash_inside: OmniLight3D = null
var _flash_street: OmniLight3D = null
var _hud: AlarmHud = null
var _beep: AudioStreamPlayer = null
var _siren: AudioStreamPlayer = null
var _random := RandomNumberGenerator.new()


static func find(from: Node) -> NightShops:
	return from.get_tree().get_first_node_in_group(GROUP) as NightShops if from.is_inside_tree() else null


## Called once by GameParts, before this node enters the tree.
func setup(parts: GameParts) -> void:
	homes = parts.homes
	player = parts.player
	missions = parts.missions
	people = parts.people
	economy = parts.economy
	police = parts.police
	phone = parts.phone


func _ready() -> void:
	add_to_group(GROUP)
	_random.randomize()
	var all := HomeManager.load_homes()
	for id in all:
		if OpeningHours.can_close(id, all[id]):
			_places[id] = OpeningHours.get_hours(id, all[id])
			_signs[id] = str(all[id].get("sign", ""))
	_hud = AlarmHud.new()
	add_child(_hud)
	_beep = AudioStreamPlayer.new()
	_beep.stream = AlarmSounds.get_beep()
	_beep.volume_db = -14.0
	add_child(_beep)
	_siren = AudioStreamPlayer.new()
	_siren.stream = AlarmSounds.get_siren()
	add_child(_siren)
	if homes != null:
		homes.door_tried.connect(_on_door_tried)
		refresh()


func _physics_process(delta: float) -> void:
	if homes == null:
		return
	_time += delta
	update_alarm(delta)
	update_hold(delta, Input.is_action_pressed("interact"))
	_since_check += delta
	_since_offers += delta
	if _since_check >= CHECK_SECONDS:
		refresh()
	_show()


# --- Opening hours --------------------------------------------------------------------------

## True for a shop, a bar or a gym, false for a home.
func can_close(place: StringName) -> bool:
	return _places.has(place)


## Opening and closing hour of a place, OpeningHours.ALWAYS for a home.
func get_hours(place: StringName) -> Vector2i:
	return _places.get(place, OpeningHours.ALWAYS)


func is_mission_running() -> bool:
	return missions != null and missions.run != null


## True while somebody who lives or works in this place has a mission to start that can be done only once.
## A job that comes back every day waits for the opening hour.
func has_offer(place: StringName) -> bool:
	if _since_offers >= OFFER_SECONDS:
		_since_offers = 0.0
		_offer_places.clear()
		if missions != null and missions.book != null and people != null:
			for mission in missions.book.get_available():
				var start: Dictionary = mission.get("start", {})
				if start.has("person") and not MissionBook.is_repeatable(mission):
					_offer_places[StringName(str(people.get_person(StringName(str(start["person"]))).get("household", "")))] = true
	return _offer_places.has(place)


## Homes are always open. Missions come first: every place is open while a mission runs, and a place with a
## mission to start inside stays open too.
func is_open_now(place: StringName) -> bool:
	return not _places.has(place) or is_mission_running() or has_offer(place) \
			or OpeningHours.is_open(_places[place], DayNight.get_hour())


## True when the hero can open this closed door with the phone.
func can_break_in(shop: StringName) -> bool:
	return _places.has(shop) and not is_open_now(shop) and PhoneState.has_app(RICK_APP) \
			and not NightShopState.has(shop, NightShopState.LOCKED)


## What a closed door says, already translated.
func get_door_prompt(shop: StringName) -> String:
	if can_break_in(shop):
		return tr("NIGHT_PROMPT_PHONE")
	if PhoneState.has_app(RICK_APP) and NightShopState.has(shop, NightShopState.LOCKED):
		return tr("NIGHT_PROMPT_LOCKED")
	return tr("NIGHT_PROMPT_CLOSED") % OpeningHours.format(get_hours(shop).x)


## Looks at the clock: closes and opens the doors, and takes care of who is inside. Called a few times per second.
func refresh() -> void:
	_since_check = 0.0
	_update_inside()
	for place in _places:
		var is_open := is_open_now(place)
		_door_open[place] = is_open
		homes.set_door_closed(place, not is_open, "" if is_open else get_door_prompt(place))
		homes.set_door_sign(place, tr("NIGHT_SIGN_OPEN" if is_open else "NIGHT_SIGN_CLOSED"),
				DATA.open_color if is_open else DATA.closed_color)


func _update_inside() -> void:
	var home := homes.get_current_home()
	var shop: StringName = home if _places.has(home) else &""
	if shop != _inside:
		if not _inside.is_empty():
			_on_left(_inside)
		_inside = shop
		# The door as it was a moment ago: who walked in through an open door is a customer.
		_was_open = _door_open.get(shop, true)
		_is_warned = false
		_has_loot = false
	if shop.is_empty():
		return
	var is_open := is_open_now(shop)
	if is_open:
		_set_night_look(shop, false)
		if _count_shop == shop or _siren_shop == shop:
			_end_alarm_quietly()
		if not _was_open:
			EventBus.message_requested.emit(tr("NIGHT_MORNING"))
		elif not _is_warned and not is_mission_running() \
				and OpeningHours.get_minutes_left(_places[shop], DayNight.get_hour()) <= DATA.warn_minutes:
			_is_warned = true
			EventBus.message_requested.emit(tr("NIGHT_CLOSING_SOON") % OpeningHours.format(_places[shop].y))
	elif _was_open:
		# Closing time. Never locked in: the staff walk the hero to the door.
		if not homes.is_moving():
			EventBus.message_requested.emit(tr("NIGHT_CLOSING_NOW"))
			homes.leave()
		return
	else:
		_set_night_look(shop, true)
	_was_open = is_open


func _on_left(shop: StringName) -> void:
	_set_night_look(shop, false)
	_stop_hold()
	if _has_loot:
		report_burglary(homes.get_entrance(shop))
	_has_loot = false


func _on_door_tried(shop: StringName) -> void:
	if can_break_in(shop):
		break_in(shop)
	elif _places.has(shop) and not is_open_now(shop):
		EventBus.message_requested.emit(get_door_prompt(shop))
	else:
		# The hours changed since the last look at the clock.
		refresh()
		homes.enter(shop)


# --- Going in with the app ------------------------------------------------------------------

## Opens a closed door with the phone and goes in. The alarm starts to count, unless it is off already.
func break_in(shop: StringName) -> void:
	if not can_break_in(shop) or homes.is_moving():
		return
	report_burglary(homes.get_entrance(shop))
	EventBus.game_event.emit(EVENT_OPENED, {"shop": String(shop)})
	if not NightShopState.has(shop, NightShopState.OFF):
		start_alarm(shop)
	await homes.enter(shop)
	if is_counting():
		open_app()


## Takes the phone out with the app that stops the alarm.
func open_app() -> void:
	var device := phone if is_instance_valid(phone) else Phone.find(self)
	if device != null and PhoneState.has_app(RICK_APP):
		device.open(DOORS_APP)


## Going in, or out with loot, is a crime only when somebody sees it at the door. The police always notice
## the crime itself, so it is reported only then. Returns whether it was.
func report_burglary(at: Vector3) -> bool:
	if not is_seen(at):
		return false
	EventBus.crime_committed.emit(DATA.burglary_crime, at)
	return true


## The rules of the police for who sees a crime: Robert when he watches the hero, or a resident near enough.
func is_seen(at: Vector3) -> bool:
	if police != null and police.is_watching():
		return true
	var street := get_tree().get_first_node_in_group(Police.WITNESS_GROUP)
	var distance := police.data.witness_distance if police != null and police.data != null else DATA.witness_distance
	return street != null and bool(street.call("has_witness", at, distance))


# --- Alarm ----------------------------------------------------------------------------------

func is_counting() -> bool:
	return not _count_shop.is_empty()


func is_ringing() -> bool:
	return not _siren_shop.is_empty()


## The shop whose alarm counts down, or empty.
func get_alarm_shop() -> StringName:
	return _count_shop


## The shop whose siren goes, or empty.
func get_siren_shop() -> StringName:
	return _siren_shop


## Seconds until the siren goes.
func get_alarm_left() -> float:
	return _count_left


func get_alarm_seconds() -> float:
	return _count_total


func is_big(shop: StringName) -> bool:
	return shop in DATA.big_shops


## A shop that is not closed is a customer's shop: no alarm.
func start_alarm(shop: StringName) -> void:
	if _count_shop == shop:
		return
	if is_counting():
		# Two alarms at once is asking for it.
		trigger_alarm()
	_count_shop = shop
	_count_total = DATA.alarm_seconds_big if is_big(shop) else DATA.alarm_seconds
	_count_left = _count_total
	_since_beep = INF
	alarm_started.emit(shop, _count_total)
	EventBus.game_event.emit(EVENT_ALARM, {"shop": String(shop), "seconds": _count_total})
	EventBus.message_requested.emit(tr("ALARM_STARTED"))


## Lets the countdown and the siren run. Called every physics step.
func update_alarm(delta: float) -> void:
	if is_counting():
		_count_left -= delta
		_since_beep += delta
		var pause := lerpf(DATA.beep_fast, DATA.beep_slow, clampf(_count_left / maxf(_count_total, 0.01), 0.0, 1.0))
		if _since_beep >= pause:
			_since_beep = 0.0
			_beep.play()
		if _count_left <= 0.0:
			trigger_alarm()
	if is_ringing():
		_siren_left -= delta
		if _siren_left <= 0.0:
			_siren_shop = &""


## A mistake in the app costs time.
func add_penalty(seconds: float) -> void:
	if is_counting():
		_count_left = maxf(_count_left - seconds, 0.0)


## The app did its work: the alarm of this shop stays off for the night. False when no alarm counts.
func disarm() -> bool:
	if not is_counting():
		return false
	var shop := _count_shop
	_count_shop = &""
	NightShopState.add(shop, NightShopState.OFF)
	alarm_stopped.emit(shop)
	EventBus.game_event.emit(EVENT_ALARM_OFF, {"shop": String(shop)})
	EventBus.message_requested.emit(tr("ALARM_OFF"))
	return true


## The siren goes: the crime counts for sure, the till locks and the app does not open this door again tonight.
func trigger_alarm() -> void:
	if not is_counting():
		return
	var shop := _count_shop
	_count_shop = &""
	_stop_hold()
	NightShopState.add(shop, NightShopState.LOCKED)
	_siren_shop = shop
	_siren_left = DATA.siren_seconds
	alarm_triggered.emit(shop)
	EventBus.game_event.emit(EVENT_ALARM_TRIGGERED, {"shop": String(shop)})
	EventBus.message_requested.emit(tr("ALARM_TRIGGERED"))
	EventBus.crime_committed.emit(DATA.alarm_crime, homes.get_entrance(shop))


## The shop opened: the staff switch everything off.
func _end_alarm_quietly() -> void:
	_count_shop = &""
	_siren_shop = &""


# --- Loot -----------------------------------------------------------------------------------

## True in a closed shop whose alarm the app switched off, and that did not lock.
func is_silent(shop: StringName) -> bool:
	return _places.has(shop) and not is_open_now(shop) and _count_shop != shop \
			and NightShopState.has(shop, NightShopState.OFF) and not NightShopState.has(shop, NightShopState.LOCKED)


## Euros that are in the till at night.
func get_till(shop: StringName) -> float:
	return floorf(float(PriceList.get_shop(shop).get("till", 0.0)) * DATA.till_share)


## The goods that can be carried out. A glass at the bar is not one of them.
func get_grab_goods(shop: StringName) -> Array[StringName]:
	var goods: Array[StringName] = []
	for item in PriceList.get_shop_goods(shop):
		if not PriceList.is_alcohol(item):
			goods.append(item)
	return goods


func can_take_till(shop: StringName) -> bool:
	return is_silent(shop) and not NightShopState.has(shop, NightShopState.TILL) and get_till(shop) > 0.0


func can_grab_goods(shop: StringName) -> bool:
	return is_silent(shop) and not NightShopState.has(shop, NightShopState.GOODS) and not get_grab_goods(shop).is_empty()


## Empties the till, once per shop per night. Returns the euros.
func take_till(shop: StringName) -> float:
	if not can_take_till(shop):
		return 0.0
	var euros := get_till(shop)
	NightShopState.add(shop, NightShopState.TILL)
	_has_loot = true
	GameState.earn(euros, tr("NIGHT_TILL_REASON") % _signs.get(shop, ""))
	if police != null:
		police.add_loot(euros)
	EventBus.game_event.emit(EVENT_BURGLED, {"shop": String(shop), "euros": euros, "items": {}})
	EventBus.message_requested.emit(tr("NIGHT_TILL_TAKEN") % DutchFormat.euros(euros))
	return euros


## Takes a few goods along, once per shop per night. Returns item to count.
func grab_goods(shop: StringName) -> Dictionary[StringName, int]:
	var taken: Dictionary[StringName, int] = {}
	if not can_grab_goods(shop):
		return taken
	var goods := get_grab_goods(shop)
	for i in _random.randi_range(DATA.grab_count.x, DATA.grab_count.y):
		var item := goods[_random.randi_range(0, goods.size() - 1)]
		taken[item] = taken.get(item, 0) + 1
	NightShopState.add(shop, NightShopState.GOODS)
	_has_loot = true
	var names := PackedStringArray()
	var items: Dictionary[String, int] = {}
	for item in taken:
		GameState.add_item(item, taken[item])
		items[String(item)] = taken[item]
		names.append(("%dx %s" % [taken[item], Shop.get_item_name(item)]) if taken[item] > 1 else Shop.get_item_name(item))
	EventBus.game_event.emit(EVENT_BURGLED, {"shop": String(shop), "euros": 0.0, "items": items})
	EventBus.message_requested.emit(tr("NIGHT_GOODS_TAKEN") % ", ".join(names))
	return taken


## What holding the button at the till does now: NightShopState.TILL, GOODS or empty for nothing.
func get_next_loot(shop: StringName) -> String:
	if can_take_till(shop):
		return NightShopState.TILL
	return NightShopState.GOODS if can_grab_goods(shop) else ""


## The button at the till was pressed: the alarm first, then the till, then the shelves.
func use_till() -> void:
	if _inside.is_empty():
		return
	if _count_shop == _inside:
		open_app()
		return
	_hold = get_next_loot(_inside)
	_hold_seconds = 0.0


func is_holding() -> bool:
	return not _hold.is_empty()


## Share of the time that the button was held, 0.0 to 1.0.
func get_hold_share() -> float:
	return _hold_seconds / maxf(_get_hold_seconds(), 0.01) if is_holding() else 0.0


## Counts while the button is held at the till. Letting go, walking off or an alarm starts all over.
func update_hold(delta: float, is_held: bool) -> void:
	if not is_holding():
		return
	if not is_held or _inside.is_empty() or get_next_loot(_inside) != _hold or not _is_at_till():
		_stop_hold()
		return
	_hold_seconds += delta
	if _hold_seconds < _get_hold_seconds():
		return
	var kind := _hold
	_stop_hold()
	if kind == NightShopState.TILL:
		take_till(_inside)
	else:
		grab_goods(_inside)


func _get_hold_seconds() -> float:
	return DATA.till_seconds if _hold == NightShopState.TILL else DATA.grab_seconds


func _stop_hold() -> void:
	_hold = ""
	_hold_seconds = 0.0


func _is_at_till() -> bool:
	return not is_instance_valid(_zone) or not is_instance_valid(player) \
			or player.global_position.distance_to(_zone.global_position) <= DATA.hold_distance


# --- How it looks and sounds ----------------------------------------------------------------

func is_night_inside() -> bool:
	return _has_night_look


## A closed shop is dark and empty: the lamps are off, the moon shines in and nobody stands at the till.
func _set_night_look(shop: StringName, is_night: bool) -> void:
	_set_staff_hidden(shop, is_night)
	if is_night == _has_night_look:
		return
	_has_night_look = is_night
	for node: Node in [_zone, _moon, _flash_inside]:
		if is_instance_valid(node):
			if node.get_parent() != null:
				node.get_parent().remove_child(node)
			node.queue_free()
	_zone = null
	_moon = null
	_flash_inside = null
	if not is_night:
		if homes.get_current_home() == shop:
			homes.set_light(1.0, 1.0)
		return
	homes.set_light(DATA.lamp_share, DATA.ambient_share)
	var interior := homes.get_interior()
	if interior == null or homes.get_interior_home() != shop:
		return
	_moon = _create_lamp(DATA.moon_color, DATA.moon_energy, DATA.moon_range)
	_moon.position = Vector3(0, 2.4, -2.0)
	interior.add_child(_moon)
	_flash_inside = _create_lamp(AlarmHud.RED, 0.0, 14.0)
	_flash_inside.position = Vector3(0, FLASH_HEIGHT, -3.0)
	interior.add_child(_flash_inside)
	if WorldPoints.has_point(StringName("home_%s_counter" % shop)):
		_zone = _create_zone()
		interior.add_child(_zone)
		_zone.global_transform = homes.get_spot(shop, "counter")
		_zone.interacted.connect(func(_who: Player) -> void: use_till())


## The cashier of the economy goes home for the night, and the till sells nothing.
func _set_staff_hidden(shop: StringName, is_hidden: bool) -> void:
	var counter := economy.counters.get_counter(shop) if economy != null and economy.counters != null else null
	if counter == null:
		return
	if counter.cashier != null:
		counter.cashier.visible = not is_hidden
	counter.shop.enabled = not is_hidden


func _create_lamp(color: Color, energy: float, reach: float) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.light_color = color
	lamp.light_energy = energy
	lamp.omni_range = reach
	lamp.light_specular = 0.2
	lamp.set_meta(HomeManager.KEEP_LIGHT, true)
	return lamp


func _create_zone() -> Interactable:
	var zone := Interactable.new()
	zone.name = "NightTill"
	zone.collision_layer = PhysicsLayers.INTERACTION
	zone.collision_mask = 0
	zone.monitoring = false
	var box := BoxShape3D.new()
	box.size = TILL_ZONE
	var shape := CollisionShape3D.new()
	shape.shape = box
	shape.position.y = TILL_ZONE.y * 0.5
	zone.add_child(shape)
	return zone


## What the till says in the dark, already translated. Empty when there is nothing to do.
func get_till_prompt(shop: StringName) -> String:
	if _count_shop == shop:
		return tr("ALARM_PROMPT_APP")
	if NightShopState.has(shop, NightShopState.LOCKED):
		return tr("ALARM_PROMPT_LOCKED")
	match get_next_loot(shop):
		NightShopState.TILL:
			return tr("NIGHT_PROMPT_TILL")
		NightShopState.GOODS:
			return tr("NIGHT_PROMPT_GOODS")
	return tr("NIGHT_PROMPT_EMPTY") if is_silent(shop) else ""


func _show() -> void:
	if is_instance_valid(_zone):
		var prompt := get_till_prompt(_inside)
		_zone.enabled = not prompt.is_empty() and not is_holding()
		_zone.prompt_key = prompt
	if is_holding():
		_hud.show_hold(tr("NIGHT_HOLD_TILL" if _hold == NightShopState.TILL else "NIGHT_HOLD_GOODS"), get_hold_share())
	else:
		_hud.show_hold("", -1.0)
	var loudness := _get_siren_loudness()
	if is_counting():
		_hud.show_countdown(_count_left, _count_total, tr("ALARM_HINT_APP"))
	elif is_ringing() and loudness > 0.0:
		_hud.show_siren(_time, 1.0 if _inside == _siren_shop else 0.0, tr("ALARM_HINT_LEAVE"))
	else:
		_hud.show_nothing()
	if loudness > 0.0:
		_siren.volume_db = lerpf(-34.0, -10.0, loudness)
		if not _siren.playing:
			_siren.play()
	elif _siren.playing:
		_siren.stop()
	_show_flash()


## 0.0 when the siren is silent or too far away, 1.0 in or at the shop.
func _get_siren_loudness() -> float:
	if not is_ringing():
		return 0.0
	if _inside == _siren_shop or not is_instance_valid(player):
		return 1.0
	var offset := homes.get_entrance(_siren_shop) - player.global_position
	return clampf(inverse_lerp(SIREN_FAR, SIREN_NEAR, Vector2(offset.x, offset.z).length()), 0.0, 1.0)


func _show_flash() -> void:
	var power := 2.5 * (0.5 + 0.5 * sin(_time * TAU / 0.6)) if is_ringing() else 0.0
	if is_instance_valid(_flash_inside):
		_flash_inside.light_energy = power if _inside == _siren_shop else 0.0
	if not is_ringing():
		if is_instance_valid(_flash_street):
			_flash_street.queue_free()
		_flash_street = null
		return
	if not is_instance_valid(_flash_street):
		_flash_street = _create_lamp(AlarmHud.RED, 0.0, 18.0)
		add_child(_flash_street)
	_flash_street.global_position = homes.get_entrance(_siren_shop) + Vector3.UP * FLASH_HEIGHT
	_flash_street.light_energy = power
