class_name FestivalGrounds
extends Node3D
## The terrain of the Dorpsfeest Hoogland on the field by Park Schothorst-Noord, built from boxes, tubes and cones
## like the salmon garden. Two looks: STORM (a blown-down tent and debris) and BUILT (the whole festival: the purple
## tent with four peaks, a striped tent, the white bar tent, the chequered gates, picnic tables, party tents, food
## trucks, containers and crowd fences). Repeated parts are MultiMeshes, so the whole terrain stays cheap.
## The layout is in meters from the point fest_field: x to the east, z to the south. The points in points.json are
## the same spots, see SPOTS.

enum State { NONE, STORM, BUILT }

const FIELD_POINT: StringName = &"fest_field"
## The world points of the festival and where they are in the layout. test_festival checks that they match.
const SPOTS: Dictionary[StringName, Vector2] = {
	&"fest_field": Vector2(0, 0), &"fest_gate": Vector2(0, -32), &"fest_exit": Vector2(-41, -9),
	&"fest_tent": Vector2(0, 8), &"fest_bar": Vector2(19.5, -15.5), &"fest_stage": Vector2(0, 16),
	&"fest_tables": Vector2(2, -12), &"fest_back_fence": Vector2(0, 54),
}
const FENCE_MIN := Vector2(-38, -35)
const FENCE_MAX := Vector2(38, 57)
const FENCE_SEGMENT: float = 2.5
const FENCE_HEIGHT: float = 1.15
const GATE := Vector2(0, -35)
const GATE_WIDTH: float = 8.0
const EXIT := Vector2(-38, -9)
const EXIT_WIDTH: float = 5.0
const TENT_MIN := Vector2(-18, 5)
const TENT_MAX := Vector2(18, 23)
const TENT_WALL: float = 4.5
const TENT_DOOR: float = 8.0
const TENT_PEAK_HEIGHT: float = 7.0
const TENT_PEAKS: Array[float] = [-13.5, -4.5, 4.5, 13.5]
const STAGE_MIN := Vector2(-8, 18)
const STAGE_MAX := Vector2(8, 23)
const STAGE_HEIGHT: float = 0.6
const BAR_MIN := Vector2(22, -22)
const BAR_MAX := Vector2(34, -14)
## Where the hero orders a beer, away from fest_bar so the bar never answers the E of a mission game there.
const BAR_TAP := Vector2(19.5, -21.5)
const STRIPES_MIN := Vector2(-34, 6)
const STRIPES_MAX := Vector2(-24, 16)
const TABLE_ROWS: Array[float] = [-21, -15, -9, -3]
const TABLE_COLUMNS: Array[float] = [-16, -10, -4, 2, 8, 14]
const KENN_TABLE := Vector2(2, -15)
const TABLE_LENGTH: float = 2.2
const TABLE_TOP: float = 0.76
const TABLE_DEPTH: float = 1.9
const PARTY_TENTS: Array[Vector3] = [Vector3(-30, -26, 0), Vector3(-24, -26, 1), Vector3(30, 2, 2), Vector3(30, 8, 0),
		Vector3(-30, 30, 1), Vector3(30, 30, 2)]
## x, z, yaw in degrees, sign key.
const TRUCKS: Array[Array] = [[-14.0, 46.0, 0.0, "truck_ali"], [-28.0, 44.0, 0.0, "truck_2"], [14.0, 46.0, 0.0, "truck_3"]]
const CONTAINERS: Array[Vector3] = [Vector3(31, 46, 90), Vector3(31, 38, 90)]
const PARASOL := Vector2(0, 40)
const TAXI := Vector2(-45, -3.5)
const LIGHT_RANGE: float = 16.0
## The lamps are on from this lamp power of DayNight.
const LIGHTS_FROM: float = 0.3

const PURPLE := Color(0.5, 0.16, 0.62)
const PURPLE_DARK := Color(0.32, 0.1, 0.42)
const PINK := Color(0.82, 0.3, 0.72)
const RED := Color(0.82, 0.12, 0.12)
const WHITE := Color(0.93, 0.93, 0.92)
const YELLOW := Color(0.98, 0.78, 0.12)
const BLUE := Color(0.14, 0.36, 0.78)
const STEEL := Color(0.62, 0.64, 0.66)
const DARK := Color(0.1, 0.1, 0.12)
const WOOD := Color(0.6, 0.43, 0.25)
const WOOD_DARK := Color(0.38, 0.26, 0.15)
const CLOTH_BLUE := Color(0.12, 0.3, 0.62)
const GREEN := Color(0.2, 0.55, 0.3)
const BULB := Color(1.0, 0.82, 0.45)
const PARTY_COLORS: Array[Color] = [RED, WHITE, BLUE]
const FLAG_COLORS: Array[Color] = [Color(0.2, 0.6, 0.3), WHITE, Color(0.85, 0.2, 0.2), Color(0.2, 0.4, 0.85)]

var state: State = State.NONE
## Sign texts from festival.json, by key.
var signs: Dictionary = {}

var _materials: Dictionary[Color, StandardMaterial3D] = {}
var _props: Node3D = null
var _solid: StaticBody3D = null
var _lights: Array[OmniLight3D] = []
var _bulbs: MultiMeshInstance3D = null
var _is_snapped: bool = false
var _boxes: Dictionary[Color, Array] = {}
var _tap: Interactable = null


## The terrain as a place in the world: fest_field, turned like the layout.
static func get_place() -> Transform3D:
	var at := WorldPoints.resolve(FIELD_POINT)
	return Transform3D(Basis.IDENTITY, at.origin)


## A spot of the layout as a world position on y 0.
static func to_world(local: Vector2) -> Vector3:
	return get_place() * Vector3(local.x, 0.0, local.y)


## Which look the flags ask for.
static func get_state_for_flags() -> State:
	if GameState.has_flag(&"fest_built"):
		return State.BUILT
	if GameState.has_flag(&"fest_storm"):
		return State.STORM
	return State.NONE


func _init(look: State = State.NONE, sign_texts: Dictionary = {}) -> void:
	state = look
	signs = sign_texts


func _ready() -> void:
	global_transform = get_place()
	_props = Node3D.new()
	_props.name = "Props"
	add_child(_props)
	_solid = StaticBody3D.new()
	_solid.name = "Solid"
	_solid.collision_layer = PhysicsLayers.PROPS
	_solid.collision_mask = 0
	add_child(_solid)
	if state == State.BUILT:
		_build_festival()
	elif state == State.STORM:
		_build_storm()
	_flush_boxes()


func _physics_process(_delta: float) -> void:
	_snap_to_ground()


## The zone at the bar where the hero orders a beer, null in the storm.
func get_tap() -> Interactable:
	return _tap


## The number of collision boxes, for tests.
func get_collider_count() -> int:
	return _solid.get_child_count() if _solid != null else 0


## Lamps and the bulbs over the field, by the lamp power of DayNight.
func set_lights(power: float) -> void:
	var is_on := power >= LIGHTS_FROM
	for light in _lights:
		light.visible = is_on
	if _bulbs != null:
		_bulbs.visible = is_on


## Height of the top of the table where Kenn dances, above the ground of the terrain.
static func get_table_top() -> float:
	return TABLE_TOP


## Everything stands on y 0 until the ground below the middle is loaded.
func _snap_to_ground() -> void:
	if _is_snapped or not is_inside_tree():
		return
	var at := global_position
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 30.0, at + Vector3.DOWN * 30.0, PhysicsLayers.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		_is_snapped = true
		global_position.y = (hit["position"] as Vector3).y


func is_snapped() -> bool:
	return _is_snapped


# --- The festival ------------------------------------------------------------------------------

func _build_festival() -> void:
	_build_fences(false)
	_build_gate(GATE, GATE_WIDTH, 0.0, str(signs.get("gate", "")), 4.4)
	_build_gate(EXIT, EXIT_WIDTH, PI * 0.5, str(signs.get("exit", "")), 3.4)
	_build_big_tent()
	_build_stage()
	_build_striped_tent()
	_build_bar()
	_build_tables()
	for index in PARTY_TENTS.size():
		var tent := PARTY_TENTS[index]
		_build_party_tent(Vector2(tent.x, tent.y), PARTY_COLORS[int(tent.z) % PARTY_COLORS.size()])
	for truck: Array in TRUCKS:
		_build_truck(Vector2(float(truck[0]), float(truck[1])), deg_to_rad(float(truck[2])), str(signs.get(str(truck[3]), "")))
	for container in CONTAINERS:
		_build_container(Vector2(container.x, container.y), deg_to_rad(container.z), true)
	_build_parasol(PARASOL)
	_build_taxi(TAXI)
	_build_bulbs()
	_add_light(Vector3(0, 4.0, 12), Color(1.0, 0.6, 0.9), 2.0, 18.0)
	_add_light(Vector3(0, 3.0, 20), Color(1.0, 0.85, 0.6), 1.6, 12.0)
	_add_light(Vector3(26, 3.0, -18), BULB, 1.4, 12.0)
	_add_light(Vector3(-1, 4.0, -12), BULB, 1.5, 20.0)
	_add_light(Vector3(0, 4.5, -33), BULB, 1.2, 12.0)
	set_lights(DayNight.get_lamp_power())


## Crowd fences with blue cloth all around, with the gate in the north and the exit in the west.
## A fallen fence is the storm look: a few lie flat and nothing blocks.
func _build_fences(is_fallen: bool) -> void:
	var corners: Array[Vector2] = [FENCE_MIN, Vector2(FENCE_MAX.x, FENCE_MIN.y), FENCE_MAX, Vector2(FENCE_MIN.x, FENCE_MAX.y)]
	var frames: Array[Transform3D] = []
	var cloths: Array[Transform3D] = []
	var random := RandomNumberGenerator.new()
	random.seed = 5
	for side in 4:
		var from := corners[side]
		var to := corners[(side + 1) % 4]
		var gaps: Array[Vector2] = []
		if side == 0:
			gaps.append(Vector2(GATE.x - GATE_WIDTH * 0.5 - 0.6, GATE.x + GATE_WIDTH * 0.5 + 0.6))
		if side == 3:
			gaps.append(Vector2(EXIT.y - EXIT_WIDTH * 0.5 - 0.6, EXIT.y + EXIT_WIDTH * 0.5 + 0.6))
		var length := from.distance_to(to)
		var direction := (to - from) / length
		var yaw := atan2(-direction.y, direction.x)
		var count := floori(length / FENCE_SEGMENT)
		var run_start := -1.0
		for index in count:
			var middle := from + direction * (index + 0.5) * FENCE_SEGMENT
			var along := middle.x if side % 2 == 0 else middle.y
			var is_gap := gaps.any(func(gap: Vector2) -> bool: return along > gap.x and along < gap.y)
			if is_fallen and random.randf() < 0.55:
				is_gap = true
				if random.randf() < 0.5:
					var lying := Transform3D(Basis(Vector3.UP, yaw + random.randf_range(-0.8, 0.8)) * Basis(Vector3.RIGHT, -PI * 0.5),
							Vector3(middle.x + random.randf_range(-2, 2), 0.05, middle.y + random.randf_range(-2, 2)))
					frames.append(lying)
					cloths.append(lying.translated_local(Vector3(0, 0, 0.03)))
			if is_gap:
				if run_start >= 0.0:
					_add_fence_collider(from, direction, run_start, index * FENCE_SEGMENT)
					run_start = -1.0
				continue
			if run_start < 0.0:
				run_start = index * FENCE_SEGMENT
			var standing := Transform3D(Basis(Vector3.UP, yaw), Vector3(middle.x, FENCE_HEIGHT * 0.5, middle.y))
			frames.append(standing)
			cloths.append(standing.translated_local(Vector3(0, -0.05, -0.04)))
		if run_start >= 0.0:
			_add_fence_collider(from, direction, run_start, count * FENCE_SEGMENT)
	_add_multimesh(_box_mesh(Vector3(FENCE_SEGMENT - 0.08, FENCE_HEIGHT, 0.05), STEEL), frames)
	_add_multimesh(_box_mesh(Vector3(FENCE_SEGMENT - 0.12, FENCE_HEIGHT - 0.25, 0.02), CLOTH_BLUE), cloths)


func _add_fence_collider(from: Vector2, direction: Vector2, start: float, end: float) -> void:
	var middle := from + direction * (start + end) * 0.5
	var size := Vector3(end - start, FENCE_HEIGHT + 0.3, 0.3)
	_add_collider(Vector3(middle.x, size.y * 0.5, middle.y), size, atan2(-direction.y, direction.x))


## Two red and white chequered towers with a red banner between them.
func _build_gate(at: Vector2, width: float, yaw: float, text: String, height: float) -> void:
	var turn := Basis(Vector3.UP, yaw)
	var reds: Array[Transform3D] = []
	var whites: Array[Transform3D] = []
	var cube := 0.5
	for side: float in [-1.0, 1.0]:
		var tower := Vector3(at.x, 0, at.y) + turn * Vector3(side * (width * 0.5 + cube), 0, 0)
		for layer in roundi(height / cube):
			for column in 2:
				for row in 2:
					var offset := turn * Vector3((column - 0.5) * cube, (layer + 0.5) * cube, (row - 0.5) * cube)
					var place := Transform3D(turn, tower + offset)
					if (layer + column + row) % 2 == 0:
						reds.append(place)
					else:
						whites.append(place)
		_add_collider(tower + Vector3(0, height * 0.5, 0), Vector3(cube * 2.0, height, cube * 2.0), yaw)
	var cube_mesh := Vector3.ONE * cube
	_add_multimesh(_box_mesh(cube_mesh, RED), reds)
	_add_multimesh(_box_mesh(cube_mesh, WHITE), whites)
	var banner := Vector3(at.x, height - 0.55, at.y)
	_add_box(banner, Vector3(width + cube * 2.0, 0.9, 0.12), RED, yaw)
	if not text.is_empty():
		for facing: float in [0.0, PI]:
			_add_label(banner + turn * Basis(Vector3.UP, facing) * Vector3(0, 0, 0.08), text, yaw + facing, 0.62, WHITE)


## The big purple circus tent: walls with a door in the north and four peaks with a flag on top.
func _build_big_tent() -> void:
	var width := TENT_MAX.x - TENT_MIN.x
	var depth := TENT_MAX.y - TENT_MIN.y
	var middle := (TENT_MIN + TENT_MAX) * 0.5
	var wall := 0.15
	var door_side := (width - TENT_DOOR) * 0.5
	# North wall in two parts beside the door, with a piece above it.
	for side: float in [-1.0, 1.0]:
		var center := Vector3(side * (TENT_DOOR * 0.5 + door_side * 0.5), TENT_WALL * 0.5, TENT_MIN.y)
		_add_box(center, Vector3(door_side, TENT_WALL, wall), PURPLE_DARK, 0.0)
		_add_collider(center, Vector3(door_side, TENT_WALL, 0.4), 0.0)
	_add_box(Vector3(0, TENT_WALL - 0.6, TENT_MIN.y), Vector3(TENT_DOOR, 1.2, wall), PURPLE_DARK, 0.0)
	_add_box(Vector3(middle.x, TENT_WALL * 0.5, TENT_MAX.y), Vector3(width, TENT_WALL, wall), PURPLE_DARK, 0.0)
	_add_collider(Vector3(middle.x, TENT_WALL * 0.5, TENT_MAX.y), Vector3(width, TENT_WALL, 0.4), 0.0)
	for side: float in [TENT_MIN.x, TENT_MAX.x]:
		_add_box(Vector3(side, TENT_WALL * 0.5, middle.y), Vector3(wall, TENT_WALL, depth), PURPLE_DARK, 0.0)
		_add_collider(Vector3(side, TENT_WALL * 0.5, middle.y), Vector3(0.4, TENT_WALL, depth), 0.0)
	# A pink band under the roof all around.
	_add_box(Vector3(middle.x, TENT_WALL - 0.2, TENT_MIN.y - 0.1), Vector3(width + 0.4, 0.4, 0.06), PINK, 0.0)
	_add_box(Vector3(middle.x, TENT_WALL - 0.2, TENT_MAX.y + 0.1), Vector3(width + 0.4, 0.4, 0.06), PINK, 0.0)
	for index in TENT_PEAKS.size():
		var x := TENT_PEAKS[index]
		var base := Vector3(x, TENT_WALL, middle.y)
		_add_cone(base, 0.12, 1.0, TENT_PEAK_HEIGHT - TENT_WALL + 2.5, PURPLE, Vector3(5.4, 1, depth * 0.5 + 0.9))
		# The king pole, inside, and the flag on top.
		_add_tube(Vector3(x, 0, middle.y), Vector3(x, TENT_PEAK_HEIGHT + 3.6, middle.y), 0.09, STEEL)
		_add_collider(Vector3(x, 1.5, middle.y), Vector3(0.3, 3.0, 0.3), 0.0)
		_add_box(Vector3(x + 0.45, TENT_PEAK_HEIGHT + 3.3, middle.y), Vector3(0.8, 0.5, 0.03), FLAG_COLORS[index], 0.0)
	# A floor of trodden straw inside.
	_add_box(Vector3(middle.x, 0.02, middle.y), Vector3(width - 0.4, 0.04, depth - 0.4), Color(0.72, 0.62, 0.36), 0.0)


## The stage at the back of the big tent, with a backdrop, speakers and a light bar.
func _build_stage() -> void:
	var size := Vector3(STAGE_MAX.x - STAGE_MIN.x, STAGE_HEIGHT, STAGE_MAX.y - STAGE_MIN.y - 0.3)
	var center := Vector3((STAGE_MIN.x + STAGE_MAX.x) * 0.5, STAGE_HEIGHT * 0.5, (STAGE_MIN.y + STAGE_MAX.y) * 0.5 - 0.15)
	_add_box(center, size, WOOD_DARK, 0.0)
	_add_collider(center, size, 0.0)
	var back := Vector3(center.x, STAGE_HEIGHT + 1.7, STAGE_MAX.y - 0.35)
	_add_box(back, Vector3(size.x, 3.4, 0.1), DARK, 0.0)
	_add_label(back + Vector3(0, 0.9, -0.07), str(signs.get("stage", "")), PI, 0.9, YELLOW)
	for side: float in [-1.0, 1.0]:
		var speaker := Vector3(side * (size.x * 0.5 - 0.6), STAGE_HEIGHT + 0.9, STAGE_MIN.y + 0.8)
		_add_box(speaker, Vector3(0.9, 1.8, 0.8), DARK, 0.0)
		_add_tube(speaker + Vector3(0, 0.35, -0.41), speaker + Vector3(0, 0.35, -0.43), 0.25, STEEL)
	_add_tube(Vector3(STAGE_MIN.x, TENT_WALL - 0.4, STAGE_MIN.y), Vector3(STAGE_MAX.x, TENT_WALL - 0.4, STAGE_MIN.y), 0.06, STEEL)
	var lamp_colors: Array[Color] = [RED, YELLOW, BLUE, GREEN, PINK]
	for index in 8:
		var x := lerpf(STAGE_MIN.x + 1.0, STAGE_MAX.x - 1.0, index / 7.0)
		_add_box(Vector3(x, TENT_WALL - 0.65, STAGE_MIN.y), Vector3(0.25, 0.3, 0.25), lamp_colors[index % lamp_colors.size()], 0.0)


## The smaller tent with red, yellow and blue lanes. Nobody needs to go in.
func _build_striped_tent() -> void:
	var colors: Array[Color] = [RED, YELLOW, BLUE]
	var count := 6
	var width := (STRIPES_MAX.x - STRIPES_MIN.x) / count
	var depth := STRIPES_MAX.y - STRIPES_MIN.y
	var wall := 2.4
	var rise := 2.0
	var middle_z := (STRIPES_MIN.y + STRIPES_MAX.y) * 0.5
	var slope := atan2(rise, depth * 0.5)
	var roof_length := Vector2(depth * 0.5, rise).length()
	for index in count:
		var color := colors[index % colors.size()]
		var x := STRIPES_MIN.x + (index + 0.5) * width
		_add_box(Vector3(x, wall * 0.5, middle_z), Vector3(width, wall, depth), color, 0.0)
		for side: float in [-1.0, 1.0]:
			var center := Vector3(x, wall + rise * 0.5, middle_z + side * depth * 0.25)
			_add_box_turned(center, Vector3(width, 0.08, roof_length), color, Basis(Vector3.RIGHT, side * slope))
	_add_collider(Vector3((STRIPES_MIN.x + STRIPES_MAX.x) * 0.5, wall * 0.5, middle_z), Vector3(STRIPES_MAX.x - STRIPES_MIN.x, wall, depth), 0.0)


## The white bar tent, open to the west, with a counter, taps and shelves.
func _build_bar() -> void:
	var width := BAR_MAX.x - BAR_MIN.x
	var depth := BAR_MAX.y - BAR_MIN.y
	var middle := (BAR_MIN + BAR_MAX) * 0.5
	var wall := 2.6
	_add_box(Vector3(BAR_MAX.x, wall * 0.5, middle.y), Vector3(0.1, wall, depth), WHITE, 0.0)
	_add_collider(Vector3(BAR_MAX.x, wall * 0.5, middle.y), Vector3(0.3, wall, depth), 0.0)
	for side: float in [BAR_MIN.y, BAR_MAX.y]:
		_add_box(Vector3(middle.x, wall * 0.5, side), Vector3(width, wall, 0.1), WHITE, 0.0)
		_add_collider(Vector3(middle.x, wall * 0.5, side), Vector3(width, wall, 0.3), 0.0)
	var rise := 1.4
	var slope := atan2(rise, depth * 0.5)
	var roof_length := Vector2(depth * 0.5, rise).length()
	for side: float in [-1.0, 1.0]:
		_add_box_turned(Vector3(middle.x, wall + rise * 0.5, middle.y + side * depth * 0.25), Vector3(width + 0.3, 0.06, roof_length),
				WHITE, Basis(Vector3.RIGHT, side * slope))
	for corner: Vector2 in [BAR_MIN, Vector2(BAR_MIN.x, BAR_MAX.y)]:
		_add_tube(Vector3(corner.x, 0, corner.y), Vector3(corner.x, wall, corner.y), 0.05, STEEL)
	# The counter along the open side.
	var counter := Vector3(BAR_MIN.x + 0.6, 0.55, middle.y)
	_add_box(counter, Vector3(0.7, 1.1, depth - 0.6), WOOD, 0.0)
	_add_box(counter + Vector3(0, 0.57, 0), Vector3(0.9, 0.05, depth - 0.4), WOOD_DARK, 0.0)
	_add_collider(counter, Vector3(0.8, 1.1, depth - 0.4), 0.0)
	for index in 4:
		var z := lerpf(BAR_MIN.y + 1.2, BAR_MAX.y - 1.2, index / 3.0)
		_add_tube(counter + Vector3(0, 0.6, z - middle.y), counter + Vector3(0, 0.95, z - middle.y), 0.035, STEEL)
	var shelf := Vector3(BAR_MAX.x - 0.5, 1.0, middle.y)
	_add_box(shelf, Vector3(0.5, 2.0, depth - 1.0), WOOD_DARK, 0.0)
	for index in 6:
		_add_box(shelf + Vector3(-0.3, 0.2, -2.5 + index), Vector3(0.12, 0.3, 0.12), Color(0.3, 0.5, 0.25), 0.0)
	_add_label(Vector3(BAR_MIN.x - 0.02, wall + 0.25, middle.y), str(signs.get("bar", "")), -PI * 0.5, 0.8, RED)
	_tap = Interactable.new()
	_tap.name = "Tap"
	_tap.prompt_key = "FEST_PROMPT_BAR"
	_tap.collision_layer = PhysicsLayers.INTERACTION
	_tap.collision_mask = 0
	_tap.monitoring = false
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.6, 2.0, 1.6)
	shape.shape = box
	shape.position.y = 1.0
	_tap.add_child(shape)
	_tap.position = Vector3(BAR_TAP.x, 0, BAR_TAP.y)
	add_child(_tap)


## Rows of picnic tables with a bench on both sides. All of them are three MultiMeshes.
func _build_tables() -> void:
	var tops: Array[Transform3D] = []
	var benches: Array[Transform3D] = []
	var legs: Array[Transform3D] = []
	for z in TABLE_ROWS:
		for x in TABLE_COLUMNS:
			var at := Vector3(x, 0, z)
			tops.append(Transform3D(Basis.IDENTITY, at + Vector3(0, TABLE_TOP - 0.025, 0)))
			for side: float in [-1.0, 1.0]:
				benches.append(Transform3D(Basis.IDENTITY, at + Vector3(0, 0.43, side * 0.72)))
				legs.append(Transform3D(Basis.IDENTITY, at + Vector3(side * (TABLE_LENGTH * 0.5 - 0.2), 0.37, 0)))
			_add_collider(at + Vector3(0, 0.45, 0), Vector3(TABLE_LENGTH, 0.9, TABLE_DEPTH), 0.0)
	_add_multimesh(_box_mesh(Vector3(TABLE_LENGTH, 0.05, 0.8), WOOD), tops)
	_add_multimesh(_box_mesh(Vector3(TABLE_LENGTH, 0.05, 0.3), WOOD), benches)
	_add_multimesh(_box_mesh(Vector3(0.07, 0.74, 1.75), WOOD_DARK), legs)


## A small pop-up tent: four legs, a pyramid roof and a band around it.
func _build_party_tent(at: Vector2, color: Color) -> void:
	var size := 3.0
	var height := 2.2
	var base := Vector3(at.x, 0, at.y)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_add_tube(base + Vector3(x, 0, z) * size * 0.5, base + Vector3(x * size * 0.5, height, z * size * 0.5), 0.03, STEEL)
	_add_box(base + Vector3(0, height - 0.12, 0), Vector3(size, 0.25, size), color, 0.0)
	_add_cone(base + Vector3(0, height, 0), 0.0, size * 0.72, 0.9, color, Vector3.ONE, 4, PI * 0.25)


## A food truck with a hatch, an awning, wheels and a name on the side.
func _build_truck(at: Vector2, yaw: float, text: String) -> void:
	var turn := Basis(Vector3.UP, yaw)
	var base := Vector3(at.x, 0, at.y)
	var body := Vector3(5.0, 2.5, 2.3)
	_add_box(base + turn * Vector3(0, 0.45 + body.y * 0.5, 0), body, WHITE, yaw)
	_add_box(base + turn * Vector3(-3.0, 0.45 + 0.85, 0), Vector3(1.2, 1.7, 2.2), Color(0.25, 0.45, 0.7), yaw)
	_add_box(base + turn * Vector3(0.3, 1.9, -body.z * 0.5 - 0.01), Vector3(3.0, 1.0, 0.04), DARK, yaw)
	_add_box_turned(base + turn * Vector3(0.3, 2.65, -body.z * 0.5 - 0.5), Vector3(3.4, 0.05, 1.1), YELLOW,
			turn * Basis(Vector3.RIGHT, 0.35))
	_add_box(base + turn * Vector3(0.3, 1.35, -body.z * 0.5 - 0.2), Vector3(3.0, 0.08, 0.4), STEEL, yaw)
	for x: float in [-2.6, 1.6]:
		for side: float in [-1.0, 1.0]:
			var wheel := base + turn * Vector3(x, 0.4, side * (body.z * 0.5))
			_add_tube(wheel - turn * Vector3(0, 0, 0.12), wheel + turn * Vector3(0, 0, 0.12), 0.4, DARK)
	if not text.is_empty():
		_add_label(base + turn * Vector3(0.3, 2.55, -body.z * 0.5 - 0.03), text, yaw + PI, 0.42, RED)
	_add_collider(base + turn * Vector3(-0.5, 1.4, 0), Vector3(6.4, 2.8, 2.4), yaw)


## A plain container. The name is a fictional rental firm.
func _build_container(at: Vector2, yaw: float, has_name: bool) -> void:
	var turn := Basis(Vector3.UP, yaw)
	var base := Vector3(at.x, 0, at.y)
	var size := Vector3(6.0, 2.6, 2.4)
	_add_box(base + Vector3(0, size.y * 0.5, 0), size, Color(0.3, 0.55, 0.75), yaw)
	for index in 7:
		_add_box(base + turn * Vector3(-2.7 + index * 0.9, size.y * 0.5, -size.z * 0.5 - 0.02), Vector3(0.12, size.y - 0.2, 0.04),
				Color(0.25, 0.47, 0.65), yaw)
	if has_name:
		_add_label(base + turn * Vector3(0, 1.9, -size.z * 0.5 - 0.06), str(signs.get("container", "")), yaw + PI, 0.4, WHITE)
	_add_collider(base + Vector3(0, size.y * 0.5, 0), size, yaw)


## A yellow and blue parasol over a high table.
func _build_parasol(at: Vector2) -> void:
	var base := Vector3(at.x, 0, at.y)
	_add_tube(base, base + Vector3(0, 2.6, 0), 0.04, STEEL)
	_add_cone(base + Vector3(0, 2.2, 0), 0.05, 1.9, 0.55, YELLOW, Vector3.ONE, 8, 0.0)
	_add_cone(base + Vector3(0, 2.48, 0), 0.05, 0.9, 0.27, BLUE, Vector3.ONE, 8, 0.0)
	_add_tube(base + Vector3(0, 1.05, 0), base + Vector3(0, 1.1, 0), 0.4, WOOD)
	_add_collider(base + Vector3(0, 0.55, 0), Vector3(0.8, 1.1, 0.8), 0.0)


## The cargo bike that Alesha takes Kenn home in.
func _build_taxi(at: Vector2) -> void:
	var base := Vector3(at.x, 0, at.y)
	_add_box(base + Vector3(0, 0.55, -0.5), Vector3(0.8, 0.55, 0.9), GREEN, 0.0)
	_add_tube(base + Vector3(-0.42, 0.3, -0.5), base + Vector3(0.42, 0.3, -0.5), 0.3, DARK)
	_add_tube(base + Vector3(0, 0.6, 0.2), base + Vector3(0, 0.6, 1.0), 0.03, STEEL)
	_add_tube(base + Vector3(0, 0.35, 1.2), base + Vector3(0.05, 0.35, 1.2), 0.33, DARK)
	_add_tube(base + Vector3(0, 0.6, 0.8), base + Vector3(0, 1.0, 0.8), 0.03, STEEL)
	_add_box(base + Vector3(0, 1.0, 0.8), Vector3(0.22, 0.05, 0.28), DARK, 0.0)
	_add_tube(base + Vector3(-0.25, 1.05, 0.25), base + Vector3(0.25, 1.05, 0.25), 0.02, STEEL)
	_add_collider(base + Vector3(0, 0.5, 0.2), Vector3(0.9, 1.0, 2.0), 0.0)


## Strings of warm bulbs from the gate to the tent and over the tables, on poles.
func _build_bulbs() -> void:
	var lines: Array[PackedVector3Array] = [
		PackedVector3Array([Vector3(-4.5, 4.2, GATE.y), Vector3(-3.5, 4.0, TENT_MIN.y - 0.2)]),
		PackedVector3Array([Vector3(4.5, 4.2, GATE.y), Vector3(3.5, 4.0, TENT_MIN.y - 0.2)]),
		PackedVector3Array([Vector3(-18, 3.6, -12), Vector3(18, 3.6, -12)]),
		PackedVector3Array([Vector3(-18, 3.6, -24), Vector3(21.5, 3.6, -24)]),
		PackedVector3Array([Vector3(-18, 3.6, 0), Vector3(21.5, 3.6, 0)]),
	]
	var places: Array[Transform3D] = []
	for line in lines:
		var from := line[0]
		var to := line[1]
		var count := ceili(from.distance_to(to) / 1.4)
		for index in count + 1:
			var share := float(index) / count
			# The string hangs a little between the poles.
			var sag := sin(share * PI * maxf(1.0, roundf(from.distance_to(to) / 12.0))) * 0.35
			places.append(Transform3D(Basis.IDENTITY, from.lerp(to, share) - Vector3(0, absf(sag), 0)))
		for end: Vector3 in [from, to]:
			if absf(end.z - TENT_MIN.y) > 0.5 and absf(end.z - GATE.y) > 0.5:
				_add_tube(Vector3(end.x, 0, end.z), end + Vector3(0, 0.1, 0), 0.05, STEEL)
	var sphere := SphereMesh.new()
	sphere.radius = 0.07
	sphere.height = 0.14
	sphere.radial_segments = 6
	sphere.rings = 3
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = BULB
	sphere.material = glow
	_bulbs = _add_multimesh(sphere, places)


func _add_light(at: Vector3, color: Color, energy: float, light_range: float) -> void:
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.omni_range = light_range if light_range > 0.0 else LIGHT_RANGE
	light.shadow_enabled = false
	light.position = at
	add_child(light)
	_lights.append(light)


# --- The storm -------------------------------------------------------------------------------

## The tent was half up when the storm came: the cloth lies on the grass, poles are broken, fences and
## tables are blown over and planks lie everywhere. Only the container still stands.
func _build_storm() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 17
	var middle := (TENT_MIN + TENT_MAX) * 0.5
	# The purple cloth in big crumpled pieces.
	for index in 6:
		var at := Vector3(middle.x - 15 + index * 6 + random.randf_range(-1.5, 1.5), 0.25, middle.y + random.randf_range(-4, 4))
		var turn := Basis(Vector3.UP, random.randf_range(-0.6, 0.6)) * Basis(Vector3.RIGHT, random.randf_range(-0.12, 0.12)) \
				* Basis(Vector3.FORWARD, random.randf_range(-0.15, 0.15))
		_add_box_turned(at, Vector3(7.0, 0.12, 11.0), PURPLE if index % 2 == 0 else PURPLE_DARK, turn)
	# One peak still sticks up, crooked.
	_add_cone(Vector3(4.5, 0.2, middle.y + 2), 0.12, 1.0, 2.6, PURPLE, Vector3(3.2, 1, 3.6), 16, 0.0, Basis(Vector3.FORWARD, 0.4))
	_add_tube(Vector3(-4.5, 0, middle.y), Vector3(-4.0, 3.2, middle.y + 0.4), 0.09, STEEL)
	_add_collider(Vector3(-4.3, 1.5, middle.y + 0.2), Vector3(0.3, 3.0, 0.3), 0.0)
	_add_box(Vector3(-3.8, 3.0, middle.y + 0.5), Vector3(0.7, 0.45, 0.03), FLAG_COLORS[0], 0.6)
	for index in 3:
		var from := Vector3(random.randf_range(-16, 16), 0.1, middle.y + random.randf_range(-8, 8))
		var to := from + Basis(Vector3.UP, random.randf_range(0, TAU)) * Vector3(0, 0, 6.5)
		_add_tube(from, Vector3(to.x, 0.1, to.z), 0.09, STEEL)
	# Fences, some still standing.
	_build_fences(true)
	# Planks, crates and a sign that blew away.
	for index in 22:
		var at := Vector3(random.randf_range(-30, 30), 0.04, random.randf_range(-28, 45))
		_add_box(at, Vector3(random.randf_range(1.2, 3.2), 0.05, 0.22), WOOD if index % 3 else WOOD_DARK, random.randf_range(0, TAU))
	for index in 5:
		var at := Vector3(random.randf_range(-25, 25), 0.25, random.randf_range(-20, 40))
		_add_box(at, Vector3(0.6, 0.5, 0.45), Color(0.2, 0.45, 0.25), random.randf_range(0, TAU))
	var sign_at := Vector3(-8, 0.08, -24)
	_add_box(sign_at, Vector3(5.0, 0.1, 0.9), RED, 0.3)
	_add_label_turned(sign_at + Vector3(0, 0.06, 0), str(signs.get("storm_sign", "")),
			Basis(Vector3.UP, 0.3) * Basis(Vector3.RIGHT, -PI * 0.5), 0.6, WHITE)
	# A party tent on its side.
	var tent := Vector3(-22, 0, 20)
	_add_box_turned(tent + Vector3(0, 1.2, 0), Vector3(3.0, 0.25, 3.0), RED, Basis(Vector3.FORWARD, 1.3))
	for index in 4:
		_add_tube(tent + Vector3(-1.4 + index * 0.9, 0.05, -1.5), tent + Vector3(-1.0 + index * 0.9, 0.05, 1.5), 0.03, STEEL)
	_build_container(Vector2(CONTAINERS[0].x, CONTAINERS[0].y), deg_to_rad(CONTAINERS[0].z), true)


# --- Building blocks ---------------------------------------------------------------------------

func _get_material(color: Color) -> StandardMaterial3D:
	if not _materials.has(color):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.75
		_materials[color] = material
	return _materials[color]


func _box_mesh(size: Vector3, color: Color) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = _get_material(color)
	return mesh


## Boxes are gathered per color and size and become one MultiMesh each at the end.
func _add_box(center: Vector3, size: Vector3, color: Color, yaw: float) -> void:
	_add_box_turned(center, size, color, Basis(Vector3.UP, yaw))


func _add_box_turned(center: Vector3, size: Vector3, color: Color, turn: Basis) -> void:
	var boxes: Array = _boxes.get_or_add(color, [])
	boxes.append(Transform3D(turn * Basis.from_scale(size), center))


## One unit box per color, scaled per instance: a handful of draw calls for all the plain boxes.
func _flush_boxes() -> void:
	for color in _boxes:
		var places: Array[Transform3D] = []
		places.assign(_boxes[color])
		_add_multimesh(_box_mesh(Vector3.ONE, color), places)
	_boxes.clear()


func _add_multimesh(mesh: Mesh, places: Array[Transform3D]) -> MultiMeshInstance3D:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = places.size()
	for index in places.size():
		multimesh.set_instance_transform(index, places[index])
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multimesh
	_props.add_child(instance)
	return instance


func _add_tube(from: Vector3, to: Vector3, radius: float, color: Color) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = maxf(from.distance_to(to), 0.01)
	mesh.radial_segments = 8
	mesh.rings = 0
	mesh.material = _get_material(color)
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	var up := (to - from).normalized() if from.distance_to(to) > 0.001 else Vector3.UP
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK).normalized()
	instance.transform = Transform3D(Basis(side, up, side.cross(up)), (from + to) * 0.5)
	_props.add_child(instance)


## A cone standing on its base. scale stretches it, so one cone of radius 1 can cover a long tent.
func _add_cone(base: Vector3, top: float, bottom: float, height: float, color: Color, stretch: Vector3 = Vector3.ONE,
		segments: int = 16, yaw: float = 0.0, tilt: Basis = Basis.IDENTITY) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = segments
	mesh.rings = 0
	mesh.cap_bottom = false
	var material := _get_material(color).duplicate() as StandardMaterial3D
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.transform = Transform3D(tilt * Basis(Vector3.UP, yaw) * Basis.from_scale(stretch), base + tilt * Vector3(0, height * 0.5, 0))
	_props.add_child(instance)


func _add_label(at: Vector3, text: String, yaw: float, size: float, color: Color) -> void:
	_add_label_turned(at, text, Basis(Vector3.UP, yaw), size, color)


## Label3D shows its text towards +z, so a yaw of PI faces north.
func _add_label_turned(at: Vector3, text: String, turn: Basis, size: float, color: Color) -> void:
	if text.is_empty():
		return
	var label := Label3D.new()
	label.text = text
	label.pixel_size = 0.01
	label.font_size = roundi(size * 100.0)
	label.modulate = color
	label.outline_size = 0
	label.double_sided = false
	label.transform = Transform3D(turn, at)
	_props.add_child(label)


func _add_collider(center: Vector3, size: Vector3, yaw: float) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.transform = Transform3D(Basis(Vector3.UP, yaw), center)
	_solid.add_child(shape)
