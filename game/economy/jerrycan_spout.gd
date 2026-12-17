class_name JerrycanSpout
extends Interactable
## Zone around a diesel vehicle in which the player can empty a jerrycan into the tank.

const ZONE_MARGIN: float = 2.0

var _vehicle: RaycastVehicle


func _init(vehicle: RaycastVehicle) -> void:
	_vehicle = vehicle
	name = "JerrycanSpout"
	prompt_key = "JERRYCAN_POUR"
	enabled = false
	collision_layer = PhysicsLayers.INTERACTION
	collision_mask = 0
	monitoring = false
	# The origin is at ground level, so this zone is nearer to the player than the door.
	var box := BoxShape3D.new()
	box.size = vehicle.data.body_size + Vector3(ZONE_MARGIN, 0.0, ZONE_MARGIN)
	var shape := CollisionShape3D.new()
	shape.shape = box
	shape.position.y = box.size.y * 0.5
	add_child(shape)
	interacted.connect(_on_interacted)
	vehicle.fuel_changed.connect(_update)
	EventBus.inventory_changed.connect(_on_inventory_changed)


func _ready() -> void:
	_update()


func _on_inventory_changed(_item: StringName, _count: float) -> void:
	_update()


## Only a can that fits completely, so no diesel is lost.
func _update() -> void:
	var room := _vehicle.data.fuel_capacity - _vehicle.fuel_liters
	enabled = room >= PriceList.get_jerrycan_liters() and GameState.count_item(&"diesel_can") >= 1.0


func _on_interacted(_player: Player) -> void:
	if not GameState.take_item(&"diesel_can"):
		return
	GameState.add_item(&"jerrycan")
	var added := _vehicle.add_fuel(PriceList.get_jerrycan_liters())
	EventBus.message_requested.emit(tr("JERRYCAN_POURED") % DutchFormat.liters(added))
