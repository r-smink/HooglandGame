class_name BlockPlans
extends HomeFurniture
## Buildings with more floors: two apartment blocks and the supermarket.

const TOP: float = STOREY * 2.0
const SHOP_CEILING: float = 3.4
const CARTON := Color("b8956a")


func build(household: StringName) -> void:
	match household:
		&"degraaf":
			_degraaf()
		&"tolsma":
			_tolsma()
		&"supermarket":
			_supermarket()


## Stairwell of three floors with landings. The side walls are left to the building.
func _stairwell(tread: Color, surface: StringName, paint: Color, out: Color, front_door: Color) -> void:
	slab(-1.5, -5.9, 1.5, 0, 0, surface)
	for level in 3:
		var y := STOREY * level
		if level < 2:
			switchback(y, tread, surface)
		if level > 0:
			slab(-1.5, -2.4, 1.5, 0, y, surface)
		var front: Array = [closed_door(1.5, front_door, true)] if level == 0 else [window(1.5, 1.6, 0.9)]
		wall(Vector2(-1.5, 0), Vector2(1.5, 0), y, out, paint, front)
		wall(Vector2(-1.5, -5.9), Vector2(1.5, -5.9), y, paint, out, [window(1.5, 1.5, 2.3, 2.9)] if level < 2 else [])
		ceiling_light(0, y + CEILING, -1.2, 0.8, 5.5)
		label(str(level), Vector3(-1.1, y + 1.75, -0.08), 0.4, front_door)
		_turn_last_label(180.0)
	# The shaft stays open to the top floor.
	railing(Vector3(0.1, TOP, -2.4), Vector3(1.45, TOP, -2.4), DARK)
	slab(-1.5, -5.9, 1.5, 0, STOREY * 3.0, surface)
	ceiling_light(0, STOREY * 2.0 + CEILING, -4.6, 0.7, 6.0)


func _turn_last_label(yaw: float) -> void:
	var at: Transform3D = _labels[-1]["at"]
	_labels[-1]["at"] = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), at.origin)


## Keeps the player on a balcony or gallery, also when jumping.
func _barrier(from: Vector3, to: Vector3) -> void:
	pen = Transform3D.IDENTITY
	var along := (to - from).abs()
	collider((from + to) * 0.5 + Vector3.UP * 1.35, Vector3(maxf(along.x, 0.1), 2.7, maxf(along.z, 0.1)), PhysicsLayers.PROPS)


func _mailboxes(x: float, y: float, z: float, yaw: float, color: Color) -> void:
	_place(x, y, z, yaw)
	for row in 3:
		for column in 4:
			_block(-0.6 + column * 0.4, 0.8 + row * 0.3, 0.12, 0.37, 0.27, 0.22, color)
			_block(-0.6 + column * 0.4, 0.95 + row * 0.3, 0.235, 0.24, 0.03, 0.01, DARK, 0.0)
			_block(-0.6 + column * 0.4, 0.86 + row * 0.3, 0.235, 0.12, 0.04, 0.008, CREAM, 0.0)
	_solid(0, 0.12, 1.6, 0.24, 1.4)


func _aquarium(x: float, y: float, z: float, yaw: float) -> void:
	_place(x, y, z, yaw)
	_block(0, 0, 0.22, 1.3, 0.7, 0.42, WALNUT, 0.015)
	_block(0, 0.7, 0.22, 1.26, 0.04, 0.4, DARK, 0.0)
	_block(0, 1.26, 0.22, 1.26, 0.05, 0.4, DARK, 0.01)
	box(Vector3(0, 1.0, 0.06), Vector3(1.2, 0.52, 0.02), Color("3f9cc4"), 0.0, GLOW)
	_block(0, 0.74, 0.22, 1.2, 0.05, 0.36, Color("e6cf9c"), 0.0)
	for i in 5:
		var at := Vector3(-0.45 + i * 0.22, 0.95 + 0.1 * (i % 3), 0.2 + 0.05 * (i % 2))
		var color: Color = [RED, YELLOW, Color("f08a35"), PINK, WHITE][i]
		ball(at, Vector3(0.07, 0.04, 0.02), color, 10, 6, GLOW)
		ball(at + Vector3(0.08, 0, 0), Vector3(0.03, 0.04, 0.01), color.darkened(0.15), 6, 4, GLOW)
	for i in 4:
		ball(Vector3(-0.5 + i * 0.34, 0.88, 0.14), Vector3(0.025, 0.14, 0.025), LEAF, 6, 5)
	box(Vector3(0, 1.0, 0.41), Vector3(1.24, 0.54, 0.01), Color(0.7, 0.92, 1.0, 0.16), 0.0, GLASS)
	light(Vector3(0, 1.0, 0.8), Color("8fd6f2"), 0.5, 2.6)
	_solid(0, 0.22, 1.3, 0.44, 1.3)


func _degraaf() -> void:
	var brick := Color("b4694c")
	var paint := Color("e9e4d6")
	var teal := Color("2f7f86")
	backdrop(Vector3(5, 0, -4), 6)
	_stairwell(Color("8d939a"), &"concrete", paint, brick, teal)
	slab(1.5, -2.2, 5.5, 0, 0, &"concrete")

	# Entrance hall.
	wall(Vector2(-1.5, -5.9), Vector2(-1.5, 0), 0, brick, paint)
	wall(Vector2(1.5, -5.9), Vector2(1.5, 0), 0, paint, paint, [gap(4.8, 1.8)])
	wall(Vector2(1.5, 0), Vector2(5.5, 0), 0, brick, paint, [window(2.0, 2.0)])
	wall(Vector2(1.5, -2.2), Vector2(5.5, -2.2), 0, paint, brick)
	wall(Vector2(5.5, -2.2), Vector2(5.5, 0), 0, paint, brick)
	door_mat(0, 0, -0.65, 0, DARK)
	_mailboxes(2.7, 0, -2.12, 0, teal)
	bicycle(4.4, 0, -2.1, 0, RED)
	plant(5.1, 0, -0.45, 1.3, YELLOW)
	ceiling_light(3.5, CEILING, -1.1, 0.8)

	# Two galleries with front doors.
	var doors: PackedColorArray = [Color("d2553f"), Color("e3a83c")]
	for level: int in [1, 2]:
		var y := STOREY * level
		slab(1.5, -2.2, 12, 0, y, &"concrete")
		wall(Vector2(-1.5, -5.9), Vector2(-1.5, 0), y, brick, paint)
		wall(Vector2(1.5, -5.9), Vector2(1.5, 0), y, paint, brick, [gap(4.85, 1.4)])
		wall(Vector2(1.5, 0), Vector2(12, 0), y, brick, CREAM, [], 1.05, PhysicsLayers.PROPS)
		_barrier(Vector3(1.5, y, 0), Vector3(12, y, 0))
		pen = Transform3D.IDENTITY
		_block(6.75, y + 1.05, 0, 10.6, 0.07, 0.24, WHITE)
		for i in 4:
			_block(1.9 + i * 3.3, y + 1.1, 0, 0.1, CEILING - 1.1, 0.1, WHITE)
		wall(Vector2(12, -2.2), Vector2(12, 0), y, CREAM, brick)
		ceiling_light(4.0, y + CEILING, -1.1, 0.7)
		ceiling_light(9.5, y + CEILING, -1.1, 0.7)
	wall(Vector2(1.5, -2.2), Vector2(12, -2.2), STOREY, brick, brick, [
			closed_door(2.7, doors[0]), blind(4.6, 1.5), closed_door(6.9, doors[1]), blind(8.9, 1.5)])
	wall(Vector2(1.5, -2.2), Vector2(12, -2.2), TOP, brick, WHITE, [
			door(2.7), window(5.4, 1.5, 1.1), window(8.7, 1.5)])
	door_mat(4.2, STOREY, -1.8, 0)
	door_mat(8.4, STOREY, -1.8, 0, teal)
	door_mat(4.2, TOP, -1.8, 0, BLUE)
	plant(11.5, STOREY, -1.6, 1.2, RED)
	plant(5.2, TOP, -1.85, 0.9, teal)
	plant(11.5, TOP, -1.6, 1.4, YELLOW)
	bicycle(9.6, STOREY, -0.7, 0, BLUE)

	# The apartment on the second floor.
	var living := Color("bcd8d8")
	var sleep := Color("e7d3b5")
	slab(3, -10, 12, -2.2, TOP, &"planks")
	slab(1.5, -10, 12, 0, STOREY * 3.0, &"concrete")
	wall(Vector2(3, -10), Vector2(3, -2.2), TOP, brick, living)
	wall(Vector2(12, -10), Vector2(12, -6), TOP, living, brick, [window(1.8, 1.8)])
	wall(Vector2(12, -6), Vector2(12, -2.2), TOP, sleep, brick)
	wall(Vector2(3, -10), Vector2(12, -10), TOP, living, brick, [window(2.0, 1.8), window(6.6, 3.0, 0.5)])
	wall(Vector2(3, -4.6), Vector2(5.4, -4.6), TOP, WHITE, living, [door(1.2)])
	wall(Vector2(5.4, -4.6), Vector2(5.4, -2.2), TOP, WHITE, CREAM)
	wall(Vector2(8.4, -6), Vector2(8.4, -2.2), TOP, CREAM, sleep)
	wall(Vector2(8.4, -6), Vector2(12, -6), TOP, sleep, living, [door(1.1)])
	coat_rack(3.1, TOP, -3.4, 90, 1.0)
	mirror(5.32, TOP + 1.5, -3.4, -90, 0.5, 1.1)
	ceiling_light(4.2, TOP + CEILING, -3.4, 0.7)

	kitchen(5.5, TOP, -3.45, 90, 2.2, teal, OAK)
	fridge(8.0, TOP, -2.3, 180, STEEL)
	ceiling_light(7.0, TOP + CEILING, -3.6, 0.9)
	_aquarium(6.9, TOP, -9.9, 0)
	rug(4.8, TOP, -7.3, 90, 2.4, 2.2, Color("f0e2c2"), teal)
	tv_unit(3.1, TOP, -7.3, 90, 1.8, OAK)
	coffee_table(5.0, TOP, -7.3, 90, WALNUT)
	sofa(7.1, TOP, -7.3, -90, 2.2, Color("e08a4a"), teal)
	bookshelf(3.1, TOP, -9.2, 90, 1.3, 1.9, WALNUT, 81)
	dining_table(9.9, TOP, -8.2, 0, 1.6, OAK, teal)
	plant(11.5, TOP, -6.5, 1.5, RED)
	picture(11.0, TOP + 1.6, -6.09, 180, 0.6, 4)
	picture(3.09, TOP + 1.8, -7.3, 90, 0.7, 0)
	curtains(9.6, TOP, -9.92, 0, 3.0, teal)
	pendant(5.2, TOP, -6.6, Color("e08a4a"), 1.1)
	pendant(9.9, TOP, -8.2, teal, 1.0)

	bed(11.9, TOP, -4.1, -90, 1.5, OAK, teal)
	nightstand(11.9, TOP, -5.2, -90, OAK)
	wardrobe(8.5, TOP, -3.3, 90, 1.7, WHITE)
	rug(9.9, TOP, -2.75, 0, 1.6, 0.8, Color("f0e2c2"), RED)
	curtains(10.2, TOP, -2.28, 180, 1.5, RED)
	picture(11.91, TOP + 1.7, -4.1, -90, 0.6, 3)
	pendant(10.0, TOP, -4.2, WHITE, 0.9)


func _tolsma() -> void:
	var out := Color("d9c9a8")
	var paint := Color("dfe9e4")
	var orange := Color("d9803e")
	backdrop(Vector3(4, 0, -4), 7)
	_stairwell(Color("c8a072"), &"floor_tiles", paint, out, orange)
	var doors: PackedColorArray = [Color("4f86b5"), Color("6f9a52"), Color("8c5a86"), Color("c9523e"), Color("3f7a6b"), Color("3f7a6b")]
	for level in 3:
		var y := STOREY * level
		wall(Vector2(-1.5, -5.9), Vector2(-1.5, 0), y, out, paint, [closed_door(4.7, doors[level * 2])])
		if level < 2:
			wall(Vector2(1.5, -5.9), Vector2(1.5, 0), y, paint, out, [closed_door(4.7, doors[level * 2 + 1])])
			door_mat(1.1, y, -1.2, 90, DARK)
		door_mat(-1.1, y, -1.2, 90, DARK)
	_mailboxes(-1.42, 0, -2.95, 90, orange)
	plant(1.15, 0, -0.4, 1.1, orange)
	plant(-1.15, STOREY, -0.35, 1.0, BLUE)

	# The apartment on the second floor, with a balcony on the front.
	var living := Color("f3dfb9")
	var cook := Color("cfe0c6")
	var sleep := Color("c3cfe2")
	var blue := Color("41698f")
	slab(1.5, -5.2, 10, 0, TOP, &"planks", Color("e6cdb0"))
	slab(1.5, -9, 6, -5.2, TOP, &"floor_tiles")
	slab(6, -9, 10, -5.2, TOP, &"planks", Color("e6cdb0"))
	slab(1.5, -9, 10, 0, STOREY * 3.0, &"concrete")
	wall(Vector2(1.5, -9), Vector2(1.5, -5.2), TOP, out, cook)
	wall(Vector2(1.5, -5.2), Vector2(1.5, 0), TOP, paint, WHITE, [door(4.0)])
	wall(Vector2(1.5, 0), Vector2(3.6, 0), TOP, out, WHITE)
	wall(Vector2(3.6, 0), Vector2(10, 0), TOP, out, living, [door(1.6), window(4.4, 2.4, 0.6)])
	wall(Vector2(10, -9), Vector2(10, -5.2), TOP, sleep, out)
	wall(Vector2(10, -5.2), Vector2(10, 0), TOP, living, out)
	wall(Vector2(1.5, -9), Vector2(6, -9), TOP, cook, out)
	wall(Vector2(6, -9), Vector2(10, -9), TOP, sleep, out, [window(3.0, 1.5)])
	wall(Vector2(3.6, -2.8), Vector2(3.6, 0), TOP, WHITE, living)
	wall(Vector2(1.5, -2.8), Vector2(3.6, -2.8), TOP, WHITE, living, [gap(1.05, 1.4)])
	wall(Vector2(1.5, -5.2), Vector2(6, -5.2), TOP, living, cook, [gap(2.0, 2.4)])
	wall(Vector2(6, -5.2), Vector2(10, -5.2), TOP, living, sleep, [door(0.9)])
	wall(Vector2(6, -9), Vector2(6, -5.2), TOP, cook, sleep)
	coat_rack(2.6, TOP, -0.1, 180, 1.0)
	mirror(3.52, TOP + 1.5, -1.4, -90, 0.6, 1.2)
	ceiling_light(2.5, TOP + CEILING, -1.4, 0.7)

	tv_unit(9.9, TOP, -2.4, -90, 1.8, WHITE)
	rug(7.9, TOP, -2.4, 90, 2.6, 2.0, Color("e8ddc4"), blue)
	coffee_table(8.2, TOP, -2.4, 0, PINE, true)
	sofa(6.0, TOP, -2.4, 90, 2.2, blue, orange)
	bookshelf(3.7, TOP, -1.6, 90, 1.8, 1.9, PINE, 91)
	plant(9.5, TOP, -0.5, 1.5, orange)
	floor_lamp(6.2, TOP, -3.9, orange)
	picture(9.0, TOP + 1.7, -5.11, 0, 0.7, 4)
	sofa(8.7, TOP, -5.1, 0, 0.95, orange, blue)
	curtains(8.0, TOP, -0.07, 180, 2.4, blue)
	pendant(6.8, TOP, -2.6, orange, 1.1)

	kitchen(3.95, TOP, -8.92, 0, 3.0, PINE, WHITE, false, Color("8fb5c9"))
	fridge(1.95, TOP, -8.9, 0, blue)
	dining_table(3.9, TOP, -6.5, 0, 1.6, PINE, blue)
	wall_clock(5.92, TOP + 1.9, -7.0, -90, orange)
	pendant(3.9, TOP, -6.5, blue, 1.0)

	bed(9.9, TOP, -7.0, -90, 1.6, PINE, orange)
	nightstand(9.9, TOP, -5.8, -90, PINE)
	wardrobe(7.0, TOP, -8.9, 0, 1.7, WHITE)
	rug(7.3, TOP, -6.9, 90, 1.6, 1.0, CREAM, blue)
	picture(9.91, TOP + 1.7, -7.0, -90, 0.6, 0)
	curtains(9.0, TOP, -8.92, 0, 1.5, orange)
	pendant(7.8, TOP, -7.0, WHITE, 0.9)

	slab(4, 0, 9.2, 2.1, TOP, &"concrete")
	for side: Array in [[Vector3(4.05, TOP, 2.02), Vector3(9.15, TOP, 2.02)], [Vector3(4.05, TOP, 0.1), Vector3(4.05, TOP, 2.02)],
			[Vector3(9.15, TOP, 0.1), Vector3(9.15, TOP, 2.02)]]:
		var from: Vector3 = side[0]
		var to: Vector3 = side[1]
		railing(from, to, DARK, WHITE)
		_barrier(from, to)
	chair(7.6, TOP, 0.35, 0, WHITE, orange)
	chair(8.8, TOP, 1.1, -90, WHITE, blue)
	_place(7.6, TOP, 1.4, 0)
	cylinder(Vector3(0, 0.0, 0), 0.03, 0.66, DARK, -1.0, 8)
	cylinder(Vector3(0, 0.66, 0), 0.3, 0.03, WHITE, -1.0, 18)
	mug(Vector3(0.1, 0.69, 0), orange)
	_solid(0, 0, 0.5, 0.5, 0.7)
	plant(4.45, TOP, 1.65, 1.0, orange)


## The discount supermarket below Wouter: goods in their cartons, pallets on the floor, odd offers in the middle.
func _supermarket() -> void:
	var out := Color("a9654c")
	var paint := Color("f3f1ea")
	var slate := Color("4f5d6b")
	var sand := Color("d8cdb4")
	var offer := Color("b8483a")
	backdrop(Vector3(1, 0, -7.5), 8)
	slab(-7, -15, 9, 0, 0, &"floor_tiles")
	slab(-7, -15, 9, 0, SHOP_CEILING + STOREY - CEILING, &"concrete")
	wall(Vector2(-7, 0), Vector2(9, 0), 0, out, paint, [window(3.0, 4.4, 0.7, 2.6), closed_door(7.0, slate, true),
			window(11.6, 5.2, 0.7, 2.6)], SHOP_CEILING)
	wall(Vector2(-7, -15), Vector2(9, -15), 0, paint, out, [], SHOP_CEILING)
	wall(Vector2(-7, -15), Vector2(-7, 0), 0, out, sand, [], SHOP_CEILING)
	wall(Vector2(9, -15), Vector2(9, 0), 0, sand, out, [], SHOP_CEILING)
	door_mat(0, 0, -0.7, 0, DARK)
	_place(0, 0, -0.08, 180)
	label("SHOP_SIGN_BYE", Vector3(0, 2.5, 0), 0.26, slate)

	# Two checkouts with a long belt. The customer of the first one stands on the shop side.
	_checkout(4.6, -2.0, 180, 1, true, slate)
	_checkout(4.6, -5.6, 180, 2, false, slate)
	_hanging_sign("SHOP_SIGN_COUNTER", 4.6, -2.4, 180, slate)
	basket_stack(1.7, 0, -0.6)
	plant(8.5, 0, -0.5, 1.5, slate)
	_packing_table(-4.0, -0.1, 180, 3.6)
	_hanging_sign("SHOP_SIGN_PACKING", -4.0, -0.9, 0, slate)
	flower_stand(-1.45, 0, -0.35, 180)

	fruit_stand(-6.9, 0, -4.4, 90, 3.6)
	_hanging_sign("SHOP_SIGN_FRUIT", -5.3, -4.4, 90, slate)
	_pallet(-6.3, -7.1, 90, 2, 11)
	bread_rack(-6.9, 0, -9.6, 90, 3.2)
	_hanging_sign("SHOP_SIGN_BREAD", -5.6, -9.6, 90, slate)
	_pallet(-6.4, -12.2, 90, 3, 12)
	_pallet(-6.4, -13.6, 90, 2, 13)

	# Two rows of shelves with the offers between them.
	var rows: PackedFloat32Array = [-2.9, 4.4]
	for i in rows.size():
		_carton_shelf(rows[i], -10.0, -90, 4.8, i * 2 + 1)
		_carton_shelf(rows[i], -10.0, 90, 4.8, i * 2 + 2)
		for end: float in [-7.575, -12.425]:
			_place(rows[i], 0, end, 0)
			_block(0, 0, 0, 0.94, 1.5, 0.05, slate, 0.0)
	_pallet(-2.9, -7.1, 0, 3, 14)
	for i in 5:
		_offer_bin(0.75, -8.15 - i * 0.95, i, offer)
	_hanging_sign("SHOP_SIGN_OFFERS", 0.75, -10.05, 90, offer)
	_hanging_sign("SHOP_SIGN_OFFERS", 0.75, -7.6, 0, offer)
	_pallet(6.65, -8.7, 90, 3, 15)
	_pallet(6.65, -10.0, 90, 2, 16)
	_carton_shelf(8.9, -7.6, -90, 5.4, 7, 1.9)

	# Drinks stay on their pallets, the cold goods stand along the back wall.
	var drinks: PackedColorArray = [Color("5e9c8f"), Color("c7a24a"), Color("8a5a86")]
	for i in 3:
		_drinks_pallet(8.4, -11.3 - i * 1.3, -90, 3 - i % 2, drinks[i])
	_hanging_sign("SHOP_SIGN_DRINKS", 7.4, -12.6, 90, slate)
	fridge_wall(1.0, 0, -14.9, 0, 12.0)
	_hanging_sign("SHOP_SIGN_DAIRY", 1.0, -13.6, 0, slate)
	for spot: Vector2 in [Vector2(-4.4, -3), Vector2(0.6, -3.4), Vector2(5.5, -3.8), Vector2(-4.4, -8.6), Vector2(0.6, -7.0), Vector2(5.5, -8.6), Vector2(-2, -13), Vector2(4, -13)]:
		_place(spot.x, SHOP_CEILING, spot.y, 0)
		_block(0, -0.05, 0, 1.8, 0.05, 0.34, WHITE, 0.0)
		box(Vector3(0, -0.062, 0), Vector3(1.7, 0.02, 0.26), Color("fffdf4"), 0.0, GLOW)
		light(Vector3(0, -0.5, 0), Color("fff1dc"), 0.85, 7.0)


func _hanging_sign(key: String, x: float, z: float, yaw: float, color: Color) -> void:
	_place(x, 2.45, z, yaw)
	_block(0, 0, 0, 2.5, 0.42, 0.05, color)
	for side: float in [-1.0, 1.0]:
		_rod(Vector3(side * 1.1, 0.4, 0), Vector3(side * 1.1, SHOP_CEILING - 2.45, 0), 0.01, DARK)
	label(key, Vector3(0, 0.2, 0.03), 0.26, WHITE)
	pen = pen * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	label(key, Vector3(0, 0.2, 0.03), 0.26, WHITE)


## Open carton that stands on `at`, with the goods sticking out by `fill`.
func _carton(at: Vector3, size: Vector3, goods: Color, fill: float = 0.04) -> void:
	_block(at.x, at.y, at.z, size.x, size.y, size.z, CARTON, 0.0)
	_block(at.x, at.y + size.y, at.z, size.x - 0.05, fill, size.z - 0.05, goods, 0.0)
	_block(at.x, at.y + size.y * 0.25, at.z + size.z * 0.5, size.x * 0.55, size.y * 0.5, 0.006, goods.lightened(0.35), 0.0)


func _pallet_base() -> void:
	for i in 3:
		_block(-0.52 + i * 0.52, 0, 0, 0.12, 0.1, 0.8, PINE, 0.0)
	_block(0, 0.1, 0, 1.2, 0.04, 0.8, PINE, 0.0)


## Pallet of 1.2 by 0.8 m around the pen, with layers of cartons.
func _pallet(x: float, z: float, yaw: float, layers: int, seed_value: int) -> void:
	_place(x, 0, z, yaw)
	_pallet_base()
	var random := RandomNumberGenerator.new()
	random.seed = seed_value
	for layer in layers:
		var color := _random_color(random)
		for i in 4:
			_carton(Vector3(-0.3 + (i % 2) * 0.6, 0.14 + layer * 0.32, -0.2 + (i >> 1) * 0.4), Vector3(0.57, 0.3, 0.37), color)
	_solid(0, 0, 1.2, 0.8, 0.24 + layers * 0.32)


## Pallet with packs of bottles.
func _drinks_pallet(x: float, z: float, yaw: float, layers: int, color: Color) -> void:
	_place(x, 0, z, yaw)
	_pallet_base()
	for layer in layers:
		var base := 0.14 + layer * 0.33
		for i in 6:
			var at := Vector3(-0.4 + (i % 3) * 0.4, base, -0.2 + floorf(i / 3.0) * 0.4)
			_block(at.x, at.y, at.z, 0.37, 0.26, 0.36, color, 0.02)
			_block(at.x, at.y + 0.08, at.z, 0.376, 0.09, 0.366, WHITE, 0.0)
			if layer == layers - 1:
				for cap in 6:
					cylinder(at + Vector3(-0.12 + (cap % 3) * 0.12, 0.26, -0.09 + floorf(cap / 3.0) * 0.18), 0.045, 0.07, color.lightened(0.25), 0.018, 6)
		if layer < layers - 1:
			_block(0, base + 0.29, 0, 1.2, 0.02, 0.8, CARTON, 0.0)
	_solid(0, 0, 1.2, 0.8, 0.24 + layers * 0.33)


## Plain shelf with the goods in their cartons on the +Z side.
func _carton_shelf(x: float, z: float, yaw: float, width: float, seed_value: int, height: float = 1.5) -> void:
	_place(x, 0, z, yaw)
	var random := RandomNumberGenerator.new()
	random.seed = seed_value
	_block(0, 0, 0.02, width, height, 0.04, WHITE, 0.0)
	var posts := roundi(width / 1.2)
	for i in posts + 1:
		_block(-width * 0.5 + width * i / posts, 0, 0.42, 0.04, height, 0.04, STEEL, 0.0)
	var levels := roundi((height - 0.1) / 0.36)
	var step := (height - 0.1) / levels
	var count := roundi(width / 0.6)
	var part := width / count
	for level in levels:
		var base := 0.1 + level * step
		_block(0, base, 0.23, width, 0.03, 0.42, STEEL, 0.0)
		_block(0, base - 0.03, 0.445, width, 0.05, 0.01, WHITE, 0.0)
		for i in count:
			_carton(Vector3(-width * 0.5 + part * (i + 0.5), base + 0.03, 0.23), Vector3(part - 0.06, 0.13, 0.36), _random_color(random), 0.1)
	_solid(0, 0.22, width, 0.46, height)


## Checkout with a long belt on the +Z side. The cashier sits behind the scanner, at the back of the pen.
func _checkout(x: float, z: float, yaw: float, number: int, is_open: bool, color: Color) -> void:
	_place(x, 0, z, yaw)
	_block(-0.4, 0, 0.35, 4.4, 0.84, 0.7, color, 0.02)
	_block(-0.4, 0.84, 0.35, 4.46, 0.05, 0.76, STEEL, 0.015)
	_block(-1.45, 0.89, 0.38, 2.2, 0.012, 0.5, DARK, 0.0)
	box(Vector3(0, 0.897, 0.38), Vector3(0.46, 0.014, 0.42), Color("bfe3d8"), 0.0, GLOW if is_open else PLAIN)
	_block(1.05, 0.89, 0.38, 1.4, 0.012, 0.56, STEEL.darkened(0.2), 0.0)
	_block(1.78, 0.89, 0.38, 0.04, 0.09, 0.6, STEEL, 0.0)
	_block(-0.4, 0.89, 0.72, 4.4, 0.07, 0.03, STEEL, 0.0)
	_block(0.5, 0.89, 0.14, 0.08, 0.2, 0.08, DARK, 0.0)
	var tilt := Basis(Vector3.RIGHT, 0.2)
	box(Vector3(0.5, 1.2, 0.14), Vector3(0.36, 0.28, 0.04), DARK, 0.015, PLAIN, [], tilt)
	box(Vector3(0.5, 1.2, 0.113), Vector3(0.31, 0.23, 0.01), Color("a6e0c0") if is_open else DARK.lightened(0.1), 0.0,
			GLOW if is_open else PLAIN, [], tilt)
	_block(0.75, 0.89, 0.6, 0.1, 0.12, 0.16, DARK, 0.01)
	_rod(Vector3(1.7, 0.89, 0.1), Vector3(1.7, 2.0, 0.1), 0.02, STEEL)
	box(Vector3(1.7, 2.14, 0.1), Vector3(0.3, 0.3, 0.3), Color("8ad79a") if is_open else DARK, 0.02, GLOW if is_open else PLAIN)
	label(str(number), Vector3(1.7, 2.14, 0.26), 0.22, DARK if is_open else WHITE)
	if is_open:
		for i in 3:
			_block(-0.6 - i * 0.62, 0.9, 0.38, 0.04, 0.05, 0.42, RED, 0.0)
		_carton(Vector3(-0.9, 0.9, 0.38), Vector3(0.3, 0.14, 0.22), YELLOW)
		cylinder(Vector3(-1.5, 0.9, 0.3), 0.045, 0.22, LEAF, 0.02, 8)
		box(Vector3(-1.55, 0.96, 0.5), Vector3(0.3, 0.1, 0.12), Color("d59a55"), 0.045)
		_block(-2.15, 0.9, 0.38, 0.2, 0.14, 0.12, BLUE, 0.01)
	else:
		_block(-1.4, 0.9, 0.38, 0.7, 0.26, 0.03, WHITE, 0.0)
		label("SHOP_SIGN_CLOSED", Vector3(-1.4, 1.03, 0.4), 0.12, DARK)
		cylinder(Vector3(0, 0, -0.65), 0.2, 0.04, DARK, -1.0, 10)
		cylinder(Vector3(0, 0.04, -0.65), 0.03, 0.46, STEEL, -1.0, 8)
		cylinder(Vector3(0, 0.5, -0.65), 0.19, 0.07, DARK, -1.0, 12)
		_solid(0, -0.65, 0.4, 0.4, 0.57)
	_solid(-0.4, 0.36, 4.46, 0.76, 1.0)


func _packing_table(x: float, z: float, yaw: float, width: float) -> void:
	_place(x, 0, z, yaw)
	_block(0, 0.86, 0.3, width, 0.05, 0.56, STEEL, 0.01)
	_block(0, 0.3, 0.3, width - 0.1, 0.03, 0.5, STEEL.darkened(0.12), 0.0)
	for corner in CORNERS:
		_block(corner.x * (width * 0.5 - 0.05), 0, 0.3 + corner.y * 0.23, 0.04, 0.86, 0.04, STEEL, 0.0)
	_block(-width * 0.3, 0.91, 0.3, 0.44, 0.24, 0.32, CARTON, 0.0)
	_block(-width * 0.3, 1.15, 0.3, 0.38, 0.004, 0.26, DARK, 0.0)
	_block(width * 0.1, 0.33, 0.3, 0.5, 0.3, 0.36, CARTON, 0.0)
	_block(width * 0.32, 0.91, 0.28, 0.3, 0.36, 0.16, Color("c9ad82"), 0.01)
	_solid(0, 0.3, width, 0.58, 0.95)


## Wire bin of 1.0 by 0.9 m around the pen with one kind of offer: gnomes, drills, ski socks, boots or bird houses.
func _offer_bin(x: float, z: float, kind: int, accent: Color) -> void:
	_place(x, 0, z, 0)
	for corner in CORNERS:
		_block(corner.x * 0.48, 0, corner.y * 0.43, 0.04, 0.8, 0.04, STEEL, 0.0)
	_block(0, 0.45, 0, 0.98, 0.03, 0.88, STEEL.darkened(0.1), 0.0)
	for bar in 3:
		for side: float in [-1.0, 1.0]:
			_block(side * 0.48, 0.55 + bar * 0.11, 0, 0.02, 0.02, 0.88, STEEL, 0.0)
			_block(0, 0.55 + bar * 0.11, side * 0.43, 0.98, 0.02, 0.02, STEEL, 0.0)
	_rod(Vector3(0, 0.48, 0.43), Vector3(0, 1.3, 0.43), 0.012, STEEL)
	_block(0, 1.3, 0.43, 0.012, 0.26, 0.36, WHITE, 0.0)
	_block(0, 1.5, 0.43, 0.016, 0.06, 0.36, accent, 0.0)
	for i in 4:
		var at := Vector3(-0.23 + (i % 2) * 0.46, 0.48, -0.2 + (i >> 1) * 0.36)
		match kind:
			0:
				_gnome(at, [BLUE, LEAF_DARK, Color("8a5a86"), YELLOW][i])
			1:
				_block(at.x, at.y, at.z, 0.4, 0.11, 0.3, Color("2f6d5e"), 0.015)
				_block(at.x, at.y + 0.11, at.z, 0.12, 0.03, 0.04, DARK, 0.0)
				if i == 1:
					_block(at.x, at.y + 0.2, at.z, 0.2, 0.07, 0.07, Color("2f6d5e"), 0.015)
					_rod(Vector3(at.x + 0.1, at.y + 0.235, at.z), Vector3(at.x + 0.2, at.y + 0.235, at.z), 0.022, DARK)
					_block(at.x - 0.06, at.y + 0.11, at.z, 0.05, 0.1, 0.06, DARK, 0.01)
			2:
				for pair in 3:
					var color: Color = [RED, BLUE, LEAF, YELLOW, PINK][(i + pair) % 5]
					_block(at.x, at.y + pair * 0.05, at.z, 0.32, 0.05, 0.13, color, 0.015)
					for stripe in 2:
						_block(at.x - 0.08 + stripe * 0.12, at.y + pair * 0.05, at.z, 0.03, 0.052, 0.134, WHITE, 0.0)
			3:
				var rubber: Color = [YELLOW, LEAF_DARK, RED, BLUE][i]
				for side: float in [-1.0, 1.0]:
					cylinder(at + Vector3(side * 0.07, 0, -0.04), 0.05, 0.3, rubber, 0.058, 8)
					_block(at.x + side * 0.07, at.y, at.z + 0.03, 0.1, 0.07, 0.2, rubber, 0.02)
			4:
				_block(at.x, at.y, at.z, 0.2, 0.2, 0.18, PINE, 0.0)
				for side: float in [-1.0, 1.0]:
					box(Vector3(at.x, at.y + 0.26, at.z + side * 0.065), Vector3(0.24, 0.02, 0.19), RED.darkened(0.1), 0.0, PLAIN, [],
							Basis(Vector3.RIGHT, side * 0.75))
					_block(at.x + side * 0.101, at.y + 0.1, at.z, 0.004, 0.06, 0.06, DARK, 0.0)
	_solid(0, 0, 1.0, 0.9, 0.86)


func _gnome(at: Vector3, coat: Color) -> void:
	cylinder(at, 0.08, 0.17, coat, 0.055, 8)
	ball(at + Vector3(0, 0.21, 0), Vector3(0.055, 0.055, 0.055), Color("e8b48c"), 8, 6)
	ball(at + Vector3(0, 0.17, 0.04), Vector3(0.05, 0.06, 0.03), WHITE, 8, 5)
	cylinder(at + Vector3(0, 0.24, 0), 0.06, 0.17, RED, 0.004, 8)
