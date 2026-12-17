class_name Pickup
extends Node3D
## Glowing box that turns and floats. The runner checks the distance to the player.

var index: int = 0
var _box: MeshInstance3D = MeshInstance3D.new()
var _time: float = 0.0


func _ready() -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.45, 0.35, 0.45)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.95, 0.65, 0.2)
	material.emission_enabled = true
	material.emission = Color(1.0, 0.6, 0.1)
	material.emission_energy_multiplier = 0.8
	mesh.material = material
	_box.mesh = mesh
	add_child(_box)
	add_child(MissionMarker.create(Color(1.0, 0.65, 0.2), 0.6, global_position.y > 100.0))


func _process(delta: float) -> void:
	_time += delta
	_box.position.y = 0.8 + 0.12 * sin(_time * 2.5)
	_box.rotation.y = _time * 1.5
