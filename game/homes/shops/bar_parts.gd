extends HomeFurniture
## Parts that the bars share: the bar with taps, stools, the wall of bottles, menu boards, games and a TV.
## As all furniture, a piece stands with its back at the given point and faces +Z, turned by `yaw` degrees.

const BRASS := Color("c9a24a")
const BEER := Color("e0a030")
const FOAM := Color("fff6dc")
const CHALK := Color("f3efe2")
const SLATE := Color("2c2a2e")
const FELT := Color("2f7d4f")
const FRIED := Color("a8632a")
const PANE := Color(0.8, 0.93, 1.0, 0.15)
const LAMP := Color("fff3d6")
const FLAT := Basis(Vector3.RIGHT, PI * 0.5)
const BOTTLES: PackedColorArray = [Color("3f6b3a"), Color("7a4a22"), Color("e8e2cf"), Color("2f3b52"), Color("a8632a"),
		Color("8b2f2f")]
const BUTTONS: PackedColorArray = [Color("d2553f"), Color("edb84a"), Color("5d9a4a"), Color("4f86b5")]
## Depth of the bar, and how far its top sticks out to the customers.
const BAR_DEPTH: float = 0.7
const BAR_HEIGHT: float = 1.1


# --- The bar ----------------------------------------------------------------------------------

## Bar of 1.1 m high with a foot rail. The staff stand behind it, the customers at the +Z side.
## Leaves the pen on it, so things can be put on top at y BAR_HEIGHT.
func bar_counter(x: float, y: float, z: float, yaw: float, width: float, wood: Color, top: Color) -> void:
	_place(x, y, z, yaw)
	_block(0, 0, 0.36, width - 0.06, 0.1, 0.58, DARK, 0.0)
	_block(0, 0.1, 0.35, width, 0.94, BAR_DEPTH, wood, 0.0)
	var panels := maxi(1, roundi(width / 0.9))
	for i in panels:
		_block(-width * 0.5 + width * (i + 0.5) / panels, 0.2, 0.702, width / panels - 0.14, 0.7, 0.012,
				wood.lightened(0.08), 0.008)
	_block(0, 1.04, 0.37, width + 0.04, 0.06, 0.86, top, 0.02)
	_rod(Vector3(-width * 0.5 + 0.1, 0.22, 0.84), Vector3(width * 0.5 - 0.1, 0.22, 0.84), 0.02, BRASS)
	var holders := maxi(2, roundi(width / 1.4))
	for i in holders:
		var at := -width * 0.5 + 0.2 + (width - 0.4) * i / (holders - 1)
		_rod(Vector3(at, 0.22, 0.7), Vector3(at, 0.22, 0.84), 0.012, BRASS)
	_solid(0, 0.37, width, 0.86, BAR_HEIGHT)


## Tap tower on the bar, the spouts to the staff.
func beer_taps(at: Vector3, count: int) -> void:
	var width := 0.14 + count * 0.11
	cylinder(at, 0.05, 0.34, BRASS, -1.0, 12)
	box(at + Vector3(0, 0.36, 0), Vector3(width, 0.07, 0.1), BRASS, 0.02)
	box(at + Vector3(0, 0.008, -0.12), Vector3(width + 0.06, 0.015, 0.16), STEEL, 0.004)
	for i in count:
		var tap := (i - (count - 1) * 0.5) * 0.11
		var handle: Color = [DARK, RED, LEAF_DARK][i % 3]
		box(at + Vector3(tap, 0.3, -0.07), Vector3(0.025, 0.025, 0.08), STEEL)
		box(at + Vector3(tap, 0.47, 0), Vector3(0.03, 0.16, 0.03), handle, 0.01)


## Till on the bar, with the screen to the staff.
func bar_till(at: Vector3) -> void:
	var tilt := Basis(Vector3.RIGHT, -0.2)
	box(at + Vector3(0, 0.06, 0), Vector3(0.4, 0.12, 0.36), DARK, 0.02)
	box(at + Vector3(0, 0.32, 0), Vector3(0.36, 0.28, 0.04), DARK, 0.015, PLAIN, [], tilt)
	box(at + Vector3(0, 0.32, -0.027), Vector3(0.31, 0.23, 0.01), Color("a6e0c0"), 0.0, GLOW, [], tilt)


func beer_glass(at: Vector3) -> void:
	cylinder(at, 0.03, 0.11, BEER, 0.037, 10)
	cylinder(at + Vector3.UP * 0.11, 0.037, 0.025, FOAM, 0.035, 10)


## Plate with bitterballen and a small pot of mustard.
func snack_plate(at: Vector3) -> void:
	cylinder(at, 0.13, 0.012, WHITE, 0.14, 14)
	for i in 6:
		var turn := TAU * i / 6.0
		ball(at + Vector3(cos(turn) * 0.075, 0.04, sin(turn) * 0.075), Vector3(0.028, 0.028, 0.028), FRIED, 8, 5)
	cylinder(at + Vector3.UP * 0.012, 0.03, 0.03, YELLOW, -1.0, 8)


## Glass case on the bar that keeps snacks warm.
func snack_case(at: Vector3, width: float) -> void:
	box(at + Vector3(0, 0.03, 0), Vector3(width, 0.06, 0.5), STEEL.darkened(0.15))
	var trays := maxi(1, roundi(width / 0.4))
	for i in trays:
		var tray := (i - (trays - 1) * 0.5) * width / trays
		box(at + Vector3(tray, 0.07, 0), Vector3(width / trays - 0.06, 0.02, 0.4), STEEL, 0.006)
		for j in 6:
			@warning_ignore("integer_division")
			var spot := at + Vector3(tray + (j % 3 - 1) * 0.09, 0.11, (j / 3) * 0.14 - 0.07)
			if i % 2 == 0:
				ball(spot, Vector3(0.03, 0.03, 0.03), FRIED, 8, 5)
			else:
				box(spot, Vector3(0.07, 0.04, 0.11), FRIED.lightened(0.2), 0.015)
	box(at + Vector3(0, 0.23, 0.25), Vector3(width, 0.34, 0.008), PANE, 0.0, GLASS)
	box(at + Vector3(0, 0.4, 0.02), Vector3(width, 0.008, 0.46), PANE, 0.0, GLASS)
	for side: float in [-1.0, 1.0]:
		box(at + Vector3(side * width * 0.5, 0.23, 0.02), Vector3(0.008, 0.34, 0.46), PANE, 0.0, GLASS)
		box(at + Vector3(side * width * 0.5, 0.23, 0.25), Vector3(0.025, 0.36, 0.025), STEEL)
	box(at + Vector3(0, 0.385, 0.18), Vector3(width - 0.1, 0.012, 0.03), LAMP, 0.0, GLOW)


func bar_stool(x: float, y: float, z: float, seat: Color) -> void:
	_place(x, y, z, 0.0)
	cylinder(Vector3.ZERO, 0.2, 0.025, DARK, -1.0, 14)
	cylinder(Vector3(0, 0.025, 0), 0.03, 0.72, STEEL, -1.0, 8)
	cylinder(Vector3(0, 0.3, 0), 0.15, 0.015, STEEL, -1.0, 14)
	cylinder(Vector3(0, 0.745, 0), 0.17, 0.07, seat, 0.18, 14)
	_solid(0, 0, 0.36, 0.36, 0.8)


## Low cupboard against the wall behind the bar, with a mirror and shelves of bottles above it.
func bottle_wall(x: float, y: float, z: float, yaw: float, width: float, wood: Color, seed_value: int) -> void:
	_place(x, y, z, yaw)
	_block(0, 0, 0.225, width, 0.92, 0.45, wood, 0.01)
	_block(0, 0.92, 0.235, width + 0.02, 0.04, 0.49, wood.darkened(0.2), 0.01)
	var doors := maxi(1, roundi(width / 0.6))
	for i in doors:
		var at := -width * 0.5 + width * (i + 0.5) / doors
		_block(at, 0.08, 0.452, width / doors - 0.06, 0.78, 0.01, wood.lightened(0.07), 0.006)
		_block(at + width / doors * 0.5 - 0.1, 0.5, 0.462, 0.02, 0.1, 0.02, BRASS, 0.006)
	box(Vector3(0, 1.58, 0.012), Vector3(width - 0.1, 1.24, 0.02), Color("9fb2b6"))
	_block(0, 2.2, 0.1, width, 0.08, 0.2, wood, 0.01)
	for side: float in [-1.0, 1.0]:
		_block(side * (width * 0.5 - 0.03), 0.96, 0.1, 0.06, 1.24, 0.2, wood)
	var random := RandomNumberGenerator.new()
	random.seed = seed_value
	var count := int((width - 0.3) / 0.17)
	for level in 3:
		var base := 0.96 + level * 0.42
		if level > 0:
			_block(0, base - 0.03, 0.11, width - 0.12, 0.03, 0.2, wood.darkened(0.1), 0.0)
		for i in count:
			if random.randf() < 0.12:
				continue
			var at := Vector3(-width * 0.5 + 0.15 + (i + 0.5) * (width - 0.3) / count, base, 0.11)
			var glass := BOTTLES[random.randi() % BOTTLES.size()]
			var tall := random.randf_range(0.2, 0.27)
			cylinder(at, 0.036, tall * 0.62, glass, -1.0, 8)
			cylinder(at + Vector3.UP * tall * 0.62, 0.036, tall * 0.38, glass, 0.012, 8)
	box(Vector3(0, 2.17, 0.19), Vector3(width - 0.2, 0.02, 0.03), LAMP, 0.0, GLOW)
	_solid(0, 0.235, width, 0.49, 2.28)


## One chalk board per group of goods, side by side around the point, hanging from the ceiling at `top`.
## `y` is the lower edge of the boards.
func menu_boards(goods: Array, x: float, y: float, z: float, yaw: float, board: float, frame: Color, top: float) -> void:
	var groups: Array[String] = []
	var names: Dictionary[String, String] = {}
	var prices: Dictionary[String, String] = {}
	var lines: Dictionary[String, int] = {}
	for good: Dictionary in goods:
		var group := str(good.get("group", ""))
		if not names.has(group):
			groups.append(group)
			names[group] = ""
			prices[group] = ""
			lines[group] = 0
		names[group] += str(good["name"]) + "\n"
		prices[group] += DutchFormat.euros(float(good["price"])) + "\n"
		lines[group] += 1
	_place(x, y, z, yaw)
	for i in groups.size():
		var group := groups[i]
		var at := (i - (groups.size() - 1) * 0.5) * (board + 0.15)
		var size := minf(minf(0.085, 0.36 / lines[group]), board * 0.058)
		_block(at, 0, 0, board, 0.78, 0.05, frame, 0.01)
		_block(at, 0.03, 0.02, board - 0.06, 0.72, 0.02, SLATE, 0.0)
		# Keeps the camera on one side of the board.
		collider(Vector3(at, 0.39, 0), Vector3(board, 0.78, 0.05), PhysicsLayers.WORLD)
		for side: float in [-1.0, 1.0]:
			var rod := at + side * (board * 0.5 - 0.1)
			_rod(Vector3(rod, 0.78, 0), Vector3(rod, top - y, 0), 0.008, DARK)
		label(group, Vector3(at, 0.655, 0.035), minf(0.11, board * 0.07), YELLOW)
		_block(at, 0.565, 0.03, board - 0.3, 0.008, 0.004, YELLOW, 0.0)
		label(names[group].strip_edges(), Vector3(at - board * 0.16, 0.29, 0.035), size, CHALK)
		label(prices[group].strip_edges(), Vector3(at + board * 0.35, 0.29, 0.035), size, CHALK)


# --- Tables -----------------------------------------------------------------------------------

## Square cafe table on one leg, centered at the point. Leaves the pen on it.
func pub_table(x: float, y: float, z: float, top: Color, size: float = 0.8) -> void:
	_place(x, y, z, 0.0)
	cylinder(Vector3.ZERO, 0.26, 0.03, DARK, -1.0, 14)
	cylinder(Vector3(0, 0.03, 0), 0.045, 0.68, DARK, -1.0, 8)
	_block(0, 0.71, 0, size, 0.04, size, top, 0.015)
	_solid(0, 0, size, size, 0.76)


## The small carpet that lies on a table in a brown cafe. Call it after pub_table().
func table_carpet(size: float, color: Color, border: Color) -> void:
	var wide := size + 0.04
	_block(0, 0.75, 0, wide, 0.012, wide, color, 0.0)
	_block(0, 0.75, 0, size - 0.12, 0.015, size - 0.12, border, 0.0)
	_block(0, 0.75, 0, size - 0.22, 0.018, size - 0.22, color, 0.0)
	_block(0, 0.75, 0, 0.22, 0.021, 0.22, border, 0.0)
	for side: float in [-1.0, 1.0]:
		_block(side * wide * 0.5, 0.63, 0, 0.012, 0.13, wide, color, 0.0)
		_block(0, 0.63, side * wide * 0.5, wide, 0.13, 0.012, color, 0.0)
		_block(side * wide * 0.5, 0.61, 0, 0.016, 0.025, wide, border, 0.0)
		_block(0, 0.61, side * wide * 0.5, wide, 0.025, 0.016, border, 0.0)


## High round table to stand at, centered at the point.
func standing_table(x: float, y: float, z: float, top: Color) -> void:
	_place(x, y, z, 0.0)
	cylinder(Vector3.ZERO, 0.26, 0.03, DARK, -1.0, 14)
	cylinder(Vector3(0, 0.03, 0), 0.04, 1.03, DARK, -1.0, 8)
	cylinder(Vector3(0, 1.06, 0), 0.36, 0.04, top, -1.0, 20)
	_solid(0, 0, 0.6, 0.6, 1.1)


## Long table with chairs on both long sides, centered at the point. The long side runs along X.
func canteen_table(x: float, y: float, z: float, yaw: float, length: float, top: Color, seat: Color) -> void:
	var base := Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), Vector3(x, y, z))
	pen = base
	_block(0, 0.71, 0, length, 0.04, 0.8, top, 0.015)
	for side in CORNERS:
		_block(side.x * (length * 0.5 - 0.08), 0, side.y * 0.32, 0.04, 0.71, 0.04, STEEL.darkened(0.25), 0.0)
	_solid(0, 0, length, 0.8, 0.76)
	var count := maxi(1, roundi(length / 0.75))
	for i in count:
		var along := -length * 0.5 + length * (i + 0.5) / count
		for side: float in [-1.0, 1.0]:
			var at := base * Vector3(along, 0, side * 0.8)
			chair(at.x, at.y, at.z, yaw + (180.0 if side > 0.0 else 0.0), STEEL.darkened(0.35), seat)
	pen = base


# --- Games and screens ------------------------------------------------------------------------

## Pool table, centered at the point, the long side along X.
func pool_table(x: float, y: float, z: float, yaw: float, wood: Color) -> void:
	_place(x, y, z, yaw)
	for side in CORNERS:
		_block(side.x * 1.05, 0, side.y * 0.5, 0.14, 0.6, 0.14, wood.darkened(0.15), 0.02)
	_block(0, 0.55, 0, 2.5, 0.26, 1.4, wood, 0.03)
	_block(0, 0.81, 0, 2.26, 0.012, 1.16, FELT, 0.0)
	for side: float in [-1.0, 1.0]:
		_block(0, 0.81, side * 0.64, 2.5, 0.05, 0.12, wood.darkened(0.1), 0.015)
		_block(side * 1.19, 0.81, 0, 0.12, 0.05, 1.4, wood.darkened(0.1), 0.015)
		_block(0, 0.812, side * 0.565, 2.2, 0.035, 0.04, FELT.darkened(0.15), 0.0)
		_block(side * 1.115, 0.812, 0, 0.04, 0.035, 1.1, FELT.darkened(0.15), 0.0)
		for pocket: float in [-1.1, 0.0, 1.1]:
			cylinder(Vector3(pocket, 0.815, side * 0.55), 0.055, 0.012, Color("151515"), -1.0, 10)
	var number := 0
	for row in 4:
		for j in row + 1:
			var paint: Color = DARK if number == 4 else FRUIT[number % 5]
			ball(Vector3(0.5 + row * 0.052, 0.85, (j - row * 0.5) * 0.06), Vector3(0.028, 0.028, 0.028), paint, 8, 6)
			number += 1
	ball(Vector3(-0.62, 0.85, 0.08), Vector3(0.028, 0.028, 0.028), WHITE, 8, 6)
	_rod(Vector3(-1.0, 0.836, 0.3), Vector3(0.25, 0.836, 0.42), 0.011, PINE)
	_solid(0, 0, 2.5, 1.4, 0.86)


## Long green lamp above a pool table, hanging from the ceiling at `top`. `y` is its lower edge.
func pool_lamp(x: float, y: float, z: float, yaw: float, top: float) -> void:
	_place(x, y, z, yaw)
	_block(0, 0, 0, 1.5, 0.14, 0.4, FELT.darkened(0.25), 0.04)
	box(Vector3(0, -0.005, 0), Vector3(1.36, 0.012, 0.3), LAMP, 0.0, GLOW)
	for side: float in [-1.0, 1.0]:
		_rod(Vector3(side * 0.55, 0.14, 0), Vector3(side * 0.55, top - y, 0), 0.006, BRASS)
	light(Vector3(0, -0.3, 0), WARM, 0.9, 4.5)


## Dart board in a cabinet with two score boards, on the wall.
func dart_board(x: float, y: float, z: float, yaw: float, wood: Color) -> void:
	_place(x, y, z, yaw)
	_block(0, 1.2, 0.02, 1.4, 1.06, 0.04, wood, 0.01)
	for side: float in [-1.0, 1.0]:
		_block(side * 0.52, 1.26, 0.045, 0.28, 0.94, 0.012, SLATE, 0.0)
		for i in 4:
			_block(side * 0.52 + (i % 2 - 0.5) * 0.06, 1.98 - i * 0.15, 0.053, 0.12, 0.014, 0.004, CHALK, 0.0)
	var middle := Vector3(0, 1.73, 0.04)
	cylinder(middle, 0.225, 0.03, DARK, -1.0, 20, PLAIN, FLAT)
	cylinder(middle, 0.172, 0.033, RED, -1.0, 20, PLAIN, FLAT)
	cylinder(middle, 0.16, 0.036, Color("e8dcc0"), -1.0, 20, PLAIN, FLAT)
	for i in 10:
		var a := TAU * (i * 2) / 20.0
		var b := TAU * (i * 2 + 1) / 20.0
		_cloth(middle + Vector3(0, 0, 0.038), middle + Vector3(cos(a) * 0.16, sin(a) * 0.16, 0.038),
				middle + Vector3(cos(b) * 0.16, sin(b) * 0.16, 0.038), DARK)
	cylinder(middle, 0.03, 0.04, LEAF_DARK, -1.0, 12, PLAIN, FLAT)
	cylinder(middle, 0.013, 0.042, RED, -1.0, 8, PLAIN, FLAT)
	_rod(Vector3(0.05, 1.78, 0.076), Vector3(0.075, 1.81, 0.2), 0.005, YELLOW)
	_rod(Vector3(-0.02, 1.7, 0.076), Vector3(-0.03, 1.72, 0.2), 0.005, YELLOW)
	box(Vector3(0, 2.33, 0.12), Vector3(0.5, 0.05, 0.12), DARK, 0.01)
	box(Vector3(0, 2.3, 0.12), Vector3(0.4, 0.012, 0.08), LAMP, 0.0, GLOW)
	light(Vector3(0, 2.1, 0.6), WARM, 0.5, 3.0)


## Flat screen on the wall with a football match on it. `y` is its lower edge, `score` the text in the corner.
func match_tv(x: float, y: float, z: float, yaw: float, width: float, score: String) -> void:
	_place(x, y, z, yaw)
	var height := width * 0.5625
	var w := width - 0.08
	var h := height - 0.08
	var middle := height * 0.5
	var line := Color("f4f7f2")
	_block(0, 0, 0.03, width, height, 0.06, Color("17181b"), 0.01)
	box(Vector3(0, middle, 0.062), Vector3(w, h, 0.004), Color("3f9a4a"), 0.0, GLOW)
	for i in 4:
		box(Vector3(-w * 0.5 + w * (i * 2 + 0.5) / 8.0, middle, 0.064), Vector3(w / 8.0, h, 0.002), Color("4aa856"), 0.0, GLOW)
	box(Vector3(0, middle, 0.066), Vector3(0.012, h * 0.8, 0.002), line, 0.0, GLOW)
	for side: float in [-1.0, 1.0]:
		box(Vector3(0, middle + side * h * 0.4, 0.066), Vector3(w * 0.9, 0.012, 0.002), line, 0.0, GLOW)
		box(Vector3(side * w * 0.45, middle, 0.066), Vector3(0.012, h * 0.8, 0.002), line, 0.0, GLOW)
		box(Vector3(side * w * 0.35, middle, 0.066), Vector3(0.012, h * 0.4, 0.002), line, 0.0, GLOW)
		for edge: float in [-1.0, 1.0]:
			box(Vector3(side * w * 0.4, middle + edge * h * 0.2, 0.066), Vector3(w * 0.1, 0.012, 0.002), line, 0.0, GLOW)
	for i in 12:
		var turn := TAU * i / 12.0
		box(Vector3(cos(turn) * h * 0.16, middle + sin(turn) * h * 0.16, 0.066), Vector3(h * 0.09, 0.012, 0.002), line,
				0.0, GLOW, [], Basis(Vector3.BACK, turn + PI * 0.5))
	var random := RandomNumberGenerator.new()
	random.seed = 7
	for i in 14:
		var at := Vector3(random.randf_range(-0.4, 0.4) * w, middle + random.randf_range(-0.33, 0.33) * h, 0.068)
		box(at, Vector3(0.035, 0.05, 0.002), Color("2f55c8") if i % 2 == 0 else Color("f2d23a"), 0.0, GLOW)
	box(Vector3(0.05 * w, middle - 0.02 * h, 0.069), Vector3(0.02, 0.02, 0.002), WHITE, 0.0, GLOW)
	box(Vector3(-w * 0.5 + 0.3, height - 0.13, 0.068), Vector3(0.5, 0.09, 0.002), Color("17181b"), 0.0, GLOW)
	label(score, Vector3(-w * 0.5 + 0.3, height - 0.13, 0.072), 0.05, WHITE)
	light(Vector3(0, middle, 1.0), Color("bfe8c4"), 0.3, 3.5)


func trophy_cup(at: Vector3, size: float, metal: Color) -> void:
	box(at + Vector3(0, 0.03 * size, 0), Vector3(0.1, 0.06, 0.1) * size, WALNUT, 0.005)
	cylinder(at + Vector3.UP * 0.06 * size, 0.012 * size, 0.07 * size, metal, -1.0, 8)
	cylinder(at + Vector3.UP * 0.13 * size, 0.025 * size, 0.11 * size, metal, 0.06 * size, 12)
	for side: float in [-1.0, 1.0]:
		box(at + Vector3(side * 0.065 * size, 0.19 * size, 0), Vector3(0.012, 0.06, 0.012) * size, metal)


## Cupboard with a glass front and three rows of cups.
func trophy_case(x: float, y: float, z: float, yaw: float, width: float, wood: Color) -> void:
	_place(x, y, z, yaw)
	_block(0, 0, 0.21, width, 0.7, 0.42, wood, 0.01)
	box(Vector3(0, 1.35, 0.02), Vector3(width, 1.3, 0.03), Color("e9e2d0"))
	_block(0, 2.0, 0.21, width, 0.08, 0.42, wood, 0.01)
	for side: float in [-1.0, 1.0]:
		_block(side * (width * 0.5 - 0.02), 0.7, 0.21, 0.04, 1.3, 0.42, wood)
	var count := int(width / 0.42)
	for level in 3:
		var base := 0.7 + level * 0.43
		if level > 0:
			box(Vector3(0, base - 0.008, 0.21), Vector3(width - 0.08, 0.015, 0.38), PANE, 0.0, GLASS)
		for i in count:
			var metal: Color = [Color("e2b53c"), STEEL, Color("b87a45")][(i + level) % 3]
			trophy_cup(Vector3(-width * 0.5 + width * (i + 0.5) / count, base, 0.2), 0.8 + 0.25 * ((i * 3 + level) % 3), metal)
	box(Vector3(0, 1.35, 0.415), Vector3(width - 0.08, 1.3, 0.008), PANE, 0.0, GLASS)
	box(Vector3(0, 1.97, 0.36), Vector3(width - 0.2, 0.02, 0.03), LAMP, 0.0, GLOW)
	light(Vector3(0, 1.5, 0.9), WARM, 0.4, 3.0)
	_solid(0, 0.21, width, 0.42, 2.08)


## Fruit machine with glowing reels. It is only there to look at.
func slot_machine(x: float, y: float, z: float, yaw: float) -> void:
	_place(x, y, z, yaw)
	_block(0, 0, 0.25, 0.62, 1.75, 0.5, Color("2a2f55"), 0.03)
	box(Vector3(0, 1.25, 0.503), Vector3(0.5, 0.3, 0.006), Color("fff2c0"), 0.0, GLOW)
	for i in 3:
		box(Vector3((i - 1) * 0.16, 1.25, 0.508), Vector3(0.1, 0.12, 0.004), FRUIT[(i * 2) % 5], 0.0, GLOW)
	box(Vector3(0, 1.58, 0.503), Vector3(0.5, 0.18, 0.006), YELLOW, 0.0, GLOW)
	box(Vector3(0, 0.98, 0.52), Vector3(0.52, 0.06, 0.08), STEEL, 0.01)
	for i in 4:
		box(Vector3((i - 1.5) * 0.11, 1.015, 0.52), Vector3(0.06, 0.012, 0.04), BUTTONS[i], 0.0, GLOW)
	_block(0, 0.35, 0.503, 0.3, 0.12, 0.012, DARK, 0.0)
	_solid(0, 0.25, 0.62, 0.5, 1.75)


## Loudspeaker with two cones.
func speaker_box(x: float, y: float, z: float, yaw: float, height: float) -> void:
	_place(x, y, z, yaw)
	_block(0, 0, 0.22, 0.5, height, 0.44, Color("1f2023"), 0.02)
	cylinder(Vector3(0, height * 0.36, 0.44), 0.17, 0.012, DARK, -1.0, 16, PLAIN, FLAT)
	cylinder(Vector3(0, height * 0.36, 0.44), 0.07, 0.02, STEEL.darkened(0.4), -1.0, 12, PLAIN, FLAT)
	cylinder(Vector3(0, height * 0.78, 0.44), 0.08, 0.012, DARK, -1.0, 14, PLAIN, FLAT)
	_solid(0, 0.22, 0.5, 0.44, height)


# --- Room parts -------------------------------------------------------------------------------

## Wood panelling on the lower part of a wall, seen from the +Z side, with a rail on top and a skirting board.
func wainscot(x: float, y: float, z: float, yaw: float, width: float, height: float, tint: Color) -> void:
	panel(x, y, z, yaw, width, height, &"planks", tint)
	_block(0, height, 0.012, width, 0.06, 0.03, tint.darkened(0.3), 0.0)
	_block(0, 0, 0.012, width, 0.12, 0.03, tint.darkened(0.3), 0.0)


## Small board with a text, for above a door.
func door_sign(text: String, x: float, y: float, z: float, yaw: float, color: Color) -> void:
	_place(x, y, z, yaw)
	_block(0, 0, 0.012, maxf(0.5, text.length() * 0.075 + 0.2), 0.2, 0.024, color, 0.008)
	label(text, Vector3(0, 0.1, 0.03), 0.11, WHITE)


## Fluorescent lamp against the ceiling at `y`. Without `energy` it is only the fitting.
func tube_light(x: float, y: float, z: float, yaw: float, energy: float = 0.0, reach: float = 8.0) -> void:
	_place(x, y, z, yaw)
	_block(0, -0.06, 0, 1.3, 0.06, 0.22, WHITE, 0.0)
	box(Vector3(0, -0.07, 0), Vector3(1.2, 0.02, 0.14), Color("f4f8ff"), 0.0, GLOW)
	if energy > 0.0:
		light(Vector3(0, -0.5, 0), Color("f3f6ff"), energy, reach)
