extends Node3D
## Test level built from boxes: roads, blocks, a hill, jumps and loose props.

const GROUND_SIZE: float = 600.0
const CURB_HEIGHT: float = 0.1

const GRASS := Color(0.36, 0.5, 0.3)
const ASPHALT := Color(0.25, 0.26, 0.28)
const CYCLE_PATH := Color(0.55, 0.24, 0.2)
const PAVEMENT := Color(0.62, 0.61, 0.58)
const MARKING := Color(0.92, 0.92, 0.9)
const CONCRETE := Color(0.7, 0.66, 0.5)
const BRICKS: Array[Color] = [Color(0.62, 0.36, 0.28), Color(0.7, 0.5, 0.38), Color(0.5, 0.33, 0.3)]

var _materials: Dictionary[Color, StandardMaterial3D] = {}
var _grid: ImageTexture


func _ready() -> void:
	_grid = _create_grid_texture()
	_add_solid("Ground", Vector3(0, -0.5, 0), Vector3(GROUND_SIZE, 1, GROUND_SIZE), GRASS)
	_build_roads()
	_build_blocks()
	_build_driving_features()
	_build_props()


func _build_roads() -> void:
	# A main road, a crossing road and a ring around the blocks.
	_add_road(Vector3.ZERO, Vector2(8, 560))
	_add_road(Vector3.ZERO, Vector2(560, 8))
	for offset: float in [-100.0, 100.0]:
		_add_road(Vector3(offset, 0, 0), Vector2(7, 207))
		_add_road(Vector3(0, 0, offset), Vector2(207, 7))
	# Open square to practice drifting.
	_add_surface(Vector3(180, 0.012, 180), Vector2(110, 110), ASPHALT)
	_add_surface(Vector3(-6.5, 0.012, 190), Vector2(2.5, 170), CYCLE_PATH)


func _add_road(center: Vector3, size: Vector2) -> void:
	_add_surface(center + Vector3.UP * 0.012, size, ASPHALT)
	var along_x := size.x > size.y
	var length := maxf(size.x, size.y)
	var distance := -length * 0.5 + 3.0
	while distance < length * 0.5:
		var offset := Vector3(distance, 0.025, 0) if along_x else Vector3(0, 0.025, distance)
		_add_surface(center + offset, Vector2(3, 0.15) if along_x else Vector2(0.15, 3), MARKING)
		distance += 9.0


func _build_blocks() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 3828
	for quadrant: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var center := Vector3(quadrant.x * 50.0, 0, quadrant.y * 50.0)
		_add_solid("Pavement", center + Vector3.UP * (CURB_HEIGHT - 0.3),
				Vector3(86, 0.6, 86), PAVEMENT)
		for row in 3:
			for column in 3:
				var size := Vector3(
						random.randf_range(12, 18), random.randf_range(6, 14), random.randf_range(9, 15))
				var offset := Vector3((column - 1) * 27.0, size.y * 0.5, (row - 1) * 27.0)
				_add_solid("House", center + offset, size, BRICKS[random.randi() % BRICKS.size()])


func _build_driving_features() -> void:
	# Hill with a flat top: up, across, down.
	_add_ramp(Vector3(180, 0, -60), 12.0, 30.0, 5.0, 0.0)
	_add_solid("HillTop", Vector3(180, 2.5, -105), Vector3(12, 5, 30), CONCRETE)
	_add_ramp(Vector3(180, 0, -150), 12.0, 30.0, 5.0, PI)
	# Stunt jump on the main road.
	_add_ramp(Vector3(0, 0, -190), 6.0, 12.0, 2.2, 0.0)
	# Speed bumps on the ring road.
	for z: float in [-30.0, 30.0]:
		_add_solid("SpeedBump", Vector3(100, 0.0, z), Vector3(7, 0.16, 1.2), MARKING)


## Adds a wedge. With yaw 0 it rises towards -Z and its low edge is at the given position.
func _add_ramp(low_edge: Vector3, width: float, length: float, height: float, yaw: float) -> void:
	var mesh := PrismMesh.new()
	mesh.left_to_right = 1.0
	mesh.size = Vector3(length, height, width)
	mesh.material = _get_material(CONCRETE)
	var body := StaticBody3D.new()
	body.name = "Ramp"
	var shape := CollisionShape3D.new()
	shape.shape = mesh.create_convex_shape()
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	body.add_child(shape)
	body.add_child(visual)
	# The prism rises towards +X, so turn it towards -Z first.
	var turn := Basis(Vector3.UP, yaw)
	body.transform = Transform3D(turn * Basis(Vector3.UP, PI * 0.5),
			low_edge + turn * Vector3(0, height * 0.5, -length * 0.5))
	add_child(body, true)


func _build_props() -> void:
	# A pyramid of crates and a slalom on the square.
	for row in 4:
		for column in 4 - row:
			_add_prop(Vector3(30 + column * 0.95 + row * 0.47, 0.43 + row * 0.86, 0))
	for i in 8:
		_add_prop(Vector3(150 + i * 8, 0.43, 180))


func _add_prop(at: Vector3) -> void:
	var body := RigidBody3D.new()
	body.name = "Crate"
	body.mass = 25.0
	body.collision_layer = PhysicsLayers.PROPS
	body.collision_mask = (PhysicsLayers.WORLD | PhysicsLayers.PLAYER
			| PhysicsLayers.VEHICLES | PhysicsLayers.PROPS)
	_add_box(body, Vector3.ONE * 0.85, CYCLE_PATH)
	body.position = at
	add_child(body, true)


func _add_solid(node_name: String, center: Vector3, size: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	_add_box(body, size, color)
	body.position = center
	add_child(body, true)


func _add_box(body: PhysicsBody3D, size: Vector3, color: Color) -> void:
	var box := BoxShape3D.new()
	box.size = size
	var shape := CollisionShape3D.new()
	shape.shape = box
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = _get_material(color)
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	body.add_child(shape)
	body.add_child(visual)


func _add_surface(center: Vector3, size: Vector2, color: Color) -> void:
	var mesh := PlaneMesh.new()
	mesh.size = size
	mesh.material = _get_material(color)
	var visual := MeshInstance3D.new()
	visual.name = "Surface"
	visual.mesh = mesh
	visual.position = center
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(visual, true)


func _get_material(color: Color) -> StandardMaterial3D:
	if not _materials.has(color):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.albedo_texture = _grid
		material.uv1_triplanar = true
		material.uv1_world_triplanar = true
		# The texture shows 4 x 4 cells of 1 meter.
		material.uv1_scale = Vector3.ONE * 0.25
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_materials[color] = material
	return _materials[color]


func _create_grid_texture() -> ImageTexture:
	var image := Image.create_empty(256, 256, false, Image.FORMAT_RGB8)
	for y in 256:
		for x in 256:
			var shade := 1.0
			if x % 64 < 2 or y % 64 < 2:
				shade = 0.86
			if x < 3 or y < 3:
				shade = 0.72
			image.set_pixel(x, y, Color(shade, shade, shade))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
