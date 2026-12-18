class_name AirGunPose
extends RefCounted
## Puts the rifle in both hands of the player, in front of the body or against the shoulder.
## Call apply() after the body has moved. Works for every hero, the hands follow the size of the body.

const ARM_PATH: String = "Hips/Spine/Arm%s"
## Distance from the elbow to the palm, for the arm of Boone.
const PALM_REACH: float = 0.325
## Place of the grip compared to the spine, for a body of normal size.
const CARRY_GRIP := Vector3(0.13, 0.02, -0.21)
const CARRY_DIRECTION := Vector3(-0.70, 0.52, -0.48)
## The end of the stock rests here, compared to the feet.
const SHOULDER := Vector3(0.115, 1.475, -0.02)
const STOCK_DROP: float = 0.035
const TWIST: float = -0.42
const LEFT_ELBOW := Vector3(-0.35, -1.0, 0.1)
const RIGHT_ELBOW := Vector3(0.75, -0.8, 0.25)
## The pistol: the grip in front of the belly when carried, pointing down, and at arm's length below the eyes.
const PISTOL_CARRY := Vector3(0.0, 1.02, -0.3)
const PISTOL_CARRY_DIRECTION := Vector3(0.0, -0.75, -1.0)
const PISTOL_EYE := Vector3(0.0, 1.5, 0.0)
const PISTOL_REACH: float = 0.5
const PISTOL_LEFT_ELBOW := Vector3(-0.7, -1.0, 0.15)
const PISTOL_RIGHT_ELBOW := Vector3(0.7, -1.0, 0.15)


## aim runs from 0, carried, to 1, at the shoulder. target is the point to aim at. Returns the place of the rifle.
static func apply(visual: Node3D, target: Vector3, aim: float) -> Transform3D:
	var body := visual.get_child(0) as Node3D
	var size := body.global_basis.get_scale().y
	var spine := body.get_node("Hips/Spine") as Node3D
	var head := spine.get_node("Head") as Node3D
	var facing := visual.global_basis.orthonormalized()
	var pivot := visual.global_position + facing * SHOULDER * size
	var direction := (target - pivot).normalized()
	# The right shoulder goes back, the head keeps looking ahead.
	spine.rotation.y = lerpf(spine.rotation.y, TWIST, aim)
	head.rotation.y = lerpf(head.rotation.y, -TWIST, aim)
	head.rotation.x = lerpf(head.rotation.x, asin(clampf(direction.y, -1.0, 1.0)) * 0.7, aim)
	head.rotation.z = lerpf(head.rotation.z, -0.12, aim)

	var chest := spine.global_transform.orthonormalized()
	var carried := Transform3D(chest.basis * Basis.looking_at(CARRY_DIRECTION), chest * (CARRY_GRIP * size))
	var aimed_basis := Basis.looking_at(direction)
	var aimed := Transform3D(aimed_basis, pivot + aimed_basis * Vector3(0, STOCK_DROP, -AirgunBuilder.STOCK_LENGTH))
	var rifle := carried.interpolate_with(aimed, aim)
	_reach(body, "Right", rifle * AirgunBuilder.RIGHT_HAND, facing * RIGHT_ELBOW)
	_reach(body, "Left", rifle * AirgunBuilder.LEFT_HAND, facing * LEFT_ELBOW)
	return rifle


## The pistol in both hands: low in front of the body when carried, at arm's length in front of the eyes when
## aimed. aim runs from 0 to 1, target is the point to aim at. Returns the place of the pistol.
static func apply_pistol(visual: Node3D, target: Vector3, aim: float) -> Transform3D:
	var body := visual.get_child(0) as Node3D
	var size := body.global_basis.get_scale().y
	var head := body.get_node("Hips/Spine/Head") as Node3D
	var facing := visual.global_basis.orthonormalized()
	var pivot := visual.global_position + facing * PISTOL_EYE * size
	var direction := (target - pivot).normalized()
	head.rotation.x = lerpf(head.rotation.x, asin(clampf(direction.y, -1.0, 1.0)) * 0.7, aim)
	var carried_basis := facing * Basis.looking_at(PISTOL_CARRY_DIRECTION)
	var carried := Transform3D(carried_basis, visual.global_position + facing * PISTOL_CARRY * size)
	var aimed_basis := Basis.looking_at(direction)
	var aimed := Transform3D(aimed_basis, pivot + direction * PISTOL_REACH * size + Vector3.DOWN * 0.06 * size)
	var pistol := carried.interpolate_with(aimed, aim)
	_reach(body, "Right", pistol * PistolBuilder.RIGHT_HAND, facing * PISTOL_RIGHT_ELBOW)
	_reach(body, "Left", pistol * PistolBuilder.LEFT_HAND, facing * PISTOL_LEFT_ELBOW)
	return pistol


## Bends the shoulder and the elbow so the palm reaches a point.
static func _reach(body: Node3D, side: String, point: Vector3, elbow_side: Vector3) -> void:
	var arm := body.get_node(ARM_PATH % side) as Node3D
	var forearm := arm.get_node("Forearm" + side) as Node3D
	var from := arm.global_position
	var upper := from.distance_to(forearm.global_position)
	var lower := PALM_REACH * (forearm.get_node("Mesh") as Node3D).scale.y * body.global_basis.get_scale().y
	var offset := point - from
	var distance := clampf(offset.length(), absf(upper - lower) + 0.02, upper + lower - 0.004)
	var along := offset.normalized()
	var bend := (elbow_side - along * elbow_side.dot(along)).normalized()
	var turn := acos(clampf((upper * upper + distance * distance - lower * lower) / (2.0 * upper * distance), -1.0, 1.0))
	var to_elbow := (along * cos(turn) + bend * sin(turn)) * upper
	var to_hand := along * distance - to_elbow
	var hinge := to_elbow.cross(to_hand).normalized()
	_point(arm, to_elbow, hinge)
	_point(forearm, to_hand, hinge)


## Turns a bone, which hangs along its -Y, to a direction. The elbow bends around its X axis.
static func _point(bone: Node3D, direction: Vector3, hinge: Vector3) -> void:
	var up := -direction.normalized()
	var parent := (bone.get_parent() as Node3D).global_basis.orthonormalized()
	bone.basis = parent.inverse() * Basis(hinge, up, hinge.cross(up))
