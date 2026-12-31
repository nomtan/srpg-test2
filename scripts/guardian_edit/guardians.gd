extends RefCounted
## The guardians that go with a character, where they keep to it and what eyes they have. A mini recipe names them by these ids.
## clips: [label, clip, note].
const LIST := {
	"hades": {"label": "ハーデス", "about": "冥界の王の化身。黒猫の姿でアレンの旅に寄り添う", "scene": "res://scenes/characters/guardians/hades.tscn",
		"clips": [["立つ", "idle", "尻尾を揺らし、ときどき耳を動かす"], ["歩く", "walk", "４本の足を順に運ぶ"],
			["走る", "run", "対角の足をそろえて弾むように走る"], ["速く走る", "dash", "背を曲げ伸ばして全力で駆ける"],
			["鳴く", "meow", "顎を上げて２回鳴く"], ["顔をかく", "scratch", "座って右の前足で頬をかく"],
			["手をなめる", "lick", "座って右の前足をなめる"], ["座る", "sit", "前足をそろえて座る（肩の上の姿勢）"],
			["伏せる", "lie", "腹ばいになる（頭の上の姿勢）"], ["跳ぶ", "leap", "身を縮めて跳び、着地する"]]},
}
const PLACES := {"follow": "ついて歩く", "head": "頭の上", "shoulder_r": "右肩の上", "shoulder_l": "左肩の上"}
## Id -> [label, eye_shape of hades.gdshader]: the characters' shapes keep their label and number of mini_editor.gd (目の形).
const EYES := {"open": ["通常", 0], "line": ["線", -1], "line_half": ["線のみ半目", 22], "line_sharp_half": ["線のみツリ半目", 23],
	"line_long": ["線のみ切れ長目", 24], "line_downcast": ["線のみ伏せ目", 25], "line_half_moon": ["線のみ半月目", 26],
	"line_bright": ["線のみぱっちり目", 27], "line_aged": ["線のみ老け目", 28], "line_angular": ["線のみ角目", 29],
	"line_large": ["線のみ大目", 30], "eerie": ["不気味目", 7]}


## As the recipe stores them, in the order of the menus; "" is none.
static func ids() -> Array:
	return [""] + LIST.keys()


static func eye_labels() -> Array:
	return EYES.values().map(func(entry: Array) -> String: return entry[0])


static func labels() -> Array:
	return ["なし"] + LIST.values().map(func(entry: Dictionary) -> String: return entry.label)
