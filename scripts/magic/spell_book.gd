extends RefCounted
## The staff's spells and the bow's magic arrows: the one place their names, costs, reach and element colors are kept. The field
## (world.gd), the SRPG battle (srpg_battle.gd), the tactics battle (SkillDatabase) and the effects
## (magic_fx.gd) all read them from here.
## range / radius: grid steps from the caster to the target cell, and from it to the cells struck (0: only it).
## mp / power: the SRPG battle's cost and its multiplier on the caster's attack (heals: HP restored).
## ap / skill_power: the tactics battle's (SkillData).
## arrows: how many a magic arrow looses at once (absent for the staff's). They share out the foes within the radius,
## nearest first, and all go for one that stands alone; power is what each of them deals.
## zone: a domain of the element (magic_zone.gd), "self" round the caster or "placed" round an orb set down at the target.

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
	{"id": "wind", "name": "ウィンド", "element": "wind", "range": 5, "radius": 0, "mp": 6, "power": 1.5, "ap": 6, "skill_power": 16},
	{"id": "wind_area", "name": "ウィンド範囲魔法", "element": "wind", "range": 4, "radius": 1, "mp": 14, "power": 1.2, "ap": 12, "skill_power": 14},
	{"id": "holy", "name": "ホーリー", "element": "light", "range": 5, "radius": 0, "mp": 6, "power": 1.5, "ap": 6, "skill_power": 16},
	{"id": "holy_area", "name": "ホーリー範囲魔法", "element": "light", "range": 4, "radius": 1, "mp": 14, "power": 1.2, "ap": 12, "skill_power": 14},
	{"id": "dark", "name": "ダーク", "element": "dark", "range": 5, "radius": 0, "mp": 6, "power": 1.5, "ap": 6, "skill_power": 16},
	{"id": "dark_area", "name": "ダーク範囲魔法", "element": "dark", "range": 4, "radius": 1, "mp": 14, "power": 1.2, "ap": 12, "skill_power": 14},
	{"id": "cure", "name": "ケアル", "element": "heal", "range": 4, "radius": 0, "mp": 6, "power": 90.0, "ap": 6, "skill_power": 25, "heal": true},
	{"id": "cure_area", "name": "範囲ケアル", "element": "heal", "range": 3, "radius": 1, "mp": 14, "power": 70.0, "ap": 12, "skill_power": 20, "heal": true},
]
## Magic that strengthens an ally or weakens a foe (magic_support.gd has the effects). `support` is "buff" or "debuff",
## `status` the value of docs/status.md it bears on. Only cast by id so far: the battles know no lasting states yet, so it
## is in no weapon's list and not in all().
const SUPPORT: Array[Dictionary] = [
	{"id": "protes", "name": "プロテス", "support": "buff", "status": "defense", "element": "light", "range": 4, "radius": 0, "mp": 8, "ap": 6, "glyph": "盾", "glow": Color("#3f9bff")},
	{"id": "shell", "name": "シェル", "support": "buff", "status": "magic_defense", "element": "light", "range": 4, "radius": 0, "mp": 8, "ap": 6, "glyph": "殻", "glow": Color("#8a6bff")},
	{"id": "haste", "name": "ヘイスト", "support": "buff", "status": "speed", "element": "wind", "range": 4, "radius": 0, "mp": 10, "ap": 8, "glyph": "速", "glow": Color("#ff7426")},
	{"id": "madrigal", "name": "マドリガル", "support": "buff", "status": "hit_rate", "element": "light", "range": 4, "radius": 0, "mp": 8, "ap": 6, "glyph": "的", "glow": Color("#ffc02e")},
	{"id": "minuet", "name": "メヌエット", "support": "buff", "status": "attack", "element": "light", "range": 4, "radius": 0, "mp": 8, "ap": 6, "glyph": "剣", "glow": Color("#ff3048")},
	{"id": "acumen", "name": "アキュメン", "support": "buff", "status": "magic_attack", "element": "light", "range": 4, "radius": 0, "mp": 8, "ap": 6, "glyph": "智", "glow": Color("#5a5cff")},
	{"id": "regen", "name": "リジェネ", "support": "buff", "status": "regen", "element": "heal", "range": 4, "radius": 0, "mp": 8, "ap": 6, "glyph": "癒", "glow": Color("#4fd66a")},
	{"id": "mazurka", "name": "マズルカ", "support": "buff", "status": "move", "element": "wind", "range": 4, "radius": 0, "mp": 8, "ap": 6, "glyph": "翼", "glow": Color("#22cfc4")},
	{"id": "slow", "name": "スロウ", "support": "debuff", "status": "speed", "element": "earth", "range": 4, "radius": 0, "mp": 8, "ap": 6, "glyph": "遅", "glow": Color("#c08a3c")},
	{"id": "paralyze", "name": "パライズ", "support": "debuff", "status": "paralysis", "element": "thunder", "range": 4, "radius": 0, "mp": 10, "ap": 8, "glyph": "痺", "glow": Color("#ffd522")},
	{"id": "poison", "name": "ポイズン", "support": "debuff", "status": "poison", "element": "water", "range": 4, "radius": 0, "mp": 6, "ap": 5, "glyph": "毒", "glow": Color("#86c81e")},
	{"id": "gravity", "name": "グラビティ", "support": "debuff", "status": "move", "element": "dark", "range": 4, "radius": 0, "mp": 10, "ap": 8, "glyph": "重", "glow": Color("#5b2bd8")},
	{"id": "blind", "name": "ブライン", "support": "debuff", "status": "hit_rate", "element": "dark", "range": 4, "radius": 0, "mp": 6, "ap": 5, "glyph": "盲", "glow": Color("#6d3f9e")},
	{"id": "fade", "name": "フェイド", "support": "debuff", "status": "magic_attack", "element": "ice", "range": 4, "radius": 0, "mp": 8, "ap": 6, "glyph": "褪", "glow": Color("#7f9fd0")},
]
## The magic arrow of every element but healing, and its three volleys.
const ARROW_NAMES := {"fire": "ファイアアロー", "ice": "アイスアロー", "thunder": "サンダーアロー", "earth": "ストーンアロー",
	"water": "ウォーターアロー", "wind": "ウィンドアロー", "light": "ホーリーアロー", "dark": "ダークアロー"}
const VOLLEYS: Array[Dictionary] = [
	{"arrows": 1, "range": 6, "radius": 0, "mp": 4, "power": 1.3, "ap": 5, "skill_power": 14},
	{"arrows": 3, "range": 6, "radius": 1, "mp": 9, "power": 0.6, "ap": 9, "skill_power": 12},
	{"arrows": 7, "range": 6, "radius": 2, "mp": 18, "power": 0.42, "ap": 15, "skill_power": 12},
]
## The domains of every element, healing too: the one round the caster (陣) and the one round an orb set down (宝珠).
const ZONE_NAMES := {"fire": "炎", "ice": "氷", "thunder": "雷", "earth": "大地", "water": "水", "wind": "風", "light": "光", "dark": "闇", "heal": "癒し"}
const ZONES: Array[Dictionary] = [
	{"zone": "self", "range": 0, "radius": 2, "mp": 16, "power": 1.0, "ap": 14, "skill_power": 12},
	{"zone": "placed", "range": 4, "radius": 2, "mp": 32, "power": 1.0, "ap": 11, "skill_power": 12},
]
const ZONE_HEALS := {"self": {"power": 60.0, "skill_power": 18, "heal": true}, "placed": {"power": 60.0, "skill_power": 18, "heal": true}}
## Per element: the menu glyph and the color of its buttons and of the staff casting it (magic_fx.gd has the effects').
const ELEMENTS := {
	"fire": {"glyph": "火", "glow": Color("#ff4a12")},
	"ice": {"glyph": "氷", "glow": Color("#35d3ff")},
	"thunder": {"glyph": "雷", "glow": Color("#ffc400")},
	"earth": {"glyph": "土", "glow": Color("#8f5a1e")},
	"water": {"glyph": "水", "glow": Color("#1f62ff")},
	"wind": {"glyph": "風", "glow": Color("#19c8a8")},
	"light": {"glyph": "光", "glow": Color("#ffd873")},
	"dark": {"glyph": "闇", "glow": Color("#8a35e6")},
	"heal": {"glyph": "癒", "glow": Color("#2fe070")},
}


static var _arrows: Array[Dictionary] = []
static var _staff: Array[Dictionary] = []

## The staff's list: each element's single and area spell, then its two domains.
static func staff() -> Array[Dictionary]:
	if _staff.is_empty():
		for index in range(0, SPELLS.size(), 2):
			var element: String = SPELLS[index].element
			_staff.append(SPELLS[index])
			_staff.append(SPELLS[index + 1])
			for kind in ZONES:
				var placed: bool = kind.zone == "placed"
				var spell := {"id": element + ("_orb" if placed else "_field"), "element": element, "name": ZONE_NAMES[element] + ("の宝珠" if placed else "の陣")}
				spell.merge(kind)
				if element == "heal": spell.merge(ZONE_HEALS[kind.zone], true)
				_staff.append(spell)
	return _staff

## The bow's list: each element's single arrow, its three and its seven.
static func arrows() -> Array[Dictionary]:
	if _arrows.is_empty():
		for element: String in ARROW_NAMES:
			for volley in VOLLEYS:
				var spell := {"id": "%s_arrow_%d" % [element, volley.arrows], "element": element,
					"name": ARROW_NAMES[element] + ("" if volley.arrows == 1 else " ×%d" % volley.arrows)}
				spell.merge(volley)
				_arrows.append(spell)
	return _arrows

static func all() -> Array[Dictionary]:
	return staff() + arrows()

## What a weapon (a SwordCombat loadout) lets its bearer cast.
static func of_loadout(loadout: String) -> Array[Dictionary]:
	match loadout:
		"staff": return staff()
		"bow": return arrows()
	return []

## How many columns a list is laid out in: an element's single, area, 陣 and 宝珠 side by side, or the three volleys.
static func columns(spells: Array) -> int:
	return VOLLEYS.size() if not spells.is_empty() and is_arrow(spells[0]) else 2 + ZONES.size()

static func find(id: String) -> Dictionary:
	for spell in all() + SUPPORT:
		if spell.id == id: return spell
	return {}

static func is_arrow(spell: Dictionary) -> bool:
	return spell.has("arrows")

static func is_zone(spell: Dictionary) -> bool:
	return spell.has("zone")

static func is_support(spell: Dictionary) -> bool:
	return spell.has("support")

## Whether it opens round the caster and is not aimed.
static func is_centered(spell: Dictionary) -> bool:
	return spell.get("zone", "") == "self"

## How many of a volley's arrows strike target `index` of `count`; 1 for any other spell.
static func hits(spell: Dictionary, index: int, count: int) -> int:
	if not is_arrow(spell): return 1
	return spell.arrows / count + (1 if index < spell.arrows % count else 0)

static func heals(spell: Dictionary) -> bool:
	return spell.get("heal", false)

static func glow(spell: Dictionary) -> Color:
	return spell.get("glow", ELEMENTS[spell.element].glow)

static func glyph(spell: Dictionary) -> String:
	return spell.get("glyph", ELEMENTS[spell.element].glyph)

static func cheapest(spells: Array) -> int:
	return spells.map(func(spell: Dictionary) -> int: return spell.mp).min()
