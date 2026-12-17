class_name BooneBuilder
extends RefCounted
## Models the farmer Boone from the reference drawings. Heights are in meters above the ground.
## His right side is +X.

const HAT := Color("e2c27b")
const HAT_SHADE := Color("b8944a")
const BROWN := Color("5a3a22")
const YELLOW := Color("e8b04b")
const GOLD := Color("c9a14a")
const SKIN := Color("c98b62")
const SKIN_SHADE := Color("a86b44")
const HAIR := Color("857b6f")
const BEARD := Color("a09184")
const MOUSTACHE := Color("6e655a")
const DENIM := Color("3f6f9f")
const DENIM_DARK := Color("2a4f75")
const DENIM_LIGHT := Color("5587b8")
const SHIRT := Color("c9403a")
const SHIRT_DARK := Color("8f2a28")
const CREAM := Color("ede5d8")
const BOOT := Color("6b4027")
const SOLE := Color("2a1c14")
const PATCH := Color("b98a3c")
const BANDANA := Color("d23b3b")

# Joint positions in the rest pose. X is mirrored for the left side.
const HIPS := Vector3(0, 0.95, 0)
const SPINE := Vector3(0, 1.02, 0)
const HEAD := Vector3(0, 1.53, 0)
const SHOULDER := Vector3(0.192, 1.455, 0.005)
const ELBOW := Vector3(0.203, 1.145, 0.012)
const HIP := Vector3(0.078, 0.9, 0)
const KNEE := Vector3(0.078, 0.5, 0)
const ANKLE := Vector3(0.078, 0.115, 0)

const TORSO_POWER: float = 2.5
const LEG_POWER: float = 2.3
const SKULL_POWER: float = 2.1

const TORSO: Array[Vector4] = [
	Vector4(1.524, 0.050, 0.045, 0.055), Vector4(1.519, 0.100, 0.064, 0.076),
	Vector4(1.508, 0.145, 0.078, 0.092), Vector4(1.490, 0.170, 0.088, 0.101),
	Vector4(1.455, 0.179, 0.098, 0.108), Vector4(1.360, 0.178, 0.117, 0.114),
	Vector4(1.270, 0.175, 0.138, 0.118), Vector4(1.186, 0.173, 0.149, 0.120),
	Vector4(1.100, 0.170, 0.144, 0.118), Vector4(1.022, 0.168, 0.129, 0.115),
	Vector4(1.000, 0.164, 0.125, 0.114),
]
const PELVIS: Array[Vector4] = [
	Vector4(1.070, 0.150, 0.110, 0.100), Vector4(1.030, 0.162, 0.125, 0.112),
	Vector4(0.980, 0.165, 0.126, 0.118), Vector4(0.940, 0.160, 0.112, 0.115),
	Vector4(0.905, 0.146, 0.090, 0.102), Vector4(0.885, 0.118, 0.074, 0.084),
	Vector4(0.872, 0.070, 0.050, 0.050),
]
const THIGH: Array[Vector4] = [
	Vector4(0.950, 0.030, 0.035, 0.040), Vector4(0.935, 0.054, 0.062, 0.070),
	Vector4(0.900, 0.066, 0.079, 0.094), Vector4(0.820, 0.067, 0.079, 0.092),
	Vector4(0.720, 0.066, 0.077, 0.081), Vector4(0.600, 0.065, 0.074, 0.075),
	Vector4(0.500, 0.064, 0.071, 0.071), Vector4(0.465, 0.054, 0.060, 0.060),
	Vector4(0.440, 0.025, 0.028, 0.028),
]
const SHIN: Array[Vector4] = [
	Vector4(0.560, 0.025, 0.028, 0.028), Vector4(0.535, 0.054, 0.060, 0.060),
	Vector4(0.500, 0.064, 0.071, 0.071), Vector4(0.350, 0.063, 0.068, 0.072),
	Vector4(0.170, 0.062, 0.067, 0.070),
]
const SKULL: Array[Vector4] = [
	Vector4(1.850, 0.050, 0.045, 0.055), Vector4(1.820, 0.080, 0.074, 0.084),
	Vector4(1.780, 0.092, 0.085, 0.090), Vector4(1.740, 0.0945, 0.088, 0.091),
	Vector4(1.700, 0.0930, 0.087, 0.089), Vector4(1.660, 0.0870, 0.085, 0.080),
	Vector4(1.625, 0.0760, 0.080, 0.064), Vector4(1.595, 0.0590, 0.071, 0.042),
	Vector4(1.575, 0.0410, 0.058, 0.020), Vector4(1.562, 0.0200, 0.042, 0.005),
]

var _material: Material


func _init(material: Material) -> void:
	_material = material


## Builds the node tree. The caller gives it a script and an owner.
func build() -> Node3D:
	var root := Node3D.new()
	root.name = "Boone"
	var hips := _joint(root, "Hips", HIPS, Vector3.ZERO, _build_pelvis())
	var spine := _joint(hips, "Spine", SPINE, HIPS, _build_torso())
	_joint(spine, "Head", HEAD, SPINE, _build_head())
	for side: float in [1.0, -1.0]:
		var suffix := "Right" if side > 0.0 else "Left"
		var mirror := Vector3(side, 1, 1)
		var arm := _joint(spine, "Arm" + suffix, SHOULDER * mirror, SPINE, _build_upper_arm())
		_joint(arm, "Forearm" + suffix, ELBOW * mirror, SHOULDER * mirror, _build_forearm(side))
		var thigh := _joint(hips, "Thigh" + suffix, HIP * mirror, HIPS, _build_thigh(side))
		var shin := _joint(thigh, "Shin" + suffix, KNEE * mirror, HIP * mirror, _build_shin())
		_joint(shin, "Foot" + suffix, ANKLE * mirror, KNEE * mirror, _build_foot(side))
	return root


func _joint(parent: Node3D, joint_name: String, at: Vector3, parent_at: Vector3, part: BoonePart) -> Node3D:
	var node := Node3D.new()
	node.name = joint_name
	node.position = at - parent_at
	var visual := MeshInstance3D.new()
	visual.name = "Mesh"
	visual.mesh = part.commit(_material)
	# Parts are modeled at their body height, around the axis of the joint.
	visual.position = Vector3(0, -at.y, 0)
	node.add_child(visual)
	parent.add_child(node)
	return node


static func _on(sections: Array[Vector4], power: float, front: bool) -> Callable:
	return func(x: float, y: float, offset: float) -> Vector3:
		return BoonePart.surface_point(sections, power, x, y, front, offset)


static func _rect(top: float, bottom: float, left: float, right: float) -> Callable:
	return _trapezoid(top, bottom, left, right, left, right)


static func _trapezoid(top: float, bottom: float, top_left: float, top_right: float,
		bottom_left: float, bottom_right: float) -> Callable:
	return func(v: float) -> Vector3:
		return Vector3(lerpf(top, bottom, v), lerpf(top_left, bottom_left, v), lerpf(top_right, bottom_right, v))


## Dashed stitches just inside a rectangle.
func _stitch(part: BoonePart, surface: Callable, top: float, bottom: float, left: float, right: float,
		offset: float) -> void:
	const HALF: float = 0.0018
	for i in 5:
		var x := lerpf(left, right, (i + 0.5) / 5.0)
		var wide := (right - left) / 5.0 * 0.28
		for y: float in [top, bottom]:
			part.patch(_rect(y + HALF, y - HALF, x - wide, x + wide), surface, offset, YELLOW, 1, 1, false)
		var y_middle := lerpf(top, bottom, (i + 0.5) / 5.0)
		var tall := (top - bottom) / 5.0 * 0.28
		for edge: float in [left, right]:
			part.patch(_rect(y_middle + tall, y_middle - tall, edge - HALF, edge + HALF), surface, offset, YELLOW, 1, 1, false)


# --- Body -----------------------------------------------------------------------------------

func _build_pelvis() -> BoonePart:
	var part := BoonePart.new()
	part.loft(PELVIS, DENIM, BoonePart.PLAIN, TORSO_POWER, 24)
	# Yellow tag on the right hip.
	part.patch(_rect(1.018, 0.970, 0.118, 0.140), _on(PELVIS, TORSO_POWER, true), 0.006, YELLOW, 2, 3)
	return part


func _build_torso() -> BoonePart:
	var part := BoonePart.new()
	var front := _on(TORSO, TORSO_POWER, true)
	part.loft(TORSO, SHIRT, BoonePart.PLAID, TORSO_POWER, 26)
	# Neck, undershirt and collar.
	part.loft([Vector4(1.600, 0.040, 0.044, 0.046), Vector4(1.540, 0.039, 0.046, 0.049),
			Vector4(1.480, 0.042, 0.050, 0.053)], SKIN_SHADE, BoonePart.PLAIN, 2.0, 16)
	part.patch(_trapezoid(1.506, 1.412, -0.044, 0.044, -0.002, 0.002), front, 0.004, CREAM, 4, 8)
	for side: float in [-1.0, 1.0]:
		part.patch(_trapezoid(1.516, 1.404, side * 0.030, side * 0.072, side * -0.002, side * 0.010),
				front, 0.010, SHIRT_DARK, 3, 8)
	_add_bib(part, front, _on(TORSO, TORSO_POWER, false))
	_add_straps(part)
	return part


func _add_bib(part: BoonePart, front: Callable, back: Callable) -> void:
	part.patch(_trapezoid(1.360, 1.000, -0.111, 0.111, -0.124, 0.124), front, 0.008, DENIM, 10, 8)
	part.patch(_trapezoid(1.221, 1.000, -0.100, 0.100, -0.118, 0.118), back, 0.008, DENIM, 10, 5)
	part.patch(_rect(1.310, 1.227, -0.053, 0.053), front, 0.013, DENIM_DARK, 6, 5)
	_stitch(part, front, 1.302, 1.235, -0.045, 0.045, 0.0145)
	var pencil: PackedVector3Array = [front.call(0.011, 1.290, 0.016), front.call(0.011, 1.337, 0.013)]
	part.tube(pencil, 0.0052, CREAM)
	for side: float in [-1.0, 1.0]:
		var at: Vector3 = front.call(side * 0.086, 1.344, 0.016)
		part.ellipsoid(at, Vector3(0.0145, 0.0145, 0.006), YELLOW, Basis(Vector3.UP, side * -0.35), 12, 5)
	part.patch(_rect(1.249, 1.205, -0.022, 0.022), back, 0.019, YELLOW, 3, 3)


func _add_straps(part: BoonePart) -> void:
	for side: float in [-1.0, 1.0]:
		var path := PackedVector3Array()
		var normals := PackedVector3Array()
		# Up over the chest.
		for i in 7:
			var t := i / 6.0
			_add_surface_step(path, normals, side * lerpf(0.086, 0.111, t), lerpf(1.345, 1.468, t), true)
		# Over the shoulder.
		for i in 7:
			var z := lerpf(-0.072, 0.080, i / 6.0)
			path.append(Vector3(side * 0.112, _shoulder_height(0.112, z) + 0.002, z))
			normals.append(Vector3(0, 1, z * 8.0).normalized())
		# Down the back, crossing the middle.
		for i in 13:
			var t := i / 12.0
			_add_surface_step(path, normals, side * lerpf(0.110, -0.047, t), lerpf(1.468, 1.212, t), false)
		var is_right := side > 0.0
		part.strip(path, normals, 0.0225, 0.009 if is_right else 0.013, DENIM if is_right else DENIM_DARK)


func _add_surface_step(path: PackedVector3Array, normals: PackedVector3Array, x: float, y: float,
		front: bool) -> void:
	var at := BoonePart.surface_point(TORSO, TORSO_POWER, x, y, front, 0.0)
	path.append(at)
	normals.append((BoonePart.surface_point(TORSO, TORSO_POWER, x, y, front, 1.0) - at).normalized())


func _shoulder_height(x: float, z: float) -> float:
	var y := 1.524
	while y > 1.4:
		var section := BoonePart.section_at(TORSO, y)
		var depth := section.z if z < 0.0 else section.w
		if pow(absf(x) / section.y, TORSO_POWER) + pow(absf(z) / depth, TORSO_POWER) <= 1.0:
			break
		y -= 0.001
	return y


# --- Head -----------------------------------------------------------------------------------

func _build_head() -> BoonePart:
	var part := BoonePart.new()
	part.loft(SKULL, SKIN, BoonePart.PLAIN, SKULL_POWER, 24)
	_add_hair(part)
	# Nose: a ridge with a rounded tip and nostrils.
	part.tube([Vector3(0, 1.728, -0.084), Vector3(0, 1.700, -0.094), Vector3(0, 1.680, -0.101)], 0.0095, SKIN, false, 8)
	part.ellipsoid(Vector3(0, 1.677, -0.099), Vector3(0.0125, 0.0115, 0.014), SKIN)
	for side: float in [-1.0, 1.0]:
		part.ellipsoid(Vector3(side * 0.011, 1.674, -0.089), Vector3(0.009, 0.008, 0.011), SKIN_SHADE, Basis.IDENTITY, 8, 6)
		part.ellipsoid(Vector3(side * 0.104, 1.711, 0.030), Vector3(0.013, 0.034, 0.022),
				SKIN, Basis(Vector3.UP, side * 0.35))
		part.ellipsoid(Vector3(side * 0.112, 1.711, 0.026), Vector3(0.008, 0.020, 0.012),
				SKIN_SHADE, Basis(Vector3.UP, side * 0.35), 8, 6)
		part.ellipsoid(Vector3(side * 0.023, 1.646, -0.079), Vector3(0.029, 0.0115, 0.010), MOUSTACHE,
				Basis(Vector3.UP, side * -0.35) * Basis(Vector3.BACK, side * -0.28))
	part.tube([Vector3(-0.027, 1.612, -0.0790), Vector3(-0.012, 1.608, -0.0845), Vector3(0.012, 1.608, -0.0845),
			Vector3(0.027, 1.612, -0.0790)], 0.0032, BROWN)
	# Straw in the left corner of the mouth.
	part.tube([Vector3(-0.022, 1.617, -0.085), Vector3(-0.072, 1.641, -0.135), Vector3(-0.118, 1.662, -0.178)], 0.0036, HAT)
	part.ellipsoid(Vector3(-0.126, 1.666, -0.186), Vector3(0.009, 0.009, 0.019), HAT_SHADE,
			Basis.looking_at(Vector3(-0.1, 0.045, -0.095)))
	_add_glasses(part)
	_add_hat(part)
	return part


func _add_hair(part: BoonePart) -> void:
	# Here x is the angle around the head instead of a distance.
	var around := func(angle: float, y: float, offset: float) -> Vector3:
		var at := BoonePart.ring_point(BoonePart.section_at(SKULL, y), angle, SKULL_POWER)
		var outward := Vector3(at.x, -maxf(1.62 - y, 0.0), at.z).normalized()
		return at + outward * offset
	for side: float in [-1.0, 1.0]:
		part.sheet(_beard_grid(around, side), _tint_grid(12, 14, BEARD), Vector3(side * 0.6, -0.3, -0.7))
	# Hair on the back of the head, from ear to ear.
	part.patch(_trapezoid(1.775, 1.590, PI - 1.42, PI + 1.42, PI - 0.95, PI + 0.95), around, 0.008, HAIR, 12, 6)


## Half of the beard: rises from the mouth to the ear.
func _beard_grid(around: Callable, side: float) -> Array[PackedVector3Array]:
	var grid: Array[PackedVector3Array] = []
	for i in 12:
		var v := i / 11.0
		var row := PackedVector3Array()
		for j in 14:
			var t := j / 13.0
			var top := lerpf(1.634, 1.690, smoothstep(0.25, 1.0, t))
			var bottom := lerpf(1.560, 1.600, t * t)
			var puff := minf(1.0, minf(v * 4.0, (1.0 - t) * 5.0))
			row.append(around.call(side * 1.62 * t, lerpf(top, bottom, v), 0.001 + 0.008 * puff))
		grid.append(row)
	return grid


func _tint_grid(rows: int, columns: int, color: Color) -> Array[PackedColorArray]:
	var result: Array[PackedColorArray] = []
	for i in rows:
		var row := PackedColorArray()
		row.resize(columns)
		row.fill(color)
		result.append(row)
	return result


func _lens_depth(x: float) -> float:
	return -0.1015 + 5.5 * x * x


## Aviator outline, flat on top and round below. up runs from -1 to 1.
func _lens_height(up: float) -> float:
	return 1.725 + (minf(up, 0.62) * 0.030 if up > 0.0 else up * 0.034)


func _lens_width(up: float) -> float:
	return lerpf(0.0305, 0.026, clampf(-up, 0.0, 1.0))


func _add_glasses(part: BoonePart) -> void:
	for side: float in [-1.0, 1.0]:
		var outline := PackedVector3Array()
		for i in 20:
			var angle := TAU * i / 20.0
			var x := 0.0405 + cos(angle) * _lens_width(sin(angle))
			outline.append(Vector3(side * x, _lens_height(sin(angle)), _lens_depth(x)))
		part.tube(outline, 0.0030, GOLD, true, 6)
		_add_lens(part, side)
		part.tube([Vector3(side * 0.070, 1.738, _lens_depth(0.070)), Vector3(side * 0.094, 1.736, -0.052),
				Vector3(side * 0.103, 1.728, 0.018)], 0.0026, GOLD)
	part.tube([Vector3(-0.011, 1.738, _lens_depth(0.011)), Vector3(0, 1.740, _lens_depth(0.0) - 0.002),
			Vector3(0.011, 1.738, _lens_depth(0.011))], 0.0028, GOLD)


func _add_lens(part: BoonePart, side: float) -> void:
	var grid: Array[PackedVector3Array] = []
	var colors: Array[PackedColorArray] = []
	for i in 9:
		var t := i / 8.0
		var up := lerpf(0.62, -1.0, t)
		var wide := sqrt(maxf(1.0 - up * up, 0.0)) * _lens_width(up)
		var color := Color("2fb8bd").lerp(Color("7c50d2"), clampf(t * 1.9, 0.0, 1.0))
		color = color.lerp(Color("e8589c"), clampf(t * 2.1 - 1.1, 0.0, 1.0))
		color.a = BoonePart.LENS
		var row := PackedVector3Array()
		var tints := PackedColorArray()
		for j in 7:
			var x := 0.0405 + wide * (j / 3.0 - 1.0)
			row.append(Vector3(side * x, _lens_height(up), _lens_depth(x)))
			tints.append(color)
		grid.append(row)
		colors.append(tints)
	part.sheet(grid, colors, Vector3.FORWARD)


func _add_hat(part: BoonePart) -> void:
	var crease := func(at: Vector3) -> Vector3:
		var high := smoothstep(1.89, 1.95, at.y)
		return at - Vector3(0, high * exp(-pow(at.x / 0.030, 2.0)) * 0.007, 0)
	part.loft([Vector4(1.951, 0.012, 0.012, 0.012), Vector4(1.949, 0.034, 0.040, 0.040),
			Vector4(1.942, 0.055, 0.062, 0.062), Vector4(1.928, 0.075, 0.080, 0.080),
			Vector4(1.905, 0.092, 0.094, 0.093), Vector4(1.875, 0.103, 0.102, 0.102),
			Vector4(1.826, 0.110, 0.107, 0.108), Vector4(1.800, 0.111, 0.108, 0.109)],
			HAT, BoonePart.PLAIN, 2.0, 28, Vector3.ZERO, crease)
	part.loft([Vector4(1.828, 0.1125, 0.1095, 0.1105), Vector4(1.800, 0.1145, 0.1115, 0.1125)],
			BROWN, BoonePart.PLAIN, 2.0, 28)
	# Lining that closes the hat from below.
	part.loft([Vector4(1.800, 0.111, 0.108, 0.109), Vector4(1.782, 0.111, 0.108, 0.109)],
			HAT_SHADE, BoonePart.PLAIN, 2.0, 20)
	var band := func(x: float, y: float, offset: float) -> Vector3:
		return Vector3(x, y, -sqrt(0.0128 - x * x) - offset)
	part.patch(_rect(1.828, 1.806, 0.066, 0.086), band, 0.004, YELLOW, 2, 2)
	for is_top: bool in [true, false]:
		var grid: Array[PackedVector3Array] = []
		for i in 6:
			var row := PackedVector3Array()
			for j in 37:
				row.append(_brim_point(i / 5.0, TAU * (j % 36) / 36.0, is_top))
			grid.append(row)
		part.sheet(grid, _tint_grid(6, 37, HAT if is_top else HAT_SHADE), Vector3.UP if is_top else Vector3.DOWN)
	var rim := PackedVector3Array()
	for j in 36:
		var angle := TAU * j / 36.0
		rim.append((_brim_point(1.0, angle, true) + _brim_point(1.0, angle, false)) * 0.5)
	part.tube(rim, 0.0038, HAT, true, 5)


## The brim sags halfway and curls up at the edge, most at the sides.
func _brim_point(t: float, angle: float, is_top: bool) -> Vector3:
	var drop := lerpf(0.030, 0.004, pow(sin(angle), 2.0)) * pow(t, 1.5) + 0.020 * sin(PI * t)
	var thickness := 0.0 if is_top else lerpf(0.022, 0.004, t)
	return Vector3(sin(angle) * lerpf(0.095, 0.258, t), 1.808 - drop - thickness,
			-cos(angle) * lerpf(0.095, 0.250, t))


# --- Limbs ----------------------------------------------------------------------------------

func _build_upper_arm() -> BoonePart:
	var part := BoonePart.new()
	part.loft([Vector4(1.480, 0.012, 0.018, 0.018), Vector4(1.473, 0.028, 0.038, 0.038),
			Vector4(1.450, 0.041, 0.054, 0.054), Vector4(1.400, 0.050, 0.061, 0.061),
			Vector4(1.330, 0.050, 0.059, 0.059), Vector4(1.170, 0.048, 0.054, 0.054),
			Vector4(1.130, 0.046, 0.051, 0.051)], SHIRT, BoonePart.PLAID, 2.1, 16)
	return part


func _build_forearm(side: float) -> BoonePart:
	var part := BoonePart.new()
	# Rolled sleeve. It belongs to the elbow, so it also hides the joint.
	part.loft([Vector4(1.180, 0.040, 0.044, 0.044), Vector4(1.174, 0.050, 0.055, 0.055),
			Vector4(1.160, 0.054, 0.059, 0.059), Vector4(1.130, 0.054, 0.059, 0.059),
			Vector4(1.117, 0.050, 0.055, 0.055), Vector4(1.112, 0.038, 0.042, 0.042)],
			SHIRT_DARK, BoonePart.PLAIN, 2.2, 16)
	part.loft([Vector4(1.130, 0.036, 0.038, 0.038), Vector4(1.060, 0.036, 0.039, 0.039),
			Vector4(0.960, 0.031, 0.035, 0.035), Vector4(0.870, 0.025, 0.030, 0.030),
			Vector4(0.840, 0.024, 0.029, 0.029)], SKIN, BoonePart.PLAIN, 2.0, 14)
	part.ellipsoid(Vector3(0, 0.803, -0.002), Vector3(0.033, 0.061, 0.040), SKIN, Basis.IDENTITY, 12, 8)
	part.ellipsoid(Vector3(side * -0.012, 0.820, -0.036), Vector3(0.013, 0.034, 0.014), SKIN,
			Basis(Vector3.RIGHT, 0.35), 10, 6)
	return part


func _build_thigh(side: float) -> BoonePart:
	var part := BoonePart.new()
	part.loft(THIGH, DENIM, BoonePart.PLAIN, LEG_POWER, 18)
	var front := _on(THIGH, LEG_POWER, true)
	var back := _on(THIGH, LEG_POWER, false)
	part.patch(_rect(0.885, 0.800, -0.045, 0.045), back, 0.009, DENIM_DARK, 5, 4)
	if side > 0.0:
		part.patch(_rect(0.606, 0.510, -0.042, 0.042), front, 0.006, PATCH, 5, 4)
		_stitch(part, front, 0.598, 0.518, -0.035, 0.035, 0.0075)
	else:
		part.patch(_trapezoid(0.925, 0.806, -0.036, 0.034, -0.012, 0.018), back, 0.017, BANDANA, 4, 5)
		for dot: Vector2 in [Vector2(-0.010, 0.890), Vector2(0.012, 0.868), Vector2(-0.004, 0.846)]:
			part.ellipsoid(back.call(dot.x, dot.y, 0.017), Vector3(0.0055, 0.0055, 0.002), CREAM, Basis.IDENTITY, 8, 4)
	return part


func _build_shin() -> BoonePart:
	var part := BoonePart.new()
	part.loft(SHIN, DENIM, BoonePart.PLAIN, LEG_POWER, 18)
	part.loft([Vector4(0.200, 0.060, 0.064, 0.067), Vector4(0.196, 0.070, 0.074, 0.077),
			Vector4(0.186, 0.073, 0.077, 0.080), Vector4(0.150, 0.073, 0.077, 0.080),
			Vector4(0.140, 0.069, 0.073, 0.076), Vector4(0.137, 0.055, 0.060, 0.062)],
			DENIM_LIGHT, BoonePart.PLAIN, LEG_POWER, 20)
	return part


func _build_foot(side: float) -> BoonePart:
	var part := BoonePart.new()
	var center := Vector3(side * 0.006, 0, 0)
	part.loft([Vector4(0.190, 0.054, 0.058, 0.064), Vector4(0.152, 0.066, 0.071, 0.074),
			Vector4(0.145, 0.074, 0.104, 0.090), Vector4(0.120, 0.076, 0.121, 0.092),
			Vector4(0.085, 0.077, 0.131, 0.093), Vector4(0.030, 0.077, 0.134, 0.093)],
			BOOT, BoonePart.PLAIN, 2.6, 18, center)
	part.loft([Vector4(0.036, 0.078, 0.134, 0.094), Vector4(0.032, 0.083, 0.144, 0.101),
			Vector4(0.006, 0.083, 0.144, 0.101), Vector4(0.000, 0.079, 0.138, 0.097)],
			SOLE, BoonePart.PLAIN, 2.8, 18, center)
	return part
