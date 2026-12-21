extends Node3D

const BASE := "res://assets/characters/tripo/base/mini_"
const HAIR_ROOT := "res://assets/characters/tripo/hair/mini-"
# File, then uniform scale, vertical offset, depth and pitch (degrees) around head centre.
const MINI_CUTS := {
	# The "/hair" files are cut out of whole characters by tools/asset_gen/character_pipeline/extract_mini_hair.py.
	"ショート": ["short/hair", Vector4(1.1,-.002,-.035,0)],
	"セミロング": ["semilong/hair", Vector4(1.12,-.066,-.027,0)],
	"ショートボブ": ["shortbob/hair", Vector4(1.1,-.068,-.012,0)],
	"2ブロック": ["2block3/hair", Vector4(1.16,-.076,0,0)],
	"オールバック": ["allback2/hair", Vector4(1.12,-.05,-.016,0)],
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
}
# Cuts whose mesh includes sideburns, which the painted ones would double.
const OWN_SIDEBURNS := ["ショート", "2ブロック", "オールバック", "セミロング", "ショートボブ",
	"ベリーショート", "アシンメトリー", "モヒカン", "73分け", "コーンロウ", "ちょんまげ"]
# Cuts that leave the scalp in sight behind the ears: painted as bright as the strands, it does not look like a hole.
const SCALP_TONES := {"セミロング": 1.36}
# Cuts painted paler or darker than the others: scales their shading to the same range, so that a dye looks the same on all.
const HAIR_SHADES := {"セミロング": .79, "ドレッド": 1.4, "コーンロウ": 1.2}
# Cuts with openings left by larger ears, which the ears of the base have to fill: see ear_reach in the shader.
const EAR_REACHES := {"セミロング": Vector3(.018,-.014,.022), "ショートボブ": Vector3(.014,.016,.016),
	"外ハネ": Vector3(.012,-.008,-.008), "姫カット": Vector3(.014,-.006,-.004), "ロングヘアー": Vector3(.005,-.006,-.010), "ドレッド": Vector3(.004,.012,.012)}
# The ears of the female base are larger: the same reach would push them through the strands behind.
const FEMALE_EAR_REACHES := {"外ハネ": Vector3(.004,0,-.006), "姫カット": Vector3(.006,-.004,-.004), "ロングヘアー": Vector3(.002,-.003,-.004), "ドレッド": Vector3(0,.012,.012)}
# Modelled beards, picked after the painted ones.
const BEARD_ROOT := "res://assets/characters/tripo/beard/"
const PAINTED_BEARDS := ["なし","口髭","あご髭","フルビアード"]
const BEARDS := {"立体髭 0001": "0001", "カイゼル髭": "0002", "フルベアード": "0003", "仙人ひげ２": "0004"}
const SHADER := preload("res://scripts/character_edit/mini.gdshader")
const ACCENT := Color("f2cd99")
const ARMPIT_COLOR := Color("141416")
# Rings of the armpit lining in the armour's model space: x, centre y, half height, half depth.
const ARMPIT_RINGS: Array[Vector4] = [
	Vector4(.050,.490,.062,.038), Vector4(.080,.490,.076,.046), Vector4(.094,.492,.068,.040),
	Vector4(.112,.500,.048,.034), Vector4(.135,.494,.042,.030), Vector4(.160,.472,.040,.030), Vector4(.185,.456,.036,.030),
]
var pivot := Node3D.new()
var camera := Camera3D.new()
var models: Array[MeshInstance3D] = []
var hairstyles: Array[MeshInstance3D] = []
var beards: Array[MeshInstance3D] = []
var scarf := MeshInstance3D.new()
var armor: Array[MeshInstance3D] = []
var suit: Array[MeshInstance3D] = []
var fur_armor: Array[MeshInstance3D] = []
var cloak: Array[MeshInstance3D] = []
var materials: Array[ShaderMaterial] = []
var column: VBoxContainer
var swatches: Array[Callable] = [] # puts back each colour of the category being built
var panel := PanelContainer.new()
var details := PanelContainer.new()
var categories := VBoxContainer.new()
var category_group := ButtonGroup.new()
var pages := TabContainer.new()
var controls := VBoxContainer.new()
var zoom := 1.0
var head_scale := 1.0
var leg_ratio := 1.0
var phase := 0.0
var pace := 0
var blink_time := -2.8
var dragging := false
var pitch := 0.0
const Reference := preload("res://scripts/character_edit/character_edit_screen.gd")
var combat := preload("res://scripts/character_edit/mini_combat.gd").new()
var sheathe_button := CheckButton.new()
var weapon_index := 0
const GESTURES := {"laugh":"笑う", "cross":"腕を組む", "kneel":"ひざまずく", "pray":"祈る", "down":"うつむく", "talk":"話す（手振り）"}
var gesture_menu := OptionButton.new()
var gesture := ""
var gesture_time := 0.
var mouth := 0
var actions := GridContainer.new()

func _ready() -> void:
	add_child(pivot)
	pivot.add_child(combat)
	add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.position.z = 3
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color("d9dade")
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color.WHITE
	camera.environment.ambient_light_energy = .76
	var light := DirectionalLight3D.new()
	add_child(light)
	light.rotation_degrees = Vector3(-35,-32,0)
	light.light_energy = .75
	var parts := ["male/model", "female/model"]
	for file in parts + MINI_CUTS.keys() + BEARDS.keys():
		var fit: Array = MINI_CUTS.get(file, [])
		var is_hair := not fit.is_empty()
		var is_beard: bool = file in BEARDS
		var path: String = BASE+file+".glb"
		if is_beard:
			path = BEARD_ROOT + BEARDS[file] + "/beard.glb"
		elif is_hair:
			path = HAIR_ROOT + fit[0] + ".glb"
		var scene: Node
		if file in parts and ResourceLoader.exists(path):
			scene = load(path).instantiate()
		else:
			var doc := GLTFDocument.new()
			var state := GLTFState.new()
			if doc.append_from_file(path,state) != OK:
				push_error(path)
				return
			scene = doc.generate_scene(state)
		var mesh := scene as MeshInstance3D
		if not mesh:
			mesh = scene.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D
		var item := MeshInstance3D.new()
		item.mesh = mesh.mesh
		var source := mesh.get_active_material(0) as BaseMaterial3D
		_attach(item,1 if is_hair or is_beard else 0,source.albedo_texture)
		if is_beard:
			beards.append(item)
			item.visible = false
			item.material_override.set_shader_parameter("is_beard", true)
		if is_hair:
			hairstyles.append(item)
			item.material_override.set_shader_parameter("hair_fit", fit[1])
			item.material_override.set_shader_parameter("hair_shade", HAIR_SHADES.get(file, 1.))
		scene.free()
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
	_load_gear("armor/0001",armor)
	_line_armpits()
	_load_gear("armor/0002",suit)
	_load_gear("armor/0003",fur_armor)
	_load_gear("cloak/0001",cloak)
	_ui()
	get_viewport().size_changed.connect(_layout)
	_layout()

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

# All exports use identity transforms and one atlas per piece.
func _load_gear(folder: String, pieces: Array[MeshInstance3D]) -> void:
	var path := "res://assets/characters/tripo/%s/model.glb" % folder
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(path,state) != OK:
		push_error(path)
		return
	var scene := doc.generate_scene(state)
	for node in scene.find_children("*","MeshInstance3D",true,false):
		var source := node as MeshInstance3D
		var bounds := source.mesh.get_aabb()
		var part := 3 # torso
		if folder.begins_with("cloak"):
			part = 7
		elif folder in ["armor/0002","armor/0003"]:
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

func _attach(item: MeshInstance3D, part: int, texture: Texture2D) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("arm_landmarks",combat.ARM_LANDMARKS)
	mat.set_shader_parameter("part",part)
	mat.set_shader_parameter("atlas",texture)
	mat.set_shader_parameter("lining",Vector3(ARMPIT_COLOR.r,ARMPIT_COLOR.g,ARMPIT_COLOR.b))
	if part == 7:
		mat.set_shader_parameter("cloak_pattern",preload("res://scripts/character_edit/cloak_0001.svg"))
	if part == 0:
		mat.set_shader_parameter("eyes",preload("res://scripts/character_edit/mini_eyes.png"))
		mat.set_shader_parameter("mouths",preload("res://scripts/character_edit/mini_mouths.svg"))
	item.material_override = mat
	item.extra_cull_margin = 1.
	pivot.add_child(item)
	models.append(item)
	materials.append(mat)

func _change(key: String, value: Variant) -> void:
	match key:
		"mouth_shape":
			mouth = value
		"weapon":
			for button in actions.get_children():
				actions.remove_child(button)
				button.queue_free()
			var id: String = Reference.WARDROBE.weapon.keys()[value]
			combat.materials = materials
			weapon_index = value
			sheathe_button.visible = id != ""
			if not sheathe_button.visible: sheathe_button.set_pressed_no_signal(false)
			if sheathe_button.button_pressed:
				id = "stowed_" + id
			if gesture != "":
				combat.equip("")
				combat._uniform("rigged", true)
				combat._uniform("grip_right", false)
				_layout()
				return
			combat.equip(id)
			var entries: Array = Reference.ATTACKS.get(id,[]).duplicate()
			if id == "greatsword":
				entries.insert(2, ["叩きつけ","slam_clip"])
				entries.insert(3, ["回転斬り","spin_clip"])
			for entry in entries:
				var button := Button.new()
				button.text = entry[0]
				button.custom_minimum_size = Vector2(138,38)
				button.pressed.connect(combat.play.bind(entry[1]))
				actions.add_child(button)
			_layout()
			return
		"build": combat.body = value
		"arms":
			combat.reach = value
			_layout()
		"female":
			models[0].visible = value == 0
			models[1].visible = value == 1
			value = value == 1
		"head_scale":
			head_scale = value
			_layout()
		"neck_offset":
			value = .055 * (value - 1.)
			combat.neck_offset = value
			_layout()
		"torso_offset":
			# Convert the slider ratio to the shoulder displacement shared by the rig and meshes.
			value = (combat.SHOULDER.y - combat.HIP.y) * (value - 1.0)
			combat.torso_offset = value
			_layout()
		"legs":
			leg_ratio = value
			combat.legs = value
			_layout()
		"cut":
			for i in hairstyles.size():
				hairstyles[i].visible = value == i
			var cut_name: String = (MINI_CUTS.keys() + [""])[value]
			for model in models:
				model.material_override.set_shader_parameter("has_hair", value >= 0 and value < hairstyles.size())
				model.material_override.set_shader_parameter("own_sideburns", cut_name in OWN_SIDEBURNS)
				model.material_override.set_shader_parameter("scalp_tone", SCALP_TONES.get(cut_name, 1.))
				model.material_override.set_shader_parameter("ear_reach", EAR_REACHES.get(cut_name, Vector3.ZERO))
			models[1].material_override.set_shader_parameter("ear_reach", FEMALE_EAR_REACHES.get(cut_name, EAR_REACHES.get(cut_name, Vector3.ZERO)))
			return
		"outfit":
			scarf.visible = value == 2
			for piece in armor:
				piece.visible = value == 3
			for piece in suit:
				piece.visible = value == 4
			for piece in fur_armor:
				piece.visible = value == 5
		"cloak":
			combat.cloaked = value == 1
			for piece in cloak:
				piece.visible = value == 1
			return
		"beard":
			for i in beards.size():
				beards[i].visible = value == PAINTED_BEARDS.size() + i
			for mat in materials:
				mat.set_shader_parameter("style", maxi(0, value - 1))
			value = value > 0 and value < PAINTED_BEARDS.size()
		"gradient_on","two_tone":
			value = value == 1
	if value is Color:
		value = Vector3(value.r,value.g,value.b)
	for mat in materials:
		mat.set_shader_parameter(key,value)

func _label(parent: Control, caption: String, size := 16, color := Color.WHITE) -> Label:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",color)
	parent.add_child(label)
	return label

func _row(title: String, field: Control) -> void:
	var row := HBoxContainer.new()
	column.add_child(row)
	_label(row,title).custom_minimum_size.x = 112
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.custom_minimum_size.y = 36
	row.add_child(field)

func _pick(title: String,key: String,options: Array,initial := 0) -> void:
	var menu := OptionButton.new()
	for option in options:
		menu.add_item(option)
	menu.selected = initial
	menu.item_selected.connect(func(i): _change(key,i))
	_row(title,menu)
	_change(key,initial)

func _slider(title: String,key: String,low: int,high: int,start := 100) -> void:
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.value = start
	var box := HBoxContainer.new()
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_child(slider)
	var number := _label(box,"%d%%" % start,14,ACCENT)
	number.custom_minimum_size.x = 45
	slider.value_changed.connect(func(v):
		number.text = "%d%%" % v
		_change(key,v*.01))
	_row(title,box)
	_change(key,start*.01)

func _color(title: String,key: String,hex: String) -> void:
	var picker := ColorPickerButton.new()
	picker.edit_alpha = false
	picker.color = Color(hex)
	picker.color_changed.connect(func(c): _change(key,c))
	_row(title,picker)
	_change(key,picker.color)
	swatches.append(func():
		picker.color = Color(hex)
		_change(key,picker.color))

# Put every colour of the current category back to its initial value.
func _color_reset() -> void:
	var resets := swatches.duplicate()
	swatches.clear()
	var button := Button.new()
	button.text = "色をリセット"
	button.custom_minimum_size.y = 38
	button.pressed.connect(func():
		for reset: Callable in resets:
			reset.call())
	column.add_child(button)

func _category(title: String) -> void:
	var index := pages.get_tab_count()
	var button := Button.new()
	button.text = "%02d    %s" % [index + 1, title]
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size.y = 48
	button.toggle_mode = true
	button.button_group = category_group
	button.button_pressed = index == 0
	button.add_theme_color_override("font_pressed_color", ACCENT)
	button.pressed.connect(func(): pages.current_tab = index)
	categories.add_child(button)

	var stack := VBoxContainer.new()
	pages.add_child(stack)
	_label(stack,title,23,ACCENT)
	stack.add_child(HSeparator.new())
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	stack.add_child(scroll)
	column = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation",8)
	scroll.add_child(column)

func _ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(panel)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("262932")
	bg.set_corner_radius_all(18)
	bg.set_content_margin_all(20)
	panel.add_theme_stylebox_override("panel",bg)
	var stack := VBoxContainer.new()
	panel.add_child(stack)
	_label(stack,"CHARACTER   /   02",14,ACCENT)
	_label(stack,"キャラクターエディット",17)
	stack.add_child(HSeparator.new())
	categories.add_theme_constant_override("separation",8)
	stack.add_child(categories)
	layer.add_child(details)
	details.add_theme_stylebox_override("panel",bg)
	pages.tabs_visible = false
	pages.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	details.add_child(pages)
	_category("体型")
	_pick("性別","female",["男性","女性"])
	_pick("体型","body_type",["標準","パワー型","細身","がっしり","下半身太め","ぽっちゃり"])
	_slider("頭の大きさ","head_scale",80,120)
	_slider("首の長さ","neck_offset",80,150)
	_slider("首の太さ","neck_width",70,150)
	_slider("胴体の長さ","torso_offset",80,150)
	_slider("肩幅","build",80,250)
	_slider("腰幅","waist_width",80,150)
	_slider("腰 - ぽっちゃり","waist_round",0,100,0)
	_slider("腰 - がっしり","waist_solid",0,100,0)
	_slider("胴体 - ぽっちゃり","torso_round",0,100,0)
	_slider("胴体 - がっしり","torso_solid",0,100,0)
	_slider("手の長さ","arms",80,150)
	_slider("腕の太さ","arm_width",80,150)
	_slider("足の太さ","leg_width",80,150)
	_slider("足の長さ","legs",80,150)
	_color("肌の色","skin","ffcaa8")
	_color_reset()
	_category("顔")
	_pick("顔立ち","face_style",["ノーマル","少し大人","まあまあ大人","かなり大人","大人"],1)
	_slider("しわ","wrinkle",0,100,0)
	_pick("目の形","shape",["ノーマル","丸目","ツリ目","猫目","大人し目","タレ目","キツネ目","不気味目"])
	_pick("瞳の種類","eye_type",["標準","糸目","竜眼","魔族","魔眼","悪魔","渦巻き","星眼","白濁","異形"])
	_color("目の色","eye","8c8894")
	_pick("眉毛の種類","brow_type",["ノーマル","太眉","細眉","つり眉","困り眉","麻呂眉","一文字眉","への字眉","三日月眉","ボサボサ眉"])
	_color("眉毛の色","brow_color","b46851")
	_color("アイラインの色","liner_color","431e19")
	_color("まつ毛の色","lash_color","1f0c09")
	_slider("目の大きさ","eye_scale",80,120)
	_slider("目の開き","eye_opening",0,100,40)
	_slider("瞳の大きさ","iris_size",60,140)
	_slider("まつ毛の長さ","lash",0,100,40)
	_pick("口の形","mouth_shape",["ノーマル","すまし","逆三角形","ニヤリ","ギザ歯","舌出し","ぽかん","むっ","への字","波口","大口"])
	_color_reset()
	_category("ヘア")
	_pick("髪型","cut",MINI_CUTS.keys() + ["なし"])
	_pick("髭","beard",PAINTED_BEARDS + BEARDS.keys())
	_color("髪の色","hair","e18a50")
	_pick("染め方","gradient_on",["単色","グラデーション"])
	_color("毛先の色","tips","783a50")
	_pick("インナー染め","two_tone",["なし","あり"])
	_color("髪の内側","under","774756")
	_color_reset()
	_category("衣装")
	_color("インナー","inner","544150")
	_pick("服装・装備","outfit",["インナー","旅装","旅装＋スカーフ","鎧 0001","鎧 0002","鎧 0003"])
	_color("服の色","cloth","456199")
	_color("鎧・ベース","armor_base","f8e9dc")
	_color("鎧・装飾","armor_trim","efb171")
	_color("鎧・革","armor_leather","82482f")
	_color("鎧 0002・布","suit_cloth","91895c")
	_pick("マント","cloak",["なし","マント 0001"])
	_color("マントの色","cloak_color","315db0")
	_color_reset()
	_category("武器・攻撃プレビュー")
	_pick("武器","weapon",Reference.WARDROBE.weapon.values())
	sheathe_button.text = "納刀"
	sheathe_button.hide()
	sheathe_button.toggled.connect(func(_on: bool) -> void: _change("weapon", weapon_index))
	column.add_child(sheathe_button)
	actions.columns = 2
	column.add_child(actions)
	layer.add_child(controls)
	var bar := HBoxContainer.new()
	controls.add_child(bar)
	var group := ButtonGroup.new()
	group.allow_unpress = true
	for title in ["静止","歩く","走る","全力疾走"]:
		var button := Button.new()
		button.text = title
		button.custom_minimum_size = Vector2(80,40)
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = bar.get_child_count()==0
		bar.add_child(button)
		button.pressed.connect(func():
			button.button_pressed = true
			if gesture != "":
				gesture_menu.select(0)
				_set_gesture("")
			pace = button.get_index()
			_change("pace",float(pace)))
	gesture_menu.add_item("しぐさ")
	for title in GESTURES.values(): gesture_menu.add_item(title)
	bar.add_child(gesture_menu)
	gesture_menu.item_selected.connect(func(index: int):
		if index == 0:
			bar.get_child(0).button_pressed = true
			_set_gesture("")
		else:
			if group.get_pressed_button(): group.get_pressed_button().button_pressed = false
			_set_gesture(GESTURES.keys()[index-1]))
	_label(controls,"ドラッグで回転    /    ホイールで拡大    /    右クリックで戻す",13,Color("444855")).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _set_gesture(id: String) -> void:
	gesture = id
	gesture_time = 0.
	pace = 0
	_change("pace", 0.)
	_change("blink", 0.)
	_change("mouth_shape", mouth)
	_change("weapon", weapon_index)

func _layout() -> void:
	var size := get_viewport().get_visible_rect().size
	panel.position = Vector2(18,18)
	panel.size = Vector2(252,size.y-36)
	details.position = Vector2(panel.get_rect().end.x+12,18)
	details.size = Vector2(352,size.y-36)
	var sidebar := details.get_rect().end.x+18.
	var center := (size.x+sidebar)*.5
	controls.position = Vector2(center-controls.get_combined_minimum_size().x*.5,size.y-82)
	var height := 1.14+.33*(leg_ratio-1.)+combat.torso_offset+combat.neck_offset
	# A weapon reaches well past the body (the greatsword stands over the head): pull back and look a little higher.
	var armed := 0. if combat.kind.is_empty() else 1.
	var span := 1.15 + .9 * maxf(combat.reach - 1.15, 0.)
	camera.size = maxf((height+.30)*size.y/maxf(size.y-90,1.),span*size.y/maxf(size.x-sidebar,1.))*(1.+.25*armed)/zoom
	# Orbit around the torso at normal zoom and the face at close range.
	var focus := lerpf(height*(.5+.08*armed),height-.33+.155*(head_scale-1.),clampf(zoom-1.,0.,1.))
	camera.rotation = Vector3(pitch, 0., 0.)
	var target := Vector3(0,focus,0)
	camera.position = target + camera.basis * Vector3(-sidebar*.5*camera.size/size.y,-42.*camera.size/size.y,3.)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			dragging = event.pressed
		if event.pressed:
			match event.button_index:
				MOUSE_BUTTON_WHEEL_UP: zoom = minf(3.,zoom*1.12)
				MOUSE_BUTTON_WHEEL_DOWN: zoom = maxf(.4,zoom/1.12)
				MOUSE_BUTTON_RIGHT:
					zoom = 1.
					pivot.rotation.y = 0
					pitch = 0.
			_layout()
	if event is InputEventMouseMotion and dragging and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		pivot.rotation.y += event.relative.x*.012
		pitch = clampf(pitch-event.relative.y*.009,-PI*.48,PI*.48)
		_layout()

func _process(delta: float) -> void:
	blink_time += delta
	if blink_time >= 0.0:
		_change("blink",smoothstep(0.,.075,blink_time)*(1.-smoothstep(.10,.22,blink_time)))
		if blink_time >= .22:
			blink_time = -randf_range(2.6,5.0)
	if pace:
		phase = fmod(phase+delta*TAU*[0.,.92,1.64,1.86][pace],TAU)
		_change("phase",phase)
	if gesture != "":
		gesture_time += delta
		combat.animate_gesture(gesture, gesture_time)
		if gesture == "laugh":
			combat._uniform("blink", smoothstep(.1,.35,gesture_time))
			combat._uniform("mouth_shape", 10 if sin(gesture_time*16.) > -.4 else 2)
		elif gesture == "talk":
			combat._uniform("mouth_shape", 6 if sin(gesture_time*19.) + sin(gesture_time*6.)*.65 > .1 else mouth)
	elif combat.kind != "":
		combat.animate(delta,phase,pace)

