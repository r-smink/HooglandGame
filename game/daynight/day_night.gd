class_name DayNight
extends Node
## The clock, and everything that follows it: sun, moon, sky, fog, street lamps and windows.
## The hour and the day live in GameState.extra, so they are saved, and every system can read
## them through the static functions without a reference to this node.

const SETTINGS: DayNightSettings = preload("res://daynight/data/day_night.tres")
const CLOCK_KEY: String = "clock"
const DAY_KEY: String = "day"
const FACADE_MATERIAL: String = "res://world/materials/facade.tres"
const LAMP_MESH: String = "res://world/props/street_lamp.res"
const LAMP_SURFACE: String = "lamp"
## Skips one hour, in debug builds only.
const DEBUG_KEY: Key = KEY_F9

@export var sun: DirectionalLight3D
@export var world_environment: WorldEnvironment
@export var streamer: WorldStreamer
## The clock stands still while this is false.
@export var is_running: bool = true

var _sky: ShaderMaterial = null
var _facade: ShaderMaterial = null
var _lamp_head: StandardMaterial3D = null

@onready var _street_lights: StreetLights = %StreetLights


## Hour of the day, 0.0 to 24.0.
static func get_hour() -> float:
	return fposmod(float(GameState.extra.get(CLOCK_KEY, SETTINGS.start_hour)), 24.0)


## The first day is 1. get_date() gives the date that goes with it.
static func get_day() -> int:
	return maxi(int(GameState.extra.get(DAY_KEY, 1)), 1)


## Whether lamps are on: from about sunset to about sunrise.
static func is_night() -> bool:
	return get_lamp_power() >= 0.5


## 0.0 by day, 1.0 at night, in between at dusk and dawn. For headlights, lamps and signs.
static func get_lamp_power() -> float:
	return get_lamp_power_at(get_hour())


## 1.0 by day, 0.0 at night, in between at dusk and dawn.
static func get_daylight() -> float:
	return get_daylight_at(get_hour())


## Color of the sky at the horizon, for example for what is seen through a window.
static func get_sky_color() -> Color:
	return SETTINGS.sky_horizon.sample(get_hour() / 24.0)


## Sets the hour within the same day.
static func set_hour(hour: float) -> void:
	GameState.extra[CLOCK_KEY] = fposmod(hour, 24.0)
	EventBus.time_changed.emit(get_hour())


## Moves the clock forward to an hour, into the next day when that hour has passed.
static func skip_to(hour: float) -> void:
	if fposmod(hour, 24.0) <= get_hour():
		GameState.extra[DAY_KEY] = get_day() + 1
	set_hour(hour)


static func sleep_until_morning() -> void:
	skip_to(SETTINGS.morning_hour)


## Lets real seconds pass. Sends EventBus.time_changed once per game minute.
static func advance(seconds: float) -> void:
	var before := get_hour()
	var hour := before + seconds * 24.0 / (SETTINGS.day_minutes * 60.0)
	if hour >= 24.0:
		hour = fposmod(hour, 24.0)
		GameState.extra[DAY_KEY] = get_day() + 1
	GameState.extra[CLOCK_KEY] = hour
	if floori(hour * 60.0) != floori(before * 60.0):
		EventBus.time_changed.emit(hour)


static func get_lamp_power_at(hour: float) -> float:
	var s := SETTINGS
	if hour > 12.0:
		return smoothstep(s.sunset_hour - s.lamps_lead, s.sunset_hour + s.lamps_trail, hour)
	return 1.0 - smoothstep(s.sunrise_hour - s.lamps_trail, s.sunrise_hour + s.lamps_lead, hour)


static func get_daylight_at(hour: float) -> float:
	return smoothstep(-6.0, 8.0, rad_to_deg(asin(get_sun_direction_at(hour).y)))


## Share of house windows that glow.
static func get_window_share_at(hour: float) -> float:
	var s := SETTINGS
	if hour > 12.0:
		var late := smoothstep(22.5, 24.5, hour)
		return smoothstep(s.sunset_hour - 1.5, s.sunset_hour + 0.5, hour) * lerpf(s.windows_evening, s.windows_night, late)
	var late_share := lerpf(s.windows_evening, s.windows_night, smoothstep(-1.5, 0.5, hour))
	var waking := smoothstep(s.sunrise_hour - 1.0, s.sunrise_hour + 0.3, hour) * s.windows_morning
	return maxf(late_share, waking) * (1.0 - smoothstep(s.sunrise_hour + 0.5, s.sunrise_hour + 2.0, hour))


## Direction towards the sun. It rises in the east (+X), stands in the south (+Z) at noon and sets in the west.
static func get_sun_direction_at(hour: float) -> Vector3:
	return _get_arc(_get_sun_angle(hour), SETTINGS.sun_top)


## Direction towards the moon, which is up when the sun is down.
static func get_moon_direction_at(hour: float) -> Vector3:
	return _get_arc(_get_sun_angle(hour) + PI, SETTINGS.moon_top)


## The date of today: {"day": 3, "month": 1, "year": 2027}.
static func get_date() -> Dictionary:
	return get_date_at(get_day())


## The date of a day number. Day 1 is the start date in the settings.
static func get_date_at(day: int) -> Dictionary:
	var date := _get_calendar_day(day)
	return {"day": int(date["day"]), "month": int(date["month"]), "year": int(date["year"])}


## Day of the week of today: 1 is Monday, 7 is Sunday.
static func get_weekday() -> int:
	return get_weekday_at(get_day())


static func get_weekday_at(day: int) -> int:
	# The engine counts from Sunday, which is 0.
	return posmod(int(_get_calendar_day(day)["weekday"]) + 6, 7) + 1


## "3 januari 2027"
static func get_date_text() -> String:
	return get_date_text_at(get_day())


static func get_date_text_at(day: int) -> String:
	var date := get_date_at(day)
	var month_key := "MONTH_%d" % int(date["month"])
	var month := String(TranslationServer.translate(month_key))
	var text := String(TranslationServer.translate(&"DATE_TEXT"))
	if month == month_key or not text.contains("%"):
		# No translation is loaded.
		return "%d-%d-%d" % [date["day"], date["month"], date["year"]]
	return text % [date["day"], month, date["year"]]


## "3 januari 2027 - 14:20"
static func get_clock_text() -> String:
	var minutes := floori(get_hour() * 60.0)
	var text := String(TranslationServer.translate(&"CLOCK_TEXT"))
	if not text.contains("%"):
		text = "%s - %02d:%02d"
	return text % [get_date_text(), floori(minutes / 60.0), minutes % 60]


## The calendar day of a day number, as the engine gives it: year, month, day and weekday.
static func _get_calendar_day(day: int) -> Dictionary:
	var s := SETTINGS
	var start := Time.get_unix_time_from_datetime_dict({"year": s.start_year, "month": s.start_month, "day": s.start_day})
	return Time.get_date_dict_from_unix_time(start + (maxi(day, 1) - 1) * 86400)


## 0 at sunrise, PI at sunset, 2 PI at the next sunrise.
static func _get_sun_angle(hour: float) -> float:
	var s := SETTINGS
	var day_length := s.sunset_hour - s.sunrise_hour
	if hour >= s.sunrise_hour and hour < s.sunset_hour:
		return (hour - s.sunrise_hour) / day_length * PI
	return PI + fposmod(hour - s.sunset_hour, 24.0) / (24.0 - day_length) * PI


static func _get_arc(angle: float, top_degrees: float) -> Vector3:
	var top := deg_to_rad(top_degrees)
	return Vector3.RIGHT * cos(angle) + (Vector3.UP * sin(top) + Vector3.BACK * cos(top)) * sin(angle)


## The same compass direction, but at least this high above the horizon.
static func _raise(direction: Vector3, lowest_degrees: float) -> Vector3:
	var lowest := sin(deg_to_rad(lowest_degrees))
	if direction.y >= lowest:
		return direction
	var flat := Vector3(direction.x, 0.0, direction.z).normalized()
	return flat * sqrt(1.0 - lowest * lowest) + Vector3.UP * lowest


func _ready() -> void:
	if world_environment != null and world_environment.environment.sky != null:
		_sky = world_environment.environment.sky.sky_material as ShaderMaterial
	if ResourceLoader.exists(FACADE_MATERIAL):
		_facade = load(FACADE_MATERIAL) as ShaderMaterial
	_lamp_head = _find_lamp_material()
	if streamer != null:
		_street_lights.follow(streamer)
	EventBus.time_changed.connect(_apply)
	_apply(get_hour())


func _exit_tree() -> void:
	# The materials are shared and outlive this node.
	_set_lamps(0.0, 0.0)


func _process(delta: float) -> void:
	if is_running:
		advance(delta)
	# Inside a home the camera has its own surroundings with a plain color behind the windows.
	var camera := get_viewport().get_camera_3d()
	if camera != null and camera.environment != null and camera.environment.background_mode == Environment.BG_COLOR:
		camera.environment.background_color = get_sky_color()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if OS.is_debug_build() and key != null and key.pressed and not key.echo and key.keycode == DEBUG_KEY:
		skip_to(floorf(get_hour()) + 1.0)


func _apply(hour: float) -> void:
	var s := SETTINGS
	var at := hour / 24.0
	var to_sun := get_sun_direction_at(hour)
	var to_moon := get_moon_direction_at(hour)
	var sun_height := rad_to_deg(asin(to_sun.y))
	var day_share := smoothstep(-3.0, 6.0, sun_height)
	var moon_share := smoothstep(3.0, 12.0, -sun_height)
	var horizon := s.sky_horizon.sample(at)
	if sun != null:
		# One light is the sun by day and the moon at night. It is dark when they swap.
		var is_moon := day_share <= 0.0
		var towards := _raise(to_moon, s.lowest_moon_light) if is_moon else _raise(to_sun, s.lowest_sun_light)
		sun.basis = Basis.looking_at(-towards)
		sun.light_color = s.moon_color if is_moon else s.light_color.sample(at)
		sun.light_energy = s.moon_energy * moon_share if is_moon else s.sun_energy * day_share
	if world_environment != null:
		var environment := world_environment.environment
		environment.fog_light_color = horizon
		environment.ambient_light_color = s.night_ambient
		environment.ambient_light_sky_contribution = lerpf(s.sky_share_night, s.sky_share_day, get_daylight_at(hour))
		environment.glow_enabled = get_lamp_power_at(hour) > 0.0
		environment.glow_intensity = s.bloom * get_lamp_power_at(hour)
	if _sky != null:
		_sky.set_shader_parameter(&"top_color", s.sky_top.sample(at))
		_sky.set_shader_parameter(&"horizon_color", horizon)
		_sky.set_shader_parameter(&"glow_color", s.horizon_glow.sample(at))
		_sky.set_shader_parameter(&"sun_direction", to_sun)
		_sky.set_shader_parameter(&"sun_color", s.sun_disc_color.sample(at))
		_sky.set_shader_parameter(&"moon_direction", to_moon)
		_sky.set_shader_parameter(&"moon_color", s.moon_color)
		_sky.set_shader_parameter(&"moon_power", 1.0 - day_share)
		_sky.set_shader_parameter(&"star_power", smoothstep(4.0, 14.0, -sun_height))
		_sky.set_shader_parameter(&"star_turn", (get_day() + at) * TAU)
	_set_lamps(get_lamp_power_at(hour), get_window_share_at(hour))


func _set_lamps(power: float, window_share: float) -> void:
	var s := SETTINGS
	if _facade != null:
		_facade.set_shader_parameter(&"lit_share", window_share)
		_facade.set_shader_parameter(&"lit_power", s.window_glow)
	if _lamp_head != null:
		_lamp_head.emission = s.lamp_color
		_lamp_head.emission_energy_multiplier = s.lamp_head_glow * power
	if _street_lights != null:
		_street_lights.power = power


func _find_lamp_material() -> StandardMaterial3D:
	if not ResourceLoader.exists(LAMP_MESH):
		return null
	var mesh := load(LAMP_MESH) as Mesh
	for surface in mesh.get_surface_count():
		var material := mesh.surface_get_material(surface) as StandardMaterial3D
		if material != null and material.resource_name == LAMP_SURFACE:
			return material
	return null
