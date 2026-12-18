extends GutTest
## The scanner of Rick: what goes over the radio of Robert, the log, the line on the screen and the mute.

const SCENE: PackedScene = preload("res://police/police.tscn")

var _player: Player
var _police: Police
var _scanner: PoliceScanner
var _lines: Array[Dictionary] = []


func before_each() -> void:
	GameState.reset()
	_lines.clear()
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	add_child_autofree(ground)
	_player = preload("res://player/player.tscn").instantiate()
	add_child_autofree(_player)
	_police = SCENE.instantiate()
	_police.player = _player
	add_child_autofree(_police)
	_scanner = PoliceScanner.new()
	_scanner.police = _police
	_scanner.streets = StreetIndex.new()
	_scanner.streets.setup({"streets": [{"name": "Hamseweg", "points": [[-100, 0], [100, 0]]}], "districts": []})
	add_child_autofree(_scanner)
	# The test moves the time itself.
	_scanner.set_process(false)
	_scanner.line_added.connect(func(line: Dictionary) -> void: _lines.append(line))
	await wait_physics_frames(3)


func after_each() -> void:
	GameState.reset()


func _get_text() -> String:
	var text := PackedStringArray()
	for line in _lines:
		text.append("%s: %s" % [line["who"], line["text"]])
	return "\n".join(text)


func test_nothing_is_heard_without_the_app() -> void:
	assert_false(_scanner.is_installed())
	EventBus.crime_committed.emit(&"robbery", Vector3(3, 0, 2))
	assert_eq(_police.get_level(), 2)
	_scanner.flush()
	_scanner.step(1.0)
	assert_eq(_lines.size(), 0)
	assert_eq(_scanner.get_log().size(), 0)
	assert_eq(_scanner.get_shown_line(), "")
	assert_false(_scanner.can_hack())
	assert_eq(_scanner.get_hack_block(), &"app")


func test_crime_gives_a_line_with_the_street() -> void:
	PhoneState.install_app(PoliceScanner.APP)
	EventBus.crime_committed.emit(&"robbery", Vector3(3, 0, 2))
	assert_gt(_scanner.get_waiting(), 1, "The report and the answer of Robert")
	assert_eq(_lines.size(), 0, "Lines take their turn")
	_scanner.step(0.1)
	assert_eq(_lines.size(), 1)
	assert_eq(_lines[0]["who"], PoliceScanner.CONTROL)
	assert_string_contains(_lines[0]["text"], "Hamseweg")
	assert_string_contains(_lines[0]["text"], "overval")
	assert_false(str(_lines[0]["text"]).contains("{"), "Everything is filled in")
	assert_eq(str(_lines[0]["time"]).length(), 5)
	assert_string_contains(_scanner.get_shown_line(), "Hamseweg")
	_scanner.step(0.1)
	assert_eq(_lines.size(), 1, "The next line waits for a gap")
	_scanner.step(_scanner.data.scanner_gap_seconds)
	assert_eq(_lines.size(), 2)
	assert_eq(_lines[1]["who"], PoliceScanner.ROBERT)
	assert_eq(_scanner.get_log().size(), 2)
	assert_eq(_scanner.get_speaker(PoliceScanner.ROBERT), "Robert")
	assert_eq(_scanner.get_speaker(PoliceScanner.CONTROL), tr("SCANNER_CONTROL"))


func test_crime_far_from_a_street_has_no_street() -> void:
	PhoneState.install_app(PoliceScanner.APP)
	EventBus.crime_committed.emit(&"robbery", Vector3(3, 0, 900))
	_scanner.flush()
	assert_string_contains(_lines[0]["text"], "onbekend")
	assert_false(_get_text().contains("{"))


func test_witness_and_burglary_are_told() -> void:
	PhoneState.install_app(PoliceScanner.APP)
	var street := Witnesses.new()
	street.add_to_group(Police.WITNESS_GROUP)
	add_child_autofree(street)
	EventBus.crime_committed.emit(&"assault", Vector3(3, 0, 0))
	_scanner.flush()
	assert_eq(_police.get_level(), 1)
	assert_string_contains(_lines[0]["text"], "vechtpartij")
	_lines.clear()
	EventBus.crime_committed.emit(&"burglary", Vector3(3, 300, 0))
	_scanner.flush()
	assert_eq(_police.get_level(), 3)
	assert_string_contains(_lines[0]["text"], "inbraak")
	assert_string_contains(_get_text(), "3 sterren")


func test_level_changes_give_lines() -> void:
	PhoneState.install_app(PoliceScanner.APP)
	EventBus.crime_committed.emit(&"robbery", Vector3(3, 0, 2))
	_scanner.flush()
	var count := _lines.size()
	assert_gt(count, 1)
	assert_true(_police.lower_wanted(1, &"hack"))
	_scanner.flush()
	assert_gt(_lines.size(), count, "Robert notices something")
	assert_eq(_lines[count]["who"], PoliceScanner.ROBERT)
	count = _lines.size()
	_police.clear_wanted(&"lost")
	_scanner.flush()
	assert_gt(_lines.size(), count + 1, "He gives up and goes back on patrol")


func test_mute_keeps_the_log_but_not_the_screen() -> void:
	PhoneState.install_app(PoliceScanner.APP)
	_scanner.is_muted = true
	EventBus.crime_committed.emit(&"robbery", Vector3(3, 0, 2))
	_scanner.step(0.1)
	assert_eq(_lines.size(), 1)
	assert_eq(_scanner.get_shown_line(), "")
	assert_eq(_scanner.get_log().size(), 1)
	_scanner.is_muted = false
	_scanner.step(_scanner.data.scanner_gap_seconds)
	assert_ne(_scanner.get_shown_line(), "")
	_scanner.step(_scanner.data.scanner_show_seconds + 0.1)
	assert_eq(_scanner.get_shown_line(), "", "The line goes away again")


func test_log_has_a_limit() -> void:
	PhoneState.install_app(PoliceScanner.APP)
	for i in _scanner.data.scanner_log_size + 10:
		_scanner._say("filler")
	_scanner.flush()
	assert_eq(_scanner.get_log().size(), _scanner.data.scanner_log_size)


func test_calm_talk_on_patrol() -> void:
	PhoneState.install_app(PoliceScanner.APP)
	_scanner.step(_scanner.data.scanner_filler_seconds.y + 1.0)
	_scanner.flush()
	assert_gt(_lines.size(), 0)
	var count := _lines.size()
	_scanner.step(_scanner.data.scanner_filler_seconds.x - 1.0)
	_scanner.flush()
	assert_eq(_lines.size(), count, "Not all the time")


func test_robert_is_on_the_minimap_while_nobody_is_wanted() -> void:
	var blips: Array = []
	var listen := func(id: StringName, at: Vector3, _color: Color) -> void:
		if id == PoliceScanner.BLIP:
			blips.append(at)
	EventBus.blip_changed.connect(listen)
	_scanner.step(1.0)
	assert_eq(blips.size(), 0, "Not without the app")
	PhoneState.install_app(PoliceScanner.APP)
	_scanner.step(1.0)
	# No patrol car in this test: Robert is nowhere.
	assert_eq(blips.size(), 0)
	_police.officer.is_out = true
	_scanner.step(1.0)
	assert_eq(blips.size(), 1)
	assert_true((blips[0] as Vector3).is_finite())
	EventBus.crime_committed.emit(&"robbery", Vector3(3, 0, 2))
	_scanner.step(1.0)
	assert_eq(blips.size(), 2)
	assert_false((blips[1] as Vector3).is_finite(), "During a chase the police shows him itself")
	EventBus.blip_changed.disconnect(listen)
	_police.officer.is_out = false


func test_lines_of_the_radio() -> void:
	var lines: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PoliceScanner.LINES_FILE))
	var data: PoliceData = load("res://police/police_data.tres")
	for kind: StringName in data.heat:
		assert_true((lines["crimes"] as Dictionary).has(String(kind)), "A name for " + kind)
	for kind: String in ["crime", "crime_witness", "crime_seen", "responding", "level_up", "spotted", "lost_sight",
			"searching", "lost", "patrol", "arrest", "respray", "passed_out", "ended", "hacked", "hack_failed", "standing",
			"position", "filler"]:
		assert_gt((lines[kind] as Array).size(), 1, kind)
		for variant: Variant in lines[kind]:
			for line: Variant in (variant if variant is Array else [variant]):
				assert_true(str(line).begins_with("R: ") or str(line).begins_with("M: "), str(line))
	for kind: String in ["crime", "crime_witness", "crime_seen"]:
		for line: String in lines[kind]:
			assert_string_contains(line, "{crime}")
			assert_string_contains(line, "{place}")
	var all := JSON.stringify(lines)
	assert_false(all.contains("\u2014") or all.contains("\u2013"), "No long dashes")
	for key: String in ["SCANNER_TITLE", "SCANNER_HEADER", "SCANNER_CONTROL", "SCANNER_EMPTY", "SCANNER_FREE",
			"SCANNER_WANTED", "SCANNER_SOUND_ON", "SCANNER_SOUND_OFF"]:
		assert_ne(tr(key), key)


func test_click_is_a_short_sound() -> void:
	assert_lt(ScannerSounds.get_click().get_length(), 0.5)
	assert_eq(ScannerSounds.get_click(), ScannerSounds.get_click(), "Made once")


class Witnesses extends Node:
	func has_witness(_at: Vector3, _distance: float) -> bool:
		return true
