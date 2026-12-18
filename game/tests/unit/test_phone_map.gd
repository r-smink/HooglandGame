extends GutTest
## The map app of the phone: the waypoint, the places and the pixels of the map.

const APP: GDScript = preload("res://phone/apps/map_app.gd")
const SPOT := Vector3(-128.7, 0.0, 327.6)

var _app: PhoneApp
var _view: MapView


func before_each() -> void:
	GameState.reset()
	BlipStore.clear()
	_app = APP.new()
	_app.setup(null)
	_app.size = Phone.SCREEN_SIZE
	add_child_autofree(_app)
	_view = _app.call(&"get_view")
	await wait_process_frames(1)


func after_each() -> void:
	BlipStore.clear()
	GameState.reset()


func _find(places: Array[Dictionary], id: StringName) -> Dictionary:
	for place in places:
		if place["id"] == id:
			return place
	return {}


func test_is_the_map_app() -> void:
	assert_eq(_app.get_id(), &"map")
	assert_eq(_app.get_title(), "Kaart")
	assert_eq(_view.size, Phone.SCREEN_SIZE, "The map fills the screen")


func test_sets_and_clears_the_waypoint() -> void:
	assert_false(PhoneState.has_waypoint())
	_app.call(&"set_waypoint", SPOT)
	assert_true(PhoneState.has_waypoint())
	assert_lt(PhoneState.get_waypoint().distance_to(SPOT), 0.1)
	_app.call(&"clear_waypoint")
	assert_false(PhoneState.has_waypoint())


func test_switches_the_navigation() -> void:
	assert_true(_app.call(&"is_navigating"), "On at the start")
	_app.call(&"set_navigating", false)
	assert_false(Navigation.is_on())
	_app.call(&"set_waypoint", SPOT)
	assert_true(Navigation.is_on(), "A new waypoint switches it on again")


func test_pixels_and_world_both_ways() -> void:
	_view.center_on(Vector3(100.0, 0.0, -50.0))
	_view.zoom = 0.5
	assert_almost_eq(_app.call(&"world_to_map", Vector3(100.0, 0.0, -50.0)), Phone.SCREEN_SIZE * 0.5, Vector2.ONE * 0.01,
			"The middle of the view")
	# North is up and east is right, 0.5 pixel per meter.
	assert_almost_eq(_app.call(&"world_to_map", Vector3(200.0, 0.0, -150.0)), Phone.SCREEN_SIZE * 0.5 + Vector2(50, -50),
			Vector2.ONE * 0.01)
	for pixel: Vector2 in [Vector2.ZERO, Vector2(12, 500), Phone.SCREEN_SIZE]:
		var at: Vector3 = _app.call(&"map_to_world", pixel)
		assert_eq(at.y, 0.0)
		assert_almost_eq(_app.call(&"world_to_map", at), pixel, Vector2.ONE * 0.01)
	var back: Vector3 = _app.call(&"map_to_world", _app.call(&"world_to_map", SPOT))
	assert_lt(back.distance_to(SPOT), 0.01)


func test_zoom_keeps_the_spot_under_the_pointer() -> void:
	_view.center_on(Vector3.ZERO)
	_view.zoom = 0.5
	var pixel := Vector2(60, 420)
	var before := _view.map_to_world(pixel)
	_view.zoom_by(MapView.ZOOM_STEP, pixel)
	assert_almost_eq(_view.zoom, 0.5 * MapView.ZOOM_STEP, 0.001)
	assert_lt(_view.map_to_world(pixel).distance_to(before), 0.01)
	for i in 40:
		_view.zoom_by(1.0 / MapView.ZOOM_STEP)
	assert_almost_eq(_view.zoom, _view.get_min_zoom(), 0.0001, "Not farther out than the whole map")
	assert_lte(_view.bounds.size.x * _view.zoom, Phone.SCREEN_SIZE.x + 0.01)
	for i in 40:
		_view.zoom_by(MapView.ZOOM_STEP)
	assert_almost_eq(_view.zoom, MapView.MAX_ZOOM, 0.0001)


func test_moving_stays_on_the_map() -> void:
	_view.center_on(Vector3.ZERO)
	_view.pan(Vector2(100, 0))
	assert_almost_eq(_view.center.x, 100.0 / _view.zoom, 0.01)
	_view.pan(Vector2(1e7, 1e7))
	assert_almost_eq(_view.center, _view.bounds.end, Vector2.ONE * 0.01)


func test_lists_the_places() -> void:
	var places: Array[Dictionary] = _app.call(&"get_places")
	assert_eq(places[0]["id"], &"home", "The home of the hero is first")
	assert_eq(places[0]["name"], "Thuis")
	var home := HomeManager.get_home_start(GameState.hero).origin
	assert_lt((places[0]["at"] as Vector3).distance_to(Vector3(home.x, 0.0, home.z)), 0.1)
	assert_eq(_find(places, &"peut")["kind"], &"fuel")
	assert_eq(_find(places, &"peut")["name"], "Peut")
	assert_eq(_find(places, &"farm")["kind"], &"farm")
	assert_eq(_find(places, &"gym_altis")["kind"], &"gym")
	assert_eq(_find(places, &"gym_altis")["name"], "Altis")
	assert_eq(_find(places, &"kolk")["kind"], &"bar")
	assert_eq(_find(places, &"ah")["kind"], &"shop")
	assert_true(_find(places, &"rodel").is_empty(), "No homes of other people")
	var ids: Dictionary[StringName, bool] = {}
	for place in places:
		assert_true((place["at"] as Vector3).is_finite(), str(place["id"]))
		assert_false(str(place["name"]).is_empty(), str(place["id"]))
		assert_false(str(place["name"]).begins_with("PHONE_MAP"), "Translated: " + str(place["name"]))
		assert_true(MapPlaces.get_kinds().has(place["kind"]), "A kind of the legend: " + str(place["kind"]))
		assert_false(ids.has(place["id"]), "Twice: " + str(place["id"]))
		ids[place["id"]] = true
	assert_true(_find(places, &"goal").is_empty(), "No mission, no goal")


func test_mission_goal_is_a_place() -> void:
	EventBus.blip_changed.emit(&"goal", Vector3(40, 0, 60), Color.ORANGE)
	var places: Array[Dictionary] = _app.call(&"get_places")
	assert_eq(places[1]["id"], &"goal", "Right after home")
	assert_eq(places[1]["name"], "Missiedoel")
	assert_true(_app.call(&"pick_place", &"goal"))
	assert_lt(PhoneState.get_waypoint().distance_to(Vector3(40, 0, 60)), 0.1)
	EventBus.blip_changed.emit(&"goal", Vector3.INF, Color.ORANGE)
	assert_false(_app.call(&"pick_place", &"goal"), "The goal is gone")


func test_picks_a_place_from_the_list() -> void:
	assert_true(_app.call(&"pick_place", &"peut"))
	var pump := WorldPoints.resolve("peut_pump").origin
	assert_lt(PhoneState.get_waypoint().distance_to(Vector3(pump.x, 0.0, pump.z)), 0.1)
	assert_almost_eq(_view.center, Vector2(pump.x, pump.z), Vector2.ONE * 0.01, "The map shows it")
	assert_false(_app.call(&"pick_place", &"nowhere"))


func test_click_on_the_map() -> void:
	_view.center_on(Vector3(600, 0, 600))
	_view.zoom = 1.0
	_view.places = MapPlaces.get_places(GameState.hero)
	_view.spot_picked.emit(Vector3(640, 0, 580))
	assert_lt(PhoneState.get_waypoint().distance_to(Vector3(640, 0, 580)), 0.1, "A waypoint on the spot")
	_view.spot_picked.emit(Vector3(644, 0, 583))
	assert_false(PhoneState.has_waypoint(), "A click on the waypoint removes it")
	var pump := WorldPoints.resolve("peut_pump").origin
	_view.center_on(pump)
	_view.spot_picked.emit(pump + Vector3(6, 0, -5))
	assert_lt(PhoneState.get_waypoint().distance_to(Vector3(pump.x, 0.0, pump.z)), 0.1, "A click on a place snaps to it")


func test_opens_without_the_game() -> void:
	_app.opened()
	await wait_process_frames(2)
	assert_false(_app.go_back(), "Nothing of its own to go back from")
	assert_eq(_view.places.size(), MapPlaces.get_places(GameState.hero).size())


func test_minimap_cuts_the_route_at_its_edge() -> void:
	var inside := Minimap.clip_to_circle(Vector2(-10, 0), Vector2(10, 0), 50.0)
	assert_eq(inside, PackedVector2Array([Vector2(-10, 0), Vector2(10, 0)]))
	var crossing := Minimap.clip_to_circle(Vector2(0, 0), Vector2(100, 0), 50.0)
	assert_almost_eq(crossing[1], Vector2(50, 0), Vector2.ONE * 0.01)
	var through := Minimap.clip_to_circle(Vector2(-100, 30), Vector2(100, 30), 50.0)
	assert_almost_eq(through[0], Vector2(-40, 30), Vector2.ONE * 0.01)
	assert_almost_eq(through[1], Vector2(40, 30), Vector2.ONE * 0.01)
	assert_true(Minimap.clip_to_circle(Vector2(-100, 60), Vector2(100, 60), 50.0).is_empty(), "Outside")
