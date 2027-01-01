extends "res://scripts/monster_edit/golem_fx.gd"
## The orc warriors' effects, whatever they hold: the sweep of the weapon through each blow, the shock where its head lands,
## and the shockwave of the slam. The skill has the human sword's roar.
## Cues, frames as in enemy_orc.py: golem_fx.gd's, where the bone "Weapon" stands for the weapon's head, and
## sweep [first and last frame]: the band the weapon leaves in the air.
## The clips of the other stance (<clip>_shoulder) go off alike.
const STANCES := ["", "_shoulder"]
const SWINGS := {
	"attack": [["dust", 17, "LeftFoot", .7], ["sweep", 14, 20], ["hit", 20, "Weapon", Vector3.ZERO, .85]],
	"attack_sweep": [["dust", 20, "LeftFoot", .8], ["sweep", 16, 23], ["hit", 20, "Weapon", Vector3.ZERO, .8]],
	"attack_slam": [["dust", 12, "LeftFoot", .9], ["dust", 12, "RightFoot", .9], ["sweep", 20, 24], ["wave", 24, "Weapon", 1.15, 5], ["hit", 24, "Weapon", Vector3.ZERO, 1.1]],
	"death": [["dust", 50, "LeftArm", 1.2], ["dust", 50, "RightArm", 1.2], ["dust", 50, "Head", 1.3]],
}
## The band: how many times a second it is read, how long it hangs in the air, and its inner edge in lengths of the weapon.
const FINE := 240.
const HANG := .16
const INNER := .45

var _paths := {} # clip -> the weapon at every step of its sweep


func setup(monster: Node3D, id: String) -> void:
	super.setup(monster, id)
	roar.bursts = {}
	for stance: String in STANCES: roar.bursts["attack_skill" + stance] = when(BURST_FRAME)
	for clip: String in cues:
		for cue: Array in cues[clip]:
			if cue[0] == "sweep": _paths[clip] = _read_sweep(clip, cue[1], cue[2])


func _blows() -> Dictionary:
	var made := {}
	for clip: String in SWINGS:
		for stance: String in STANCES: made[clip + stance] = SWINGS[clip].duplicate(true)
	return made


func _read_sweep(clip: String, from: float, to: float) -> Array[Transform3D]:
	var path: Array[Transform3D] = []
	player.play(clip, 0.)
	for step in int((to - from) * FINE) + 1:
		player.seek(from + step / FINE, true)
		_follow_sword()
		path.append(sword.transform)
	player.stop()
	return path


## The middle of the weapon's head.
func head() -> Vector3:
	return sword.transform * Vector3(0, reach * .82, 0)


func _process(delta: float) -> void:
	super._process(delta)
	roar.reach = reach


func _cue(index: int, cue: Array, time: float, glow: bool) -> void:
	if cue[0] == "sweep":
		_sweep(_paths[_clip], time - cue[1], glow)
		return
	if time >= cue[1] and cue[2] is String and cue[2] == "Weapon" and not _started.has(index):
		var at := head()
		_started[index] = Vector3(at.x, 0., at.z) if cue[0] == "wave" else at
	super._cue(index, cue, time, glow)


## A band along the way the weapon came, brightest at the weapon and along its outer edge.
func _sweep(path: Array[Transform3D], age: float, glow: bool) -> void:
	if age < 0. or reach < .2 or age > path.size() / FINE + HANG: return
	for step in path.size() - 1:
		var old := age - step / FINE
		if old < 0.: return
		var fresh := clampf(1. - old / HANG, 0., 1.)
		if fresh <= 0.: continue
		var near := clampf(1. - (old - 1. / FINE) / HANG, 0., 1.)
		var rows: Array = [[INNER, 1., Color(INK, 0.), Color(INK, .55)]] if not glow else [[lerpf(.95, .6, fresh), .97, Color(GOLD, 0.), Color(LIGHT, .9)]]
		for row: Array in rows:
			var low := Vector3(0, reach * row[0], 0)
			var high := Vector3(0, reach * row[1], 0)
			_quad(path[step] * low, path[step] * high, path[step + 1] * low, path[step + 1] * high, row[2],
				Color(row[3], row[3].a * fresh * fresh), row[2], Color(row[3], row[3].a * near * near))
