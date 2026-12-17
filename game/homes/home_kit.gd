class_name HomeKit
extends HomeMesh
## Building parts of a home. Meters, entrance door at the origin, -Z goes into the building.
## Walls run west to east or north to south: `paint_a` is the south or west side, `paint_b` the other.

## From a floor to the next one, and from a floor to its ceiling.
const STOREY: float = 3.0
const CEILING: float = 2.75
const WALL: float = 0.14
const DOOR_WIDTH: float = 1.15
const DOOR_HEIGHT: float = 2.12

const WHITE := Color("f4f1ea")
const CREAM := Color("efe4cf")
const OAK := Color("c99a63")
const PINE := Color("e0bd86")
const WALNUT := Color("7a5236")
const DARK := Color("3b3a3f")
const STEEL := Color("b9bec4")
const LEAF := Color("5d9a4a")
const LEAF_DARK := Color("3f7a3d")
const RED := Color("d2553f")
const YELLOW := Color("edb84a")
const BLUE := Color("4f86b5")
const PINK := Color("e79aa0")
const WARM := Color("ffd9a6")
const FRUIT: PackedColorArray = [Color("d8412f"), Color("f0922b"), Color("f2cf3f"), Color("79b23c"), Color("8c4a86")]


# --- Structure ------------------------------------------------------------------------------

static func door(at: float, width: float = DOOR_WIDTH, height: float = DOOR_HEIGHT) -> Dictionary:
	return {"at": at, "width": width, "bottom": 0.0, "top": height, "kind": "door"}


## A passage up to the ceiling has no frame above it.
static func gap(at: float, width: float, height: float = 2.35) -> Dictionary:
	return {"at": at, "width": width, "bottom": 0.0, "top": height, "kind": "gap"}


static func window(at: float, width: float, bottom: float = 0.85, top: float = 2.3) -> Dictionary:
	return {"at": at, "width": width, "bottom": bottom, "top": top, "kind": "window"}


## Closed door with a handle. `color` is the leaf.
static func closed_door(at: float, color: Color, has_glass: bool = false) -> Dictionary:
	return {"at": at, "width": 1.0, "bottom": 0.0, "top": DOOR_HEIGHT, "kind": "closed", "color": color, "glass": has_glass}


## Window of a neighbour with a closed blind.
static func blind(at: float, width: float, bottom: float = 0.85, top: float = 2.3) -> Dictionary:
	return {"at": at, "width": width, "bottom": bottom, "top": top, "kind": "blind"}


## `at` of an opening is the distance from `from` to its middle. Openings must be in order.
func wall(from: Vector2, to: Vector2, y: float, paint_a: Color, paint_b: Color, openings: Array = [],
		height: float = STOREY, layer: int = PhysicsLayers.WORLD) -> void:
	var along := (to - from).normalized()
	var length := from.distance_to(to)
	pen = Transform3D(Basis(Vector3(along.x, 0, along.y), Vector3.UP, Vector3(-along.y, 0, along.x)),
			Vector3(from.x, y, from.y))
	var start := 0.0
	var solid_start := 0.0
	for opening: Dictionary in openings:
		var left: float = opening["at"] - opening["width"] * 0.5
		var right: float = opening["at"] + opening["width"] * 0.5
		var bottom: float = opening["bottom"]
		var top: float = opening["top"]
		_wall_piece(start, left, 0.0, height, paint_a, paint_b)
		_wall_piece(left, right, 0.0, bottom, paint_a, paint_b)
		_wall_piece(left, right, top, height, paint_a, paint_b)
		match opening["kind"]:
			"door", "gap":
				_wall_collider(solid_start, left, 0.0, height, layer)
				_wall_collider(left, right, top, height, layer)
				solid_start = right
				_frame(left, right, 0.0, top, 0.07 if opening["kind"] == "door" else 0.04)
			"closed":
				_frame(left, right, 0.0, top, 0.07)
				_leaf(left, right, top, opening["color"], opening["glass"])
			"blind":
				_frame(left, right, bottom, top, 0.08)
				box(Vector3((left + right) * 0.5, (bottom + top) * 0.5, 0.0), Vector3(right - left, top - bottom, 0.06), CREAM)
			"window":
				_window(left, right, bottom, top)
		start = right
	_wall_piece(start, length, 0.0, height, paint_a, paint_b)
	_wall_collider(solid_start, length, 0.0, height, layer)
	pen = Transform3D.IDENTITY


func _wall_piece(left: float, right: float, bottom: float, top: float, paint_a: Color, paint_b: Color) -> void:
	if right - left < 0.01 or top - bottom < 0.01:
		return
	var middle := Vector3((left + right) * 0.5, (bottom + top) * 0.5, 0.0)
	var size := Vector3(right - left, top - bottom, WALL)
	box(middle, size, WHITE, 0.0, PLAIN, [WHITE, WHITE, WHITE, WHITE, paint_a, paint_b])
	if bottom == 0.0:
		box(Vector3(middle.x, 0.05, 0.0), Vector3(right - left, 0.1, WALL + 0.03), WHITE)


func _wall_collider(left: float, right: float, bottom: float, top: float, layer: int) -> void:
	if right - left > 0.01:
		collider(Vector3((left + right) * 0.5, (bottom + top) * 0.5, 0.0), Vector3(right - left, top - bottom, WALL), layer)


func _frame(left: float, right: float, bottom: float, top: float, width: float, color: Color = WHITE) -> void:
	var depth := WALL + 0.06
	var middle := (bottom + top) * 0.5
	for x: float in [left, right]:
		box(Vector3(x, middle, 0.0), Vector3(width, top - bottom, depth), color)
	box(Vector3((left + right) * 0.5, top, 0.0), Vector3(right - left + width, width, depth + 0.01), color)


func _leaf(left: float, right: float, top: float, color: Color, has_glass: bool) -> void:
	var x := (left + right) * 0.5
	var width := right - left - 0.06
	box(Vector3(x, top * 0.5, 0.0), Vector3(width, top - 0.04, 0.07), color)
	for side: float in [-1.0, 1.0]:
		if has_glass:
			box(Vector3(x, top * 0.72, side * 0.032), Vector3(width * 0.6, top * 0.34, 0.02), Color("d6ecf5"), 0.0, GLOW)
		else:
			box(Vector3(x, top * 0.72, side * 0.032), Vector3(width * 0.66, top * 0.36, 0.02), color.lightened(0.12), 0.008)
		box(Vector3(x, top * 0.26, side * 0.032), Vector3(width * 0.66, top * 0.36, 0.02), color.lightened(0.12), 0.008)
		box(Vector3(right - 0.14, 1.02, side * 0.07), Vector3(0.14, 0.03, 0.04), STEEL, 0.01)


func _window(left: float, right: float, bottom: float, top: float) -> void:
	_frame(left, right, bottom, top, 0.08)
	var middle := Vector3((left + right) * 0.5, (bottom + top) * 0.5, 0.0)
	box(Vector3(middle.x, bottom, 0.0), Vector3(right - left + 0.16, 0.06, WALL + 0.22), WHITE, 0.015)
	var parts := maxi(1, roundi((right - left) / 1.1))
	for i in range(1, parts):
		box(Vector3(lerpf(left, right, float(i) / parts), middle.y, 0.0), Vector3(0.06, top - bottom, 0.08), WHITE)
	box(middle, Vector3(right - left, top - bottom, 0.01), Color(0.85, 0.95, 1.0, 0.12), 0.0, GLASS)


## Curtains on both sides of a window, for a wall seen from the pen side +Z.
func curtains(x: float, y: float, z: float, yaw: float, width: float, color: Color, height: float = 2.35) -> void:
	_place(x, y, z, yaw)
	_rod(Vector3(-width * 0.5 - 0.35, height, 0.1), Vector3(width * 0.5 + 0.35, height, 0.1), 0.018, WALNUT)
	for side: float in [-1.0, 1.0]:
		for i in 4:
			cylinder(Vector3(side * (width * 0.5 + 0.28 - i * 0.1), 0.08, 0.1 + 0.015 * (i % 2)), 0.06, height - 0.1,
					color.darkened(0.07 * (i % 2)), 0.05, 8)


## Floor of a storey with the ceiling of the storey below. `y` is the walking surface.
func slab(x0: float, z0: float, x1: float, z1: float, y: float, surface: StringName, tint: Color = Color.WHITE,
		under: Color = WHITE) -> void:
	pen = Transform3D.IDENTITY
	var thickness := STOREY - CEILING
	var center := Vector3((x0 + x1) * 0.5, y - thickness * 0.5, (z0 + z1) * 0.5)
	var size := Vector3(x1 - x0, thickness, z1 - z0)
	box(center, size, under)
	quad([Vector3(x0, y + 0.003, z0), Vector3(x1, y + 0.003, z0), Vector3(x1, y + 0.003, z1), Vector3(x0, y + 0.003, z1)],
			Vector3.UP, tint, surface)
	collider(center, size, PhysicsLayers.WORLD)


## Brick or another texture on a part of a wall, seen from the pen side +Z.
func panel(x: float, y: float, z: float, yaw: float, width: float, height: float, surface: StringName,
		tint: Color = Color.WHITE) -> void:
	_place(x, y, z, yaw)
	var half := width * 0.5
	quad([Vector3(-half, height, 0.005), Vector3(half, height, 0.005), Vector3(half, 0, 0.005), Vector3(-half, 0, 0.005)],
			Vector3.BACK, tint, surface)


## Straight stairs. The pen is at the middle of the lowest edge and the stairs go up along -Z.
func stairs(x: float, y: float, z: float, yaw: float, width: float, rise: float, run: float, tread: Color,
		is_solid: bool) -> void:
	_place(x, y, z, yaw)
	var steps := roundi(rise / 0.1875)
	var step_rise := rise / steps
	var step_run := run / steps
	for i in steps:
		var top := step_rise * (i + 1)
		var depth := -step_run * (i + 0.5)
		var low := 0.0 if is_solid else maxf(0.0, top - 0.36)
		box(Vector3(0, (low + top - 0.04) * 0.5, depth), Vector3(width - 0.04, top - 0.04 - low, step_run), WHITE)
		box(Vector3(0, top - 0.02, depth + 0.015), Vector3(width, 0.04, step_run + 0.03), tread, 0.012)
	var slope := atan2(rise, run)
	var length := Vector2(rise, run).length()
	var turn := Basis(Vector3.RIGHT, slope)
	collider(Vector3(0, rise * 0.5, -run * 0.5) - turn.y * 0.1, Vector3(width, 0.2, length), PhysicsLayers.WORLD, turn)
	if is_solid:
		# Keeps the player out of the stairs from the side.
		for i in 3:
			var part := run / 4.0
			var tall := rise * (i + 1) / 4.0
			collider(Vector3(0, tall * 0.5, -part * (i + 1.5)), Vector3(width - 0.1, tall - 0.1, part), PhysicsLayers.WORLD)


## Railing between two points on the floor, also for slopes.
func railing(from: Vector3, to: Vector3, color: Color = WHITE, top: Color = OAK) -> void:
	pen = Transform3D.IDENTITY
	var flat := Vector2(to.x - from.x, to.z - from.z).length()
	var count := maxi(2, ceili(flat / 0.16))
	for i in count + 1:
		var at := from.lerp(to, float(i) / count)
		var thick := 0.07 if i == 0 or i == count else 0.025
		box(at + Vector3.UP * 0.46, Vector3(thick, 0.92, thick), color)
	_beam(from + Vector3.UP * 0.94, to + Vector3.UP * 0.94, Vector2(0.07, 0.05), top)
	var along := to - from
	var yaw := atan2(-along.z, along.x)
	var turn := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, atan2(along.y, flat))
	collider((from + to) * 0.5 + Vector3.UP * 0.5, Vector3(along.length(), 1.0, 0.06), PhysicsLayers.PROPS, turn)


## Two flights with a half landing, from floor `y` to the next. The shaft is x -1.5 to 1.5, z -5.9 to -2.4.
func switchback(y: float, tread: Color, surface: StringName) -> void:
	var half := STOREY * 0.5
	stairs(0.78, y, -2.4, 0.0, 1.36, half, 2.0, tread, false)
	slab(-1.5, -5.9, 1.5, -4.4, y + half, surface)
	stairs(-0.78, y + half, -4.4, 180.0, 1.36, half, 2.0, tread, false)
	railing(Vector3(0.08, y, -2.4), Vector3(0.08, y + half, -4.4), DARK)
	railing(Vector3(-0.08, y + half, -4.4), Vector3(-0.08, y + STOREY, -2.4), DARK)


func pendant(x: float, y: float, z: float, color: Color, energy: float = 1.0, reach: float = 7.0, drop: float = 0.3) -> void:
	_place(x, y + CEILING, z, 0.0)
	cylinder(Vector3(0, -drop, 0), 0.008, drop, DARK, -1.0, 6)
	cylinder(Vector3(0, -drop - 0.2, 0), 0.2, 0.2, color, 0.06, 16)
	ball(Vector3(0, -drop - 0.17, 0), Vector3(0.075, 0.075, 0.075), Color("fff3d6"), 10, 6, GLOW)
	light(Vector3(0, -drop - 0.35, 0), WARM, energy, reach)


func ceiling_light(x: float, y: float, z: float, energy: float = 0.9, reach: float = 6.5) -> void:
	_place(x, y, z, 0.0)
	cylinder(Vector3(0, -0.07, 0), 0.17, 0.07, WHITE, 0.2, 16)
	cylinder(Vector3(0, -0.08, 0), 0.14, 0.02, Color("fff3d6"), -1.0, 16, GLOW)
	light(Vector3(0, -0.45, 0), WARM, energy, reach)


## Bright sky, grass, houses and trees behind the windows.
func backdrop(center: Vector3, seed_value: int) -> void:
	_place(center.x, 0.0, center.z, 0.0)
	var random := RandomNumberGenerator.new()
	random.seed = seed_value
	var radius := 46.0
	var levels: PackedFloat32Array = [-1.0, 3.0, 12.0, 32.0]
	var tints: PackedColorArray = [Color("e6f1f5"), Color("cfe6f2"), Color("9fcdea"), Color("6fb0de")]
	for i in 24:
		var a := TAU * i / 24.0
		var b := TAU * (i + 1) / 24.0
		for j in 3:
			_shaded_quad([_round(a, radius, levels[j + 1]), _round(b, radius, levels[j + 1]),
					_round(b, radius, levels[j]), _round(a, radius, levels[j])],
					[tints[j + 1], tints[j + 1], tints[j], tints[j]])
		_shaded_quad([_round(a, radius, 32.0), _round(a, 0.1, 40.0), _round(b, 0.1, 40.0), _round(b, radius, 32.0)],
				[tints[3], tints[3], tints[3], tints[3]])
		_shaded_quad([_round(a, radius, -0.3), _round(b, radius, -0.3), _round(b, 0.1, -0.3), _round(a, 0.1, -0.3)],
				[Color("a9cf7d"), Color("a9cf7d"), Color("86b862"), Color("86b862")])
	var base := pen
	for i in 15:
		var angle := TAU * (i + random.randf_range(-0.25, 0.25)) / 15.0
		pen = base * Transform3D(Basis(Vector3.UP, angle), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(0, -0.3, -35.0))
		if i % 3 == 0:
			for j in 3:
				var tall := random.randf_range(2.2, 3.6)
				cylinder(Vector3(j * 3.6 - 3.6, 0, 0), 0.22, tall, Color("8a6a4c"), -1.0, 6, GLOW)
				ball(Vector3(j * 3.6 - 3.6, tall + 1.2, 0), Vector3(1.7, 2.0, 1.7), [LEAF, LEAF_DARK, Color("7aae55")][j], 8, 6, GLOW)
			continue
		var brick: Color = [Color("b86f52"), Color("c98a66"), Color("a8614a"), Color("d9c3a0")][random.randi() % 4]
		var width := random.randf_range(6.0, 9.0)
		box(Vector3(0, 2.6, 0), Vector3(width, 5.2, 6.0), brick, 0.0, GLOW,
				[brick.darkened(0.15), brick.darkened(0.15), brick, brick, brick, brick])
		_roof(width, 5.2, 3.0, Color("7c4a3c") if i % 2 == 0 else Color("5b5f66"), brick.darkened(0.15))
		for side: float in [-1.0, 1.0]:
			for level: float in [1.5, 3.9]:
				box(Vector3(side * width * 0.25, level, 3.0), Vector3(1.5, 1.2, 0.1), Color("dfeef5"), 0.0, GLOW)
	pen = Transform3D.IDENTITY


func _round(angle: float, radius: float, y: float) -> Vector3:
	return Vector3(sin(angle) * radius, y, -cos(angle) * radius)


func _shaded_quad(points: PackedVector3Array, colors: PackedColorArray) -> void:
	var target := _get_surface(GLOW)
	var first := target.vertices.size()
	for i in 4:
		_add_vertex(target, pen * points[i], Vector3.UP, colors[i])
	target.indices.append_array([first, first + 1, first + 2, first, first + 2, first + 3])


func _roof(width: float, base: float, rise: float, color: Color, gable: Color) -> void:
	var w := width * 0.5 + 0.2
	var d := 3.3
	var ridge := base + rise
	_shaded_quad([Vector3(-w, ridge, 0), Vector3(w, ridge, 0), Vector3(w, base, d), Vector3(-w, base, d)],
			[color, color, color.lightened(0.08), color.lightened(0.08)])
	for side: float in [-1.0, 1.0]:
		var x := side * width * 0.5
		_shaded_quad([Vector3(x, ridge, 0), Vector3(x, base, side * -3.0), Vector3(x, base, 0), Vector3(x, base, side * 3.0)],
				[gable, gable, gable, gable])
		_shaded_quad([Vector3(x, ridge, 0), Vector3(x, base, side * 3.0), Vector3(x, base, 0), Vector3(x, base, side * -3.0)],
				[gable, gable, gable, gable])


# --- Helpers --------------------------------------------------------------------------------

## Furniture stands with its back in the middle of this point and faces +Z, turned by `yaw` degrees.
func _place(x: float, y: float, z: float, yaw: float) -> void:
	pen = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), Vector3(x, y, z))


## Box that stands on `y`.
func _block(x: float, y: float, z: float, width: float, height: float, depth: float, color: Color,
		bevel: float = 0.015) -> void:
	box(Vector3(x, y + height * 0.5, z), Vector3(width, height, depth), color, bevel)


## Low furniture does not stop the camera, high furniture does.
func _solid(x: float, z: float, width: float, depth: float, height: float) -> void:
	collider(Vector3(x, height * 0.5, z), Vector3(width, height, depth),
			PhysicsLayers.WORLD if height > 1.5 else PhysicsLayers.PROPS)


func _rod(from: Vector3, to: Vector3, radius: float, color: Color) -> void:
	var along := to - from
	var up := along.normalized()
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK).normalized()
	cylinder(from, radius, along.length(), color, -1.0, 8, PLAIN, Basis(side, up, side.cross(up)))


func _beam(from: Vector3, to: Vector3, size: Vector2, color: Color) -> void:
	var along := to - from
	var x := along.normalized()
	var z := x.cross(Vector3.UP).normalized()
	box((from + to) * 0.5, Vector3(along.length() + size.x, size.y, size.x), color, 0.015, PLAIN, [], Basis(x, z.cross(x), z))
