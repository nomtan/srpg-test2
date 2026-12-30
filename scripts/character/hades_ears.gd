extends SkeletonModifier3D
## Holds the ears of Hades as his expression wants them (hades_expressions.gd), over what the clip does with them.
## Laid back and spread to the side, in radians.
var right := Vector2.ZERO
var left := Vector2.ZERO
var _right := Vector2.ZERO
var _left := Vector2.ZERO


func _process_modification_with_delta(delta: float) -> void:
	var share := 1. - exp(-14. * delta)
	_right = _right.lerp(right, share)
	_left = _left.lerp(left, share)
	_hold("RightEar", _right, 1.)
	_hold("LeftEar", _left, -1.)


func _hold(ear: String, how: Vector2, side: float) -> void:
	var skeleton := get_skeleton()
	var bone := skeleton.find_bone(ear)
	# The turn is about the axes of the standing cat (X to its left, Z ahead), carried along by the head.
	var head := skeleton.get_bone_global_rest(skeleton.get_bone_parent(bone)).basis.get_rotation_quaternion()
	var turn := Quaternion(Vector3.BACK, how.y * side) * Quaternion(Vector3.RIGHT, how.x)
	skeleton.set_bone_pose_rotation(bone, head.inverse() * turn * head * skeleton.get_bone_pose_rotation(bone))
