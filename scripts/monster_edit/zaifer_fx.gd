extends "res://scripts/monster_edit/monster_fx.gd"
## Zaifer's effects: the ink slash of the human's one-handed sword (mini_sword.gd) laid along the way his own blade goes,
## its streaks along his thrusts, and its two skill poses' light. The clips of his other stance (<clip>_shoulder) go off
## alike. Times in the seconds of enemy_zaifer.py.
const CastFx := preload("res://scripts/character_edit/mini_cast_fx.gd")
const Bands := preload("res://scripts/monster_edit/bear_claude_fx.gd")
## Clip -> [from, to] of each cut.
const CUTS := {"attack": [[.43, .60]], "attack_sweep": [[.43, .60], [.85, 1.02]]}
## Clip -> [when the blade is out, half the streak's width] of each thrust.
const THRUSTS := {"attack_thrust": [[.345, .06], [.575, .06], [.985, .09]]}
const STREAK_TIME := .06
## How far past its point and behind its guard a thrust tears the air, in lengths of the blade.
const STREAK := [-.1, 1.45]
const CLIP_CUES := {
	"walk": [["dust", .03, "LeftFoot", .55], ["dust", .70, "RightFoot", .55]],
	"attack": [["dust", .49, "LeftFoot", .8]],
	"attack_sweep": [["dust", .49, "LeftFoot", .8], ["dust", .94, "RightFoot", .9]],
	"attack_thrust": [["dust", .33, "LeftFoot", .6], ["dust", .985, "LeftFoot", 1.2]],
	"death": [["dust", 1.38, "LeftLeg", 1.2], ["dust", 1.38, "RightLeg", 1.2]],
}
const ROAR := .68
const RAISE := .71
## The human's burst is drawn for a body one unit tall, as this one is.
const BURST_SCALE := 1.15
const SAMPLES := 24

var roar: Node3D


func setup(monster: Node3D, id: String) -> void:
	super.setup(monster, id)
	cues = {}
	var bursts_at := {}
	var profiles := {}
	for suffix: String in ["", "_shoulder"]:
		for clip: String in CLIP_CUES:
			cues[clip + suffix] = CLIP_CUES[clip].duplicate(true)
			for cue: Array in cues[clip + suffix]: cue[1] = at(cue[1])
		for clip: String in CUTS: profiles[clip + suffix] = CUTS[clip].map(_cut_slash.bind(clip + suffix))
		for clip: String in THRUSTS: profiles[clip + suffix] = THRUSTS[clip].map(_streak_slash.bind(clip + suffix))
		bursts_at["attack_skill" + suffix] = at(ROAR)
		bursts_at["attack_skill2" + suffix] = at(RAISE)
	player.seek(0., true)
	player.stop()
	_follow_sword()
	_slashes = SlashPlayer.new()
	_slashes.name = "Slashes"
	add_child(_slashes)
	_slashes.setup(player, self, profiles, {})
	roar = Burst.new()
	roar.name = "Roar"
	roar.player = player
	roar.sword = Node3D.new()
	roar.add_child(roar.sword)
	roar.bursts = bursts_at
	roar.scale = Vector3.ONE * BURST_SCALE
	add_child(roar)


## The clips are exported from frame 1 of 120 a second.
static func at(seconds: float) -> float:
	return seconds + 1. / 120.


func _show(clip: String, time: float) -> void:
	player.play(clip, 0.)
	player.seek(time, true)
	_follow_sword()


func _ink_slash(start: float, seconds: float) -> SwordSlashProfile:
	var slash: SwordSlashProfile = Sword.SLASH_ARC.duplicate()
	slash.offset = Vector3.ZERO
	slash.rotation_degrees = Vector3.ZERO
	slash.start_time = start
	slash.swing_time = seconds
	return slash


func _cut_slash(cut: Array, clip: String) -> SwordSlashProfile:
	var inner := PackedVector3Array()
	var outer := PackedVector3Array()
	var step: float = (cut[1] - cut[0]) / SAMPLES
	for k in range(-1, SAMPLES + 2):
		_show(clip, at(cut[0] + step * k))
		inner.append(sword.transform * Vector3(0, reach * BAND[0], 0))
		outer.append(sword.transform * Vector3(0, reach * BAND[1], 0))
	var slash := _ink_slash(at(cut[0]), cut[1] - cut[0])
	slash.mesh = Bands._ribbon(Bands._along(inner), Bands._along(outer))
	return slash


func _streak_slash(thrust: Array, clip: String) -> SwordSlashProfile:
	_show(clip, at(thrust[0]))
	var ahead := sword.basis.y.normalized()
	var slash := _ink_slash(at(thrust[0]) - STREAK_TIME * .6, STREAK_TIME)
	slash.offset = sword.position + ahead * reach * STREAK[0]
	slash.rotation_degrees = _degrees(Basis.looking_at(-ahead, Vector3.UP))
	slash.mesh = Sword._streak(reach * (STREAK[1] - STREAK[0]), thrust[1])
	return slash


func _process(delta: float) -> void:
	super._process(delta)
	# The burst is drawn larger than the body; its sword is his all the same.
	roar.sword.transform = Transform3D(sword.basis, sword.position / BURST_SCALE)
	roar.reach = reach / BURST_SCALE


## Both skills in one: the raised sword's burst sends up the pillar, in either stance.
class Burst extends CastFx:
	func _process(delta: float) -> void:
		var clip := String(player.current_animation) if player and player.is_playing() else ""
		pillar_clip = clip if clip.begins_with("attack_skill2") else ""
		super._process(delta)
