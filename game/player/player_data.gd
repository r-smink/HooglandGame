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
## Speed of walking and of hard work while the stamina is empty.
@export var tired_walk_factor: float = 0.6
@export var tired_work_factor: float = 0.5
## Stamina for every second of hard work in a mission.
@export var work_effort_rate: float = 6.0
## Every fitness level above the first makes sprinting and work cost this share less.
@export var stamina_fitness_saving: float = 0.06
## Stamina never drains slower than this share of the normal rate.
@export var stamina_lowest_drain: float = 0.4

@export_group("Health")
@export var health_capacity: float = 100.0
@export var health_recovery_rate: float = 1.5
@export var health_recovery_delay: float = 8.0
## Health only comes back by itself up to this ratio.
@export var health_recovery_limit: float = 0.5
@export var food_health: float = 30.0
## Falling further than this many meters hurts.
@export var safe_fall_height: float = 3.0
@export var fall_damage_per_meter: float = 12.0

@export_group("Without health")
## Seconds on the ground before the screen gets dark.
@export var pass_out_seconds: float = 1.5
## Nothing hurts for this long after waking up.
@export var safe_seconds: float = 4.0
@export var doctor_share: float = 0.1
@export var doctor_max_euros: float = 50.0

@export_group("Punch")
@export var punch_effort: float = 7.0
@export var punch_seconds: float = 0.42
## Moment of the hit, from the start of the punch.
@export var punch_hit_seconds: float = 0.16
@export var punch_reach: float = 1.5
@export var punch_strength: float = 1.0
@export var tired_punch_strength: float = 0.5
