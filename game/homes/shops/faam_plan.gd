extends "res://homes/shops/bar_parts.gd"
## De Faam: a grand cafe and restaurant. The front is a conservatory with dark frames and arches, like the
## terrace outside. Further in are the bar, tables to eat at, a dance floor and a stage.
## Meters from the entrance door, -Z goes into the building.

const HALF: float = 8.0
const DEPTH: float = 13.0
const TOP: float = 3.3
const BACK: float = -DEPTH + 0.07
const SIDE: float = HALF - 0.075
## Lamps hang from TOP instead of from the usual ceiling.
const HANG: float = TOP - CEILING
## Where the conservatory ends.
const SERRE: float = -3.4
## Staff side and middle of the bar, which stands along the left wall.
const BAR_X: float = -6.2
const BAR_Z: float = -7.9
const BAR_WIDTH: float = 5.6
## Middle of the stage and of the dance floor in front of it.
const STAGE_X: float = 4.0
const STAGE_FRONT: float = -10.6
const STAGE_HEIGHT: float = 0.3
const ANTHRACITE := Color("33373b")
const SAND := Color("e3d3b4")
const BRICK := Color("c9a66b")
const WOOD := Color("b98d5e")
const VELVET := Color("a8323a")
const STONE := Color("8e8f8c")


func build(household: StringName) -> void:
	var home: Dictionary = HomeManager.load_homes()[household]
	var texts: Dictionary = home.get("texts", {})
	_room()
	_conservatory()
	_bar(str(home["sign"]), home.get("goods", []))
	_restaurant()
	_dance_floor()
	_stage(str(home["sign"]), str(texts.get("poster", "")))
	_lounge(str(texts.get("toilet", "")))
	pen = Transform3D.IDENTITY


func _room() -> void:
	backdrop(Vector3(0, 0, -DEPTH * 0.5), 47)
	slab(-HALF, SERRE, HALF, 0, 0, &"floor_tiles", Color("a9a59c"))
	slab(-HALF, -DEPTH, HALF, SERRE, 0, &"planks", WOOD)
	slab(-HALF, -DEPTH, HALF, 0, TOP + STOREY - CEILING, &"concrete", Color.WHITE, Color("f1ebde"))
	var front: Array[Vector2] = [Vector2(-HALF, 0), Vector2(HALF, 0)]
	var left: Array[Vector2] = [Vector2(-HALF, -DEPTH), Vector2(-HALF, 0)]
	var right: Array[Vector2] = [Vector2(HALF, -DEPTH), Vector2(HALF, 0)]
	wall(front[0], front[1], 0, BRICK, SAND,
			[window(3.7, 5.6, 0.35, 2.75), closed_door(HALF, ANTHRACITE, true), window(12.3, 5.6, 0.35, 2.75)], TOP)
	wall(Vector2(-HALF, -DEPTH), Vector2(HALF, -DEPTH), 0, SAND, BRICK, [closed_door(6.8, ANTHRACITE)], TOP)
	wall(left[0], left[1], 0, BRICK, SAND, [window(11.3, 2.8, 0.35, 2.75)], TOP)
	wall(right[0], right[1], 0, SAND, BRICK, [window(11.3, 2.8, 0.35, 2.75)], TOP)
	_dark_frame(front[0], front[1], 3.7, 5.6)
	_dark_frame(front[0], front[1], 12.3, 5.6)
	_dark_frame(left[0], left[1], 11.3, 2.8)
	_dark_frame(right[0], right[1], 11.3, 2.8)
	door_mat(0, 0, -0.7, 0, DARK)
	ceiling_light(-1.5, TOP, -5.6, 0.9, 8.0)
	ceiling_light(-2.6, TOP, -11.0, 0.8, 7.0)


## Dark frames over a window that wall() made from `from` to `to`, with the same `at` and `width`.
func _dark_frame(from: Vector2, to: Vector2, at: float, width: float) -> void:
	var along := (to - from).normalized()
	pen = Transform3D(Basis(Vector3(along.x, 0, along.y), Vector3.UP, Vector3(-along.y, 0, along.x)),
			Vector3(from.x, 0, from.y))
	var bottom := 0.35
	var top := 2.75
	var middle := (bottom + top) * 0.5
	for edge: float in [at - width * 0.5, at + width * 0.5]:
		box(Vector3(edge, middle, 0), Vector3(0.1, top - bottom, WALL + 0.09), ANTHRACITE)
	box(Vector3(at, top, 0), Vector3(width + 0.1, 0.1, WALL + 0.1), ANTHRACITE)
	box(Vector3(at, bottom, 0), Vector3(width + 0.18, 0.08, WALL + 0.24), ANTHRACITE)
	box(Vector3(at, top - 0.55, 0), Vector3(width, 0.06, 0.11), ANTHRACITE)
	var parts := maxi(1, roundi(width / 1.1))
	for i in range(1, parts):
		box(Vector3(at - width * 0.5 + width * i / parts, middle, 0), Vector3(0.08, top - bottom, 0.11), ANTHRACITE)
	pen = Transform3D.IDENTITY


## Tables as on the terrace, below dark arches.
func _conservatory() -> void:
	pen = Transform3D.IDENTITY
	var posts: PackedFloat32Array = [-HALF + 0.07, -2.7, 2.7, HALF - 0.07]
	for i in 3:
		for j in 10:
			var a := float(j) / 10.0
			var b := float(j + 1) / 10.0
			_beam(Vector3(lerpf(posts[i], posts[i + 1], a), 2.5 + 0.55 * sin(PI * a), SERRE),
					Vector3(lerpf(posts[i], posts[i + 1], b), 2.5 + 0.55 * sin(PI * b), SERRE), Vector2(0.14, 0.12), ANTHRACITE)
	for x: float in [-2.7, 2.7]:
		_block(x, 0, SERRE, 0.16, TOP, 0.16, ANTHRACITE, 0.0)
		collider(Vector3(x, TOP * 0.5, SERRE), Vector3(0.16, TOP, 0.16), PhysicsLayers.WORLD)
	for x: float in [-5.6, -3.0, 3.0, 5.6]:
		chair(x - 0.86, 0, -1.7, 90, DARK, ANTHRACITE.lightened(0.12))
		chair(x + 0.86, 0, -1.7, -90, DARK, ANTHRACITE.lightened(0.12))
		pub_table(x, 0, -1.7, STONE)
		potted_plant(Vector3(0, 0.75, 0), 0.2, VELVET)
		_block(0.2, 0.75, 0.2, 0.1, 0.14, 0.02, DARK, 0.004)
	plant(-7.35, 0, -0.55, 1.8, ANTHRACITE)
	plant(7.35, 0, -0.55, 1.8, ANTHRACITE)
	plant(7.35, 0, -3.3, 1.5, ANTHRACITE)
	pendant(-4.3, HANG, -1.7, ANTHRACITE, 0.9, 7.0, 0.6)
	pendant(4.3, HANG, -1.7, ANTHRACITE, 0.9, 7.0, 0.6)


## The bar stands along the left wall and looks into the room.
func _bar(title: String, goods: Array) -> void:
	bar_counter(BAR_X, 0, BAR_Z, 90, BAR_WIDTH, ANTHRACITE, WOOD.darkened(0.15))
	label(title, Vector3(0, 0.56, 0.72), 0.22, WHITE)
	beer_taps(Vector3(-1.5, BAR_HEIGHT, 0.3), 4)
	bar_till(Vector3(1.5, BAR_HEIGHT, 0.25))
	beer_glass(Vector3(-2.2, BAR_HEIGHT, 0.55))
	beer_glass(Vector3(2.3, BAR_HEIGHT, 0.5))
	snack_plate(Vector3(2.0, BAR_HEIGHT, 0.5))
	# Coffee machine at the end of the bar.
	_block(-2.3, BAR_HEIGHT, 0.2, 0.5, 0.42, 0.4, STEEL, 0.03)
	_block(-2.3, BAR_HEIGHT + 0.42, 0.2, 0.44, 0.04, 0.34, DARK, 0.01)
	for i in 3:
		mug(Vector3(-2.44 + i * 0.14, BAR_HEIGHT + 0.46, 0.2), WHITE)
	for z: float in [-5.5, -6.2, -9.6, -10.3]:
		bar_stool(BAR_X + BAR_DEPTH + 0.42, 0, z, VELVET)
	bottle_wall(-HALF + 0.07, 0, BAR_Z, 90, 5.2, ANTHRACITE, 9)
	menu_boards(goods, BAR_X + 0.1, 2.1, BAR_Z, 90, 1.3, ANTHRACITE, TOP)
	# The lamps hang low above the bar, below the menu.
	pendant(BAR_X + 0.35, HANG, -6.4, VELVET, 0.8, 5.5, 1.35)
	pendant(BAR_X + 0.35, HANG, -9.4, VELVET, 0.8, 5.5, 1.35)


func _restaurant() -> void:
	for x: float in [3.0, 6.0]:
		dining_table(x, 0, -5.0, 0, 1.6, WOOD.darkened(0.2), VELVET)
		pendant(x, HANG, -5.0, VELVET, 0.8, 5.5, 0.8)
	picture(SIDE, 1.9, -5.0, -90, 0.9, 3)
	wall_clock(SIDE, 2.3, -7.3, -90, ANTHRACITE)


## A checked floor below a mirror ball and coloured lamps.
func _dance_floor() -> void:
	pen = Transform3D.IDENTITY
	for i in 6:
		for j in 4:
			_block(STAGE_X - 2.5 + i, 0.003, -6.9 - j, 0.98, 0.012, 0.98,
					Color("2a2b30") if (i + j) % 2 == 0 else Color("e8e4da"), 0.0)
	var hook := Vector3(STAGE_X, TOP - 0.55, -8.4)
	_rod(hook, Vector3(STAGE_X, TOP, -8.4), 0.008, DARK)
	ball(hook, Vector3(0.2, 0.2, 0.2), STEEL.lightened(0.25), 12, 8)
	for i in 12:
		var turn := TAU * i / 12.0
		var rise := 0.12 * sin(i * 2.4)
		var out := sqrt(0.04 - rise * rise) + 0.002
		box(hook + Vector3(cos(turn) * out, rise, sin(turn) * out), Vector3(0.03, 0.03, 0.03), WHITE, 0.0, GLOW)
	light(Vector3(STAGE_X - 1.8, 2.7, -8.4), Color("ff5fa8"), 0.8, 6.0)
	light(Vector3(STAGE_X + 1.8, 2.7, -8.4), Color("5f9bff"), 0.8, 6.0)


## The stage against the back wall, with a red curtain, the table of the DJ and loudspeakers.
func _stage(title: String, poster: String) -> void:
	var width := 6.8
	var depth := STAGE_FRONT - BACK
	var middle := (STAGE_FRONT + BACK) * 0.5
	pen = Transform3D.IDENTITY
	_block(STAGE_X, 0, middle, width, STAGE_HEIGHT, depth, ANTHRACITE.darkened(0.25), 0.0)
	_block(STAGE_X, STAGE_HEIGHT, middle, width, 0.02, depth, WALNUT, 0.0)
	_block(STAGE_X, STAGE_HEIGHT - 0.04, STAGE_FRONT, width, 0.06, 0.03, BRASS, 0.0)
	collider(Vector3(STAGE_X, STAGE_HEIGHT * 0.5 + 0.01, middle), Vector3(width, STAGE_HEIGHT + 0.02, depth), PhysicsLayers.WORLD)
	box(Vector3(STAGE_X, 1.85, BACK + 0.02), Vector3(width, 2.7, 0.03), VELVET)
	for i in 17:
		box(Vector3(STAGE_X - width * 0.5 + 0.2 + i * 0.4, 1.85, BACK + 0.04), Vector3(0.14, 2.7, 0.03), VELVET.darkened(0.18), 0.012)
	var floor_y := STAGE_HEIGHT + 0.02
	speaker_box(STAGE_X - 2.9, floor_y, -12.2, 20, 1.3)
	speaker_box(STAGE_X + 2.9, floor_y, -12.2, -20, 1.3)
	# The table of the DJ, with two record players and a mixer.
	_place(STAGE_X, floor_y, -12.1, 0)
	_block(0, 0, 0, 1.9, 0.9, 0.6, ANTHRACITE, 0.02)
	label(title, Vector3(0, 0.45, 0.31), 0.24, WHITE)
	for side: float in [-1.0, 1.0]:
		_block(side * 0.55, 0.9, 0, 0.5, 0.05, 0.42, DARK, 0.01)
		cylinder(Vector3(side * 0.55, 0.95, 0), 0.17, 0.012, Color("151515"), -1.0, 18)
		cylinder(Vector3(side * 0.55, 0.962, 0), 0.05, 0.004, VELVET, -1.0, 10)
	_block(0, 0.9, 0, 0.3, 0.06, 0.36, STEEL.darkened(0.3), 0.01)
	for i in 4:
		box(Vector3(-0.09 + i * 0.06, 0.965, 0.08), Vector3(0.02, 0.01, 0.02), BUTTONS[i], 0.0, GLOW)
	collider(Vector3(0, 0.5, 0), Vector3(1.9, 1.0, 0.6), PhysicsLayers.PROPS)
	# Microphone.
	_place(STAGE_X - 1.6, floor_y, -11.0, 0)
	cylinder(Vector3.ZERO, 0.16, 0.02, DARK, -1.0, 12)
	cylinder(Vector3(0, 0.02, 0), 0.012, 1.4, STEEL, -1.0, 6)
	ball(Vector3(0, 1.46, 0.02), Vector3(0.035, 0.045, 0.035), DARK, 8, 6)
	# Lamps on a bar above the front of the stage.
	pen = Transform3D.IDENTITY
	_beam(Vector3(STAGE_X - 3.2, TOP - 0.25, STAGE_FRONT), Vector3(STAGE_X + 3.2, TOP - 0.25, STAGE_FRONT), Vector2(0.08, 0.08),
			STEEL.darkened(0.35))
	var gels: PackedColorArray = [Color("ff5fa8"), Color("ffd45a"), Color("5f9bff"), Color("7be08a"), Color("ff7a4a")]
	for i in 5:
		var at := Vector3(STAGE_X - 2.6 + i * 1.3, TOP - 0.52, STAGE_FRONT)
		cylinder(at, 0.07, 0.22, DARK, 0.09, 10)
		cylinder(at + Vector3.DOWN * 0.012, 0.06, 0.012, gels[i], -1.0, 10, GLOW)
	light(Vector3(STAGE_X, 2.5, -11.2), WARM, 0.8, 6.0)
	# What is on tonight.
	_place(SIDE, 1.25, -8.9, -90)
	_block(0, 0, 0.012, 0.8, 1.1, 0.024, DARK, 0.008)
	_block(0, 0.04, 0.02, 0.72, 1.02, 0.012, Color("f3e3b8"), 0.0)
	label(poster, Vector3(0, 0.72, 0.03), 0.12, VELVET)
	for i in 5:
		_block((i - 2) * 0.1, 0.18 + 0.05 * (i % 2), 0.028, 0.035, 0.16, 0.004, DARK, 0.0)
		ball(Vector3((i - 2) * 0.1 - 0.02, 0.18 + 0.05 * (i % 2), 0.03), Vector3(0.035, 0.028, 0.004), DARK, 8, 4)


## A sofa and high tables between the bar and the stage, and the door to the toilets.
func _lounge(toilet_text: String) -> void:
	sofa(-3.9, 0, BACK, 0, 2.4, ANTHRACITE.lightened(0.18), VELVET)
	coffee_table(-3.9, 0, -11.75, 0, WOOD.darkened(0.2), true)
	picture(-3.9, 2.05, BACK + 0.005, 0, 1.0, 0)
	standing_table(-1.6, 0, -9.9, STONE)
	beer_glass(Vector3(0.1, 1.1, -0.05))
	standing_table(-0.4, 0, -8.0, STONE)
	beer_glass(Vector3(-0.1, 1.1, 0.1))
	door_sign(toilet_text, -1.2, 2.22, BACK + 0.005, 0, ANTHRACITE)
