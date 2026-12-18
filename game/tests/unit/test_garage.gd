extends GutTest
## Respraying: prices, colours on every kind of vehicle, the saved colour, the wanted level and the corner of Roy.

const SCENE: PackedScene = preload("res://garage/garages.tscn")
const HATCHBACK: PackedScene = preload("res://vehicles/hatchback.tscn")
const TRACTOR: PackedScene = preload("res://vehicles/tractor.tscn")
const SCOOTER: PackedScene = preload("res://vehicles/scooter.tscn")
const STREET_CAR: PackedScene = preload("res://vehicles/street_car.tscn")
const YELLOW := Color(0.93, 0.78, 0.12)

var _player: Player
var _police: Police
var _garages: Garages
var _vehicles: Array[RaycastVehicle] = []
var _messages: Array[String] = []


## A vehicle of somebody else that takes paint through its own methods, like the bike.
class OwnPaint extends Node3D:
	var color := Color(0.2, 0.2, 0.2)

	func set_paint_color(value: Color) -> void:
		color = value

	func get_paint_color() -> Color:
		return color


func before_each() -> void:
	GameState.reset()
	_messages.clear()
	_vehicles = []
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	add_child_autofree(ground)
	_player = preload("res://player/player.tscn").instantiate()
	add_child_autofree(_player)
	_police = preload("res://police/police.tscn").instantiate()
	_police.player = _player
	add_child_autofree(_police)
	_garages = SCENE.instantiate()
	_garages.player = _player
	_garages.police = _police
	_garages.vehicles = _vehicles
	_garages.data = _garages.data.duplicate()
	_garages.data.clumsy_chance = 0.0
	_garages.data.spray_seconds = 0.05
	_garages.data.fade_seconds = 0.02
	add_child_autofree(_garages)
	EventBus.message_requested.connect(_on_message)
	await wait_physics_frames(2)


func after_each() -> void:
	EventBus.message_requested.disconnect(_on_message)
	get_tree().paused = false
	GameState.reset()


func _on_message(text: String) -> void:
	_messages.append(text)


func _add(scene: PackedScene, node_name: String, at: Vector3 = Vector3(0, 0.5, 30)) -> RaycastVehicle:
	var vehicle: RaycastVehicle = scene.instantiate()
	vehicle.name = node_name
	vehicle.position = at
	vehicle.freeze = true
	add_child_autofree(vehicle)
	_vehicles.append(vehicle)
	return vehicle


func _add_street_car(at: Vector3 = Vector3(8, 0.5, 30)) -> StreetCar:
	var taken: StreetCar = STREET_CAR.instantiate()
	taken.setup(load("res://traffic/cars/kievit.tres"), Color(0.12, 0.36, 0.62))
	taken.name = "StreetCar1"
	taken.position = at
	taken.freeze = true
	add_child_autofree(taken)
	_vehicles.append(taken)
	return taken


## Puts a vehicle in a bay with the player behind the wheel.
func _park_in(vehicle: RaycastVehicle, bay: SprayBay) -> void:
	vehicle.global_transform = bay.global_transform.translated(Vector3.UP * 0.5)
	_player.enter_vehicle(vehicle)
	await wait_physics_frames(2)


func _assert_color(got: Color, expected: Color, text: String = "") -> void:
	assert_lt(GarageData.get_distance(got, expected), 0.01, "%s %s is not %s" % [text, got, expected])


func _make_wanted() -> void:
	EventBus.crime_committed.emit(&"robbery", Vector3(0, 300, 0))
	assert_eq(_police.get_level(), 2)


func _finish_missions(count: int) -> void:
	var ids := MissionBook.load_all().by_id.keys()
	for i in count:
		GameState.finished_missions[ids[i]] = true


func test_prices_come_from_the_data() -> void:
	var data: GarageData = load("res://garage/garage_data.tres")
	assert_eq(data.get_price(&"car"), 150.0)
	assert_eq(data.get_price(&"scooter"), 60.0)
	assert_gt(data.get_price(&"tractor"), data.get_price(&"car"))
	assert_lt(data.get_price(&"bike"), data.get_price(&"scooter"))
	assert_eq(data.get_price(&"hovercraft"), data.default_price)
	var car := _add(HATCHBACK, "Hatchback")
	var scooter := _add(SCOOTER, "Scooter")
	var lunsen := _garages.get_bay(&"garage_lunsen")
	assert_eq(_garages.get_price(car, lunsen), 150.0)
	assert_eq(_garages.get_price(scooter, lunsen), 60.0)
	assert_eq(_garages.get_price(car, _garages.roy_bay), 0.0, "Roy asks nothing")


func test_about_twelve_colours_with_names() -> void:
	var data: GarageData = load("res://garage/garage_data.tres")
	assert_eq(data.colors.size(), 12)
	assert_eq(data.color_ids.size(), data.colors.size())
	for i in data.colors.size():
		assert_eq(data.find_same(data.colors[i]), i, "Every colour is itself")
		for ending: String in ["", "_E"]:
			var key := "GARAGE_COLOR_%s%s" % [String(data.color_ids[i]).to_upper(), ending]
			assert_ne(tr(key), key, key)
	assert_eq(data.find_same(Color(0.5, 0.9, 0.1)), -1, "A colour of its own")
	assert_eq(_garages.get_color_name(Color(0.1, 0.3, 0.7)), tr("GARAGE_COLOR_BLUE"))
	assert_eq(_garages.get_color_name(Color(0.9, 0.8, 0.1), true), tr("GARAGE_COLOR_YELLOW_E"))


func test_texts_exist() -> void:
	for key: String in ["GARAGE_PROMPT", "GARAGE_PROMPT_FREE", "GARAGE_PRICE", "GARAGE_FREE", "GARAGE_CLOSE",
			"GARAGE_CURRENT", "GARAGE_REASON", "GARAGE_DONE", "GARAGE_SAME_COLOR", "GARAGE_TOO_EXPENSIVE",
			"GARAGE_WANTED_LOST", "GARAGE_WANTED_LOST_PLAIN", "GARAGE_WANTED_SEEN", "GARAGE_ROY_SIGN",
			"GARAGE_ROY_LOCKED", "GARAGE_ROY_OPEN", "GARAGE_ROY_UNLOCKED", "GARAGE_ROY_SHADE", "GARAGE_ROY_SELF",
			"GARAGE_KIND_CAR", "GARAGE_KIND_TRACTOR", "GARAGE_KIND_SCOOTER", "GARAGE_KIND_BIKE"]:
		assert_ne(tr(key), key, key)
		assert_false(tr(key).contains("\u2014") or tr(key).contains("\u2013"), "No long dashes")
	for i in _garages.data.roy_lines:
		assert_ne(tr("GARAGE_ROY_LINE_%d" % (i + 1)), "GARAGE_ROY_LINE_%d" % (i + 1))


func test_every_kind_of_vehicle_takes_paint() -> void:
	var car := _add(HATCHBACK, "Hatchback")
	var tractor := _add(TRACTOR, "Tractor", Vector3(-8, 0.5, 30))
	var scooter := _add(SCOOTER, "Scooter", Vector3(4, 0.5, 30))
	var taken := _add_street_car()
	await wait_physics_frames(1)
	_assert_color(VehiclePaint.get_color(car), Color(0.12, 0.36, 0.62))
	_assert_color(VehiclePaint.get_color(tractor), Color(0.66, 0.12, 0.09))
	_assert_color(VehiclePaint.get_color(taken), Color(0.12, 0.36, 0.62))
	for vehicle: RaycastVehicle in [car, tractor, scooter, taken]:
		assert_true(VehiclePaint.can_paint(vehicle), String(vehicle.name))
		VehiclePaint.set_color(vehicle, YELLOW)
		assert_eq(VehiclePaint.get_color(vehicle), YELLOW, String(vehicle.name))
		VehiclePaint.set_color(vehicle, Color.BLACK)
		assert_eq(VehiclePaint.get_color(vehicle), Color.BLACK, String(vehicle.name) + " twice")

	VehiclePaint.set_color(car, YELLOW)
	for part: String in ["Hull", "Roof", "Pillar"]:
		var visual: MeshInstance3D = car.get_node("Body/" + part)
		assert_eq((visual.get_active_material(0) as StandardMaterial3D).albedo_color, YELLOW, part)
	var glass := (car.get_node("Body/Cabin") as MeshInstance3D).get_active_material(0) as StandardMaterial3D
	assert_ne(glass.albedo_color, YELLOW, "Only the paint")
	var other: RaycastVehicle = HATCHBACK.instantiate()
	autofree(other)
	var hull := (other.get_node("Body/Hull") as MeshInstance3D).mesh.surface_get_material(0) as StandardMaterial3D
	assert_ne(hull.albedo_color, YELLOW, "The scene itself keeps its colour")

	VehiclePaint.set_color(tractor, YELLOW)
	var body: MeshInstance3D = tractor.get_node("Body")
	assert_eq((body.get_active_material(1) as ShaderMaterial).get_shader_parameter("paint"), YELLOW)
	assert_true(body.get_active_material(0) is StandardMaterial3D, "The chassis stays as it is")

	VehiclePaint.set_color(scooter, YELLOW)
	assert_eq((scooter as Scooter).paint, YELLOW)
	assert_not_null((scooter.get_node("%Body") as MeshInstance3D).mesh)

	VehiclePaint.set_color(taken, YELLOW)
	assert_eq((taken.get_node("Body") as MeshInstance3D).get_instance_shader_parameter(&"paint"), YELLOW)


func test_another_vehicle_joins_with_two_methods() -> void:
	var bike := OwnPaint.new()
	add_child_autofree(bike)
	assert_true(VehiclePaint.can_paint(bike))
	VehiclePaint.set_color(bike, YELLOW)
	assert_eq(bike.color, YELLOW)
	assert_eq(VehiclePaint.get_color(bike), YELLOW)
	var bare := Node3D.new()
	add_child_autofree(bare)
	assert_false(VehiclePaint.can_paint(bare), "Nothing to paint")


func test_colour_is_saved_and_loaded() -> void:
	var car := _add(HATCHBACK, "Hatchback")
	var scooter := _add(SCOOTER, "Scooter", Vector3(4, 0.5, 30))
	var taken := _add_street_car()
	var lunsen := _garages.get_bay(&"garage_lunsen")
	GameState.earn(1000.0, "test")
	assert_ne(_garages.respray(car, YELLOW, lunsen), "")
	assert_ne(_garages.respray(scooter, Color(0.42, 0.2, 0.55), lunsen), "")
	assert_ne(_garages.respray(taken, YELLOW, lunsen), "")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dictionary()))
	assert_false((saved["extra"]["paint"] as Dictionary).has("StreetCar1"), "A stolen car is not kept")

	for vehicle: RaycastVehicle in _vehicles.duplicate():
		vehicle.free()
	_vehicles.clear()
	GameState.reset()
	GameState.from_dictionary(saved)
	var new_car := _add(HATCHBACK, "Hatchback")
	var new_scooter := _add(SCOOTER, "Scooter", Vector3(4, 0.5, 30))
	var new_tractor := _add(TRACTOR, "Tractor", Vector3(-8, 0.5, 30))
	await wait_seconds(Garages.CHECK_SECONDS + 0.2)
	_assert_color(VehiclePaint.get_color(new_car), YELLOW)
	_assert_color(VehiclePaint.get_color(new_scooter), Color(0.42, 0.2, 0.55))
	_assert_color(VehiclePaint.get_color(new_tractor), Color(0.66, 0.12, 0.09),
			"Never sprayed")

	GameState.extra["paint"] = {"Hatchback": 12, "Scooter": "geel"}
	assert_eq(VehiclePaint.get_saved(new_car).a, 0.0, "A damaged save paints nothing")
	assert_false(VehiclePaint.restore(new_scooter))
	GameState.extra["paint"] = "broken"
	assert_false(VehiclePaint.restore(new_car))


func test_respray_costs_money() -> void:
	var car := _add(HATCHBACK, "Hatchback")
	var lunsen := _garages.get_bay(&"garage_lunsen")
	watch_signals(_garages)
	assert_eq(GameState.get_euros(), 50.0)
	assert_eq(_garages.respray(car, YELLOW, lunsen), "", "Too expensive")
	_assert_color(VehiclePaint.get_color(car), Color(0.12, 0.36, 0.62))
	assert_signal_not_emitted(_garages, "resprayed")
	GameState.earn(200.0, "test")
	assert_eq(_garages.respray(car, YELLOW, lunsen), tr("GARAGE_DONE") % tr("GARAGE_COLOR_YELLOW"))
	assert_almost_eq(GameState.get_euros(), 100.0, 0.001)
	assert_eq(VehiclePaint.get_color(car), YELLOW)
	assert_signal_emitted_with_parameters(_garages, "resprayed", [car, YELLOW, &"garage_lunsen"])


func test_unseen_respray_ends_the_wanted_level() -> void:
	var car := _add(HATCHBACK, "Hatchback")
	GameState.earn(500.0, "test")
	_make_wanted()
	assert_false(_police.is_watching(), "Robert is nowhere near")
	var line := _garages.respray(car, YELLOW, _garages.get_bay(&"garage_smink"))
	assert_eq(_police.get_level(), 0)
	assert_eq(line, tr("GARAGE_WANTED_LOST") % [tr("GARAGE_COLOR_BLUE_E"), tr("GARAGE_KIND_CAR"), tr("GARAGE_COLOR_YELLOW_E")])
	assert_almost_eq(GameState.get_euros(), 400.0, 0.001)


func test_respray_does_not_help_when_robert_watches() -> void:
	var car := _add(HATCHBACK, "Hatchback")
	GameState.earn(500.0, "test")
	_make_wanted()
	_police._since_seen = 1.0
	assert_true(_police.is_watching())
	var line := _garages.respray(car, YELLOW, _garages.get_bay(&"garage_smink"))
	assert_eq(_police.get_level(), 2, "Still wanted")
	assert_eq(line, tr("GARAGE_WANTED_SEEN"))
	assert_almost_eq(GameState.get_euros(), 400.0, 0.001, "It costs the money all the same")
	assert_eq(VehiclePaint.get_color(car), YELLOW)
	assert_eq(_police._known_vehicle, car, "He knows the new colour")
	_police._since_seen = Police.RESPRAY_MEMORY + 1.0
	assert_false(_police.is_watching())
	assert_true(_police.respray(car))
	assert_eq(_police.get_level(), 0)


func test_respray_without_stars_is_only_paint() -> void:
	var tractor := _add(TRACTOR, "Tractor")
	GameState.earn(500.0, "test")
	assert_false(_police.respray(tractor))
	var line := _garages.respray(tractor, YELLOW, _garages.get_bay(&"garage_lunsen"))
	assert_eq(line, tr("GARAGE_DONE") % tr("GARAGE_COLOR_YELLOW"))
	assert_almost_eq(GameState.get_euros(), 550.0 - _garages.data.get_price(&"tractor"), 0.001)


func test_roy_opens_after_half_of_the_missions() -> void:
	var total := MissionBook.load_all().by_id.size()
	var needed := ceili(total * 0.5)
	assert_gt(total, 20)
	assert_eq(_garages.get_missions_left(), needed)
	assert_false(_garages.is_open(_garages.roy_bay))
	assert_true(_garages.is_open(_garages.get_bay(&"garage_lunsen")), "A garage is always open")
	var car := _add(HATCHBACK, "Hatchback")
	await _park_in(car, _garages.roy_bay)
	assert_eq(_garages.find_bay(), _garages.roy_bay)
	assert_eq(_garages._prompt, tr("GARAGE_ROY_LOCKED") % needed)
	assert_false(_garages.is_menu_open())

	_finish_missions(needed - 1)
	assert_eq(_garages.get_missions_left(), 1)
	_finish_missions(needed)
	EventBus.mission_finished.emit(&"test")
	assert_eq(_garages.get_missions_left(), 0)
	assert_true(_garages.is_open(_garages.roy_bay))
	assert_has(_messages, tr("GARAGE_ROY_UNLOCKED"))
	await wait_physics_frames(2)
	assert_eq(_garages._prompt, tr("GARAGE_PROMPT_FREE"))
	EventBus.mission_finished.emit(&"test")
	assert_eq(_messages.count(tr("GARAGE_ROY_UNLOCKED")), 1, "Told once")


func test_spraying_at_roy_is_free_and_clumsy() -> void:
	_finish_missions(_garages.get_missions_left())
	var car := _add(HATCHBACK, "Hatchback")
	var line := _garages.respray(car, YELLOW, _garages.roy_bay)
	assert_eq(GameState.get_euros(), 50.0, "Free")
	assert_eq(VehiclePaint.get_color(car), YELLOW)
	assert_true(line.begins_with("Roy:"), "Roy has something to say: " + line)
	var second := _garages.respray(car, Color.BLACK, _garages.roy_bay)
	assert_ne(second, line, "Another line the next time")

	_garages.data.clumsy_chance = 1.0
	for color: Color in [YELLOW, Color.BLACK, Color(0.92, 0.92, 0.9)]:
		line = _garages.respray(car, color, _garages.roy_bay)
		var got := VehiclePaint.get_color(car)
		assert_eq(line, tr("GARAGE_ROY_SHADE"))
		assert_ne(got, color, "A slightly different shade")
		assert_lt(GarageData.get_distance(got, color), 0.3, "But not another colour")
	assert_eq(VehiclePaint.get_saved(car), Color(Color.html(VehiclePaint.get_color(car).to_html(false)), 1.0),
			"The shade that came out is the one that is kept")

	GameState.hero = &"roy"
	_garages.data.clumsy_chance = 0.0
	assert_eq(_garages.respray(car, YELLOW, _garages.roy_bay), tr("GARAGE_ROY_SELF"))


func test_bay_wants_a_vehicle_that_stands_still() -> void:
	var car := _add(HATCHBACK, "Hatchback")
	var lunsen := _garages.get_bay(&"garage_lunsen")
	assert_null(_garages.find_bay(), "On foot")
	await _park_in(car, lunsen)
	assert_true(lunsen.contains(car))
	assert_eq(_garages.find_bay(), lunsen)
	assert_eq(_garages._prompt, tr("GARAGE_PROMPT") % DutchFormat.euros(150.0))
	car.linear_velocity = Vector3(3, 0, 0)
	assert_null(_garages.find_bay(), "Still rolling")
	car.linear_velocity = Vector3.ZERO
	car.global_position = lunsen.global_transform * Vector3(4.0, 0.5, 0)
	assert_false(lunsen.contains(car))
	assert_null(_garages.find_bay(), "Beside the lines")
	await wait_physics_frames(2)
	assert_eq(_garages._prompt, "")


func test_bays_are_on_the_map() -> void:
	for id: StringName in [&"garage_lunsen", &"garage_smink", Garages.ROY_PLACE]:
		assert_not_null(_garages.get_bay(id), id)
		assert_true(WorldPoints.resolve(id).origin.is_finite(), id)
	var roy := _garages.roy_bay.global_position
	var parking := HomeManager.get_home_parking(&"roy").origin
	assert_lt(roy.distance_to(parking), 12.0, "Beside the home of Roy")
	assert_true(_garages.get_bay(&"garage_lunsen").title.contains("Van Lunsen"))
	assert_true(_garages.get_bay(&"garage_smink").title.contains("Piet Smink"))


func test_menu_previews_and_sprays() -> void:
	var car := _add(HATCHBACK, "Hatchback")
	var lunsen := _garages.get_bay(&"garage_lunsen")
	GameState.earn(500.0, "test")
	await _park_in(car, lunsen)
	var menu: ResprayMenu = _garages.get_node("%Menu")
	_garages.open_menu(lunsen)
	assert_true(_garages.is_menu_open())
	assert_true(get_tree().paused)
	var grid: GridContainer = menu.get_node("%Grid")
	assert_eq(grid.get_child_count(), 12)
	assert_eq((grid.get_child(5) as Button).text, tr("GARAGE_CURRENT"), "Blue is the colour now")
	(grid.get_child(2) as Button).grab_focus()
	_assert_color(VehiclePaint.get_color(car), YELLOW, "The preview")
	menu.close()
	assert_false(get_tree().paused)
	_assert_color(VehiclePaint.get_color(car), Color(0.12, 0.36, 0.62), "Not bought")
	assert_almost_eq(GameState.get_euros(), 550.0, 0.001)

	_garages.open_menu(lunsen)
	(grid.get_child(5) as Button).pressed.emit()
	assert_true(_garages.is_menu_open(), "The same colour is not sprayed")
	assert_almost_eq(GameState.get_euros(), 550.0, 0.001)
	(grid.get_child(0) as Button).grab_focus()
	(grid.get_child(0) as Button).pressed.emit()
	await wait_for_signal(_garages.resprayed, 5.0)
	await wait_until(func() -> bool: return not _garages.is_menu_open(), 5.0)
	assert_false(get_tree().paused)
	assert_almost_eq(GameState.get_euros(), 400.0, 0.001)
	_assert_color(VehiclePaint.get_color(car), _garages.data.colors[0])
	assert_has(_messages, tr("GARAGE_DONE") % tr("GARAGE_COLOR_RED"))


func test_menu_refuses_without_money() -> void:
	var car := _add(HATCHBACK, "Hatchback")
	var lunsen := _garages.get_bay(&"garage_lunsen")
	await _park_in(car, lunsen)
	var menu: ResprayMenu = _garages.get_node("%Menu")
	_garages.open_menu(lunsen)
	((menu.get_node("%Grid") as GridContainer).get_child(0) as Button).pressed.emit()
	assert_true(_garages.is_menu_open())
	assert_eq((menu.get_node("%Status") as Label).text, tr("GARAGE_TOO_EXPENSIVE") % DutchFormat.euros(150.0))
	menu.close()
	assert_eq(GameState.get_euros(), 50.0)
	_assert_color(VehiclePaint.get_color(car), Color(0.12, 0.36, 0.62))


func test_hiss_is_a_loop() -> void:
	var sound := ResprayMenu.create_hiss()
	assert_eq(sound.loop_mode, AudioStreamWAV.LOOP_FORWARD)
	assert_eq(sound.data.size(), ResprayMenu.HISS_RATE * 2)


func test_script_time_per_step_is_small() -> void:
	var car := _add(HATCHBACK, "Hatchback")
	await _park_in(car, _garages.get_bay(&"garage_lunsen"))
	var start := Time.get_ticks_usec()
	for i in 600:
		_garages._physics_process(1.0 / 60.0)
	var micros := (Time.get_ticks_usec() - start) / 600.0
	gut.p("Script time of the garages with a car in a bay: %.1f microseconds per physics step" % micros)
	assert_lt(micros, 200.0)
