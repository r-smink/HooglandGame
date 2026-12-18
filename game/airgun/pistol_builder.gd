class_name PistolBuilder
extends RefCounted
## The model and the sound of the pistol, made in code when first needed: a few boxes and a short bang.
## Forward is -Z, the middle of the grip is the origin. Nothing on it shows a brand.

const MATERIAL_PATH: String = "res://props/prop_material.tres"
const POLYMER := Color("232427")
const SLIDE := Color("34373c")
const SLIDE_DARK := Color("1a1b1e")
## Where the hands hold it, and where the bullet leaves it.
const RIGHT_HAND := Vector3(0, -0.035, 0.012)
const LEFT_HAND := Vector3(-0.028, -0.045, 0.0)
const MUZZLE := Vector3(0, 0.052, -0.165)

static var _mesh: ArrayMesh = null
static var _bang: AudioStreamWAV = null


static func get_mesh() -> ArrayMesh:
	if _mesh == null:
		_mesh = _pistol().commit(load(MATERIAL_PATH) as Material)
	return _mesh


static func get_bang() -> AudioStreamWAV:
	if _bang == null:
		_bang = _make_bang()
	return _bang


static func _pistol() -> PropPart:
	var part := PropPart.new()
	# The grip leans back a little, with the trigger guard in front of it.
	part.turn = Transform3D(Basis(Vector3.RIGHT, 0.28), Vector3.ZERO)
	part.box(Vector3(0, -0.035, 0.01), Vector3(0.03, 0.105, 0.045), POLYMER, 0.005)
	part.turn = Transform3D.IDENTITY
	part.box(Vector3(0, 0.015, -0.055), Vector3(0.03, 0.022, 0.14), POLYMER, 0.004)
	part.pipe(PropPart.arc(Vector3(0, 0.002, -0.042), Vector3(0, 0, 0.022), Vector3(0, -0.022, 0), 0.0, PI, 6),
			0.004, POLYMER)
	part.shine = PropPart.METAL
	part.box(Vector3(0, 0.045, -0.072), Vector3(0.026, 0.03, 0.18), SLIDE, 0.003)
	part.box(Vector3(0, 0.063, -0.15), Vector3(0.004, 0.007, 0.006), SLIDE_DARK)
	part.box(Vector3(0, 0.063, 0.008), Vector3(0.014, 0.007, 0.006), SLIDE_DARK)
	part.pipe([Vector3(0, 0.052, -0.155), MUZZLE], 0.006, SLIDE_DARK, Color.BLACK, 8)
	return part


## A sharp crack with a short low thump, a little quieter than real.
static func _make_bang() -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	samples.resize(ceili(0.35 * PropSounds.RATE))
	var random := RandomNumberGenerator.new()
	random.seed = 11
	var noise := 0.0
	for i in samples.size():
		var time := float(i) / PropSounds.RATE
		noise = lerpf(noise, random.randf_range(-1.0, 1.0), 0.55)
		var crack := noise * exp(-time / 0.018)
		var thump := sin(TAU * (70.0 + 120.0 * exp(-time / 0.01)) * time) * exp(-time / 0.07)
		var tail := noise * 0.25 * exp(-time / 0.12)
		samples[i] = minf(time / 0.0005, 1.0) * (crack + thump * 0.8 + tail)
	return PropSounds._to_stream(samples, 0.5)
