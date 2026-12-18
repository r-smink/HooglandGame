class_name TrafficSettings
extends Resource
## Tunable values of the traffic and the parked cars. Distances in meters, speeds in m/s.

@export var types: Array[CarType] = []

@export_group("Amount")
@export var max_cars: int = 24
## Cars per kilometer of lane, for motorway, primary, secondary, tertiary, unclassified, residential, living street.
@export var density: PackedFloat32Array = [12.0, 10.0, 9.0, 8.0, 4.0, 4.5, 2.0]
@export var radius: float = 200.0
@export var remove_radius: float = 235.0
## Cars never appear closer than this, also out of sight.
@export var min_distance: float = 45.0
## Beyond this distance a car is so small that it may appear in view.
@export var far_distance: float = 165.0
@export var max_stolen: int = 4
## A taken car stays until the player is this far away.
@export var stolen_radius: float = 250.0

@export_group("Parked cars")
## Share of the parking spots with a car.
@export_range(0.0, 1.0) var parked_share: float = 0.62
@export var parked_radius: float = 190.0
## Closer than this the detailed model is drawn.
@export var parked_near: float = 55.0
@export var parked_solid: float = 32.0
@export var max_parked_bodies: int = 30

@export_group("Driving")
@export var acceleration: float = 2.2
@export var braking: float = 3.2
@export var emergency_braking: float = 9.0
@export var gap: float = 2.0
## Seconds of distance to the car in front.
@export var headway: float = 0.9
@export var give_way_seconds: float = 3.2
## Seconds at a junction after which a driver goes anyway.
@export var patience: float = 4.5
@export var honk_seconds: float = 2.5
## Seconds behind somebody before a driver goes around, and behind an empty car.
@export var around_seconds: float = 6.0
@export var around_empty_seconds: float = 1.2
@export var around_speed: float = 4.0

@export_group("Traffic lights")
## Seconds of green for the main road and for a side road of a junction.
@export var green_main: float = 20.0
@export var green_side: float = 13.0
## Seconds of green at a crossing for people, and the seconds that the cars wait there.
@export var green_crossing: float = 36.0
@export var walk_seconds: float = 8.0
@export var yellow_seconds: float = 3.5
## Seconds that all lights are red after yellow, so the junction gets empty.
@export var clear_seconds: float = 2.5
## A driver stops for yellow when that takes less braking than this, in m/s2.
@export var yellow_braking: float = 4.0

@export_group("Player")
## Slower than this a car can be taken.
@export var steal_speed: float = 3.5
@export var steal_distance: float = 1.5
## Damage when a car touches the player: a start value and an amount per m/s.
@export var hit_min_speed: float = 1.0
@export var hit_damage: float = 4.0
@export var hit_damage_per_speed: float = 5.0
## Share of the speed of the car that the player gets.
@export var hit_push: float = 0.7
