extends Node
## SRPG battle on the open field (SRPG mode, F4): the explorer and the sparring partner against the
## field enemies, on the world's tactical cells. No sides taking turns: every unit's AP fills up by its speed, and whoever
## has AP_FULL first acts, the AP of all standing still meanwhile. Its turn costs AP by what it did (AP_COST), so a unit that
## only waited is back sooner. An ally picks commands from the menu (移動 / 攻撃 / スキル / アイテム / 待機), moving once and
## acting once; with a staff in hand スキル is 魔法, a list of the SpellBook's spells aimed at a cell within their range (blue)
## and striking those in red. While a range shows, the cursor keeps to its cells, and whoever the blow or spell would reach
## from there stands in a focus ring (red for foes, green for friends). An enemy walks toward the nearest ally and strikes when it ends beside one; a boss with
## AREA_ATTACKS announces one of them instead: its cells stay marked in orange, and after so many turns of anyone else's it
## falls on whoever stands there then. Every unit's portrait
## is shot from the field at the start. Stats are placeholders until units carry real data.
## Leaving SRPG mode (finish) puts every unit back as it stood before the battle.

## Every frame, and once more as the battle leaves the tree: what waits for it then sees `ended` and returns. Closing the
## game with a function still waiting for SceneTree.process_frame (or a tween's finished) crashes Godot as it exits.
signal frame

## How fast (rad/s) a held key or full stick turns the camera.
const TURN_SPEED := 2.0
const Hud = preload("res://scripts/ui/srpg_hud.gd")
const DamageNumber = preload("res://scripts/effect/damage_number_3d.gd")
const SavedCharacter = preload("res://scripts/character_edit/saved_character.gd")
const SpellBook = preload("res://scripts/magic/spell_book.gd")
const MagicFx = preload("res://scripts/magic/magic_fx.gd")
const AP_FULL := 100.0
## What a turn costs, by how much of moving and acting was done in it.
const AP_COST := [40.0, 70.0, 100.0]
## How many turns ahead the order along the top shows.
const ORDER_SHOWN := 10
## Seconds per tactical cell walked.
const STEP_TIME := 0.4
const SKILL_COST := 12
const SKILL_POWER := 1.6
const POTION_HEAL := 100
const POTIONS := 3
## Bow reach in tactical cells (other weapons strike the cells beside the unit).
const BOW_RANGE := 4
## Placeholder stats: [job, level, hp, mp, power, defense, move, jump (m), speed].
const EXPLORER_STATS := ["剣士 / 戦士", 12, 280, 48, 64, 18, 4, 2, 12]
const ARCHER_JOB := "弓使い / 狩人"
const MAGE_JOB := "魔法使い / 術士"
const MAGE_MP := 90
const PARTNER_STATS := ["見習い / 戦士", 10, 220, 30, 52, 14, 4, 2, 10]
const ENEMY_STATS := {
	"goblin": ["戦士 / ゴブリン", 8, 120, 12, 46, 10, 3, 1, 9],
	"wolf": ["獣 / ウルフ", 9, 150, 0, 50, 8, 5, 2, 14],
	"grimm": ["魔獣 / グリム", 14, 320, 24, 70, 20, 3, 1, 7],
	"skeleton": ["不死 / スケルトン", 11, 180, 0, 58, 12, 3, 1, 8],
	# Rooted: it never moves.
	"zaifer2": ["魔王 / 第２形態", 20, 420, 60, 74, 22, 0, 0, 9],
}
## Blows that strike every foe on their cells, by enemy_id. cells: how far to its left (its right is negative) and ahead,
## in cells from the middle of its own. struck: seconds into the clip the damage falls (zaifer2_fx.gd SWEEPS and FIRE).
## after: how many turns of others pass between its announcement and the blow.
const AREA_ATTACKS := {
	"zaifer2": [
		{"name": "右薙ぎ払い", "clip": "attack", "cells": Rect2i(-8, 0, 8, 8), "power": 1.0, "mp": 0, "struck": 0.97, "after": 3},
		{"name": "左薙ぎ払い", "clip": "attack_left", "cells": Rect2i(0, 0, 8, 8), "power": 1.0, "mp": 0, "struck": 0.97, "after": 3},
		{"name": "ギャリック砲", "clip": "attack_beam", "cells": Rect2i(-2, 0, 4, 18), "power": 1.5, "mp": 20, "struck": 1.57, "after": 5},
	],
}
## What those attacks throw off, shown in battle only.
const AREA_FX := {"zaifer2": "res://scripts/monster_edit/zaifer2_fx.gd"}
## Seconds the view stays on the cells as they are announced and before the blow falls, and how far (m) the view draws back for it at least.
const AREA_WARNING := 1.9
const AREA_LEAD := 0.8
const AREA_VIEW := 38.0
const COMMANDS := [["移動", "➜"], ["攻撃", "⚔"], ["スキル", "✦"], ["アイテム", "⚗"], ["待機", "⌛"]]
const MOVE := 0
const ATTACK := 1
const SKILL := 2
const ITEM := 3
const WAIT := 4
const DIRECTIONS: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
## Seconds a unit with a tail takes to come round onto its cells.
const TURN_TIME := 0.18
const NOWHERE := Vector2i(-100000, -100000)
const PORTRAIT_SIZE := 256

## One unit on the grid: `body` is moved and turned, `visual` carries the clips, name label and
## HP gauge (the explorer's model; the node itself for everyone else). A unit takes the
## `size` x `size` square of tactical cells from `corner`, and with a `tail` one more row of cells
## behind that square, away from `facing` (a grid direction): the tail follows as it walks and turns.
class Unit:
	var body: Node3D
	var visual: Node3D
	var name := ""
	var job := ""
	var level := 1
	var hp := 1
	var max_hp := 1
	var mp := 0
	var max_mp := 0
	var power := 1
	var defense := 0
	var move := 4
	var jump := 2
	var reach := 1
	var element := "無"
	## SpellBook entries it can cast.
	var spells: Array = []
	var enemy := false
	var corner := Vector2i.ZERO
	var size := 1
	var tail := 0
	var facing := Vector2i(0, 1)
	var moved := false
	var acted := false
	var speed := 1
	var ap := 0.0
	## The AREA_ATTACKS entry it has announced: {blow, cells, count (turns of others left)}, or {}.
	var charge := {}
	var portrait: Texture2D
	var start: Transform3D
	## AREA_ATTACKS entries, and the node that draws their effects.
	var areas: Array = []
	var fx: Node3D

	func alive() -> bool:
		return hp > 0

var world: Node3D
var hud: Hud
var units: Array[Unit] = []
var active: Unit
## intro (shooting portraits), menu, spells (the 魔法 list), move, attack, free (cursor roams), busy, enemy, over.
var state := "intro"
## Turns taken so far, by anyone.
var actions := 0
## The active unit's announced blow is falling now.
var releasing := false
var command := MOVE
var cursor := NOWHERE
## The active unit's move: corner -> the corner it is entered from.
var reach := {}
## Attack (or skill) chosen in the menu.
var skill := false
## The spell being aimed ({} for a blow) and the row lit in the 魔法 list.
var spell := {}
var spell_index := 0
var danger := false
## Where the active ally stood before moving, for taking the move back.
var move_from := NOWHERE
var potions := POTIONS
## What the camera looks at: a moving or striking unit's body, else focus_target.
var follow: Node3D
var focus_target := Vector3.ZERO
## How far beside the followed body the camera looks.
var follow_offset := Vector3.ZERO
var ended := false
var occupied_before := {}
var tweens: Array[Tween] = []
var pad := GamepadInput.new()
var mouse_moved := false
var mouse_at := Vector2.ZERO


func begin(field: Node3D) -> void:
	world = field
	occupied_before = world.occupied_cells.duplicate()
	var player: Node3D = world.player
	player.stand_now()
	var stats := EXPLORER_STATS.duplicate()
	var ranged: bool = player.sword_combat != null and player.sword_combat.is_ranged()
	if ranged: stats[0] = ARCHER_JOB
	var spells: Array = player.magic_list()
	if not ranged and not spells.is_empty():
		stats[0] = MAGE_JOB
		stats[3] = MAGE_MP
	var hero := _add_unit(player, player.model, player.model.display_name, stats, false, 1)
	hero.reach = BOW_RANGE if ranged else 1
	hero.spells = spells
	var partner: Node3D = world.sparring_partner
	if partner:
		_add_unit(partner, partner, partner.display_name, PARTNER_STATS, false, 1)
		if partner.animation_player and partner.animation_player.has_animation("walk"):
			partner.animation_player.get_animation("walk").loop_mode = Animation.LOOP_LINEAR
	for enemy: Node3D in world.enemies:
		var unit := _add_unit(enemy, enemy, enemy.display_name, ENEMY_STATS.get(enemy.enemy_id, ENEMY_STATS.goblin), true, enemy.footprint, enemy.footprint_tail)
		if AREA_ATTACKS.has(enemy.enemy_id): _give_areas(unit, enemy)
		enemy.revives = false
		enemy.wake()
	# The explorer may stand anywhere: it takes the nearest free cell, at its middle.
	hero.corner = _free_cell_near(world.world_position_to_tactical_cell(player.position), hero)
	_place(hero)
	focus_target = hero.body.position + Vector3.UP
	await _shoot_portraits()
	if ended: return
	hud = Hud.new()
	hud.name = "SrpgHud"
	add_child(hud)
	hud.command_pressed.connect(_on_command_pressed)
	world._set_grid_debug(true)
	hud.show_banner("BATTLE START")
	_next_turn()

## Puts every unit back as it stood before the battle; the node frees itself once anything
## still running has had time to notice.
func finish() -> void:
	ended = true
	for tween in tweens:
		if tween.is_valid(): tween.kill()
	if hud: hud.queue_free()
	for unit in units:
		if unit.fx: unit.fx.queue_free()
		unit.body.visible = true
		if unit.enemy:
			unit.visual.revives = true
			if unit.visual.is_dead(): unit.visual.revive()
			else:
				unit.body.transform = unit.start
				unit.visual.play_animation("idle")
		else:
			unit.body.transform = unit.start
			if unit.body != world.player: unit.visual.play_animation("idle")
	world.player.walking = false
	world.player.locomotion_speed = 0.0
	world.player.cancel_attack()
	world.occupied_cells = occupied_before
	get_tree().create_timer(3.0).timeout.connect(queue_free)

func _give_areas(unit: Unit, enemy: Node3D) -> void:
	unit.areas = AREA_ATTACKS[enemy.enemy_id]
	unit.facing = enemy.stands
	unit.fx = load(AREA_FX[enemy.enemy_id]).new()
	unit.fx.name = "BattleFx"
	enemy.get_node("Model").add_child(unit.fx)
	# It steps through the clips to read them.
	unit.fx.setup(enemy, enemy.enemy_id)
	enemy.play_animation("idle", 0.0)

func _add_unit(body: Node3D, visual: Node3D, unit_name: String, stats: Array, enemy: bool, size: int, tail := 0) -> Unit:
	var unit := Unit.new()
	unit.body = body
	unit.visual = visual
	unit.name = unit_name
	unit.job = stats[0]
	unit.level = stats[1]
	unit.max_hp = stats[2]
	unit.hp = unit.max_hp
	unit.max_mp = stats[3]
	unit.mp = unit.max_mp
	unit.power = stats[4]
	unit.defense = stats[5]
	unit.move = stats[6]
	unit.jump = stats[7]
	unit.speed = stats[8]
	unit.enemy = enemy
	unit.size = size
	unit.start = body.transform
	var span := _span()
	if tail > 0:
		unit.tail = tail
		unit.facing = visual.stands
		body.rotation.y = atan2(unit.facing.x, unit.facing.y)
	var area := _area(unit)
	unit.corner = Vector2i(roundi(body.position.x / span - area.size.x * 0.5), roundi(body.position.z / span - area.size.y * 0.5)) - area.position
	units.append(unit)
	return unit


# --- Grid -----------------------------------------------------------------------

func _span() -> float:
	return world.CELL_SIZE * world.TACTICAL_SPAN

## The ground point in the middle of a `size` square of cells from `corner`.
func _block_center(corner: Vector2i, size: int) -> Vector3:
	var at := (Vector2(corner) + Vector2.ONE * size * 0.5) * _span()
	return Vector3(at.x, world._surface(at.x, at.y) + 0.05, at.y)

## The cells `unit` takes up, or would with its square on `corner` and facing `facing`.
func _area(unit: Unit, corner := unit.corner, facing := unit.facing) -> Rect2i:
	return Rect2i(corner - facing.max(Vector2i.ZERO) * unit.tail, Vector2i.ONE * unit.size + facing.abs() * unit.tail)

func _area_center(area: Rect2i) -> Vector3:
	var at := (Vector2(area.position) + Vector2(area.size) * 0.5) * _span()
	return Vector3(at.x, world._surface(at.x, at.y) + 0.05, at.y)

func _area_cells(area: Rect2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for z in area.size.y:
		for x in area.size.x:
			cells.append(area.position + Vector2i(x, z))
	return cells

func _place(unit: Unit) -> void:
	unit.body.position = _area_center(_area(unit))

func _cells(corner: Vector2i, size: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for z in size:
		for x in size:
			cells.append(corner + Vector2i(x, z))
	return cells

## Grid steps between two squares of cells (0 when they overlap, 1 when side by side).
func _distance(a: Vector2i, a_size: int, b: Vector2i, b_size: int) -> int:
	return _gap(Rect2i(a, Vector2i.ONE * a_size), Rect2i(b, Vector2i.ONE * b_size))

## The same between any two blocks of cells.
func _gap(a: Rect2i, b: Rect2i) -> int:
	var gap_x := maxi(maxi(b.position.x - (a.end.x - 1), a.position.x - (b.end.x - 1)), 0)
	var gap_z := maxi(maxi(b.position.y - (a.end.y - 1), a.position.y - (b.end.y - 1)), 0)
	return gap_x + gap_z

## The living unit on `cell`, other than `except`.
func _occupant(cell: Vector2i, except: Unit = null) -> Unit:
	for unit in units:
		if unit != except and unit.alive() and _area(unit).has_point(cell):
			return unit
	return null

func _height(corner: Vector2i, size: int) -> float:
	var at := _block_center(corner, size)
	return world.get_logical_height(at.x, at.z)

## Whether `unit` can step from `from` to `to`: every cell walkable, no foe in the way and a
## height change within its jump. Friends may be passed through. A tail comes over the cells just left.
func _can_enter(unit: Unit, from: Vector2i, to: Vector2i) -> bool:
	for cell in _cells(to, unit.size):
		var at: Vector3 = world.tactical_cell_to_world_position(cell)
		if not world.is_walkable_at(at.x, at.z): return false
		var other := _occupant(cell, unit)
		if other and other.enemy != unit.enemy: return false
	return absf(_height(to, unit.size) - _height(from, unit.size)) <= unit.jump

## Whether `unit` can stop with its corner on `corner`, facing `facing`.
func _free_for(unit: Unit, corner: Vector2i, facing := unit.facing) -> bool:
	for cell in _area_cells(_area(unit, corner, facing)):
		if _occupant(cell, unit): return false
	return true

## Every corner `unit` can walk to this turn, each mapped to the corner it is entered from.
func _reachable(unit: Unit) -> Dictionary:
	var came := {unit.corner: unit.corner}
	var steps := {unit.corner: 0}
	var frontier: Array[Vector2i] = [unit.corner]
	while not frontier.is_empty():
		var at: Vector2i = frontier.pop_front()
		if steps[at] == unit.move: continue
		for direction in DIRECTIONS:
			var next := at + direction
			if steps.has(next) or not _can_enter(unit, at, next): continue
			steps[next] = steps[at] + 1
			came[next] = at
			frontier.append(next)
	return came

## Which way `unit` faces having walked to `corner`: along its last step.
func _facing_at(unit: Unit, came: Dictionary, corner: Vector2i) -> Vector2i:
	return unit.facing if came[corner] == corner else corner - came[corner]

func _path(came: Dictionary, to: Vector2i) -> Array[Vector2i]:
	var path: Array[Vector2i] = [to]
	while came[path[0]] != path[0]:
		path.push_front(came[path[0]])
	return path

## The cells a move of `unit` may end on (whole squares for big units), keyed by cell.
func _move_cells(unit: Unit, came: Dictionary) -> Dictionary:
	var cells := {}
	for corner: Vector2i in came:
		var facing := _facing_at(unit, came, corner)
		if corner == unit.corner or _free_for(unit, corner, facing):
			for cell in _area_cells(_area(unit, corner, facing)): cells[cell] = true
	return cells

## The cells `unit` strikes from `corner`, keyed by cell.
func _attack_cells(unit: Unit, corner: Vector2i, facing := unit.facing) -> Dictionary:
	var cells := {}
	var area := _area(unit, corner, facing)
	for cell in _area_cells(area.grow(unit.reach)):
		var steps := _gap(area, Rect2i(cell, Vector2i.ONE))
		if steps >= 1 and steps <= unit.reach: cells[cell] = true
	return cells

## The cells `blow` (an AREA_ATTACKS entry) of `unit` strikes, keyed by cell; those it stands on itself are left out.
func _blow_cells(unit: Unit, blow: Dictionary) -> Dictionary:
	var cells := {}
	var own := _area(unit)
	var ahead := Vector2(unit.facing)
	var left := Vector2(ahead.y, -ahead.x)
	var middle := Vector2(own.position) + Vector2(own.size) * 0.5
	for cell in _area_cells(Rect2i(blow.cells.position, blow.cells.size)):
		var at := Vector2i((middle + left * (cell.x + 0.5) + ahead * (cell.y + 0.5)).floor())
		if not own.has_point(at): cells[at] = true
	return cells

## The foes of `unit` with a cell of theirs in `cells`.
func _foes_on(unit: Unit, cells: Dictionary) -> Array[Unit]:
	var found: Array[Unit] = []
	for other in units:
		if other.alive() and other.enemy != unit.enemy and _area_cells(_area(other)).any(func(cell: Vector2i) -> bool: return cells.has(cell)):
			found.append(other)
	return found

## The blow of `unit` that does the most now, any of them on a tie; {} when none reaches a foe.
func _best_blow(unit: Unit) -> Dictionary:
	var best := []
	var most := 0.0
	for blow: Dictionary in unit.areas:
		if blow.mp > unit.mp: continue
		var worth: float = _foes_on(unit, _blow_cells(unit, blow)).size() * blow.power
		if worth > most:
			most = worth
			best.clear()
		if worth > 0.0 and worth == most: best.append(blow)
	return best.pick_random() if not best.is_empty() else {}

## The cells `cast` can be aimed at from where `unit` stands; its own only for healing
## and for the domain that opens round it.
func _spell_cells(unit: Unit, cast: Dictionary) -> Dictionary:
	var cells := {}
	for z in range(-cast.range, cast.range + 1):
		for x in range(-cast.range, cast.range + 1):
			var steps := absi(x) + absi(z)
			if steps <= cast.range and (steps > 0 or SpellBook.heals(cast) or SpellBook.is_centered(cast)): cells[unit.corner + Vector2i(x, z)] = true
	return cells

## The cells `cast` strikes when aimed at `cell`.
func _spell_area(cast: Dictionary, cell: Vector2i) -> Dictionary:
	var cells := {}
	for z in range(-cast.radius, cast.radius + 1):
		for x in range(-cast.radius, cast.radius + 1):
			if absi(x) + absi(z) <= cast.radius: cells[cell + Vector2i(x, z)] = true
	return cells

## Whom `cast` would strike (foes) or heal (friends) aimed at `cell`.
func _spell_targets(unit: Unit, cast: Dictionary, cell: Vector2i) -> Array[Unit]:
	var found: Array[Unit] = []
	for other in units:
		if other.alive() and (other.enemy == unit.enemy) == SpellBook.heals(cast) and _gap(Rect2i(cell, Vector2i.ONE), _area(other)) <= cast.radius:
			found.append(other)
	return found

## Whether aiming `cast` at `cell` would do anything: a foe to strike, or a friend with HP to restore.
func _spell_works(unit: Unit, cast: Dictionary, cell: Vector2i) -> bool:
	if not _spell_cells(unit, cast).has(cell): return false
	return _spell_targets(unit, cast, cell).any(func(other: Unit) -> bool: return other.enemy != unit.enemy or other.hp < other.max_hp)

## Where the cursor starts for `cast`: the most hurt friend, or the nearest foe, in range.
func _spell_start(unit: Unit, cast: Dictionary) -> Vector2i:
	var best := unit.corner
	var best_score := INF
	for cell: Vector2i in _spell_cells(unit, cast):
		var other := _occupant(cell)
		if other == null or (other.enemy == unit.enemy) != SpellBook.heals(cast): continue
		var steps := _gap(_area(unit), Rect2i(cell, Vector2i.ONE))
		var score := float(other.hp) / other.max_hp * 100.0 + steps * 0.01 if SpellBook.heals(cast) else float(steps)
		if score < best_score:
			best_score = score
			best = cell
	return best

## Whom `cast` goes for aimed at `cell`: _spell_targets, a volley taking only the nearest its arrows suffice for.
func _spell_struck(unit: Unit, cast: Dictionary, cell: Vector2i) -> Array[Unit]:
	var targets := _spell_targets(unit, cast, cell)
	if SpellBook.is_arrow(cast):
		targets.sort_custom(func(a: Unit, b: Unit) -> bool: return _gap(Rect2i(cell, Vector2i.ONE), _area(a)) < _gap(Rect2i(cell, Vector2i.ONE), _area(b)))
		targets = targets.slice(0, cast.arrows)
	return targets

## The cells the cursor may go to while a range shows, keyed by cell.
func _selectable() -> Dictionary:
	match state:
		"move":
			var cells := {}
			for corner: Vector2i in reach:
				if corner == active.corner or _free_for(active, corner): cells[corner] = true
			return cells
		"attack": return _attack_cells(active, active.corner) if spell.is_empty() else _spell_cells(active, spell)
	return {}

## Whether the cursor may go to `cell`: anywhere while it roams, else within the range that shows.
func _can_point(cell: Vector2i) -> bool:
	return state == "free" or _selectable().has(cell)

## The cell of the range one press of a direction key (grid step `step`) leads to: the next one that way, over any gap, or
## the nearest within 45 degrees of it; the cursor's own when there is none.
func _next_cell(step: Vector2i) -> Vector2i:
	if state == "free": return cursor + step
	var best := cursor
	var best_score := INF
	for cell: Vector2i in _selectable():
		var away := cell - cursor
		var along := away.x * step.x + away.y * step.y
		var aside := absi(away.x * step.y) + absi(away.y * step.x)
		if along <= 0 or aside > along: continue
		var score := along + aside * 2.0
		if score < best_score:
			best_score = score
			best = cell
	return best

## The cell of the range nearest `area`, and of those the nearest `toward` (a ground point).
func _nearest_selectable(area: Rect2i, toward: Vector3) -> Vector2i:
	var best := active.corner
	var best_score := INF
	for cell: Vector2i in _selectable():
		var score := _gap(Rect2i(cell, Vector2i.ONE), area) * 1000.0 + _block_center(cell, 1).distance_to(toward)
		if score < best_score:
			best_score = score
			best = cell
	return best

## Where the cursor starts in the range that shows, `wanted` when it may go there: else on the cell before the unit.
func _start_cell(wanted: Vector2i) -> Vector2i:
	if _selectable().has(wanted): return wanted
	return _nearest_selectable(_area(active), active.body.position + _front(active) * _span())

## The foe a plain blow aimed at the cursor would strike, or null.
func _aimed() -> Unit:
	if not _can_point(cursor): return null
	var target := _occupant(cursor, active)
	return target if target and target in _targets(active) else null

## Whoever the blow or spell being aimed would reach from the cursor.
func _focused() -> Array[Unit]:
	var found: Array[Unit] = []
	if state != "attack": return found
	if spell.is_empty():
		var target := _aimed()
		if target: found.append(target)
	elif _spell_works(active, spell, cursor):
		found = _spell_struck(active, spell, cursor).filter(func(unit: Unit) -> bool: return unit.enemy != active.enemy or unit.hp < unit.max_hp)
	return found

## Puts a focus ring round all the cells of each unit aimed at, however many it takes up.
func _show_focus() -> void:
	var rings: Array[Vector4] = []
	for unit in _focused():
		var area := _area(unit)
		var middle := (Vector2(area.position) + Vector2(area.size) * 0.5) * _span()
		rings.append(Vector4(middle.x, middle.y, Vector2(area.size).length() * 0.5 * _span(), 1.0 if unit.enemy == active.enemy else 0.0))
	world.set_grid_focus(rings)

## Foes of `unit` within its reach from where it stands.
func _targets(unit: Unit) -> Array[Unit]:
	var found: Array[Unit] = []
	for other in units:
		if other.alive() and other.enemy != unit.enemy:
			var steps := _gap(_area(unit), _area(other))
			if steps >= 1 and steps <= unit.reach: found.append(other)
	return found

## Every cell some enemy could strike on its next turn (or announce a blow on); one with a blow announced does nothing else.
func _danger_cells() -> Dictionary:
	var cells := {}
	for unit in units:
		if not unit.enemy or not unit.alive() or not unit.charge.is_empty(): continue
		var came := _reachable(unit)
		for corner: Vector2i in came:
			var facing := _facing_at(unit, came, corner)
			if corner == unit.corner or _free_for(unit, corner, facing):
				cells.merge(_attack_cells(unit, corner, facing))
		for blow: Dictionary in unit.areas:
			if blow.mp <= unit.mp: cells.merge(_blow_cells(unit, blow))
	return cells

func _free_cell_near(start: Vector2i, unit: Unit) -> Vector2i:
	var seen := {start: true}
	var frontier: Array[Vector2i] = [start]
	while not frontier.is_empty():
		var cell: Vector2i = frontier.pop_front()
		var at: Vector3 = world.tactical_cell_to_world_position(cell)
		if world.is_walkable_at(at.x, at.z) and _free_for(unit, cell): return cell
		if seen.size() > 400: break
		for direction in DIRECTIONS:
			if not seen.has(cell + direction):
				seen[cell + direction] = true
				frontier.append(cell + direction)
	return start

## Paints the grid view, the cells of every announced blow with it.
func _show_cells(center: Vector2i, current: Vector2i, move: Dictionary, attack: Dictionary) -> void:
	var warned := {}
	for unit in units:
		if unit.alive() and not unit.charge.is_empty(): warned.merge(unit.charge.cells)
	world.paint_grid(center, current, move, attack, warned)
	_show_focus()

## Repaints the grid view for the current state: the move range in blue, attack ranges (and
## the danger view) in red, the cursor in yellow.
func _paint() -> void:
	if ended or active == null: return
	var move := {}
	var attack := {}
	match state:
		"menu":
			if command == MOVE and not active.moved: move = _move_cells(active, _reachable(active))
			elif command == SKILL and not active.spells.is_empty(): pass
			elif (command == ATTACK or command == SKILL) and not active.acted: attack = _attack_cells(active, active.corner)
		"move":
			move = _move_cells(active, reach)
		"attack":
			if spell.is_empty(): attack = _attack_cells(active, active.corner)
			else:
				move = _spell_cells(active, spell)
				attack = _spell_area(spell, cursor) if move.has(cursor) else {}
		"spells":
			move = _spell_cells(active, active.spells[spell_index])
	if danger and not active.enemy:
		attack = attack.duplicate()
		attack.merge(_danger_cells())
	var center := cursor if state == "free" else active.corner
	_show_cells(center, active.corner, move, attack)
	world.set_grid_cursor(cursor if state in ["menu", "spells", "move", "attack", "free"] else NOWHERE)


# --- Turn order -----------------------------------------------------------------

## AP `unit`'s turn has cost so far.
func _cost(unit: Unit) -> float:
	return AP_COST[int(unit.moved) + int(unit.acted)]

## Of `ap` (unit -> AP), whose is full first and how long that takes: [unit, time]. The faster one, then the one listed
## first in units, on a tie.
func _first_full(ap: Dictionary) -> Array:
	var best: Unit
	var soonest := INF
	for unit: Unit in ap:
		var time := maxf(0.0, (AP_FULL - ap[unit]) / unit.speed)
		if time < soonest - 0.0001 or (time < soonest + 0.0001 and unit.speed > best.speed):
			best = unit
			soonest = time
	return [best, soonest]

func _fill(ap: Dictionary, time: float) -> void:
	for unit: Unit in ap: ap[unit] = minf(AP_FULL, ap[unit] + unit.speed * time)

## Everyone whose AP is filling: the living without a blow announced.
func _filling() -> Dictionary:
	var ap := {}
	for unit in units:
		if unit.alive() and unit.charge.is_empty(): ap[unit] = unit.ap
	return ap

## The next one to act takes its turn.
func _next_turn() -> void:
	var ap := _filling()
	var first := _first_full(ap)
	if first[0] == null: return
	_fill(ap, first[1])
	for unit: Unit in ap: unit.ap = ap[unit]
	active = first[0]
	active.moved = false
	active.acted = false
	hud.set_actor(active, actions + 1)
	if active.enemy: _run_enemy(active)
	else: _select(active)

## `unit`'s turn is over: it pays for it, and the announced blows of others come one turn nearer.
func _finish_turn(unit: Unit) -> void:
	state = "enemy"
	unit.ap -= _cost(unit)
	actions += 1
	var due: Array[Unit] = []
	for other in units:
		if other == unit or not other.alive() or other.charge.is_empty(): continue
		other.charge.count -= 1
		if other.charge.count <= 0: due.append(other)
	for other in due:
		await _release(other)
		if ended or _check_end(): return
	_next_turn()

## The turns to come, the present one first: {unit, blow}, `blow` the announced attack that falls there ({} for a turn).
## As if everyone both moved and acted: whoever does less comes sooner.
func upcoming(count := ORDER_SHOWN) -> Array:
	var order := []
	var ap := _filling()
	var charges := {}
	for unit in units:
		if unit.alive() and not unit.charge.is_empty(): charges[unit] = unit.charge.count
	var next := active
	if releasing:
		order.append({"unit": active, "blow": active.charge.blow})
		charges.erase(active)
		ap[active] = active.ap
		next = null
	while order.size() < count:
		if next == null:
			var first := _first_full(ap)
			if first[0] == null: break
			next = first[0]
			_fill(ap, first[1])
		order.append({"unit": next, "blow": {}})
		if ap.has(next): ap[next] -= AP_FULL
		for unit: Unit in charges.keys():
			# One announced in this very turn counts from the next.
			if unit == next: continue
			charges[unit] -= 1
			if charges[unit] > 0: continue
			order.append({"unit": unit, "blow": unit.charge.blow})
			charges.erase(unit)
			ap[unit] = unit.ap - (_cost(unit) if unit == active else 0.0)
		next = null
	return order.slice(0, count)


# --- An ally's turn -------------------------------------------------------------

func _select(unit: Unit) -> void:
	active = unit
	move_from = unit.corner
	command = MOVE if not unit.moved else (ATTACK if not unit.acted else WAIT)
	_open_menu()

func _enabled(index: int) -> bool:
	match index:
		MOVE: return not active.moved
		ATTACK: return not active.acted
		SKILL: return not active.acted and active.mp >= (SKILL_COST if active.spells.is_empty() else SpellBook.cheapest(active.spells))
		ITEM: return not active.acted and potions > 0 and active.hp < active.max_hp
	return true

func _open_menu() -> void:
	state = "menu"
	spell = {}
	cursor = active.corner
	focus_target = active.body.position + Vector3.UP
	if not _enabled(command): command = WAIT
	var items := []
	for index in COMMANDS.size():
		var label: String = COMMANDS[index][0]
		if index == SKILL and not active.spells.is_empty(): label = _magic_name()
		if index == ITEM: label += "  ×%d" % potions
		items.append({"label": label, "icon": COMMANDS[index][1], "enabled": _enabled(index)})
	hud.set_commands(items)
	hud.highlight_command(command)
	_place_menu()
	_paint()
	_refresh_hud()

## What the 魔法 command is called: the bow's is マジックアロー.
func _magic_name() -> String:
	return "マジックアロー" if SpellBook.is_arrow(active.spells[0]) else "魔法"

## The 魔法 list: every spell with its MP cost, those beyond the unit's MP grayed out.
func _open_spells() -> void:
	state = "spells"
	spell = {}
	cursor = active.corner
	focus_target = active.body.position + Vector3.UP
	if active.mp < active.spells[spell_index].mp: spell_index = _next_spell(1)
	hud.set_commands(active.spells.map(func(entry: Dictionary) -> Dictionary:
		return {"label": "%s  MP%d" % [entry.name, entry.mp], "icon": SpellBook.glyph(entry), "color": SpellBook.glow(entry), "enabled": active.mp >= entry.mp}), _magic_name(), SpellBook.columns(active.spells))
	hud.highlight_command(spell_index)
	_place_menu()
	_paint()
	_refresh_hud()

## The next spell `step` places on in the list, round and round, that the unit has the MP for.
func _next_spell(step: int) -> int:
	var index := spell_index
	for i in active.spells.size():
		index = posmod(index + step, active.spells.size())
		if active.mp >= active.spells[index].mp: break
	return index

func _place_menu() -> void:
	var camera: Camera3D = world.camera
	var head := active.body.position + Vector3.UP * 1.2
	if camera.is_position_behind(head): return
	hud.show_menu(camera.unproject_position(head) + Vector2(70, -150))

func _decide() -> void:
	match state:
		"menu":
			if not _enabled(command): return
			match command:
				MOVE:
					state = "move"
					reach = _reachable(active)
					hud.hide_menu()
					_paint()
				ATTACK, SKILL:
					if command == SKILL and not active.spells.is_empty():
						_open_spells()
						return
					state = "attack"
					skill = command == SKILL
					var foes := _targets(active)
					# On the cell of the foe's that is in reach; without one, on the cell before the unit.
					_set_cursor(_start_cell(NOWHERE) if foes.is_empty() else _nearest_selectable(_area(foes[0]), active.body.position), true)
					hud.hide_menu()
					_paint()
					_refresh_hud()
				ITEM: _use_potion()
				WAIT: _end_unit()
		"spells":
			if active.mp < active.spells[spell_index].mp: return
			spell = active.spells[spell_index]
			state = "attack"
			hud.hide_menu()
			_set_cursor(_start_cell(_spell_start(active, spell)), true)
		"move":
			if not reach.has(cursor) or (cursor != active.corner and not _free_for(active, cursor)): return
			_move_active(cursor)
		"attack":
			if not spell.is_empty():
				if _spell_works(active, spell, cursor): _cast_active(cursor)
				return
			var target := _aimed()
			if target: _attack_active(target)
		"free":
			var unit := _occupant(cursor)
			if unit == active: _open_menu()

func _cancel() -> void:
	match state:
		"attack" when not spell.is_empty():
			_open_spells()
		"move", "attack", "spells":
			_open_menu()
		"menu":
			if active.moved and not active.acted:
				# Takes the move back.
				active.corner = move_from
				_place(active)
				active.moved = false
				command = MOVE
				_open_menu()
			else:
				state = "free"
				hud.hide_menu()
				_paint()
				_refresh_hud()
		"free":
			_open_menu()

func _move_active(to: Vector2i) -> void:
	state = "busy"
	world.set_grid_cursor(NOWHERE)
	_show_cells(active.corner, active.corner, {}, {})
	if to != active.corner: await _walk(active, _path(reach, to))
	if ended: return
	active.moved = true
	if active.acted: _end_unit()
	else:
		command = ATTACK
		_open_menu()

func _attack_active(target: Unit) -> void:
	state = "busy"
	world.set_grid_cursor(NOWHERE)
	_show_cells(active.corner, active.corner, {}, {})
	await _strike(active, target, skill)
	if ended: return
	_finish_action()

func _cast_active(cell: Vector2i) -> void:
	state = "busy"
	world.set_grid_cursor(NOWHERE)
	_show_cells(active.corner, active.corner, {}, {})
	await _cast(active, spell, cell)
	if ended: return
	spell = {}
	_finish_action()

## After an attack or a spell: the unit moves on to its move, or is done.
func _finish_action() -> void:
	active.acted = true
	if _check_end(): return
	if active.moved: _end_unit()
	else:
		command = MOVE
		_open_menu()

func _use_potion() -> void:
	state = "busy"
	hud.hide_menu()
	potions -= 1
	var healed := mini(POTION_HEAL, active.max_hp - active.hp)
	_heal(active, healed)
	await _wait(0.8)
	if ended: return
	active.acted = true
	if active.moved: _end_unit()
	else:
		command = MOVE
		_open_menu()

func _end_unit() -> void:
	state = "enemy"
	hud.hide_menu()
	world.set_grid_cursor(NOWHERE)
	_paint()
	_finish_turn(active)


# --- An enemy's turn ------------------------------------------------------------

func _run_enemy(unit: Unit) -> void:
	state = "enemy"
	hud.hide_menu()
	world.set_grid_cursor(NOWHERE)
	_refresh_hud()
	await _enemy_act(unit)
	if ended or _check_end(): return
	_finish_turn(unit)

## Announces a blow if one reaches an ally; else walks to the free spot nearest an ally (fewest steps on a tie) and strikes
## the weakest ally beside it.
func _enemy_act(unit: Unit) -> void:
	follow = unit.body
	var blow := _best_blow(unit)
	if not blow.is_empty():
		await _announce(unit, blow)
		return
	var came := _reachable(unit)
	_show_cells(unit.corner, unit.corner, {}, _move_cells(unit, came))
	await _wait(0.6)
	if ended: return
	var best := unit.corner
	var best_score := INF
	for corner: Vector2i in came:
		var facing := _facing_at(unit, came, corner)
		if corner != unit.corner and not _free_for(unit, corner, facing): continue
		var nearest := INF
		for other in units:
			if not other.enemy and other.alive():
				nearest = minf(nearest, _gap(_area(unit, corner, facing), _area(other)))
		var score := nearest * 100.0 + _path(came, corner).size()
		if score < best_score:
			best_score = score
			best = corner
	_show_cells(unit.corner, unit.corner, {}, {})
	if best != unit.corner:
		unit.moved = true
		await _walk(unit, _path(came, best))
	if ended: return
	var target: Unit = null
	for other in _targets(unit):
		if target == null or other.hp < target.hp: target = other
	if target:
		unit.acted = true
		await _strike(unit, target, false)
	follow = null


# --- Actions --------------------------------------------------------------------

func _tween() -> Tween:
	var tween := create_tween()
	tweens = tweens.filter(func(t: Tween) -> bool: return t.is_valid())
	tweens.append(tween)
	return tween

func _wait(seconds: float) -> void:
	while seconds > 0.0 and not ended:
		await frame
		seconds -= get_process_delta_time()

## Turns `unit` so its model looks at `toward`. The explorer turns through world_facing, offset by
## however far its model's front sits from it (a model set up without the roster layout looks
## 90 degrees aside).
func _face(unit: Unit, toward: Vector3) -> void:
	var to := toward - unit.body.position
	to.y = 0.0
	if to.is_zero_approx(): return
	if unit.tail > 0 and _turn(unit, toward): return
	if unit.enemy and unit.visual.rooted: return
	if unit.body == world.player:
		# world_facing is where the explorer turns its model's +X; read off the model itself, which
		# only follows world_facing on the next frame.
		var offset := _front(unit).signed_angle_to(unit.visual.global_basis.x, Vector3.UP)
		world.player.world_facing = to.normalized().rotated(Vector3.UP, offset)
	else: unit.body.rotation.y = atan2(to.x, to.z)

## Turns a unit with a tail along the grid toward `toward`, its cells with it: its square comes to whichever end of
## its cells is nearer. False where the cells it would take are not free.
func _turn(unit: Unit, toward: Vector3) -> bool:
	var to := toward - unit.body.position
	var facing: Vector2i = world._cardinal(Vector2(to.x, to.z))
	if facing == unit.facing:
		unit.body.rotation.y = atan2(facing.x, facing.y)
		return true
	var best := NOWHERE
	var best_away := INF
	for back in unit.tail + 1:
		var corner := unit.corner - unit.facing * back
		var fits := _area_cells(_area(unit, corner, facing)).all(func(cell: Vector2i) -> bool:
			var at: Vector3 = world.tactical_cell_to_world_position(cell)
			return world.is_walkable_at(at.x, at.z) and _occupant(cell, unit) == null)
		var away := _block_center(corner, unit.size).distance_to(toward)
		if fits and away < best_away:
			best = corner
			best_away = away
	if best == NOWHERE: return false
	unit.corner = best
	unit.facing = facing
	unit.body.rotation.y = atan2(facing.x, facing.y)
	_tween().tween_method(_step_along.bind(unit.body, unit.body.position, _area_center(_area(unit))), 0.0, 1.0, TURN_TIME)
	return true

## Where `unit`'s model faces on the ground: every model looks along its Model node's +Z (an edit
## screen's character along its inner model's).
func _front(unit: Unit) -> Vector3:
	var model := marker_model_of(unit)
	var inner: Node3D = model.model if model is SavedCharacter else model.get_node_or_null("Model") as Node3D
	var front := (inner if inner else model).global_basis.z
	front.y = 0.0
	return front.normalized() if not front.is_zero_approx() else Vector3.BACK

## Walks `unit` cell by cell along `path` (corners, starting where it stands).
func _walk(unit: Unit, path: Array[Vector2i]) -> void:
	follow = unit.body
	var explorer: bool = unit.body == world.player
	if not explorer: unit.visual.play_animation("walk")
	for index in range(1, path.size()):
		var from := unit.body.position
		var facing := path[index] - path[index - 1] if unit.tail > 0 else unit.facing
		var to := _area_center(_area(unit, path[index], facing))
		if unit.tail > 0: unit.body.rotation.y = atan2(facing.x, facing.y)
		else: _face(unit, to)
		if explorer:
			world.player.walking = true
			world.player.locomotion_speed = _span() / STEP_TIME
		var way := 0.0
		while way < 1.0:
			await frame
			if ended: return
			way = minf(1.0, way + get_process_delta_time() / STEP_TIME)
			_step_along(way, unit.body, from, to)
		unit.corner = path[index]
		unit.facing = facing
	if explorer:
		world.player.walking = false
		world.player.locomotion_speed = 0.0
	else: unit.visual.play_animation("idle")
	follow = null

func _step_along(t: float, body: Node3D, from: Vector3, to: Vector3) -> void:
	var at := from.lerp(to, t)
	at.y = world._surface(at.x, at.z) + 0.05
	body.position = at

func _clip_length(unit: Unit, clip: String) -> float:
	var player: AnimationPlayer = unit.visual.get("animation_player")
	if player and player.has_animation(clip): return player.get_animation(clip).length
	return 0.8

## One blow from `attacker` to `target`: the attack clip, the damage at its contact moment, the
## target's reaction, then a short pause.
func _strike(attacker: Unit, target: Unit, use_skill: bool) -> void:
	follow = attacker.body
	_face(attacker, target.body.position)
	if use_skill: attacker.mp -= SKILL_COST
	var amount := _damage(attacker, target, use_skill)
	if attacker.body == world.player:
		var player: Node3D = world.player
		var started: bool = player.skill() if use_skill else false
		if not started: started = player.attack(use_skill)
		var impact := [""]
		var on_impact := func(clip: String) -> void: impact[0] = clip
		player.attack_impact.connect(on_impact)
		var waited := 0.0
		while started and impact[0] == "" and player.attacking and waited < 2.5:
			await frame
			if ended: return
			waited += get_process_delta_time()
		player.attack_impact.disconnect(on_impact)
		if not started: await _wait(0.3)
		if ended: return
		_hit(attacker, target, amount)
		if impact[0] != "":
			var struck: Array[Node3D] = [target.body]
			world._show_hits(struck, impact[0])
		waited = 0.0
		while player.attacking and waited < 2.5:
			await frame
			if ended: return
			waited += get_process_delta_time()
	else:
		var clip: String = attacker.visual.attack_toward(target.body.global_position) if attacker.enemy else "attack"
		attacker.visual.play_animation(clip)
		var length := _clip_length(attacker, clip)
		await _wait(length * 0.45)
		if ended: return
		_hit(attacker, target, amount)
		await _wait(length * 0.55)
		if ended: return
		if attacker.alive(): attacker.visual.play_animation("idle")
	await _wait(0.35)
	follow = null

## `unit` announces one of its AREA_ATTACKS: from here on its cells are marked, wherever its foes go, and it does nothing
## else until the blow falls.
func _announce(unit: Unit, blow: Dictionary) -> void:
	var cells := _blow_cells(unit, blow)
	unit.acted = true
	unit.mp -= blow.mp
	unit.charge = {"blow": blow, "cells": cells, "count": blow.after}
	var view := _draw_back(unit, cells)
	hud.show_banner("%s　あと%d行動" % [blow.name, blow.after], Color("#ffb35c"), 0.5)
	_refresh_hud()
	await _wait(AREA_WARNING)
	if not ended: _draw_in(view)

## The blow `unit` announced falls on every foe on its cells now.
func _release(unit: Unit) -> void:
	state = "enemy"
	active = unit
	releasing = true
	var blow: Dictionary = unit.charge.blow
	var cells: Dictionary = unit.charge.cells
	hud.set_actor(unit, actions)
	_refresh_hud()
	var view := _draw_back(unit, cells)
	hud.show_banner(blow.name, Color("#ff9a8a"), 0.3)
	await _wait(AREA_LEAD)
	if ended: return
	unit.visual.play_animation(blow.clip)
	await _wait(blow.struck)
	if ended: return
	for target in _foes_on(unit, cells):
		_hit(unit, target, maxi(1, roundi(_damage(unit, target, false) * blow.power)))
	unit.charge = {}
	releasing = false
	_show_cells(unit.corner, unit.corner, {}, {})
	await _wait(_clip_length(unit, blow.clip) - blow.struck)
	if ended: return
	unit.visual.play_animation("idle")
	await _wait(0.35)
	if not ended: _draw_in(view)

## Draws the view back over `unit` and `cells`; returns [how far it was, how far it is] for _draw_in.
func _draw_back(unit: Unit, cells: Dictionary) -> Array:
	var middle := Vector2.ZERO
	for cell: Vector2i in cells: middle += (Vector2(cell) + Vector2.ONE * 0.5) / cells.size()
	follow = unit.body
	follow_offset = (Vector3(middle.x * _span(), unit.body.position.y, middle.y * _span()) - unit.body.position) * 0.6
	var was: float = world.srpg_distance
	world.srpg_distance = maxf(was, AREA_VIEW)
	_show_cells(Vector2i(middle.floor()), unit.corner, {}, {})
	return [was, world.srpg_distance]

func _draw_in(view: Array) -> void:
	# As it was, unless zoomed meanwhile.
	if world.srpg_distance == view[1]: world.srpg_distance = view[0]
	follow_offset = Vector3.ZERO
	follow = null

func _heal(unit: Unit, amount: int) -> void:
	unit.hp = mini(unit.max_hp, unit.hp + amount)
	var number := DamageNumber.new()
	number.name = "HealNumber"
	world.add_child(number)
	number.play(amount, unit.body.position + Vector3.UP * 1.8)
	number.modulate = Color(0.55, 1.0, 0.6)
	_refresh_hud()

## One spell of the explorer's aimed at `cell`: the cast, the spell on its way with the camera on where it falls,
## and everyone it reaches struck (or healed) as it lands.
func _cast(caster: Unit, cast: Dictionary, cell: Vector2i) -> void:
	follow = caster.body
	var at := _block_center(cell, 1)
	var targets := _spell_struck(caster, cast, cell)
	# A single spell goes for the middle of whoever stands there, however big.
	if cast.radius == 0: at = targets[0].body.position
	if cell != caster.corner: _face(caster, at)
	caster.mp -= cast.mp
	_refresh_hud()
	var player: Node3D = world.player
	var released := [false]
	var on_release := func(_id: String) -> void: released[0] = true
	player.spell_released.connect(on_release)
	var waited := 0.0
	if player.cast(cast.id):
		while not released[0] and player.attacking and waited < 2.5:
			await frame
			if ended: break
			waited += get_process_delta_time()
	player.spell_released.disconnect(on_release)
	if ended: return
	follow = null
	focus_target = at + Vector3.UP
	var fx = MagicFx.cast(world, cast, player.magic_tip(), at, (cast.radius + 0.5) * _span(), world._surface, 1.0,
		PackedVector3Array(targets.map(func(target: Unit) -> Vector3: return target.body.position)) if SpellBook.is_arrow(cast) else PackedVector3Array())
	waited = 0.0
	while is_instance_valid(fx) and not fx.has_landed and waited < 3.0:
		await frame
		if ended: return
		waited += get_process_delta_time()
	for index in targets.size():
		var target := targets[index]
		if SpellBook.heals(cast): _heal(target, mini(int(cast.power), target.max_hp - target.hp))
		else: _hit(caster, target, _spell_damage(caster, target, cast) * SpellBook.hits(cast, index, targets.size()))
	# The worst of the effect plays out before the next command.
	await _wait(1.1)
	waited = 0.0
	while not ended and player.attacking and waited < 2.5:
		await frame
		waited += get_process_delta_time()

func _spell_damage(caster: Unit, target: Unit, cast: Dictionary) -> int:
	return maxi(1, roundi(maxf(1.0, caster.power - target.defense * 0.5) * cast.power * randf_range(0.9, 1.1)))

func _damage(attacker: Unit, target: Unit, use_skill: bool) -> int:
	var base := maxf(1.0, attacker.power - target.defense * 0.5) * (SKILL_POWER if use_skill else 1.0)
	return maxi(1, roundi(base * randf_range(0.9, 1.1)))

## The blow lands: `target` turns to where it came from and reacts.
func _hit(attacker: Unit, target: Unit, amount: int) -> void:
	_face(target, attacker.body.position)
	target.hp = maxi(0, target.hp - amount)
	world._show_damage(target.visual, amount)
	if target.enemy:
		if not target.alive():
			# What it had announced comes to nothing.
			target.charge = {}
			target.visual.fall()
		else:
			target.visual.play_animation("hit")
			get_tree().create_timer(_clip_length(target, "hit")).timeout.connect(_settle.bind(target))
	else:
		_shake(target.body)
		if target.body != world.player: target.visual.play_animation("hit")
		if not target.alive():
			# Allies have no fall yet: they leave the field.
			get_tree().create_timer(0.6).timeout.connect(_knock_out.bind(target))
	_refresh_hud()

func _settle(unit: Unit) -> void:
	if not ended and unit.alive() and unit.body != follow: unit.visual.play_animation("idle")

func _knock_out(unit: Unit) -> void:
	if not ended: unit.body.visible = false

func _shake(body: Node3D) -> void:
	var home := body.position
	var aside := body.global_basis.x * 0.08
	var tween := _tween()
	for offset in [aside, -aside, aside * 0.5, Vector3.ZERO]:
		tween.tween_property(body, "position", home + offset, 0.05)

## Victory once every enemy is down, defeat once every ally is.
func _check_end() -> bool:
	var allies := false
	var foes := false
	for unit in units:
		if unit.alive():
			if unit.enemy: foes = true
			else: allies = true
	if not foes: _game_over(true, "VICTORY")
	elif not allies: _game_over(false, "DEFEAT")
	return not (foes and allies)

func _game_over(won: bool, text: String) -> void:
	state = "over"
	follow = null
	hud.hide_menu()
	world.set_grid_cursor(NOWHERE)
	_show_cells(active.corner, active.corner, {}, {})
	hud.show_banner(text + "\nF4 : 探索に戻る", Color("#ffe08a") if won else Color("#ff8a8a"), -1.0)
	_refresh_hud()


# --- Input ----------------------------------------------------------------------

func handle_input(event: InputEvent) -> void:
	if state == "intro" or ended: return
	event = GamepadInput.as_key(event, {JOY_BUTTON_A: KEY_ENTER, JOY_BUTTON_B: KEY_ESCAPE, JOY_BUTTON_X: KEY_TAB,
		JOY_BUTTON_START: KEY_T, JOY_BUTTON_BACK: KEY_H})
	if event is InputEventKey and event.pressed:
		if event.echo and not (event.keycode in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_W, KEY_A, KEY_S, KEY_D]): return
		match event.keycode:
			KEY_UP, KEY_W: _direction(Vector2i.UP)
			KEY_DOWN, KEY_S: _direction(Vector2i.DOWN)
			KEY_LEFT, KEY_A: _direction(Vector2i.LEFT)
			KEY_RIGHT, KEY_D: _direction(Vector2i.RIGHT)
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: _decide()
			KEY_ESCAPE, KEY_BACKSPACE: _cancel()
			KEY_1, KEY_2, KEY_3, KEY_4:
				_center_turn()
				world.set_srpg_quarter(event.keycode - KEY_1)
			KEY_TAB:
				danger = not danger
				_paint()
			KEY_T: if state in ["menu", "spells", "move", "attack", "free"]: _end_unit()
			KEY_H: if hud: hud.visible = not hud.visible
	elif event is InputEventMouseMotion:
		mouse_moved = true
		mouse_at = event.position
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP: world.zoom_srpg_camera(0.9)
			MOUSE_BUTTON_WHEEL_DOWN: world.zoom_srpg_camera(1.1)
			MOUSE_BUTTON_RIGHT: _cancel()
			MOUSE_BUTTON_LEFT:
				if state in ["move", "attack", "free"]:
					var cell := _pick(event.position)
					if cell == NOWHERE or not _can_point(cell): return
					_set_cursor(cell, false)
					_decide()

func _exit_tree() -> void:
	ended = true
	frame.emit()

func _process(delta: float) -> void:
	frame.emit()
	if state == "intro" or ended: return
	var step := pad.step(delta)
	if step != Vector2i.ZERO: _direction(step)
	# Right stick or Q / E turn the camera, right stick or R / F raise and lower it, LB / RB (and
	# the triggers) or - / = zoom, all while held; the world eases it. The stick does one at a time.
	var look := GamepadInput.stick(true)
	var spin := look.x if absf(look.x) >= absf(look.y) else 0.0
	spin += float(Input.is_physical_key_pressed(KEY_E)) - float(Input.is_physical_key_pressed(KEY_Q))
	if spin != 0.0:
		# The ground slides under a resting pointer: hovering would drag the pivot along with it.
		mouse_moved = false
		_center_turn()
		world.turn_srpg_camera(spin * TURN_SPEED * delta)
	var tilt := look.y if absf(look.y) > absf(look.x) else 0.0
	tilt += float(Input.is_physical_key_pressed(KEY_R)) - float(Input.is_physical_key_pressed(KEY_F))
	if tilt != 0.0: world.tilt_srpg_camera(tilt * 1.2 * delta)
	var zoom := GamepadInput.zoom() + float(GamepadInput.held(JOY_BUTTON_RIGHT_SHOULDER)) - float(GamepadInput.held(JOY_BUTTON_LEFT_SHOULDER))
	zoom += float(Input.is_physical_key_pressed(KEY_EQUAL)) - float(Input.is_physical_key_pressed(KEY_MINUS))
	if zoom != 0.0: world.zoom_srpg_camera(exp(-zoom * 1.4 * delta))
	if mouse_moved and state in ["move", "attack", "free"]:
		mouse_moved = false
		var cell := _pick(mouse_at)
		if cell != NOWHERE and cell != cursor and _can_point(cell): _set_cursor(cell, false)
	if state in ["menu", "spells"]: _place_menu()

## Turns go round the acting unit, or round the cursor while it picks a destination or roams the field.
func _center_turn() -> void:
	match state:
		"menu", "spells", "attack": focus_target = active.body.position + Vector3.UP
		"move", "free": focus_target = _block_center(cursor, 1) + Vector3.UP

func _on_command_pressed(index: int) -> void:
	if state == "spells":
		spell_index = index
		_decide()
		return
	if state != "menu": return
	command = index
	_decide()

## A direction key: picks the menu row, or steps the cursor along the grid axis the
## world matches to the pressed screen direction.
func _direction(step: Vector2i) -> void:
	match state:
		"menu":
			if step.y == 0: return
			var index := command
			for i in COMMANDS.size():
				index = posmod(index + step.y, COMMANDS.size())
				if _enabled(index): break
			command = index
			hud.highlight_command(command)
			_paint()
		"spells":
			# Up and down keep to the column, left and right run through the list.
			spell_index = _next_spell(step.y * SpellBook.columns(active.spells) if step.y != 0 else step.x)
			hud.highlight_command(spell_index)
			_paint()
		"move", "attack", "free":
			_set_cursor(_next_cell(world.srpg_grid_step(step)), true)

func _set_cursor(cell: Vector2i, steer_camera: bool) -> void:
	cursor = cell
	# Mouse picks leave the camera be, or it would slide the ground under the pointer.
	if steer_camera: focus_target = _block_center(cell, 1) + Vector3.UP
	world.set_grid_cursor(cursor)
	if state == "free" or not spell.is_empty(): _paint()
	else: _show_focus()
	_refresh_hud()

## The tactical cell under screen point `at`, marching the view ray down to the ground.
func _pick(at: Vector2) -> Vector2i:
	var camera: Camera3D = world.camera
	var origin := camera.project_ray_origin(at)
	var ray := camera.project_ray_normal(at)
	var t := 0.0
	while t < 160.0:
		var next := t + 0.5
		var point := origin + ray * next
		if point.y <= world.get_visual_height(point.x, point.z):
			var low := t
			var high := next
			for i in 6:
				var middle := (low + high) * 0.5
				var probe := origin + ray * middle
				if probe.y <= world.get_visual_height(probe.x, probe.z): high = middle
				else: low = middle
			return world.world_position_to_tactical_cell(origin + ray * high)
		t = next
	return NOWHERE


# --- World and HUD hooks --------------------------------------------------------

func focus_point() -> Vector3:
	if follow: return follow.position + follow_offset + Vector3.UP
	return focus_target

func marker_holder() -> Node3D:
	if active == null or not active.alive() or state in ["intro", "over"]: return null
	return active.body

func marker_model() -> Node3D:
	return marker_model_of(active) if active else null

## A unit's HP share for its gauge, or -1 for a node that is not in the battle.
func hp_ratio(node: Node3D) -> float:
	for unit in units:
		if unit.visual == node or unit.body == node: return float(unit.hp) / unit.max_hp
	return -1.0

func _refresh_hud() -> void:
	if hud == null or ended: return
	hud.set_order(upcoming(), active)
	var hovered: Unit = _occupant(cursor) if state in ["move", "attack", "free"] else null
	var ally: Unit = hovered if hovered and not hovered.enemy else (active if active and not active.enemy else null)
	var foe: Unit = hovered if hovered and hovered.enemy else (active if active and active.enemy else null)
	hud.show_unit(false, ally)
	hud.show_unit(true, foe)


# --- Portraits ------------------------------------------------------------------

## Shoots each unit's head and shoulders from the field with a camera of its own, name labels
## hidden. Headless runs (no renderer) leave the portraits empty.
func _shoot_portraits() -> void:
	if DisplayServer.get_name() == "headless": return
	var viewport := SubViewport.new()
	viewport.size = Vector2i.ONE * PORTRAIT_SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var lens := Camera3D.new()
	lens.fov = 30.0
	viewport.add_child(lens)
	add_child(viewport)
	var labels: Array[Label3D] = []
	for unit in units:
		for label: Label3D in unit.body.find_children("NameLabel", "Label3D", true, false):
			if label.visible:
				label.visible = false
				labels.append(label)
	for unit in units:
		_frame_portrait(lens, unit)
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		if ended: break
		var image := viewport.get_texture().get_image()
		if image and not image.is_empty(): unit.portrait = ImageTexture.create_from_image(image)
	for label in labels:
		if is_instance_valid(label): label.visible = true
	viewport.queue_free()

## Frames the head from in front: on the head bone when the rig has one (weapons would skew the
## mesh bounds), else on the top of the meshes.
func _frame_portrait(lens: Camera3D, unit: Unit) -> void:
	var forward := _front(unit)
	var skeleton := unit.visual.find_child("Skeleton3D", true, false) as Skeleton3D
	var bone := -1
	if skeleton:
		for index in skeleton.get_bone_count():
			var bone_name := skeleton.get_bone_name(index).to_lower()
			if bone_name == "head": bone = index
			elif bone < 0 and bone_name.contains("head"): bone = index
	if bone >= 0:
		var head := skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin
		var height := maxf(head.y - unit.body.global_position.y, 0.3)
		# A rooted giant is half in the ground: its head is wide for how high it is.
		var away := height * (3.2 if unit.enemy and unit.visual.rooted else 1.3)
		lens.global_position = head + forward * away + Vector3.UP * away * 0.12
		lens.look_at(head - Vector3.UP * height * 0.08)
		return
	var box := AABB()
	var first := true
	var model: Node3D = marker_model_of(unit)
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if not mesh.is_visible_in_tree(): continue
		var bounds := mesh.global_transform * mesh.get_aabb()
		box = bounds if first else box.merge(bounds)
		first = false
	if first: box = AABB(unit.body.global_position, Vector3(0.6, 1.6, 0.6))
	var length := absf(forward.x) * box.size.x + absf(forward.z) * box.size.z
	var target := box.get_center() + forward * length * 0.3
	target.y = box.end.y - box.size.y * 0.2
	var away := maxf(box.size.y, length * 0.5) * 0.75
	lens.global_position = target + forward * away + Vector3.UP * away * 0.15
	lens.look_at(target)

func marker_model_of(unit: Unit) -> Node3D:
	return unit.visual.get_node("Model") if unit.enemy else unit.visual
