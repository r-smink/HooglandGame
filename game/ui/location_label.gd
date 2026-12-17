class_name LocationLabel
extends Label
## Shows the street and district of the target, for example "Bunschoterstraat - Hoogland".

const UPDATE_INTERVAL: float = 0.25
const FADE_SECONDS: float = 0.4

var _index: StreetIndex = null
var _target: Node3D = null
var _elapsed: float = UPDATE_INTERVAL
var _fade: Tween = null


func setup(index: StreetIndex) -> void:
	_index = index


func set_target(node: Node3D) -> void:
	_target = node


func _process(delta: float) -> void:
	_elapsed += delta
	if _index == null or _target == null or _elapsed < UPDATE_INTERVAL:
		return
	_elapsed = 0.0
	var at := _target.global_position
	var parts := PackedStringArray()
	for part: String in [_index.get_street(at), _index.get_district(at)]:
		if not part.is_empty():
			parts.append(part)
	var location := " - ".join(parts)
	if location != text:
		_show_location(location)


func _show_location(location: String) -> void:
	text = location
	if _fade != null:
		_fade.kill()
	modulate.a = 0.0
	_fade = create_tween()
	_fade.tween_property(self, "modulate:a", 1.0, FADE_SECONDS)
