class_name PersonVisual
extends Boone
## Body of a person, dressed from a look dictionary. Moves like Boone, and can look, talk, wave and sit.
## Call setup() before it enters the tree and animate() once per step.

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

static var _meshes: Dictionary[String, ArrayMesh] = {}

## Global position to look at, or INF to look around.
var attention: Vector3 = Vector3.INF
var kind: String = "adult"

var _talk_time: float = 0.0
var _wave_time: float = 0.0
var _talk_weight: float = 0.0
var _wave_weight: float = 0.0
var _look := Vector2.ZERO
var _blink_in: float = 2.0

@onready var _eyes: MeshInstance3D = $Hips/Spine/Head/Eyes


func _ready() -> void:
	# Nobody should breathe in step.
	_time = randf() * 20.0
	_blink_in = randf_range(0.5, 4.0)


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


## Gives the skeleton the proportions of an adult, a child or a baby.
func _place_bones(look: Dictionary, hair_style: String) -> void:
	var sizes := PROPORTIONS[kind]
	var head: Vector3 = sizes["head"]
	var torso: Vector3 = sizes["torso"]
	var arm: Vector3 = sizes["arm"]
	var leg: Vector3 = sizes["leg"]
	var foot: float = sizes["foot"]
	if kind == "adult":
		var build := str(look.get("build", "slim" if hair_style in ["bun", "long", "ponytail"] else "regular"))
		torso = BUILDS.get(build, Vector3.ONE)
		arm = Vector3(torso.x, 1.0, torso.x)
		leg = Vector3(lerpf(1.0, torso.x, 0.6), 1.0, lerpf(1.0, torso.x, 0.6))
	var hips_height := (ANKLE_HEIGHT * foot + (THIGH_LENGTH + SHIN_LENGTH) * leg.y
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
		_size_bone(path + "/Foot" + side, BooneBuilder.ANKLE, Vector3.ONE * foot, Vector3(0, -SHIN_LENGTH * leg.y, 0))

	var height := float(look.get("height", DEFAULT_HEIGHT[kind]))
	if kind == "adult" and height < 1.3:
		# A factor instead of meters.
		height *= DEFAULT_HEIGHT[kind]
	scale = Vector3.ONE * clampf(height / BASE_HEIGHT[kind], 0.75, 1.15)


func _size_bone(path: String, joint: Vector3, size: Vector3, at: Vector3) -> void:
	var bone := get_node(path) as Node3D
	bone.position = at
	for child in bone.get_children():
		var visual := child as MeshInstance3D
		if visual != null:
			visual.scale = size
			visual.position = Vector3(0, -joint.y * size.y, 0)


func get_head_position() -> Vector3:
	return _head.global_position + Vector3.UP * 0.18 * scale.y * (PROPORTIONS[kind]["head"] as Vector3).y


func talk(seconds: float = 3.0) -> void:
	_talk_time = seconds


func wave(seconds: float = 2.5) -> void:
	_wave_time = seconds


func is_waving() -> bool:
	return _wave_time > 0.0


## Speed over the ground in m/s, in the direction the body faces.
func animate(speed: float, delta: float) -> void:
	update_motion(speed / scale.y, 0.0, true, delta)
	_talk_time = maxf(_talk_time - delta, 0.0)
	_wave_time = maxf(_wave_time - delta, 0.0)
	var blend := 1.0 - exp(-7.0 * delta)
	_talk_weight = lerpf(_talk_weight, 1.0 if _talk_time > 0.0 else 0.0, blend)
	_wave_weight = lerpf(_wave_weight, 1.0 if _wave_time > 0.0 else 0.0, blend)
	_gesture()
	_turn_head(1.0 - exp(-5.0 * delta))
	_blink(delta)


## Only adults walk. Children stand still and babies sit.
func _pose_legs() -> void:
	if kind == "adult":
		super()
	elif kind == "baby":
		for i in 2:
			var side := 1.0 if i == 0 else -1.0
			var kick := maxf(sin(_time * 1.3 + i * 2.0), 0.0) * 0.12
			_thighs[i].rotation = Vector3(1.50 + kick, side * -0.42, 0)
			_shins[i].rotation = Vector3(-0.30 - kick, 0, 0)
			_feet[i].rotation = Vector3(0.12, 0, 0)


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
	if _wave_weight > 0.001:
		_arms[0].rotation = _arms[0].rotation.lerp(Vector3(0.25, 0, 1.75), _wave_weight)
		_forearms[0].rotation = _forearms[0].rotation.lerp(Vector3(0.25, 0, 1.05 + sin(_time * 9.0) * 0.38), _wave_weight)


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
	var size := (PROPORTIONS[kind]["head"] as Vector3).y
	var open := 0.12 if _blink_in < 0.12 else 1.0
	_eyes.scale.y = size * open
	_eyes.position.y = (PersonBuilder.EYE_HEIGHT * (1.0 - open) - BooneBuilder.HEAD.y) * size
