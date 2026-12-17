class_name PlayerData
extends Resource
## Tunable values of the on-foot player. Speeds are in m/s.

@export_group("Movement")
@export var walk_speed: float = 3.2
@export var sprint_speed: float = 7.0
@export var ground_acceleration: float = 28.0
@export var ground_deceleration: float = 34.0
@export var air_acceleration: float = 7.0
@export var turn_speed: float = 12.0

@export_group("Jump")
@export var jump_height: float = 1.15
@export var rise_gravity: float = 18.0
@export var fall_gravity: float = 26.0
## Jumping still works this long after leaving an edge.
@export var coyote_time: float = 0.12
## A jump pressed this long before landing is still performed.
@export var jump_buffer_time: float = 0.12

@export_group("Stamina")
@export var stamina_capacity: float = 100.0
@export var stamina_drain_rate: float = 12.0
@export var stamina_recovery_rate: float = 22.0
@export var stamina_recovery_delay: float = 0.8
@export var stamina_restart_ratio: float = 0.25
