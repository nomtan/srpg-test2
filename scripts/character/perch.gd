extends RefCounted
## Where something small can sit on a character (hades_cat.gd): on the crown and on the shoulders, following every pose.
## The mini bodies are posed in their shader, so their head and chest are worked out here the way mini.gdshader does it.
const Mini := preload("res://scripts/character_edit/mini_model.gd")
## Of the mini body at rest, in its own metres: the turning point of the head, and the outer top of a bare shoulder.
const NECK := .64
const HEAD_BASE := .655
const SHOULDER := Vector3(.150, .635, .0)
## Part of the crown a cat lies on: half its width, from its back to its front.
const CROWN := Vector3(.075, -.10, .06)
## How much higher the shoulder is in the outfits with pauldrons, collars or furs (mini_model.gd, outfit_worn).
const SHOULDER_PADS := {3: .035, 4: .03, 5: .04, 6: .035, 9: .03, 10: .035, 12: .035, 13: .035, 14: .035}

static var _crowns := {}


## The top of the head in global space, unscaled: Y out of the crown, Z the way the face looks.
static func head(model: Node3D) -> Transform3D:
	if model is Mini:
		var top := Vector3(0, crown(model), -.02)
		return _global(model, _mini_head(model), top)
	# The height is in the model's metres, the skeleton is scaled inside it.
	var inner: float = model.skeleton.global_basis.get_scale().y / model.global_basis.get_scale().y
	return _bone(model, "head", Vector3(0, model.standing_height_m() / inner + .02, -.02))


## The top of a shoulder in global space, unscaled. side: 1 the character's left (+X), -1 its right.
static func shoulder(model: Node3D, side: float) -> Transform3D:
	if model is Mini:
		var at := SHOULDER + Vector3(0, SHOULDER_PADS.get(model.outfit_worn, 0.), 0)
		if model.combat.shoulder_seat != Vector3.ZERO: at = model.combat.shoulder_seat # an orc (orc_body.gd)
		at.x = side * (at.x + .111 * (float(model.combat.body) - 1.))
		return _global(model, _mini_chest(model), at + Vector3(0, _rise(model) - model.combat.neck_offset, 0))
	var skeleton: Skeleton3D = model.skeleton
	var arm := skeleton.find_bone("mixamorig_LeftArm" if side > 0. else "mixamorig_RightArm")
	var rest := skeleton.get_bone_global_rest(arm).origin
	return _bone(model, "mixamorig_Spine2", rest + Vector3(side * .03, .06, 0))


static func _global(model: Mini, posed: Transform3D, at: Vector3) -> Transform3D:
	var space := model.turner.global_transform * posed
	return Transform3D(space.basis.orthonormalized(), space * at)


## at: in the skeleton's rest space.
static func _bone(model: Node3D, bone: String, at: Vector3) -> Transform3D:
	var skeleton: Skeleton3D = model.skeleton
	var index := skeleton.find_bone(bone)
	var moved := skeleton.global_transform * skeleton.get_bone_global_pose(index) * skeleton.get_bone_global_rest(index).affine_inverse()
	return Transform3D(moved.basis.orthonormalized(), moved * at)


## How much higher the head stands than at rest, by the sliders of the legs, the trunk and the neck.
static func _rise(model: Mini) -> float:
	return (model.leg_ratio - 1.) * .33 + model.combat.torso_offset + model.combat.neck_offset


static func _rigged(model: Mini) -> bool:
	return model.materials[0].get_shader_parameter("rigged") == true and model.combat.output.has("head")


## Takes a point of the standing head to where it is in the present pose.
static func _mini_head(model: Mini) -> Transform3D:
	if not _rigged(model): return _stride(model)
	var pose: Dictionary = model.combat.output
	var neck := Vector3(0, model.combat.joint_neck + _rise(model), 0)
	return Transform3D(pose.head, (pose.chest as Transform3D) * neck) * Transform3D(Basis.IDENTITY, -neck)


static func _mini_chest(model: Mini) -> Transform3D:
	return model.combat.output.chest if _rigged(model) else _stride(model)


## The unarmed walk and run: the trunk leans from the hips and bounces twice a stride (the end of vertex() in the shader).
static func _stride(model: Mini) -> Transform3D:
	var pace: float = model.visual_pace
	var sprint := clampf(pace - 2., 0., 1.)
	var fast := clampf(pace - 1., 0., 1.)
	var speed := fast + .12 * sprint
	var lean := Basis(Vector3.RIGHT, .19 * minf(speed, 1.) + .20 * sprint)
	var hips := Vector3(0, .33 * model.leg_ratio, 0)
	var bounce := lerpf(.008, -.014 - .010 * speed, fast)
	var off := Vector3(0, -.014, .036) * sprint
	off.y += minf(1., pace) * model.leg_ratio * (-.008 - .004 * speed + bounce * cos(model.phase * 2.))
	return Transform3D(lean, hips + off) * Transform3D(Basis.IDENTITY, -hips)


## Height of the crown with the hair or the headgear on, standing upright.
static func crown(model: Mini) -> float:
	var worn: Array[MeshInstance3D] = []
	for item in model.models.slice(0, 2) + model.hairstyles + model.headgears:
		if item.visible: worn.append(item)
	var top := 0.
	if not model.has_human_hair(): worn = [] # whatever the human under it wears
	var place: Vector3 = model.hair_place()
	for item in worn: top = maxf(top, _top_of(item) * place.x + place.y)
	if model.orc_id() != "": top = maxf(top, _top_of(model.orc_head()))
	return top + (top - HEAD_BASE) * (model.head_scale - 1.) + _rise(model)


## The middle height over the squares of the crown, so that a single tuft does not lift the seat.
static func _top_of(item: MeshInstance3D) -> float:
	var fit: Variant = item.material_override.get_shader_parameter("hair_fit")
	var set_in: Vector4 = fit if fit != null else Vector4(1, 0, 0, 0)
	var key := [item.mesh.get_rid(), set_in]
	if _crowns.has(key): return _crowns[key]
	var squares := {}
	for point: Vector3 in item.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var p := point * set_in.x + Vector3(0, set_in.y, set_in.z)
		if absf(p.x) > CROWN.x or p.z < CROWN.y or p.z > CROWN.z or p.y < .8: continue
		var square := Vector2i(floori(p.x / .03), floori(p.z / .03))
		squares[square] = maxf(squares.get(square, 0.), p.y)
	var heights := squares.values()
	heights.sort()
	_crowns[key] = 0. if heights.is_empty() else heights[heights.size() / 2]
	return _crowns[key]
