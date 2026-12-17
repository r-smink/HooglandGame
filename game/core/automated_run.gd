class_name AutomatedRun
extends Node
## Runs the game without a person: smoke test, screenshot or benchmark. Quits when done.

const SETTLE_SECONDS: float = 1.0
const DRIVE_SECONDS: float = 4.0
const BENCHMARK_SECONDS: float = 10.0

var options: LaunchOptions
var player: Player
var vehicle: RaycastVehicle

var _frame_times: PackedFloat64Array = []
var _is_measuring: bool = false


func _ready() -> void:
	await get_tree().create_timer(SETTLE_SECONDS).timeout
	if options.drive:
		player.enter_vehicle(vehicle)
		Input.action_press("vehicle_accelerate")
		await get_tree().create_timer(DRIVE_SECONDS).timeout
	if options.walk:
		Input.action_press("move_forward")
		Input.action_press("sprint")
		await get_tree().create_timer(SETTLE_SECONDS).timeout
	var exit_code := 0
	if options.benchmark:
		await _measure()
	if not options.screenshot_path.is_empty():
		await RenderingServer.frame_post_draw
		if get_viewport().get_texture().get_image().save_png(options.screenshot_path) != OK:
			exit_code = 1
	print("Automated run finished with code %d" % exit_code)
	get_tree().quit(exit_code)


func _process(delta: float) -> void:
	if _is_measuring:
		_frame_times.append(delta)


func _measure() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_is_measuring = true
	await get_tree().create_timer(BENCHMARK_SECONDS).timeout
	_is_measuring = false
	_frame_times.sort()
	var total := 0.0
	for time in _frame_times:
		total += time
	var slow_frame := _frame_times[int(_frame_times.size() * 0.99)]
	print("Benchmark: %.0f fps average, %.0f fps at the slowest 1 percent, window %s" % [
		_frame_times.size() / total, 1.0 / slow_frame, DisplayServer.window_get_size()])
	var freezes := 0
	for time in _frame_times:
		freezes += int(time > 0.05)
	var megabyte := 1048576.0
	print("Memory: textures %.0f MB, buffers %.0f MB, total %.0f MB. %d frames above 50 ms" % [
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / megabyte,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) / megabyte,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / megabyte, freezes])
