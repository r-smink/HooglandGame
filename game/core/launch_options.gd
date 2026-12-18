class_name LaunchOptions
extends RefCounted
## Reads the options passed after "--" on the command line.
##
## --smoke-test         quit with code 0 after the main scene has run for a moment
## --screenshot=<path>  save a screenshot and quit
## --at=<point name>     start at a point of points.json, with the car beside the player
## --home=<household>    start inside a home, add /<spot> for a place in it
## --mission=<id>        start with this mission
## --tractor             use the tractor for --drive
## --hero=<id>          play a new game as this friend, without the choice. A saved game keeps its own hero.
##                      Without it an automated run plays as Cast.DEFAULT_HERO (jorrit)
## --select             show the choice, also in an automated run. --hero picks who is in front
## --walk               run forward first, for use with the other options
## --benchmark          measure the frame rate without vsync and quit
## --hour=<0 to 24>     set the clock, for example 22 or 6.5
## --give=<items>      put items in the pockets: fishing_rod,corn:5,worms:3
## --skill=<levels>    set levels of activities: fishing:5
## --place=<number>     start at this place of world.json
## --drive              drive the car first, for use with the other options
## Read by their own parts: --ebike, --phone[=<app>|notice], --waypoint=x,z[,map], --scanner-demo=<2|3>

var smoke_test: bool = false
var benchmark: bool = false
var drive: bool = false
var walk: bool = false
var place: int = 0
var point: String = ""
var home: StringName = &""
var home_spot: String = ""
var mission: StringName = &""
var tractor: bool = false
var hero: StringName = &""
var select: bool = false
## Negative keeps the clock as it is.
var hour: float = -1.0
## Item to count.
var give: Dictionary[StringName, float] = {}
## Skill to level.
var skills: Dictionary[StringName, int] = {}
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
		elif arg.begins_with("--hour="):
			options.hour = arg.trim_prefix("--hour=").to_float()
		elif arg.begins_with("--give="):
			for part in arg.trim_prefix("--give=").split(",", false):
				options.give[StringName(part.get_slice(":", 0))] = part.get_slice(":", 1).to_float() if ":" in part else 1.0
		elif arg.begins_with("--skill="):
			for part in arg.trim_prefix("--skill=").split(",", false):
				options.skills[StringName(part.get_slice(":", 0))] = part.get_slice(":", 1).to_int()
		elif arg.begins_with("--at="):
			options.point = arg.trim_prefix("--at=")
		elif arg.begins_with("--home="):
			var parts := arg.trim_prefix("--home=").split("/")
			options.home = StringName(parts[0])
			options.home_spot = parts[1] if parts.size() > 1 else ""
		elif arg.begins_with("--mission="):
			options.mission = StringName(arg.trim_prefix("--mission="))
		elif arg.begins_with("--hero="):
			options.hero = StringName(arg.trim_prefix("--hero="))
		elif arg == "--select":
			options.select = true
		elif arg == "--tractor":
			options.tractor = true
		elif arg.begins_with("--place="):
			options.place = arg.trim_prefix("--place=").to_int()
		elif arg.begins_with("--screenshot="):
			options.screenshot_path = arg.trim_prefix("--screenshot=")
	return options


func is_automated() -> bool:
	return smoke_test or benchmark or not screenshot_path.is_empty()
