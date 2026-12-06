extends SkeletonModifier3D
## Scales the head bone of a v2 character (assets/characters/v2, profile "standard") after the
## animation, to set the head-to-body ratio. The head part is skinned Neck at its cut loop, blending to
## Head above it (tools/asset_gen/character_pipeline/build_v2_parts.py), so the seam stays on the
## body's neck while the head grows or shrinks about the head bone, which sits at the chin.
##
## Ratio <-> scale, as on the sheet "種族別 頭身・体格パラメータ":
##   head_scale = body_chin_z / ((head_ratio - 1) * head_height)

@export var bone_name := "head"
@export_range(0.5, 2.0, 0.01) var head_scale := 1.0

var _bone := -2


func _process_modification() -> void:
	var skeleton := get_skeleton()
	if skeleton == null: return
	if _bone == -2: _bone = skeleton.find_bone(bone_name)
	if _bone < 0: return
	skeleton.set_bone_pose_scale(_bone, Vector3.ONE * head_scale)


## The head scale that gives head_ratio heads (total height / head height).
static func scale_for_ratio(head_ratio: float, body_chin_z: float, head_height: float) -> float:
	return body_chin_z / (maxf(head_ratio - 1.0, 0.01) * head_height)


## The head ratio a head scale gives.
static func ratio_for_scale(head_scale: float, body_chin_z: float, head_height: float) -> float:
	return 1.0 + body_chin_z / (head_scale * head_height)
