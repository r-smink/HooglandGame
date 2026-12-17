class_name FarmData
extends Resource
## Tunable values of the farm work, the animals and the prices.

@export_group("Work")
@export var work_width: float = 3.2
## Distance from the tractor origin to the front where the crop is cut.
@export var cut_ahead: float = 2.2
## Slowest speed in m/s at which the machine cuts.
@export var min_work_speed: float = 0.4
## The tractor is held back to about this speed while it cuts.
@export var work_speed_kmh: float = 15.0
@export var grass_per_m2: float = 1.0
@export var maize_kg_per_m2: float = 0.8
@export var grain_kg_per_m2: float = 0.6
@export var regrow_seconds: float = 600.0
## The harvest that fills the trailer completely, for the eye only.
@export var trailer_kg: float = 500.0

@export_group("Milking")
@export var milk_liters: float = 25.0
@export var milk_seconds: float = 4.0
## Every press of the button counts for at least this long.
@export var milk_press_seconds: float = 0.5
@export var milk_refill_seconds: float = 300.0
@export var milk_reach: float = 2.6
## Stamina for every second of milking.
@export var milk_effort_rate: float = 5.0

@export_group("Prices")
@export var tank_prices: Dictionary[StringName, float] = {&"milk": 0.60}
@export var coop_prices: Dictionary[StringName, float] = {&"grass": 0.12, &"maize": 0.18, &"grain": 0.24}

@export_group("Animals")
@export var walk_speed: float = 0.55
@export var hurry_speed: float = 2.6
## Deceleration in m/s2 of a vehicle that drives towards an animal.
@export var vehicle_stop: float = 11.0

@export_group("Distances")
## Fields and herds are visible up to here.
@export var view_distance: float = 620.0
## Single plants are drawn up to here, further away a field is a simple block.
@export var plant_distance: float = 105.0
## Full detail of maize, and of the lower crops.
@export var detail_distance: float = 30.0
@export var low_detail_distance: float = 20.0
@export var herd_active_distance: float = 150.0


func get_yield(crop: StringName) -> float:
	match crop:
		&"grass":
			return grass_per_m2
		&"maize":
			return maize_kg_per_m2
	return grain_kg_per_m2
