class_name PassOut
extends CanvasLayer
## When the player has no health left: the screen goes dark and the player wakes up at home.
## The vehicle stays where it was.

const FADE_SECONDS: float = 0.6
const DARK_SECONDS: float = 1.2
## A door that was just used can still move the player after the trip home.
const HOME_DISTANCE: float = 10.0

@export var player: Player
## Optional, returns another Transform3D than the home of the hero.
var get_home: Callable = Callable()
## Coroutine that loads the world around a Transform3D and puts the player there. Without it the player just moves.
var travel: Callable = Callable()

@onready var _fade: Control = %Fade


func _ready() -> void:
	hide()
	player.passed_out.connect(_on_passed_out)


func _on_passed_out() -> void:
	await get_tree().create_timer(player.data.pass_out_seconds, false).timeout
	await _fade_to(1.0)
	player.leave_vehicle()
	var home: Transform3D = get_home.call() if get_home.is_valid() else HomeManager.get_home_start(GameState.hero)
	await _go_to(home)
	await get_tree().create_timer(DARK_SECONDS, false).timeout
	if player.global_position.distance_to(home.origin) > HOME_DISTANCE:
		await _go_to(home)
	var costs := get_costs(GameState.get_euros(), player.data)
	if costs > 0.0:
		GameState.pay(costs, tr("DOCTOR_REASON"))
	player.wake_up()
	EventBus.message_requested.emit(tr("WOKEN_UP_COSTS") % DutchFormat.euros(costs) if costs > 0.0 else tr("WOKEN_UP"))
	await _fade_to(0.0)


func _go_to(place: Transform3D) -> void:
	if travel.is_valid():
		await travel.call(place)
	else:
		player.teleport(place.origin + Vector3.UP * 0.1, place.basis.get_euler().y)


static func get_costs(euros: float, data: PlayerData) -> float:
	return minf(floorf(euros * data.doctor_share * 100.0 + 0.001) / 100.0, data.doctor_max_euros)


func _fade_to(alpha: float) -> void:
	if alpha > 0.0 and not visible:
		_fade.modulate.a = 0.0
		show()
	var tween := create_tween()
	tween.tween_property(_fade, "modulate:a", alpha, FADE_SECONDS)
	await tween.finished
	visible = alpha > 0.0
