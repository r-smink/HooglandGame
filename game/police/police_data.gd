class_name PoliceData
extends Resource
## Tunable values of the police. Distances in meters, speeds in m/s. Lists have one value per wanted level 1, 2, 3.

@export_group("Wanted level")
## Heat per crime. Every full point is a star.
@export var heat: Dictionary[StringName, float] = {
	&"reckless": 0.5, &"car_theft": 1.0, &"assault": 1.0, &"hit_and_run": 1.5, &"robbery": 2.0, &"officer": 1.0}
## Crimes that somebody always sees: the cashier, the other driver, Robert himself.
@export var always_seen: Array[StringName] = [&"robbery", &"reckless", &"officer"]
## The same kind of crime within this time is the same crime.
@export var repeat_seconds: float = 1.0
## Heat below one star that is forgotten per second.
@export var cool_per_second: float = 0.01
## How far a resident sees a crime, and how far Robert does.
@export var witness_distance: float = 32.0
@export var sight_distance: float = 85.0
## A player in a vehicle that Robert has not seen yet is only known from this close.
@export var recognize_distance: float = 14.0
## Seconds out of sight before the stars start to blink, and before Robert gives up.
@export var blink_seconds: float = 2.5
@export var lose_seconds: PackedFloat32Array = [16.0, 22.0, 30.0]
## Robert needs time to get there. Longer than this and he gives up.
@export var respond_seconds: float = 110.0
## From further away than this he happened to be closer by.
@export var respond_distance: float = 300.0
@export var respond_start: float = 230.0
## No crimes count for this long after an arrest.
@export var grace_seconds: float = 8.0

@export_group("Driving")
## Share of the normal speed on a road, and the top speed.
@export var speed_factor: PackedFloat32Array = [1.3, 1.6, 1.9]
@export var top_speed: PackedFloat32Array = [19.0, 24.0, 30.0]
## Robert never rams who he follows: he keeps this many meters and brakes this hard for it, in m/s2.
@export var follow_gap: float = 8.5
@export var follow_braking: float = 5.5
## In a hurry every road counts as at least this fast, so Robert also hurries through a quiet street.
@export var hurry_floor: float = 11.0
## How much faster than normal traffic the car gets up to speed.
@export var acceleration_factor: float = 2.2
## Seconds that Robert thinks ahead of the player to cut off.
@export var predict_seconds: PackedFloat32Array = [0.0, 1.5, 3.0]
@export var replan_seconds: float = 1.5
## A parked patrol car is this far to the right of its lane.
@export var roadside: float = 1.9
@export var stand_seconds: Vector2 = Vector2(25.0, 50.0)
## Patrol goals are at most this far from the middle of the village.
@export var patrol_radius: float = 750.0

@export_group("On foot")
@export var run_speed: PackedFloat32Array = [5.5, 6.3, 7.0]
@export var walk_speed: float = 1.6
## Robert gets out when the player is this close to the car, on foot or slow.
@export var step_out_distance: float = 22.0
## Further than this he goes back to his car.
@export var give_up_distance: float = 45.0
@export var greet_distance: float = 2.4

@export_group("Arrest")
@export var fines: PackedFloat32Array = [40.0, 120.0, 300.0]
## Distance from Robert on foot, and from his car, at which the player is caught.
@export var catch_distance: float = 1.9
@export var catch_car_distance: float = 7.5
## Slower than this a vehicle counts as stopped, and after this many seconds it is boxed in.
@export var catch_speed: float = 2.0
@export var catch_seconds: float = 1.4
## Somebody who hides indoors where Robert saw it is found after this time.
@export var indoor_distance: float = 12.0
@export var indoor_seconds: float = 4.0
