extends Node
## Global signals, so systems do not need references to each other.

@warning_ignore_start("unused_signal")
signal player_entered_vehicle(vehicle: RaycastVehicle)
signal player_exited_vehicle(vehicle: RaycastVehicle)
## An empty key hides the prompt.
signal interaction_prompt_changed(prompt_key: String)
signal stamina_changed(ratio: float)
@warning_ignore_restore("unused_signal")
