class_name DrunkData
extends Resource
## Numbers of the Drunk system. The level is counted in glasses.

@export_group("Level")
## Seconds of playing in which one glass wears off.
@export var glass_seconds: float = 720.0
## Below this the player is only tipsy: a line, no effects.
@export var tipsy_from: float = 0.5
@export var effects_from: float = 3.0
@export var very_from: float = 6.0
## The bar serves no more alcohol from here.
@export var refuse_from: float = 8.0
## The light goes out. This is also amount 1.0.
@export var pass_out_from: float = 9.0
## What is left after waking up at home.
@export var wake_glasses: float = 1.0
@export var headache_seconds: float = 4.0
## Driving from this level is the crime "reckless".
@export var drive_limit: float = 2.0
@export var drive_speed_kmh: float = 5.0

@export_group("Sobering")
## Glasses that any food or drink without alcohol takes away.
@export var sober_food: float = 0.25
## Glasses per item for what helps more.
@export var sober_items: Dictionary[StringName, float] = {}
## What losing one glass is worth next to a point of health or stamina, when the eat button chooses.
@export var sober_weight: float = 40.0
## The clock jumping forward by this many hours is a night of sleep.
@export var sleep_hours: float = 3.0

@export_group("Screen")
## All at the highest level. Shares are parts of the height of the screen.
@export var blur_share: float = 0.003
@export var sway_share: float = 0.012
@export var turn_degrees: float = 1.4
@export var double_share: float = 0.007
## Speed of the sway. 1.0 is one swing in about seven seconds.
@export var sway_speed: float = 1.0
## Blur with reduced motion, as a multiple of the normal blur.
@export var reduced_blur: float = 1.4

@export_group("Walking")
@export var drift_radians: float = 0.55
@export var swing_seconds: float = 3.4
@export var sprint_factor: float = 0.6
## Seconds of walking between two stumbles at the highest level. Less drunk is less often.
@export var stumble_every: float = 5.0
@export var stumble_seconds: float = 0.45
@export var stumble_radians: float = 1.2
@export var stumble_speed: float = 0.4

@export_group("Driving")
## Share of the steering wheel that drifts at the highest level.
@export var steer_drift: float = 0.3
@export var steer_seconds: float = 6.0
