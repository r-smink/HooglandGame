extends GutTest
## Fields, work, milking and selling, without the world around it.

var _farm: Farm
var _tractor: RaycastVehicle
var _events: Array[Dictionary] = []


func before_each() -> void:
	GameState.reset()
	_events.clear()
	EventBus.game_event.connect(_on_event)
	_tractor = (load("res://vehicles/tractor.tscn") as PackedScene).instantiate()
	add_child_autofree(_tractor)
	_farm = (load("res://farm/farm.tscn") as PackedScene).instantiate()
	_farm.tractor = _tractor
	add_child_autofree(_farm)
	_farm.set_physics_process(false)
	_tractor.set_physics_process(false)


func after_each() -> void:
	EventBus.game_event.disconnect(_on_event)
	GameState.reset()


func _on_event(event: StringName, data: Dictionary) -> void:
	_events.append({"event": event, "data": data})


func _sum(event: StringName, key: String) -> float:
	var total := 0.0
	for entry in _events:
		if entry["event"] == event:
			total += float((entry["data"] as Dictionary)[key])
	return total


## Puts the tractor in a field and lets it work there. Returns the number of cells that were cut.
func _work(field_name: String, steps: int = 10) -> int:
	var field := _farm.get_field(field_name)
	var before := field.count_ripe()
	var middle := field.get_cell_center(Vector2i(roundi(field.columns * 0.5), roundi(field.rows * 0.5)))
	var pose := Basis(Vector3.UP, field.rotation.y)
	_tractor.has_driver = true
	for i in steps:
		_tractor.global_transform = Transform3D(pose, middle - pose.z * float(i))
		_tractor.linear_velocity = -pose.z * 3.0
		_farm._work()
	_farm._report()
	return before - field.count_ripe()


func test_named_fields_have_their_crop() -> void:
	var wanted := {"field_grass": &"grass", "field_maize": &"maize", "field_grain": &"grain"}
	for field_name: String in wanted:
		var field := _farm.get_field(field_name)
		assert_not_null(field)
		assert_true(field.is_own)
		assert_eq(field.crop, wanted[field_name])
		assert_true(field.is_ripe(WorldPoints.resolve(field_name).origin), field_name + " grows at its point")


func test_hoogland_west_has_many_fields_and_herds() -> void:
	var crops := {}
	for field in _farm.fields:
		crops[field.crop] = crops.get(field.crop, 0) + 1
	assert_gt(crops[&"maize"], 8)
	assert_gt(crops[&"grain"], 4)
	assert_gt(_farm.herds.size(), 40)


func test_mowing_gives_grass_per_square_meter() -> void:
	GameState.finished_missions[&"story_04"] = true
	var cells := _work("field_grass")
	assert_between(cells, 8, 30)
	assert_almost_eq(GameState.count_item(&"grass"), cells * 4.0, 0.01)
	assert_almost_eq(_sum(&"grass_mown", "m2"), cells * 4.0, 0.01)
	assert_eq(_work("field_grass"), 0, "A mown strip gives nothing again")


func test_harvest_gives_kilograms() -> void:
	GameState.set_flag(&"harvest")
	var maize := _work("field_maize")
	var grain := _work("field_grain")
	assert_gt(maize, 8)
	assert_almost_eq(GameState.count_item(&"maize"), maize * 4.0 * _farm.settings.maize_kg_per_m2, 0.01)
	assert_almost_eq(GameState.count_item(&"grain"), grain * 4.0 * _farm.settings.grain_kg_per_m2, 0.01)
	assert_almost_eq(_sum(&"crop_harvested", "kg"),
			GameState.count_item(&"maize") + GameState.count_item(&"grain"), 0.01)


func test_work_is_locked_until_the_story_allows_it() -> void:
	watch_signals(EventBus)
	assert_eq(_work("field_grass"), 0)
	assert_eq(_work("field_maize"), 0)
	assert_signal_emitted(EventBus, "message_requested")
	assert_false(_farm.is_unlocked(&"maize"))
	GameState.finished_missions[&"story_11"] = true
	assert_true(_farm.is_unlocked(&"maize"))
	assert_true(_farm.is_unlocked(&"grain"))
	assert_false(_farm.is_unlocked(&"grass"))


func test_other_fields_cannot_be_cut() -> void:
	for field in _farm.fields:
		if not field.is_own:
			assert_eq(field.cut(field.get_cell_center(Vector2i(roundi(field.columns * 0.5), roundi(field.rows * 0.5)))), 0.0)


func test_cut_cells_grow_back() -> void:
	var field := _farm.get_field("field_maize")
	var at := WorldPoints.resolve("field_maize").origin
	assert_eq(field.cut(at), 4.0)
	field.grow(_farm.settings.regrow_seconds * 0.6)
	assert_false(field.is_ripe(at))
	assert_gt(field.get_growth(field.get_cell(at)), 0, "Halfway the plants are small")
	field.grow(_farm.settings.regrow_seconds * 0.41)
	assert_true(field.is_ripe(at))
	assert_eq(field.cut(at), 4.0)


func test_plants_exist_only_near_the_eye() -> void:
	var field := _farm.get_field("field_maize")
	var at := WorldPoints.resolve("field_maize").origin
	for i in 80:
		field.update_view(at + Vector3.UP * 2.0, true)
	assert_gt(field.get_patch_count(), 10)
	field.update_view(at + Vector3(5000, 0, 0), true)
	assert_eq(field.get_patch_count(), 0)


func test_a_cow_gives_milk_and_refills() -> void:
	var settings := _farm.settings
	assert_between(_farm.dairy.herd.animals.size(), 6, 10)
	_farm.dairy.milk(0, settings.milk_seconds * 0.5)
	assert_eq(GameState.count_item(&"milk"), 0.0)
	_farm.dairy.milk(0, settings.milk_seconds * 0.6)
	assert_eq(GameState.count_item(&"milk"), settings.milk_liters)
	assert_eq(_sum(&"cow_milked", "liters"), settings.milk_liters)
	_farm.dairy.milk(0, settings.milk_seconds * 2.0)
	assert_eq(GameState.count_item(&"milk"), settings.milk_liters, "An empty cow gives nothing")
	_farm.dairy.update(settings.milk_refill_seconds + 1.0)
	assert_true(_farm.dairy.has_milk(0))
	_farm.dairy.milk(0, settings.milk_seconds)
	assert_eq(GameState.count_item(&"milk"), settings.milk_liters * 2.0)


func test_selling_pays_the_price_per_item() -> void:
	var start := GameState.get_euros()
	GameState.add_item(&"milk", 100.0)
	GameState.add_item(&"grass", 400.0)
	GameState.add_item(&"maize", 50.0)
	GameState.add_item(&"grain", 10.0)
	assert_almost_eq((_farm.get_node("MilkTank") as FarmStand).sell_all(), 60.0, 0.001)
	assert_almost_eq(GameState.get_euros(), start + 60.0, 0.001)
	assert_eq(GameState.count_item(&"grass"), 400.0, "The tank buys milk only")
	assert_almost_eq((_farm.get_node("Coop") as FarmStand).sell_all(), 48.0 + 9.0 + 2.4, 0.001)
	assert_almost_eq(GameState.get_euros(), start + 119.4, 0.001)
	assert_eq(GameState.count_item(&"maize"), 0.0)
	assert_eq(_events.size(), 4, "One sold event per item")
	assert_eq((_farm.get_node("Coop") as FarmStand).sell_all(), 0.0)


func test_machine_follows_the_crop() -> void:
	var implement := _tractor.get_node("Implement") as Implement
	_tractor.global_position = WorldPoints.resolve("field_maize").origin
	_farm._update_machine()
	assert_true(implement.is_trailer())
	_tractor.global_position = WorldPoints.resolve("field_grass").origin
	_farm._update_machine()
	assert_false(implement.is_trailer())
