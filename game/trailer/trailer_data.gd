class_name TrailerData
extends Resource
## Tunable values of the trailer of Jorben. Change trailer/data/trailer.tres to change it.
## Trailer space: the origin is on the ground below the middle of the axle, forward (-Z) points at the drawbar.

@export_group("Shape")
## Width, thickness and length of the flat bed.
@export var bed_size: Vector3 = Vector3(1.6, 0.1, 2.6)
## Height of the top of the bed above the ground.
@export var bed_height: float = 0.55
## Middle of the bed along the trailer, from the axle. A little in front of the axle, so the drawbar carries weight.
@export var bed_center_z: float = -0.1
@export var wheel_radius: float = 0.3
## Distance between the middles of the two wheels.
@export var wheel_track: float = 1.9
## From the axle to the coupling head, along the ground.
@export var hitch_length: float = 3.0
## Height of the coupling head above the ground, standing or hitched.
@export var coupling_height: float = 0.45
@export var paint: Color = Color(0.32, 0.34, 0.36)
@export var wood: Color = Color(0.55, 0.42, 0.26)

@export_group("Hitching")
## Kinds of vehicle (VehicleData.type_id) that can pull it.
@export var tow_types: Array[StringName] = [&"car", &"tractor"]
## The tow ball sits this far behind the body of the car.
@export var hitch_gap: float = 0.2
## The tow ball of a car must be this close to the coupling head.
@export var hitch_reach: float = 1.4
## Faster than this, in m/s, nothing can be hitched.
@export var hitch_max_speed: float = 1.5
## The car must point roughly away from the trailer: largest angle between both in degrees.
@export var hitch_max_angle: float = 50.0
## Largest angle between the car and the trailer while driving, in degrees.
@export var max_bend_degrees: float = 75.0
## The trailer slows the car down a little: newton per m/s.
@export var drag_per_speed: float = 45.0
## When the car is suddenly further than this from where the trailer expects it (it was put somewhere else), the
## trailer jumps straight behind it.
@export var jump_distance: float = 2.5
## How fast the wheels follow a change in the height of the ground, per second.
@export var ground_follow: float = 18.0

@export_group("Loading")
## Places on the bed, in trailer space on top of the bed. Up to two scooters, or one scooter and the bike.
@export var slots: Array[Vector3] = [Vector3(-0.4, 0, -0.1), Vector3(0.4, 0, -0.1)]
## A scooter or the bike can be loaded when it stands this close to the middle of the bed.
@export var load_reach: float = 4.0
## Unloaded things stand this far beside the bed.
@export var unload_gap: float = 0.9
## Something that was moved this far from its place on the bed by somebody else is no longer on it.
@export var release_distance: float = 0.5

@export_group("Home")
## Places at the home of the hero, seen from the start spot like the scooter spots. The first free one wins. The
## trailer stands lengthwise along the front of the house, clear of the car, the scooter spots and the bike spots.
@export var home_spots: Array[Vector3] = [
	Vector3(5.0, 0, -7.2), Vector3(12.6, 0, -2.0), Vector3(-10.6, 0, -2.0), Vector3(-6.2, 0, -7.8),
	Vector3(5.0, 0, -10.2)]
## Room kept free around every scooter and bike spot, in meters.
@export var spot_margin: float = 0.9
@export var blip_color: Color = Color(0.85, 0.7, 0.35)
## Seconds between checks of prompts, saving and the home spot.
@export var check_seconds: float = 0.2
## After loading a game the trailer waits this long for its car to be put back before it stays unhitched.
@export var rehitch_seconds: float = 10.0
