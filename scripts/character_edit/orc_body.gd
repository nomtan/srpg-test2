extends RefCounted
## The orc bodies オーク and ハイオーク for mini_model.gd, their subspecies, the broad human, the two tall humans, and the outfits of オーク, the broad human and the tall ones. They move by the human mini's own rig: the poses,
## weapons, attacks, gestures and seats of mini_combat.gd, which takes an orc's joints through take_shape(). Each source
## (assets/characters/tripo/enemy/orc_base_000N/model.glb) is a whole painted body in one connected mesh and is left as
## it is; mesh() marks in memory how its points move, for orc_body.gdshader:
## CUSTOM0 the place in the arm, stretched out along the rest arm of the rig from the shoulder; w the weight of the arm.
## CUSTOM1 the normal there; w the weight of the head.
## CUSTOM3 on a tall human only: the normal and, as w, the way forward that fill the sockets of its eyes, for TALL_EYES.
## CUSTOM2 the weights of the front, the back and the sides of the skirt; w the weight of the tail, or with a `neck_turn` -1 less how far it is shaded as the head.
## The subspecies and the outfits are whole bodies too, of the same build: they are laid over the body they are of
## ("fit") and take its joints. The horns, the spikes and the tail of a subspecies can be worn by any body of its
## kind: part() cuts them out of its marked mesh.

## The sliders of the edit screen that a body can have proportions of its own for.
const PROPORTIONS := ["body_scale", "head_scale", "neck_offset", "torso_offset", "arms", "legs"]
## The tall humans and their armours: larger than they were made, with a larger head, a longer neck, and a shorter trunk, arms and legs.
const TALL := {"body_scale": 1.61, "head_scale": 1.10, "neck_offset": 1.18, "torso_offset": .82, "arms": .86, "legs": .92}

## All joints are for the left side (+X), in the source's own metres; the right side mirrors them. back: how far the
## source is moved forward to stand over the rig's hips and feet. elbow, wrist, grip: the middle of the arm there and of
## what the hand closes round. seat: the top of the shoulder, where a guardian sits. carry_at, carry_hand: where a
## shouldered weapon lies and the hand on it (MiniCombat._shoulder_weapon). hang: how far an empty arm hangs out from the side (degrees), clear of the broad body.
## gap: (height, distance from the middle) of the line between arm and trunk; they part below the armpit, and above
## it blend over `soft` either way, and over `sharp` below (.002 if it has none). head: height of the jaw line at depth 0, its rise per metre forward, and half its width.
## neck_turn: of a body with a long neck: the line under its jaw, height at depth 0 and rise per metre forward. All above it
## turns with the head as one piece, and the neck twists over the length (z) below it; `head` only shades it then. Not for the armour it wears, which has no head.
## leg: the middle (x, z) and the half axes of a thigh inside the skirt, which reaches up to `belt`.
## waist: how much higher than the human's it bends. hips, rear: how much further out than on a human what is worn on
## the hips and on the back hangs. hip, knee, ankle: the joints of legs that are not the human mini's, for a body of other
## proportions: see _settle(). human: a human skin, without the clothes of the human mini's. eye_shape: how high the eye is for its width, and its slope. trunk: half its width and how far its front stands out, which empty hands stay clear of. eye: its middle, the radius of the white, and that of its black rim.
## atlas: its paint, in place of the model's own: without the dark bands on the arms and the sides, by clean_tall_skin.py of the character pipeline.
## proportions: what 100% of the sliders of PROPORTIONS is on this body, in parts of its model as it was made.
const SHAPES := {
	"orc": {"file": "orc_base_0001", "label": "オーク", "back": .025,
		"shoulder": Vector3(.185,.580,-.066), "elbow": Vector3(.243,.455,-.068), "wrist": Vector3(.286,.350,-.035), "grip": Vector3(.270,.286,-.014),
		"seat": Vector3(.205,.650,-.025), "carry_at": Vector3(.180,.692,-.030), "carry_hand": Vector3(.00,-.06,.80), "hang": 19., "armpit": .525, "soft": .030, "neck": .645, "head": Vector3(.645,-.22,.014), "waist": .0,
		"gap": [Vector2(.20,.235),Vector2(.32,.205),Vector2(.41,.180),Vector2(.44,.184),Vector2(.47,.199),Vector2(.50,.177),Vector2(.56,.172),Vector2(.64,.165)],
		"leg": Vector4(.104,-.018,.064,.072), "belt": .36, "hips": .050, "rear": .020, "trunk": Vector2(.18,.150), "eye": Vector4(.083,.800,.0265,.0345), "lid": Color(.612,.769,.525)},
	"high_orc": {"file": "orc_base_0002", "label": "ハイオーク", "back": .020,
		"shoulder": Vector3(.225,.690,-.060), "elbow": Vector3(.287,.545,-.072), "wrist": Vector3(.333,.390,-.024), "grip": Vector3(.313,.306,-.004),
		"seat": Vector3(.200,.770,-.030), "carry_at": Vector3(.200,.795,-.030), "carry_hand": Vector3(.00,-.06,.75), "hang": 21., "armpit": .555, "soft": .045, "neck": .775, "head": Vector3(.790,-.55,.030), "waist": .060,
		"gap": [Vector2(.22,.250),Vector2(.32,.233),Vector2(.38,.230),Vector2(.44,.213),Vector2(.50,.197),Vector2(.56,.196),Vector2(.60,.193),Vector2(.66,.186),Vector2(.72,.172),Vector2(.78,.150)],
		"leg": Vector4(.113,-.008,.064,.080), "belt": .43, "hips": .062, "rear": .035, "trunk": Vector2(.20,.190), "eye": Vector4(.0488,.8605,.0138,.0195), "lid": Color(.584,.741,.447)},
	"long_male": {"folder": "res://assets/characters/tripo/base/", "file": "long_male", "label": "長身-male", "atlas": "skin_atlas.jpg", "proportions": TALL, "human_hair": Vector3(.41,.420,.018), "back": .012, "human": true, "cloth": "dark", "vest": 0.,
		"hip": Vector3(.058,.500,.005), "knee": Vector3(.072,.285,-.003), "ankle": Vector3(.092,.055,-.021),
		"shoulder": Vector3(.112,.765,-.018), "elbow": Vector3(.147,.636,-.025), "wrist": Vector3(.171,.500,.009), "grip": Vector3(.158,.425,.032),
		"seat": Vector3(.112,.805,-.010), "carry_at": Vector3(.095,.812,-.012), "carry_hand": Vector3(.00,-.12,.58), "hang": 13., "armpit": .690, "soft": .020, "neck": .845, "head": Vector3(.882,-.50,.016), "neck_turn": Vector3(.884,-.66,.050), "waist": .0,
		"gap": [Vector2(.33,.400),Vector2(.355,.128),Vector2(.41,.128),Vector2(.43,.117),Vector2(.50,.121),Vector2(.53,.116),Vector2(.57,.105),Vector2(.60,.100),Vector2(.64,.097),Vector2(.72,.095),Vector2(.80,.085)],
		"leg": Vector4(.060,.005,.050,.060), "belt": 0., "hips": .0, "rear": .0, "trunk": Vector2(.095,.090), "eye": Vector4(.0262,.9185,.0165,.0190), "eye_shape": Vector2(.50,.16), "lid": Color(.970,.698,.512)},
	"long_female": {"folder": "res://assets/characters/tripo/base/", "file": "long_female", "label": "長身-female", "proportions": TALL, "human_hair": Vector3(.41,.420,.014), "back": .020, "human": true, "cloth": "blue", "vest": .84, "vest_edge": Vector2(.090,.125),
		"hip": Vector3(.058,.500,-.004), "knee": Vector3(.070,.285,-.010), "ankle": Vector3(.091,.055,-.027),
		"shoulder": Vector3(.102,.762,-.015), "elbow": Vector3(.131,.636,-.034), "wrist": Vector3(.163,.500,-.001), "grip": Vector3(.152,.428,.016),
		"seat": Vector3(.098,.803,-.010), "carry_at": Vector3(.083,.812,-.012), "carry_hand": Vector3(.00,-.12,.58), "hang": 13., "armpit": .690, "soft": .018, "neck": .845, "head": Vector3(.882,-.55,.016), "neck_turn": Vector3(.884,-.66,.050), "waist": .0,
		"gap": [Vector2(.33,.400),Vector2(.355,.125),Vector2(.41,.125),Vector2(.43,.120),Vector2(.50,.122),Vector2(.53,.115),Vector2(.57,.100),Vector2(.60,.090),Vector2(.64,.086),Vector2(.68,.084),Vector2(.72,.080),Vector2(.80,.072)],
		"leg": Vector4(.060,-.005,.050,.060), "belt": 0., "hips": .0, "rear": .0, "trunk": Vector2(.090,.095), "eye": Vector4(.0262,.9185,.0165,.0190), "eye_shape": Vector2(.42,.25), "scar_depth": .0717, "lid": Color(.985,.712,.535)},
}
## What is different from the body it is "of". fit: the scale, the height and the depth of the source over that body's.
## red: its skin as painted, and a tail. cloth: what is clothing and not body by its colour: "leather", "dark", "blue" or none.
## vest: below this height clothing stays on the trunk, by part of its weight from vest_edge.x to .y sideways.
## collar: outside of x and below y nothing belongs to the head. cape: cloth behind this depth hangs down the back.
## human_face (none at present): its own head has the eyes, the brows and the mouth of the human mini drawn on it (mini.gdshader), in place
## of its blank eyes and its tusks: the scale, the height and the depth of the human's face there, in the joints' metres.
## human_hair, human_beard: it is a human, in any colour of skin, and wears theirs: the same for the hair, which goes by the skull, and for the modelled beards, by the jaw.
## head_of: it is armour for that body, and came with a head of its own, which is taken off it (_mark): all above rim.x, the painted
## features of the face (up to rim.y from the middle, above rim.z and in front of rim.w), and bare skin. The head and the throat of
## the body go in the collar instead (part(), "head"), moved by head_move.
## steel: the mean colour of its plates, which a lower half worn with another armour takes over.
## train: how far down the cloth hangs behind the legs.
## side_cloth: it came with one more cloth, behind the left leg, which is taken off it: the height below which there is nothing
## but that cloth, and the one behind the edge of the plates where what is left of it ends.
## features: the EYES can be painted on its face. The EYEPATCH and the other ears are for the tall humans too: see patched().
## waistline: the height of the upper edge of its belt in the middle, and how much higher that is at the sides: see lower().
## drape: below x the plates end, and there is nothing but the loose cloth before y and behind z, down to w; the thighs touch the one behind.
## model: the file, for an armour that tools/asset_gen/character_pipeline/split_tall_armor.py has split from that head already. It has no "rim".
## thighs: its trousers are shorts over bare thighs and stockings: the heights of the top of the stockings and of the hem of the
## shorts. stocking: their colour. The cloth of the trousers is marked in trousers.png beside the model, by mark_tall_trousers.py there.
## bare: it leaves skin bare, marked in skin.png beside the model by mark_tall_skin.py there, which takes the colour of the head's.
## throat, throat_end: how the neck of the head is drawn in to fit the collar, as in the shader.
## front: (height, depth) of a line before which nothing belongs to an arm: the bust and loose cloth reach out as far as those.
## sash: the black cloth that hangs from it on the right, which swings as a skirt does: out beyond x and before y, from z up to w.
## lap: how much higher than its waistline the belt of another lower half is worn with it, over the edge of its bare skin.
## tuck: how much higher its own belt is worn under the edge of another upper half.
## torso: nothing is worn above the waist: the whole body goes in it down to this height, in place of the head.
## hem: above this height clothing between the legs is skirt. crown: how a part worn on the head is moved and scaled.
const VARIANTS := {
	"orc_sub": {"of": "orc", "file": "orc_subspecies", "label": "オーク亜種", "fit": Vector3(.972,.0,.1237), "red": true, "cloth": "leather", "vest": 0.,
		"seat": Vector3(.195,.648,-.030), "carry_at": Vector3(.180,.672,-.030), "eye": Vector4(.081,.799,.0255,.034), "lid": Color(.871,.259,.255)},
	"high_orc_sub": {"of": "high_orc", "file": "high-orc_subspecies", "label": "ハイオーク亜種", "fit": Vector3(.997,-.003,.1008), "red": true, "cloth": "leather", "vest": 0.,
		"eye": Vector4(.0525,.851,.0150,.0205), "lid": Color(.810,.271,.251)},
	"tough": {"of": "high_orc", "folder": "res://assets/characters/tripo/base/", "file": "tough_male", "label": "人間 - 強靭", "fit": Vector3(1.,.0,.010), "cloth": "dark", "vest": 0., "belt": 0.,
		"eye": Vector4(.0510,.860,.0150,.0210), "features": true, "lid": Color(.93,.70,.51), "human_hair": Vector3(.73,.290,.042), "human_beard": Vector3(.90,.182,.040)},
	"tough_0001": {"of": "high_orc", "folder": "res://assets/characters/tripo/armor/", "file": "tough_0001", "label": "強靭 - 鎧0001", "steel": Vector3(0.655,0.627,0.583), "fit": Vector3(1.,.0,.010), "vest": 0., "hem": .30, "head_of": "tough", "head_move": Vector3(0,0,-.015), "rim": Vector4(.835,.085,.762,.050),
		"shoulder": Vector3(.225,.690,-.050), "elbow": Vector3(.295,.540,-.042), "wrist": Vector3(.338,.390,-.002), "grip": Vector3(.313,.306,.022),
		"seat": Vector3(.215,.790,-.040), "carry_at": Vector3(.215,.825,-.040), "hang": 25., "armpit": .570,
		"gap": [Vector2(.20,.400),Vector2(.23,.250),Vector2(.34,.240),Vector2(.38,.250),Vector2(.42,.245),Vector2(.46,.207),Vector2(.50,.193),Vector2(.54,.190),Vector2(.60,.178),Vector2(.66,.180),Vector2(.72,.172),Vector2(.78,.145)],
		"leg": Vector4(.105,.000,.095,.125), "hips": .080, "rear": .050, "trunk": Vector2(.22,.190),
		"eye": Vector4(.0510,.860,.0150,.0210), "lid": Color(.93,.70,.51), "human_hair": Vector3(.73,.290,.027), "human_beard": Vector3(.90,.182,.025)},
	"tough_0002": {"of": "tough_0001", "file": "tough_0002", "label": "強靭 - 鎧0002", "steel": Vector3(0.641,0.648,0.659), "leg": Vector4(.105,.000,.095,.115), "train": .04, "side_cloth": Vector2(.263, .279)},
	"long_male_0001": {"of": "long_male", "folder": "res://assets/characters/tripo/armor/", "file": "long_0001", "label": "長身 - 鎧0001", "steel": Vector3(0.619,0.593,0.563), "cloth": "", "hem": .46, "head_of": "long_male", "head_move": Vector3.ZERO, "model": "armor",
		"waistline": Vector2(.595,.0075), "drape": Vector4(.40,0,0,9),
		"shoulder": Vector3(.114,.765,-.024), "elbow": Vector3(.153,.636,-.030), "wrist": Vector3(.177,.500,.007), "grip": Vector3(.163,.425,.034),
		"seat": Vector3(.112,.832,-.020), "carry_at": Vector3(.095,.858,-.022), "hang": 17.,
		"gap": [Vector2(.33,.400),Vector2(.365,.140),Vector2(.40,.144),Vector2(.43,.1335),Vector2(.46,.133),Vector2(.49,.139),Vector2(.52,.138),Vector2(.55,.130),Vector2(.58,.120),Vector2(.60,.104),Vector2(.63,.099),Vector2(.66,.103),Vector2(.68,.100),Vector2(.72,.095),Vector2(.80,.085)],
		"leg": Vector4(.055,.002,.066,.074), "belt": .56, "hips": .035, "rear": .020, "trunk": Vector2(.125,.110)},
	"long_male_0002": {"of": "long_male_0001", "file": "long_0002", "label": "長身 - 鎧0002", "steel": Vector3(0.623,0.624,0.633), "waistline": Vector2(.587,.0055), "drape": Vector4(.40,.068,-.047,.30), "train": .18},
	# The same armours with the woman's head in the collar, and her thighs bare.
	"long_female_0001": {"of": "long_male_0001", "label": "長身-female - 鎧0001", "thighs": Vector2(.338,.420), "stocking": Vector3(.150,.240,.410), "human_hair": Vector3(.41,.420,.014), "head_of": "long_female", "lid": Color(.985,.712,.535)},
	"long_female_0002": {"of": "long_male_0002", "label": "長身-female - 鎧0002", "thighs": Vector2(.338,.420), "stocking": Vector3(.290,.255,.215), "human_hair": Vector3(.41,.420,.014), "head_of": "long_female", "lid": Color(.985,.712,.535)},
	# Clothes made for the woman. lid: the skin as it is painted on them.
	"long_female_0003": {"of": "long_female", "folder": "res://assets/characters/tripo/armor/", "file": "long_0003", "label": "長身-female - 軽装0003", "steel": Vector3(0.619,0.600,0.585), "fit": Vector3(1.,.0,.012), "cloth": "", "vest": 0., "head_of": "long_female", "head_move": Vector3.ZERO, "model": "armor",
		"bare": true, "sharp": .0006, "throat": Vector4(-.002,.0285,.0285,.846), "throat_end": Vector2(.800,.826), "waistline": Vector2(.582,.008),
		"hip": Vector3(.058,.500,.002), "knee": Vector3(.063,.285,-.006), "ankle": Vector3(.084,.055,-.020),
		"shoulder": Vector3(.094,.762,-.020), "elbow": Vector3(.106,.636,-.029), "wrist": Vector3(.156,.500,.002), "grip": Vector3(.155,.428,.018),
		"seat": Vector3(.085,.800,-.010), "carry_at": Vector3(.075,.806,-.012),
		"gap": [Vector2(.33,.400),Vector2(.355,.126),Vector2(.42,.127),Vector2(.44,.125),Vector2(.46,.128),Vector2(.48,.1305),Vector2(.50,.1315),Vector2(.5324,.1198),Vector2(.5402,.1172),Vector2(.5495,.1139),Vector2(.5541,.1115),Vector2(.557,.1100),Vector2(.560,.1035),Vector2(.57,.0955),Vector2(.59,.0865),Vector2(.62,.0735),Vector2(.64,.0715),Vector2(.66,.071),Vector2(.68,.0705),Vector2(.70,.0775),Vector2(.72,.0775),Vector2(.76,.068),Vector2(.80,.060)],
		"hips": .0, "rear": .005, "trunk": Vector2(.100,.095), "lid": Color(.957,.796,.706)},
	"long_female_0004": {"of": "long_female", "folder": "res://assets/characters/tripo/armor/", "file": "long-0004", "label": "長身-female - 軽装0004", "cloth": "", "vest": 0., "head_of": "long_female", "head_move": Vector3.ZERO, "model": "armor",
		"bare": true, "sharp": .0006, "throat": Vector4(-.002,.031,.031,.838), "throat_end": Vector2(.796,.814), "waistline": Vector2(.5855,.014), "lap": .004, "tuck": .013, "sash": Vector4(.047,.040,.165,.545),
		"hip": Vector3(.058,.500,.002), "knee": Vector3(.070,.285,-.006), "ankle": Vector3(.095,.055,-.021),
		"shoulder": Vector3(.091,.762,-.020), "elbow": Vector3(.114,.636,-.033), "wrist": Vector3(.156,.500,-.003), "grip": Vector3(.159,.428,.020),
		"seat": Vector3(.088,.797,-.014), "carry_at": Vector3(.078,.804,-.014), "hang": 16.,
		"gap": [Vector2(.33,.400),Vector2(.365,.140),Vector2(.40,.138),Vector2(.42,.132),Vector2(.46,.129),Vector2(.48,.128),Vector2(.50,.122),Vector2(.52,.1175),Vector2(.54,.110),Vector2(.56,.103),Vector2(.58,.0935),Vector2(.60,.0835),Vector2(.62,.078),Vector2(.64,.0755),Vector2(.68,.0748),Vector2(.70,.0755),Vector2(.72,.0765),Vector2(.76,.068),Vector2(.80,.060)],
		"front": [Vector2(.40,.047),Vector2(.44,.043),Vector2(.50,.037),Vector2(.55,.033),Vector2(.60,.010),Vector2(.66,.003),Vector2(.745,.003),Vector2(.775,.040)],
		"hips": .006, "rear": .005, "trunk": Vector2(.105,.095), "lid": Color(.961,.788,.686)},
	# The same below the waist of the man, whose trunk and arms are bare. lower.glb has nothing else in it, and no arms.
	"long_male_0004": {"of": "long_male", "folder": "res://assets/characters/tripo/armor/", "file": "long-0004", "label": "長身 - 軽装0004", "cloth": "", "vest": 0., "head_of": "long_male", "head_move": Vector3.ZERO, "model": "lower",
		"bare": true, "torso": .562, "waistline": Vector2(.5855,.014), "lap": .004, "tuck": .013, "sash": Vector4(.047,.040,.165,.545), "gap": [Vector2(0,9),Vector2(1,9)],
		"hang": 16., "hips": .006, "rear": .005, "trunk": Vector2(.105,.095), "lid": Color(.961,.788,.686)},
	"orc_mage_0001": {"of": "orc", "file": "orc_mage_0001", "label": "オーク魔術師", "fit": Vector3(1.,.0,.020), "cloth": "dark", "vest": 0.,
		"shoulder": Vector3(.190,.575,-.050), "elbow": Vector3(.250,.487,-.055), "wrist": Vector3(.318,.392,-.020), "grip": Vector3(.325,.313,.000),
		"seat": Vector3(.170,.690,-.030), "carry_at": Vector3(.165,.690,-.030), "hang": 25., "armpit": .490, "neck": .625, "head": Vector3(.625,-.20,.020), "collar": Vector2(.150,.735), "cape": -.095, "hem": .17,
		"gap": [Vector2(.20,.320),Vector2(.32,.285),Vector2(.38,.258),Vector2(.44,.215),Vector2(.50,.180),Vector2(.56,.172),Vector2(.64,.165)],
		"leg": Vector4(.107,-.018,.072,.082), "hips": .075, "rear": .075, "trunk": Vector2(.22,.170), "eye": Vector4(.075,.786,.0225,.0295), "lid": Color(.584,.722,.459), "crown": Vector4(0.,.010,-.005,1.)},
	"orc_warrior_0001": {"of": "orc", "file": "orc_warrior_0001", "label": "オーク戦士0001", "fit": Vector3(1.,.0,.015), "cloth": "leather", "vest": .72, "vest_edge": Vector2(.14,.27),
		"seat": Vector3(.195,.695,-.030), "carry_at": Vector3(.180,.705,-.035), "neck": .610, "head": Vector3(.612,-.20,.016), "cape": -.130, "rear": .055,
		"hips": .060, "eye": Vector4(.086,.757,.0270,.0340), "lid": Color(.635,.788,.612), "crown": Vector4(0.,.006,.0,.930)},
	"orc_warrior_0002": {"of": "orc", "file": "orc_warrior_0002", "label": "オーク戦士0002", "fit": Vector3(1.03,.002,.030), "cloth": "leather", "vest": .67,
		"shoulder": Vector3(.185,.565,-.060), "elbow": Vector3(.242,.462,-.063), "wrist": Vector3(.298,.368,-.030), "grip": Vector3(.290,.290,-.009),
		"seat": Vector3(.185,.660,-.030), "carry_at": Vector3(.170,.672,-.030), "neck": .615, "head": Vector3(.618,-.20,.014), "collar": Vector2(.130,.690), "cape": -.095,
		"gap": [Vector2(.20,.255),Vector2(.32,.232),Vector2(.41,.190),Vector2(.45,.180),Vector2(.50,.170),Vector2(.56,.155),Vector2(.64,.140)],
		"rear": .070, "hips": .060, "eye": Vector4(.069,.738,.0225,.0300), "lid": Color(.592,.741,.471), "crown": Vector4(0.,-.005,-.005,.930)},
}
## The outfits of each body as the recipes save them (mini_model.gd, "orc_outfit" and so on), and the bodies that are them.
const OUTFITS := {
	"orc": {"mage_0001": "orc_mage_0001", "warrior_0001": "orc_warrior_0001", "warrior_0002": "orc_warrior_0002"},
	"tough": {"armor_0001": "tough_0001", "armor_0002": "tough_0002"},
	"long_male": {"armor_0001": "long_male_0001", "armor_0002": "long_male_0002", "armor_0004": "long_male_0004"},
	"long_female": {"armor_0001": "long_female_0001", "armor_0002": "long_female_0002", "armor_0003": "long_female_0003", "armor_0004": "long_female_0004"},
}
## The bodies whose outfits are armours of one cut, parted at the belt to wear the lower half of another ("tough_lower" and so on).
const PARTED := ["tough", "long_male", "long_female"]
## The height of the upper edge of the belt there, for those without a "waistline".
const WAIST := Vector2(.467, 0)
## The designs painted on a face, by eye_design and eyepatch in the shader.
const EYEPATCH := "res://assets/characters/tripo/base/tough_male/face/eyepatch_0001.png"
## The eyes, from eye_design 1 on. Pixels of the drawing (see orc_body.gdshader), the same for both eyes. window: what the picture
## covers. eye: the middle and the half axes of what a blink changes. top: the height of the open lid at that middle, and its
## slope towards the temple. shut: the same of the shut lid, and how far that sags.
const EYES: Array[Dictionary] = [
	{"paint": "res://assets/characters/tripo/base/tough_male/face/eyes_0002.png", "label": "にらみ目", "window": Vector4(-145,400,290,130),
		"eye": Vector4(79,440,37,38), "top": Vector2(436.5,-.12), "shut": Vector3(456,0,9)},
	{"paint": "res://assets/characters/tripo/base/tough_male/face/eyes_0003.png", "label": "太眉にらみ", "window": Vector4(-145,352,290,178),
		"eye": Vector4(79,440,40,28), "top": Vector2(434,-.20), "shut": Vector3(454,0,8)},
	{"paint": "res://assets/characters/tripo/base/tough_male/face/eyes_0004.png", "label": "縦長の瞳", "window": Vector4(-145,352,290,178),
		"eye": Vector4(85,440,52,25), "top": Vector2(430,-.30), "shut": Vector3(448,-.22,6)},
	{"paint": "res://assets/characters/tripo/base/tough_male/face/eyes_0005.png", "label": "半目", "window": Vector4(-145,352,290,178),
		"eye": Vector4(82,440,45,30), "top": Vector2(432,0), "shut": Vector3(455,0,8)},
]
## The mouths after the four with and without the painted tusks ("tough_mouth" of mini_model.gd), all in one window of the drawing.
const MOUTHS: Array[Dictionary] = [
	{"paint": "res://assets/characters/tripo/base/tough_male/face/mouth_0001.png", "label": "むっつり"},
	{"paint": "res://assets/characters/tripo/base/tough_male/face/mouth_0002.png", "label": "ニヤリ"},
	{"paint": "res://assets/characters/tripo/base/tough_male/face/mouth_0003.png", "label": "への字"},
	{"paint": "res://assets/characters/tripo/base/tough_male/face/mouth_0004.png", "label": "食いしばり"},
]
const TUSKS := 4
## The eyes, the brows and the mouths of the tall humans, 0 for those they were made with: cut out of the front views of the long
## hair by tools/asset_gen/character_pipeline/extract_tall_face.py, in the pixels of those. The eyes are as EYES.
## parts: the eyes taken apart, for the sliders. iris: its middle, its radius, and the tone in it that takes the colour picked. lashes: where
## longer ones grow from, three on the upper lid and three on the lower one. tone: that of the fill of a brow.
const TALL_FACE := "res://assets/characters/tripo/base/long_female/face/"
const TALL_EYES: Array[Dictionary] = [
	{"paint": TALL_FACE + "eyes_0001.png", "label": "切れ長", "window": Vector4(-160,40,320,80),
		"eye": Vector4(88,88,44,26), "top": Vector2(65,-.04), "shut": Vector3(98,-.10,6), "parts": TALL_FACE + "eyes_0001_parts.png", "iris": Vector4(86.5,82.75,20.75,.62),
		"lashes": [Vector2(101,64), Vector2(118,63.5), Vector2(132,64.5), Vector2(105,103), Vector2(114,98.5), Vector2(122,92.5)]},
	{"paint": TALL_FACE + "eyes_0002.png", "label": "ぱっちり", "window": Vector4(-160,40,320,80),
		"eye": Vector4(88,90,46,28), "top": Vector2(65,-.02), "shut": Vector3(101,-.10,6), "parts": TALL_FACE + "eyes_0002_parts.png", "iris": Vector4(84.55,84.5,21.25,.60),
		"lashes": [Vector2(104,63.5), Vector2(118,65), Vector2(131,66.5), Vector2(102.5,106), Vector2(111,102), Vector2(118,97)]},
	{"paint": TALL_FACE + "eyes_0003.png", "label": "涼しげ", "window": Vector4(-160,40,320,80),
		"eye": Vector4(101,86,55,50), "top": Vector2(66.5,0), "shut": Vector3(99,-.04,8), "parts": TALL_FACE + "eyes_0003_parts.png", "iris": Vector4(92.5,82.9,21.75,.60),
		"lashes": [Vector2(115,69.5), Vector2(131,70), Vector2(145,71), Vector2(114,103.5), Vector2(125,98), Vector2(134,91)]},
	{"paint": TALL_FACE + "eyes_0004.png", "label": "つぶらな瞳（赤茶）", "window": Vector4(-160,30,320,100),
		"eye": Vector4(90,86,62,45), "top": Vector2(47,0), "shut": Vector3(103,-.08,7), "parts": TALL_FACE + "eyes_0004_parts.png", "iris": Vector4(84.05,89.05,26.3,.42),
		"lashes": [Vector2(112,50), Vector2(127,57), Vector2(140,66), Vector2(100,115), Vector2(110.5,110.5), Vector2(119,105)]},
]
const TALL_BROWS: Array[Dictionary] = [
	{"paint": TALL_FACE + "brows_0001.png", "label": "細眉（銀）", "tone": .85},
	{"paint": TALL_FACE + "brows_0002.png", "label": "細眉（亜麻）", "tone": .68},
]
const TALL_MOUTHS: Array[Dictionary] = [
	{"paint": TALL_FACE + "mouth_0001.png", "label": "微笑み"},
	{"paint": TALL_FACE + "mouth_0002.png", "label": "微笑み（つや）"},
]
## Whose ears a broad human can have for its own. The head of the two is the same.
const EAR_DONOR := "high_orc"
## The same ears on the smaller heads of the tall humans: how they are moved, their scale, and "ears_out" in the shader.
const TALL_EARS := Vector4(0, .2634, -.0045, .56)
const TALL_EARS_OUT := Vector3(-.0055, .40, .748)
## How long they are there, from the root to the tip, 1 for as long as on EAR_DONOR.
const TALL_EARS_LENGTH := 1.5
## The subspecies whose horns, spikes and tail a body can wear.
const DONORS := {"orc": "orc_sub", "high_orc": "high_orc_sub"}
## Where those are looked for on it, in the body's metres. horns: the height above which they stand, and the distance
## from the middle beyond which, and above y, they hang down beside the ears; the small ones have their middle within
## "small" of the middle.
const PARTS := {
	"orc_sub": {"horns": .865, "side": Vector2(.215,.78), "small": .135},
	"high_orc_sub": {"horns": .892, "side": Vector2(.160,.80), "small": .100},
}
## The ids these bodies were saved under before.
const RENAMED := {"orc_base_0001": "orc", "orc_base_0002": "high_orc", "orc_claude_0001": "orc", "orc_claude_0002": "high_orc"}
const SHADER := preload("res://scripts/character_edit/orc_body.gdshader")
const ROOT := "res://assets/characters/tripo/enemy/"
## Rounds of averaging with the neighbours, which take the corners of the triangles out of the weights.
const ROUNDS := 5
## And those that smooth the folds of the trousers out of bare thighs.
const THIGH_ROUNDS := 6
## The height of the hips of the human mini (mini_combat.gd).
const HIP := .33
## Over how much of the arm the elbow and the wrist are stretched out.
const ELBOW := .035
const WRIST := .022

static var _made := {} # id -> [mesh, texture]
static var _shapes := {}
static var _cut := {} # [id, part] -> mesh
static var _designs := {} # path -> texture


## All there is to know of a body, a variant with what it has from the one it is of.
static func shape(id: String) -> Dictionary:
	if SHAPES.has(id): return SHAPES[id]
	if not _shapes.has(id): _shapes[id] = VARIANTS[id].merged(shape(VARIANTS[id].of))
	return _shapes[id]


## The body that wears this one as an outfit, "" for a body of its own.
static func wearer(id: String) -> String:
	for body: String in OUTFITS:
		if id in OUTFITS[body].values(): return body
	return ""


static func has(id: String) -> bool:
	return SHAPES.has(id) or VARIANTS.has(id)


## Whether its skin is in human colours.
static func human(id: String) -> bool:
	return shape(id).has("human") or shape(id).has("human_hair")


## What a slider at 100% is on this body; 1 on those without "proportions", and on the human mini.
static func proportion(id: String, key: String) -> float:
	return shape(id).get("proportions", {}).get(key, 1.) if has(id) else 1.


## How much longer than the human mini's the legs are.
static func legs(s: Dictionary) -> float:
	return s.hip.y / HIP if s.has("hip") else 1.


## A height on a body with legs of its own as the rig has it at rest: the legs drawn together to the length of the human
## mini's, and all above them that much lower. The rig and the shader stretch them out again, as by the slider of the legs.
static func _settle(s: Dictionary, p: Vector3) -> Vector3:
	var longer := legs(s)
	return Vector3(p.x, p.y / longer if p.y < HIP * longer else p.y - HIP * (longer - 1.), p.z)


## The joints of such legs for the rig, the knee and the ankle from the hip; none for the human mini's own.
static func _leg_joints(s: Dictionary) -> Dictionary:
	if not s.has("hip"): return {}
	var hip := _settle(s, s.hip)
	return {"legs": legs(s), "hip": hip + Vector3(0, 0, s.back), "knee": _settle(s, s.knee) - hip, "ankle": _settle(s, s.ankle) - hip}


## The joints as mini_combat.gd's take_shape() wants them.
static func rig(id: String) -> Dictionary:
	var s := shape(id)
	var upper: float = s.shoulder.distance_to(s.elbow)
	var fore: float = s.elbow.distance_to(s.wrist)
	return {"shoulder": _settle(s, s.shoulder) + Vector3(0, 0, s.back), "arm": Vector3(upper, upper + fore, upper + fore + s.wrist.distance_to(s.grip)),
		"neck": _settle(s, Vector3(0, s.neck, 0)).y, "hang": s.hang, "hips": s.hips, "rear": s.rear, "trunk": s.trunk, "seat": _settle(s, s.seat), "carry_at": _settle(s, s.carry_at), "carry_hand": s.carry_hand, "blank_eyes": not s.has("human_face")}.merged(_leg_joints(s))


## The body's mesh and material. part_scene: mini_model.gd's reader of a GLB.
static func make(id: String, part_scene: Callable) -> MeshInstance3D:
	if not _load(id, part_scene): return null
	var s := shape(id)
	var item := _item(id, _halves(id)[0] if s.has("human_face") else _made[id][0], s)
	_give_eyes(item, s)
	return item


static func _give_eyes(item: MeshInstance3D, s: Dictionary) -> void:
	var eye := _settle(s, Vector3(s.eye.x, s.eye.y, 0))
	item.material_override.set_shader_parameter("eye_place", Vector4(eye.x, eye.y, s.eye.z, s.eye.w))
	item.material_override.set_shader_parameter("eye_shape", s.get("eye_shape", Vector2(1, 0)))
	if s.has("scar_depth"): item.material_override.set_shader_parameter("scar_depth", s.scar_depth)
	item.material_override.set_shader_parameter("lid_color", Vector3(s.lid.r, s.lid.g, s.lid.b))
	if not (s.has("features") or s.has("human")): return
	item.material_override.set_shader_parameter("eyepatch_paint", _design(EYEPATCH))


## Paints the eyes of EYES, or of another list, on a face, 0 for those it was made with.
static func paint_eyes(face: MeshInstance3D, design: int, from := EYES) -> void:
	var material: ShaderMaterial = face.material_override
	material.set_shader_parameter("eye_design", design)
	if design == 0: return
	var eyes := from[design - 1]
	material.set_shader_parameter("eye_design_paint", _design(eyes.paint))
	for key: String in ["window", "eye", "top", "shut"]: material.set_shader_parameter("design_" + key, eyes[key])


## The mouth it was made with, without the tusks of the bits in "mouth" (1 the right one, 2 the left one), or one of MOUTHS.
static func paint_mouth(face: MeshInstance3D, mouth: int) -> void:
	var material: ShaderMaterial = face.material_override
	material.set_shader_parameter("tusks_off", mouth if mouth < TUSKS else 0)
	material.set_shader_parameter("mouth_design", mouth >= TUSKS)
	if mouth >= TUSKS: material.set_shader_parameter("mouth_paint", _design(MOUTHS[mouth - TUSKS].paint))


## Paints the eyes, the brows and the mouth picked for a tall human, 0 for its own. human_eyes: those of the human mini instead, which the
## shader has from its "shape" and so on. iris_tint, brow_tint: in the colours "eye" and "brow_color", and not as they are painted.
static func paint_tall(face: MeshInstance3D, eyes: int, brows: int, mouth: int, human_eyes := false, iris_tint := false, brow_tint := false) -> void:
	paint_eyes(face, maxi(eyes, 1) if human_eyes else eyes, TALL_EYES)
	var material: ShaderMaterial = face.material_override
	material.set_shader_parameter("human_eyes", human_eyes)
	material.set_shader_parameter("iris_tint", iris_tint)
	material.set_shader_parameter("brow_tint", brow_tint)
	if eyes > 0:
		var design := TALL_EYES[eyes - 1]
		material.set_shader_parameter("eye_parts", _design(design.parts))
		material.set_shader_parameter("design_iris", design.iris)
		material.set_shader_parameter("design_lashes", PackedVector2Array(design.lashes))
	if brows > 0: material.set_shader_parameter("brow_tone", TALL_BROWS[brows - 1].tone)
	material.set_shader_parameter("brow_design", brows > 0)
	if brows > 0: material.set_shader_parameter("brow_design_paint", _design(TALL_BROWS[brows - 1].paint))
	material.set_shader_parameter("mouth_design", mouth > 0)
	if mouth > 0: material.set_shader_parameter("mouth_paint", _design(TALL_MOUTHS[mouth - 1].paint))


## The ears of EAR_DONOR in the skin of a human. Its head lays its own down for them ("ears_off"); orc_body.gdshader trims what is round them.
static func ears(id: String, part_scene: Callable) -> MeshInstance3D:
	if not _load(EAR_DONOR, part_scene): return null
	if not _cut.has([EAR_DONOR, "ears"]):
		var arrays := (_made[EAR_DONOR][0] as ArrayMesh).surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var kept := PackedInt32Array()
		for i in range(0, indices.size(), 3):
			var box := AABB(points[indices[i]], Vector3.ZERO).expand(points[indices[i + 1]]).expand(points[indices[i + 2]])
			if box.end.y > .82 and box.position.y < .91 and maxf(box.end.x, -box.position.x) > .085 and box.end.z > -.03 and box.position.z < .056: kept.append_array(indices.slice(i, i + 3))
		_cut[[EAR_DONOR, "ears"]] = _only(arrays, kept)
	var s := shape(id)
	var item := _item(EAR_DONOR, _cut[[EAR_DONOR, "ears"]], s)
	_give_eyes(item, shape(s.get("head_of", id)))
	var green: Color = shape(EAR_DONOR).lid
	item.material_override.set_shader_parameter("human_skin", true)
	item.material_override.set_shader_parameter("ears_only", true)
	item.material_override.set_shader_parameter("ears_skin", Vector3(green.r, green.g, green.b))
	var move: Vector3 = s.get("head_move", Vector3.ZERO)
	var place := Vector4(0, 0, 0, 1)
	if s.has("human"):
		place = TALL_EARS
		item.material_override.set_shader_parameter("ears_out", TALL_EARS_OUT)
		item.material_override.set_shader_parameter("ears_length", TALL_EARS_LENGTH)
		item.material_override.set_shader_parameter("plain_face", true)
	item.material_override.set_shader_parameter("crown", place + Vector4(move.x, move.y, move.z, 0))
	return item


## Whether the head above this body can have the EYEPATCH and the other ears.
static func patched(id: String) -> bool:
	return has(id) and (featured(id) or shape(id).has("human"))


## Whether the EYES and the MOUTHS can be painted on the face above this body.
static func featured(id: String) -> bool:
	return has(id) and shape(shape(id).get("head_of", id)).has("features")


## Whether TALL_EYES, TALL_BROWS and TALL_MOUTHS can be painted on it.
static func tall(id: String) -> bool:
	return has(id) and shape(id).has("human")


static func _design(path: String) -> Texture2D:
	if not _designs.has(path):
		# Seen from afar on the map: with mipmaps, however it was imported.
		var image := (load(path) as Texture2D).get_image() if ResourceLoader.exists(path) else Image.load_from_file(ProjectSettings.globalize_path(path))
		if image.is_compressed(): image.decompress()
		image.generate_mipmaps()
		_designs[path] = ImageTexture.create_from_image(image)
	return _designs[path]


## The head and the throat of the body that an armour is for, in its collar, or all of it above the waist ("torso").
static func head(id: String, part_scene: Callable) -> MeshInstance3D:
	var s := shape(id)
	var wearing: String = s.head_of
	if not _load(wearing, part_scene): return null
	if s.has("torso"):
		var torso := _item(wearing, _made[wearing][0], s)
		_give_eyes(torso, shape(wearing))
		torso.material_override.set_shader_parameter("half", 1)
		torso.material_override.set_shader_parameter("waist_cut", _settle(s, Vector3(0, s.torso, 0)).y)
		torso.material_override.set_shader_parameter("waist_rise", 0.)
		return torso
	if not _cut.has([wearing, "head"]):
		var arrays := (_made[wearing][0] as ArrayMesh).surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var kept := PackedInt32Array()
		var low := .62 if shape(wearing).has("human") else .68
		for i in range(0, indices.size(), 3):
			var p := points[indices[i]]
			if p.y > low and absf(p.x) < .16: kept.append_array(indices.slice(i, i + 3))
		_cut[[wearing, "head"]] = _only(arrays, kept)
	var item := _item(wearing, _cut[[wearing, "head"]], s)
	_give_eyes(item, shape(wearing))
	item.material_override.set_shader_parameter("throat_only", true)
	for key: String in ["throat", "throat_end"]:
		if s.has(key): item.material_override.set_shader_parameter(key, s[key])
	var move: Vector3 = s.head_move
	item.material_override.set_shader_parameter("crown", Vector4(move.x, move.y, move.z, 1))
	return item


## What another armour of the same cut has below the waist. The one it is worn with leaves that out ("half").
static func lower(id: String, other: String, part_scene: Callable) -> MeshInstance3D:
	if not _load(other, part_scene): return null
	var item := _item(other, _made[other][0], shape(id))
	item.material_override.set_shader_parameter("half", 2)
	if shape(id).has("steel") and shape(other).has("steel"): item.material_override.set_shader_parameter("steel_gain", shape(id).steel / shape(other).steel)
	# Its belt comes up to where the other one's was.
	item.material_override.set_shader_parameter("waist_lift", shape(id).get("waistline", WAIST).x + shape(id).get("lap", 0.) + shape(other).get("tuck", 0.) - shape(other).get("waistline", WAIST).x)
	return item


## The head of a body with a human face as [mesh, texture], for mini.gdshader: all that moves with the head alone.
static func face(id: String, part_scene: Callable) -> Array:
	return [_halves(id)[1], _made[id][1]] if _load(id, part_scene) else []


## The marked mesh without its head, and the head.
static func _halves(id: String) -> Array:
	if not _cut.has([id, "halves"]):
		var source: ArrayMesh = _made[id][0]
		var arrays := source.surface_get_arrays(0)
		var normals: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM1]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var halves := [PackedInt32Array(), PackedInt32Array()]
		for i in range(0, indices.size(), 3):
			var least := 1.
			for k in 3: least = minf(least, normals[indices[i + k] * 4 + 3])
			halves[1 if least > .9999 else 0].append_array(indices.slice(i, i + 3))
		_cut[[id, "halves"]] = halves.map(func(kept: PackedInt32Array) -> ArrayMesh:
			arrays[Mesh.ARRAY_INDEX] = kept
			var result := ArrayMesh.new()
			result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, _format(arrays))
			return result)
	return _cut[[id, "halves"]]


## The horns ("horns" both pairs, "curled", "small"), the spikes or the tail of the subspecies, on the joints of the body.
static func part(id: String, which: String, part_scene: Callable) -> MeshInstance3D:
	var s := shape(id)
	var donor: String = DONORS[s.get("of", id)]
	if not _load(donor, part_scene): return null
	if not _cut.has([donor, which]): _cut[[donor, which]] = _cut_out(donor, which)
	# Painted as the subspecies is, hung on the body that wears it.
	var item := _item(donor, _cut[[donor, which]], s)
	item.material_override.set_shader_parameter("soft_head", false)
	if which != "tail": item.material_override.set_shader_parameter("crown", s.get("crown", Vector4(0, 0, 0, 1)))
	return item


static func _load(id: String, part_scene: Callable) -> bool:
	if not _made.has(id):
		var s := shape(id)
		var scene: Node = part_scene.call(s.get("folder", ROOT) + s.file + "/" + s.get("model", "model") + ".glb")
		if scene == null: return false
		var source: MeshInstance3D = scene if scene is MeshInstance3D else scene.find_children("*", "MeshInstance3D", true, false)[0]
		var texture := (source.get_active_material(0) as BaseMaterial3D).albedo_texture
		if SHAPES.get(id, {}).has("atlas"): texture = load(s.folder + s.file + "/" + s.atlas)
		_made[id] = [_mark(source.mesh, texture, s), texture]
		scene.free()
	return true


static func _item(paint: String, mesh: ArrayMesh, s: Dictionary) -> MeshInstance3D:
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("atlas", _made[paint][1])
	material.set_shader_parameter("skin_red", shape(paint).get("red", false))
	var upper: float = s.shoulder.distance_to(s.elbow)
	var fore: float = s.elbow.distance_to(s.wrist)
	material.set_shader_parameter("own_shoulder", _settle(s, s.shoulder) + Vector3(0, 0, s.back))
	material.set_shader_parameter("arm_landmarks", Vector3(upper, upper + fore, upper + fore + s.wrist.distance_to(s.grip)))
	material.set_shader_parameter("own_neck", _settle(s, Vector3(0, s.neck, 0)).y)
	material.set_shader_parameter("human_skin", human(paint))
	material.set_shader_parameter("plain_face", shape(paint).has("human"))
	var leg := _leg_joints(s)
	if not leg.is_empty():
		material.set_shader_parameter("own_legs", leg.legs)
		material.set_shader_parameter("own_hip", Vector2(leg.hip.x, leg.hip.z))
		material.set_shader_parameter("own_knee", leg.knee)
		material.set_shader_parameter("own_ankle", leg.ankle)
	material.set_shader_parameter("armored", shape(paint).has("head_of"))
	if shape(paint).has("thighs"):
		var thighs: Vector2 = shape(paint).thighs
		material.set_shader_parameter("bare_thighs", true)
		material.set_shader_parameter("trousers", _design(shape(paint).folder + shape(paint).file + "/trousers.png"))
		material.set_shader_parameter("thigh_ends", Vector2(_settle(s, Vector3(0, thighs.x, 0)).y, _settle(s, Vector3(0, thighs.y, 0)).y))
		material.set_shader_parameter("stocking", shape(paint).stocking)
	if shape(paint).has("bare"):
		var painted: Color = shape(paint).lid
		material.set_shader_parameter("bare_skin", true)
		material.set_shader_parameter("skin_places", _design(shape(paint).folder + shape(paint).file + "/skin.png"))
		material.set_shader_parameter("lid_color", Vector3(painted.r, painted.g, painted.b))
	var waistline: Vector2 = shape(paint).get("waistline", WAIST)
	material.set_shader_parameter("waist_cut", _settle(s, Vector3(0, waistline.x, 0)).y)
	material.set_shader_parameter("waist_rise", waistline.y)
	material.set_shader_parameter("skin_below", .02 if shape(paint).has("lap") else 0.)
	material.set_shader_parameter("own_waist", s.waist)
	material.set_shader_parameter("arm_hang", deg_to_rad(s.hang))
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.material_override = material
	item.extra_cull_margin = 1.
	return item


static func _gap(line: Array, y: float) -> float:
	for i in range(1, line.size()):
		if y < line[i].x: return lerpf(line[i-1].y, line[i].y, clampf((y - line[i-1].x) / (line[i].x - line[i-1].x), 0., 1.))
	return line[-1].y


static func _pixel(paint: Image, uv: Vector2) -> Color:
	var size := paint.get_size()
	return paint.get_pixel(posmod(int(uv.x * size.x), size.x), posmod(int(uv.y * size.y), size.y))


## As orc_body.gdshader tells the skin.
static func _is_skin(c: Color, red: bool) -> bool:
	var most := maxf(maxf(c.r, c.g), maxf(c.b, .001))
	return (c.r - maxf(c.g, c.b)) / most > .5 if red else (c.g - maxf(c.r, c.b)) / most > .08


## The painted skin of a human, and not the leather on it.
static func _is_human_skin(c: Color) -> bool:
	return c.r > .66 and c.r - c.g > .10 and (c.r - c.b) / c.r > .25


## The tail of a subspecies, and the spikes along it.
static func _is_tail(p: Vector3, skin: bool) -> bool:
	return p.y < .42 and (p.z < -.178 or p.z < -.128 and (skin or p.y < .19))


## The triangles of a marked subspecies that are its horns, its spikes or its tail.
static func _cut_out(id: String, which: String) -> ArrayMesh:
	var source: ArrayMesh = _made[id][0]
	var paint: Image = (_made[id][1] as Texture2D).get_image()
	if paint.is_compressed(): paint.decompress()
	var arrays := source.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var tail: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM2]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var back := Vector3(0, 0, shape(id).back)
	var at: Dictionary = PARTS[id]
	var kept := PackedInt32Array()
	for i in range(0, indices.size(), 3):
		var three := indices.slice(i, i + 3)
		if which == "tail":
			if tail[three[0] * 4 + 3] + tail[three[1] * 4 + 3] + tail[three[2] * 4 + 3] > 2.5: kept.append_array(three)
			continue
		var p := (points[three[0]] + points[three[1]] + points[three[2]]) / 3. - back
		var x := absf(p.x)
		var near: bool = x < .045 and (p.y > .93 or p.z < -.05 and p.y > .45) if which == "spikes" else \
			x > .045 and p.y > at.horns or x > at.side.x and p.y > at.side.y
		var c := _pixel(paint, (uvs[three[0]] + uvs[three[1]] + uvs[three[2]]) / 3.)
		# The horns have dark red in their grooves: out beside the ears there is nothing but them.
		if near and (not _is_skin(c, true) or which != "spikes" and (x > at.side.x + .012 or c.r < .36)): kept.append_array(three)
	return _only(arrays, _pieces(points, kept, which, at.small))


## These triangles of a marked mesh, with only the vertices in use.
static func _only(arrays: Array, kept: PackedInt32Array) -> ArrayMesh:
	var count: int = arrays[Mesh.ARRAY_VERTEX].size()
	var moved := {}
	var order := PackedInt32Array()
	for k in kept.size():
		if not moved.has(kept[k]):
			moved[kept[k]] = order.size()
			order.append(kept[k])
		kept[k] = moved[kept[k]]
	arrays[Mesh.ARRAY_INDEX] = kept
	for channel in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TANGENT, Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3]:
		if arrays[channel] == null: continue
		var all: Variant = arrays[channel]
		var some: Variant = all.duplicate()
		var wide: int = all.size() / count
		some.resize(order.size() * wide)
		for v in order.size():
			for k in wide: some[v * wide + k] = all[order[v] * wide + k]
		arrays[channel] = some
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, _format(arrays))
	return result


## Leaves the specks of ink out of what was found by its colour, and the horns that are not wanted.
static func _pieces(points: PackedVector3Array, kept: PackedInt32Array, which: String, small: float) -> PackedInt32Array:
	var roots := {}
	var top := func(key: Vector3i) -> Vector3i:
		while roots[key] != key: key = roots[key]
		return key
	var keys: Array[Vector3i] = []
	for index in kept:
		var key := Vector3i((points[index] * 20000.).round())
		keys.append(key)
		if not roots.has(key): roots[key] = key
	for i in range(0, keys.size(), 3):
		var a: Vector3i = top.call(keys[i])
		for k in [1, 2]: roots[top.call(keys[i + k])] = a
	var pieces := {}
	for i in range(0, keys.size(), 3):
		var root: Vector3i = top.call(keys[i])
		if not pieces.has(root): pieces[root] = []
		pieces[root].append(i)
	var result := PackedInt32Array()
	var largest := 0
	for piece: Array in pieces.values(): largest = maxi(largest, piece.size())
	for piece: Array in pieces.values():
		if which == "tail" and piece.size() < largest: continue
		if piece.size() < (8 if which == "spikes" else 40): continue
		var middle := 0.
		for i: int in piece: middle += absf(points[kept[i]].x) / piece.size()
		if which == "small" and middle > small or which == "curled" and middle <= small: continue
		for i: int in piece: result.append_array(kept.slice(i, i + 3))
	return result


static func _format(arrays: Array) -> int:
	var format := 0
	for c in 4:
		if arrays[Mesh.ARRAY_CUSTOM0 + c] != null: format |= Mesh.ARRAY_CUSTOM_RGBA_FLOAT << (Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT + c * Mesh.ARRAY_FORMAT_CUSTOM_BITS)
	return format


static func _mark(mesh: Mesh, texture: Texture2D, s: Dictionary) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var paint := texture.get_image()
	if paint.is_compressed(): paint.decompress()
	var count := points.size()
	var fit: Vector3 = s.get("fit", Vector3(1, 0, 0))
	var red: bool = s.get("red", false)
	var cloth: String = s.get("cloth", "")
	var vest: float = s.get("vest", 9.)
	var vest_edge: Vector2 = s.get("vest_edge", Vector2(.215, .215))
	var collar: Vector2 = s.get("collar", Vector2(9, 0))
	var cape: float = s.get("cape", -9.)
	var hem: float = s.get("hem", .12)
	var longer := legs(s)
	var drape: Vector4 = s.get("drape", Vector4(0, 0, 0, 9))
	var sash: Vector4 = s.get("sash", Vector4(9, 0, 0, 0))
	var tails := PackedByteArray()
	tails.resize(count)
	for i in count: points[i] = (points[i] - Vector3(0, fit.y, fit.z)) / fit.x
	if red: indices = _without_scrap(points, indices)
	if s.has("rim"): indices = _headless(points, uvs, indices, paint, s.rim)
	if s.has("side_cloth"): indices = _without_side_cloth(points, indices, s.side_cloth, s.back)
	arrays[Mesh.ARRAY_INDEX] = indices
	# Weights of the arm, the head and the skirt, by where a point lies and whether leather is painted there.
	var weights := PackedVector3Array()
	weights.resize(count)
	for i in count:
		var p := points[i]
		var x := absf(p.x)
		var paint_at := _pixel(paint, uvs[i])
		var leather := paint_at.r - paint_at.g > .12
		var skin := cloth != "" and _is_skin(paint_at, red)
		if cloth == "dark": leather = paint_at.get_luminance() < .5
		if cloth == "blue": leather = paint_at.b > paint_at.r
		if skin: leather = false
		var hangs := p.z < cape and p.y < .62 and not skin and paint_at.get_luminance() < .6
		var line := _gap(s.gap, p.y)
		var soft := lerpf(s.get("sharp", .002), s.soft, smoothstep(s.armpit - .01, s.armpit + .07, p.y))
		var arm := smoothstep(line - soft, line + soft, x)
		if s.has("front"):
			var front := _gap(s.front, p.y)
			arm *= 1. - smoothstep(front - .002, front + .002, p.z)
		var jaw: float = s.head.x + s.head.y * p.z
		var head := smoothstep(jaw - s.head.z, jaw + s.head.z, p.y)
		if x > collar.x and p.y < collar.y: head = 0.
		if s.has("head_of"): head = 0.
		if leather and p.y > s.belt + .05 and p.y < vest and x < vest_edge.y: # the waistcoat stays on the trunk
			arm *= lerpf(.3, 1., clampf((x - vest_edge.x) / maxf(vest_edge.y - vest_edge.x, .0001), 0., 1.))
			head = 0.
		if hangs: arm = 0.
		if red and _is_tail(p, skin):
			tails[i] = 1
			arm = 0.
		arm *= 1. - head
		var skirt := 0.
		if p.y > (s.get("train", .12) if p.z < -.085 else .12 * longer) and p.y < s.belt + .03 and arm < .5:
			var out := Vector2((x - s.leg.x) / s.leg.z, (p.z - s.leg.y) / s.leg.w).length()
			var loose := p.y > drape.w and x < .072 and (p.z > drape.y or p.z < drape.z and (paint_at.get_luminance() > .4 or p.z < drape.z - .006))
			skirt = 1. if loose or p.y > drape.x and (leather and p.y > hem or out > 1. or p.y > .30 * longer) else 0.
		if hangs and p.y < s.belt + .03: skirt = 1.
		if p.x < -sash.x and p.z > sash.y and p.y > sash.z and p.y < sash.w and paint_at.get_luminance() < .4: skirt = 1.
		weights[i] = Vector3(arm, head, skirt)
	weights = _averaged(points, indices, weights)
	if s.has("thighs"): _smooth_thighs(points, normals, uvs, indices, s)
	var shades := PackedFloat32Array() # where the head is shaded as one, for a neck that turns by `neck_turn`
	if s.has("neck_turn") and not s.has("head_of"):
		shades.resize(count)
		for i in count:
			shades[i] = weights[i].y
			weights[i].y = _turning(s.neck_turn, points[i])
	var custom: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()]
	for channel in custom: channel.resize(count * 4)
	if s.has("human") and not s.has("head_of"): arrays[Mesh.ARRAY_CUSTOM3] = _filled_sockets(points, normals, indices)
	var limbs := {1.: _limb(s, 1.), -1.: _limb(s, -1.)}
	var forward := Vector3(0, 0, s.back)
	for i in count:
		var p := points[i]
		var side := -1. if p.x < 0. else 1.
		var w := weights[i] if tails[i] == 0 else Vector3.ZERO
		var at := Vector3.ZERO
		var normal := normals[i]
		if w.x > 0.:
			var limb: Dictionary = limbs[side]
			var past_elbow := smoothstep(-ELBOW, ELBOW, (p - limb.elbow).dot(limb.bend))
			var past_wrist := smoothstep(-WRIST, WRIST, (p - limb.wrist).dot(limb.turn))
			at = (limb.upper * (p - limb.shoulder)).lerp(limb.axis * limb.lengths.x + limb.fore * (p - limb.elbow), past_elbow)
			at = at.lerp(limb.axis * limb.lengths.y + limb.hand * (p - limb.wrist), past_wrist)
			normal = (limb.upper * normals[i]).lerp(limb.fore * normals[i], past_elbow).lerp(limb.hand * normals[i], past_wrist).normalized()
		if s.has("human_face"): w.y = smoothstep(0., .6, w.y) # all of the jaw goes with the face
		points[i] = _settle(s, p) + forward
		# Round the hips from the front by the sides to the back.
		var round := Vector2(p.x / .18, (p.z + s.back) / .14)
		round = round.normalized() if round.length() > .001 else Vector2.DOWN
		var ahead := round.y * round.y * w.z
		if s.has("train") and p.z < -.03 and p.y < .27 * longer: ahead = w.z # loose cloth is pushed back by the legs, on the sides too
		var values := [[at.x, at.y, at.z, w.x], [normal.x, normal.y, normal.z, w.y],
			[ahead if round.y > 0. else 0., ahead if round.y < 0. else 0., w.z - ahead, float(tails[i]) if shades.is_empty() else -1. - shades[i]]]
		for c in 3:
			for k in 4: custom[c][i * 4 + k] = values[c][k]
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	for c in 3: arrays[Mesh.ARRAY_CUSTOM0 + c] = custom[c]
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, _format(arrays))
	return result


## Takes the folds of the trousers out of the bare thighs, between the stockings and the shorts. The plates and the straps stay, with the triangles that touch them.
static func _smooth_thighs(points: PackedVector3Array, normals: PackedVector3Array, uvs: PackedVector2Array, indices: PackedInt32Array, s: Dictionary) -> void:
	var cloth := _design(s.folder + s.file + "/trousers.png").get_image()
	var near := PackedInt32Array()
	for i in range(0, indices.size(), 3):
		var y := points[indices[i]].y
		if y > s.thighs.x - .05 and y < s.thighs.y + .05: near.append_array(indices.slice(i, i + 3))
	var bare := PackedVector3Array()
	bare.resize(points.size())
	for i in near:
		var y := points[i].y
		bare[i].x = smoothstep(.5, .9, _pixel(cloth, uvs[i]).r) * smoothstep(s.thighs.x - .012, s.thighs.x + .004, y) * (1. - smoothstep(s.thighs.y, s.thighs.y + .02, y))
	bare = _averaged(points, near, bare, 1) # the same on both sides of a seam
	var key := func(p: Vector3) -> Vector3i: return Vector3i((p * 20000.).round())
	var pinned := {}
	for i in range(0, near.size(), 3):
		if range(3).any(func(k: int) -> bool: return _pixel(cloth, uvs[near[i + k]]).r < .8):
			for k in 3: pinned[key.call(points[near[i + k]])] = true
	var moving := PackedInt32Array()
	for i in points.size():
		if bare[i].x > 0. and not pinned.has(key.call(points[i])): moving.append(i)
	for round in THIGH_ROUNDS:
		var even := _averaged(points, near, points, 1)
		var facing := _averaged(points, near, normals, 1)
		for i in moving:
			points[i] = points[i].lerp(even[i], minf(bare[i].x * 1.5, 1.))
			normals[i] = normals[i].lerp(facing[i], bare[i].x).normalized()


## CUSTOM3: the sockets of the eyes stretched over from the skin round them. The steps in them would break up a drawing seen from the side.
static func _filled_sockets(points: PackedVector3Array, normals: PackedVector3Array, indices: PackedInt32Array) -> PackedFloat32Array:
	var key := func(i: int) -> Vector3i: return Vector3i((points[i] * 20000.).round())
	var inside := func(p: Vector3) -> bool:
		var q := Vector2(absf(p.x) - .0265, p.y - .9185 - .25 * (absf(p.x) - .0265)) / Vector2(.0245, .0125)
		return p.z > 0. and q.length_squared() < 1.
	var spots := {} # welded place -> where it is now
	var near := {} # place inside -> its neighbours
	var faces := []
	for i in range(0, indices.size(), 3):
		if not range(3).any(func(k: int) -> bool: return inside.call(points[indices[i + k]])): continue
		var face := []
		for k in 3:
			face.append(key.call(indices[i + k]))
			spots[face[k]] = points[indices[i + k]]
		faces.append(face)
		for k in 3:
			if inside.call(spots[face[k]]): near.get_or_add(face[k], {}).merge({face[(k + 1) % 3]: true, face[(k + 2) % 3]: true})
	for round in 150:
		for spot: Vector3i in near:
			var at: Vector3 = spots[spot]
			var sum := 0.
			var total := 0.
			for other: Vector3i in near[spot]:
				var there: Vector3 = spots[other]
				var weight := 1. / maxf(Vector2(there.x - at.x, there.y - at.y).length(), .0005)
				sum += there.z * weight
				total += weight
			spots[spot] = Vector3(at.x, at.y, sum / total)
	var facing := {}
	for i in points.size():
		var spot: Vector3i = key.call(i)
		if spots.has(spot): facing[spot] = facing.get(spot, Vector3.ZERO) + normals[i]
	# From the skin round them too: the edge of the lid is folded, and would catch the light as a line over a closed eye.
	for round in 150:
		for spot: Vector3i in near:
			var sum := Vector3.ZERO
			for other: Vector3i in near[spot]: sum += facing[other].normalized()
			facing[spot] = sum.normalized()
	var result := PackedFloat32Array()
	result.resize(points.size() * 4)
	for i in points.size():
		var spot: Vector3i = key.call(i)
		var normal: Vector3 = facing[spot].normalized() if near.has(spot) else normals[i]
		for k in 3: result[i * 4 + k] = normal[k]
		if near.has(spot): result[i * 4 + 3] = spots[spot].z - points[i].z
	return result


## How far a point of a body with a `neck_turn` turns with its head: all of the jaw, down to none at the foot of the neck.
static func _turning(neck: Vector3, p: Vector3) -> float:
	var under := neck.x + neck.y * maxf(p.z, 0.)
	return smoothstep(under - neck.z, under, p.y)


## An armour without the head it came with. The edge of it is trimmed by the colour of the skin in orc_body.gdshader.
static func _headless(points: PackedVector3Array, uvs: PackedVector2Array, indices: PackedInt32Array, paint: Image, rim: Vector4) -> PackedInt32Array:
	var on_head := PackedByteArray()
	on_head.resize(points.size())
	for i in points.size():
		var p := points[i]
		var x := absf(p.x)
		if p.y < .70 or x > .135: continue
		if p.y > rim.x or x < rim.y and p.y > rim.z and p.z > rim.w or _is_human_skin(_pixel(paint, uvs[i])): on_head[i] = 1
	var result := PackedInt32Array()
	for i in range(0, indices.size(), 3):
		if on_head[indices[i]] + on_head[indices[i + 1]] + on_head[indices[i + 2]] < 3: result.append_array(indices.slice(i, i + 3))
	return result


## The cloth that hangs out from under the plates behind the left leg alone: behind the leg and its armour, and before the
## cloth in the middle of the back, which stays. Its inside goes on as the lining of the plates: that ends in a straight edge.
static func _without_side_cloth(points: PackedVector3Array, indices: PackedInt32Array, ends: Vector2, back: float) -> PackedInt32Array:
	var key := func(p: Vector3) -> Vector3i: return Vector3i((p * 20000.).round())
	var raised := {}
	for i in range(0, indices.size(), 3):
		var three: Array[Vector3] = [points[indices[i]], points[indices[i + 1]], points[indices[i + 2]]]
		if minf(three[0].y, minf(three[1].y, three[2].y)) >= ends.x: continue
		var p := (three[0] + three[1] + three[2]) / 3.
		var z := p.z + back
		if p.x < .06 or p.x > .262 or p.y < .05 or z > -.085 + maxf(0., p.x - .13): continue
		if p.x < .100 and p.y > .130 and z < lerpf(-.134, -.1265, smoothstep(.20, .262, p.y)): continue
		for point in three:
			if point.y < ends.y: raised[key.call(point)] = true
	var moved := PackedByteArray()
	moved.resize(points.size())
	for i in points.size():
		if points[i].y < ends.y and points[i].x > 0. and raised.has(key.call(points[i])):
			moved[i] = 1
			points[i].y = ends.y
	var result := PackedInt32Array()
	for i in range(0, indices.size(), 3):
		if moved[indices[i]] + moved[indices[i + 1]] + moved[indices[i + 2]] < 3: result.append_array(indices.slice(i, i + 3))
	return result


## The subspecies of オーク came with a second tip of its tail that hangs in the air on the other side.
static func _without_scrap(points: PackedVector3Array, indices: PackedInt32Array) -> PackedInt32Array:
	var result := PackedInt32Array()
	for i in range(0, indices.size(), 3):
		var loose := true
		for k in 3:
			var p := points[indices[i + k]]
			if p.x < .165 or p.z > -.2 or p.y > .22: loose = false
		if not loose: result.append_array(indices.slice(i, i + 3))
	return result


## How the bent arm of the source is stretched out: the turns of its three parts onto the rig's rest axis.
static func _limb(s: Dictionary, side: float) -> Dictionary:
	var mirror := Vector3(side, 1, 1)
	var shoulder: Vector3 = s.shoulder * mirror
	var elbow: Vector3 = s.elbow * mirror
	var wrist: Vector3 = s.wrist * mirror
	var grip: Vector3 = s.grip * mirror
	var axis := Vector3(side, -1, 0).normalized()
	var ways := [(elbow - shoulder).normalized(), (wrist - elbow).normalized(), (grip - wrist).normalized()]
	var upper := shoulder.distance_to(elbow)
	return {"shoulder": shoulder, "elbow": elbow, "wrist": wrist, "axis": axis, "lengths": Vector2(upper, upper + elbow.distance_to(wrist)),
		"bend": (ways[0] + ways[1]).normalized(), "turn": (ways[1] + ways[2]).normalized(),
		"upper": Basis(Quaternion(ways[0], axis)), "fore": Basis(Quaternion(ways[1], axis)), "hand": Basis(Quaternion(ways[2], axis))}


static func _averaged(points: PackedVector3Array, indices: PackedInt32Array, weights: PackedVector3Array, rounds := ROUNDS) -> PackedVector3Array:
	# One number for all the vertices split at a seam of the atlas.
	var ids := {}
	var weld := PackedInt32Array()
	weld.resize(points.size())
	var spots := PackedVector3Array()
	for i in points.size():
		var key := Vector3i((points[i] * 20000.).round())
		if not ids.has(key):
			ids[key] = spots.size()
			spots.append(weights[i])
		weld[i] = ids[key]
	for round in rounds:
		var sums := spots.duplicate()
		var counts := PackedFloat32Array()
		counts.resize(spots.size())
		counts.fill(1.)
		for i in range(0, indices.size(), 3):
			var a := weld[indices[i]]
			var b := weld[indices[i+1]]
			var c := weld[indices[i+2]]
			var total := spots[a] + spots[b] + spots[c]
			for v: int in [a, b, c]:
				sums[v] += total
				counts[v] += 3.
		for v in spots.size(): spots[v] = sums[v] / counts[v]
	var result := PackedVector3Array()
	result.resize(points.size())
	for i in points.size(): result[i] = spots[weld[i]]
	return result
