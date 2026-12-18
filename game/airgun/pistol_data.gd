class_name PistolData
extends Resource
## Tunable values of the pistol ("Glock") that Harry trades for a LSD-zegel. Aiming and the camera use the values of
## the air rifle; these are the ones that differ. Meters, seconds and euros.

@export_group("Pistol")
@export var reload_seconds: float = 0.45
@export var shot_range: float = 40.0
@export var aim_walk_speed: float = 2.0
## Time after a dry click.
@export var dry_seconds: float = 0.35
## How far the crosshair drifts at level 1, in degrees. Every level of shooting takes the same share away as for
## the air rifle.
@export var sway_degrees: float = 0.6
## A hit on a resident counts as a punch of this strength (0 to 1): enough to knock somebody over.
@export var hit_strength: float = 1.0

@export_group("Noise")
## Every shot is a crime of this kind. The police data has its heat. It only counts when somebody sees it.
@export var crime: StringName = &"shooting"
## Residents within this distance of a shot get a fright and walk or run away.
@export var startle_distance: float = 22.0

@export_group("Muzzle flash")
@export var flash_seconds: float = 0.05
@export var flash_energy: float = 2.5
@export var flash_range: float = 3.0
@export var flash_size: float = 0.07

@export_group("Rounds")
## A box of rounds from the bag of Harry, after the trade. The trade itself gives the rounds of the mission reward.
@export var box_size: int = 15
@export var box_price: float = 30.0
