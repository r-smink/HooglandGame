extends GutTest
## Checks the people data and who is in the world around the player.

const PLAYER: PackedScene = preload("res://player/player.tscn")
const MANAGER: PackedScene = preload("res://people/people_manager.tscn")
const CAR: PackedScene = preload("res://vehicles/hatchback.tscn")
const VISUAL: PackedScene = preload("res://people/person_visual.tscn")
const FRIENDS: Dictionary[String, String] = {
	"jorrit": "Duitser", "rosan": "Rosan", "hanna": "Hanna", "hugo": "Hugo", "wouter": "Vis", "rick": "Pagga",
	"esmee": "Esmee", "jurn": "Willem", "colin": "Kale", "cherly": "Cherly", "roy": "Ed", "michelle": "Michelle",
	"kenn": "Mark", "alesha": "Alesha"}
const SPOT := Vector3(4000, 300, 4000)

var _player: Player
var _people: PeopleManager


func before_each() -> void:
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


func after_all() -> void:
	_people = MANAGER.instantiate()
	_place(&"")
	_people.free()


func test_every_friend_is_present() -> void:
	for id in FRIENDS:
		assert_eq(_people.get_display_name(StringName(id)), FRIENDS[id])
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
