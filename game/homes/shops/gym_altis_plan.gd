extends GymKit
## Sports centre Altis: one big, bright sports hall. Cardio at the front windows, a court with a hoop in the
## middle, weights and mirrors at the back on the right, a boxing corner on the left.
## Meters from the entrance door, -Z goes into the hall. The machines come from gym_altis.json.

const HALF: float = 10.0
const DEPTH: float = 16.0
const TOP: float = 4.5
const SKY := Color("2f7fc1")
const PAINT := Color("f7f5ee")
const WOOD := Color("e9c98f")
const LINE := Color("fbfaf4")
const MAT := Color("3d78b8")
const INSIDE: float = 0.075


func build(household: StringName) -> void:
	var home: Dictionary = HomeManager.load_homes()[household]
	var texts: Dictionary = home.get("texts", {})
	var accent := Color(str(home["accent"]))
	_shell(accent)
	_court(accent)
	_reception(str(texts.get("desk", "")), str(texts.get("welcome", "")), accent)
	_changing(accent)
	_weights(str(texts.get("rule", "")), accent)
	_boxing()
	_wall_bars()
	pen = Transform3D.IDENTITY
	label(str(texts.get("hall", "")), Vector3(-5.5, 3.3, -DEPTH + INSIDE + 0.01), 0.5, SKY)
	machines(home["machines"], accent)
	_lamps()
	pen = Transform3D.IDENTITY


func _shell(accent: Color) -> void:
	var out := Color("c9c4b8")
	backdrop(Vector3(0, 0, -DEPTH * 0.5), 21)
	slab(-HALF, -DEPTH, HALF, 0, 0, &"planks", WOOD)
	slab(-HALF, -DEPTH, HALF, 0, TOP + STOREY - CEILING, &"concrete")
	wall(Vector2(-HALF, 0), Vector2(HALF, 0), 0, out, PAINT, [window(2.75, 4.5, 0.9, 3.2), window(6.2, 2.2, 0.9, 3.2),
			closed_door(HALF, SKY, true), window(15.0, 5.0, 0.9, 3.2)], TOP)
	wall(Vector2(-HALF, -DEPTH), Vector2(HALF, -DEPTH), 0, PAINT, out, [], TOP)
	var high: Array = [window(3.0, 3.4, 2.7, 3.9), window(8.0, 3.4, 2.7, 3.9), window(13.0, 3.4, 2.7, 3.9)]
	wall(Vector2(-HALF, -DEPTH), Vector2(-HALF, 0), 0, out, PAINT, high, TOP)
	wall(Vector2(HALF, -DEPTH), Vector2(HALF, 0), 0, PAINT, out, high, TOP)
	# Wooden boards along the walls, as in every sports hall, with a blue and an orange line above them.
	for side: float in [-1.0, 1.0]:
		panel(side * (HALF - INSIDE), 0, -DEPTH * 0.5, -side * 90.0, DEPTH, 1.5, &"planks", Color("d9b272"))
		_block(0, 1.5, 0.012, DEPTH, 0.14, 0.02, SKY, 0.0)
		_block(0, 1.66, 0.012, DEPTH, 0.05, 0.02, accent, 0.0)
	panel(0, 0, -DEPTH + INSIDE, 0, HALF * 2.0, 1.5, &"planks", Color("d9b272"))
	_block(0, 1.5, 0.012, HALF * 2.0, 0.14, 0.02, SKY, 0.0)
	_block(0, 1.66, 0.012, HALF * 2.0, 0.05, 0.02, accent, 0.0)
	door_mat(0, 0, -0.7, 0, SKY.darkened(0.3))
	# White trusses below the roof.
	for z: float in [-2.6, -6.2, -9.8, -13.4]:
		_place(0, TOP, z, 0)
		_block(0, -0.14, 0, HALF * 2.0, 0.14, 0.12, WHITE, 0.0)
		_block(0, -0.62, 0, HALF * 2.0, 0.08, 0.1, WHITE, 0.0)
		for i in 10:
			var from := Vector3(-HALF + i * 2.0, -0.56, 0)
			_rod(from, from + Vector3(1.0, 0.44, 0), 0.025, WHITE)
			_rod(from + Vector3(1.0, 0.44, 0), from + Vector3(2.0, 0, 0), 0.025, WHITE)


## Lines of a small court on the floor and a hoop on the back wall.
func _court(accent: Color) -> void:
	pen = Transform3D.IDENTITY
	var y := 0.006
	for x: float in [-2.6, 2.6]:
		box(Vector3(x, y, -10.1), Vector3(0.06, 0.004, 10.8), LINE)
	for z: float in [-4.7, -15.5]:
		box(Vector3(0, y, z), Vector3(5.26, 0.004, 0.06), LINE)
	for i in 32:
		var angle := TAU * i / 32.0
		box(Vector3(cos(angle) * 1.5, y, -8.6 + sin(angle) * 1.5), Vector3(0.31, 0.004, 0.06), accent, 0.0, PLAIN, [],
				Basis(Vector3.UP, -angle + PI * 0.5))
	for i in 17:
		var angle := PI * i / 16.0
		box(Vector3(cos(angle) * 2.2, y, -15.5 + sin(angle) * 2.2 + 1.2), Vector3(0.45, 0.004, 0.06), LINE, 0.0, PLAIN, [],
				Basis(Vector3.UP, -angle + PI * 0.5))
	_place(0, 0, -DEPTH + INSIDE, 0)
	_block(0, 2.85, 0.32, 1.8, 1.05, 0.04, WHITE, 0.01)
	_block(0, 3.0, 0.342, 0.6, 0.45, 0.004, accent, 0.0)
	_block(0, 3.03, 0.345, 0.52, 0.39, 0.004, WHITE, 0.0)
	_block(0, 3.2, 0.14, 0.12, 0.12, 0.3, IRON, 0.0)
	for i in 14:
		var angle := TAU * i / 14.0
		box(Vector3(cos(angle) * 0.23, 3.05, 0.6 + sin(angle) * 0.23), Vector3(0.11, 0.02, 0.02), accent, 0.0, PLAIN, [],
				Basis(Vector3.UP, -angle + PI * 0.5))
	ball(Vector3(1.9, 0.12, 1.3), Vector3(0.12, 0.12, 0.12), Color("d9742c"), 14, 9)


## Counter to the right of the door, with its front to the hall. Nothing is sold here.
func _reception(title: String, welcome: String, accent: Color) -> void:
	_place(4.6, 0, -2.3, 180)
	_block(0, 0, 0.35, 3.6, 1.0, 0.7, WHITE, 0.02)
	_block(0, 0.12, 0.702, 3.6, 0.62, 0.01, SKY, 0.0)
	_block(0, 0.02, 0.706, 3.6, 0.07, 0.01, accent, 0.0)
	_block(0, 1.0, 0.35, 3.7, 0.05, 0.8, PINE, 0.015)
	_solid(0, 0.35, 3.6, 0.7, 1.05)
	label(title, Vector3(0, 0.45, 0.71), 0.36, WHITE)
	# Screen, towels and a bell.
	box(Vector3(-1.1, 1.24, 0.3), Vector3(0.5, 0.32, 0.03), DARK, 0.012)
	_block(-1.1, 1.05, 0.3, 0.2, 0.04, 0.14, DARK, 0.0)
	for i in 4:
		_block(0.9 + (i % 2) * 0.36, 1.05 + (i >> 1) * 0.09, 0.3, 0.32, 0.085, 0.24, WHITE if i % 3 > 0 else SKY, 0.03)
	cylinder(Vector3(0.1, 1.05, 0.52), 0.05, 0.03, YELLOW, 0.02, 10)
	# A board hangs from the truss above it.
	_block(0, 2.5, 0.3, 3.6, 0.62, 0.05, SKY, 0.01)
	_block(0, 2.5, 0.3, 3.6, 0.05, 0.06, accent, 0.0)
	label(welcome, Vector3(0, 2.84, 0.33), 0.24, WHITE)
	for side: float in [-1.0, 1.0]:
		_rod(Vector3(side * 1.6, 3.12, 0.3), Vector3(side * 1.6, TOP - 0.6, 0.3), 0.012, WHITE)
	wall_clock(HALF - INSIDE, 2.1, -1.0, -90, SKY)
	plant(1.6, 0, -0.5, 1.5, SKY)
	plant(9.4, 0, -0.55, 1.7, WHITE)
	water_cooler(HALF - INSIDE, 0, -8.6, -90)


## Lockers and a bench along the right wall.
func _changing(accent: Color) -> void:
	lockers(HALF - INSIDE, 0, -5.4, -90, 8, SKY)
	seat_bench(8.4, 0, -5.4, 90, 2.6, PINE)
	_place(8.4, 0, -5.4, 0)
	ball(Vector3(0.1, 0.55, -0.7), Vector3(0.2, 0.13, 0.32), accent, 10, 6)


func _weights(rule: String, accent: Color) -> void:
	rubber_mat(6.3, 0, -13.05, 7.0, 5.7)
	wall_mirror(6.3, 0.1, -DEPTH + INSIDE, 0, 7.0, 2.4)
	dumbbell_rack(5.65, 0, -DEPTH + INSIDE + 0.03, 0, 3.0, accent)
	plate_tree(9.2, 0, -12.4, accent)
	kettlebells(8.3, 0, -15.3, 4, accent)
	_place(HALF - INSIDE, 0, -12.6, -90)
	_block(0, 2.0, 0.02, 3.4, 0.5, 0.03, WHITE, 0.01)
	label(rule, Vector3(0, 2.25, 0.045), 0.2, SKY)


func _boxing() -> void:
	rubber_mat(-6.5, 0, -12.8, 4.4, 4.4, MAT)
	# Thick mats against the back wall and a few balls.
	_place(-8.6, 0, -15.2, 0)
	for i in 3:
		_block(0, i * 0.2, 0, 2.2, 0.19, 1.3, MAT if i != 1 else MAT.lightened(0.2), 0.03)
	_solid(0, 0, 2.2, 1.3, 0.6)
	gym_ball(-4.6, 0, -15.3, 0.34, Color("e8623c"))
	gym_ball(-3.7, 0, -15.4, 0.28, SKY)


## Climbing frame against the left wall.
func _wall_bars() -> void:
	_place(-HALF + INSIDE, 0, -7.6, 90)
	for i in 4:
		_block(-1.8 + i * 1.2, 0, 0.07, 0.07, 2.6, 0.12, PINE, 0.01)
	for i in 12:
		_rod(Vector3(-1.8, 0.2 + i * 0.2, 0.1), Vector3(1.8, 0.2 + i * 0.2, 0.1), 0.018, OAK)
	_solid(0, 0.08, 3.7, 0.18, 2.6)


func _lamps() -> void:
	for z: float in [-2.6, -6.2, -9.8, -13.4]:
		for x: float in [-5.0, 5.0]:
			_place(x, TOP - 0.66, z, 0)
			_block(0, -0.06, 0, 2.6, 0.06, 0.3, WHITE, 0.0)
			box(Vector3(0, -0.07, 0), Vector3(2.5, 0.02, 0.22), Color("fffbe8"), 0.0, GLOW)
	for z: float in [-3.2, -8.0, -12.8]:
		for x: float in [-5.0, 5.0]:
			pen = Transform3D.IDENTITY
			light(Vector3(x, TOP - 1.0, z), Color("fff6e0"), 1.25, 10.0)
