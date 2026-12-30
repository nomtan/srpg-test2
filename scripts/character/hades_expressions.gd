extends RefCounted
## Expressions of Hades (hades_cat.gd's set_expression), laid by hades.gdshader over his eyes and mouth. The ids and the
## labels are those of the characters (mini_expressions.gd), so that one name fits everybody; what a character says with its
## brows the cat says with its lids and its ears. A new entry shows up in the edit screen by itself (guardian_page.gd).
##
## mouth: a cell of hades_mouths.svg; left out, his own painted mouth stays.
## open: how wide the lids open. lid: height of a lowered upper lid in half-heights of the eye, and its tilt (temple up).
## under: how far the lower lid is pushed up, as in a smile.
## shut: closed eyes, 1 calm, 2 smiling, 3 strained, 4 spirals instead of the eyes. iris: size. gaze: sideways, positive to
##   the cat's left. eye: 6 spirals in the eyes, 7 stars.
## ears: laid back and spread to the sides, in radians. ear_r and ear_l replace it on one side.
## blush, flush (across the nose), shadow (over the eyes), furrow, gloom, vein: 0 to 1.
## tears: 1 a drop, 2 welling in the eyes and running down. sweat: bits, 1 left temple, 2 forehead, 4 right temple.
const LIST := {
	"smile": {"label": "微笑み", "mouth": "smile", "under": .26},
	"joy": {"label": "笑顔", "mouth": "open_smile", "shut": 2, "ears": Vector2(0, .08)},
	"wow": {"label": "感激", "mouth": "wow", "open": 1.14, "iris": 1.08, "blush": 1., "ears": Vector2(.10, -.10)},
	"sparkle": {"label": "目を輝かせる", "mouth": "open_smile", "open": 1.12, "iris": 1.06, "eye": 7, "blush": 1.,
		"ears": Vector2(.12, -.12)},
	"composed": {"label": "余裕", "mouth": "smile", "lid": Vector2(.26, -.04)},
	"confident": {"label": "自信", "mouth": "smirk", "lid": Vector2(.40, .16), "ears": Vector2(.08, -.06)},
	"proud": {"label": "得意げ", "mouth": "smile", "shut": 1, "blush": .8, "ears": Vector2(.08, -.08)},
	"displeased": {"label": "不機嫌", "mouth": "frown", "lid": Vector2(.26, .12), "furrow": .8, "ears": Vector2(-.10, .40)},
	"anger": {"label": "怒り", "mouth": "grit", "lid": Vector2(.36, .38), "furrow": 1., "vein": 1., "iris": .90,
		"ears": Vector2(-.25, .60)},
	"fury": {"label": "激怒", "mouth": "roar", "open": 1.08, "lid": Vector2(.44, .48), "iris": .55, "furrow": 1., "shadow": 1.,
		"vein": 1., "ears": Vector2(-.40, .80)},
	"irritated": {"label": "苛立ち", "mouth": "sneer", "lid": Vector2(.24, .22), "iris": .72, "gaze": .20, "furrow": 1.,
		"ear_r": Vector2(-.20, .60), "ear_l": Vector2(0, .15)},
	"cold": {"label": "冷ややか", "mouth": "small_flat", "lid": Vector2(.10, .04), "iris": .88},
	"scheming": {"label": "悪だくみ", "mouth": "evil_grin", "lid": Vector2(.28, .28), "under": .30, "iris": .80, "shadow": .6},
	"cackle": {"label": "高笑い", "mouth": "cackle", "lid": Vector2(.46, .42), "iris": .62, "furrow": 1., "ears": Vector2(-.15, .20)},
	"manic": {"label": "狂気", "mouth": "manic", "open": 1.16, "iris": .40, "shadow": .7, "ears": Vector2(-.10, .30)},
	"shy": {"label": "照れ", "mouth": "tiny", "lid": Vector2(.44, -.14), "gaze": -.12, "blush": 1., "ears": Vector2(-.10, .35)},
	"embarrassed": {"label": "恥ずかしい", "mouth": "wavy", "shut": 3, "flush": 1., "ears": Vector2(-.20, .60)},
	"panic": {"label": "パニック", "mouth": "wail", "open": 1.12, "eye": 6, "flush": 1., "sweat": 7, "ears": Vector2(-.15, .50)},
	"sulk": {"label": "ふくれっ面", "mouth": "pout", "shut": 1, "blush": .6, "furrow": .8, "ears": Vector2(-.10, .45)},
	"stubborn": {"label": "そっぽ", "mouth": "pout", "lid": Vector2(.30, .10), "iris": .86, "gaze": .30, "blush": .4,
		"ears": Vector2(-.05, .30)},
	"glance": {"label": "よそ見（左）", "mouth": "tiny", "gaze": .26},
	"glance_right": {"label": "よそ見（右）", "mouth": "tiny", "gaze": -.26},
	"dazed": {"label": "ぼんやり", "mouth": "dazed", "lid": Vector2(.18, -.16), "iris": .94, "ears": Vector2(0, .22)},
	"dizzy": {"label": "目を回す", "mouth": "tongue_out", "shut": 4, "ear_r": Vector2(-.10, .50), "ear_l": Vector2(0, .10)},
	"surprised": {"label": "驚き", "mouth": "oh", "open": 1.20, "iris": .80, "ears": Vector2(.16, -.16)},
	"shocked": {"label": "衝撃", "mouth": "wail", "open": 1.22, "iris": .42, "gloom": 1., "sweat": 1, "ears": Vector2(.12, -.10)},
	"blank": {"label": "呆然", "mouth": "dazed", "open": 1.20, "iris": .30, "sweat": 1},
	"shaken": {"label": "動揺", "mouth": "wobbly_smile", "open": 1.16, "iris": .48, "sweat": 5, "ears": Vector2(-.10, .35)},
	"worried": {"label": "心配", "mouth": "frown", "lid": Vector2(.48, -.30), "iris": .94, "gaze": .10, "sweat": 1,
		"ears": Vector2(-.15, .50)},
	"crying": {"label": "泣き", "mouth": "wail", "lid": Vector2(.42, -.34), "tears": 2, "ears": Vector2(-.20, .65)},
}

## Cells of hades_mouths.svg, in reading order.
const MOUTHS := ["smile", "open_smile", "wow", "frown", "grit", "roar", "smirk", "sneer", "small_flat", "wavy", "wobbly_smile",
	"evil_grin", "cackle", "manic", "tiny", "wail", "pout", "dazed", "oh", "tongue_out"]

## The shader's defaults: a key that an expression leaves out goes back to these.
const NEUTRAL := {"open": 1., "lid": Vector2(2, 0), "under": 0., "shut": 0, "eye": 0, "iris": 1., "gaze": 0., "blush": 0.,
	"flush": 0., "shadow": 0., "furrow": 0., "gloom": 0., "vein": 0., "tears": 0, "sweat": 0}


## Expression id -> menu label.
static func labels() -> Dictionary:
	var out := {}
	for id: String in LIST: out[id] = LIST[id].label
	return out


## Every "ex_" parameter of hades.gdshader for an expression; "" gives those of the plain face.
static func uniforms(id: String) -> Dictionary:
	var spec: Dictionary = LIST.get(id, {})
	var out := {}
	for key: String in NEUTRAL: out["ex_" + key] = spec.get(key, NEUTRAL[key])
	out.ex_mouth = MOUTHS.find(spec.get("mouth", "")) + 1
	return out


## How the ear of a side ("r" or "l") is held.
static func ear(id: String, side: String) -> Vector2:
	var spec: Dictionary = LIST.get(id, {})
	return spec.get("ear_" + side, spec.get("ears", Vector2.ZERO))
