class_name TripSwirl
extends ColorRect
## The "tripgat": a slowly turning spiral of soft colours with a dark hole in the middle. Built for comfort: the
## colours drift slowly, the bands only differ a little in brightness and nothing ever flashes. With reduced motion
## (Drunk.reduced_motion) it stands still. `depth` (0 to 1) makes the spiral wind tighter and the hole bigger; it
## follows the wanted depth slowly, so a miss never jumps on screen.

const SHADER_CODE: String = """
shader_type canvas_item;

uniform float depth = 0.5;
uniform float aspect = 1.78;
uniform float turn = 0.0;
uniform float opacity = 0.9;

vec3 hsv_to_rgb(vec3 c) {
	vec4 k = vec4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
	vec3 p = abs(fract(c.xxx + k.xyz) * 6.0 - k.www);
	return c.z * mix(k.xxx, clamp(p - k.xxx, 0.0, 1.0), c.y);
}

void fragment() {
	vec2 p = UV - 0.5;
	p.x *= aspect;
	float r = length(p);
	float a = atan(p.y, p.x);
	float twist = 2.0 + depth * 4.0;
	float spiral = a / 6.2831853 * 5.0 + log(r + 0.02) * twist - turn;
	float band = 0.5 + 0.5 * sin(spiral * 6.2831853);
	float hue = fract(spiral * 0.15 + turn * 0.25);
	vec3 colour = hsv_to_rgb(vec3(hue, 0.55, 0.55 + 0.2 * band));
	float hole = smoothstep(0.02, 0.2 + depth * 0.15, r);
	colour *= mix(0.12, 1.0, hole);
	COLOR = vec4(colour, opacity);
}
"""

## Turns of the spiral per second. Slow on purpose.
@export var speed: float = 0.1
## How fast the shown depth follows the wanted one, per second.
@export var follow: float = 0.6

## The wanted depth, 0 (almost out) to 1 (deep in).
var depth: float = 0.5
## The depth on screen.
var shown_depth: float = 0.5

var _turn: float = 0.0
var _material: ShaderMaterial = null


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = SHADER_CODE
	_material = ShaderMaterial.new()
	_material.shader = shader
	material = _material


func _process(delta: float) -> void:
	advance(delta)


## Lets time pass: the spiral turns and the depth on screen moves towards the wanted depth.
func advance(delta: float) -> void:
	if not Drunk.reduced_motion:
		_turn = fmod(_turn + speed * delta, 1000.0)
	shown_depth = move_toward(shown_depth, clampf(depth, 0.0, 1.0), follow * delta)
	_material.set_shader_parameter("depth", shown_depth)
	_material.set_shader_parameter("turn", _turn)
	_material.set_shader_parameter("aspect", size.x / maxf(size.y, 1.0))


## How much of the world shines through: 0 is not there, 0.9 is the full trip.
func set_opacity(value: float) -> void:
	_material.set_shader_parameter("opacity", clampf(value, 0.0, 1.0))
