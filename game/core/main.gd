extends Control
## Entry point of the game. Shows the title and handles automated runs.

const AUTOMATED_RUN_FRAMES: int = 60

@onready var _title: Label = %Title
@onready var _version: Label = %Version


func _ready() -> void:
	_title.text = ProjectSettings.get_setting("application/config/name")
	_version.text = tr("MAIN_VERSION") % ProjectSettings.get_setting("application/config/version")
	var options := LaunchOptions.from_args(OS.get_cmdline_user_args())
	if options.is_automated():
		_finish_automated_run(options)


func _finish_automated_run(options: LaunchOptions) -> void:
	for i in AUTOMATED_RUN_FRAMES:
		await get_tree().process_frame
	var exit_code := 0
	if not options.screenshot_path.is_empty():
		await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		if image.save_png(options.screenshot_path) != OK:
			exit_code = 1
	print("Automated run finished with code %d" % exit_code)
	get_tree().quit(exit_code)
