extends SceneTree
## Generates the meshes and sounds of the air rifle and its targets. Run after changing a model:
## godot --headless --path game -s res://airgun/build_airgun.gd

const FOLDER: String = "res://airgun"


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER + "/meshes")
	DirAccess.make_dir_recursive_absolute(FOLDER + "/sounds")
	var meshes := AirgunBuilder.build_meshes(load("res://props/prop_material.tres") as Material)
	for mesh in meshes:
		_save(meshes[mesh], "%s/meshes/%s.res" % [FOLDER, mesh])
		print("%s: %.0f triangles, %s" % [mesh, meshes[mesh].surface_get_array_index_len(0) / 3.0, meshes[mesh].get_aabb()])
	var sounds := AirgunBuilder.build_sounds()
	for sound in sounds:
		_save(sounds[sound], "%s/sounds/%s.res" % [FOLDER, sound])
	quit()


func _save(resource: Resource, path: String) -> void:
	if ResourceSaver.save(resource, path, ResourceSaver.FLAG_COMPRESS) != OK:
		push_error("Cannot save " + path)
