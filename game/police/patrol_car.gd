class_name PatrolCar
extends TrafficCar
## The one police car of the village: white with red and blue diagonal stripes and a blue light bar. It drives like the
## traffic, but goes where the police sends it, and with the lights on it hurries and does not wait.
## It is never knocked loose, so for everything else it is as heavy as a house.

signal arrived

const TYPE: CarType = preload("res://police/patrol_type.tres")
const BODY_MATERIAL: Material = preload("res://traffic/car_material.tres")
const GLASS_MATERIAL: Material = preload("res://traffic/glass_material.tres")
const BLUE := Color("1f4f9e")
const RED := Color("e8442e")
const TEXT_BLUE := Color("16306b")
const LENS := Color(0.12, 0.3, 0.85)
## The striping on the sides, in meters: heights, the first stripe and the place of the word.
const STRIPES_LOW: float = 0.3
const STRIPES_HIGH: float = 0.94
const STRIPES_FROM: float = -0.58
const STRIPE_WIDTH: float = 0.17
const STRIPE_PITCH: float = 0.36
const RED_STRIPES: int = 3
const BLUE_STRIPES: int = 3
const TEXT_AT: float = 0.66
const SEARCH_STEPS: int = 14
const TURN_SECONDS: float = 1.6
## Seconds that a turn costs, for choosing between turning and driving around.
const TURN_COST: float = 7.0
const OVERTAKE_SIDE: float = 2.9
const OVERTAKE_REACH: float = 16.0
const FLASH_RATE: float = 5.0
const SIREN_DB: float = -17.0
const MIX_RATE: int = 22050

static var _siren_sound: AudioStreamWAV = null

var police_data: PoliceData
## 0 on patrol, 1 to 3 with lights and siren.
var hurry: int = 0
## Brakes until the car stands still.
var halt: bool = false
## The person or vehicle that is followed. The car stays behind it.
var quarry: Node3D = null
## Stands still next to or on the road, off its lane.
var is_standing: bool = false

var _goal: LaneGraph.Way = null
var _goal_place: float = 0.0
## The ways to the goal that are not in the route yet.
var _path: Array[LaneGraph.Way] = []
var _search: LaneRoute = null
var _back: LaneGraph.Way = null
var _turn_path: Array[LaneGraph.Way] = []
var _wants_turn: bool = false
var _glide: float = 1.0
var _glide_from: Transform3D
var _glide_to: Transform3D
var _stand_way: LaneGraph.Way = null
var _stand_place: float = 0.0
## To the left of the lane, to pass slower traffic in a hurry.
var _pass: float = 0.0
var _has_alarm: bool = false
var _flash: float = 0.0
var _lenses: Array[StandardMaterial3D] = []
var _lamp: OmniLight3D
var _siren: AudioStreamPlayer3D = null


func start(owner_traffic: Traffic, data_of_police: PoliceData) -> void:
	traffic = owner_traffic
	police_data = data_of_police
	_search = LaneRoute.new(traffic.graph)
	# The shape is only for this car, so the mesh is made here and not saved with the traffic.
	type = TYPE
	paint = type.colors[0]
	half = type.get_size() * 0.5
	mass = type.vehicle.mass
	_collider.shape = type.create_shape()
	_mesh.mesh = CarBuilder.build_all(type, BODY_MATERIAL, GLASS_MATERIAL)["drive"]
	_mesh.set_instance_shader_parameter(&"paint", Color(paint, 1.0))
	_build_look()


func _exit_tree() -> void:
	leave_road()


func is_on_road() -> bool:
	return state == State.DRIVING and not route.is_empty()


func is_gliding() -> bool:
	return _glide < 1.0


func has_goal() -> bool:
	return _goal != null


## Busy with a search or a turn. A new goal now would start that all over.
func is_planning() -> bool:
	return _search.is_busy or _wants_turn or _glide < 1.0


## Puts the car on a lane, driving. Returns false when there is no lane near that spot.
func place_at(at: Vector2, reach: float = 90.0, heading: Vector2 = Vector2.ZERO) -> bool:
	var found := find_lane(at, reach, heading)
	if found.is_empty():
		return false
	_stop_plans()
	is_standing = false
	_glide = 1.0
	start_driving(found[0], found[1])
	return true


## The lane and the distance along it that are closest to a position: [way, place], or empty.
func find_lane(at: Vector2, reach: float, heading: Vector2) -> Array:
	var best: Array = []
	var best_score := reach
	for id in traffic.graph.get_lanes_near(at, reach):
		var way := traffic.graph.get_way(id)
		var along := clampf(way.project(at), minf(4.0, way.length * 0.5), maxf(way.length - 4.0, way.length * 0.5))
		var pose := way.sample(along)
		var score := at.distance_to(Vector2(pose.x, pose.y)) - 2.0 * heading.dot(Vector2(pose.z, pose.w))
		if score < best_score:
			best_score = score
			best = [way, along]
	return best


# --- Where to go ----------------------------------------------------------------------------

## Drives to a place on a lane and stops there. Without a goal the car just drives around.
func go_to(goal: LaneGraph.Way, goal_place: float) -> void:
	if not is_on_road():
		return
	_goal = goal
	_goal_place = goal_place
	_wants_turn = false
	if goal == route[0] and goal_place > place - 1.0:
		_search.stop()
		_path.clear()
		_trim_route()
		return
	var pace := maxf(route[0].speed, 5.0)
	var starts: Dictionary[int, float] = {route[0].id: (route[0].length - place) / pace}
	_back = null
	var opposite := _find_opposite()
	if not opposite.is_empty():
		_back = opposite[0]
		if _back == goal and goal_place > float(opposite[1]):
			_search.stop()
			_turn_path = [_back]
			_wants_turn = true
			return
		starts[_back.id] = TURN_COST + (_back.length - float(opposite[1])) / pace
	_search.slowest = police_data.hurry_floor if hurry > 0 else 0.0
	_search.start(starts, goal.id)


func clear_goal() -> void:
	_stop_plans()
	if is_on_road():
		_trim_route()


func _stop_plans() -> void:
	_goal = null
	_path.clear()
	_wants_turn = false
	if _search != null:
		_search.stop()


## Meters along the route to the goal, INF when the goal is further than the car has planned.
func get_goal_distance() -> float:
	if _goal == null or route.is_empty():
		return INF
	var ahead := -place
	for way in route:
		if way == _goal and ahead + _goal_place > -2.0:
			return ahead + _goal_place
		ahead += way.length
	return INF


func _apply_search() -> void:
	if not _search.is_found:
		_goal = null
		return
	var found := _search.path
	var index := found.find(route[0])
	if index >= 0 and (index > 0 or found[0] != _back):
		_path = found.slice(index + 1)
		_trim_route()
	elif found[0] == _back:
		_turn_path = found.duplicate()
		_wants_turn = true
	else:
		# The car drove on during the search.
		go_to(_goal, _goal_place)


## Forgets everything after the current lane and plans again.
func _trim_route() -> void:
	var way := route[0]
	var at := place
	leave_road()
	route = [way]
	place = at
	way.cars.append(self)
	_plan_route()


func _plan_route() -> void:
	var ahead := -place
	for way in route:
		ahead += way.length
	while ahead < PLAN_DISTANCE or route.size() < 3:
		var last := route[-1]
		var next: LaneGraph.Way = null
		if not _path.is_empty():
			if last.next.has(_path[0].id):
				next = _path.pop_front()
			else:
				_path.clear()
		if next == null:
			if last.next.is_empty():
				return
			next = traffic.graph.get_way(last.next[0] if last.next.size() == 1 else _choose(last))
		route.append(next)
		ahead += next.length


## Without a goal: stays in the village and away from roads that leave the map.
func _choose(lane: LaneGraph.Way) -> int:
	var best := lane.next[0]
	var best_score := -INF
	var here := lane.points[-1].length()
	for id in lane.next:
		var target := traffic.graph.get_way(traffic.graph.get_way(id).next[0])
		var score := traffic.random.randf()
		if target.next.is_empty() or target.flags & LaneGraph.EXIT != 0:
			score -= 10.0
		var there := target.points[-1].length()
		if there > police_data.patrol_radius:
			score -= (there - here) * 0.05
		if score > best_score:
			best_score = score
			best = id
	return best


## A lane in the other direction next to the car, as [way, place], or empty.
func _find_opposite() -> Array:
	if route[0].is_link:
		return []
	var at := get_flat_position()
	var heading := Vector2(-global_basis.z.x, -global_basis.z.z)
	var best: Array = []
	var nearest := 9.0
	for id in traffic.graph.get_lanes_near(at, 9.0):
		var way := traffic.graph.get_way(id)
		if way == route[0] or way.length < 12.0:
			continue
		var along := way.project(at)
		if along < 4.0 or along > way.length - 4.0:
			continue
		var pose := way.sample(along)
		var distance := at.distance_to(Vector2(pose.x, pose.y))
		if distance < nearest and heading.dot(Vector2(pose.z, pose.w)) < -0.7:
			nearest = distance
			best = [way, along]
	return best


# --- Driving --------------------------------------------------------------------------------

func update(delta: float) -> void:
	_show_alarm(delta)
	if _glide < 1.0:
		_do_glide(delta)
		return
	if not is_on_road():
		return
	if _search.is_busy and _search.step(SEARCH_STEPS):
		_apply_search()
	if _wants_turn and speed < 1.5:
		_turn_around()
		return
	if not _can_go_on():
		_turn_or_jump()
		return
	var before := speed
	steps += 1
	_drive(delta)
	if state != State.DRIVING or route.is_empty():
		return
	if hurry > 0 and speed > before:
		speed += (speed - before) * (police_data.acceleration_factor - 1.0)
	if _goal != null and speed < 0.4 and get_goal_distance() < 2.5:
		_goal = null
		arrived.emit()


func _can_go_on() -> bool:
	var ahead := -place
	for way in route:
		ahead += way.length
	return ahead > 14.0 or not route[-1].next.is_empty()


## At the end of a road that leaves the map.
func _turn_or_jump() -> void:
	var opposite := _find_opposite()
	if not opposite.is_empty():
		_turn_path = [opposite[0]]
		_turn_around()
	elif not place_at(Vector2.ZERO, police_data.patrol_radius):
		speed = 0.0


func _turn_around() -> void:
	_wants_turn = false
	var opposite := _find_opposite()
	if opposite.is_empty() or opposite[0] != _turn_path[0]:
		if _goal != null:
			go_to(_goal, _goal_place)
		return
	_path = _turn_path.slice(1)
	_glide_onto(opposite[0], opposite[1])


## Moves the car onto a lane in a smooth turn. It drives on from there.
func _glide_onto(way: LaneGraph.Way, at: float) -> void:
	_glide_from = global_transform
	leave_road()
	_side = 0.0
	_rear_side = 0.0
	_side_goal = 0.0
	_slip = Vector2.ZERO
	_slip_yaw = 0.0
	_pass = 0.0
	speed = 0.0
	state = State.DRIVING
	is_standing = false
	_enter_road(way, at)
	_place_on_road(0.0)
	_glide_to = global_transform
	global_transform = _glide_from
	_glide = 0.0


func _do_glide(delta: float) -> void:
	_glide = minf(_glide + delta / TURN_SECONDS, 1.0)
	global_transform = _glide_from.interpolate_with(_glide_to, smoothstep(0.0, 1.0, _glide))
	_show_motion(0.0, false)


## Leaves the lane and stands at the side of the road, or right where it is.
func stand(at_roadside: bool) -> void:
	if not is_on_road():
		return
	_stop_plans()
	_stand_way = route[0]
	_stand_place = place
	var here := global_transform
	leave_road()
	state = State.STOPPED
	speed = 0.0
	halt = false
	is_standing = true
	if at_roadside:
		_glide_from = here
		_glide_to = here.translated_local(Vector3(police_data.roadside, 0.0, -1.5))
		_glide = 0.0
	_show_motion(0.0, false)


## Back onto the lane where the car stood.
func drive_on() -> void:
	if not is_standing:
		return
	var found := find_lane(get_flat_position(), 12.0, Vector2(-global_basis.z.x, -global_basis.z.z))
	if found.is_empty():
		found = [_stand_way, _stand_place]
	var way: LaneGraph.Way = found[0]
	_glide_onto(way, minf(float(found[1]) + 2.0, way.length))


func _get_road_speed() -> float:
	var wanted := super() if hurry == 0 else _get_hurry_speed()
	if _goal != null:
		wanted = minf(wanted, _get_speed_before(get_goal_distance() - 0.5, 0.0))
	if quarry != null and is_instance_valid(quarry):
		wanted = minf(wanted, _get_quarry_speed())
	return 0.0 if halt or _wants_turn else wanted


func _get_quarry_speed() -> float:
	var to := quarry.global_position - global_position
	to.y = 0.0
	var ahead := -global_basis.z
	if to.length() > 90.0 or to.normalized().dot(ahead) < 0.5:
		return INF
	var pace := maxf(_get_body_velocity(quarry).dot(ahead), 0.0)
	var room := to.length() - police_data.follow_gap
	return sqrt(pace * pace + 2.0 * police_data.follow_braking * room) if room > 0.0 else 0.0


func _get_hurry_speed() -> float:
	var way := route[0]
	var wanted := _hurry_up(way.get_limit(place), way.speed)
	var ahead := way.length - place
	for i in range(1, mini(route.size(), 4)):
		wanted = minf(wanted, _get_speed_before(ahead, _hurry_up(route[i].limits[0], route[i].speed)))
		ahead += route[i].length
	return wanted


## The speed with lights and siren, for the normal speed at a place and the limit of that road.
func _hurry_up(normal: float, limit: float) -> float:
	var factor := police_data.speed_factor[hurry - 1]
	if normal < limit - 0.05:
		# A bend.
		return normal * factor
	return minf(maxf(limit, police_data.hurry_floor) * factor, police_data.top_speed[hurry - 1])


## With the lights on the car passes slower traffic on the left.
func _get_leader_speed() -> float:
	var wanted := super()
	var is_passing := false
	if hurry > 0 and _leader != null and wanted < _get_road_speed():
		var room := _leader.get_flat_position().distance_to(get_flat_position())
		is_passing = room < OVERTAKE_REACH + speed
	_pass = move_toward(_pass, OVERTAKE_SIDE if is_passing else 0.0, 0.05)
	return INF if _pass > OVERTAKE_SIDE * 0.6 else wanted


## Nobody goes first when the siren is on.
func _get_junction_speed(delta: float) -> float:
	return INF if hurry > 0 else super(delta)


func _place_on_road(distance: float) -> void:
	super(distance)
	if _pass > 0.0:
		global_position -= global_basis.x * _pass


# --- Lights, siren and paint ----------------------------------------------------------------

func set_alarm(is_on: bool) -> void:
	if is_on == _has_alarm:
		return
	_has_alarm = is_on
	_lamp.visible = is_on
	if not is_on:
		for lens in _lenses:
			lens.emission_energy_multiplier = 0.0
	if _siren != null:
		if is_on:
			_siren.play()
		else:
			_siren.stop()


func has_alarm() -> bool:
	return _has_alarm


## The siren stops when Robert steps out, the lights stay on.
func set_siren(is_on: bool) -> void:
	if _siren != null and _has_alarm and is_on != _siren.playing:
		if is_on:
			_siren.play()
		else:
			_siren.stop()


func _show_alarm(delta: float) -> void:
	if not _has_alarm:
		return
	_flash += delta * FLASH_RATE
	var is_left := int(_flash) % 2 == 0
	for i in _lenses.size():
		_lenses[i].emission_energy_multiplier = 3.5 if (i % 2 == 0) == is_left else 0.0
	_lamp.light_energy = 2.5 if is_left else 1.6


func _build_look() -> void:
	var size := type.get_size()
	var side_at := size.x * 0.5 + 0.005
	var middle := (STRIPES_HIGH + STRIPES_LOW) * 0.5
	var slant := STRIPES_HIGH - middle
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		var x := side * side_at
		# Diagonal stripes that lean forward: red above, blue below.
		for i in RED_STRIPES:
			var z := STRIPES_FROM + i * STRIPE_PITCH
			_add_quad(tool, RED, Vector3(side, 0.0, 0.0), [Vector3(x, middle, z), Vector3(x, middle, z + STRIPE_WIDTH),
					Vector3(x, STRIPES_HIGH, z + STRIPE_WIDTH - slant), Vector3(x, STRIPES_HIGH, z - slant)])
		for i in BLUE_STRIPES:
			var z := STRIPES_FROM + i * STRIPE_PITCH
			_add_quad(tool, BLUE, Vector3(side, 0.0, 0.0), [Vector3(x, STRIPES_LOW, z + slant),
					Vector3(x, STRIPES_LOW, z + slant + STRIPE_WIDTH), Vector3(x, middle, z + STRIPE_WIDTH), Vector3(x, middle, z)])
		var text := _add_text(Vector3(side * (side_at + 0.004), 0.8, TEXT_AT), 64)
		text.rotation.y = side * PI * 0.5
		# A small V on the bonnet.
		_add_quad(tool, RED, Vector3.UP, [_on_bonnet(side * 0.04, 0.1), _on_bonnet(side * 0.2, 0.1),
				_on_bonnet(side * 0.62, 0.52), _on_bonnet(side * 0.46, 0.52)])
		_add_quad(tool, BLUE, Vector3.UP, [_on_bonnet(side * 0.32, 0.1), _on_bonnet(side * 0.48, 0.1),
				_on_bonnet(side * 0.76, 0.38), _on_bonnet(side * 0.6, 0.38)])
	var paint_material := StandardMaterial3D.new()
	paint_material.vertex_color_use_as_albedo = true
	paint_material.vertex_color_is_srgb = true
	paint_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint_material.roughness = 0.45
	tool.set_material(paint_material)
	var stripes := MeshInstance3D.new()
	stripes.mesh = tool.commit()
	stripes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(stripes)
	var bonnet := _add_text(_on_bonnet(0.0, 0.78) + Vector3.UP * 0.004, 40)
	var up := (_on_bonnet(0.0, 1.0) - _on_bonnet(0.0, 0.0)).normalized()
	bonnet.basis = Basis(Vector3.LEFT, up, Vector3.LEFT.cross(up))
	# A low flat light bar, and two small flashers in the grille. All blue.
	var bar := Vector3(0.0, size.y + 0.035, 0.05)
	_add_box(bar, Vector3(1.16, 0.05, 0.3), Color(0.1, 0.1, 0.11))
	_add_box(bar + Vector3(0.0, 0.05, 0.0), Vector3(0.2, 0.06, 0.28), Color(0.75, 0.77, 0.8))
	var front := -size.z * 0.5 - 0.025
	for side: float in [-1.0, 1.0]:
		_lenses.append(_add_box(bar + Vector3(side * 0.34, 0.05, 0.0), Vector3(0.46, 0.07, 0.28), LENS))
	for side: float in [-1.0, 1.0]:
		_lenses.append(_add_box(Vector3(side * 0.2, type.nose - 0.17, front), Vector3(0.11, 0.06, 0.03), LENS))
	for lens in _lenses:
		lens.emission_enabled = true
		lens.emission = Color(0.15, 0.4, 1.0)
		lens.emission_energy_multiplier = 0.0
	_lamp = OmniLight3D.new()
	_lamp.position = bar + Vector3.UP * 0.5
	_lamp.light_color = Color(0.2, 0.4, 1.0)
	_lamp.omni_range = 16.0
	_lamp.light_energy = 2.5
	_lamp.shadow_enabled = false
	_lamp.hide()
	add_child(_lamp)
	# Without sound nobody hears it, and the engine reports a leak if the game quits while it plays.
	if AudioServer.get_driver_name() == "Dummy":
		return
	_siren = AudioStreamPlayer3D.new()
	_siren.stream = get_siren_sound()
	_siren.volume_db = SIREN_DB
	_siren.unit_size = 9.0
	_siren.max_distance = 170.0
	_siren.position = bar
	add_child(_siren)


## A place just above the bonnet: `along` is 0 at the nose and 1 at the windscreen.
func _on_bonnet(x: float, along: float) -> Vector3:
	var nose := -type.get_size().z * 0.5 + 0.12
	return Vector3(x, lerpf(type.nose, type.waist, along) + 0.006, lerpf(nose, type.windscreen.x, along))


static func _add_quad(tool: SurfaceTool, color: Color, normal: Vector3, corners: Array[Vector3]) -> void:
	tool.set_color(color)
	tool.set_normal(normal)
	for i: int in [0, 1, 2, 0, 2, 3]:
		tool.add_vertex(corners[i])


func _add_box(at: Vector3, size: Vector3, color: Color) -> StandardMaterial3D:
	var box := BoxMesh.new()
	box.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.5
	box.material = material
	var part := MeshInstance3D.new()
	part.mesh = box
	part.position = at
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	return material


func _add_text(at: Vector3, font_size: int) -> Label3D:
	var text := Label3D.new()
	text.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	text.text = "POLITIE"
	text.font_size = font_size
	text.pixel_size = 0.002
	text.outline_size = 0
	text.shaded = true
	text.double_sided = false
	text.modulate = TEXT_BLUE
	text.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	text.position = at
	add_child(text)
	return text


## Two tones in turn, soft and round.
static func get_siren_sound() -> AudioStreamWAV:
	if _siren_sound != null:
		return _siren_sound
	var tone_seconds := 0.62
	var per_tone := int(tone_seconds * MIX_RATE)
	var bytes := PackedByteArray()
	bytes.resize(per_tone * 4)
	var phase := 0.0
	for i in per_tone * 2:
		var pitch := 660.0 if i < per_tone else 495.0
		phase += TAU * pitch / MIX_RATE
		var edge := minf(minf(i % per_tone, per_tone - i % per_tone) / 300.0, 1.0)
		var value := (sin(phase) + 0.28 * sin(phase * 2.0) + 0.12 * sin(phase * 3.0)) * 0.6
		bytes.encode_s16(i * 2, int(clampf(value * (0.75 + 0.25 * edge), -1.0, 1.0) * 26000.0))
	_siren_sound = AudioStreamWAV.new()
	_siren_sound.format = AudioStreamWAV.FORMAT_16_BITS
	_siren_sound.mix_rate = MIX_RATE
	_siren_sound.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_siren_sound.loop_end = per_tone * 2
	_siren_sound.data = bytes
	return _siren_sound
