extends GutTest
## The fuel stations at the Bunschoterstraat: where they stand, what they sell and at which price. Peut stays as it was.

const TICKS: int = 60
const NEW: Array[StringName] = [&"esso", &"tankpunt"]

var _stations: FuelStations
var _player: Player
var _car: RaycastVehicle
var _bought: Array[Dictionary] = []
var _messages: Array[String] = []
var _blips: Dictionary[StringName, Vector3] = {}


func before_each() -> void:
	GameState.reset()
	PriceList.reload()
	_bought.clear()
	_messages.clear()
	_blips.clear()
	# A flat floor around the start and below every station: the stations are far apart.
	var ground := StaticBody3D.new()
	for info in FuelStations.get_infos():
		_add_floor(ground, FuelStations.get_station_position(info))
	_add_floor(ground, Vector3(0, 0, 300))
	add_child_autofree(ground)
	_car = (load("res://vehicles/hatchback.tscn") as PackedScene).instantiate()
	_car.position = Vector3(0, 0.3, 300)
	add_child_autofree(_car)
	_player = (load("res://player/player.tscn") as PackedScene).instantiate()
	_player.position = Vector3(-10, 0.1, 300)
	add_child_autofree(_player)
	EventBus.game_event.connect(_on_game_event)
	EventBus.message_requested.connect(_on_message)
	EventBus.blip_changed.connect(_on_blip)
	_stations = FuelStations.new()
	_stations.player = _player
	_stations._vehicles = [_car]
	add_child_autofree(_stations)
	await wait_physics_frames(5)


func after_each() -> void:
	EventBus.game_event.disconnect(_on_game_event)
	EventBus.message_requested.disconnect(_on_message)
	EventBus.blip_changed.disconnect(_on_blip)
	Input.action_release("interact")
	Input.action_release("refuel")
	GameState.reset()


func _add_floor(ground: StaticBody3D, at: Vector3) -> void:
	var box := BoxShape3D.new()
	box.size = Vector3(200.0, 1.0, 200.0)
	var shape := CollisionShape3D.new()
	shape.shape = box
	shape.position = Vector3(at.x, -0.5, at.z)
	ground.add_child(shape)


## The ground of the generated map around a station, with its buildings.
func _add_chunk(at: Vector3) -> Node3D:
	var chunk := Vector2i(floori(at.x / WorldInfo.CHUNK_SIZE), floori(at.z / WorldInfo.CHUNK_SIZE))
	var scene: PackedScene = load("res://world/generated/chunk_%d_%d.scn" % [chunk.x, chunk.y])
	var node: Node3D = scene.instantiate()
	node.position = Vector3(chunk.x, 0.0, chunk.y) * WorldInfo.CHUNK_SIZE
	add_child_autofree(node)
	return node


func _on_game_event(event: StringName, data: Dictionary) -> void:
	if event == &"fuel_bought":
		_bought.append(data)


func _on_message(text: String) -> void:
	_messages.append(text)


func _on_blip(id: StringName, at: Vector3, _color: Color) -> void:
	_blips[id] = at


## Parks the car beside the pumps, on the side of the lane, and holds the key at the pump.
func _fill(station: FuelStation, seconds: float) -> void:
	_car.teleport(station.global_transform * Transform3D(Basis.IDENTITY, Vector3(2.9, 0.1, 0.0)))
	_player.teleport(station.global_transform * Vector3(1.1, 0.1, -1.6), 0.0)
	await wait_physics_frames(10)
	Input.action_press("interact")
	(station.get_node("%PumpNorth") as Interactable).interact(_player)
	await wait_physics_frames(roundi(seconds * TICKS))
	Input.action_release("interact")
	await wait_physics_frames(3)


func test_the_data_names_three_stations() -> void:
	var ids: Array[StringName] = []
	for info in FuelStations.get_infos():
		ids.append(StringName(str(info["id"])))
		assert_true(WorldPoints.has_point(str(info["point"])), str(info["point"]))
		assert_false(str(info["place"]).is_empty())
		assert_null(RegEx.create_from_string("[0-9]").search(str(info["name"]) + str(info["place"])), "No house numbers on screen")
	assert_eq(ids, [&"peut", &"esso", &"tankpunt"] as Array[StringName])
	assert_eq(FuelStations.get_info(&"esso")["name"], "Esso")
	assert_true(FuelStations.is_manned(FuelStations.get_info(&"esso")))
	assert_false(FuelStations.is_manned(FuelStations.get_info(&"tankpunt")))
	assert_eq(FuelStations.get_info(&"nothing"), {})


func test_peut_is_unchanged() -> void:
	var peut := FuelStations.get_info(&"peut")
	assert_true(peut["built_in"])
	assert_null(_stations.get_station(&"peut"), "Peut stands in the scene of the economy")
	assert_eq(FuelStations.get_price(peut, &"petrol"), 2.09)
	assert_eq(FuelStations.get_price(peut, &"diesel"), 1.79)
	assert_eq(FuelStations.get_price(peut, &"red_diesel"), 1.09)
	assert_true(FuelStations.sells(peut, &"red_diesel"))
	# A station without data is Peut as it always was.
	var station: FuelStation = (load("res://economy/fuel_station.tscn") as PackedScene).instantiate()
	add_child_autofree(station)
	assert_eq(station.get_station_id(), &"peut")
	assert_eq(station.get_fuel_price(&"petrol"), PriceList.get_fuel_price(&"petrol"))
	assert_true(station.sells(&"red_diesel"))
	var texts := ""
	for label: Label3D in station.find_children("*", "Label3D", true, false):
		texts += label.text + "\n"
	assert_string_contains(texts, "Peut")
	assert_string_contains(texts, "Kiosk")
	assert_string_contains(texts, "2,09")
	assert_eq(PriceList.get_shop_goods(&"peut").slice(0, 5), [&"coffee", &"sausage_roll", &"cookies", &"flowers", &"jerrycan"] as Array[StringName])


func test_both_stations_stand_beside_a_road_with_their_own_sign() -> void:
	var streets: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://world/generated/streets.json"))
	for id in NEW:
		var station := _stations.get_station(id)
		assert_not_null(station, id)
		var info := FuelStations.get_info(id)
		assert_almost_eq(station.global_position, FuelStations.get_station_position(info), Vector3.ONE * 0.01)
		assert_almost_eq(station.global_position.y, 0.0, 0.001)
		assert_true(_blips.has(id), "Blip of %s" % id)
		var at := Vector2(station.global_position.x, station.global_position.z)
		var street := INF
		for data: Dictionary in streets["streets"]:
			var points: Array = data["points"]
			for i in points.size() - 1:
				if str(data["name"]) == "Bunschoterstraat":
					var a := Vector2(points[i][0], points[i][1])
					var b := Vector2(points[i + 1][0], points[i + 1][1])
					street = minf(street, Geometry2D.get_closest_point_to_segment(at, a, b).distance_to(at))
		gut.p("%s: %.1f m from the Bunschoterstraat" % [id, street])
		assert_lt(street, 30.0, id)
		var texts := ""
		for label: Label3D in station.find_children("*", "Label3D", true, false):
			texts += label.text + "\n"
		assert_string_contains(texts, str(info["name"]))
		assert_false(texts.contains("Peut"), id)
		assert_false(texts.contains("Kiosk"), "%s has no kiosk at the pumps" % id)
		assert_string_contains(texts, DutchFormat.number(FuelStations.get_price(info, &"petrol"), 2))
		assert_string_contains(texts, DutchFormat.number(FuelStations.get_price(info, &"diesel"), 2))
	assert_gt(_stations.get_station(&"esso").global_position.distance_to(_stations.get_station(&"tankpunt").global_position), 1000.0)


## On the generated map: nothing of the map stands where the pumps, the canopy and the waiting car are.
func test_the_ground_of_the_map_is_free_at_both_stations() -> void:
	for id in NEW:
		var station := _stations.get_station(id)
		_add_chunk(station.global_position)
		# Our own model is not what we look for.
		(station.get_node("Model") as Node3D).process_mode = Node.PROCESS_MODE_DISABLED
		station.get_node("Model").queue_free()
	await wait_physics_frames(5)
	var space := get_tree().root.get_world_3d().direct_space_state
	# The building of the shop is there on the map, so the rays do see what stands in the way.
	var shop := WorldPoints.resolve("door_esso").origin + Vector3(8.0, 0.0, 0.0)
	var roof := space.intersect_ray(PhysicsRayQueryParameters3D.create(shop + Vector3.UP * 40.0, shop + Vector3.DOWN * 5.0,
			PhysicsLayers.WORLD))
	assert_gt(float((roof["position"] as Vector3).y) if not roof.is_empty() else 0.0, 2.0, "The shop of the Esso is a building")
	for id in NEW:
		var station := _stations.get_station(id)
		var canopy: Array = station.info["canopy"]
		var spots: Array[Vector3] = [Vector3.ZERO, Vector3(0, 0, -4.3), Vector3(0, 0, 4.3), Vector3(2.9, 0, 0), Vector3(3.7, 0, -8.0),
				Vector3(3.7, 0, 8.0), Vector3(float((station.info["sign"] as Array)[0]), 0, float((station.info["sign"] as Array)[1]))]
		for x: float in [-0.5, 0.5]:
			for z: float in [-0.5, 0.5]:
				spots.append(Vector3(float(canopy[0]) + x * float(canopy[2]), 0, float(canopy[1]) + z * float(canopy[3])))
		for corners: Array in station.info["paving"]:
			for corner: Array in corners:
				spots.append(Vector3(float(corner[0]), 0, float(corner[1])))
		for spot in spots:
			var at := station.global_transform * spot
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 40.0, at + Vector3.DOWN * 5.0,
					PhysicsLayers.WORLD | PhysicsLayers.PROPS))
			# The floor of this test lies at 0, the map on top of it: a building or a tree would be hit far higher.
			var height := float((hit["position"] as Vector3).y) if not hit.is_empty() else 0.0
			assert_lt(height, 0.3, "%s at %s is free, hit %s" % [id, spot, hit.get("collider")])


func test_prices_differ_a_little_per_station() -> void:
	var esso := FuelStations.get_info(&"esso")
	var tankpunt := FuelStations.get_info(&"tankpunt")
	for fuel: StringName in [&"petrol", &"diesel"]:
		var usual := PriceList.get_fuel_price(fuel)
		assert_gt(FuelStations.get_price(esso, fuel), usual, "Esso asks a little more for %s" % fuel)
		assert_lt(FuelStations.get_price(tankpunt, fuel), usual, "Without staff %s is a little cheaper" % fuel)
		assert_almost_eq(FuelStations.get_price(esso, fuel), usual, 0.15)
		assert_almost_eq(FuelStations.get_price(tankpunt, fuel), usual, 0.15)
	for info: Dictionary in [esso, tankpunt]:
		assert_false(FuelStations.sells(info, &"red_diesel"), "Red diesel is old stock of Peut")
		assert_true(FuelStations.sells(info, &"petrol"))
		assert_true(FuelStations.sells(info, &"diesel"))


func test_the_unmanned_station_sells_no_goods() -> void:
	var tankpunt := FuelStations.get_info(&"tankpunt")
	assert_eq(FuelStations.get_shop(tankpunt), &"")
	assert_eq(PriceList.get_shop_goods(&"tankpunt").size(), 0)
	var station := _stations.get_station(&"tankpunt")
	assert_eq(station.find_children("*", "Shop", true, false).size(), 0)
	var texts := ""
	for label: Label3D in station.find_children("*", "Label3D", true, false):
		texts += label.text + "\n"
	assert_string_contains(texts, tr("STATION_PAY_HERE"))
	assert_string_contains(texts, tr("STATION_UNMANNED"))
	# The manned one has a shop with goods.
	assert_eq(FuelStations.get_shop(FuelStations.get_info(&"esso")), &"esso")
	assert_gt(PriceList.get_shop_goods(&"esso").size(), 5)


func test_fuel_is_bought_at_each_station_at_its_own_price() -> void:
	for id in NEW:
		_bought.clear()
		_car.fuel_liters = 14.0
		var euros := GameState.get_euros()
		var station := _stations.get_station(id)
		await _fill(station, 1.5)
		assert_eq(_bought.size(), 1, id)
		if _bought.is_empty():
			continue
		var sale := _bought[0]
		var price := FuelStations.get_price(station.info, &"petrol")
		assert_eq(sale["fuel"], &"petrol")
		assert_almost_eq(float(sale["liters"]), 6.0, 0.4, id)
		assert_almost_eq(float(sale["euros"]), snappedf(float(sale["liters"]) * price, 0.01), 0.0001, id)
		assert_almost_eq(GameState.get_euros(), euros - float(sale["euros"]), 0.0001, id)
		assert_almost_eq(_car.fuel_liters, 14.0 + float(sale["liters"]), 0.001, id)


func test_filling_from_the_seat_with_the_refuel_key() -> void:
	var station := _stations.get_station(&"tankpunt")
	_car.teleport(station.global_transform * Transform3D(Basis.IDENTITY, Vector3(2.9, 0.1, 0.0)))
	_player.teleport(station.global_transform * Vector3(6.0, 0.1, 0.0), 0.0)
	await wait_physics_frames(TICKS)
	_player.enter_vehicle(_car)
	Input.action_press("refuel")
	await wait_physics_frames(TICKS)
	assert_true(station.is_filling())
	assert_false(_stations.get_station(&"esso").is_filling())
	Input.action_release("refuel")
	await wait_physics_frames(3)
	assert_eq(_bought.size(), 1)
	assert_almost_eq(float(_bought[0]["euros"]), snappedf(float(_bought[0]["liters"]) * 1.99, 0.01), 0.0001)
	_player.exit_vehicle()


func test_no_red_diesel_away_from_peut() -> void:
	GameState.set_flag(&"red_diesel")
	var tractor := VehicleData.new()
	tractor.type_id = &"tractor"
	tractor.fuel_type = &"diesel"
	assert_false(_stations.get_station(&"esso")._may_sell_red())
	assert_false(_stations.get_station(&"tankpunt")._may_sell_red())
	var peut: FuelStation = (load("res://economy/fuel_station.tscn") as PackedScene).instantiate()
	add_child_autofree(peut)
	assert_true(peut._may_sell_red())
	# A jerrycan is filled with plain diesel at the price of the station.
	GameState.add_item(&"jerrycan")
	GameState.earn(100.0)
	var station := _stations.get_station(&"esso")
	_player.teleport(station.global_transform * Vector3(1.1, 0.1, -1.6), 0.0)
	await wait_physics_frames(10)
	(station.get_node("%PumpNorth") as Interactable).interact(_player)
	assert_eq(GameState.count_item(&"diesel_can"), 1.0)
	assert_eq(_bought.size(), 1)
	assert_eq(_bought[0]["fuel"], &"diesel")
	assert_almost_eq(float(_bought[0]["euros"]), 18.5, 0.0001)


func test_the_nearest_station_is_named() -> void:
	assert_eq(FuelStations.find_nearest(Vector3(-128.0, 0.0, 330.0))["id"], "peut")
	assert_eq(FuelStations.find_nearest(Vector3(-700.0, 0.0, -1700.0))["id"], "esso")
	assert_eq(FuelStations.find_nearest(Vector3(-480.0, 0.0, 900.0))["id"], "tankpunt")
	assert_eq(FuelStations.get_nearest_place(Vector3(-700.0, 0.0, -1700.0)), "Esso aan de Bunschoterstraat")
	# The economy warns with the name of the nearest station, and with the old text near Peut.
	var economy: Economy = (load("res://economy/economy.tscn") as PackedScene).instantiate()
	economy.player = _player
	economy.vehicles = [_car]
	add_child_autofree(economy)
	assert_eq(economy._get_fuel_text("FUEL_LOW", Vector3(-128.0, 0.0, 330.0)), tr("FUEL_LOW"))
	assert_eq(economy._get_fuel_text("FUEL_LOW", Vector3(-480.0, 0.0, 900.0)), "Je tank is bijna leeg. Tank bij Tankpunt aan de Bunschoterstraat.")
	assert_eq(economy._get_fuel_text("FUEL_EMPTY", Vector3(-700.0, 0.0, -1700.0)),
			"De tank is leeg. Stapvoets kom je nog wel bij Esso aan de Bunschoterstraat.")


func test_a_station_far_away_rests() -> void:
	await wait_physics_frames(TICKS)
	assert_false(_stations.get_station(&"esso").is_physics_processing())
	_player.teleport(_stations.get_station(&"esso").global_position + Vector3(3.0, 0.1, 0.0), 0.0)
	await wait_physics_frames(TICKS)
	assert_true(_stations.get_station(&"esso").is_physics_processing())
	assert_false(_stations.get_station(&"tankpunt").is_physics_processing())
