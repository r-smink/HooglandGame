class_name PropCluster
extends MultiMeshInstance3D
## Many copies of one prop. Stores the positions itself, because a headless bake
## cannot save the contents of a MultiMesh.

@export var prop_mesh: Mesh
## 12 floats per copy, in the layout of MultiMesh.buffer.
@export var transforms: PackedFloat32Array = []


func add_copy(at: Transform3D) -> void:
	var b := at.basis
	transforms.append_array([
		b.x.x, b.y.x, b.z.x, at.origin.x,
		b.x.y, b.y.y, b.z.y, at.origin.y,
		b.x.z, b.y.z, b.z.z, at.origin.z,
	])


func get_copy_count() -> int:
	return int(transforms.size() / 12.0)


func _enter_tree() -> void:
	if multimesh != null:
		return
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = prop_mesh
	multimesh.instance_count = get_copy_count()
	multimesh.buffer = transforms
