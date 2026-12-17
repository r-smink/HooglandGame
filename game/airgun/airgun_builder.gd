class_name AirgunBuilder
extends RefCounted
## Models the air rifle, the rat, the tin can, the crate and the straw. The front is -Z. Sounds are made here too.

const WOOD := Color("8a5a34")
const WOOD_DARK := Color("6b4427")
const STEEL := Color("4a4f57")
const STEEL_DARK := Color("2c3036")
const GLASS := Color("5b7c98")
const RUBBER := Color("26262a")
const FUR := Color("8a7562")
const FUR_LIGHT := Color("b3a08c")
const PINK := Color("e0a09a")
const BLACK := Color("17171a")
const WHITE := Color("f6f4ee")
const TIN := Color("c9ced3")
const LABEL := Color("c8402f")
const LABEL_BAND := Color("f2d16b")
const PLANK := Color("b98d5a")
const PLANK_DARK := Color("98713f")
const STRAW: Array[Color] = [Color("d9b858"), Color("c9a243"), Color("e6cd7a"), Color("b8913a")]

## Places of the hands on the rifle. Its origin is the grip.
const LEFT_HAND := Vector3(0, 0.015, -0.27)
const RIGHT_HAND := Vector3(0, -0.02, 0.035)
const MUZZLE := Vector3(0, 0.075, -0.78)
## Distance from the grip to the end of the stock.
const STOCK_LENGTH: float = 0.34

const HEAD_PIVOT := Vector3(0, 0.082, -0.085)
const TAIL_PIVOT := Vector3(0, 0.06, 0.12)
const CAN_HEIGHT: float = 0.13
const CRATE_SIZE: float = 0.62


static func build_meshes(material: Material) -> Dictionary[String, ArrayMesh]:
	return {
		"air_rifle": _rifle().commit(material), "rat_body": _rat_body().commit(material),
		"rat_head": _rat_head().commit(material), "rat_tail": _rat_tail().commit(material),
		"rat_leg": _rat_leg().commit(material), "can": _can().commit(material),
		"crate": _crate().commit(material), "straw": _straw().commit(material),
	}


static func _rifle() -> PropPart:
	var part := PropPart.new()
	var stock: Array[PackedVector3Array] = []
	# Sections of the stock: z, lower y, upper y, half width.
	for at: Vector4 in [Vector4(0.33, -0.105, 0.035, 0.019), Vector4(0.2, -0.075, 0.04, 0.02),
			Vector4(0.1, -0.035, 0.045, 0.017), Vector4(0.02, -0.01, 0.055, 0.02), Vector4(-0.1, 0.0, 0.06, 0.022),
			Vector4(-0.32, 0.015, 0.06, 0.02), Vector4(-0.36, 0.03, 0.058, 0.012)]:
		stock.append(PropPart.arc(Vector3(0, (at.y + at.z) * 0.5, at.x), Vector3(at.w, 0, 0),
				Vector3(0, (at.z - at.y) * 0.5, 0), 0.0, TAU, 10))
	_skin(part, stock, WOOD)
	part.box(Vector3(0, -0.035, 0.335), Vector3(0.04, 0.145, 0.02), RUBBER, 0.006)
	part.pipe([Vector3(0, 0.01, 0.015), Vector3(0, -0.05, 0.04), Vector3(0, -0.085, 0.055)], 0.019, WOOD_DARK, WOOD_DARK, 8)
	part.shine = PropPart.METAL
	part.pipe([Vector3(0, 0.075, 0.1), Vector3(0, 0.075, -0.24)], 0.019, STEEL, STEEL_DARK, 10)
	part.pipe([Vector3(0, 0.075, -0.24), Vector3(0, 0.075, -0.72)], 0.0095, STEEL, STEEL_DARK, 8)
	part.pipe([Vector3(0, 0.075, -0.68), MUZZLE], 0.015, STEEL_DARK, BLACK, 10)
	part.box(Vector3(0, 0.1, -0.7), Vector3(0.004, 0.025, 0.012), STEEL_DARK)
	part.pipe(PropPart.arc(Vector3(0, -0.005, -0.045), Vector3(0, 0, 0.045), Vector3(0, -0.04, 0), 0.0, PI, 8),
			0.004, STEEL_DARK)
	part.pipe([Vector3(0, 0.0, -0.035), Vector3(0, -0.03, -0.045)], 0.004, STEEL)
	# The scope.
	part.pipe([Vector3(0, 0.125, 0.1), Vector3(0, 0.125, -0.12)], 0.013, STEEL_DARK, BLACK, 10)
	part.pipe([Vector3(0, 0.125, -0.1), Vector3(0, 0.125, -0.17)], 0.02, STEEL_DARK, GLASS, 10)
	part.pipe([Vector3(0, 0.125, 0.07), Vector3(0, 0.125, 0.12)], 0.018, STEEL_DARK, BLACK, 10)
	for z: float in [0.03, -0.07]:
		part.box(Vector3(0, 0.103, z), Vector3(0.014, 0.03, 0.02), STEEL_DARK)
	return part


## Connects rings of points along Z.
static func _skin(part: PropPart, rings: Array[PackedVector3Array], color: Color) -> void:
	var colors: Array[PackedColorArray] = [[color, color], [color, color]]
	for i in rings.size() - 1:
		for side in rings[0].size() - 1:
			var grid: Array[PackedVector3Array] = [
				[rings[i][side], rings[i][side + 1]], [rings[i + 1][side], rings[i + 1][side + 1]]]
			var middle := (rings[i][0] + rings[i][5]) * 0.5
			part.sheet(grid, colors, (rings[i][side] + rings[i][side + 1]) * 0.5 - middle)


static func _rat_body() -> PropPart:
	var part := PropPart.new()
	part.ellipsoid(Vector3(0, 0.075, 0.015), Vector3(0.046, 0.05, 0.105), FUR, Basis.IDENTITY, 14, 10)
	part.ellipsoid(Vector3(0, 0.08, 0.06), Vector3(0.052, 0.056, 0.066), FUR, Basis.IDENTITY, 14, 10)
	part.ellipsoid(Vector3(0, 0.06, 0.02), Vector3(0.037, 0.042, 0.09), FUR_LIGHT, Basis.IDENTITY, 12, 8)
	return part


static func _rat_head() -> PropPart:
	var part := PropPart.new()
	part.ellipsoid(Vector3(0, 0.006, -0.03), Vector3(0.035, 0.034, 0.05), FUR, Basis.IDENTITY, 14, 10)
	part.ellipsoid(Vector3(0, -0.006, -0.066), Vector3(0.019, 0.018, 0.03), FUR_LIGHT, Basis.IDENTITY, 10, 8)
	part.ellipsoid(Vector3(0, -0.001, -0.096), Vector3(0.008, 0.007, 0.007), PINK, Basis.IDENTITY, 8, 6)
	part.box(Vector3(0, -0.026, -0.083), Vector3(0.011, 0.014, 0.004), WHITE)
	for side: float in [-1.0, 1.0]:
		var turned := Basis(Vector3.UP, side * -0.35)
		part.ellipsoid(Vector3(side * 0.031, 0.043, -0.006), Vector3(0.023, 0.025, 0.006), FUR, turned, 10, 8)
		part.ellipsoid(Vector3(side * 0.031, 0.043, -0.0105), Vector3(0.016, 0.018, 0.005), PINK, turned, 10, 8)
		part.ellipsoid(Vector3(side * 0.0235, 0.018, -0.058), Vector3(0.0085, 0.0095, 0.0085), BLACK, Basis.IDENTITY, 8, 6)
		part.ellipsoid(Vector3(side * 0.0275, 0.022, -0.0645), Vector3(0.0025, 0.0025, 0.0025), WHITE, Basis.IDENTITY, 6, 4)
		for i in 3:
			part.pipe([Vector3(side * 0.012, -0.004, -0.082),
					Vector3(side * 0.055, 0.008 - i * 0.011, -0.074 + i * 0.006)], 0.0008, WHITE, WHITE, 3)
	return part


static func _rat_tail() -> PropPart:
	var part := PropPart.new()
	var path: PackedVector3Array = []
	for i in 11:
		var along := i / 10.0
		path.append(Vector3(sin(along * 5.0) * 0.02, -0.042 * minf(along * 2.5, 1.0) + along * along * 0.03, along * 0.2))
	part.tube(path.slice(0, 7), 0.0065, PINK, false, 6)
	part.tube(path.slice(6), 0.0045, PINK, false, 6)
	return part


static func _rat_leg() -> PropPart:
	var part := PropPart.new()
	part.ellipsoid(Vector3(0, -0.015, 0), Vector3(0.013, 0.022, 0.016), FUR, Basis.IDENTITY, 8, 6)
	part.ellipsoid(Vector3(0, -0.037, -0.01), Vector3(0.009, 0.006, 0.018), PINK, Basis.IDENTITY, 8, 6)
	return part


static func _can() -> PropPart:
	var part := PropPart.new()
	var radius := 0.042
	var paper := radius + 0.0006
	part.shine = PropPart.METAL
	part.lathe([Vector2(0.0, CAN_HEIGHT - 0.004), Vector2(radius - 0.004, CAN_HEIGHT - 0.004),
			Vector2(radius - 0.002, CAN_HEIGHT), Vector2(radius, CAN_HEIGHT - 0.003), Vector2(radius, CAN_HEIGHT - 0.018)], TIN, 18)
	part.lathe([Vector2(radius, 0.018), Vector2(radius, 0.002), Vector2(radius - 0.003, 0.0), Vector2(0.0, 0.003)], TIN, 18)
	part.shine = PropPart.MATTE
	part.lathe([Vector2(radius, CAN_HEIGHT - 0.018), Vector2(paper, CAN_HEIGHT - 0.02), Vector2(paper, 0.08)], LABEL, 18)
	part.lathe([Vector2(paper, 0.08), Vector2(paper, 0.052)], LABEL_BAND, 18)
	part.lathe([Vector2(paper, 0.052), Vector2(paper, 0.02), Vector2(radius, 0.018)], LABEL, 18)
	return part


static func _crate() -> PropPart:
	var part := PropPart.new()
	var size := CRATE_SIZE
	var half := size * 0.5
	part.box(Vector3(0, half, 0), Vector3(size - 0.07, size - 0.04, size - 0.07), PLANK_DARK)
	var slat := size / 4.0
	for side: float in [-1.0, 1.0]:
		for i in 4:
			var at := (i + 0.5) * slat
			var color := PLANK if i % 2 == 0 else PLANK.darkened(0.08)
			part.box(Vector3(0, at, side * (half - 0.025)), Vector3(size, slat - 0.018, 0.022), color, 0.004)
			part.box(Vector3(side * (half - 0.025), at, 0), Vector3(0.022, slat - 0.018, size - 0.06), color, 0.004)
		for z: float in [-1.0, 1.0]:
			part.box(Vector3(side * (half - 0.04), half, z * (half - 0.008)), Vector3(0.06, size, 0.02), PLANK_DARK, 0.004)
	for i in 4:
		part.box(Vector3(0, size - 0.012, (i - 1.5) * slat), Vector3(size, 0.022, slat - 0.014), PLANK, 0.004)
	return part


static func _straw() -> PropPart:
	var part := PropPart.new()
	var random := RandomNumberGenerator.new()
	random.seed = 7
	part.ellipsoid(Vector3(0, 0.0, 0), Vector3(0.55, 0.3, 0.5), STRAW[1], Basis.IDENTITY, 18, 10)
	part.ellipsoid(Vector3(0.22, 0.0, 0.16), Vector3(0.42, 0.22, 0.4), STRAW[0], Basis.IDENTITY, 14, 8)
	for i in 190:
		var angle := random.randf() * TAU
		var reach := sqrt(random.randf())
		var at := Vector3(cos(angle) * reach * 0.56, 0.0, sin(angle) * reach * 0.52)
		at.y = 0.3 * sqrt(maxf(1.0 - reach * reach, 0.0)) + 0.012
		var along := Vector3(random.randf_range(-1, 1), random.randf_range(-0.35, 0.45), random.randf_range(-1, 1)).normalized()
		var length := random.randf_range(0.09, 0.2)
		var color: Color = STRAW[random.randi() % STRAW.size()]
		part.pipe([at - along * length * 0.5, at + along * length * 0.5 + Vector3(0, -0.01, 0)], 0.005, color, color, 3)
	return part


# --- Sounds ---------------------------------------------------------------------------------

static func build_sounds() -> Dictionary[String, AudioStreamWAV]:
	return {"pop": _pop(), "clink": _clink(), "poof": _poof()}


## A puff of air and a soft tock.
static func _pop() -> AudioStreamWAV:
	var samples := _silence(0.16)
	var random := RandomNumberGenerator.new()
	random.seed = 3
	var air := 0.0
	for i in samples.size():
		var time := float(i) / PropSounds.RATE
		air = lerpf(air, random.randf_range(-1.0, 1.0), 0.35)
		var tock := sin(TAU * (150.0 + 260.0 * exp(-time / 0.012)) * time) * exp(-time / 0.022)
		samples[i] = minf(time / 0.001, 1.0) * (tock + air * 0.7 * exp(-time / 0.02))
	return PropSounds._to_stream(samples, 0.35)


static func _clink() -> AudioStreamWAV:
	var samples := _silence(0.35)
	for i in samples.size():
		var time := float(i) / PropSounds.RATE
		for note: Vector2 in [Vector2(1480, 0.05), Vector2(2630, 0.035), Vector2(3920, 0.02)]:
			samples[i] += minf(time / 0.001, 1.0) * sin(TAU * note.x * time) * exp(-time / note.y)
	return PropSounds._to_stream(samples, 0.3)


static func _poof() -> AudioStreamWAV:
	var samples := _silence(0.4)
	var random := RandomNumberGenerator.new()
	random.seed = 5
	var air := 0.0
	for i in samples.size():
		var time := float(i) / PropSounds.RATE
		air = lerpf(air, random.randf_range(-1.0, 1.0), 0.16)
		samples[i] = air * minf(time / 0.02, 1.0) * exp(-time / 0.06)
	return PropSounds._to_stream(samples, 0.3)


static func _silence(seconds: float) -> PackedFloat32Array:
	var samples := PackedFloat32Array()
	samples.resize(ceili(seconds * PropSounds.RATE))
	return samples
