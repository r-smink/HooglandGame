extends GutTest
## Checks the props of the stolen bike mission and how pickups show them.

const PROPS: Array[String] = ["mini_lock", "mini_bags", "mini_trumpet", "keys", "mini_bike"]
const CLUES: Array[String] = ["mini_lock", "mini_bags", "mini_trumpet"]


func _make_prop(prop: String) -> MeshInstance3D:
	var visual := (load("res://props/%s.tscn" % prop) as PackedScene).instantiate() as MeshInstance3D
	add_child_autofree(visual)
	return visual


func _make_pickup(item: StringName) -> Pickup:
	var pickup := Pickup.new()
	pickup.item = item
	pickup.position = Vector3(10, 2, 5)
	add_child_autofree(pickup)
	return pickup


## Box around the model in meters, with the pickup at the origin and the model not turned.
func _get_shown_box(pickup: Pickup) -> AABB:
	var visual := pickup.get_child(0).get_child(0) as MeshInstance3D
	return visual.transform * visual.get_aabb()


func test_props_are_cheap() -> void:
	for prop in PROPS:
		var mesh := _make_prop(prop).mesh as ArrayMesh
		assert_eq(mesh.get_surface_count(), 1, prop)
		assert_eq(mesh.surface_get_material(0).resource_path, "res://props/prop_material.tres", prop)
		assert_between(mesh.surface_get_array_index_len(0) / 3.0, 100.0, 2000.0, prop)


func test_props_have_their_real_size() -> void:
	var lengths: Dictionary[String, Vector2] = {"mini_lock": Vector2(0.03, 0.06), "mini_bags": Vector2(0.12, 0.2),
		"mini_trumpet": Vector2(0.12, 0.2), "keys": Vector2(0.08, 0.12), "mini_bike": Vector2(0.8, 1.0)}
	for prop in lengths:
		assert_between(_make_prop(prop).get_aabb().get_longest_axis_size(), lengths[prop].x, lengths[prop].y, prop)


func test_keys_hang_down_from_the_fingers() -> void:
	var box := _make_prop("keys").get_aabb()
	assert_almost_eq(box.end.y, 0.0, 0.005)
	assert_lt(box.position.y, -0.07)
	assert_almost_eq(box.get_center().x, 0.0, 0.01)


func test_bike_stands_on_its_wheels() -> void:
	var box := _make_prop("mini_bike").get_aabb()
	assert_almost_eq(box.position.y, 0.0, 0.005)
	assert_almost_eq(box.get_center().x, 0.0, 0.01)


func test_clues_are_shown_large_and_around_the_middle() -> void:
	for clue in CLUES:
		var box := _get_shown_box(_make_pickup(StringName(clue)))
		assert_almost_eq(box.get_longest_axis_size(), Pickup.SHOWN_SIZE, 0.001, clue)
		assert_almost_eq(box.get_center().length(), 0.0, 0.001, clue)


func test_other_items_are_a_glowing_box() -> void:
	for item: StringName in [&"", &"no_such_prop"]:
		var pickup := _make_pickup(item)
		assert_true((pickup.get_child(0).get_child(0) as MeshInstance3D).mesh is BoxMesh)


func test_pickup_turns_and_has_a_marker() -> void:
	var pickup := _make_pickup(&"mini_lock")
	var model := pickup.get_child(0) as Node3D
	var before := model.rotation.y
	await wait_physics_frames(10)
	assert_ne(model.rotation.y, before)
	assert_gt(model.position.y, 0.5)
	assert_true(pickup.get_child(1) is MissionMarker)


func test_sounds_are_short_and_not_too_loud() -> void:
	for sound: String in ["toot", "click"]:
		var stream := load("res://props/sounds/%s.res" % sound) as AudioStreamWAV
		assert_between(stream.get_length(), 0.05, 0.6, sound)
		var peak := 0
		for i in range(0, stream.data.size(), 2):
			peak = maxi(peak, absi(stream.data.decode_s16(i)))
		assert_between(peak, 5000, 17000, sound)
		assert_lt(absi(stream.data.decode_s16(stream.data.size() - 2)), 300, "%s ends without a tick" % sound)


func test_taking_makes_a_sound_that_cleans_up() -> void:
	var parent := Node.new()
	add_child_autofree(parent)
	var sounds: Dictionary[StringName, String] = {&"mini_trumpet": "toot", &"mini_lock": "click", &"hay": "click"}
	for item in sounds:
		var pickup := Pickup.new()
		pickup.item = item
		parent.add_child(pickup)
		Pickup.play_taken(parent, item)
		pickup.free()
		var player := parent.get_child(0) as AudioStreamPlayer
		assert_eq(player.stream.resource_path, "res://props/sounds/%s.res" % sounds[item])
		assert_true(player.finished.is_connected(player.queue_free))
		# The last sound ends by itself, or right away without a sound card.
		player.finished.emit()
		await wait_physics_frames(2)
		assert_eq(parent.get_child_count(), 0)
