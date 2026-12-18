extends Node
## Global signals, so systems do not need references to each other.

@warning_ignore_start("unused_signal")
signal player_entered_vehicle(vehicle: RaycastVehicle)
signal player_exited_vehicle(vehicle: RaycastVehicle)
## An empty key hides the prompt.
signal interaction_prompt_changed(prompt_key: String)
signal stamina_changed(ratio: float)

## Balance in euros and the change that caused it.
signal money_changed(euros: float, change: float, reason: String)
signal inventory_changed(item: StringName, count: float)
signal flag_set(flag: StringName)
## Something happened that a mission can wait for, see docs/GAMEPLAY.md.
signal game_event(event: StringName, data: Dictionary)
signal person_talked(person_id: StringName)
## Short text at the top of the screen.
signal message_requested(text: String)
## Adds, moves or removes a mark on the minimap. An infinite position removes it.
signal blip_changed(id: StringName, position: Vector3, color: Color)
signal mission_started(mission_id: StringName)
signal mission_finished(mission_id: StringName)
signal mission_failed(mission_id: StringName, reason: String)
## Requests to the player: damage from an accident, and energy spent on hard work (0 to 100).
signal player_hurt(amount: float, cause: StringName)
signal effort_spent(amount: float)
signal health_changed(ratio: float)
## The player took a car from traffic. The street places the driver here, on foot.
signal driver_left(position: Vector3, yaw: float)
## Something the police cares about: car_theft, assault, robbery, hit_and_run, reckless. See docs/GAMEPLAY.md.
signal crime_committed(kind: StringName, position: Vector3)
## 0 is free, 1 to 3 is wanted.
signal wanted_changed(level: int)
## Hour of the day, 0.0 to 24.0, sent about once per game minute.
signal time_changed(hour: float)
## A level of an activity changed, see core/skills.gd.
signal skill_changed(skill: StringName, level: int)
## How drunk the player is, 0.0 sober to 1.0 very drunk.
signal drunk_changed(amount: float)
@warning_ignore_restore("unused_signal")
