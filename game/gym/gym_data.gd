class_name GymData
extends Resource
## Numbers of training in a gym.

@export_group("Session")
@export var session_seconds: float = 30.0
## Training sessions per game day, in all gyms together.
@export var sessions_per_day: int = 6
## Stamina for a whole session at fitness level 1.
@export var stamina_cost: float = 60.0
## A session only starts with at least this share of the stamina.
@export var start_ratio: float = 0.5
## Fitness experience for a perfect whole session.
@export var xp_full: float = 50.0
## Share of the experience for a session without any good move.
@export var xp_lowest_share: float = 0.3
## A session shorter than this share gives nothing and does not count for the day.
@export var shortest_share: float = 0.15
## The clock moves this many real seconds extra after a whole session.
@export var clock_seconds: float = 45.0
## The stop button only works after this long.
@export var stop_grace: float = 0.6
@export var result_seconds: float = 4.0

@export_group("Treadmill")
## Seconds between two steps at the start and at the end.
@export var beat_seconds: float = 0.62
@export var beat_fastest: float = 0.44
@export var perfect_window: float = 0.07
@export var good_window: float = 0.16
@export var good_points: float = 0.6
## A press far from a step costs this many points.
@export var stray_cost: float = 0.5

@export_group("Bike")
@export var pedal_push: float = 0.1
## Share of the speed that is lost every second.
@export var pedal_drag: float = 0.8
@export var band_low: float = 0.42
@export var band_high: float = 0.7
@export var band_width: float = 0.26
@export var band_period: float = 10.0
## Getting up to speed is not counted.
@export var band_grace: float = 2.0

@export_group("Bench")
## Share of the way up per second, with fresh arms.
@export var lift_rise: float = 0.8
## Every repetition makes the next one this share slower.
@export var lift_fatigue: float = 0.035
@export var lift_slowest: float = 0.5
@export var lift_fall: float = 2.4
## Releasing above this height is a good repetition.
@export var lift_zone: float = 0.8
## Holding the bar at the top longer than this fails.
@export var lift_hold_limit: float = 0.45
## Good repetitions for the best score in a whole session.
@export var lift_target: int = 11

@export_group("Punching bag")
## Seconds between two targets at the start and at the end.
@export var cue_pause: float = 0.7
@export var cue_pause_fastest: float = 0.3
@export var cue_window: float = 0.7
