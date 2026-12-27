extends RefCounted
## The mini body's axe (loadout "greataxe", mini_combat.gd). For now it fights with the greatsword's stances, attacks and
## guard (mini_greatsword.gd), under the same clip names; only what an axe needs otherwise is here: its edge leads the
## cuts, and the effects are drawn in to its shorter reach.
## To give it an attack of its own: add the clip's name and keys to clips(), its hit to impacts(), its effect to
## slashes(), then name it in MiniCombat.CLIPS.greataxe and CharacterMotion.MINI_ATTACKS.greataxe.
const Gear := preload("res://scripts/world_jrpg/sword_combat.gd")
const Heavy := preload("res://scripts/character_edit/mini_greatsword.gd")
## From the right palm to the top of the axe (split_weapon_sheet.py) and the greatsword's.
const TIP := 1.06
const SWORD_TIP := Gear.GS_GRIP.y * Gear.GS_SCALE
## And to the end of its handle, on which it stands when it is planted, head up.
const FOOT := .42
const CASTS := Heavy.CASTS
const SETTLES := {Heavy.PLANT: "greataxe_planted"}
# The flat cuts, from the right round to the left.
const FLAT := [Gear.GS_SWEEP, Heavy.SPIN]
# スキル発動３ from the top of the leap on: the greatsword turns point down there, the axe stays head up and comes down on
# the end of its handle.
const UPRIGHT := {
	.97: {"blade": Vector3(-.10, 1, .12), "edge": Vector3(0, -.12, 1)},
	1.04: {"blade": Vector3(0, 1, .05), "edge": Vector3(0, -.05, 1)},
}


static func clips() -> Dictionary:
	var out: Dictionary = Heavy.clips()
	for clip: String in FLAT:
		out[clip] = (out[clip] as Array).map(func(key: Dictionary) -> Dictionary:
			if not key.has("blade") or key.has("edge") or absf((key.blade as Vector3).normalized().y) > .3: return key
			return key.merged({"edge": Vector3.UP.cross(key.blade)}))
	out[Heavy.PLANT] = (out[Heavy.PLANT] as Array).map(func(key: Dictionary) -> Dictionary:
		if not UPRIGHT.has(key.t): return key
		var upright := key.merged(UPRIGHT[key.t], true)
		upright.erase("palm")
		return upright)
	return out


static func impacts() -> Dictionary:
	return Heavy.FX


static func slashes() -> Dictionary:
	var out: Dictionary = Heavy.slashes()
	for clip: String in Heavy.ARCS:
		for profile: SwordSlashProfile in out[clip]: profile.radius -= SWORD_TIP - TIP
	return out
