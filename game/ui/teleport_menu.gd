class_name TeleportMenu
extends CanvasLayer
## List of places to jump to, opened with F1.

signal place_selected(place: Dictionary)

var _places: Array[Dictionary] = []
var _mouse_mode_before: Input.MouseMode = Input.MOUSE_MODE_CAPTURED

@onready var _list: ItemList = %Places


func _ready() -> void:
	hide()
	_list.item_selected.connect(_on_item_selected)


## Fills the list with the places of world.json: name, x, z and yaw.
func setup(places: Array) -> void:
	_places.assign(places)
	_list.clear()
	for place in _places:
		var place_name: String = place["name"]
		_list.add_item(place_name)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_teleport_menu"):
		if visible:
			_close()
		else:
			_open()
		get_viewport().set_input_as_handled()
	elif visible and event.is_action_pressed("release_mouse"):
		_close()
		get_viewport().set_input_as_handled()


func _open() -> void:
	_mouse_mode_before = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_list.deselect_all()
	show()


func _close() -> void:
	hide()
	Input.mouse_mode = _mouse_mode_before


func _on_item_selected(index: int) -> void:
	_close()
	place_selected.emit(_places[index])
