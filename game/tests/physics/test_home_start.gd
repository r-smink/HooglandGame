extends GutTest
## Every hero can start at the own front door of the generated world, with the car and Boone beside it.

const WORLD_FILE: String = "res://world/generated/world.json"
const ABOVE_GROUND: float = 1.15

var _main: Node = null


func after_each() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	GameState.reset()


func _is_free(shape: Shape3D, place: Transform3D) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = place.translated(Vector3.UP * ABOVE_GROUND)
	return _main.get_viewport().world_3d.direct_space_state.intersect_shape(query, 1).is_empty()


func test_every_start_is_free() -> void:
	if not FileAccess.file_exists(WORLD_FILE):
		pass_test("No generated world, run tools/build_world.ps1")
		return
	_main = add_child_autofree((load("res://core/main.tscn") as PackedScene).instantiate())
	await wait_until(func() -> bool: return not _main.get("_is_travelling"), 60.0)
	var world: GameWorld = _main.get_node("%World")
	var player: Player = _main.get_node("%Player")
	var car: RaycastVehicle = _main.get_node("%Hatchback")
	_main.set_physics_process(false)
	var person := CapsuleShape3D.new()
	person.radius = 0.4
	var body := BoxShape3D.new()
	body.size = Vector3(2.0, 1.3, 4.3)
	for hero in HeroSelect.get_choices(PeopleManager.load_people()):
		var start := HomeManager.get_home_start(hero)
		var parking := HomeManager.get_home_parking(hero)
		# Nothing of the last place is in the way.
		car.teleport(Transform3D(Basis.IDENTITY, Vector3(0, 500, 0)))
		player.teleport(Vector3(0, 600, 0), 0.0)
		assert_true(await world.streamer.load_around(start.origin), hero)
		await wait_physics_frames(3)
		assert_true(_is_free(person, start), "%s can stand at the door" % hero)
		assert_true(_is_free(body, parking), "%s has room for the car" % hero)
		if hero != Cast.BOONE:
			var visitor := HomeManager.get_visitor_place(HomeManager.get_household(hero))
			assert_true(_is_free(person, visitor), "%s: room for Boone" % hero)
			assert_gt(visitor.origin.distance_to(parking.origin), 5.0, hero)
		player.teleport(start.origin + Vector3.UP * 0.2, start.basis.get_euler().y)
		car.teleport(parking.translated(Vector3.UP * 0.3))
		await wait_physics_frames(60)
		assert_true(player.is_on_floor(), "%s stands" % hero)
		assert_between(player.global_position.y, -0.1, 0.3, hero)
		assert_lt(player.global_position.distance_to(start.origin), 0.4, hero)
		assert_gt(car.global_basis.y.y, 0.98, "%s: the car is upright" % hero)
		assert_lt(car.global_position.distance_to(parking.origin), 1.2, hero)
