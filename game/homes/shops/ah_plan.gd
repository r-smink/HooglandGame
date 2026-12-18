extends HomeFurniture
## The AH supermarket: one large bright hall in blue and white, with long aisles and three checkouts.
## Meters from the entrance door, -Z goes into the shop. The spots are in ah.json.

const X0: float = -10.0
const X1: float = 14.0
const DEPTH: float = 22.0
const ROOM_HEIGHT: float = 3.6
const NAVY := Color("2d5f9a")
const SKY := Color("a9cbe8")
const PAINT := Color("f7f8f8")
const AISLES: PackedFloat32Array = [-2.0, 1.8, 5.6, 9.4]
const AISLE_FRONT: float = -7.4
const AISLE_LENGTH: float = 9.8
const SHELF_HEIGHT: float = 1.8
const CHECKOUTS: PackedFloat32Array = [6.0, 9.4, 12.8]
const CHECKOUT_Z: float = -3.6
## Kind of shelf with bottles and cans only.
const DRINKS: int = 9


func build(household: StringName) -> void:
	var texts: Dictionary = HomeManager.load_homes()[household].get("texts", {})
	_shell()
	_entrance()
	_service_desk(-7.5, -1.5, str(texts.get("service", "")))
	_fresh()
	_aisles()
	_cold()
	for i in CHECKOUTS.size():
		_checkout(CHECKOUTS[i], i + 1, i == 0, i < CHECKOUTS.size() - 1)
	_sign("SHOP_SIGN_COUNTER", 5.2, -5.4)
	_lamps()


func _shell() -> void:
	var out := Color("b9b4a8")
	backdrop(Vector3(2, 0, 4), 11)
	slab(X0, -DEPTH, X1, 0, 0, &"floor_tiles", Color("eef1f4"))
	slab(X0, -DEPTH, X1, 0, ROOM_HEIGHT + STOREY - CEILING, &"floor_tiles")
	wall(Vector2(X0, 0), Vector2(X1, 0), 0, out, PAINT, [window(6.8, 3.6, 0.7, 2.7), closed_door(10.0, NAVY, true),
			window(13.0, 3.6, 0.7, 2.7), window(19.5, 7.0, 0.7, 2.7)], ROOM_HEIGHT)
	wall(Vector2(X0, -DEPTH), Vector2(X1, -DEPTH), 0, PAINT, out, [closed_door(6.6, NAVY)], ROOM_HEIGHT)
	wall(Vector2(X0, -DEPTH), Vector2(X0, 0), 0, out, PAINT, [], ROOM_HEIGHT)
	wall(Vector2(X1, -DEPTH), Vector2(X1, 0), 0, PAINT, out, [], ROOM_HEIGHT)
	# Blue band below the ceiling.
	pen = Transform3D.IDENTITY
	for z: float in [-0.08, -DEPTH + 0.08]:
		_block((X0 + X1) * 0.5, 2.95, z, X1 - X0, 0.3, 0.02, NAVY, 0.0)
	for x: float in [X0 + 0.08, X1 - 0.08]:
		_block(x, 2.95, -DEPTH * 0.5, 0.02, 0.3, DEPTH, NAVY, 0.0)


func _entrance() -> void:
	door_mat(0, 0, -0.7, 0, DARK)
	basket_stack(1.35, 0, -0.5)
	basket_stack(1.95, 0, -0.5)
	flower_stand(3.3, 0, -0.3, 180)
	for row in 2:
		var z := -0.55 - row * 0.75
		for i in 7:
			_cart(-4.4 + i * 0.3, z)
		_place(-3.5, 0, z, 0)
		_solid(0, 0, 2.8, 0.55, 1.0)
	# Stack of boxes on offer.
	_place(-3.2, 0, -4.6, 0)
	_block(0, 0, 0, 1.2, 0.3, 1.2, NAVY, 0.02)
	for level in 3:
		var count := 3 - level
		for i in count:
			for j in count:
				_block((i - (count - 1) * 0.5) * 0.36, 0.3 + level * 0.26, (j - (count - 1) * 0.5) * 0.36, 0.33, 0.25, 0.33,
						YELLOW if (i + j + level) % 2 == 0 else RED, 0.01)
	_solid(0, 0, 1.2, 1.2, 1.1)


## Shopping cart, the handle is on the -X side.
func _cart(x: float, z: float) -> void:
	_place(x, 0, z, 0)
	_block(0, 0.3, 0, 0.8, 0.02, 0.46, STEEL, 0.0)
	for level in 3:
		var y := 0.42 + level * 0.14
		for side: float in [-1.0, 1.0]:
			_block(0, y, side * 0.23, 0.8, 0.02, 0.015, STEEL, 0.0)
		_block(0.4, y, 0, 0.015, 0.02, 0.46, STEEL, 0.0)
	_block(-0.4, 0.3, 0, 0.015, 0.42, 0.46, STEEL, 0.0)
	_block(-0.46, 0.9, 0, 0.04, 0.04, 0.5, NAVY, 0.0)
	for side: float in [-1.0, 1.0]:
		_block(-0.43, 0.3, side * 0.23, 0.03, 0.62, 0.02, STEEL, 0.0)
	for corner in CORNERS:
		_block(corner.x * 0.33, 0.09, corner.y * 0.2, 0.02, 0.21, 0.02, STEEL, 0.0)
		_block(corner.x * 0.33, 0, corner.y * 0.2, 0.09, 0.09, 0.03, DARK, 0.0)


## Desk that faces the shop, with a shelf of parcels against the wall behind it.
func _service_desk(x: float, z: float, title: String) -> void:
	_place(x, 0, z, 180)
	_block(0, 0, 0.35, 3.4, 1.05, 0.7, WHITE, 0.02)
	_block(0, 0.25, 0.705, 3.4, 0.45, 0.012, NAVY, 0.0)
	_block(0, 1.05, 0.35, 3.5, 0.05, 0.8, NAVY, 0.015)
	_block(-1.0, 1.1, 0.3, 0.34, 0.1, 0.3, DARK, 0.02)
	box(Vector3(-1.0, 1.42, 0.25), Vector3(0.4, 0.3, 0.04), DARK, 0.015)
	box(Vector3(-1.0, 1.42, 0.228), Vector3(0.35, 0.25, 0.01), Color("a6d4e0"), 0.0, GLOW)
	_block(0.4, 1.1, 0.4, 0.4, 0.25, 0.3, PINE, 0.01)
	potted_plant(Vector3(1.3, 1.1, 0.35), 0.35)
	_place(x, 0, z, 180)
	_solid(0, 0.36, 3.5, 0.8, 1.1)
	_block(0, 0, -1.38, 3.4, 2.0, 0.04, WHITE, 0.0)
	for level in 4:
		var base := 0.15 + level * 0.46
		_block(0, base, -1.2, 3.4, 0.03, 0.4, NAVY if level == 0 else WHITE, 0.0)
		for i in 6:
			var size := 0.2 + 0.07 * ((i + level) % 3)
			_block(-1.4 + i * 0.56, base + 0.03, -1.2, size + 0.1, size, 0.3, [PINE, CREAM, OAK][(i + level * 2) % 3], 0.01)
	_solid(0, -1.2, 3.4, 0.42, 2.0)
	label("AH", Vector3(0, 2.45, -1.3), 0.5, NAVY)
	_sign(title, x, z - 0.9)


func _fresh() -> void:
	fruit_stand(X0 + 0.07, 0, -7.4, 90, 4.2)
	fruit_stand(-6.0, 0, -7.4, 90, 2.4, 2)
	fruit_stand(-6.0, 0, -7.4, -90, 2.4, 5)
	_sign("SHOP_SIGN_FRUIT", -7.95, -5.2)
	bread_rack(X0 + 0.07, 0, -17.0, 90, 4.4)
	_sign("SHOP_SIGN_BREAD", -8.1, -14.4)
	# Table with rolls.
	_place(-6.4, 0, -17.0, 0)
	_block(0, 0, 0, 1.1, 0.8, 2.4, PINE, 0.02)
	_block(0, 0.1, 0, 1.12, 0.1, 2.42, NAVY, 0.0)
	for tray in 3:
		var at := (tray - 1) * 0.76
		_block(0, 0.8, at, 0.95, 0.05, 0.68, OAK, 0.01)
		for i in 3:
			for j in 3:
				ball(Vector3((i - 1) * 0.28, 0.9, at + (j - 1) * 0.2), Vector3(0.11, 0.065, 0.085),
						[Color("c98b45"), Color("a8672f"), Color("ddb06a")][(i + j + tray) % 3], 8, 5)
	_solid(0, 0, 1.1, 2.4, 0.9)
	# Ovens against the back wall.
	_place(-7.6, 0, -DEPTH + 0.07, 0)
	for side: float in [-1.0, 1.0]:
		_block(side * 0.95, 0, 0.4, 1.86, 2.0, 0.8, STEEL, 0.02)
		box(Vector3(side * 0.95, 1.25, 0.805), Vector3(1.4, 0.9, 0.01), Color("ffb866"), 0.0, GLOW)
		for level in 3:
			_block(side * 0.95, 0.95 + level * 0.28, 0.81, 1.4, 0.02, 0.012, DARK, 0.0)
		_block(side * 0.95, 0.68, 0.84, 1.2, 0.04, 0.04, DARK, 0.01)
		_block(side * 0.95, 0.1, 0.805, 1.6, 0.4, 0.01, DARK, 0.0)
	_solid(0, 0.4, 3.8, 0.8, 2.0)
	light(Vector3(0, 1.3, 1.5), Color("ffcf99"), 0.5, 4.0)


func _aisles() -> void:
	var middle := AISLE_FRONT - AISLE_LENGTH * 0.5
	for i in AISLES.size():
		var x := AISLES[i]
		_shelf(x, middle, -90, AISLE_LENGTH, i * 2)
		_shelf(x, middle, 90, AISLE_LENGTH, i * 2 + 1)
		_place(x, 0, AISLE_FRONT - AISLE_LENGTH - 0.03, 180)
		_block(0, 0, 0, 0.92, SHELF_HEIGHT + 0.06, 0.06, NAVY, 0.0)
		_place(x, 0, AISLE_FRONT + 0.03, 0)
		_block(0, 0, 0, 0.92, SHELF_HEIGHT + 0.06, 0.06, NAVY, 0.0)
		_block(0, 1.15, 0.035, 0.5, 0.5, 0.01, WHITE, 0.0)
		label(str(i + 1), Vector3(0, 1.4, 0.045), 0.38, NAVY)
	_shelf(X1 - 0.07, -12.8, -90, 11.6, DRINKS, 2.0)
	_sign("SHOP_SIGN_DRINKS", 11.7, -8.4)
	# Crates beside the drinks.
	_place(X1 - 0.3, 0, -6.2, -90)
	for column in 2:
		for level in 4 - column:
			_block(column * 0.46 - 0.23, level * 0.3, 0, 0.42, 0.28, 0.32, [RED, NAVY][column], 0.02)
	_solid(0, 0, 0.9, 0.34, 1.2)


## Shelf with one row of goods on the +Z side, cheaper than the shelf of the kit.
func _shelf(x: float, z: float, yaw: float, width: float, kind: int, height: float = SHELF_HEIGHT) -> void:
	_place(x, 0, z, yaw)
	var random := RandomNumberGenerator.new()
	random.seed = kind * 131 + roundi(x * 7.0) + roundi(yaw)
	_block(0, 0, 0.02, width, height, 0.04, WHITE, 0.0)
	_block(0, 0, 0.22, width, 0.14, 0.42, NAVY, 0.0)
	var levels := roundi((height - 0.14) / 0.4)
	for level in levels:
		var base := 0.14 + level * (height - 0.14) / levels
		_block(0, base, 0.22, width, 0.03, 0.4, WHITE, 0.0)
		_block(0, base - 0.02, 0.425, width, 0.05, 0.015, SKY, 0.0)
		var depth := 0.22 if level == levels - 1 else 0.32
		var at := -width * 0.5 + 0.12
		while at < width * 0.5 - 0.1:
			var color := _random_color(random)
			var shape := 0 if random.randi() % 4 > 0 else 1
			if kind == DRINKS:
				shape = mini(random.randi() % 4, 2)
			for i in random.randi_range(3, 5):
				if at > width * 0.5 - 0.1:
					break
				if shape == 0 and level < 2:
					# The label of a low box is never seen.
					_block(at, base + 0.03, depth, 0.13, 0.22, 0.1, color, 0.0)
				else:
					_goods(Vector3(at, base + 0.03, depth), shape, color)
				at += 0.155
			at += 0.05
	_solid(0, 0.21, width, 0.44, height)


func _cold() -> void:
	fridge_wall(6.43, 0, -DEPTH + 0.07, 0, 15.0)
	_sign("SHOP_SIGN_DAIRY", 6.4, -18.0)
	# Pallet with boxes beside the door of the staff.
	_place(-2.0, 0, -DEPTH + 0.6, 0)
	_block(0, 0, 0, 1.2, 0.14, 0.8, PINE, 0.0)
	for level in 3:
		for i in (3 if level < 2 else 2):
			_block((i - 1) * 0.38, 0.14 + level * 0.32, 0, 0.36, 0.3, 0.6, [CREAM, PINE, OAK][(i + level) % 3], 0.01)
	_solid(0, 0, 1.2, 0.8, 1.1)
	for i in 3:
		_place(2.7 + i * 3.0, 0, -19.2, 0)
		_block(0, 0, 0, 2.9, 0.75, 0.9, WHITE, 0.03)
		_block(0, 0.05, 0, 2.92, 0.12, 0.92, NAVY, 0.0)
		_block(0, 0.75, 0, 2.7, 0.02, 0.7, Color("dbeaf2"), 0.0)
		for side: float in [-1.0, 1.0]:
			_block(0, 0.75, side * 0.4, 2.9, 0.13, 0.1, WHITE, 0.02)
			_block(side * 1.4, 0.75, 0, 0.1, 0.13, 0.9, WHITE, 0.02)
		for j in 8:
			for row in 2:
				_block(-1.16 + j * 0.33, 0.77, row * 0.32 - 0.16, 0.27, 0.07, 0.26,
						[SKY, RED, YELLOW, LEAF, PINK][(i + j * 2 + row) % 5], 0.01)
		box(Vector3(0, 0.885, 0), Vector3(2.8, 0.01, 0.8), Color(0.8, 0.93, 1.0, 0.15), 0.0, GLASS)
		_solid(0, 0, 2.9, 0.9, 0.9)


## Checkout with the belt along Z. The customer passes on the -X side, the cashier stands on the +X side.
func _checkout(x: float, number: int, is_open: bool, has_divider: bool) -> void:
	_place(x, 0, CHECKOUT_Z, -90)
	_block(0, 0, 0.35, 2.4, 0.86, 0.7, NAVY, 0.02)
	_block(0, 0.3, 0.705, 2.3, 0.14, 0.012, WHITE, 0.0)
	_block(0, 0.86, 0.35, 2.46, 0.05, 0.76, STEEL, 0.015)
	_block(-0.45, 0.91, 0.4, 1.4, 0.012, 0.42, DARK, 0.0)
	_block(0.75, 0.91, 0.25, 0.34, 0.1, 0.3, DARK, 0.02)
	var tilt := Basis(Vector3.RIGHT, 0.2)
	box(Vector3(0.75, 1.2, 0.22), Vector3(0.36, 0.28, 0.04), DARK, 0.015, PLAIN, [], tilt)
	box(Vector3(0.75, 1.2, 0.193), Vector3(0.31, 0.23, 0.01), Color("a6d4e0") if is_open else Color("55595f"), 0.0,
			GLOW if is_open else PLAIN, [], tilt)
	_block(1.12, 0.91, 0.5, 0.1, 0.05, 0.16, STEEL)
	_solid(0, 0.36, 2.46, 0.76, 1.0)
	# Lamp with the number of the checkout, lit when it is open.
	_block(1.1, 0.91, 0.1, 0.04, 1.35, 0.04, STEEL, 0.0)
	box(Vector3(1.1, 2.4, 0.1), Vector3(0.34, 0.3, 0.34), Color("7fd675") if is_open else Color("6a4a4a"), 0.02,
			GLOW if is_open else PLAIN)
	var counter := pen
	pen = counter * Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(1.1, 2.4, 0.1))
	label(str(number), Vector3(0, 0, 0.18), 0.24, WHITE)
	pen = counter
	if has_divider:
		_block(0, 0, -1.2, 2.4, 1.1, 0.05, WHITE, 0.0)
		_block(0, 1.1, -1.2, 2.44, 0.04, 0.08, NAVY, 0.0)
		collider(Vector3(0, 0.55, -1.2), Vector3(2.4, 1.1, 0.06), PhysicsLayers.PROPS)
	if is_open:
		_block(-0.8, 0.922, 0.42, 0.2, 0.14, 0.12, RED, 0.01)
		cylinder(Vector3(-0.5, 0.922, 0.42), 0.05, 0.22, WHITE, 0.045, 10)
		box(Vector3(-0.15, 0.98, 0.42), Vector3(0.3, 0.1, 0.12), Color("d59a55"), 0.045)
	else:
		# Bar across the lane.
		for end: float in [0.74, 2.16]:
			_block(-1.25, 0, end, 0.05, 0.9, 0.05, STEEL, 0.0)
		_block(-1.25, 0.8, 1.45, 0.04, 0.06, 1.42, RED, 0.0)
		collider(Vector3(-1.25, 0.5, 1.45), Vector3(0.06, 1.0, 1.5), PhysicsLayers.PROPS)


## Sign below the ceiling, readable from the entrance side and from the back.
func _sign(text: String, x: float, z: float) -> void:
	_place(x, 2.5, z, 0)
	_block(0, 0, 0, 2.5, 0.42, 0.05, NAVY)
	for side: float in [-1.0, 1.0]:
		_rod(Vector3(side * 1.1, 0.4, 0), Vector3(side * 1.1, ROOM_HEIGHT - 2.5, 0), 0.01, DARK)
	label(text, Vector3(0, 0.2, 0.03), 0.26, WHITE)
	pen = pen * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	label(text, Vector3(0, 0.2, 0.03), 0.26, WHITE)


func _lamps() -> void:
	for column in 4:
		for row in 6:
			_place(-7.0 + column * 6.0, ROOM_HEIGHT, -2.0 - row * 3.6, 0)
			_block(0, -0.05, 0, 0.34, 0.05, 1.8, WHITE, 0.0)
			box(Vector3(0, -0.062, 0), Vector3(0.26, 0.02, 1.7), Color("fffdf4"), 0.0, GLOW)
			if row % 2 == 0:
				light(Vector3(0, -0.5, 0), Color("fff6e8"), 0.9, 10.0)
