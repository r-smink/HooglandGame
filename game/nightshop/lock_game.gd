class_name LockGame
extends RefCounted
## The game on the phone that switches an alarm off: a marker runs to and fro over a bar and must be stopped
## in the green zone a few times. Every hit makes the zone smaller and the marker faster. Plain numbers,
## the screen is RickDoorsApp.

## Hits that are needed.
var rounds: int = 3
var hits: int = 0
var misses: int = 0
## Place of the marker on the bar, 0.0 to 1.0.
var marker: float = 0.0
## Left side and width of the green zone, as shares of the bar.
var zone_start: float = 0.4
var zone_size: float = 0.2
## Times per second that the marker crosses the bar.
var speed: float = 1.0

var _direction: float = 1.0
var _shrink: float = 1.0
var _gain: float = 1.0
var _random := RandomNumberGenerator.new()


## The game for a shop, harder for a big one.
static func create(data: NightShopData, is_big: bool, random_seed: int = 0) -> LockGame:
	var game := LockGame.new()
	game.start(data.rounds_big if is_big else data.rounds, data.zone_big if is_big else data.zone,
			data.speed_big if is_big else data.speed, data.zone_shrink, data.speed_gain, random_seed)
	return game


## A seed of 0 gives another game every time.
func start(round_count: int, zone: float, marker_speed: float, shrink: float, gain: float, random_seed: int = 0) -> void:
	rounds = maxi(round_count, 1)
	hits = 0
	misses = 0
	marker = 0.0
	speed = marker_speed
	zone_size = clampf(zone, 0.02, 1.0)
	_direction = 1.0
	_shrink = shrink
	_gain = gain
	if random_seed != 0:
		_random.seed = random_seed
	else:
		_random.randomize()
	_place_zone()


func is_done() -> bool:
	return hits >= rounds


func is_in_zone() -> bool:
	return marker >= zone_start and marker <= zone_start + zone_size


func update(delta: float) -> void:
	if is_done():
		return
	marker += _direction * speed * delta
	# Bounces off both ends, also with a long step.
	while marker < 0.0 or marker > 1.0:
		marker = -marker if marker < 0.0 else 2.0 - marker
		_direction = -_direction


## Stops the marker. True for a hit, false for a miss or when the game is over.
func press() -> bool:
	if is_done():
		return false
	if not is_in_zone():
		misses += 1
		return false
	hits += 1
	if not is_done():
		zone_size *= _shrink
		speed *= _gain
		_place_zone()
	return true


## Never where the marker is now, so two hits need two moments.
func _place_zone() -> void:
	var room := 1.0 - zone_size
	for attempt in 8:
		zone_start = _random.randf_range(0.0, room)
		if not is_in_zone():
			return
	zone_start = 0.0 if marker > 0.5 else room
