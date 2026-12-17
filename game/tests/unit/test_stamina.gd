extends GutTest

var _data: PlayerData
var _stamina: Stamina


func before_each() -> void:
	_data = PlayerData.new()
	_stamina = Stamina.new(_data)


func test_starts_full() -> void:
	assert_eq(_stamina.get_ratio(), 1.0)


func test_drains_while_sprinting() -> void:
	assert_true(_stamina.update(1.0, true))
	assert_almost_eq(_stamina.current, _data.stamina_capacity - _data.stamina_drain_rate, 0.001)


func test_exhaustion_blocks_sprint_until_restart_ratio() -> void:
	_stamina.update(1000.0, true)
	assert_true(_stamina.is_exhausted)
	assert_false(_stamina.update(0.01, true))
	for i in 100:
		_stamina.update(0.1, false)
	assert_true(_stamina.update(0.01, true))


func test_recovery_waits_for_delay() -> void:
	_stamina.update(1.0, true)
	var after_sprint := _stamina.current
	_stamina.update(_data.stamina_recovery_delay * 0.5, false)
	assert_eq(_stamina.current, after_sprint)
	_stamina.update(_data.stamina_recovery_delay, false)
	assert_gt(_stamina.current, after_sprint)
