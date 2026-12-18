extends GutTest
## The state of training together with Willem: the invite in the morning, the faster training, the count per
## day, being his mate and the electric bike.

var _events: Array[StringName] = []


func before_each() -> void:
	GameState.reset()
	_events.clear()
	EventBus.game_event.connect(_on_game_event)
	DayNight.set_hour(7.0)


func after_each() -> void:
	EventBus.game_event.disconnect(_on_game_event)


func after_all() -> void:
	GameState.reset()


func _on_game_event(event: StringName, _data: Dictionary) -> void:
	_events.append(event)


## One day of training together: an invite in the morning and a session.
func _train_a_day() -> bool:
	DayNight.skip_to(7.0)
	WillemBuddy.invite()
	return WillemBuddy.note_training()


func test_the_numbers_are_those_of_the_owner() -> void:
	assert_eq(WillemBuddy.DATA.invite_from, 6.0)
	assert_eq(WillemBuddy.DATA.invite_until, 10.0)
	assert_eq(WillemBuddy.DATA.xp_factor, 1.3)
	assert_eq(WillemBuddy.DATA.trainings_for_mate, 5)
	assert_eq(WillemBuddy.PERSON, BikeRepair.MECHANIC)


func test_willem_asks_between_six_and_ten() -> void:
	var hours: Dictionary[float, bool] = {
		0.0: false, 5.99: false, 6.0: true, 8.0: true, 9.99: true, 10.0: false, 11.0: false, 18.0: false, 23.9: false}
	for hour in hours:
		DayNight.set_hour(hour)
		assert_eq(WillemBuddy.is_invite_hour(), hours[hour], "hour %.2f" % hour)
		assert_eq(WillemBuddy.can_invite(), hours[hour], "can invite at %.2f" % hour)
	DayNight.set_hour(11.0)
	assert_false(WillemBuddy.invite(), "Too late in the morning")
	assert_false(WillemBuddy.is_invited())
	assert_does_not_have(_events, WillemBuddy.EVENT_INVITED)


func test_one_invite_per_day() -> void:
	assert_false(WillemBuddy.is_invited())
	assert_eq(WillemBuddy.get_place(), WillemBuddy.Place.HOME)
	assert_true(WillemBuddy.invite())
	assert_true(WillemBuddy.is_invited())
	assert_eq(_events, [WillemBuddy.EVENT_INVITED])
	assert_false(WillemBuddy.can_invite())
	assert_false(WillemBuddy.invite(), "He asks once per day")
	assert_eq(_events.size(), 1)
	# He waits in the gym for the rest of the day.
	DayNight.set_hour(22.0)
	assert_true(WillemBuddy.is_invited())
	assert_eq(WillemBuddy.get_place(), WillemBuddy.Place.GYM)
	DayNight.skip_to(5.0)
	assert_false(WillemBuddy.is_invited(), "The next day he is home again")
	assert_false(WillemBuddy.can_invite(), "Too early")
	DayNight.set_hour(6.5)
	assert_true(WillemBuddy.can_invite())
	assert_true(WillemBuddy.invite())


func test_training_goes_faster_with_an_invite_only() -> void:
	assert_eq(WillemBuddy.get_xp_factor(), 1.0)
	WillemBuddy.invite()
	assert_eq(WillemBuddy.get_xp_factor(), WillemBuddy.DATA.xp_factor)
	DayNight.set_hour(20.0)
	assert_eq(WillemBuddy.get_xp_factor(), WillemBuddy.DATA.xp_factor, "The whole day")
	DayNight.skip_to(7.0)
	assert_eq(WillemBuddy.get_xp_factor(), 1.0)


func test_one_training_per_day_counts() -> void:
	assert_false(WillemBuddy.note_training(), "Training alone does not count")
	assert_eq(WillemBuddy.get_trainings(), 0)
	WillemBuddy.invite()
	assert_false(WillemBuddy.has_trained_today())
	assert_true(WillemBuddy.note_training())
	assert_true(WillemBuddy.has_trained_today())
	assert_eq(WillemBuddy.get_trainings(), 1)
	assert_false(WillemBuddy.note_training(), "The second session of the day")
	assert_eq(WillemBuddy.get_trainings(), 1)
	assert_eq(_events, [WillemBuddy.EVENT_INVITED, WillemBuddy.EVENT_TRAINED])
	# A day without an invite does not count either.
	DayNight.skip_to(6.0)
	DayNight.set_hour(12.0)
	assert_false(WillemBuddy.note_training())
	assert_true(_train_a_day())
	assert_eq(WillemBuddy.get_trainings(), 2)


func test_the_hero_is_his_mate_after_five_days() -> void:
	for day in WillemBuddy.DATA.trainings_for_mate - 1:
		assert_true(_train_a_day())
		assert_false(WillemBuddy.is_mate(), "After %d days" % (day + 1))
	assert_does_not_have(_events, WillemBuddy.EVENT_MATE)
	assert_false(WillemBuddy.wants_bike())
	assert_true(_train_a_day())
	assert_eq(WillemBuddy.get_trainings(), WillemBuddy.DATA.trainings_for_mate)
	assert_true(WillemBuddy.is_mate())
	assert_true(GameState.has_flag(WillemBuddy.FLAG_MATE))
	assert_eq(_events.count(WillemBuddy.EVENT_MATE), 1)
	# More training does not make him say it again.
	assert_true(_train_a_day())
	assert_eq(_events.count(WillemBuddy.EVENT_MATE), 1)
	assert_true(WillemBuddy.is_mate())


func test_the_mate_brings_his_bike_to_the_shop() -> void:
	for day in WillemBuddy.DATA.trainings_for_mate:
		_train_a_day()
	assert_true(WillemBuddy.wants_bike())
	assert_eq(WillemBuddy.get_place(), WillemBuddy.Place.SHOP, "After the training of today he goes to the shop")
	DayNight.skip_to(6.0)
	DayNight.set_hour(12.0)
	assert_eq(WillemBuddy.get_place(), WillemBuddy.Place.SHOP)
	assert_false(WillemBuddy.has_electric_bike())
	WillemBuddy.finish_bike()
	assert_true(WillemBuddy.has_electric_bike())
	assert_true(GameState.has_flag(WillemBuddy.FLAG_EBIKE))
	assert_false(WillemBuddy.wants_bike())
	assert_true(WillemBuddy.is_mate())
	assert_eq(WillemBuddy.get_place(), WillemBuddy.Place.HOME)
	assert_eq(_events.count(WillemBuddy.EVENT_EBIKE), 1)
	WillemBuddy.finish_bike()
	assert_eq(_events.count(WillemBuddy.EVENT_EBIKE), 1, "The bike is rebuilt once")


func test_nothing_happens_when_the_hero_is_willem() -> void:
	GameState.hero = WillemBuddy.PERSON
	GameState.set_flag(WillemBuddy.FLAG_MATE)
	GameState.extra[WillemBuddy.KEY] = {"invite_day": DayNight.get_day()}
	assert_false(WillemBuddy.is_available())
	assert_false(WillemBuddy.can_invite())
	assert_false(WillemBuddy.invite())
	assert_false(WillemBuddy.is_invited())
	assert_eq(WillemBuddy.get_xp_factor(), 1.0)
	assert_false(WillemBuddy.note_training())
	assert_eq(WillemBuddy.get_trainings(), 0)
	assert_false(WillemBuddy.is_mate())
	assert_false(WillemBuddy.wants_bike())
	assert_eq(WillemBuddy.get_place(), WillemBuddy.Place.HOME)
	GameState.hero = &"colin"
	assert_true(WillemBuddy.is_available())
	assert_true(WillemBuddy.is_mate())


func test_the_state_is_saved() -> void:
	for day in 2:
		_train_a_day()
	var saved: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dictionary()))
	GameState.reset()
	assert_eq(WillemBuddy.get_trainings(), 0)
	GameState.from_dictionary(saved)
	assert_eq(WillemBuddy.get_trainings(), 2)
	assert_true(WillemBuddy.is_invited())
	assert_true(WillemBuddy.has_trained_today())
	assert_false(WillemBuddy.note_training())


func test_damaged_save_data_does_no_harm() -> void:
	for damaged: Variant in ["text", 12, null, [], [1, 2], {"invite_day": "today", "trained_day": null, "trainings": [3]},
			{"trainings": -4, "invite_day": -1}, {"trainings": "5"}]:
		GameState.extra[WillemBuddy.KEY] = damaged
		assert_eq(WillemBuddy.get_trainings(), 0, str(damaged))
		assert_false(WillemBuddy.is_invited(), str(damaged))
		assert_false(WillemBuddy.has_trained_today(), str(damaged))
		assert_false(WillemBuddy.is_mate(), str(damaged))
		assert_eq(WillemBuddy.get_xp_factor(), 1.0, str(damaged))
		assert_eq(WillemBuddy.get_place(), WillemBuddy.Place.HOME, str(damaged))
		assert_true(WillemBuddy.invite(), str(damaged))
		assert_true(WillemBuddy.note_training(), str(damaged))
		assert_eq(WillemBuddy.get_trainings(), 1, str(damaged))
		DayNight.skip_to(7.0)
	# Numbers from JSON are floats.
	GameState.extra[WillemBuddy.KEY] = {"trainings": 3.0, "invite_day": float(DayNight.get_day())}
	assert_eq(WillemBuddy.get_trainings(), 3)
	assert_true(WillemBuddy.is_invited())
