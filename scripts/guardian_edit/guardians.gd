extends RefCounted
## The guardians that go with a character, and where they keep to it. A mini recipe names both by these ids.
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


## As the recipe stores them, in the order of the menus; "" is none.
static func ids() -> Array:
	return [""] + LIST.keys()


static func labels() -> Array:
	return ["なし"] + LIST.values().map(func(entry: Dictionary) -> String: return entry.label)
