extends SceneTree
## Generates the meshes of the cars and the sound of the horn. Run after changing a car type:
## godot --headless --path game -s res://traffic/build_cars.gd

const FOLDER: String = "res://traffic"
const RATE: int = 22050
const HORN_SECONDS: float = 0.55


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER + "/meshes")
	var settings: TrafficSettings = load(FOLDER + "/traffic_settings.tres")
	for type in settings.types:
		var meshes := CarBuilder.build_all(type, load(FOLDER + "/car_material.tres") as Material,
				load(FOLDER + "/glass_material.tres") as Material)
		var counts := PackedStringArray()
		for part in meshes:
			_save(meshes[part], "%s/meshes/%s_%s.res" % [FOLDER, type.id, part])
			counts.append("%s %.0f" % [part, meshes[part].surface_get_array_index_len(0) / 3.0])
		print("%s, triangles: %s" % [type.id, ", ".join(counts)])
	_save(_create_horn(), FOLDER + "/horn.res")
	quit()


func _save(resource: Resource, path: String) -> void:
	if ResourceSaver.save(resource, path, ResourceSaver.FLAG_COMPRESS) != OK:
		push_error("Cannot save " + path)


## Two tones with overtones, like a small car.
static func _create_horn() -> AudioStreamWAV:
	var count := floori(HORN_SECONDS * RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var time := float(i) / RATE
		var volume := minf(time / 0.02, 1.0) * minf((HORN_SECONDS - time) / 0.05, 1.0)
		var value := 0.0
		for tone: float in [415.0, 523.0]:
			for overtone in range(1, 6):
				value += sin(TAU * tone * overtone * time) / overtone
		data.encode_s16(i * 2, roundi(clampf(value * 0.16, -1.0, 1.0) * volume * 20000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	return stream
