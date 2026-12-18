class_name NightShopData
extends Resource
## Numbers of the opening hours, the alarm and the app that switches it off. Hours are whole hours of the game
## clock, seconds are real seconds, minutes are minutes on the game clock.

@export_group("Opening hours")
## Open and closing hour by kind of place. A closing hour below the opening hour is after midnight.
## The same hour twice, or 0 and 24, is always open.
@export var hours: Dictionary[StringName, Vector2i] = {
	&"shop": Vector2i(8, 21), &"supermarket": Vector2i(8, 21), &"cafetaria": Vector2i(11, 22),
	&"restaurant": Vector2i(12, 22), &"bar": Vector2i(15, 2), &"gym": Vector2i(7, 22), &"bike_shop": Vector2i(9, 18)}
## Kind of a place by its id. A place that is not listed is a "shop" when its data says "shop": true, and
## a home that never closes otherwise. The field "hours" in the data of a place goes before all of this.
@export var kinds: Dictionary[StringName, StringName] = {
	&"supermarket": &"supermarket", &"ah": &"supermarket", &"nettorama": &"supermarket",
	&"toetje": &"cafetaria", &"hamse": &"cafetaria", &"happy_garden": &"restaurant",
	&"noot": &"bar", &"faam": &"bar", &"kolk": &"bar",
	&"gym_altis": &"gym", &"gym_hamseweg": &"gym", &"blom": &"bike_shop"}
## Minutes before closing at which somebody inside is told.
@export var warn_minutes: float = 20.0
@export var open_color: Color = Color(0.35, 0.95, 0.45)
@export var closed_color: Color = Color(1.0, 0.3, 0.25)

@export_group("Inside at night")
## Share of the light of the lamps and of the room that is left.
@export var lamp_share: float = 0.04
@export var ambient_share: float = 0.12
@export var moon_color: Color = Color(0.62, 0.72, 1.0)
@export var moon_energy: float = 0.5
@export var moon_range: float = 16.0

@export_group("Alarm")
## Seconds from the door to the siren.
@export var alarm_seconds: float = 30.0
@export var alarm_seconds_big: float = 26.0
## Seconds between two beeps at the start and at the end of the countdown.
@export var beep_slow: float = 1.0
@export var beep_fast: float = 0.18
@export var siren_seconds: float = 40.0
## The crime of an alarm that goes off. The police always notice this one.
@export var alarm_crime: StringName = &"burglary"
## The crime of going in, or out with loot, while somebody sees it. Unseen it is no crime at all.
@export var burglary_crime: StringName = &"burglary"
## How far a resident sees the door, when there is no police to ask.
@export var witness_distance: float = 32.0

@export_group("App")
## Shops with a better lock.
@export var big_shops: Array[StringName] = [&"supermarket", &"ah", &"nettorama", &"happy_garden"]
## Times the marker must be stopped in the green zone.
@export var rounds: int = 3
@export var rounds_big: int = 4
## Width of the green zone as a share of the bar, and what is left of it after every hit.
@export var zone: float = 0.24
@export var zone_big: float = 0.19
@export var zone_shrink: float = 0.82
## Times per second that the marker crosses the bar, and how much faster it gets after every hit.
@export var speed: float = 0.75
@export var speed_big: float = 0.95
@export var speed_gain: float = 1.18
## Seconds of the countdown that a miss costs.
@export var miss_seconds: float = 2.0
## Presses in the first moment after the app opens do not count.
@export var grace_seconds: float = 0.5

@export_group("Loot")
## Share of the till that is in it at night.
@export var till_share: float = 0.6
## Seconds of holding the button at the till, and at the shelves.
@export var till_seconds: float = 4.0
@export var grab_seconds: float = 2.5
## Fewest and most goods that one grab gives.
@export var grab_count: Vector2i = Vector2i(2, 4)
## The player may be this far from the till while holding the button.
@export var hold_distance: float = 3.0
