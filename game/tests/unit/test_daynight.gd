extends GutTest

const SCENE: PackedScene = preload("res://daynight/day_night.tscn")
const SECONDS_PER_HOUR: float = 120.0

var _hours: Array[float] = []


func before_each() -> void:
	GameState.reset()
	_hours.clear()
	EventBus.time_changed.connect(_on_time_changed)


func after_each() -> void:
	EventBus.time_changed.disconnect(_on_time_changed)
	GameState.reset()


func _on_time_changed(hour: float) -> void:
	_hours.append(hour)


func test_new_game_starts_in_the_morning_of_day_one() -> void:
	assert_eq(DayNight.get_hour(), 9.0)
	assert_eq(DayNight.get_day(), 1)
	assert_false(DayNight.is_night())


func test_day_takes_48_minutes() -> void:
	assert_eq(DayNight.SETTINGS.day_minutes, 48.0)
	DayNight.advance(SECONDS_PER_HOUR)
	assert_almost_eq(DayNight.get_hour(), 10.0, 0.0001)
	for i in 480:
		DayNight.advance(6.0)
	assert_almost_eq(DayNight.get_hour(), 10.0, 0.001)
	assert_eq(DayNight.get_day(), 2)


func test_sends_the_hour_once_per_game_minute() -> void:
	for i in 600:
		DayNight.advance(0.1)
	assert_between(_hours.size(), 29, 31)
	assert_almost_eq(_hours[-1], 9.5, 0.02)


func test_midnight_starts_the_next_day() -> void:
	DayNight.set_hour(23.99)
	DayNight.advance(3.0)
	assert_eq(DayNight.get_day(), 2)
	assert_between(DayNight.get_hour(), 0.0, 0.1)


func test_set_hour_keeps_the_day_and_tells_everybody() -> void:
	DayNight.set_hour(22.0)
	assert_eq(DayNight.get_hour(), 22.0)
	assert_eq(DayNight.get_day(), 1)
	assert_eq(_hours, [22.0] as Array[float])
	assert_true(DayNight.is_night())


func test_sleeping_goes_to_the_next_morning() -> void:
	DayNight.set_hour(23.0)
	DayNight.sleep_until_morning()
	assert_eq(DayNight.get_hour(), DayNight.SETTINGS.morning_hour)
	assert_eq(DayNight.get_day(), 2)
	DayNight.set_hour(2.0)
	DayNight.sleep_until_morning()
	assert_eq(DayNight.get_day(), 2, "after midnight the morning is the same day")


func test_clock_is_saved_and_restored() -> void:
	DayNight.set_hour(17.25)
	DayNight.skip_to(3.5)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dictionary()))
	GameState.reset()
	assert_eq(DayNight.get_hour(), 9.0)
	GameState.from_dictionary(saved)
	assert_almost_eq(DayNight.get_hour(), 3.5, 0.0001)
	assert_eq(DayNight.get_day(), 2)


func test_clock_text() -> void:
	TranslationServer.set_locale("nl")
	DayNight.set_hour(14.34)
	GameState.extra[DayNight.DAY_KEY] = 3
	assert_eq(DayNight.get_clock_text(), "3 januari 2027 - 14:20")
	DayNight.set_hour(0.0)
	assert_eq(DayNight.get_clock_text(), "3 januari 2027 - 00:00")
	GameState.extra[DayNight.DAY_KEY] = 273
	assert_eq(DayNight.get_clock_text(), "30 september 2027 - 00:00")


func test_clock_text_without_a_translation() -> void:
	TranslationServer.set_locale("nl")
	var loaded := TranslationServer.find_translations("nl", false)
	for translation in loaded:
		TranslationServer.remove_translation(translation)
	DayNight.set_hour(14.34)
	GameState.extra[DayNight.DAY_KEY] = 32
	var text := DayNight.get_clock_text()
	for translation in loaded:
		TranslationServer.add_translation(translation)
	assert_gt(loaded.size(), 0)
	assert_eq(text, "1-2-2027 - 14:20")
	assert_eq(DayNight.get_clock_text(), "1 februari 2027 - 14:20", "the translation is back")


func test_new_game_starts_on_the_start_date() -> void:
	var s := DayNight.SETTINGS
	assert_eq([s.start_day, s.start_month, s.start_year], [1, 1, 2027])
	assert_eq(DayNight.get_date(), {"day": 1, "month": 1, "year": 2027})
	assert_eq(DayNight.get_date(), DayNight.get_date_at(1))
	assert_eq(DayNight.get_date_at(0), DayNight.get_date_at(1), "there is no day before the first")


func test_date_follows_the_day_number() -> void:
	GameState.extra[DayNight.DAY_KEY] = 31
	assert_eq(DayNight.get_date(), {"day": 31, "month": 1, "year": 2027})
	DayNight.set_hour(23.0)
	DayNight.sleep_until_morning()
	assert_eq(DayNight.get_day(), 32)
	assert_eq(DayNight.get_date(), {"day": 1, "month": 2, "year": 2027})


func test_months_have_their_real_length() -> void:
	assert_eq(DayNight.get_date_at(59), {"day": 28, "month": 2, "year": 2027})
	assert_eq(DayNight.get_date_at(60), {"day": 1, "month": 3, "year": 2027}, "2027 is not a leap year")
	assert_eq(DayNight.get_date_at(365), {"day": 31, "month": 12, "year": 2027})
	assert_eq(DayNight.get_date_at(366), {"day": 1, "month": 1, "year": 2028})
	assert_eq(DayNight.get_date_at(365 + 59), {"day": 28, "month": 2, "year": 2028})
	assert_eq(DayNight.get_date_at(365 + 60), {"day": 29, "month": 2, "year": 2028}, "2028 is a leap year")
	assert_eq(DayNight.get_date_at(365 + 61), {"day": 1, "month": 3, "year": 2028})
	assert_eq(DayNight.get_date_at(365 + 366 + 1), {"day": 1, "month": 1, "year": 2029})
	# 2027 to 2099 are 73 years with 18 leap days, and 2100 is not a leap year.
	assert_eq(DayNight.get_date_at(73 * 365 + 18 + 59), {"day": 28, "month": 2, "year": 2100})
	assert_eq(DayNight.get_date_at(73 * 365 + 18 + 60), {"day": 1, "month": 3, "year": 2100})


func test_weekday_starts_on_a_friday() -> void:
	assert_eq(DayNight.get_weekday(), 5)
	assert_eq(DayNight.get_weekday_at(3), 7, "3 January 2027 is a Sunday")
	assert_eq(DayNight.get_weekday_at(4), 1)
	assert_eq(DayNight.get_weekday_at(366), 6, "1 January 2028 is a Saturday")


func test_date_text_has_the_dutch_month() -> void:
	TranslationServer.set_locale("nl")
	assert_eq(DayNight.get_date_text(), "1 januari 2027")
	assert_eq(DayNight.get_date_text_at(60), "1 maart 2027")
	assert_eq(DayNight.get_date_text_at(365 + 60), "29 februari 2028")
	var months: Array[String] = []
	# The first day of every month of 2027.
	for day: int in [1, 32, 60, 91, 121, 152, 182, 213, 244, 274, 305, 335]:
		assert_eq(int(DayNight.get_date_at(day)["day"]), 1)
		months.append(DayNight.get_date_text_at(day).get_slice(" ", 1))
	assert_eq(months, [
		"januari", "februari", "maart", "april", "mei", "juni",
		"juli", "augustus", "september", "oktober", "november", "december",
	] as Array[String])


func test_lamps_follow_the_sun() -> void:
	assert_eq(DayNight.get_lamp_power_at(13.0), 0.0)
	assert_eq(DayNight.get_lamp_power_at(22.0), 1.0)
	assert_eq(DayNight.get_lamp_power_at(2.0), 1.0)
	assert_eq(DayNight.get_lamp_power_at(8.0), 0.0)
	assert_between(DayNight.get_lamp_power_at(20.0), 0.2, 0.95)
	var previous := 0.0
	for step in 100:
		var power := DayNight.get_lamp_power_at(18.0 + step * 0.04)
		assert_gte(power, previous)
		assert_lt(power - previous, 0.2, "no jump in the lamps")
		previous = power


func test_sun_rises_in_the_east_and_stands_in_the_south() -> void:
	assert_gt(DayNight.get_sun_direction_at(6.5).x, 0.9)
	assert_gt(DayNight.get_sun_direction_at(13.0).z, 0.3)
	assert_almost_eq(rad_to_deg(asin(DayNight.get_sun_direction_at(13.0).y)), DayNight.SETTINGS.sun_top, 0.01)
	assert_lt(DayNight.get_sun_direction_at(19.5).x, -0.9)
	assert_lt(DayNight.get_sun_direction_at(1.0).y, 0.0)
	assert_gt(DayNight.get_moon_direction_at(1.0).y, 0.3)
	assert_lt(DayNight.get_moon_direction_at(13.0).y, 0.0)


func test_windows_glow_in_the_evening_and_less_at_night() -> void:
	assert_eq(DayNight.get_window_share_at(13.0), 0.0)
	assert_almost_eq(DayNight.get_window_share_at(21.5), DayNight.SETTINGS.windows_evening, 0.001)
	assert_almost_eq(DayNight.get_window_share_at(3.0), DayNight.SETTINGS.windows_night, 0.001)
	assert_gt(DayNight.get_window_share_at(6.3), DayNight.SETTINGS.windows_night)
	assert_almost_eq(DayNight.get_window_share_at(23.999), DayNight.get_window_share_at(0.0), 0.01)


func test_light_changes_without_jumps() -> void:
	var sun := DirectionalLight3D.new()
	var surroundings := WorldEnvironment.new()
	surroundings.environment = Environment.new()
	var day_night: DayNight = SCENE.instantiate()
	day_night.sun = sun
	day_night.world_environment = surroundings
	day_night.is_running = false
	add_child_autofree(sun)
	add_child_autofree(surroundings)
	add_child_autofree(day_night)
	var energy := -1.0
	var share := -1.0
	var darkest := INF
	for minute in 24 * 60:
		DayNight.set_hour(minute / 60.0)
		assert_gte(sun.light_energy, 0.0)
		assert_gt(sun.global_basis.z.y, 0.1, "the light always comes from above")
		if energy >= 0.0:
			assert_lt(absf(sun.light_energy - energy), 0.05, "light at %d minutes" % minute)
			assert_lt(absf(surroundings.environment.ambient_light_sky_contribution - share), 0.06)
		energy = sun.light_energy
		share = surroundings.environment.ambient_light_sky_contribution
		darkest = minf(darkest, energy)
	DayNight.set_hour(13.0)
	assert_almost_eq(sun.light_energy, DayNight.SETTINGS.sun_energy, 0.001)
	assert_false(surroundings.environment.glow_enabled)
	DayNight.set_hour(1.0)
	assert_almost_eq(sun.light_energy, DayNight.SETTINGS.moon_energy, 0.001)
	assert_lt(darkest, 0.01, "the sun and the moon swap in the dark")


func test_clock_runs_in_the_scene_and_can_stand_still() -> void:
	var day_night: DayNight = SCENE.instantiate()
	add_child_autofree(day_night)
	await wait_seconds(0.5)
	assert_gt(DayNight.get_hour(), 9.0)
	day_night.is_running = false
	var hour := DayNight.get_hour()
	await wait_seconds(0.2)
	assert_eq(DayNight.get_hour(), hour)


func test_street_lights_take_the_nearest_lamps() -> void:
	var day_night: DayNight = SCENE.instantiate()
	day_night.is_running = false
	add_child_autofree(day_night)
	var camera := Camera3D.new()
	add_child_autofree(camera)
	camera.make_current()
	var lights: StreetLights = day_night.get_node("%StreetLights")
	var cluster := PropCluster.new()
	cluster.prop_mesh = load(DayNight.LAMP_MESH)
	for i in 30:
		cluster.add_copy(Transform3D(Basis.IDENTITY, Vector3(i * 20.0, 0.0, 10.0)))
	add_child_autofree(cluster)
	var clusters: Array[Node] = [cluster]
	lights.add_chunk(Vector2i.ZERO, Vector3.ZERO, clusters)
	assert_eq(lights.get_lamp_count(), 30)
	DayNight.set_hour(13.0)
	await wait_seconds(0.4)
	assert_false(lights.visible, "no lamp light by day")
	DayNight.set_hour(23.0)
	await wait_seconds(0.6)
	assert_true(lights.visible)
	var lit := lights.get_lit_lamps()
	assert_between(lit.size(), 1, DayNight.SETTINGS.lamp_light_count)
	for lamp in lit:
		assert_lt(lamp.distance_to(camera.global_position), DayNight.SETTINGS.lamp_light_distance)
	lights.remove_chunk(Vector2i.ZERO)
	await wait_seconds(0.4)
	assert_eq(lights.get_lit_lamps().size(), 0)
