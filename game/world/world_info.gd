class_name WorldInfo
extends RefCounted
## Contents of world.json: bounds, chunk list, minimap bounds and named places.

const CHUNK_SIZE: float = 256.0

## Playable area, x and z in meters.
var bounds: Rect2 = Rect2()
var minimap_bounds: Rect2 = Rect2()
var chunks: Dictionary[Vector2i, bool] = {}
var places: Array[Place] = []


class Place:
	extends RefCounted
	var name: String = ""
	var position: Vector3 = Vector3.ZERO
	var yaw: float = 0.0


## Returns null when the file is missing or broken.
static func load_from(path: String) -> WorldInfo:
	if not FileAccess.file_exists(path):
		return null
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return from_dictionary(data) if data is Dictionary else null


static func from_dictionary(data: Dictionary) -> WorldInfo:
	var info := WorldInfo.new()
	info.bounds = _to_rect(data["bounds"])
	for item: Array in data["chunks"]:
		info.chunks[Vector2i(int(item[0]), int(item[1]))] = true
	var minimap: Dictionary = data.get("minimap", {})
	info.minimap_bounds = _to_rect(minimap["bounds"]) if minimap.has("bounds") else info.bounds
	for item: Dictionary in data.get("places", []):
		var place := Place.new()
		place.name = item["name"]
		place.position = Vector3(item["x"], 0.0, item["z"])
		place.yaw = item.get("yaw", 0.0)
		info.places.append(place)
	return info


static func get_chunk_at(position: Vector3) -> Vector2i:
	return Vector2i(floori(position.x / CHUNK_SIZE), floori(position.z / CHUNK_SIZE))


## Distance on the ground from a position to the nearest edge of a chunk, 0 inside it.
static func get_chunk_distance(chunk: Vector2i, position: Vector3) -> float:
	var at := Vector2(position.x, position.z)
	var low := Vector2(chunk) * CHUNK_SIZE
	return at.distance_to(at.clamp(low, low + Vector2.ONE * CHUNK_SIZE))


## Area covered by chunks, which can be larger than the playable bounds.
func get_chunk_area() -> Rect2:
	var area := Rect2()
	for chunk in chunks:
		var rect := Rect2(Vector2(chunk) * CHUNK_SIZE, Vector2.ONE * CHUNK_SIZE)
		area = rect if area.size == Vector2.ZERO else area.merge(rect)
	return area


static func _to_rect(values: Array) -> Rect2:
	var low := Vector2(values[0], values[1])
	return Rect2(low, Vector2(values[2], values[3]) - low)
