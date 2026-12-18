class_name GymPose
extends RefCounted
## Moves the body of the hero on a machine. The player itself stands still during a session.

## Height of the deck of the treadmill, the top of the bench plus the back, above the floor.
const DECK_HEIGHT: float = 0.16
const LYING_HEIGHT: float = 0.59
const WALK_SPEED: float = 2.2
const RUN_SPEED: float = 6.6
## From the elbow to the palm of the hand.
const HAND := Vector3(0, -0.3, 0)

var _body: Boone
var _hips: Node3D
var _spine: Node3D
var _head: Node3D
var _arms: Array[Node3D] = []
var _forearms: Array[Node3D] = []
var _thighs: Array[Node3D] = []
var _shins: Array[Node3D] = []
var _feet: Array[Node3D] = []
var _hips_rest: Vector3
var _phase: float = 0.0


func _init(body: Boone) -> void:
	_body = body
	_body.is_tired = false
	_body.lying = 0.0
	_body.update_motion(0.0, 0.0, true, 1.0)
	_hips = body.get_node("Hips")
	_spine = _hips.get_node("Spine")
	_head = _spine.get_node("Head")
	for side: String in ["Right", "Left"]:
		_arms.append(_spine.get_node("Arm" + side))
		_forearms.append(_arms[-1].get_node("Forearm" + side))
		_thighs.append(_hips.get_node("Thigh" + side))
		_shins.append(_thighs[-1].get_node("Shin" + side))
		_feet.append(_shins[-1].get_node("Foot" + side))
	_hips_rest = _hips.position


## Height of the feet above the floor on a machine.
static func get_stand_height(kind: StringName) -> float:
	return DECK_HEIGHT if kind == GymGame.TREADMILL else 0.0


func update(game: GymGame, delta: float) -> void:
	match game.kind:
		GymGame.TREADMILL:
			_body.update_motion(lerpf(WALK_SPEED, RUN_SPEED, game.effort), 0.0, true, delta)
		GymGame.BAG:
			if game.punched != 0:
				_body.punch(game.punched < 0, 0.11, 0.32)
			_body.update_motion(0.0, 0.0, true, delta)
			_guard()
		GymGame.BIKE:
			_ride(game.effort, delta)
		GymGame.BENCH:
			_press(game.lift, game.elapsed)


## Middle between the two hands, in the world.
func get_hands() -> Vector3:
	return (_forearms[0].global_transform * HAND + _forearms[1].global_transform * HAND) * 0.5


## Back on the feet, as the player animates the body.
func reset() -> void:
	if not is_instance_valid(_body):
		return
	_body.rotation = Vector3.ZERO
	_body.position = Vector3.ZERO
	_body.update_motion(0.0, 0.0, true, 1.0)


## Fists up between the punches. The punch itself is played on top by the body.
func _guard() -> void:
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		_arms[i].rotation = _arms[i].rotation.lerp(Vector3(0.5, 0, side * -0.12), 0.75)
		_forearms[i].rotation = _forearms[i].rotation.lerp(Vector3(1.95, 0, 0), 0.75)


func _ride(effort: float, delta: float) -> void:
	_phase = fposmod(_phase + delta * TAU * lerpf(0.25, 2.1, effort), TAU)
	_hips.position = _hips_rest + Vector3(sin(_phase) * 0.012, -0.02, 0.0)
	_hips.rotation = Vector3(0, 0, sin(_phase) * 0.03)
	_spine.rotation = Vector3(-0.52 - effort * 0.1, 0, -sin(_phase) * 0.04)
	_spine.scale = Vector3.ONE
	_head.rotation = Vector3(0.45, 0, 0)
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		var turn := _phase + PI * i
		var thigh := 1.0 + 0.36 * sin(turn)
		var shin := -(1.2 + 0.42 * cos(turn))
		_thighs[i].basis = Basis(Vector3.RIGHT, thigh)
		_shins[i].rotation = Vector3(shin, 0, 0)
		_feet[i].rotation = Vector3(-thigh - shin + 0.15 * sin(turn), 0, 0)
		_arms[i].rotation = Vector3(0.82, 0, side * 0.12)
		_forearms[i].rotation = Vector3(0.35, 0, 0)


## On the back on the bench, feet on the floor. `lift` 0 is the bar at the chest, 1 with stretched arms.
func _press(lift: float, time: float) -> void:
	_body.rotation = Vector3(PI * 0.5, 0, 0)
	_body.position = Vector3(0, LYING_HEIGHT, -_hips_rest.y)
	_hips.position = _hips_rest
	_hips.rotation = Vector3.ZERO
	_spine.rotation = Vector3.ZERO
	_spine.scale = Vector3.ONE
	_head.rotation = Vector3(0.1, 0, 0)
	# Arms that work hard tremble a little.
	var shake := sin(time * 31.0) * 0.02 * lift
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		_thighs[i].basis = Basis(Vector3.RIGHT, 0.12)
		_shins[i].rotation = Vector3(-1.6, 0, 0)
		_feet[i].rotation = Vector3(-0.09, 0, 0)
		_arms[i].rotation = Vector3(lerpf(0.0, 1.5, lift) + shake, 0, side * lerpf(1.25, 0.14, lift))
		_forearms[i].rotation = Vector3(lerpf(1.5, 0.06, lift), 0, 0)
