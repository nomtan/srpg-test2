extends Node3D
## A three-heads-tall base body of the character editor (samples/JRPGCharacterEdit2.tscn) as a playable
## field character. The mesh has no skeleton: mini.gdshader poses it from "phase" (the stride position)
## and "pace" (0 standing, 1 walk, 2 run). It offers the roster actor's surface (character_id,
## display_name, dialogue, animation_player, play_animation), so ExplorerActor drives it like any other
## character: its idle / walk / run clips carry no tracks, only the stride's timing (length, speed_scale and
## the walk <-> run phase hand-over), which _process turns into the shader's phase and pace.
## Without a Skeleton3D there is no equipment (SwordCombat) and no sitting (GroundSit).

const SHADER := preload("res://scripts/character_edit/mini.gdshader")
const EYES := preload("res://scripts/character_edit/mini_eyes.png")
const MOUTHS := preload("res://scripts/character_edit/mini_mouths.svg")
const MiniCombat := preload("res://scripts/character_edit/mini_combat.gd")
## Seconds per stride (two steps) of each clip, and the shader's pace for it.
const CLIPS := {"idle": [1.0, 0.0], "walk": [0.66, 1.0], "run": [0.5, 2.0]}
## Pace change per second, easing starts, stops and walk <-> run.
const PACE_EASE := 7.0
## The editor's initial look (mini_editor.gd _ui); everything else keeps the shader's defaults.
const LOOK := {
	"skin": Color("ffcaa8"), "eye": Color("8c8894"), "brow_color": Color("b46851"),
	"liner_color": Color("431e19"), "lash_color": Color("1f0c09"), "hair": Color("e18a50"),
	"inner": Color("544150"), "face_style": 1, "lash": 0.4, "eye_opening": 0.4,
}

@export var character_id := ""
@export var display_name := ""
@export var dialogue: PackedStringArray = ["……。"]
@export var female := false

var animation_player: AnimationPlayer
var material: ShaderMaterial
var pace := 0.0
var phase := 0.0
var _blink_time := -2.8


func _ready() -> void:
	_build_material()
	animation_player = AnimationPlayer.new()
	animation_player.name = "AnimationPlayer"
	var library := AnimationLibrary.new()
	for clip: String in CLIPS:
		var animation := Animation.new()
		animation.length = CLIPS[clip][0]
		animation.loop_mode = Animation.LOOP_LINEAR
		library.add_animation(clip, animation)
	animation_player.add_animation_library("", library)
	add_child(animation_player)
	play_animation("idle")


func play_animation(clip: String) -> bool:
	if animation_player == null or not animation_player.has_animation(clip): return false
	animation_player.play(clip, 0.15)
	return true


func _build_material() -> void:
	material = ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("part", 0)
	material.set_shader_parameter("female", female)
	material.set_shader_parameter("arm_landmarks", MiniCombat.ARM_LANDMARKS)
	material.set_shader_parameter("eyes", EYES)
	material.set_shader_parameter("mouths", MOUTHS)
	for key: String in LOOK:
		var value: Variant = LOOK[key]
		material.set_shader_parameter(key, Vector3(value.r, value.g, value.b) if value is Color else value)
	for mesh: MeshInstance3D in $Model.find_children("*", "MeshInstance3D", true, false):
		var source := mesh.get_active_material(0) as BaseMaterial3D
		if source: material.set_shader_parameter("atlas", source.albedo_texture)
		mesh.material_override = material
		# The shader moves the limbs outside the rest bounds.
		mesh.extra_cull_margin = 1.0


func _process(delta: float) -> void:
	_blink(delta)
	var clip := String(animation_player.current_animation)
	if not CLIPS.has(clip): return
	pace = move_toward(pace, CLIPS[clip][1], PACE_EASE * delta)
	# Standing keeps the last stride position while the pace settles, so the legs return without a jump.
	if CLIPS[clip][1] > 0.0:
		phase = TAU * animation_player.current_animation_position / animation_player.current_animation_length
	material.set_shader_parameter("pace", pace)
	material.set_shader_parameter("phase", phase)


func _blink(delta: float) -> void:
	_blink_time += delta
	if _blink_time < 0.0: return
	material.set_shader_parameter("blink", smoothstep(0.0, 0.075, _blink_time) * (1.0 - smoothstep(0.10, 0.22, _blink_time)))
	if _blink_time >= 0.22: _blink_time = -randf_range(2.6, 5.0)
