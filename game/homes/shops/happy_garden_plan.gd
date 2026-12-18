extends HomeFurniture
## Restaurant Happy Garden: a hall with a stair up to an old fashioned restaurant on the first floor, with round
## tables, an aquarium and a take away counter in front of the hatch to the kitchen.
## The menu boards are filled from the goods in happy_garden.json.

## Half the width of the hall on the ground floor and of the stairwell above it.
const HALL: float = 1.2
const STAIR_FOOT: float = -3.0
const STAIR_TOP: float = -7.8
## The restaurant on the first floor runs from the west wall of the hall to EAST.
const UP: float = STOREY
const EAST: float = 10.0
const DEPTH: float = 11.0
const KITCHEN_WALL: float = -9.6
const KITCHEN_WEST: float = 3.6
## Middle of the hatch, where the customer and the cashier stand.
const COUNTER_X: float = 7.2
const COUNTER_WEST: float = 5.2
## The staff side of the counter. The customer side is 0.7 m closer to the tables.
const COUNTER_BACK: float = -8.55
const HATCH_WIDTH: float = 1.8
const HATCH_BOTTOM: float = 1.0
const HATCH_TOP: float = 2.05
const LACQUER := Color("a8261c")
const GOLD := Color("d9a93f")
const PAINT := Color("f3e6c8")
const BRICK := Color("a9674c")
const WOOD := Color("4a2c20")
const CARPET := Color("8a2c2c")
const CLOTH := Color("fbf8f1")
const TILE := Color("f2f2ec")
const BOARD := Color("2c2a2e")
const LANTERN := Color("e8392b")
const WATER := Color("2f86b4")
const KOI := Color("f26a1b")
const FLAT := Basis(Vector3.RIGHT, PI * 0.5)


func build(household: StringName) -> void:
	var home: Dictionary = HomeManager.load_homes()[household]
	var texts: Dictionary = home.get("texts", {})
	_structure()
	_hall(str(home["sign"]), str(texts.get("upstairs", "")))
	_dining_room(str(texts.get("reserved", "")))
	_counter(str(home["sign"]), str(texts.get("takeaway", "")))
	_menu(home.get("goods", []))
	_kitchen()
	_aquarium(0, -DEPTH + 0.07)
	_corner_of_the_host()


# --- Structure --------------------------------------------------------------------------------

func _structure() -> void:
	backdrop(Vector3(EAST * 0.5, 0, -DEPTH * 0.5), 23)
	# The hall and the stair.
	slab(-HALL, STAIR_TOP, HALL, 0, 0, &"floor_tiles", Color("e2d2b8"))
	wall(Vector2(-HALL, 0), Vector2(HALL, 0), 0, BRICK, PAINT, [closed_door(HALL, LACQUER, true)])
	# Behind the top step, so nobody walks against it.
	wall(Vector2(-HALL, STAIR_TOP - 0.08), Vector2(HALL, STAIR_TOP - 0.08), 0, PAINT, BRICK)
	wall(Vector2(-HALL, STAIR_TOP), Vector2(-HALL, 0), 0, BRICK, PAINT)
	wall(Vector2(HALL, STAIR_TOP), Vector2(HALL, 0), 0, PAINT, PAINT)
	stairs(0, 0, STAIR_FOOT, 0, HALL * 2.0 - WALL, UP, STAIR_FOOT - STAIR_TOP, CARPET, true)
	# The first floor, around the stairwell.
	slab(-HALL, STAIR_FOOT, HALL, 0, UP, &"concrete", CARPET)
	slab(-HALL, -DEPTH, HALL, STAIR_TOP, UP, &"concrete", CARPET)
	slab(HALL, -DEPTH, EAST, 0, UP, &"concrete", CARPET)
	slab(-HALL, -DEPTH, EAST, 0, UP * 2.0, &"concrete")
	wall(Vector2(-HALL, 0), Vector2(EAST, 0), UP, BRICK, PAINT,
			[window(1.2, 1.4, 0.8), window(4.8, 2.2, 0.8), window(8.6, 2.2, 0.8)])
	wall(Vector2(-HALL, -DEPTH), Vector2(EAST, -DEPTH), UP, PAINT, BRICK)
	wall(Vector2(-HALL, -DEPTH), Vector2(-HALL, 0), UP, BRICK, PAINT)
	wall(Vector2(EAST, -DEPTH), Vector2(EAST, 0), UP, PAINT, BRICK)
	# The kitchen, seen through the hatch only.
	var hatch := {"at": COUNTER_X - KITCHEN_WEST, "width": HATCH_WIDTH, "bottom": HATCH_BOTTOM, "top": HATCH_TOP, "kind": "hatch"}
	wall(Vector2(KITCHEN_WEST, KITCHEN_WALL), Vector2(EAST, KITCHEN_WALL), UP, PAINT, TILE, [hatch])
	wall(Vector2(KITCHEN_WEST, -DEPTH), Vector2(KITCHEN_WEST, KITCHEN_WALL), UP, PAINT, TILE)
	_guard(Vector3(HALL, UP, STAIR_FOOT), Vector3(HALL, UP, STAIR_TOP))
	_guard(Vector3(-HALL + 0.07, UP, STAIR_FOOT), Vector3(HALL, UP, STAIR_FOOT))
	# Dark wood below, with a golden edge.
	_wainscot(-HALL + 0.075, -DEPTH * 0.5, 90, DEPTH, 1.0)
	_wainscot(EAST - 0.075, KITCHEN_WALL * 0.5, -90, -KITCHEN_WALL, 1.0)
	_wainscot((EAST - HALL) * 0.5, -0.075, 180, EAST + HALL, 0.74)
	_wainscot((KITCHEN_WEST - HALL) * 0.5, -DEPTH + 0.075, 0, KITCHEN_WEST + HALL, 1.0)
	_wainscot((KITCHEN_WEST + EAST) * 0.5, KITCHEN_WALL + 0.075, 0, EAST - KITCHEN_WEST, 0.94)
	_wainscot(KITCHEN_WEST - 0.075, (KITCHEN_WALL - DEPTH) * 0.5, -90, DEPTH + KITCHEN_WALL, 1.0)


## Railing around the stairwell that nobody can jump over.
func _guard(from: Vector3, to: Vector3) -> void:
	railing(from, to, WOOD, GOLD)
	var along := (to - from).abs()
	collider((from + to) * 0.5 + Vector3.UP * 1.35, Vector3(maxf(along.x, 0.1), 2.7, maxf(along.z, 0.1)), PhysicsLayers.PROPS)


func _wainscot(x: float, z: float, yaw: float, width: float, height: float) -> void:
	panel(x, UP, z, yaw, width, height, &"planks", Color("8a5a44"))
	_block(0, height, 0.012, width, 0.06, 0.03, GOLD, 0.0)


## Red paper lantern on a cord from the ceiling at `y`. Without `energy` it gives no light.
func _lantern(x: float, y: float, z: float, drop: float, energy: float = 0.0, reach: float = 5.0) -> void:
	_place(x, y, z, 0)
	cylinder(Vector3(0, -drop, 0), 0.006, drop, DARK, -1.0, 6)
	cylinder(Vector3(0, -drop - 0.04, 0), 0.075, 0.04, GOLD, -1.0, 12)
	ball(Vector3(0, -drop - 0.21, 0), Vector3(0.21, 0.18, 0.21), LANTERN, 14, 8, GLOW)
	cylinder(Vector3(0, -drop - 0.42, 0), 0.075, 0.04, GOLD, -1.0, 12)
	cylinder(Vector3(0, -drop - 0.6, 0), 0.01, 0.18, GOLD, 0.03, 6)
	if energy > 0.0:
		light(Vector3(0, -drop - 0.55, 0), WARM, energy, reach)


# --- Hall -------------------------------------------------------------------------------------

func _hall(title: String, upstairs: String) -> void:
	door_mat(0, 0, -0.7, 0, CARPET)
	ceiling_light(0, CEILING, -1.5, 0.8, 5.0)
	_lantern(0, UP + CEILING, -5.6, 0.7, 0.8, 6.5)
	# Sign on the wall beside the stair.
	_place(HALL - 0.075, 0, -1.6, -90)
	_block(0, 1.25, 0.012, 1.9, 0.8, 0.024, GOLD, 0.0)
	_block(0, 1.28, 0.02, 1.84, 0.74, 0.024, LACQUER, 0.0)
	label(title, Vector3(0, 1.78, 0.05), 0.24, GOLD)
	label(upstairs, Vector3(0, 1.47, 0.05), 0.11, CLOTH)
	picture(-HALL + 0.075, 1.6, -1.6, 90, 0.6, 2)
	plant(-0.8, 0, -0.45, 1.3, LACQUER)
	# Handrails along the walls.
	pen = Transform3D.IDENTITY
	var foot := Vector3(0, 0.95, STAIR_FOOT)
	var top := Vector3(0, UP + 0.95, STAIR_TOP)
	_rod(foot + Vector3.LEFT * 1.07, top + Vector3.LEFT * 1.07, 0.022, GOLD)
	_rod(foot + Vector3.RIGHT * 1.07, foot.lerp(top, 0.66) + Vector3.RIGHT * 1.07, 0.022, GOLD)


# --- Restaurant -------------------------------------------------------------------------------

func _dining_room(reserved: String) -> void:
	_round_table(3.6, -1.8, 45.0, "")
	_round_table(7.4, -1.8, 45.0, reserved)
	_round_table(3.6, -5.2, 0.0, "")
	_lantern(3.6, UP + CEILING, -1.8, 0.35, 0.9, 6.0)
	_lantern(7.4, UP + CEILING, -1.8, 0.35, 0.9, 6.0)
	_lantern(3.6, UP + CEILING, -5.2, 0.35, 0.9, 6.0)
	for x: float in [1.7, 5.5, 9.3]:
		_lantern(x, UP + CEILING, -0.6, 0.25)
	ceiling_light(0, UP + CEILING, -8.8, 0.7, 5.5)
	for x: float in [0.0, 3.6, 7.4]:
		curtains(x, UP, -0.07, 180, 1.4 if x == 0.0 else 2.2, LACQUER)
	_bench()
	_sideboard()
	picture(EAST - 0.075, UP + 1.8, -5.1, -90, 0.7, 0)
	picture(EAST - 0.075, UP + 1.8, -2.2, -90, 0.6, 2)
	# Round ornament above the stairwell.
	_place(-HALL + 0.075, UP + 1.75, -5.4, 90)
	cylinder(Vector3.ZERO, 0.5, 0.03, GOLD, -1.0, 24, PLAIN, FLAT)
	cylinder(Vector3(0, 0, 0.01), 0.43, 0.03, LACQUER, -1.0, 24, PLAIN, FLAT)
	cylinder(Vector3(0, 0, 0.02), 0.16, 0.03, GOLD, -1.0, 16, PLAIN, FLAT)
	plant(9.5, UP, -0.55, 1.5, LACQUER)
	plant(9.5, UP, -6.9, 1.3, GOLD.darkened(0.2))
	plant(-0.75, UP, -0.5, 1.5, LACQUER)


## Table with a white cloth and a turntable, four chairs around it. `turn` is where the first chair stands, in degrees.
func _round_table(x: float, z: float, turn: float, card: String) -> void:
	round_rug(x, UP, z, 1.55, GOLD.darkened(0.3), CARPET.darkened(0.25))
	for i in 4:
		var angle := turn + 90.0 * i
		var out := Vector3(sin(deg_to_rad(angle)), 0, cos(deg_to_rad(angle)))
		chair(x + out.x * 1.2, UP, z + out.z * 1.2, angle + 180.0, WOOD, LACQUER)
	_place(x, UP, z, turn)
	cylinder(Vector3.ZERO, 0.3, 0.04, WOOD, -1.0, 14)
	cylinder(Vector3(0, 0.04, 0), 0.07, 0.66, WOOD, -1.0, 10)
	cylinder(Vector3(0, 0.42, 0), 0.74, 0.3, CLOTH.darkened(0.07), 0.7, 24)
	cylinder(Vector3(0, 0.72, 0), 0.7, 0.03, CLOTH, -1.0, 24)
	# Turntable with a teapot, bowls and soy sauce.
	cylinder(Vector3(0, 0.75, 0), 0.1, 0.02, WOOD, -1.0, 12)
	cylinder(Vector3(0, 0.77, 0), 0.34, 0.02, Color("6b3d2a"), -1.0, 24)
	ball(Vector3(0.14, 0.86, 0.05), Vector3(0.085, 0.07, 0.085), CLOTH, 10, 6)
	cylinder(Vector3(0.14, 0.92, 0.05), 0.03, 0.02, BLUE, -1.0, 8)
	_rod(Vector3(0.2, 0.86, 0.05), Vector3(0.29, 0.91, 0.05), 0.012, CLOTH)
	var food: PackedColorArray = [Color("b5722e"), Color("e9d9a8"), Color("7a9a4a")]
	for i in 3:
		var at := Vector3(cos(2.0 + i * 1.5) * 0.2, 0.79, sin(2.0 + i * 1.5) * 0.2)
		cylinder(at, 0.05, 0.05, CLOTH, 0.09, 12)
		cylinder(at + Vector3.UP * 0.04, 0.075, 0.012, food[i], -1.0, 12)
	cylinder(Vector3(0.02, 0.79, 0.24), 0.022, 0.11, BOARD, 0.012, 8)
	# Plates with a folded napkin.
	for i in 4:
		var angle := TAU * i / 4.0
		var at := Vector3(sin(angle) * 0.5, 0.75, cos(angle) * 0.5)
		cylinder(at, 0.12, 0.012, BLUE, 0.13, 16)
		cylinder(at + Vector3.UP * 0.006, 0.1, 0.01, CLOTH, -1.0, 16)
		cylinder(at + Vector3.UP * 0.016, 0.05, 0.13, LACQUER, 0.0, 8)
	if not card.is_empty():
		_block(0, 0.75, 0.6, 0.2, 0.09, 0.015, CLOTH, 0.0)
		label(card, Vector3(0, 0.795, 0.61), 0.035, LACQUER)
	_solid(0, 0, 1.1, 1.1, 0.78)


## Bench for who waits for a take away meal, with a small table beside it.
func _bench() -> void:
	_place(EAST - 0.075, UP, -4.9, -90)
	for side: float in [-1.0, 1.0]:
		_block(side * 0.85, 0, 0.24, 0.06, 0.4, 0.4, WOOD, 0.01)
	_block(0, 0.4, 0.25, 1.9, 0.06, 0.46, WOOD, 0.015)
	_block(0, 0.45, 0.26, 1.8, 0.07, 0.4, LACQUER, 0.03)
	_block(0, 0.55, 0.04, 1.9, 0.42, 0.05, WOOD, 0.015)
	_block(0, 0.6, 0.07, 1.7, 0.3, 0.03, LACQUER, 0.02)
	_solid(0, 0.25, 1.9, 0.5, 0.95)
	_block(1.35, 0, 0.25, 0.45, 0.5, 0.45, WOOD, 0.015)
	_block(1.3, 0.5, 0.25, 0.26, 0.012, 0.19, CLOTH, 0.0)
	_block(1.33, 0.512, 0.27, 0.26, 0.012, 0.19, GOLD, 0.0)
	_solid(1.35, 0.25, 0.45, 0.45, 0.5)


## Cabinet with a vase and a tea set, in the corner above the front door.
func _sideboard() -> void:
	_place(-HALL + 0.075, UP, -1.75, 90)
	_block(0, 0, 0.22, 1.5, 0.85, 0.44, WOOD, 0.015)
	for side: float in [-1.0, 1.0]:
		_block(side * 0.37, 0.1, 0.445, 0.66, 0.62, 0.01, LACQUER, 0.0)
		_block(side * 0.08, 0.4, 0.455, 0.025, 0.12, 0.015, GOLD, 0.0)
	_block(0, 0.85, 0.22, 1.56, 0.03, 0.48, GOLD.darkened(0.15), 0.01)
	cylinder(Vector3(-0.45, 0.88, 0.22), 0.07, 0.16, LACQUER, 0.11, 12)
	cylinder(Vector3(-0.45, 1.04, 0.22), 0.11, 0.14, LACQUER, 0.05, 12)
	cylinder(Vector3(-0.45, 1.18, 0.22), 0.05, 0.03, GOLD, 0.06, 12)
	potted_plant(Vector3(0.5, 0.88, 0.22), 0.4, PINK)
	ball(Vector3(0.05, 0.95, 0.22), Vector3(0.085, 0.07, 0.085), CLOTH, 10, 6)
	for i in 3:
		cylinder(Vector3(-0.12 + i * 0.09, 0.88, 0.36), 0.03, 0.04, CLOTH, 0.035, 8)
	_solid(0, 0.22, 1.5, 0.46, 0.9)


# --- Take away --------------------------------------------------------------------------------

## Stands with its back to the kitchen wall, from COUNTER_WEST to the east wall.
func _counter(title: String, takeaway: String) -> void:
	var width := EAST - 0.07 - COUNTER_WEST
	var middle := COUNTER_WEST + width * 0.5
	_place(middle, UP, COUNTER_BACK, 0)
	_block(0, 0, 0.36, width - 0.06, 0.1, 0.6, DARK, 0.0)
	_block(0, 0.1, 0.35, width, 0.8, 0.7, WOOD, 0.0)
	_block(0, 0.2, 0.702, width - 0.3, 0.62, 0.01, LACQUER, 0.0)
	_block(0, 0.2, 0.708, width - 0.3, 0.03, 0.006, GOLD, 0.0)
	_block(0, 0.79, 0.708, width - 0.3, 0.03, 0.006, GOLD, 0.0)
	_block(0, 0.9, 0.37, width, 0.05, 0.8, Color("2e1c16"), 0.015)
	label(title, Vector3(COUNTER_X - middle, 0.51, 0.715), 0.26, GOLD)
	_solid(0, 0.36, width, 0.78, 1.0)
	# Till, with the screen to the staff.
	var till := COUNTER_X - middle + 1.0
	_block(till, 0.95, 0.3, 0.4, 0.12, 0.36, DARK, 0.02)
	var tilt := Basis(Vector3.RIGHT, -0.2)
	box(Vector3(till, 1.27, 0.3), Vector3(0.36, 0.28, 0.04), DARK, 0.015, PLAIN, [], tilt)
	box(Vector3(till, 1.27, 0.273), Vector3(0.31, 0.23, 0.01), Color("a6e0c0"), 0.0, GLOW, [], tilt)
	# Take away bags, a stack of menus and a plant.
	for i in 3:
		var bag := COUNTER_X - middle - 1.25 - i * 0.34
		_block(bag, 0.95, 0.3, 0.26, 0.3, 0.18, CLOTH, 0.01)
		_block(bag, 1.25, 0.3, 0.24, 0.03, 0.02, CLOTH.darkened(0.1), 0.0)
	_block(COUNTER_X - middle + 1.65, 0.95, 0.5, 0.22, 0.04, 0.3, LACQUER, 0.004)
	potted_plant(Vector3(COUNTER_X - middle + 2.25, 0.95, 0.4), 0.45)
	cylinder(Vector3(COUNTER_X - middle - 0.75, 0.95, 0.55), 0.05, 0.035, GOLD, 0.02, 12)
	# The hatch: a golden frame, a steel shelf and the sign above it.
	_place(COUNTER_X, UP, KITCHEN_WALL, 0)
	var half := HATCH_WIDTH * 0.5
	for side: float in [-1.0, 1.0]:
		_block(side * (half + 0.03), HATCH_BOTTOM - 0.06, 0.08, 0.07, HATCH_TOP - HATCH_BOTTOM + 0.12, 0.03, GOLD, 0.0)
	_block(0, HATCH_TOP, 0.08, HATCH_WIDTH + 0.13, 0.07, 0.03, GOLD, 0.0)
	_block(0, HATCH_BOTTOM - 0.04, 0.0, HATCH_WIDTH + 0.13, 0.04, 0.42, STEEL, 0.008)
	_block(-0.5, HATCH_BOTTOM, 0.0, 0.26, 0.3, 0.18, CLOTH, 0.01)
	cylinder(Vector3(0.55, HATCH_BOTTOM, 0.05), 0.045, 0.03, STEEL, 0.02, 10)
	_block(0, 2.2, 0.08, 1.7, 0.38, 0.03, LACQUER, 0.0)
	_block(0, 2.2, 0.075, 1.78, 0.02, 0.03, GOLD, 0.0)
	_block(0, 2.56, 0.075, 1.78, 0.02, 0.03, GOLD, 0.0)
	label(takeaway, Vector3(0, 2.39, 0.105), 0.22, GOLD)
	_place(COUNTER_X, UP + CEILING, -7.6, 0)
	light(Vector3(0, -0.5, 0), WARM, 0.8, 5.5)


## The first group of goods hangs left of the hatch, the others right of it, one above the other.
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
	var bottom := 2.6
	for i in groups.size():
		var group := groups[i]
		var lines := names[group].count("\n")
		var height := 0.36 + lines * 0.115
		if i == 0:
			_board(4.93, 1.35, 2.1, height, group, names[group], prices[group])
		else:
			bottom -= height + 0.05
			_board(9.02, bottom, 1.62, height, group, names[group], prices[group])


func _board(x: float, y: float, width: float, height: float, title: String, names: String, prices: String) -> void:
	_place(x, UP + y, KITCHEN_WALL + 0.075, 0)
	_block(0, 0, 0.012, width, height, 0.024, GOLD, 0.0)
	_block(0, 0.025, 0.02, width - 0.05, height - 0.05, 0.024, BOARD, 0.0)
	label(title, Vector3(0, height - 0.13, 0.05), 0.11, GOLD)
	_block(0, height - 0.22, 0.03, width - 0.3, 0.008, 0.008, LACQUER, 0.0)
	var middle := (height - 0.22) * 0.5
	label(names.strip_edges(), Vector3(-width * 0.17, middle, 0.05), 0.08, CLOTH)
	label(prices.strip_edges(), Vector3(width * 0.34, middle, 0.05), 0.08, CLOTH)


## Only what is seen through the hatch: a steel table with woks, a rice cooker, shelves and a hood.
func _kitchen() -> void:
	_place(COUNTER_X, UP, -DEPTH + 0.07, 0)
	_block(0, 0, 0.36, 3.4, 0.86, 0.7, STEEL, 0.01)
	_block(0, 0.86, 0.36, 3.4, 0.04, 0.72, STEEL.darkened(0.15), 0.01)
	_block(0, 0.9, 0.02, 3.4, 0.5, 0.03, STEEL, 0.0)
	for i in 2:
		var x := -0.55 + i * 0.75
		cylinder(Vector3(x, 0.9, 0.36), 0.2, 0.04, DARK, -1.0, 12)
		cylinder(Vector3(x, 0.94, 0.36), 0.09, 0.13, BOARD, 0.27, 16)
		cylinder(Vector3(x, 1.05, 0.36), 0.22, 0.012, [Color("c98f2a"), Color("7a9a4a")][i], -1.0, 16)
		_rod(Vector3(x + 0.25, 1.06, 0.36), Vector3(x + 0.5, 1.12, 0.45), 0.014, WOOD)
	cylinder(Vector3(1.05, 0.9, 0.34), 0.17, 0.26, CLOTH, -1.0, 14)
	cylinder(Vector3(1.05, 1.16, 0.34), 0.175, 0.04, STEEL, 0.1, 14)
	for i in 4:
		cylinder(Vector3(-1.35 + i * 0.13, 0.9, 0.2), 0.04, 0.2, [BOARD, LACQUER, Color("c98f2a"), LEAF_DARK][i], 0.025, 8)
	_block(0, 1.75, 0.4, 2.6, 0.35, 0.8, STEEL, 0.03)
	_block(0, 1.73, 0.4, 2.4, 0.03, 0.6, DARK, 0.0)
	box(Vector3(0, 1.72, 0.72), Vector3(1.6, 0.02, 0.06), Color("fff1c4"), 0.0, GLOW)
	light(Vector3(0, 1.5, 0.75), Color("fff4e0"), 0.8, 4.0)


# --- Aquarium and host ------------------------------------------------------------------------

## Big tank on a cabinet against the back wall, the first thing seen at the top of the stair.
func _aquarium(x: float, z: float) -> void:
	var width := 2.2
	_place(x, UP, z, 0)
	_block(0, 0, 0.28, width, 0.8, 0.56, WOOD, 0.015)
	for side: float in [-1.0, 1.0]:
		_block(side * 0.54, 0.1, 0.565, 0.96, 0.6, 0.01, LACQUER, 0.0)
		_block(side * 0.1, 0.36, 0.575, 0.025, 0.12, 0.015, GOLD, 0.0)
	_block(0, 0.8, 0.28, width - 0.04, 0.04, 0.52, DARK, 0.0)
	box(Vector3(0, 1.22, 0.05), Vector3(width - 0.1, 0.78, 0.02), WATER, 0.0, GLOW)
	_block(0, 0.84, 0.28, width - 0.1, 0.06, 0.46, Color("e6cf9c"), 0.0)
	# Carp and goldfish.
	var scales: PackedColorArray = [KOI, GOLD, RED, KOI, CLOTH, RED, GOLD, KOI, RED]
	for i in scales.size():
		var at := Vector3(-0.88 + i * 0.22, 1.0 + 0.19 * ((i * 2) % 3), 0.18 + 0.1 * (i % 3))
		var way := 1.0 if i % 2 == 0 else -1.0
		var size := 1.3 + 0.6 * (i % 2)
		ball(at, Vector3(0.085, 0.04, 0.025) * size, scales[i], 10, 6, GLOW)
		ball(at + Vector3(way * 0.1 * size, 0, 0), Vector3(0.035, 0.045, 0.01) * size, scales[i].darkened(0.15), 6, 4, GLOW)
		if i % 3 == 0:
			ball(at + Vector3(-way * 0.02, 0.02, 0.012) * size, Vector3(0.035, 0.022, 0.018) * size, CLOTH, 6, 4, GLOW)
	for i in 7:
		ball(Vector3(-0.95 + i * 0.31, 1.02 + 0.05 * (i % 2), 0.13), Vector3(0.03, 0.16 + 0.05 * (i % 3), 0.03),
				LEAF if i % 2 == 0 else LEAF_DARK, 6, 5)
	ball(Vector3(0.55, 0.92, 0.3), Vector3(0.16, 0.09, 0.12), Color("8b8f94"), 8, 5)
	ball(Vector3(-0.6, 0.91, 0.34), Vector3(0.1, 0.07, 0.09), Color("70757b"), 8, 5)
	for i in 5:
		ball(Vector3(0.82 + 0.02 * (i % 2), 0.95 + i * 0.13, 0.3), Vector3.ONE * (0.012 + 0.003 * i), CLOTH, 6, 4, GLOW)
	var pane := Color(0.7, 0.92, 1.0, 0.05)
	box(Vector3(0, 1.22, 0.535), Vector3(width - 0.06, 0.8, 0.01), pane, 0.0, GLASS)
	for side: float in [-1.0, 1.0]:
		box(Vector3(side * (width * 0.5 - 0.03), 1.22, 0.29), Vector3(0.01, 0.8, 0.5), pane, 0.0, GLASS)
		_block(side * (width * 0.5 - 0.02), 0.82, 0.535, 0.04, 0.8, 0.04, DARK, 0.0)
	_block(0, 1.62, 0.28, width, 0.14, 0.56, WOOD, 0.015)
	_block(0, 1.66, 0.565, width - 0.1, 0.03, 0.01, GOLD, 0.0)
	light(Vector3(0, 1.25, 1.1), Color("8fd6f2"), 0.7, 3.5)
	_solid(0, 0.28, width, 0.56, 1.76)


## Between the aquarium and the kitchen: a lectern with the book of reservations and a plant.
func _corner_of_the_host() -> void:
	_place(2.95, UP, -10.05, -20)
	_block(0, 0, 0, 0.5, 1.02, 0.4, WOOD, 0.015)
	_block(0, 0.3, 0.203, 0.36, 0.5, 0.01, LACQUER, 0.0)
	box(Vector3(0, 1.07, 0.0), Vector3(0.56, 0.03, 0.46), WOOD.lightened(0.08), 0.01, PLAIN, [], Basis(Vector3.RIGHT, 0.25))
	box(Vector3(0, 1.1, 0.01), Vector3(0.4, 0.015, 0.28), CLOTH, 0.0, PLAIN, [], Basis(Vector3.RIGHT, 0.25))
	_solid(0, 0, 0.5, 0.4, 1.1)
	plant(1.55, UP, -10.6, 1.6, GOLD.darkened(0.2))
	picture(2.4, UP + 1.8, -DEPTH + 0.075, 0, 0.6, 0)
