class_name Pickup
extends Node3D
## The thing to take, or else a glowing box, that turns and floats. The runner checks the distance to the player.

const PROP_PATH: String = "res://props/%s.tscn"
const SOUND_PATH: String = "res://props/sounds/%s.res"
## Things are often tiny, so they are shown with this length in meters.
const SHOWN_SIZE: float = 0.5
const VOLUME_DB: float = -10.0

var index: int = 0
## Shows res://props/<item>.tscn if it exists. Set this before the pickup enters the tree.
var item: StringName = &""
var _model: Node3D = Node3D.new()
var _time: float = 0.0


func _ready() -> void:
	add_child(_model)
	var path := PROP_PATH % item
	if not item.is_empty() and ResourceLoader.exists(path):
		_show_prop((load(path) as PackedScene).instantiate() as MeshInstance3D)
	else:
		_show_box()
	add_child(MissionMarker.create(Color(1.0, 0.65, 0.2), 0.6, global_position.y > 100.0))
	_process(0.0)


func _process(delta: float) -> void:
	_time += delta
	_model.position.y = 0.8 + 0.12 * sin(_time * 2.5)
	_model.rotation.y = _time * 1.5


## Plays the sound of a taken pickup. The parent should outlive the pickup.
static func play_taken(parent: Node, taken_item: StringName) -> void:
	var player := AudioStreamPlayer.new()
	player.stream = load(SOUND_PATH % ("toot" if taken_item == &"mini_trumpet" else "click"))
	player.volume_db = VOLUME_DB
	player.finished.connect(player.queue_free)
	parent.add_child(player)
	if AudioServer.get_driver_name() == "Dummy":
		# Nobody hears it, and the engine reports a leak if the game quits while it plays.
		player.queue_free()
	else:
		player.play()


func _show_prop(prop: MeshInstance3D) -> void:
	var bounds := prop.get_aabb()
	var factor := SHOWN_SIZE / bounds.get_longest_axis_size()
	prop.scale = Vector3.ONE * factor
	prop.position = -bounds.get_center() * factor
	_model.add_child(prop)


func _show_box() -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.45, 0.35, 0.45)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.95, 0.65, 0.2)
	material.emission_enabled = true
	material.emission = Color(1.0, 0.6, 0.1)
	material.emission_energy_multiplier = 0.8
	mesh.material = material
	var box := MeshInstance3D.new()
	box.mesh = mesh
	_model.add_child(box)
