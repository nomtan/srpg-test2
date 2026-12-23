extends RefCounted
## The staff's spells: the one place their names, costs, reach and element colors are kept. The field
## (world.gd), the SRPG battle (srpg_battle.gd), the tactics battle (SkillDatabase) and the effects
## (magic_fx.gd) all read them from here.
## range / radius: grid steps from the caster to the target cell, and from it to the cells struck (0: only it).
## mp / power: the SRPG battle's cost and its multiplier on the caster's attack (heals: HP restored).
## ap / skill_power: the tactics battle's (SkillData).

const LOADOUT := "staff"
const SPELLS: Array[Dictionary] = [
	{"id": "fireball", "name": "ファイアボール", "element": "fire", "range": 5, "radius": 0, "mp": 6, "power": 1.5, "ap": 6, "skill_power": 16},
	{"id": "fire_area", "name": "ファイア範囲魔法", "element": "fire", "range": 4, "radius": 1, "mp": 14, "power": 1.2, "ap": 12, "skill_power": 14},
	{"id": "blizzard", "name": "ブリザード", "element": "ice", "range": 5, "radius": 0, "mp": 6, "power": 1.5, "ap": 6, "skill_power": 16},
	{"id": "blizzard_area", "name": "ブリザード範囲魔法", "element": "ice", "range": 4, "radius": 1, "mp": 14, "power": 1.2, "ap": 12, "skill_power": 14},
	{"id": "thunder", "name": "サンダー", "element": "thunder", "range": 5, "radius": 0, "mp": 6, "power": 1.5, "ap": 6, "skill_power": 16},
	{"id": "thunder_area", "name": "サンダー範囲魔法", "element": "thunder", "range": 4, "radius": 1, "mp": 14, "power": 1.2, "ap": 12, "skill_power": 14},
	{"id": "stone", "name": "ストーン", "element": "earth", "range": 5, "radius": 0, "mp": 6, "power": 1.5, "ap": 6, "skill_power": 16},
	{"id": "stone_area", "name": "ストーン範囲魔法", "element": "earth", "range": 4, "radius": 1, "mp": 14, "power": 1.2, "ap": 12, "skill_power": 14},
	{"id": "water", "name": "ウォーター", "element": "water", "range": 5, "radius": 0, "mp": 6, "power": 1.5, "ap": 6, "skill_power": 16},
	{"id": "water_area", "name": "ウォーター範囲魔法", "element": "water", "range": 4, "radius": 1, "mp": 14, "power": 1.2, "ap": 12, "skill_power": 14},
	{"id": "holy", "name": "ホーリー", "element": "light", "range": 5, "radius": 0, "mp": 6, "power": 1.5, "ap": 6, "skill_power": 16},
	{"id": "holy_area", "name": "ホーリー範囲魔法", "element": "light", "range": 4, "radius": 1, "mp": 14, "power": 1.2, "ap": 12, "skill_power": 14},
	{"id": "dark", "name": "ダーク", "element": "dark", "range": 5, "radius": 0, "mp": 6, "power": 1.5, "ap": 6, "skill_power": 16},
	{"id": "dark_area", "name": "ダーク範囲魔法", "element": "dark", "range": 4, "radius": 1, "mp": 14, "power": 1.2, "ap": 12, "skill_power": 14},
	{"id": "cure", "name": "ケアル", "element": "heal", "range": 4, "radius": 0, "mp": 6, "power": 90.0, "ap": 6, "skill_power": 25, "heal": true},
	{"id": "cure_area", "name": "範囲ケアル", "element": "heal", "range": 3, "radius": 1, "mp": 14, "power": 70.0, "ap": 12, "skill_power": 20, "heal": true},
]
## Per element: the menu glyph and the color of its buttons and of the staff casting it (magic_fx.gd has the effects').
const ELEMENTS := {
	"fire": {"glyph": "火", "glow": Color("#ff4a12")},
	"ice": {"glyph": "氷", "glow": Color("#35d3ff")},
	"thunder": {"glyph": "雷", "glow": Color("#ffc400")},
	"earth": {"glyph": "土", "glow": Color("#8f5a1e")},
	"water": {"glyph": "水", "glow": Color("#1f62ff")},
	"light": {"glyph": "光", "glow": Color("#ffd873")},
	"dark": {"glyph": "闇", "glow": Color("#8a35e6")},
	"heal": {"glyph": "癒", "glow": Color("#2fe070")},
}


static func find(id: String) -> Dictionary:
	for spell in SPELLS:
		if spell.id == id: return spell
	return {}

static func heals(spell: Dictionary) -> bool:
	return spell.get("heal", false)

static func glow(spell: Dictionary) -> Color:
	return ELEMENTS[spell.element].glow

static func glyph(spell: Dictionary) -> String:
	return ELEMENTS[spell.element].glyph

static func cheapest() -> int:
	return SPELLS.map(func(spell: Dictionary) -> int: return spell.mp).min()
