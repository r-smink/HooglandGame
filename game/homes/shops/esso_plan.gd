extends "res://homes/shops/bar_parts.gd"
## The shop of the fuel station at the Bunschoterstraat: the counter with the till on the right, the closed cabinet
## with tobacco behind the cashier, fridges with drinks on the left, shelves with snacks and car things, a coffee
## corner at the back. Meters from the entrance door, -Z goes into the shop.

const LEFT: float = -4.0
const RIGHT: float = 5.0
const DEPTH: float = 9.0
## The counter: customers stand west of it, the staff east.
const COUNTER_X: float = 2.55
const COUNTER_DEPTH: float = 0.7
const COUNTER_START: float = -2.4
const COUNTER_END: float = -6.0
const TILL_Z: float = -4.2
const OUT := Color("8f8a82")
const PLASTER := Color("f1f2f0")
const FLOOR := Color("d6d9dc")
const CABINET := Color("7d8288")
const TOP := Color("3f4349")
const CARTON := Color("c9a06b")
const CAN_RED := Color("c23b2e")
const JUG := Color("3d7fc2")
const PAPER := Color("ece8dc")


func build(household: StringName) -> void:
	var home: Dictionary = HomeManager.load_homes()[household]
	var texts: Dictionary = home.get("texts", {})
	var color := Color(str(home["color"]))
	_room(color)
	_counter(str(texts.get("counter", "")), color)
	_tobacco(str(texts.get("tobacco", "")), str(texts.get("age", "")))
	_drinks_and_snacks(str(texts.get("cold", "")))
	_coffee(str(texts.get("coffee", "")), color)
	_car_things(str(texts.get("car", "")), str(texts.get("can", "")), color)
	_news(str(texts.get("news", "")))
	_loose_things()
	pen = Transform3D.IDENTITY


func _room(color: Color) -> void:
	var middle := (LEFT + RIGHT) * 0.5
	backdrop(Vector3(middle, 0, -DEPTH * 0.5), 47)
	slab(LEFT, -DEPTH, RIGHT, 0, 0, &"floor_tiles", FLOOR)
	slab(LEFT, -DEPTH, RIGHT, 0, STOREY, &"concrete")
	wall(Vector2(LEFT, 0), Vector2(RIGHT, 0), 0, OUT, PLASTER,
			[window(1.7, 2.6, 0.6, 2.4), closed_door(-LEFT, color, true), window(6.9, 2.4, 0.6, 2.4)])
	wall(Vector2(LEFT, -DEPTH), Vector2(RIGHT, -DEPTH), 0, PLASTER, OUT, [closed_door(8.3, CABINET)])
	wall(Vector2(LEFT, -DEPTH), Vector2(LEFT, 0), 0, OUT, PLASTER)
	wall(Vector2(RIGHT, -DEPTH), Vector2(RIGHT, 0), 0, PLASTER, OUT)
	# A dark band along the top of the walls.
	for side: float in [-1.0, 1.0]:
		_place(LEFT + 0.075 if side < 0.0 else RIGHT - 0.075, 0, -DEPTH * 0.5, 90.0 * -side)
		_block(0, 2.4, 0.01, DEPTH, 0.2, 0.02, color, 0.0)
	_place(middle, 0, -DEPTH + 0.075, 0)
	_block(0, 2.4, 0.01, RIGHT - LEFT, 0.2, 0.02, color, 0.0)
	door_mat(0, 0, -0.7, 0, TOP)
	tube_light(-2.2, CEILING, -4.6, 90, 0.8, 7.0)
	tube_light(0.9, CEILING, -2.6, 90, 0.8, 7.0)
	tube_light(0.9, CEILING, -6.6, 90, 0.8, 7.0)
	tube_light(3.9, CEILING, -4.2, 90, 0.6, 5.0)


# --- Counter ------------------------------------------------------------------------------------

## The counter, seen from the customers. Leaves the pen on it: X runs to the door.
func _counter(title: String, color: Color) -> void:
	var length := COUNTER_START - COUNTER_END
	_place(COUNTER_X + COUNTER_DEPTH, 0, (COUNTER_START + COUNTER_END) * 0.5, -90)
	_block(0, 0, 0.36, length - 0.06, 0.1, 0.6, DARK, 0.0)
	_block(0, 0.1, 0.35, length, 0.8, COUNTER_DEPTH, PLASTER, 0.0)
	_block(0, 0.34, 0.702, length, 0.3, 0.01, color, 0.0)
	_block(0, 0.9, 0.37, length + 0.04, 0.05, 0.8, TOP, 0.015)
	_solid(0, 0.36, length, 0.78, 1.0)
	label(title, Vector3(0, 0.49, 0.71), 0.2, WHITE)
	var till := TILL_Z - (COUNTER_START + COUNTER_END) * 0.5
	bar_till(Vector3(till, 0.95, 0.3))
	# Card reader, a rack with sweets and one with scratch cards.
	_block(till - 0.45, 0.95, 0.6, 0.1, 0.04, 0.16, DARK, 0.01)
	_block(till + 1.05, 0.95, 0.5, 0.6, 0.04, 0.3, STEEL, 0.008)
	for i in 8:
		@warning_ignore("integer_division")
		var at := Vector3(till + 0.82 + (i % 4) * 0.15, 0.99 + (i / 4) * 0.13, 0.56 - (i / 4) * 0.14)
		box(at + Vector3.UP * 0.05, Vector3(0.12, 0.1, 0.1), BUTTONS[(i * 3) % 4], 0.01)
	_block(till - 1.2, 0.95, 0.45, 0.34, 0.3, 0.12, STEEL, 0.008)
	for i in 3:
		_block(till - 1.3 + i * 0.1, 0.98, 0.515, 0.08, 0.22, 0.006, BUTTONS[i], 0.0)


## Tobacco is not on show: a closed grey cabinet on the wall behind the cashier.
func _tobacco(title: String, age: String) -> void:
	var width := 2.4
	_place(RIGHT - 0.075, 0, TILL_Z, -90)
	_block(0, 0, 0.2, width, 0.9, 0.4, CABINET.darkened(0.15), 0.01)
	_block(0, 0.9, 0.21, width + 0.02, 0.04, 0.44, TOP, 0.01)
	_block(0, 1.2, 0.15, width, 1.05, 0.3, CABINET, 0.01)
	for i in 4:
		var at := (i - 1.5) * width / 4.0
		_block(at, 1.24, 0.3, width / 4.0 - 0.04, 0.97, 0.012, CABINET.lightened(0.12), 0.004)
		_block(at + 0.2, 1.65, 0.312, 0.02, 0.14, 0.02, DARK, 0.004)
	_block(0, 2.27, 0.15, width, 0.2, 0.3, TOP, 0.01)
	label(title, Vector3(0, 2.37, 0.31), 0.13, WHITE)
	_block(0, 1.02, 0.3, 1.1, 0.14, 0.012, WHITE, 0.0)
	label(age, Vector3(0, 1.09, 0.315), 0.07, DARK)
	_solid(0, 0.2, width, 0.42, 2.45)


# --- Shelves ------------------------------------------------------------------------------------

func _drinks_and_snacks(cold: String) -> void:
	fridge_wall(LEFT + 0.075, 0, -5.6, 90, 4.0)
	label(cold, Vector3(0, 2.09, 0.77), 0.16, WHITE)
	# Two shelves back to back in the middle, and one against the back wall.
	shop_shelf(-0.9, 0, -4.6, 90, 3.2, 1, 1.4)
	shop_shelf(-0.9, 0, -4.6, -90, 3.2, 2, 1.4)
	shop_shelf(-0.6, 0, -DEPTH + 0.075, 0, 2.6, 2, 1.9)


## A machine with two spouts on a cabinet, cups, lids and a bin.
func _coffee(title: String, color: Color) -> void:
	var width := 1.8
	_place(2.6, 0, -DEPTH + 0.075, 0)
	_block(0, 0, 0.3, width, 0.88, 0.6, PLASTER, 0.01)
	_block(0, 0.88, 0.31, width + 0.04, 0.04, 0.66, TOP, 0.012)
	_block(-0.3, 0.92, 0.26, 0.56, 0.72, 0.46, DARK, 0.02)
	box(Vector3(-0.3, 1.46, 0.495), Vector3(0.4, 0.12, 0.01), Color("a6d4f0"), 0.0, GLOW)
	for side: float in [-1.0, 1.0]:
		cylinder(Vector3(-0.3 + side * 0.1, 1.18, 0.44), 0.02, 0.1, STEEL, -1.0, 8)
	_block(-0.3, 0.92, 0.47, 0.4, 0.02, 0.16, STEEL, 0.004)
	cylinder(Vector3(-0.38, 0.94, 0.46), 0.04, 0.1, PAPER, 0.045, 10)
	for i in 3:
		cylinder(Vector3(0.3 + i * 0.13, 0.92, 0.3), 0.045, 0.26 - i * 0.05, PAPER, -1.0, 10)
	_block(0.68, 0.92, 0.3, 0.2, 0.1, 0.26, CARTON, 0.01)
	_block(0, 1.95, 0.03, width, 0.34, 0.04, color, 0.01)
	label(title, Vector3(0, 2.12, 0.06), 0.15, WHITE)
	cylinder(Vector3(1.15, 0, 0.3), 0.2, 0.7, STEEL, -1.0, 12)
	_solid(0, 0.3, width, 0.62, 1.0)
	collider(Vector3(1.15, 0.35, 0.3), Vector3(0.4, 0.7, 0.4), PhysicsLayers.PROPS)


## Oil, washer fluid and jerrycans.
func _car_things(title: String, can: String, color: Color) -> void:
	shop_shelf(LEFT + 0.075, 0, -1.9, 90, 2.2, 0, 1.9)
	_block(0, 1.92, 0.22, 2.2, 0.22, 0.04, color, 0.008)
	label(title, Vector3(0, 2.03, 0.25), 0.12, WHITE)
	# Blue jugs of washer fluid on a pallet below the left window.
	_place(-2.3, 0, -0.08, 180)
	_block(0, 0, 0.4, 0.9, 0.1, 0.6, CARTON.darkened(0.2), 0.0)
	for i in 6:
		@warning_ignore("integer_division")
		var at := Vector3((i % 3 - 1) * 0.28, 0.1, 0.25 + (i / 3) * 0.3)
		_block(at.x, at.y, at.z, 0.22, 0.3, 0.16, JUG, 0.03)
		cylinder(at + Vector3(0.05, 0.3, 0), 0.03, 0.04, WHITE, -1.0, 8)
	_solid(0, 0.4, 0.9, 0.6, 0.45)
	# Red jerrycans in a rack beside the counter.
	_place(RIGHT - 0.075, 0, -1.2, -90)
	_block(0, 0, 0.22, 1.5, 0.08, 0.44, TOP, 0.0)
	for i in 4:
		var x := (i - 1.5) * 0.36
		_block(x, 0.08, 0.22, 0.3, 0.4, 0.16, CAN_RED, 0.03)
		_block(x - 0.07, 0.48, 0.22, 0.12, 0.05, 0.05, CAN_RED.darkened(0.2), 0.01)
		cylinder(Vector3(x + 0.09, 0.48, 0.22), 0.025, 0.05, DARK, -1.0, 8)
	label(can, Vector3(0, 0.75, 0.03), 0.09, DARK)
	_solid(0, 0.22, 1.5, 0.44, 0.55)


## A low rack with newspapers below the right window.
func _news(title: String) -> void:
	_place(2.5, 0, -0.08, 180)
	_block(0, 0, 0.2, 1.4, 0.12, 0.36, TOP, 0.0)
	for row in 2:
		_block(0, 0.12 + row * 0.2, 0.2 + row * 0.05, 1.36, 0.02, 0.3 - row * 0.1, STEEL, 0.0)
		for i in 4:
			_block((i - 1.5) * 0.33, 0.14 + row * 0.2, 0.2 + row * 0.05, 0.28, 0.035, 0.24 - row * 0.06,
					PAPER.darkened(0.06 * ((i + row) % 3)), 0.004)
	label(title, Vector3(0, 0.06, 0.385), 0.07, WHITE)
	_solid(0, 0.2, 1.4, 0.36, 0.4)


## An ice cream chest in the back corner, buckets of flowers and a bin beside the door.
func _loose_things() -> void:
	_place(-3.0, 0, -DEPTH + 0.075, 0)
	_block(0, 0, 0.36, 1.4, 0.8, 0.7, PLASTER, 0.03)
	_block(0, 0.8, 0.36, 1.36, 0.03, 0.66, Color("a6d4f0"), 0.004)
	_block(0, 0.8, 0.36, 0.03, 0.04, 0.66, STEEL, 0.0)
	_solid(0, 0.36, 1.4, 0.7, 0.84)
	_place(1.1, 0, -0.08, 180)
	_block(0, 0, 0.2, 0.5, 0.3, 0.34, TOP, 0.01)
	for i in 2:
		var x := (i - 0.5) * 0.24
		cylinder(Vector3(x, 0.3, 0.2), 0.09, 0.22, DARK, -1.0, 10)
		for stem in 3:
			var at := Vector3(x + (stem - 1) * 0.045, 0.52, 0.2 + (stem % 2) * 0.04)
			cylinder(at, 0.008, 0.26, Color("4f8a3c"), -1.0, 5)
			box(at + Vector3.UP * 0.3, Vector3(0.07, 0.07, 0.07), BUTTONS[(i + stem) % 4], 0.03)
	_solid(0, 0.2, 0.5, 0.34, 0.9)
	_place(-1.0, 0, -0.08, 180)
	cylinder(Vector3(0, 0, 0.22), 0.18, 0.75, STEEL, -1.0, 12)
	cylinder(Vector3(0, 0.75, 0.22), 0.19, 0.04, DARK, -1.0, 12)
	_solid(0, 0.22, 0.36, 0.36, 0.8)
