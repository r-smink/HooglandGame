class_name WillemBuddy
extends RefCounted
## Training together with Willem (the nickname of `jurn`). In the morning he asks the hero along to the gym, waits
## there for the rest of that day and makes training go faster. After a few days of training together he calls the
## hero his mate and asks him to come to the bike shop by bike, where he turns the bike into an electric one.
##
## This is the state only, saved in GameState. Every system reads it through the static functions, without a
## reference to a node. The parts that act on it are children of Buddy.

const DATA: WillemBuddyData = preload("res://buddy/data/willem_buddy.tres")
## The person id of Willem.
const PERSON: StringName = &"jurn"
## The home id of the bike shop, and the spot in it where Willem stands.
const SHOP: StringName = &"blom"
const SHOP_SPOT: String = "mechanic"
## The spot in every gym where Willem stands.
const GYM_SPOT: String = "buddy"
## GameState.extra[KEY] is {"invite_day": 3, "trained_day": 3, "trainings": 2}.
const KEY: String = "willem"
const FLAG_MATE: StringName = &"willem_mate"
const FLAG_EBIKE: StringName = &"bike_electric"
## Sent through EventBus.game_event.
const EVENT_INVITED: StringName = &"willem_invited"
## With {"trainings": 2}.
const EVENT_TRAINED: StringName = &"willem_trained"
const EVENT_MATE: StringName = &"willem_mate"
const EVENT_EBIKE: StringName = &"bike_made_electric"

enum Place { HOME, GYM, SHOP }


## Not when the hero is Willem himself.
static func is_available() -> bool:
	return GameState.hero != PERSON


static func is_invite_hour() -> bool:
	var hour := DayNight.get_hour()
	return hour >= DATA.invite_from and hour < DATA.invite_until


## Willem asked the hero along today. He waits in the gym until the day is over.
static func is_invited() -> bool:
	return is_available() and _get_number("invite_day") == DayNight.get_day()


## Talking to Willem now gets the hero an invite.
static func can_invite() -> bool:
	return is_available() and is_invite_hour() and not is_invited()


## Returns false when Willem does not ask now.
static func invite() -> bool:
	if not can_invite():
		return false
	_set_number("invite_day", DayNight.get_day())
	EventBus.game_event.emit(EVENT_INVITED, {})
	return true


## What fitness experience is multiplied by right now.
static func get_xp_factor() -> float:
	return DATA.xp_factor if is_invited() else 1.0


static func has_trained_today() -> bool:
	return _get_number("trained_day") == DayNight.get_day()


## Days that the hero trained together with Willem.
static func get_trainings() -> int:
	return _get_number("trainings")


## Call this after a training session that gave experience. Counts one training per day with an invite.
## Returns true when this one counted.
static func note_training() -> bool:
	if not is_invited() or has_trained_today():
		return false
	_set_number("trained_day", DayNight.get_day())
	_set_number("trainings", get_trainings() + 1)
	EventBus.game_event.emit(EVENT_TRAINED, {"trainings": get_trainings()})
	if get_trainings() >= DATA.trainings_for_mate and not is_mate():
		GameState.set_flag(FLAG_MATE)
		EventBus.game_event.emit(EVENT_MATE, {})
	return true


## Willem calls the hero "Maat".
static func is_mate() -> bool:
	return is_available() and GameState.has_flag(FLAG_MATE)


## Willem waits in the bike shop for the hero and his bike.
static func wants_bike() -> bool:
	return is_mate() and not has_electric_bike()


static func has_electric_bike() -> bool:
	return GameState.has_flag(FLAG_EBIKE)


## Call this when Willem has rebuilt the bike.
static func finish_bike() -> void:
	if has_electric_bike():
		return
	GameState.set_flag(FLAG_EBIKE)
	EventBus.game_event.emit(EVENT_EBIKE, {})


## Where Willem is. The gym goes before the shop, until he has trained with a hero whose bike he wants.
static func get_place() -> Place:
	if wants_bike() and (not is_invited() or has_trained_today()):
		return Place.SHOP
	if is_invited():
		return Place.GYM
	return Place.HOME


## A save can be damaged or edited.
static func _get_number(name: String) -> int:
	var stored: Variant = GameState.extra.get(KEY)
	if not stored is Dictionary:
		return 0
	var value: Variant = (stored as Dictionary).get(name)
	return maxi(int(value), 0) if value is int or value is float else 0


static func _set_number(name: String, value: int) -> void:
	var stored: Variant = GameState.extra.get(KEY)
	var numbers: Dictionary = (stored as Dictionary).duplicate() if stored is Dictionary else {}
	numbers[name] = value
	GameState.extra[KEY] = numbers
