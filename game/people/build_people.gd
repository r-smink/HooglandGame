extends SceneTree
## Generates the meshes and person_visual.tscn. Run after changing the model:
## godot --headless --path game -s res://people/build_people.gd

const FOLDER: String = "res://people"


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER + "/meshes")
	var meshes := PersonBuilder.new(load(FOLDER + "/person_material.tres") as Material).build_all()
	for mesh_name in meshes:
		var mesh := meshes[mesh_name]
		if ResourceSaver.save(mesh, "%s/meshes/%s.res" % [FOLDER, mesh_name], ResourceSaver.FLAG_COMPRESS) != OK:
			push_error("Cannot save " + mesh_name)
		print("%s: %.0f triangles" % [mesh_name, mesh.surface_get_array_index_len(0) / 3.0])
	_save_scene()
	quit()


## The same joints as Boone, with empty meshes that PersonVisual fills in.
func _save_scene() -> void:
	var body := Node3D.new()
	body.name = "PersonVisual"
	body.set_script(load(FOLDER + "/person_visual.gd"))
	var hips := _joint(body, "Hips", BooneBuilder.HIPS, Vector3.ZERO)
	var spine := _joint(hips, "Spine", BooneBuilder.SPINE, BooneBuilder.HIPS)
	var head := _joint(spine, "Head", BooneBuilder.HEAD, BooneBuilder.SPINE)
	for extra: String in ["Eyes", "Hair", "Hat", "Glasses", "Beard"]:
		_mesh(head, extra)
	for side: float in [1.0, -1.0]:
		var suffix := "Right" if side > 0.0 else "Left"
		var mirror := Vector3(side, 1, 1)
		var arm := _joint(spine, "Arm" + suffix, BooneBuilder.SHOULDER * mirror, BooneBuilder.SPINE)
		_joint(arm, "Forearm" + suffix, BooneBuilder.ELBOW * mirror, BooneBuilder.SHOULDER * mirror)
		var thigh := _joint(hips, "Thigh" + suffix, BooneBuilder.HIP * mirror, BooneBuilder.HIPS)
		var shin := _joint(thigh, "Shin" + suffix, BooneBuilder.KNEE * mirror, BooneBuilder.HIP * mirror)
		_joint(shin, "Foot" + suffix, BooneBuilder.ANKLE * mirror, BooneBuilder.KNEE * mirror)
	_mesh(body, "Mat")
	for node in body.find_children("*", "", true, false):
		node.owner = body
	var scene := PackedScene.new()
	scene.pack(body)
	if ResourceSaver.save(scene, FOLDER + "/person_visual.tscn") != OK:
		push_error("Cannot save the scene")
	body.free()


func _joint(parent: Node3D, joint_name: String, at: Vector3, parent_at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.name = joint_name
	node.position = at - parent_at
	parent.add_child(node)
	_mesh(node, "Mesh").position = Vector3(0, -at.y, 0)
	return node


func _mesh(parent: Node3D, mesh_name: String) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	visual.name = mesh_name
	parent.add_child(visual)
	return visual
