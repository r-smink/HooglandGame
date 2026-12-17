class_name AirgunTargets
extends Node3D
## Places the cans or the rats that a mission step asks for, and takes them away again.
## Everything comes back as long as the step lasts, so a step can always be finished.

## Interiors are far above the targets.
const MAX_HEIGHT_DIFFERENCE: float = 50.0

var settings: AirGunData
var player: Player

var _spawn: Dictionary = {}
var _points: Array[Vector3] = []
var _targets: Array[AirgunTarget] = []
var _return_in: float = 0.0


## Shows what a step needs: {"kind": "can" or "rat", "at": place of the player, "points": places}. Empty clears it.
func update(wanted: Dictionary, delta: float) -> void:
	if wanted.is_empty() or not _is_player_near(wanted):
		clear()
		return
	if wanted != _spawn:
		clear()
		_place(wanted)
		return
	_targets.assign(_targets.filter(func(target: AirgunTarget) -> bool: return not target.is_queued_for_deletion()))
	if _spawn["kind"] == "can":
		_put_cans_back(delta)
	else:
		_bring_rats(delta)


func clear() -> void:
	if _spawn.is_empty():
		return
	for child in get_children():
		child.queue_free()
	_targets.clear()
	_points.clear()
	_spawn = {}


func get_targets() -> Array[AirgunTarget]:
	return _targets


## The first target on a line, or null.
func find_target(from: Vector3, direction: Vector3, length: float) -> AirgunTarget:
	var found: AirgunTarget = null
	var nearest := length
	for target in _targets:
		if not target.is_up():
			continue
		var offset := target.get_center() - from
		var along := offset.dot(direction)
		if along < 0.0 or along > nearest or (offset - direction * along).length() > target.get_radius():
			continue
		found = target
		nearest = along
	return found


## A missed shot makes the rats around it run.
func report_miss(at: Vector3) -> void:
	for target in _targets:
		var rat := target as Rat
		if rat != null and rat.global_position.distance_to(at) < settings.rat_shot_fear_distance:
			rat.scare(at)


func _is_player_near(wanted: Dictionary) -> bool:
	var offset := player.global_position - WorldPoints.resolve(wanted["at"]).origin
	return absf(offset.y) < MAX_HEIGHT_DIFFERENCE and Vector2(offset.x, offset.z).length() < settings.spawn_distance


## Waits until all the ground is there.
func _place(wanted: Dictionary) -> void:
	var points: Array[Vector3] = []
	for point: Variant in wanted["points"]:
		var ground := _find_ground(WorldPoints.resolve(point).origin)
		if not ground.is_finite():
			return
		points.append(ground)
	_spawn = wanted
	_points = points
	if wanted["kind"] == "can":
		for point in points:
			var can := TinCan.new()
			can.position = point
			can.rotation.y = randf_range(-0.3, 0.3)
			_add(can)
		return
	for point in points:
		var straw := MeshInstance3D.new()
		straw.mesh = load("res://airgun/meshes/straw.res")
		straw.position = point
		straw.rotation.y = point.x * 1.7
		add_child(straw)
	for i in settings.rats_at_once:
		_add_rat(i % points.size(), 0.4 + i * 0.5)


func _add(target: AirgunTarget) -> void:
	target.settings = settings
	add_child(target)
	_targets.append(target)


func _add_rat(hide_index: int, seconds: float) -> void:
	var rat := Rat.new()
	rat.setup(_points, hide_index, seconds)
	rat.player = player
	_add(rat)


func _find_ground(at: Vector3) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.5, at + Vector3.DOWN * 2.0, PhysicsLayers.WORLD)
	var found := get_world_3d().direct_space_state.intersect_ray(query)
	return found["position"] if not found.is_empty() else Vector3.INF


func _put_cans_back(delta: float) -> void:
	if _targets.any(func(target: AirgunTarget) -> bool: return target.is_up()):
		_return_in = settings.can_return_seconds
		return
	_return_in -= delta
	if _return_in <= 0.0:
		for target in _targets:
			(target as TinCan).put_back()


func _bring_rats(delta: float) -> void:
	if _targets.size() >= settings.rats_at_once:
		_return_in = settings.rat_return_seconds
		return
	_return_in -= delta
	if _return_in > 0.0:
		return
	_return_in = settings.rat_return_seconds
	var farthest := 0
	for index in _points.size():
		if _points[index].distance_to(player.global_position) > _points[farthest].distance_to(player.global_position):
			farthest = index
	_add_rat([farthest, randi() % _points.size()].pick_random(), 0.3)
