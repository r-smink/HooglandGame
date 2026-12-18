extends HomeFurniture
## Cafetaria 't Toetje: a snack bar with a counter, a kitchen behind it, a wall of snacks and a few tables.
## The menu boards are filled from the goods in toetje.json. The kebab spit turns: it is a node of its own.

const HALF: float = 5.0
const DEPTH: float = 9.0
## The staff side of the counter. The customer side is 0.7 m closer to the door.
const COUNTER_BACK: float = -5.7
const COUNTER_MIDDLE: float = -1.65
## The boards hang from the left wall to the storage.
const MENU_MIDDLE: float = -1.2
const MENU_SPAN: float = 7.44
const SPIT_X: float = 1.0
const SPIT_SECONDS_PER_TURN: float = 9.0
const BACK: float = -DEPTH + 0.07
const TOMATO := Color("c8452f")
const PAINT := Color("f9edd3")
const BRICK := Color("b4694c")
const TILE := Color("fff8ea")
const BOARD := Color("2c2a2e")
const FRIED := Color("b5722e")
const GOLD := Color("e9b84a")
const MEAT := Color("7a4528")
const OIL := Color("c98f2a")
const LAMP := Color("fff1c4")
const ROAST := Color("9a5a30")
const EMBER := Color("ff7a2a")
const FLAT := Basis(Vector3.RIGHT, PI * 0.5)


## Turns the meat around the spit.
class Turner:
	extends Node3D

	var seconds_per_turn: float = 9.0

	func _process(delta: float) -> void:
		if is_visible_in_tree():
			rotate_y(TAU * delta / seconds_per_turn)


## The meat on the spit, kept apart from the rest so it can turn.
var _meat := HomeMesh.new()
var _meat_at := Transform3D.IDENTITY


func build(household: StringName) -> void:
	var home: Dictionary = HomeManager.load_homes()[household]
	var texts: Dictionary = home.get("texts", {})
	var goods: Array = home.get("goods", [])
	_room()
	_counter(str(home["sign"]))
	_menu(goods)
	_kitchen()
	_snack_wall(str(texts.get("snack_wall", "")))
	_seats(str(texts.get("drinks", "")))


func commit() -> Node3D:
	var root := super()
	var turner := Turner.new()
	turner.name = "KebabSpit"
	turner.seconds_per_turn = SPIT_SECONDS_PER_TURN
	turner.transform = _meat_at
	turner.add_child(_meat.commit())
	root.add_child(turner)
	return root


func _room() -> void:
	backdrop(Vector3(0, 0, -DEPTH * 0.5), 12)
	slab(-HALF, -DEPTH, HALF, 0, 0, &"floor_tiles", Color("f6ead6"))
	slab(-HALF, -DEPTH, HALF, 0, STOREY, &"concrete")
	wall(Vector2(-HALF, 0), Vector2(HALF, 0), 0, BRICK, PAINT,
			[window(2.3, 3.2, 0.6, 2.4), closed_door(HALF, TOMATO, true), window(7.7, 3.2, 0.6, 2.4)])
	wall(Vector2(-HALF, -DEPTH), Vector2(HALF, -DEPTH), 0, TILE, BRICK)
	wall(Vector2(-HALF, -DEPTH), Vector2(-HALF, 0), 0, BRICK, PAINT)
	wall(Vector2(HALF, -DEPTH), Vector2(HALF, 0), 0, PAINT, BRICK)
	# The storage is behind the fridge with drinks.
	wall(Vector2(2.6, -5.35), Vector2(HALF, -5.35), 0, PAINT, PAINT)
	# Tiles halfway up the side walls and all the way up in the kitchen.
	for side: float in [-1.0, 1.0]:
		panel(side * (HALF - 0.075), 0, -DEPTH * 0.5, -side * 90.0, DEPTH, 1.15, &"floor_tiles", Color("f3d9b0"))
		_block(0, 1.15, 0.012, DEPTH, 0.07, 0.024, TOMATO, 0.0)
	panel(0, 0, BACK + 0.005, 0, HALF * 2.0, CEILING, &"floor_tiles", TILE)
	door_mat(0, 0, -0.7, 0, DARK)
	ceiling_light(-1.8, CEILING, -2.5, 0.9, 6.5)
	ceiling_light(1.0, CEILING, -3.4, 0.9, 6.5)
	for x: float in [-2.5, 1.2]:
		_place(x, CEILING, -7.1, 0)
		_block(0, -0.05, 0, 1.5, 0.05, 0.2, WHITE, 0.0)
		box(Vector3(0, -0.06, 0), Vector3(1.4, 0.02, 0.14), LAMP, 0.0, GLOW)
		light(Vector3(0, -0.5, 0), Color("fff1dc"), 0.8, 6.0)


# --- Counter and menu -------------------------------------------------------------------------

## Stands with its back to the kitchen. The glass display is on the left, the till on the right.
func _counter(title: String) -> void:
	var width := 6.5
	_place(COUNTER_MIDDLE, 0, COUNTER_BACK, 0)
	_block(0, 0, 0.36, width - 0.06, 0.1, 0.6, DARK, 0.0)
	_block(0, 0.1, 0.35, width, 0.8, 0.7, TOMATO, 0.0)
	_block(0, 0.3, 0.702, width, 0.42, 0.01, PAINT, 0.0)
	_block(0, 0.9, 0.37, width + 0.06, 0.05, 0.8, STEEL, 0.015)
	label(title, Vector3(1.65, 0.51, 0.71), 0.3, TOMATO)
	_solid(0, 0.36, width, 0.78, 1.0)
	_display(-1.6, 3.2)

	var sauces: PackedColorArray = [Color("f5efcf"), TOMATO, Color("a8632a")]
	for i in 3:
		var at := Vector3(0.45 + i * 0.2, 0.95, 0.5)
		cylinder(at, 0.065, 0.2, sauces[i], -1.0, 12)
		cylinder(at + Vector3.UP * 0.2, 0.012, 0.1, STEEL, -1.0, 6)
		box(at + Vector3(0, 0.3, 0.04), Vector3(0.02, 0.02, 0.1), STEEL)
	# Till, with the screen to the staff.
	_block(1.65, 0.95, 0.3, 0.4, 0.12, 0.36, DARK, 0.02)
	var tilt := Basis(Vector3.RIGHT, -0.2)
	box(Vector3(1.65, 1.27, 0.3), Vector3(0.36, 0.28, 0.04), DARK, 0.015, PLAIN, [], tilt)
	box(Vector3(1.65, 1.27, 0.273), Vector3(0.31, 0.23, 0.01), Color("a6e0c0"), 0.0, GLOW, [], tilt)
	_block(1.2, 0.95, 0.6, 0.1, 0.04, 0.16, DARK, 0.01)
	_block(2.3, 0.95, 0.5, 0.14, 0.12, 0.1, STEEL, 0.01)
	_block(2.3, 0.97, 0.5, 0.11, 0.12, 0.08, WHITE, 0.0)
	_block(2.75, 0.95, 0.5, 0.22, 0.05, 0.14, PINE, 0.01)
	for i in 5:
		_block(2.67 + i * 0.04, 1.0, 0.5, 0.012, 0.008, 0.12, OAK, 0.0)


## Glass case with trays of snacks on the counter. `x` is its middle.
func _display(x: float, width: float) -> void:
	_block(x, 0.95, 0.36, width, 0.06, 0.66, STEEL.darkened(0.15), 0.0)
	for i in 5:
		var tray := x + (i - 2) * 0.62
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
					box(Vector3(column, 1.05, row), Vector3(0.15, 0.03, 0.11), GOLD, 0.014)
				3:
					ball(Vector3(column, 1.09, row), Vector3(0.055, 0.055, 0.055), MEAT.darkened(0.15), 10, 6)
				4:
					cylinder(Vector3(column, 1.035, row), 0.065, 0.035, FRIED.lightened(0.15), -1.0, 12)
	var pane := Color(0.8, 0.93, 1.0, 0.15)
	box(Vector3(x, 1.23, 0.685), Vector3(width, 0.44, 0.01), pane, 0.0, GLASS)
	box(Vector3(x, 1.455, 0.4), Vector3(width, 0.01, 0.58), pane, 0.0, GLASS)
	for side: float in [-1.0, 1.0]:
		box(Vector3(x + side * width * 0.5, 1.23, 0.4), Vector3(0.01, 0.44, 0.58), pane, 0.0, GLASS)
		_block(x + side * width * 0.5, 1.01, 0.685, 0.03, 0.46, 0.03, STEEL, 0.0)
	_block(x, 1.45, 0.685, width + 0.03, 0.03, 0.03, STEEL, 0.0)
	box(Vector3(x, 1.435, 0.6), Vector3(width - 0.1, 0.015, 0.04), LAMP, 0.0, GLOW)
	light(Vector3(x, 1.3, 0.95), WARM, 0.5, 2.6)
	collider(Vector3(x, 1.2, 0.36), Vector3(width, 0.5, 0.66), PhysicsLayers.PROPS)


## One hanging board per group of goods, above the staff side of the counter.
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
	var pitch := minf(2.15, MENU_SPAN / groups.size())
	var width := pitch - 0.1
	for i in groups.size():
		var group := groups[i]
		_place(MENU_MIDDLE + (i - (groups.size() - 1) * 0.5) * pitch, 1.95, COUNTER_BACK + 0.1, 0)
		_block(0, 0, 0, width, 0.78, 0.05, TOMATO, 0.01)
		_block(0, 0.03, 0.02, width - 0.06, 0.72, 0.02, BOARD, 0.0)
		# Keeps the camera on one side of the board.
		collider(Vector3(0, 0.39, 0), Vector3(width, 0.78, 0.05), PhysicsLayers.WORLD)
		for side: float in [-1.0, 1.0]:
			_rod(Vector3(side * (width * 0.5 - 0.1), 0.78, 0), Vector3(side * (width * 0.5 - 0.1), CEILING - 1.95, 0), 0.008, DARK)
		label(group, Vector3(0, 0.655, 0.035), 0.12, YELLOW)
		_block(0, 0.565, 0.03, width - 0.3, 0.008, 0.004, YELLOW, 0.0)
		label(names[group].strip_edges(), Vector3(-0.28, 0.29, 0.035), 0.085, WHITE)
		label(prices[group].strip_edges(), Vector3(width * 0.5 - 0.3, 0.29, 0.035), 0.085, WHITE)


# --- Kitchen ----------------------------------------------------------------------------------

func _kitchen() -> void:
	_work_table(-4.2, 1.3)
	_block(-0.3, 0.9, 0.36, 0.5, 0.1, 0.4, STEEL.darkened(0.1), 0.01)
	box(Vector3(-0.3, 1.02, 0.36), Vector3(0.44, 0.07, 0.34), GOLD, 0.03)
	for i in 3:
		cylinder(Vector3(0.25 + i * 0.03, 0.9 + i * 0.04, 0.3), 0.02, 0.22, WHITE, 0.07, 10)
	cylinder(Vector3(0.12, 0.9, 0.56), 0.035, 0.12, STEEL, -1.0, 10)
	cylinder(Vector3(-0.3, 0.19, 0.36), 0.15, 0.3, WHITE, 0.17, 12)
	cylinder(Vector3(-0.3, 0.49, 0.36), 0.175, 0.02, BLUE, -1.0, 12)
	_block(0.3, 0.19, 0.36, 0.4, 0.3, 0.4, PINE.darkened(0.1), 0.01)
	_fryers(-2.5)
	_grill(-0.75)
	_kebab(SPIT_X)
	_work_table(2.17, 1.3)
	# Milkshake machine.
	_block(-0.33, 0.9, 0.3, 0.4, 0.55, 0.4, WHITE, 0.03)
	_block(-0.33, 1.3, 0.54, 0.36, 0.14, 0.14, STEEL, 0.02)
	var shakes: PackedColorArray = [PINK, Color("f3e7a8"), Color("9a6a48")]
	for i in 3:
		cylinder(Vector3(-0.43 + i * 0.1, 1.12, 0.56), 0.008, 0.18, STEEL, -1.0, 6)
		cylinder(Vector3(-0.53 + i * 0.2, 0.9, 0.6), 0.035, 0.13, shakes[i], 0.045, 10)
	# Coffee machine.
	_block(0.35, 0.9, 0.28, 0.45, 0.42, 0.36, DARK, 0.03)
	_block(0.35, 1.02, 0.5, 0.3, 0.02, 0.12, STEEL, 0.0)
	box(Vector3(0.47, 1.24, 0.462), Vector3(0.03, 0.03, 0.01), Color("ff5a3a"), 0.0, GLOW)
	for i in 3:
		mug(Vector3(0.23 + i * 0.12, 1.32, 0.26), WHITE)
	mug(Vector3(0.35, 1.04, 0.5), WHITE)
	# Storage: freezer and boxes.
	fridge(4.4, 0, BACK, 0, STEEL)
	_place(3.3, 0, BACK, 0)
	_block(0, 0, 0.3, 0.62, 0.4, 0.5, PINE.darkened(0.12), 0.01)
	_block(0.04, 0.4, 0.3, 0.55, 0.35, 0.45, PINE, 0.01)
	_block(0, 0.55, 0.526, 0.3, 0.1, 0.004, WHITE, 0.0)
	ball(Vector3(0.75, 0.22, 0.3), Vector3(0.3, 0.22, 0.26), Color("b99a6b"), 10, 6)
	_solid(0.2, 0.3, 1.2, 0.6, 0.78)


## Steel table against the back wall, with a shelf below. Leaves the pen on it.
func _work_table(x: float, width: float) -> void:
	_place(x, 0, BACK, 0)
	_block(0, 0.86, 0.36, width, 0.04, 0.7, STEEL, 0.01)
	_block(0, 0.9, 0.02, width, 0.25, 0.03, STEEL, 0.0)
	_block(0, 0.16, 0.36, width - 0.08, 0.03, 0.62, STEEL.darkened(0.1), 0.0)
	for side in CORNERS:
		_block(side.x * (width * 0.5 - 0.04), 0, 0.36 + side.y * 0.3, 0.05, 0.86, 0.05, STEEL.darkened(0.2), 0.0)
	_solid(0, 0.36, width, 0.72, 0.95)


## Three fryers with baskets below a hood.
func _fryers(x: float) -> void:
	_place(x, 0, BACK, 0)
	_block(0, 0.9, 0.02, 1.7, 0.5, 0.03, STEEL, 0.0)
	for i in 3:
		var at := (i - 1) * 0.54
		_block(at, 0, 0.36, 0.44, 0.1, 0.6, DARK, 0.0)
		_block(at, 0.1, 0.36, 0.52, 0.8, 0.68, STEEL, 0.01)
		_block(at, 0.9, 0.36, 0.44, 0.012, 0.5, OIL, 0.0)
		_block(at, 0.14, 0.702, 0.44, 0.42, 0.01, STEEL.lightened(0.12), 0.006)
		_block(at, 0.62, 0.702, 0.4, 0.14, 0.01, DARK, 0.0)
		cylinder(Vector3(at - 0.1, 0.69, 0.705), 0.03, 0.02, STEEL, -1.0, 10, PLAIN, FLAT)
		box(Vector3(at + 0.12, 0.69, 0.71), Vector3(0.03, 0.03, 0.01), Color("ff5a3a"), 0.0, GLOW)
		# Basket with a handle. The middle one is frying.
		var lift := 0.0 if i == 1 else 0.07
		_block(at, 0.9 + lift, 0.34, 0.3, 0.08, 0.32, STEEL.darkened(0.3), 0.0)
		_block(at, 0.975 + lift, 0.34, 0.26, 0.02, 0.28, OIL if i == 1 else GOLD, 0.0)
		_rod(Vector3(at, 0.96 + lift, 0.5), Vector3(at, 1.12 + lift, 0.8), 0.012, DARK)
	_solid(0, 0.36, 1.66, 0.72, 0.95)
	_block(0, 1.95, 0.45, 1.9, 0.4, 0.9, STEEL, 0.03)
	_block(0, 2.35, 0.3, 0.6, 0.4, 0.5, STEEL, 0.0)
	_block(0, 1.93, 0.45, 1.7, 0.03, 0.7, DARK, 0.0)
	box(Vector3(0, 1.925, 0.8), Vector3(1.2, 0.02, 0.06), LAMP, 0.0, GLOW)
	light(Vector3(0, 1.7, 0.6), WARM, 0.6, 3.5)


## Baking plate with burgers and a pan of meatballs in gravy.
func _grill(x: float) -> void:
	_place(x, 0, BACK, 0)
	_block(0, 0.9, 0.02, 1.0, 0.5, 0.03, STEEL, 0.0)
	_block(0, 0, 0.36, 1.0, 0.86, 0.68, STEEL, 0.01)
	_block(0, 0.86, 0.36, 0.96, 0.05, 0.62, DARK, 0.01)
	for i in 3:
		cylinder(Vector3(-0.32 + i * 0.17, 0.91, 0.24), 0.065, 0.025, MEAT, -1.0, 10)
		cylinder(Vector3(-0.3 + i * 0.3, 0.6, 0.705), 0.03, 0.02, DARK, -1.0, 10, PLAIN, FLAT)
	cylinder(Vector3(0.24, 0.91, 0.42), 0.17, 0.09, STEEL.darkened(0.25), -1.0, 14)
	cylinder(Vector3(0.24, 0.985, 0.42), 0.155, 0.018, MEAT.darkened(0.2), -1.0, 14)
	for i in 4:
		var turn := TAU * i / 4.0
		ball(Vector3(0.24 + cos(turn) * 0.07, 1.0, 0.42 + sin(turn) * 0.07), Vector3(0.05, 0.045, 0.05), MEAT, 8, 6)
	_rod(Vector3(0.4, 0.97, 0.45), Vector3(0.62, 0.99, 0.52), 0.012, DARK)
	_solid(0, 0.36, 1.0, 0.72, 0.95)


## Kebab grill: glowing elements against the wall, a spit in front of them and a tray below. The meat is in `_meat`.
func _kebab(x: float) -> void:
	_place(x, 0, BACK, 0)
	_block(0, 0, 0.36, 0.96, 0.86, 0.68, STEEL, 0.01)
	_block(0, 0.86, 0.36, 1.0, 0.04, 0.72, STEEL.lightened(0.1), 0.01)
	_block(0, 0.14, 0.702, 0.86, 0.62, 0.01, STEEL.lightened(0.12), 0.006)
	_solid(0, 0.36, 0.96, 0.72, 0.95)
	# The grill is a steel case with three glowing elements.
	_block(0, 0.9, 0.1, 0.74, 1.0, 0.2, STEEL.darkened(0.35), 0.015)
	for i in 3:
		box(Vector3(0, 1.09 + i * 0.27, 0.203), Vector3(0.62, 0.21, 0.01), EMBER, 0.0, GLOW)
		for j in 6:
			_block(-0.25 + j * 0.1, 0.99 + i * 0.27, 0.21, 0.012, 0.2, 0.008, DARK, 0.0)
	_block(0, 1.9, 0.26, 0.8, 0.05, 0.52, STEEL, 0.012)
	for side: float in [-1.0, 1.0]:
		_block(side * 0.385, 0.9, 0.16, 0.03, 1.0, 0.3, STEEL, 0.006)
	# Tray with cut meat, the spit and its motor.
	cylinder(Vector3(0, 0.9, 0.44), 0.26, 0.035, STEEL.darkened(0.12), 0.28, 16)
	cylinder(Vector3(0, 0.93, 0.44), 0.012, 0.97, STEEL.lightened(0.15), -1.0, 6)
	_block(0, 1.95, 0.44, 0.14, 0.09, 0.14, DARK, 0.02)
	for i in 7:
		var turn := i * 2.4
		box(Vector3(cos(turn) * 0.19, 0.945, 0.44 + sin(turn) * 0.19), Vector3(0.09, 0.012, 0.035),
				ROAST.darkened(0.1 * (i % 3)), 0.0, PLAIN, [], Basis(Vector3.UP, turn))
	light(Vector3(0, 1.4, 0.75), Color("ff9a4a"), 0.7, 2.6)
	# Long knife, and a stack of flat breads under a cloth.
	_block(-0.42, 0.9, 0.62, 0.035, 0.012, 0.3, STEEL.lightened(0.2), 0.0)
	_block(-0.42, 0.9, 0.82, 0.04, 0.025, 0.12, DARK, 0.008)
	for i in 4:
		cylinder(Vector3(0.4, 0.9 + i * 0.012, 0.68), 0.1, 0.012, Color("e8cf9c").darkened(0.04 * (i % 2)), -1.0, 12)
	_meat_at = pen * Transform3D(Basis.IDENTITY, Vector3(0, 0.98, 0.44))
	_build_meat()


## A cone of stacked slices, wide at the top, with darker roasted patches so the turning shows.
func _build_meat() -> void:
	var layers := 10
	for i in layers:
		var part := float(i) / (layers - 1)
		var radius := lerpf(0.1, 0.205, part) + 0.008 * sin(i * 2.3)
		var offset := Vector3(cos(i * 1.9), 0.0, sin(i * 1.9)) * 0.008
		_meat.cylinder(offset + Vector3.UP * i * 0.078, radius, 0.082, MEAT.lerp(ROAST, 0.35 + 0.3 * sin(i * 1.7)),
				radius + 0.012, 12)
		for j in 3:
			var turn := i * 1.1 + j * TAU / 3.0 + 0.4 * sin(i * 3.1 + j)
			var out := Vector3(cos(turn), 0.0, sin(turn))
			_meat.box(out * (radius + 0.004) + Vector3.UP * (i * 0.078 + 0.04), Vector3(0.012, 0.07, 0.09 + 0.03 * (j % 2)),
					MEAT.darkened(0.3) if (i + j) % 2 == 0 else ROAST.lightened(0.18), 0.004, PLAIN, [], Basis(Vector3.UP, -turn))
	# A tomato on top, and the disc that holds the meat.
	_meat.cylinder(Vector3(0, -0.02, 0), 0.1, 0.02, STEEL, -1.0, 12)
	_meat.ball(Vector3(0.02, layers * 0.078 + 0.05, 0), Vector3(0.062, 0.052, 0.062), TOMATO, 10, 6)


# --- Customers --------------------------------------------------------------------------------

## Hatches with snacks against the left wall.
func _snack_wall(title: String) -> void:
	var width := 3.2
	_place(-HALF + 0.07, 0, -2.7, 90)
	_block(0, 0, 0.22, width, 2.15, 0.44, STEEL, 0.01)
	_block(0, 1.87, 0.23, width + 0.02, 0.28, 0.48, TOMATO, 0.01)
	label(title, Vector3(0, 2.01, 0.475), 0.2, PAINT)
	_block(0, 0.1, 0.443, width - 0.1, 0.5, 0.006, STEEL.darkened(0.12), 0.0)
	for column in 8:
		var x := (column - 3.5) * 0.38
		_block(x, 1.75, 0.443, 0.1, 0.07, 0.008, DARK, 0.0)
		_block(x, 1.78, 0.449, 0.05, 0.008, 0.004, YELLOW, 0.0)
		for row in 5:
			var y := 0.68 + row * 0.21
			var is_empty := (column * 5 + row * 3) % 7 == 0
			box(Vector3(x, y + 0.09, 0.443), Vector3(0.33, 0.17, 0.008), Color("4a4037") if is_empty else Color("ffe6ae"),
					0.0, PLAIN if is_empty else GLOW)
			_block(x + 0.14, y + 0.06, 0.447, 0.015, 0.06, 0.012, STEEL.darkened(0.3), 0.0)
			if is_empty:
				continue
			_block(x - 0.02, y + 0.02, 0.447, 0.25, 0.012, 0.02, WHITE, 0.0)
			match row % 4:
				0:
					box(Vector3(x - 0.02, y + 0.06, 0.456), Vector3(0.22, 0.045, 0.02), MEAT, 0.018)
				1:
					box(Vector3(x - 0.02, y + 0.065, 0.456), Vector3(0.14, 0.06, 0.02), FRIED, 0.02)
				2:
					box(Vector3(x - 0.02, y + 0.075, 0.456), Vector3(0.17, 0.08, 0.016), GOLD, 0.03)
				3:
					ball(Vector3(x - 0.02, y + 0.085, 0.456), Vector3(0.052, 0.052, 0.012), MEAT.darkened(0.15), 10, 6)
	light(Vector3(0, 1.3, 1.0), WARM, 0.4, 3.0)
	_solid(0, 0.23, width, 0.48, 2.15)


## Tables, the fridge with drinks and things near the door.
func _seats(drinks: String) -> void:
	fridge_wall(3.85, 0, -5.28, 0, 1.6)
	label(drinks, Vector3(0, 2.09, 0.765), 0.16, WHITE)
	for z: float in [-1.05, -2.75]:
		_snack_table(3.85, z)
		pendant(3.85, 0, z, TOMATO, 0.8, 5.0, 0.45)
	picture(HALF - 0.075, 1.75, -1.9, -90, 0.6, 1)
	wall_clock(HALF - 0.075, 2.0, -3.9, -90, TOMATO)
	# Standing table.
	_place(-2.7, 0, -1.1, 0)
	cylinder(Vector3.ZERO, 0.24, 0.03, DARK, -1.0, 14)
	cylinder(Vector3(0, 0.03, 0), 0.04, 1.03, DARK, -1.0, 8)
	cylinder(Vector3(0, 1.06, 0), 0.36, 0.04, WHITE, -1.0, 20)
	_sauces(1.1)
	_solid(0, 0, 0.6, 0.6, 1.1)
	# Bin.
	_place(1.5, 0, -0.4, 0)
	cylinder(Vector3.ZERO, 0.2, 0.75, STEEL.darkened(0.25), -1.0, 14)
	cylinder(Vector3(0, 0.75, 0), 0.21, 0.05, DARK, 0.12, 14)
	_solid(0, 0, 0.4, 0.4, 0.8)
	plant(-4.45, 0, -0.45, 1.4, TOMATO)


func _snack_table(x: float, z: float) -> void:
	chair(x - 0.84, 0, z, 90, DARK, TOMATO)
	chair(x + 0.84, 0, z, -90, DARK, TOMATO)
	_place(x, 0, z, 0)
	cylinder(Vector3.ZERO, 0.24, 0.03, DARK, -1.0, 14)
	cylinder(Vector3(0, 0.03, 0), 0.04, 0.69, DARK, -1.0, 8)
	_block(0, 0.715, 0, 0.77, 0.02, 0.77, TOMATO, 0.0)
	_block(0, 0.72, 0, 0.75, 0.04, 0.75, WHITE, 0.015)
	_sauces(0.76)
	_solid(0, 0, 0.75, 0.75, 0.78)


## Ketchup, mayonnaise and napkins on a table top at height `y`.
func _sauces(y: float) -> void:
	cylinder(Vector3(-0.08, y, 0.05), 0.03, 0.14, TOMATO, 0.015, 8)
	cylinder(Vector3(0.02, y, -0.06), 0.03, 0.14, Color("f3e7a8"), 0.015, 8)
	_block(0.14, y, 0.08, 0.1, 0.08, 0.04, STEEL, 0.005)
	_block(0.14, y + 0.01, 0.08, 0.08, 0.08, 0.03, WHITE, 0.0)
