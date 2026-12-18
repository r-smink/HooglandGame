extends Minigame
## Connect the hoses of the carburettor: every hose end has a colour, the ports in a row are shuffled. Choose a port
## with left and right and connect the hose that is shown with E (or space). A wrong port costs seconds. Win when all
## hoses are on before the time is up.
## params: "hoses" (2 to 6, 4), "seconds" (30), "penalty" (seconds lost for a wrong port, 4), "seed".

const COLORS: Array[Color] = [
	Color(0.9, 0.2, 0.15), Color(0.2, 0.5, 0.95), Color(0.95, 0.8, 0.15), Color(0.25, 0.8, 0.35), Color(0.9, 0.9, 0.9),
	Color(0.7, 0.35, 0.85)]
const PORT_RADIUS: float = 26.0
const PORT_GAP: float = 90.0
const BACK_COLOR := Color(0.08, 0.09, 0.11, 0.88)
const PORT_COLOR := Color(0.2, 0.2, 0.22)
const CURSOR_COLOR := Color(1, 1, 1)
const TEXT_COLOR := Color(1, 1, 1)

## The hose colour (index in COLORS) that fits each port, from left to right.
var ports: Array[int] = []
## Ports that have their hose.
var connected: Array[bool] = []
## The hose that has to be connected now. The hoses go in colour order.
var hose: int = 0
var cursor: int = 0
var time_left: float = 0.0
var wrong: int = 0

var _random := RandomNumberGenerator.new()


func begin(game_params: Dictionary) -> void:
	super.begin(game_params)
	_random.randomize()
	if params.has("seed"):
		_random.seed = int(params["seed"])
	var count := clampi(int(get_number("hoses", 4)), 2, COLORS.size())
	ports.clear()
	connected.clear()
	for index in count:
		ports.append(index)
		connected.append(false)
	# Shuffled with the own generator, so a seed gives the same row.
	for index in range(count - 1, 0, -1):
		var other := _random.randi_range(0, index)
		var kept := ports[index]
		ports[index] = ports[other]
		ports[other] = kept
	time_left = get_number("seconds", 30.0)


func update_game(delta: float) -> void:
	if Input.is_action_just_pressed("ui_left"):
		move_cursor(-1)
	if Input.is_action_just_pressed("ui_right"):
		move_cursor(1)
	if Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("jump"):
		connect_to(cursor)
	simulate(delta)


func simulate(delta: float) -> void:
	if is_over:
		return
	time_left -= delta
	if time_left <= 0.0:
		end(false)


func move_cursor(step: int) -> void:
	cursor = wrapi(cursor + step, 0, ports.size())


## The port where hose number `hose_index` belongs.
func get_port_for(hose_index: int) -> int:
	return ports.find(hose_index)


## Puts the shown hose on a port. True when it fits; a wrong port costs seconds.
func connect_to(port: int) -> bool:
	if is_over or port < 0 or port >= ports.size():
		return false
	if connected[port] or ports[port] != hose:
		wrong += 1
		time_left -= get_number("penalty", 4.0)
		if time_left <= 0.0:
			end(false)
		return false
	connected[port] = true
	hose += 1
	if hose >= ports.size():
		end(true)
	return true


func _draw() -> void:
	var center := size / 2.0
	var width := maxf(ports.size() * PORT_GAP + 120.0, 560.0)
	draw_rect(Rect2(center - Vector2(width / 2.0, 190), Vector2(width, 380)), BACK_COLOR)
	var font := get_theme_default_font()
	draw_string(font, center + Vector2(-width / 2.0, -150), tr("SCOOTER_CARB_TITLE"), HORIZONTAL_ALIGNMENT_CENTER, width,
			20, TEXT_COLOR)
	var left := center.x - (ports.size() - 1) * PORT_GAP / 2.0
	var port_y := center.y + 40.0
	for index in ports.size():
		var at := Vector2(left + index * PORT_GAP, port_y)
		draw_circle(at, PORT_RADIUS + 6.0, COLORS[ports[index]])
		draw_circle(at, PORT_RADIUS, PORT_COLOR if not connected[index] else COLORS[ports[index]])
		if connected[index]:
			draw_line(at, at + Vector2(0, -90), COLORS[ports[index]], 10.0)
		if index == cursor:
			draw_arc(at, PORT_RADIUS + 14.0, 0.0, TAU, 32, CURSOR_COLOR, 3.0)
	if hose < ports.size():
		var hand := Vector2(left + cursor * PORT_GAP, center.y - 70.0)
		draw_line(hand + Vector2(0, -40), hand, COLORS[hose], 14.0)
		draw_circle(hand, 12.0, COLORS[hose])
	var status := tr("SCOOTER_CARB_STATUS") % [maxi(ceili(time_left), 0), hose, ports.size()]
	draw_string(font, center + Vector2(-width / 2.0, 160), status, HORIZONTAL_ALIGNMENT_CENTER, width, 18, TEXT_COLOR)
