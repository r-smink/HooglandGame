class_name Minimap
extends Control
## Round map that turns with the camera. The arrow in the middle shows the heading of the target. The marks come
## from BlipStore, the line of the route from Navigation.

## Visible radius in meters, when standing still and at full zoom out.
@export var slow_radius: float = 110.0
@export var fast_radius: float = 260.0
## Speed in km/h at which the map is zoomed out completely.
@export var fast_speed_kmh: float = 110.0
@export var zoom_speed: float = 1.5

const ARROW: PackedVector2Array = [Vector2(0, -13), Vector2(9, 11), Vector2(0, 5), Vector2(-9, 11)]

const GROUP: StringName = &"minimap"
const BLIP_MARGIN: float = 13.0
## The line of the route stays this far inside the edge, in pixels.
const ROUTE_MARGIN: float = 9.0
const ROUTE_WIDTH: float = 5.0
## Points of the route farther away than this many times the visible radius are not drawn.
const ROUTE_REACH: float = 2.5

var _target: Node3D = null
var _camera: Node3D = null
var _bounds: Rect2 = Rect2(0, 0, 1, 1)
var _radius: float = slow_radius
var _angle: float = 0.0
var _heading: float = 0.0
var _route: PackedVector3Array = []
var _route_color: Color = Color.WHITE

@onready var _map: ColorRect = %Map
@onready var _marks: Control = %Marks
@onready var _material: ShaderMaterial = _map.material


static func find(from: Node) -> Minimap:
	return from.get_tree().get_first_node_in_group(GROUP) as Minimap if from.is_inside_tree() else null


func _ready() -> void:
	add_to_group(GROUP)
	_marks.draw.connect(_draw_marks)
	# A new world starts without the marks of the last one.
	BlipStore.clear()
	BlipStore.listen()


## Sets the map image and the area in meters that it covers: x, z of the corner and size.
func setup(texture: Texture2D, bounds: Rect2) -> void:
	_bounds = bounds
	_material.set_shader_parameter("map_texture", texture)
	_material.set_shader_parameter("map_size", bounds.size)


## Shows a line over the map, from the target to somewhere, as positions in the world. Empty removes it.
func set_route(points: PackedVector3Array, color: Color) -> void:
	_route = points
	_route_color = color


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


## Marks outside the map stay on its edge, so they show the direction.
func _draw_blips(middle: Vector2) -> void:
	if _target == null:
		return
	var from := _target.global_position
	var positions := BlipStore.get_positions()
	for id in positions:
		var offset := Vector2(positions[id].x - from.x, positions[id].z - from.z).rotated(-_angle)
		var at := middle + (offset * middle.x / _radius).limit_length(middle.x - BLIP_MARGIN)
		_marks.draw_circle(at, 9.5 if id == &"goal" else 7.5, Color(0.03, 0.03, 0.03))
		_marks.draw_circle(at, 7.5 if id == &"goal" else 5.5, BlipStore.get_color(id))


## The part of the route that is inside the round map.
func _draw_route(middle: Vector2) -> void:
	if _target == null or _route.size() < 2:
		return
	var from := _target.global_position
	var scale_factor := middle.x / _radius
	var edge := middle.x - ROUTE_MARGIN
	var reach := edge * ROUTE_REACH
	var line := PackedVector2Array()
	var last := Vector2.ZERO
	for i in _route.size():
		var spot := (Vector2(_route[i].x - from.x, _route[i].z - from.z) * scale_factor).rotated(-_angle)
		if i > 0:
			var part := clip_to_circle(last, spot, edge)
			if part.is_empty():
				_draw_line_part(line, middle)
				line = PackedVector2Array()
			else:
				if line.is_empty() or not line[-1].is_equal_approx(part[0]):
					_draw_line_part(line, middle)
					line = PackedVector2Array([part[0]])
				line.append(part[1])
		last = spot
		if spot.length() > reach:
			break
	_draw_line_part(line, middle)


func _draw_line_part(line: PackedVector2Array, middle: Vector2) -> void:
	if line.size() < 2:
		return
	_marks.draw_set_transform(middle)
	_marks.draw_polyline(line, Color(0.03, 0.03, 0.03, 0.8), ROUTE_WIDTH + 3.0)
	_marks.draw_polyline(line, _route_color, ROUTE_WIDTH)
	_marks.draw_set_transform(Vector2.ZERO)


## The part of a segment inside a circle around the origin: two points, or nothing.
static func clip_to_circle(from: Vector2, to: Vector2, radius: float) -> PackedVector2Array:
	var along := to - from
	var a := along.length_squared()
	if a < 0.0001:
		return PackedVector2Array()
	var b := 2.0 * from.dot(along)
	var c := from.length_squared() - radius * radius
	var root := b * b - 4.0 * a * c
	if root <= 0.0:
		return PackedVector2Array()
	root = sqrt(root)
	var low := maxf((-b - root) / (2.0 * a), 0.0)
	var high := minf((-b + root) / (2.0 * a), 1.0)
	if low >= high:
		return PackedVector2Array()
	return PackedVector2Array([from + along * low, from + along * high])


func _draw_marks() -> void:
	var middle := _marks.size * 0.5
	_draw_route(middle)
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
