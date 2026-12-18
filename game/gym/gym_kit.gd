class_name GymKit
extends HomeFurniture
## Machines and other things of a gym. A machine stands on the spot of its user, who looks along -Z.
## The bar of a bench and the punching bag itself move, the Gym scene adds those.

const RUBBER := Color("26262a")
const VINYL := Color("2f3238")
const IRON := Color("4a4d54")
const SCREEN := Color("8fe3c0")
const SIDEWAYS := Basis(Vector3.BACK, PI * 0.5)
## Height of the hooks of the bench and of the beam that carries a punching bag.
const HOOK_HEIGHT: float = 1.08
const HOOK_Z: float = 0.62
const BAG_TOP: float = 2.5
const BAG_Z: float = -0.85
const BAG_LENGTH: float = 1.1
const BAG_CHAIN: float = 0.72


## Builds what the list "machines" of a gym file describes.
func machines(list: Array, accent: Color) -> void:
	for data: Dictionary in list:
		var at: Array = data["at"]
		machine(StringName(str(data["kind"])), at[0], at[1], at[2], at[3], accent)


func machine(kind: StringName, x: float, y: float, z: float, yaw: float, accent: Color) -> void:
	_place(x, y, z, yaw)
	match kind:
		GymGame.TREADMILL:
			_treadmill(accent)
		GymGame.BIKE:
			_bike(accent)
		GymGame.BENCH:
			_bench(accent)
		GymGame.BAG:
			_bag_frame()


func _treadmill(accent: Color) -> void:
	_block(0, 0, 0, 0.82, 0.13, 1.8, IRON, 0.02)
	_block(0, 0.13, 0.03, 0.56, 0.03, 1.62, RUBBER, 0.0)
	for side: float in [-1.0, 1.0]:
		_block(side * 0.345, 0.13, 0.03, 0.11, 0.04, 1.66, STEEL, 0.01)
		_rod(Vector3(side * 0.37, 0.14, -0.72), Vector3(side * 0.37, 1.22, -0.98), 0.03, IRON)
		_rod(Vector3(side * 0.37, 1.05, -0.94), Vector3(side * 0.37, 0.98, -0.25), 0.022, STEEL)
	_block(0, 0.13, -0.78, 0.74, 0.15, 0.28, accent, 0.04)
	var tilt := Basis(Vector3.RIGHT, -0.5)
	box(Vector3(0, 1.3, -0.98), Vector3(0.84, 0.34, 0.07), IRON, 0.02, PLAIN, [], tilt)
	box(Vector3(0, 1.31, -0.943), Vector3(0.5, 0.2, 0.01), SCREEN, 0.0, GLOW, [], tilt)
	box(Vector3(0.33, 1.27, -0.93), Vector3(0.07, 0.07, 0.02), RED, 0.01, PLAIN, [], tilt)
	collider(Vector3(0, 0.08, 0), Vector3(0.82, 0.16, 1.8), PhysicsLayers.PROPS)
	collider(Vector3(0, 0.7, -0.92), Vector3(0.84, 1.4, 0.2), PhysicsLayers.PROPS)


func _bike(accent: Color) -> void:
	for z: float in [-0.62, 0.42]:
		_block(0, 0, z, 0.52, 0.06, 0.09, IRON, 0.02)
	_rod(Vector3(0, 0.05, 0.42), Vector3(0, 0.36, -0.6), 0.035, accent)
	_rod(Vector3(0, 0.25, 0.1), Vector3(0, 0.83, 0.14), 0.028, STEEL)
	_block(0, 0.81, 0.12, 0.2, 0.06, 0.3, VINYL, 0.028)
	_block(0, 0.81, 0.24, 0.26, 0.06, 0.12, VINYL, 0.028)
	cylinder(Vector3(0.05, 0.4, -0.58), 0.27, 0.1, IRON, -1.0, 20, PLAIN, SIDEWAYS)
	cylinder(Vector3(0.056, 0.4, -0.58), 0.2, 0.112, accent, -1.0, 20, PLAIN, SIDEWAYS)
	_rod(Vector3(0, 0.4, -0.58), Vector3(0, 1.14, -0.52), 0.03, accent)
	_rod(Vector3(-0.26, 1.14, -0.52), Vector3(0.26, 1.14, -0.52), 0.018, RUBBER)
	for side: float in [-1.0, 1.0]:
		_rod(Vector3(side * 0.26, 1.14, -0.52), Vector3(side * 0.26, 1.16, -0.36), 0.018, RUBBER)
	box(Vector3(0, 1.24, -0.56), Vector3(0.24, 0.16, 0.04), IRON, 0.015, PLAIN, [], Basis(Vector3.RIGHT, -0.4))
	box(Vector3(0, 1.245, -0.538), Vector3(0.18, 0.1, 0.006), SCREEN, 0.0, GLOW, [], Basis(Vector3.RIGHT, -0.4))
	cylinder(Vector3(0.09, 0.33, -0.14), 0.05, 0.18, STEEL, -1.0, 10, PLAIN, SIDEWAYS)
	collider(Vector3(0, 0.45, -0.1), Vector3(0.5, 0.9, 1.15), PhysicsLayers.PROPS)


## The user lies with the hips on the spot and the head towards +Z.
func _bench(accent: Color) -> void:
	_block(0, 0.38, 0.29, 0.32, 0.075, 1.42, accent.darkened(0.25), 0.03)
	_block(0, 0.33, 0.29, 0.1, 0.05, 1.3, IRON, 0.0)
	for z: float in [-0.3, 0.9]:
		_block(0, 0, z, 0.5, 0.05, 0.08, IRON, 0.015)
		_block(0, 0.05, z, 0.07, 0.29, 0.07, IRON, 0.0)
	_block(0, 0, HOOK_Z, 1.36, 0.05, 0.1, IRON, 0.015)
	for side: float in [-1.0, 1.0]:
		_block(side * 0.62, 0, HOOK_Z, 0.07, HOOK_HEIGHT + 0.1, 0.07, IRON, 0.01)
		_block(side * 0.62, HOOK_HEIGHT - 0.05, HOOK_Z - 0.065, 0.07, 0.035, 0.09, STEEL, 0.008)
		_block(side * 0.62, HOOK_HEIGHT - 0.05, HOOK_Z - 0.105, 0.07, 0.09, 0.02, STEEL, 0.006)
	collider(Vector3(0, 0.23, 0.29), Vector3(0.4, 0.46, 1.42), PhysicsLayers.PROPS)
	for side: float in [-1.0, 1.0]:
		collider(Vector3(side * 0.62, 0.6, HOOK_Z), Vector3(0.12, 1.2, 0.14), PhysicsLayers.PROPS)


## Two posts and a beam. The bag hangs in the middle, in front of the user.
func _bag_frame() -> void:
	for side: float in [-1.0, 1.0]:
		_block(side * 0.95, 0, BAG_Z, 0.09, BAG_TOP + 0.1, 0.09, IRON, 0.01)
		_block(side * 0.95, 0, BAG_Z, 0.5, 0.04, 0.6, IRON, 0.01)
		_beam(Vector3(side * 0.95, BAG_TOP - 0.45, BAG_Z), Vector3(side * 0.55, BAG_TOP + 0.03, BAG_Z), Vector2(0.05, 0.05), IRON)
		collider(Vector3(side * 0.95, 1.3, BAG_Z), Vector3(0.14, 2.6, 0.14), PhysicsLayers.PROPS)
	_block(0, BAG_TOP, BAG_Z, 2.0, 0.1, 0.1, IRON, 0.01)
	collider(Vector3(0, 1.15, BAG_Z), Vector3(0.42, 1.3, 0.42), PhysicsLayers.PROPS)


## The bar with its plates, around the middle of the grip.
func barbell(accent: Color) -> void:
	cylinder(Vector3(0.95, 0, 0), 0.014, 1.9, STEEL, -1.0, 8, PLAIN, SIDEWAYS)
	for side: float in [-1.0, 1.0]:
		cylinder(Vector3(side * 0.74 + 0.02, 0, 0), 0.21, 0.04, RUBBER, -1.0, 18, PLAIN, SIDEWAYS)
		cylinder(Vector3(side * 0.79 + 0.02, 0, 0), 0.17, 0.04, accent, -1.0, 18, PLAIN, SIDEWAYS)
		cylinder(Vector3(side * 0.84 + 0.015, 0, 0), 0.04, 0.03, STEEL, -1.0, 10, PLAIN, SIDEWAYS)


## Chain and bag, hanging down from the hook at the origin.
func punching_bag(accent: Color) -> void:
	cylinder(Vector3(0, -BAG_CHAIN, 0), 0.012, BAG_CHAIN, STEEL, -1.0, 6)
	var bottom := -BAG_CHAIN - BAG_LENGTH
	cylinder(Vector3(0, bottom, 0), 0.19, BAG_LENGTH, accent, -1.0, 16)
	cylinder(Vector3(0, bottom + BAG_LENGTH, 0), 0.19, 0.07, accent.darkened(0.2), 0.05, 16)
	cylinder(Vector3(0, bottom - 0.05, 0), 0.14, 0.05, accent.darkened(0.2), 0.19, 16)
	cylinder(Vector3(0, bottom + BAG_LENGTH * 0.55, 0), 0.193, 0.09, WHITE, -1.0, 16)


# --- Things that are only looked at ----------------------------------------------------------

func rubber_mat(x: float, y: float, z: float, width: float, depth: float, color: Color = RUBBER) -> void:
	_place(x, y, z, 0)
	_block(0, 0.003, 0, width, 0.016, depth, color, 0.006)


## Rack with pairs of dumbbells, against a wall.
func dumbbell_rack(x: float, y: float, z: float, yaw: float, width: float, accent: Color) -> void:
	_place(x, y, z, yaw)
	for side: float in [-1.0, 1.0]:
		_block(side * (width * 0.5 - 0.04), 0, 0.26, 0.06, 0.95, 0.5, IRON, 0.01)
	var pairs := floori(width / 0.42)
	for row in 2:
		var top := 0.42 + row * 0.4
		var back := 0.2 + (1 - row) * 0.14
		_block(0, top, back, width - 0.1, 0.03, 0.3, STEEL, 0.008)
		for i in pairs:
			var at := Vector3((i - (pairs - 1) * 0.5) * 0.42, top + 0.03, back)
			var size := 0.05 + 0.01 * ((i + row * pairs) % 5)
			for end: float in [-1.0, 1.0]:
				cylinder(at + Vector3(end * 0.12 + 0.035, size, 0), size, 0.07, RUBBER if (i + row) % 3 > 0 else accent,
						-1.0, 10, PLAIN, SIDEWAYS)
			cylinder(at + Vector3(0.1, size, 0), 0.016, 0.2, STEEL, -1.0, 6, PLAIN, SIDEWAYS)
	_solid(0, 0.26, width, 0.52, 0.95)


func kettlebells(x: float, y: float, z: float, count: int, accent: Color) -> void:
	_place(x, y, z, 0)
	for i in count:
		var size := 0.1 + 0.018 * i
		var at := Vector3(i * 0.34, 0, 0.0)
		ball(at + Vector3(0, size, 0), Vector3(size, size, size), accent if i % 2 == 0 else IRON, 12, 8)
		_rod(at + Vector3(-size * 0.6, size * 1.7, 0), at + Vector3(size * 0.6, size * 1.7, 0), 0.014, IRON)
		for side: float in [-1.0, 1.0]:
			_rod(at + Vector3(side * size * 0.6, size * 1.2, 0), at + Vector3(side * size * 0.6, size * 1.7, 0), 0.014, IRON)
	_solid((count - 1) * 0.17, 0, count * 0.34, 0.3, 0.3)


func gym_ball(x: float, y: float, z: float, radius: float, color: Color) -> void:
	_place(x, y, z, 0)
	ball(Vector3(0, radius, 0), Vector3(radius, radius, radius), color, 16, 10)
	_solid(0, 0, radius * 1.4, radius * 1.4, radius * 1.6)


## Tree with spare plates.
func plate_tree(x: float, y: float, z: float, accent: Color) -> void:
	_place(x, y, z, 0)
	_block(0, 0, 0, 0.6, 0.05, 0.6, IRON, 0.015)
	_block(0, 0.05, 0, 0.07, 1.15, 0.07, IRON, 0.0)
	for i in 3:
		for side: float in [-1.0, 1.0]:
			var radius := 0.2 - i * 0.035
			cylinder(Vector3(side * 0.09 + 0.02, 0.35 + i * 0.36, 0), radius, 0.04, RUBBER if i != 1 else accent,
					-1.0, 16, PLAIN, SIDEWAYS)
	_solid(0, 0, 0.6, 0.6, 1.2)


## Tall mirror on a wall, seen from the pen side +Z.
func wall_mirror(x: float, y: float, z: float, yaw: float, width: float, height: float) -> void:
	_place(x, y, z, yaw)
	box(Vector3(0, height * 0.5, 0.012), Vector3(width, height, 0.02), STEEL.darkened(0.2), 0.0)
	var panes := maxi(1, roundi(width / 1.4))
	for i in panes:
		var pane := width / panes
		box(Vector3(-width * 0.5 + pane * (i + 0.5), height * 0.5, 0.024), Vector3(pane - 0.03, height - 0.05, 0.004),
				Color("cfe6ee"), 0.0, PLAIN, [Color("cfe6ee"), Color("cfe6ee"), Color("e9f5f8"), Color("b4d3de"),
				Color("dcedf3"), Color("dcedf3")])


## Row of lockers against a wall.
func lockers(x: float, y: float, z: float, yaw: float, count: int, color: Color) -> void:
	_place(x, y, z, yaw)
	var width := count * 0.4
	_block(0, 0, 0.24, width, 1.9, 0.48, color.darkened(0.2), 0.0)
	for i in count:
		var at := -width * 0.5 + 0.2 + i * 0.4
		for row in 2:
			_block(at, 0.06 + row * 0.92, 0.482, 0.36, 0.88, 0.012, color, 0.008)
			_block(at + 0.12, 0.5 + row * 0.92, 0.49, 0.025, 0.09, 0.015, STEEL, 0.004)
			for slit in 3:
				_block(at, 0.76 + row * 0.92 + slit * 0.035, 0.49, 0.2, 0.012, 0.004, color.darkened(0.4), 0.0)
	_solid(0, 0.24, width, 0.48, 1.9)


## Low bench to sit on.
func seat_bench(x: float, y: float, z: float, yaw: float, width: float, wood: Color) -> void:
	_place(x, y, z, yaw)
	for i in 3:
		_block(0, 0.42, -0.12 + i * 0.12, width, 0.035, 0.1, wood, 0.01)
	for side: float in [-1.0, 1.0]:
		_block(side * (width * 0.5 - 0.15), 0, 0, 0.05, 0.42, 0.34, IRON, 0.008)
	_solid(0, 0, width, 0.36, 0.46)


func water_cooler(x: float, y: float, z: float, yaw: float) -> void:
	_place(x, y, z, yaw)
	_block(0, 0, 0.17, 0.32, 1.0, 0.34, WHITE, 0.02)
	cylinder(Vector3(0, 1.0, 0.17), 0.13, 0.36, Color(0.62, 0.82, 0.95), 0.11, 14)
	_block(0, 0.62, 0.345, 0.2, 0.2, 0.02, STEEL.darkened(0.2), 0.0)
	for i in 2:
		_block(-0.05 + i * 0.1, 0.72, 0.36, 0.03, 0.03, 0.03, BLUE if i == 0 else RED, 0.004)
	_solid(0, 0.17, 0.32, 0.34, 1.3)
