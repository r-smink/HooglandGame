extends HomeFurniture
## Cafetaria De Hamse: a plain snack bar in blue and white. The counter runs along the right side from the
## ice cream at the window to the snacks at the back, the kitchen is against the right wall behind it.
## The menu boards are filled from the goods in hamse.json.

const LEFT: float = -4.0
const RIGHT: float = 5.0
const DEPTH: float = 10.0
## The counter: customers stand west of it, the staff east.
const COUNTER_X: float = 1.6
const COUNTER_DEPTH: float = 0.7
const ICE_START: float = -0.95
const ICE_END: float = -3.2
const COUNTER_END: float = -8.4
const TILL_Z: float = -5.6
const CHECK: float = 0.25
const TABLES: Array[float] = [-1.6, -4.0, -6.4]
const DEEP := Color("2a63ad")
const SKY := Color("a9cdec")
const TILE := Color("f7f9fc")
const BRICK := Color("a9765a")
const BOARD := Color("1f3350")
const FRIED := Color("b5722e")
const GOLD := Color("e9b84a")
const MEAT := Color("7a4528")
const OIL := Color("c98f2a")
const LAMP := Color("f1f7ff")
const WAFER := Color("dfa862")
const CREAM_ICE := Color("fbf4e2")
const ICE_COLORS: PackedColorArray = [Color("f3e7a8"), Color("e79aa0"), Color("6b4630"), Color("a9cf8a"), Color("f2e06a"),
		Color("7fb7e6"), Color("fbf4e2"), Color("f0a23a")]
const FLAT := Basis(Vector3.RIGHT, PI * 0.5)


func build(household: StringName) -> void:
	var home: Dictionary = HomeManager.load_homes()[household]
	var texts: Dictionary = home.get("texts", {})
	_room()
	_counter(str(texts.get("counter", "")))
	_ice_counter(str(texts.get("ice", "")))
	_menu(home.get("goods", []))
	_kitchen()
	_seats()
	_back_wall(str(texts.get("drinks", "")), str(texts.get("machine", "")))


func _room() -> void:
	var middle := (LEFT + RIGHT) * 0.5
	var width := RIGHT - LEFT
	backdrop(Vector3(middle, 0, -DEPTH * 0.5), 31)
	slab(LEFT, -DEPTH, RIGHT, 0, 0, &"floor_tiles", Color("dbe4ee"))
	slab(LEFT, -DEPTH, RIGHT, 0, STOREY, &"concrete")
	wall(Vector2(LEFT, 0), Vector2(RIGHT, 0), 0, BRICK, WHITE,
			[window(1.7, 2.6, 0.6, 2.4), closed_door(-LEFT, DEEP, true), window(6.9, 2.6, 0.6, 2.4)])
	wall(Vector2(LEFT, -DEPTH), Vector2(RIGHT, -DEPTH), 0, WHITE, BRICK)
	wall(Vector2(LEFT, -DEPTH), Vector2(LEFT, 0), 0, BRICK, WHITE)
	wall(Vector2(RIGHT, -DEPTH), Vector2(RIGHT, 0), 0, WHITE, BRICK)
	_tiles(LEFT + 0.075, -DEPTH * 0.5, 90, DEPTH, 0.9)
	_tiles(middle, -DEPTH + 0.075, 0, width, 0.9)
	# The kitchen wall is tiled up to the ceiling.
	panel(RIGHT - 0.075, 0, -DEPTH * 0.5, -90, DEPTH, CEILING, &"floor_tiles", TILE)
	_checks(DEPTH, 1.5)
	door_mat(0, 0, -0.7, 0, DEEP.darkened(0.3))
	ceiling_light(-0.4, CEILING, -4.4, 0.9, 7.0)
	ceiling_light(-0.4, CEILING, -8.2, 0.8, 6.0)
	for z: float in [-3.6, -7.0]:
		_place(3.3, CEILING, z, 90)
		_block(0, -0.05, 0, 1.5, 0.05, 0.2, WHITE, 0.0)
		box(Vector3(0, -0.06, 0), Vector3(1.4, 0.02, 0.14), LAMP, 0.0, GLOW)
		light(Vector3(0, -0.5, 0), Color("f3f8ff"), 0.8, 6.0)


## White tiles against a wall up to `height`, with a blue and white band on top. `yaw` looks into the room.
func _tiles(x: float, z: float, yaw: float, length: float, height: float) -> void:
	panel(x, 0, z, yaw, length, height, &"floor_tiles", TILE)
	_checks(length, height)


## Two rows of squares and a blue edge, on the wall of the pen.
func _checks(length: float, height: float) -> void:
	var count := roundi(length / CHECK)
	var size := length / count
	for row in 2:
		for i in count:
			box(Vector3((i + 0.5) * size - length * 0.5, height + (row + 0.5) * CHECK, 0.007), Vector3(size, CHECK, 0.012),
					DEEP if (i + row) % 2 == 0 else TILE)
	_block(0, height + CHECK * 2.0, 0.012, length, 0.05, 0.024, DEEP, 0.0)


# --- Counter and menu -------------------------------------------------------------------------

## A piece of counter from z `from` to `to`, seen from the customers. Leaves the pen on it: X runs to the door.
func _counter_body(from: float, to: float, front: Color, stripe: Color) -> void:
	var length := absf(to - from)
	_place(COUNTER_X + COUNTER_DEPTH, 0, (from + to) * 0.5, -90)
	_block(0, 0, 0.36, length - 0.06, 0.1, 0.6, DARK, 0.0)
	_block(0, 0.1, 0.35, length, 0.8, 0.7, front, 0.0)
	_block(0, 0.34, 0.702, length, 0.3, 0.01, stripe, 0.0)
	_block(0, 0.9, 0.37, length + 0.04, 0.05, 0.8, STEEL, 0.015)
	_solid(0, 0.36, length, 0.78, 1.0)


func _counter(title: String) -> void:
	_counter_body(ICE_END, COUNTER_END, TILE, DEEP)
	var till := TILL_Z - (ICE_END + COUNTER_END) * 0.5
	label(title, Vector3(till, 0.49, 0.71), 0.24, WHITE)
	_display(-1.6, 1.9)
	# Till, with the screen to the staff.
	_block(till, 0.95, 0.3, 0.4, 0.12, 0.36, DARK, 0.02)
	var tilt := Basis(Vector3.RIGHT, -0.2)
	box(Vector3(till, 1.27, 0.3), Vector3(0.36, 0.28, 0.04), DARK, 0.015, PLAIN, [], tilt)
	box(Vector3(till, 1.27, 0.273), Vector3(0.31, 0.23, 0.01), Color("a6d4f0"), 0.0, GLOW, [], tilt)
	_block(till - 0.45, 0.95, 0.6, 0.1, 0.04, 0.16, DARK, 0.01)
	# Sauce pumps, napkins and wooden forks.
	var sauces: PackedColorArray = [Color("f5efcf"), RED, Color("a8632a"), YELLOW]
	for i in 4:
		var at := Vector3(till + 0.75 + i * 0.2, 0.95, 0.5)
		cylinder(at, 0.065, 0.2, sauces[i], -1.0, 12)
		cylinder(at + Vector3.UP * 0.2, 0.012, 0.1, STEEL, -1.0, 6)
		box(at + Vector3(0, 0.3, 0.04), Vector3(0.02, 0.02, 0.1), STEEL)
	_block(till + 1.75, 0.95, 0.5, 0.14, 0.12, 0.1, STEEL, 0.01)
	_block(till + 1.75, 0.97, 0.5, 0.11, 0.12, 0.08, WHITE, 0.0)
	_block(till + 2.05, 0.95, 0.5, 0.2, 0.05, 0.14, PINE, 0.01)
	# The front end closes the staff side at the window.
	_place(0, 0, 0, 0)
	var end := RIGHT - COUNTER_X - 0.1
	_block(COUNTER_X + end * 0.5, 0, -0.66, end, 0.9, 0.58, TILE, 0.0)
	_block(COUNTER_X + end * 0.5, 0.9, -0.66, end, 0.05, 0.64, STEEL, 0.015)
	_solid(COUNTER_X + end * 0.5, -0.66, end, 0.64, 1.0)
	for i in 3:
		_cone(Vector3(3.2 + i * 0.16, 0.95, -0.6), 0.05, ICE_COLORS[i + 1])
	_block(4.2, 0.95, -0.6, 0.5, 0.3, 0.34, PINE.darkened(0.08), 0.01)
	_block(4.2, 1.07, -0.428, 0.3, 0.1, 0.004, WHITE, 0.0)


## Glass case with trays of snacks on the counter. `x` is its middle.
func _display(x: float, width: float) -> void:
	_block(x, 0.95, 0.36, width, 0.06, 0.66, STEEL.darkened(0.15), 0.0)
	for i in 3:
		var tray := x + (i - 1) * 0.62
		_block(tray, 1.01, 0.36, 0.56, 0.025, 0.5, STEEL, 0.008)
		for j in 6:
			var column := tray + (j % 3 - 1) * 0.17
			@warning_ignore("integer_division")
			var row := 0.25 + (j / 3) * 0.22
			match i:
				0:
					box(Vector3(tray + (j - 2.5) * 0.085, 1.06, 0.36), Vector3(0.05, 0.045, 0.42), MEAT, 0.02)
				1:
					box(Vector3(column, 1.065, row), Vector3(0.1, 0.055, 0.17), FRIED, 0.025)
				2:
					cylinder(Vector3(column, 1.035, row), 0.065, 0.035, FRIED.lightened(0.15), -1.0, 12)
	var pane := Color(0.8, 0.93, 1.0, 0.15)
	box(Vector3(x, 1.23, 0.685), Vector3(width, 0.44, 0.01), pane, 0.0, GLASS)
	box(Vector3(x, 1.455, 0.4), Vector3(width, 0.01, 0.58), pane, 0.0, GLASS)
	for side: float in [-1.0, 1.0]:
		box(Vector3(x + side * width * 0.5, 1.23, 0.4), Vector3(0.01, 0.44, 0.58), pane, 0.0, GLASS)
		_block(x + side * width * 0.5, 1.01, 0.685, 0.03, 0.46, 0.03, STEEL, 0.0)
	_block(x, 1.45, 0.685, width + 0.03, 0.03, 0.03, STEEL, 0.0)
	box(Vector3(x, 1.435, 0.6), Vector3(width - 0.1, 0.015, 0.04), LAMP, 0.0, GLOW)
	light(Vector3(x, 1.3, 0.95), Color("eaf3ff"), 0.45, 2.6)
	collider(Vector3(x, 1.2, 0.36), Vector3(width, 0.5, 0.66), PhysicsLayers.PROPS)


## The ice cream counter at the window: tubs behind glass, cones, a sign and the soft ice machine behind it.
func _ice_counter(title: String) -> void:
	_counter_body(ICE_START, ICE_END, WHITE, Color("f3c3cf"))
	var bands: PackedColorArray = [Color("f2e06a"), SKY, Color("a9cf8a")]
	for i in 3:
		_block(0, 0.14 + i * 0.07, 0.703, ICE_START - ICE_END, 0.035, 0.01, bands[i], 0.0)
	var width := 1.7
	var x := -0.18
	_block(x, 0.95, 0.36, width, 0.07, 0.66, STEEL.darkened(0.15), 0.0)
	for i in 8:
		@warning_ignore("integer_division")
		var at := Vector3(x + (i % 4 - 1.5) * 0.41, 1.02, 0.22 + (i / 4) * 0.28)
		box(at + Vector3.UP * 0.02, Vector3(0.37, 0.05, 0.24), ICE_COLORS[i], 0.015)
		ball(at + Vector3(0.05, 0.05, 0), Vector3(0.09, 0.05, 0.08), ICE_COLORS[i].lightened(0.12), 8, 5)
	var pane := Color(0.8, 0.93, 1.0, 0.15)
	box(Vector3(x, 1.24, 0.685), Vector3(width, 0.44, 0.01), pane, 0.0, GLASS)
	box(Vector3(x, 1.465, 0.4), Vector3(width, 0.01, 0.58), pane, 0.0, GLASS)
	for side: float in [-1.0, 1.0]:
		box(Vector3(x + side * width * 0.5, 1.24, 0.4), Vector3(0.01, 0.44, 0.58), pane, 0.0, GLASS)
		_block(x + side * width * 0.5, 1.02, 0.685, 0.03, 0.46, 0.03, STEEL, 0.0)
	_block(x, 1.46, 0.685, width + 0.03, 0.03, 0.03, STEEL, 0.0)
	box(Vector3(x, 1.445, 0.6), Vector3(width - 0.1, 0.015, 0.04), LAMP, 0.0, GLOW)
	light(Vector3(x, 1.3, 0.95), Color("fff0f4"), 0.45, 2.6)
	collider(Vector3(x, 1.2, 0.36), Vector3(width, 0.5, 0.66), PhysicsLayers.PROPS)
	# Cones in a holder.
	for i in 3:
		cylinder(Vector3(0.9, 0.95 + i * 0.03, 0.3 + i * 0.13), 0.008, 0.13, WAFER, 0.036, 8)
	# Hanging sign.
	_block(0, 1.95, 0.2, 1.5, 0.5, 0.05, Color("f3c3cf"), 0.02)
	collider(Vector3(0, 2.2, 0.2), Vector3(1.5, 0.5, 0.05), PhysicsLayers.WORLD)
	for side: float in [-1.0, 1.0]:
		_rod(Vector3(side * 0.6, 2.45, 0.2), Vector3(side * 0.6, CEILING, 0.2), 0.008, DARK)
	label(title, Vector3(-0.2, 2.2, 0.23), 0.36, DEEP)
	_cone(Vector3(0.48, 2.02, 0.32), 0.07, ICE_COLORS[1])
	# The soft ice machine, against the wall behind the counter.
	_place(RIGHT - 0.075, 0, -2.1, -90)
	_block(0, 0, 0.35, 0.62, 1.5, 0.7, STEEL, 0.02)
	_block(0, 0.95, 0.702, 0.54, 0.5, 0.01, DEEP, 0.006)
	box(Vector3(0, 1.36, 0.705), Vector3(0.4, 0.07, 0.01), LAMP, 0.0, GLOW)
	for side: float in [-1.0, 1.0]:
		_block(side * 0.14, 1.02, 0.74, 0.07, 0.1, 0.08, STEEL.lightened(0.15), 0.01)
		_rod(Vector3(side * 0.14, 1.12, 0.75), Vector3(side * 0.14, 1.24, 0.86), 0.012, DARK)
	_block(0, 0.78, 0.76, 0.5, 0.02, 0.14, STEEL.darkened(0.2), 0.0)
	_cone(Vector3(0, 1.5, 0.35), 0.11, CREAM_ICE)
	_solid(0, 0.36, 0.62, 0.72, 1.5)


## An ice cream cone that stands on `base`: `size` is the radius of the wafer.
func _cone(base: Vector3, size: float, ice: Color) -> void:
	var old := pen
	pen = pen.translated_local(base)
	cylinder(Vector3.ZERO, size * 0.15, size * 3.0, WAFER, size, 10)
	for i in 4:
		var radius := size * (1.15 - i * 0.27)
		ball(Vector3(0, size * (3.2 + i * 0.62), 0), Vector3(radius, size * 0.5, radius), ice, 10, 5)
	pen = old


## One hanging board per group of goods, above the staff side of the counter. The text looks at the customers.
func _menu(goods: Array) -> void:
	var groups: Array[String] = []
	var names: Dictionary[String, String] = {}
	var prices: Dictionary[String, String] = {}
	for good: Dictionary in goods:
		var group := str(good.get("group", ""))
		if not names.has(group):
			groups.append(group)
			names[group] = ""
			prices[group] = ""
		names[group] += str(good["name"]) + "\n"
		prices[group] += DutchFormat.euros(float(good["price"])) + "\n"
	for i in groups.size():
		var group := groups[i]
		_place(COUNTER_X + COUNTER_DEPTH - 0.1, 1.88, TILL_Z - 0.2 + (i - (groups.size() - 1) * 0.5) * 1.8, -90)
		_block(0, 0, 0, 1.7, 0.84, 0.05, DEEP, 0.01)
		_block(0, 0.03, 0.02, 1.64, 0.78, 0.02, BOARD, 0.0)
		# Keeps the camera on one side of the board.
		collider(Vector3(0, 0.42, 0), Vector3(1.7, 0.84, 0.05), PhysicsLayers.WORLD)
		for side: float in [-1.0, 1.0]:
			_rod(Vector3(side * 0.75, 0.84, 0), Vector3(side * 0.75, CEILING - 1.88, 0), 0.008, DARK)
		label(group, Vector3(0, 0.735, 0.035), 0.1, SKY)
		_block(0, 0.665, 0.03, 1.4, 0.008, 0.004, SKY, 0.0)
		label(names[group].strip_edges(), Vector3(-0.24, 0.34, 0.035), 0.07, WHITE)
		label(prices[group].strip_edges(), Vector3(0.58, 0.34, 0.035), 0.07, WHITE)


# --- Kitchen ----------------------------------------------------------------------------------

func _kitchen() -> void:
	fridge(RIGHT - 0.075, 0, -3.35, -90, WHITE)
	_work_table(-4.55, 1.3)
	# Milkshake machine and cups.
	_block(0.3, 0.9, 0.3, 0.4, 0.55, 0.4, DEEP, 0.03)
	_block(0.3, 1.3, 0.54, 0.36, 0.14, 0.14, STEEL, 0.02)
	var shakes: PackedColorArray = [PINK, Color("f3e7a8"), Color("9a6a48")]
	for i in 3:
		cylinder(Vector3(0.2 + i * 0.1, 1.12, 0.56), 0.008, 0.18, STEEL, -1.0, 6)
		cylinder(Vector3(-0.5 + i * 0.16, 0.9, 0.45), 0.035, 0.13, shakes[i], 0.045, 10)
	for i in 3:
		cylinder(Vector3(-0.35 + i * 0.03, 0.9 + i * 0.04, 0.2), 0.02, 0.22, WHITE, 0.07, 10)
	_fryers(-6.2)
	_work_table(-7.85, 1.2)
	# Buns, a tub of mayonnaise and a tray with raw snacks.
	_block(-0.25, 0.9, 0.36, 0.5, 0.04, 0.4, STEEL.darkened(0.1), 0.01)
	for i in 4:
		box(Vector3(-0.42 + i * 0.11, 0.96, 0.36), Vector3(0.07, 0.05, 0.3), FRIED.lightened(0.25), 0.02)
	cylinder(Vector3(0.3, 0.9, 0.36), 0.14, 0.28, WHITE, 0.16, 12)
	cylinder(Vector3(0.3, 1.18, 0.36), 0.165, 0.02, DEEP, -1.0, 12)
	# Boxes in the back corner.
	_place(RIGHT - 0.075, 0, -9.45, -90)
	_block(0, 0, 0.3, 0.62, 0.4, 0.5, PINE.darkened(0.12), 0.01)
	_block(0.04, 0.4, 0.3, 0.55, 0.35, 0.45, PINE, 0.01)
	_block(0, 0.55, 0.526, 0.3, 0.1, 0.004, WHITE, 0.0)
	_solid(0, 0.3, 0.7, 0.6, 0.78)


## Steel table against the kitchen wall, with a shelf below. `z` is its middle. Leaves the pen on it.
func _work_table(z: float, width: float) -> void:
	_place(RIGHT - 0.075, 0, z, -90)
	_block(0, 0.86, 0.36, width, 0.04, 0.7, STEEL, 0.01)
	_block(0, 0.9, 0.02, width, 0.25, 0.03, STEEL, 0.0)
	_block(0, 0.16, 0.36, width - 0.08, 0.03, 0.62, STEEL.darkened(0.1), 0.0)
	for side in CORNERS:
		_block(side.x * (width * 0.5 - 0.04), 0, 0.36 + side.y * 0.3, 0.05, 0.86, 0.05, STEEL.darkened(0.2), 0.0)
	_solid(0, 0.36, width, 0.72, 0.95)


## Three fryers with baskets below a hood.
func _fryers(z: float) -> void:
	_place(RIGHT - 0.075, 0, z, -90)
	_block(0, 0.9, 0.02, 1.7, 0.5, 0.03, STEEL, 0.0)
	for i in 3:
		var at := (i - 1) * 0.54
		_block(at, 0, 0.36, 0.44, 0.1, 0.6, DARK, 0.0)
		_block(at, 0.1, 0.36, 0.52, 0.8, 0.68, STEEL, 0.01)
		_block(at, 0.9, 0.36, 0.44, 0.012, 0.5, OIL, 0.0)
		_block(at, 0.14, 0.702, 0.44, 0.42, 0.01, STEEL.lightened(0.12), 0.006)
		_block(at, 0.62, 0.702, 0.4, 0.14, 0.01, DEEP, 0.0)
		cylinder(Vector3(at - 0.1, 0.69, 0.705), 0.03, 0.02, STEEL, -1.0, 10, PLAIN, FLAT)
		box(Vector3(at + 0.12, 0.69, 0.71), Vector3(0.03, 0.03, 0.01), Color("ff5a3a"), 0.0, GLOW)
		# Basket with a handle. The last one is frying.
		var lift := 0.0 if i == 2 else 0.07
		_block(at, 0.9 + lift, 0.34, 0.3, 0.08, 0.32, STEEL.darkened(0.3), 0.0)
		_block(at, 0.975 + lift, 0.34, 0.26, 0.02, 0.28, OIL if i == 2 else GOLD, 0.0)
		_rod(Vector3(at, 0.96 + lift, 0.5), Vector3(at, 1.12 + lift, 0.8), 0.012, DARK)
	_solid(0, 0.36, 1.66, 0.72, 0.95)
	_block(0, 1.95, 0.45, 1.9, 0.4, 0.9, STEEL, 0.03)
	_block(0, 2.35, 0.3, 0.6, 0.4, 0.5, STEEL, 0.0)
	_block(0, 1.93, 0.45, 1.7, 0.03, 0.7, DARK, 0.0)
	box(Vector3(0, 1.925, 0.8), Vector3(1.2, 0.02, 0.06), LAMP, 0.0, GLOW)


# --- Customers --------------------------------------------------------------------------------

## Tables along the left wall, and things near the door.
func _seats() -> void:
	for z in TABLES:
		chair(-3.54, 0, z, 90, STEEL.darkened(0.2), DEEP)
		chair(-1.86, 0, z, -90, STEEL.darkened(0.2), DEEP)
		_place(-2.7, 0, z, 0)
		cylinder(Vector3.ZERO, 0.24, 0.03, STEEL.darkened(0.3), -1.0, 14)
		cylinder(Vector3(0, 0.03, 0), 0.04, 0.69, STEEL.darkened(0.3), -1.0, 8)
		_block(0, 0.715, 0, 0.77, 0.02, 0.77, DEEP, 0.0)
		_block(0, 0.72, 0, 0.75, 0.04, 0.75, WHITE, 0.015)
		cylinder(Vector3(-0.08, 0.76, 0.05), 0.03, 0.14, RED, 0.015, 8)
		cylinder(Vector3(0.02, 0.76, -0.06), 0.03, 0.14, Color("f3e7a8"), 0.015, 8)
		_block(0.14, 0.76, 0.08, 0.1, 0.08, 0.04, STEEL, 0.005)
		_block(0.14, 0.77, 0.08, 0.08, 0.08, 0.03, WHITE, 0.0)
		_solid(0, 0, 0.75, 0.75, 0.78)
		pendant(-2.7, 0, z, SKY, 0.7, 4.5, 0.5)
	picture(LEFT + 0.075, 2.05, -2.8, 90, 0.5, 0)
	wall_clock(LEFT + 0.075, 2.1, -5.2, 90, DEEP)
	picture(LEFT + 0.075, 2.05, -7.6, 90, 0.5, 3)
	# A big cone beside the door.
	_place(1.0, 0, -0.5, 0)
	cylinder(Vector3.ZERO, 0.22, 0.05, DARK, -1.0, 14)
	cylinder(Vector3(0, 0.05, 0), 0.03, 0.35, STEEL, -1.0, 8)
	_cone(Vector3(0, 0.35, 0), 0.19, CREAM_ICE)
	_solid(0, 0, 0.44, 0.44, 1.5)
	# Bin.
	_place(-0.95, 0, -0.4, 0)
	cylinder(Vector3.ZERO, 0.2, 0.75, DEEP, -1.0, 14)
	cylinder(Vector3(0, 0.75, 0), 0.21, 0.05, DARK, 0.12, 14)
	_solid(0, 0, 0.4, 0.4, 0.8)
	plant(-3.5, 0, -0.45, 1.2, WHITE)


## The fridge with cans and the gambling machine, against the back wall.
func _back_wall(drinks: String, machine: String) -> void:
	fridge_wall(-0.95, 0, -DEPTH + 0.075, 0, 1.6)
	label(drinks, Vector3(0, 2.09, 0.765), 0.16, WHITE)
	_place(-3.1, 0, -DEPTH + 0.075, 0)
	_block(0, 0, 0.28, 0.66, 1.78, 0.56, DEEP.darkened(0.35), 0.02)
	_block(0, 0.72, 0.4, 0.68, 0.06, 0.4, STEEL, 0.01)
	box(Vector3(0, 1.57, 0.563), Vector3(0.58, 0.3, 0.01), GOLD, 0.0, GLOW)
	label(machine, Vector3(0, 1.57, 0.572), 0.1, DEEP.darkened(0.3))
	# Three reels with fruit.
	var fruit: PackedColorArray = [RED, YELLOW, LEAF]
	for i in 3:
		var x := (i - 1) * 0.18
		box(Vector3(x, 1.14, 0.563), Vector3(0.16, 0.42, 0.01), CREAM_ICE, 0.0, GLOW)
		for j in 3:
			ball(Vector3(x, 1.01 + j * 0.13, 0.57), Vector3(0.045, 0.045, 0.012), fruit[(i + j * 2) % 3], 10, 6)
	_block(0, 1.13, 0.57, 0.58, 0.012, 0.006, RED, 0.0)
	# Buttons, the coin slot and the tray.
	var buttons: PackedColorArray = [RED, YELLOW, LEAF, SKY, WHITE]
	for i in 5:
		box(Vector3((i - 2) * 0.11, 0.795, 0.5), Vector3(0.07, 0.03, 0.07), buttons[i], 0.01, GLOW)
	_block(0.24, 0.5, 0.563, 0.05, 0.1, 0.01, STEEL, 0.0)
	_block(0, 0.2, 0.58, 0.4, 0.12, 0.06, STEEL.darkened(0.3), 0.01)
	for side: float in [-1.0, 1.0]:
		for i in 6:
			ball(Vector3(side * 0.31, 0.9 + i * 0.15, 0.565), Vector3(0.018, 0.018, 0.01), buttons[i % 2], 6, 4, GLOW)
	light(Vector3(0, 1.3, 1.0), Color("ffd98a"), 0.4, 2.8)
	_solid(0, 0.28, 0.68, 0.58, 1.8)
