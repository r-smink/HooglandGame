class_name Minimap
extends Control
## Round map that turns with the camera. The arrow in the middle shows the heading of the target.

## Visible radius in meters, when standing still and at full zoom out.
@export var slow_radius: float = 110.0
@export var fast_radius: float = 260.0
## Speed in km/h at which the map is zoomed out completely.
@export var fast_speed_kmh: float = 110.0
@export var zoom_speed: float = 1.5

const ARROW: PackedVector2Array = [Vector2(0, -13), Vector2(9, 11), Vector2(0, 5), Vector2(-9, 11)]

const BLIP_MARGIN: float = 13.0

var _target: Node3D = null
var _camera: Node3D = null
var _bounds: Rect2 = Rect2(0, 0, 1, 1)
var _radius: float = slow_radius
var _angle: float = 0.0
var _heading: float = 0.0
var _blip_positions: Dictionary[StringName, Vector3] = {}
var _blip_colors: Dictionary[StringName, Color] = {}

@onready var _map: ColorRect = %Map
@onready var _marks: Control = %Marks
@onready var _material: ShaderMaterial = _map.material


func _ready() -> void:
	_marks.draw.connect(_draw_marks)
	EventBus.blip_changed.connect(_on_blip_changed)


## Sets the map image and the area in meters that it covers: x, z of the corner and size.
func setup(texture: Texture2D, bounds: Rect2) -> void:
	_bounds = bounds
	_material.set_shader_parameter("map_texture", texture)
	_material.set_shader_parameter("map_size", bounds.size)


## Follows a node. The player passes a Visual child as heading, vehicles turn themselves.
func set_target(node: Node3D, camera: Node3D) -> void:
	_target = node
	_camera = camera


func _process(delta: float) -> void:
	if _target == null or _camera == null:
		return
	var speed := 0.0
	var heading_node := _target
	var vehicle := _target as RaycastVehicle
	if vehicle != null:
		speed = vehicle.get_speed_kmh()
	elif _target.has_node("%Visual"):
		heading_node = _target.get_node("%Visual")
	var wanted := lerpf(slow_radius, fast_radius, clampf(speed / fast_speed_kmh, 0.0, 1.0))
	_radius = lerpf(_radius, wanted, 1.0 - exp(-zoom_speed * delta))

	# Positive yaw turns left, the map turns the other way to keep the view direction up.
	_angle = -_camera.global_rotation.y
	_heading = _camera.global_rotation.y - heading_node.global_rotation.y
	var at := _target.get_global_transform_interpolated().origin
	_material.set_shader_parameter("center", (Vector2(at.x, at.z) - _bounds.position) / _bounds.size)
	_material.set_shader_parameter("angle", _angle)
	_material.set_shader_parameter("view_radius", _radius)
	_marks.queue_redraw()


func _on_blip_changed(id: StringName, at: Vector3, color: Color) -> void:
	if at.is_finite():
		_blip_positions[id] = at
		_blip_colors[id] = color
	else:
		_blip_positions.erase(id)
		_blip_colors.erase(id)


## Marks outside the map stay on its edge, so they show the direction.
func _draw_blips(middle: Vector2) -> void:
	if _target == null:
		return
	var from := _target.global_position
	for id in _blip_positions:
		var offset := Vector2(_blip_positions[id].x - from.x, _blip_positions[id].z - from.z).rotated(-_angle)
		var at := middle + (offset * middle.x / _radius).limit_length(middle.x - BLIP_MARGIN)
		_marks.draw_circle(at, 9.5 if id == &"goal" else 7.5, Color(0.03, 0.03, 0.03))
		_marks.draw_circle(at, 7.5 if id == &"goal" else 5.5, _blip_colors[id])


func _draw_marks() -> void:
	var middle := _marks.size * 0.5
	_draw_blips(middle)
	var north := middle + Vector2.UP.rotated(-_angle) * (middle.x - 15.0)
	_marks.draw_circle(north, 13.0, Color(0.02, 0.03, 0.03))
	var font := get_theme_default_font()
	var text_size := font.get_string_size("N", HORIZONTAL_ALIGNMENT_LEFT, -1, 18)
	_marks.draw_string(font, north + Vector2(-text_size.x * 0.5, 6.5), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 18)

	_marks.draw_set_transform(middle, _heading, Vector2.ONE * 1.3)
	_marks.draw_colored_polygon(ARROW, Color(0.05, 0.05, 0.05))
	_marks.draw_set_transform(middle, _heading)
	_marks.draw_colored_polygon(ARROW, Color(1.0, 0.8, 0.25))
	_marks.draw_set_transform(Vector2.ZERO)
