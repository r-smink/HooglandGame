extends "res://homes/shops/bar_parts.gd"
## Cafe de Noot: a brown village cafe with dark wood, a long bar with taps, carpets on the tables,
## a pool table and a dart board. Meters from the entrance door, -Z goes into the cafe.

const HALF: float = 6.0
const DEPTH: float = 10.0
const BACK: float = -DEPTH + 0.07
const SIDE: float = HALF - 0.075
## Middle of the bar and its staff side. The customers stand 0.7 m closer to the door.
const BAR_X: float = -2.0
const BAR_Z: float = -7.6
const BAR_WIDTH: float = 7.8
const BROWN := Color("5a3a24")
const MAHOGANY := Color("6b3423")
const PLASTER := Color("d2ba8a")
const BRICK := Color("a8614a")
const GREEN := Color("2f4a36")
const CARPET := Color("8c2f2a")
const GOLD := Color("d9b76a")


func build(household: StringName) -> void:
	var home: Dictionary = HomeManager.load_homes()[household]
	var texts: Dictionary = home.get("texts", {})
	_room()
	_bar(str(home["sign"]), home.get("goods", []))
	_tables(str(texts.get("regulars", "")))
	_games(str(texts.get("darts", "")))
	_corners(str(texts.get("toilet", "")))
	pen = Transform3D.IDENTITY


func _room() -> void:
	backdrop(Vector3(0, 0, -DEPTH * 0.5), 31)
	slab(-HALF, -DEPTH, HALF, 0, 0, &"planks", Color("8a6444"))
	slab(-HALF, -DEPTH, HALF, 0, STOREY, &"concrete", Color.WHITE, PLASTER)
	wall(Vector2(-HALF, 0), Vector2(HALF, 0), 0, BRICK, PLASTER,
			[window(2.6, 3.0, 0.9, 2.2), closed_door(HALF, GREEN, true), window(9.4, 3.0, 0.9, 2.2)])
	wall(Vector2(-HALF, -DEPTH), Vector2(HALF, -DEPTH), 0, PLASTER, BRICK, [closed_door(10.6, MAHOGANY)])
	wall(Vector2(-HALF, -DEPTH), Vector2(-HALF, 0), 0, BRICK, PLASTER)
	wall(Vector2(HALF, -DEPTH), Vector2(HALF, 0), 0, PLASTER, BRICK)
	wainscot(-SIDE, 0, -DEPTH * 0.5, 90, DEPTH, 1.1, BROWN)
	wainscot(SIDE, 0, -DEPTH * 0.5, -90, DEPTH, 1.1, BROWN)
	wainscot(2.665, 0, BACK + 0.005, 0, 2.73, 1.1, BROWN)
	wainscot(5.585, 0, BACK + 0.005, 0, 0.83, 1.1, BROWN)
	for side: float in [-1.0, 1.0]:
		wainscot(side * 3.285, 0, -0.075, 180, 5.43, 0.8, BROWN)
		curtains(side * 3.4, 0, -0.08, 180, 3.0, CARPET.darkened(0.15))
	pen = Transform3D.IDENTITY
	for z: float in [-2.0, -4.0, -6.0, -8.6]:
		box(Vector3(0, CEILING - 0.07, z), Vector3(HALF * 2.0 - 0.14, 0.14, 0.16), BROWN.darkened(0.25))
	door_mat(0, 0, -0.7, 0, DARK)
	ceiling_light(0.3, CEILING, -3.1, 0.8, 7.0)


## The bar stands along the back wall, with the bottles behind it.
func _bar(title: String, goods: Array) -> void:
	bar_counter(BAR_X, 0, BAR_Z, 0, BAR_WIDTH, MAHOGANY, BROWN.darkened(0.35))
	label(title, Vector3(0, 0.56, 0.72), 0.2, GOLD)
	beer_taps(Vector3(-1.5, BAR_HEIGHT, 0.3), 3)
	bar_till(Vector3(1.5, BAR_HEIGHT, 0.25))
	for at: Vector3 in [Vector3(-3.2, BAR_HEIGHT, 0.5), Vector3(-2.3, BAR_HEIGHT, 0.58), Vector3(2.4, BAR_HEIGHT, 0.5)]:
		_block(at.x, at.y, at.z, 0.1, 0.004, 0.1, CHALK, 0.0)
		beer_glass(at + Vector3.UP * 0.004)
	# A bowl of nuts and a rack with boiled eggs.
	cylinder(Vector3(3.1, BAR_HEIGHT, 0.45), 0.06, 0.05, GOLD, 0.1, 12)
	cylinder(Vector3(3.1, BAR_HEIGHT + 0.045, 0.45), 0.09, 0.01, FRIED, -1.0, 12)
	_block(0.75, BAR_HEIGHT, 0.45, 0.26, 0.03, 0.14, STEEL, 0.008)
	for i in 3:
		ball(Vector3(0.67 + i * 0.08, BAR_HEIGHT + 0.06, 0.45), Vector3(0.03, 0.04, 0.03), WHITE, 8, 6)
	for x: float in [-5.2, -4.3, 0.3, 1.2]:
		bar_stool(x, 0, BAR_Z + BAR_DEPTH + 0.42, GREEN)
	bottle_wall(-2.3, 0, BACK, 0, 7.0, MAHOGANY, 5)
	menu_boards(goods, BAR_X, 1.95, BAR_Z + 0.1, 0, 1.75, MAHOGANY, CEILING)
	# The lamps hang low above the bar, below the menu.
	for x: float in [-4.6, -0.7, 0.7]:
		pendant(x, 0, BAR_Z + 0.35, GREEN, 0.7, 5.5, 0.8)


func _tables(regulars: String) -> void:
	_carpet_table(-4.3, -1.5)
	_carpet_table(-4.3, -4.1)
	_carpet_table(3.9, -1.4)
	snack_plate(Vector3(0.05, 0.775, -0.1))
	door_sign(regulars, -SIDE, 1.35, -4.1, 90, GREEN)


## Table with a carpet on it and a chair on both sides.
func _carpet_table(x: float, z: float) -> void:
	pendant(x, 0, z, GOLD, 0.6, 4.5, 0.6)
	chair(x - 0.86, 0, z, 90, BROWN, CARPET.darkened(0.2))
	chair(x + 0.86, 0, z, -90, BROWN, CARPET.darkened(0.2))
	pub_table(x, 0, z, BROWN)
	table_carpet(0.8, CARPET, GOLD)
	beer_glass(Vector3(-0.22, 0.775, 0.12))
	beer_glass(Vector3(0.2, 0.775, -0.15))


func _games(darts: String) -> void:
	pool_table(3.4, 0, -4.4, 90, MAHOGANY)
	pool_lamp(3.4, 1.85, -4.4, 90, CEILING)
	# The rack with cues hangs on the wall behind it.
	_place(SIDE, 0, -4.4, -90)
	_block(0, 1.0, 0.02, 0.6, 0.08, 0.05, BROWN.darkened(0.2), 0.01)
	_block(0, 1.75, 0.02, 0.6, 0.08, 0.05, BROWN.darkened(0.2), 0.01)
	for i in 3:
		_rod(Vector3((i - 1) * 0.16, 0.55, 0.06), Vector3((i - 1) * 0.16, 1.95, 0.06), 0.011, PINE)
	dart_board(SIDE, 0, -7.7, -90, BROWN)
	label(darts, Vector3(-0.52, 2.1, 0.055), 0.08, CHALK)
	# The mat and the line to throw from.
	pen = Transform3D.IDENTITY
	_block(4.7, 0.003, -7.7, 2.4, 0.01, 0.7, DARK, 0.0)
	_block(3.63, 0.003, -7.7, 0.05, 0.014, 0.7, GOLD, 0.0)
	slot_machine(-SIDE, 0, -2.8, 90)


func _corners(toilet_text: String) -> void:
	door_sign(toilet_text, 4.6, 2.22, BACK + 0.005, 0, GREEN)
	coat_rack(SIDE, 0, -0.5, -90, 0.75)
	wall_clock(2.7, 2.05, BACK + 0.005, 0, BROWN)
	picture(-SIDE, 1.8, -1.5, 90, 0.6, 1)
	picture(-SIDE, 1.85, -4.1, 90, 0.6, 0)
	picture(SIDE, 1.75, -2.3, -90, 0.7, 4)
	picture(SIDE, 1.75, -9.3, -90, 0.5, 2)
	plant(5.5, 0, -9.5, 1.3, GREEN)
