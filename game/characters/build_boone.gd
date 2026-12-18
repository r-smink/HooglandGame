extends SceneTree
## Generates boone.tscn, the body of Henk the farmer (and the plain body of the player), and its meshes.
## Run after changing the model:
## godot --headless --path game -s res://characters/build_boone.gd

const FOLDER: String = "res://characters"


func _init() -> void:
	var material: Material = load(FOLDER + "/boone_material.tres")
	var boone := BooneBuilder.new(material).build()
	boone.set_script(load(FOLDER + "/boone.gd"))
	DirAccess.make_dir_recursive_absolute(FOLDER + "/meshes")
	var indices := 0
	for node in boone.find_children("*", "", true, false):
		node.owner = boone
		var visual := node as MeshInstance3D
		if visual == null:
			continue
		var mesh := visual.mesh as ArrayMesh
		var path := "%s/meshes/%s.res" % [FOLDER, String(visual.get_parent().name).to_snake_case()]
		mesh.take_over_path(path)
		if ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS) != OK:
			push_error("Cannot save " + path)
		indices += mesh.surface_get_array_index_len(0)
	var scene := PackedScene.new()
	scene.pack(boone)
	if ResourceSaver.save(scene, FOLDER + "/boone.tscn") != OK:
		push_error("Cannot save the scene")
	print("Farmer model (Henk): %.0f triangles" % (indices / 3.0))
	boone.free()
	quit()
