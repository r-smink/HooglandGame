extends GutTest
## Levels of the activities.


func after_each() -> void:
	GameState.extra.erase(Skills.KEY)


func test_levels_rise_with_experience() -> void:
	assert_eq(Skills.get_level(Skills.FISHING), 1)
	watch_signals(EventBus)
	assert_false(Skills.add_xp(Skills.FISHING, Skills.get_xp_for(Skills.FISHING, 2) - 1.0))
	assert_eq(Skills.get_level(Skills.FISHING), 1)
	assert_gt(Skills.get_progress(Skills.FISHING), 0.9)
	assert_true(Skills.add_xp(Skills.FISHING, 1.0))
	assert_eq(Skills.get_level(Skills.FISHING), 2)
	assert_signal_emitted_with_parameters(EventBus, "skill_changed", [Skills.FISHING, 2])


func test_level_stops_at_the_highest() -> void:
	Skills.add_xp(Skills.FITNESS, 1000000.0)
	assert_eq(Skills.get_level(Skills.FITNESS), Skills.get_max_level())
	assert_eq(Skills.get_progress(Skills.FITNESS), 1.0)


func test_unknown_skill_is_ignored() -> void:
	assert_false(Skills.add_xp(&"knitting", 500.0))
	assert_eq(Skills.get_level(&"knitting"), 1)


func test_every_skill_has_a_name() -> void:
	for skill in Skills.get_ids():
		assert_ne(tr(Skills.get_name_key(skill)), Skills.get_name_key(skill), skill)
