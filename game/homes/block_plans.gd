class_name BlockPlans
extends HomeFurniture
## Buildings with more floors: two apartment blocks and the supermarket.

const TOP: float = STOREY * 2.0
const SHOP_CEILING: float = 3.4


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


func _supermarket() -> void:
	var out := Color("a9654c")
	var paint := Color("f6f0e0")
	var green := Color("6fa055")
	backdrop(Vector3(1, 0, -7.5), 8)
	slab(-7, -15, 9, 0, 0, &"floor_tiles")
	slab(-7, -15, 9, 0, SHOP_CEILING + STOREY - CEILING, &"concrete")
	wall(Vector2(-7, 0), Vector2(9, 0), 0, out, paint, [window(3.0, 4.4, 0.7, 2.6), closed_door(7.0, green, true),
			window(11.6, 5.2, 0.7, 2.6)], SHOP_CEILING)
	wall(Vector2(-7, -15), Vector2(9, -15), 0, paint, out, [], SHOP_CEILING)
	wall(Vector2(-7, -15), Vector2(-7, 0), 0, out, green.lightened(0.45), [], SHOP_CEILING)
	wall(Vector2(9, -15), Vector2(9, 0), 0, paint, out, [], SHOP_CEILING)
	door_mat(0, 0, -0.7, 0, DARK)

	# Counter near the door. The customer stands on the shop side.
	checkout(4.6, 0, -2.0, 180)
	_hanging_sign("SHOP_SIGN_COUNTER", 4.6, -2.4, 180, RED)
	basket_stack(1.7, 0, -0.6)
	flower_stand(-3.6, 0, -0.35, 180)
	plant(8.5, 0, -0.5, 1.5, green)

	fruit_stand(-6.9, 0, -4.4, 90, 3.6)
	fruit_stand(-3.6, 0, -3.1, 180, 2.4, 3)
	_hanging_sign("SHOP_SIGN_FRUIT", -5.3, -4.4, 90, green)
	bread_rack(-6.9, 0, -9.6, 90, 3.2)
	_hanging_sign("SHOP_SIGN_BREAD", -5.6, -9.6, 90, Color("b9773a"))
	for i in 3:
		var x := -2.9 + i * 3.3
		shop_shelf(x, 0, -8.6, -90, 5.0, i * 2)
		shop_shelf(x, 0, -8.6, 90, 5.0, i * 2 + 1)
		_place(x, 0, -6.02, 0)
		_block(0, 0, 0, 0.9, 1.56, 0.06, green)
		_block(0, 0.9, 0.035, 0.6, 0.4, 0.01, YELLOW, 0.0)
		_place(x, 0, -11.18, 0)
		_block(0, 0, 0, 0.9, 1.56, 0.06, green)
	shop_shelf(8.9, 0, -8.0, -90, 6.4, 7, 1.9)
	fridge_wall(1.0, 0, -14.9, 0, 12.0)
	_hanging_sign("SHOP_SIGN_DAIRY", 1.0, -13.6, 0, BLUE)
	for spot: Vector2 in [Vector2(-4.4, -3), Vector2(0.6, -3), Vector2(5.5, -3), Vector2(-4.4, -8.6), Vector2(0.6, -8.6), Vector2(5.5, -8.6), Vector2(-2, -13), Vector2(4, -13)]:
		_place(spot.x, SHOP_CEILING, spot.y, 0)
		_block(0, -0.05, 0, 1.8, 0.05, 0.34, WHITE, 0.0)
		_block(0, -0.06, 0, 1.7, 0.02, 0.26, Color("fffbee"), 0.0)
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
