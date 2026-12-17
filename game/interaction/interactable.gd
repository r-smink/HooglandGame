class_name Interactable
extends Area3D
## A zone in which the player can press the interact button.

signal interacted(player: Player)

@export var prompt_key: String = ""
@export var enabled: bool = true


func interact(player: Player) -> void:
	if enabled:
		interacted.emit(player)
