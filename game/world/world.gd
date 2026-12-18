class_name GameWorld
extends Node3D
## The streamed map of Hoogland with sky, sun, surroundings and borders.

const WALL_HEIGHT: float = 200.0
const WALL_THICKNESS: float = 20.0
## How far the empty land reaches outside the map.
const OUTSKIRTS: float = 2000.0
const OUTSKIRTS_MATERIAL: String = "res://world/materials/meadow.tres"

@export var generated_folder: String = "res://world/generated"

## Null when the world has not been generated.
var info: WorldInfo = null

@onready var streamer: WorldStreamer = %Streamer
@onready var _day_night: DayNight = %DayNight


func _ready() -> void:
	info = WorldInfo.load_from(generated_folder.path_join("world.json"))
	if info == null:
		push_error("No generated world found in " + generated_folder)
		return
	streamer.setup(info, generated_folder)
	_build_walls(info.bounds)
	_build_outskirts(info.get_chunk_area())


func _process(_delta: float) -> void:
	# No time passes while the player is not in the world yet, for example while choosing a hero.
	_day_night.is_running = is_instance_valid(streamer.target)


func _build_walls(bounds: Rect2) -> void:
	var body := StaticBody3D.new()
	body.name = "Borders"
	body.collision_layer = PhysicsLayers.WORLD
	body.collision_mask = 0
	var center := bounds.get_center()
	var reach := bounds.size * 0.5 + Vector2.ONE * WALL_THICKNESS * 0.5
	for side: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var box := BoxShape3D.new()
		if side.x != 0.0:
			box.size = Vector3(WALL_THICKNESS, WALL_HEIGHT, bounds.size.y + WALL_THICKNESS * 2.0)
		else:
			box.size = Vector3(bounds.size.x + WALL_THICKNESS * 2.0, WALL_HEIGHT, WALL_THICKNESS)
		var shape := CollisionShape3D.new()
		shape.shape = box
		shape.position = Vector3(center.x + side.x * reach.x, WALL_HEIGHT * 0.25, center.y + side.y * reach.y)
		body.add_child(shape)
	add_child(body)


## Land around the map at ground level, and a deep floor under chunks that are not loaded yet.
func _build_outskirts(area: Rect2) -> void:
	var outer := area.grow(OUTSKIRTS)
	_add_land(outer, -2.5)
	_add_land(Rect2(outer.position, Vector2(outer.size.x, OUTSKIRTS)), -0.02)
	_add_land(Rect2(outer.position.x, area.end.y, outer.size.x, OUTSKIRTS), -0.02)
	_add_land(Rect2(outer.position.x, area.position.y, OUTSKIRTS, area.size.y), -0.02)
	_add_land(Rect2(area.end.x, area.position.y, OUTSKIRTS, area.size.y), -0.02)


func _add_land(rect: Rect2, height: float) -> void:
	var mesh := PlaneMesh.new()
	mesh.size = rect.size
	if ResourceLoader.exists(OUTSKIRTS_MATERIAL):
		mesh.material = load(OUTSKIRTS_MATERIAL)
	var land := MeshInstance3D.new()
	land.name = "Land"
	land.mesh = mesh
	land.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	land.position = Vector3(rect.get_center().x, height, rect.get_center().y)
	add_child(land, true)
