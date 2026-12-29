extends RefCounted
## Talking of the mini characters: only the mouth moves, over any expression, pose or weapon (mini_model.gd's
## set_talk). A new entry shows up in the field's panel by itself (world.gd).
##
## mouths: cells of mini_expression_mouths.svg (mini_expressions.gd's MOUTHS) and the seconds each one is held,
## over and over. The longer closed ones are the breaths between two phrases.
const LIST := {
	"normal": {"label": "普通", "mouths": [
		["talk_a", .11], ["talk_i", .10], ["talk_u", .11], ["talk_closed", .06], ["talk_e", .11], ["talk_a", .12],
		["talk_closed", .26],
		["talk_u", .10], ["talk_e", .10], ["talk_a", .13], ["talk_i", .09], ["talk_closed", .06], ["talk_a", .10],
		["talk_u", .12], ["talk_e", .10], ["talk_closed", .48]]},
	"shout": {"label": "叫ぶ", "mouths": [
		["shout_half", .06], ["shout_tall", .24], ["shout_wide", .13], ["shout_half", .08], ["shout_wide", .28],
		["shout_half", .07], ["talk_closed", .14],
		["shout_half", .06], ["shout_wide", .15], ["shout_tall", .52], ["shout_half", .09], ["talk_closed", .34]]},
}


## Talk id -> menu label.
static func labels() -> Dictionary:
	var out := {}
	for id: String in LIST: out[id] = LIST[id].label
	return out


## The name of the mouth after so many seconds of talking.
static func mouth_at(id: String, time: float) -> String:
	var mouths: Array = LIST[id].mouths
	var length := 0.
	for entry: Array in mouths: length += entry[1]
	var left := fposmod(time, length)
	for entry: Array in mouths:
		left -= entry[1]
		if left < 0.: return entry[0]
	return mouths[-1][0]
