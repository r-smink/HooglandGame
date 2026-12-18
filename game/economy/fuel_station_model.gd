class_name FuelStationModel
extends Node3D
## Builds the canopy, pumps, price sign and kiosk of a fuel station from simple shapes, one mesh per material.
## Without settings this is Peut. Local axes there: -z along the Zevenhuizerstraat to the north, +x away from the street.
## The pump island is always at the origin and runs along z.

const PUMP_Z: float = 1.6
const CANOPY_HEIGHT: float = 4.5
const CANOPY_CENTER: Vector3 = Vector3(-0.4, CANOPY_HEIGHT + 0.4, 0.0)
const CANOPY_SIZE: Vector3 = Vector3(9.6, 0.8, 9.6)
const SIGN_POSITION: Vector3 = Vector3(-6.8, 0.0, 7.5)
const KIOSK_POSITION: Vector3 = Vector3(5.6, 0.0, -11.4)
const KIOSK_SIZE: Vector3 = Vector3(2.6, 2.8, 3.4)
const VIEW_DISTANCE: float = 500.0
## The second lane between the service road and the building.
const PAVING: PackedVector2Array = [
	Vector2(-1.9, 15.4), Vector2(1.4, 14.0), Vector2(5.0, 8.5), Vector2(5.0, -8.0),
	Vector2(7.2, -9.4), Vector2(7.2, -13.6), Vector2(-1.9, -15.6)]

const GREEN: Color = Color(0.07, 0.33, 0.27)
const WHITE: Color = Color(0.93, 0.93, 0.9)
const GREY: Color = Color(0.55, 0.57, 0.58)
const DARK: Color = Color(0.07, 0.08, 0.09)
const YELLOW: Color = Color(0.95, 0.72, 0.12)
const RED: Color = Color(0.75, 0.16, 0.12)
const WOOD: Color = Color(0.62, 0.44, 0.27)

## A station of data/fuel_stations.json: "name", "color" (hex, instead of the green of Peut), "canopy" [x, z, width, depth],
## "sign" [x, z], "paving" (a list of polygons of [x, z]), "kiosk" and "terminal" (a pay terminal between the pumps).
## Set it before the model enters the tree.
var settings: Dictionary = {}

var _title: String = "Peut"
var _accent: Color = GREEN
var _canopy_center: Vector3 = CANOPY_CENTER
var _canopy_size: Vector3 = CANOPY_SIZE
var _sign_position: Vector3 = SIGN_POSITION
var _tools: Dictionary[Color, SurfaceTool] = {}
var _body: StaticBody3D
var _displays: Array[Label3D] = []


func _ready() -> void:
	_body = StaticBody3D.new()
	_body.collision_layer = PhysicsLayers.WORLD
	_body.collision_mask = 0
	add_child(_body)
	_read_settings()
	for polygon in _get_paving():
		_build_paving(polygon)
	_build_island()
	_build_canopy()
	_build_pump(-PUMP_Z)
	_build_pump(PUMP_Z)
	_build_sign()
	if settings.get("kiosk", settings.is_empty()):
		_build_kiosk()
	if settings.get("terminal", false):
		_build_terminal()
	for color in _tools:
		_add_mesh(_tools[color].commit(), _get_material(color))
	_tools.clear()
	show_sale(0.0, 0.0)


## Shows the running sale on the pumps.
func show_sale(liters: float, euros: float) -> void:
	for display in _displays:
		display.text = "%s\n%s" % [DutchFormat.liters(liters), DutchFormat.euros(euros)]


func _read_settings() -> void:
	if settings.is_empty():
		return
	_title = str(settings.get("name", _title))
	_accent = Color(str(settings.get("color", GREEN.to_html(false))))
	var canopy: Array = settings.get("canopy", [])
	if canopy.size() == 4:
		_canopy_center = Vector3(float(canopy[0]), CANOPY_CENTER.y, float(canopy[1]))
		_canopy_size = Vector3(float(canopy[2]), CANOPY_SIZE.y, float(canopy[3]))
	var sign_at: Array = settings.get("sign", [])
	if sign_at.size() == 2:
		_sign_position = Vector3(float(sign_at[0]), 0.0, float(sign_at[1]))


func _get_paving() -> Array[PackedVector2Array]:
	var polygons: Array[PackedVector2Array] = []
	if not settings.has("paving"):
		polygons.append(PAVING)
		return polygons
	for corners: Array in settings["paving"]:
		var polygon := PackedVector2Array()
		for corner: Array in corners:
			polygon.append(Vector2(float(corner[0]), float(corner[1])))
		polygons.append(polygon)
	return polygons


func _build_paving(polygon: PackedVector2Array) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	for index in Geometry2D.triangulate_polygon(polygon):
		var corner := polygon[index]
		tool.add_vertex(Vector3(corner.x, 0.03, corner.y))
	var material: Material = load("res://world/materials/concrete.tres")
	var paving := _add_mesh(tool.commit(), material)
	paving.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_island() -> void:
	_add_box(Vector3(1.2, 0.12, 8.6), Vector3(0.0, 0.06, 0.0), GREY, true)
	for side: float in [-1.0, 1.0]:
		_add_box(Vector3(0.28, 0.9, 0.28), Vector3(0.0, 0.5, side * 4.05), YELLOW, true)
		_add_box(Vector3(0.29, 0.14, 0.29), Vector3(0.0, 0.7, side * 4.05), DARK)
		_add_box(Vector3(0.3, CANOPY_HEIGHT, 0.3), Vector3(0.0, CANOPY_HEIGHT * 0.5, side * 3.3), WHITE, true)


func _build_canopy() -> void:
	_add_box(_canopy_size, _canopy_center, WHITE, true)
	_add_box(_canopy_size * Vector3(1.0, 0.0, 1.0) + Vector3(0.06, 0.16, 0.06),
			_canopy_center - Vector3(0.0, 0.3, 0.0), _accent)
	for x: float in [-2.5, 2.7]:
		for z: float in [-2.4, 2.4]:
			_add_mesh(_make_box(Vector3(0.5, 0.05, 1.8)), _get_lamp_material()).position = Vector3(
					_canopy_center.x + x, CANOPY_HEIGHT - 0.02, _canopy_center.z + z)
	var half := _canopy_size * 0.5 + Vector3.ONE * 0.04
	var text_height := Vector3(0.0, 0.09, 0.0)
	_add_text(_title, _canopy_center + text_height + Vector3(-half.x, 0.0, 0.0), -90.0, 0.62, _accent)
	_add_text(_title, _canopy_center + text_height + Vector3(0.0, 0.0, half.z), 0.0, 0.62, _accent)
	_add_text(_title, _canopy_center + text_height + Vector3(0.0, 0.0, -half.z), 180.0, 0.62, _accent)
	# The other stations can be seen from the side away from the street too.
	if not settings.is_empty():
		_add_text(_title, _canopy_center + text_height + Vector3(half.x, 0.0, 0.0), 90.0, 0.62, _accent)


func _build_pump(z: float) -> void:
	var at := Vector3(0.0, 0.12, z)
	_add_box(Vector3(0.5, 1.5, 0.95), at + Vector3(0.0, 0.75, 0.0), WHITE, true)
	_add_box(Vector3(0.54, 0.3, 0.99), at + Vector3(0.0, 1.65, 0.0), _accent)
	_add_box(Vector3(0.54, 0.12, 0.99), at + Vector3(0.0, 0.06, 0.0), DARK)
	for side: float in [-1.0, 1.0]:
		var face := at + Vector3(side * 0.26, 0.0, 0.0)
		_add_box(Vector3(0.03, 0.42, 0.62), face + Vector3(0.0, 1.2, 0.0), DARK)
		var display := _add_text("", face + Vector3(side * 0.02, 1.2, 0.0), side * 90.0, 0.12, YELLOW)
		_displays.append(display)
		_add_text(_title, face + Vector3(side * 0.02, 1.65, 0.0), side * 90.0, 0.2 if _title.length() < 6 else 0.13, WHITE)
		# Two nozzles with a hose: green for petrol, black for diesel.
		for nozzle: float in [-1.0, 1.0]:
			var spot := face + Vector3(side * 0.05, 0.72, nozzle * 0.26)
			_add_box(Vector3(0.08, 0.26, 0.1), spot, GREEN if nozzle < 0.0 else DARK)
			_add_box(Vector3(0.18, 0.06, 0.07), spot + Vector3(side * 0.06, 0.12, 0.0), GREY)
			_add_box(Vector3(0.035, 0.5, 0.035), spot + Vector3(side * 0.02, -0.36, nozzle * 0.1), DARK)


func _build_sign() -> void:
	_add_box(Vector3(1.7, 4.4, 0.3), _sign_position + Vector3(0.0, 2.2, 0.0), _accent, true)
	_add_box(Vector3(1.5, 1.7, 0.34), _sign_position + Vector3(0.0, 2.35, 0.0), WHITE)
	for side: float in [-1.0, 1.0]:
		var yaw := 0.0 if side > 0.0 else 180.0
		var face := _sign_position + Vector3(0.0, 0.0, side * 0.19)
		_add_text(_title, face + Vector3(0.0, 3.78, 0.0), yaw, 0.6 if _title.length() < 6 else 0.34, WHITE)
		_add_text(tr("FUEL_PETROL"), face + Vector3(0.0, 2.98, 0.0), yaw, 0.2, _accent)
		_add_text(DutchFormat.number(FuelStations.get_price(settings, &"petrol"), 2), face + Vector3(0.0, 2.66, 0.0), yaw, 0.4, DARK)
		_add_text(tr("FUEL_DIESEL"), face + Vector3(0.0, 2.18, 0.0), yaw, 0.2, _accent)
		_add_text(DutchFormat.number(FuelStations.get_price(settings, &"diesel"), 2), face + Vector3(0.0, 1.86, 0.0), yaw, 0.4, DARK)
		if settings.get("terminal", false):
			_add_text(tr("STATION_UNMANNED"), face + Vector3(0.0, 1.2, 0.0), yaw, 0.17, WHITE)


## A pay terminal between the pumps of a station without staff.
func _build_terminal() -> void:
	_add_box(Vector3(0.36, 1.45, 0.4), Vector3(0.0, 0.12 + 0.725, 0.0), GREY, true)
	_add_box(Vector3(0.4, 0.2, 0.44), Vector3(0.0, 1.67, 0.0), _accent)
	for side: float in [-1.0, 1.0]:
		var face := Vector3(side * 0.19, 0.0, 0.0)
		_add_box(Vector3(0.02, 0.22, 0.26), face + Vector3(0.0, 1.3, 0.0), DARK)
		_add_box(Vector3(0.03, 0.16, 0.14), face + Vector3(0.0, 1.02, 0.0), DARK)
		_add_box(Vector3(0.03, 0.02, 0.1), face + Vector3(0.0, 0.88, 0.0), YELLOW)
		_add_text(tr("STATION_PAY_HERE"), face + Vector3(side * 0.03, 1.67, 0.0), side * 90.0, 0.085, WHITE)


## The counter is on the side of the pumps.
func _build_kiosk() -> void:
	var size := KIOSK_SIZE
	var at := KIOSK_POSITION
	var front := -size.x * 0.5
	_add_box(Vector3(size.x, 1.0, size.z), at + Vector3(0.0, 0.5, 0.0), GREEN, true)
	_add_box(Vector3(size.x - 0.9, 1.6, size.z), at + Vector3(0.45, 1.8, 0.0), WHITE, true)
	for side: float in [-1.0, 1.0]:
		_add_box(Vector3(0.9, 1.6, 0.12), at + Vector3(front + 0.45, 1.8, side * (size.z * 0.5 - 0.06)), WHITE)
	_add_box(Vector3(0.5, 0.06, size.z + 0.1), at + Vector3(front, 1.03, 0.0), WOOD)
	_add_box(Vector3(size.x + 1.2, 0.16, size.z + 0.4), at + Vector3(-0.4, size.y - 0.12, 0.0), GREEN, true)
	_add_text("Kiosk", at + Vector3(front - 1.02, size.y + 0.16, 0.0), -90.0, 0.42, GREEN)
	_add_text("Kiosk", at + Vector3(0.3, 2.2, size.z * 0.5 + 0.01), 0.0, 0.5, GREEN)
	# Shelf with goods behind the counter.
	var shelf := at + Vector3(front + 0.75, 0.0, 0.0)
	for row in 2:
		var height := 1.45 + row * 0.5
		_add_box(Vector3(0.3, 0.04, size.z - 0.4), shelf + Vector3(0.0, height, 0.0), WOOD)
		for i in 9:
			var color: Color = [RED, YELLOW, WHITE, GREEN][(i + row) % 4]
			_add_box(Vector3(0.18, 0.2 + 0.05 * (i % 3), 0.2), shelf + Vector3(0.0, height + 0.14, (i - 4) * 0.32), color)


func _add_box(size: Vector3, at: Vector3, color: Color, is_solid: bool = false) -> void:
	if not _tools.has(color):
		_tools[color] = SurfaceTool.new()
	_tools[color].append_from(_make_box(size), 0, Transform3D(Basis.IDENTITY, at))
	if is_solid:
		var box := BoxShape3D.new()
		box.size = size
		var shape := CollisionShape3D.new()
		shape.shape = box
		shape.position = at
		_body.add_child(shape)


func _make_box(size: Vector3) -> BoxMesh:
	var box := BoxMesh.new()
	box.size = size
	return box


func _add_mesh(mesh: Mesh, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.visibility_range_end = VIEW_DISTANCE
	add_child(instance)
	return instance


func _get_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.6
	return material


func _get_lamp_material() -> StandardMaterial3D:
	var material := _get_material(Color.WHITE)
	material.emission_enabled = true
	material.emission = Color(1.0, 0.97, 0.88)
	return material


## Height is that of a line of text in meters. A yaw of 0 faces +z.
func _add_text(text: String, at: Vector3, yaw: float, height: float, color: Color) -> Label3D:
	var label := Label3D.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.text = text
	label.font_size = 96
	label.outline_size = 0
	label.pixel_size = height / 96.0
	label.modulate = color
	label.double_sided = false
	label.shaded = true
	label.position = at
	label.rotation_degrees.y = yaw
	label.visibility_range_end = 150.0
	add_child(label)
	return label
