extends Node3D

const BASE := "res://assets/characters/tripo/base/mini_"
const HAIR_ROOT := "res://assets/characters/tripo/hair/mini-"
# Uniform scale, vertical offset, depth and pitch (degrees) around head centre.
const BASE_HAIR_FITS := {
	"male/sample": Vector4(1.12,.676,-.014,5),
	"female/sample": Vector4(1.08,.657,-.005,0),
	"female/hair3": Vector4(1.12,.667,-.01,3),
}
const MINI_CUTS := {
	"2ブロック-2": ["2block/model", Vector4(1.16,.684,-.008,5)],
	"オールバック": ["allback/model", Vector4(1.16,.658,-.021,1)],
	"センター分け": ["center/model", Vector4(1.09,.675,-.006,1)],
	"マッシュ": ["mash/model", Vector4(1.12,.679,-.006,1)],
	"ウルフカット": ["wolf/model", Vector4(1.08,.601,-.005,0)],
	# Cut out of the whole character by tools/asset_gen/character_pipeline/extract_mini_hair.py.
	"ポニーテール": ["ponytail/hair", Vector4(1.12,-.044,-.04,0)],
}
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
var scarf := MeshInstance3D.new()
var armor: Array[MeshInstance3D] = []
var suit: Array[MeshInstance3D] = []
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
var actions := GridContainer.new()

# The wolf mesh includes a brow joined to the inside of the fringe.
# Remove its triangles in source coordinates, keeping the outer locks and UVs.
func _fit_wolf_mesh(mesh: Mesh, fit: Vector4) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var brow := AABB(Vector3(.035, .194, .094), Vector3(.057, .031, .037))
	var kept := PackedInt32Array()
	for i in range(0, indices.size(), 3):
		if brow.has_point(points[indices[i]]) or brow.has_point(points[indices[i+1]]) or brow.has_point(points[indices[i+2]]):
			continue
		kept.append(indices[i])
		kept.append(indices[i+1])
		kept.append(indices[i+2])
	arrays[Mesh.ARRAY_INDEX] = kept
	# Tuck the right lock under the scalp along mini.gdshader's ear contour.
	for i in points.size():
		var p := points[i] * fit.x + Vector3(0, fit.y, fit.z)
		if p.x >= -.095:
			continue
		var ear := Vector2((p.z + .022) / .029, (p.y - .755) / .046)
		ear.x += .16 * ear.y
		var tuck := 1.0 - smoothstep(.95, 1.45, ear.length())
		points[i].x = lerpf(p.x, -.095, tuck) / fit.x
	arrays[Mesh.ARRAY_VERTEX] = points
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return result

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
	var parts := ["male/model", "female/model", "male/sample", "female/sample", "female/hair3"]
	for file in parts + MINI_CUTS.keys():
		var fit: Array = MINI_CUTS.get(file, [])
		var is_hair: bool = not str(file).ends_with("/model")
		var path: String = BASE+file+".glb"
		if not fit.is_empty():
			path = HAIR_ROOT + fit[0] + ".glb"
		var scene: Node
		if not is_hair and ResourceLoader.exists(path):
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
		item.mesh = _fit_wolf_mesh(mesh.mesh, fit[1]) if path == HAIR_ROOT + "wolf/model.glb" else mesh.mesh
		var source := mesh.get_active_material(0) as BaseMaterial3D
		_attach(item,1 if is_hair else 0,source.albedo_texture)
		if is_hair:
			hairstyles.append(item)
			var placement: Vector4 = BASE_HAIR_FITS[file] if fit.is_empty() else fit[1]
			item.material_override.set_shader_parameter("hair_fit", placement)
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
		elif folder == "armor/0002":
			part = 8 # the whole outfit, gloves included
		elif bounds.position.y < .01:
			part = 5 # boots
		elif absf(bounds.get_center().x) > .10:
			part = 4 # sleeves and pauldrons
		elif bounds.end.y < .40:
			part = 6 # skirt and trousers
		var item := MeshInstance3D.new()
		item.mesh = _strip_head(source.mesh) if part == 8 else source.mesh
		var material := source.get_active_material(0) as BaseMaterial3D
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
		"arms": combat.reach = value
		"female":
			models[0].visible = value == 0
			models[1].visible = value == 1
			value = value == 1
		"height":
			pivot.scale.y = value
			_layout()
			return
		"legs":
			leg_ratio = value
			combat.legs = value
			_layout()
		"cut":
			for i in hairstyles.size():
				hairstyles[i].visible = value == i
			for model in models:
				model.material_override.set_shader_parameter("has_hair", value >= 0 and value < hairstyles.size())
			return
		"outfit":
			scarf.visible = value == 2
			for piece in armor:
				piece.visible = value == 3
			for piece in suit:
				piece.visible = value == 4
		"cloak":
			combat.cloaked = value == 1
			for piece in cloak:
				piece.visible = value == 1
			return
		"gradient_on","beard","two_tone":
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
	_slider("身長","height",85,115)
	_slider("体格","build",82,120)
	_slider("手の長さ","arms",82,115)
	_slider("足の長さ","legs",82,118)
	_color("肌の色","skin","ffcaa8")
	_color_reset()
	_category("顔")
	_pick("目の形","shape",["ノーマル","丸目","ツリ目","猫目","大人し目","タレ目","キツネ目","不気味目"])
	_pick("瞳の種類","eye_type",["標準","糸目","竜眼","魔族","魔眼","悪魔","渦巻き","星眼","白濁","異形"])
	_color("目の色","eye","8c8894")
	_color("眉毛の色","brow_color","b46851")
	_color("アイラインの色","liner_color","431e19")
	_color("まつ毛の色","lash_color","1f0c09")
	_slider("目の大きさ","eye_size",0,100,40)
	_slider("瞳の大きさ","iris_size",60,140)
	_slider("まつ毛の長さ","lash",0,100,40)
	_pick("口の形","mouth_shape",["ノーマル","すまし","逆三角形","ニヤリ","ギザ歯","舌出し","ぽかん","むっ","への字","波口","大口"])
	_pick("髭","beard",["なし","あり"])
	_pick("髭の形","style",["口髭","あご髭","フルビアード"])
	_color_reset()
	_category("ヘア")
	_pick("髪型","cut",["ショート","セミロング","2ブロック"] + MINI_CUTS.keys() + ["なし"])
	_color("髪の色","hair","e18a50")
	_pick("染め方","gradient_on",["単色","グラデーション"])
	_color("毛先の色","tips","783a50")
	_pick("インナー染め","two_tone",["なし","あり"])
	_color("髪の内側","under","774756")
	_color_reset()
	_category("衣装")
	_color("インナー","inner","544150")
	_pick("服装・装備","outfit",["インナー","旅装","旅装＋スカーフ","鎧 0001","鎧 0002"])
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
	for title in ["静止","歩く","走る","全力疾走"]:
		var button := Button.new()
		button.text = title
		button.custom_minimum_size = Vector2(80,40)
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = bar.get_child_count()==0
		bar.add_child(button)
		button.pressed.connect(func():
			pace = button.get_index()
			_change("pace",float(pace)))
	_label(controls,"ドラッグで回転    /    ホイールで拡大    /    右クリックで戻す",13,Color("444855")).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _layout() -> void:
	var size := get_viewport().get_visible_rect().size
	panel.position = Vector2(18,18)
	panel.size = Vector2(252,size.y-36)
	details.position = Vector2(panel.get_rect().end.x+12,18)
	details.size = Vector2(352,size.y-36)
	var sidebar := details.get_rect().end.x+18.
	var center := (size.x+sidebar)*.5
	controls.position = Vector2(center-controls.get_combined_minimum_size().x*.5,size.y-82)
	var height := pivot.scale.y*(1.14+.33*(leg_ratio-1.))
	# A weapon reaches well past the body (the greatsword stands over the head): pull back and look a little higher.
	var armed := 0. if combat.kind.is_empty() else 1.
	camera.size = maxf((height+.30)*size.y/maxf(size.y-90,1.),1.15*size.y/maxf(size.x-sidebar,1.))*(1.+.25*armed)/zoom
	# Orbit around the torso at normal zoom and the face at close range.
	var focus := lerpf(height*(.5+.08*armed),height-.33*pivot.scale.y,clampf(zoom-1.,0.,1.))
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
	if combat.kind != "":
		combat.animate(delta,phase,pace)

