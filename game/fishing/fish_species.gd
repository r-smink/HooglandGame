class_name FishSpecies
extends Resource
## One kind of fish. Kilos, seconds and experience points.

@export var id: StringName = &""
## Translation key of the name.
@export var name_key: String = ""
@export var min_kilos: float = 0.1
@export var max_kilos: float = 1.0
## How hard it pulls on the line, 0.0 to 1.0, for the heaviest one.
@export var strength: float = 0.5
## How long the heaviest one keeps fighting.
@export var fight_seconds: float = 8.0
## Experience for a small one. The heaviest gives twice as much.
@export var xp: float = 8.0
@export var color: Color = Color(0.6, 0.6, 0.55)
