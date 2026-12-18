class_name VehiclePaint
extends RefCounted
## Gives a vehicle another colour. A vehicle takes part in one of these ways:
## - methods set_paint_color(color: Color) and get_paint_color() -> Color on the vehicle itself;
## - a material with the resource name "paint" on its meshes: a StandardMaterial3D, or a ShaderMaterial with the
##   parameter "paint";
## - it is a scooter or a car from the traffic, which are known here.

const MATERIAL_NAME: String = "paint"
## Key in GameState.extra: vehicle name to "rrggbb".
const SAVE_KEY: String = "paint"
const OWN: StringName = &"own_paint"


static func can_paint(vehicle: Node3D) -> bool:
	return vehicle != null and get_color(vehicle).a > 0.0


## The colour now. Alpha 0 means that nothing on the vehicle can be painted.
static func get_color(vehicle: Node3D) -> Color:
	if vehicle.has_method(&"get_paint_color"):
		return vehicle.call(&"get_paint_color")
	if vehicle is Scooter:
		return (vehicle as Scooter).paint
	if vehicle is StreetCar:
		var paint: Variant = _get_street_body(vehicle).get_instance_shader_parameter(&"paint")
		return Color(paint as Color, 1.0) if paint is Color else Color(0, 0, 0, 0)
	for found in _find_surfaces(vehicle):
		var material: Material = found[2]
		if material is BaseMaterial3D:
			return Color((material as BaseMaterial3D).albedo_color, 1.0)
		var paint: Variant = (material as ShaderMaterial).get_shader_parameter(&"paint")
		if paint is Color:
			return Color(paint as Color, 1.0)
	return Color(0, 0, 0, 0)


static func set_color(vehicle: Node3D, color: Color) -> void:
	color.a = 1.0
	if vehicle.has_method(&"set_paint_color"):
		vehicle.call(&"set_paint_color", color)
	elif vehicle is Scooter:
		_paint_scooter(vehicle as Scooter, color)
	elif vehicle is StreetCar:
		_get_street_body(vehicle).set_instance_shader_parameter(&"paint", color)
	else:
		for found in _find_surfaces(vehicle):
			var visual: MeshInstance3D = found[0]
			var material: Material = found[2]
			# The material of the scene is shared, every vehicle gets its own copy once.
			if not material.has_meta(OWN):
				material = material.duplicate()
				material.set_meta(OWN, true)
				visual.set_surface_override_material(found[1], material)
			if material is BaseMaterial3D:
				(material as BaseMaterial3D).albedo_color = color
			else:
				(material as ShaderMaterial).set_shader_parameter(&"paint", color)


## Vehicles that keep their colour in the saved game: not what was taken from the traffic or lent for a job.
static func is_kept(vehicle: Node3D) -> bool:
	return not vehicle is StreetCar and not (vehicle is Scooter and (vehicle as Scooter).has_box)


static func remember(vehicle: Node3D, color: Color) -> void:
	var saved: Dictionary = {}
	var before: Variant = GameState.extra.get(SAVE_KEY)
	if before is Dictionary:
		saved = before
	saved[String(vehicle.name)] = Color(color, 1.0).to_html(false)
	GameState.extra[SAVE_KEY] = saved


## The saved colour of a vehicle, with alpha 0 when there is none. A save can be damaged or edited.
static func get_saved(vehicle: Node3D) -> Color:
	var saved: Variant = GameState.extra.get(SAVE_KEY)
	if not saved is Dictionary:
		return Color(0, 0, 0, 0)
	var text: Variant = (saved as Dictionary).get(String(vehicle.name))
	if not text is String or not (text as String).is_valid_html_color():
		return Color(0, 0, 0, 0)
	return Color(Color.html(text as String), 1.0)


## Paints a vehicle in its saved colour. Returns false when it has none.
static func restore(vehicle: Node3D) -> bool:
	var color := get_saved(vehicle)
	if color.a <= 0.0 or not is_kept(vehicle):
		return false
	set_color(vehicle, color)
	return true


static func _get_street_body(vehicle: Node3D) -> MeshInstance3D:
	return vehicle.get_node("Body") as MeshInstance3D


static func _paint_scooter(scooter: Scooter, color: Color) -> void:
	scooter.paint = color
	if not scooter.is_node_ready():
		return
	var meshes := ScooterBuilder.build(color, scooter.has_box)
	(scooter.get_node("%Body") as MeshInstance3D).mesh = meshes["body"]
	(scooter.get_node("%Fork/Mesh") as MeshInstance3D).mesh = meshes["fork"]
	(scooter.get_node("%FrontWheel") as MeshInstance3D).mesh = meshes["wheel"]
	(scooter.get_node("%RearWheel") as MeshInstance3D).mesh = meshes["wheel"]


## Every surface with a paint material: [MeshInstance3D, surface, Material].
static func _find_surfaces(vehicle: Node3D) -> Array[Array]:
	var result: Array[Array] = []
	for node in vehicle.find_children("*", "MeshInstance3D", true, false):
		var visual := node as MeshInstance3D
		if visual.mesh == null:
			continue
		for surface in visual.mesh.get_surface_count():
			var material := visual.get_active_material(surface)
			if material != null and material.resource_name == MATERIAL_NAME \
					and (material is BaseMaterial3D or material is ShaderMaterial):
				result.append([visual, surface, material])
	return result
