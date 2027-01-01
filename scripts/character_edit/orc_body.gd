extends RefCounted
## The orc bodies オーク and ハイオーク for mini_model.gd. They move by the human mini's own rig: the poses,
## weapons, attacks, gestures and seats of mini_combat.gd, which takes an orc's joints through take_shape(). Each source
## (assets/characters/tripo/enemy/orc_base_000N/model.glb) is a whole painted body in one connected mesh and is left as
## it is; mesh() marks in memory how its points move, for orc_body.gdshader:
## CUSTOM0 the place in the arm, stretched out along the rest arm of the rig from the shoulder; w the weight of the arm.
## CUSTOM1 the normal there; w the weight of the head.
## CUSTOM2 the weights of the front, the back and the sides of the skirt.

## All joints are for the left side (+X), in the source's own metres; the right side mirrors them. back: how far the
## source is moved forward to stand over the rig's hips and feet. elbow, wrist, grip: the middle of the arm there and of
## what the hand closes round. seat: the top of the shoulder, where a guardian sits. carry_at, carry_hand: where a
## shouldered weapon lies and the hand on it (MiniCombat._shoulder_weapon). hang: how far an empty arm hangs out from the side (degrees), clear of the broad body.
## gap: (height, distance from the middle) of the line between arm and trunk; they part below the armpit, and above
## it blend over `soft` either way. head: height of the jaw line at depth 0, its rise per metre forward, and half its width.
## leg: the middle (x, z) and the half axes of a thigh inside the skirt, which reaches up to `belt`.
## waist: how much higher than the human's it bends. hips, rear: how much further out than on a human what is worn on
## the hips and on the back hangs. trunk: half its width and how far its front stands out, which empty hands stay clear of. eye: its middle, the radius of the white, and that of its black rim.
const SHAPES := {
	"orc": {"file": "orc_base_0001", "label": "オーク", "back": .025,
		"shoulder": Vector3(.185,.580,-.066), "elbow": Vector3(.243,.455,-.068), "wrist": Vector3(.286,.350,-.035), "grip": Vector3(.270,.286,-.014),
		"seat": Vector3(.205,.650,-.025), "carry_at": Vector3(.180,.692,-.030), "carry_hand": Vector3(.00,-.06,.80), "hang": 19., "armpit": .525, "soft": .030, "neck": .645, "head": Vector3(.645,-.22,.014), "waist": .0,
		"gap": [Vector2(.20,.235),Vector2(.32,.205),Vector2(.41,.180),Vector2(.44,.184),Vector2(.47,.199),Vector2(.50,.177),Vector2(.56,.172),Vector2(.64,.165)],
		"leg": Vector4(.104,-.018,.064,.072), "belt": .36, "hips": .050, "rear": .020, "trunk": Vector2(.18,.150), "eye": Vector4(.083,.800,.0265,.0345), "lid": Color(.612,.769,.525)},
	"high_orc": {"file": "orc_base_0002", "label": "ハイオーク", "back": .020,
		"shoulder": Vector3(.225,.690,-.060), "elbow": Vector3(.287,.545,-.072), "wrist": Vector3(.333,.390,-.024), "grip": Vector3(.313,.306,-.004),
		"seat": Vector3(.200,.770,-.030), "carry_at": Vector3(.200,.795,-.030), "carry_hand": Vector3(.00,-.06,.75), "hang": 21., "armpit": .555, "soft": .045, "neck": .775, "head": Vector3(.790,-.55,.030), "waist": .060,
		"gap": [Vector2(.22,.250),Vector2(.32,.233),Vector2(.38,.230),Vector2(.44,.213),Vector2(.50,.197),Vector2(.56,.196),Vector2(.60,.193),Vector2(.66,.186),Vector2(.72,.172),Vector2(.78,.150)],
		"leg": Vector4(.113,-.008,.064,.080), "belt": .43, "hips": .062, "rear": .035, "trunk": Vector2(.20,.190), "eye": Vector4(.0488,.8605,.0138,.0195), "lid": Color(.584,.741,.447)},
}
## The ids these bodies were saved under before.
const RENAMED := {"orc_base_0001": "orc", "orc_base_0002": "high_orc", "orc_claude_0001": "orc", "orc_claude_0002": "high_orc"}
const SHADER := preload("res://scripts/character_edit/orc_body.gdshader")
const ROOT := "res://assets/characters/tripo/enemy/"
## Rounds of averaging with the neighbours, which take the corners of the triangles out of the weights.
const ROUNDS := 5
## Over how much of the arm the elbow and the wrist are stretched out.
const ELBOW := .035
const WRIST := .022

static var _made := {} # id -> [mesh, texture]


## The joints as mini_combat.gd's take_shape() wants them.
static func rig(id: String) -> Dictionary:
	var s: Dictionary = SHAPES[id]
	var upper: float = s.shoulder.distance_to(s.elbow)
	var fore: float = s.elbow.distance_to(s.wrist)
	return {"shoulder": s.shoulder + Vector3(0, 0, s.back), "arm": Vector3(upper, upper + fore, upper + fore + s.wrist.distance_to(s.grip)),
		"neck": s.neck, "hang": s.hang, "hips": s.hips, "rear": s.rear, "trunk": s.trunk, "seat": s.seat, "carry_at": s.carry_at, "carry_hand": s.carry_hand, "blank_eyes": true}


## The body's mesh and material. part_scene: mini_model.gd's reader of a GLB.
static func make(id: String, part_scene: Callable) -> MeshInstance3D:
	if not _made.has(id):
		var scene: Node = part_scene.call(ROOT + SHAPES[id].file + "/model.glb")
		if scene == null: return null
		var source: MeshInstance3D = scene if scene is MeshInstance3D else scene.find_children("*", "MeshInstance3D", true, false)[0]
		var texture := (source.get_active_material(0) as BaseMaterial3D).albedo_texture
		_made[id] = [_mark(source.mesh, texture, SHAPES[id]), texture]
		scene.free()
	var s: Dictionary = SHAPES[id]
	var joints := rig(id)
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("atlas", _made[id][1])
	material.set_shader_parameter("own_shoulder", joints.shoulder)
	material.set_shader_parameter("arm_landmarks", joints.arm)
	material.set_shader_parameter("own_neck", s.neck)
	material.set_shader_parameter("own_waist", s.waist)
	material.set_shader_parameter("arm_hang", deg_to_rad(s.hang))
	material.set_shader_parameter("eye_place", s.eye)
	material.set_shader_parameter("lid_color", Vector3(s.lid.r, s.lid.g, s.lid.b))
	var item := MeshInstance3D.new()
	item.mesh = _made[id][0]
	item.material_override = material
	item.extra_cull_margin = 1.
	return item


static func _gap(line: Array, y: float) -> float:
	for i in range(1, line.size()):
		if y < line[i].x: return lerpf(line[i-1].y, line[i].y, clampf((y - line[i-1].x) / (line[i].x - line[i-1].x), 0., 1.))
	return line[-1].y


static func _mark(mesh: Mesh, texture: Texture2D, s: Dictionary) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var paint := texture.get_image()
	if paint.is_compressed(): paint.decompress()
	var size := paint.get_size()
	var count := points.size()
	# Weights of the arm, the head and the skirt, by where a point lies and whether leather is painted there.
	var weights := PackedVector3Array()
	weights.resize(count)
	for i in count:
		var p := points[i]
		var x := absf(p.x)
		var paint_at := paint.get_pixel(posmod(int(uvs[i].x * size.x), size.x), posmod(int(uvs[i].y * size.y), size.y))
		var leather := paint_at.r - paint_at.g > .12
		var line := _gap(s.gap, p.y)
		var soft := lerpf(.002, s.soft, smoothstep(s.armpit - .01, s.armpit + .07, p.y))
		var arm := smoothstep(line - soft, line + soft, x)
		var jaw: float = s.head.x + s.head.y * p.z
		var head := smoothstep(jaw - s.head.z, jaw + s.head.z, p.y)
		if leather and p.y > s.belt + .05 and x < .215: # the waistcoat stays on the trunk
			arm *= .3
			head = 0.
		arm *= 1. - head
		var skirt := 0.
		if p.y > .12 and p.y < s.belt + .03 and arm < .5:
			var out := Vector2((x - s.leg.x) / s.leg.z, (p.z - s.leg.y) / s.leg.w).length()
			skirt = 1. if leather or out > 1. or p.y > .30 else 0.
		weights[i] = Vector3(arm, head, skirt)
	weights = _averaged(points, indices, weights)
	var custom: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()]
	for channel in custom: channel.resize(count * 4)
	var limbs := {1.: _limb(s, 1.), -1.: _limb(s, -1.)}
	var forward := Vector3(0, 0, s.back)
	for i in count:
		var p := points[i]
		var side := -1. if p.x < 0. else 1.
		var w := weights[i]
		var at := Vector3.ZERO
		var normal := normals[i]
		if w.x > 0.:
			var limb: Dictionary = limbs[side]
			var past_elbow := smoothstep(-ELBOW, ELBOW, (p - limb.elbow).dot(limb.bend))
			var past_wrist := smoothstep(-WRIST, WRIST, (p - limb.wrist).dot(limb.turn))
			at = (limb.upper * (p - limb.shoulder)).lerp(limb.axis * limb.lengths.x + limb.fore * (p - limb.elbow), past_elbow)
			at = at.lerp(limb.axis * limb.lengths.y + limb.hand * (p - limb.wrist), past_wrist)
			normal = (limb.upper * normals[i]).lerp(limb.fore * normals[i], past_elbow).lerp(limb.hand * normals[i], past_wrist).normalized()
		points[i] = p + forward
		# Round the hips from the front by the sides to the back.
		var round := Vector2(p.x / .18, (p.z + s.back) / .14)
		round = round.normalized() if round.length() > .001 else Vector2.DOWN
		var ahead := round.y * round.y * w.z
		var values := [[at.x, at.y, at.z, w.x], [normal.x, normal.y, normal.z, w.y],
			[ahead if round.y > 0. else 0., ahead if round.y < 0. else 0., round.x * round.x * w.z, 0.]]
		for c in 3:
			for k in 4: custom[c][i * 4 + k] = values[c][k]
	arrays[Mesh.ARRAY_VERTEX] = points
	var format := 0
	for c in 3:
		arrays[Mesh.ARRAY_CUSTOM0 + c] = custom[c]
		format |= Mesh.ARRAY_CUSTOM_RGBA_FLOAT << (Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT + c * Mesh.ARRAY_FORMAT_CUSTOM_BITS)
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, format)
	return result


## How the bent arm of the source is stretched out: the turns of its three parts onto the rig's rest axis.
static func _limb(s: Dictionary, side: float) -> Dictionary:
	var mirror := Vector3(side, 1, 1)
	var shoulder: Vector3 = s.shoulder * mirror
	var elbow: Vector3 = s.elbow * mirror
	var wrist: Vector3 = s.wrist * mirror
	var grip: Vector3 = s.grip * mirror
	var axis := Vector3(side, -1, 0).normalized()
	var ways := [(elbow - shoulder).normalized(), (wrist - elbow).normalized(), (grip - wrist).normalized()]
	var upper := shoulder.distance_to(elbow)
	return {"shoulder": shoulder, "elbow": elbow, "wrist": wrist, "axis": axis, "lengths": Vector2(upper, upper + elbow.distance_to(wrist)),
		"bend": (ways[0] + ways[1]).normalized(), "turn": (ways[1] + ways[2]).normalized(),
		"upper": Basis(Quaternion(ways[0], axis)), "fore": Basis(Quaternion(ways[1], axis)), "hand": Basis(Quaternion(ways[2], axis))}


static func _averaged(points: PackedVector3Array, indices: PackedInt32Array, weights: PackedVector3Array) -> PackedVector3Array:
	# One number for all the vertices split at a seam of the atlas.
	var ids := {}
	var weld := PackedInt32Array()
	weld.resize(points.size())
	var spots := PackedVector3Array()
	for i in points.size():
		var key := Vector3i((points[i] * 20000.).round())
		if not ids.has(key):
			ids[key] = spots.size()
			spots.append(weights[i])
		weld[i] = ids[key]
	for round in ROUNDS:
		var sums := spots.duplicate()
		var counts := PackedFloat32Array()
		counts.resize(spots.size())
		counts.fill(1.)
		for i in range(0, indices.size(), 3):
			var a := weld[indices[i]]
			var b := weld[indices[i+1]]
			var c := weld[indices[i+2]]
			var total := spots[a] + spots[b] + spots[c]
			for v: int in [a, b, c]:
				sums[v] += total
				counts[v] += 3.
		for v in spots.size(): spots[v] = sums[v] / counts[v]
	var result := PackedVector3Array()
	result.resize(points.size())
	for i in points.size(): result[i] = spots[weld[i]]
	return result
