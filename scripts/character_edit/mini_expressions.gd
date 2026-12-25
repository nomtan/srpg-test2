extends RefCounted
## Expressions of the mini characters, laid by mini.gdshader over the eyes, brows and mouth each one was made with, so
## that the eye colour, the lid and brow styles and the skin stay the character's. A new entry shows up in the edit
## screen by itself (mini_editor.gd).
##
## mouth: a cell of mini_expression_mouths.svg; left out, the character's own mouth stays.
## brows: raise, tilt (temple up), arch and pinch (towards the nose), in thousandths of the model. brow_r and brow_l
##   replace it on one side. Right and left are the character's: its right is on the left of the screen.
## open: how wide the lids open. lid: height and tilt of a lowered upper lid, in half-widths of the eye.
## shut: closed eyes, 1 calm, 2 smiling, 3 strained. iris: size. gaze: sideways, positive to the character's left.
## eye: replaces the kind of iris, as in the editor's 瞳の種類 (6 渦巻き, 7 星眼).
## blush, flush (across the nose; above 1 also the forehead), shadow (between the eyes), furrow, bags, gloom: 0 to 1.
## tears: 1 a drop, 2 welling. sweat: bits, 1 left cheek, 2 forehead, 4 right cheek.
const LIST := {
	"smile": {"label": "微笑み", "mouth": "smile", "brows": Vector4(2, -4, 2, 0), "blush": .7},
	"joy": {"label": "笑顔", "mouth": "open_smile", "brows": Vector4(8, -5, 5, 0), "open": 1.06, "blush": .7},
	"laugh": {"label": "大笑い", "mouth": "guffaw", "brows": Vector4(0, 22, 3, 0), "shut": 2, "blush": .5},
	"tongue_out": {"label": "舌出し笑い", "mouth": "tongue_out", "brows": Vector4(5, -10, 6, 0), "shut": 2, "blush": 1.},
	"wow": {"label": "感激", "mouth": "wow", "brows": Vector4(12, -7, 6, 0), "open": 1.22, "iris": 1.04, "blush": 1.},
	"sparkle": {"label": "目を輝かせる", "mouth": "open_smile", "brows": Vector4(10, -7, 5, 0), "open": 1.18, "iris": 1.05,
		"eye": 7, "blush": 1.},
	"composed": {"label": "余裕", "mouth": "smile", "brow_r": Vector4(5, -2, 3, 0), "brow_l": Vector4(2, -24, -4, 1),
		"lid": Vector2(.12, 0)},
	"confident": {"label": "自信", "mouth": "smirk", "brow_r": Vector4(-7, 17, 1, 3), "brow_l": Vector4(3, 21, 6, 3),
		"lid": Vector2(.30, .12)},
	"proud": {"label": "得意げ", "mouth": "smile", "brows": Vector4(-4, 23, 1, 3), "shut": 1, "blush": .8},
	"displeased": {"label": "不機嫌", "mouth": "frown", "brows": Vector4(-8, 13, 0, 3), "lid": Vector2(.32, .08), "furrow": .8},
	"anger": {"label": "怒り", "mouth": "grit", "brows": Vector4(-9, 33, 2, 6), "lid": Vector2(.34, .26), "furrow": 1.,
		"shadow": 1.},
	"fury": {"label": "激怒", "mouth": "roar", "brows": Vector4(-8, 40, 2, 7), "open": 1.12, "lid": Vector2(.44, .34),
		"iris": .42, "furrow": 1., "shadow": 1., "bags": 1.},
	"irritated": {"label": "苛立ち", "mouth": "sneer", "brow_r": Vector4(-9, 18, 0, 5), "brow_l": Vector4(-3, 28, 6, 5),
		"lid": Vector2(.16, .12), "iris": .62, "gaze": .30, "furrow": 1., "bags": .6},
	"cold": {"label": "冷ややか", "mouth": "frown", "brows": Vector4(-2, 6, 2, 3), "lid": Vector2(-.02, .04), "iris": .86},
	"scheming": {"label": "悪だくみ", "mouth": "evil_grin", "brows": Vector4(-7, 26, 2, 5), "lid": Vector2(.16, .16), "iris": .80},
	"cackle": {"label": "高笑い", "mouth": "cackle", "brows": Vector4(-6, 42, 2, 6), "open": 1.05, "lid": Vector2(.40, .30),
		"iris": .56, "furrow": 1., "bags": .7},
	"manic": {"label": "狂気", "mouth": "manic", "brows": Vector4(7, -36, -5, 2), "open": 1.24, "iris": .34, "furrow": .7,
		"bags": 1., "shadow": .3},
	"shy": {"label": "照れ", "mouth": "tiny", "brows": Vector4(2, -29, -4, 1), "lid": Vector2(.42, -.06), "blush": 1.},
	"embarrassed": {"label": "恥ずかしい", "mouth": "wavy", "brows": Vector4(3, -35, -5, 2), "flush": 1.},
	"panic": {"label": "パニック", "mouth": "wail", "brows": Vector4(3, -38, -5, 4), "open": 1.14, "eye": 6, "flush": 2.,
		"furrow": .6, "tears": 2, "sweat": 2},
	"sulk": {"label": "ふくれっ面", "mouth": "pout", "brows": Vector4(-8, 20, 0, 4), "shut": 1, "blush": .35, "furrow": .7},
	"stubborn": {"label": "そっぽ", "mouth": "pout", "brows": Vector4(-9, 21, 0, 5), "lid": Vector2(.12, .02), "iris": .72,
		"gaze": .34, "blush": .35, "furrow": .8},
	"glance": {"label": "よそ見（左）", "mouth": "tiny", "brows": Vector4(2, -3, 1, 0), "gaze": .24},
	"glance_right": {"label": "よそ見（右）", "mouth": "tiny", "brows": Vector4(2, -3, 1, 0), "gaze": -.24},
	"dazed": {"label": "ぼんやり", "mouth": "dazed", "brows": Vector4(7, -18, 3, 0), "lid": Vector2(.06, -.14), "iris": .92},
	"yawn": {"label": "あくび", "mouth": "yawn", "brows": Vector4(3, -34, -5, 2), "shut": 1, "tears": 1},
	"surprised": {"label": "驚き", "mouth": "oh", "brows": Vector4(14, -7, 6, 0), "open": 1.28},
	"shocked": {"label": "衝撃", "mouth": "wail", "brows": Vector4(-5, 24, 2, 5), "open": 1.24, "iris": .36, "furrow": .9,
		"bags": .8, "gloom": 1., "sweat": 3},
	"blank": {"label": "呆然", "mouth": "small_flat", "brows": Vector4(5, -3, -3, 0), "open": 1.24, "iris": .26, "bags": .8, "sweat": 1},
	"shaken": {"label": "動揺", "mouth": "wobbly_smile", "brows": Vector4(5, -35, -5, 2), "open": 1.20, "iris": .40, "furrow": .4,
		"bags": .6, "sweat": 1},
	"worried": {"label": "心配", "mouth": "frown", "brows": Vector4(2, -34, -5, 5), "lid": Vector2(.42, -.08), "iris": .88,
		"gaze": .22, "furrow": .7, "sweat": 4},
	"crying": {"label": "泣き", "mouth": "wail", "brows": Vector4(3, -39, -6, 4), "furrow": .8, "tears": 2},
	"bitter_tears": {"label": "悔し涙", "mouth": "clench", "brows": Vector4(-8, 21, 0, 5), "shut": 3, "flush": .55, "furrow": 1.,
		"tears": 2, "gloom": 1.},
	"pain": {"label": "苦痛", "mouth": "grit", "brows": Vector4(-8, 16, 0, 5), "shut": 3, "flush": .45, "furrow": 1., "sweat": 7},
}

## Cells of mini_expression_mouths.svg, in reading order.
const MOUTHS := ["smile", "open_smile", "frown", "grit", "roar", "smirk", "small_flat", "wobbly_smile", "manic", "evil_grin",
	"cackle", "tiny", "wavy", "wail", "pout", "dazed", "oh", "wow", "clench", "guffaw", "sneer", "tongue_out", "yawn"]

## The shader's defaults: a key that an expression leaves out goes back to these.
const NEUTRAL := {"open": 1., "lid": Vector2(2, 0), "shut": 0, "eye": -1, "iris": 1., "gaze": 0., "blush": 0., "flush": 0.,
	"shadow": 0., "furrow": 0., "bags": 0., "gloom": 0., "tears": 0, "sweat": 0}


## Expression id -> menu label.
static func labels() -> Dictionary:
	var out := {}
	for id: String in LIST: out[id] = LIST[id].label
	return out


## Every "ex_" parameter of mini.gdshader for an expression; "" gives those of the plain face.
static func uniforms(id: String) -> Dictionary:
	var spec: Dictionary = LIST.get(id, {})
	var out := {"ex_marks": not spec.is_empty()}
	for key: String in NEUTRAL: out["ex_" + key] = spec.get(key, NEUTRAL[key])
	out.ex_mouth = MOUTHS.find(spec.get("mouth", "")) + 1
	var brows: Vector4 = spec.get("brows", Vector4.ZERO)
	out.ex_brow_r = spec.get("brow_r", brows)
	out.ex_brow_l = spec.get("brow_l", brows)
	out.ex_brows = out.ex_brow_r != Vector4.ZERO or out.ex_brow_l != Vector4.ZERO
	return out
