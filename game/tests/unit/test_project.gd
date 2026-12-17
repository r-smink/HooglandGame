extends GutTest
## Guards the project setup: settings, scripts, scenes and translations.


func test_uses_jolt_physics() -> void:
	assert_eq(ProjectSettings.get_setting("physics/3d/physics_engine"), "Jolt Physics")


func test_physics_layers_are_named() -> void:
	assert_eq(ProjectSettings.get_setting("layer_names/3d_physics/layer_1"), "world")
	assert_eq(ProjectSettings.get_setting("layer_names/3d_physics/layer_3"), "vehicles")


func test_all_scripts_compile() -> void:
	var paths := _find_files("res://", ".gd")
	assert_gt(paths.size(), 2)
	for path in paths:
		var script: GDScript = load(path)
		assert_true(script != null and script.can_instantiate(), "Compiles: " + path)


func test_all_scenes_load() -> void:
	var paths := _find_files("res://", ".tscn")
	assert_gt(paths.size(), 0)
	for path in paths:
		var scene: PackedScene = load(path)
		assert_true(scene != null and scene.can_instantiate(), "Loads: " + path)


func test_main_scene_shows_game_name() -> void:
	var scene: PackedScene = load(ProjectSettings.get_setting("application/run/main_scene"))
	var main: Node = scene.instantiate()
	main.set("test_level", load("res://levels/greybox.tscn"))
	add_child_autofree(main)
	var title: Label = main.get_node("%Title")
	assert_eq(title.text, "GAME_TITLE")
	assert_eq(tr("GAME_TITLE"), "GTA Hoogland")


func test_dutch_translation_is_active() -> void:
	TranslationServer.set_locale("nl")
	assert_eq(tr("MAIN_VERSION"), "Versie %s")


func test_launch_options() -> void:
	assert_false(LaunchOptions.from_args([]).is_automated())
	assert_true(LaunchOptions.from_args(["--smoke-test"]).smoke_test)
	assert_eq(LaunchOptions.from_args(["--screenshot=C:/a.png"]).screenshot_path, "C:/a.png")


func _find_files(folder: String, extension: String) -> PackedStringArray:
	var found: PackedStringArray = []
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(extension):
			found.append(folder.path_join(file))
	for child in DirAccess.get_directories_at(folder):
		if child != "addons" and not child.begins_with("."):
			found.append_array(_find_files(folder.path_join(child), extension))
	return found
