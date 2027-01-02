extends RefCounted

const Mini := preload("res://scripts/character_edit/mini_model.gd")
const LOCAL := "user://character_edit/characters"
const PROJECT := "res://data/characters"
const Appearance := preload("res://scripts/character_edit/appearance.gd")

static func folder(kind: String, project: bool) -> String:
	return (PROJECT if project else LOCAL).path_join(kind)

static func path_for(kind: String, title: String, project := false) -> String:
	if kind not in ["standard", "mini"] or not title.is_valid_filename() or title.strip_edges().is_empty():
		return ""
	return folder(kind, project).path_join(title + ".json")

static func list_names(kind: String, project := false) -> PackedStringArray:
	var result := PackedStringArray()
	var dir := DirAccess.open(folder(kind, project))
	if dir:
		for file in dir.get_files():
			if file.ends_with(".json"): result.append(file.get_basename())
	result.sort()
	return result

## Every readable saved character as {path, record}: the player's own, then the game's. The same character saved for
## both shows once.
static func all_saved() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var records: Array[Dictionary] = []
	for project in [false, true]:
		for kind in ["standard", "mini"]:
			for title in list_names(kind, project):
				var path := path_for(kind, title, project)
				var record := read(path)
				if record.get("kind") != kind or record in records: continue
				records.append(record)
				result.append({"path": path, "record": record})
	return result

## A plain standard body in the edit's first outfit, for a map with no saved character yet.
static func default_record() -> Dictionary:
	return {"version": 1, "name": "素体", "kind": "standard", "recipe": {"sex": "male", "base": "001", "sheathed": false,
		"wardrobe": Appearance.START_SET.duplicate(), "face": {}, "shapes": {}, "hair": "hair_001"}}

static func save(path: String, title: String, kind: String, data: Dictionary) -> Error:
	if path.is_empty(): return ERR_INVALID_PARAMETER
	var err := DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if err != OK: return err
	if kind == "mini":
		data = data.duplicate(true)
		data.proportions = 1 # see read()
		if not data.settings.has("base_model"): data.settings.base_model = 0
		for key: String in Mini.asset_choices():
			if (key.ends_with("_outfit") or key.ends_with("_lower")) and not data.settings.has(key): data.settings[key] = 0
		var choices := Mini.asset_choices()
		for key in choices:
			data.settings[key] = choices[key][data.settings[key]]
	var tmp := path + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if not file: return FileAccess.get_open_error()
	file.store_string(JSON.stringify({"version": 1, "name": title, "kind": kind, "recipe": data}, "  ", false))
	file.flush()
	err = file.get_error()
	file.close()
	if err != OK: return err
	return DirAccess.rename_absolute(tmp, path)

## Moves a saved character to the OS trash, so a wrong delete can be undone.
static func delete(path: String) -> Error:
	if not FileAccess.file_exists(path): return ERR_FILE_NOT_FOUND
	return OS.move_to_trash(ProjectSettings.globalize_path(path))

static func read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path): return {}
	var record: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not record is Dictionary or record.get("version") != 1 or not record.get("name") is String: return {}
	var data: Variant = record.get("recipe")
	if not data is Dictionary or not data.get("sheathed") is bool: return {}
	match record.get("kind"):
		"standard":
			if data.get("sex") not in ["male", "female"] or data.get("base") != "001": return {}
			if not data.get("wardrobe") is Dictionary or not data.get("face") is Dictionary or not data.get("shapes") is Dictionary: return {}
			for key in Appearance.WARDROBE:
				var item: Variant = data.wardrobe.get(key)
				if not item is String: return {}
				if key == "cape_color" and Color.html_is_valid(item): continue
				if not Appearance.WARDROBE[key].has(item): return {}
		"mini":
			if not data.get("settings") is Dictionary: return {}
			# Version 1 recipes saved before the orcs and what they wear, riding, the mane's own colour, the weapon stances, the way they face, the elf ears, the scars, the eye kept shut,
			# the crest of the cloak (it was always the kingdom's), the places of the eyes and brows, the headgear, the guardian or its eyes lack these.
			data.settings.merge({"base_model": "human", "body_scale": 1.0, "orc_outfit": "", "tough_outfit": "", "tough_lower": "", "long_male_outfit": "", "long_male_lower": "", "long_female_outfit": "", "long_female_lower": "", "tough_eyes": 0, "tough_patch": 0, "tough_mouth": 0, "tough_ears": 0, "tall_eyes": 0, "tall_brows": 0, "tall_mouth": 0, "tall_human_eyes": 0, "tall_iris": 0, "tall_brow_tint": 0, "orc_tint": 0, "orc_skin": Mini.ORC_SKIN, "orc_horns": 0, "orc_spikes": 0, "orc_tail": 0, "stance": "", "facing": "front", "mount": 0, "horse_color": "ffffff", "horse_mane": "3d3f41", "horse_tail": "3d3f41",
				"ears": 0, "ear_length": 1.0, "scar": 0, "closed_eye": 0, "eye_gap": 1.0, "eye_height": 1.0, "brow_gap": 1.0, "brow_height": 1.0,
				"cloak_crest": Mini.KINGDOM_CREST, "headgear": "", "weapon_look": "", "gear_base": Mini.GEAR_BASE, "gear_trim": Mini.GEAR_TRIM,
				"guardian": "", "guardian_place": "follow", "guardian_eyes": "open", "guardian_size": 1.0, "guardian_lift": 0.0})
			# The scholar's robe was dyed with the shared cloth colour before its hood and inner garment had their own.
			var dyed: bool = data.settings.get("outfit") == Mini.SCHOLAR_ROBE and data.settings.get("suit_cloth", Mini.SUIT_CLOTH) != Mini.SUIT_CLOTH
			data.settings.merge({"robe_hood": data.settings.suit_cloth if dyed else Mini.SCHOLAR_HOOD,
				"robe_inner": data.settings.suit_cloth if dyed else Mini.SCHOLAR_INNER})
			data.settings.base_model = Mini.OrcBody.RENAMED.get(data.settings.base_model, data.settings.base_model)
			# Before the tall humans had proportions of their own, the sliders were set against their models as they were made.
			if not data.has("proportions"):
				data.proportions = 1
				for key: String in Mini.OrcBody.PROPORTIONS:
					if typeof(data.settings.get(key)) in [TYPE_FLOAT, TYPE_INT]: data.settings[key] /= Mini.OrcBody.proportion(str(data.settings.base_model), key)
			if data.settings.stance in Mini.Stances.RETIRED: data.settings.stance = ""
			# JSON numbers are floats, which never match the integers of an array.
			if typeof(data.settings.mount) not in [TYPE_FLOAT, TYPE_INT] or not (data.settings.mount == 0 or data.settings.mount == 1): return {}
			for key in ["horse_color", "horse_mane", "horse_tail"]:
				if not data.settings[key] is String or not Color.html_is_valid(data.settings[key]): return {}
			var choices := Mini.asset_choices()
			for key in choices:
				var index: int = choices[key].find(data.settings.get(key))
				if index < 0: return {}
				data.settings[key] = index
			for key in Mini.OPTION_COUNTS:
				var value: Variant = data.settings.get(key)
				if typeof(value) not in [TYPE_FLOAT, TYPE_INT]: return {}
				if value != int(value) or value < 0 or value >= Mini.OPTION_COUNTS[key]: return {}
			for value in data.settings.values():
				if typeof(value) in [TYPE_INT, TYPE_FLOAT]: continue
				if not value is String or not Color.html_is_valid(value): return {}
		_: return {}
	return record
