class_name BlipStore
extends RefCounted
## The marks of EventBus.blip_changed, kept in one place for the minimap and the map on the phone.

static var _positions: Dictionary[StringName, Vector3] = {}
static var _colors: Dictionary[StringName, Color] = {}


## Starts listening. Safe to call more than once.
static func listen() -> void:
	if not EventBus.blip_changed.is_connected(_on_blip_changed):
		EventBus.blip_changed.connect(_on_blip_changed)


## Forgets every mark, for a new world.
static func clear() -> void:
	_positions.clear()
	_colors.clear()


## Read only: id to position.
static func get_positions() -> Dictionary[StringName, Vector3]:
	return _positions


static func has_blip(id: StringName) -> bool:
	return _positions.has(id)


## Infinite when there is no such mark.
static func get_position(id: StringName) -> Vector3:
	return _positions.get(id, Vector3.INF)


static func get_color(id: StringName) -> Color:
	return _colors.get(id, Color.WHITE)


static func _on_blip_changed(id: StringName, at: Vector3, color: Color) -> void:
	if at.is_finite():
		_positions[id] = at
		_colors[id] = color
	else:
		_positions.erase(id)
		_colors.erase(id)
