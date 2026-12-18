class_name WillemBuddyData
extends Resource
## Numbers of training together with Willem and of the electric bike he builds.

@export_group("Invite")
## Willem asks the hero along between these hours of the morning.
@export var invite_from: float = 6.0
@export var invite_until: float = 10.0

@export_group("Training")
## Fitness experience is multiplied by this while Willem helps.
@export var xp_factor: float = 1.3
## Days of training together before Willem calls the hero his mate.
@export var trainings_for_mate: int = 5

@export_group("Bike shop")
## The bike of the hero has to stand within this many meters of the door of the bike shop.
@export var bike_distance: float = 30.0
## Seconds that Willem works on the bike, behind a dark screen.
@export var work_seconds: float = 4.0
@export var fade_seconds: float = 0.4
## Seconds after the hero came into the shop before Willem speaks, so the door has faded in.
@export var greet_seconds: float = 0.8
## Real seconds that the clock moves on while Willem rebuilds the bike.
@export var clock_seconds: float = 150.0
