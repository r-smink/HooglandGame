extends SceneTree
## Generates the meshes, scenes and sounds of the props. Run after changing a model:
## godot --headless --path game -s res://props/build_props.gd

const FOLDER: String = "res://props"


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER + "/meshes")
	DirAccess.make_dir_recursive_absolute(FOLDER + "/sounds")
	var meshes := PropBuilder.build_all(load(FOLDER + "/prop_material.tres") as Material)
	for prop in meshes:
		var path := "%s/meshes/%s.res" % [FOLDER, prop]
		_save(meshes[prop], path)
		var visual := MeshInstance3D.new()
		visual.name = prop.to_pascal_case()
		visual.mesh = load(path)
		var scene := PackedScene.new()
		scene.pack(visual)
		_save(scene, "%s/%s.tscn" % [FOLDER, prop])
		visual.free()
		print("%s: %.0f triangles, %s" % [prop, meshes[prop].surface_get_array_index_len(0) / 3.0, meshes[prop].get_aabb()])
	var sounds := PropSounds.build_all()
	for sound in sounds:
		_save(sounds[sound], "%s/sounds/%s.res" % [FOLDER, sound])
	quit()


func _save(resource: Resource, path: String) -> void:
	if ResourceSaver.save(resource, path, ResourceSaver.FLAG_COMPRESS) != OK:
		push_error("Cannot save " + path)
