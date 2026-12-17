class_name LaunchOptions
extends RefCounted
## Reads the options passed after "--" on the command line.
##
## --smoke-test         quit with code 0 after the main scene has run for a moment
## --screenshot=<path>  save a screenshot and quit
## --walk               run forward first, for use with the other options
## --benchmark          measure the frame rate without vsync and quit
## --place=<number>     start at this place of world.json
## --drive              drive the car first, for use with the other options

var smoke_test: bool = false
var benchmark: bool = false
var drive: bool = false
var walk: bool = false
var place: int = 0
var screenshot_path: String = ""


static func from_args(args: PackedStringArray) -> LaunchOptions:
	var options := LaunchOptions.new()
	for arg in args:
		if arg == "--smoke-test":
			options.smoke_test = true
		elif arg == "--benchmark":
			options.benchmark = true
		elif arg == "--drive":
			options.drive = true
		elif arg == "--walk":
			options.walk = true
		elif arg.begins_with("--place="):
			options.place = arg.trim_prefix("--place=").to_int()
		elif arg.begins_with("--screenshot="):
			options.screenshot_path = arg.trim_prefix("--screenshot=")
	return options


func is_automated() -> bool:
	return smoke_test or benchmark or not screenshot_path.is_empty()
