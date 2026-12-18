class_name DiggingSettings
extends Resource
## Numbers of digging for worms with the spade.

## Surfaces of the world in which worms live, see world/materials. "garden" is somebody's garden.
@export var ground_kinds: PackedStringArray = ["grass", "meadow", "garden"]
@export var garden_kind: String = "garden"
@export var dig_seconds: float = 2.6
## Stamina that one dig costs, of 100.
@export var effort: float = 9.0
@export var min_worms: int = 1
@export var max_worms: int = 4
## Extra worms in wet ground, and how near the water must be for that, in meters.
@export var wet_bonus: int = 1
@export var wet_distance: float = 7.0
## A spot stays empty for this long, in real seconds, within this distance.
@export var empty_seconds: float = 240.0
@export var empty_radius: float = 3.0
## How long the heap of earth lies there, and how long it takes to sink away after that.
@export var heap_seconds: float = 20.0
@export var heap_fade_seconds: float = 6.0
## A resident within this distance has something to say about a hole in a garden.
@export var witness_distance: float = 18.0
## Walking further away than this stops the dig.
@export var leave_distance: float = 0.8
