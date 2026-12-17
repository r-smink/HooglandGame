class_name BoonePart
extends RefCounted
## Builds one smooth mesh from lofts, patches, tubes and ellipsoids.
## A section is (y, half width x, depth to the front, depth to the back). Front is -Z.

const PLAIN: float = 1.0
const PLAID: float = 0.5
const LENS: float = 0.0

const NO_UV: PackedVector2Array = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]

var _tool := SurfaceTool.new()
var _group: int = 0


func _init() -> void:
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)


func commit(material: Material) -> ArrayMesh:
	_tool.generate_normals()
	_tool.index()
	_tool.set_material(material)
	return _tool.commit()


func _vertex(at: Vector3, color: Color, uv: Vector2) -> void:
	_tool.set_smooth_group(_group)
	_tool.set_color(color)
	_tool.set_uv(uv)
	_tool.add_vertex(at)


func _triangle(points: PackedVector3Array, outward: Vector3, colors: PackedColorArray,
		uvs: PackedVector2Array) -> void:
	var cross := (points[1] - points[0]).cross(points[2] - points[0])
	if cross.length_squared() < 1e-16:
		return
	# Godot sees clockwise triangles as front faces.
	var order: Array[int] = [0, 1, 2]
	if cross.dot(outward) > 0.0:
		order = [0, 2, 1]
	for i in order:
		_vertex(points[i], colors[i], uvs[i])


func _quad(p: PackedVector3Array, outward: Vector3, tint: Color, uv: PackedVector2Array) -> void:
	var tints: PackedColorArray = [tint, tint, tint]
	_triangle([p[0], p[1], p[2]], outward, tints, [uv[0], uv[1], uv[2]])
	_triangle([p[0], p[2], p[3]], outward, tints, [uv[0], uv[2], uv[3]])


# --- Sections -------------------------------------------------------------------------------

## Interpolates the section table at a height. The table runs from top to bottom.
static func section_at(sections: Array[Vector4], y: float) -> Vector4:
	if y >= sections[0].x:
		return sections[0]
	for i in range(1, sections.size()):
		if y >= sections[i].x:
			var high := sections[i - 1]
			var low := sections[i]
			return high.lerp(low, (high.x - y) / maxf(high.x - low.x, 1e-6))
	return sections[-1]


## Point on a section by angle. 0 is the front, PI / 2 is +X.
static func ring_point(section: Vector4, angle: float, power: float) -> Vector3:
	var s := sin(angle)
	var c := cos(angle)
	var x := signf(s) * pow(absf(s), 2.0 / power) * section.y
	var depth := section.z if c >= 0.0 else section.w
	return Vector3(x, section.x, -signf(c) * pow(absf(c), 2.0 / power) * depth)


## Point on the front or back surface at a given x, moved out by offset.
static func surface_point(sections: Array[Vector4], power: float, x: float, y: float,
		front: bool, offset: float) -> Vector3:
	var section := section_at(sections, y)
	var ratio := minf(absf(x) / section.y, 0.995)
	var limit := section.z if front else section.w
	var depth := limit * pow(1.0 - pow(ratio, power), 1.0 / power)
	var z := -depth if front else depth
	var normal := Vector3(x / (section.y * section.y), 0.0, z / (limit * limit)).normalized()
	return Vector3(clampf(x, -section.y, section.y), y, z) + normal * offset


# --- Shapes ---------------------------------------------------------------------------------

func loft(sections: Array[Vector4], color: Color, look: float = PLAIN, power: float = 2.2,
		segments: int = 20, center: Vector3 = Vector3.ZERO, warp: Callable = Callable()) -> void:
	_group += 1
	var tint := Color(color, look)
	var girth: float = 0.0
	for section in sections:
		girth = maxf(girth, section.y)
	var rows: Array[PackedVector3Array] = []
	for section in sections:
		var row := PackedVector3Array()
		for j in segments + 1:
			var at := ring_point(section, TAU * (j % segments) / segments, power)
			if warp.is_valid():
				at = warp.call(at)
			row.append(at + center)
		rows.append(row)
	for i in rows.size() - 1:
		var axis := Vector3(0, (sections[i].x + sections[i + 1].x) * 0.5, 0) + center
		for j in segments:
			var points: PackedVector3Array = [rows[i][j], rows[i][j + 1], rows[i + 1][j + 1], rows[i + 1][j]]
			var outward := (points[0] + points[2]) * 0.5 - axis
			# Nearly flat steps face up or down instead of sideways.
			outward.y += (sections[i + 1].y - sections[i].y) * 2.0
			var u0 := TAU * j / segments * girth
			var u1 := TAU * (j + 1) / segments * girth
			_quad(points, outward, tint, [Vector2(u0, points[0].y), Vector2(u1, points[1].y),
					Vector2(u1, points[2].y), Vector2(u0, points[3].y)])
	_cap(rows[0], Vector3.UP, tint)
	_cap(rows[-1], Vector3.DOWN, tint)


func _cap(row: PackedVector3Array, outward: Vector3, tint: Color) -> void:
	var middle := Vector3.ZERO
	for j in row.size() - 1:
		middle += row[j]
	middle /= row.size() - 1
	for j in row.size() - 1:
		_triangle([middle, row[j], row[j + 1]], outward, [tint, tint, tint],
				[Vector2(middle.x, middle.z), Vector2(row[j].x, row[j].z), Vector2(row[j + 1].x, row[j + 1].z)])


func ellipsoid(center: Vector3, radii: Vector3, color: Color, turn: Basis = Basis.IDENTITY,
		segments: int = 12, rings: int = 8) -> void:
	_group += 1
	for i in rings:
		for j in segments:
			var corners := PackedVector3Array()
			for step: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, 0)]:
				var polar := PI * (i + step.x) / rings
				var around := TAU * ((j + step.y) % segments) / segments
				var unit := Vector3(sin(polar) * cos(around), cos(polar), sin(polar) * sin(around))
				corners.append(center + turn * (unit * radii))
			_quad(corners, (corners[0] + corners[2]) * 0.5 - center, Color(color, PLAIN), NO_UV)


func tube(path: PackedVector3Array, radius: float, color: Color, closed: bool = false,
		segments: int = 6) -> void:
	_group += 1
	var count := path.size()
	var rows: Array[PackedVector3Array] = []
	for i in count:
		var before := path[posmod(i - 1, count)] if closed else path[maxi(i - 1, 0)]
		var after := path[(i + 1) % count] if closed else path[mini(i + 1, count - 1)]
		var along := (after - before).normalized()
		var side := along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.BACK).normalized()
		var up := side.cross(along)
		var row := PackedVector3Array()
		for j in segments + 1:
			var angle := TAU * (j % segments) / segments
			row.append(path[i] + (side * cos(angle) + up * sin(angle)) * radius)
		rows.append(row)
	for i in (count if closed else count - 1):
		var next := (i + 1) % count
		for j in segments:
			var corners: PackedVector3Array = [rows[i][j], rows[i][j + 1], rows[next][j + 1], rows[next][j]]
			_quad(corners, (corners[0] + corners[2] - path[i] - path[next]) * 0.5, Color(color, PLAIN), NO_UV)


## Cloth piece on a surface. `outline` maps v (0 top, 1 bottom) to Vector3(y, x left, x right).
## `surface` maps (x, y, offset) to a point. A thick piece gets side walls down to the surface.
func patch(outline: Callable, surface: Callable, offset: float, color: Color,
		columns: int = 6, rows: int = 8, is_thick: bool = true) -> void:
	_group += 1
	var grid: Array[PackedVector3Array] = []
	for i in rows + 3:
		var span: Vector3 = outline.call(clampf(float(i - 1) / rows, 0.0, 1.0))
		var row := PackedVector3Array()
		for j in columns + 3:
			var x := lerpf(span.y, span.z, clampf(float(j - 1) / columns, 0.0, 1.0))
			var is_edge := i == 0 or j == 0 or i == rows + 2 or j == columns + 2
			row.append(surface.call(x, span.x, -0.002 if is_edge else offset))
		grid.append(row)
	var middle_span: Vector3 = outline.call(0.5)
	var middle: Vector3 = surface.call((middle_span.y + middle_span.z) * 0.5, middle_span.x, 0.0)
	for i in rows + 2:
		for j in columns + 2:
			var is_wall := i == 0 or j == 0 or i == rows + 1 or j == columns + 1
			if is_wall and not is_thick:
				continue
			var span: Vector3 = outline.call(clampf((i - 0.5) / rows, 0.0, 1.0))
			var x := lerpf(span.y, span.z, clampf((j - 0.5) / columns, 0.0, 1.0))
			var high: Vector3 = surface.call(x, span.x, 0.05)
			var low: Vector3 = surface.call(x, span.x, 0.0)
			var corners: PackedVector3Array = [grid[i][j], grid[i][j + 1], grid[i + 1][j + 1], grid[i + 1][j]]
			var outward := high - low
			if is_wall:
				# Walls face away from the middle of the piece.
				var away := (corners[0] + corners[1] + corners[2] + corners[3]) * 0.25 - middle
				outward = away - outward.normalized() * away.dot(outward.normalized())
			_quad(corners, outward, Color(color, PLAIN), NO_UV)


## Flat band along a path, with a surface normal per point.
func strip(path: PackedVector3Array, normals: PackedVector3Array, half_width: float, thickness: float,
		color: Color) -> void:
	_group += 1
	var rows: Array[PackedVector3Array] = []
	for i in path.size():
		var along := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		var side := along.cross(normals[i]).normalized() * half_width
		var lift := normals[i] * thickness
		var down := -normals[i] * 0.004
		rows.append([path[i] - side + down, path[i] - side * 0.9 + lift,
				path[i] + side * 0.9 + lift, path[i] + side + down])
	for i in path.size() - 1:
		for j in 3:
			var corners: PackedVector3Array = [rows[i][j], rows[i][j + 1], rows[i + 1][j + 1], rows[i + 1][j]]
			var sideways := (rows[i][3] - rows[i][0]) * (j - 1)
			_quad(corners, normals[i] * 0.01 + sideways, Color(color, PLAIN), NO_UV)


## Free grid of points with a color per point, visible from the outward side.
func sheet(grid: Array[PackedVector3Array], colors: Array[PackedColorArray], outward: Vector3) -> void:
	_group += 1
	for i in grid.size() - 1:
		for j in grid[i].size() - 1:
			_triangle([grid[i][j], grid[i][j + 1], grid[i + 1][j + 1]], outward,
					[colors[i][j], colors[i][j + 1], colors[i + 1][j + 1]], NO_UV)
			_triangle([grid[i][j], grid[i + 1][j + 1], grid[i + 1][j]], outward,
					[colors[i][j], colors[i + 1][j + 1], colors[i + 1][j]], NO_UV)
