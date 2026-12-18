extends "res://homes/shops/bar_parts.gd"
## De Kolk: the canteen of a sports club. One big room with long tables, cups in a glass cupboard,
## a match on the TV and a bar with snacks. Meters from the entrance door, -Z goes into the building.

const HALF: float = 7.0
const DEPTH: float = 14.0
const TOP: float = 3.1
const BACK: float = -DEPTH + 0.07
const SIDE: float = HALF - 0.075
## Middle of the bar and its staff side.
const BAR_X: float = -1.0
const BAR_Z: float = -11.9
const BAR_WIDTH: float = 8.0
## The long tables stand in two columns with the walkway to the bar between them.
const TABLE_X: float = 3.3
const TABLE_LENGTH: float = 3.6
const CLUB := Color("2a5ea8")
const GOLD := Color("f2c230")
const PAINT := Color("f1eee4")
const BRICK := Color("b97a5a")
const TABLE := Color("e6e2d8")
const CRATES: PackedColorArray = [Color("d3322a"), Color("f4c51f"), Color("3f7a3d"), Color("3b3a3f")]


func build(household: StringName) -> void:
	var home: Dictionary = HomeManager.load_homes()[household]
	var texts: Dictionary = home.get("texts", {})
	_room(str(home["sign"]))
	_bar(str(home["sign"]), home.get("goods", []))
	_tables()
	_left_wall(str(texts.get("score", "")), str(texts.get("champions", "")))
	_right_wall(str(texts.get("board", "")), str(texts.get("toilet", "")))
	_foosball(5.4, -1.3)
	pen = Transform3D.IDENTITY


func _room(title: String) -> void:
	backdrop(Vector3(0, 0, -DEPTH * 0.5), 58)
	slab(-HALF, -DEPTH, HALF, 0, 0, &"floor_tiles", Color("c4ccd0"))
	slab(-HALF, -DEPTH, HALF, 0, TOP + STOREY - CEILING, &"concrete")
	wall(Vector2(-HALF, 0), Vector2(HALF, 0), 0, BRICK, PAINT,
			[window(3.0, 4.0, 0.9, 2.4), closed_door(HALF, CLUB, true), window(11.0, 4.0, 0.9, 2.4)], TOP)
	wall(Vector2(-HALF, -DEPTH), Vector2(HALF, -DEPTH), 0, PAINT, BRICK, [closed_door(12.2, CLUB)], TOP)
	wall(Vector2(-HALF, -DEPTH), Vector2(-HALF, 0), 0, BRICK, PAINT, [], TOP)
	wall(Vector2(HALF, -DEPTH), Vector2(HALF, 0), 0, PAINT, BRICK, [window(5.0, 3.0, 0.9, 2.4), window(10.0, 3.0, 0.9, 2.4)], TOP)
	# The colours of the club in a band around the room.
	var inside := HALF - 0.085
	for side: float in [-1.0, 1.0]:
		box(Vector3(side * inside, 2.8, -DEPTH * 0.5), Vector3(0.02, 0.3, DEPTH), CLUB)
		box(Vector3(side * inside, 2.58, -DEPTH * 0.5), Vector3(0.02, 0.05, DEPTH), GOLD)
	for z: float in [-0.085, -DEPTH + 0.085]:
		box(Vector3(0, 2.8, z), Vector3(HALF * 2.0, 0.3, 0.02), CLUB)
		box(Vector3(0, 2.58, z), Vector3(HALF * 2.0, 0.05, 0.02), GOLD)
	label(title, Vector3(4.6, 2.8, -DEPTH + 0.1), 0.24, WHITE)
	door_mat(0, 0, -0.7, 0, DARK)
	for z: float in [-2.5, -6.5, -10.3]:
		tube_light(-TABLE_X, TOP, z, 90, 0.9, 8.0)
		tube_light(0, TOP, z, 90)
		tube_light(TABLE_X, TOP, z, 90, 0.9, 8.0)
	_bunting(-4.5)
	_bunting(-8.4)


## A line of small flags from wall to wall.
func _bunting(z: float) -> void:
	pen = Transform3D.IDENTITY
	var count := 26
	var tints: PackedColorArray = [CLUB, GOLD, WHITE]
	for i in count:
		var a := float(i) / count
		var b := float(i + 1) / count
		var from := Vector3(lerpf(-SIDE, SIDE, a), 2.95 - 0.3 * sin(PI * a), z)
		var to := Vector3(lerpf(-SIDE, SIDE, b), 2.95 - 0.3 * sin(PI * b), z)
		_cloth(from.lerp(to, 0.1), from.lerp(to, 0.9), (from + to) * 0.5 + Vector3.DOWN * 0.32, tints[i % 3])
		_rod(from, to, 0.004, DARK)


## The bar with the snacks stands along the back wall, with the fridge and the bottles behind it.
func _bar(title: String, goods: Array) -> void:
	bar_counter(BAR_X, 0, BAR_Z, 0, BAR_WIDTH, CLUB, Color("d9d9d6"))
	_block(0, 0.22, 0.706, BAR_WIDTH, 0.06, 0.006, GOLD, 0.0)
	label(title, Vector3(0, 0.58, 0.72), 0.22, WHITE)
	beer_taps(Vector3(-1.5, BAR_HEIGHT, 0.3), 2)
	bar_till(Vector3(1.5, BAR_HEIGHT, 0.25))
	snack_case(Vector3(-3.0, BAR_HEIGHT, 0.36), 1.2)
	beer_glass(Vector3(2.6, BAR_HEIGHT, 0.55))
	# Jars with sweets and a pile of cups.
	var sweets: PackedColorArray = [PINK, YELLOW, RED]
	for i in 3:
		cylinder(Vector3(3.2 + i * 0.2, BAR_HEIGHT, 0.3), 0.075, 0.18, sweets[i], -1.0, 10)
		cylinder(Vector3(3.2 + i * 0.2, BAR_HEIGHT + 0.18, 0.3), 0.08, 0.03, STEEL, -1.0, 10)
	for i in 4:
		mug(Vector3(0.75, BAR_HEIGHT + i * 0.03, 0.2), WHITE)
	fridge_wall(-4.0, 0, BACK, 0, 2.4)
	bottle_wall(0.4, 0, BACK, 0, 4.4, PAINT.darkened(0.25), 3)
	menu_boards(goods, BAR_X, 2.0, BAR_Z + 0.1, 0, 1.75, CLUB, TOP)
	# Crates with empties between the bar and the wall.
	_place(-6.1, 0, -11.55, 0)
	for i in 7:
		@warning_ignore("integer_division")
		var at := Vector3((i % 2) * 0.62 - 0.31, (i / 2) * 0.29, 0)
		_block(at.x, at.y, at.z, 0.58, 0.28, 0.4, CRATES[(i * 3) % 4], 0.02)
		_block(at.x, at.y + 0.28, at.z, 0.5, 0.012, 0.32, DARK, 0.0)
	_solid(0, 0, 1.24, 0.44, 1.2)


func _tables() -> void:
	for side: float in [-1.0, 1.0]:
		for z: float in [-4.0, -8.2]:
			canteen_table(side * TABLE_X, 0, z, 90, TABLE_LENGTH, TABLE, CLUB)
			beer_glass(Vector3(-0.9, 0.75, 0.15))
			beer_glass(Vector3(0.5, 0.75, -0.2))
			# A tray with empty glasses.
			_block(1.1, 0.75, 0.05, 0.4, 0.015, 0.28, Color("7a4a2a"), 0.006)
			for i in 3:
				cylinder(Vector3(1.0 + i * 0.1, 0.765, 0.05), 0.03, 0.1, Color("dfeaf0"), 0.035, 8)
	pen = Transform3D.IDENTITY


## The cups, the match on the TV and a photo of the first team.
func _left_wall(score: String, champions: String) -> void:
	trophy_case(-SIDE, 0, -2.0, 90, 2.4, CLUB.darkened(0.2))
	_block(0, 2.1, 0.21, 1.3, 0.24, 0.03, CLUB, 0.008)
	label(champions, Vector3(0, 2.22, 0.23), 0.15, GOLD)
	match_tv(-SIDE, 1.28, -6.1, 90, 2.2, score)
	# The first team, in two rows on the grass.
	_place(-SIDE, 1.45, -9.5, 90)
	_block(0, 0, 0.015, 1.5, 0.95, 0.03, CLUB.darkened(0.3), 0.008)
	_block(0, 0.05, 0.022, 1.4, 0.85, 0.02, Color("bfe0ee"), 0.0)
	_block(0, 0.05, 0.024, 1.4, 0.4, 0.02, Color("5d9a4a"), 0.0)
	for row in 2:
		for i in 6 - row:
			var at := Vector3((i - (5 - row) * 0.5) * 0.2, 0.2 + row * 0.2, 0.036 - row * 0.001)
			_block(at.x, at.y, at.z, 0.14, 0.2, 0.004, CLUB if i > 0 or row > 0 else GOLD, 0.0)
			ball(at + Vector3(0, 0.25, 0), Vector3(0.05, 0.055, 0.004), Color("e8b89a"), 8, 5)


## Windows to the field, the board with notes and the door to the toilets.
func _right_wall(board: String, toilet_text: String) -> void:
	_place(SIDE, 1.1, -6.5, -90)
	_block(0, 0, 0.015, 1.5, 1.1, 0.03, PINE, 0.008)
	_block(0, 0.05, 0.022, 1.4, 0.86, 0.02, Color("b98a5a"), 0.0)
	label(board, Vector3(0, 1.0, 0.035), 0.09, DARK)
	var notes: PackedColorArray = [WHITE, YELLOW, PINK, WHITE, Color("bfe0ee"), WHITE]
	for i in 6:
		@warning_ignore("integer_division")
		var at := Vector3((i % 3 - 1) * 0.42, 0.15 + (i / 3) * 0.4, 0.034)
		_block(at.x, at.y, at.z, 0.3, 0.32 - 0.06 * (i % 2), 0.004, notes[i], 0.0)
		ball(at + Vector3(0, 0.3 - 0.06 * (i % 2), 0.006), Vector3(0.015, 0.015, 0.008), RED, 6, 4)
	door_sign(toilet_text, 5.2, 2.22, BACK + 0.005, 0, CLUB)
	plant(6.4, 0, -13.3, 1.4, CLUB)
	wall_clock(0, 2.35, -0.09, 180, CLUB)
	coat_rack(-SIDE, 0, -12.4, 90, 1.2)


## Table football, centered at the point, with the rods along Z.
func _foosball(x: float, z: float) -> void:
	_place(x, 0, z, 0)
	for side in CORNERS:
		_block(side.x * 0.6, 0, side.y * 0.3, 0.08, 0.75, 0.08, DARK, 0.01)
	_block(0, 0.7, 0, 1.4, 0.22, 0.76, CLUB.darkened(0.15), 0.02)
	_block(0, 0.9, 0, 1.3, 0.025, 0.66, Color("3f9a4a"), 0.0)
	for i in 6:
		var rod := -0.52 + i * 0.208
		var team: Color = GOLD if i in [0, 1, 3] else RED
		_rod(Vector3(rod, 0.98, -0.56), Vector3(rod, 0.98, 0.56), 0.008, STEEL)
		_block(rod, 0.965, -0.6, 0.04, 0.03, 0.1, DARK, 0.01)
		for j in 3:
			_block(rod, 0.93, (j - 1) * 0.2, 0.03, 0.1, 0.045, team, 0.008)
	_solid(0, 0, 1.4, 1.1, 0.98)
