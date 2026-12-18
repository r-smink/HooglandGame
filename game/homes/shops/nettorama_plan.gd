extends HomeFurniture
## Nettorama: a big discount supermarket with high stacks, pallets of drinks, a fridge and freezer wall,
## a bottle return machine and four checkouts. Meters from the entrance door, -Z goes into the shop.

const HALF: float = 11.0
const DEPTH: float = 20.0
const TOP: float = 4.0
const SUN := Color("f4c51f")
const SIGNAL := Color("d3322a")
const CARTON := Color("c9a06b")
## Middle of the three double rows of shelves, and of the checkouts.
const ROWS: PackedFloat32Array = [-6.0, -2.0, 2.0]
const ROW_Z: float = -12.0
const ROW_LENGTH: float = 7.0
const SHELF_HEIGHT: float = 1.7
const TILLS: PackedFloat32Array = [3.0, 5.4, 7.8, 10.2]
const TILL_Z: float = -4.0
const CRATES: PackedColorArray = [Color("d3322a"), Color("f4c51f"), Color("4f86b5"), Color("3f7a3d"), Color("e08a35"), Color("3b3a3f")]


func build(_household: StringName) -> void:
	_shell()
	_front()
	_checkouts()
	_aisles()
	_cold()
	_drinks()
	_signs()
	_lamps()
	pen = Transform3D.IDENTITY


func _shell() -> void:
	var out := Color("b9b4a8")
	var paint := Color("f6f1e2")
	backdrop(Vector3(0, 0, -DEPTH * 0.5), 14)
	slab(-HALF, -DEPTH, HALF, 0, 0, &"floor_tiles", Color("ebe6da"))
	slab(-HALF, -DEPTH, HALF, 0, TOP + STOREY - CEILING, &"concrete")
	wall(Vector2(-HALF, 0), Vector2(HALF, 0), 0, out, paint, [window(7.0, 3.0, 0.9, 2.6), closed_door(HALF, SIGNAL, true),
			window(17.0, 6.0, 0.9, 2.6)], TOP)
	wall(Vector2(-HALF, -DEPTH), Vector2(HALF, -DEPTH), 0, paint, out, [], TOP)
	wall(Vector2(-HALF, -DEPTH), Vector2(-HALF, 0), 0, out, paint, [], TOP)
	wall(Vector2(HALF, -DEPTH), Vector2(HALF, 0), 0, paint, out, [], TOP)
	# A red and yellow band around the shop, with the name on the back wall.
	var inside := HALF - 0.085
	for side: float in [-1.0, 1.0]:
		box(Vector3(side * inside, 3.35, -DEPTH * 0.5), Vector3(0.02, 0.5, DEPTH), SIGNAL)
		box(Vector3(side * inside, 3.05, -DEPTH * 0.5), Vector3(0.02, 0.1, DEPTH), SUN)
	box(Vector3(0, 3.35, -DEPTH + 0.085), Vector3(HALF * 2.0, 0.5, 0.02), SIGNAL)
	box(Vector3(0, 3.05, -DEPTH + 0.085), Vector3(HALF * 2.0, 0.1, 0.02), SUN)
	box(Vector3(0, 3.35, -0.085), Vector3(HALF * 2.0, 0.5, 0.02), SIGNAL)
	label("Nettorama", Vector3(0, 3.35, -DEPTH + 0.1), 0.42, SUN)


func _front() -> void:
	door_mat(0, 0, -0.7, 0, DARK)
	basket_stack(-1.5, 0, -0.5)
	basket_stack(-2.1, 0, -0.5)
	flower_stand(-4.2, 0, -0.08, 180)
	_bottle_machine(-8.5, -0.07, 180)
	_place(-9.8, 0, -1.3, 0)
	for i in 4:
		_crate(Vector3(0, i * 0.29, 0), CRATES[(i * 2) % 6], i == 3)
	for i in 2:
		_crate(Vector3(0.05, i * 0.29, -0.55), CRATES[i + 1], i == 1)
	_solid(0.02, -0.28, 0.5, 1.0, 1.2)


func _bottle_machine(x: float, z: float, yaw: float) -> void:
	_place(x, 0, z, yaw)
	_block(0, 0, 0.35, 1.6, 2.0, 0.7, Color("e6e3dc"), 0.02)
	_block(0, 2.0, 0.36, 1.64, 0.36, 0.74, SIGNAL, 0.02)
	label("NETTO_SIGN_BOTTLES", Vector3(0, 2.18, 0.74), 0.2, SUN)
	var turn := Basis(Vector3.RIGHT, PI * 0.5)
	cylinder(Vector3(-0.35, 1.3, 0.69), 0.22, 0.015, STEEL, -1.0, 16, PLAIN, turn)
	cylinder(Vector3(-0.35, 1.3, 0.7), 0.17, 0.01, DARK, -1.0, 16, PLAIN, turn)
	box(Vector3(0.38, 1.38, 0.703), Vector3(0.4, 0.28, 0.01), Color("a6e0c0"), 0.0, GLOW)
	_block(0.38, 1.02, 0.7, 0.22, 0.03, 0.02, DARK, 0.0)
	_block(0.38, 0.92, 0.7, 0.1, 0.06, 0.012, WHITE, 0.0)
	_block(0, 0.22, 0.7, 1.0, 0.44, 0.01, DARK, 0.0)
	_block(0, 0.2, 0.72, 1.1, 0.03, 0.3, STEEL, 0.0)
	_solid(0, 0.37, 1.64, 0.74, 2.36)


## Crate of drinks, 0.38 m square, standing on the pen at `at`.
func _crate(at: Vector3, color: Color, has_bottles: bool) -> void:
	_block(at.x, at.y, at.z, 0.38, 0.27, 0.38, color, 0.0)
	if has_bottles:
		for corner in CORNERS:
			cylinder(at + Vector3(corner.x * 0.09, 0.27, corner.y * 0.09), 0.045, 0.07, color.lightened(0.5), 0.02, 6)


func _checkouts() -> void:
	for i in TILLS.size():
		var x := TILLS[i]
		checkout(x, 0, TILL_Z, -90)
		# A lamp with the number of the checkout: green when it is staffed.
		_place(x - 0.38, 0, TILL_Z + 1.05, 180)
		cylinder(Vector3(0, 0.9, 0), 0.02, 1.25, STEEL, -1.0, 6)
		box(Vector3(0, 2.3, 0), Vector3(0.34, 0.34, 0.34), Color("7fd66b") if i == 0 else SIGNAL.darkened(0.25), 0.03,
				GLOW if i == 0 else PLAIN)
		label(str(i + 1), Vector3(0, 2.3, 0.175), 0.26, DARK if i == 0 else WHITE)
		if i > 0:
			# A closed checkout has a chain across.
			_place(x - 1.2, 0, TILL_Z - 1.1, 0)
			_rod(Vector3(-0.44, 0.8, 0), Vector3(0.44, 0.8, 0), 0.012, SIGNAL)
			_solid(0, 0, 0.9, 0.08, 1.0)
	# Sweets at the staffed checkout.
	_place(TILLS[0] - 0.76, 0, TILL_Z - 0.9, -90)
	_block(0, 0, 0.12, 0.5, 1.0, 0.24, SUN, 0.01)
	for level in 3:
		for i in 4:
			_block(-0.18 + i * 0.12, 0.3 + level * 0.25, 0.26, 0.1, 0.16, 0.04, FRUIT[(i + level) % 5], 0.0)
	_solid(0, 0.14, 0.5, 0.28, 1.0)


func _aisles() -> void:
	for i in ROWS.size():
		var x := ROWS[i]
		shop_shelf(x, 0, ROW_Z, -90, ROW_LENGTH, i * 2, SHELF_HEIGHT)
		shop_shelf(x, 0, ROW_Z, 90, ROW_LENGTH, i * 2 + 1, SHELF_HEIGHT)
		# Stock stacked high on top of the shelves.
		_place(x, SHELF_HEIGHT, ROW_Z, 90)
		_block(0, 0, 0, ROW_LENGTH, 0.04, 0.9, PINE, 0.0)
		var part := ROW_LENGTH / 8.0
		for j in 8:
			var at := (j - 3.5) * part
			var tall := 0.5 + 0.25 * ((j * 3 + i * 2) % 4)
			_block(at, 0.04, 0, part - 0.07, tall, 0.8, CARTON.darkened(0.06 * ((j + i) % 3)), 0.0)
			_block(at, 0.04 + tall * 0.3, 0, part - 0.06, tall * 0.3, 0.81, CRATES[(j + i * 2) % 6], 0.0)
		# Both ends: a red panel with an offer.
		for side: float in [-1.0, 1.0]:
			_place(x, 0, ROW_Z + side * (ROW_LENGTH * 0.5 + 0.04), 0.0 if side > 0.0 else 180.0)
			_block(0, 0, 0, 0.9, SHELF_HEIGHT, 0.08, SIGNAL, 0.0)
			_block(0, 1.2, 0.045, 0.66, 0.5, 0.01, SUN, 0.0)
			_block(0, 0, 0.3, 0.8, 0.5, 0.5, CARTON, 0.0)
			for a in 3:
				for b in 2:
					_block(-0.26 + a * 0.26, 0.5 + b * 0.25, 0.3, 0.22, 0.24, 0.4, CRATES[(a + b + i) % 6], 0.02)
			_solid(0, 0.26, 0.9, 0.6, 1.1)
	bread_rack(4.5, 0, -DEPTH + 0.07, 0, 3.6)


func _cold() -> void:
	fridge_wall(-HALF + 0.07, 0, -9.5, 90, 11.0)
	fridge_wall(-4.5, 0, -DEPTH + 0.07, 0, 10.0)


## Pallets along the east wall and an island of two rows.
func _drinks() -> void:
	for i in 7:
		_pallet(10.48, -8.6 - i * 1.4, -90, i % 4, 3 + (i * 2) % 3)
	for i in 6:
		_pallet(6.2, -8.6 - i * 1.4, -90, (i + 1) % 4, 4 - i % 2)
		_pallet(7.05, -8.6 - i * 1.4, 90, (i + 2) % 4, 3 + i % 3)
	_pallet(-10.2, -17.0, 90, 3, 5)
	_pallet(-10.2, -3.0, 90, 0, 3)


## Pallet of 1.2 by 0.8 m with the middle at x and z, and a price card on the +Z side.
func _pallet(x: float, z: float, yaw: float, kind: int, layers: int) -> void:
	_place(x, 0, z, yaw)
	_block(0, 0.1, 0, 1.2, 0.04, 0.8, PINE, 0.0)
	for i in 3:
		_block((i - 1) * 0.5, 0, 0, 0.14, 0.1, 0.8, PINE, 0.0)
	var base := 0.14
	var height := base
	var index := roundi(absf(x) * 3.0 + absf(z))
	match kind:
		0, 2:
			# Crates of soda, or packs of water in plastic.
			var step := 0.29
			for layer in layers:
				for a in 3:
					for b in 2:
						var color := CRATES[(index + layer) % 6] if kind == 0 else Color("a9d3ea").darkened(0.08 * ((a + layer) % 2))
						_crate(Vector3((a - 1) * 0.4, base + layer * step, (b - 0.5) * 0.4), color, layer == layers - 1)
			height = base + layers * step + 0.07
		1:
			# Bulk packs in cartons.
			var step := 0.42
			for layer in layers:
				for a in 2:
					var at := Vector3((a - 0.5) * 0.6, base + layer * step + step * 0.5, 0)
					var stripe := CRATES[(index + layer + a) % 6]
					box(at, Vector3(0.58, step - 0.01, 0.78), CARTON.darkened(0.05 * ((layer + a) % 2)))
					box(at, Vector3(0.585, step * 0.4, 0.785), stripe)
			height = base + layers * step
		3:
			# Big bags of crisps and liquorice.
			var step := 0.2
			for layer in layers + 2:
				for a in 2:
					for b in 2:
						ball(Vector3((a - 0.5) * 0.56, base + layer * step + 0.11, (b - 0.5) * 0.38), Vector3(0.28, 0.12, 0.19),
								[SUN, SIGNAL, DARK, Color("e08a35")][(index + layer + a + b) % 4], 8, 5)
			height = base + (layers + 2) * step + 0.03
	_block(0, 0.32, 0.405, 0.46, 0.3, 0.01, SUN, 0.0)
	_block(0, 0.55, 0.405, 0.46, 0.07, 0.012, SIGNAL, 0.0)
	_solid(0, 0, 1.2, 0.8, height)


func _signs() -> void:
	_price_sign("NETTO_PRICE_SODA", 8.75, -10.5, 0)
	_price_sign("NETTO_PRICE_CRISPS", 0, -8.4, 0)
	_price_sign("NETTO_PRICE_LIQUORICE", -4.0, -15.6, 0)
	_price_sign("NETTO_PRICE_ICE", -4.5, -17.6, 0)
	_price_sign("NETTO_PRICE_DEAL", 4.1, -12.0, 0)
	_price_sign("NETTO_PRICE_ROUND", -1.0, -5.6, 0)
	_section_sign("SHOP_SIGN_COUNTER", 6.6, TILL_Z - 1.6, 0, 3.0)
	_section_sign("SHOP_SIGN_DAIRY", -9.0, -9.5, 90, 3.0)
	_section_sign("NETTO_SIGN_FREEZER", -7.5, -18.3, 0, 3.0)
	_section_sign("SHOP_SIGN_BREAD", 4.5, -18.9, 0, 3.0)
	_section_sign("NETTO_SIGN_DRINKS", 8.75, -7.4, 0, 3.0)


## Big yellow board with an offer, readable from both sides.
func _price_sign(key: String, x: float, z: float, yaw: float) -> void:
	_place(x, 2.7, z, yaw)
	_block(0, 0, 0, 2.5, 1.0, 0.05, SUN, 0.0)
	_block(0, 0.86, 0, 2.54, 0.16, 0.07, SIGNAL, 0.0)
	for side: float in [-1.0, 1.0]:
		_rod(Vector3(side * 1.1, 1.0, 0), Vector3(side * 1.1, TOP - 2.7, 0), 0.01, DARK)
	label(key, Vector3(0, 0.43, 0.03), 0.3, SIGNAL)
	pen = pen * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	label(key, Vector3(0, 0.43, 0.03), 0.3, SIGNAL)


func _section_sign(key: String, x: float, z: float, yaw: float, y: float) -> void:
	_place(x, y, z, yaw)
	_block(0, 0, 0, 2.6, 0.44, 0.05, SIGNAL, 0.0)
	for side: float in [-1.0, 1.0]:
		_rod(Vector3(side * 1.1, 0.44, 0), Vector3(side * 1.1, TOP - y, 0), 0.01, DARK)
	label(key, Vector3(0, 0.21, 0.03), 0.27, WHITE)
	pen = pen * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	label(key, Vector3(0, 0.21, 0.03), 0.27, WHITE)


func _lamps() -> void:
	for x: float in [-7.2, 0.0, 7.2]:
		for z: float in [-3.4, -10.0, -16.6]:
			_place(x, TOP, z, 0)
			_block(0, -0.06, 0, 0.34, 0.06, 3.0, WHITE, 0.0)
			box(Vector3(0, -0.07, 0), Vector3(0.26, 0.02, 2.9), Color("fffdf4"), 0.0, GLOW)
			light(Vector3(0, -0.6, 0), Color("fff4e2"), 1.25, 10.5)
