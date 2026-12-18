class_name FishingData
extends Resource
## Tunable values of the fishing. Meters, seconds and kilos.

@export_group("Water")
## The prompt appears this close to a water edge.
@export var reach: float = 3.0
## Fishing stops when the player ends up this far from where it started.
@export var leave_distance: float = 2.5

@export_group("Cast")
@export var cast_min: float = 1.5
@export var cast_max: float = 13.0
## Holding the button this long gives the farthest cast.
@export var charge_seconds: float = 1.1
@export var fly_seconds: float = 0.7

@export_group("Wait and bite")
## Shortest and longest wait for a bite.
@export var wait_seconds: Vector2 = Vector2(5.0, 13.0)
## Share of the wait that each fishing level above 1 takes off.
@export var wait_level_cut: float = 0.05
## Bait to a factor on the wait.
@export var bait_wait: Dictionary[StringName, float] = {&"worms": 0.8, &"corn": 1.0, &"bread": 1.1, &"roach": 1.5}
## Kind of water to a factor on the wait.
@export var water_wait: Dictionary[StringName, float] = {&"ditch": 0.85, &"canal": 1.0, &"pond": 1.0, &"lake": 1.15}
## Time to strike after the float dips, and what each level above 1 adds.
@export var bite_seconds: float = 0.9
@export var bite_level_bonus: float = 0.07
## Most small tugs before the real bite.
@export var max_nibbles: int = 2

@export_group("Catch")
@export var species: Array[FishSpecies] = []
## Chance of a carp instead of a roach on corn or bread, per kind of water.
@export var carp_chance: Dictionary[StringName, float] = {&"ditch": 0.12, &"canal": 0.4, &"pond": 0.6, &"lake": 0.7}
@export var corn_carp_bonus: float = 0.1
@export var carp_level_bonus: float = 0.02
## Pike only bites from this fishing level.
@export var pike_level: int = 5
## Chance of an old boot or a bike frame.
@export var junk_chance: float = 0.07
@export var junk_xp: float = 2.0
## Open water of this width in meters holds the heaviest fish. Narrow water only the share below of the range.
@export var big_water_width: float = 24.0
@export var small_water_share: float = 0.3
## Higher means more small fish. Each level above 1 takes the cut off.
@export var weight_skew: float = 2.4
@export var weight_level_cut: float = 0.12

@export_group("Reeling")
## The line is safe between these tensions, 0.0 to 1.0.
@export var tension_low: float = 0.22
@export var tension_high: float = 0.8
@export var tension_start: float = 0.5
## Tension per second from reeling, from letting go, and from a fish that pulls with full strength.
@export var reel_rise: float = 0.6
@export var slack_fall: float = 0.75
@export var pull_rise: float = 0.55
## Seconds above the safe zone before the line snaps, and below it before the fish gets off.
@export var snap_seconds: float = 0.9
@export var escape_seconds: float = 1.8
## Meters per second that the fish comes in, and swims away when the line is slack.
@export var reel_speed: float = 2.2
@export var run_speed: float = 1.2
## Extra meters of line that the strongest fish takes before it can be brought in.
@export var fight_line: float = 7.0
## The fish is landed this close to the bank.
@export var land_distance: float = 0.6
## A tired fish still pulls with this share of its strength.
@export var tired_share: float = 0.25
## The catch is shown this long.
@export var result_seconds: float = 2.2

@export_group("Camera")
@export var camera_distance: float = 5.0
@export var camera_pitch: float = -0.3
## The camera looks this many radians beside the line, so the hero does not hide the float.
@export var camera_side: float = 0.4
@export var camera_turn_seconds: float = 0.9


func get_species(id: StringName) -> FishSpecies:
	for fish in species:
		if fish.id == id:
			return fish
	return null
