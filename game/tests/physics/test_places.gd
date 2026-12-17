extends GutTest
## Visits every place of the generated world, on foot and in the car.

const WORLD_FILE: String = "res://world/generated/world.json"
const TRAVEL_SECONDS: float = 30.0

var _main: Node = null
var _player: Player = null
var _car: RaycastVehicle = null


func after_each() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func test_every_place_has_solid_ground() -> void:
	if not FileAccess.file_exists(WORLD_FILE):
		pass_test("No generated world, run tools/build_world.ps1")
		return
	var scene: PackedScene = load("res://core/main.tscn")
	_main = add_child_autofree(scene.instantiate())
	_player = _main.get_node("%Player")
	_car = _main.get_node("%Hatchback")
	await _wait_for_arrival()
	var places := WorldInfo.load_from(WORLD_FILE).places
	assert_gt(places.size(), 10)
	for place in places:
		await _visit(place)
	_player.enter_vehicle(_car)
	for place: WorldInfo.Place in [places[1], places[9]]:
		await _visit(place)
		assert_true(_player.is_driving(), "still driving at " + place.name)


func _visit(place: WorldInfo.Place) -> void:
	_main.call("_on_place_selected", {"x": place.position.x, "z": place.position.z, "yaw": place.yaw})
	await _wait_for_arrival()
	await wait_seconds(1.5)
	assert_almost_eq(_car.global_position.x, place.position.x, 1.5, "car x at " + place.name)
	assert_almost_eq(_car.global_position.z, place.position.z, 1.5, "car z at " + place.name)
	assert_gt(_car.global_basis.y.y, 0.98, "car is upright at " + place.name)
	assert_between(_car.global_position.y, -0.2, 1.0, "car height at " + place.name)
	if not _player.is_driving():
		assert_true(_player.is_on_floor(), "player stands at " + place.name)
		assert_between(_player.global_position.y, -0.1, 0.3, "player height at " + place.name)


func _wait_for_arrival() -> void:
	await wait_until(func() -> bool: return not _main.get("_is_travelling"), TRAVEL_SECONDS)
	assert_false(_main.get("_is_travelling"), "arrived in time")
