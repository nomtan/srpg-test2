extends RefCounted
## The attacks and clips of the edited characters, shared by the edit screens (JRPGCharacterEdit,
## JRPGCharacterEdit2) and the maps (SavedCharacter, ExplorerActor): an attack added or changed here, or a clip
## changed in SwordCombat / MiniCombat, shows in both.

const SwordCombat := preload("res://scripts/world_jrpg/sword_combat.gd")
## Attacks per loadout: [label, the SwordCombat field naming the clip].
const ATTACKS := {
	"sword_only": [["横薙ぎ","slash_clip"],["上段斬り","overhead_clip"]],
	"sword_shield": [["横薙ぎ","slash_clip"],["上段斬り","overhead_clip"],["蒼炎三段","skill_clip"],["防御","guard_clip"]],
	"greatsword": [["横薙ぎ","slash_clip"],["振り下ろし","overhead_clip"],["防御","guard_clip"]],
	"dual_daggers": [["右横薙ぎ","slash_clip"],["左横薙ぎ","alt_slash_clip"],["二刀振り下ろし","overhead_clip"],["十字防御","guard_clip"]],
	"katana": [["抜刀横薙ぎ","slash_clip"],["袈裟斬り","overhead_clip"],["中段構え","guard_clip"]],
	"bow": [["射撃","slash_clip"],["曲射","overhead_clip"],["防御","guard_clip"]],
	"staff": [["星光弾","slash_clip"],["月の波紋","overhead_clip"]],
}
## Where the mini body has other attacks than the standard one.
const MINI_ATTACKS := {
	"sword_only": [["横薙ぎ","slash_clip"],["横２段薙ぎ","overhead_clip"],["三連突き","skill_clip"],["スキル発動１","cast_1_clip"],["スキル発動２","cast_2_clip"]],
	"sword_shield": [["横薙ぎ","slash_clip"],["横２段薙ぎ","overhead_clip"],["三連突き","skill_clip"],["シールドバッシュ","bash_clip"],["スキル発動１","cast_1_clip"],["スキル発動２","cast_2_clip"],["防御","guard_clip"]],
	"greatsword": [["横薙ぎ","slash_clip"],["振り下ろし","overhead_clip"],["三段突き","thrust_clip"],["回転斬り","skill_clip"],["スキル発動１","cast_1_clip"],["スキル発動２","cast_2_clip"],["スキル発動３","cast_3_clip"],["防御","guard_clip"]],
	"katana": [["抜刀横薙ぎ","slash_clip"],["袈裟斬り","overhead_clip"],["燕返し","skill_clip"],["スキル発動１","cast_1_clip"],["スキル発動２","cast_2_clip"],["防御","guard_clip"]],
	"dual_daggers": [["右横薙ぎ","slash_clip"],["左横薙ぎ","alt_slash_clip"],["四段突き","overhead_clip"],["回転斬り","skill_clip"],["スキル発動１","cast_1_clip"],["スキル発動２","cast_2_clip"],["十字防御","guard_clip"]],
	"bow": [["射撃","slash_clip"],["曲射","overhead_clip"],["スキル発動１","cast_1_clip"],["スキル発動２","cast_2_clip"],["防御","guard_clip"]],
	"staff": [["星光弾","slash_clip"],["月の波紋","overhead_clip"],["スキル発動１","cast_1_clip"],["スキル発動２","cast_2_clip"]],
	"spear": [["通常攻撃","slash_clip"],["３段突き","overhead_clip"],["６段突き","skill_clip"],["ジャンプ","jump_clip"],["スキル発動１","cast_1_clip"],["スキル発動２","cast_2_clip"],["スキル発動３","cast_3_clip"],["防御","guard_clip"]],
	# The greatsword's for now (mini_axe.gd).
	"greataxe": [["横薙ぎ","slash_clip"],["振り下ろし","overhead_clip"],["三段突き","thrust_clip"],["回転斬り","skill_clip"],["スキル発動１","cast_1_clip"],["スキル発動２","cast_2_clip"],["スキル発動３","cast_3_clip"],["防御","guard_clip"]],
	"fists": [["通常攻撃","slash_clip"],["コンボ","overhead_clip"],["６連撃","skill_clip"],["スキル発動１","cast_1_clip"],["スキル発動２","cast_2_clip"],["防御","guard_clip"]],
	"rifle": [["通常射撃","slash_clip"],["三連射撃","overhead_clip"],["渾身の射撃","skill_clip"],["突き","thrust_clip"],["スキル発動１","cast_1_clip"],["スキル発動２","cast_2_clip"]],
}


static func attacks(loadout: String, mini := false) -> Array:
	if mini and MINI_ATTACKS.has(loadout): return MINI_ATTACKS[loadout]
	return ATTACKS.get(loadout, [])


## The loadout's own stance, walk and run in place of the body's (SwordCombat idle_clip / walk_clip / run_clip).
static func clip(equipment: RefCounted, id: String) -> String:
	if equipment == null or equipment.idle_clip.is_empty(): return id
	return {"idle": equipment.idle_clip, "walk": equipment.walk_clip, "run": equipment.run_clip}.get(id, id)


## Arms a standard character (PreviewCharacter in the tree) and returns its SwordCombat, null when it stays unarmed.
## The clips, sockets and modifiers stay on the rig: another loadout goes on a fresh character.
static func equip(character: Node3D, loadout: String, sheathed: bool) -> RefCounted:
	character.held = ""
	if loadout in ["", "none"]: return null
	character.set_meta("loadout", loadout)
	character.set_meta("sheathed", sheathed)
	var equipment := SwordCombat.new()
	if not equipment.install(character, character.animation_player): return null
	character.held = "" if equipment.stowed else loadout
	return equipment
