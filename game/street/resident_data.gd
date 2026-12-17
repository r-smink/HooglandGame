class_name ResidentData
extends Resource
## Tunable values of the residents on the street.

@export_group("Crowd")
## People around the player for every average activity of the surroundings, from 0 to the last index.
@export var crowd: Array[float] = [0.0, 7.0, 20.0, 28.0, 32.0, 35.0]
@export var activity_radius: float = 90.0
## Nobody appears closer than this, or in plain sight closer than the second distance.
@export var appear_min: float = 25.0
@export var appear_in_sight: float = 105.0
@export var appear_max: float = 120.0
@export var remove_unseen: float = 130.0
@export var remove_distance: float = 150.0
@export var max_created_per_step: int = 2
## Share of the people who appear as a talking pair.
@export_range(0.0, 1.0) var pair_chance: float = 0.15

@export_group("Walking")
@export var walk_speed_min: float = 0.95
@export var walk_speed_max: float = 1.55
@export var angry_speed: float = 1.9
@export var flee_speed: float = 4.6
## Distance to the middle of the pavement. People keep to the right.
@export var lane: float = 0.22
## Chance to stand still for a while at a point of the network.
@export_range(0.0, 1.0) var stand_chance: float = 0.04

@export_group("Hits")
## A hit of at least this strength knocks somebody over. Strength goes from 0 to 1.
@export var knock_strength: float = 0.6
## This many lighter hits in a row do the same.
@export var hits_to_fall: int = 3
@export var lie_seconds_min: float = 1.2
@export var lie_seconds_max: float = 2.2
@export_range(0.0, 1.0) var push_chance: float = 0.2
@export_range(0.0, 1.0) var flee_chance: float = 0.35
## Health that the player loses by a push.
@export var push_damage: float = 4.0
@export var startle_distance: float = 12.0

@export_group("Vehicles")
## Free space next to a vehicle before somebody jumps aside, in meters.
@export var dodge_margin: float = 0.35
@export var dodge_seconds: float = 1.3
@export var reaction_seconds: float = 0.3
## Slower vehicles only push people aside.
@export var tumble_speed: float = 2.0
@export var max_tumble_speed: float = 7.0
