class_name SkillDatabase
extends Node

const SpellBook := preload("res://scripts/magic/spell_book.gd")
const SPELL_ELEMENTS := {"fire": BattleUnit.ElementType.FIRE, "ice": BattleUnit.ElementType.ICE, "thunder": BattleUnit.ElementType.THUNDER,
	"earth": BattleUnit.ElementType.EARTH, "water": BattleUnit.ElementType.WATER, "wind": BattleUnit.ElementType.WIND, "light": BattleUnit.ElementType.LIGHT, "dark": BattleUnit.ElementType.DARK, "heal": BattleUnit.ElementType.LIGHT}

var skills: Dictionary = {}
## Tells a unit's weapon: a staff brings the SpellBook's spells, a bow its magic arrows; null for battles without equipment.
var equipment_database: EquipmentDatabase

func _ready() -> void:
	_register_builtins()
	GameDataLoader.load_skills(skills)

func _register_builtins() -> void:
	_register(SkillData.create("power_slash", "強斬り", SkillData.SkillType.ATTACK, SkillData.TargetType.ENEMY, SkillData.RangeType.MELEE, BattleUnit.ElementType.NONE, 5, 12, -5, 1, 1, 0, false))
	_register(SkillData.create("earth_break", "アースブレイク", SkillData.SkillType.ATTACK, SkillData.TargetType.ENEMY, SkillData.RangeType.MAGIC, BattleUnit.ElementType.EARTH, 10, 18, -10, 1, 2, 1, false))
	_register(SkillData.create("aqua_edge", "アクアエッジ", SkillData.SkillType.ATTACK, SkillData.TargetType.ENEMY, SkillData.RangeType.MAGIC, BattleUnit.ElementType.WATER, 8, 14, 0, 1, 2, 0, false))
	_register(SkillData.create("healing_water", "癒しの水", SkillData.SkillType.HEAL, SkillData.TargetType.ALLY, SkillData.RangeType.MAGIC, BattleUnit.ElementType.WATER, 8, 25, 0, 1, 3, 0, false))
	_register(SkillData.create("aimed_shot", "狙い撃ち", SkillData.SkillType.ATTACK, SkillData.TargetType.ENEMY, SkillData.RangeType.RANGED, BattleUnit.ElementType.NONE, 5, 8, 15, 2, 4))
	_register(SkillData.create("piercing_arrow", "貫通矢", SkillData.SkillType.ATTACK, SkillData.TargetType.ENEMY, SkillData.RangeType.RANGED, BattleUnit.ElementType.WIND, 9, 10, -5, 2, 4))
	_register(SkillData.create("heavy_attack", "強打", SkillData.SkillType.ATTACK, SkillData.TargetType.ENEMY, SkillData.RangeType.MELEE, BattleUnit.ElementType.NONE, 4, 10, -5, 1, 1, 0, false))
	_register(SkillData.create("guard_stance", "ガードスタンス", SkillData.SkillType.BUFF, SkillData.TargetType.SELF, SkillData.RangeType.MAGIC, BattleUnit.ElementType.NONE, 6, 0, 0, 0, 0, 0, false))
	for spell in SpellBook.all(): _register(_spell_skill(spell))
	_configure_builtin_scaling()

func _spell_skill(spell: Dictionary) -> SkillData:
	var heals := SpellBook.heals(spell)
	var skill := SkillData.create(spell.id, spell.name, SkillData.SkillType.HEAL if heals else SkillData.SkillType.ATTACK,
		SkillData.TargetType.ALLY if heals else SkillData.TargetType.ENEMY, SkillData.RangeType.MAGIC, SPELL_ELEMENTS[spell.element],
		spell.ap, spell.skill_power, 0, 0 if heals or SpellBook.is_centered(spell) else 1, spell.range, spell.radius, false)
	skill.scaling_type = SkillData.ScalingType.HEALING if heals else SkillData.ScalingType.MAGICAL
	return skill

func _register(skill: SkillData) -> void: skills[skill.skill_id] = skill
func _configure_builtin_scaling() -> void:
	_set_scaling("earth_break", SkillData.ScalingType.MAGICAL)
	_set_scaling("aqua_edge", SkillData.ScalingType.MAGICAL)
	_set_scaling("healing_water", SkillData.ScalingType.HEALING)
	_set_scaling("guard_stance", SkillData.ScalingType.FIXED)
func _set_scaling(id: String, scaling: SkillData.ScalingType) -> void:
	var skill := get_skill(id)
	if skill: skill.scaling_type = scaling
func get_skill(id: String) -> SkillData: return skills.get(id)
func get_skills_for_unit(unit: BattleUnit) -> Array[SkillData]:
	var result: Array[SkillData] = []
	for id in unit.equipped_skill_ids:
		var skill := get_skill(id)
		if skill and skill.skill_type != SkillData.SkillType.PASSIVE: result.append(skill)
	# A staff brings its spells, a bow its arrows, on top of the equipped skills, taking none of their slots.
	var weapon := equipment_database.get_weapon(unit.equipped_weapon_id) if equipment_database else null
	var loadout := ""
	if weapon: loadout = {WeaponData.WeaponType.STAFF: "staff", WeaponData.WeaponType.BOW: "bow"}.get(weapon.weapon_type, "")
	# Enemy archers keep to their own skills.
	if loadout == "bow" and unit.team == "enemy": loadout = ""
	for spell in SpellBook.of_loadout(loadout):
		var spell_skill := get_skill(spell.id)
		if spell_skill and spell_skill not in result: result.append(spell_skill)
	return result

func get_passives_for_unit(unit: BattleUnit) -> Array[SkillData]:
	var result: Array[SkillData] = []
	for id: String in unit.equipped_passive_skill_ids:
		var skill := get_skill(id)
		if skill and skill.skill_type == SkillData.SkillType.PASSIVE and not skill in result:
			result.append(skill)
	return result
