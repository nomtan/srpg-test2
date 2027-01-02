extends Node3D

const BASE := "res://assets/characters/tripo/base/mini_"
const BODIES := {"human": "人間", "tough": "人間 - 強靭", "orc": "オーク", "high_orc": "ハイオーク", "orc_sub": "オーク亜種", "high_orc_sub": "ハイオーク亜種",
	"long_male": "長身-male", "long_female": "長身-female"}
## The bodies with joints and a shader of their own.
const OrcBody := preload("res://scripts/character_edit/orc_body.gd")
var human_parts := Node3D.new()
## The body of the human mini with its face, its hair and its beard. A body with "human_face" in orc_body.gd wears the hair
## and the beard, and has its own head in here too, for the face to be drawn on.
var head_parts := Node3D.new()
## The cuts that have been fitted to the broad shoulders of those bodies, next to none at all, and how far each is moved
## up and forward there.
const BROAD_CUTS := {"ショート": Vector2(.012,0), "ショート2": Vector2.ZERO, "オールバック": Vector2.ZERO, "オールバック３": Vector2.ZERO, "モヒカン": Vector2.ZERO, "ウルフカット": Vector2(.030,-.010)}
## The cuts that have been fitted to the heads of the tall humans, and what that adds to the fit in MINI_CUTS or BROAD_MODELS.
const TALL_CUTS := {"ショート": Vector4.ZERO, "ショート2": Vector4.ZERO, "セミロング": Vector4.ZERO, "ロングヘアー": Vector4.ZERO, "ちょんまげ": Vector4(-.06,.052,.002,0), "モヒカン": Vector4(.08,-.035,-.006,0),
	"長身ストレート": Vector4.ZERO, "長身ハーフアップ": Vector4.ZERO,
	"長身ハーフアップ団子": Vector4.ZERO, "長身片三つ編み": Vector4.ZERO, "長身編み込み": Vector4.ZERO, "長身ウルフ": Vector4.ZERO, "長身サイドウェーブ": Vector4.ZERO,
	"長身サイドロング": Vector4.ZERO, "長身ワイルドウルフ": Vector4.ZERO, "長身ショート": Vector4.ZERO}
## The cuts made for the tall humans, which no other body can have. Their files are not with those of the mini.
const TALL_ONLY := {"長身ストレート": "res://assets/characters/tripo/hair/long-0001/hair.glb",
	"長身ハーフアップ": "res://assets/characters/tripo/hair/long-0002/hair.glb",
	"長身ハーフアップ団子": "res://assets/characters/tripo/hair/long-0003/hair.glb",
	"長身片三つ編み": "res://assets/characters/tripo/hair/long-0004/hair.glb",
	"長身編み込み": "res://assets/characters/tripo/hair/long-0005/hair.glb",
	"長身ウルフ": "res://assets/characters/tripo/hair/long-0006/hair.glb",
	"長身サイドウェーブ": "res://assets/characters/tripo/hair/long-0007/hair.glb",
	"長身サイドロング": "res://assets/characters/tripo/hair/long-0008/hair.glb",
	"長身ワイルドウルフ": "res://assets/characters/tripo/hair/long-0009/hair.glb",
	"長身ショート": "res://assets/characters/tripo/hair/long-0010/hair.glb"}
## The cuts that are another model on those bodies, with its fit and shade: the mohawk is that of オーク戦士0001.
const BROAD_MODELS := {"モヒカン": ["mohawk-broad/hair", Vector4(.942,.088,-.018,0), 1.9]}
var cut_looks := {} # [cut, broad] -> [mesh, texture]
## The bodies of orc_body.gd made so far by their ids there, and the horns, spikes and tails by [body, part].
var orcs := {}
var orc_parts := {}
var orc_faces := {}
var base_model := 0
## The id of the outfit each body of OrcBody.OUTFITS wears, "" for none.
var orc_outfits := {}
## The outfit of the same body that an armour of OrcBody.PARTED has its lower half from, by the body, "" for its own.
var lowers := {}
## What is painted on the face of 人間 - 強靭. The patch and the ears are for the tall humans too.
var tough_eyes := 0
var tough_patch := 0
var tough_mouth := 0 # OrcBody.paint_mouth()
var tough_ears := 0
## And on the face of the tall humans, by OrcBody.TALL_EYES and so on from 1.
var tall_eyes := 0
var tall_brows := 0
var tall_mouth := 0
var tall_human_eyes := 0 # the eyes of the human in place of tall_eyes
var tall_iris := 0 # whether the iris and the brows take the colours picked, as the human's
var tall_brow_tint := 0
## What an orc is made different with: the colour of its skin, and what it
## has of its subspecies.
var orc_tint := false
var orc_skin := Color(ORC_SKIN)
var orc_horns := 0
var orc_spikes := false
var orc_tail := false
const ORC_SKIN := "de4241"
const ORC_HORNS := ["", "horns", "small", "curled"]
## The size of a body of orc_body.gd, by the slider and by its proportions; see size_ratio().
var body_scale := 1.
## The sliders of OrcBody.PROPORTIONS as they are set, 1 for 100%. All else has them times the proportions of the body.
var sliders := {}
const HAIR_ROOT := "res://assets/characters/tripo/hair/mini-"
# File, then uniform scale, vertical offset, depth and pitch (degrees) around head centre.
const MINI_CUTS := {
	# The "/hair" files are cut out of whole characters by tools/asset_gen/character_pipeline/extract_mini_hair.py.
	"ショート": ["short/hair", Vector4(1.1,-.002,-.035,0)],
	"ショート2": ["short2/hair", Vector4(1.15,-.057,-.004,0)],
	"セミロング": ["semilong/hair", Vector4(1.12,-.066,-.027,0)],
	"ショートボブ": ["shortbob/hair", Vector4(1.1,-.068,-.012,0)],
	"2ブロック": ["2block3/hair", Vector4(1.16,-.076,0,0)],
	"オールバック": ["allback2/hair", Vector4(1.12,-.05,-.016,0)],
	"オールバック３": ["allback3/hair", Vector4(1.1,-.058,-.03,0)],
	"センター分け": ["center2/hair", Vector4(1.1,-.046,-.005,0)],
	"マッシュ": ["mash2/hair", Vector4(1.03,-.002,0,0)],
	"無造作パーマ": ["muzosaparma/hair", Vector4(1.1,-.025,-.005,0)],
	"ウルフカット": ["wolf2/hair", Vector4(1.08,-.03,-.02,0)],
	"ポニーテール": ["ponytail/hair", Vector4(1.12,-.044,-.04,0)],
	"三つ編み": ["mitsuami/hair", Vector4(1.1,-.07,-.004,-3)],
	"ベリーショート": ["veryshort/hair", Vector4(1.126,-.06,-.019,0)],
	"アシンメトリー": ["asymmetry/hair", Vector4(1.11,-.052,.001,0)],
	"ツインテール": ["twintails/hair", Vector4(1.066,-.035,-.018,0)],
	"ハーフアップ": ["harfup/hair", Vector4(1.102,-.037,-.046,0)],
	"お団子": ["odango/hair", Vector4(1.118,-.04,-.017,0)],
	"モヒカン": ["mohawk/hair", Vector4(1.178,-.077,-.041,0)],
	"ドレッド": ["dread/hair", Vector4(1.107,-.06,-.032,0)],
	"ロングヘアー": ["longhair/hair", Vector4(1.049,-.032,-.012,0)],
	"73分け": ["73part/hair", Vector4(1.178,-.106,-.054,0)],
	"ツインお団子": ["twinodango/hair", Vector4(1.095,-.057,.007,0)],
	"おさげ": ["osage/hair", Vector4(1.08,-.059,.001,0)],
	"姫カット": ["himecut/hair", Vector4(1.062,-.049,-.025,0)],
	"外ハネ": ["sotohane/hair", Vector4(1.067,-.043,-.023,0)],
	"コーンロウ": ["cornrows/hair", Vector4(1.072,-.047,-.004,0)],
	"ちょんまげ": ["topknot/hair", Vector4(1.155,-.068,-.019,0)],
	# TALL_ONLY
	"長身ストレート": ["long-0001", Vector4(1.5,-.476,-.02,0)],
	"長身ハーフアップ": ["long-0002", Vector4(1.67,-.583,-.085,0)],
	"長身ハーフアップ団子": ["long-0003", Vector4(1.6,-.513,-.046,0)],
	"長身片三つ編み": ["long-0004", Vector4(1.441,-.404,.024,0)],
	"長身編み込み": ["long-0005", Vector4(1.597,-.557,-.053,0)],
	"長身ウルフ": ["long-0006", Vector4(1.45,-.417,-.007,0)],
	"長身サイドウェーブ": ["long-0007", Vector4(1.52,-.476,-.001,0)],
	"長身サイドロング": ["long-0008", Vector4(1.6,-.57,-.025,0)],
	"長身ワイルドウルフ": ["long-0009", Vector4(1.58,-.532,-.003,0)],
	"長身ショート": ["long-0010", Vector4(2.51,-1.443,-.022,0)],
}
# Cuts whose mesh includes sideburns, which the painted ones would double.
const OWN_SIDEBURNS := ["ショート", "2ブロック", "オールバック", "オールバック３", "セミロング", "ショートボブ",
	"ベリーショート", "アシンメトリー", "モヒカン", "73分け", "コーンロウ", "ちょんまげ"]
# Cuts that leave the scalp in sight behind the ears: painted as bright as the strands, it does not look like a hole.
const SCALP_TONES := {"セミロング": 1.36}
# Cuts painted paler or darker than the others: scales their shading to the same range, so that a dye looks the same on all.
const HAIR_SHADES := {"セミロング": .79, "ドレッド": 1.4, "コーンロウ": 1.2, "ショート2": .7, "オールバック３": .74, "長身ストレート": .89, "長身ハーフアップ": .96,
	"長身ハーフアップ団子": 2.2, "長身片三つ編み": 2., "長身編み込み": .86, "長身ウルフ": .8, "長身サイドウェーブ": 2.1,
	"長身サイドロング": 1.1, "長身ワイルドウルフ": 2.2, "長身ショート": 3.}
# Cuts with openings left by larger ears, which the ears of the base have to fill: see ear_reach in the shader.
const EAR_REACHES := {"セミロング": Vector3(.018,-.014,.022), "ショートボブ": Vector3(.014,.016,.016),
	"外ハネ": Vector3(.012,-.008,-.008), "姫カット": Vector3(.014,-.006,-.004), "ロングヘアー": Vector3(.005,-.006,-.010), "ドレッド": Vector3(.004,.012,.012),
	"オールバック３": Vector3(.003,.013,.013)}
# The ears of the female base are larger: the same reach would push them through the strands behind.
const FEMALE_EAR_REACHES := {"外ハネ": Vector3(.004,0,-.006), "姫カット": Vector3(.006,-.004,-.004), "ロングヘアー": Vector3(.002,-.003,-.004), "ドレッド": Vector3(0,.012,.012)}
# Modelled beards, picked after the painted ones.
const BEARD_ROOT := "res://assets/characters/tripo/beard/"
const PAINTED_BEARDS := ["なし","口髭","あご髭","フルビアード"]
const BEARDS := {"立体髭 0001": "0001", "カイゼル髭": "0002", "フルベアード": "0003", "仙人ひげ２": "0004"}
# Cut out of the knights in the same folders by tools/asset_gen/character_pipeline/extract_mini_headgear.py.
const HEADGEAR_ROOT := "res://assets/characters/tripo/armor-head/"
const HEADGEAR := {"騎士フード": "0001", "騎士 一般１": "0002", "騎士 一般２": "0003",
	"騎士長 １０人長": "0004", "騎士 １００人長": "0005", "騎士 １０００人長": "0006"}
## Headgear that leaves the face open; the others cover the whole head.
const HOODS := ["0001"]
## Room under the cloth of a hood for what the outfits and the cloaks, by their menu entries, have around the neck.
const COLLAR_ROOM := {5: .024, 7: .026, 9: .030, 11: .024, 12: .020, 14: .034, 18: .024}
const CLOAK_ROOM := {1: .040, 2: .022, 3: .026}
## The colours of the headgear as painted: its steel or cloth, and its plume or hem.
const GEAR_BASE := "c3b6aa"
const GEAR_TRIM := "3c4278"
const Ears := preload("res://scripts/character_edit/mini_ears.gd")
const SHADER := preload("res://scripts/character_edit/mini.gdshader")
const ACCENT := Color("f2cd99")
const ARMPIT_COLOR := Color("141416")
# Rings of the armpit lining in the armour's model space: x, centre y, half height, half depth.
const ARMPIT_RINGS: Array[Vector4] = [
	Vector4(.050,.490,.062,.038), Vector4(.080,.490,.076,.046), Vector4(.094,.492,.068,.040),
	Vector4(.112,.500,.048,.034), Vector4(.135,.494,.042,.030), Vector4(.160,.472,.040,.030), Vector4(.185,.456,.036,.030),
]
const Robe := preload("res://scripts/character_edit/mini_robe.gd")
const Cloak := preload("res://scripts/character_edit/mini_cloak.gd")
const Horse := preload("res://scripts/character_edit/preview_horse.gd")
## How far behind the middle of the rider the horse stands.
const HORSE_BACK := 0.04
## Seconds and height of the hop into the saddle and back down.
const HOP_SECONDS := 0.42
const HOP_HEIGHT := 0.22
var pivot := Node3D.new()
## Inside the pivot, turned by the armed stance's facing (mini_combat.gd).
var turner := Node3D.new()
var models: Array[MeshInstance3D] = []
var base_meshes: Array[Mesh] = [] # of the male and the female body, with their own ears
var ears := 0
var hairstyles: Array[MeshInstance3D] = []
var beards: Array[MeshInstance3D] = []
var headgears: Array[MeshInstance3D] = []
## The entries picked in the menus; 0 is no headgear.
var headgear := 0
var female := false
var outfit_worn := 0
var cloak_worn := 0
var cut := 0
var beard := 0
var scarf := MeshInstance3D.new()
var armor: Array[MeshInstance3D] = []
var suit: Array[MeshInstance3D] = []
var fur_armor: Array[MeshInstance3D] = []
var dark_armor: Array[MeshInstance3D] = []
var cecily_robe: Array[MeshInstance3D] = []
var priest_robe: Array[MeshInstance3D] = []
var order_armor: Array[MeshInstance3D] = []
var church_armor: Array[MeshInstance3D] = []
var scholar_robe: Array[MeshInstance3D] = []
var warrior_armor: Array[MeshInstance3D] = []
var kingdom_armor: Array[MeshInstance3D] = []
var kingdom_cape_armor: Array[MeshInstance3D] = []
var guild_coat: Array[MeshInstance3D] = []
var villager_clothes: Array[MeshInstance3D] = []
var maid_dress: Array[MeshInstance3D] = []
var spy_garb: Array[MeshInstance3D] = []
var cloak: Array[MeshInstance3D] = []
var shoulder_cloak: Array[MeshInstance3D] = []
var scarf_cloak: Array[MeshInstance3D] = []
var materials: Array[ShaderMaterial] = []
var head_scale := 1.0
## How much longer the legs are than the human mini's, by the slider and by the body.
var leg_ratio: float:
	get: return combat.legs
var phase := 0.0
var pace := 0
var visual_pace := 0.0
var blink_time := -2.8
const Reference := preload("res://scripts/character_edit/appearance.gd")
const Stances := preload("res://scripts/character_edit/mini_weapon_stances.gd")
const Arsenal := preload("res://scripts/character_edit/mini_arsenal.gd")
var combat := preload("res://scripts/character_edit/mini_combat.gd").new()
const Expressions := preload("res://scripts/character_edit/mini_expressions.gd")
## Id in mini_expressions.gd, or "" for the face as it was made. Change it with set_expression().
var expression := ""
const Talk := preload("res://scripts/character_edit/mini_talk.gd")
## Id in mini_talk.gd while talking, or "". Change it with set_talk().
var talk := ""
var talk_time := 0.
var talk_mouth := 0 # the cell on show, from 1
var gesture := ""
var gesture_time := 0.
## A cloak, or an outfit whose own cape needs the same room under a shield.
var cloaked := false
var caped := false
var mouth := 0
var brow := 0

# Asset IDs remain stable when the editor menu order changes.
const Guardians := preload("res://scripts/guardian_edit/guardians.gd")
static func asset_choices() -> Dictionary:
	var cuts := []
	for fit: Array in MINI_CUTS.values(): cuts.append(fit[0])
	cuts.append("")
	var dress := {}
	for body: String in OrcBody.OUTFITS: dress[body + "_outfit"] = [""] + OrcBody.OUTFITS[body].keys()
	for body: String in OrcBody.PARTED: dress[body + "_lower"] = [""] + OrcBody.OUTFITS[body].keys()
	return dress.merged({"base_model": BODIES.keys(), "cut": cuts, "stance": Stances.ids(), "facing": Stances.FACINGS.keys(), "weapon": Reference.MINI_WEAPONS.keys(), "weapon_look": Arsenal.ids(),
		"beard": ["", "mustache", "goatee", "full"] + BEARDS.values(), "headgear": [""] + HEADGEAR.values(),
		"guardian": Guardians.ids(), "guardian_place": Guardians.PLACES.keys(),
		"guardian_eyes": Guardians.EYES.keys()})

## How far the hair reaches out over the nape, to the side and back, for the hood of cloak 0001 to go around it.
## Zero for hair that falls past the hood: it hangs over it.
static var hair_reaches := {}
static func _hair_reach(item: MeshInstance3D, fit: Vector4) -> Vector2:
	var key := item.mesh.get_rid()
	if hair_reaches.has(key): return hair_reaches[key]
	var reach := Vector2.ZERO
	for point: Vector3 in item.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var p := point*fit.x+Vector3(0,fit.y,fit.z)
		if p.z > -.03: continue
		if p.y < .52:
			reach = Vector2.ZERO
			break
		if p.y < .675: reach = reach.max(Vector2(absf(p.x),-p.z))
	hair_reaches[key] = reach
	return reach

const OPTION_COUNTS := {"female": 2, "body_type": 6, "face_style": 5, "shape": 31,
	"eye_type": 12, "brow_type": 24, "mouth_shape": 12, "gradient_on": 2,
	"two_tone": 2, "scar": 4, "closed_eye": 3, "outfit": 19, "cloak": 4, "cloak_crest": 5, "ears": 2,
	"tough_eyes": 5, "tough_patch": 3, "tough_mouth": 8, "tough_ears": 2, "tall_eyes": 5, "tall_brows": 3, "tall_mouth": 3, "tall_human_eyes": 2, "tall_iris": 2, "tall_brow_tint": 2, "orc_tint": 2, "orc_horns": 4, "orc_spikes": 2, "orc_tail": 2}

## The crests on the back of the cloaks, in the order of the menu.
const CLOAK_CRESTS: Array[Texture2D] = [null,
	preload("res://scripts/character_edit/cloak_crest_kingdom.svg"),
	preload("res://scripts/character_edit/cloak_crest_church.svg"),
	preload("res://scripts/character_edit/cloak_crest_empire.svg"),
	preload("res://scripts/character_edit/cloak_crest_guild.svg")]
const KINGDOM_CREST := 1
## The entry of the cloak menu without a crest.
const SCARF_CLOAK := 3

## The outfit with a hood and an inner garment of their own colours, and those colours as painted.
const SCHOLAR_ROBE := 11
const SCHOLAR_HOOD := "3b4a5a"
const SCHOLAR_INNER := "3b4b57"
const SUIT_CLOTH := "91895c"

var sheathed := false
var weapon := 0
## The horse under the character while mounted; it may stand anywhere in the tree and is carried along.
var horse: Horse
var mounted := false
var hop_from := Vector3.ZERO
var hop_time := HOP_SECONDS

# Exported games have imported scenes. Raw GLB also works before the editor imports new parts.
func _part_scene(path: String) -> Node:
	if ResourceLoader.exists(path):
		return load(path).instantiate()
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(path, state) != OK:
		push_error(path)
		return null
	return doc.generate_scene(state)

func _build_model(settings := {}) -> void:
	add_child(pivot)
	pivot.add_child(turner)
	combat.turner = turner
	turner.add_child(combat)
	turner.add_child(human_parts)
	turner.add_child(head_parts)
	var parts := ["male/model", "female/model"]
	for file in parts + MINI_CUTS.keys() + BEARDS.keys():
		var fit: Array = MINI_CUTS.get(file, [])
		var is_hair := not fit.is_empty()
		var is_beard: bool = file in BEARDS
		if not settings.is_empty():
			if is_hair and MINI_CUTS.keys().find(file) != int(settings.cut): continue
			if is_beard and BEARDS.keys().find(file) + PAINTED_BEARDS.size() != int(settings.beard): continue
		var path: String = BASE+file+".glb"
		if is_beard:
			path = BEARD_ROOT + BEARDS[file] + "/beard.glb"
		elif is_hair:
			path = TALL_ONLY.get(file, HAIR_ROOT + fit[0] + ".glb")
		var scene := _part_scene(path)
		if not scene: return
		var mesh := scene as MeshInstance3D
		if not mesh:
			mesh = scene.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D
		var item := MeshInstance3D.new()
		item.mesh = mesh.mesh
		var source := mesh.get_active_material(0) as BaseMaterial3D
		_attach(item,1 if is_hair or is_beard else 0,source.albedo_texture,head_parts)
		if not is_hair and not is_beard: base_meshes.append(item.mesh)
		if is_beard:
			item.set_meta("index", BEARDS.keys().find(file))
			beards.append(item)
			item.visible = false
			item.material_override.set_shader_parameter("is_beard", true)
		if is_hair:
			item.set_meta("index", MINI_CUTS.keys().find(file))
			hairstyles.append(item)
			item.material_override.set_shader_parameter("hair_fit", fit[1])
			item.material_override.set_shader_parameter("hair_shade", HAIR_SHADES.get(file, 1.))
		scene.free()
	for id: String in HEADGEAR.values():
		var index := HEADGEAR.values().find(id) + 1
		if not settings.is_empty() and index != int(settings.get("headgear", 0)): continue
		var scene := _part_scene(HEADGEAR_ROOT + id + "/head.glb")
		if not scene: return
		var source := scene.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D
		var item := MeshInstance3D.new()
		item.mesh = source.mesh
		_attach(item,1,(source.get_active_material(0) as BaseMaterial3D).albedo_texture)
		item.material_override.set_shader_parameter("is_headgear",true)
		item.material_override.set_shader_parameter("is_hood",id in HOODS)
		item.set_meta("index",index)
		item.visible = false
		headgears.append(item)
		scene.free()
	var look: String = Arsenal.KINGDOM if settings.is_empty() else Arsenal.ids()[int(settings.get("weapon_look", 0))]
	if look != "" and Arsenal.of("fists", look) != "" and (settings.is_empty() or Reference.MINI_WEAPONS.keys()[int(settings.weapon)] == "fists"):
		var found := Arsenal.part(look, Arsenal.GAUNTLETS)
		if not found.is_empty():
			combat.gauntlets = MeshInstance3D.new()
			combat.gauntlets.mesh = found.mesh
			combat.gauntlets.visible = false
			_attach(combat.gauntlets,9,found.texture)
	var ring := TorusMesh.new()
	ring.inner_radius = .044
	ring.outer_radius = .115
	# Bake the collar position so it follows the same vertex animation.
	var arrays := ring.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in vertices.size():
		vertices[i] += Vector3(0,.631,.014)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var collar := ArrayMesh.new()
	collar.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	scarf.mesh = collar
	_attach(scarf,2,null)
	var outfit := int(settings.get("outfit", -1))
	if outfit in [-1, 3]:
		_load_gear("armor/0001",armor)
		_line_armpits()
	if outfit in [-1, 4]: _load_gear("armor/0002",suit)
	if outfit in [-1, 5]: _load_gear("armor/0003",fur_armor)
	if outfit in [-1, 6]: _load_gear("armor/0005",dark_armor)
	if outfit in [-1, 7]: _load_gear("armor/0006",cecily_robe)
	if outfit in [-1, 8]: _load_gear("armor/0007",priest_robe)
	if outfit in [-1, 9]: _load_gear("armor/0004",order_armor)
	if outfit in [-1, 10]: _load_gear("armor/0008",church_armor)
	if outfit in [-1, 11]: _load_gear("armor/0009",scholar_robe)
	if outfit in [-1, 12]: _load_gear("armor/0010",warrior_armor)
	if outfit in [-1, 13]: _load_gear("armor/0011",kingdom_armor)
	if outfit in [-1, 14]: _load_gear("armor/0012",kingdom_cape_armor)
	if outfit in [-1, 15]: _load_gear("armor/0013",guild_coat)
	if outfit in [-1, 16]: _load_gear("armor/0014",villager_clothes)
	if outfit in [-1, 17]: _load_gear("armor/0015",maid_dress)
	if outfit in [-1, 18]: _load_gear("armor/0016",spy_garb)
	if settings.is_empty() or int(settings.cloak) == 1: _load_gear("cloak/0001",cloak)
	if settings.is_empty() or int(settings.cloak) == 2:
		var item := MeshInstance3D.new()
		item.mesh = Cloak.mesh()
		_attach(item,7,null)
		item.material_override.set_shader_parameter("cloak_fitted",true)
		shoulder_cloak.append(item)
	if settings.is_empty() or int(settings.cloak) == SCARF_CLOAK:
		_load_gear("cloak/0003",scarf_cloak)
		for piece in scarf_cloak:
			piece.material_override.set_shader_parameter("cloak_fitted",true)
			piece.material_override.set_shader_parameter("cloak_scarf",true)


# Armour 0002 is one connected mesh of a whole character. Drop the head above the sloping
# rim of the collar, then the neck standing inside it, in source coordinates. The skin in the
# notch of the collar stays: it closes the front when the body leans.
func _strip_head(mesh: Mesh) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var kept := PackedInt32Array()
	for i in range(0,indices.size(),3):
		var a := indices[i]
		var b := indices[i+1]
		var c := indices[i+2]
		var p := (points[a]+points[b]+points[c])/3.
		var normal := normals[a]+normals[b]+normals[c]
		# Just over the rim, the collar faces up while the chin and the hair face down.
		var above := p.y-.6275+.198*(p.z+.0486)
		if above > .007 or (above > 0. and normal.y < 0.) or (p.y > .620 and p.z < -.052):
			continue
		# The neck faces away from its axis, the lining of the collar towards it.
		var radial := Vector3(p.x,0,p.z-.012)
		var reach := .047 if p.y > .612 else .0555
		if (p.y > .597 or p.z < .03) and p.y > .555 and radial.length() < reach and radial.dot(normal) > 0.:
			continue
		kept.append_array([a,b,c])
	arrays[Mesh.ARRAY_INDEX] = kept
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return result

# Armour 0003 is a whole character too, but its fur collar reaches up among the hair of the nape,
# where no plane separates them. Tell them apart by the paint: the skin and the hair are far more
# saturated than the fur and the steel. The leather of the collar is as warm, so it is kept by place.
func _strip_head_from_fur(mesh: Mesh, paint: Image) -> ArrayMesh:
	if paint.is_compressed(): paint.decompress()
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var size := paint.get_size()
	var kept := PackedInt32Array()
	for i in range(0,indices.size(),3):
		var a := indices[i]
		var b := indices[i+1]
		var c := indices[i+2]
		var p := (points[a]+points[b]+points[c])/3.
		if p.y > .555:
			var uv := (uvs[a]+uvs[b]+uvs[c])/3.
			var colour := paint.get_pixel(posmod(int(uv.x*size.x),size.x),posmod(int(uv.y*size.y),size.y))
			# Dark strands have a low difference, but a high one for their brightness.
			var span := colour.r-colour.b
			var warm := span > .30 or (p.y > .615 and colour.r > .28 and span > .5*colour.r)
			# The neck stands inside the collar. Its front, in the notch, stays to close the collar.
			var neck := Vector2(p.x,p.z).length() < .052 and (p.y > .597 or p.z < .03)
			if p.y > .655 or (warm and (neck or p.y > .612)):
				continue
		kept.append_array([a,b,c])
	arrays[Mesh.ARRAY_INDEX] = kept
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return result

# Armour 0005 is a whole character as well. Its steel and cloth are grey, so any warm paint above
# the chest is the face, the neck or the hair. The leather straps beside the neck have bright rivets.
func _strip_head_from_steel(mesh: Mesh, paint: Image) -> ArrayMesh:
	if paint.is_compressed(): paint.decompress()
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var size := paint.get_size()
	var kept := PackedInt32Array()
	for i in range(0,indices.size(),3):
		var a := indices[i]
		var b := indices[i+1]
		var c := indices[i+2]
		var p := (points[a]+points[b]+points[c])/3.
		if p.y > .64: continue
		if p.y > .56 and (absf(p.x) < .07 or p.y > .61):
			var uv := (uvs[a]+uvs[b]+uvs[c])/3.
			var colour := paint.get_pixel(posmod(int(uv.x*size.x),size.x),posmod(int(uv.y*size.y),size.y))
			if colour.r > .42 and colour.r-colour.b > .3*colour.r: continue
		kept.append_array([a,b,c])
	arrays[Mesh.ARRAY_INDEX] = kept
	arrays[Mesh.ARRAY_COLOR] = _mark_skirt(points)
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return result

# The long skirt of armour 0005 hangs clear of the legs, but shares their mesh. Mark its front, back
# and side cloths with a zero in the red, green or blue vertex colour: see skirt_pose in the shader.
func _mark_skirt(points: PackedVector3Array) -> PackedColorArray:
	var marks := PackedColorArray()
	marks.resize(points.size())
	marks.fill(Color.WHITE)
	for i in points.size():
		var p := points[i]
		var x := absf(p.x)
		if p.y > .39 or p.y < .06 or x > .20: continue
		if _on_knee_plate(p): continue
		if x > lerpf(.146,.128,clampf((p.y-.20)/.10,0.,1.))-9.*p.z*p.z and absf(p.z) < .115 and x > .09:
			marks[i] = Color(1,1,0)
		elif p.y > .11 and p.z > .0725:
			marks[i] = Color(0,1,1)
		elif p.y > .11 and p.z < -.07:
			marks[i] = Color(1,0,1)
	return marks

# The knee plates stand out as far as the cloths beside them, and a vertex moved with a cloth would be
# pulled out of its plate into a spike. The side cloths end behind the plates, the front one between them.
func _on_knee_plate(p: Vector3) -> bool:
	var x := absf(p.x)
	return x > .0775 and x < .125 and p.y < .275 and p.z > .055 and (x > .09 or (p.y < .20 and p.z < .076))

# All exports use identity transforms and one atlas per piece.
func _load_gear(folder: String, pieces: Array[MeshInstance3D]) -> void:
	var path := "res://assets/characters/tripo/%s/model.glb" % folder
	var scene := _part_scene(path)
	if not scene: return
	for node in scene.find_children("*","MeshInstance3D",true,false):
		var source := node as MeshInstance3D
		var bounds := source.mesh.get_aabb()
		var part := 3 # torso
		if folder.begins_with("cloak"):
			part = 7
		elif folder in ["armor/0002","armor/0003","armor/0005"] or Robe.fits(folder):
			part = 8 # the whole outfit, gloves included
		elif bounds.position.y < .01:
			part = 5 # boots
		elif absf(bounds.get_center().x) > .10:
			part = 4 # sleeves and pauldrons
		elif bounds.end.y < .40:
			part = 6 # skirt and trousers
		var item := MeshInstance3D.new()
		var material := source.get_active_material(0) as BaseMaterial3D
		item.mesh = source.mesh
		if folder == "armor/0002":
			item.mesh = _strip_head(source.mesh)
		elif folder == "armor/0003":
			item.mesh = _strip_head_from_fur(source.mesh,material.albedo_texture.get_image())
		elif folder == "armor/0005":
			item.mesh = _strip_head_from_steel(source.mesh,material.albedo_texture.get_image())
		elif folder == "cloak/0001":
			item.mesh = Cloak.mark_hood(source.mesh)
		elif folder == "cloak/0003":
			item.mesh = Cloak.cut_scarf(source.mesh,material.albedo_texture)
		elif Robe.fits(folder):
			item.mesh = Robe.cut(folder,source.mesh,material.albedo_texture)
		_attach(item,part,material.albedo_texture)
		pieces.append(item)
	scene.free()

# The breastplate and sleeves are separate open shells, so a swinging arm opens a gap between them.
# Run a black tube from inside the chest into each sleeve, posed as part of the sleeve.
func _line_armpits() -> void:
	const SIDES := 20
	var swatch := Image.create(1,1,false,Image.FORMAT_RGB8)
	swatch.fill(ARMPIT_COLOR)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.,1.]:
		var first := 0 if side < 0. else ARMPIT_RINGS.size()*SIDES
		for ring in ARMPIT_RINGS:
			for i in SIDES:
				var angle := TAU*i/SIDES*side
				st.set_uv(Vector2(.5,.5))
				st.add_vertex(Vector3(side*ring.x,ring.y+ring.z*cos(angle),ring.w*sin(angle)))
		for r in ARMPIT_RINGS.size()-1:
			for i in SIDES:
				var a := first+r*SIDES+i
				var b := first+r*SIDES+(i+1)%SIDES
				for index in [a,a+SIDES,b,b,a+SIDES,b+SIDES]:
					st.add_index(index)
	st.generate_normals()
	var item := MeshInstance3D.new()
	item.mesh = st.commit()
	_attach(item,4,ImageTexture.create_from_image(swatch))
	armor.append(item)

func _attach(item: MeshInstance3D, part: int, texture: Texture2D, parent: Node3D = null) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("arm_landmarks",combat.ARM_LANDMARKS)
	mat.set_shader_parameter("part",part)
	mat.set_shader_parameter("atlas",texture)
	mat.set_shader_parameter("lining",Vector3(ARMPIT_COLOR.r,ARMPIT_COLOR.g,ARMPIT_COLOR.b))
	if part == 8:
		mat.set_shader_parameter("shoulder_cloth",preload("res://scripts/character_edit/mini_shoulder_cloth.png"))
	if part == 7:
		mat.set_shader_parameter("cloak_pattern",preload("res://scripts/character_edit/cloak_0001.svg"))
		mat.set_shader_parameter("cloak_crest",CLOAK_CRESTS[KINGDOM_CREST])
	if part == 0:
		mat.set_shader_parameter("eyes",preload("res://scripts/character_edit/mini_eyes.png"))
		mat.set_shader_parameter("drawn_eyes",preload("res://scripts/character_edit/mini_drawn_eyes.png"))
		mat.set_shader_parameter("drawn_brows",preload("res://scripts/character_edit/mini_drawn_brows.png"))
		mat.set_shader_parameter("mouths",preload("res://scripts/character_edit/mini_mouths.svg"))
		mat.set_shader_parameter("ex_mouths",preload("res://scripts/character_edit/mini_expression_mouths.svg"))
	item.material_override = mat
	item.extra_cull_margin = 1.
	# The gauntlets; the rest is not for an orc, which has its own painted clothing and face.
	if part == 9: turner.add_child(item)
	else: (human_parts if parent == null else parent).add_child(item)
	models.append(item)
	materials.append(mat)

## Makes a body of orc_body.gd, with the sliders and the pose as they are on the others.
func _bring_orc(id: String) -> void:
	if orcs.has(id): return
	_hang_orc(orcs, id, OrcBody.make(id, _part_scene))
	if not OrcBody.shape(id).has("human_face"): return
	var found := OrcBody.face(id, _part_scene)
	var item := MeshInstance3D.new()
	item.mesh = found[0]
	_attach(item, 0, found[1], head_parts)
	_take_settings(item.material_override)
	item.material_override.set_shader_parameter("own_face", true)
	orc_faces[id] = item

func _hang_orc(into: Dictionary, key: Variant, item: MeshInstance3D) -> void:
	if item == null: return
	_take_settings(item.material_override)
	into[key] = item
	turner.add_child(item)
	models.append(item)
	materials.append(item.material_override)

## Gives a material made later what has been set on the others.
func _take_settings(material: ShaderMaterial) -> void:
	for uniform: Dictionary in material.shader.get_shader_uniform_list():
		if material.get_shader_parameter(uniform.name) != null: continue
		var value: Variant = materials[0].get_shader_parameter(uniform.name)
		if value != null: material.set_shader_parameter(uniform.name, value)

## The body of orc_body.gd on show, "" for the human mini.
func orc_id() -> String:
	var id: String = BODIES.keys()[base_model]
	if orc_outfits.get(id, "") != "": return OrcBody.OUTFITS[id][orc_outfits[id]]
	return id if OrcBody.has(id) else ""

## Whether the face on show is the human mini's, on its own head or another.
func has_human_face() -> bool:
	return orc_id() == "" or OrcBody.shape(orc_id()).has("human_face")

## Whether the body on show can wear the human's hair.
func has_human_hair() -> bool:
	return orc_id() == "" or OrcBody.shape(orc_id()).has("human_hair")

## And its modelled beards.
func has_human_beard() -> bool:
	return orc_id() == "" or OrcBody.shape(orc_id()).has("human_beard")

## The cuts that the body on show can have, {} for all but TALL_ONLY.
func body_cuts() -> Dictionary:
	if orc_id() == "" or not has_human_hair(): return {}
	return TALL_CUTS if OrcBody.shape(orc_id()).has("human") else BROAD_CUTS

## Whether the skin of the body on show takes the human colours.
func has_human_skin() -> bool:
	return orc_id() == "" or OrcBody.human(orc_id())

## Whether the face on show can have the eyepatch and the other ears.
func has_patch() -> bool:
	return OrcBody.patched(orc_id())

## Whether OrcBody.EYES and OrcBody.MOUTHS can be painted on the face on show.
func has_own_features() -> bool:
	return OrcBody.featured(orc_id())

## The mesh of the body on show that has its head.
func orc_head() -> MeshInstance3D:
	var id := orc_id()
	return orc_parts.get([id, "head"], orc_faces.get(id, orcs[id]))

## Where the human hair is on the body: its scale, height and depth.
func hair_place() -> Vector3:
	return Vector3(1, 0, 0) if orc_id() == "" else OrcBody.shape(orc_id()).get("human_hair", Vector3(1, 0, 0))

## Shows the head of the body on show, and fits the hair to it. Another body's is a male's, without the human's clothes and headgear.
func _fit_head() -> void:
	head_parts.visible = has_human_hair()
	var place := hair_place()
	var jaw: Vector3 = place if orc_id() == "" else OrcBody.shape(orc_id()).get("human_beard", place)
	for id: String in orc_faces:
		orc_faces[id].visible = id == orc_id()
		orc_faces[id].material_override.set_shader_parameter("face_place", OrcBody.shape(id).human_face)
		orc_faces[id].material_override.set_shader_parameter("head_cover", 0)
	for item: MeshInstance3D in head_parts.get_children():
		var material := item.material_override as ShaderMaterial
		material.set_shader_parameter("head_only", orc_id() != "")
		material.set_shader_parameter("head_place", jaw if item in beards else place)
		material.set_shader_parameter("head_neck", combat.joint_neck)
		material.set_shader_parameter("head_legs", combat.own_legs)
		material.set_shader_parameter("outfit", outfit_worn if orc_id() == "" else 0)
		material.set_shader_parameter("female", female and orc_id() == "")
	for item in hairstyles:
		var index: int = item.get_meta("index")
		var cut_name: String = MINI_CUTS.keys()[index]
		var move: Variant = body_cuts().get(cut_name, Vector2.ZERO)
		var fit: Vector4 = MINI_CUTS[cut_name][1]
		if BROAD_MODELS.has(cut_name):
			var broad := orc_id() != ""
			if broad: fit = BROAD_MODELS[cut_name][1]
			_swap_cut(item, cut_name, broad)
		item.material_override.set_shader_parameter("hair_fit", fit + (move if move is Vector4 else Vector4(0, move.x, move.y, 0)))
	for i in 2: models[i].visible = orc_id() == "" and female == (i == 1)
	_fit_ears()
	_fit_headgear()

## Gives a cut of BROAD_MODELS the model for the body on show.
func _swap_cut(item: MeshInstance3D, cut_name: String, broad: bool) -> void:
	if not cut_looks.has([cut_name, false]): cut_looks[[cut_name, false]] = [item.mesh, item.material_override.get_shader_parameter("atlas")]
	if broad and not has_human_hair(): return
	if broad and not cut_looks.has([cut_name, true]):
		var scene := _part_scene(HAIR_ROOT + BROAD_MODELS[cut_name][0] + ".glb")
		if scene == null: return
		var source := (scene if scene is MeshInstance3D else scene.find_children("*", "MeshInstance3D", true, false)[0]) as MeshInstance3D
		cut_looks[[cut_name, true]] = [source.mesh, (source.get_active_material(0) as BaseMaterial3D).albedo_texture]
		scene.free()
	item.mesh = cut_looks[[cut_name, broad]][0]
	item.material_override.set_shader_parameter("atlas", cut_looks[[cut_name, broad]][1])
	item.material_override.set_shader_parameter("hair_shade", BROAD_MODELS[cut_name][2] if broad else HAIR_SHADES.get(cut_name, 1.))

## Shows the body picked with all that is its own, and poses it by its joints.
func _dress_orc() -> void:
	var id := orc_id()
	if id != "": _bring_orc(id)
	combat.take_shape(OrcBody.rig(id) if id != "" else {})
	# Long legs are posed without a weapon as well.
	combat.materials = materials
	combat._uniform("rigged", combat.posed() or gesture != "" or mounted)
	human_parts.visible = id == ""
	_fit_head()
	for other: String in orcs: orcs[other].visible = other == id
	var worn: Array[String] = []
	if id != "" and OrcBody.DONORS.has(BODIES.keys()[base_model]):
		if orc_horns > 0: worn.append(ORC_HORNS[orc_horns])
		if orc_spikes and OrcBody.SHAPES.has(id): worn.append("spikes") # the outfits cover the back and the crown
		if orc_tail: worn.append("tail")
	var wearer := OrcBody.wearer(id)
	var below: String = OrcBody.OUTFITS[wearer].get(lowers.get(wearer, ""), "") if wearer in OrcBody.PARTED else ""
	if below != "" and below != id: worn.append(below)
	else: below = ""
	if id != "" and OrcBody.shape(id).has("head_of"): worn.append("head")
	if tough_ears and has_patch(): worn.append("ears")
	for which in worn:
		if orc_parts.has([id, which]): continue
		_hang_orc(orc_parts, [id, which], OrcBody.head(id, _part_scene) if which == "head" else
			OrcBody.ears(id, _part_scene) if which == "ears" else
			OrcBody.lower(id, which, _part_scene) if which == below else OrcBody.part(id, which, _part_scene))
	for key: Array in orc_parts: orc_parts[key].visible = key[0] == id and key[1] in worn
	if id == "": return
	orcs[id].material_override.set_shader_parameter("half", 1 if below != "" else 0)
	if has_own_features():
		OrcBody.paint_eyes(orc_head(), tough_eyes)
		OrcBody.paint_mouth(orc_head(), tough_mouth)
	if OrcBody.tall(id): OrcBody.paint_tall(orc_head(), tall_eyes, tall_brows, tall_mouth, tall_human_eyes > 0, tall_iris > 0, tall_brow_tint > 0)
	if has_patch():
		orc_head().material_override.set_shader_parameter("eyepatch", tough_patch)
		orc_head().material_override.set_shader_parameter("ears_off", tough_ears > 0)
	# The tail of the red subspecies always takes the colour of the skin it is on.
	var color: Color = orc_skin if orc_tint else OrcBody.shape(id).lid
	for item: MeshInstance3D in [orcs[id]] + worn.filter(func(which: String) -> bool: return which == "tail").map(func(which: String) -> MeshInstance3D: return orc_parts[[id, which]]):
		item.material_override.set_shader_parameter("skin_tinted", orc_tint or item != orcs[id])
		item.material_override.set_shader_parameter("skin_tint", Vector3(color.r, color.g, color.b))

func _change(key: String, value: Variant) -> void:
	# Not of the body: shown by the edit screen (guardian_page.gd).
	if key.begins_with("guardian"): return
	if key in OrcBody.PROPORTIONS:
		sliders[key] = value
		value *= OrcBody.proportion(BODIES.keys()[base_model], key)
	match key:
		"base_model":
			base_model = int(value)
			_dress_orc()
			for slider: String in sliders: _change(slider, sliders[slider])
			_fit_size()
			combat.cloaked = base_model == 0 and (cloaked or caped)
			return
		"orc_outfit", "tough_outfit", "long_male_outfit", "long_female_outfit", "tough_lower", "long_male_lower", "long_female_lower", "tough_eyes", "tough_patch", "tough_mouth", "tough_ears", "tall_eyes", "tall_brows", "tall_mouth", "tall_human_eyes", "tall_iris", "tall_brow_tint", "orc_tint", "orc_skin", "orc_horns", "orc_spikes", "orc_tail":
			match key:
				"orc_outfit", "tough_outfit", "long_male_outfit", "long_female_outfit": orc_outfits[key.trim_suffix("_outfit")] = asset_choices()[key][int(value)]
				"tough_lower", "long_male_lower", "long_female_lower": lowers[key.trim_suffix("_lower")] = asset_choices()[key][int(value)]
				"tough_eyes", "tough_patch", "tough_mouth", "tough_ears", "tall_eyes", "tall_brows", "tall_mouth", "tall_human_eyes", "tall_iris", "tall_brow_tint": set(key, int(value))
				"orc_skin": orc_skin = value
				"orc_horns": orc_horns = int(value)
				_: set(key, value == 1)
			_dress_orc()
			return
		"body_scale":
			body_scale = value
			_fit_size()
			return
		"mouth_shape":
			mouth = value
		"brow_type":
			brow = value
		"weapon":
			weapon = int(value)
			var id: String = Reference.MINI_WEAPONS.keys()[weapon]
			combat.materials = materials
			combat.equip("stowed_" + id if sheathed and id not in combat.NOT_WORN else id)
			return
		"weapon_look":
			combat.look = Arsenal.ids()[int(value)]
			return
		"stance":
			combat.stance = Stances.ids()[int(value)]
			return
		"facing":
			combat.facing = Stances.FACINGS.keys()[int(value)]
			return
		"closed_eye":
			combat.materials = materials
			combat.closed_eye = int(value)
			return
		"build": combat.body = value
		"arms":
			combat.reach = value
		"female":
			value = value == 1
			female = value
		"ears":
			ears = int(value)
			_fit_ears()
			return
		"headgear":
			headgear = int(value)
			_fit_headgear()
			_fit_ears()
			return
		"head_scale":
			head_scale = value
		"neck_offset":
			value = .055 * (value - 1.)
			combat.neck_offset = value
		"torso_offset":
			# Convert the slider ratio to the shoulder displacement shared by the rig and meshes.
			value = (combat.SHOULDER.y - combat.HIP.y) * (value - 1.0)
			combat.torso_offset = value
		"legs":
			combat.legs = value
		"cut":
			cut = int(value)
			_fit_headgear()
			var cut_name: String = (MINI_CUTS.keys() + [""])[int(value)]
			for model in models:
				if model in orcs.values() or model in orc_parts.values(): continue
				model.material_override.set_shader_parameter("has_hair", value >= 0 and value < MINI_CUTS.size())
				model.material_override.set_shader_parameter("own_sideburns", cut_name in OWN_SIDEBURNS)
				model.material_override.set_shader_parameter("scalp_tone", SCALP_TONES.get(cut_name, 1.))
				model.material_override.set_shader_parameter("ear_reach", EAR_REACHES.get(cut_name, Vector3.ZERO))
			models[1].material_override.set_shader_parameter("ear_reach", FEMALE_EAR_REACHES.get(cut_name, EAR_REACHES.get(cut_name, Vector3.ZERO)))
			return
		"outfit":
			outfit_worn = int(value)
			_fit_headgear()
			caped = value in [14, 18]
			combat.cloaked = base_model == 0 and (cloaked or caped)
			scarf.visible = value == 2
			for piece in armor:
				piece.visible = value == 3
			for piece in suit:
				piece.visible = value == 4
			for piece in fur_armor:
				piece.visible = value == 5
			for piece in dark_armor:
				piece.visible = value == 6
			for piece in cecily_robe:
				piece.visible = value == 7
			for piece in priest_robe:
				piece.visible = value == 8
			for piece in order_armor:
				piece.visible = value == 9
			for piece in church_armor:
				piece.visible = value == 10
			for piece in scholar_robe:
				piece.visible = value == 11
			for piece in warrior_armor:
				piece.visible = value == 12
			for piece in kingdom_armor:
				piece.visible = value == 13
			for piece in kingdom_cape_armor:
				piece.visible = value == 14
			for piece in guild_coat:
				piece.visible = value == 15
			for piece in villager_clothes:
				piece.visible = value == 16
			for piece in maid_dress:
				piece.visible = value == 17
			for piece in spy_garb:
				piece.visible = value == 18
		"cloak":
			cloaked = value > 0
			cloak_worn = int(value)
			_fit_headgear()
			combat.cloaked = base_model == 0 and (cloaked or caped)
			for piece in cloak:
				piece.visible = value == 1
			for piece in shoulder_cloak:
				piece.visible = value == 2
			for piece in scarf_cloak:
				piece.visible = value == SCARF_CLOAK
			return
		"cloak_crest":
			for piece in cloak + shoulder_cloak:
				piece.material_override.set_shader_parameter("cloak_crest", CLOAK_CRESTS[int(value)])
			for piece in cloak: piece.mesh = Cloak.marked if value == KINGDOM_CREST else Cloak.plain_back()
			return
		"beard":
			beard = int(value)
			_fit_headgear()
			for mat in materials:
				mat.set_shader_parameter("style", maxi(0, value - 1))
			value = value > 0 and value < PAINTED_BEARDS.size()
		"gradient_on","two_tone":
			value = value == 1
	if value is Color:
		value = Vector3(value.r,value.g,value.b)
	for mat in materials:
		mat.set_shader_parameter(key,value)
	if key in ["female","outfit"]: _fit_head()

## Shows the headgear, and puts away the hair and the beard that it covers.
func _fit_headgear() -> void:
	var gear := headgear if orc_id() == "" else 0
	for item in headgears: item.visible = gear == item.get_meta("index")
	var cover := 0 if gear == 0 else 2 if HEADGEAR.values()[headgear-1] in HOODS else 1
	for i in 2: models[i].material_override.set_shader_parameter("head_cover", cover)
	var room := maxf(COLLAR_ROOM.get(outfit_worn, 0.), CLOAK_ROOM.get(cloak_worn, 0.))
	for item in headgears: item.material_override.set_shader_parameter("cloth_room", room)
	for item in hairstyles: item.visible = cover == 0 and cut == item.get_meta("index")
	for item in beards: item.visible = cover != 1 and has_human_beard() and beard == PAINTED_BEARDS.size() + int(item.get_meta("index"))
	# The hood of cloak 0001 goes around whatever stands out over the nape.
	var reach := Vector2.ZERO
	for item in hairstyles:
		if item.visible: reach = _hair_reach(item, MINI_CUTS.values()[cut][1])
	for item in headgears:
		if item.visible: reach = _hair_reach(item, Vector4(1,0,0,0))
	for piece in cloak: piece.material_override.set_shader_parameter("hair_reach", reach)

## Gives the body on show the chosen ears. Long ones have no room under headgear.
func _fit_ears() -> void:
	for i in base_meshes.size():
		if not models[i].visible: continue
		var elf := ears == 1 and headgear == 0
		models[i].mesh = Ears.elf(base_meshes[i], i == 1) if elf else base_meshes[i]
		models[i].material_override.set_shader_parameter("elf_ears", elf)

## Metres from the soles to the crown standing upright, without hair or gear, at the edit screen's scale.
## Follows mini.gdshader: the base bodies are 1 m tall and the head grows about y = .655.
func standing_height_m() -> float:
	var head := .655 if combat.own_legs == 1. else combat.joint_neck + combat.HIP.y*(combat.own_legs-1.)
	return size_ratio() * (1. + (1.-head)*(head_scale-1.) + combat.neck_offset + combat.torso_offset + combat.HIP.y*(leg_ratio-combat.own_legs))

## How much larger than the human mini the body stands, with all it holds.
func size_ratio() -> float:
	return 1. if base_model == 0 else body_scale

func _fit_size() -> void:
	turner.scale = Vector3.ONE * size_ratio()

## Lays an expression over the chosen eyes, brows and mouth; "" puts them back. False for an unknown id.
func set_expression(id: String) -> bool:
	if id != "" and not Expressions.LIST.has(id): return false
	expression = id
	# A gesture may be holding a face of its own.
	combat._uniform("blink", 0.)
	combat._uniform("blush", 0.)
	combat._uniform("sweat", 0.)
	combat._uniform("mouth_shape", mouth)
	combat._uniform("brow_type", brow)
	var look := Expressions.uniforms(id)
	for key: String in look: combat._uniform(key, look[key])
	if talk != "": combat._uniform("ex_mouth", talk_mouth)
	combat.gaze = look.ex_gaze
	return true

## Moves the mouth as in talking, over the expression's or the gesture's own, until "" stops it. False for an unknown id.
func set_talk(id: String) -> bool:
	if id != "" and not Talk.LIST.has(id): return false
	if id == talk: return true
	talk = id
	talk_time = 0.
	talk_mouth = 0
	if id == "": combat._uniform("ex_mouth", Expressions.uniforms(expression).ex_mouth)
	else: _move_mouth(0.)
	return true

func _move_mouth(delta: float) -> void:
	talk_time += delta
	var cell := Expressions.MOUTHS.find(Talk.mouth_at(talk, talk_time)) + 1
	if cell == talk_mouth: return
	talk_mouth = cell
	combat._uniform("ex_mouth", cell)

func _process(delta: float) -> void:
	# The armed rig blends its own poses. Ease the unarmed stride into the idle.
	var next_pace := float(pace)
	if (combat.kind == "" or combat.on_back()) and gesture == "":
		next_pace = move_toward(visual_pace, next_pace, delta * 9.0)
	if visual_pace != next_pace:
		visual_pace = next_pace
		_change("pace", visual_pace)
	if talk != "": _move_mouth(delta)
	blink_time += delta
	if blink_time >= 0.0:
		_change("blink",smoothstep(0.,.075,blink_time)*(1.-smoothstep(.10,.22,blink_time)))
		if blink_time >= .22:
			blink_time = -randf_range(2.6,5.0)
	if pace:
		# Longer legs take as many metres in fewer strides.
		var strides: float = combat.Stride.cadence(pace,size_ratio()) if combat.long_legged() else [0.,.92,1.64,1.86][pace]/size_ratio()
		phase = fmod(phase+delta*TAU*strides,TAU)
		_change("phase",phase)
	if gesture == RISE:
		gesture_time += delta
		combat.animate_rise(gesture_time)
	elif gesture != "":
		gesture_time += delta
		combat.animate_gesture(gesture, gesture_time)
		if expression != "":
			pass # it takes the place of the gesture's own face
		elif gesture == "laugh":
			combat._uniform("blink", smoothstep(.1,.35,gesture_time))
			combat._uniform("mouth_shape", 10 if sin(gesture_time*16.) > -.4 else 2)
		elif gesture == "talk":
			combat._uniform("mouth_shape", 6 if sin(gesture_time*19.) + sin(gesture_time*6.)*.65 > .1 else mouth)
		elif combat.StandPoses.POSES.has(gesture):
			var face: Dictionary = combat.StandPoses.POSES[gesture].face
			for key: String in face: combat._uniform(key, face[key])
		elif combat.SitPoses.POSES.has(gesture):
			var face: Dictionary = combat.SitPoses.POSES[gesture].get("face", {})
			for key: String in face: combat._uniform(key, face[key])
	elif combat.kind != "" or combat.long_legged():
		combat.animate(delta,phase,pace)
	if mounted: _ride(delta)
	elif hop_time < HOP_SECONDS:
		pivot.position = _hop(Vector3.ZERO, delta)


## The gesture of standing up from a sitting pose.
const RISE := "rise"


## Sits down in a pose of mini_sit_poses.gd, the weapon put away, or changes to it when seated; "" stands up again.
## Takes combat.SIT_TIME (see sit_settled); once up, stand() gives the weapon back.
func sit(id: String) -> void:
	if gesture == "":
		if id == "": return
		combat.equip("")
		combat._uniform("rigged", true)
		pace = 0
		visual_pace = 0.
		_change("pace", 0.)
		combat.sit_from = {}
	else:
		combat.sit_from = combat.output
		set_expression(expression) # the last pose may have held a face of its own
	gesture = RISE if id == "" else id
	gesture_time = 0.


func sit_settled() -> bool:
	return gesture_time >= combat.SIT_TIME


## On the feet at once, with the weapon it had.
func stand() -> void:
	if gesture == "": return
	gesture = ""
	combat.sit_from = {}
	set_expression(expression)
	_change("weapon", weapon)


## Sits on the horse with both hands on the reins, the weapon put away.
func mount(on: Horse) -> void:
	horse = on
	mounted = true
	combat.equip("")
	for flag in ["rigged", "grip_right", "grip_left"]:
		combat._uniform(flag, true)


## Back on the ground with the weapon it had.
func dismount() -> void:
	horse = null
	mounted = false
	pivot.position = Vector3.ZERO
	_change("weapon", weapon)


## Eases the body in from a global point: into the saddle or down from it.
func hop(from: Vector3) -> void:
	hop_from = to_local(from)
	hop_time = 0.0


func _hop(goal: Vector3, delta: float) -> Vector3:
	hop_time = minf(hop_time + delta, HOP_SECONDS)
	var t := hop_time / HOP_SECONDS
	return hop_from.lerp(goal, smoothstep(0.0, 1.0, t)) + Vector3.UP * HOP_HEIGHT * sin(PI * t)


func _ride(delta: float) -> void:
	horse.advance(pace, delta)
	var seat := Vector3(0, Horse.SIZE * (Horse.SEAT + horse.bounce) - combat.HIP.y * leg_ratio * size_ratio(), 0)
	var hopping := hop_time < HOP_SECONDS
	pivot.position = _hop(seat, delta) if hopping else seat
	horse.global_transform = global_transform * Transform3D(pivot.basis, pivot.basis * Vector3(0, 0, -HORSE_BACK))
	var pose := combat._body({"pitch": 9.0 if pace == 3 else 5.0 if pace == 2 else 0.0})
	for side: String in ["R", "L"]:
		var x := combat._s(side)
		var hip := combat._hip_rest(side)
		pose["foot_" + side] = hip + Vector3(x*0.139, -0.182*leg_ratio, 0.012)
		pose["knee_" + side] = Vector3(x*0.62, 0, 1)
		pose["turn_" + side] = x*0.22
		var grip := combat._shoulder(pose, side) + Vector3(-x*0.022, -0.103, 0.203)*combat.reach
		combat._hold(pose, side, grip, Vector3.UP, Vector3(x*0.55,-1,0))
	combat._apply(pose)
	if hopping:
		horse.drape()
		return
	for side: String in ["R", "L"]:
		horse.rein(combat._s(side), horse.to_local(combat.hands[side].global_position))


func build(data: Dictionary) -> void:
	var settings: Dictionary = data.settings
	_build_model(settings)
	combat.materials = materials
	sheathed = data.sheathed
	for body: String in OrcBody.OUTFITS: # before the body, which they take the place of
		orc_outfits[body] = asset_choices()[body + "_outfit"][int(settings.get(body + "_outfit", 0))]
	for key: String in settings:
		var value: Variant = settings[key]
		if key in OPTION_COUNTS:
			value = int(value)
		if key != "weapon": _change(key, Color.html(value) if value is String else value)
	_change("weapon", settings.weapon)
