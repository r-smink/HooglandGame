class_name PoliceData
extends Resource
## Tunable values of the police. Distances in meters, speeds in m/s. Lists have one value per wanted level 1, 2, 3.

@export_group("Wanted level")
## Heat per crime. Every full point is a star.
@export var heat: Dictionary[StringName, float] = {
	&"reckless": 0.5, &"car_theft": 1.0, &"assault": 1.0, &"hit_and_run": 1.5, &"robbery": 2.0, &"burglary": 2.0,
	&"officer": 1.0, &"shooting": 1.5}
## Crimes that somebody always sees: the cashier, the alarm of a shop, the other driver, Robert himself.
@export var always_seen: Array[StringName] = [&"robbery", &"burglary", &"reckless", &"officer"]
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

@export_group("Scanner")
## Seconds between two lines on the radio, so an exchange reads as a talk.
@export var scanner_gap_seconds: float = 2.6
## A new line stays on the screen for this long.
@export var scanner_show_seconds: float = 6.0
## Robert does not report the same kind of thing again within this time.
@export var scanner_repeat_seconds: float = 25.0
## Seconds between two calm lines while he is on patrol, shortest and longest.
@export var scanner_filler_seconds: Vector2 = Vector2(75.0, 170.0)
## One in this many calm lines tells in which street he is.
@export var scanner_position_every: int = 3
## Lines that the app keeps.
@export var scanner_log_size: int = 40
## Seconds between two updates of Robert on the minimap.
@export var scanner_blip_seconds: float = 0.5

@export_group("Hack")
## The hack works from this wanted level and brings it down to the other one.
@export var hack_min_level: int = 2
@export var hack_target_level: int = 1
## Seconds before the next try, after a hack that worked and after one that failed.
@export var hack_cooldown_seconds: float = 120.0
@export var hack_fail_cooldown_seconds: float = 40.0
## Locks to open, per wanted level.
@export var hack_locks: PackedInt32Array = [5, 6, 8]
## Turns per second of the dot on the first lock, and how much faster every next lock is.
@export var hack_turns_per_second: PackedFloat32Array = [0.42, 0.5, 0.6]
@export var hack_speed_gain: float = 0.07
## Share of the ring that is open.
@export var hack_gap_share: PackedFloat32Array = [0.17, 0.14, 0.11]
## Seconds until the trace is complete, and what a press beside the opening costs.
@export var hack_trace_seconds: PackedFloat32Array = [26.0, 24.0, 22.0]
@export var hack_miss_seconds: PackedFloat32Array = [2.0, 2.0, 3.0]
## Seconds that an opened lock is shown before the next one starts.
@export var hack_pause_seconds: float = 0.5
