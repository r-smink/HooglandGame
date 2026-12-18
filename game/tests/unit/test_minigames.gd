extends GutTest
## The minigame host and the shared timing bar.

var _events: Array[Dictionary] = []


func before_each() -> void:
	_events.clear()
	EventBus.game_event.connect(_on_event)


func after_each() -> void:
	EventBus.game_event.disconnect(_on_event)


func _on_event(event: StringName, data: Dictionary) -> void:
	_events.append({"event": event, "data": data})


func test_unknown_game_is_not_created() -> void:
	var host: MinigameHost = autofree(MinigameHost.new())
	add_child(host)
	assert_false(Minigame.exists(&"no_such_game"))
	assert_false(host.play(&"no_such_game"))


func test_a_won_game_sends_the_event_and_closes() -> void:
	var host: MinigameHost = add_child_autofree(MinigameHost.new())
	var results: Array[bool] = []
	assert_true(host.play(&"timing_bar", {"hits": 1, "seed": 3}, func(won: bool) -> void: results.append(won)))
	assert_true(host.is_playing())
	assert_false(host.play(&"timing_bar"), "one game at a time")
	var game: Minigame = host.get_child(0).get_child(0)
	game.set("marker", float(game.get("zone_start")) + 0.01)
	game.call("press")
	assert_false(host.is_playing())
	assert_eq(results, [true] as Array[bool])
	assert_eq(_events.back(), {"event": &"minigame_won", "data": {"game": "timing_bar"}})


func test_too_many_misses_loses() -> void:
	var host: MinigameHost = add_child_autofree(MinigameHost.new())
	host.play(&"timing_bar", {"misses": 0, "seed": 3})
	var game: Minigame = host.get_child(0).get_child(0)
	var start: float = game.get("zone_start")
	game.set("marker", 0.0 if start > 0.2 else 0.99)
	game.call("press")
	assert_false(host.is_playing())
	assert_eq(_events.back()["event"], &"minigame_lost")
