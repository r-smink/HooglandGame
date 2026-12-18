class_name NavigationSettings
extends Resource
## Numbers of the navigation to a waypoint.

## The waypoint clears itself within this distance, in meters.
@export var arrive_radius: float = 9.0
## Farther than this from the route, for leave_seconds, makes a new route.
@export var leave_distance: float = 22.0
@export var leave_seconds: float = 1.5
## Seconds between two looks at where the hero is.
@export var update_interval: float = 0.25
## Seconds to wait after a search that found nothing.
@export var retry_seconds: float = 4.0
## Steps of the search per frame.
@export var steps_per_frame: int = 500
## Lanes read per frame while the road network is prepared, once after the start. All of them take about 0.4 s.
@export var prepare_per_frame: int = 60
## Going against the direction of a lane counts this much longer, on foot and on a bicycle.
@export var backward_factor: float = 1.08
## Meters next to a road count this much longer than meters on it.
@export var off_road_factor: float = 1.6
@export var route_color: Color = Color(0.25, 0.75, 1.0)
@export var waypoint_color: Color = Color(0.3, 0.8, 1.0)
@export var marker_radius: float = 1.6
