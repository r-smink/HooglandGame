class_name DayNightSettings
extends Resource
## Numbers of the day and night cycle. Colors are gradients over the day: offset 0 is midnight, 0.5 is noon.

@export_group("Clock")
## Real minutes that one game day takes.
@export var day_minutes: float = 48.0
@export var start_hour: float = 9.0
@export var sunrise_hour: float = 6.0
@export var sunset_hour: float = 20.0
## The hour that "sleep until the morning" wakes up at.
@export var morning_hour: float = 7.0
## The date of day 1.
@export var start_year: int = 2027
@export_range(1, 12) var start_month: int = 1
@export_range(1, 31) var start_day: int = 1

@export_group("Sun and moon")
## Height of the sun at noon and of the moon at its top, in degrees.
@export var sun_top: float = 55.0
@export var moon_top: float = 42.0
@export var sun_energy: float = 1.2
@export var moon_energy: float = 0.3
## The light never comes from lower than this, so shadows stay short and calm. Degrees.
@export var lowest_sun_light: float = 9.0
@export var lowest_moon_light: float = 24.0
@export var moon_color: Color = Color(0.62, 0.72, 1.0)
@export var light_color: Gradient
@export var sun_disc_color: Gradient

@export_group("Sky")
@export var sky_top: Gradient
@export var sky_horizon: Gradient
## Glow at the horizon below the sun. Black is none.
@export var horizon_glow: Gradient
## Light that reaches everything at night. Brightness is part of the color.
@export var night_ambient: Color = Color(0.2, 0.25, 0.4)
## Share of the surrounding light that comes from the sky by day and by night.
@export var sky_share_day: float = 1.0
@export var sky_share_night: float = 0.25

@export_group("Lamps")
## Hours before and after sunset over which the lamps come on, and the same around sunrise.
@export var lamps_lead: float = 0.5
@export var lamps_trail: float = 0.25
@export var lamp_head_glow: float = 5.0
@export var lamp_color: Color = Color(1.0, 0.8, 0.52)
## Brightness of the pool of light on the ground under every street lamp.
@export var lamp_pool_power: float = 0.5
@export var lamp_pool_size: float = 17.0
## Real lights around the camera.
@export var lamp_light_count: int = 8
@export var lamp_light_energy: float = 2.2
@export var lamp_light_range: float = 15.0
@export var lamp_light_distance: float = 60.0
## Share of house windows that glow in the evening, late at night and early in the morning.
@export var windows_evening: float = 0.55
@export var windows_night: float = 0.07
@export var windows_morning: float = 0.3
@export var window_glow: float = 1.25
@export var bloom: float = 0.45
