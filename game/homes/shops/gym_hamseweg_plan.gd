extends GymKit
## The gym above the building market at the Hamseweg: a hall with a stair up, and a compact, rough gym
## on the floor above. Big windows look down into the market, which cannot be entered.
## Meters from the entrance door, -Z goes into the building. The machines come from gym_hamseweg.json.

const FLOOR: float = STOREY
const HALL: float = 1.3
const STAIR_Z: float = -1.9
const TOP_Z: float = -6.4
const WEST: float = -6.0
const EAST: float = 5.0
const BACK: float = -18.0
const MARKET_EAST: float = 12.0
const INSIDE: float = 0.075
const OUT := Color("8d8a84")
const COAL := Color("3a3d42")
const PLASTER := Color("d8d4ca")
const BRICK := Color("a8583f")
const RUST := Color("7a3b2c")
const CARTON := Color("c9a06b")
const RACK := Color("2f5f9e")


func build(household: StringName) -> void:
	var home: Dictionary = HomeManager.load_homes()[household]
	var texts: Dictionary = home.get("texts", {})
	var accent := Color(str(home["accent"]))
	_hall(texts, accent)
	_shell()
	_market(str(texts.get("view", "")), accent)
	_floor(texts, accent)
	machines(home["machines"], accent)
	_lamps()
	pen = Transform3D.IDENTITY


## The door on the street, the closed door of the market and the stair up.
func _hall(texts: Dictionary, accent: Color) -> void:
	var tall := STOREY * 2.0
	slab(-HALL, TOP_Z, HALL, 0, 0, &"concrete", Color("b9b6ae"))
	slab(-HALL, TOP_Z, HALL, 0, tall, &"concrete")
	wall(Vector2(-HALL, 0), Vector2(HALL, 0), 0, OUT, PLASTER, [closed_door(HALL, COAL, true)], tall)
	wall(Vector2(-HALL, TOP_Z), Vector2(-HALL, 0), 0, OUT, PLASTER, [closed_door(5.5, RACK, true)], tall)
	wall(Vector2(HALL, TOP_Z), Vector2(HALL, 0), 0, PLASTER, OUT, [], tall)
	stairs(0, 0, STAIR_Z, 0, HALL * 2.0 - 0.2, FLOOR, STAIR_Z - TOP_Z, COAL, true)
	for side: float in [-1.0, 1.0]:
		_rod(Vector3(side * (HALL - 0.13), 0.95, STAIR_Z), Vector3(side * (HALL - 0.13), FLOOR + 0.95, TOP_Z), 0.022, accent)
	door_mat(0, 0, -0.6, 0, COAL)
	# Above the door of the market, and a note on it.
	_place(-HALL + INSIDE, 0, -0.9, 90)
	_block(0, 2.3, 0.01, 1.5, 0.36, 0.03, RACK, 0.01)
	label(str(texts.get("market", "")), Vector3(0, 2.48, 0.03), 0.22, WHITE)
	_block(0, 1.3, 0.045, 0.62, 0.2, 0.004, WHITE, 0.0)
	label(str(texts.get("market_door", "")), Vector3(0, 1.4, 0.05), 0.075, COAL)
	# The way to the gym.
	_place(HALL - INSIDE, 0, -1.3, -90)
	_block(0, 1.55, 0.01, 1.3, 0.42, 0.03, COAL, 0.01)
	_block(0, 1.55, 0.012, 1.3, 0.04, 0.03, accent, 0.0)
	label(str(texts.get("up", "")), Vector3(0, 1.78, 0.03), 0.22, accent)
	pen = Transform3D.IDENTITY
	light(Vector3(0, 2.5, -1.2), WARM, 0.8, 5.0)
	light(Vector3(0, FLOOR + 2.3, -5.2), WARM, 0.8, 6.0)


func _shell() -> void:
	slab(WEST, BACK, EAST, TOP_Z, FLOOR, &"concrete", Color("86868b"))
	slab(WEST, BACK, EAST, TOP_Z, FLOOR + STOREY, &"concrete", Color.WHITE, COAL)
	wall(Vector2(WEST, TOP_Z), Vector2(EAST, TOP_Z), FLOOR, OUT, COAL, [gap(-WEST, HALL * 2.0 - 0.14, 2.5)])
	wall(Vector2(WEST, BACK), Vector2(EAST, BACK), FLOOR, BRICK, OUT)
	wall(Vector2(WEST, BACK), Vector2(WEST, TOP_Z), FLOOR, OUT, BRICK)
	wall(Vector2(EAST, BACK), Vector2(EAST, TOP_Z), FLOOR, COAL, PLASTER,
			[window(2.0, 3.0, 0.85, 2.45), window(5.8, 3.0, 0.85, 2.45), window(9.6, 3.0, 0.85, 2.45)])
	var depth := TOP_Z - BACK
	panel(WEST + INSIDE, FLOOR, (TOP_Z + BACK) * 0.5, 90, depth, CEILING, &"brick", Color("c98f78"))
	panel((WEST + EAST) * 0.5, FLOOR, BACK + INSIDE, 0, EAST - WEST, CEILING, &"brick", Color("c98f78"))
	# Steel beams and an air duct below the ceiling.
	pen = Transform3D.IDENTITY
	for z: float in [-8.4, -11.3, -14.2, -17.1]:
		_block((WEST + EAST) * 0.5, FLOOR + CEILING - 0.22, z, EAST - WEST - 0.2, 0.22, 0.14, RUST, 0.0)
	cylinder(Vector3(-5.4, FLOOR + CEILING - 0.42, BACK + 0.3), 0.17, TOP_Z - BACK - 0.6, STEEL, -1.0, 12, PLAIN,
			Basis(Vector3.RIGHT, PI * 0.5))
	for z: float in [-9.0, -12.5, -16.0]:
		_block(-5.4, FLOOR + CEILING - 0.64, z, 0.3, 0.04, 0.3, STEEL.darkened(0.2), 0.0)


## The market below, behind the glass: high racks with wood, boxes and paint.
func _market(title: String, accent: Color) -> void:
	pen = Transform3D.IDENTITY
	var middle := (EAST + MARKET_EAST) * 0.5
	var width := MARKET_EAST - EAST
	var depth := TOP_Z - BACK
	var z := (TOP_Z + BACK) * 0.5
	var tall := STOREY * 2.0
	box(Vector3(middle, -0.05, z), Vector3(width, 0.1, depth), Color("a9a7a0"))
	box(Vector3(middle, tall + 0.05, z), Vector3(width, 0.1, depth), COAL)
	box(Vector3(MARKET_EAST + 0.05, tall * 0.5, z), Vector3(0.1, tall, depth), PLASTER)
	box(Vector3(EAST + 0.12, FLOOR * 0.5, z), Vector3(0.1, FLOOR, depth), PLASTER)
	for end: float in [BACK - 0.05, TOP_Z + 0.05]:
		box(Vector3(middle, tall * 0.5, end), Vector3(width, tall, 0.1), PLASTER)
	for x: float in [6.6, 9.9]:
		box(Vector3(x, 0.005, z), Vector3(0.08, 0.01, depth - 1.0), YELLOW)
	_rack(7.9, 1)
	_rack(11.2, 2)
	_place(6.3, 0, z, -90)
	_block(0, 4.4, 0, 4.6, 0.72, 0.05, accent, 0.01)
	label(title, Vector3(0, 4.76, 0.035), 0.46, COAL)
	for side: float in [-1.0, 1.0]:
		_rod(Vector3(side * 2.0, 5.12, 0), Vector3(side * 2.0, tall, 0), 0.012, COAL)
	pen = Transform3D.IDENTITY
	light(Vector3(9.3, 5.1, -9.4), Color("fff6e0"), 1.0, 9.0)
	light(Vector3(9.3, 5.1, -15.0), Color("fff6e0"), 1.0, 9.0)


## Pallet rack along the market, 1 m deep. `seed_value` varies what lies on it.
func _rack(x: float, seed_value: int) -> void:
	pen = Transform3D.IDENTITY
	var random := RandomNumberGenerator.new()
	random.seed = seed_value
	var bays := 4
	var bay := 2.6
	var from := BACK + 0.6
	for i in bays + 1:
		for side: float in [-0.5, 0.5]:
			_block(x + side, 0, from + i * bay, 0.09, 4.6, 0.09, RACK, 0.0)
	for level: float in [0.12, 1.55, 2.95, 4.25]:
		for side: float in [-0.5, 0.5]:
			_block(x + side, level - 0.12, from + bays * bay * 0.5, 0.06, 0.12, bays * bay, Color("e08a35"), 0.0)
		for i in bays:
			var at := Vector3(x, level, from + (i + 0.5) * bay)
			match random.randi() % 4:
				0:
					for plank in 5:
						box(at + Vector3(-0.3 + plank * 0.15, 0.09 + (plank % 2) * 0.06, 0), Vector3(0.14, 0.18 + (plank % 2) * 0.12, 2.3),
								PINE.darkened(0.06 * (plank % 3)), 0.01)
				1:
					for stack in 2:
						box(at + Vector3(0, 0.07, -0.6 + stack * 1.2), Vector3(0.95, 0.14, 1.1), PINE.darkened(0.2))
						box(at + Vector3(0, 0.55, -0.6 + stack * 1.2), Vector3(0.85, 0.8, 1.0), CARTON.darkened(0.1 * stack), 0.02)
				2:
					for bucket in 8:
						var spot := at + Vector3(-0.22 + (bucket % 2) * 0.44, 0, -0.9 + (bucket >> 1) * 0.6)
						cylinder(spot, 0.17, 0.36, WHITE, 0.19, 10)
						cylinder(spot + Vector3(0, 0.36, 0), 0.19, 0.03, FRUIT[(bucket + i) % 5], -1.0, 10)
				3:
					for bag in 6:
						box(at + Vector3(0, 0.08 + (bag >> 1) * 0.15, -0.5 + (bag % 2) * 1.0), Vector3(0.8, 0.14, 0.9),
								Color("b8b4aa") if (bag >> 1) % 2 == 0 else Color("9aa0a8"), 0.05)


## Everything on the gym floor that is not a machine.
func _floor(texts: Dictionary, accent: Color) -> void:
	rubber_mat(-3.9, FLOOR, -11.4, 3.8, 5.4)
	rubber_mat(-0.7, FLOOR, -15.9, 7.6, 3.6)
	rubber_mat(3.3, FLOOR, -10.5, 2.6, 4.2)
	wall_mirror(WEST + INSIDE, FLOOR + 0.2, -10.9, 90, 4.2, 2.1)
	dumbbell_rack(WEST + INSIDE + 0.03, FLOOR, -14.4, 90, 2.1, accent)
	plate_tree(-5.3, FLOOR, -17.0, accent)
	kettlebells(3.3, FLOOR, -14.8, 3, accent)
	lockers(3.3, FLOOR, TOP_Z - INSIDE, 180, 5, COAL.lightened(0.12))
	wall_clock(EAST - INSIDE, FLOOR + 2.55, -7.2, -90, accent)
	# A tractor tyre to flip, in the corner.
	_place(3.9, FLOOR, -16.7, 0)
	cylinder(Vector3.ZERO, 0.75, 0.38, RUBBER, -1.0, 18)
	cylinder(Vector3(0, 0.38, 0), 0.74, 0.01, RUBBER.lightened(0.08), 0.42, 18)
	cylinder(Vector3(0, 0.385, 0), 0.42, 0.008, Color("151517"), -1.0, 18)
	_solid(0, 0, 1.3, 1.3, 0.4)
	# Desk against the front wall, left of the stair.
	_place(-3.7, FLOOR, TOP_Z - INSIDE, 180)
	_block(0, 0, 0.32, 2.4, 1.02, 0.64, COAL, 0.02)
	_block(0, 1.02, 0.34, 2.5, 0.05, 0.72, PINE.darkened(0.25), 0.015)
	_block(0, 0.1, 0.642, 2.4, 0.07, 0.01, accent, 0.0)
	label(str(texts.get("desk", "")), Vector3(0, 0.55, 0.65), 0.36, accent)
	box(Vector3(-0.7, 1.26, 0.25), Vector3(0.46, 0.3, 0.03), DARK, 0.012)
	_block(-0.7, 1.07, 0.25, 0.18, 0.04, 0.12, DARK, 0.0)
	_block(0.5, 1.07, 0.4, 0.32, 0.03, 0.24, WHITE, 0.004)
	for i in 3:
		cylinder(Vector3(0.9 + i * 0.1, 1.07, 0.2), 0.035, 0.2, [accent, BLUE, WHITE][i], 0.02, 8)
	_solid(0, 0.33, 2.4, 0.66, 1.07)
	pen = Transform3D.IDENTITY
	label(str(texts.get("wall", "")), Vector3(-0.6, FLOOR + 2.15, BACK + INSIDE + 0.012), 0.36, WHITE)


func _lamps() -> void:
	for at: Vector2 in [Vector2(-3.2, -9.6), Vector2(2.2, -9.6), Vector2(-3.2, -14.6), Vector2(2.2, -14.6), Vector2(0, -7.6)]:
		pendant(at.x, FLOOR, at.y, COAL, 1.0, 7.0, 0.3)
