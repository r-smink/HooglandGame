extends GutTest
## Where Willem stands while he trains with the hero and waits in the bike shop, and the blips that go with it.

const PLAYER: PackedScene = preload("res://player/player.tscn")
const MANAGER: PackedScene = preload("res://people/people_manager.tscn")
const HOMES: PackedScene = preload("res://homes/home_manager.tscn")
const WILLEM: StringName = &"jurn"
const ALTIS: StringName = &"gym_altis"
const HAMSEWEG: StringName = &"gym_hamseweg"
const HOME_POINT: StringName = &"home_tolsma_living"
const SHOP_DOOR: StringName = &"door_blom"
## Far from everything. The two gyms of the test are 40 m apart, the rooms are high above their doors.
const HOME := Vector3(4000, 300, 4000)
const SHOP := Vector3(4000, 300, 6000)
const SHOP_ENTRANCE := Vector3(4000, 0, 6000)
const DOORS: Dictionary[StringName, Vector3] = {ALTIS: Vector3(8000, 0, 8000), HAMSEWEG: Vector3(8040, 0, 8000)}
const UP := Vector3(0, 300, 0)
## The gym floors in meters from the entrance door: x0, z0, x1, z1 and the height of the floor.
const FLOORS: Dictionary[StringName, Array] = {ALTIS: [-10.0, -16.0, 10.0, 0.0, 0.0], HAMSEWEG: [-6.0, -18.0, 5.0, -6.4, 3.0]}
const WALL_MARGIN: float = 0.8
const MACHINE_MARGIN: float = 1.3
const SPOT_MARGIN: float = 1.0

var _player: Player
var _people: PeopleManager
var _buddy: Buddy
var _places: WillemPlaces
var _blips: Dictionary[StringName, Vector3] = {}
## What the points were before the test, to put back.
var _points: Dictionary[StringName, Transform3D] = {}


func before_each() -> void:
	GameState.reset()
	DayNight.set_hour(7.0)
	_blips.clear()
	EventBus.blip_changed.connect(_on_blip)
	_register(HOME_POINT, HOME)
	_register(WillemPlaces.get_shop_point(), SHOP)
	_register(SHOP_DOOR, SHOP_ENTRANCE)
	for gym in DOORS:
		_register(WillemPlaces.get_gym_point(gym), DOORS[gym] + UP)
	_player = PLAYER.instantiate()
	_player.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(_player)
	_player.global_position = DOORS[ALTIS] + Vector3(-500, 0, 0)
	_people = MANAGER.instantiate()
	_people.player = _player
	add_child_autofree(_people)
	_buddy = Buddy.new()
	_buddy.player = _player
	_buddy.people = _people
	autofree(_buddy)


func after_each() -> void:
	EventBus.blip_changed.disconnect(_on_blip)
	for point in _points:
		WorldPoints.register(point, _points[point])
	_points.clear()
	GameState.reset()


func _register(point: StringName, at: Vector3) -> void:
	if not _points.has(point):
		_points[point] = WorldPoints.resolve(point)
	WorldPoints.register(point, Transform3D(Basis.IDENTITY, at))


## The part as the game makes it, with the doors of the gyms at the places of the test.
func _start() -> void:
	_places = WillemPlaces.new()
	_places.setup(_buddy)
	for gym in DOORS:
		_places._doors[gym] = [DOORS[gym].x, DOORS[gym].z]
	add_child_autofree(_places)


func _invite() -> void:
	assert_true(WillemBuddy.invite(), "Willem asks along")


func _next_day() -> void:
	DayNight.skip_to(7.0)


func _get_position() -> Vector3:
	return _people.get_person_position(WILLEM)


func _on_blip(id: StringName, at: Vector3, _color: Color) -> void:
	if at.is_finite():
		_blips[id] = at
	else:
		_blips.erase(id)


# --- Place -----------------------------------------------------------------------------------

func test_the_place_follows_the_state() -> void:
	_start()
	assert_null(_people.get_place(WILLEM), "at home without an invite")
	assert_eq(_get_position(), HOME)
	assert_eq(_places.get_gym(), &"")

	_invite()
	assert_eq(_people.get_place(WILLEM), WillemPlaces.get_gym_point(ALTIS), "in the gym at once")
	assert_eq(_get_position(), DOORS[ALTIS] + UP)
	assert_eq(_places.get_gym(), ALTIS)
	WillemBuddy.note_training()
	assert_eq(_get_position(), DOORS[ALTIS] + UP, "stays for the rest of the day")
	DayNight.set_hour(23.5)
	assert_eq(_get_position(), DOORS[ALTIS] + UP)

	_next_day()
	assert_null(_people.get_place(WILLEM), "home again the next day")
	assert_eq(_get_position(), HOME)
	assert_eq(_places.get_gym(), &"")

	GameState.set_flag(WillemBuddy.FLAG_MATE)
	_places.refresh()
	assert_eq(_people.get_place(WILLEM), WillemPlaces.get_shop_point(), "waits in the bike shop")
	assert_eq(_get_position(), SHOP)
	_invite()
	assert_eq(_get_position(), DOORS[ALTIS] + UP, "the gym goes before the shop")
	_next_day()
	assert_eq(_get_position(), SHOP)
	WillemBuddy.finish_bike()
	assert_null(_people.get_place(WILLEM), "home when the bike is electric")
	assert_eq(_get_position(), HOME)


func test_a_loaded_game_puts_him_in_place_at_once() -> void:
	_invite()
	_start()
	assert_eq(_get_position(), DOORS[ALTIS] + UP)
	_places.free()
	assert_null(_people.get_place(WILLEM), "gone with the part")
	GameState.reset()
	GameState.set_flag(WillemBuddy.FLAG_MATE)
	_start()
	assert_eq(_get_position(), SHOP)


func test_the_state_is_followed_without_events() -> void:
	_start()
	GameState.extra[WillemBuddy.KEY] = {"invite_day": DayNight.get_day()}
	await wait_physics_frames(roundi(WillemPlaces.UPDATE_INTERVAL * 60.0) + 5)
	assert_eq(_get_position(), DOORS[ALTIS] + UP)


func test_he_stays_home_while_the_shop_is_not_there() -> void:
	_register(WillemPlaces.get_shop_point(), Vector3.INF)
	_register(SHOP_DOOR, Vector3.INF)
	GameState.set_flag(WillemBuddy.FLAG_MATE)
	_start()
	assert_true(WillemBuddy.wants_bike())
	assert_null(_people.get_place(WILLEM))
	assert_eq(_get_position(), HOME)
	await wait_process_frames(2)
	assert_false(_blips.has(WillemPlaces.BLIP_SHOP))


func test_he_stays_home_while_no_gym_has_a_spot() -> void:
	for gym in DOORS:
		_register(WillemPlaces.get_gym_point(gym), Vector3.INF)
	_start()
	_invite()
	assert_null(_people.get_place(WILLEM))
	assert_eq(_get_position(), HOME)
	_register(WillemPlaces.get_gym_point(HAMSEWEG), DOORS[HAMSEWEG] + UP)
	_places.refresh()
	assert_eq(_places.get_gym(), HAMSEWEG, "the only one with a spot")


func test_he_is_in_the_gym_nearest_to_the_player() -> void:
	_start()
	_player.global_position = DOORS[HAMSEWEG] + Vector3(500, 0, 0)
	_invite()
	assert_eq(_places.get_gym(), HAMSEWEG)
	assert_eq(_get_position(), DOORS[HAMSEWEG] + UP)
	_player.global_position = DOORS[ALTIS] + Vector3(5, 0, 0)
	_places.refresh()
	assert_eq(_places.get_gym(), ALTIS, "changes while nobody sees it")
	assert_eq(_get_position(), DOORS[ALTIS] + UP)


func test_he_does_not_change_gym_in_view_of_the_player() -> void:
	_start()
	_player.global_position = DOORS[ALTIS] + UP + Vector3(5, 0, 0)
	_invite()
	_people.update_present()
	var willem := _people.get_present(WILLEM)
	assert_not_null(willem, "stands in the gym")
	# Nearer to the door of the other gym, and still near him.
	_player.global_position = DOORS[ALTIS] + UP + Vector3(35, 0, 0)
	_places.refresh()
	_people.update_present()
	assert_eq(_places.get_gym(), ALTIS)
	assert_eq(_people.get_present(WILLEM), willem)
	_player.global_position = DOORS[ALTIS] + Vector3(35, 0, 0)
	_people.update_present()
	assert_null(_people.get_present(WILLEM), "out of view")
	_places.refresh()
	assert_eq(_places.get_gym(), HAMSEWEG)


func test_he_does_not_change_gym_while_the_player_is_in_a_gym() -> void:
	var homes := HomeManager.new()
	autofree(homes)
	_buddy.homes = homes
	_start()
	_invite()
	assert_eq(_places.get_gym(), ALTIS)
	homes._inside = HAMSEWEG
	_player.global_position = DOORS[HAMSEWEG] + Vector3(0, 0, 200)
	_places.refresh()
	assert_eq(_places.get_gym(), ALTIS, "never while the player is inside a gym")
	homes._inside = &"tolsma"
	_places.refresh()
	assert_eq(_places.get_gym(), HAMSEWEG, "another building is not a gym")


func test_he_does_not_leave_in_view_of_the_player() -> void:
	_start()
	_player.global_position = HOME + Vector3(3, 0, 0)
	_people.update_present()
	var willem := _people.get_present(WILLEM)
	_invite()
	assert_null(_people.get_place(WILLEM), "stays while the player stands in front of him")
	assert_eq(_people.get_present(WILLEM), willem)
	# The player goes out of the front door.
	_player.global_position = HOME - UP
	_people.update_present()
	_places.refresh()
	assert_eq(_get_position(), DOORS[ALTIS] + UP)

	_player.global_position = DOORS[ALTIS] + UP + Vector3(3, 0, 0)
	_people.update_present()
	assert_not_null(_people.get_present(WILLEM))
	_next_day()
	assert_eq(_get_position(), DOORS[ALTIS] + UP, "does not vanish at midnight")
	_player.global_position = DOORS[ALTIS]
	_people.update_present()
	_places.refresh()
	assert_eq(_get_position(), HOME)


func test_a_mission_gets_him_at_his_usual_place() -> void:
	_start()
	_invite()
	assert_eq(_get_position(), DOORS[ALTIS] + UP)
	EventBus.mission_started.emit(&"test_mission")
	assert_null(_people.get_place(WILLEM))
	assert_eq(_get_position(), HOME)
	_places.refresh()
	assert_eq(_get_position(), HOME, "for as long as it runs")
	EventBus.mission_failed.emit(&"test_mission", "MISSION_PASSED_OUT")
	assert_eq(_get_position(), DOORS[ALTIS] + UP, "back in the gym")
	EventBus.mission_started.emit(&"test_mission")
	assert_eq(_get_position(), HOME)
	EventBus.mission_finished.emit(&"test_mission")
	assert_eq(_get_position(), DOORS[ALTIS] + UP)


func test_nothing_happens_when_the_hero_is_willem() -> void:
	GameState.hero = WILLEM
	GameState.extra[WillemBuddy.KEY] = {"invite_day": DayNight.get_day()}
	GameState.set_flag(WillemBuddy.FLAG_MATE)
	_start()
	var home := _get_position()
	assert_false(WillemBuddy.invite())
	EventBus.game_event.emit(WillemBuddy.EVENT_INVITED, {})
	EventBus.game_event.emit(WillemBuddy.EVENT_MATE, {})
	_next_day()
	await wait_process_frames(2)
	assert_null(_people.get_place(WILLEM))
	assert_eq(_get_position(), home, "Boone stays beside the front door")
	assert_true(_blips.is_empty())


# --- Map -------------------------------------------------------------------------------------

func test_the_gyms_are_on_the_map_until_the_training() -> void:
	_start()
	await wait_process_frames(2)
	assert_true(_blips.is_empty())
	_invite()
	assert_eq(_blips.size(), 2)
	for gym in DOORS:
		assert_eq(_blips[StringName(WillemPlaces.BLIP_GYM % gym)], DOORS[gym])
	assert_true(WillemBuddy.note_training())
	assert_true(_blips.is_empty(), "done for today")
	_next_day()
	assert_true(_blips.is_empty())
	_invite()
	assert_eq(_blips.size(), 2)
	_next_day()
	assert_true(_blips.is_empty(), "the invite is over")


func test_the_bike_shop_is_on_the_map_while_willem_waits() -> void:
	_start()
	GameState.set_flag(WillemBuddy.FLAG_MATE)
	EventBus.game_event.emit(WillemBuddy.EVENT_MATE, {})
	assert_eq(_blips.size(), 1)
	assert_eq(_blips.get(WillemPlaces.BLIP_SHOP), SHOP_ENTRANCE)
	_invite()
	assert_eq(_blips.size(), 3, "the gyms too")
	WillemBuddy.finish_bike()
	assert_false(_blips.has(WillemPlaces.BLIP_SHOP))


func test_the_blips_go_with_the_part() -> void:
	GameState.set_flag(WillemBuddy.FLAG_MATE)
	_start()
	_invite()
	await wait_process_frames(2)
	assert_eq(_blips.size(), 3)
	_places.free()
	assert_true(_blips.is_empty())


# --- The spots in the gyms -------------------------------------------------------------------

func test_every_gym_has_a_free_spot_for_him() -> void:
	var homes := HomeManager.load_homes()
	for gym in FLOORS:
		var spots: Dictionary = homes[gym]["spots"]
		assert_true(spots.has(WillemBuddy.GYM_SPOT), gym)
		var values: Array = spots[WillemBuddy.GYM_SPOT]
		assert_eq(values.size(), 4, gym)
		var at := Vector3(values[0], values[1], values[2])
		var floor_area: Array = FLOORS[gym]
		assert_eq(at.y, float(floor_area[4]), "%s: on the gym floor" % gym)
		assert_between(at.x, float(floor_area[0]) + WALL_MARGIN, float(floor_area[2]) - WALL_MARGIN, "%s: inside" % gym)
		assert_between(at.z, float(floor_area[1]) + WALL_MARGIN, float(floor_area[3]) - WALL_MARGIN, "%s: inside" % gym)
		var nearest := INF
		for machine: Dictionary in homes[gym]["machines"]:
			var place: Array = machine["at"]
			nearest = minf(nearest, at.distance_to(Vector3(place[0], place[1], place[2])))
			# The zone of a machine is a box that turns with it.
			var local := Transform3D(Basis(Vector3.UP, deg_to_rad(float(place[3]))), Vector3(place[0], place[1], place[2])).affine_inverse() * at
			assert_true(absf(local.x) > Gym.ZONE_SIZE.x * 0.5 + 0.4 or absf(local.z) > Gym.ZONE_SIZE.z * 0.5 + 0.4,
					"%s: outside the zone of the %s" % [gym, machine["kind"]])
		assert_gt(nearest, MACHINE_MARGIN, "%s: not in a machine" % gym)
		assert_lt(nearest, 6.0, "%s: near the machines" % gym)
		for spot: String in spots:
			if spot != WillemBuddy.GYM_SPOT:
				var other: Array = spots[spot]
				assert_gt(at.distance_to(Vector3(other[0], other[1], other[2])), SPOT_MARGIN, "%s: not on the spot '%s'" % [gym, spot])


## With the real rooms: the world point is there, and nothing of the room stands in his body.
func test_nothing_stands_on_his_spot() -> void:
	var homes: HomeManager = HOMES.instantiate()
	homes.player = _player
	add_child_autofree(homes)
	_player.process_mode = Node.PROCESS_MODE_INHERIT
	for gym in FLOORS:
		var point := WillemPlaces.get_gym_point(gym)
		var spot := WorldPoints.resolve(point)
		assert_eq(spot, homes.get_spot(gym, WillemBuddy.GYM_SPOT), point)
		_player.teleport(homes.get_entrance(gym), 0.0)
		await homes.enter(gym)
		await wait_physics_frames(5)
		var body := CapsuleShape3D.new()
		body.radius = 0.45
		body.height = 1.8
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = body
		query.transform = Transform3D(Basis.IDENTITY, spot.origin + Vector3.UP * 1.05)
		query.collision_mask = PhysicsLayers.WORLD | PhysicsLayers.PROPS
		var space := _player.get_world_3d().direct_space_state
		assert_eq(space.intersect_shape(query).size(), 0, "%s: free" % gym)
		# The same body in a machine does touch something, so the check above sees the room.
		query.transform.origin = Gym.get_machine_place(gym, Gym.load_machines()[gym][0]).origin + Vector3.UP * 1.05
		assert_gt(space.intersect_shape(query).size(), 0, "%s: the room is solid" % gym)
		var floor_ray := PhysicsRayQueryParameters3D.create(spot.origin + Vector3.UP * 0.5, spot.origin + Vector3.DOWN * 0.5, PhysicsLayers.WORLD)
		var hit := space.intersect_ray(floor_ray)
		assert_false(hit.is_empty(), "%s: a floor below him" % gym)
		if not hit.is_empty():
			assert_almost_eq((hit["position"] as Vector3).y, spot.origin.y, 0.05, "%s: on the floor" % gym)
		# He looks into the room: a few meters of free floor in front of him.
		var ahead := PhysicsRayQueryParameters3D.create(spot.origin + Vector3.UP, spot * Vector3(0, 1, -3.0), PhysicsLayers.WORLD | PhysicsLayers.PROPS)
		assert_true(space.intersect_ray(ahead).is_empty(), "%s: looks into the room" % gym)
		await homes.leave()
