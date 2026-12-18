extends GutTest
## The panel with the levels and the banner of a new level.

var _panel: SkillsPanel = null


func before_each() -> void:
	GameState.reset()
	_panel = load("res://skills/skills_panel.tscn").instantiate()
	_panel.needs_mouse = false
	add_child_autofree(_panel)
	await wait_process_frames(2)


func after_each() -> void:
	_panel.close()
	GameState.reset()


func _press(action: String) -> void:
	for is_down: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = is_down
		Input.parse_input_event(event)
		await wait_process_frames(2)


func _get_texts(skill: StringName) -> PackedStringArray:
	var texts := PackedStringArray()
	for label: Node in _panel.get_node("%Rows").get_node(String(skill)).find_children("*", "Label", true, false):
		texts.append((label as Label).text)
	return texts


func test_the_action_has_a_key_and_a_controller_button() -> void:
	assert_true(InputMap.has_action(SkillsPanel.ACTION))
	var has_key := false
	var has_pad := false
	for event in InputMap.action_get_events(SkillsPanel.ACTION):
		has_key = has_key or event is InputEventKey
		has_pad = has_pad or event is InputEventJoypadButton
	assert_true(has_key and has_pad)


func test_it_opens_and_closes_with_the_action_and_pauses_the_game() -> void:
	assert_false(_panel.is_open())
	await _press("skills")
	assert_true(_panel.is_open())
	assert_true(get_tree().paused)
	assert_eq(get_viewport().gui_get_focus_owner(), _panel.get_node("%Close"), "A controller can close it")
	await _press("skills")
	assert_false(_panel.is_open() or get_tree().paused)
	for action: String in ["ui_cancel", "release_mouse", "ui_accept"]:
		await _press("skills")
		assert_true(_panel.is_open(), action)
		await _press(action)
		assert_false(_panel.is_open() or get_tree().paused, action)


func test_it_stays_closed_while_another_menu_is_open() -> void:
	_panel.needs_mouse = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await _press("skills")
	assert_false(_panel.is_open(), "The mouse is free, so a menu is open")
	_panel.needs_mouse = false
	get_tree().paused = true
	await _press("skills")
	assert_false(_panel.is_open(), "The game is paused by something else")
	get_tree().paused = false


func test_every_skill_is_shown_with_level_progress_and_the_next_level() -> void:
	Skills.add_xp(Skills.SHOOTING, Skills.get_xp_for(Skills.SHOOTING, 3) + 45.0)
	_panel.open()
	var rows := _panel.get_node("%Rows")
	assert_eq(rows.get_child_count(), Skills.get_ids().size())
	for skill in Skills.get_ids():
		var texts := _get_texts(skill)
		assert_has(texts, tr(Skills.get_name_key(skill)))
		assert_has(texts, tr("SKILLS_LEVEL") % Skills.get_level(skill))
		assert_has(texts, tr(Skills.get_hint_key(skill)))
		var bar := rows.get_node(String(skill)).get_node("Bar") as ProgressBar
		assert_almost_eq(bar.value, Skills.get_progress(skill), 0.001, skill)
	var shooting := _get_texts(Skills.SHOOTING)
	assert_has(shooting, "Niveau 3")
	assert_has(shooting, "45 van 90 ervaring naar niveau 4")
	assert_has(shooting, "Niveau 4 geeft: " + tr("SKILL_SHOOTING_PERK"))
	assert_has(shooting, "Niveau 5: " + tr("SKILL_SHOOTING_PERK_5"))
	assert_has(_get_texts(Skills.FITNESS), "Niveau 2 geeft: " + tr("SKILL_FITNESS_PERK"))
	assert_has(_get_texts(Skills.FISHING), "Niveau 5: " + tr("SKILL_FISHING_PERK_5"))


func test_the_next_level_names_its_own_perk_and_a_reached_one_is_marked() -> void:
	Skills.add_xp(Skills.SHOOTING, Skills.get_xp_for(Skills.SHOOTING, 4))
	assert_eq(SkillsPanel.get_lines(Skills.SHOOTING)[3],
			"Niveau 5 geeft: %s %s" % [tr("SKILL_SHOOTING_PERK"), tr("SKILL_SHOOTING_PERK_5")])
	_panel.open()
	assert_has(_get_texts(Skills.SHOOTING), "Niveau 5: " + tr("SKILL_SHOOTING_PERK_5"))
	# The open panel follows a new level.
	Skills.add_xp(Skills.SHOOTING, Skills.get_xp_for(Skills.SHOOTING, 5) - Skills.get_xp(Skills.SHOOTING))
	await wait_process_frames(2)
	assert_has(_get_texts(Skills.SHOOTING), "Niveau 5: %s  %s" % [tr("SKILL_SHOOTING_PERK_5"), tr("SKILLS_REACHED")])
	assert_has(_get_texts(Skills.SHOOTING), "Niveau 5")


func test_the_highest_level_has_a_full_bar_and_no_next_level() -> void:
	Skills.add_xp(Skills.FITNESS, 1000000.0)
	var lines := SkillsPanel.get_lines(Skills.FITNESS)
	assert_eq(lines[1], "Niveau %d" % Skills.get_max_level())
	assert_eq(lines[2], tr("SKILLS_MAX"))
	assert_eq(lines[3], "")
	_panel.open()
	assert_eq((_panel.get_node("%Rows/fitness/Bar") as ProgressBar).value, 1.0)


func test_a_new_level_shows_a_banner_for_a_moment() -> void:
	assert_eq(_panel.get_toast_text(), "")
	Skills.add_xp(Skills.FISHING, Skills.get_xp_for(Skills.FISHING, 4) - 1.0)
	assert_eq(_panel.get_toast_text(), "Vissen niveau 3")
	Skills.add_xp(Skills.FISHING, 0.5)
	assert_eq(_panel.get_toast_text(), "Vissen niveau 3", "No banner without a new level")
	Skills.add_xp(Skills.FISHING, 0.5)
	assert_eq(_panel.get_toast_text(), "Vissen niveau 4")
	assert_eq((_panel.get_node("%ToastText") as Label).text, tr("SKILL_FISHING_PERK"))
	await wait_seconds(SkillsPanel.TOAST_SECONDS + 0.3)
	assert_eq(_panel.get_toast_text(), "", "It leaves by itself")


func test_the_banner_also_runs_while_the_game_is_paused() -> void:
	get_tree().paused = true
	Skills.add_xp(Skills.FITNESS, Skills.get_xp_for(Skills.FITNESS, 2))
	assert_eq(_panel.get_toast_text(), "Conditie niveau 2")
	# The clock of the tests stands still in a paused game, frames still pass.
	await wait_process_frames(ceili((SkillsPanel.TOAST_SECONDS + 0.3) * 60.0))
	assert_eq(_panel.get_toast_text(), "")
	get_tree().paused = false


func test_the_chime_is_short_and_ends_without_a_tick() -> void:
	var chime := SkillsPanel.create_chime()
	assert_between(chime.get_length(), 0.3, 1.2)
	assert_lt(absi(chime.data.decode_s16(chime.data.size() - 2)), 300)
	var loudest := 0
	for i in range(0, chime.data.size(), 2):
		loudest = maxi(loudest, absi(chime.data.decode_s16(i)))
	assert_between(loudest, 4000, 32000, "Heard, and not clipped")
