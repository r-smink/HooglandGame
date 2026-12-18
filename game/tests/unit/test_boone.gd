extends GutTest
## Checks the size, the cost and the animation of the farmer model, the body of Henk.

const BOONE: PackedScene = preload("res://characters/boone.tscn")
const STEP: float = 1.0 / 60.0

var _boone: Boone


func before_each() -> void:
	_boone = BOONE.instantiate()
	add_child_autofree(_boone)


func _animate(seconds: float, speed: float, vertical_speed: float = 0.0, on_floor: bool = true) -> void:
	for i in roundi(seconds / STEP):
		_boone.update_motion(speed, vertical_speed, on_floor, STEP)


func _meshes() -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	for node in _boone.find_children("*", "MeshInstance3D", true, false):
		result.append(node as MeshInstance3D)
	return result


func _bounds() -> AABB:
	var bounds := AABB()
	for visual in _meshes():
		var part := visual.global_transform * visual.get_aabb()
		bounds = part if bounds.size == Vector3.ZERO else bounds.merge(part)
	return bounds


func _foot(side: String) -> Node3D:
	return _boone.find_child("Foot" + side, true, false) as Node3D


func test_stands_on_the_ground_at_the_right_height() -> void:
	_animate(0.5, 0.0)
	assert_almost_eq(_bounds().position.y, 0.0, 0.01, "soles")
	assert_almost_eq(_bounds().end.y, 1.95, 0.015, "hat")


func test_is_cheap_to_draw() -> void:
	var indices := 0
	var materials: Dictionary[Material, bool] = {}
	for visual in _meshes():
		indices += (visual.mesh as ArrayMesh).surface_get_array_index_len(0)
		materials[visual.mesh.surface_get_material(0)] = true
	assert_lt(indices / 3.0, 12000.0)
	assert_eq(materials.size(), 1)


func test_planted_feet_do_not_slide(speed: float = use_parameters([1.4, 3.2, 5.0, 7.0])) -> void:
	_animate(2.0, speed)
	var worst := 0.0
	var planted := 0
	for i in 240:
		var before: Array[Transform3D] = [_foot("Right").global_transform, _foot("Left").global_transform]
		_boone.update_motion(speed, 0.0, true, STEP)
		var after: Array[Transform3D] = [_foot("Right").global_transform, _foot("Left").global_transform]
		for j in 2:
			# The ball of the foot, on the ground in both frames.
			var ball := Vector3(0, -Boone.ANKLE_HEIGHT, -0.085)
			var start := before[j] * ball
			var end := after[j] * ball
			if absf(start.y) < 0.004 and absf(end.y) < 0.004:
				planted += 1
				worst = maxf(worst, absf(end.z - start.z - speed * STEP))
	assert_gt(planted, 20, "feet touch the ground")
	assert_lt(worst, 0.003, "slide per step in meters")


func test_feet_stay_above_the_ground(speed: float = use_parameters([1.4, 3.2, 7.0])) -> void:
	_animate(1.0, speed)
	for i in 120:
		_boone.update_motion(speed, 0.0, true, STEP)
		for side: String in ["Right", "Left"]:
			for point: Vector3 in [Vector3(0, -Boone.ANKLE_HEIGHT, -0.085), Vector3(0, -Boone.ANKLE_HEIGHT, 0.085)]:
				if (_foot(side).global_transform * point).y < -0.015:
					fail_test("foot below the ground at %.1f m/s" % speed)
					return
	pass_test("feet stay up")


func test_runs_with_bent_elbows() -> void:
	var forearm := _boone.find_child("ForearmRight", true, false) as Node3D
	_animate(1.0, 0.0)
	assert_lt(forearm.rotation.x, 0.3, "idle")
	_animate(1.5, 7.0)
	assert_gt(forearm.rotation.x, 1.0, "run")


func test_lifts_the_feet_in_the_air_and_lands_again() -> void:
	_animate(0.5, 0.0)
	_animate(0.5, 0.0, 4.0, false)
	assert_gt(_foot("Right").global_position.y, 0.3, "jump pose")
	_animate(0.5, 0.0, -6.0, false)
	_animate(1.0, 0.0)
	assert_almost_eq(_foot("Right").global_position.y, Boone.ANKLE_HEIGHT, 0.01, "standing again")


func test_changes_pose_smoothly() -> void:
	_animate(1.0, 7.0)
	var arm := _boone.find_child("ArmLeft", true, false) as Node3D
	var before := arm.quaternion
	_boone.update_motion(7.0, 5.0, false, STEP)
	assert_lt(before.angle_to(arm.quaternion), 0.35)
