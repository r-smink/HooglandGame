class_name PersonVisual
extends Boone
## Body of a person, dressed from a look dictionary. Moves like Boone, and can look, talk, wave, hop, hold and sit.
## Call setup() before it enters the tree and animate() or update_motion() once per step.

const MESH_FOLDER: String = "res://people/meshes"
const KINDS: Array[String] = ["adult", "child", "baby"]
## Height in meters of the body before it is scaled, per kind.
const BASE_HEIGHT: Dictionary[String, float] = {"adult": 1.85, "child": 1.05, "baby": 0.75}
const DEFAULT_HEIGHT: Dictionary[String, float] = {"adult": 1.76, "child": 1.05, "baby": 0.75}
## Size of the bones compared to an adult.
const PROPORTIONS: Dictionary[String, Dictionary] = {
	"adult": {"head": Vector3.ONE, "torso": Vector3.ONE, "arm": Vector3.ONE, "leg": Vector3.ONE, "foot": 1.0},
	"child": {"head": Vector3(0.88, 0.80, 0.86), "torso": Vector3(0.66, 0.576, 0.70), "arm": Vector3(0.66, 0.58, 0.66),
		"leg": Vector3(0.64, 0.465, 0.64), "foot": 0.62},
	"baby": {"head": Vector3(0.82, 0.69, 0.80), "torso": Vector3(0.62, 0.42, 0.72), "arm": Vector3(0.66, 0.38, 0.66),
		"leg": Vector3(0.62, 0.30, 0.62), "foot": 0.44},
}
## Short adults have a nearly full size head and torso, with limbs to match. Full at the second height.
const SHORT_HEIGHTS := Vector2(1.55, 1.30)
const SHORT_HEAD: float = 1.25
const SHORT_TORSO := Vector3(1.15, 1.05, 1.15)
const SHORT_ARM := Vector3(1.12, 0.94, 1.12)
const SHORT_LEG_WIDTH: float = 1.08
const SHORT_FOOT: float = 1.12
## Lower numbers are a factor of the default height instead of meters.
const MIN_ADULT_HEIGHT: float = 1.18
const BUILDS: Dictionary[String, Vector3] = {
	"slim": Vector3(0.90, 1.0, 0.93), "regular": Vector3(0.97, 1.0, 1.0), "broad": Vector3(1.06, 1.0, 1.14)}
const DEFAULT_LOOK: Dictionary[String, String] = {
	"skin": "e0ae88", "hair": "5a4030", "top": "4f7a94", "bottom": "35455c", "shoes": "5b4232"}
const HAT_COLORS: Array[String] = ["2f4a63", "8a3b36", "4d6b48", "c2963c", "5c5f66"]
const PATTERNS: Array[String] = ["none", "plaid", "stripes"]
## Height of the hips of a sitting baby.
const SIT_HEIGHT: float = 0.062
const SHOULDER := Vector3(0.180, 1.455, 0.005)
## How much lower the head sits than that of Boone.
const NECK_DROP: float = 0.018
const MAX_HEAD_YAW: float = 1.1
const MAX_HEAD_PITCH: float = 0.45
const HEAD_PATH: String = "Hips/Spine/Head/"
const HAND_PATH: String = "Hips/Spine/ArmRight/ForearmRight"
## Distance from the elbow to the fingers.
const HAND_REACH: float = 0.375

# Hopping, in seconds and meters.
const HOP_GRAVITY: float = 9.8
const HOP_GROUND_SECONDS: float = 0.20
const HOP_REST_SECONDS: float = 1.5
const HOP_HEIGHT: float = 0.12
const HOP_HEIGHT_MOVING: float = 0.17
const HOP_HEIGHT_TALKING: float = 0.06
const HOPS_IN_A_ROW: int = 4

static var _meshes: Dictionary[String, ArrayMesh] = {}

## Global position to look at, or INF to look around.
var attention: Vector3 = Vector3.INF
var kind: String = "adult"
## Hops with both feet instead of walking, out of temper.
var hops: bool = false
## Wants to get somewhere. Keeps the hops going.
var is_travelling: bool = false
## Share of a body without control, from 0 to 1: arms and legs go where they like.
var limpness: float = 0.0
## Angle of the bent knees in radians, for getting up. The body itself does not move down.
var squat: float = 0.0

var _talk_time: float = 0.0
var _wave_time: float = 0.0
var _talk_weight: float = 0.0
var _wave_weight: float = 0.0
var _fist_time: float = 0.0
var _fist_weight: float = 0.0
var _push_time: float = 0.0
var _push_weight: float = 0.0
var _look := Vector2.ZERO
var _blink_in: float = 2.0
var _head_size: float = 1.0
var _leg_length: float = 1.0
var _foot_size: float = 1.0
var _held: Node3D = null
var _hop_time: float = 0.0
## Height of this hop, or zero during a rest.
var _hop_height: float = 0.0
var _hops_left: int = HOPS_IN_A_ROW

## Boone has no separate eyes.
@onready var _eyes: MeshInstance3D = get_node_or_null(HEAD_PATH + "Eyes")


func _ready() -> void:
	# Nobody should breathe in step.
	_time = randf() * 20.0
	_blink_in = randf_range(0.5, 4.0)


## The farmer himself, with the gestures of a person. Needs no setup().
static func create_farmer() -> PersonVisual:
	var body := (load("res://characters/boone.tscn") as PackedScene).instantiate()
	body.set_script(PersonVisual)
	return body as PersonVisual


static func get_mesh(mesh_name: String) -> ArrayMesh:
	if not _meshes.has(mesh_name):
		_meshes[mesh_name] = load("%s/%s.res" % [MESH_FOLDER, mesh_name])
	return _meshes[mesh_name]


## A color of the look, as "#rrggbb", "rrggbb" or a name. Anything else gives the fallback.
static func get_color(look: Dictionary, key: String, fallback: String) -> Color:
	return Color.from_string(str(look.get(key, fallback)), Color.from_string(fallback, Color.WHITE))


## Optional extra keys of a look: build (slim, regular, broad), top_style (tee, sweater, hoodie, shirt),
## pattern (none, plaid, stripes) and hat_color.
func setup(look: Dictionary, person_kind: String = "adult") -> void:
	kind = person_kind if person_kind in KINDS else "adult"
	var variety := hash(str(look))
	var hair_style := str(look.get("hair_style", "short"))
	var hat := str(look.get("hat", "none"))
	if hat in PersonBuilder.HATS:
		# These would stick through a hat.
		hair_style = {"bun": "ponytail", "curly": "short"}.get(hair_style, hair_style)
	var top_style := str(look.get("top_style", PersonBuilder.TOP_STYLES[variety % 4]))
	if top_style not in PersonBuilder.TOP_STYLES:
		top_style = "sweater"
	_place_bones(look, hair_style)

	var sleeve := "_short" if top_style == "tee" else "_long"
	_show("Hips/Mesh", "hips")
	_show("Hips/Spine/Mesh", "spine_" + top_style)
	for side: String in ["Right", "Left"]:
		var arm := "Hips/Spine/Arm" + side
		_show(arm + "/Mesh", "arm" + sleeve)
		_show(arm + "/Forearm%s/Mesh" % side, "forearm%s_%s" % [sleeve, side.to_lower()])
		var thigh := "Hips/Thigh" + side
		_show(thigh + "/Mesh", "thigh")
		_show(thigh + "/Shin%s/Mesh" % side, "shin")
		_show(thigh + "/Shin%s/Foot%s/Mesh" % [side, side], "foot_" + side.to_lower())
	_show(HEAD_PATH + "Mesh", "head")
	_show(HEAD_PATH + "Eyes", "eyes", false)
	_show(HEAD_PATH + "Hair", "hair_" + hair_style if hair_style in PersonBuilder.HAIR_STYLES else "")
	_show(HEAD_PATH + "Hat", "hat_" + hat if hat in PersonBuilder.HATS else "")
	_show(HEAD_PATH + "Glasses", "glasses" if _is_set(look.get("glasses")) else "", false)
	_show(HEAD_PATH + "Beard", "beard" if _is_set(look.get("beard")) else "", false)
	_show("Mat", "mat" if kind == "baby" else "", false)
	_paint(look, variety)


static func _is_set(value: Variant) -> bool:
	if value is String:
		return value not in ["", "none", "false"]
	return value != null and bool(value)


func _show(path: String, mesh_name: String, has_shadow: bool = true) -> void:
	var visual := get_node(path) as MeshInstance3D
	if mesh_name.is_empty():
		visual.free()
		return
	visual.mesh = get_mesh(mesh_name)
	if not has_shadow:
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _paint(look: Dictionary, variety: int) -> void:
	var colors: Dictionary[String, Color] = {}
	for key in DEFAULT_LOOK:
		colors[key] = get_color(look, key, DEFAULT_LOOK[key])
	colors["hat"] = get_color(look, "hat_color", HAT_COLORS[variety % HAT_COLORS.size()])
	var pattern := maxi(PATTERNS.find(str(look.get("pattern", "none"))), 0)
	for node in find_children("*", "MeshInstance3D", true, false):
		var visual := node as MeshInstance3D
		for key in colors:
			var color := colors[key]
			visual.set_instance_shader_parameter(key, Vector3(color.r, color.g, color.b))
		visual.set_instance_shader_parameter("pattern", pattern)


static func get_height(look: Dictionary, person_kind: String) -> float:
	var height := float(look.get("height", DEFAULT_HEIGHT[person_kind]))
	if person_kind == "adult" and height < MIN_ADULT_HEIGHT:
		height *= DEFAULT_HEIGHT[person_kind]
	return clampf(height, BASE_HEIGHT[person_kind] * (0.64 if person_kind == "adult" else 0.75), BASE_HEIGHT[person_kind] * 1.15)


## Gives the skeleton the proportions of an adult, a child or a baby.
func _place_bones(look: Dictionary, hair_style: String) -> void:
	var sizes := PROPORTIONS[kind]
	var head: Vector3 = sizes["head"]
	var torso: Vector3 = sizes["torso"]
	var arm: Vector3 = sizes["arm"]
	var leg: Vector3 = sizes["leg"]
	_foot_size = sizes["foot"]
	var height := get_height(look, kind)
	if kind == "adult":
		var build := str(look.get("build", "slim" if hair_style in ["bun", "long", "ponytail"] else "regular"))
		torso = BUILDS.get(build, Vector3.ONE)
		arm = Vector3(torso.x, 1.0, torso.x)
		leg = Vector3(lerpf(1.0, torso.x, 0.6), 1.0, lerpf(1.0, torso.x, 0.6))
		var shortness := clampf(inverse_lerp(SHORT_HEIGHTS.x, SHORT_HEIGHTS.y, height), 0.0, 1.0)
		head *= lerpf(1.0, SHORT_HEAD, shortness)
		torso *= Vector3.ONE.lerp(SHORT_TORSO, shortness)
		arm *= Vector3.ONE.lerp(SHORT_ARM, shortness)
		_foot_size = lerpf(1.0, SHORT_FOOT, shortness)
		# The legs make up the rest, so the total height stays right.
		var trunk := BooneBuilder.HEAD.y - BooneBuilder.HIP.y - NECK_DROP
		var gained := (trunk * (torso.y - 1.0) + (BASE_HEIGHT[kind] - BooneBuilder.HEAD.y) * (head.y - 1.0)
				+ ANKLE_HEIGHT * (_foot_size - 1.0))
		leg *= Vector3(lerpf(1.0, SHORT_LEG_WIDTH, shortness), 1.0 - gained / (THIGH_LENGTH + SHIN_LENGTH),
				lerpf(1.0, SHORT_LEG_WIDTH, shortness))
	_head_size = head.y
	_leg_length = leg.y
	var hips_height := (ANKLE_HEIGHT * _foot_size + (THIGH_LENGTH + SHIN_LENGTH) * leg.y
			+ (BooneBuilder.HIPS.y - BooneBuilder.HIP.y) * torso.y)
	if kind == "baby":
		hips_height = SIT_HEIGHT
	_size_bone("Hips", BooneBuilder.HIPS, torso, Vector3(0, hips_height, 0))
	_size_bone("Hips/Spine", BooneBuilder.SPINE, torso, (BooneBuilder.SPINE - BooneBuilder.HIPS) * torso)
	_size_bone("Hips/Spine/Head", BooneBuilder.HEAD, head,
			(BooneBuilder.HEAD - BooneBuilder.SPINE - Vector3(0, NECK_DROP, 0)) * torso)
	for side: String in ["Right", "Left"]:
		var mirror := Vector3(1.0 if side == "Right" else -1.0, 1, 1)
		var path := "Hips/Spine/Arm" + side
		_size_bone(path, BooneBuilder.SHOULDER, arm, (SHOULDER - BooneBuilder.SPINE) * torso * mirror)
		_size_bone(path + "/Forearm" + side, BooneBuilder.ELBOW, arm,
				Vector3(0, (BooneBuilder.ELBOW.y - SHOULDER.y) * arm.y, 0))
		path = "Hips/Thigh" + side
		_size_bone(path, BooneBuilder.HIP, leg, (BooneBuilder.HIP - BooneBuilder.HIPS) * torso * mirror)
		path += "/Shin" + side
		_size_bone(path, BooneBuilder.KNEE, leg, Vector3(0, -THIGH_LENGTH * leg.y, 0))
		_size_bone(path + "/Foot" + side, BooneBuilder.ANKLE, Vector3.ONE * _foot_size, Vector3(0, -SHIN_LENGTH * leg.y, 0))
	scale = Vector3.ONE * height / BASE_HEIGHT[kind]


func _size_bone(path: String, joint: Vector3, size: Vector3, at: Vector3) -> void:
	var bone := get_node(path) as Node3D
	bone.position = at
	for child in bone.get_children():
		var visual := child as MeshInstance3D
		if visual != null:
			visual.scale = size
			visual.position = Vector3(0, -joint.y * size.y, 0)


func get_head_position() -> Vector3:
	return _head.global_position + Vector3.UP * 0.18 * scale.y * _head_size


func talk(seconds: float = 3.0) -> void:
	_talk_time = seconds


func wave(seconds: float = 2.5) -> void:
	_wave_time = seconds


## Shakes a raised fist.
func shake_fist(seconds: float = 2.5) -> void:
	_fist_time = seconds


## Stretches both arms forward.
func push(seconds: float = 0.4) -> void:
	_push_time = seconds


func stop_gestures() -> void:
	_talk_time = 0.0
	_wave_time = 0.0
	_fist_time = 0.0
	_push_time = 0.0


func is_waving() -> bool:
	return _wave_time > 0.0


## Puts a prop in the right hand, in its real size. It hangs straight down.
func hold(prop: Node3D) -> void:
	_held = prop
	var arm := get_node(HAND_PATH) as Node3D
	arm.add_child(prop)
	prop.position = Vector3(0, -HAND_REACH * (arm.get_node("Mesh") as Node3D).scale.y, 0)


## Walks on flat ground. Speed in m/s, in the direction the body faces.
func animate(speed: float, delta: float) -> void:
	update_motion(speed, 0.0, true, delta)


## Speeds in m/s for any height of the body. Shorter people take more steps.
func update_motion(horizontal_speed: float, vertical_speed: float, on_floor: bool, delta: float) -> void:
	if hops:
		_update_hop(delta)
	super(0.0 if hops else horizontal_speed / scale.y, vertical_speed, on_floor, delta)
	_talk_time = maxf(_talk_time - delta, 0.0)
	_wave_time = maxf(_wave_time - delta, 0.0)
	_fist_time = maxf(_fist_time - delta, 0.0)
	_push_time = maxf(_push_time - delta, 0.0)
	var blend := 1.0 - exp(-7.0 * delta)
	_talk_weight = lerpf(_talk_weight, 1.0 if _talk_time > 0.0 else 0.0, blend)
	_wave_weight = lerpf(_wave_weight, 1.0 if _wave_time > 0.0 else 0.0, blend)
	_fist_weight = lerpf(_fist_weight, 1.0 if _fist_time > 0.0 else 0.0, blend)
	_push_weight = lerpf(_push_weight, 1.0 if _push_time > 0.0 else 0.0, 1.0 - exp(-22.0 * delta))
	_gesture()
	if limpness > 0.001 or squat > 0.001:
		_loosen()
	_turn_head(1.0 - exp(-5.0 * delta))
	_blink(delta)
	if _held != null:
		_held.global_basis = Basis(Vector3.UP, global_rotation.y)


func _pose_body() -> void:
	super()
	if not hops:
		return
	var crouch := sin(_get_ground_share() * PI) if _hop_height > 0.0 and not is_in_air() else 0.0
	_hips.position.y += _get_lift() - crouch * 0.15 * _leg_length
	_spine.rotation.x -= crouch * 0.22 + (0.10 if is_travelling else 0.0)
	if _hop_height <= 0.0:
		# Shakes his head in between.
		_head.rotation.y += sin(_hop_time * 13.0) * 0.16 * sin(clampf(_hop_time / HOP_REST_SECONDS, 0.0, 1.0) * PI)


## Only adults walk. Children stand still and babies sit.
func _pose_legs() -> void:
	if hops:
		_pose_hop_legs()
	elif kind == "adult":
		super()
	elif kind == "baby":
		for i in 2:
			var side := 1.0 if i == 0 else -1.0
			var kick := maxf(sin(_time * 1.3 + i * 2.0), 0.0) * 0.12
			_thighs[i].rotation = Vector3(1.50 + kick, side * -0.42, 0)
			_shins[i].rotation = Vector3(-0.30 - kick, 0, 0)
			_feet[i].rotation = Vector3(0.12, 0, 0)


func _stance_travel() -> float:
	return super() * _leg_length


## Same angles as for the legs of Boone, for legs and shoes of another size.
func _solve_leg(index: int, pose: Vector3) -> void:
	var hip := _hips.transform * _thighs[index].position
	var ankle_y := pose.y + ANKLE_HEIGHT * (_foot_size - 1.0)
	super(index, Vector3(hip.z + (pose.x - hip.z) / _leg_length, hip.y + (ankle_y - hip.y) / _leg_length, pose.z))


# --- Hopping --------------------------------------------------------------------------------

## Share of the wanted speed at this moment. A hop only covers ground in the air, so the feet never slide.
func get_pace() -> float:
	if not hops:
		return 1.0
	var air := _get_air_seconds()
	return (HOP_GROUND_SECONDS + air) / air if is_in_air() else 0.0


func is_in_air() -> bool:
	return _hop_height > 0.0 and _hop_time > HOP_GROUND_SECONDS


func _get_air_seconds() -> float:
	return 2.0 * sqrt(2.0 * _hop_height / HOP_GRAVITY)


func _get_ground_share() -> float:
	return clampf(_hop_time / HOP_GROUND_SECONDS, 0.0, 1.0)


func _get_air_share() -> float:
	return clampf((_hop_time - HOP_GROUND_SECONDS) / _get_air_seconds(), 0.0, 1.0) if is_in_air() else 0.0


## Height of the feet, in the size of the body before it is scaled.
func _get_lift() -> float:
	var share := _get_air_share()
	return _hop_height * 4.0 * share * (1.0 - share) / scale.y


func _update_hop(delta: float) -> void:
	_hop_time += delta
	if _hop_height > 0.0:
		var seconds := HOP_GROUND_SECONDS + _get_air_seconds()
		if _hop_time < seconds:
			return
		_hop_time -= seconds
		_hops_left -= 1
	elif not is_travelling and _hop_time < HOP_REST_SECONDS:
		return
	else:
		_hop_time = 0.0
		_hops_left = HOPS_IN_A_ROW
	if is_travelling:
		_hop_height = HOP_HEIGHT_MOVING
	elif _hops_left <= 0:
		_hop_height = 0.0
		_hop_time = 0.0
	else:
		_hop_height = HOP_HEIGHT_TALKING if _talk_time > 0.0 else HOP_HEIGHT


func _pose_hop_legs() -> void:
	var pose := Vector3(0.0, ANKLE_HEIGHT, 0.0)
	if is_in_air():
		var share := _get_air_share()
		pose = _planted_foot(0.0, lerpf(-0.45, 0.0, smoothstep(0.0, 0.8, share)))
		pose.x += sin(share * TAU) * 0.12 if is_travelling else 0.0
		pose.y += _get_lift() + sin(share * PI) * 0.09
	elif _hop_height > 0.0:
		# Pushes off with the toes.
		pose = _planted_foot(0.0, -0.45 * smoothstep(0.65, 1.0, _get_ground_share()))
	for i in 2:
		_solve_leg(i, pose)


## Fists up in the air, and slammed down with every landing. In a rest one fist keeps shaking.
func _pose_arms() -> void:
	super()
	if not hops:
		return
	var lift := sin(_get_air_share() * PI)
	var rest := 1.0 - exp(-6.0 * _hop_time) if _hop_height <= 0.0 else 0.0
	var shake := sin(_time * 24.0)
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		var arm := Vector3(0.25, 0, side * 0.35).lerp(Vector3(1.05, 0, side * 0.60), lift)
		var elbow := Vector3(lerpf(1.25, 1.85, lift) + shake * 0.06, 0, 0)
		var rest_arm := Vector3(0.90 + shake * 0.07, 0, 0.50) if i == 0 else Vector3(-0.35, 0, -0.75)
		var rest_elbow := Vector3(1.45 + shake * 0.16, 0, 0) if i == 0 else Vector3(0.45, 0, 1.45)
		_arms[i].rotation = arm.lerp(rest_arm, rest)
		_forearms[i].rotation = elbow.lerp(rest_elbow, rest)


# --- Gestures -------------------------------------------------------------------------------

func _gesture() -> void:
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		if kind == "baby":
			# Hands in front, playing.
			_arms[i].rotation = Vector3(0.75 + sin(_time * 2.1 + i * 1.7) * 0.18, 0, side * 0.30)
			_forearms[i].rotation = Vector3(0.55 + sin(_time * 2.7 + i) * 0.15, 0, side * -0.2)
		if _talk_weight > 0.001:
			var beat := sin(_time * 5.2 + i * 1.9) * 0.5 + sin(_time * 3.1 + i) * 0.5
			var lift := 1.0 if i == 0 else 0.55
			var arm := Vector3(0.34 * lift, 0, side * 0.14)
			var elbow := Vector3((1.35 + beat * 0.28) * lift, side * (-0.15 + beat * 0.12), side * 0.12)
			_arms[i].rotation = _arms[i].rotation.lerp(arm, _talk_weight)
			_forearms[i].rotation = _forearms[i].rotation.lerp(elbow, _talk_weight)
	_head.rotation.x += sin(_time * 4.4) * 0.045 * _talk_weight
	if _held != null:
		# Nobody can miss what is in this hand.
		_forearms[0].rotation.x = maxf(_forearms[0].rotation.x, 1.15)
	if _wave_weight > 0.001:
		_arms[0].rotation = _arms[0].rotation.lerp(Vector3(0.25, 0, 1.75), _wave_weight)
		_forearms[0].rotation = _forearms[0].rotation.lerp(Vector3(0.25, 0, 1.05 + sin(_time * 9.0) * 0.38), _wave_weight)
	if _fist_weight > 0.001:
		var shake := sin(_time * 22.0)
		_arms[0].rotation = _arms[0].rotation.lerp(Vector3(1.15 + shake * 0.10, 0, 0.35), _fist_weight)
		_forearms[0].rotation = _forearms[0].rotation.lerp(Vector3(1.50 + shake * 0.22, 0, 0), _fist_weight)
	if _push_weight > 0.001:
		for i in 2:
			_arms[i].rotation = _arms[i].rotation.lerp(Vector3(1.45, 0, 0), _push_weight)
			_forearms[i].rotation = _forearms[i].rotation.lerp(Vector3(0.12, 0, 0), _push_weight)


## Sprawled limbs of somebody who fell, and bent knees of somebody who gets up.
func _loosen() -> void:
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		var sway := sin(_time * 9.0 + i * 2.3) * 0.18 * limpness
		_arms[i].rotation = _arms[i].rotation.lerp(Vector3(0.2 + sway, 0, side * 1.15), limpness)
		_forearms[i].rotation = _forearms[i].rotation.lerp(Vector3(0.65 - sway, 0, 0), limpness)
		_thighs[i].rotation = _thighs[i].rotation.lerp(Vector3(0.22 + side * 0.14 + sway, 0, side * 0.16), limpness)
		_shins[i].rotation = _shins[i].rotation.lerp(Vector3(-0.35 - side * 0.15, 0, 0), limpness)
		if squat > 0.001:
			_thighs[i].rotation = Vector3(squat, 0, side * 0.10)
			_shins[i].rotation = Vector3(-2.0 * squat, 0, 0)
			_feet[i].rotation = Vector3(squat, 0, 0)


func _turn_head(blend: float) -> void:
	var wanted := Vector2.ZERO
	if attention.is_finite():
		var local := global_basis.orthonormalized().inverse() * (attention - get_head_position())
		wanted.x = clampf(atan2(-local.x, -local.z), -MAX_HEAD_YAW, MAX_HEAD_YAW)
		wanted.y = clampf(atan2(local.y, Vector2(local.x, local.z).length()), -MAX_HEAD_PITCH, MAX_HEAD_PITCH)
	_look = _look.lerp(wanted, blend)
	_head.rotation.y += _look.x
	_head.rotation.x += _look.y


## Squeezes the eyes around their own height.
func _blink(delta: float) -> void:
	_blink_in -= delta
	if _blink_in < 0.0:
		_blink_in = randf_range(2.0, 5.5)
	if _eyes == null:
		return
	var open := 0.12 if _blink_in < 0.12 else 1.0
	_eyes.scale.y = _head_size * open
	_eyes.position.y = (PersonBuilder.EYE_HEIGHT * (1.0 - open) - BooneBuilder.HEAD.y) * _head_size
