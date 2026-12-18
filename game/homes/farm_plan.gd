extends HomeFurniture
## The farmhouse of Henk at the Droevendalsesteeg: a long hall with the boots, the notebook, the safe and the bucket
## Emmer under the leak in the roof, a big farm kitchen with a stove and a window to the yard, and a small living
## room with a worn armchair. Meters from the entrance door, -Z goes into the building.

const LEFT: float = -6.0
const RIGHT: float = 5.0
const DEPTH: float = 7.0
## The hall runs from the front door to the back door, between these two walls.
const HALL: float = 1.2
const OUT := Color("a8614a")
const HALL_PAINT := Color("e6dcc2")
const KITCHEN_PAINT := Color("efe2b8")
const LIVING_PAINT := Color("d9d3b4")
const FADED_GREEN := Color("6f8f6a")
const STABLE_GREEN := Color("4a6b3f")
const ENAMEL := Color("e9e1cc")
const WELLY := Color("3f5a3a")
const MUD := Color("5a4632")
const WORN := Color("8a6a4a")


func build(household: StringName) -> void:
	var texts: Dictionary = HomeManager.load_homes()[household].get("texts", {})
	_shell()
	_hall(str(texts.get("bucket", "")))
	_kitchen()
	_living()
	pen = Transform3D.IDENTITY


func _shell() -> void:
	backdrop(Vector3(-0.5, 0, -DEPTH * 0.5), 61)
	slab(-HALL, -DEPTH, HALL, 0, 0, &"floor_tiles", Color("d8d0c0"))
	slab(LEFT, -DEPTH, -HALL, 0, 0, &"floor_tiles", Color("c98a6a"))
	slab(HALL, -DEPTH, RIGHT, 0, 0, &"planks", Color("d8c0a0"))
	slab(LEFT, -DEPTH, RIGHT, 0, STOREY, &"planks", Color.WHITE, Color("eee6d4"))
	# The front, with the window of the kitchen to the yard.
	wall(Vector2(LEFT, 0), Vector2(-HALL, 0), 0, OUT, KITCHEN_PAINT, [window(2.4, 1.8)])
	wall(Vector2(-HALL, 0), Vector2(HALL, 0), 0, OUT, HALL_PAINT, [closed_door(HALL, FADED_GREEN, true)])
	wall(Vector2(HALL, 0), Vector2(RIGHT, 0), 0, OUT, LIVING_PAINT, [window(1.9, 1.4)])
	# The back, with the door to the stable.
	wall(Vector2(LEFT, -DEPTH), Vector2(-HALL, -DEPTH), 0, KITCHEN_PAINT, OUT)
	wall(Vector2(-HALL, -DEPTH), Vector2(HALL, -DEPTH), 0, HALL_PAINT, OUT, [closed_door(HALL, STABLE_GREEN)])
	wall(Vector2(HALL, -DEPTH), Vector2(RIGHT, -DEPTH), 0, LIVING_PAINT, OUT)
	wall(Vector2(LEFT, -DEPTH), Vector2(LEFT, 0), 0, OUT, KITCHEN_PAINT, [window(5.2, 1.0)])
	wall(Vector2(RIGHT, -DEPTH), Vector2(RIGHT, 0), 0, LIVING_PAINT, OUT, [window(5.0, 1.0)])
	wall(Vector2(-HALL, -DEPTH), Vector2(-HALL, 0), 0, KITCHEN_PAINT, HALL_PAINT, [door(5.0, 1.0)])
	wall(Vector2(HALL, -DEPTH), Vector2(HALL, 0), 0, HALL_PAINT, LIVING_PAINT, [door(1.7, 1.0)])


## Boots, coats, the notebook with the safe (from homes.json) and Emmer below the leak.
func _hall(bucket_name: String) -> void:
	door_mat(0, 0, -0.6, 0, MUD)
	_boot_rack(HALL - 0.07, -1.6)
	_bucket(-0.75, -4.6, bucket_name)
	picture(-HALL - 0.07 + 0.14, 1.6, -6.0, 90, 0.5, 1)
	ceiling_light(0, CEILING, -2.6, 0.7, 5.5)
	ceiling_light(0, CEILING, -5.6, 0.5, 4.5)


## A low rack with wellies and work boots, and coats on hooks above it. Faces into the hall.
func _boot_rack(x: float, z: float) -> void:
	_place(x, 0, z, -90)
	var width := 1.3
	for y: float in [0.06, 0.34]:
		_block(0, y, 0.16, width, 0.03, 0.3, OAK.darkened(0.2), 0.005)
	for side: float in [-1.0, 1.0]:
		_block(side * (width * 0.5 - 0.02), 0, 0.16, 0.04, 0.4, 0.3, OAK.darkened(0.25), 0.005)
	for i in 4:
		var at := -width * 0.5 + 0.18 + i * 0.32
		var color := WELLY if i < 3 else DARK
		for foot: float in [-0.06, 0.06]:
			cylinder(Vector3(at + foot, 0.09, 0.12), 0.05, 0.3 if i < 3 else 0.16, color, 0.055, 8)
			_block(at + foot, 0.09, 0.2, 0.09, 0.08, 0.2, color, 0.03)
			_block(at + foot, 0.09, 0.2, 0.095, 0.03, 0.21, MUD, 0.01)
	# Slippers on the top shelf, for the evenings.
	for foot: float in [-0.07, 0.07]:
		_block(0.1 + foot, 0.37, 0.18, 0.1, 0.06, 0.24, Color("7a3b35"), 0.03)
	_block(0, 1.7, 0.02, width, 0.1, 0.03, OAK.darkened(0.2))
	var coats: PackedColorArray = [Color("3d5a80"), Color("c9a640"), WELLY]
	for i in 3:
		var at := -width * 0.5 + 0.25 + i * 0.4
		_rod(Vector3(at, 1.72, 0.03), Vector3(at, 1.76, 0.1), 0.012, DARK)
		_block(at, 0.95, 0.11, 0.3, 0.78, 0.13, coats[i], 0.05)
	cylinder(Vector3(0.4, 1.8, 0.12), 0.13, 0.08, Color("4a4a42"), 0.1, 12)
	_solid(0, 0.16, width, 0.32, 0.6)


## A galvanised bucket that catches the drops from the roof, with a name plate leaning against it.
func _bucket(x: float, z: float, bucket_name: String) -> void:
	_place(x, 0, z, 0)
	cylinder(Vector3.ZERO, 0.15, 0.3, STEEL.darkened(0.1), 0.19, 16)
	cylinder(Vector3(0, 0.29, 0), 0.19, 0.015, STEEL.darkened(0.25), -1.0, 16)
	cylinder(Vector3(0, 0.12, 0), 0.165, 0.01, Color("6f8a96"), -1.0, 16, GLASS)
	_rod(Vector3(-0.19, 0.3, 0), Vector3(-0.12, 0.46, 0), 0.008, STEEL.darkened(0.3))
	_rod(Vector3(-0.12, 0.46, 0), Vector3(0.12, 0.46, 0), 0.008, STEEL.darkened(0.3))
	_rod(Vector3(0.12, 0.46, 0), Vector3(0.19, 0.3, 0), 0.008, STEEL.darkened(0.3))
	# The plate hangs on a string from the handle.
	_rod(Vector3(-0.05, 0.46, 0.0), Vector3(-0.05, 0.33, 0.22), 0.004, CREAM)
	_rod(Vector3(0.05, 0.46, 0.0), Vector3(0.05, 0.33, 0.22), 0.004, CREAM)
	box(Vector3(0, 0.27, 0.22), Vector3(0.3, 0.12, 0.015), PINE, 0.004)
	if not bucket_name.is_empty():
		label(bucket_name, Vector3(0, 0.27, 0.23), 0.06, DARK)
	# The stain on the ceiling where it leaks.
	box(Vector3(0, CEILING - 0.004, 0), Vector3(0.7, 0.006, 0.55), Color("b8a88a"), 0.0)
	box(Vector3(0.05, CEILING - 0.006, 0.02), Vector3(0.4, 0.006, 0.3), Color("9a8a6c"), 0.0)
	_solid(0, 0, 0.4, 0.4, 0.35)


## The big table, the old stove, the worktop and the window to the yard.
func _kitchen() -> void:
	var wood := OAK.darkened(0.15)
	dining_table(-3.5, 0, -3.5, 0, 2.2, wood, Color("a8463a"))
	pen = Transform3D(Basis.IDENTITY, Vector3(-3.5, 0, -3.5))
	# The end of Henk: his mug, the paper and the cheese.
	mug(Vector3(0.85, 0.73, 0.15), BLUE)
	_block(0.75, 0.73, -0.15, 0.32, 0.012, 0.42, CREAM, 0.0)
	_block(0.5, 0.73, 0.0, 0.3, 0.02, 0.22, OAK, 0.005)
	_block(0.5, 0.75, 0.0, 0.16, 0.08, 0.12, YELLOW, 0.01)
	pendant(-3.5, 0, -3.5, FADED_GREEN, 1.1, 7.0, 0.5)
	for z: float in [-1.2, -2.6, -4.4, -5.8]:
		box(Vector3((LEFT - HALL) * 0.5, CEILING - 0.08, z), Vector3(-HALL - LEFT, 0.16, 0.14), WALNUT)
	_stove(LEFT + 0.07, -5.6)
	kitchen(-4.2, 0, -DEPTH + 0.07, 0, 2.6, FADED_GREEN, Color("d8cbb0"), false, Color("e8dcc0"))
	fridge(-2.3, 0, -DEPTH + 0.07, 0, CREAM)
	curtains(-3.6, 0, -0.07, 180, 1.8, Color("b8473d"), 2.4)
	_place(-3.6, 0.85, -0.12, 0)
	potted_plant(Vector3(-0.55, 0.03, 0), 0.22, RED)
	potted_plant(Vector3(0.6, 0.03, 0), 0.18)
	wall_clock(-HALL - 0.07, 2.0, -4.6, -90, WALNUT)
	picture(LEFT + 0.07, 1.6, -2.2, 90, 0.45, 4)


## An old enamel range with a stove pipe, a kettle and a tea towel on the rail. Faces into the kitchen.
func _stove(x: float, z: float) -> void:
	_place(x, 0, z, 90)
	_block(0, 0.08, 0.33, 1.0, 0.8, 0.64, ENAMEL, 0.03)
	_block(0, 0, 0.33, 0.94, 0.08, 0.58, DARK, 0.0)
	_block(0, 0.88, 0.33, 1.04, 0.04, 0.68, DARK, 0.01)
	for side: float in [-1.0, 1.0]:
		_block(side * 0.25, 0.2, 0.66, 0.42, 0.5, 0.02, ENAMEL.darkened(0.06), 0.01)
		_block(side * 0.25, 0.6, 0.68, 0.24, 0.03, 0.03, STEEL, 0.008)
		cylinder(Vector3(side * 0.25, 0.92, 0.33), 0.16, 0.012, STEEL.darkened(0.4), -1.0, 16)
	box(Vector3(-0.25, 0.38, 0.672), Vector3(0.18, 0.12, 0.006), Color("ff9a4a"), 0.0, GLOW)
	_rod(Vector3(-0.5, 0.78, 0.7), Vector3(0.5, 0.78, 0.7), 0.012, STEEL)
	_block(0.2, 0.52, 0.71, 0.26, 0.28, 0.01, Color("d9d4c8"), 0.0)
	_block(0.2, 0.58, 0.712, 0.26, 0.03, 0.01, RED, 0.0)
	# The kettle.
	cylinder(Vector3(0.25, 0.932, 0.33), 0.1, 0.14, Color("c9483a"), 0.07, 14)
	_rod(Vector3(0.17, 1.12, 0.33), Vector3(0.33, 1.12, 0.33), 0.01, DARK)
	_rod(Vector3(0.33, 0.98, 0.33), Vector3(0.43, 1.04, 0.33), 0.014, Color("c9483a"))
	# The pipe goes up into the chimney.
	_rod(Vector3(-0.3, 0.92, 0.18), Vector3(-0.3, CEILING, 0.18), 0.07, DARK)
	_solid(0, 0.33, 1.0, 0.66, 0.92)


## The worn armchair by the window, with a crocheted blanket, a side table and an old radio on the cupboard.
func _living() -> void:
	rug(3.2, 0, -4.0, 0, 2.2, 1.6, Color("9a5a4a"), Color("d9b37a"))
	sofa(3.3, 0, -DEPTH + 0.07, 0, 1.0, WORN, Color("c9a86a"))
	_place(3.3, 0, -DEPTH + 0.07, 0)
	# A patch on the arm, the seat sags, and the blanket hangs over the back.
	_block(-0.4, 0.62, 0.55, 0.18, 0.012, 0.22, Color("6a5a3a"), 0.0)
	_block(0, 0.47, 0.55, 0.5, 0.02, 0.5, WORN.darkened(0.2), 0.0)
	var squares: PackedColorArray = [Color("c95a3a"), Color("e2c35a"), Color("5a8a6a"), Color("e9e1cc")]
	for i in 4:
		_block(-0.3 + i * 0.2, 0.6, 0.06, 0.2, 0.45, 0.04, squares[i], 0.01)
	_place(4.25, 0, -6.4, 0)
	_block(0, 0, 0, 0.44, 0.55, 0.44, WALNUT, 0.015)
	mug(Vector3(0.08, 0.55, 0.05), WHITE)
	_block(-0.08, 0.55, -0.05, 0.24, 0.02, 0.3, CREAM, 0.0)
	_solid(0, 0, 0.44, 0.44, 0.55)
	floor_lamp(2.3, 0, -6.5, Color("c9a86a"))
	dresser(RIGHT - 0.07, 0, -4.4, -90, 1.2, WALNUT)
	_place(RIGHT - 0.07, 0.84, -4.4, -90)
	_block(-0.2, 0, 0.22, 0.4, 0.24, 0.18, Color("7a5236"), 0.02)
	_block(-0.27, 0.06, 0.315, 0.16, 0.12, 0.006, Color("d9c8a0"), 0.0)
	cylinder(Vector3(-0.08, 0.12, 0.31), 0.03, 0.02, DARK, -1.0, 10, PLAIN, Basis(Vector3.RIGHT, PI * 0.5))
	picture(RIGHT - 0.07, 1.7, -4.4, -90, 0.55, 1)
	curtains(3.1, 0, -0.07, 180, 1.4, Color("8a9a6a"), 2.4)
	ceiling_light(3.1, CEILING, -3.6, 0.6, 5.5)
