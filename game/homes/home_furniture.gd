class_name HomeFurniture
extends HomeKit
## Furniture from soft boxes, cylinders and balls. Every piece stands with its back at (x, z) and
## faces +Z, turned by `yaw` degrees: 90 faces +X, 180 faces -Z, -90 faces -X.

const CORNERS: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]


# --- Living room ----------------------------------------------------------------------------

func sofa(x: float, y: float, z: float, yaw: float, width: float, color: Color, cushion: Color) -> void:
	_place(x, y, z, yaw)
	_block(0, 0.1, 0.45, width, 0.26, 0.84, color, 0.05)
	_block(0, 0.3, 0.13, width, 0.52, 0.24, color, 0.09)
	for side: float in [-1.0, 1.0]:
		_block(side * (width * 0.5 - 0.1), 0.1, 0.45, 0.22, 0.52, 0.88, color, 0.08)
		_block(side * (width * 0.5 - 0.1), 0.0, 0.12, 0.06, 0.1, 0.06, WALNUT)
		_block(side * (width * 0.5 - 0.1), 0.0, 0.78, 0.06, 0.1, 0.06, WALNUT)
	var seats := maxi(1, roundi((width - 0.4) / 0.75))
	var seat := (width - 0.44) / seats
	for i in seats:
		_block(-width * 0.5 + 0.22 + seat * (i + 0.5), 0.34, 0.54, seat - 0.02, 0.15, 0.68, color.lightened(0.1), 0.05)
	var sides: Array[float] = [0.0]
	if seats > 1:
		sides = [-1.0, 1.0]
	for side in sides:
		box(Vector3(side * (width * 0.5 - 0.45), 0.66, 0.34), Vector3(0.4, 0.38, 0.14), cushion, 0.06, PLAIN, [],
				Basis(Vector3.RIGHT, -0.3) * Basis(Vector3.BACK, side * 0.15))
	_solid(0, 0.45, width, 0.9, 0.8)


func coffee_table(x: float, y: float, z: float, yaw: float, color: Color, is_round: bool = false) -> void:
	_place(x, y, z, yaw)
	if is_round:
		cylinder(Vector3(0, 0.38, 0), 0.45, 0.05, color, -1.0, 20)
		for i in 3:
			var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 3.0)
			_rod(out * 0.14 + Vector3.UP * 0.39, out * 0.34, 0.025, WALNUT)
	else:
		_block(0, 0.36, 0, 1.1, 0.06, 0.6, color, 0.02)
		_block(0, 0.14, 0, 0.96, 0.03, 0.48, color)
		for side in CORNERS:
			_block(side.x * 0.48, 0, side.y * 0.24, 0.06, 0.36, 0.06, color.darkened(0.1))
	mug(Vector3(0.18, 0.43, 0.08), RED)
	_block(-0.18, 0.43, -0.05, 0.28, 0.025, 0.2, BLUE, 0.005)
	_block(-0.17, 0.455, -0.04, 0.24, 0.02, 0.18, YELLOW, 0.005)
	_solid(0, 0, 0.9 if is_round else 1.1, 0.9 if is_round else 0.6, 0.45)


func tv_unit(x: float, y: float, z: float, yaw: float, width: float, color: Color) -> void:
	_place(x, y, z, yaw)
	_block(0, 0.1, 0.22, width, 0.4, 0.42, color, 0.02)
	_block(0, 0.0, 0.22, width - 0.2, 0.1, 0.34, DARK)
	for i in 3:
		_block((i - 1) * width / 3.0, 0.14, 0.43, width / 3.0 - 0.04, 0.32, 0.03, color.lightened(0.15))
	_block(0, 0.5, 0.2, 0.4, 0.03, 0.2, DARK)
	_block(0, 0.53, 0.18, 0.08, 0.1, 0.04, DARK)
	box(Vector3(0, 0.95, 0.18), Vector3(1.35, 0.78, 0.05), DARK, 0.015)
	box(Vector3(0, 0.95, 0.207), Vector3(1.29, 0.72, 0.005), Color("8fcbe8"), 0.0, GLOW)
	box(Vector3(0, 0.7, 0.211), Vector3(1.29, 0.22, 0.003), Color("86bf5a"), 0.0, GLOW)
	ball(Vector3(0.4, 1.14, 0.211), Vector3(0.07, 0.07, 0.002), Color("fff0a0"), 12, 4, GLOW)
	potted_plant(Vector3(-width * 0.5 + 0.18, 0.5, 0.22), 0.3)
	_solid(0, 0.22, width, 0.44, 1.0)


func bookshelf(x: float, y: float, z: float, yaw: float, width: float, height: float, color: Color, seed_value: int) -> void:
	_place(x, y, z, yaw)
	var random := RandomNumberGenerator.new()
	random.seed = seed_value
	_block(0, 0, 0.02, width, height, 0.03, color.darkened(0.12), 0.0)
	for side: float in [-1.0, 1.0]:
		_block(side * (width * 0.5 - 0.02), 0, 0.17, 0.04, height, 0.32, color)
	var levels := maxi(2, roundi(height / 0.38))
	for i in levels + 1:
		var base := (height - 0.04) * i / levels
		_block(0, base, 0.17, width - 0.04, 0.04, 0.32, color)
		if i == levels:
			break
		var at := -width * 0.5 + 0.08
		while at < width * 0.5 - 0.12:
			if random.randf() < 0.18:
				if random.randf() < 0.5:
					ball(Vector3(at + 0.1, base + 0.12, 0.18), Vector3(0.07, 0.08, 0.07), _random_color(random), 10, 6)
				at += 0.24
				continue
			var thick := random.randf_range(0.03, 0.06)
			var tall := random.randf_range(0.18, 0.28)
			_block(at + thick * 0.5, base + 0.04, 0.17, thick - 0.004, tall, 0.2, _random_color(random), 0.004)
			at += thick
	_solid(0, 0.17, width, 0.34, height)


func fireplace(x: float, y: float, z: float, yaw: float, color: Color) -> void:
	_place(x, y, z, yaw)
	for side: float in [-1.0, 1.0]:
		_block(side * 0.56, 0, 0.2, 0.28, 1.05, 0.4, color, 0.02)
	_block(0, 0.75, 0.2, 0.9, 0.3, 0.4, color, 0.0)
	_block(0, 1.05, 0.22, 1.6, 0.07, 0.5, OAK, 0.02)
	_block(0, 1.12, 0.12, 1.0, 1.63, 0.24, color, 0.0)
	_block(0, 0, 0.04, 0.9, 0.75, 0.06, DARK, 0.0)
	_block(0, 0, 0.3, 1.4, 0.05, 0.62, Color("7c7f84"))
	for i in 3:
		_rod(Vector3(-0.25, 0.12 + 0.05 * (i % 2), 0.16 + i * 0.07), Vector3(0.25, 0.12 + 0.05 * (i % 2), 0.2 + i * 0.05), 0.045, WALNUT)
		cylinder(Vector3(-0.14 + i * 0.14, 0.16, 0.22), 0.07, 0.24 + 0.1 * (i % 2), [RED, YELLOW, Color("f08a35")][i], 0.0, 8, GLOW)
	light(Vector3(0, 0.5, 0.7), Color("ff9a4a"), 0.8, 3.0)
	mug(Vector3(0.5, 1.12, 0.3), BLUE)
	_solid(0, 0.25, 1.5, 0.5, 2.6)


func rug(x: float, y: float, z: float, yaw: float, width: float, depth: float, color: Color, stripe: Color) -> void:
	_place(x, y, z, yaw)
	_block(0, 0.004, 0, width, 0.014, depth, color, 0.006)
	_block(0, 0.004, 0, width - 0.24, 0.017, depth - 0.24, stripe, 0.0)
	_block(0, 0.004, 0, width - 0.36, 0.02, depth - 0.36, color, 0.0)


func round_rug(x: float, y: float, z: float, radius: float, color: Color, inner: Color) -> void:
	_place(x, y, z, 0.0)
	cylinder(Vector3(0, 0.004, 0), radius, 0.014, color, -1.0, 28)
	cylinder(Vector3(0, 0.005, 0), radius * 0.72, 0.016, inner, -1.0, 28)
	cylinder(Vector3(0, 0.006, 0), radius * 0.4, 0.018, color, -1.0, 28)


func plant(x: float, y: float, z: float, height: float, pot: Color) -> void:
	_place(x, y, z, x * 40.0)
	cylinder(Vector3.ZERO, 0.15, 0.32, pot, 0.2, 14)
	cylinder(Vector3(0, 0.3, 0), 0.18, 0.025, Color("5a4232"), -1.0, 14)
	_rod(Vector3(0, 0.3, 0), Vector3(0.02, height * 0.75, 0), 0.02, WALNUT)
	for i in 7:
		var turn := TAU * i / 7.0
		var up := height * (0.55 + 0.4 * (i % 3) / 2.0)
		ball(Vector3(cos(turn) * 0.2, up, sin(turn) * 0.2), Vector3(0.2, 0.14, 0.2), LEAF if i % 2 == 0 else LEAF_DARK, 8, 6)
	ball(Vector3(0, height, 0), Vector3(0.2, 0.18, 0.2), LEAF, 8, 6)
	_solid(0, 0, 0.36, 0.36, 1.2)


## Small plant on a table or window sill, at a point relative to the piece it stands on.
func potted_plant(at: Vector3, height: float, flower: Color = LEAF) -> void:
	cylinder(at, 0.05, 0.1, CREAM, 0.065, 12)
	for i in 5:
		var turn := TAU * i / 5.0
		ball(at + Vector3(cos(turn) * 0.05, height * 0.65, sin(turn) * 0.05), Vector3(0.055, height * 0.3, 0.055),
				LEAF if i % 2 == 0 else LEAF_DARK, 8, 5)
	if flower != LEAF:
		for i in 3:
			ball(at + Vector3(cos(i * 2.1) * 0.06, height, sin(i * 2.1) * 0.06), Vector3(0.04, 0.04, 0.04), flower, 8, 5)


func floor_lamp(x: float, y: float, z: float, color: Color) -> void:
	_place(x, y, z, 0.0)
	cylinder(Vector3.ZERO, 0.15, 0.03, DARK, -1.0, 16)
	cylinder(Vector3(0, 0.03, 0), 0.015, 1.4, DARK, -1.0, 8)
	cylinder(Vector3(0, 1.4, 0), 0.22, 0.28, color.lerp(Color("fff0c8"), 0.5), 0.14, 16, GLOW)
	light(Vector3(0, 1.5, 0), WARM, 0.45, 3.5)
	_solid(0, 0, 0.3, 0.3, 1.4)


## `motif` 0 landscape, 1 cow, 2 flowers, 3 shapes, 4 tractor.
func picture(x: float, y: float, z: float, yaw: float, size: float, motif: int) -> void:
	_place(x, y, z, yaw)
	var sky: Color = [Color("bfe0ee"), Color("cfe8c8"), CREAM, Color("f3d9c8"), Color("f5e3b0")][motif % 5]
	box(Vector3(0, 0, 0.015), Vector3(size * 1.3, size, 0.03), WALNUT if motif % 2 == 0 else DARK, 0.008)
	box(Vector3(0, 0, 0.032), Vector3(size * 1.18, size * 0.88, 0.005), sky)
	pen = pen * Transform3D(Basis.from_scale(Vector3(size, size, 1.0)), Vector3(0, 0, 0.036))
	match motif % 5:
		0:
			_disc(0.3, 0.2, 0.1, 0.1, YELLOW)
			box(Vector3(0, -0.28, 0), Vector3(1.18, 0.32, 0.004), LEAF)
			_disc(-0.2, -0.12, 0.28, 0.14, LEAF_DARK)
			_disc(0.28, -0.13, 0.22, 0.1, LEAF_DARK)
		1:
			box(Vector3(0, -0.33, 0), Vector3(1.18, 0.22, 0.004), LEAF)
			box(Vector3(0.02, 0.02, 0.002), Vector3(0.5, 0.28, 0.004), WHITE)
			for leg: float in [-0.2, -0.12, 0.16, 0.24]:
				box(Vector3(leg, -0.2, 0.002), Vector3(0.05, 0.2, 0.004), WHITE)
			_disc(-0.08, 0.06, 0.1, 0.08, DARK, 0.004)
			_disc(0.16, -0.02, 0.08, 0.07, DARK, 0.004)
			_disc(-0.32, 0.12, 0.1, 0.12, DARK)
			_disc(-0.36, 0.04, 0.07, 0.05, PINK, 0.004)
		2:
			for i in 4:
				box(Vector3(-0.3 + i * 0.2, -0.12, 0), Vector3(0.02, 0.42, 0.004), LEAF_DARK)
				_disc(-0.3 + i * 0.2, 0.12 + 0.06 * (i % 2), 0.09, 0.11, [RED, YELLOW, PINK, BLUE][i])
		3:
			_disc(-0.22, 0.05, 0.24, 0.24, RED)
			box(Vector3(0.18, -0.06, 0.003), Vector3(0.4, 0.4, 0.004), BLUE)
			_disc(0.28, 0.18, 0.14, 0.14, YELLOW, 0.006)
		4:
			box(Vector3(0, -0.34, 0), Vector3(1.18, 0.2, 0.004), Color("c79a55"))
			box(Vector3(0.12, 0.0, 0.002), Vector3(0.52, 0.2, 0.004), LEAF_DARK)
			box(Vector3(-0.12, 0.16, 0.002), Vector3(0.24, 0.26, 0.004), LEAF_DARK)
			box(Vector3(-0.12, 0.18, 0.003), Vector3(0.16, 0.16, 0.005), CREAM)
			_disc(-0.16, -0.14, 0.18, 0.18, DARK, 0.004)
			_disc(-0.16, -0.14, 0.08, 0.08, YELLOW, 0.008)
			_disc(0.3, -0.2, 0.11, 0.11, DARK, 0.004)
			_disc(0.3, -0.2, 0.05, 0.05, YELLOW, 0.008)


func _disc(x: float, y: float, width: float, height: float, color: Color, lift: float = 0.002) -> void:
	ball(Vector3(x, y, lift), Vector3(width, height, 0.003), color, 14, 4)


func wall_clock(x: float, y: float, z: float, yaw: float, color: Color) -> void:
	_place(x, y, z, yaw)
	var flat := Basis(Vector3.RIGHT, PI * 0.5)
	cylinder(Vector3.ZERO, 0.17, 0.04, color, -1.0, 20, PLAIN, flat)
	cylinder(Vector3(0, 0, 0.005), 0.145, 0.04, WHITE, -1.0, 20, PLAIN, flat)
	box(Vector3(0, 0.045, 0.048), Vector3(0.014, 0.09, 0.004), DARK)
	box(Vector3(0.04, 0.02, 0.048), Vector3(0.09, 0.014, 0.004), DARK, 0.0, PLAIN, [], Basis(Vector3.BACK, 0.4))


## Side table with a notebook and a small lamp, below a picture of a floppy disk. Here the player saves the game.
func save_point(x: float, y: float, z: float, yaw: float) -> void:
	_place(x, y, z, yaw)
	_block(0, 0.68, 0.17, 0.54, 0.04, 0.34, WALNUT, 0.012)
	_block(0, 0.2, 0.17, 0.46, 0.03, 0.28, WALNUT, 0.008)
	for side in CORNERS:
		_block(side.x * 0.24, 0, 0.17 + side.y * 0.14, 0.04, 0.68, 0.04, WALNUT.darkened(0.1))
	var book := Basis(Vector3.UP, 0.15)
	box(Vector3(0.07, 0.735, 0.19), Vector3(0.22, 0.03, 0.28), WHITE, 0.0, PLAIN, [], book)
	box(Vector3(0.07, 0.755, 0.19), Vector3(0.24, 0.012, 0.3), RED, 0.004, PLAIN, [], book)
	box(Vector3(0.07, 0.763, 0.19), Vector3(0.12, 0.006, 0.08), CREAM, 0.0, PLAIN, [], book)
	_rod(Vector3(0.22, 0.73, 0.1), Vector3(0.24, 0.73, 0.27), 0.007, BLUE)
	cylinder(Vector3(-0.17, 0.72, 0.13), 0.05, 0.015, DARK, -1.0, 12)
	cylinder(Vector3(-0.17, 0.73, 0.13), 0.01, 0.2, DARK, -1.0, 6)
	cylinder(Vector3(-0.17, 0.91, 0.13), 0.085, 0.12, Color("ffe9b8"), 0.05, 14, GLOW)
	light(Vector3(-0.05, 1.1, 0.35), WARM, 0.3, 1.8)
	box(Vector3(0, 1.5, 0.015), Vector3(0.4, 0.4, 0.03), WHITE, 0.01)
	box(Vector3(0, 1.5, 0.034), Vector3(0.28, 0.28, 0.012), BLUE, 0.004)
	box(Vector3(0.015, 1.59, 0.042), Vector3(0.15, 0.09, 0.006), STEEL)
	box(Vector3(0.05, 1.59, 0.046), Vector3(0.03, 0.06, 0.004), DARK)
	box(Vector3(0, 1.44, 0.042), Vector3(0.2, 0.13, 0.006), CREAM)
	_solid(0, 0.17, 0.54, 0.34, 0.75)


## Small steel safe with a brass dial, for the items and the money of the player.
func safe(x: float, y: float, z: float, yaw: float) -> void:
	_place(x, y, z, yaw)
	var steel := Color("4d5a55")
	var brass := Color("d9b45a")
	var flat := Basis(Vector3.RIGHT, PI * 0.5)
	for side in CORNERS:
		_block(side.x * 0.17, 0, 0.19 + side.y * 0.13, 0.06, 0.04, 0.06, DARK, 0.0)
	_block(0, 0.04, 0.19, 0.46, 0.5, 0.36, steel, 0.025)
	_block(0, 0.08, 0.375, 0.38, 0.42, 0.014, steel.lightened(0.12), 0.008)
	for spot: float in [0.14, 0.4]:
		_block(-0.2, spot, 0.378, 0.03, 0.07, 0.02, DARK, 0.006)
	cylinder(Vector3(-0.04, 0.33, 0.382), 0.065, 0.02, brass, -1.0, 18, PLAIN, flat)
	cylinder(Vector3(-0.04, 0.33, 0.4), 0.03, 0.022, DARK, -1.0, 12, PLAIN, flat)
	box(Vector3(-0.04, 0.38, 0.404), Vector3(0.012, 0.03, 0.004), WHITE)
	_rod(Vector3(0.11, 0.24, 0.4), Vector3(0.11, 0.38, 0.4), 0.014, brass)
	_block(0.11, 0.3, 0.382, 0.03, 0.03, 0.02, brass, 0.004)
	_block(0, 0.47, 0.378, 0.16, 0.035, 0.006, brass, 0.002)
	_solid(0, 0.19, 0.46, 0.38, 0.54)


## Army green crate with open tins of pellets on it. Here the player buys pellets for the air rifle.
func ammo_crate(x: float, y: float, z: float, yaw: float) -> void:
	_place(x, y, z, yaw)
	var green := Color("5c6b3c")
	_block(0, 0, 0.22, 0.74, 0.4, 0.42, green, 0.015)
	_block(0, 0.4, 0.22, 0.78, 0.05, 0.46, green.darkened(0.12), 0.012)
	for side: float in [-1.0, 1.0]:
		_block(side * 0.26, 0, 0.435, 0.07, 0.4, 0.012, green.darkened(0.25), 0.0)
		_rod(Vector3(side * 0.38, 0.2, 0.14), Vector3(side * 0.38, 0.2, 0.3), 0.014, CREAM)
	_block(0, 0.16, 0.433, 0.3, 0.14, 0.008, YELLOW, 0.0)
	_block(0, 0.2, 0.438, 0.22, 0.025, 0.004, DARK, 0.0)
	var tins: PackedColorArray = [RED, YELLOW, STEEL]
	for i in 3:
		var at := Vector3(-0.22 + i * 0.2, 0.45, 0.2 + 0.06 * (i % 2))
		cylinder(at, 0.055, 0.028, tins[i], -1.0, 14)
		cylinder(at + Vector3.UP * 0.028, 0.045, 0.003, DARK, -1.0, 14)
	cylinder(Vector3(0.24, 0.45, 0.3), 0.055, 0.008, RED.darkened(0.15), -1.0, 14)
	_solid(0, 0.22, 0.78, 0.46, 0.5)


# --- Kitchen and dining ---------------------------------------------------------------------

func mug(at: Vector3, color: Color) -> void:
	cylinder(at, 0.035, 0.085, color, 0.04, 10)


func chair(x: float, y: float, z: float, yaw: float, wood: Color, seat: Color) -> void:
	_place(x, y, z, yaw)
	for side: float in [-1.0, 1.0]:
		_block(side * 0.18, 0, 0.04, 0.04, 0.9, 0.04, wood)
		_block(side * 0.18, 0, 0.4, 0.04, 0.44, 0.04, wood)
	_block(0, 0.42, 0.22, 0.42, 0.06, 0.42, seat, 0.025)
	_block(0, 0.62, 0.04, 0.38, 0.24, 0.035, wood, 0.015)
	_solid(0, 0.22, 0.4, 0.42, 0.9)


## Table with chairs on the long sides, centered at (x, z). The long side runs along X.
func dining_table(x: float, y: float, z: float, yaw: float, length: float, color: Color, seat: Color,
		has_high_chair: bool = false) -> void:
	var base := Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), Vector3(x, y, z))
	pen = base
	_block(0, 0.7, 0, length, 0.06, 0.9, color, 0.025)
	for side in CORNERS:
		_block(side.x * (length * 0.5 - 0.1), 0, side.y * 0.36, 0.08, 0.7, 0.08, color.darkened(0.08))
	_solid(0, 0, length, 0.9, 0.76)
	var count := maxi(1, roundi(length / 0.75))
	for i in count:
		var along := -length * 0.5 + length * (i + 0.5) / count
		for side: float in [-1.0, 1.0]:
			pen = base
			cylinder(Vector3(along, 0.76, side * 0.28), 0.12, 0.012, WHITE, 0.13, 16)
			var at := base * Vector3(along, 0, side * 0.82)
			if has_high_chair and i == 0 and side > 0.0:
				high_chair(at.x, at.y, at.z, yaw + 180.0)
			else:
				chair(at.x, at.y, at.z, yaw + (180.0 if side > 0.0 else 0.0), color.darkened(0.05), seat)
	pen = base
	cylinder(Vector3(0, 0.76, 0), 0.14, 0.07, BLUE, 0.2, 16)
	for i in 5:
		var turn := TAU * i / 5.0
		ball(Vector3(cos(turn) * 0.09, 0.86, sin(turn) * 0.09), Vector3(0.055, 0.055, 0.055), FRUIT[i % 4], 8, 6)


func high_chair(x: float, y: float, z: float, yaw: float) -> void:
	_place(x, y, z, yaw)
	for side: float in [-1.0, 1.0]:
		_rod(Vector3(side * 0.22, 0, 0.0), Vector3(side * 0.16, 0.85, 0.12), 0.02, PINE)
		_rod(Vector3(side * 0.22, 0, 0.46), Vector3(side * 0.16, 0.6, 0.34), 0.02, PINE)
	_block(0, 0.55, 0.24, 0.36, 0.05, 0.32, YELLOW, 0.02)
	_block(0, 0.6, 0.1, 0.36, 0.36, 0.04, YELLOW, 0.015)
	_block(0, 0.76, 0.42, 0.42, 0.03, 0.24, WHITE, 0.012)
	_solid(0, 0.23, 0.44, 0.46, 0.95)


## Kitchen with a sink, a stove and wall cabinets.
func kitchen(x: float, y: float, z: float, yaw: float, width: float, front: Color, top: Color,
		has_wall_cabinets: bool = true, tile: Color = WHITE) -> void:
	_place(x, y, z, yaw)
	_block(0, 0, 0.28, width - 0.04, 0.1, 0.5, DARK, 0.0)
	_block(0, 0.1, 0.3, width, 0.78, 0.58, front.darkened(0.1), 0.0)
	_block(0, 0.88, 0.31, width + 0.02, 0.04, 0.64, top, 0.012)
	var doors := maxi(2, roundi(width / 0.6))
	var part := width / doors
	for i in doors:
		var at := -width * 0.5 + part * (i + 0.5)
		_block(at, 0.13, 0.6, part - 0.025, 0.73, 0.02, front, 0.008)
		_block(at, 0.78, 0.625, part * 0.4, 0.02, 0.025, STEEL, 0.006)
	var columns := roundi(width / 0.2)
	for row in 3:
		for column in columns:
			_block(-width * 0.5 + width * (column + 0.5) / columns, 0.93 + row * 0.17, 0.005, width / columns - 0.008, 0.162, 0.012,
					tile.darkened(0.05 * ((row + column) % 2)), 0.004)
	# Sink.
	var sink := -width * 0.22
	_block(sink, 0.915, 0.32, 0.52, 0.012, 0.42, STEEL, 0.004)
	_block(sink, 0.92, 0.32, 0.42, 0.01, 0.32, STEEL.darkened(0.35), 0.0)
	_rod(Vector3(sink, 0.92, 0.1), Vector3(sink, 1.2, 0.1), 0.015, STEEL)
	_rod(Vector3(sink, 1.19, 0.1), Vector3(sink, 1.17, 0.28), 0.013, STEEL)
	# Stove with a pan.
	var stove := width * 0.24
	_block(stove, 0.92, 0.32, 0.58, 0.012, 0.48, DARK, 0.004)
	_block(stove, 0.2, 0.612, 0.52, 0.42, 0.02, DARK, 0.01)
	cylinder(Vector3(stove - 0.13, 0.932, 0.24), 0.11, 0.12, RED, -1.0, 16)
	cylinder(Vector3(stove - 0.13, 1.052, 0.24), 0.115, 0.015, RED.darkened(0.2), 0.02, 16)
	cylinder(Vector3(stove + 0.15, 0.932, 0.4), 0.09, 0.012, STEEL.darkened(0.3), -1.0, 16)
	# Things on the worktop.
	potted_plant(Vector3(-width * 0.5 + 0.14, 0.92, 0.2), 0.24)
	_block(0.05, 0.92, 0.12, 0.3, 0.22, 0.03, OAK, 0.01)
	cylinder(Vector3(width * 0.5 - 0.16, 0.92, 0.2), 0.06, 0.2, CREAM, 0.055, 12)
	if has_wall_cabinets:
		for i in doors:
			var at := -width * 0.5 + part * (i + 0.5)
			if absf(at - stove) < part * 0.5:
				_block(at, 1.6, 0.17, part - 0.04, 0.12, 0.34, STEEL, 0.02)
				_block(at, 1.72, 0.14, 0.24, 1.0, 0.24, STEEL, 0.0)
				continue
			_block(at, 1.5, 0.17, part - 0.01, 0.72, 0.32, front.darkened(0.08), 0.0)
			_block(at, 1.51, 0.335, part - 0.03, 0.7, 0.02, front, 0.008)
			_block(at + part * 0.32, 1.56, 0.355, 0.02, 0.14, 0.02, STEEL, 0.006)
	else:
		_block(0, 1.55, 0.13, width * 0.8, 0.04, 0.24, OAK)
		for i in roundi(width * 3.0):
			mug(Vector3(-width * 0.36 + i * 0.22, 1.59, 0.13), FRUIT[i % 5])
	_solid(0, 0.31, width, 0.62, 0.95)


func fridge(x: float, y: float, z: float, yaw: float, color: Color) -> void:
	_place(x, y, z, yaw)
	_block(0, 0.03, 0.32, 0.64, 1.85, 0.62, color, 0.04)
	_block(0, 0.68, 0.635, 0.64, 0.012, 0.01, color.darkened(0.4), 0.0)
	for spot: float in [0.5, 0.95]:
		_block(-0.24, spot, 0.65, 0.03, 0.3, 0.04, STEEL, 0.01)
	_block(0.1, 1.3, 0.632, 0.18, 0.24, 0.006, CREAM, 0.0)
	_block(0.07, 1.36, 0.637, 0.06, 0.06, 0.006, RED, 0.0)
	_block(0.13, 1.4, 0.637, 0.05, 0.08, 0.006, YELLOW, 0.0)
	_solid(0, 0.32, 0.64, 0.64, 1.9)


## Kitchen island with stools on the +Z side.
func island(x: float, y: float, z: float, yaw: float, width: float, front: Color, top: Color) -> void:
	_place(x, y, z, yaw)
	_block(0, 0, 0.32, width - 0.1, 0.9, 0.56, front, 0.01)
	_block(0, 0.9, 0.4, width, 0.05, 0.84, top, 0.015)
	var stools := roundi(width / 0.65)
	for i in stools:
		var at := -width * 0.5 + width * (i + 0.5) / stools
		cylinder(Vector3(at, 0.62, 0.95), 0.17, 0.06, YELLOW, -1.0, 16)
		cylinder(Vector3(at, 0.02, 0.95), 0.025, 0.6, STEEL, -1.0, 8)
		cylinder(Vector3(at, 0, 0.95), 0.16, 0.02, STEEL, -1.0, 16)
	cylinder(Vector3(-width * 0.25, 0.95, 0.4), 0.13, 0.07, WHITE, 0.19, 16)
	for i in 5:
		var turn := TAU * i / 5.0
		ball(Vector3(-width * 0.25 + cos(turn) * 0.08, 1.04, 0.4 + sin(turn) * 0.08), Vector3(0.05, 0.05, 0.05), FRUIT[i], 8, 6)
	potted_plant(Vector3(width * 0.3, 0.95, 0.35), 0.3, PINK)
	_solid(0, 0.57, width, 1.14, 0.95)


# --- Bedrooms -------------------------------------------------------------------------------

func bed(x: float, y: float, z: float, yaw: float, width: float, wood: Color, blanket: Color, length: float = 2.1) -> void:
	_place(x, y, z, yaw)
	_block(0, 0, 0.04, width + 0.1, 1.0, 0.07, wood, 0.02)
	_block(0, 0.12, length * 0.5, width + 0.04, 0.2, length, wood, 0.02)
	for side: float in [-1.0, 1.0]:
		_block(side * width * 0.45, 0, length - 0.08, 0.08, 0.14, 0.08, wood)
	_block(0, 0.3, length * 0.5 + 0.03, width - 0.04, 0.2, length - 0.1, WHITE, 0.06)
	_block(0, 0.34, length * 0.64, width + 0.04, 0.21, length * 0.7, blanket, 0.07)
	_block(0, 0.36, length * 0.3, width + 0.05, 0.205, 0.24, blanket.lightened(0.35), 0.06)
	var pillows := 2 if width > 1.2 else 1
	for i in pillows:
		box(Vector3((i - (pillows - 1) * 0.5) * width * 0.48, 0.56, 0.28), Vector3(minf(0.62, width * 0.7), 0.14, 0.38),
				Color("fdfbf6"), 0.06, PLAIN, [], Basis(Vector3.RIGHT, -0.2))
	_solid(0, length * 0.5, width + 0.06, length, 0.6)


func nightstand(x: float, y: float, z: float, yaw: float, color: Color) -> void:
	_place(x, y, z, yaw)
	_block(0, 0.06, 0.2, 0.42, 0.44, 0.38, color, 0.02)
	_block(0, 0.28, 0.395, 0.36, 0.17, 0.02, color.lightened(0.14), 0.008)
	cylinder(Vector3(0, 0.5, 0.2), 0.05, 0.14, BLUE, 0.03, 12)
	cylinder(Vector3(0, 0.62, 0.2), 0.12, 0.15, Color("ffe9b8"), 0.08, 14, GLOW)
	light(Vector3(0, 0.75, 0.3), WARM, 0.3, 2.2)
	_solid(0, 0.2, 0.42, 0.4, 0.6)


func wardrobe(x: float, y: float, z: float, yaw: float, width: float, color: Color) -> void:
	_place(x, y, z, yaw)
	_block(0, 0, 0.3, width, 2.1, 0.58, color.darkened(0.08), 0.015)
	var doors := maxi(2, roundi(width / 0.55))
	for i in doors:
		var at := -width * 0.5 + width * (i + 0.5) / doors
		_block(at, 0.08, 0.6, width / doors - 0.03, 1.94, 0.025, color, 0.01)
		_block(at + (0.18 if i % 2 == 0 else -0.18), 1.0, 0.63, 0.02, 0.2, 0.025, WALNUT, 0.008)
	_solid(0, 0.31, width, 0.62, 2.1)


func dresser(x: float, y: float, z: float, yaw: float, width: float, color: Color) -> void:
	_place(x, y, z, yaw)
	_block(0, 0.08, 0.22, width, 0.76, 0.42, color, 0.02)
	_block(0, 0, 0.22, width - 0.1, 0.08, 0.36, DARK, 0.0)
	for row in 3:
		for side: float in [-1.0, 1.0]:
			_block(side * width * 0.245, 0.12 + row * 0.24, 0.43, width * 0.47, 0.21, 0.02, color.lightened(0.12), 0.008)
			_block(side * width * 0.245, 0.22 + row * 0.24, 0.45, 0.12, 0.02, 0.02, WALNUT, 0.006)
	potted_plant(Vector3(-width * 0.34, 0.84, 0.2), 0.28, YELLOW)
	_block(width * 0.2, 0.84, 0.2, 0.2, 0.16, 0.03, WALNUT, 0.008)
	_solid(0, 0.22, width, 0.44, 0.9)


func desk(x: float, y: float, z: float, yaw: float, color: Color) -> void:
	_place(x, y, z, yaw)
	_block(0, 0.7, 0.34, 1.4, 0.05, 0.66, color, 0.015)
	for side: float in [-1.0, 1.0]:
		_block(side * 0.64, 0, 0.34, 0.06, 0.7, 0.58, DARK)
	_block(0, 0.75, 0.2, 0.26, 0.02, 0.18, DARK)
	_block(0, 0.77, 0.16, 0.05, 0.14, 0.03, DARK)
	box(Vector3(0, 1.08, 0.17), Vector3(0.74, 0.44, 0.03), DARK, 0.012)
	box(Vector3(0, 1.08, 0.187), Vector3(0.7, 0.4, 0.004), Color("9fd2c9"), 0.0, GLOW)
	_block(0, 0.75, 0.45, 0.44, 0.02, 0.15, STEEL, 0.006)
	mug(Vector3(0.45, 0.75, 0.4), YELLOW)
	_solid(0, 0.34, 1.4, 0.68, 0.8)
	pen = pen * Transform3D(Basis(Vector3.UP, PI * 0.9), Vector3(0.05, 0, 1.35))
	_block(0, 0.44, 0.24, 0.48, 0.09, 0.46, BLUE, 0.04)
	_block(0, 0.6, 0.03, 0.44, 0.5, 0.08, BLUE, 0.035)
	cylinder(Vector3(0, 0.06, 0.24), 0.03, 0.4, STEEL, -1.0, 8)
	cylinder(Vector3(0, 0.0, 0.24), 0.24, 0.06, DARK, 0.08, 10)
	_solid(0, 0.24, 0.46, 0.46, 1.0)


# --- Hall and bathroom ----------------------------------------------------------------------

func coat_rack(x: float, y: float, z: float, yaw: float, width: float = 1.0) -> void:
	_place(x, y, z, yaw)
	_block(0, 1.66, 0.02, width, 0.12, 0.03, OAK)
	var coats: PackedColorArray = [BLUE, YELLOW, LEAF_DARK, RED]
	var count := roundi(width / 0.25)
	for i in count:
		var at := -width * 0.5 + width * (i + 0.5) / count
		_rod(Vector3(at, 1.7, 0.03), Vector3(at, 1.74, 0.1), 0.012, DARK)
		if i % 4 != 3:
			_block(at, 1.02, 0.11, 0.2, 0.68, 0.11, coats[i % 4], 0.05)
	_block(0, 0.0, 0.16, width, 0.06, 0.3, OAK)
	_block(0, 0.34, 0.16, width, 0.05, 0.3, OAK)
	for side: float in [-1.0, 1.0]:
		_block(side * (width * 0.5 - 0.02), 0, 0.16, 0.04, 0.38, 0.3, OAK)
	for i in count:
		for side: float in [-1.0, 1.0]:
			_block(-width * 0.5 + width * (i + 0.5) / count + side * 0.05, 0.06, 0.17, 0.08, 0.09, 0.24, coats[(i + 1) % 4], 0.03)
	_solid(0, 0.16, width, 0.32, 1.3)


func door_mat(x: float, y: float, z: float, yaw: float, color: Color = Color("8a6a4c")) -> void:
	_place(x, y, z, yaw)
	_block(0, 0.004, 0, 0.95, 0.02, 0.6, color, 0.008)
	_block(0, 0.004, 0, 0.8, 0.024, 0.45, color.darkened(0.2), 0.0)


func mirror(x: float, y: float, z: float, yaw: float, width: float, height: float) -> void:
	_place(x, y, z, yaw)
	box(Vector3(0, 0, 0.015), Vector3(width, height, 0.03), OAK, 0.01)
	box(Vector3(0, 0, 0.032), Vector3(width - 0.08, height - 0.08, 0.004), Color("cfe3ea"))


func washbasin(x: float, y: float, z: float, yaw: float, color: Color) -> void:
	_place(x, y, z, yaw)
	_block(0, 0.3, 0.24, 0.9, 0.46, 0.44, color, 0.02)
	_block(0, 0.76, 0.25, 0.94, 0.12, 0.48, WHITE, 0.04)
	_block(0, 0.875, 0.27, 0.6, 0.01, 0.3, Color("d5dee2"), 0.0)
	_rod(Vector3(0, 0.88, 0.08), Vector3(0, 1.02, 0.16), 0.015, STEEL)
	box(Vector3(0, 1.6, 0.02), Vector3(0.8, 0.8, 0.03), Color("cfe3ea"), 0.01)
	_solid(0, 0.24, 0.94, 0.48, 0.9)


func toilet(x: float, y: float, z: float, yaw: float) -> void:
	_place(x, y, z, yaw)
	_block(0, 0, 0.09, 0.4, 0.95, 0.16, WHITE, 0.02)
	cylinder(Vector3(0, 0.05, 0.4), 0.14, 0.34, WHITE, 0.19, 16)
	cylinder(Vector3(0, 0.39, 0.4), 0.21, 0.04, WHITE, -1.0, 18)
	_block(0, 0.88, 0.175, 0.14, 0.05, 0.02, STEEL)
	_solid(0, 0.3, 0.42, 0.6, 0.9)


func bath(x: float, y: float, z: float, yaw: float) -> void:
	_place(x, y, z, yaw)
	_block(0, 0, 0.38, 1.7, 0.56, 0.76, WHITE, 0.06)
	_block(0, 0.555, 0.38, 1.5, 0.012, 0.56, Color("9fd4e6"), 0.0)
	for i in 5:
		ball(Vector3(-0.5 + i * 0.13, 0.57, 0.3 + 0.1 * (i % 2)), Vector3(0.1, 0.07, 0.1), Color("fbfdff"), 8, 6)
	ball(Vector3(0.3, 0.6, 0.4), Vector3(0.07, 0.05, 0.05), YELLOW, 8, 6)
	ball(Vector3(0.35, 0.66, 0.4), Vector3(0.035, 0.035, 0.035), YELLOW, 8, 6)
	_solid(0, 0.38, 1.7, 0.76, 0.7)


# --- Toys and hobbies -----------------------------------------------------------------------

func teddy(x: float, y: float, z: float, yaw: float, color: Color, size: float = 1.0) -> void:
	_place(x, y, z, yaw)
	pen = pen.scaled_local(Vector3.ONE * size)
	ball(Vector3(0, 0.15, 0), Vector3(0.12, 0.15, 0.1), color)
	ball(Vector3(0, 0.36, 0.01), Vector3(0.1, 0.095, 0.09), color)
	ball(Vector3(0, 0.335, 0.085), Vector3(0.045, 0.035, 0.035), color.lightened(0.4), 8, 6)
	ball(Vector3(0, 0.35, 0.118), Vector3(0.014, 0.012, 0.01), DARK, 6, 4)
	for side: float in [-1.0, 1.0]:
		ball(Vector3(side * 0.075, 0.44, 0), Vector3(0.035, 0.035, 0.02), color.darkened(0.1), 8, 6)
		ball(Vector3(side * 0.035, 0.38, 0.09), Vector3(0.012, 0.012, 0.01), DARK, 6, 4)
		ball(Vector3(side * 0.13, 0.2, 0.05), Vector3(0.045, 0.09, 0.045), color, 8, 6)
		ball(Vector3(side * 0.08, 0.05, 0.12), Vector3(0.055, 0.05, 0.1), color, 8, 6)


func toy_blocks(x: float, y: float, z: float, yaw: float) -> void:
	_place(x, y, z, yaw)
	for i in 3:
		_block(i * 0.17 - 0.17, 0, 0, 0.15, 0.15, 0.15, FRUIT[i])
	for i in 2:
		_block(i * 0.17 - 0.085, 0.15, 0, 0.15, 0.15, 0.15, [BLUE, PINK][i])
	_block(0, 0.3, 0, 0.15, 0.15, 0.15, YELLOW)
	box(Vector3(0.45, 0.075, 0.2), Vector3(0.15, 0.15, 0.15), RED, 0.015, PLAIN, [], Basis(Vector3.UP, 0.6))


func toy_train(x: float, y: float, z: float, yaw: float) -> void:
	_place(x, y, z, yaw)
	for i in 4:
		var at := (i - 1.5) * 0.24
		_block(at, 0.04, 0, 0.2, 0.05, 0.12, WALNUT, 0.01)
		_block(at, 0.09, 0, 0.17, 0.08, 0.1, [RED, YELLOW, BLUE, LEAF][i])
		for side in CORNERS:
			cylinder(Vector3(at + side.x * 0.06, 0.035, side.y * 0.065 - 0.01), 0.035, 0.02, DARK, -1.0, 10, PLAIN,
					Basis(Vector3.RIGHT, PI * 0.5))
	cylinder(Vector3(-0.4, 0.16, 0), 0.025, 0.07, DARK, 0.035, 10)
	_block(-0.31, 0.16, 0, 0.07, 0.07, 0.1, RED, 0.01)


func toy_chest(x: float, y: float, z: float, yaw: float, color: Color) -> void:
	_place(x, y, z, yaw)
	_block(0, 0, 0.22, 0.9, 0.42, 0.42, color, 0.02)
	box(Vector3(0, 0.6, 0.02), Vector3(0.92, 0.42, 0.04), color.lightened(0.2), 0.015)
	for i in 6:
		ball(Vector3(-0.33 + i * 0.13, 0.43, 0.14 + 0.14 * (i % 2)), Vector3(0.09, 0.09, 0.09), FRUIT[i % 5], 10, 6)
	_solid(0, 0.22, 0.9, 0.44, 0.6)


func play_tent(x: float, y: float, z: float, yaw: float, color: Color) -> void:
	_place(x, y, z, yaw)
	var top := Vector3(0, 1.5, 0)
	var corners: PackedVector3Array = [Vector3(-0.6, 0, 0.6), Vector3(0.6, 0, 0.6), Vector3(0.6, 0, -0.6), Vector3(-0.6, 0, -0.6)]
	for i in 4:
		var a := corners[i]
		var b := corners[(i + 1) % 4]
		_rod(a, top + (top - a) * 0.12, 0.02, PINE)
		var tint := color if i % 2 == 0 else color.lightened(0.25)
		if i == 0:
			_cloth(top, a, a.lerp(b, 0.3), tint)
			_cloth(top, b.lerp(a, 0.3), b, tint)
		else:
			_cloth(top, a, b, tint)
	_block(0, 0.01, 0.1, 0.9, 0.08, 0.9, CREAM, 0.03)
	_solid(0, 0, 1.2, 1.2, 1.2)


## Triangle that is visible from both sides.
func _cloth(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	var normal := (b - a).cross(c - a).normalized()
	quad([a, c, b, b], normal, color, PLAIN)
	quad([a, b, c, c], -normal, color.darkened(0.2), PLAIN)


func cot(x: float, y: float, z: float, yaw: float, wood: Color, blanket: Color) -> void:
	_place(x, y, z, yaw)
	for side: float in [0.03, 0.67]:
		_block(0, 0.82, side, 1.3, 0.05, 0.05, wood)
		for i in 13:
			_block(-0.6 + i * 0.1, 0.25, side, 0.025, 0.57, 0.025, wood, 0.0)
	for side: float in [-1.0, 1.0]:
		_block(side * 0.64, 0, 0.35, 0.05, 0.95, 0.7, wood, 0.02)
	_block(0, 0.25, 0.35, 1.24, 0.06, 0.64, wood, 0.0)
	_block(0, 0.31, 0.35, 1.2, 0.1, 0.6, WHITE, 0.04)
	_block(0.2, 0.36, 0.35, 0.78, 0.08, 0.6, blanket, 0.03)
	_solid(0, 0.35, 1.34, 0.72, 0.95)


func football(x: float, y: float, z: float) -> void:
	_place(x, y, z, 0.0)
	var middle := Vector3(0, 0.11, 0)
	ball(middle, Vector3(0.11, 0.11, 0.11), WHITE)
	for direction: Vector3 in [Vector3(0.6, 0.6, 0.5), Vector3(-0.7, 0.5, 0.4), Vector3(0, 0.2, 1), Vector3(0.2, 0.9, -0.3),
			Vector3(0.9, -0.1, -0.2), Vector3(-0.6, 0, -0.8)]:
		ball(middle + direction.normalized() * 0.078, Vector3(0.04, 0.04, 0.04), DARK, 8, 6)


func bicycle(x: float, y: float, z: float, yaw: float, color: Color) -> void:
	_place(x, y, z, yaw)
	for side: float in [-0.52, 0.52]:
		var hub := Vector3(side, 0.35, 0.25)
		for i in 18:
			var a := TAU * i / 18.0
			var b := TAU * (i + 1) / 18.0
			_rod(hub + Vector3(cos(a), sin(a), 0) * 0.33, hub + Vector3(cos(b), sin(b), 0) * 0.33, 0.02, DARK)
		for i in 4:
			var spoke := Vector3(cos(PI * i / 4.0), sin(PI * i / 4.0), 0) * 0.32
			_rod(hub - spoke, hub + spoke, 0.004, STEEL)
	var crank := Vector3(-0.05, 0.32, 0.25)
	var saddle := Vector3(-0.2, 0.85, 0.25)
	var head := Vector3(0.36, 0.82, 0.25)
	var rear := Vector3(-0.52, 0.35, 0.25)
	for pair: Array in [[crank, saddle], [crank, head], [saddle.lerp(crank, 0.15), head], [crank, rear],
			[saddle.lerp(crank, 0.2), rear], [head + Vector3(-0.03, 0.16, 0), Vector3(0.52, 0.35, 0.25)]]:
		var from: Vector3 = pair[0]
		var to: Vector3 = pair[1]
		_rod(from, to, 0.022, color)
	_rod(head + Vector3(-0.03, 0.18, -0.25), head + Vector3(-0.03, 0.18, 0.25), 0.015, STEEL)
	box(saddle + Vector3(0, 0.05, 0), Vector3(0.24, 0.06, 0.15), WALNUT, 0.025)
	_solid(0, 0.25, 1.7, 0.4, 1.1)


func _random_color(random: RandomNumberGenerator) -> Color:
	var colors: PackedColorArray = [RED, YELLOW, BLUE, LEAF_DARK, CREAM, PINK, Color("8c6aa5"), Color("3d5a73"), Color("e08a4a")]
	return colors[random.randi() % colors.size()]


# --- Shop -----------------------------------------------------------------------------------

## Shelf with goods on the +Z side, `kind` picks the shapes.
func shop_shelf(x: float, y: float, z: float, yaw: float, width: float, kind: int, height: float = 1.5) -> void:
	_place(x, y, z, yaw)
	var random := RandomNumberGenerator.new()
	random.seed = kind * 31 + roundi(x * 7.0)
	_block(0, 0, 0.02, width, height, 0.04, CREAM, 0.0)
	_block(0, 0, 0.22, width, 0.12, 0.42, LEAF_DARK, 0.0)
	var levels := maxi(2, roundi((height - 0.1) / 0.4))
	for level in levels:
		var base := 0.12 + level * (height - 0.12) / levels
		_block(0, base, 0.22, width, 0.03, 0.4, WHITE, 0.0)
		_block(0, base - 0.02, 0.425, width, 0.05, 0.015, YELLOW, 0.0)
		var at := -width * 0.5 + 0.12
		while at < width * 0.5 - 0.1:
			var color := _random_color(random)
			var shape := (kind + level + random.randi() % 2) % 3
			for i in random.randi_range(2, 4):
				if at > width * 0.5 - 0.1:
					break
				for row in 2:
					_goods(Vector3(at, base + 0.03, 0.14 + row * 0.16), shape, color)
				at += 0.155
			at += 0.06
	_solid(0, 0.21, width, 0.44, height)


func _goods(at: Vector3, shape: int, color: Color) -> void:
	match shape:
		0:
			_block(at.x, at.y, at.z, 0.13, 0.22, 0.1, color, 0.0)
			_block(at.x, at.y + 0.07, at.z + 0.052, 0.08, 0.1, 0.004, WHITE, 0.0)
		1:
			cylinder(at, 0.055, 0.15, color, -1.0, 8)
		2:
			cylinder(at, 0.045, 0.17, color, 0.04, 8)
			cylinder(at + Vector3.UP * 0.17, 0.02, 0.06, WHITE, -1.0, 6)


func fridge_wall(x: float, y: float, z: float, yaw: float, width: float) -> void:
	_place(x, y, z, yaw)
	_block(0, 0, 0.3, width, 2.15, 0.6, WHITE, 0.02)
	_block(0, 1.95, 0.38, width + 0.02, 0.28, 0.76, BLUE, 0.02)
	var doors := roundi(width / 0.8)
	var part := width / doors
	for i in doors:
		var at := -width * 0.5 + part * (i + 0.5)
		box(Vector3(at, 1.04, 0.602), Vector3(part - 0.08, 1.74, 0.01), Color("bcdcea"), 0.0, GLOW)
		for level in 4:
			var base := 0.22 + level * 0.43
			_block(at, base, 0.65, part - 0.08, 0.02, 0.1, STEEL, 0.0)
			for j in 5:
				var color: Color = [WHITE, YELLOW, PINK, BLUE.lightened(0.4), LEAF][(i * 2 + level) % 5]
				var spot := at + (j - 2) * (part - 0.14) / 5.0
				match (i + level) % 3:
					0:
						_block(spot, base + 0.02, 0.65, 0.1, 0.22, 0.07, color, 0.01)
						_block(spot, base + 0.09, 0.686, 0.1, 0.07, 0.004, BLUE, 0.0)
					1:
						cylinder(Vector3(spot, base + 0.02, 0.65), 0.04, 0.12, color, 0.045, 8)
					2:
						_block(spot, base + 0.02, 0.65, 0.11, 0.1, 0.07, color, 0.02)
		box(Vector3(at, 1.04, 0.72), Vector3(part - 0.08, 1.74, 0.01), Color(0.8, 0.93, 1.0, 0.15), 0.0, GLASS)
		for side: float in [-1.0, 1.0]:
			_block(at + side * (part * 0.5 - 0.02), 0.12, 0.7, 0.04, 1.84, 0.07, STEEL, 0.0)
		_block(at + part * 0.36, 0.8, 0.75, 0.025, 0.5, 0.03, DARK, 0.008)
	light(Vector3(0, 1.4, 1.2), Color("dceeff"), 0.5, 3.5)
	_solid(0, 0.38, width, 0.76, 2.2)


## Slanted crates with fruit and vegetables.
func fruit_stand(x: float, y: float, z: float, yaw: float, width: float, offset: int = 0) -> void:
	_place(x, y, z, yaw)
	_block(0, 0, 0.4, width, 0.5, 0.76, WALNUT, 0.01)
	var base := pen
	var colors: PackedColorArray = [FRUIT[0], FRUIT[3], FRUIT[1], FRUIT[2], Color("7a3f6d"), Color("cf7a3a"), Color("a9c84e"), PINK]
	var crates := roundi(width / 0.6)
	var part := width / crates - 0.04
	for row in 2:
		for i in crates:
			var at := -width * 0.5 + width * (i + 0.5) / crates
			pen = base * Transform3D(Basis(Vector3.RIGHT, 0.35), Vector3(at, 0.6 + (1 - row) * 0.17, 0.22 + row * 0.38))
			_block(0, -0.02, 0, part, 0.04, 0.36, PINE, 0.0)
			for side: float in [-1.0, 1.0]:
				_block(side * part * 0.5, 0, 0, 0.025, 0.13, 0.36, PINE, 0.0)
				_block(0, 0, side * 0.18, part, 0.13, 0.025, PINE, 0.0)
			var color := colors[(i + row * 3 + offset) % colors.size()]
			for a in 5:
				for b in 3:
					ball(Vector3((a - 2) * part * 0.19, 0.09 + 0.02 * ((a + b) % 2), (b - 1) * 0.11), Vector3(0.056, 0.053, 0.056),
							color.lightened(0.08 * ((a * 2 + b) % 3)), 7, 5)
	pen = base
	_solid(0, 0.4, width, 0.8, 0.95)


func checkout(x: float, y: float, z: float, yaw: float) -> void:
	_place(x, y, z, yaw)
	_block(0, 0, 0.35, 2.4, 0.86, 0.7, LEAF_DARK, 0.02)
	_block(0, 0.2, 0.71, 2.3, 0.2, 0.02, YELLOW, 0.0)
	_block(0, 0.86, 0.35, 2.46, 0.05, 0.76, PINE, 0.015)
	_block(-0.55, 0.91, 0.4, 1.2, 0.012, 0.42, DARK, 0.0)
	_block(0.55, 0.91, 0.25, 0.34, 0.1, 0.3, DARK, 0.02)
	var tilt := Basis(Vector3.RIGHT, 0.2)
	box(Vector3(0.55, 1.2, 0.22), Vector3(0.36, 0.28, 0.04), DARK, 0.015, PLAIN, [], tilt)
	box(Vector3(0.55, 1.2, 0.193), Vector3(0.31, 0.23, 0.01), Color("a6e0c0"), 0.0, GLOW, [], tilt)
	_block(0.95, 0.91, 0.5, 0.1, 0.05, 0.16, STEEL)
	_block(-0.9, 0.922, 0.42, 0.2, 0.14, 0.12, RED, 0.01)
	cylinder(Vector3(-0.6, 0.922, 0.42), 0.05, 0.22, WHITE, 0.045, 10)
	box(Vector3(-0.3, 0.98, 0.42), Vector3(0.3, 0.1, 0.12), Color("d59a55"), 0.045)
	_solid(0, 0.36, 2.46, 0.76, 1.0)


func basket_stack(x: float, y: float, z: float) -> void:
	_place(x, y, z, 0.0)
	for i in 5:
		_block(0, i * 0.1, 0, 0.46, 0.14, 0.32, RED.darkened(0.06 * (i % 2)), 0.03)
	_block(0, 0.53, 0, 0.38, 0.02, 0.24, DARK, 0.0)
	_solid(0, 0, 0.46, 0.32, 0.6)


func bread_rack(x: float, y: float, z: float, yaw: float, width: float) -> void:
	_place(x, y, z, yaw)
	_block(0, 0, 0.02, width, 1.9, 0.04, WALNUT, 0.0)
	for side: float in [-1.0, 1.0]:
		_block(side * width * 0.5, 0, 0.24, 0.05, 1.9, 0.46, WALNUT)
	_block(0, 1.9, 0.26, width + 0.1, 0.06, 0.54, WALNUT)
	for level in 4:
		var base := 0.2 + level * 0.42
		_block(0, base, 0.24, width, 0.03, 0.44, PINE, 0.0)
		for i in roundi((width - 0.1) / 0.26):
			var at := -width * 0.5 + 0.18 + i * 0.26
			var crust: Color = [Color("c98b45"), Color("a8672f"), Color("ddb06a")][(i + level) % 3]
			if level % 2 == 0:
				box(Vector3(at, base + 0.1, 0.27), Vector3(0.17, 0.15, 0.32), crust, 0.065)
			else:
				ball(Vector3(at, base + 0.09, 0.27), Vector3(0.12, 0.08, 0.12), crust, 10, 6)
	_solid(0, 0.26, width, 0.52, 1.9)


func flower_stand(x: float, y: float, z: float, yaw: float) -> void:
	_place(x, y, z, yaw)
	_block(0, 0, 0.2, 1.4, 0.3, 0.4, PINE)
	_block(0, 0, 0.55, 1.4, 0.12, 0.3, PINE)
	for i in 6:
		var base := Vector3(-0.5 + (i % 3) * 0.5, 0.3 if i < 3 else 0.12, 0.2 if i < 3 else 0.55)
		cylinder(base, 0.1, 0.26, STEEL, 0.13, 12)
		for j in 7:
			var turn := TAU * j / 7.0
			var tip := base + Vector3(cos(turn) * 0.11, 0.45 + 0.05 * (j % 2), sin(turn) * 0.11)
			_rod(base + Vector3.UP * 0.2, tip, 0.007, LEAF_DARK)
			ball(tip, Vector3(0.045, 0.04, 0.045), [RED, YELLOW, PINK, WHITE, Color("9a6bb0"), Color("f08a35")][i], 7, 5)
	_solid(0, 0.36, 1.4, 0.72, 0.8)
