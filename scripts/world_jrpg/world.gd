extends Node3D
## Independent exploration and encounter prototype. Existing battle scenes are untouched.
const Batch = preload("res://scripts/world_jrpg/voxel_batch.gd")
const Prop = preload("res://scripts/world_jrpg/voxel_prop.gd")
const MANOR_MODEL = preload("res://assets/house/001/model.glb")
# Half-timbered manor at the north edge of town; the arched front (+Z) faces the town.
const MANOR_AT := Vector2(47, 63)
const MANOR_SCALE := 4.5
const MANOR_HALF := Vector2(4.3, 3.5)
## Tripo town models: each is about 1 m tall with its base at y = 0 and its front (door,
## arch, stall counter) facing +Z. Value: [scene, half footprint along local X and Z].
const TOWN_MODELS := {
	"house1": [preload("res://assets/characters/tripo/assets/house1/model.glb"), Vector2(0.468, 0.408)],
	"house2": [preload("res://assets/characters/tripo/assets/house2/model.glb"), Vector2(0.369, 0.314)],
	"house3": [preload("res://assets/characters/tripo/assets/house3/model.glb"), Vector2(0.311, 0.265)],
	"house4": [preload("res://assets/characters/tripo/assets/house4/model.glb"), Vector2(0.451, 0.48)],
	"church1": [preload("res://assets/characters/tripo/assets/church1/model.glb"), Vector2(0.382, 0.414)],
	"shop1": [preload("res://assets/characters/tripo/assets/shop1/model.glb"), Vector2(0.472, 0.318)],
	"gate1": [preload("res://assets/characters/tripo/assets/gate1/model.glb"), Vector2(0.484, 0.153)],
	"well1": [preload("res://assets/characters/tripo/assets/well1/model.glb"), Vector2(0.406, 0.349)],
}
const TOWN_HOUSES := ["house1", "house2", "house3", "house4"]
## gate1's archway is clear for |x| < GATE_OPENING (model units) below its raised portcullis.
const GATE_OPENING := 0.114
const SIZE := 400
const CHUNK := 32
const WATER := 2.6
## Closest explore-camera distance; near enough to frame the explorer's face.
const MIN_CAMERA_DISTANCE := 2.5
@export var world_seed: int = 7319
var noise := FastNoiseLite.new()
var height_cache := PackedFloat32Array()
var obstacle_chunks: Dictionary = {}
var camera: Camera3D
var world_environment: Environment
const WeatherSystem = preload("res://scripts/world_jrpg/field_weather.gd")
var field_weather: Node
var focus := Vector3(64, 3, 64)
var yaw := -1.15
var pitch := 0.42
var distance := 23.0
var hud: CanvasLayer
const Actor = preload("res://scripts/world_jrpg/pixel_actor.gd")
const Explorer = preload("res://scripts/world_jrpg/explorer_actor.gd")
const SpellBook = preload("res://scripts/magic/spell_book.gd")
const MagicFx = preload("res://scripts/magic/magic_fx.gd")
const MagicZone = preload("res://scripts/magic/magic_zone.gd")
const SwordCombat = preload("res://scripts/world_jrpg/sword_combat.gd")
const WALK_SPEED := 3.8
const RUN_SPEED := 16.0
# Shift eases the gait between walk and sprint instead of jumping 3.5x in one frame.
const RUN_ACCELERATION := 38.0
const RUN_DECELERATION := 30.0
@export var use_3d_player := true
@export var player_model: PackedScene
@export var player_spawn_position := Vector3(32, 14.05, 60)
@export var character_roster: Array[PackedScene] = []
var player_roster_index := -1
var move_speed := 0.0
var character_text: Label
## Weapon panel choices: SwordCombat loadout and label.
const WEAPONS := [["none", "武器なし"], ["sword_shield", "片手剣+盾"], ["greatsword", "両手剣"], ["dual_daggers", "短剣"],
	["staff", "杖"], ["bow", "弓"], ["katana", "刀"], ["greataxe", "両手斧"],
	["sword_only", "片手剣"], ["spear", "槍"], ["fists", "格闘"], ["rifle", "銃"]]
var weapon_buttons: Dictionary = {}
## Draw / sheathe buttons (true is sheathed), shown only for a weapon that can be sheathed.
var sheathe_row: HBoxContainer
var sheathe_buttons: Dictionary = {}
## An edited character's attacks, the buttons of its edit screen (ExplorerActor.attack_list).
var attack_grid: GridContainer
## Idle stances of a mini character's weapon in hand (ExplorerActor.stance_list), each item's metadata its id.
var stance_row: HBoxContainer
var stance_menu: OptionButton
## The way the body is turned in its stance (id -> button), shown with stance_row.
var facing_row: HBoxContainer
var facing_buttons: Dictionary = {}
## What the staff or bow in hand can cast, along the bottom of the screen; spell_index is the chosen one of spell_list.
var spell_panel: PanelContainer
var spell_label: Label
var spell_grid: GridContainer
var spell_list: Array[Dictionary] = []
var spell_buttons: Array[Button] = []
var spell_index := 0
## Meters per grid step of a spell's reach out in the field, and how far ahead one lands with nothing to aim at.
const SPELL_STEP := 2.0
const SPELL_AHEAD := 6.0
## The domains standing in the field, oldest first, and how many of a kind there may be: the oldest closes for another.
var zones: Array[Node3D] = []
const ZONE_LIMIT := {"self": 1, "placed": 3}
## Body panel choices: CharacterDefinition body IDs (assets/characters/modular/body).
const BODIES := ["body001", "body002", "body003", "body004", "body005", "body006", "body007", "body008", "body009", "body010", "body011", "body012", "body013", "body014"]
var body_buttons: Dictionary = {}
var body_panel: PanelContainer
## Face panel choices: CharacterDefinition face IDs (assets/characters/modular/face).
const FACES := ["face001", "face002", "face003", "face004", "face005", "face006", "face007", "face008", "face009", "face010", "face012"]
var face_buttons: Dictionary = {}
var face_panel: PanelContainer
## Expressions of a mini edit character (ExplorerActor.expression_list), shown only while playing one; buttons by id.
var expression_panel: PanelContainer
var expression_grid: GridContainer
var expression_buttons: Dictionary = {}
## Ways of talking of a mini edit character (ExplorerActor.talk_list), between its expressions and sitting poses; buttons by id.
var talk_row: HBoxContainer
var talk_buttons: Dictionary = {}
## Sitting poses of a mini edit character (ExplorerActor.sit_list) under its expressions, each item's metadata its id.
var sit_row: HBoxContainer
var sit_menu: OptionButton
var _shown_posture := ""
## Guardians (the stand-like spirit, or the cat, the explorer equips, one at a time): [id, button label, scene].
## Each is made on its first summon and kept.
const GUARDIANS := [
	["shadow1", "影", preload("res://scenes/characters/guardians/shadow.tscn")],
	["shadow2", "影２", preload("res://scenes/characters/guardians/shadow2.tscn")],
	["hades", "ハーデス", preload("res://scenes/characters/guardians/hades_guardian.tscn")],
]
## The equipped guardian's id, and its instance once summoned (others stay cached in guardian_nodes).
var guardian_id := "shadow1"
var guardian: Node3D
var guardian_nodes: Dictionary = {}
## Summon / dismiss buttons (true is summoned).
var guardian_buttons: Dictionary = {}
## Guardian choice buttons by id.
var guardian_choice_buttons: Dictionary = {}
var guardian_name_label: Label
## Where Hades keeps to the explorer (guardians.gd's PLACES), shown while he is the one equipped.
var guardian_place_menu: OptionButton
## The current character was saved with a guardian of its own, which came with it.
var guardian_came_along := false
const Skirmish = preload("res://scripts/world_jrpg/skirmish.gd")
@export_file("*.json") var story_path := "res://assets/world_jrpg/story.json"
var player: Node3D
var npcs: Array[Dictionary] = []
var obstacles: Array[Rect2] = []
var story: Dictionary
var mode := "explore"
var overview := false
var cleared := false
var dialog_lines: Array = []
var dialog_index := 0
var dialog_callback: Callable
var guard_after_release := false
var dialog_panel: PanelContainer
var dialog_text: Label
var location_text: Label
var prompt_text: Label
var position_text: Label
var encounter_marker: Node3D
var encounter_position := Vector3.ZERO
var battle: Node3D
var return_position := Vector3.ZERO
var encounter_rearm := false

func _ready() -> void:
	noise.seed = world_seed
	noise.frequency = 0.025
	noise.fractal_octaves = 3
	_cache_heights()
	_build_world()
	_setup_view()
	_fill_roster()
	_setup_hud()
	_spawn_characters()
	_focus_player()
	_update_camera()
	for arg in OS.get_cmdline_user_args():
		if arg == "--view=overview":
			_preset(1)
		if arg == "--view=battle":
			player.position = encounter_position + Vector3(0, 0.05, 0)
			_start_battle()
		if arg == "--view=dialog":
			_show_dialog(story.npcs[0].name, story.npcs[0].lines)
		if arg == "--view=village":
			_preset(2)
		if arg == "--view=bridge":
			_preset(4)
		if arg == "--view=mountain":
			_preset(3)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--time="):
			field_weather.apply_conditions(maxi(0, ["morning", "day", "evening", "night"].find(arg.get_slice("=", 1))), field_weather.weather_index)
		if arg.begins_with("--weather="):
			field_weather.apply_conditions(field_weather.time_index, maxi(0, ["clear", "rain", "cloudy", "snow"].find(arg.get_slice("=", 1))))
		if arg.begins_with("--season="):
			field_weather.apply_conditions(field_weather.time_index, field_weather.weather_index, maxi(0, ["spring", "summer", "autumn", "winter"].find(arg.get_slice("=", 1))))
	if "--sample-capture" in OS.get_cmdline_user_args():
		await get_tree().create_timer(2.0).timeout
		await RenderingServer.frame_post_draw
		var capture_name := "cliff"
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--view="): capture_name = arg.get_slice("=", 1)
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--time=") or arg.begins_with("--weather="): capture_name += "_" + arg.get_slice("=", 1)
		get_viewport().get_texture().get_image().save_png("res://assets/world_jrpg/preview_%s.png" % capture_name)
		get_tree().quit()

func _river(z: float) -> float:
	return 64.0 + sin(z * 0.055) * 13.0 + sin(z * 0.12) * 3.0

func _height(x: float, z: float) -> float:
	var ix := floori(x) + 1
	var iz := floori(z) + 1
	if not height_cache.is_empty() and ix >= 0 and iz >= 0 and ix < SIZE + 2 and iz < SIZE + 2:
		return height_cache[iz * (SIZE + 2) + ix]
	return _expanded_height(x, z)

func _cache_heights() -> void:
	height_cache.resize((SIZE + 2) * (SIZE + 2))
	for z in range(-1, SIZE + 1):
		for x in range(-1, SIZE + 1):
			height_cache[(z + 1) * (SIZE + 2) + x + 1] = _expanded_height(x, z)

func _expanded_height(x: float, z: float) -> float:
	if x < 128 and z < 128: return _legacy_height(x, z)
	var h := 5.0 + (noise.get_noise_2d(x * 0.65, z * 0.65) + 0.5) * 7.0
	var highland := maxf(0, 1.0 - Vector2((x - 305) / 85.0, (z - 65) / 70.0).length())
	h += highland * 24.0
	var coast := 366.0 + sin(x * 0.025) * 9.0
	h = lerpf(1.0, h, (1.0 - smoothstep(coast - 10.0, coast + 3.0, z)))
	# Preserve the original region; its southern sea becomes a sheltered bay.
	var blend := smoothstep(127.0, 155.0, maxf(x, z))
	h = lerpf(_legacy_height(x, z), h, blend)
	# Broad roads connect the old east gate with the distant coast and uplands.
	if absf(z - 80) < 3 and x >= 100 and x < 375: h = 3.5
	if absf(x - 210) < 3 and z >= 80 and z < 355: h = 3.5
	return floorf(h * 2.0) / 2.0

func _legacy_height(x: float, z: float) -> float:
	if z > 110.0 + sin(x * 0.08) * 3.0: return 1.0
	var rd := absf(x - _river(z))
	if rd < 4.0: return 1.5
	var mountain := maxf(0.0, 1.0 - Vector2((x - 103) / 32.0, (z - 23) / 34.0).length())
	var volcano := maxf(0.0, 1.0 - Vector2(x - 24, z - 22).length() / 23.0)
	var h := 3.5 + (noise.get_noise_2d(x, z) + 0.4) * 3.0 + mountain * 25.0
	h = maxf(h, 4.0 + volcano * 25.0)
	if volcano > 0.8: h = 23.0
	h = lerpf(3.0, h, smoothstep(4.0, 13.0, rd))
	# Windwatch plateau: abrupt east cliff, gradual southern approach.
	if x > 17 and x < 36 + floorf((sin(z * 0.33) + 1) * 1.4) and z > 47 and z < 70:
		h = maxf(h, 14.0)
	if x > 17 and x < 36 and z >= 70 and z < 94:
		h = maxf(h, 14.0 - (z - 70.0) * 0.5)
	h = lerpf(3.5, h, smoothstep(13.0, 18.0, Vector2(x - 46, z - 80).length()))
	if x > 78 and x < 104 and z > 33 and z < 57: h = 5.0
	# Accessible roads lead across the river and up to the castle gate.
	if absf(z - 80) < 3 and x > 35 and x < 101: h = 3.5
	if absf(x - 92) < 3 and z >= 54 and z <= 80: h = 3.5 + (80.0 - z) / 26.0 * 1.5
	# A carved southern trail reaches the volcano rim at a walkable gradient.
	if absf(x - 24) < 2.5 and z >= 30 and z <= 46: h = 20.5 - (z - 30.0) * 0.5
	if absf(x - 24) < 2.5 and z > 46 and z <= 49: h = 12.5 + (z - 46.0) * 0.5
	return floorf(h * 2.0) / 2.0

func _surface(x: float, z: float) -> float:
	if x > 45.5 and x < 48.5 and z >= 105 and z < 118.5: return 3.7
	if absf(z - 80) < 1.65 and absf(x - _river(80)) < 8: return 3.7
	return _height(floorf(x), floorf(z))

func _volcanic(x: float, z: float) -> bool:
	return Vector2(x - 24, z - 22).length() < 22

func _path(x: float, z: float) -> bool:
	return (absf(z - 80) < 2 and x >= 100 and x < 375) or (absf(x - 210) < 2 and z >= 80 and z < 355) or (absf(x - 92) < 2 and z > 52 and z < 82) or (x > 26 and x < 30 and z > 60 and z < 98) or (absf(z - 80.0) < 2.0 and x > 23 and x < 100) or (absf(x - (43.0 + sin(z * 0.07) * 4.0)) < 1.5 and z > 42)

func _build_world() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed
	for cz in range(0, SIZE, CHUNK):
		for cx in range(0, SIZE, CHUNK):
			var chunk := Node3D.new()
			chunk.name = "Chunk_%d_%d" % [cx / CHUNK, cz / CHUNK]
			add_child(chunk)
			var b := Batch.new()
			for z in range(cz, mini(cz + CHUNK, SIZE)):
				for x in range(cx, mini(cx + CHUNK, SIZE)):
					var h := _height(x, z)
					var river_distance := absf(x - _river(z))
					var color := "grass"
					if _volcanic(x, z): color = "lava" if Vector2(x - 24, z - 22).length() < 4.8 else "basalt"
					elif h > 21 or (x > 83 and x < 128 and z < 30) or (h > 15 and x < 128): color = "snow"
					elif h > 10 and z < 47: color = "rock_light" if h > 13 else "rock"
					elif h < 3.5 or (x < 128 and (river_distance < 6 or (z > 105 and z < 128))): color = "sand"
					elif _path(x, z): color = "path"
					else: color = ["grass", "grass_light", "grass_dark"][rng.randi_range(0, 2)]
					# Only visible faces are emitted: the top and each side down to its
					# neighbour. Strata bands still start at the lowest neighbour.
					var low := h
					if x == 0 or z == 0 or x == SIZE - 1 or z == SIZE - 1: low = -1.0
					var neighbors: Array[float] = []
					for d in SIDES:
						neighbors.append(-1.0 if x + d.x < 0 or z + d.y < 0 or x + d.x >= SIZE or z + d.y >= SIZE else _height(x + d.x, z + d.y))
						low = minf(low, neighbors[-1])
					b.quad(Vector3(x, h, z), Vector3.RIGHT, Vector3.BACK, Vector3.UP, color)
					for i in SIDES.size():
						if neighbors[i] >= h: continue
						_side_face(b, x, z, SIDES[i], maxf(neighbors[i], h - 0.25), h, color)
						var base := low
						while base < h - 0.25:
							var top := minf(base + 1.5, h - 0.25)
							var stratum := "cliff_light" if int(base / 1.5) % 3 == 0 else "cliff"
							if top > neighbors[i]:
								_side_face(b, x, z, SIDES[i], maxf(base, neighbors[i]), top, stratum if h > 9 else "earth")
							base = top
					if h < WATER:
						b.box(Vector3(x + 0.5, WATER, z + 0.5), Vector3(1, 0.15, 1), "sea" if z > 106 else "water")
						if rng.randf() < 0.045:
							b.box(Vector3(x + 0.5, WATER + 0.09, z + 0.5), Vector3(0.65, 0.025, 0.12), "foam")
					elif color.begins_with("grass") and not _reserved(x, z):
						var roll := rng.randf()
						var tree_density := 0.055 if x < 32 or z < 50 else 0.014
						if roll < tree_density:
							obstacles.append(Rect2(Vector2(x, z), Vector2.ONE))
							Prop.append(b, "pine" if z < 58 else "oak", Vector3(x + 0.5, h, z + 0.5), rng.randf_range(0.8, 1.35))
						elif roll < tree_density + 0.007:
							Prop.append(b, "rock", Vector3(x + 0.5, h, z + 0.5), rng.randf_range(0.5, 1.0))
						elif roll < tree_density + 0.045:
							b.box(Vector3(x + 0.5, h + 0.16, z + 0.5), Vector3(0.16, 0.32, 0.16), "flower")
			b.commit(chunk)
	var landmarks := Node3D.new()
	landmarks.name = "Landmarks"
	add_child(landmarks)
	# One of each Tripo house; the north pair faces south and the south pair north, onto the square.
	var lots := [Vector2(37, 74), Vector2(47, 72), Vector2(38, 87), Vector2(50, 89)]
	for i in lots.size():
		var pos: Vector2 = lots[i]
		var key: String = TOWN_HOUSES[i]
		_town_model(landmarks, key, Vector3(pos.x, 3.5, pos.y), 0.0 if pos.y < 80.0 else PI, _town_fit(key, Vector2(5.4, 4.4)))
		obstacles.append(Rect2(pos - Vector2(2.8, 2.3), Vector2(5.6, 4.6)))
	var manor := MANOR_MODEL.instantiate() as Node3D
	manor.name = "Manor"
	manor.scale = Vector3.ONE * MANOR_SCALE
	# The mesh is centred on its origin; lift its base (y = -0.65) onto the ground.
	manor.position = Vector3(MANOR_AT.x, 3.5 + 0.65 * MANOR_SCALE, MANOR_AT.y)
	landmarks.add_child(manor)
	obstacles.append(Rect2(MANOR_AT - MANOR_HALF, MANOR_HALF * 2))
	_build_castle(landmarks)
	var bridge := Batch.new()
	var center := _river(80)
	for i in range(-7, 8):
		bridge.box(Vector3(center + i, 3.55, 80), Vector3(0.96, 0.3, 4.0), "wood")
		if i % 2 == 0:
			for z in [78.15, 81.85]:
				bridge.box(Vector3(center + i, 3.9, z), Vector3(0.22, 1.6, 0.22), "trunk")
	for z in [78.15, 81.85]:
		bridge.box(Vector3(center, 4.45, z), Vector3(15, 0.18, 0.18), "wood")
	bridge.commit(landmarks)
	_build_details(landmarks)
	_build_riverside(landmarks)
	_index_obstacles()
	_build_grass()
	print("[JRPGWorld] Built ", SIZE, " x ", SIZE, " terrain; seed=", world_seed)

const SIDES: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]

func _side_face(b: Batch, x: int, z: int, d: Vector2i, bottom: float, top: float, color: String) -> void:
	var corner := Vector3(x + maxi(d.x, 0), bottom, z + maxi(d.y, 0))
	b.quad(corner, Vector3(absi(d.y), 0, absi(d.x)), Vector3(0, top - bottom, 0), Vector3(d.x, 0, d.y), color)

## Instance of a TOWN_MODELS entry with its base at `at` and its front (+Z) turned to yaw_angle.
func _town_model(parent: Node3D, key: String, at: Vector3, yaw_angle: float, scale_factor: float) -> Node3D:
	var model := (TOWN_MODELS[key][0] as PackedScene).instantiate() as Node3D
	model.name = key.capitalize().replace(" ", "")
	model.position = at
	model.rotation.y = yaw_angle
	model.scale = Vector3.ONE * scale_factor
	parent.add_child(model)
	return model

## Largest scale at which a TOWN_MODELS entry fits a lot of `size` (local X, Z) metres.
func _town_fit(key: String, size: Vector2) -> float:
	var half: Vector2 = TOWN_MODELS[key][1]
	return minf(size.x / (half.x * 2.0), size.y / (half.y * 2.0))

func _index_obstacles() -> void:
	obstacle_chunks.clear()
	for rect in obstacles:
		var bounds := rect.grow(0.3)
		for z in range(floori(bounds.position.y / CHUNK), floori(bounds.end.y / CHUNK) + 1):
			for x in range(floori(bounds.position.x / CHUNK), floori(bounds.end.x / CHUNK) + 1):
				var key := Vector2i(x, z)
				if not obstacle_chunks.has(key): obstacle_chunks[key] = []
				obstacle_chunks[key].append(bounds)

func _reserved(x: float, z: float) -> bool:
	if Rect2(MANOR_AT - MANOR_HALF, MANOR_HALF * 2).grow(1.0).has_point(Vector2(x, z)): return true
	if x > 43 and x < 51 and z > 101: return true
	if absf(x - 24) < 4 and z > 28 and z < 52: return true
	return (x > 16 and x < 37 and z > 46 and z < 99) or (x > 77 and x < 106 and z > 32 and z < 58) or Vector2(x - 44, z - 80).length() < 17 or Vector2(x - 93, z - 42).length() < 6 or absf(z - 80) < 4 or _path(x - 2, z) or _path(x + 2, z)

func _setup_view() -> void:
	get_viewport().msaa_3d = Viewport.MSAA_2X
	var environment := Environment.new()
	world_environment = environment
	environment.background_mode = Environment.BG_SKY
	environment.fog_enabled = true
	environment.fog_light_color = Color("b7c4bd")
	environment.fog_light_energy = 0.65
	environment.fog_density = 0.0018
	environment.fog_sun_scatter = 0.25
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("b2c2c7")
	environment.ambient_light_energy = 0.32
	environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-28, -55, 0)
	sun.light_color = Color("ffdda3")
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0
	sun.shadow_bias = 0.03
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	add_child(sun)
	camera = Camera3D.new()
	camera.fov = 52
	camera.far = 1200
	add_child(camera)
	camera.make_current()
	field_weather = WeatherSystem.new()
	field_weather.name = "FieldWeather"
	add_child(field_weather)
	field_weather.setup(self, sun)
	_update_camera()

func _update_camera() -> void:
	camera.position = focus + Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * distance
	# Keep an orbiting inspection camera above stepped terrain. The clearance
	# shrinks with distance so close-ups stay near eye level.
	if camera.position.x >= 0 and camera.position.x < SIZE and camera.position.z >= 0 and camera.position.z < SIZE:
		camera.position.y = maxf(camera.position.y, _height(camera.position.x, camera.position.z) + minf(3.0, 0.5 + distance * 0.25))
	camera.look_at(focus)

func _preset(index: int) -> void:
	overview = true
	yaw = 0.55
	pitch = 0.65
	match index:
		1:
			focus = Vector3(SIZE * 0.5, 5, SIZE * 0.5)
			distance = SIZE * 1.4
		2:
			focus = Vector3(48, 5.0, 80)
			yaw = 0.65
			pitch = 0.5
			distance = 27
		3:
			focus = Vector3(92, 13, 36)
			distance = 58
		4:
			focus = Vector3(55, 4.5, 80)
			yaw = 1.45
			pitch = 0.22
			distance = 22
	_update_camera()

func _build_castle(parent: Node3D) -> void:
	var b := Batch.new()
	var p := Vector3(92, 5, 43)
	for x in [-8, 8]:
		for z in [-7, 7]:
			Prop.append(b, "tower", p + Vector3(x, 0, z))
	for z in [-7, 7]:
		for x in range(-7, 8):
			if z == 7 and abs(x) < 2: continue
			b.box(p + Vector3(x, 2, z), Vector3(1, 4, 1), "rock_light")
			if x % 2 == 0: b.box(p + Vector3(x, 4.4, z), Vector3(0.8, 0.8, 1), "plaster")
	for x in [-8, 8]:
		b.box(p + Vector3(x, 2, 0), Vector3(1, 4, 14), "rock_light")
	b.box(p + Vector3(0, 3.5, -2), Vector3(8, 7, 7), "plaster")
	for i in 7:
		b.box(p + Vector3(0, 7.3 + i * 0.4, -2), Vector3(9 - i, 0.4, 8 - i), "roof" if i % 2 == 0 else "roof_light")
	for x in [-2.5, 0, 2.5]:
		b.box(p + Vector3(x, 4.5, 1.55), Vector3(0.65, 2, 0.1), "window")
	b.box(p + Vector3(0, 4.5, 7), Vector3(4, 1, 1), "rock_light")
	b.commit(parent)
	obstacles.append_array([Rect2(82, 34, 3, 19), Rect2(99, 34, 3, 19), Rect2(84, 35, 16, 2), Rect2(84, 49, 6, 3), Rect2(94, 49, 6, 3), Rect2(88, 37, 8, 8)])

func _build_details(parent: Node3D) -> void:
	var b := Batch.new()
	# Timber viewing deck at the edge of the plateau.
	b.box(Vector3(33, 14.08, 59), Vector3(5, 0.16, 9), "wood")
	for z in range(55, 64, 2):
		b.box(Vector3(35.4, 14.8, z), Vector3(0.16, 1.5, 0.16), "trunk")
	b.box(Vector3(35.4, 15.4, 59), Vector3(0.15, 0.18, 9), "wood")
	# Village well and market stall (Tripo models), the stall's counter facing the square.
	_town_model(parent, "well1", Vector3(44, 3.5, 76), 0.0, 3.4)
	obstacles.append(Rect2(42.6, 74.6, 2.8, 2.8))
	_town_model(parent, "shop1", Vector3(50.5, 3.5, 83), PI, _town_fit("shop1", Vector2(5.6, 3.0)))
	obstacles.append(Rect2(48.2, 81.5, 4.6, 3.0))
	# Small south-coast jetty, boats and a lighthouse.
	for z in range(105, 119):
		b.box(Vector3(47, 3.6, z), Vector3(3, 0.2, 0.94), "wood")
	for z in [110, 114, 118]:
		for x in [45.7, 48.3]: b.box(Vector3(x, 2.1, z), Vector3(0.2, 4, 0.2), "trunk")
	for z in [113, 118]:
		b.box(Vector3(51, 2.9, z), Vector3(2.2, 0.5, 4), "wood")
		b.box(Vector3(51, 4.6, z), Vector3(0.12, 3.4, 0.12), "trunk")
		b.box(Vector3(51.5, 5, z), Vector3(1.3, 1.8, 0.06), "plaster")
	Prop.append(b, "tower", Vector3(103, _height(103, 103), 103))
	b.commit(parent)
	for entry in [["風見の崖", 30, 58], ["リーヴェの町", 43, 85], ["暁の城", 92, 43], ["白銀の高地", 103, 22], ["燼の火山", 24, 22], ["南の海", 80, 115]]:
		var label := Label3D.new()
		label.text = entry[0]
		label.position = Vector3(entry[1], _height(entry[1], entry[2]) + 11, entry[2])
		label.font_size = 42
		label.pixel_size = 0.018
		label.visibility_range_begin = 35.0
		label.modulate = Color("fff2cb")
		label.outline_modulate = Color("243e47")
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		parent.add_child(label)

## The HUD, the switch button and the spawns all go by the roster, so it is filled before any of them.
func _fill_roster() -> void:
	if not character_roster.is_empty(): return
	character_roster = [
		preload("res://scenes/characters/tripo_roster/charcter001.tscn"),
		preload("res://scenes/characters/tripo_roster/charcter002.tscn"),
		preload("res://scenes/characters/tripo_roster/charcter003.tscn"),
		preload("res://scenes/characters/tripo_roster/charcter004.tscn"),
		preload("res://scenes/characters/tripo_roster/charcter005.tscn"),
		preload("res://scenes/characters/tripo_roster/charcter006.tscn"),
	]

func _spawn_characters() -> void:
	story = JSON.parse_string(FileAccess.get_file_as_string(story_path))
	player = Explorer.new()
	if player_model: player.model_scene = player_model
	player.use_3d = use_3d_player
	player.name = "Explorer"
	add_child(player)
	player.spell_released.connect(_on_spell_released)
	player.position = player_spawn_position
	_spawn_tripo_roster()
	_sync_weapon_buttons()
	for data: Dictionary in story.npcs:
		var actor := Actor.new()
		actor.palette_name = data.palette
		add_child(actor)
		var point := Vector2(data.position[0], data.position[1])
		actor.position = Vector3(point.x, _surface(point.x, point.y) + 0.05, point.y)
		var label := Label3D.new()
		label.text = data.name + "  ◇"
		label.position.y = 2.9
		label.font_size = 24
		label.pixel_size = 0.012
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		actor.add_child(label)
		npcs.append({"actor": actor, "data": data})
	var ep: Array = story.encounter.position
	encounter_position = Vector3(ep[0], _surface(ep[0], ep[1]), ep[1])
	encounter_marker = Node3D.new()
	add_child(encounter_marker)
	encounter_marker.position = encounter_position
	var b := Batch.new()
	for i in 4:
		b.box(Vector3(-1.5 + i, 0.07, -1.5), Vector3(0.7, 0.1, 0.15), "gold")
		b.box(Vector3(-1.5 + i, 0.07, 1.5), Vector3(0.7, 0.1, 0.15), "gold")
	b.commit(encounter_marker)
	var mark := Label3D.new()
	mark.text = "⚔\n街道の気配"
	mark.position.y = 3.5
	mark.font_size = 36
	mark.pixel_size = 0.026
	mark.modulate = Color("edc779")
	mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	encounter_marker.add_child(mark)

func _build_riverside(parent: Node3D) -> void:
	var b := Batch.new()
	var center := _river(80)
	# Separate boards, stone abutments and a second rail give the bridge weight.
	for i in range(-30, 31):
		b.box(Vector3(center + i * 0.25, 3.73, 80), Vector3(0.23, 0.05, 3.35), "wood" if i % 4 else "trunk")
	for z in [78.15, 81.85]:
		b.box(Vector3(center, 3.98, z), Vector3(15, 0.14, 0.16), "trunk")
	for x in [center - 6.5, center + 6.5]:
		b.box(Vector3(x, 2.75, 80), Vector3(1.1, 1.5, 3.5), "rock")
	# Coursed river walls leave gaps for reeds and descending banks.
	for z in range(61, 108, 2):
		if absf(z - 80) < 5: continue
		for side in [-1, 1]:
			var x: float = _river(z) + side * 5.2
			var h := _surface(x, z)
			b.box(Vector3(x, h + 0.18, z), Vector3(0.55, 0.36, 1.75), "rock")
			if z % 6 == 1: b.box(Vector3(x, h + 0.43, z), Vector3(0.62, 0.16, 1.6), "rock_light")
	# Bridge-side gardens and lanterns; the main street stays open.
	for point in [Vector2(54, 86), Vector2(55, 71), Vector2(66, 72), Vector2(66, 88), Vector2(42, 94)]:
		if _surface(point.x, point.y) < WATER: continue
		Prop.append(b, "oak", Vector3(point.x, _surface(point.x, point.y), point.y), 1.3)
		obstacles.append(Rect2(point - Vector2(0.3, 0.3), Vector2(0.6, 0.6)))
	for point in [Vector2(53, 78), Vector2(64, 78), Vector2(42, 83)]:
		var p := Vector3(point.x, _surface(point.x, point.y), point.y)
		b.box(p + Vector3(0, 1.5, 0), Vector3(0.17, 3, 0.17), "trunk")
		b.box(p + Vector3(0.25, 2.8, 0), Vector3(0.5, 0.55, 0.42), "gold")
		b.box(p + Vector3(0.25, 3.12, 0), Vector3(0.65, 0.13, 0.57), "trunk")
	for point in [Vector2(40, 89), Vector2(49, 85), Vector2(51, 85), Vector2(36, 78)]:
		var p := Vector3(point.x, _surface(point.x, point.y), point.y)
		b.box(p + Vector3(0, 0.35, 0), Vector3(0.72, 0.7, 0.72), "wood")
		for y in [0.1, 0.55]: b.box(p + Vector3(0, y, 0), Vector3(0.77, 0.07, 0.77), "trunk")
		obstacles.append(Rect2(point - Vector2(0.4, 0.4), Vector2(0.8, 0.8)))
	b.commit(parent)

func _build_grass() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed + 91
	# Fine vegetation is concentrated around the playable settlement and river.
	for cz in range(32, 128, 16):
		for cx in range(16, 112, 16):
			var detail := Node3D.new()
			detail.name = "Meadow_%d_%d" % [cx, cz]
			add_child(detail)
			var b := Batch.new()
			for z in range(cz, cz + 16):
				for x in range(cx, cx + 16):
					var h := _surface(x + 0.5, z + 0.5)
					if h < WATER or h > 15 or _volcanic(x, z) or _path(x, z): continue
					var p := Vector3(x + 0.5, h + 0.05, z + 0.5)
					if not _can_walk(p, p): continue
					if x > 30 and x < 36 and z > 54 and z < 64: continue
					var bank := absf(x - _river(z)) < 7
					var density := 5 if bank else 3
					for tuft in density:
						var base := Vector3(x + rng.randf(), h, z + rng.randf())
						# Ground each tuft on its own voxel, including the river/bridge edge.
						base.y = _surface(base.x, base.z)
						if base.y < WATER: continue
						b.vegetation.plant("reed" if bank else "grass", base, rng.randf_range(0.8, 1.25), rng.randf() * TAU, rng.randi_range(0, 2))
						if rng.randf() < 0.09:
							b.box(base + Vector3(0, 0.4, 0), Vector3(0.1, 0.08, 0.1), "flower_white")
			b.commit(detail)
			for mesh: GeometryInstance3D in detail.get_children():
				if not mesh.name.begins_with("Natural_"): mesh.visibility_range_end = 100

func _panel(at: Vector2) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.position = at
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.055, 0.10, 0.14, 0.94)
	style.border_color = Color("a18a5d")
	style.set_border_width_all(1)
	style.set_content_margin_all(20)
	style.set_corner_radius_all(5)
	panel.add_theme_stylebox_override("panel", style)
	hud.add_child(panel)
	return panel

func _setup_hud() -> void:
	hud = CanvasLayer.new()
	add_child(hud)
	var info := VBoxContainer.new()
	_panel(Vector2(24, 24)).add_child(info)
	var title := Label.new()
	title.text = "A U R E L I A   /   風の向こうへ"
	title.add_theme_font_size_override("font_size", 24)
	title.modulate = Color("edcf94")
	info.add_child(title)
	location_text = Label.new()
	info.add_child(location_text)
	var help := Label.new()
	help.text = "WASD / 矢印 : 歩く   Shift : 走る   E : 会話   C / Start : 座る（もう一度押すと座り方を切替）　X : 足を伸ばして座る（ミニ以外は武器なし）\nJ / X・□ : 横薙ぎ　K / Y・△ : 強攻撃　L : 奥義（片手剣）　U / O : 魔法を選ぶ　I : 唱える（杖・弓）　G / A 長押し : 盾で防御\n右ドラッグ : 視点   ホイール : 距離   M / LB : 全景\nT : ガーディアン出現／返還
1–4 : 景観   R : キャラクターに戻る   H : UI\nパッド：左 移動 + RB 走る　右 視点 / 押込 戻す\nA 会話（長押しで防御）　B・○ 切替（会話中は閉じる）　LT/RT 距離\n十字 景観（杖・弓の装備中は ←→ 魔法を選ぶ・↑ 唱える）　Back UI　B / V / 左押込：2D・3D切替"
	if not character_roster.is_empty():
		help.text = help.text.replace("2D・3D切替", "操作キャラ切替")
	help.add_theme_font_size_override("font_size", 16)
	info.add_child(help)
	if not character_roster.is_empty():
		character_text = Label.new()
		info.add_child(character_text)
	prompt_text = Label.new()
	prompt_text.modulate = Color("edcf94")
	info.add_child(prompt_text)
	var position_panel := _panel(Vector2.ZERO)
	position_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	# Sits under FieldWeather's top-right panel, matching its width.
	position_panel.offset_left = -224
	position_panel.offset_right = -20
	position_panel.offset_top = 401
	position_text = Label.new()
	position_text.add_theme_font_size_override("font_size", 18)
	position_panel.add_child(position_text)
	_setup_weapon_panel()
	_setup_spell_panel()
	dialog_panel = _panel(Vector2.ZERO)
	dialog_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	dialog_panel.offset_left = 48
	dialog_panel.offset_right = -48
	dialog_panel.offset_top = -210
	dialog_panel.offset_bottom = -32
	dialog_text = Label.new()
	dialog_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialog_text.add_theme_font_size_override("font_size", 22)
	dialog_panel.add_child(dialog_text)
	dialog_panel.hide()

## The staff's spells in four rows (single, area, 陣, 宝珠), a column for each element in its color.
func _setup_spell_panel() -> void:
	spell_panel = _panel(Vector2.ZERO)
	spell_panel.name = "SpellPanel"
	spell_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	spell_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	spell_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	spell_panel.offset_bottom = -20
	(spell_panel.get_theme_stylebox("panel") as StyleBoxFlat).set_content_margin_all(12)
	var box := VBoxContainer.new()
	spell_panel.add_child(box)
	spell_label = Label.new()
	spell_label.modulate = Color("ead4a8")
	spell_label.add_theme_font_size_override("font_size", 15)
	box.add_child(spell_label)
	spell_grid = GridContainer.new()
	box.add_child(spell_grid)
	spell_panel.hide()

## Lists what the weapon in hand can cast, or hides the panel.
func _sync_spell_panel() -> void:
	if spell_panel == null: return
	var spells: Array[Dictionary] = []
	if player.has_method("magic_list"): spells = player.magic_list()
	spell_panel.visible = not spells.is_empty()
	if spells.is_empty() or spells == spell_list: return
	spell_list = spells
	for button in spell_buttons:
		spell_grid.remove_child(button)
		button.queue_free()
	spell_buttons.clear()
	spell_buttons.resize(spells.size())
	spell_label.text = "%s　　U / O・十字←→ : 選ぶ　　I・十字↑ : %s" % (["マジックアロー", "射る"] if SpellBook.is_arrow(spells[0]) else ["魔法", "唱える"])
	# A row each for single spells, area spells and both domains; one row for each size of volley.
	var rows := SpellBook.columns(spells)
	spell_grid.columns = spells.size() / rows
	for row in rows:
		for index in range(row, spells.size(), rows):
			var spell := spells[index]
			var button := Button.new()
			button.text = "%s %s" % [SpellBook.glyph(spell), spell.name]
			button.custom_minimum_size = Vector2(0, 32)
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			button.focus_mode = Control.FOCUS_NONE
			button.add_theme_font_size_override("font_size", 12)
			button.pressed.connect(_on_spell_pressed.bind(index))
			spell_grid.add_child(button)
			spell_buttons[index] = button
	_choose_spell(0)

func _on_spell_pressed(index: int) -> void:
	_choose_spell(index)
	_cast_spell()

## Lights the chosen spell's button.
func _choose_spell(index: int) -> void:
	if spell_list.is_empty(): return
	spell_index = posmod(index, spell_list.size())
	for i in spell_buttons.size():
		var color := SpellBook.glow(spell_list[i])
		var lit := i == spell_index
		for state in ["normal", "hover", "pressed"]:
			var style := StyleBoxFlat.new()
			style.bg_color = Color(color.darkened(0.35), 0.95) if lit else Color(color.darkened(0.8), 0.85 if state == "normal" else 1.0)
			style.border_color = Color.WHITE if lit else color
			style.set_border_width_all(2 if lit else 1)
			style.set_corner_radius_all(4)
			style.set_content_margin_all(5)
			spell_buttons[i].add_theme_stylebox_override(state, style)

## Turns the explorer to what the chosen spell will be aimed at and casts it.
func _cast_spell() -> void:
	if mode != "explore" or player == null or not player.has_magic() or player.attacking or player.guarding: return
	var spell: Dictionary = spell_list[spell_index]
	var toward := _spell_aim(spell) - player.position
	toward.y = 0.0
	if toward.length() > 0.3: player.world_facing = toward.normalized()
	player.cast(spell.id)

## The spell leaves the staff or bow: its effect flies out and strikes where it lands.
func _on_spell_released(id: String) -> void:
	# The SRPG battle aims and works out its own spells.
	if mode == "srpg": return
	var spell := SpellBook.find(id)
	var at := _spell_aim(spell)
	var reach: float = (spell.radius + 0.5) * SPELL_STEP
	if SpellBook.is_zone(spell):
		_open_zone(spell, at, reach)
		return
	var fx = MagicFx.cast(self, spell, player.magic_tip(), at, reach, _surface, 1.0, _spell_marks(spell, at, reach))
	fx.landed.connect(func() -> void: _spell_landed(spell, at, reach))

## A domain stands where it was opened, striking (or healing) as it opens and with each of its waves.
func _open_zone(spell: Dictionary, at: Vector3, reach: float) -> void:
	zones = zones.filter(func(zone) -> bool: return is_instance_valid(zone) and not zone.is_closing())
	var alike := zones.filter(func(zone: Node3D) -> bool: return zone.spell.zone == spell.zone)
	if alike.size() >= ZONE_LIMIT[spell.zone]: alike[0].dismiss()
	var fx = MagicZone.deploy(self, spell, player.magic_tip(), at, reach, _surface)
	fx.landed.connect(func() -> void: _spell_landed(spell, at, reach))
	fx.pulsed.connect(func() -> void: _spell_landed(spell, at, reach))
	zones.append(fx)

func _close_zones() -> void:
	for zone in zones:
		if is_instance_valid(zone): zone.dismiss()
	zones.clear()

## The ground point the explorer's spell goes to: its own feet for healing and the domain round it, straight ahead otherwise.
func _spell_aim(spell: Dictionary) -> Vector3:
	if _on_caster(spell): return player.position
	var at: Vector3 = player.position + player.world_facing.normalized() * SPELL_AHEAD
	return Vector3(at.x, _surface(at.x, at.z) + 0.05, at.z)

## Whether a spell opens at the caster's own feet. An orb of healing is set down ahead like any other.
func _on_caster(spell: Dictionary) -> bool:
	return SpellBook.is_centered(spell) or (SpellBook.heals(spell) and not SpellBook.is_zone(spell))

## The ground points a volley's arrows are shared out among, nearest first; none scatters them round `at`.
func _spell_marks(_spell: Dictionary, _at: Vector3, _reach: float) -> PackedVector3Array:
	return []

## Maps with something to strike or heal override this.
func _spell_landed(_spell: Dictionary, _at: Vector3, _reach: float) -> void:
	pass

## Equipment buttons under the position panel, styled like FieldWeather's.
func _setup_weapon_panel() -> void:
	var panel := _panel(Vector2.ZERO)
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	panel.offset_left = -224
	panel.offset_right = -20
	panel.offset_top = 540
	(panel.get_theme_stylebox("panel") as StyleBoxFlat).set_content_margin_all(14)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	var label := Label.new()
	label.text = "装備"
	label.modulate = Color("ead4a8")
	box.add_child(label)
	var grid := GridContainer.new()
	grid.columns = 2
	box.add_child(grid)
	var group := ButtonGroup.new()
	for weapon: Array in WEAPONS:
		var button := Button.new()
		button.text = weapon[1]
		button.toggle_mode = true
		button.button_group = group
		button.custom_minimum_size = Vector2(82, 34)
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(_on_weapon_selected.bind(weapon[0]))
		grid.add_child(button)
		weapon_buttons[weapon[0]] = button
	sheathe_row = HBoxContainer.new()
	sheathe_row.hide()
	box.add_child(sheathe_row)
	var sheathe_group := ButtonGroup.new()
	for state: Array in [[false, "抜刀"], [true, "納刀"]]:
		var button := Button.new()
		button.text = state[1]
		button.toggle_mode = true
		button.button_group = sheathe_group
		button.custom_minimum_size = Vector2(82, 34)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(_on_sheathe_selected.bind(state[0]))
		sheathe_row.add_child(button)
		sheathe_buttons[state[0]] = button
	stance_row = HBoxContainer.new()
	stance_row.hide()
	box.add_child(stance_row)
	var stance_label := Label.new()
	stance_label.text = "構え"
	stance_row.add_child(stance_label)
	stance_menu = OptionButton.new()
	# The names are longer than the panel is wide: the open menu shows them in full.
	stance_menu.fit_to_longest_item = false
	stance_menu.clip_text = true
	stance_menu.custom_minimum_size.y = 34
	stance_menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stance_menu.add_theme_font_size_override("font_size", 13)
	stance_menu.focus_mode = Control.FOCUS_NONE
	# A skill may leave the body in another stance (MiniCombat.settled): picking the shown one again ends that.
	stance_menu.allow_reselect = true
	stance_menu.item_selected.connect(_on_stance_selected)
	stance_row.add_child(stance_menu)
	facing_row = HBoxContainer.new()
	facing_row.hide()
	box.add_child(facing_row)
	var facing_group := ButtonGroup.new()
	var facings: Dictionary = preload("res://scripts/character_edit/mini_weapon_stances.gd").FACINGS
	for id: String in facings:
		var button := Button.new()
		button.text = facings[id].label
		button.toggle_mode = true
		button.button_group = facing_group
		button.custom_minimum_size.y = 34
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 13)
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(_on_facing_selected.bind(id))
		facing_row.add_child(button)
		facing_buttons[id] = button
	attack_grid = GridContainer.new()
	attack_grid.columns = 2
	attack_grid.hide()
	box.add_child(attack_grid)
	_setup_body_panel(panel)
	_setup_guardian_panel(panel)
	_setup_expression_panel(panel)

## Expression panel above the guardian's, left of FieldWeather's: every expression at once, and a close view of the face.
func _setup_expression_panel(beside: PanelContainer) -> void:
	expression_panel = _panel(Vector2.ZERO)
	expression_panel.name = "ExpressionPanel"
	expression_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	expression_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	expression_panel.offset_right = beside.offset_left - 12
	expression_panel.offset_left = expression_panel.offset_right
	expression_panel.offset_top = 20
	(expression_panel.get_theme_stylebox("panel") as StyleBoxFlat).set_content_margin_all(12)
	var box := VBoxContainer.new()
	expression_panel.add_child(box)
	var header := HBoxContainer.new()
	box.add_child(header)
	var label := Label.new()
	label.text = "表情"
	label.modulate = Color("ead4a8")
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(label)
	var close_up := Button.new()
	close_up.text = "顔をアップ（R : 戻す）"
	close_up.add_theme_font_size_override("font_size", 13)
	close_up.focus_mode = Control.FOCUS_NONE
	close_up.pressed.connect(_view_face)
	header.add_child(close_up)
	expression_grid = GridContainer.new()
	expression_grid.columns = 3
	expression_grid.add_theme_constant_override("h_separation", 3)
	expression_grid.add_theme_constant_override("v_separation", 3)
	box.add_child(expression_grid)
	talk_row = HBoxContainer.new()
	box.add_child(talk_row)
	var talk_label := Label.new()
	talk_label.text = "話す"
	talk_label.modulate = Color("ead4a8")
	talk_row.add_child(talk_label)
	sit_row = HBoxContainer.new()
	box.add_child(sit_row)
	var sit_label := Label.new()
	sit_label.text = "座る"
	sit_label.modulate = Color("ead4a8")
	sit_row.add_child(sit_label)
	sit_menu = OptionButton.new()
	sit_menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sit_menu.add_theme_font_size_override("font_size", 13)
	sit_menu.focus_mode = Control.FOCUS_NONE
	sit_menu.item_selected.connect(_on_sit_selected)
	sit_row.add_child(sit_menu)
	expression_panel.hide()

## Brings the camera round to the front of the explorer, as near as it goes.
func _view_face() -> void:
	if mode != "explore" or player == null: return
	yaw = atan2(player.world_facing.x, player.world_facing.z)
	pitch = 0.2
	distance = MIN_CAMERA_DISTANCE
	_focus_player()
	_update_camera()

func _on_expression_selected(id: String) -> void:
	if mode == "explore" and player: player.set_expression(id)
	_sync_expression_panel()

func _on_talk_selected(id: String) -> void:
	if mode == "explore" and player: player.set_talk(id)
	_sync_expression_panel()

func _on_sit_selected(index: int) -> void:
	if mode == "explore" and player: player.sit_in(sit_menu.get_item_metadata(index))
	_sync_weapon_buttons()

## Shows the sitting pose taken, "立つ" on the feet.
func _sync_sit_menu() -> void:
	if sit_menu == null or not player.has_method("sit_list"): return
	var labels: Dictionary = player.sit_list()
	sit_row.visible = not labels.is_empty()
	if sit_menu.item_count == 0 and not labels.is_empty():
		labels = {"": "立つ"}.merged(labels)
		for id: String in labels:
			sit_menu.add_item(labels[id].trim_prefix("座る："))
			sit_menu.set_item_metadata(sit_menu.item_count - 1, id)
	for index in sit_menu.item_count:
		if sit_menu.get_item_metadata(index) == player.current_sit(): sit_menu.select(index)

## Lights the expression being made, or hides the panel for a character without any.
func _sync_expression_panel() -> void:
	if expression_panel == null or not player.has_method("expression_list"): return
	var labels: Dictionary = player.expression_list()
	expression_panel.visible = not labels.is_empty()
	for id: String in labels:
		if not expression_buttons.has(id):
			expression_buttons[id] = _face_button(expression_grid, labels[id], 98, _on_expression_selected.bind(id))
		expression_buttons[id].set_pressed_no_signal(id == player.expression)
	var talks: Dictionary = player.talk_list()
	for id: String in talks:
		if not talk_buttons.has(id):
			talk_buttons[id] = _face_button(talk_row, talks[id], 0, _on_talk_selected.bind(id))
		talk_buttons[id].set_pressed_no_signal(id == player.talk)

func _face_button(parent: Control, text: String, width: float, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.toggle_mode = true
	button.custom_minimum_size = Vector2(width, 30)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 13)
	button.pressed.connect(action)
	parent.add_child(button)
	return button

## Guardian panel in a second column left of the equipment panel (the right column is full):
## the equipped guardian's name and its summon / dismiss buttons.
func _setup_guardian_panel(beside: PanelContainer) -> void:
	var panel := _panel(Vector2.ZERO)
	panel.name = "GuardianPanel"
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	panel.offset_left = beside.offset_left - 12 - 204
	panel.offset_right = beside.offset_left - 12
	panel.offset_top = beside.offset_top
	(panel.get_theme_stylebox("panel") as StyleBoxFlat).set_content_margin_all(14)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	var label := Label.new()
	label.text = "ガーディアン"
	label.modulate = Color("ead4a8")
	box.add_child(label)
	guardian_name_label = Label.new()
	guardian_name_label.modulate = Color("e07a86")
	guardian_name_label.add_theme_font_size_override("font_size", 15)
	box.add_child(guardian_name_label)
	var choices := GridContainer.new()
	choices.columns = 2
	box.add_child(choices)
	var choice_group := ButtonGroup.new()
	for entry: Array in GUARDIANS:
		var button := Button.new()
		button.text = entry[1]
		button.toggle_mode = true
		button.button_group = choice_group
		button.custom_minimum_size = Vector2(82, 34)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(_on_guardian_chosen.bind(entry[0]))
		choices.add_child(button)
		guardian_choice_buttons[entry[0]] = button
	guardian_choice_buttons[guardian_id].button_pressed = true
	guardian_name_label.text = _guardian_display_name(guardian_id)
	guardian_place_menu = OptionButton.new()
	guardian_place_menu.custom_minimum_size.y = 34
	guardian_place_menu.focus_mode = Control.FOCUS_NONE
	var places: Dictionary = preload("res://scripts/guardian_edit/guardians.gd").PLACES
	for place: String in places: guardian_place_menu.add_item(places[place])
	guardian_place_menu.item_selected.connect(func(index: int) -> void: _guardian_node("hades").seat = places.keys()[index])
	guardian_place_menu.hide()
	box.add_child(guardian_place_menu)
	var row := HBoxContainer.new()
	box.add_child(row)
	var group := ButtonGroup.new()
	for state: Array in [[true, "出現"], [false, "返還"]]:
		var button := Button.new()
		button.text = state[1]
		button.toggle_mode = true
		button.button_group = group
		button.custom_minimum_size = Vector2(82, 34)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(_on_guardian_selected.bind(state[0]))
		row.add_child(button)
		guardian_buttons[state[0]] = button
	guardian_buttons[false].button_pressed = true

## Summons (true) or returns (false) the explorer's equipped guardian.
func _on_guardian_selected(summon: bool) -> void:
	if summon and mode == "explore" and player:
		guardian = _guardian_node(guardian_id)
		guardian.follow_target = player
		guardian.summon()
	elif guardian:
		guardian.dismiss()
	_sync_guardian_buttons()

## Equips another guardian. If one is out, it is returned and the new one is summoned in its place.
func _on_guardian_chosen(id: String) -> void:
	if id == guardian_id: return
	var was_out: bool = guardian != null and guardian.is_summoned()
	if was_out: guardian.dismiss()
	guardian_id = id
	guardian_name_label.text = _guardian_display_name(id)
	guardian_choice_buttons[id].button_pressed = true
	if was_out: _on_guardian_selected(true)
	else: guardian = guardian_nodes.get(id)
	_sync_guardian_buttons()

func _guardian_node(id: String) -> Node3D:
	if not guardian_nodes.has(id):
		for entry: Array in GUARDIANS:
			if entry[0] != id: continue
			var node: Node3D = (entry[2] as PackedScene).instantiate()
			node.name = "Guardian_" + id
			add_child(node)
			node.dismissed.connect(_sync_guardian_buttons)
			if node.has_method("set_field"): node.set_field(_surface, _can_walk)
			guardian_nodes[id] = node
	return guardian_nodes[id]

func _guardian_display_name(id: String) -> String:
	for entry: Array in GUARDIANS:
		if entry[0] == id:
			var state: SceneState = (entry[2] as PackedScene).get_state()
			for i in state.get_node_property_count(0):
				if state.get_node_property_name(0, i) == "display_name": return state.get_node_property_value(0, i)
	return id

func _sync_guardian_buttons() -> void:
	var out: bool = guardian != null and guardian.is_summoned()
	if guardian_buttons.has(out): guardian_buttons[out].button_pressed = true
	if guardian_place_menu:
		guardian_place_menu.visible = guardian_id == "hades"
		if guardian_id == "hades": guardian_place_menu.select(_guardian_place())

func _guardian_place() -> int:
	return preload("res://scripts/guardian_edit/guardians.gd").PLACES.keys().find(_guardian_node("hades").seat)

## A character saved with a guardian in the edit screen comes with it; the next one without sends it back.
func _bring_own_guardian() -> void:
	if guardian_choice_buttons.is_empty() or player == null or player.model == null: return
	var settings: Dictionary = player.model.get_meta("field_recipe", {}).get("recipe", {}).get("settings", {})
	var own: String = preload("res://scripts/guardian_edit/guardians.gd").ids()[int(settings.get("guardian", 0))]
	if own == "":
		if guardian_came_along and guardian_id == "hades": _on_guardian_selected(false)
		guardian_came_along = false
		return
	guardian_came_along = true
	_guardian_node(own).wear(settings)
	_on_guardian_chosen(own)
	_on_guardian_selected(true)

## Body buttons under the equipment panel, in the same style; they follow its height.
func _setup_body_panel(above: PanelContainer) -> void:
	var panel := _panel(Vector2.ZERO)
	body_panel = panel
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	panel.offset_left = -224
	panel.offset_right = -20
	(panel.get_theme_stylebox("panel") as StyleBoxFlat).set_content_margin_all(14)
	var place := func() -> void: panel.offset_top = above.offset_top + above.size.y + 12
	above.resized.connect(place)
	place.call()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	var label := Label.new()
	label.text = "ボディ"
	label.modulate = Color("ead4a8")
	box.add_child(label)
	# Same five narrow columns as the Face panel: five Bodies per row.
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 3)
	box.add_child(grid)
	var group := ButtonGroup.new()
	for body_id: String in BODIES:
		var button := Button.new()
		button.text = body_id.trim_prefix("body")
		button.toggle_mode = true
		button.button_group = group
		button.custom_minimum_size = Vector2(32, 34)
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(_on_body_selected.bind(body_id))
		grid.add_child(button)
		body_buttons[body_id] = button
	_setup_face_panel(panel)

## Face buttons under the Body panel, in the same style; they follow its height.
func _setup_face_panel(above: PanelContainer) -> void:
	var panel := _panel(Vector2.ZERO)
	face_panel = panel
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	panel.offset_left = -224
	panel.offset_right = -20
	(panel.get_theme_stylebox("panel") as StyleBoxFlat).set_content_margin_all(14)
	var place := func() -> void: panel.offset_top = above.offset_top + above.size.y + 12
	above.resized.connect(place)
	above.item_rect_changed.connect(place)
	place.call()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	var label := Label.new()
	label.text = "フェイス"
	label.modulate = Color("ead4a8")
	box.add_child(label)
	# Five narrow columns keep ten Faces in two rows so the panel fits a 1080p screen.
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 3)
	box.add_child(grid)
	var group := ButtonGroup.new()
	for face_id: String in FACES:
		var button := Button.new()
		button.text = face_id.trim_prefix("face")
		button.toggle_mode = true
		button.button_group = group
		button.custom_minimum_size = Vector2(32, 34)
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(_on_face_selected.bind(face_id))
		grid.add_child(button)
		face_buttons[face_id] = button

func _on_body_selected(body_id: String) -> void:
	if mode == "explore" and player and player.has_method("set_body"):
		player.set_body(body_id)
	_sync_weapon_buttons()

func _on_face_selected(face_id: String) -> void:
	if mode == "explore" and player and player.has_method("set_face"):
		player.set_face(face_id)
	_sync_weapon_buttons()

func _on_weapon_selected(loadout: String) -> void:
	if mode == "explore" and player and player.has_method("set_weapon"):
		player.set_weapon(loadout)
	_sync_weapon_buttons()

func _on_sheathe_selected(sheathed: bool) -> void:
	if mode == "explore" and player and player.has_method("set_sheathed"):
		player.set_sheathed(sheathed)
	_sync_weapon_buttons()

func _on_stance_selected(index: int) -> void:
	if mode == "explore" and player: player.set_stance(stance_menu.get_item_metadata(index))
	_sync_weapon_buttons()

func _on_facing_selected(id: String) -> void:
	if mode == "explore" and player and player.has_method("set_facing"): player.set_facing(id)
	_sync_weapon_buttons()

func _on_attack_selected(field: String) -> void:
	if mode == "explore" and player: player.play_attack(field)

## Lights the buttons for what the explorer carries and wears now (they change with the
## character too).
func _sync_weapon_buttons() -> void:
	if player == null: return
	# set_pressed_no_signal bypasses the ButtonGroup, so every button is set.
	if player.has_method("current_weapon"):
		var current: String = player.current_weapon()
		for loadout: String in weapon_buttons:
			weapon_buttons[loadout].set_pressed_no_signal(loadout == current)
	if player.has_method("can_equip"):
		for loadout: String in weapon_buttons:
			weapon_buttons[loadout].visible = player.can_equip(loadout)
	if attack_grid and player.has_method("attack_list"):
		for button in attack_grid.get_children():
			attack_grid.remove_child(button)
			button.queue_free()
		for entry: Array in player.attack_list():
			var button := Button.new()
			button.text = entry[0]
			button.custom_minimum_size = Vector2(82, 34)
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			button.add_theme_font_size_override("font_size", 13)
			button.focus_mode = Control.FOCUS_NONE
			button.pressed.connect(_on_attack_selected.bind(entry[1]))
			attack_grid.add_child(button)
		attack_grid.visible = attack_grid.get_child_count() > 0
	if stance_menu and player.has_method("stance_list"):
		stance_menu.clear()
		for entry: Array in player.stance_list():
			stance_menu.add_item(entry[0])
			stance_menu.set_item_metadata(stance_menu.item_count - 1, entry[1])
			if entry[1] == player.current_stance(): stance_menu.select(stance_menu.item_count - 1)
		stance_row.visible = stance_menu.item_count > 0
		stance_menu.tooltip_text = stance_menu.text
	if facing_row and player.has_method("can_face"):
		facing_row.visible = player.can_face()
		for id: String in facing_buttons:
			facing_buttons[id].set_pressed_no_signal(id == player.current_facing())
	_sync_expression_panel()
	_sync_sit_menu()
	_sync_spell_panel()
	if sheathe_row and player.has_method("can_sheathe"):
		sheathe_row.visible = player.can_sheathe()
		var sheathed: bool = player.is_sheathed()
		for state: bool in sheathe_buttons:
			sheathe_buttons[state].set_pressed_no_signal(state == sheathed)
	if player.has_method("current_body"):
		var body_id: String = player.current_body()
		# Edited characters have no parts to swap here.
		if body_panel: body_panel.visible = not body_id.is_empty()
		for id: String in body_buttons:
			body_buttons[id].set_pressed_no_signal(id == body_id)
	if player.has_method("current_face"):
		var face_id: String = player.current_face()
		if face_panel: face_panel.visible = not face_id.is_empty()
		for id: String in face_buttons:
			face_buttons[id].set_pressed_no_signal(id == face_id)

func _spawn_tripo_roster() -> void:
	var initial_character_id: String = player.model.character_id if player.model else ""
	for index in character_roster.size():
		var actor := character_roster[index].instantiate() as Node3D
		add_child(actor)
		if actor.character_id == initial_character_id:
			player_roster_index = index
			character_text.text = "操作キャラ：" + actor.display_name
		# Rows on the clear starting plateau, with room to walk between them.
		var x := 24.5 + float(index % 3) * 3.6
		var z := 57.0 - floorf(float(index) / 3.0) * 3.6
		actor.position = Vector3(x, _surface(x, z) + 0.05, z)
		actor.rotation.y = -0.65
		_equip_roster_sword(actor, index)
		npcs.append({"actor": actor, "data": {
			"id": "tripo_" + actor.character_id, "name": actor.display_name,
			"lines": Array(actor.dialogue)
		}})

func _equip_roster_sword(actor: Node3D, index: int) -> void:
	var animation_player: AnimationPlayer = actor.animation_player
	var equipment := SwordCombat.new()
	if not equipment.install(actor, animation_player): return
	actor.set_meta("sword_combat", equipment)
	for clip in ["idle", "walk", "run"]:
		if animation_player.has_animation(clip):
			animation_player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	animation_player.animation_finished.connect(func(clip: StringName) -> void:
		if equipment.is_attack_clip(clip): animation_player.play("idle", 0.2))
	# Staggered practice swings so the roster does not move in unison.
	var timer := Timer.new()
	timer.name = "SwordPracticeTimer"
	timer.wait_time = 2.2 + float(index) * 0.7
	timer.autostart = true
	actor.add_child(timer)
	var swings := [index % 2 == 1]
	timer.timeout.connect(func() -> void:
		timer.wait_time = randf_range(2.4, 4.2)
		if mode != "explore" or animation_player.current_animation != "idle": return
		animation_player.play(equipment.overhead_clip if swings[0] else equipment.next_slash_clip(), 0.07)
		swings[0] = not swings[0])

func _focus_player() -> void:
	overview = false
	focus = player.position + Vector3(0, 1.0, 0)

func _can_walk(p: Vector3, from: Vector3) -> bool:
	if p.x < 1 or p.z < 1 or p.x >= SIZE - 1 or p.z >= SIZE - 1: return false
	if _surface(p.x, p.z) < WATER: return false
	if absf(_surface(p.x, p.z) - _surface(from.x, from.z)) > 0.76: return false
	if _volcanic(p.x, p.z) and Vector2(p.x - 24, p.z - 22).length() < 5: return false
	for rect: Rect2 in obstacle_chunks.get(Vector2i(floori(p.x / CHUNK), floori(p.z / CHUNK)), []):
		if rect.has_point(Vector2(p.x, p.z)): return false
	for npc in npcs:
		if p.distance_to(npc.actor.position) < 0.7: return false
	return true

func _process(delta: float) -> void:
	if player == null: return
	var p := player.position
	position_text.text = "X %7.1f\nY %7.1f\nZ %7.1f" % [p.x, p.y, p.z]
	# A also talks and closes dialogue, so a press that ended a dialogue must be released before it guards.
	var pad_guard := GamepadInput.held(JOY_BUTTON_A)
	if not pad_guard: guard_after_release = false
	# Sitting down puts a mini character's weapon away, standing up brings it back.
	if player.posture + player.mini_sit != _shown_posture:
		_shown_posture = player.posture + player.mini_sit
		_sync_weapon_buttons()
	player.set_guard(mode == "explore" and (Input.is_physical_key_pressed(KEY_G) or (pad_guard and not guard_after_release)))
	if mode != "explore": return
	player.walking = false
	player.running = false
	player.locomotion_speed = 0.0
	var motion := Vector2(float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)), float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)))
	motion = (motion + GamepadInput.stick()).limit_length()
	var look := GamepadInput.stick(true)
	if not look.is_zero_approx() or not is_zero_approx(GamepadInput.zoom()):
		yaw -= look.x * delta * 2.2
		pitch = clampf(pitch + look.y * delta * 1.5, 0.2, 1.35)
		distance = clampf(distance * exp(-GamepadInput.zoom() * delta), MIN_CAMERA_DISTANCE, SIZE * 1.8)
		_update_camera()
	# Moving while seated stands up first; the explorer walks off once on its feet.
	if motion.length_squared() > 0 and player.posture == "seated":
		player.toggle_sit()
	if motion.length_squared() > 0 and not player.attacking and not player.guarding and player.posture == "":
		if overview:
			distance = 27
			_focus_player()
		player.running = Input.is_physical_key_pressed(KEY_SHIFT) or GamepadInput.held(JOY_BUTTON_RIGHT_SHOULDER)
		# Starting and stopping stay immediate; only the walk/sprint change ramps.
		var speeds := _travel_speeds()
		var target_speed := speeds.y if player.running else speeds.x
		move_speed = move_toward(maxf(move_speed, speeds.x), target_speed, (RUN_ACCELERATION if move_speed < target_speed else RUN_DECELERATION) * delta)
		var velocity := (Vector3(cos(yaw), 0, -sin(yaw)) * motion.x + Vector3(sin(yaw), 0, cos(yaw)) * motion.y) * move_speed
		player.world_facing = velocity.normalized()
		var start_position: Vector3 = player.position
		# Substeps keep water, cliffs and building bounds solid at low frame rates.
		var steps := maxi(1, ceili(velocity.length() * delta / 0.18))
		for i in steps:
			for offset in [Vector3(velocity.x, 0, 0), Vector3(0, 0, velocity.z)]:
				var next: Vector3 = player.position + offset * delta / steps
				if _can_walk(next, player.position):
					player.position = Vector3(next.x, _surface(next.x, next.z) + 0.05, next.z)
		var moved := Vector2(player.position.x - start_position.x, player.position.z - start_position.z)
		player.walking = not moved.is_zero_approx()
		if delta > 0.0: player.locomotion_speed = moved.length() / delta
		player.facing = (1 if motion.x > 0 else 2) if absf(motion.x) > absf(motion.y) else (0 if motion.y > 0 else 3)
	else:
		move_speed = 0.0
	if not overview:
		_update_follow_focus(delta)
		_update_camera()
	location_text.text = "%s   /   探索中" % _region()
	prompt_text.text = "目標 : 町へ下り、橋の先の街道を調べる" if not cleared else "街道は安全になった。自由に各地を探索しよう。"
	for npc in npcs:
		if player.position.distance_to(npc.actor.position) < 3.2:
			prompt_text.text = "E / A  :  " + str(npc.data.name) + " と話す"
			break
	if encounter_rearm and player.position.distance_to(encounter_position) > float(story.encounter.radius) + 1.0:
		encounter_rearm = false
	if not cleared and not encounter_rearm and player.position.distance_to(encounter_position) < float(story.encounter.radius):
		_show_dialog(story.encounter.title, story.encounter.lines, _start_battle)

## Walking and running speed.
func _travel_speeds() -> Vector2:
	return Vector2(WALK_SPEED, RUN_SPEED)

func _update_follow_focus(delta: float) -> void:
	# Horizontal lag varies with frame time and makes a fast runner rock
	# forward/back in screen space. Only soften the stepped terrain height.
	focus.x = player.position.x
	focus.z = player.position.z
	focus.y = lerpf(focus.y, player.position.y + 1.0, 1.0 - exp(-10.0 * delta))

func _region() -> String:
	var p := player.position
	if p.x >= 128 or p.z >= 128:
		if p.z > 345: return "遥かなる南海岸"
		if p.x > 240 and p.z < 135: return "東の大高原"
		if p.z > 180: return "南の大森林"
		return "東方の草原"
	if p.z > 103: return "南の海岸"
	if p.x < 36 and p.z > 47 and p.z < 72: return "風見の崖"
	if p.x > 79 and p.z < 33: return "白銀の高地"
	if _volcanic(p.x, p.z): return "燼の火山"
	if p.x > 79 and p.z < 58: return "暁の城"
	if p.x < 58 and p.z > 65 and p.z < 97: return "リーヴェの町"
	return "翠の草原"

func _show_dialog(speaker: String, lines: Array, after: Callable = Callable()) -> void:
	mode = "dialog"
	if player:
		player.walking = false
		player.cancel_attack()
	dialog_lines = []
	for line in lines: dialog_lines.append(speaker + "\n\n" + str(line) + "\n\n[E / Enter] 次へ    [Esc] 閉じる")
	dialog_index = 0
	dialog_callback = after
	dialog_text.text = dialog_lines[0]
	dialog_panel.show()
	hud.show()

func _close_dialog() -> void:
	dialog_panel.hide()
	guard_after_release = true
	mode = "explore"
	var after := dialog_callback
	dialog_callback = Callable()
	if after.is_valid(): after.call()

func _start_battle() -> void:
	mode = "battle"
	player.cancel_attack()
	player.stand_now()
	player.locomotion_speed = -1.0
	encounter_marker.hide()
	return_position = player.position
	battle = Skirmish.new()
	add_child(battle)
	battle.begin(self, player, camera, Callable(self, "_finish_battle"))
	Batch.tactical_cutaway(player.position, 10.0)
	hud.hide()

func _finish_battle(won: bool) -> void:
	Batch.tactical_cutaway(Vector3.ZERO, 0.0)
	battle.queue_free()
	battle = null
	player.walking = false
	if not won: player.position = return_position
	encounter_rearm = not won
	cleared = won
	encounter_marker.visible = not won
	distance = 27
	camera.far = 1200
	_focus_player()
	_update_camera()
	hud.show()
	_show_dialog("街道の襲撃", [story.encounter.victory if won else story.encounter.defeat])

func _input(event: InputEvent) -> void:
	# B switches in exploration; dialogue/battle keep B for close/cancel.
	# V and L3 remain available in every mode without replacing the gameplay actor.
	var toggle: bool = event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_V
	if event is InputEventJoypadButton and event.pressed:
		toggle = event.button_index == JOY_BUTTON_LEFT_STICK or (event.button_index == JOY_BUTTON_B and mode == "explore")
	if toggle and player:
		if not character_roster.is_empty():
			player_roster_index = (player_roster_index + 1) % character_roster.size()
			use_3d_player = true
			player.use_3d = true
			player.set_model_scene(character_roster[player_roster_index], true)
			character_text.text = "操作キャラ：" + player.model.display_name
			_sync_weapon_buttons()
			_bring_own_guardian()
		else:
			use_3d_player = not use_3d_player
			player.set_3d_enabled(use_3d_player)
		get_viewport().set_input_as_handled()

## Choosing (U / O, D-pad left / right) and casting (I, D-pad up) while the staff or bow is in hand; the D-pad gives up
## those views of 1-4 meanwhile.
func _spell_input(event: InputEvent) -> bool:
	if mode != "explore" or player == null or not player.has_method("has_magic") or not player.has_magic(): return false
	event = GamepadInput.as_key(event, {JOY_BUTTON_DPAD_LEFT: KEY_U, JOY_BUTTON_DPAD_RIGHT: KEY_O, JOY_BUTTON_DPAD_UP: KEY_I})
	if not (event is InputEventKey and event.pressed and not event.echo): return false
	match event.keycode:
		KEY_U: _choose_spell(spell_index - 1)
		KEY_O: _choose_spell(spell_index + 1)
		KEY_I: _cast_spell()
		_: return false
	return true

func _unhandled_input(event: InputEvent) -> void:
	if mode == "battle": return
	if _spell_input(event):
		get_viewport().set_input_as_handled()
		return
	event = GamepadInput.as_key(event, {JOY_BUTTON_A: KEY_E, JOY_BUTTON_B: KEY_ESCAPE, JOY_BUTTON_X: KEY_J, JOY_BUTTON_Y: KEY_K, JOY_BUTTON_LEFT_SHOULDER: KEY_M, JOY_BUTTON_RIGHT_STICK: KEY_R, JOY_BUTTON_BACK: KEY_H, JOY_BUTTON_DPAD_UP: KEY_1, JOY_BUTTON_DPAD_RIGHT: KEY_2, JOY_BUTTON_DPAD_DOWN: KEY_3, JOY_BUTTON_DPAD_LEFT: KEY_4, JOY_BUTTON_START: KEY_C})
	if event is InputEventKey and event.pressed and not event.echo:
		if mode == "dialog":
			if event.keycode == KEY_ESCAPE: _close_dialog()
			elif event.keycode == KEY_E or event.keycode == KEY_ENTER or event.keycode == KEY_SPACE:
				dialog_index += 1
				if dialog_index >= dialog_lines.size(): _close_dialog()
				else: dialog_text.text = dialog_lines[dialog_index]
			get_viewport().set_input_as_handled()
			return
		match event.keycode:
			KEY_J, KEY_K:
				player.attack(event.keycode == KEY_K)
				get_viewport().set_input_as_handled()
			KEY_L:
				player.skill()
				get_viewport().set_input_as_handled()
			KEY_T:
				_on_guardian_selected(guardian == null or not guardian.is_summoned())
				get_viewport().set_input_as_handled()
			KEY_C, KEY_X:
				# Seated, either key changes the sitting pose; moving stands up.
				if not player.switch_sit_pose():
					player.toggle_sit("knees" if event.keycode == KEY_C else "stretch")
				get_viewport().set_input_as_handled()
			KEY_E:
				for npc in npcs:
					if player.position.distance_to(npc.actor.position) < 3.2:
						_show_dialog(npc.data.name, npc.data.lines)
						break
			KEY_M:
				if overview:
					distance = 27
					_focus_player()
					_update_camera()
				else: _preset(1)
			KEY_R:
				distance = 27
				_focus_player()
				_update_camera()
			KEY_1: _preset(1)
			KEY_2: _preset(2)
			KEY_3: _preset(3)
			KEY_4: _preset(4)
			KEY_H:
				hud.visible = not hud.visible
				field_weather.controls.visible = hud.visible
	elif mode == "explore" and event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		yaw -= event.relative.x * 0.005
		pitch = clampf(pitch + event.relative.y * 0.005, 0.2, 1.35)
		_update_camera()
	elif mode == "explore" and event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP: distance = maxf(MIN_CAMERA_DISTANCE, distance * 0.9)
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN: distance = minf(SIZE * 1.8, distance * 1.1)
		_update_camera()

