class_name GroundKind
extends RefCounted
## What the ground of one baked chunk is made of, per spot. Built once from the named surfaces of its meshes,
## see tools/godot_scripts/bake_world.gd: the surfaces of a chunk never overlap.

const GROUND_NODE: String = "Ground"
const WATER_NODE: String = "Water"
const WATER: String = "water"
## Size of the squares in which the triangles are sorted, in meters.
const CELL: float = 8.0
const NEAR_DIRECTIONS: int = 8
const EDGE_STEP := Vector2(0.013, 0.007)

var _kinds: PackedStringArray = []
## Three corners per triangle, x and z inside the chunk.
var _corners: PackedVector2Array = []
var _kind_of: PackedByteArray = []
## Numbers of the triangles that touch a square.
var _cells: Dictionary[Vector2i, Array] = {}


## Copies the wanted surfaces out of a chunk. Must run on the main thread.
static func read_surfaces(chunk: Node3D, wanted: PackedStringArray) -> Array[Dictionary]:
	var surfaces: Array[Dictionary] = []
	for node_name: String in [GROUND_NODE, WATER_NODE]:
		var instance := chunk.get_node_or_null(node_name) as MeshInstance3D
		var mesh := instance.mesh as ArrayMesh if instance != null else null
		if mesh == null:
			continue
		for index in mesh.get_surface_count():
			var kind := mesh.surface_get_name(index)
			if kind in wanted:
				var arrays := mesh.surface_get_arrays(index)
				surfaces.append({"kind": kind, "points": arrays[Mesh.ARRAY_VERTEX], "indices": arrays[Mesh.ARRAY_INDEX]})
	return surfaces


## Sorts the triangles into squares. Touches no nodes, so it can run in a thread.
static func build(surfaces: Array[Dictionary]) -> GroundKind:
	var ground := GroundKind.new()
	for surface in surfaces:
		var kind := ground._kinds.find(str(surface["kind"]))
		if kind < 0:
			kind = ground._kinds.size()
			ground._kinds.append(str(surface["kind"]))
		var points: PackedVector3Array = surface["points"]
		var indices: PackedInt32Array = surface["indices"]
		for start in range(0, indices.size() - 2, 3):
			var a := points[indices[start]]
			var b := points[indices[start + 1]]
			var c := points[indices[start + 2]]
			var triangle := ground._kind_of.size()
			ground._kind_of.append(kind)
			ground._corners.append_array([Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(c.x, c.z)])
			var low := Vector2i((Vector2(minf(a.x, minf(b.x, c.x)), minf(a.z, minf(b.z, c.z))) / CELL).floor())
			var high := Vector2i((Vector2(maxf(a.x, maxf(b.x, c.x)), maxf(a.z, maxf(b.z, c.z))) / CELL).floor())
			for x in range(low.x, high.x + 1):
				for y in range(low.y, high.y + 1):
					var cell := Vector2i(x, y)
					if not ground._cells.has(cell):
						ground._cells[cell] = []
					ground._cells[cell].append(triangle)
	return ground


## The name of the surface at a spot inside the chunk, empty when none of the wanted ones is there.
func get_kind(at: Vector2) -> String:
	# A spot exactly on the edge between two triangles is in neither: look a little beside it.
	for spot: Vector2 in [at, at + EDGE_STEP]:
		var triangles: Array = _cells.get(Vector2i((spot / CELL).floor()), [])
		for triangle: int in triangles:
			if Geometry2D.point_is_inside_triangle(
					spot, _corners[triangle * 3], _corners[triangle * 3 + 1], _corners[triangle * 3 + 2]):
				return _kinds[_kind_of[triangle]]
	return ""


## Whether a surface of this kind lies within about this distance. Looks only inside the own chunk.
func is_near(at: Vector2, kind: String, distance: float) -> bool:
	for step in NEAR_DIRECTIONS:
		var direction := Vector2.from_angle(TAU * step / NEAR_DIRECTIONS)
		for share: float in [0.35, 0.7, 1.0]:
			if get_kind(at + direction * distance * share) == kind:
				return true
	return false
