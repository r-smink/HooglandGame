extends GutTest
## The driven vehicle gets a real headlight when it is dark.


func after_each() -> void:
	GameState.extra.erase("clock")


func test_headlight_is_on_at_night_with_a_driver() -> void:
	DayNight.set_hour(23.0)
	var car: RaycastVehicle = preload("res://vehicles/hatchback.tscn").instantiate()
	add_child_autofree(car)
	assert_null(car.get("_lamp"), "No light without a driver")
	car.has_driver = true
	var lamp := car.get("_lamp") as SpotLight3D
	assert_not_null(lamp)
	if lamp == null:
		return
	assert_true(lamp.visible)
	assert_gt(lamp.light_energy, 3.0)
	var ahead := -lamp.global_basis.z
	assert_gt(ahead.dot(-car.global_basis.z), 0.9, "The beam points where the car drives")
	DayNight.set_hour(12.0)
	assert_false(lamp.visible, "Off by day")
