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


func test_every_skill_says_what_a_level_gives() -> void:
	for skill in Skills.get_ids():
		var keys: Array[String] = [Skills.get_perk_key(skill), Skills.get_hint_key(skill)]
		for level in Skills.get_perk_levels(skill):
			assert_between(level, 2, Skills.get_max_level(), skill)
			keys.append(Skills.get_level_perk_key(skill, level))
		for key in keys:
			assert_false(key.is_empty(), skill)
			assert_ne(tr(key), key, "%s has no Dutch text" % key)


func test_perks_of_a_level() -> void:
	assert_eq(Skills.get_perk_keys(Skills.SHOOTING, 1), PackedStringArray(), "Level 1 is the start")
	assert_eq(Skills.get_perk_keys(Skills.SHOOTING, 4), PackedStringArray(["SKILL_SHOOTING_PERK"]))
	assert_eq(Skills.get_perk_keys(Skills.SHOOTING, 5), PackedStringArray(["SKILL_SHOOTING_PERK", "SKILL_SHOOTING_PERK_5"]))
	assert_eq(Skills.get_perk_keys(Skills.FISHING, 5).size(), 2)
	assert_eq(Skills.get_perk_keys(Skills.FITNESS, 5).size(), 1)
	assert_eq(Skills.get_perk_keys(Skills.FITNESS, Skills.get_max_level() + 1).size(), 0)
	assert_eq(Skills.get_level_perk_key(&"knitting", 5), "")


func test_unlocks_come_from_the_data() -> void:
	assert_eq(Skills.get_unlock_level(Skills.SHOOTING, &"scope"), 5)
	assert_eq(Skills.get_unlock_level(Skills.FISHING, &"pike"), 5)
	assert_eq(Skills.get_unlock_level(Skills.FISHING, &"whale"), 1, "Nothing said means no limit")
	assert_false(Skills.is_unlocked(Skills.FISHING, &"pike"))
	Skills.add_xp(Skills.FISHING, Skills.get_xp_for(Skills.FISHING, 5))
	assert_true(Skills.is_unlocked(Skills.FISHING, &"pike"))
	assert_false(Skills.is_unlocked(Skills.SHOOTING, &"scope"), "Each skill has its own level")
	for skill in Skills.get_ids():
		for level in Skills.get_perk_levels(skill):
			assert_lte(level, Skills.get_max_level())
