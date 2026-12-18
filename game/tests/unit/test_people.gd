extends GutTest
## Checks the people data and who is in the world around the player.

const PLAYER: PackedScene = preload("res://player/player.tscn")
const MANAGER: PackedScene = preload("res://people/people_manager.tscn")
const CAR: PackedScene = preload("res://vehicles/hatchback.tscn")
const VISUAL: PackedScene = preload("res://people/person_visual.tscn")
const FRIENDS: Dictionary[String, String] = {
	"jorrit": "Duitser", "rosan": "Rosan", "hanna": "Hanna", "hugo": "Hugo", "wouter": "Vis", "rick": "Pagga",
	"esmee": "Esmee", "jurn": "Willem", "colin": "Kale", "cherly": "Cherly", "roy": "Ed", "michelle": "Michelle",
	"kenn": "Mark", "alesha": "Alesha", "mitch": "Miettch", "lusanne": "Lusanne"}
const PLAYABLE: Array[StringName] = [&"jorrit", &"wouter", &"rick", &"jurn", &"colin", &"roy", &"kenn", &"mitch"]
const SPOT := Vector3(4000, 300, 4000)

var _player: Player
var _people: PeopleManager


func before_each() -> void:
	GameState.reset()
	_player = PLAYER.instantiate()
	_player.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(_player)
	_people = MANAGER.instantiate()
	_people.player = _player
	add_child_autofree(_people)


## Puts one friend at a spot far from everything, and all others nowhere.
func _place(id: StringName) -> void:
	for friend in FRIENDS:
		var at := SPOT if StringName(friend) == id else Vector3.INF
		WorldPoints.register(StringName(str(_people.get_person(StringName(friend))["at"])), Transform3D(Basis.IDENTITY, at))


func after_each() -> void:
	GameState.reset()


func after_all() -> void:
	_people = MANAGER.instantiate()
	_place(&"")
	_people.free()


func test_every_friend_is_present() -> void:
	for id in FRIENDS:
		var shown := "Henk" if StringName(id) == GameState.hero else FRIENDS[id]
		assert_eq(_people.get_display_name(StringName(id)), shown, "%s, Henk plays the own role of the hero" % id)
	assert_eq(_people.get_person(&"hanna")["kind"], "child")
	assert_eq(_people.get_person(&"hugo")["kind"], "baby")


func test_data_is_valid() -> void:
	for id in _people.get_ids():
		var person := _people.get_person(id)
		assert_ne(str(person.get("name", "")), "", "%s has a name" % id)
		assert_has(PersonVisual.KINDS, person.get("kind"), "%s has a kind" % id)
		assert_true(person.get("at") is Array or person.get("at") is String, "%s has a place" % id)
		var lines: Array = person.get("chatter", [])
		assert_gt(lines.size(), 0, "%s has something to say" % id)
		for line: String in lines:
			assert_false(line.contains("\u2013") or line.contains("\u2014"), "%s uses plain dashes" % id)
		var look: Dictionary = person.get("look", {})
		for key in PersonVisual.DEFAULT_LOOK:
			if look.has(key):
				assert_true(Color.from_string(str(look[key]), Color(0, 0, 0, 0)).a > 0.5, "%s has a color for %s" % [id, key])


func test_friends_stay_at_their_own_home() -> void:
	var spots: Dictionary[String, bool] = {}
	for id in FRIENDS:
		var person := _people.get_person(StringName(id))
		var at := str(person["at"])
		assert_true(at.begins_with("home_%s_" % person["household"]), id)
		assert_false(spots.has(at), "%s has a spot of their own" % id)
		spots[at] = true
		assert_eq((person["chatter"] as Array).size(), 5, id)


func test_unknown_person() -> void:
	assert_eq(_people.get_display_name(&"nobody"), "")
	assert_eq(_people.get_chatter(&"nobody"), "")
	assert_true(_people.get_person(&"nobody").is_empty())
	assert_false(_people.get_person_position(&"nobody").is_finite())


func test_chatter_goes_round() -> void:
	var lines: Array = _people.get_person(&"rosan")["chatter"]
	for i in lines.size() + 1:
		assert_eq(_people.get_chatter(&"rosan"), lines[i % lines.size()])


func test_people_appear_and_disappear_by_distance() -> void:
	_place(&"wouter")
	_player.global_position = SPOT + Vector3(130, 0, 0)
	_people.update_present()
	assert_null(_people.get_present(&"wouter"), "too far")
	assert_eq(_people.get_person_position(&"wouter"), SPOT, "position is known anyway")
	_player.global_position = SPOT + Vector3(110, 0, 0)
	_people.update_present()
	assert_not_null(_people.get_present(&"wouter"), "near")
	_player.global_position = SPOT + Vector3(140, 0, 0)
	_people.update_present()
	assert_not_null(_people.get_present(&"wouter"), "stays for a while")
	_player.global_position = SPOT + Vector3(10, -300, 0)
	_people.update_present()
	assert_null(_people.get_present(&"wouter"), "height counts too")


func test_people_without_a_registered_home_are_at_the_door() -> void:
	_people._people[&"guest"] = {"id": "guest", "name": "Gast", "at": "home_nowhere_living", "household": "tolsma"}
	_people.update_present()
	assert_null(_people.get_present(&"guest"))
	assert_eq(_people.get_person_position(&"guest"), WorldPoints.resolve("door_tolsma").origin)


func test_talking_sends_the_id() -> void:
	_place(&"jurn")
	_player.global_position = SPOT + Vector3(1, 0, 0)
	_people.update_present()
	watch_signals(EventBus)
	var person := _people.get_present(&"jurn")
	(person.get_node("%Talk") as Interactable).interact(_player)
	assert_signal_emitted_with_parameters(EventBus, "person_talked", [&"jurn"])


func test_name_shows_nearby_only() -> void:
	_place(&"colin")
	_player.global_position = SPOT + Vector3(20, 0, 0)
	_people.update_present()
	var label: Label3D = _people.get_present(&"colin").get_node("%NameLabel")
	await wait_physics_frames(2)
	assert_false(label.visible)
	_player.global_position = SPOT + Vector3(3, 0, 0)
	await wait_physics_frames(2)
	assert_true(label.visible)
	assert_eq(label.text, "Kale")


func test_turns_to_the_player() -> void:
	_place(&"esmee")
	_player.global_position = SPOT + Vector3(3, 0, 0)
	_people.update_present()
	await wait_physics_frames(120)
	var forward := -_people.get_present(&"esmee").global_basis.z
	assert_gt(forward.dot(Vector3.RIGHT), 0.95)


func test_stands_on_the_pavement() -> void:
	var pavement := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4, 1, 4)
	shape.shape = box
	pavement.add_child(shape)
	pavement.position = SPOT + Vector3(0, -0.38, 0)
	add_child_autofree(pavement)
	_place(&"kenn")
	_player.global_position = SPOT + Vector3(3, 0, 0)
	_people.update_present()
	await wait_physics_frames(60)
	assert_almost_eq(_people.get_present(&"kenn").global_position.y, SPOT.y + 0.12, 0.01)


func test_blocks_the_player() -> void:
	_place(&"alesha")
	_player.global_position = SPOT + Vector3(2, 0, 0)
	_people.update_present()
	_player.process_mode = Node.PROCESS_MODE_INHERIT
	await wait_physics_frames(3)
	assert_eq(_people.get_present(&"alesha").collision_layer, PhysicsLayers.CHARACTERS)
	_player.collision_mask |= PhysicsLayers.CHARACTERS
	assert_true(_player.test_move(_player.global_transform, Vector3(-3, 0, 0)))


func test_steps_aside_for_a_car_and_is_never_hit() -> void:
	_place(&"roy")
	var car: RaycastVehicle = CAR.instantiate()
	car.gravity_scale = 0.0
	car.position = SPOT + Vector3(0.2, 0.3, 25)
	add_child_autofree(car)
	_player.global_position = SPOT + Vector3(0, 0, 25)
	_people.update_present()
	EventBus.player_entered_vehicle.emit(car)
	var roy := _people.get_present(&"roy")
	var half := car.data.body_size * 0.5
	var was_hit := false
	for i in 180:
		car.linear_velocity = Vector3(0, 0, -15)
		await wait_physics_frames(1)
		var local := car.global_transform.affine_inverse() * roy.global_position
		was_hit = was_hit or (absf(local.x) < half.x + 0.25 and absf(local.z) < half.z + 0.25)
	assert_false(was_hit, "stays clear")
	assert_lt(car.global_position.z, SPOT.z - 10.0, "the car drives on")
	await wait_physics_frames(240)
	assert_almost_eq(roy.global_position.distance_to(SPOT), 0.0, 0.05, "walks back")


func test_bodies_are_cheap_and_stand_on_the_ground() -> void:
	for id in FRIENDS:
		var person := _people.get_person(StringName(id))
		var body: PersonVisual = VISUAL.instantiate()
		body.setup(person["look"], person["kind"])
		add_child_autofree(body)
		for i in 30:
			body.animate(0.0, 1.0 / 60.0)
		var indices := 0
		var bounds := AABB()
		for node in body.find_children("*", "MeshInstance3D", true, false):
			var part := node as MeshInstance3D
			indices += (part.mesh as ArrayMesh).surface_get_array_index_len(0)
			var box := part.global_transform * part.get_aabb()
			bounds = box if bounds.size == Vector3.ZERO else bounds.merge(box)
		assert_lt(indices / 3.0, 4700.0, id)
		# The boxes around the turned legs of a sitting baby are a little too big.
		var margin := 0.08 if person["kind"] == "baby" else 0.03
		assert_almost_eq(bounds.position.y, 0.0, margin, "%s is on the ground" % id)
		var height: float = person["look"]["height"]
		if person["kind"] == "adult":
			assert_between(bounds.end.y, height - 0.03, height + 0.14, "%s has the right height" % id)


# --- Coming, going and moving ---------------------------------------------------------------

## Adds a person who is not in the data. The place is at y 0, with a floor below it.
func _add(fields: Dictionary) -> void:
	var person := {"id": "test", "name": "Test", "kind": "adult", "at": [5000, 5000], "chatter": ["Hoi."], "look": {"height": 1.8}}
	person.merge(fields, true)
	_people._people[&"test"] = person


func _add_box(at: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at
	add_child_autofree(body)
	return body


func _add_floor() -> void:
	_add_box(Vector3(5000, -0.5, 5000), Vector3(200, 1, 200))


func test_appears_and_leaves_with_flags() -> void:
	_add({"appears_with": "seen", "disappears_with": "gone"})
	_player.global_position = Vector3(5000, 0, 5010)
	_people.update_present()
	assert_null(_people.get_present(&"test"))
	assert_eq(_people.get_person_position(&"test"), Vector3(5000, 0, 5000), "where he will be")
	GameState.set_flag(&"seen")
	await wait_physics_frames(3)
	assert_not_null(_people.get_present(&"test"), "at once")
	GameState.set_flag(&"gone")
	await wait_physics_frames(3)
	assert_null(_people.get_present(&"test"))


func test_appears_after_a_mission() -> void:
	_add({"appears_with": "story_01"})
	_player.global_position = Vector3(5000, 0, 5010)
	_people.update_present()
	assert_null(_people.get_present(&"test"))
	GameState.finished_missions[&"story_01"] = true
	EventBus.mission_finished.emit(&"story_01")
	await wait_physics_frames(3)
	assert_not_null(_people.get_present(&"test"))


func test_loaded_flags_count() -> void:
	_add({"appears_with": "seen", "disappears_with": "story_bike"})
	_player.global_position = Vector3(5000, 0, 5010)
	GameState.from_dictionary({"flags": ["seen"]})
	_people.update_present()
	assert_not_null(_people.get_present(&"test"))
	GameState.from_dictionary({"flags": ["seen"], "finished_missions": ["story_bike"]})
	_people.update_present()
	assert_null(_people.get_present(&"test"))


func test_walks_a_path_once() -> void:
	_add_floor()
	_add({"path": [[5000, 4998], [5002, 4998]]})
	_player.global_position = Vector3(5000, 0, 5010)
	_people.update_present()
	var end := Vector3(5002, 0, 4998)
	assert_eq(_people.get_person_position(&"test"), Vector3(5000, 0, 5000))
	await wait_physics_frames(400)
	assert_almost_eq(_people.get_person_position(&"test").distance_to(end), 0.0, 0.05)
	await wait_physics_frames(60)
	assert_almost_eq(_people.get_person_position(&"test").distance_to(end), 0.0, 0.05, "stays")

	# Also right after a save has been loaded.
	GameState.from_dictionary(JSON.parse_string(JSON.stringify(GameState.to_dictionary())) as Dictionary)
	_player.global_position = Vector3(5000, 0, 5500)
	_people.update_present()
	assert_null(_people.get_present(&"test"))
	assert_eq(_people.get_person_position(&"test"), end)
	_player.global_position = Vector3(5000, 0, 5010)
	_people.update_present()
	await wait_physics_frames(30)
	assert_almost_eq(_people.get_present(&"test").global_position.distance_to(end), 0.0, 0.05)


func _wait_until_near(frames: int) -> float:
	var person := _people.get_present(&"test")
	var nearest := INF
	for i in frames:
		await wait_physics_frames(1)
		nearest = minf(nearest, person.global_position.distance_to(_player.global_position))
	return nearest


func test_comes_to_the_player_and_stays() -> void:
	for gait: String in ["walk", "hop"]:
		_add_floor()
		_add({"gait": gait, "comes_to_player": 20, "look": {"height": 1.30}})
		_player.global_position = Vector3(5012, 0, 5000)
		_people.update_present()
		var nearest := await _wait_until_near(700)
		var person := _people.get_present(&"test")
		assert_between(nearest, 1.9, 2.05, gait)
		assert_gt((-person.global_basis.z).dot(Vector3.RIGHT), 0.95, "looks at the player")
		_player.global_position = Vector3(5015, 0, 5000)
		var at := person.global_position
		await wait_physics_frames(120)
		assert_almost_eq(person.global_position.distance_to(at), 0.0, 0.01, "comes only once")
		assert_eq(_people.get_person_position(&"test"), person.global_position)
		_player.global_position = Vector3(5500, 0, 5000)
		_people.update_present()
		await wait_physics_frames(1)


func test_waits_until_the_player_is_near() -> void:
	_add_floor()
	_add({"comes_to_player": 10})
	_player.global_position = Vector3(5015, 0, 5000)
	_people.update_present()
	await wait_physics_frames(60)
	assert_eq(_people.get_person_position(&"test"), Vector3(5000, 0, 5000))


func test_walks_around_a_wall() -> void:
	_add_floor()
	_add_box(Vector3(5004, 1, 5000), Vector3(0.3, 2, 5))
	_add({"gait": "hop", "comes_to_player": 20})
	_player.global_position = Vector3(5009, 0, 5000)
	_people.update_present()
	assert_between(await _wait_until_near(1200), 1.9, 2.05)


func test_gives_up_behind_a_closed_fence() -> void:
	_add_floor()
	for side: float in [-1.0, 1.0]:
		_add_box(Vector3(5000 + side * 2.0, 1, 5000), Vector3(0.3, 2, 4))
		_add_box(Vector3(5000, 1, 5000 + side * 2.0), Vector3(4, 2, 0.3))
	_add({"comes_to_player": 20})
	_player.global_position = Vector3(5009, 0, 5000)
	_people.update_present()
	await wait_physics_frames(900)
	var person := _people.get_present(&"test")
	var at := person.global_position
	assert_lt(Vector2(at.x - 5000, at.z - 5000).length(), 2.6, "stays inside")
	await wait_physics_frames(60)
	assert_almost_eq(person.global_position.distance_to(at), 0.0, 0.01, "stands still")


func test_does_not_walk_in_front_of_a_car() -> void:
	_add_floor()
	_add({"gait": "hop", "comes_to_player": 20})
	var car: RaycastVehicle = CAR.instantiate()
	car.gravity_scale = 0.0
	car.position = Vector3(5005, 0.3, 5040)
	add_child_autofree(car)
	_player.global_position = Vector3(5012, 0, 5000)
	_people.update_present()
	EventBus.player_entered_vehicle.emit(car)
	var person := _people.get_present(&"test")
	var half := car.data.body_size * 0.5
	var was_hit := false
	for i in 400:
		if i < 300:
			car.linear_velocity = Vector3(0, 0, -12)
		await wait_physics_frames(1)
		var local := car.global_transform.affine_inverse() * person.global_position
		was_hit = was_hit or (absf(local.x) < half.x + 0.2 and absf(local.z) < half.z + 0.2)
	assert_false(was_hit)
	await wait_physics_frames(400)
	assert_lt(person.global_position.distance_to(_player.global_position), 2.1)


func _get_lowest(body: PersonVisual) -> float:
	var lowest := INF
	for side: String in ["Right", "Left"]:
		var foot := body.get_node("Hips/Thigh%s/Shin%s/Foot%s/Mesh" % [side, side, side]) as MeshInstance3D
		for at in foot.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array:
			lowest = minf(lowest, (foot.global_transform * at).y)
	return lowest


func test_hopping_leaves_the_ground_and_lands_on_it() -> void:
	for is_travelling: bool in [false, true]:
		var body: PersonVisual = VISUAL.instantiate()
		body.setup({"height": 1.30})
		body.hops = true
		body.is_travelling = is_travelling
		add_child_autofree(body)
		var highest := 0.0
		var lowest := INF
		var travelled := 0.0
		for i in 600:
			travelled += body.get_pace() / 60.0
			body.animate(0.0, 1.0 / 60.0)
			var feet := _get_lowest(body)
			highest = maxf(highest, feet)
			lowest = minf(lowest, feet)
			if not body.is_in_air():
				assert_between(feet, -0.025, 0.025, "stands on the ground")
		assert_gt(highest, 0.1)
		assert_gt(lowest, -0.025)
		if is_travelling:
			assert_almost_eq(travelled, 10.0, 0.6, "as fast as walking")


func test_holds_a_prop() -> void:
	var body: PersonVisual = VISUAL.instantiate()
	body.setup({"height": 1.6})
	var prop := Node3D.new()
	body.hold(prop)
	add_child_autofree(body)
	for i in 60:
		body.animate(0.0, 1.0 / 60.0)
	assert_almost_eq(prop.global_basis.get_scale(), Vector3.ONE, Vector3.ONE * 0.001, "real size")
	assert_between(prop.global_position.y, 0.6, 1.2)
	assert_gt(prop.global_position.x, 0.05, "in the right hand")


func test_unknown_prop_is_skipped() -> void:
	_add({"holds": "no_such_prop"})
	_player.global_position = Vector3(5000, 0, 5010)
	_people.update_present()
	assert_null(_people.get_present(&"test")._visual._held)


# --- Heights --------------------------------------------------------------------------------

func test_every_height_stands_walks_and_jumps() -> void:
	for height: float in [1.30, 1.42, 1.55, 1.76, 2.0]:
		var body: PersonVisual = VISUAL.instantiate()
		body.setup({"height": height, "hair_style": "bald"})
		add_child_autofree(body)
		for speed: float in [0.0, 2.0, 7.0]:
			for i in 90:
				body.update_motion(speed, 0.0, true, 1.0 / 60.0)
				if i > 45:
					assert_gt(_get_lowest(body), -0.05, "%.2f m at %.0f m/s" % [height, speed])
			if speed == 0.0:
				assert_almost_eq(_get_lowest(body), 0.0, 0.01, "%.2f m stands" % height)
				var head := body.get_node("Hips/Spine/Head/Mesh") as MeshInstance3D
				assert_almost_eq((head.global_transform * head.get_aabb()).end.y, height, 0.04, "%.2f m tall" % height)
		for i in 40:
			body.update_motion(2.0, 4.0 - i * 0.25, false, 1.0 / 60.0)
			assert_true(body._hips.transform.is_finite() and body._thighs[0].transform.is_finite())
		assert_gt(_get_lowest(body), 0.02, "legs are up in the air")
		for i in 60:
			body.update_motion(0.0, 0.0, true, 1.0 / 60.0)
		assert_almost_eq(_get_lowest(body), 0.0, 0.015, "lands")


func test_a_short_adult_has_a_body_to_match() -> void:
	_add({"look": {"height": 1.30}})
	_player.global_position = Vector3(5003, 0, 5000)
	_people.update_present()
	var person := _people.get_present(&"test")
	var capsule := (person.get_node("Shape") as CollisionShape3D).shape as CapsuleShape3D
	assert_almost_eq(capsule.height, 1.30, 0.01)
	assert_almost_eq((person.get_node("NameLabel") as Label3D).position.y, 1.61, 0.01)
	var body: PersonVisual = person.get_node("Visual")
	var small_head := PersonVisual.get_height({"height": 1.30}, "adult") / 1.85
	assert_gt((body.get_node("Hips/Spine/Head/Mesh") as Node3D).scale.y * small_head, 0.85, "an adult head")


# --- A place from outside -------------------------------------------------------------------

func test_a_place_from_outside_moves_somebody_and_back() -> void:
	_place(&"jurn")
	var elsewhere := SPOT + Vector3(1000, 0, 0)
	WorldPoints.register(&"test_elsewhere", Transform3D(Basis(Vector3.UP, 1.0), elsewhere))
	_player.global_position = SPOT + Vector3(8, 0, 0)
	_people.update_present()
	assert_eq(_people.get_present(&"jurn").global_position, SPOT)
	assert_null(_people.get_place(&"jurn"))
	assert_false(_people.is_moved(&"jurn"))

	_people.set_place(&"jurn", &"test_elsewhere")
	assert_null(_people.get_present(&"jurn"), "gone at once")
	assert_eq(_people.get_person_position(&"jurn"), elsewhere)
	assert_eq(_people.get_place(&"jurn"), &"test_elsewhere")
	assert_true(_people.is_moved(&"jurn"))
	await wait_physics_frames(3)
	assert_null(_people.get_present(&"jurn"), "not at home any more")
	_player.global_position = elsewhere + Vector3(8, 0, 0)
	await wait_physics_frames(20)
	var moved := _people.get_present(&"jurn")
	assert_eq(moved.global_position, elsewhere)
	assert_almost_eq(moved.rotation.y, 1.0, 0.01, "turned as the point says")
	assert_eq(_people.get_person_position(&"jurn"), elsewhere)
	_people.set_place(&"jurn", &"test_elsewhere")
	assert_eq(_people.get_present(&"jurn"), moved, "the same place again changes nothing")

	_people.clear_place(&"jurn")
	assert_null(_people.get_present(&"jurn"))
	assert_eq(_people.get_person_position(&"jurn"), SPOT)
	assert_false(_people.is_moved(&"jurn"))
	_player.global_position = SPOT + Vector3(8, 0, 0)
	await wait_physics_frames(3)
	assert_eq(_people.get_present(&"jurn").global_position, SPOT, "back without a restart")
	WorldPoints.register(&"test_elsewhere", Transform3D(Basis.IDENTITY, Vector3.INF))


func test_a_place_from_outside_can_be_coordinates_or_unknown() -> void:
	_place(&"jurn")
	_people.set_place(&"jurn", [4200, 4300, 90])
	assert_eq(_people.get_person_position(&"jurn"), Vector3(4200, 0, 4300))
	_people.set_place(&"jurn", &"test_no_such_point")
	assert_false(_people.is_moved(&"jurn"))
	assert_eq(_people.get_person_position(&"jurn"), SPOT, "at the usual place until the point exists")
	WorldPoints.register(&"test_no_such_point", Transform3D(Basis.IDENTITY, SPOT + Vector3(0, 0, 500)))
	assert_eq(_people.get_person_position(&"jurn"), SPOT + Vector3(0, 0, 500))
	WorldPoints.register(&"test_no_such_point", Transform3D(Basis.IDENTITY, Vector3.INF))
	_people.clear_place(&"nobody")
	assert_null(_people.get_place(&"nobody"))


func test_somebody_who_was_moved_does_not_walk_home() -> void:
	_add_floor()
	_add_box(Vector3(5300, -0.5, 5000), Vector3(40, 1, 40))
	_add({"path": [[5000, 4998], [5002, 4998]], "walk": [5004, 5000]})
	_people.set_place(&"test", [5300, 5000])
	_player.global_position = Vector3(5300, 0, 5015)
	_people.update_present()
	await wait_physics_frames(400)
	assert_almost_eq(_people.get_present(&"test").global_position.distance_to(Vector3(5300, 0, 5000)), 0.0, 0.05, "stays")
	assert_false(_people._has_walked(&"test"), "the path is still to be walked")

	_people.clear_place(&"test")
	_player.global_position = Vector3(5000, 0, 5010)
	_people.update_present()
	assert_eq(_people.get_present(&"test").global_position, Vector3(5000, 0, 5000))
	await wait_physics_frames(150)
	assert_gt(_people.get_person_position(&"test").distance_to(Vector3(5000, 0, 5000)), 0.5, "walks it now")
	assert_true(_people._has_walked(&"test"))


func test_a_place_from_outside_goes_before_the_visit_of_henk() -> void:
	GameState.hero = &"jorrit"
	_people.set_place(&"jorrit", [4200, 4300])
	assert_eq(_people.get_person_position(&"jorrit"), Vector3(4200, 0, 4300))
	_player.global_position = Vector3(4203, 0, 4300)
	_people.update_present()
	assert_eq((_people.get_present(&"jorrit").get_node("NameLabel") as Label3D).text, "Henk", "still played by Henk")
	_people.clear_place(&"jorrit")
	assert_eq(_people.get_person_position(&"jorrit"), HomeManager.get_visitor_place(&"rodel").origin)


# --- Henk and the hero ----------------------------------------------------------------------

func test_henk_is_the_farmer_and_never_playable() -> void:
	var henk := _people.get_person(Cast.HENK)
	assert_eq(henk["name"], "Henk")
	assert_eq(henk["model"], "boone", "the model of Boone")
	assert_almost_eq(float(henk["look"]["height"]), 1.85, 0.001, "as tall as Boone was")
	assert_false(henk.get("playable", false), "never the hero")
	assert_does_not_have(_people.get_playable(), Cast.HENK)
	assert_eq(_people.get_display_name(Cast.HENK), "Henk")
	assert_eq((henk["chatter"] as Array).size(), 5)
	for line: String in henk["chatter"] + henk["visit_chatter"]:
		assert_false(line.contains("Boone"), line)
	var at := _people.get_person_position(Cast.HENK)
	var farm := WorldPoints.resolve("farm_yard").origin
	assert_lt(Vector2(at.x - farm.x, at.z - farm.z).length(), 10.0, "on the farm")
	assert_gt(Vector2(at.x - farm.x, at.z - farm.z).length(), 3.0, "not on the spot where the work is done")


func test_henk_can_be_talked_to_at_the_farm() -> void:
	var at := _people.get_person_position(Cast.HENK)
	_player.global_position = at + Vector3(3, 0, 0)
	_people.update_present()
	var henk := _people.get_present(Cast.HENK)
	assert_not_null(henk)
	assert_eq((henk.get_node("NameLabel") as Label3D).text, "Henk")
	assert_false(henk.has_node("Visual/Hips/Spine/Head/Hair"), "the model of the farmer")
	assert_eq(_people.get_chatter(Cast.HENK), _people.get_person(Cast.HENK)["chatter"][0], "his lines of the farm")
	watch_signals(EventBus)
	(henk.get_node("%Talk") as Interactable).interact(_player)
	assert_signal_emitted_with_parameters(EventBus, "person_talked", [Cast.HENK])


func test_henk_visits_the_home_of_the_hero() -> void:
	GameState.hero = &"jorrit"
	var place := HomeManager.get_visitor_place(&"rodel")
	assert_eq(_people.get_person_position(&"jorrit"), place.origin, "known from far away")
	_player.global_position = place * Vector3(3, 0, 0)
	_people.update_present()
	var henk := _people.get_present(&"jorrit")
	assert_eq(henk.person_id, &"jorrit", "missions find him by the role")
	assert_eq((henk.get_node("NameLabel") as Label3D).text, "Henk")
	assert_false(henk.has_node("Visual/Hips/Spine/Head/Hair"), "the model of the farmer")
	assert_has(_people.get_person(Cast.HENK)["visit_chatter"], _people.get_chatter(&"jorrit"), "visitor lines")
	watch_signals(EventBus)
	(henk.get_node("%Talk") as Interactable).interact(_player)
	assert_signal_emitted_with_parameters(EventBus, "person_talked", [&"jorrit"])
	await wait_physics_frames(120)
	assert_gt((-henk.global_basis.z).dot(place.basis.x), 0.95, "looks at the player")
	assert_eq(_people.get_person(&"jorrit")["name"], "Jorrit", "the role keeps its data")
	assert_eq(_people.get_person_position(&"jorrit"), henk.global_position)


func test_henk_is_only_once_in_the_world() -> void:
	GameState.hero = &"jorrit"
	var door := HomeManager.get_visitor_place(&"rodel").origin
	# The farm next to the house, for this test.
	_people._people[Cast.HENK] = _people.get_person(Cast.HENK).merged({"at": [door.x + 6.0, door.z]}, true)
	_player.global_position = door + Vector3(3, 0, 0)
	_people.update_present()
	_people.update_present()
	var at_door := _people.get_present(&"jorrit") != null
	var at_farm := _people.get_present(Cast.HENK) != null
	assert_true(at_door != at_farm, "one of the two")


func test_henk_comes_to_the_door_only_when_a_mission_needs_him() -> void:
	GameState.hero = &"jorrit"
	var missions: Missions = autofree(Missions.new())
	_people.missions = missions
	missions.book = MissionBook.new()
	missions.book.add([_mission("m_door", "jorrit")])
	assert_true(_people.is_stand_in_needed(), "a mission of the role of the hero can start")
	assert_true(_people.is_around(&"jorrit"))
	assert_true(_people.is_around(Cast.HENK))
	GameState.finished_missions[&"m_door"] = true
	assert_false(_people.is_stand_in_needed(), "nothing to ask")
	assert_false(_people.is_around(&"jorrit"))
	assert_true(_people.is_around(Cast.HENK), "at the farm he always is")
	missions.run = MissionRun.new(_mission("m_talk", "rosan", "jorrit"))
	assert_true(_people.is_stand_in_needed(), "a running mission talks to the role")
	missions.run = MissionRun.new(_mission("m_other", "rosan"))
	assert_false(_people.is_stand_in_needed())
	missions.run = null
	_people.missions = null


func _mission(id: String, giver: String, talk_to: String = "") -> Dictionary:
	var steps: Array = [{"type": "goto", "at": [0, 0], "text": "Ga"}]
	if not talk_to.is_empty():
		steps.append({"type": "talk", "person": talk_to, "text": "Praat", "lines": []})
	return {"id": id, "chain": "test_" + id, "order": 1, "title": id, "start": {"person": giver},
		"intro": [], "outro": [], "steps": steps}


func test_henk_stands_outside_and_next_to_the_door() -> void:
	for hero in PLAYABLE:
		GameState.hero = hero
		var household := StringName(str(_people.get_person(hero)["household"]))
		var door := HomeManager.get_door(HomeManager.load_homes()[household])
		var at := _people.get_person_position(hero)
		assert_eq(at.y, 0.0, hero)
		var local := door.affine_inverse() * at
		assert_between(absf(local.x), 1.8, 3.0, "%s: beside the door" % hero)
		assert_lt(absf(local.z), 1.0, "%s: close to the wall, not on the road" % hero)
		for other in FRIENDS:
			if StringName(other) != hero:
				assert_eq(_people._resolve(StringName(other)), WorldPoints.resolve(_people.get_person(StringName(other))["at"]),
						"%s stays at home" % other)


func test_names_and_lines_of_the_hero() -> void:
	assert_eq(_people.get_display_name(&"boone"), "Duitser", "the default hero")
	assert_eq(_people.get_display_name(&"jorrit"), "Henk")
	assert_eq(_people.get_hero_names(), PackedStringArray(["Duitser", "Jorrit"]))
	var own := _people.get_chatter(&"jurn")
	GameState.hero = &"jurn"
	assert_eq(_people.get_display_name(&"boone"), "Willem")
	assert_eq(_people.get_display_name(&"jurn"), "Henk")
	assert_eq(_people.get_display_name(&"jorrit"), "Duitser")
	assert_eq(_people.get_display_name(&"rosan"), "Rosan")
	assert_eq(_people.get_display_name(Cast.HENK), "Henk")
	assert_eq(_people.get_hero_names(), PackedStringArray(["Willem", "Jurn"]))
	var lines: Dictionary[String, bool] = {}
	for i in 5:
		lines[_people.get_chatter(&"jurn")] = true
	assert_eq(lines.size(), 5)
	assert_false(lines.has(own))
	GameState.hero = &"mitch"
	assert_eq(_people.get_hero_names(), PackedStringArray(["Miettch", "Mitch"]))


func test_only_the_chosen_friends_can_be_the_hero() -> void:
	var people := PeopleManager.load_people()
	assert_false(people.has(&"boone"))
	assert_false(_people.get_ids().has(&"boone"))
	assert_true(people.has(Cast.HENK))
	var playable := _people.get_playable()
	assert_eq(playable.size(), PLAYABLE.size())
	for id in PLAYABLE:
		assert_has(playable, id)
		assert_eq(people[id]["kind"], "adult")


# Henk on the yard by day and in the kitchen of the farmhouse in the evening.

## The farmhouse registers the spots, among them the table in the kitchen.
func _add_farmhouse() -> HomeManager:
	var homes: HomeManager = load("res://homes/home_manager.tscn").instantiate()
	homes.player = _player
	add_child_autofree(homes)
	return homes


func _is_on_the_yard(at: Vector3) -> bool:
	var yard := WorldPoints.resolve("farm_yard").origin
	return at.y < 1.0 and Vector2(at.x - yard.x, at.z - yard.z).length() < 10.0


func test_henk_is_on_the_yard_by_day_and_in_the_kitchen_in_the_evening() -> void:
	_add_farmhouse()
	var table := WorldPoints.resolve("home_farm_table")
	assert_true(table.origin.is_finite())
	assert_gt(table.origin.y, HomeManager.INSIDE_HEIGHT, "Inside the farmhouse")
	for hour: float in [6.0, 9.0, 12.0, 18.9]:
		DayNight.set_hour(hour)
		_people.update_present()
		assert_false(_people.is_at_evening_place(Cast.HENK), "%.1f" % hour)
		assert_true(_is_on_the_yard(_people.get_person_position(Cast.HENK)), "%.1f on the yard" % hour)
	for hour: float in [19.0, 22.0, 2.0, 5.9]:
		DayNight.set_hour(hour)
		_people.update_present()
		assert_eq(_people.get_person_position(Cast.HENK), table.origin, "%.1f at the table" % hour)
	_player.global_position = table * Vector3(0, 0, 2.0)
	_people.update_present()
	var henk := _people.get_present(Cast.HENK)
	assert_not_null(henk, "Met in the kitchen")
	assert_eq(henk.global_position, table.origin)
	assert_eq(_people.get_chatter(Cast.HENK), _people.get_person(Cast.HENK)["chatter"][0], "His own lines")


func test_henk_does_not_vanish_while_the_player_sees_him() -> void:
	_add_farmhouse()
	DayNight.set_hour(18.5)
	var yard := _people.get_person_position(Cast.HENK)
	_player.global_position = yard + Vector3(4, 0, 0)
	_people.update_present()
	var henk := _people.get_present(Cast.HENK)
	assert_not_null(henk)
	DayNight.set_hour(19.5)
	_people.update_present()
	assert_eq(_people.get_present(Cast.HENK), henk, "Stays on the yard while the player looks")
	assert_false(_people.is_at_evening_place(Cast.HENK))
	_player.global_position = yard + Vector3(400, 0, 0)
	_people.update_present()
	assert_true(_people.is_at_evening_place(Cast.HENK), "Goes in when the player has gone")
	assert_eq(_people.get_person_position(Cast.HENK), WorldPoints.resolve("home_farm_table").origin)


func test_a_mission_of_henk_starts_on_the_yard_and_in_the_kitchen() -> void:
	var homes := _add_farmhouse()
	var missions: Missions = load("res://missions/missions.tscn").instantiate()
	missions.player = _player
	missions.homes = homes
	missions.people = _people
	add_child_autofree(missions)
	missions.book = MissionBook.new()
	missions.book.add([_mission("m_henk", "henk")])
	for hour: float in [12.0, 21.0]:
		DayNight.set_hour(hour)
		_player.global_position = Vector3.ZERO
		_people.update_present()
		var at := _people.get_person_position(Cast.HENK)
		var blip: Vector3 = missions.call("_get_reachable", at)
		if hour > 19.0:
			assert_eq(at, WorldPoints.resolve("home_farm_table").origin)
			assert_eq(blip, homes.get_entrance(HomeManager.FARM), "The map shows the door of the farmhouse")
		else:
			assert_true(_is_on_the_yard(at))
			assert_eq(blip, at, "The map shows him on the yard")
		_player.global_position = at + Vector3(2, 0, 0)
		_people.update_present()
		var henk := _people.get_present(Cast.HENK)
		assert_not_null(henk, "%.1f" % hour)
		if henk == null:
			continue
		(henk.get_node("%Talk") as Interactable).interact(_player)
		assert_not_null(missions.run, "%.1f: talking to Henk starts his mission" % hour)
		if missions.run != null:
			assert_eq(str(missions.run.mission["id"]), "m_henk")
		missions.run = null


func test_henk_in_the_kitchen_is_still_only_once_in_the_world() -> void:
	GameState.hero = &"jorrit"
	_add_farmhouse()
	DayNight.set_hour(21.0)
	var door := HomeManager.get_visitor_place(&"rodel").origin
	# The kitchen next to the house, for this test.
	WorldPoints.register(&"home_farm_table", Transform3D(Basis.IDENTITY, door + Vector3(6, 0, 0)))
	_player.global_position = door + Vector3(3, 0, 0)
	_people.update_present()
	_people.update_present()
	assert_true(_people.is_at_evening_place(Cast.HENK))
	var at_door := _people.get_present(&"jorrit") != null
	var at_farm := _people.get_present(Cast.HENK) != null
	assert_true(at_door != at_farm, "one of the two")
	WorldPoints.register(&"home_farm_table", Transform3D(Basis.IDENTITY, Vector3.INF))
