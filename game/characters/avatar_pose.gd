class_name AvatarPose
extends SkeletonModifier3D
## Small life on top of the clips: leaning into turns, looking at things, hair that follows late.

var lean := 0.0          ## Roll into a turn, radians.
var pitch := 0.0         ## Lean into acceleration, radians.
var look_yaw := 0.0      ## Head turn towards a point of interest, radians.
var look_pitch := 0.0
var hair_push := Vector3.ZERO  ## Acceleration in character space, pushes loose hair.

var _lean := 0.0
var _pitch := 0.0
var _yaw := 0.0
var _look_pitch := 0.0
var _hair := Vector3.ZERO
var _hair_speed := Vector3.ZERO
var _bones := {}


func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null:
		return
	if _bones.is_empty():
		for bone in ["spine", "chest", "neck", "head", "hair1", "hair2"]:
			_bones[bone] = skeleton.find_bone(bone)
	delta = minf(delta, 0.05)
	_lean = lerpf(_lean, lean, 1.0 - exp(-9.0 * delta))
	_pitch = lerpf(_pitch, pitch, 1.0 - exp(-9.0 * delta))
	_yaw = lerpf(_yaw, clampf(look_yaw, -1.15, 1.15), 1.0 - exp(-7.0 * delta))
	_look_pitch = lerpf(_look_pitch, clampf(look_pitch, -0.5, 0.5), 1.0 - exp(-7.0 * delta))
	_turn(skeleton, "spine", Vector3(_pitch * 0.5, 0.0, _lean * 0.6))
	_turn(skeleton, "chest", Vector3(_pitch * 0.5, _yaw * 0.18, _lean * 0.4))
	_turn(skeleton, "neck", Vector3(_look_pitch * 0.4 - _pitch * 0.4, _yaw * 0.32, -_lean * 0.4))
	_turn(skeleton, "head", Vector3(_look_pitch * 0.6 - _pitch * 0.4, _yaw * 0.5, -_lean * 0.3))
	# Damped spring for loose hair.
	var pull := (hair_push - _hair) * 90.0 - _hair_speed * 9.0
	_hair_speed += pull * delta
	_hair = (_hair + _hair_speed * delta).limit_length(0.9)
	_turn(skeleton, "hair1", _hair * 0.55)
	_turn(skeleton, "hair2", _hair)


## Rotate a bone around skeleton-space axes, on top of whatever the clip did.
func _turn(skeleton: Skeleton3D, bone: String, euler: Vector3) -> void:
	var index: int = _bones[bone]
	if index < 0 or euler.length_squared() < 0.000001:
		return
	var rest := skeleton.get_bone_global_rest(index).basis.orthonormalized()
	var parent := skeleton.get_bone_parent(index)
	var parent_rest := skeleton.get_bone_global_rest(parent).basis.orthonormalized() if parent >= 0 else Basis.IDENTITY
	var spin := Basis.from_euler(euler)
	var local := parent_rest.inverse() * spin * parent_rest
	skeleton.set_bone_pose_rotation(index, (local * Basis(skeleton.get_bone_pose_rotation(index))).get_rotation_quaternion())
	assert(rest.is_finite())
