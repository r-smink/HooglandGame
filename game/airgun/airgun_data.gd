class_name AirGunData
extends Resource
## Tunable values of the air rifle and its targets. Meters, seconds and m/s.

@export_group("Rifle")
@export var reload_seconds: float = 0.8
@export var shot_range: float = 30.0
@export var aim_walk_speed: float = 1.6
## People and vehicles this close to the line of fire block the shot.
@export var safety_radius: float = 0.3

@export_group("Pellets")
## Pellets in a tin, and its price in euros at the crate. Who lives there pays the lower price.
@export var tin_size: int = 50
@export var tin_price: float = 12.0
@export var tin_price_at_home: float = 6.0
## Handed out when the pellets run out during a mission step with targets.
@export var spare_pellets: int = 10
## Time after a dry click.
@export var dry_seconds: float = 0.4

@export_group("Shooting level")
## Experience for a hit. A hit from far gives up to this share more, counted from xp_far_from to the full range.
@export var xp_can: float = 3.0
@export var xp_rat: float = 6.0
@export var xp_far_from: float = 8.0
@export var xp_far_bonus: float = 1.0
## How far the crosshair drifts from the middle at level 1, in degrees, and how many drifts per second.
@export var sway_degrees: float = 0.35
@export var sway_speed: float = 0.45
## Share of the sway and of the reload time that every level above 1 takes away.
@export var sway_less_per_level: float = 0.08
@export var reload_less_per_level: float = 0.03

@export_group("Scope")
@export var scope_price: float = 75.0
@export var scope_price_at_home: float = 40.0
@export var scope_fov: float = 14.0
@export var scope_camera_distance: float = 0.9
## Share of the sway that is left when looking through the scope.
@export var scope_sway: float = 0.4

@export_group("Aiming camera")
@export var camera_distance: float = 1.7
@export var camera_shoulder: float = 0.5
@export var camera_fov: float = 50.0
@export var camera_speed: float = 12.0

@export_group("Targets")
## Targets only exist while the player is this close.
@export var spawn_distance: float = 80.0
@export var can_radius: float = 0.12
@export var can_return_seconds: float = 2.5
@export var rat_radius: float = 0.2
@export var rats_at_once: int = 4
@export var rat_return_seconds: float = 1.2
@export var rat_run_speed: float = 1.9
@export var rat_flee_speed: float = 4.0
@export var rat_hide_seconds: Vector2 = Vector2(0.6, 2.2)
@export var rat_sniff_seconds: Vector2 = Vector2(1.3, 2.4)
## A rat flees from a player or a missed shot that comes this close.
@export var rat_fear_distance: float = 3.5
@export var rat_shot_fear_distance: float = 1.2


func get_reload_seconds(level: int) -> float:
	return reload_seconds * maxf(1.0 - reload_less_per_level * (level - 1), 0.1)


func get_sway_degrees(level: int, is_scoped: bool = false) -> float:
	return sway_degrees * maxf(1.0 - sway_less_per_level * (level - 1), 0.0) * (scope_sway if is_scoped else 1.0)


## Experience for a hit on a "rat" or a "can" from this many meters.
func get_hit_xp(kind: String, distance: float) -> float:
	var far := clampf((distance - xp_far_from) / maxf(shot_range - xp_far_from, 0.1), 0.0, 1.0)
	return (xp_rat if kind == "rat" else xp_can) * (1.0 + xp_far_bonus * far)
