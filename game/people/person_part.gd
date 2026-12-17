class_name PersonPart
extends BoonePart
## A BoonePart whose colors belong to a slot that every person fills in differently.

const SKIN: float = 1.0 / 16.0
const HAIR: float = 2.0 / 16.0
const TOP: float = 3.0 / 16.0
const BOTTOM: float = 4.0 / 16.0
const SHOES: float = 5.0 / 16.0
const HAT: float = 6.0 / 16.0
const FIXED: float = 1.0

## Slot of everything that is added next.
var slot: float = FIXED


func _vertex(at: Vector3, color: Color, uv: Vector2) -> void:
	super(at, Color(color, slot), uv)


## Closed around a center: every quad faces away from it. Columns get the shades in turn.
## The last row is a rim that can be seen from both sides.
func shell(grid: Array[PackedVector3Array], center: Vector3, shades: PackedColorArray) -> void:
	_group += 1
	for i in grid.size() - 1:
		for j in grid[i].size() - 1:
			var corners: PackedVector3Array = [grid[i][j], grid[i][j + 1], grid[i + 1][j + 1], grid[i + 1][j]]
			var outward := (corners[0] + corners[2]) * 0.5 - center
			_quad(corners, outward, shades[j % shades.size()], NO_UV)
			if i == grid.size() - 2:
				_quad(corners, -outward, shades[j % shades.size()], NO_UV)


## Flat piece with a bottom, for brims and visors.
func slab(grid: Array[PackedVector3Array], thickness: float, color: Color) -> void:
	for is_top: bool in [true, false]:
		_group += 1
		for i in grid.size() - 1:
			for j in grid[i].size() - 1:
				var corners: PackedVector3Array = [grid[i][j], grid[i][j + 1], grid[i + 1][j + 1], grid[i + 1][j]]
				if not is_top:
					for k in 4:
						corners[k].y -= thickness
				_quad(corners, Vector3.UP if is_top else Vector3.DOWN, color if is_top else color.darkened(0.2), NO_UV)
	_group += 1
	var edge := grid[-1]
	var down := Vector3(0, -thickness, 0)
	for j in edge.size() - 1:
		var corners: PackedVector3Array = [edge[j], edge[j + 1], edge[j + 1] + down, edge[j] + down]
		_quad(corners, (edge[j] + edge[j + 1]) * 0.5 * Vector3(1, 0, 1), color, NO_UV)
