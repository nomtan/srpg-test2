extends RefCounted
## The looks of the mini body's weapons (武器の見た目) other than the loadouts' own models: which weapons a series has, and
## its models, cut out of their sheets by tools/asset_gen/character_pipeline/split_weapon_sheet.py; the katana is built by
## build_kingdom_rifle_katana.py there, and so is the rifle; the orcs' ones come from split_orc_weapons.py: a hammer, a
## club, an axe and a staff. A model lies in the
## frame of the hand that holds it, at its size, so that it is mounted as it is.
const KINGDOM := "kingdom"
const ORC := "orc"
const LABELS := {"": "標準", KINGDOM: "王国", ORC: "オーク"}
const FOLDERS := {KINGDOM: "res://assets/characters/tripo/weapon/kingdom/", ORC: "res://assets/characters/tripo/weapon/orc/"}
## The loadouts of each series. The others keep their own models.
const HAS := {KINGDOM: ["sword_only", "sword_shield", "greatsword", "greataxe", "dual_daggers", "bow", "staff", "spear", "fists", "katana", "rifle"],
	ORC: ["sword_only", "sword_shield", "greatsword", "greataxe", "staff"]}
## What a loadout of a series keeps from its own models all the same.
const OWN_PARTS := {ORC: ["shield"]}
## The loadouts that have no model but a series' (id -> the series they take when the look picked has none).
const ONLY := {"greataxe": KINGDOM, "rifle": KINGDOM}
const GAUNTLETS := "gauntlets"
## The katana in its scabbard and the empty one, both where the hand on the hilt holds the drawn blade.
const SHEATHED := "katana_sheathed"
const SCABBARD := "katana_scabbard"
## The end of the cuff of the gauntlets on the arms at rest (left; the right mirrors): CUFF of split_weapon_sheet.py down
## the arm from the shoulder.
const GAUNTLET_CUFF := Vector3(.18525, .52575, .012)
## From the palm to the tip of the weapons that are not as long as the loadouts' own (MiniCombat.TIPS), and to the foot of
## the staff and the shield: the sizes split_weapon_sheet.py and split_orc_weapons.py give them.
const TIPS := {KINGDOM: {"sword_only": .6075, "sword_shield": .6075, "greatsword": .9281, "dual_daggers": .4309, "staff": .525, "katana": .8506},
	ORC: {"sword_only": .56, "sword_shield": .56, "greatsword": .90, "greataxe": .76, "staff": .66}}
const STAFF_FOOT := {KINGDOM: .5625, ORC: .48}
const SHIELD_FOOT := {KINGDOM: .3167}
## The flat back of the shield from the middle of the fist on its handle, and from its place on the wearer's back.
const SHIELD_OUT := .052
const SHIELD_WORN := -.055
## The bow's string on its model, in bow units, and the gem of the staff.
const STRING_TOP := Vector3(.130, .395, 0)
const STRING_BOTTOM := Vector3(.130, -.395, 0)
const ARROW_REST := Vector3(.006, .04, 0)
const STAFF_GEM := {KINGDOM: Color("#5fd3f2"), ORC: Color("#a9e8d0")}
## The series whose staff has a face, on +X, that is kept to the front (MiniCombat._face_staff).
const FACED := [ORC]

static var _meshes := {}
static var _gauntlets := {}


## The ids as the recipes save them, "" (the loadouts' own models) first.
static func ids() -> Array:
	return LABELS.keys()


## The series the loadout shows when this look is picked, "" for its own model.
static func of(loadout: String, look: String) -> String:
	return look if loadout in HAS.get(look, []) else ONLY.get(loadout, "")


## Whether there is a look to pick for the loadout.
static func choice(loadout: String) -> bool:
	var looks := HAS.values().filter(func(list: Array) -> bool: return loadout in list).size()
	return looks > (1 if ONLY.has(loadout) else 0)


## A model of the series, with a material of the GLB's: {mesh, texture}. {} when the file is missing.
static func part(series: String, id: String) -> Dictionary:
	var path: String = FOLDERS[series] + id + ".glb"
	if not _meshes.has(path):
		var scene: Node
		if ResourceLoader.exists(path): scene = load(path).instantiate()
		else:
			# Not imported yet, as the parts of mini_model.gd.
			var doc := GLTFDocument.new()
			var state := GLTFState.new()
			if doc.append_from_file(path, state) != OK:
				push_error("Weapon model unavailable: " + path)
				return {}
			scene = doc.generate_scene(state)
		var source := scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		_meshes[path] = {"mesh": source.mesh, "texture": (source.get_active_material(0) as BaseMaterial3D).albedo_texture}
		scene.free()
	return _meshes[path]


## The model as a node of its own, the mesh below it as in an instantiated scene.
static func model(series: String, id: String) -> Node3D:
	var root := Node3D.new()
	var found := part(series, id)
	if found.is_empty(): return root
	var item := MeshInstance3D.new()
	item.mesh = found.mesh
	root.add_child(item)
	return root


## One of the gauntlets (outward: +1 left, -1 right) off the arm: from the end of its cuff, +Y to the fingers, +Z out of
## the back of the hand.
static func gauntlet(series: String, outward: float) -> Node3D:
	var root := Node3D.new()
	var key := [series, outward]
	if not _gauntlets.has(key):
		var found := part(series, GAUNTLETS)
		if found.is_empty(): return root
		_gauntlets[key] = _one_side(found.mesh, outward)
	var item := MeshInstance3D.new()
	item.mesh = _gauntlets[key]
	root.add_child(item)
	return root


static func _one_side(mesh: Mesh, outward: float) -> ArrayMesh:
	var along := Vector3(outward, -1, 0).normalized()
	var back := Vector3(outward, 1, 0).normalized()
	var frame := Transform3D(Basis(along.cross(back), along, back), GAUNTLET_CUFF * Vector3(outward, 1, 1)).affine_inverse()
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var kept := PackedInt32Array()
	var faces: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i in range(0, faces.size(), 3):
		if signf(points[faces[i]].x) == outward: kept.append_array(faces.slice(i, i + 3))
	# Only the vertices in use, so that the bounds are those of the one.
	var moved := {}
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in kept:
		if not moved.has(index):
			moved[index] = moved.size()
			surface.set_uv((arrays[Mesh.ARRAY_TEX_UV] as PackedVector2Array)[index])
			surface.set_normal(frame.basis * normals[index])
			surface.add_vertex(frame * points[index])
		surface.add_index(moved[index])
	surface.set_material(mesh.surface_get_material(0))
	return surface.commit()
