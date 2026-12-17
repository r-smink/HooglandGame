class_name Dairy
extends Node3D
## Milking the cows of the farm. Hold or repeat the interact button next to a cow.

var herd: Herd
var settings: FarmData

## Seconds until a cow has milk again, per animal of the herd.
var _refill: PackedFloat32Array = []
var _progress: PackedFloat32Array = []
var _zones: Array[Interactable] = []
var _current: int = -1
var _player: Player = null
var _label: Label3D = null


func setup(own_herd: Herd, farm_settings: FarmData) -> void:
	herd = own_herd
	settings = farm_settings
	_refill.resize(herd.animals.size())
	_progress.resize(herd.animals.size())
	for index in herd.animals.size():
		var zone := Interactable.new()
		zone.prompt_key = "PROMPT_MILK"
		zone.collision_layer = PhysicsLayers.INTERACTION
		zone.collision_mask = 0
		zone.monitoring = false
		var shape := CollisionShape3D.new()
		var sphere := SphereShape3D.new()
		sphere.radius = 1.5
		shape.shape = sphere
		zone.add_child(shape)
		zone.position = herd.get_animal_position(index) + Vector3.UP
		zone.interacted.connect(_on_interacted.bind(index))
		add_child(zone)
		_zones.append(zone)
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 64
	_label.outline_size = 16
	_label.pixel_size = 0.004
	_label.hide()
	add_child(_label)


func has_milk(index: int) -> bool:
	return _refill[index] <= 0.0


func update(delta: float) -> void:
	for index in _refill.size():
		_refill[index] = maxf(_refill[index] - delta, 0.0)
		_zones[index].prompt_key = "PROMPT_MILK" if has_milk(index) else "PROMPT_COW_EMPTY"
		_zones[index].position = herd.get_animal_position(index) + Vector3.UP
	if _current < 0:
		return
	var cow := herd.get_animal_position(_current)
	if _player == null or _player.is_driving() or _player.is_down or _player.global_position.distance_to(cow) > settings.milk_reach:
		_stop()
	elif Input.is_action_pressed("interact"):
		_work(_current, delta)


## Milking is hard work, and goes slower when the player is tired.
func _work(index: int, seconds: float) -> void:
	var pace := _player.get_work_pace()
	EventBus.effort_spent.emit(settings.milk_effort_rate * seconds)
	milk(index, seconds * pace)


## Milks a cow for some time. The cow gives all her milk at the end.
func milk(index: int, seconds: float) -> void:
	if not has_milk(index):
		return
	_progress[index] += seconds
	_label.position = herd.get_animal_position(index) + Vector3.UP * 2.1
	_label.text = tr("FARM_MILKING") % roundi(minf(_progress[index] / settings.milk_seconds, 1.0) * 100.0)
	_label.show()
	if _progress[index] < settings.milk_seconds:
		return
	_progress[index] = 0.0
	_refill[index] = settings.milk_refill_seconds
	_stop()
	GameState.add_item(&"milk", settings.milk_liters)
	EventBus.game_event.emit(&"cow_milked", {"liters": settings.milk_liters})
	EventBus.message_requested.emit(tr("FARM_MILKED") % [settings.milk_liters, GameState.count_item(&"milk")])


func _stop() -> void:
	_current = -1
	herd.held_animal = -1
	_label.hide()


func _on_interacted(player: Player, index: int) -> void:
	if not has_milk(index):
		EventBus.message_requested.emit(tr("FARM_COW_EMPTY"))
		return
	_player = player
	_current = index
	herd.held_animal = index
	_work(index, settings.milk_press_seconds)
