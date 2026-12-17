class_name LaunchOptions
extends RefCounted
## Reads the options passed after "--" on the command line.
##
## --smoke-test         quit with code 0 after the main scene has run some frames
## --screenshot=<path>  save a screenshot after some frames and quit

var smoke_test: bool = false
var screenshot_path: String = ""


static func from_args(args: PackedStringArray) -> LaunchOptions:
	var options := LaunchOptions.new()
	for arg in args:
		if arg == "--smoke-test":
			options.smoke_test = true
		elif arg.begins_with("--screenshot="):
			options.screenshot_path = arg.trim_prefix("--screenshot=")
	return options


func is_automated() -> bool:
	return smoke_test or not screenshot_path.is_empty()
