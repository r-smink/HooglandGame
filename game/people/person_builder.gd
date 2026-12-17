class_name PersonBuilder
extends RefCounted
## Models the shared body parts of all people, on the same skeleton as Boone.
## Heights are in meters above the ground for an adult of 1.85 m. Children reuse the parts, scaled per bone.

const HAIR_STYLES: Array[String] = ["bun", "short", "long", "ponytail", "curly"]
const HATS: Array[String] = ["cap", "straw", "beanie"]
const TOP_STYLES: Array[String] = ["tee", "sweater", "hoodie", "shirt"]

const WHITE := Color.WHITE
const SHADE := Color(0.84, 0.80, 0.78)
const LIP := Color(0.72, 0.43, 0.42)
const EYE_WHITE := Color("f4efe8")
const EYE_DARK := Color("3a2a20")
const HAIR_SHADES: PackedColorArray = [
	Color(1, 1, 1), Color(0.91, 0.91, 0.91), Color(0.97, 0.97, 0.97), Color(0.87, 0.87, 0.87)]
const HAIR_DARK := Color(0.6, 0.6, 0.6)
const HEAD_CENTER := Vector3(0, 1.72, 0)
const EYE_HEIGHT: float = 1.722

const TORSO: Array[Vector4] = [
	Vector4(1.540, 0.046, 0.042, 0.054), Vector4(1.528, 0.078, 0.056, 0.068),
	Vector4(1.512, 0.128, 0.071, 0.084), Vector4(1.490, 0.164, 0.084, 0.094),
	Vector4(1.450, 0.178, 0.095, 0.101), Vector4(1.360, 0.172, 0.108, 0.106),
	Vector4(1.250, 0.164, 0.113, 0.104), Vector4(1.130, 0.157, 0.112, 0.101),
	Vector4(1.030, 0.158, 0.114, 0.104), Vector4(0.995, 0.156, 0.112, 0.103),
]
## Trousers end just above the hem of the top, so nothing pokes through.
const PELVIS: Array[Vector4] = [
	Vector4(0.955, 0.152, 0.100, 0.106), Vector4(0.935, 0.155, 0.104, 0.110),
	Vector4(0.905, 0.146, 0.090, 0.102), Vector4(0.885, 0.118, 0.074, 0.084),
	Vector4(0.872, 0.070, 0.050, 0.050),
]
const HEM: Array[Vector4] = [
	Vector4(1.050, 0.130, 0.090, 0.080), Vector4(1.030, 0.162, 0.118, 0.108),
	Vector4(0.970, 0.165, 0.121, 0.117), Vector4(0.920, 0.167, 0.121, 0.122),
	Vector4(0.913, 0.152, 0.104, 0.110),
]

# Where the hair ends: (angle from the front, height).
const LINE_SHORT: Array[Vector2] = [
	Vector2(0, 1.794), Vector2(0.6, 1.790), Vector2(0.95, 1.765), Vector2(1.25, 1.722),
	Vector2(1.45, 1.726), Vector2(1.75, 1.746), Vector2(2.0, 1.738), Vector2(2.4, 1.650), Vector2(PI, 1.618)]
const LINE_TIED: Array[Vector2] = [
	Vector2(0, 1.800), Vector2(0.6, 1.790), Vector2(1.0, 1.762), Vector2(1.3, 1.742),
	Vector2(1.75, 1.748), Vector2(2.0, 1.738), Vector2(2.4, 1.666), Vector2(PI, 1.640)]
const LINE_LONG: Array[Vector2] = [
	Vector2(0, 1.806), Vector2(0.4, 1.792), Vector2(0.75, 1.752), Vector2(1.0, 1.655),
	Vector2(1.25, 1.548), Vector2(1.9, 1.520), Vector2(2.3, 1.455), Vector2(PI, 1.430)]

var _material: Material


func _init(material: Material) -> void:
	_material = material


func build_all() -> Dictionary[String, ArrayMesh]:
	var parts: Dictionary[String, PersonPart] = {
		"hips": _hips(), "thigh": _thigh(), "shin": _shin(), "head": _head(), "eyes": _eyes(),
		"arm_long": _arm(true), "arm_short": _arm(false), "glasses": _glasses(), "beard": _beard(), "mat": _mat(),
	}
	for side: float in [1.0, -1.0]:
		var suffix := "_right" if side > 0.0 else "_left"
		parts["foot" + suffix] = _foot(side)
		parts["forearm_long" + suffix] = _forearm(side, true)
		parts["forearm_short" + suffix] = _forearm(side, false)
	for style in TOP_STYLES:
		parts["spine_" + style] = _spine(style)
	for style in HAIR_STYLES:
		parts["hair_" + style] = _hair(style)
	for hat in HATS:
		parts["hat_" + hat] = _hat(hat)
	var result: Dictionary[String, ArrayMesh] = {}
	for part_name in parts:
		result[part_name] = parts[part_name].commit(_material)
	return result


func _part(slot: float) -> PersonPart:
	var part := PersonPart.new()
	part.slot = slot
	return part


# --- Body -----------------------------------------------------------------------------------

func _hips() -> PersonPart:
	var part := _part(PersonPart.BOTTOM)
	part.loft(PELVIS, WHITE, 0.0, 2.5, 16)
	part.slot = PersonPart.TOP
	part.loft(HEM, WHITE, 0.0, 2.5, 18)
	return part


func _spine(style: String) -> PersonPart:
	var part := _part(PersonPart.TOP)
	part.loft(TORSO, WHITE, 0.0, 2.5, 18)
	part.slot = PersonPart.SKIN
	part.loft([Vector4(1.600, 0.040, 0.044, 0.046), Vector4(1.540, 0.041, 0.047, 0.050),
			Vector4(1.490, 0.046, 0.052, 0.055)], SHADE, 0.0, 2.0, 10)
	part.slot = PersonPart.TOP
	match style:
		"shirt":
			_add_shirt(part)
		"hoodie":
			_add_hood(part)
		_:
			part.tube(_neck_ring(1.527, 0.056), 0.009, SHADE, true, 4)
	return part


func _on_torso(x: float, y: float, offset: float) -> Vector3:
	return BoonePart.surface_point(TORSO, 2.5, x, y, true, offset)


## Collar, button strip and buttons.
func _add_shirt(part: PersonPart) -> void:
	for side: float in [-1.0, 1.0]:
		part.patch(BooneBuilder._trapezoid(1.520, 1.430, side * 0.026, side * 0.074, side * 0.002, side * 0.034),
				_on_torso, 0.009, SHADE, 2, 4)
	part.patch(BooneBuilder._rect(1.430, 1.000, -0.012, 0.012), _on_torso, 0.004, SHADE, 1, 6)
	part.slot = PersonPart.FIXED
	for i in 4:
		part.ellipsoid(_on_torso(0.0, 1.39 - i * 0.1, 0.006), Vector3(0.006, 0.006, 0.003), EYE_WHITE,
				Basis.IDENTITY, 6, 4)


## Hood on the back, a pocket and cords.
func _add_hood(part: PersonPart) -> void:
	part.ellipsoid(Vector3(0, 1.500, 0.070), Vector3(0.108, 0.058, 0.066), WHITE, Basis(Vector3.RIGHT, 0.35), 14, 7)
	part.tube(_neck_ring(1.527, 0.066), 0.015, WHITE, true, 5)
	part.patch(BooneBuilder._trapezoid(1.160, 1.035, -0.070, 0.070, -0.100, 0.100), _on_torso, 0.009, SHADE, 5, 3)
	part.slot = PersonPart.FIXED
	for side: float in [-1.0, 1.0]:
		var cord: PackedVector3Array = [_on_torso(side * 0.030, 1.500, 0.006), _on_torso(side * 0.034, 1.440, 0.005),
				_on_torso(side * 0.033, 1.385, 0.005)]
		part.tube(cord, 0.0035, EYE_WHITE, false, 4)


func _neck_ring(y: float, radius: float) -> PackedVector3Array:
	var ring := PackedVector3Array()
	for i in 12:
		var angle := TAU * i / 12.0
		ring.append(Vector3(sin(angle) * radius, y - cos(angle) * 0.014, -cos(angle) * radius + 0.004))
	return ring


func _arm(is_long: bool) -> PersonPart:
	var part := _part(PersonPart.TOP)
	if is_long:
		part.loft([Vector4(1.498, 0.016, 0.022, 0.022), Vector4(1.488, 0.034, 0.042, 0.042),
				Vector4(1.450, 0.048, 0.056, 0.056), Vector4(1.390, 0.049, 0.057, 0.057),
				Vector4(1.170, 0.043, 0.048, 0.048), Vector4(1.115, 0.030, 0.032, 0.032)], WHITE, 0.0, 2.1, 12)
		return part
	part.loft([Vector4(1.498, 0.016, 0.022, 0.022), Vector4(1.488, 0.034, 0.042, 0.042),
			Vector4(1.450, 0.048, 0.056, 0.056), Vector4(1.390, 0.050, 0.058, 0.058),
			Vector4(1.270, 0.051, 0.058, 0.058), Vector4(1.264, 0.036, 0.040, 0.040)], WHITE, 0.0, 2.1, 12)
	part.slot = PersonPart.SKIN
	part.loft([Vector4(1.290, 0.038, 0.041, 0.041), Vector4(1.170, 0.035, 0.038, 0.038),
			Vector4(1.115, 0.026, 0.028, 0.028)], WHITE, 0.0, 2.0, 12)
	return part


func _forearm(side: float, is_long: bool) -> PersonPart:
	var part := _part(PersonPart.SKIN)
	if is_long:
		part.slot = PersonPart.TOP
		part.loft([Vector4(1.185, 0.028, 0.030, 0.030), Vector4(1.145, 0.043, 0.048, 0.048),
				Vector4(1.050, 0.041, 0.046, 0.046), Vector4(0.895, 0.035, 0.040, 0.040)], WHITE, 0.0, 2.1, 12)
		part.loft([Vector4(0.900, 0.034, 0.039, 0.039), Vector4(0.895, 0.038, 0.043, 0.043),
				Vector4(0.865, 0.037, 0.042, 0.042), Vector4(0.861, 0.026, 0.030, 0.030)], SHADE, 0.0, 2.1, 12)
		part.slot = PersonPart.SKIN
	else:
		part.loft([Vector4(1.180, 0.024, 0.026, 0.026), Vector4(1.145, 0.035, 0.038, 0.038),
				Vector4(1.060, 0.035, 0.038, 0.038), Vector4(0.870, 0.025, 0.030, 0.030),
				Vector4(0.845, 0.023, 0.028, 0.028)], WHITE, 0.0, 2.0, 12)
	part.ellipsoid(Vector3(0, 0.803, -0.002), Vector3(0.030, 0.060, 0.038), WHITE, Basis.IDENTITY, 8, 5)
	part.ellipsoid(Vector3(side * -0.012, 0.820, -0.034), Vector3(0.012, 0.033, 0.013), WHITE,
			Basis(Vector3.RIGHT, 0.35), 6, 4)
	return part


func _thigh() -> PersonPart:
	var part := _part(PersonPart.BOTTOM)
	part.loft([Vector4(0.948, 0.034, 0.038, 0.044), Vector4(0.900, 0.066, 0.079, 0.094),
			Vector4(0.820, 0.067, 0.079, 0.092), Vector4(0.720, 0.066, 0.077, 0.081),
			Vector4(0.500, 0.064, 0.071, 0.071), Vector4(0.465, 0.052, 0.058, 0.058)], WHITE, 0.0, 2.3, 12)
	return part


func _shin() -> PersonPart:
	var part := _part(PersonPart.BOTTOM)
	part.loft([Vector4(0.540, 0.050, 0.056, 0.056),
			Vector4(0.500, 0.064, 0.071, 0.071), Vector4(0.350, 0.060, 0.065, 0.069),
			Vector4(0.100, 0.060, 0.067, 0.071), Vector4(0.098, 0.045, 0.050, 0.054)], WHITE, 0.0, 2.3, 12)
	return part


func _foot(side: float) -> PersonPart:
	var part := _part(PersonPart.SHOES)
	var center := Vector3(side * 0.006, 0, 0)
	part.loft([Vector4(0.135, 0.044, 0.050, 0.056), Vector4(0.115, 0.056, 0.075, 0.074),
			Vector4(0.090, 0.064, 0.108, 0.082), Vector4(0.060, 0.069, 0.126, 0.085),
			Vector4(0.028, 0.070, 0.132, 0.086)], WHITE, 0.0, 2.5, 12, center)
	part.slot = PersonPart.FIXED
	part.loft([Vector4(0.032, 0.071, 0.133, 0.087), Vector4(0.028, 0.075, 0.139, 0.091),
			Vector4(0.000, 0.073, 0.135, 0.089)], Color("e6e0d6"), 0.0, 2.6, 12, center)
	return part


# --- Head -----------------------------------------------------------------------------------

func _on_skull(x: float, y: float, offset: float) -> Vector3:
	return BoonePart.surface_point(BooneBuilder.SKULL, BooneBuilder.SKULL_POWER, x, y, true, offset)


func _around_skull(angle: float, y: float, offset: float) -> Vector3:
	var at := BoonePart.ring_point(BoonePart.section_at(BooneBuilder.SKULL, y), angle, BooneBuilder.SKULL_POWER)
	return at + Vector3(at.x, maxf(y - 1.74, 0.0) * 1.2, at.z).normalized() * offset


func _head() -> PersonPart:
	var part := _part(PersonPart.SKIN)
	var skull: Array[Vector4] = [Vector4(1.866, 0.014, 0.012, 0.016), Vector4(1.861, 0.032, 0.029, 0.036)]
	skull.append_array(BooneBuilder.SKULL)
	part.loft(skull, WHITE, 0.0, BooneBuilder.SKULL_POWER, 16)
	part.tube([Vector3(0, 1.722, -0.084), Vector3(0, 1.698, -0.092), Vector3(0, 1.684, -0.096)], 0.0075, WHITE, false, 6)
	part.ellipsoid(Vector3(0, 1.680, -0.094), Vector3(0.0125, 0.0105, 0.0125), WHITE, Basis.IDENTITY, 8, 4)
	for side: float in [-1.0, 1.0]:
		part.ellipsoid(Vector3(side * 0.099, 1.711, 0.022), Vector3(0.012, 0.029, 0.019), SHADE.lightened(0.5),
				Basis(Vector3.UP, side * 0.35), 8, 4)
	# Friendly smile.
	var mouth := PackedVector3Array()
	for i in 7:
		var t := i / 3.0 - 1.0
		mouth.append(_on_skull(t * 0.030, 1.641 + 0.011 * t * t, 0.0005))
	part.tube(mouth, 0.0036, LIP, false, 5)
	part.slot = PersonPart.HAIR
	for side: float in [-1.0, 1.0]:
		var brow := PackedVector3Array()
		for i in 4:
			var t := i / 3.0
			brow.append(_on_skull(side * lerpf(0.018, 0.054, t), 1.753 + sin(t * PI) * 0.005 - t * 0.003, 0.001))
		part.tube(brow, 0.0042, HAIR_SHADES[3], false, 4)
	return part


func _eyes() -> PersonPart:
	var part := _part(PersonPart.FIXED)
	for side: float in [-1.0, 1.0]:
		var at := _on_skull(side * 0.036, EYE_HEIGHT, 0.0)
		var turn := Basis(Vector3.UP, side * -0.28)
		part.ellipsoid(at, Vector3(0.0165, 0.0130, 0.0055), EYE_WHITE, turn, 8, 4)
		part.ellipsoid(at + turn * Vector3(side * -0.002, 0, -0.0035), Vector3(0.0092, 0.0104, 0.0042), EYE_DARK, turn, 8, 4)
		part.ellipsoid(at + turn * Vector3(0.0025, 0.0042, -0.0074), Vector3(0.0026, 0.0026, 0.0012), WHITE, turn, 4, 3)
	return part


func _glasses() -> PersonPart:
	var part := _part(PersonPart.FIXED)
	var color := Color("2b2826")
	for side: float in [-1.0, 1.0]:
		var outline := PackedVector3Array()
		for i in 14:
			var angle := TAU * i / 14.0
			var x := 0.037 + cos(angle) * 0.0265
			outline.append(Vector3(side * x, EYE_HEIGHT + sin(angle) * 0.0215, -0.1 + 4.0 * x * x))
		part.tube(outline, 0.0027, color, true, 4)
		part.tube([Vector3(side * 0.063, 1.730, -0.084), Vector3(side * 0.095, 1.732, -0.040),
				Vector3(side * 0.101, 1.728, 0.018)], 0.0024, color, false, 4)
	part.tube([Vector3(-0.011, 1.727, -0.0995), Vector3(0, 1.730, -0.1015), Vector3(0.011, 1.727, -0.0995)],
			0.0025, color, false, 4)
	return part


func _beard() -> PersonPart:
	var part := _part(PersonPart.HAIR)
	var grid: Array[PackedVector3Array] = []
	for i in 6:
		var v := i / 5.0
		var row := PackedVector3Array()
		for j in 17:
			var t := absf(j / 8.0 - 1.0)
			var top := lerpf(1.628, 1.712, smoothstep(0.2, 1.0, t))
			var bottom := lerpf(1.560, 1.640, t * t)
			var puff := minf(1.0, minf(v * 4.0, (1.0 - t) * 5.0 + 0.3))
			row.append(_around_skull((j / 8.0 - 1.0) * 1.45, lerpf(top, bottom, v), 0.009 * puff - 0.001))
		grid.append(row)
	part.shell(grid, HEAD_CENTER, [HAIR_SHADES[1]])
	for side: float in [-1.0, 1.0]:
		part.ellipsoid(Vector3(side * 0.018, 1.660, -0.082), Vector3(0.021, 0.0075, 0.008), WHITE,
				Basis(Vector3.UP, side * -0.35) * Basis(Vector3.BACK, side * -0.30), 8, 5)
	return part


# --- Hair and hats --------------------------------------------------------------------------

static func _line_height(line: Array[Vector2], angle: float) -> float:
	for i in range(1, line.size()):
		if angle <= line[i].x:
			return lerpf(line[i - 1].y, line[i].y, inverse_lerp(line[i - 1].x, line[i].x, angle))
	return line[-1].y


func _hair(style: String) -> PersonPart:
	var part := _part(PersonPart.HAIR)
	match style:
		"short":
			_add_hair_cap(part, LINE_SHORT, 0.011, 0.012)
		"long":
			_add_hair_cap(part, LINE_LONG, 0.014, 0.006)
		"curly":
			_add_hair_cap(part, LINE_SHORT, 0.014, 0.010)
			_add_curls(part)
		"bun":
			_add_hair_cap(part, LINE_TIED, 0.010, 0.004)
			_add_locks(part)
			part.ellipsoid(Vector3(0, 1.885, 0.052), Vector3(0.047, 0.043, 0.045), WHITE, Basis.IDENTITY, 10, 6)
			part.ellipsoid(Vector3(0, 1.858, 0.044), Vector3(0.033, 0.016, 0.032), HAIR_DARK, Basis.IDENTITY, 8, 4)
		"ponytail":
			_add_hair_cap(part, LINE_TIED, 0.010, 0.004)
			_add_locks(part)
			_add_ponytail(part)
	return part


## Even spread of round curls over the skull, without the face.
func _add_curls(part: PersonPart) -> void:
	for i in 22:
		var height := 1.0 - (i + 0.5) / 22.0 * 1.2
		var angle := i * 2.39996
		var y := 1.742 + height * 0.118
		if y < _line_height(LINE_SHORT, absf(wrapf(angle, -PI, PI))) + 0.004:
			continue
		var radius := sqrt(maxf(1.0 - height * height, 0.0))
		part.ellipsoid(Vector3(sin(angle) * radius * 0.094, y, 0.004 - cos(angle) * radius * 0.090),
				Vector3.ONE * 0.040, HAIR_SHADES[i % 4], Basis(Vector3.UP, i), 7, 4)


## Loose strands next to the face.
func _add_locks(part: PersonPart) -> void:
	for side: float in [-1.0, 1.0]:
		part.ellipsoid(Vector3(side * 0.088, 1.728, -0.044), Vector3(0.010, 0.054, 0.015), HAIR_SHADES[1],
				Basis(Vector3.BACK, side * 0.08), 6, 5)


func _add_ponytail(part: PersonPart) -> void:
	var sway := func(at: Vector3) -> Vector3:
		return at + Vector3(0, 0, sin(clampf((1.80 - at.y) / 0.3, 0.0, 1.0) * PI) * 0.022)
	part.loft([Vector4(1.812, 0.014, 0.012, 0.012), Vector4(1.800, 0.028, 0.024, 0.022),
			Vector4(1.740, 0.036, 0.028, 0.028), Vector4(1.650, 0.036, 0.026, 0.027),
			Vector4(1.560, 0.026, 0.019, 0.020), Vector4(1.495, 0.006, 0.005, 0.005)],
			WHITE, 0.0, 2.0, 10, Vector3(0, 0, 0.122), sway)
	part.ellipsoid(Vector3(0, 1.790, 0.098), Vector3(0.024, 0.024, 0.016), HAIR_DARK, Basis.IDENTITY, 8, 4)


## Shell over the skull that ends at a hair line. The rim folds back to the skin.
func _add_hair_cap(part: PersonPart, line: Array[Vector2], thickness: float, volume: float) -> void:
	const COLUMNS: int = 24
	const ROWS: int = 7
	var widening := 0.35 if line == LINE_LONG else -1.1
	var grid: Array[PackedVector3Array] = []
	for i in ROWS + 2:
		var v := minf(float(i) / ROWS, 1.0)
		var row := PackedVector3Array()
		for j in COLUMNS + 1:
			var angle := TAU * (j % COLUMNS) / COLUMNS - PI
			# Parted a little off the middle.
			var bottom := _line_height(line, absf(angle)) + (0.006 * sin(angle * 2.0) if absf(angle) < 1.2 else 0.0)
			var y := lerpf(1.852, bottom, pow(v, 1.15))
			var offset := thickness + volume * smoothstep(1.74, 1.83, y)
			if i == ROWS + 1:
				offset = -0.003
			if i == 0:
				row.append(Vector3(0, 1.858 + thickness + volume, 0.004))
			elif y < 1.69:
				# Below its widest point the hair hangs down instead of following the jaw.
				var hang := _around_skull(angle, 1.69, offset)
				var away := 1.0 + (1.69 - y) * widening
				row.append(Vector3(hang.x * away, y, hang.z * away))
			else:
				row.append(_around_skull(angle, y, offset))
		grid.append(row)
	part.shell(grid, HEAD_CENTER, HAIR_SHADES)


func _hat(hat: String) -> PersonPart:
	var part := _part(PersonPart.HAT)
	match hat:
		"cap":
			_add_cap(part)
		"beanie":
			part.loft([Vector4(1.915, 0.018, 0.018, 0.018), Vector4(1.908, 0.048, 0.048, 0.050),
					Vector4(1.885, 0.082, 0.081, 0.086), Vector4(1.850, 0.104, 0.102, 0.108),
					Vector4(1.800, 0.112, 0.110, 0.116)], WHITE, 0.0, 2.1, 18)
			part.loft([Vector4(1.828, 0.110, 0.108, 0.114), Vector4(1.822, 0.119, 0.117, 0.123),
					Vector4(1.778, 0.119, 0.117, 0.123), Vector4(1.772, 0.108, 0.106, 0.112)], SHADE, 0.0, 2.1, 18)
		"straw":
			_add_straw_hat(part)
	return part


func _add_cap(part: PersonPart) -> void:
	part.loft([Vector4(1.902, 0.020, 0.020, 0.020), Vector4(1.895, 0.056, 0.056, 0.056),
			Vector4(1.876, 0.087, 0.086, 0.088), Vector4(1.845, 0.107, 0.105, 0.108),
			Vector4(1.800, 0.115, 0.113, 0.117), Vector4(1.784, 0.115, 0.113, 0.117)], WHITE, 0.0, 2.1, 18)
	part.ellipsoid(Vector3(0, 1.903, 0), Vector3(0.011, 0.005, 0.011), SHADE, Basis.IDENTITY, 6, 4)
	var visor: Array[PackedVector3Array] = []
	for i in 4:
		var t := i / 3.0
		var row := PackedVector3Array()
		for j in 11:
			var angle := lerpf(-1.12, 1.12, j / 10.0)
			var reach := 0.112 * cos(angle) + t * 0.085 * cos(angle * 1.25)
			var drop := 0.016 * t + 0.9 * pow(sin(angle) * 0.108, 2.0)
			row.append(Vector3(sin(angle) * lerpf(0.113, 0.108, t), 1.800 - drop, -reach))
		visor.append(row)
	part.slab(visor, 0.006, SHADE)


func _add_straw_hat(part: PersonPart) -> void:
	part.slot = PersonPart.FIXED
	part.loft([Vector4(1.930, 0.030, 0.034, 0.034), Vector4(1.925, 0.066, 0.070, 0.070),
			Vector4(1.895, 0.094, 0.096, 0.096), Vector4(1.850, 0.108, 0.107, 0.109),
			Vector4(1.790, 0.114, 0.112, 0.115)], BooneBuilder.HAT, 0.0, 2.0, 18)
	var brim: Array[PackedVector3Array] = []
	for i in 3:
		var row := PackedVector3Array()
		for j in 23:
			var angle := TAU * (j % 22) / 22.0
			var radius := lerpf(0.105, 0.205, i / 2.0)
			row.append(Vector3(sin(angle) * radius, 1.800 - 0.010 * i * (1.0 + absf(cos(angle))), -cos(angle) * radius))
		brim.append(row)
	part.slab(brim, 0.006, BooneBuilder.HAT)
	part.slot = PersonPart.HAT
	part.loft([Vector4(1.832, 0.1125, 0.111, 0.1135), Vector4(1.802, 0.1155, 0.114, 0.1165)], WHITE, 0.0, 2.0, 18)


## Round rug with a few toys, for the baby.
func _mat() -> PersonPart:
	var part := _part(PersonPart.FIXED)
	part.loft([Vector4(0.014, 0.46, 0.46, 0.46), Vector4(0.0, 0.47, 0.47, 0.47)], Color("8fc1b5"), 0.0, 2.0, 24)
	part.loft([Vector4(0.018, 0.34, 0.34, 0.34), Vector4(0.0, 0.34, 0.34, 0.34)], Color("f0dfb4"), 0.0, 2.0, 24)
	var blocks: Dictionary[Vector3, Color] = {
		Vector3(0.27, 0.018, -0.20): Color("d9695f"), Vector3(0.33, 0.018, -0.10): Color("5b8fc4"),
		Vector3(-0.31, 0.018, -0.16): Color("e8b84f")}
	for at in blocks:
		part.loft([Vector4(0.052, 0.026, 0.026, 0.026), Vector4(0.0, 0.026, 0.026, 0.026)], blocks[at], 0.0, 12.0, 12, at)
	part.ellipsoid(Vector3(-0.24, 0.062, -0.27), Vector3.ONE * 0.045, Color("e58f4a"), Basis.IDENTITY, 12, 8)
	return part
