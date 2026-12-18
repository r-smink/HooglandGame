class_name PhoneSettings
extends Resource
## Numbers of the phone: how it slides, how long a notification stays and when the first hint comes.

@export_group("Device")
## Seconds that the phone takes to slide in or out.
@export var slide_seconds: float = 0.22
## Space between the phone and the right and bottom edge of the screen, in pixels.
@export var edge_margin: Vector2 = Vector2(56.0, 36.0)
## Seconds between two checks of the badges and the clock while the phone is out.
@export var refresh_seconds: float = 0.5

@export_group("Notifications")
## Seconds that a banner stays on screen.
@export var banner_seconds: float = 4.5
## Seconds of sliding in and of fading out, part of banner_seconds.
@export var banner_fade_seconds: float = 0.3
## Seconds after a banner in which taking the phone out opens the app of that banner.
@export var answer_seconds: float = 12.0
## Banners that wait at most. Older ones are dropped.
@export var max_waiting: int = 5
## Characters of a message that a banner shows.
@export var preview_length: int = 70
## Loudness of the notification sound in dB.
@export var ping_volume_db: float = -14.0

@export_group("Hint")
## Seconds after the start of a new game before the hint about the phone key comes.
@export var hint_delay_seconds: float = 12.0
