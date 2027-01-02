extends SceneTree
## godot --headless --path . --script scripts/character_edit/check_mini_stride.gd
## The walk and the run of the tall humans (mini_stride.gd): a foot on the ground that stays there and goes back evenly, knees
## that straighten and fold, both feet in the air only at a run, without a weapon as with one, and the human mini as it was.
const Stride := preload("res://scripts/character_edit/mini_stride.gd")
const SAMPLES := 48
var failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if ok: return
	push_error(message)
	failed = true


func _run() -> void:
	var editor: Node3D = load("res://samples/JRPGCharacterEdit2.tscn").instantiate()
	root.add_child(editor)
	editor.set_process(false)
	var weapons: Array = editor.Reference.MINI_WEAPONS.keys()
	for id: String in ["long_male", "long_female"]:
		editor._change("base_model", editor.BODIES.keys().find(id))
		for weapon: String in ["", "sword_only", "greatsword"]:
			editor._change("weapon", weapons.find(weapon))
			for pace in [1, 2, 3]: _check_pace(editor, id, weapon, pace)
	editor._change("weapon", weapons.find(""))
	editor._change("base_model", 0)
	_check(editor.materials[0].get_shader_parameter("rigged") == false, "The human mini does not walk by its shader any more")
	if not failed: print("Mini stride: feet, knees and flight of the tall humans passed.")
	quit(1 if failed else 0)


func _check_pace(editor: Node3D, id: String, weapon: String, pace: int) -> void:
	var name := "%s '%s' pace %d: " % [id, weapon, pace]
	var spec := Stride.style(pace)
	var material: ShaderMaterial = editor.orcs[id].material_override
	editor.pace = pace
	for i in 40: editor._process(1. / 60.)
	_check(material.get_shader_parameter("rigged") == true, name + "not posed")
	var straightest := 180.
	var most := 0.
	var flying := 0
	for n in SAMPLES:
		var at := float(n) / SAMPLES
		editor.phase = TAU * (at + .25)
		editor._process(0.)
		var lows := {}
		for side: String in ["l", "r"]:
			var hip: Vector3 = material.get_shader_parameter("rig_hip_" + side)
			var knee: Vector3 = material.get_shader_parameter("rig_knee_" + side)
			var ankle: Vector3 = material.get_shader_parameter("rig_ankle_" + side)
			var sole: Basis = material.get_shader_parameter("rig_foot_" + side)
			var bend := rad_to_deg((knee - hip).angle_to(ankle - knee))
			straightest = minf(straightest, bend)
			most = maxf(most, bend)
			_check(ankle.distance_to(editor.combat.output["foot_" + side.to_upper()]) < .004, name + "the leg does not reach")
			var rest: float = editor.combat._hip_rest("L").y + editor.combat._ankle_local("L").y
			lows[side] = minf((ankle + sole * Vector3(0, -rest, Stride.HEEL)).y, (ankle + sole * Vector3(0, -rest, Stride.TOES)).y)
			_check(lows[side] > -.004, name + "a foot in the ground")
			var own := fposmod(at + (0. if side == "l" else .5), 1.)
			if own < spec.duty: _check(lows[side] < .004, name + "the standing foot off the ground")
		if minf(lows.l, lows.r) > .01: flying += 1
	_check(straightest < (15. if pace == 1 else 32.), name + "the knees never straighten (%.0f)" % straightest)
	_check(most > (50. if pace == 1 else 95.) and most < 140., name + "the swinging knee (%.0f)" % most)
	_check(flying == 0 if pace == 1 else flying > 2, name + "in the air for %d" % flying)
