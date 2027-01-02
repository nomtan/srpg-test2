extends Node3D
## Weapons, stances and attacks of the mini character edit (samples/JRPGCharacterEdit2.tscn), taken from the game's
## loadouts as JRPGCharacterEdit shows them: SwordCombat's weapon models and scales, attack keys and slash effects
## (SwordSlashPlayer, BowShotFx), SwordGait's stances, walks and runs, and the edit's
## staff (attack_clips.gd, preview_attack_fx.gd).
## The mini body has no skeleton: mini.gdshader bends it as segments (pelvis, chest, head, upper arms, forearms, thighs,
## shins, feet), and this node poses them every frame from those keys, in the same character space (+Z forward, -X the
## right side, about one unit tall), with arm and leg IK on the mini's own proportions. An AnimationPlayer carries one
## empty clip per attack under SwordCombat's clip names, so the effects follow its clock (and its hit-stops) unchanged.

const Gear := preload("res://scripts/world_jrpg/sword_combat.gd")
const Heavy := preload("res://scripts/character_edit/mini_greatsword.gd")
const Axe := preload("res://scripts/character_edit/mini_axe.gd")
const Arsenal := preload("res://scripts/character_edit/mini_arsenal.gd")
const Sword := preload("res://scripts/character_edit/mini_sword.gd")
const CastFx := preload("res://scripts/character_edit/mini_cast_fx.gd")
const Daggers := preload("res://scripts/character_edit/mini_daggers.gd")
const Katana := preload("res://scripts/character_edit/mini_katana.gd")
const Bow := preload("res://scripts/character_edit/mini_bow.gd")
const Spear := preload("res://scripts/character_edit/mini_spear.gd")
const SpearFx := preload("res://scripts/character_edit/mini_spear_fx.gd")
const Fists := preload("res://scripts/character_edit/mini_fists.gd")
const Rifle := preload("res://scripts/character_edit/mini_rifle.gd")
const RifleFx := preload("res://scripts/character_edit/mini_rifle_fx.gd")
const Gait := preload("res://scripts/world_jrpg/sword_gait.gd")
const Cycle := preload("res://scripts/world_jrpg/gait_cycle.gd")
const Stride := preload("res://scripts/character_edit/mini_stride.gd")
const SlashPlayer := preload("res://scripts/world_jrpg/sword_slash_player.gd")
const BowShotFx := preload("res://scripts/world_jrpg/bow_shot_fx.gd")
const Prop := preload("res://scripts/character_edit/fantasy_prop.gd")
const StaffClips := preload("res://scripts/character_edit/attack_clips.gd")
const StaffFx := preload("res://scripts/character_edit/preview_attack_fx.gd")
const StandPoses := preload("res://scripts/character_edit/mini_stand_poses.gd")
const SitPoses := preload("res://scripts/character_edit/mini_sit_poses.gd")
const Stances := preload("res://scripts/character_edit/mini_weapon_stances.gd")
const BURIED := preload("res://scripts/character_edit/buried_blade.gdshader")

# The mini body's joints at rest (mini.gdshader bends about the same points). Shoulder and hip for the left side
# (x mirrored for the right), the knee and ankle from the hip; heights stretch with the legs slider.
const SHOULDER := Vector3(.111, .60, .012)
# Shoulder-axis distances on the fitted mini mesh: elbow, narrowest wrist section, grip.
# Pass these rest landmarks to mini.gdshader too; curled fingers never change the IK length.
const ARM_LANDMARKS := Vector3(.135, .190, .270)
const HIP := Vector3(.076, .33, .016)
const KNEE := Vector3(.013, -.165, -.016)
const ANKLE := Vector3(.022, -.276, -.011)
const NECK := .64
# The chest turns about this point above the hips.
const SPINE := .03
# Arms hanging at the sides (left; the right mirrors), spread wider than a slim body's for the mini's round belly.
const HANG := [Vector3(.42, -.9, .06), Vector3(.3, -.92, .24)]
const ARM_OUT := 26.0
# The worn katana's hilt this far out from the middle of the hips, clear of the mini's round hips.
const SHEATH_CLEARANCE := .150
# And this much further forward than the game's, its mouth beside the front of the hip.
const SHEATH_FORWARD := .085
# The worn sword: its grip point from the pelvis (x from the middle of the hips in body widths, y in leg lengths, z as is),
# close against the hip with the guard at belt height by the front of the body, the most its tip points down (sine) and the blade's length from there.
const HIP_SWORD_GRIP := Vector3(.128, .56, .23)
const HIP_SWORD_DROP := .515
const HIP_SWORD_LENGTH := .81
# A shorter sword is worn further back, by this much of what it lacks, so that its hilt does not stand out in front.
const HIP_SWORD_BACK := .45
# The worn daggers, one on each hip (left; the right mirrors), measured as the worn sword.
const HIP_DAGGER_GRIP := Vector3(.124, .42, .15)
const HIP_DAGGER_DROP := .70
const HIP_DAGGER_LENGTH := .53
# The gauntlets, one on each hip as the daggers: the cuff's end, from which they hang aslant, the fists down and back, their backs outward.
const HIP_GAUNTLET_CUFF := Vector3(.120, .42, .085)
const HIP_GAUNTLET_DROP := .86
const HIP_GAUNTLET_LENGTH := .25
const HIP_GAUNTLET_FLARE := 15.
# Smaller than on the arm, clear of the swinging hand.
const HIP_GAUNTLET_SIZE := .82
# The hilts sit close at the waist, out of the way of the swinging hand, the blades turned out past the thigh (degrees).
const HIP_SWORD_FLARE := 3.
const HIP_DAGGER_FLARE := 9.
# The left hand rests on the sheathed katana's handle, its guard too wide to swing past: the palm from the grip point,
# and where the elbow, the fingers and the palm look.
const REST_ON_HILT := {"palm": Vector3(.006, .03, .012), "elbow": Vector3(.7, 0, -1), "fingers": Vector3(-.35, -.45, 1), "faces": Vector3(-.35, -1, -.2)}
# How much higher than the bow and the staff the greatsword hangs on the back, its guard behind the shoulder.
const BACK_SWORD_RISE := .12
# Weapons put away on the back leave the arms free: the body stands and walks as it does without a weapon (mini.gdshader).
const BACK_WORN := ["stowed_greatsword", "stowed_greataxe", "stowed_bow", "stowed_staff", "stowed_spear", "stowed_rifle"]
# Swung in both hands, off the shoulder: mini_greatsword.gd and mini_axe.gd.
const TWO_HANDED := ["greatsword", "greataxe"]
# On a broad body's shoulder the swords stand on their edge: their middle this much higher than a handle's, and a little further out.
const CARRY_EDGE := {"greatsword": Vector3(.012, .045, 0), "sword_only": Vector3(.006, .026, 0), "sword_shield": Vector3(.006, .026, 0),
	"katana": Vector3(.006, .024, 0)}
# How large every weapon is for a body with long legs: made for the broad hands and the large head of the mini, they grow
# with the body, and would be too large for it.
const TALL_WEAPON := .8
# The one-handed sword is longer than that, no wider: stood on the ground it has to reach up to the hand.
const TALL_SWORD := 1.
# How wide and thick the greatsword is for it besides: across the slender trunk and arms it would look a slab.
const SLENDER_SWORD := .775
# Nothing to put away: they stay as they are.
const NOT_WORN := ["", "none"]
# How far down its length the spear hangs on the back.
const BACK_SPEAR_DROP := .04
# And the axe, whose head stands clear over the shoulder.
const BACK_AXE_DROP := .127
# Its handle, a little more aslant than the others' to end above the ground: toward its foot.
const BACK_AXE_FOOT := Vector3(.79, -1, 0)
# How far down its length from the grip the rifle hangs on the back, and how far out, clear of its bands.
const BACK_RIFLE_DROP := .15
const BACK_RIFLE_OUT := .012
# Weapons put away on the hips, and the sides they hang on.
const HIP_WORN := {"stowed_sword_only": ["L"], "stowed_sword_shield": ["L"], "stowed_katana": ["L"], "stowed_dual_daggers": ["R", "L"],
	"stowed_fists": ["R", "L"]}
# How far the upper arm and the forearm hang out from the side (degrees): an empty arm as mini.gdshader's, and one
# passing outside a weapon on the hip, with this much of the swing.
const ARM_FREE := Vector2(10., 10.)
const ARM_PAST_WEAPON := Vector2(19., 14.)
const SWING_PAST_WEAPON := .75
# A body with long legs is slender, its back and its hips nearer to the middle than the round mini's: how far behind the middle
# a weapon lies on its back, by how thick it is, and how much further in and back than on the mini one hangs on its hip.
const TALL_BACK := {"stowed_greatsword": .108, "stowed_greataxe": .096, "stowed_bow": .116, "stowed_rifle": .088}
const TALL_BACK_SHAFT := .090
const TALL_HIP := {"stowed_sword_only": Vector3(-.006, -.075, -.065), "stowed_sword_shield": Vector3(-.006, -.075, -.065),
	"stowed_dual_daggers": Vector3(-.010, 0, -.03), "stowed_fists": Vector3(-.010, 0, -.02)}
# Their sword hangs lower too, its guard at the belt, and steeper: level as the mini's its hilt would stand out before the chest.
# The most its tip points down (sine), and how far its point stays off the ground.
const TALL_SWORD_DROP := .72
const TALL_SWORD_CLEAR := .06
const TALL_SHEATH := Vector3(-.022, 0, -.03)
# Over a cloak the shield on the back hangs this much further out, its foot swung away from the cloth (degrees).
const CLOAK_SHIELD_OUT := .03
const CLOAK_SHIELD_TILT := 4.
# Standard 001's shoulder height: the staff clips are authored there (attack_clips.gd).
const STAFF_SHOULDER := .778
const BLEND_IN := .07
const BLEND_OUT := .16
const BLEND_PACE := .2
# Seconds a guard holds its pose after its clip (JRPGCharacterEdit's GUARD_HOLD).
const GUARD_HOLD := .8
# The slash effects are placed for a body with its shoulders at standard 001's height; lowered to the mini's.
const FX_DROP := .1
# A chosen weapon stance (mini_weapon_stances.gd) is further from the attacks than the loadout's own: eased longer.
const STANCE_IN := .12
const STANCE_OUT := .30
# From the grip to the weapon's tip, and to the foot of the staff.
const TIPS := {"sword_only": Gear.GRIP.y * Gear.SWORD_SCALE, "sword_shield": Gear.GRIP.y * Gear.SWORD_SCALE,
	"greatsword": Gear.GS_GRIP.y * Gear.GS_SCALE, "greataxe": Axe.TIP,
	"dual_daggers": Daggers.GRIP.y * Gear.DG_SCALE, "staff": .42, "bow": .53,
	"katana": Gear.KT_GRIP.y * Gear.KT_SCALE, "spear": Spear.Prop.TIP, "fists": .05, "rifle": Rifle.TIP}
# From the bow's grip to the end of its lower limb.
const BOW_FOOT := Gear.BOW_GRIP.y * Gear.BOW_SCALE
# The bow set back in a stance's fist, so that the stud on its grip stays inside the hand.
const BOW_SEAT := .014
const STAFF_FOOT := .45
# The spear on the walk.
const SPEAR_CARRY := {"at": Vector3(-.34, -.70, .22), "elbow": Vector3(-1, -.1, -.8), "blade": Vector3(.06, .42, .90)}
# Where the muzzle points from the shoulder of a body with its own (carry_at), in the frame of the chest.
const RIFLE_OVER := Vector3(-.08, .36, -.93)
# The rifle on the walk: before the body, the muzzle up to the left, both hands swaying with the stride.
const RIFLE_CARRY := {"at": Vector3(-.14, -.60, .42), "elbow": Vector3(-1, -.3, -.7), "blade": Vector3(.80, .50, .34), "elbow_l": Vector3(1, -.8, -.1)}
# The skill poses hold the staff like a sword, near its foot: pushed this far through the hand, clear of the body.
const STAFF_CAST_SLIDE := .25
const SHIELD_FOOT := Gear.SHIELD_GRIP.y * Gear.SHIELD_SCALE
# The shield is strapped to the outside of the left forearm, in its own frame (+X the wearer's left, +Y up, +Z its face):
# the middle of the fist on the handle at its back, from the grip point, and where the forearm points, from the elbow
# near the outer rim, held off its curve, to the handle.
const SHIELD_FIST := Vector3(0, .068, .008)
const SHIELD_FORE := Vector3(-.92, .18, .30)
const GROUND_GAP := .02
# How much nearer to its pommel the planted greatsword is held than for a blow: 0, right by the guard.
const GREATSWORD_SLIDE := 0.
# The least of a planted sword that is in the ground.
const PLANT_DEPTH := .1
# The weapons that stand on their foot when planted.
const STANDING := ["staff", "spear", "greataxe", "rifle"]
# Both fists close around a handle of its own direction (_thumb_way), the forearms turned to it.
const HANDLED := ["katana", "spear", "rifle"]
# The palm of a hand on the hip, from the middle of the pelvis (left; the right mirrors).
const HAND_ON_HIP := Vector3(.126, .105, .0)
# On a tall human, whose arms are longer for the trunk, that hand lies lower, until the elbow is no sharper than this; it
# would rise over the shoulder. But no lower than this from the middle of the pelvis.
const HIP_ELBOW := deg_to_rad(72.)
const HIP_LOWEST := -.03
# Seconds the hand takes to the katana's hilt to draw or sheathe it between a stance and the walk, and away from it.
const DRAW_REACH := .2
const DRAW_LEAVE := .22
# How far the shoulder of an arm drawn straight across the chest comes forward, in arm lengths (MiniCombat._clear_chest).
const CHEST_CLEARANCE := Vector3(0, 0, .24)
# Pose values only the weapon stances have, and what the other poses mean without them.
const STANCE_VALUES := {"size_L": 1., "seat_L": 0., "roll_R": 0., "slide_R": 0., "wrist_R": 0., "wrist_L": 0., "roll_L": 0., "round": 0., "whirl": 0., "free_L": 0., "aim": 0., "facing": 0.,
	"along_L": Spear.ALONG, "flip": 0., "lift": 0., "leap": 0., "gone": 0., "open_R": 0., "open_L": 0.,
	"tilt_R": 0., "tilt_L": 0., "point_R": 0., "point_L": 0., "apart": Gear.GS_HAND_SPACING, "loose": 0., "carried": 0.}
# What a spear's or a bare-handed key sets of its pose as it is.
const KEY_VALUES := ["flip", "lift", "leap", "open_R", "open_L", "tilt_R", "tilt_L", "point_R", "point_L"]
# The body out of sight in the spear's leap: this far up.
const OUT_OF_SIGHT := 1000.
# The most a wrist bends to the katana's handle; past it the handle lies aslant in the fist.
const HANDLE_BEND := deg_to_rad(50.)
# And to a weapon on the shoulder ("carried"), which lies in the hand more than it is held.
const CARRY_BEND := deg_to_rad(8.)
# The most a forearm turns to the greatsword's or the axe's handle in a stance; wrung further, its underside shows.
const HANDLE_ROLL := deg_to_rad(85.)
# There the guard is turned about the handle by this much, its upper end out of the right forearm.
const GUARD_TURN := deg_to_rad(-38.)
# How far the eyes go back to the front in a stance with the body turned aside (FACINGS), in half-widths of the eye: the
# よそ見 of mini_expressions.gd.
const FACING_GAZE := .24
const DIRECTIONS := ["bend_R", "bend_L", "upper_R", "fore_R", "upper_L", "fore_L", "knee_R", "knee_L"]
# ATTACKS field -> clip, per loadout.
const CLIPS := {
	"sword_only": {"slash_clip": Gear.SLASH, "overhead_clip": Sword.DOUBLE, "skill_clip": Sword.THRUST,
		"cast_1_clip": Sword.CAST_ROAR, "cast_2_clip": Sword.CAST_RAISE},
	"sword_shield": {"slash_clip": Gear.SLASH, "overhead_clip": Sword.DOUBLE, "skill_clip": Sword.THRUST, "bash_clip": Sword.BASH,
		"cast_1_clip": Sword.CAST_ROAR, "cast_2_clip": Sword.CAST_RAISE,
		"guard_clip": Gear.GUARD},
	"greatsword": {"slash_clip": Gear.GS_SWEEP, "overhead_clip": Gear.GS_SMASH, "guard_clip": Gear.GS_GUARD,
		"thrust_clip": Heavy.THRUST, "skill_clip": Heavy.SPIN,
		"cast_1_clip": Heavy.ROAR, "cast_2_clip": Heavy.RAISE, "cast_3_clip": Heavy.PLANT},
	"greataxe": {"slash_clip": Gear.GS_SWEEP, "overhead_clip": Gear.GS_SMASH, "guard_clip": Gear.GS_GUARD,
		"thrust_clip": Heavy.THRUST, "skill_clip": Heavy.SPIN,
		"cast_1_clip": Heavy.ROAR, "cast_2_clip": Heavy.RAISE, "cast_3_clip": Heavy.PLANT},
	"dual_daggers": {"slash_clip": Gear.DG_SLASH, "alt_slash_clip": Gear.DG_SLASH_L, "overhead_clip": Daggers.THRUST,
		"skill_clip": Daggers.SPIN, "guard_clip": Gear.DG_GUARD,
		"cast_1_clip": Sword.CAST_ROAR, "cast_2_clip": Sword.CAST_RAISE},
	"katana": {"slash_clip": Gear.KT_IAI, "overhead_clip": Gear.KT_KESA, "skill_clip": Katana.TSUBAME, "guard_clip": Gear.KT_GUARD,
		"cast_1_clip": Katana.ROAR, "cast_2_clip": Katana.RAISE_UP},
	"bow": {"slash_clip": Gear.BW_SHOT, "overhead_clip": Gear.BW_ARC, "guard_clip": Gear.BW_GUARD,
		"cast_1_clip": Sword.CAST_ROAR, "cast_2_clip": Sword.CAST_RAISE},
	"staff": {"slash_clip": Gear.ST_CAST, "overhead_clip": Gear.ST_RIPPLE,
		"cast_1_clip": Sword.CAST_ROAR, "cast_2_clip": Sword.CAST_RAISE},
	"spear": {"slash_clip": Spear.THRUST, "overhead_clip": Spear.TRIPLE, "skill_clip": Spear.SEXTUPLE, "jump_clip": Spear.JUMP,
		"cast_1_clip": Spear.ROAR, "cast_2_clip": Spear.RAISE, "cast_3_clip": Spear.PLANT, "guard_clip": Spear.GUARD},
	"fists": {"slash_clip": Fists.PUNCHES, "overhead_clip": Fists.COMBO, "skill_clip": Fists.RUSH,
		"cast_1_clip": Fists.ROAR, "cast_2_clip": Fists.RAISE, "guard_clip": Fists.GUARD},
	"rifle": {"slash_clip": Rifle.SHOT, "overhead_clip": Rifle.TRIPLE, "skill_clip": Rifle.HEAVY, "thrust_clip": Rifle.THRUST,
		"cast_1_clip": Rifle.ROAR, "cast_2_clip": Rifle.RAISE},
}

var kind := ""
## The look picked for the weapons (mini_arsenal.gd), shown by the next equip().
var look := ""
## The gauntlets on the arms, from mini_model.gd: worn to fight bare-handed in a look that has them.
var gauntlets: MeshInstance3D
## The idle stance picked for the weapon (mini_weapon_stances.gd); "" or another weapon's: the loadout's own.
var stance := "":
	set(value):
		if value == stance and settled.is_empty(): return
		stance = value
		settled = ""
		if state == "idle": state = ""
## Which way the body is turned in its stance (Stances.FACINGS); its walks and attacks go straight ahead.
var facing := "front":
	set(value):
		if value == facing: return
		facing = value
		settled = ""
		if state == "idle": state = ""
## Carries the body and its weapons, turned by the stance's facing (mini_model.gd).
var turner: Node3D
## The expression's own look aside; the eyes of a turned body add theirs to it.
var gaze := 0.:
	set(value):
		gaze = value
		_look_ahead()
## The eye the recipe keeps shut (mini.gdshader, closed_eye); a body with both open shuts the left one to aim.
var closed_eye := 0:
	set(value):
		closed_eye = value
		_uniform("closed_eye", value)
var turned := 0.
## The stance a skill left the body in (Heavy.SETTLES), in place of the picked one until it walks, attacks or changes.
var settled := ""
## The joints of the body: the human mini's, or those of another one posed by the same rig (take_shape).
var joint_shoulder := SHOULDER
var joint_arm := ARM_LANDMARKS
var joint_neck := NECK
var joint_hip := HIP
var joint_knee := KNEE
var joint_ankle := ANKLE
## How much longer than the human mini's the legs are made.
var own_legs := 1.
## How much further out than the human's an empty arm hangs (degrees), and what is worn on the hips and on the back.
var hang_out := 0.
var hips_out := 0.
var rear_out := 0.
## Half axes (width, depth) of the chest and the belly, which an empty hand stays in front of; zero on the human mini.
var trunk_size := Vector2.ZERO
## The top of the left shoulder, where a guardian sits (perch.gd); zero on the human mini.
var shoulder_seat := Vector3.ZERO
## Where a weapon carried on the left shoulder lies, and the hand that holds it there, from the shoulder in arm lengths;
## zero on the human mini, whose stances and gaits are laid out for it.
var carry_at := Vector3.ZERO
var carry_hand := Vector3.ZERO
## The models of the weapon, and their places before _fit_weapon().
var weapon_parts: Array[Node3D] = []
var parts_made: Array[Transform3D] = []
## Arms of its own, which the gauntlets do not fit.
var own_arms := false
## Eyes without pupils.
var blank_eyes := false
## Body sliders: build (shoulder width), arm length and leg length.
var body := 1.
var reach := 1.
var neck_offset := 0.
## With own_legs in it; setting it sets the slider.
var legs: float:
	get: return leg_slider * own_legs
	set(value): leg_slider = value
var leg_slider := 1.
var torso_offset := 0.0
## A cloak is worn: a shield on the back goes over it.
var cloaked := false
## The materials of the mini's meshes, posed through their rig uniforms.
var materials: Array = []
var field_toon := false
var player := AnimationPlayer.new()
## Character space; the weapons hang in it. A one-bone skeleton for the staff effects, which look up the neck.
var rig := Skeleton3D.new()
## The game's weapon tables; it also describes the equipped weapon as SwordCombat does on a standard body, so
## ExplorerActor and the field ask the same questions of both (_describe).
var gear := Gear.new()
var hands := {"R": Node3D.new(), "L": Node3D.new()}
var keys := {}
var action := ""
var guard_hold := 0.
## The guard stays up until stop() (the game's held key) instead of GUARD_HOLD.
var guard_held := false
var idle_time := 0.
var pace := 0
var phase := 0.
var state := ""
var last_state := "" # what state was before it was cleared to start over
var output := {}
var blend_from := {}
var blend_time := 0.
# The daggers' wrists as last posed, and where the state began.
var wrists := {"R": Quaternion.IDENTITY, "L": Quaternion.IDENTITY}
var wrist_from := {"R": Quaternion.IDENTITY, "L": Quaternion.IDENTITY}
# How far the forearms were last turned to the katana's handle, kept while a forearm lies along it.
var handle_rolls := {"R": 0., "L": 0.}
var blend_length := 0.
var clip_poses: Array = []
var blade_spans := {} # clip -> the spans of it with the blade out (mini_katana.gd, drawn)
var clips_drawn := false # the katana's attack starts and ends in a stance, the blade never sheathed
var two_hand_keys: Array = []
var fx_nodes: Array[Node] = []
# Katana: the scabbard frame on the pelvis, worn and pulled in to the hilt, the sheathed model and the drawn parts.
var sheath: Node3D
var sheathed: Node3D
var drawn: Array[Node3D] = []
# Whether the blade is out and how far the scabbard is pulled in, now and when the state began; via_hilt: the blade
# changes places on the way, so the hand goes by the hilt.
var blade_out := false
var blade_was_out := false
var sheath_pull := 0.
var sheath_was_pulled := 0.
var via_hilt := false
var state_time := 0.
var sheath_rest := Transform3D.IDENTITY
var sheath_drawn := Transform3D.IDENTITY
var bow_model: Node3D
# Staff (preview_arsenal.gd's motion): the prop, its wake and spells, the casting light and the timing curves.
var staff: Prop
## The model of a staff with a face (Arsenal.FACED), turned about its shaft by _face_staff().
var staff_head: Node3D
## Where that face looked last, how far it may turn from there by now, and how fast it turns (radians a second).
var staff_faced := Vector3.ZERO
var staff_turn := 0.
const STAFF_TURN := 11.
## The greatsword's mesh and its material cut off at the ground, null in the field, where the terrain hides the point.
var blade_mesh: MeshInstance3D
var buried: ShaderMaterial
var staff_fx: StaffFx
var staff_trail: MeshInstance3D
var light: OmniLight3D
var staff_attack := -1
var staff_from_idle := true
var load_up := 0.
var drive := 0.
var impact := 0.
var staff_guard := 0.
var guard_phase := 0.


func _ready() -> void:
	add_child(rig)
	rig.add_bone("mixamorig_Neck")
	add_child(player)
	player.animation_finished.connect(_finished)
	for side: String in hands:
		rig.add_child(hands[side])


## Poses a body with other joints (orc_body.gd, rig()); {} for the human mini again.
func take_shape(shape: Dictionary) -> void:
	var size := weapon_size()
	joint_shoulder = shape.get("shoulder", SHOULDER)
	joint_arm = shape.get("arm", ARM_LANDMARKS)
	joint_neck = shape.get("neck", NECK)
	joint_hip = shape.get("hip", HIP)
	joint_knee = shape.get("knee", KNEE)
	joint_ankle = shape.get("ankle", ANKLE)
	own_legs = shape.get("legs", 1.)
	hang_out = maxf(0., shape.get("hang", ARM_FREE.x) - ARM_FREE.x)
	hips_out = shape.get("hips", 0.)
	rear_out = shape.get("rear", 0.)
	trunk_size = shape.get("trunk", Vector2.ZERO)
	shoulder_seat = shape.get("seat", Vector3.ZERO)
	carry_at = shape.get("carry_at", Vector3.ZERO)
	carry_hand = shape.get("carry_hand", Vector3.ZERO)
	own_arms = not shape.is_empty()
	blank_eyes = shape.get("blank_eyes", false)
	# Its effects are laid out for its size as well.
	if not is_equal_approx(size, weapon_size()): equip(kind)


## How large the weapon is for the body, about the palm that holds it. What is measured on it goes along: tip(), the feet,
## the places of the hands on a shaft.
func weapon_size() -> float:
	return TALL_WEAPON if own_legs > 1. and kind not in NOT_WORN and kind != "fists" else 1.


## The same along the weapon.
func weapon_length() -> float:
	return TALL_SWORD if own_legs > 1. and kind.trim_prefix("stowed_") in ["sword_only", "sword_shield"] else weapon_size()


func _sword_width() -> float:
	return SLENDER_SWORD if own_legs > 1. and kind.trim_prefix("stowed_") == "greatsword" else 1.


## The weapon just equipped, as large as the body carries it.
func _fit_weapon() -> void:
	weapon_parts.clear()
	parts_made.clear()
	var wide := _sword_width() * weapon_size()
	for holder: Node3D in [hands.R, hands.L, sheath, staff]:
		if holder == null: continue
		for part: Node3D in holder.get_children():
			weapon_parts.append(part)
			parts_made.append(part.transform)
			var made := part.transform
			part.transform = Transform3D(Basis.from_scale(Vector3(wide, weapon_size() if holder == hands.L else weapon_length(), wide))) * made
			# The arm behind the shield, or the back, is as thick as ever.
			if holder == hands.L and kind in ["sword_shield", "stowed_sword_shield"]: part.position.z = made.origin.z


## CARRY_EDGE for the weapon as wide as it is.
func carry_edge() -> Vector3:
	return CARRY_EDGE.get(kind, Vector3.ZERO) * _sword_width() * weapon_size()


func equip(id: String) -> void:
	kind = id
	var geared := gauntlets != null and not own_arms and id == "fists" and not _series().is_empty()
	if gauntlets != null: gauntlets.visible = geared
	_uniform("gauntlets", geared)
	_turn_body(0.)
	_carry_body({})
	_uniform("closed_eye", closed_eye)
	action = ""
	guard_hold = 0.
	state = ""
	output = {}
	for hand: Node3D in hands.values():
		for child in hand.get_children(): child.free()
	for node in fx_nodes:
		if is_instance_valid(node): node.free()
	fx_nodes.clear()
	drawn.clear()
	sheath = null
	sheathed = null
	blade_out = false
	via_hilt = false
	bow_model = null
	staff = null
	staff_head = null
	staff_faced = Vector3.ZERO
	staff_fx = null
	blade_mesh = null
	buried = null
	# Stop the clip before its library goes (a clip of a library already gone stays assigned: leave it).
	if player.has_animation(player.assigned_animation): player.stop()
	for library in player.get_animation_library_list(): player.remove_animation_library(library)
	keys = {}
	gear.impacts = {}
	match id:
		"stowed_sword_shield", "stowed_sword_only":
			_mount("R", Gear.SWORD, Gear.GRIP, Gear.SWORD_SCALE, Basis(Vector3.RIGHT, PI), "sword")
			if id == "stowed_sword_shield":
				_mount("L", Gear.SHIELD, Gear.SHIELD_GRIP, Gear.SHIELD_SCALE, Basis.IDENTITY, "shield", Vector3(0, 0, Arsenal.SHIELD_WORN))
		"sword_only", "sword_shield":
			var sword := _mount("R", Gear.SWORD, Gear.GRIP, Gear.SWORD_SCALE, Basis(Vector3.RIGHT, PI), "sword")
			if not field_toon: _prepare_burial(sword)
			if id == "sword_shield":
				var shield := _mount("L", Gear.SHIELD, Gear.SHIELD_GRIP, Gear.SHIELD_SCALE, Basis.IDENTITY, "shield", Vector3(0, 0, Arsenal.SHIELD_OUT))
				if _series() in ["", Arsenal.ORC]: shield.position.z += Gear.SHIELD_WRIST_CLEARANCE
			keys = Sword.clips(id == "sword_shield")
			_slashes(Sword.slashes(), Sword.FX)
			_cast_fx(Sword.CASTS, Sword.CAST_RAISE)
		"greatsword", "stowed_greatsword":
			var sword := _mount("R", Gear.GREATSWORD, Gear.GS_GRIP, Gear.GS_SCALE, Basis(Vector3.RIGHT, PI), "greatsword")
			if id == "greatsword":
				if not field_toon: _prepare_burial(sword)
				keys = Heavy.clips()
				_slashes(Heavy.slashes(), Heavy.FX)
				_cast_fx(Heavy.CASTS, Heavy.RAISE).plant_clip = Heavy.PLANT
		"greataxe", "stowed_greataxe":
			_mount_series("R", "axe")
			if id == "greataxe":
				keys = Axe.clips()
				_slashes(Axe.slashes(), Axe.impacts())
				_cast_fx(Axe.CASTS, Heavy.RAISE).plant_clip = Heavy.PLANT
		"stowed_katana":
			var blade := Basis(Vector3.RIGHT, PI) * Basis(Vector3.UP, PI / 2)
			_mount("R", Gear.KATANA_SHEATHED, Gear.KT_GRIP - Gear.KT_SHEATH_DROP, Gear.KT_SCALE, blade, Arsenal.SHEATHED)
		"stowed_staff":
			var prop := Prop.new()
			hands.R.add_child(prop)
			_shape_staff(prop)
		"dual_daggers", "stowed_dual_daggers":
			for side: String in hands:
				_mount(side, Gear.DAGGER, Daggers.GRIP if id == "dual_daggers" else Gear.DG_GRIP, Gear.DG_SCALE, Basis(Vector3.RIGHT, PI),
					"dagger", Vector3.ZERO if id == "dual_daggers" else (Gear.DG_GRIP - Daggers.GRIP) * Gear.DG_SCALE)
			if id == "dual_daggers":
				keys = Daggers.clips(gear)
				_slashes(Daggers.slashes(), Daggers.impacts())
				_cast_fx(Sword.CASTS, Sword.CAST_RAISE)
		"katana":
			var blade := Basis(Vector3.RIGHT, PI) * Basis(Vector3.UP, PI / 2)
			drawn.append(_mount("R", Gear.KATANA, Gear.KT_GRIP, Gear.KT_SCALE, blade, "katana"))
			sheath = Node3D.new()
			rig.add_child(sheath)
			fx_nodes.append(sheath)
			if _series().is_empty():
				sheathed = _part(sheath, Gear.KATANA_SHEATHED, Gear.KT_GRIP - Gear.KT_SHEATH_DROP, Gear.KT_SCALE, blade)
				drawn.append(_part(sheath, Gear.KATANA_SCABBARD, Gear.KT_GRIP - Gear.KT_SHEATH_DROP, Gear.KT_SCALE, blade))
			else:
				sheathed = _series_part(sheath, Arsenal.SHEATHED)
				drawn.append(_series_part(sheath, Arsenal.SCABBARD))
			keys = Katana.clips()
			_slashes(Katana.slashes(), Katana.impacts())
			_cast_fx(Katana.CASTS, Katana.RAISE_UP)
		"stowed_bow":
			_mount("R", Gear.BOW, Gear.BOW_GRIP, Gear.BOW_SCALE, Basis(Vector3.UP, PI), "bow")
		"bow":
			# Half-turned about the limbs so the string side faces back along the fingers (SwordCombat._attach_bow).
			bow_model = _mount("L", Gear.BOW, Gear.BOW_GRIP, Gear.BOW_SCALE, Basis(Vector3.UP, PI), "bow")
			keys = {Gear.BW_SHOT: Gear.BW_SHOT_KEYS, Gear.BW_ARC: Gear.BW_ARC_KEYS, Gear.BW_GUARD: Gear.BW_GUARD_KEYS}
			keys.merge(Bow.clips())
			_cast_fx(Sword.CASTS, Sword.CAST_RAISE).sword = hands.L
			var shot := BowShotFx.new()
			shot.name = "BowShotFx"
			if _series().is_empty(): shot.setup(bow_model, hands.R, player, Gear.BW_FX, _make_arrow, Gear.BOW_STRING_TOP, Gear.BOW_STRING_BOTTOM, Gear.BOW_ARROW_REST)
			else: shot.setup(bow_model, hands.R, player, Gear.BW_FX, _make_arrow, Arsenal.STRING_TOP, Arsenal.STRING_BOTTOM, Arsenal.ARROW_REST)
			for clip: String in Gear.BW_FX: gear.impacts[clip] = {"impact": Gear.BW_FX[clip].release}
			_fx(shot)
		"staff":
			_equip_staff()
		"spear", "stowed_spear":
			if _series().is_empty(): hands.R.add_child(Spear.Prop.new())
			else: _mount_series("R", "spear")
			if id == "spear":
				keys = Spear.clips()
				_slashes(Spear.slashes(), Spear.impacts())
				_cast_fx(Spear.CASTS, Spear.RAISE, SpearFx.new()).plant_clip = Spear.PLANT
		"rifle", "stowed_rifle":
			_mount_series("R", "rifle")
			if id == "rifle":
				keys = Rifle.clips()
				_slashes(Rifle.slashes(), Rifle.impacts())
				var fx := RifleFx.new()
				fx.size = weapon_size()
				_cast_fx(Rifle.CASTS, Rifle.RAISE, fx)
		"stowed_fists":
			if not _series().is_empty():
				for side: String in hands: _hang_gauntlet(side)
		"fists":
			keys = Fists.clips()
			_slashes(Fists.slashes(), Fists.impacts())
			_cast_fx(Fists.CASTS, Fists.RAISE)
	_fit_weapon()
	_describe()
	var library := {}
	for clip: String in keys:
		var animation := Animation.new()
		animation.length = (keys[clip] as Array)[-1].t
		var parts := clip.split("/")
		if not library.has(parts[0]): library[parts[0]] = AnimationLibrary.new()
		(library[parts[0]] as AnimationLibrary).add_animation(parts[1], animation)
	for library_name: String in library:
		player.add_animation_library(library_name, library[library_name])
	_uniform("rigged", posed())
	# The staff leaves the casting hand free. The bow's drawing hand closes on the string.
	_uniform("grip_right", _right_fist())
	_uniform("grip_left", _left_fist())
	_uniform("sword_wrist", Vector4(0, 0, 0, 1))
	_uniform("left_wrist", Vector4(0, 0, 0, 1))
	_uniform("cloak_pressed", id in ["stowed_sword_shield", "stowed_greatsword", "stowed_greataxe", "stowed_bow", "stowed_staff", "stowed_spear", "stowed_rifle"])


## The weapon is put away on the back, or there is none to see (bare fists): the unarmed idle and walk.
func on_back() -> bool:
	return kind in BACK_WORN or (kind == "stowed_fists" and _series().is_empty())


## Legs longer than the human mini's: they walk and run by mini_stride.gd, also without a weapon in hand.
func long_legged() -> bool:
	return own_legs > 1.


## The body is posed here and not by its shader alone.
func posed() -> bool:
	return long_legged() or kind != "" and not on_back()


## The bow's stances and skill poses leave the drawing hand open.
func _right_fist() -> bool:
	if kind == "bow" and Sword.CASTS.has(action): return false
	return not kind.begins_with("stowed_") and not (kind == "bow" and state in ["", "idle"] and not _stance().is_empty())


func _left_fist() -> bool:
	if kind in TWO_HANDED and state == "idle" and not _stance().is_empty(): return _both_hands()
	if state == "idle" and _katana_one_handed(): return false
	return not kind.begins_with("stowed_") and kind not in ["", "staff", "sword_only"]


## A stance of the greatsword or the axe with the left hand on the handle too, below the right one or ahead of it.
func _both_hands() -> bool:
	return kind in TWO_HANDED and not _stance().is_empty() and (_stance().hands.L.has("handle") or _stance().hands.L.has("shaft"))


## A katana stance that leaves the left hand hanging free.
func _katana_one_handed() -> bool:
	return kind == "katana" and not _stance().is_empty() and not _stance().hands.L.has("handle")


## The chosen stance, or the loadout's own where mini_weapon_stances.gd has it; {} for the others' own.
func _stance() -> Dictionary:
	var id := stance if settled.is_empty() else settled
	var spec: Dictionary = Stances.STANCES.get(id, {})
	if spec.get("weapon", "") != kind: return _own_stance()
	return Stances.LEFT.get(id, spec) if facing == "left" else Stances.RIGHT.get(id, spec) if facing == "right" else spec


## The loadout's own stance, {} where mini_weapon_stances.gd does not have it.
func _own_stance() -> Dictionary:
	var spec: Dictionary = Stances.STANDARD.get(kind, {})
	return Stances.LEFT.get(kind, spec) if facing == "left" else Stances.RIGHT.get(kind, spec) if facing == "right" else spec


## A pose of the chosen stance, turned the way it faces. Left in the ground by a skill, the sword stays where it is.
## Eyes without pupils cannot go back to the foe (_look_ahead): the head does.
func _face(pose: Dictionary) -> Dictionary:
	if settled.is_empty():
		pose.facing = deg_to_rad(Stances.FACINGS[facing].turn)
		if blank_eyes: pose.head = Basis(Vector3.UP, -pose.facing) * (pose.head as Basis)
	return pose


func _turn_body(angle: float) -> void:
	turned = angle
	if turner != null: turner.rotation.y = angle
	_look_ahead()


## The whole body off its place: into the air, ahead and out of sight (the spear's leap).
func _carry_body(pose: Dictionary) -> void:
	if turner == null: return
	turner.position = Vector3(0, OUT_OF_SIGHT if pose.get("gone", 0.) > .5 else pose.get("lift", 0.) * turner.scale.y, pose.get("leap", 0.) * turner.scale.y)


func _look_ahead() -> void:
	_uniform("ex_gaze", gaze - FACING_GAZE * turned / deg_to_rad(Stances.TURN))


func _describe() -> void:
	gear.stowed = kind.begins_with("stowed_")
	gear.loadout = kind.trim_prefix("stowed_")
	gear.bow_model = bow_model
	gear.shoots = kind == "rifle"
	gear.grip = null if kind.is_empty() else hands.L if gear.loadout == "bow" else hands.R
	var clips: Dictionary = CLIPS.get(kind, {})
	for field: String in ["slash_clip", "alt_slash_clip", "overhead_clip", "skill_clip", "guard_clip"]:
		gear.set(field, clips.get(field, ""))
	gear.more_clips = {}
	for field: String in ["thrust_clip", "bash_clip", "jump_clip", "cast_1_clip", "cast_2_clip", "cast_3_clip"]:
		if clips.has(field): gear.more_clips[field] = clips[field]
	if kind == "katana": gear.more_clips["iai_drawn_clip"] = Katana.IAI_DRAWN


## Attack (or guard) by its CharacterMotion.ATTACKS field; plays it again from the start when it is already playing.
func play(field: String) -> void:
	play_clip(gear.clip_for(field))


func play_clip(clip: String) -> void:
	if clip.is_empty() or not player.has_animation(clip): return
	guard_hold = 0.
	settled = ""
	clips_drawn = kind == "katana" and blade_out and pace == 0 and not _stance().is_empty()
	if clips_drawn and clip == Gear.KT_IAI: clip = Katana.IAI_DRAWN
	action = clip
	if kind == "staff":
		staff_attack = [Gear.ST_CAST, Gear.ST_RIPPLE].find(clip)
		staff_from_idle = pace == 0
		staff_fx.reset()
	if staff_attack < 0:
		var list: Array = keys[clip]
		clip_poses = list.map(_key_pose)
		two_hand_keys = list.map(Katana.key if kind == "katana" else Gear.gs_key)
		if clips_drawn: _start_drawn(clip)
		# From ahead of the right hand the left one lets go first, to take the handle below it.
		if _both_hands() and _stance().hands.L.has("handle"): _start_two_handed()
	player.speed_scale = 1.
	player.play(clip)
	# With the blade out the skill poses need no draw.
	player.seek(Katana.CAST_DRAW if clips_drawn and Katana.CASTS.has(clip) else 0., true)
	state = ""


func _finished(clip: StringName) -> void:
	if String(clip) != action: return
	if (CLIPS[kind] as Dictionary).get("guard_clip", "") == action:
		guard_hold = INF if guard_held else GUARD_HOLD
	else:
		if kind == "greatsword": settled = Heavy.SETTLES.get(action, "")
		elif kind == "greataxe": settled = Axe.SETTLES.get(action, "")
		_end_action()


func _end_action() -> void:
	action = ""
	guard_hold = 0.
	staff_attack = -1
	if staff_fx != null:
		staff_fx.reset()
		(staff_trail.mesh as ImmediateMesh).clear_surfaces()


## Drops the attack or guard: the body eases back to its stance.
func stop() -> void:
	if action.is_empty(): return
	_end_action()
	player.stop()


## Poses the body for this frame (the editor's walk phase and pace: 0 standing, 1 walk, 2 run, 3 sprint).
func animate(delta: float, walk_phase: float, walk_pace: int) -> void:
	if kind.is_empty() and not long_legged(): return
	staff_turn += delta * STAFF_TURN
	phase = walk_phase
	if walk_pace != pace and state == "walk": state = ""
	pace = walk_pace
	if pace: settled = ""
	idle_time += delta
	if guard_hold > 0.:
		guard_hold -= delta
		if guard_hold <= 0.: _end_action()
	var wanted := "attack" if not action.is_empty() else ("walk" if pace else "idle")
	if wanted != state:
		blend_from = output
		wrist_from = wrists.duplicate()
		blend_time = 0.
		blend_length = BLEND_IN if wanted == "attack" else (BLEND_PACE if state in ["walk", "idle"] else BLEND_OUT)
		if not _stance().is_empty(): blend_length = STANCE_IN if wanted == "attack" else maxf(blend_length, STANCE_OUT)
		if wanted == "attack" and kind in ["sword_only", "sword_shield", "dual_daggers"] and not _stance().get("planted", false):
			# STANCE_IN would swallow its quick wind-ups.
			blend_length = BLEND_IN
		if kind == "katana":
			blade_was_out = blade_out
			sheath_was_pulled = sheath_pull
			state_time = 0.
			var stands := wanted == "idle" and not _stance().is_empty()
			via_hilt = wanted == "walk" and blade_out or stands and not blade_out and last_state == "walk"
			if via_hilt or wanted == "attack" and blade_out and not clips_drawn: blend_length = DRAW_REACH
		# A whirl cut short unwinds the short way.
		if blend_from.has("whirl"): blend_from.whirl = wrapf(blend_from.whirl, -PI, PI)
		state = wanted
		last_state = wanted
		_uniform("grip_left", _left_fist())
		_uniform("grip_right", _right_fist())
	var pose: Dictionary
	match state:
		"attack":
			var time := player.current_animation_position if player.is_playing() else player.get_animation(action).length
			pose = _staff_pose(staff_attack, time) if staff_attack >= 0 else _clip_pose(time)
		"walk": pose = _walk_pose()
		_: pose = _idle_pose()
	blend_time += delta
	state_time += delta
	if not blend_from.is_empty() and blend_time < blend_length:
		var weight := smoothstep(0., 1., blend_time / blend_length)
		pose = _mix(blend_from, pose, weight)
	if kind == "spear": _on_shaft(pose)
	if kind == "rifle": _on_rifle(pose)
	if kind == "bow" and Sword.CASTS.has(action): _lay_bow(pose)
	output = pose
	_apply(pose)
	if light != null: _staff_light()


# --- Weapons and effects ----------------------------------------------------------------------------------

## The weapon in a hand's frame (X across the grip, Y toward the tip), as SwordCombat places it: flipped by turn, scaled,
## its grip point at the palm. In a look with a model of its own for the loadout that one (id, at an offset from the palm)
## takes its place.
func _mount(side: String, scene: PackedScene, grip: Vector3, size: float, turn: Basis, id := "", at := Vector3.ZERO) -> Node3D:
	if id.is_empty() or _series().is_empty() or id in Arsenal.OWN_PARTS.get(_series(), []): return _part(hands[side], scene, grip, size, turn)
	var model := _mount_series(side, id, at)
	# In bow units, its string side as the loadout's own bow.
	if id == "bow": model.basis = turn.scaled(Vector3.ONE * size)
	return model


## The series of models the weapon is shown in, "" for its own (mini_arsenal.gd).
func _series() -> String:
	return Arsenal.of(kind.trim_prefix("stowed_"), look)


## From the palm to the tip of the weapon in hand, and to the foot of the staff and the shield, in the look it is shown in.
func tip() -> float:
	return Arsenal.TIPS.get(_series(), {}).get(kind.trim_prefix("stowed_"), TIPS.get(kind, TIPS.get(kind.trim_prefix("stowed_"), 0.))) * weapon_length()


func staff_foot() -> float:
	return Arsenal.STAFF_FOOT.get(_series(), STAFF_FOOT) * weapon_size()


func shield_foot() -> float:
	return Arsenal.SHIELD_FOOT.get(_series(), SHIELD_FOOT) * weapon_size()


func spear_foot() -> float:
	return Spear.Prop.FOOT * weapon_size()


func bow_foot() -> float:
	return BOW_FOOT * weapon_size()


## SHIELD_FIST on the shield as large as it is.
func _shield_fist() -> Vector3:
	return SHIELD_FIST * Vector3(weapon_size(), weapon_size(), 1)


func _mount_series(side: String, id: String, at := Vector3.ZERO) -> Node3D:
	return _series_part(hands[side], id, at)


func _series_part(parent: Node3D, id: String, at := Vector3.ZERO) -> Node3D:
	var model := Arsenal.model(_series(), id)
	if field_toon: Gear.apply_weapon_toon(model, true, true)
	model.position = at
	parent.add_child(model)
	return model


## The gauntlet of one side, to hang on the hip.
func _hang_gauntlet(side: String) -> void:
	var model := Arsenal.gauntlet(_series(), _s(side))
	model.scale = Vector3.ONE * HIP_GAUNTLET_SIZE
	if field_toon: Gear.apply_weapon_toon(model, true, true)
	hands[side].add_child(model)


func _shape_staff(prop: Prop) -> void:
	if _series().is_empty():
		prop.build("staff")
		prop.reach = tip()
		return
	prop.reach = tip()
	prop.accent = Arsenal.STAFF_GEM[_series()]
	var model := Arsenal.model(_series(), "staff")
	if field_toon: Gear.apply_weapon_toon(model, true, true)
	prop.add_child(model)
	if _series() in Arsenal.FACED: staff_head = model


## The face on the staff looks where the character does, and out from the back it is worn on, as far as it can about the
## shaft. Along a shaft that points there itself it looks up. An attack swings the shaft past there: it comes round in time.
func _face_staff(held: Basis, chest: Basis) -> void:
	if staff_head == null: return
	var ahead := Vector3(0, .35, 1).rotated(Vector3.UP, -turner.rotation.y) if turner != null else Vector3(0, .35, 1)
	if on_back(): ahead = chest * Vector3.FORWARD
	held = held.orthonormalized()
	var goal := ahead.slide(held.y)
	var faced := staff_faced.slide(held.y)
	if goal.length() < .05: goal = faced
	if faced.length() > .05: goal = faced.rotated(held.y, clampf(faced.signed_angle_to(goal, held.y), -staff_turn, staff_turn))
	staff_turn = 0.
	if goal.length() < .01: return
	staff_faced = goal.normalized()
	var way := held.transposed() * staff_faced
	staff_head.rotation.y = atan2(-way.z, way.x)


func _weapon_model(scene: PackedScene) -> Node3D:
	var model := scene.instantiate() as Node3D
	if field_toon:
		Gear.apply_weapon_toon(model, true, true)
	return model


func _part(parent: Node3D, scene: PackedScene, grip: Vector3, size: float, turn: Basis) -> Node3D:
	var model := _weapon_model(scene)
	model.basis = turn.scaled(Vector3.ONE * size)
	model.position = -(model.basis * grip)
	parent.add_child(model)
	return model


func _make_arrow() -> Node3D:
	var pivot := Node3D.new()
	var arrow := _weapon_model(Gear.ARROW)
	arrow.scale = Vector3.ONE * Gear.ARROW_SCALE * weapon_size()
	pivot.add_child(arrow)
	return pivot


func _prepare_burial(sword: Node3D) -> void:
	blade_mesh = sword as MeshInstance3D
	if blade_mesh == null: blade_mesh = sword.find_children("*", "MeshInstance3D", true, false)[0]
	var source := blade_mesh.get_active_material(0) as BaseMaterial3D
	buried = ShaderMaterial.new()
	buried.shader = BURIED
	buried.set_shader_parameter("albedo", source.albedo_texture)
	buried.set_shader_parameter("roughness", source.roughness)


func _slashes(profiles: Dictionary, impacts: Dictionary) -> void:
	gear.impacts = impacts
	# The arcs follow the tip: drawn in to a shorter weapon.
	var shorter: float = TIPS[kind] - tip()
	if shorter > 0.:
		for clip: String in profiles:
			for profile: SwordSlashProfile in profiles[clip]:
				if profile.mesh == null: profile.radius -= shorter
	var fx := SlashPlayer.new()
	fx.setup(player, _fx_frame(), profiles, impacts)
	_fx(fx)


## The frame the slash effects are placed in: character space, lowered to the mini's shoulders.
func _fx_frame() -> Node3D:
	var frame := Node3D.new()
	frame.position.y = -FX_DROP
	add_child(frame)
	fx_nodes.append(frame)
	return frame


## The light of the sword's skill poses.
func _cast_fx(bursts: Dictionary, pillar_clip: String, cast := CastFx.new()) -> CastFx:
	cast.player = player
	cast.sword = hands.R
	cast.reach = tip()
	cast.bursts = bursts
	cast.pillar_clip = pillar_clip
	_fx(cast)
	return cast


func _fx(node: Node) -> void:
	add_child(node)
	fx_nodes.append(node)


func _uniform(key: String, value: Variant) -> void:
	for material: ShaderMaterial in materials:
		material.set_shader_parameter(key, value)


# --- Poses ------------------------------------------------------------------------------------------------
# A pose: "hips" and "chest" (Transform3D), "head" (world Basis), per side "upper_"/"fore_" (arm directions), "grip_"
# (the hand's weapon frame), "roll_" and "bend_"
# (optional: roll of the forearm in radians, where the fingers point), "foot_" (ankle target), "turn_" (foot turn, radians), "knee_" (knee direction),
# "sole_" (optional: the whole turn of the foot, in place of turn_), "shrug_" (optional: the shoulder carried along with the arm), and "legs" (1 posed feet, 0 the walk's stride).

func _s(side: String) -> float:
	return -1. if side == "R" else 1.


func _leg_length() -> float:
	return -joint_ankle.y * legs


## The same for what hangs at the belt, which is no higher over the hips of a body made with longer legs.
func _belt_scale() -> float:
	return -ANKLE.y * leg_slider


func _fore_to_grip() -> float:
	# The elbow-to-wrist segment scales; the part of the hand around the handle does not.
	return (joint_arm.y - joint_arm.x) * reach + (joint_arm.z - joint_arm.y)


func _arm_length() -> float:
	return joint_arm.x * reach + _fore_to_grip()


func _pelvis() -> Vector3:
	return Vector3(0, HIP.y * legs, 0)


func _shoulder_rest(side: String) -> Vector3:
	return Vector3(_s(side) * joint_shoulder.x * body, joint_shoulder.y + torso_offset + HIP.y * (legs - 1.), joint_shoulder.z)


func _hip_rest(side: String) -> Vector3:
	return Vector3(_s(side) * joint_hip.x, joint_hip.y * legs, joint_hip.z)


func _knee_local(side: String) -> Vector3:
	return Vector3(_s(side) * joint_knee.x, joint_knee.y * legs, joint_knee.z)


func _ankle_local(side: String) -> Vector3:
	return Vector3(_s(side) * joint_ankle.x, joint_ankle.y * legs, joint_ankle.z)


func _shoulder(pose: Dictionary, side: String) -> Vector3:
	return (pose.chest as Transform3D) * _shoulder_rest(side) + (pose.get("shrug_" + side, Vector3.ZERO) as Vector3)


func _shoulders(pose: Dictionary) -> Vector3:
	return (_shoulder(pose, "R") + _shoulder(pose, "L")) * .5


## Turn about a point, then move by offset.
func _about(turn: Basis, point: Vector3, offset: Vector3) -> Transform3D:
	return Transform3D(turn, offset + point - turn * point)


## A hand frame: fingers across the grip (square to the blade), blade along Y.
func _grip(fingers: Vector3, blade: Vector3) -> Basis:
	blade = blade.normalized()
	var across := fingers.slide(blade)
	if across.length_squared() < .0001: across = Vector3.BACK.slide(blade)
	across = across.normalized()
	return Basis(across, blade, across.cross(blade))


## Pelvis, chest, head and feet of a SwordCombat key (SwordCombat._pose), the arms hanging.
func _body(key: Dictionary) -> Dictionary:
	var ll := _leg_length()
	var center := _pelvis()
	var hip_yaw := deg_to_rad(key.get("hip_yaw", 0.))
	var offset: Vector3 = key.get("hip", Vector3.ZERO) * ll
	var pose := {"legs": 1.}
	pose.hips = _about(Basis(Vector3.UP, hip_yaw), center, offset)
	var turn := deg_to_rad(key.get("feet_turn", 0.))
	var stance: float = key.get("stance", 0.)
	for side: String in ["R", "L"]:
		var foot := _hip_rest(side) + _ankle_local(side) + Vector3(_s(side) * stance * ll, 0, 0)
		var out := foot - center
		out.y = 0.
		foot += Basis(Vector3.UP, turn) * out - out
		pose["foot_" + side] = foot + (key.get("step" if side == "R" else "back", Vector3.ZERO) as Vector3) * ll
		pose["turn_" + side] = turn
		pose["knee_" + side] = Basis(Vector3.UP, turn) * Vector3.BACK
	var yaw := deg_to_rad(key.get("yaw", 0.))
	var chest := Basis.from_euler(Vector3(deg_to_rad(key.get("pitch", 0.)), yaw, 0)) * Basis(Vector3.UP, hip_yaw)
	if key.has("roll"): chest = Basis(Vector3.BACK, deg_to_rad(key.roll)) * chest
	pose.chest = _about(chest, center + Vector3(0, SPINE, 0), offset)
	pose.head = Basis(Vector3.RIGHT, deg_to_rad(key.get("nod", 0.))) * Basis(Vector3.UP, -(yaw + hip_yaw) * key.get("look", .7)) * chest
	if key.has("tilt"): pose.head = Basis(Vector3.BACK, deg_to_rad(key.tilt)) * (pose.head as Basis)
	for side: String in ["R", "L"]:
		_hang(pose, side)
	return pose


func _hang(pose: Dictionary, side: String) -> void:
	var mirror := Vector3(_s(side), 1, 1)
	var chest: Basis = (pose.chest as Transform3D).basis
	pose["upper_" + side] = (chest * (HANG[0] * mirror)).normalized()
	pose["fore_" + side] = (chest * (HANG[1] * mirror)).normalized()
	_rest_grip(pose, side)


## The hand's weapon carried along with the forearm from where the hanging hand holds it (SwordCombat._aim_arm).
func _rest_grip(pose: Dictionary, side: String) -> void:
	var mirror := Vector3(_s(side), 1, 1)
	var hang := (HANG[1] * mirror).normalized()
	var held: Basis
	if kind == "sword_shield" and side == "L":
		var up := (Vector3.UP * 2. - hang).normalized()
		var face := Gear.SHIELD_FACE.slide(up).normalized()
		held = Basis(up.cross(face), up, face)
	else:
		held = _grip(hang, Gear.SWORD_REST_BLADE * mirror)
	pose["grip_" + side] = Basis(Quaternion(hang, pose["fore_" + side])) * held


## A SwordCombat attack key as a mini pose.
func _key_pose(key: Dictionary) -> Dictionary:
	if key.get("plants", false): return _planted_pose(key)
	if Stances.STANDARD.has(kind) and not (key.has("blade") or key.has("blade_l")):
		# The stance the attack leaves and comes back to; not with the blade in the ground.
		var spec := _stance()
		return _weapon_stance(_own_stance() if spec.get("planted", false) and not kind in ["staff", "spear"] else spec)
	if kind == "bow" and key.size() <= 2 and not key.has("ready") and not _stance().is_empty():
		# The skill poses leave the chosen stance and come back to it.
		return _weapon_stance(_stance())
	if key.get("ready", false) and kind == "bow": key = Gear.BW_READY.merged(key)
	elif kind == "katana":
		if key.get("rest", false) and not _stance().is_empty(): return _weapon_stance(_stance())
		key = Katana.key(key)
	else: key = Gear.gs_key(key)
	if not (key.has("blade") or key.has("blade_l") or key.has("bow")):
		var rest := _rest()
		if key.has("spin"): _spin(rest, key.spin)
		return rest
	var pose := _body(key)
	if key.has("turn"): _turn_feet(pose, key.turn)
	if key.has("bow"):
		_bow_arms(pose, key)
	elif kind == "rifle" and key.has("arm"):
		_cast_rifle(pose, key)
	elif kind == "rifle":
		_hold_rifle(pose, _shoulders(pose) + key.grip * _arm_length(), key)
		pose.aim = key.get("aim", 0.)
	elif key.has("grip"):
		var offset: Vector3 = key.grip
		var blade := (key.blade as Vector3).normalized()
		var point := _shoulders(pose) + offset * _arm_length()
		if kind == "katana" and key.get("hilt", false):
			# One slant for every pose on the hilt: the one that keeps the scabbard off the ground in the lowest of them.
			blade = _above_ground(point + Vector3.UP * (Katana.LOWEST - (key.hip as Vector3).y) * _leg_length(), blade)
		if (kind in TWO_HANDED or kind == "katana") and not key.get("one_hand", false): _clear_chest(pose, point)
		_hold(pose, "R", point, blade, key.get("elbow", Vector3.ZERO), key.get("edge", Vector3.ZERO))
		if key.has("grip_l"):
			_hold(pose, "L", _shoulders(pose) + key.grip_l * _arm_length(), key.blade_l, key.get("elbow_l", Vector3.ZERO), key.get("edge_l", Vector3.ZERO))
		elif kind == "spear":
			if not key.get("one_hand", false):
				pose.along_L = key.along * weapon_size()
				_hold(pose, "L", _arm_joints(pose, "R")[2] + blade * pose.along_L, blade, key.elbow_l)
		elif not key.get("one_hand", false):
			_hold(pose, "L", point - blade * Gear.GS_HAND_SPACING, blade)
		var bend := deg_to_rad(key.get("off_bend", 0.))
		if bend != 0.: pose.fore_L = Basis(Vector3.RIGHT, -bend) * (pose.fore_L as Vector3)
		if key.has("off"):
			pose.upper_L = (key.off[0] as Vector3).normalized()
			pose.fore_L = (key.off[1] as Vector3).normalized()
			_rest_grip(pose, "L")
	else:
		var arm: Array = key.arm
		var off: Array = key.get("off", [Vector3(.65, -.55, .25), Vector3(-.2, .3, .8)])
		for spec in [["R", arm], ["L", off]]:
			pose["upper_" + spec[0]] = (spec[1][0] as Vector3).normalized()
			pose["fore_" + spec[0]] = (spec[1][1] as Vector3).normalized()
			_rest_grip(pose, spec[0])
		if key.has("blade"): pose.grip_R = _grip(pose.fore_R, key.blade)
		if key.has("blade_l"): pose.grip_L = _grip(pose.fore_L, key.blade_l)
		if kind == "bow": pose.seat_L = BOW_SEAT
		if key.has("shield"):
			var face := (key.shield as Vector3).normalized()
			var up := (key.get("shield_up", Vector3.UP) as Vector3).slide(face).normalized()
			pose.grip_L = Basis(up.cross(face), up, face)
	if kind == "sword_shield" and not key.has("shield"): _carry_shield(pose)
	if kind == "staff":
		# What a longer staff has more is above the hand.
		pose.slide_R = (STAFF_CAST_SLIDE - STAFF_FOOT) * weapon_size() + staff_foot()
		pose.wrist_R = 1.
	if key.get("free", false): pose.free_L = 1.
	if key.has("spin"): _spin(pose, key.spin)
	if key.has("palm"): _reverse_grip(pose, key.palm)
	if kind == "spear":
		pose.free_L = 1. if key.get("one_hand", false) else 0.
		pose.slide_R = key.get("slide", 0.) * weapon_size()
		if key.get("butt", false): pose.slide_R = spear_foot() - _arm_joints(pose, "R")[2].y
	if kind in ["spear", "fists", "rifle"]:
		for value: String in KEY_VALUES:
			if key.has(value): pose[value] = key[value]
		for side: String in ["R", "L"]:
			if key.has("knee_" + side): pose["knee_" + side] = (key["knee_" + side] as Vector3).normalized()
			if key.has("faces_" + side): _lay_hand(pose, side, pose["fore_" + side], key["faces_" + side])
	return pose


func _reverse_grip(pose: Dictionary, roll: float) -> void:
	pose.roll_R = deg_to_rad(roll) * _s("R")
	pose.wrist_R = 1.


## The body of key beside the planted greatsword or axe: the hand stays where its planted stance has it, "rise" arm lengths
## above. Without a body, that stance itself.
func _planted_pose(key: Dictionary) -> Dictionary:
	var spec := _plant_spec()
	var pose := _weapon_stance(spec)
	pose.erase("facing")
	if key.has("hip"):
		var stood := pose
		pose = _body(key)
		_turn_feet(pose, key.turn)
		pose.plant = _arm_joints(stood, "R")[2] + Vector3.UP * key.get("rise", 0.) * _arm_length()
		_hold_planted(pose)
		pose.grip_R = _grip(pose.fore_R, spec.hands.R.blade)
		pose.slide_R = stood.slide_R
		pose.upper_L = (key.off[0] as Vector3).normalized()
		pose.fore_L = (key.off[1] as Vector3).normalized()
		_rest_grip(pose, "L")
	else: pose.plant = _arm_joints(pose, "R")[2]
	_reverse_grip(pose, spec.hands.R.get("roll", 0.))
	return pose


func _plant_spec() -> Dictionary:
	return Stances.STANCES.greataxe_planted if kind == "greataxe" else Stances.STANCES.greatsword_planted


## The right hand on the hilt of the planted sword (pose.plant); an arm too short for the crouch keeps the body higher.
func _hold_planted(pose: Dictionary) -> void:
	var length := (joint_arm.x * reach + _fore_to_grip()) * .99
	var way: Vector3 = pose.plant - _shoulder(pose, "R")
	if way.length() > length:
		var flat := Vector2(way.x, way.z).length()
		var lift := Vector3.UP * maxf(0., way.y - sqrt(maxf(0., length * length - flat * flat)))
		pose.hips = (pose.hips as Transform3D).translated(lift)
		pose.chest = (pose.chest as Transform3D).translated(lift)
	_reach(pose, "R", pose.plant, _plant_spec().hands.R.elbow)


## The shield of an arm in motion: upright, its face outwards and the way the arm points.
func _carry_shield(pose: Dictionary) -> void:
	var fore: Vector3 = pose.fore_L
	var face := Vector3(maxf(fore.x, 0.) + .8, 0, fore.z * .8).normalized()
	pose.grip_L = Basis(Vector3.UP.cross(face), Vector3.UP, face)


## The shield's foot swung out where the hand is too low for it.
func _lean_shield(pose: Dictionary) -> void:
	var held: Basis = pose.grip_L
	var rise := clampf((_arm_joints(pose, "L")[2].y - GROUND_GAP) / shield_foot(), .3, 1.)
	if held.y.y <= rise: return
	var out := Vector3(held.z.x, 0, held.z.z).normalized()
	var up := Vector3.UP * rise - out * sqrt(1. - rise * rise)
	var face := held.z.slide(up).normalized()
	pose.grip_L = Basis(up.cross(face), up, face)


## The left arm behind the shield of pose: the forearm along its back, the back of the hand towards it. The shield keeps
## its facing and, as far as the arm reaches, its place; it is raised where its foot would go into the ground.
func _strap_shield(pose: Dictionary) -> Dictionary:
	var out := pose.duplicate()
	var held: Basis = pose.grip_L
	var fore := (held * SHIELD_FORE).normalized()
	var shoulder := _shoulder(pose, "L")
	var fist: Vector3 = _arm_joints(pose, "L")[2] + held * _shield_fist()
	fist.y = maxf(fist.y, GROUND_GAP + (held * (_shield_fist() + Vector3(0, shield_foot(), 0))).y)
	out.fore_L = fore
	out.upper_L = (fist - fore * _fore_to_grip() - shoulder).normalized()
	_lay_hand(out, "L", fore, -held.z)
	return out


## Each foot, and its knee, pointed outwards by turn's degrees.
func _turn_feet(pose: Dictionary, turn: Dictionary) -> void:
	for side: String in ["R", "L"]:
		var out := deg_to_rad(turn[side]) * _s(side)
		pose["turn_" + side] = out
		pose["knee_" + side] = Basis(Vector3.UP, out) * Vector3.BACK


## Both hands wound to one side draw the far arm across the chest: its shoulder comes forward, off the chest.
func _clear_chest(pose: Dictionary, point: Vector3) -> void:
	var chest := (pose.chest as Transform3D).basis
	for side: String in ["R", "L"]:
		var way := chest.transposed() * (point - _shoulder(pose, side)).normalized()
		pose["shrug_" + side] = chest * CHEST_CLEARANCE * maxf(0., -_s(side) * way.x) * _arm_length()


## The loadout's stance at the start of its breath: what attacks start from and end in.
func _rest() -> Dictionary:
	match kind:
		"bow": return _key_pose({"ready": true})
		"katana": return _key_pose({"kamae": true})
	var spec := _gait()
	if spec.is_empty(): return _body({})
	return _stance_pose(spec.stance, 0.)


## SwordGait's stance and gait for the loadout ({} for the bow, katana and staff).
func _gait() -> Dictionary:
	match kind:
		"sword_only", "sword_shield":
			# Runs carry the sword exactly as the walk does.
			var left := {"L": {"free": true}} if kind == "sword_only" else {}
			return {"walk": Gait.ARMED_WALK_STYLE.merged(left),
				"run": Gait.ARMED_RUN_STYLE.merged({"sword": Gait.WALK_SWORD}, true).merged(left)}
		"greatsword", "greataxe": return Gait.GREATSWORD
		"dual_daggers": return Gait.DAGGER
	return {}


## SwordGait._stance: the half-turned stance, breathing, the weight drifting, both hands held as its holds say.
func _stance_pose(spec: Dictionary, at: float) -> Dictionary:
	var ll := _leg_length()
	var breath := sin(TAU * at)
	var shift := sin(TAU * at + 1.3)
	var drift := sin(TAU * at + 2.4)
	var center := _pelvis()
	var offset := Vector3(spec.shift * shift, -spec.drop + spec.bob * breath, 0) * ll
	var pose := {"legs": 1.}
	pose.hips = _about(Cycle._turn(spec.lean * .4, spec.hip_yaw, 0.), center, offset)
	pose.chest = _about(Cycle._turn(spec.lean - spec.breath * breath, spec.chest_yaw, 0.), center + Vector3(0, SPINE, 0), offset)
	pose.head = Cycle._turn(spec.nod, spec.chest_yaw * spec.head_yaw, 0.)
	for side: String in ["R", "L"]:
		var turn := deg_to_rad(spec.lead_turn if side == "L" else spec.rear_turn)
		pose["foot_" + side] = _hip_rest(side) + _ankle_local(side) + (spec.lead if side == "L" else spec.rear) * ll
		pose["turn_" + side] = turn
		pose["knee_" + side] = Basis(Vector3.UP, turn) * Vector3(.2 * _s(side), 0, 1)
	var chest := Cycle._turn(spec.lean, spec.chest_yaw, 0.)
	_gait_hold(pose, "R", chest, Gait._side_hold(spec, "R"), drift)
	_gait_hold(pose, "L", chest, Gait._side_hold(spec, "L"), breath)
	return pose


## SwordGait._hold: the wrist where the hold says (arm lengths from the shoulder in the chest's frame) by arm IK,
## the weapon along its aim; a free arm hangs or swings as the walk's.
func _gait_hold(pose: Dictionary, side: String, chest: Basis, hold: Dictionary, swing: float) -> void:
	if hold.get("free", false):
		_free_arm(pose, side, Cycle.WALK_STYLE.merged(hold, true), swing, chest)
		return
	var wrist: Vector3 = _shoulder(pose, side) + chest * (hold.wrist + hold.get("swing", Vector3.ZERO) * swing) * _arm_length()
	_reach(pose, side, wrist, chest * (hold.elbow as Vector3))
	var aim: Vector3 = (hold.aim + hold.get("aim_swing", Vector3.ZERO) * swing).normalized()
	if kind == "sword_shield" and side == "L":
		var up := Vector3.UP.slide(aim).normalized()
		pose.grip_L = Basis(up.cross(aim), up, aim)
	else:
		pose["grip_" + side] = _grip(pose["fore_" + side], aim)


## GaitCycle._swing_arm: an empty arm hanging out from the side, swung forward (+1) or back (-1) about the shoulder.
func _free_arm(pose: Dictionary, side: String, style: Dictionary, swing: float, chest: Basis) -> void:
	var outward := _s(side)
	var spread := deg_to_rad(maxf(style.arm_out, ARM_OUT))
	var hang := Vector3(outward * sin(spread), -cos(spread), 0.)
	var forward := maxf(swing, 0.)
	var upper: float = style.arm_offset + style.arm_swing * swing
	var elbow: float = style.elbow + style.elbow_swing * forward
	pose["upper_" + side] = (chest * Basis(Vector3.RIGHT, -deg_to_rad(upper)) * hang).normalized()
	pose["fore_" + side] = (chest * (Basis(Vector3.RIGHT, -deg_to_rad(upper + elbow)) * hang + Vector3(-outward * style.cross * forward, 0, 0))).normalized()
	_rest_grip(pose, side)


## An arm with the weapon put away, as mini.gdshader's unarmed one: at rest, or swung forward (+1) or back (-1) at a walk
## (speed 0) or run (1). Beside a weapon on the hip it hangs just far enough out to pass it, or rests on the katana.
func _stowed_arm(pose: Dictionary, side: String, chest: Basis, swing := 0., speed := -1.) -> void:
	if kind == "stowed_katana" and side == "L":
		_katana_frames()
		_hold(pose, side, (pose.hips as Transform3D) * (sheath_rest.origin + REST_ON_HILT.palm), Vector3.FORWARD, REST_ON_HILT.elbow)
		_lay_hand(pose, side, REST_ON_HILT.fingers, REST_ON_HILT.faces)
		return
	var beside: bool = side in HIP_WORN.get(kind, [])
	var out := ARM_PAST_WEAPON if beside else ARM_FREE
	if beside: swing *= SWING_PAST_WEAPON
	var upper := -.075 - .025 * _s(side)
	var elbow := .23
	if speed >= 0.:
		upper = swing * (.34 + .39 * speed) - .14 - .35 * speed
		elbow = .28 + .91 * speed + .12 * swing
		if long_legged():
			# At a run folded and close to the body, the hand from the hip up to the chest.
			upper = swing * .38 - .03 if speed == 0. else swing * .60 - .12
			if speed > 0.: elbow = 1.40 + .14 * swing
	var spread := Vector2(deg_to_rad(out.x + hang_out), deg_to_rad(out.y + hang_out))
	pose["upper_" + side] = (chest * Basis(Vector3.RIGHT, -upper) * Vector3(_s(side) * sin(spread.x), -cos(spread.x), 0)).normalized()
	var fore := Basis(Vector3.RIGHT, -upper - elbow) * Vector3(_s(side) * sin(spread.y), -cos(spread.y), 0)
	if long_legged() and speed > 0.: fore.x -= _s(side) * (.30 + .18 * swing)
	pose["fore_" + side] = (chest * fore).normalized()
	_rest_grip(pose, side)


## SwordCombat._bow_arms: the left palm on the grip, the right drawing, bracing the upper limb, or hanging.
func _bow_arms(pose: Dictionary, key: Dictionary) -> void:
	var shoulders := _shoulders(pose)
	var up := (key.bow_up as Vector3).normalized()
	var bow_point: Vector3 = shoulders + key.bow * _arm_length()
	_hold(pose, "L", bow_point, up)
	if key.has("draw"):
		var hand_point: Vector3 = shoulders + key.draw * _arm_length()
		_reach(pose, "R", hand_point, key.get("elbow", Gear.BW_DRAW_ELBOW))
		pose.grip_R = _grip(pose.fore_R, bow_point - hand_point)
	elif key.has("hold"):
		_hold(pose, "R", bow_point + up * (key.hold as float) * _arm_length(), up)


## SwordCombat._hold: the palm on a handle point, the fingers carrying on the arm's line square to the blade
## (or along edge), the elbow bending toward elbow or the side's pole.
func _hold(pose: Dictionary, side: String, point: Vector3, blade: Vector3, elbow := Vector3.ZERO, edge := Vector3.ZERO) -> void:
	var fingers := point - _shoulder(pose, side)
	if not edge.slide(blade.normalized()).is_zero_approx(): fingers = edge
	_reach(pose, side, point, Gear.GS_POLES[side] if elbow == Vector3.ZERO else elbow)
	pose["grip_" + side] = _grip(fingers, blade)


## Two-bone arm IK: the palm to target, the elbow bending toward hint.
func _reach(pose: Dictionary, side: String, target: Vector3, hint: Vector3) -> void:
	var shoulder := _shoulder(pose, side)
	if trunk_size != Vector2.ZERO and kind.is_empty(): target = _before_trunk(pose, target)
	var joints := _two_bone(shoulder, target, joint_arm.x * reach, _fore_to_grip(), hint)
	pose["upper_" + side] = (joints[0] - shoulder).normalized()
	pose["fore_" + side] = (joints[1] - joints[0]).normalized()


## The right hand's weapon laid on the shoulder of a body broader than the human's: the hand before the chest, the weapon
## from there over the top of the shoulder, whichever way the trunk leans.
func _shoulder_weapon(pose: Dictionary) -> void:
	var chest: Transform3D = pose.chest
	var mirror := Vector3(-1, 1, 1)
	var edge := carry_edge()
	var upright := CARRY_EDGE.has(kind) or kind in TWO_HANDED
	var top := chest * ((carry_at + edge) * mirror + Vector3(-joint_shoulder.x * (body - 1.), torso_offset + HIP.y * (legs - 1.), 0))
	_reach(pose, "R", _shoulder(pose, "R") + chest.basis * (carry_hand * _arm_length() + edge * .7) * mirror, chest.basis * Vector3(-.45, -1, .1))
	# The swords stand on their edge, the axe with its bit up.
	var across := chest.basis * (Vector3.UP if upright else Vector3.RIGHT)
	pose.grip_R = _grip(across, top - (_arm_joints(pose, "R")[2] as Vector3))
	# The fist closes round the handle, whichever way the blade is turned: the forearm turned to it, so that the wrist has little left to bend.
	if not upright: return
	pose.loose = 1.
	pose.carried = 1.
	if kind in HANDLED: return
	var axis := Vector3(-1, -1, 0).normalized()
	var upper := Basis(Quaternion(axis, pose.upper_R))
	pose.roll_R = _handle_roll("R", Basis(Quaternion(upper * axis, pose.fore_R)) * upper, pose)


## The same for the rifle: its wood on the top of the shoulder, the muzzle up behind it and clear of the hair, the hand
## wherever that leaves the grip. An arm too short for that holds it nearer to the shoulder.
func _shoulder_rifle(pose: Dictionary, hand: Dictionary) -> void:
	var chest: Transform3D = pose.chest
	var top := chest * (carry_at * Vector3(-1, 1, 1) + Vector3(-joint_shoulder.x * (body - 1.), torso_offset + HIP.y * (legs - 1.), 0))
	var blade := (chest.basis * RIFLE_OVER).normalized()
	var hold := _grip(Vector3.DOWN, blade)
	var shoulder := _shoulder(pose, "R")
	var rest := Rifle.REST
	var palm := top - hold * rest * weapon_size()
	while palm.distance_to(shoulder) > _arm_length() * .96 and rest.y > .10:
		rest.y -= .005
		rest.x = lerpf(Rifle.LEVER.x, Rifle.REST.x, smoothstep(Rifle.LEVER.y, Rifle.REST.y, rest.y))
		palm = top - hold * rest * weapon_size()
	_hold_rifle(pose, palm, hand.merged({"blade": blade, "elbow": chest.basis * Vector3(-.45, -1, .1)}, true))


## The point, if it lies inside a trunk deeper than the human's, brought out to just before it.
func _before_trunk(pose: Dictionary, target: Vector3) -> Vector3:
	var chest: Transform3D = pose.chest
	var at := chest.affine_inverse() * target
	var middle := _pelvis().y
	if at.z < .02 or at.y < middle or at.y > _shoulder_rest("R").y + .02: return target
	var across := clampf(absf(at.x) / (trunk_size.x + .03), 0., 1.)
	at.z = maxf(at.z, trunk_size.y * sqrt(1. - across * across) + .035)
	return chest * at


func _two_bone(root: Vector3, target: Vector3, a: float, b: float, hint: Vector3) -> Array:
	var line := target - root
	var d := clampf(line.length(), absf(a - b) + .001, (a + b) * .999)
	var direction := line.normalized() if line.length_squared() > 1e-8 else Vector3.DOWN
	var pole := hint.slide(direction)
	if pole.length_squared() < 1e-6: pole = Vector3.BACK.slide(direction)
	pole = pole.normalized()
	var bend := clampf((a * a + d * d - b * b) / (2. * a * d), -1., 1.)
	return [root + (direction * bend + pole * sqrt(1. - bend * bend)) * a, root + direction * d]


## SwordCombat._spin_pose: the whole body turned about the pelvis.
func _spin(pose: Dictionary, degrees: float) -> void:
	var turn := Basis(Vector3.UP, deg_to_rad(degrees))
	var around := Transform3D(turn, Vector3.ZERO)
	pose.hips = around * (pose.hips as Transform3D)
	pose.chest = around * (pose.chest as Transform3D)
	pose.head = turn * (pose.head as Basis)
	for side: String in ["R", "L"]:
		for part: String in ["upper_", "fore_", "knee_", "foot_"]:
			pose[part + side] = turn * (pose[part + side] as Vector3)
		pose["grip_" + side] = turn * (pose["grip_" + side] as Basis)
		pose["turn_" + side] += deg_to_rad(degrees)


func _mix(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var out := {}
	for key: String in b:
		if not a.has(key):
			out[key] = b[key]
			continue
		var from: Variant = a[key]
		var to: Variant = b[key]
		match typeof(to):
			TYPE_TRANSFORM3D: out[key] = (from as Transform3D).interpolate_with(to, t)
			TYPE_BASIS: out[key] = (from as Basis).slerp(to, t)
			TYPE_VECTOR3:
				out[key] = (from as Vector3).slerp(to, t) if key in DIRECTIONS else (from as Vector3).lerp(to, t)
			_: out[key] = lerpf(from, to, t)
	for key: String in STANCE_VALUES:
		if a.has(key) != b.has(key):
			out[key] = lerpf(a.get(key, STANCE_VALUES[key]), b.get(key, STANCE_VALUES[key]), t)
	for side: String in ["R", "L"]:
		var shrug := "shrug_" + side
		if a.has(shrug) != b.has(shrug): out[shrug] = (a.get(shrug, Vector3.ZERO) as Vector3).lerp(b.get(shrug, Vector3.ZERO), t)
		var sole := "sole_" + side
		if a.has(sole) != b.has(sole):
			out[sole] = (a.get(sole, Basis(Vector3.UP, a["turn_" + side])) as Basis).slerp(b.get(sole, Basis(Vector3.UP, b["turn_" + side])), t)
		var bend := "bend_" + side
		if a.has(bend) != b.has(bend):
			out[bend] = (a.get(bend, a["fore_" + side]) as Vector3).slerp(b.get(bend, b["fore_" + side]), t)
	return out


## The attack at time: its keys' poses linearly between keys (as the game's clips), the left hand kept on the handle
## and the scabbard as SwordCombat's grip modifier keeps it.
func _clip_pose(time: float) -> Dictionary:
	var list: Array = keys[action]
	var pose: Dictionary = clip_poses[-1]
	for index in range(1, list.size()):
		if time <= list[index].t:
			var start: float = list[index - 1].t
			var span: float = list[index].t - start
			pose = _mix(clip_poses[index - 1], clip_poses[index], _eased(list[index], clampf((time - start) / span, 0., 1.)) if span > 0. else 1.)
			if list[index - 1].get("plants", false): _hold_planted(pose)
			break
	if kind in TWO_HANDED or kind == "katana":
		var two := _key_weight(time, func(key: Dictionary) -> float: return 0. if key.get("one_hand", false) else 1.)
		if kind == "katana": _keep_reach(pose, two, 1. - _key_weight(time, Katana.pull))
		_hand_on_handle(pose, two)
		if kind in TWO_HANDED:
			pose.whirl = Heavy.whirl(action, time)
			_uniform("grip_left", two > .5)
	if two_hand_keys[0].has("revolution"):
		# Turn after IK so the elbow poles rotate with the torso.
		_spin(pose, _key_weight(time, func(key: Dictionary) -> float: return key.revolution))
		for side in ["R", "L"]:
			pose["turn_" + side] = wrapf(pose["turn_" + side], -PI, PI)
	if kind == "sword_shield": _lean_shield(pose)
	# The knee folds as a sitting body's.
	if action == Rifle.HEAVY: pose.floor = 0.
	if kind == "spear":
		pose.whirl = Spear.whirl(action, time)
		pose.gone = 1. if action == Spear.JUMP and time > Spear.GONE.x and time < Spear.GONE.y else 0.
	if kind == "katana":
		var pull := _key_weight(time, Katana.pull)
		var saya := _key_weight(time, func(key: Dictionary) -> float: return 1. if key.get("saya", false) else 0.)
		pose.whirl = Katana.whirl(list, time)
		_uniform("grip_left", pose.get("free_L", 0.) < .5)
		_katana(pose, pull, saya, action, time)
	return pose


## The way from the key before: linear, or by the key's "ease" (Godot's ease curves: under 1 it brakes into the key, over
## 1 it gathers speed, negative it does both).
func _eased(key: Dictionary, way: float) -> float:
	return ease(way, key.ease) if key.has("ease") else way


func _key_weight(time: float, weight_of: Callable) -> float:
	var previous: Dictionary = two_hand_keys[0]
	for key: Dictionary in two_hand_keys:
		var weight: float = weight_of.call(key)
		if key.t >= time:
			if key.t <= previous.t: return weight
			return lerpf(weight_of.call(previous), weight, _eased(key, inverse_lerp(previous.t, key.t, time)))
		previous = key
	return weight_of.call(previous)


## The joints of a pose: per side the shoulder, elbow and palm.
func _arm_joints(pose: Dictionary, side: String) -> Array:
	var shoulder := _shoulder(pose, side)
	var elbow: Vector3 = shoulder + pose["upper_" + side] * joint_arm.x * reach
	return [shoulder, elbow, elbow + pose["fore_" + side] * _fore_to_grip()]


## The left palm moved onto the handle below the right one, by weight.
func _hand_on_handle(pose: Dictionary, weight: float) -> void:
	if weight <= 0.: return
	var blade: Vector3 = (pose.grip_R as Basis).y
	var held := pose.duplicate()
	_hold(held, "L", _arm_joints(pose, "R")[2] - blade * pose.get("apart", Gear.GS_HAND_SPACING), blade)
	_blend_arm(pose, held, "L", weight)


## A katana's cut on any body: the tip kept out of the ground (by weight clear) and the handle where the left hand
## reaches it too (by weight two).
func _keep_reach(pose: Dictionary, two: float, clear: float) -> void:
	var palm: Vector3 = _arm_joints(pose, "R")[2]
	pose.grip_R = (pose.grip_R as Basis).slerp(_raised(pose.grip_R, palm), clear)
	if two <= 0.: return
	var low: Vector3 = (pose.grip_R as Basis).y * Gear.GS_HAND_SPACING
	var length := _arm_length() * .985
	var point := palm
	for i in 24:
		var over := (point - low - _shoulder(pose, "L")).limit_length(length) + _shoulder(pose, "L") - point + low
		point += over
		point = _shoulder(pose, "R") + (point - _shoulder(pose, "R")).limit_length(length)
		if over.length() < .0002: break
	if point.distance_to(palm) < .0005: return
	_reach(pose, "R", palm.lerp(point, two), pose.upper_R)


## The spear kept off the ground at both ends, and the left palm on its shaft, both hands moved to where the left one reaches
## it (by how much it holds it at all).
func _on_shaft(pose: Dictionary) -> void:
	var palm: Vector3 = _arm_joints(pose, "R")[2]
	var hold: Basis = (pose.grip_R as Basis).orthonormalized()
	pose.grip_R = hold
	var slide: float = pose.get("slide_R", 0.)
	var height: float = palm.y + pose.get("lift", 0.)
	var steep := clampf(hold.y.y, (GROUND_GAP - height) / (tip() + slide), INF)
	if spear_foot() - slide > .01: steep = minf(steep, (height + .001) / (spear_foot() - slide))
	steep = clampf(steep, -1., 1.)
	if absf(steep - hold.y.y) > .0005:
		var level := Vector3(hold.y.x, 0, hold.y.z)
		level = level.normalized() if level.length_squared() > 1e-6 else Vector3.BACK
		pose.grip_R = Basis(Quaternion(hold.y.normalized(), level * sqrt(1. - steep * steep) + Vector3.UP * steep)) * hold
		pose.grip_R = (pose.grip_R as Basis).orthonormalized()
	# Upright, it is pushed up through the hand instead.
	if steep > .9 and height < (spear_foot() - slide) * steep: pose.slide_R = spear_foot() - height / steep
	var two: float = 1. - pose.get("free_L", 0.)
	if two <= 0.: return
	var blade: Vector3 = (pose.grip_R as Basis).y.normalized()
	var ahead: Vector3 = blade * pose.get("along_L", Spear.ALONG * weapon_size())
	var point := _both_reach(pose, palm, ahead)
	if point.distance_to(palm) > .0005:
		_reach(pose, "R", palm.lerp(point, two), pose.upper_R)
		# Drawn down by that, the hand takes the shaft lower, so that its foot stays on the ground.
		var under: float = (spear_foot() - pose.get("slide_R", 0.)) * blade.y - _arm_joints(pose, "R")[2].y - pose.get("lift", 0.)
		if blade.y > .1 and under > 0.: pose.slide_R = pose.get("slide_R", 0.) + under / blade.y
	var held := pose.duplicate()
	_hold(held, "L", _arm_joints(pose, "R")[2] + ahead, blade, pose.upper_L + Vector3.DOWN * .05)
	_blend_arm(pose, held, "L", two)


## The rifle in both hands, the right palm at a point: hold as a key of mini_rifle.gd or a hand of mini_weapon_stances.gd.
## at_: where on the rifle each palm is, in its frame; thumb_: the way that thumb looks.
func _hold_rifle(pose: Dictionary, palm: Vector3, hold: Dictionary) -> void:
	var by_wood: bool = hold.get("by_wood", false)
	pose.at_R = Rifle.WOOD * weapon_size() if by_wood else Vector3.ZERO
	pose.thumb_R = Rifle.WOOD_THUMB if by_wood else Rifle.GRIP_THUMB
	pose.at_L = Rifle.FORE * weapon_size()
	pose.thumb_L = Rifle.WOOD_THUMB
	_hold(pose, "R", palm, hold.blade, hold.elbow, hold.get("down", Vector3.DOWN))
	if hold.has("elbow_l"):
		var fore: Vector3 = _arm_joints(pose, "R")[2] + (pose.grip_R as Basis) * (pose.at_L - pose.at_R)
		_hold(pose, "L", fore, hold.blade, hold.elbow_l)
	else: pose.free_L = 1.


## The rifle in a skill pose of mini_sword.gd: in the right hand as the sword, the trigger where the fingers point; the
## left hand under its wood with "elbow_l", else flung out.
func _cast_rifle(pose: Dictionary, key: Dictionary) -> void:
	for spec: Array in [["R", key.arm], ["L", key.off]]:
		pose["upper_" + spec[0]] = (spec[1][0] as Vector3).normalized()
		pose["fore_" + spec[0]] = (spec[1][1] as Vector3).normalized()
	_rest_grip(pose, "L")
	var hold := {"blade": key.blade, "elbow": pose.upper_R, "down": pose.fore_R}
	if key.has("elbow_l"): hold.elbow_l = key.elbow_l
	_hold_rifle(pose, _arm_joints(pose, "R")[2], hold)


## The rifle's point kept off the ground, and the left palm under its wood, both hands moved to where it reaches that.
func _on_rifle(pose: Dictionary) -> void:
	var palm: Vector3 = _arm_joints(pose, "R")[2]
	pose.grip_R = _raised((pose.grip_R as Basis).orthonormalized(), palm)
	var two: float = 1. - pose.get("free_L", 0.)
	if two <= 0.: return
	var hold: Basis = pose.grip_R
	var ahead: Vector3 = hold * (pose.at_L - pose.at_R)
	var point := _both_reach(pose, palm, ahead)
	if point.distance_to(palm) > .0005: _reach(pose, "R", palm.lerp(point, two), pose.upper_R)
	var held := pose.duplicate()
	_hold(held, "L", _arm_joints(pose, "R")[2] + ahead, hold.y, pose.upper_L + Vector3.DOWN * .05)
	_blend_arm(pose, held, "L", two)


## The right palm's place nearest to point from which the left one reaches ahead of it too.
func _both_reach(pose: Dictionary, point: Vector3, ahead: Vector3) -> Vector3:
	var length := _arm_length() * .985
	for i in 24:
		var over := (point + ahead - _shoulder(pose, "L")).limit_length(length) + _shoulder(pose, "L") - point - ahead
		point += over
		point = _shoulder(pose, "R") + (point - _shoulder(pose, "R")).limit_length(length)
		if over.length() < .0002: break
	return point


## A pose seen in a mirror. The spear's and the axe's hands change places on the shaft.
func _mirrored(pose: Dictionary) -> Dictionary:
	var glass := Basis(Vector3.LEFT, Vector3.UP, Vector3.BACK)
	var out := {}
	for key: String in pose:
		var to := key
		if key.ends_with("_R"): to = key.trim_suffix("_R") + "_L"
		elif key.ends_with("_L"): to = key.trim_suffix("_L") + "_R"
		var value: Variant = pose[key]
		match typeof(value):
			TYPE_TRANSFORM3D: value = Transform3D(glass * value.basis * glass, glass * value.origin)
			TYPE_BASIS: value = glass * value * glass
			TYPE_VECTOR3: value = glass * value
			_: if key.begins_with("turn_") or key.begins_with("roll_"): value = -value
		out[to] = value
	if pose.has("along_L"):
		out.erase("along_R")
		out.erase("slide_L")
		out.erase("free_R")
		out.free_L = 0.
		out.along_L = -pose.along_L
		out.slide_R = pose.get("slide_R", 0.) - pose.along_L
	if kind in TWO_HANDED:
		# The mirror turns the edge round; the axe has only one.
		for side: String in ["R", "L"]: out["grip_" + side] = (out["grip_" + side] as Basis) * Basis(Vector3.UP, PI)
		out.erase("wrist_R")
		out.wrist_L = 1.
	return out


## The bow laid flatter where its lower limb would go into the ground.
func _lay_bow(pose: Dictionary) -> void:
	var hold: Basis = pose.grip_L
	var limb := hold.y.normalized()
	var highest := clampf((_arm_joints(pose, "L")[2].y - GROUND_GAP) / (bow_foot() * pose.get("size_L", 1.)), 0., 1.)
	if limb.y <= highest: return
	var level := Vector3(limb.x, 0, limb.z)
	level = level.normalized() if level.length_squared() > 1e-6 else Vector3.LEFT
	pose.grip_L = Basis(Quaternion(limb, level * sqrt(1. - highest * highest) + Vector3.UP * highest)) * hold


## A blade's frame at palm, tipped up just enough to clear the ground.
func _raised(hold: Basis, palm: Vector3) -> Basis:
	var up := _above_ground(palm, hold.y)
	return hold if up.is_equal_approx(hold.y) else Basis(Quaternion(hold.y, up)) * hold


func _blend_arm(pose: Dictionary, target: Dictionary, side: String, weight: float) -> void:
	for part: String in ["upper_", "fore_"]:
		pose[part + side] = (pose[part + side] as Vector3).slerp(target[part + side], weight)
	pose["grip_" + side] = (pose["grip_" + side] as Basis).slerp(target["grip_" + side], weight)


## Katana: the scabbard on the pelvis, pulled in to the hilt by pull, the left hand on its mouth by saya, the drawn
## blade shown only between the clip's hilt keys (mini_katana.gd, drawn).
func _katana(pose: Dictionary, pull: float, saya: float, clip: String, time: float) -> void:
	if sheath == null: return
	sheath_pull = lerpf(sheath_was_pulled, pull, smoothstep(0., 1., blend_time / blend_length)) if blend_time < blend_length else pull
	if sheath_drawn == Transform3D.IDENTITY or sheath_rest == Transform3D.IDENTITY: _katana_frames()
	sheath.transform = (pose.hips as Transform3D) * sheath_rest.interpolate_with(sheath_drawn, sheath_pull)
	if not blade_spans.has(clip): blade_spans[clip] = Katana.drawn(keys.get(clip, []))
	var out: bool = blade_spans[clip].any(func(span: Vector2) -> bool: return time >= span.x and time < span.y)
	if state == "idle" and not _stance().is_empty(): out = not via_hilt or state_time >= DRAW_REACH
	elif state == "walk": out = via_hilt and state_time < DRAW_REACH
	elif state == "attack" and clips_drawn and clip != Katana.IAI_DRAWN: out = true
	# The hand brings the blade to the scabbard first.
	elif blade_was_out and blend_time < blend_length: out = true
	blade_out = out
	sheathed.visible = not out
	for part in drawn: part.visible = out
	if saya > 0.:
		var along := sheath.transform.basis.y.normalized()
		var held := pose.duplicate()
		# On the walk the thumb lies by the guard: the other way round the forearm would be turned over.
		_hold(held, "L", sheath.transform.origin + along * Gear.KT_SAYA_HOLD, -along if state == "walk" else along)
		_blend_arm(pose, held, "L", saya)


## The two-handed cuts and the guard from a stance with the blade out: the stance in place of the draw and the sheathing.
## The draw-cut has a clip of its own for it.
func _start_drawn(clip: String) -> void:
	var one_handed := _katana_one_handed()
	if clip == Katana.IAI_DRAWN:
		if one_handed:
			for index in two_hand_keys.size():
				if two_hand_keys[index].get("rest", false): two_hand_keys[index] = two_hand_keys[index].merged({"one_hand": true})
		return
	var window: Vector2 = Katana.drawn(keys[clip])[0]
	var rest := _weapon_stance(_stance())
	var last := -1
	for index in two_hand_keys.size():
		var key: Dictionary = two_hand_keys[index].duplicate()
		if key.t <= window.x: clip_poses[index] = rest
		elif key.t >= window.y or key.get("one_hand", false) and not key.get("free", false):
			if last < 0: last = index - 1
			var way: float = inverse_lerp(two_hand_keys[last].t, two_hand_keys[-1].t, key.t)
			clip_poses[index] = _mix(clip_poses[last], rest, smoothstep(0., 1., way))
		else: continue
		for flag: String in ["one_hand", "saya", "hilt", "pull"]: key.erase(flag)
		if one_handed: key.one_hand = true
		two_hand_keys[index] = key


## The greatsword's and the axe's attacks from a stance with both hands on the handle, and back into it. The blows are
## wound up straight out of it: the one-handed heave off the shoulder is the other stances'.
func _start_two_handed() -> void:
	var first := -1
	for index in two_hand_keys.size():
		var key: Dictionary = two_hand_keys[index]
		if key.get("ready", false): two_hand_keys[index] = key.merged({"one_hand": false}, true)
		elif first < 0 and not key.get("one_hand", false): first = index
	for index in range(1, first):
		var way: float = two_hand_keys[index].t / two_hand_keys[first].t
		clip_poses[index] = _mix(clip_poses[0], clip_poses[first], way)
		two_hand_keys[index] = two_hand_keys[index].merged({"one_hand": false}, true)


## The hands by the scabbard while the blade is drawn into a stance or put away for the walk.
func _by_hilt(pose: Dictionary) -> void:
	var weight := 1. - smoothstep(DRAW_REACH, DRAW_REACH + DRAW_LEAVE, state_time) if via_hilt else 0.
	_katana(pose, weight, 0. if state == "idle" else 1., "", 0.)
	if weight <= 0. or sheath == null: return
	if state == "idle":
		# A stance turned away from the hilt faces it to reach it.
		var hilt := _key_pose(Katana.HILT)
		pose.chest = (pose.chest as Transform3D).interpolate_with(pose.hips * (hilt.hips as Transform3D).affine_inverse() * hilt.chest, weight)
		for shrug: String in ["shrug_R", "shrug_L"]:
			if pose.has(shrug): pose[shrug] *= 1. - weight
	var along := sheath.transform.basis.y.normalized()
	var held := pose.duplicate()
	_hold(held, "R", sheath.transform.origin, along, Katana.HILT.elbow)
	_hold(held, "L", sheath.transform.origin + along * Gear.KT_SAYA_HOLD, along)
	_blend_arm(pose, held, "R", weight)
	if state == "idle": _blend_arm(pose, held, "L", weight)


## How far below the right hand the left one is on the handle: no nearer on a smaller weapon than the fists are wide.
func _apart(left: Dictionary) -> float:
	return maxf(left.get("apart", 0.) * weapon_size(), Gear.GS_HAND_SPACING)


## Both hands on one handle, moved together to where the left one reaches it too (short arms, broad shoulders).
func _two_hands(pose: Dictionary, right: Dictionary, left: Dictionary, point: Vector3) -> void:
	var blade := (right.blade as Vector3).normalized()
	var length := _arm_length() * .985
	# From the right palm toward the tip.
	var along: float = left.shaft * weapon_size() if left.has("shaft") else -_apart(left)
	for i in 24:
		blade = _above_ground(point, right.blade, right.get("clear", GROUND_GAP))
		var low := point + blade * along
		var over := (low - _shoulder(pose, "L")).limit_length(length) + _shoulder(pose, "L") - low
		point += over
		point = _shoulder(pose, "R") + (point - _shoulder(pose, "R")).limit_length(length)
		if over.length() < .0002: break
	_hold(pose, "R", point, blade, right.elbow, right.get("edge", Vector3.ZERO))
	_hold(pose, "L", _arm_joints(pose, "R")[2] + blade * along, blade, left.elbow)


## The greatsword's and the axe's fists around the handle: the forearms turned to it as the katana's (_handle_roll), but
## no further than HANDLE_ROLL, the wrists the rest of the way. The edge follows the right hand; where it is
## given, the hands hold the handle as the spear's shaft, whichever way it looks ("loose").
func _close_hands(pose: Dictionary, edge: Vector3) -> void:
	for side: String in ["R", "L"]:
		var axis := Vector3(_s(side), -1, 0).normalized()
		var upper := Basis(Quaternion(axis, pose["upper_" + side]))
		var fore := Basis(Quaternion(upper * axis, pose["fore_" + side])) * upper
		pose["grip_" + side] = _grip(pose["fore_" + side] if edge == Vector3.ZERO else edge, (pose["grip_" + side] as Basis).y)
		var roll := _handle_roll(side, fore, pose)
		pose["roll_" + side] = clampf(roll, -HANDLE_ROLL, HANDLE_ROLL) if edge == Vector3.ZERO else roll
	if edge != Vector3.ZERO: pose.loose = 1.
	else: pose.grip_R = Basis((pose.grip_R as Basis).y, GUARD_TURN) * (pose.grip_R as Basis)
	pose.wrist_L = 1.


## SwordCombat._attach_katana's scabbard placements on the pelvis: where KT_HILT holds the drawn blade, and worn at the
## left hip, level and hilt forward.
func _katana_frames() -> void:
	var hilt := _key_pose(Katana.HILT)
	var hips: Transform3D = hilt.hips
	var hand := Transform3D(hilt.grip_R, _arm_joints(hilt, "R")[2])
	sheath_drawn = hips.affine_inverse() * hand
	var worn := hand
	worn.basis = Basis(Quaternion(worn.basis.y.normalized(), Vector3.FORWARD)) * worn.basis
	# The game's clearance in leg lengths falls inside the mini's wide hips: kept clear of them instead.
	var rest := Gear.KT_SHEATH_REST * _belt_scale()
	rest.x = SHEATH_CLEARANCE + hips_out
	rest.z += SHEATH_FORWARD
	if long_legged(): rest += TALL_SHEATH
	worn.origin = _pelvis() + rest
	sheath_rest = worn


## Targets relative to the shoulder midpoint, in the mini's +Z forward space.
func animate_gesture(id: String, time: float) -> void:
	if StandPoses.POSES.has(id):
		_animate_stand(StandPoses.POSES[id], id, time)
		return
	if SitPoses.POSES.has(id):
		_animate_sit(SitPoses.POSES[id], time)
		return
	var breath := sin(time * 2.7)
	var beat := sin(time * 16.) * (.65 + .35 * cos(time * 3.))
	var wave := sin(time * 4.)
	var key := {"pitch": breath, "nod": breath}
	match id:
		"laugh":
			key = {"pitch": 5. + beat * 5., "nod": -12. + beat * 6., "hip": Vector3.UP * (.025 * beat - .025)}
		"cross":
			key = {"yaw": 9., "nod": -4. + breath}
		"kneel":
			# Right knee down, left foot planted ahead of the pelvis.
			key = {"hip": Vector3(0,-.47,-.16), "step": Vector3(0,.06,-.55),
				"back": Vector3(0,0,.39), "pitch": 9. + breath, "nod": 12.}
		"pray":
			key = {"pitch": 4., "nod": 13. + breath}
		"down":
			key = {"pitch": 12. + breath, "nod": 22.}
		"talk":
			key = {"yaw": wave * 8., "nod": 3. + 4. * sin(time * 8.5)}
	var pose := _body(key)
	for side: String in ["R", "L"]:
		var sign_x := _s(side)
		var target: Vector3
		match id:
			"laugh": target = Vector3(sign_x * .055, -.17 + .012 * beat, .155)
			"cross": target = Vector3(-sign_x * .065, -.094 + sign_x * .04, .145)
			"kneel": target = Vector3(sign_x * .105, -.19, .15 if side == "L" else .035)
			"pray": target = Vector3(sign_x * .023, -.045 + .006 * breath, .174)
			"talk":
				var lift := .5 + .5 * sign_x * wave
				target = Vector3(sign_x * (.16 + .065 * lift), -.19 + .18 * lift, .106 + .105 * lift)
			_: continue
		_reach(pose, side, _shoulders(pose) + target, Vector3(sign_x * .7, -1., .15))
	var weight := smoothstep(0., .76 if id == "kneel" else .36, time)
	output = _mix(_body({}), pose, weight)
	_apply(output)


## A standing pose (mini_stand_poses.gd), eased in from the hanging arms and kept alive by the breath.
func _animate_stand(spec: Dictionary, id: String, time: float) -> void:
	var breath := sin(time * 2.7)
	var key: Dictionary = spec.body.duplicate()
	key.pitch = key.get("pitch", 0.) + .8 * breath
	key.nod = key.get("nod", 0.) + .6 * sin(time * 2.7 - .6)
	var bounce := 0.
	match id:
		"ready": bounce = .012 * sin(time * 5.4)
		"greeting": bounce = -.004 + .004 * breath
	key.hip = key.get("hip", Vector3.ZERO) + Vector3.UP * bounce
	var pose := _body(key)
	var rest := _body({})
	for side: String in ["R", "L"]:
		var sign_x := _s(side)
		var out := deg_to_rad(spec.turn[side]) * sign_x
		pose["turn_" + side] = out
		pose["knee_" + side] = Basis(Vector3.UP, out) * Vector3.BACK
		var hand: Array = spec.hands[side]
		var target: Vector3 = hand[0]
		if id == "greeting" and side == "R":
			# Two waves or so, then the raised hand only drifts.
			target.x += .13 * lerpf(1., .12, smoothstep(1.8, 2.8, time)) * sin(time * 9.)
		_reach(pose, side, _shoulders(pose) + target * _arm_length(), hand[1])
		pose["roll_" + side] = deg_to_rad(hand[2]) * sign_x
		rest["roll_" + side] = 0.
		pose["bend_" + side] = (hand[3] as Vector3).normalized() if hand.size() > 3 else pose["fore_" + side]
		rest["bend_" + side] = rest["fore_" + side]
		_uniform("grip_right" if side == "R" else "grip_left", side in spec.get("fists", []))
	output = _mix(rest, pose, smoothstep(0., .36, time))
	_apply(output)


## How far the chest may lean over, degrees, for a hand to reach the ground.
const SIT_LEAN := 32.
## Height of a knee on the ground.
const SIT_KNEE := .05
## rig_floor of the poses that have nothing to lay on the ground.
const NO_FLOOR := -1000.
## And how far a wrist may bend.
const SIT_WRIST := deg_to_rad(50.)


## Seconds to sit down, to stand up again or to change from one sitting pose to another.
const SIT_TIME := .76
## The pose a sitting pose or the way back up starts from; empty for standing.
var sit_from := {}


## Standing, with all that a sitting pose sets.
func _sit_rest() -> Dictionary:
	var rest := _body({})
	for side: String in ["R", "L"]:
		rest["roll_" + side] = 0.
		rest["bend_" + side] = rest["fore_" + side]
		rest["sole_" + side] = Basis.IDENTITY
	return rest


## Back on the feet from sit_from.
func animate_rise(time: float) -> void:
	var rest := _sit_rest()
	rest.floor = 0.
	output = _mix(rest if sit_from.is_empty() else sit_from, rest, smoothstep(0., SIT_TIME, time))
	_apply(output)


## A sitting pose (mini_sit_poses.gd), eased in from standing (or sit_from) and kept alive by the breath.
func _animate_sit(spec: Dictionary, time: float) -> void:
	# Leaning over brings the shoulders down to a hand on the ground: no further than its arm needs.
	var way := 0.
	for side: String in ["R", "L"]:
		if spec.hands[side].on == "ground": way = spec.get("lean", -_s(side))
	var least := 0.
	var most := 0.
	if way != 0. and _palm_gap(_sit_pose(spec, 0., 0.), spec) > 0.:
		most = SIT_LEAN
		for i in 8:
			var lean := (least + most) * .5
			if _palm_gap(_sit_pose(spec, 0., way * lean), spec) > 0.: least = lean
			else: most = lean
	var pose := _sit_pose(spec, sin(time * 2.7), way * most)
	for side: String in ["R", "L"]:
		var hand: Dictionary = spec.hands[side]
		_reach(pose, side, _sit_palm(pose, spec, side), hand.elbow)
		# Bent any further, the wrist would crumple.
		var fore: Vector3 = pose["fore_" + side]
		var fingers: Vector3 = (hand.fingers as Vector3).normalized()
		fingers = fore.slerp(fingers, minf(1., SIT_WRIST / maxf(fore.angle_to(fingers), .001)))
		_lay_hand(pose, side, fingers, hand.palm)
	output = _mix(_sit_rest() if sit_from.is_empty() else sit_from, pose, smoothstep(0., SIT_TIME, time))
	_apply(output)


## Pelvis, chest, head and legs of a sitting pose, the chest leaning over by lean degrees more.
func _sit_pose(spec: Dictionary, breath: float, lean: float) -> Dictionary:
	var ground := Vector3(legs, 1, legs)
	var key: Dictionary = spec.body.duplicate()
	key.pitch = key.get("pitch", 0.) + .8 * breath
	key.nod = key.get("nod", 0.) + .6 * breath
	if spec.has("lean"):
		# The face keeps looking where it did.
		key.pitch += lean
		key.nod -= lean
	else: key.roll = key.get("roll", 0.) + lean
	key.hip = ((spec.seat as Vector3) * ground - _pelvis()) / _leg_length()
	var pose := _body(key)
	pose.floor = 0.
	if spec.has("shrug"):
		for side: String in ["R", "L"]: pose["shrug_" + side] = Vector3.UP * spec.shrug
	pose.hips = _about(Basis(Vector3.RIGHT, -deg_to_rad(spec.recline)), _pelvis(), key.hip * _leg_length())
	for side: String in ["R", "L"]:
		var leg: Array = spec.legs[side]
		pose["foot_" + side] = (leg[0] as Vector3) * ground
		pose["knee_" + side] = (leg[1] as Vector3).normalized()
		if leg.size() > 4:
			# Kneeling: the knee on the ground out from the hip, the shin lying along it from there.
			var hip: Vector3 = (pose.hips as Transform3D) * _hip_rest(side)
			var thigh := _knee_local(side).length()
			var shin := (_ankle_local(side) - _knee_local(side)).length()
			var out := (leg[1] as Vector3).slide(Vector3.UP).normalized()
			var knee := hip + out * sqrt(maxf(thigh * thigh - pow(hip.y - SIT_KNEE, 2.), 0.))
			knee.y = SIT_KNEE
			var drop: float = SIT_KNEE - leg[0].y
			var foot := knee + (leg[4] as Vector3).normalized() * sqrt(shin * shin - drop * drop)
			foot.y = leg[0].y
			pose["foot_" + side] = foot
			pose["knee_" + side] = (knee - (hip + foot) * .5).normalized()
		var toes := (leg[2] as Vector3).normalized()
		var instep := (leg[3] as Vector3).slide(toes).normalized()
		pose["sole_" + side] = Basis(instep.cross(toes), instep, toes)
	return pose


## Where the palm of a sitting pose goes.
func _sit_palm(pose: Dictionary, spec: Dictionary, side: String) -> Vector3:
	var hand: Dictionary = spec.hands[side]
	if hand.on == "ground":
		var shoulder := _shoulder(pose, side)
		return Vector3(shoulder.x, 0, shoulder.z) + hand.at
	if hand.on == "lap": return (pose.hips as Transform3D) * _pelvis() + hand.at
	var leg: String = hand.get("leg", side)
	var hip: Vector3 = (pose.hips as Transform3D) * _hip_rest(leg)
	var knee_rest := _knee_local(leg)
	var knee: Vector3 = _two_bone(hip, pose["foot_" + leg], knee_rest.length(), (_ankle_local(leg) - knee_rest).length(), pose["knee_" + leg])[0]
	return hip.lerp(knee, hand.along) + hand.at


## How much the arms are too short for the hands on the ground.
func _palm_gap(pose: Dictionary, spec: Dictionary) -> float:
	var gap := -INF
	for side: String in ["R", "L"]:
		if spec.hands[side].on != "ground": continue
		gap = maxf(gap, _shoulder(pose, side).distance_to(_sit_palm(pose, spec, side)) - _arm_length() * .997)
	return gap


func _idle_pose() -> Dictionary:
	if not _stance().is_empty():
		var held := _weapon_stance(_stance())
		if kind == "katana": _by_hilt(held)
		return held
	var spec := _gait()
	if not spec.is_empty():
		return _stance_pose(spec.stance, fposmod(idle_time / spec.stance.length, 1.))
	match kind:
		"bow":
			var pose := _face(_key_pose(Gear.BW_READY.merged(Stances.LEFT_BOW if facing == "left" else {}, true)))
			_breathe(pose)
			return pose
		"katana":
			var pose := _face(_key_pose({"kamae": true}))
			_breathe(pose)
			_katana(pose, 1., 1., "", 0.)
			return pose
	var pose := _body({})
	if HIP_WORN.has(kind):
		for side: String in ["R", "L"]: _stowed_arm(pose, side, (pose.chest as Transform3D).basis)
	elif long_legged() and (kind == "" or on_back()):
		# The breath of mini.gdshader.
		var at := idle_time * 1.9634954
		for side: String in ["R", "L"]: _stowed_arm(pose, side, Basis(Vector3.RIGHT, -.018 * sin(at - .35)))
		pose.chest = (pose.chest as Transform3D).translated(Vector3(.004 * sin(at + 1.25), .0055 * sin(at), .003 * sin(at)))
	return pose


## A stance of mini_weapon_stances.gd, breathing. The arms are solved after the breath, so that a planted weapon stays put.
func _weapon_stance(spec: Dictionary) -> Dictionary:
	var at: float = TAU * idle_time / spec.breath
	var breath := sin(at)
	var key: Dictionary = spec.body.duplicate()
	key.pitch = key.get("pitch", 0.) + .9 * breath
	key.nod = key.get("nod", 0.) + .7 * sin(at - .6)
	var planted: bool = spec.get("planted", false)
	var still := _body(spec.body)
	key.hip = key.get("hip", Vector3.ZERO) + Vector3(.010 * sin(at * .5), .008 * breath, 0)
	var pose := _body(key)
	if spec.get("round", false): pose.round = 1.
	if _katana_one_handed() or (kind == "spear" and not spec.hands.L.has("shaft")): pose.free_L = 1.
	for side: String in ["R", "L"]:
		if spec.hands[side].has("shrug"): pose["shrug_" + side] = spec.hands[side].shrug * _arm_length()
	_turn_feet(pose, spec.turn)
	for side: String in ["R", "L"]:
		var sign_x := _s(side)
		var hand: Dictionary = spec.hands[side]
		if own_legs > 1. and hand.has("tall"): hand = hand.merged(hand.tall, true)
		if hand.get("hip", false):
			var hip := _hand_on_hip(pose, side)
			_reach(pose, side, hip, Vector3(sign_x, .1, -.6))
			_lay_hand(pose, side, Vector3(-sign_x * .25, -.45, 1), Vector3(-sign_x, -.15, 0))
			_rest_grip(pose, side)
			continue
		var from := _shoulder(still if planted else pose, side)
		var drift := Vector3.ZERO if planted else Vector3(0, .012 * sin(at - .9), 0)
		if kind in TWO_HANDED and hand.has("shaft"): continue # with the right one
		if hand.has("shaft"):
			pose.along_L = hand.shaft * weapon_size()
			var along: Vector3 = (pose.grip_R as Basis).y
			_hold(pose, side, _arm_joints(pose, "R")[2] + along * pose.along_L, along, hand.elbow)
			continue
		if not hand.has("at"): continue
		if carry_at != Vector3.ZERO and hand.get("blade") == Stances.CARRY_HAND.blade:
			_shoulder_weapon(pose)
			if hand.has("slide"): pose.slide_R = hand.slide * weapon_size()
			continue
		var target: Vector3 = from + (hand.at + drift) * _arm_length()
		if spec.hands.L.has("handle") or kind in TWO_HANDED and spec.hands.L.has("shaft"):
			if side == "R":
				_two_hands(pose, hand, spec.hands.L, target)
				if kind in TWO_HANDED: _close_hands(pose, hand.get("edge", Vector3.ZERO))
				if spec.hands.L.has("apart"): pose.apart = _apart(spec.hands.L)
				if spec.hands.L.has("shaft"): pose.along_L = spec.hands.L.shaft * weapon_size()
				if hand.has("slide"): pose.slide_R = hand.slide * weapon_size()
			continue
		if kind == "rifle" and hand.has("blade"):
			if hand.get("shouldered", false) and carry_at != Vector3.ZERO:
				_shoulder_rifle(pose, hand)
				continue
			if planted:
				# The hand as high as the shoulder, as far as the wood reaches.
				target.y = clampf(from.y, (Rifle.FOOT + Rifle.WOOD.y) * weapon_size(), (Rifle.FOOT + Rifle.WOOD_TOP) * weapon_size())
				target = _stoop([pose, still], from, target)
			_hold_rifle(pose, target, hand)
			# On its butt on the ground.
			if planted:
				var held: float = _arm_joints(pose, "R")[2].y / weapon_size() - Rifle.FOOT
				pose.at_R.y = held * weapon_size()
				pose.at_R.x = lerpf(Rifle.WOOD.x, Rifle.BARREL, clampf((held - Rifle.WOOD.y) / .05, 0., 1.)) * weapon_size()
			continue
		if hand.has("shield"): target.y = maxf(target.y, shield_foot() + GROUND_GAP)
		# Long legs hold a planted sword lower, its point still in the ground.
		elif planted and not kind in STANDING:
			target.y = minf(target.y, tip() - PLANT_DEPTH)
			target = _stoop([pose, still], from, target)
		_reach(pose, side, target, hand.elbow)
		if hand.has("roll"): pose["roll_" + side] = deg_to_rad(hand.roll) * sign_x
		if hand.has("slide"): pose["slide_" + side] = hand.slide * weapon_size()
		if hand.has("bend"): pose["bend_" + side] = (hand.bend as Vector3).normalized()
		if hand.has("faces"): _lay_hand(pose, side, hand.get("fingers", pose["fore_" + side]), hand.faces)
		if hand.get("open", false): pose["open_" + side] = 1.
		if hand.has("shield"):
			var face := (hand.shield as Vector3).normalized()
			var up := Vector3.UP.slide(face).normalized()
			pose["grip_" + side] = Basis(up.cross(face), up, face)
			continue
		if not hand.has("blade"):
			_rest_grip(pose, side)
			continue
		var palm: Vector3 = _arm_joints(pose, side)[2]
		if kind == "bow":
			# Its lower limb reaches lower than a short arm holds it: smaller by what keeps it off the ground.
			# Measured without the breath, which must not swell it.
			var held: float = _shoulder(still, side).y + hand.at.y * _arm_length()
			var limb := (hand.blade as Vector3).normalized()
			pose.grip_L = _grip(pose.fore_L, limb)
			pose.seat_L = BOW_SEAT
			pose.size_L = minf(1., (held - GROUND_GAP) / (bow_foot() * maxf(limb.y, .01)))
			continue
		pose["grip_" + side] = _grip(pose["fore_" + side], _above_ground(palm, hand.blade) if not planted else hand.blade)
	if planted:
		var height: float = _arm_joints(pose, "R")[2].y
		# The staff, the spear and the axe slide through the hand to the ground. The greatsword is longer than the arm can lift its hilt:
		# the rest of its blade is in the ground.
		pose.slide_R = {"staff": staff_foot() - height, "spear": spear_foot() - height,
			"greataxe": Axe.FOOT * weapon_size() - height}.get(kind, GREATSWORD_SLIDE)
	if kind == "staff": pose.wrist_R = 1.
	if spec.get("mirrors", false) and facing == "left": pose = _mirrored(pose)
	if spec.get("aside", false): pose.facing = 0.
	else: _face(pose)
	return pose


## Where the palm of a hand on the hip lies.
func _hand_on_hip(pose: Dictionary, side: String) -> Vector3:
	var hips: Transform3D = pose.hips
	var at := _pelvis() + (HAND_ON_HIP + Vector3(hips_out, 0, 0)) * Vector3(_s(side), 1, 1)
	if own_legs <= 1.: return hips * at
	var upper := joint_arm.x * reach
	var fore := _fore_to_grip()
	var least := upper * upper + fore * fore - 2. * upper * fore * cos(HIP_ELBOW)
	# At rest, so that the breath does not move the hand over the hip.
	var shoulder := _shoulder_rest(side)
	var aside := Vector2(at.x - shoulder.x, at.z - shoulder.z).length_squared()
	at.y = clampf(shoulder.y - sqrt(maxf(0., least - aside)), _pelvis().y + HIP_LOWEST, at.y)
	return hips * at


## The hand on a planted sword that is out of a short arm's reach: nearer to the body, which goes down for the rest.
func _stoop(poses: Array, shoulder: Vector3, target: Vector3) -> Vector3:
	var length := _arm_length() * .97 - .012 # the breath lifts the shoulder
	var way := target - shoulder
	if way.length() <= length: return target
	var flat := Vector3(way.x, 0, way.z)
	flat = flat.limit_length(maxf(sqrt(maxf(0., length * length - way.y * way.y)), length * .6))
	var down := maxf(0., -way.y - sqrt(length * length - flat.length_squared()))
	for pose: Dictionary in poses:
		pose.hips = (pose.hips as Transform3D).translated(Vector3.DOWN * down)
		pose.chest = (pose.chest as Transform3D).translated(Vector3.DOWN * down)
	return shoulder + flat + Vector3.UP * way.y


## An open hand laid flat: where its fingers point and its palm faces. The forearm takes the turn, the wrist only bends.
func _lay_hand(pose: Dictionary, side: String, fingers: Vector3, palm: Vector3) -> void:
	fingers = fingers.normalized()
	var axis := Vector3(_s(side), -1, 0).normalized()
	var fore: Vector3 = pose["fore_" + side]
	var arm := Basis(Quaternion(axis, pose["upper_" + side]))
	arm = Basis(Quaternion(arm * axis, fore)) * arm
	# At rest the palm faces the thigh, square to the arm.
	var faces := Basis(Quaternion(fore, fingers)) * arm * Vector3(-_s(side), -1, 0).normalized()
	pose["bend_" + side] = fingers
	pose["roll_" + side] = faces.signed_angle_to(palm.slide(fingers), fingers)


## The blade's direction, raised where the tip would go into the ground (long arms, short legs).
func _above_ground(palm: Vector3, blade: Vector3, clear := GROUND_GAP) -> Vector3:
	blade = blade.normalized()
	var lowest: float = (clear - palm.y) / tip()
	if blade.y >= lowest: return blade
	lowest = clampf(lowest, -1., .9)
	var level := Vector3(blade.x, 0, blade.z)
	level = level.normalized() if level.length_squared() > 1e-6 else Vector3.BACK
	return level * sqrt(1. - lowest * lowest) + Vector3.UP * lowest


## SwordCombat._breathe (KT_BREATH): the pelvis and everything above it rise, fall and drift, the feet kept planted.
func _breathe(pose: Dictionary) -> void:
	var breath: Dictionary = Gear.KT_BREATH
	var at: float = TAU * idle_time / breath.length
	var lift := Vector3(breath.shift * sin(at + 1.3), breath.bob * sin(at), 0) * _leg_length()
	pose.hips = (pose.hips as Transform3D).translated(lift)
	pose.chest = (pose.chest as Transform3D).translated(lift)
	pose.head = Basis(Vector3.RIGHT, deg_to_rad(breath.nod * sin(at - .6))) * (pose.head as Basis)


## Walking or running with the weapon: the walk's stride and bob in the legs (mini.gdshader), the shoulders leaning and
## turned as the loadout's gait says, its holds swinging with the stride.
func _walk_pose() -> Dictionary:
	var sprint := float(pace == 3)
	var speed := float(pace >= 2) + .12 * sprint
	var lean := .19 * minf(speed, 1.) + .20 * sprint
	var bounce := .008 if pace < 2 else -.014 - .010 * speed
	var bob := legs * (-.008 - .004 * speed + bounce * cos(phase * 2.))
	var offset := Vector3(0, bob - .014 * sprint, .036 * sprint)
	var spec := _gait()
	var style: Dictionary = {} if spec.is_empty() else (spec.run if pace >= 2 else spec.walk)
	var chest := Basis(Vector3.UP, deg_to_rad(style.get("turn", 0.))) * Basis(Vector3.RIGHT, lean)
	# The walk's upright frame for the sword: a run's lean would tip it into the ground.
	var upright := Basis(Vector3.UP, deg_to_rad(spec.walk.turn)) if not spec.is_empty() else Basis.IDENTITY
	var center := _pelvis()
	var pose := {"legs": 0.}
	pose.hips = Transform3D(Basis.IDENTITY, offset)
	pose.chest = _about(chest, center, offset)
	pose.head = Basis(Vector3.RIGHT, lean * .4)
	for side: String in ["R", "L"]:
		pose["foot_" + side] = _hip_rest(side) + _ankle_local(side)
		pose["turn_" + side] = 0.
		pose["knee_" + side] = Vector3.BACK
	if long_legged():
		pose = _long_stride(style.get("turn", 0.))
		chest = (pose.chest as Transform3D).basis
	var arms := Cycle.RUN_STYLE if pace >= 2 else Cycle.WALK_STYLE
	# Each arm swings forward with the opposite leg (mini.gdshader's stride).
	var swing := {"R": sin(phase), "L": -sin(phase)}
	for side: String in ["R", "L"]:
		var empty := HIP_WORN.has(kind) or kind == "" or on_back()
		if not empty and long_legged() and not spec.is_empty(): empty = Gait._side_hold(style, side).get("free", false)
		if empty:
			_stowed_arm(pose, side, chest, swing[side], speed)
		elif spec.is_empty():
			_free_arm(pose, side, arms, swing[side], chest)
		else:
			var frame := upright if side == "R" and kind in ["sword_shield", "sword_only"] else chest
			if side == "R" and kind in TWO_HANDED and carry_at != Vector3.ZERO: _shoulder_weapon(pose)
			else: _gait_hold(pose, side, frame, Gait._side_hold(style, side), swing[side])
	match kind:
		"bow":
			_bow_arms(pose, Gear.BW_READY)
		"katana":
			_by_hilt(pose)
		"staff":
			_staff_timing(0., -1)
			_staff_arms(pose, -1, 0.)
		"spear":
			# Carried at the side in the right hand, the left arm swinging.
			_reach(pose, "R", _shoulder(pose, "R") + SPEAR_CARRY.at * _arm_length() + Vector3(0, 0, .02 * swing.R), SPEAR_CARRY.elbow)
			pose.grip_R = _grip(pose.fore_R, SPEAR_CARRY.blade)
			pose.free_L = 1.
		"rifle":
			var sway := Vector3(.02 * swing.R, .012 * cos(phase * 2.), 0)
			_hold_rifle(pose, _shoulder(pose, "R") + chest * (RIFLE_CARRY.at + sway) * _arm_length(), RIFLE_CARRY)
	return pose


## Trunk, head and legs of long legs on the walk or the run (mini_stride.gd), the shoulders turned by so many degrees more.
func _long_stride(turned_by: float) -> Dictionary:
	var spec := Stride.style(pace)
	var at := Stride.since_landing(phase)
	var ll := _leg_length()
	var center := _pelvis()
	var offset := Stride.hips_offset(spec, at) * ll
	var hips := Stride.hips_turn(spec, at)
	var chest := Stride.chest_turn(spec, at)
	var pose := {"legs": 1.}
	pose.hips = _about(Cycle._turn(hips.x, hips.y, hips.z), center, offset)
	pose.chest = _about(Cycle._turn(chest.x, chest.y + turned_by, chest.z), center + Vector3(0, SPINE, 0), offset)
	pose.head = Basis(Vector3.RIGHT, deg_to_rad(spec.nod))
	for side: String in ["R", "L"]:
		var foot := Stride.foot(spec, fposmod(at + (0. if side == "L" else .5), 1.), _hip_rest(side) + _ankle_local(side), ll, _s(side))
		pose["foot_" + side] = foot[0]
		pose["sole_" + side] = foot[1]
		pose["turn_" + side] = 0.
		pose["knee_" + side] = Vector3(.10 * _s(side), 0, 1)
	return pose


# --- Staff (preview_arsenal.gd) ------------------------------------------------------------------------------

func _equip_staff() -> void:
	staff = Prop.new()
	rig.add_child(staff)
	_shape_staff(staff)
	fx_nodes.append(staff)
	staff_trail = MeshInstance3D.new()
	staff_trail.mesh = ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.vertex_color_use_as_albedo = true
	staff_trail.material_override = mat
	staff_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rig.add_child(staff_trail)
	fx_nodes.append(staff_trail)
	staff_fx = StaffFx.new(staff_trail, staff)
	light = OmniLight3D.new()
	light.visible = false
	light.omni_range = 1.35
	rig.add_child(light)
	fx_nodes.append(light)
	for clip: String in Sword.CASTS: keys[clip] = Sword.clips(false)[clip]
	var cast := _cast_fx(Sword.CASTS, Sword.CAST_RAISE)
	cast.sword = staff
	for index in 2:
		var clip: String = [Gear.ST_CAST, Gear.ST_RIPPLE][index]
		keys[clip] = [{"t": 0.}, {"t": StaffClips.CLIPS.staff[index][0]}]
		gear.impacts[clip] = Gear.ST_HIT.merged({"impact": StaffClips.CONTACT.staff[index]})


## A point of standard 001's skeleton space (the staff clips') on the mini: the shoulders lined up.
func _staff_map(point: Vector3) -> Vector3:
	return point + Vector3(0, _shoulder_rest("R").y - STAFF_SHOULDER, 0)


## preview_arsenal._timing for the staff: wind-up, drive and contact flash of an attack, the guard's breath at rest.
func _staff_timing(seconds: float, attack: int) -> void:
	drive = 0.
	load_up = 0.
	impact = 0.
	staff_guard = 0.
	if attack < 0:
		guard_phase = TAU * fposmod(idle_time / 2.4, 1.)
		staff_guard = 1.
		return
	var length: float = StaffClips.CLIPS.staff[attack][0]
	var contact: float = StaffClips.CONTACT.staff[attack]
	var delta := seconds - contact
	var push := smoothstep(-.17, .008, delta)
	load_up = smoothstep(0, contact - .17, seconds) * (1. - push)
	drive = push - smoothstep(contact + .14, length - .04, seconds)
	impact = smoothstep(-.042, .012, delta) * (1. - smoothstep(.012, .16, delta))
	if staff_from_idle:
		staff_guard = 1. - smoothstep(0, .18, seconds)
		if seconds > contact:
			guard_phase = 0.
			staff_guard = smoothstep(contact + .14, length, seconds)


## preview_arsenal._frame for the staff: its grip and axis at time (attack -1 for the carry of the walk).
func _staff_frame(seconds: float, attack: int) -> Transform3D:
	var pose := StaffClips.sample("staff", attack, seconds)
	var center := Vector3(pose[1], pose[2], pose[3])
	var yaw: float = pose[4]
	var pitch: float = pose[5]
	var steady := staff_guard if attack >= 0 else 1.
	if attack >= 0 and not staff_from_idle:
		var length: float = StaffClips.CLIPS.staff[attack][0]
		steady = 1. - smoothstep(0, .18, minf(seconds, length - seconds))
	pitch -= 3. * steady
	center.y -= .02 * steady
	if staff_guard > 0.:
		var pulse := sin(guard_phase * 2.)
		pitch += (4.5 * pulse + 3. * cos(guard_phase)) * .48 * steady
		yaw += 6. * sin(guard_phase - .7) * steady
		center.z += .017 * pulse * .48 * steady
		center.y += .009 * sin(guard_phase - .55) * steady
	yaw = deg_to_rad(yaw)
	pitch = deg_to_rad(pitch)
	var axis := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	var normal := Vector3.RIGHT.cross(axis).normalized()
	return Transform3D(Basis(axis.cross(normal), axis, normal), _staff_map(center))


func _staff_pose(attack: int, seconds: float) -> Dictionary:
	_staff_timing(seconds, attack)
	var sample := StaffClips.sample("staff", attack, seconds)
	var turn: float = sample[6]
	var squash: float = sample[7]
	var pose := _body({"yaw": turn * .5, "hip_yaw": turn * .5, "pitch": 4. * squash, "feet_turn": -10., "stance": .05,
		"hip": Vector3(0, -.05 - .06 * squash, .03 * drive), "step": Vector3(0, 0, .12 * drive), "back": Vector3(0, 0, -.04 * drive)})
	_staff_arms(pose, attack, seconds)
	var hit: float = StaffClips.CONTACT.staff[attack]
	staff_fx.draw("staff", attack, seconds, hit, _staff_frame.bind(attack))
	# Back to the stance it was cast from; a walking body to the walk's carry.
	if staff_from_idle and seconds > hit + .14:
		pose = _mix(pose, _weapon_stance(_stance()), smoothstep(hit + .14, StaffClips.CLIPS.staff[attack][0], seconds))
	return pose


## The right hand on the staff, the free hand opening to cast (preview_arsenal._free_hand).
func _staff_arms(pose: Dictionary, attack: int, seconds: float) -> void:
	var frame := _staff_frame(seconds, attack)
	staff.transform = frame
	_reach(pose, "R", frame.origin, Gear.GS_POLES.R)
	pose.grip_R = frame.basis
	var wrist := Vector3(.147, .673, .135) + Vector3(-.077, .046, .042) * load_up
	wrist += (Vector3(-.069, .069, .085) if attack == 0 else Vector3(.133, -.086, -.033)) * drive
	_reach(pose, "L", _staff_map(wrist), Gear.GS_POLES.L)


func _staff_light() -> void:
	var energy := impact + .52 * load_up + .32 * drive if staff_attack >= 0 else 0.
	light.visible = energy > .01
	light.light_color = staff.accent
	light.light_energy = energy * 1.45
	light.position = staff.transform * (Vector3.UP * staff.reach * .76)


# --- Shader ----------------------------------------------------------------------------------------------------

func _apply(pose: Dictionary) -> void:
	_turn_body(pose.get("facing", 0.))
	_carry_body(pose)
	if kind in ["spear", "rifle"]: _uniform("grip_left", pose.get("free_L", 0.) < .5)
	elif kind == "fists":
		_uniform("grip_right", pose.get("open_R", 0.) < .5)
		_uniform("grip_left", pose.get("open_L", 0.) < .5)
	if kind == "rifle" and closed_eye == 0: _uniform("closed_eye", 2 if pose.get("aim", 0.) > .5 else 0)
	var values := {"rig_hips": pose.hips, "rig_chest": pose.chest, "rig_head": pose.head, "rig_legs": pose.legs,
		"rig_round": pose.get("round", 0.), "rig_floor": pose.get("floor", NO_FLOOR), "rig_cloaked": cloaked}
	var chosen := not _stance().is_empty()
	if kind in Stances.WEAPONS:
		# A stance may bend a wrist the next pose leaves straight.
		values.sword_wrist = Vector4(0, 0, 0, 1)
		values.left_wrist = Vector4(0, 0, 0, 1)
	for side: String in ["R", "L"]:
		var suffix := "_" + side.to_lower()
		var axis := Vector3(_s(side), -1, 0).normalized()
		var strapped := kind == "sword_shield" and side == "L"
		# On a copy: the poses blend as they were made.
		if strapped: pose = _strap_shield(pose)
		var joints := _arm_joints(pose, side)
		var upper := Basis(Quaternion(axis, pose["upper_" + side]))
		var fore := Basis(Quaternion(upper * axis, pose["fore_" + side])) * upper
		var roll: float = _handle_roll(side, fore, pose) * _handled(pose, side) if kind in HANDLED else pose.get("roll_" + side, 0.)
		if roll != 0.:
			# Turn the palm about the arm, part of the way from the shoulder so that the elbow does not pinch.
			upper = Basis(pose["upper_" + side] as Vector3, roll * .5) * upper
			fore = Basis(pose["fore_" + side] as Vector3, roll) * fore
		if pose.has("bend_" + side):
			var fingers := (fore.transposed() * (pose["bend_" + side] as Vector3)).normalized()
			var bend := Quaternion(axis, fingers)
			values["sword_wrist" if side == "R" else "left_wrist"] = Vector4(bend.x, bend.y, bend.z, bend.w)
		values["rig_shoulder" + suffix] = joints[0]
		values["rig_elbow" + suffix] = joints[1]
		values["rig_upper" + suffix] = upper
		var chest := (pose.chest as Transform3D).basis
		var untwisted := upper
		var spun := 0.
		if kind in ["katana", "rifle"]:
			untwisted = chest * Basis(Quaternion(axis, (chest.transposed() * (pose["upper_" + side] as Vector3)).normalized()))
			var turned := (untwisted.transposed() * upper).get_rotation_quaternion()
			spun = wrapf(2. * atan2(Vector3(turned.x, turned.y, turned.z).dot(axis), turned.w), -PI, PI)
		values["rig_twist" + suffix] = spun
		var joint := (untwisted * chest.transposed()).get_rotation_quaternion()
		if joint.w < 0.: joint = -joint
		values["rig_joint" + suffix] = Vector4(joint.x, joint.y, joint.z, joint.w)
		values["rig_fore" + suffix] = fore
		var most := lerpf(HANDLE_BEND, CARRY_BEND, pose.get("carried", 0.)) if side == "R" else HANDLE_BEND
		if kind in HANDLED:
			var bend := Quaternion.IDENTITY.slerp(_handle_bend(fore, _thumb_way(pose, side), most), _handled(pose, side))
			values["sword_wrist" if side == "R" else "left_wrist"] = Vector4(bend.x, bend.y, bend.z, bend.w)
		elif kind == "dual_daggers":
			# Align the finger curl with the handle, choosing the nearer of its two directions.
			var rotation := Quaternion.IDENTITY
			if state == "idle":
				rotation = _wrist_turn(fore, pose["grip_" + side], axis)
			elif state == "attack":
				# One way round all along: the nearer one changes in the middle of a stab.
				rotation = _wrist_turn(fore, pose["grip_" + side], axis, not _regrips(side))
			# The hand turns over on its way into another state, not at once.
			if blend_time < blend_length: rotation = (wrist_from[side] as Quaternion).slerp(rotation, smoothstep(0., 1., blend_time / blend_length))
			wrists[side] = rotation
			values["sword_wrist" if side == "R" else "left_wrist"] = Vector4(rotation.x, rotation.y, rotation.z, rotation.w)
		elif side == "R" and ((chosen and state == "idle" and kind not in ["staff", "bow", "fists"]) or pose.get("wrist_R", 0.) > 0.):
			# The staff's skill poses: one way round all along, as the sword's.
			var turn := _wrist_turn(fore, pose.grip_R, axis, kind == "staff" and state == "attack" or pose.get("wrist_L", 0.) > 0.)
			if kind == "staff": turn = Quaternion.IDENTITY.slerp(turn, pose.wrist_R)
			elif kind in TWO_HANDED and state == "attack":
				# From the forehand grip to the reverse one and back.
				turn = _wrist_turn(fore, pose.grip_R, axis, true).slerp(turn, pose.wrist_R)
			values["sword_wrist"] = Vector4(turn.x, turn.y, turn.z, turn.w)
		elif kind in ["sword_shield", "sword_only", "greatsword", "greataxe"] and side == "R":
			# Fingers curl along axis around the model's +Z handle. Match the
			# nearer end of the handle so a trailing sword doesn't invert the wrist.
			var hand: Basis = pose.grip_R
			var rest := Basis(axis, Vector3.BACK, axis.cross(Vector3.BACK))
			if kind not in TWO_HANDED and state == "walk":
				# Rotate the held model with the palm, limiting bend and roll together.
				var neutral := fore * rest
				var angle := neutral.get_rotation_quaternion().angle_to(hand.get_rotation_quaternion())
				hand = neutral.slerp(hand, minf(1., deg_to_rad(25.) / maxf(angle, .001)))
				pose.grip_R = hand
			var twist := (fore.transposed() * hand * rest.transposed()).get_rotation_quaternion()
			if twist.w < 0:
				twist = -twist
			values["sword_wrist"] = Vector4(twist.x, twist.y, twist.z, twist.w)
		elif side == "L" and kind in TWO_HANDED and pose.get("wrist_L", 0.) > 0.:
			var turn := Quaternion.IDENTITY.slerp(_wrist_turn(fore, pose.grip_L, axis, true), pose.wrist_L)
			values["left_wrist"] = Vector4(turn.x, turn.y, turn.z, turn.w)
		elif side == "L" and kind == "bow" and (chosen and state == "idle" or Sword.CASTS.has(action)):
			var turn := _wrist_turn(fore, pose.grip_L, axis)
			values["left_wrist"] = Vector4(turn.x, turn.y, turn.z, turn.w)
		# With the weapon on the shoulder the left hand is empty: nothing for it to close round.
		var closes: float = pose.get("loose", 0.) * (1. if side == "R" else 1. - pose.get("carried", 0.))
		if (kind in TWO_HANDED or side == "R" and kind not in HANDLED) and closes > 0.:
			var name := "sword_wrist" if side == "R" else "left_wrist"
			var turn: Vector4 = values[name]
			var bend := Quaternion(turn.x, turn.y, turn.z, turn.w).normalized().slerp(_handle_bend(fore, (pose["grip_" + side] as Basis).y, most), closes)
			values[name] = Vector4(bend.x, bend.y, bend.z, bend.w)
		var size: float = pose.get("size_" + side, 1.)
		var hold: Basis = pose["grip_" + side]
		if side == "R" and pose.has("whirl"): hold = _raised(Basis({"greatsword": Heavy, "greataxe": Heavy, "katana": Katana, "spear": Spear}[kind].WHIRL_AXIS.normalized(), pose.whirl) * hold, joints[2]) if pose.whirl != 0. else hold
		var slide: float = pose.get("slide_R", 0.) if side == "R" and (kind in TWO_HANDED or kind == "spear") else 0.
		(hands[side] as Node3D).transform = Transform3D(hold.scaled(Vector3.ONE * size), joints[2] - hold.x * pose.get("seat_" + side, 0.) + hold.y * slide)
		if side == "R" and pose.has("at_R"): hands.R.position -= hold * (pose.at_R as Vector3)
		if strapped: hands.L.position -= hold * _shield_fist()
		# Legs by two-bone IK, the knee toward knee_, the foot flat and turned.
		var hip: Vector3 = (pose.hips as Transform3D) * _hip_rest(side)
		var knee_rest := _knee_local(side)
		var ankle_rest := _ankle_local(side)
		var leg := _two_bone(hip, pose["foot_" + side], knee_rest.length(), (ankle_rest - knee_rest).length(), pose["knee_" + side])
		values["rig_hip" + suffix] = hip
		values["rig_knee" + suffix] = leg[0]
		values["rig_ankle" + suffix] = leg[1]
		values["rig_thigh" + suffix] = _segment(knee_rest, leg[0] - hip, pose["knee_" + side])
		values["rig_shin" + suffix] = _segment(ankle_rest - knee_rest, leg[1] - leg[0], pose["knee_" + side])
		var foot := Basis(Vector3.UP, pose["turn_" + side])
		var tilt: float = pose.get("tilt_" + side, 0.)
		if tilt > 0.: foot = foot.slerp((values["rig_shin" + suffix] * Basis(Vector3.RIGHT, deg_to_rad(pose.get("point_" + side, 0.)))).orthonormalized(), tilt)
		values["rig_foot" + suffix] = pose.get("sole_" + side, foot)
	if buried != null:
		# Also on the way in and out of the stance, while the blade is still being drawn.
		blade_mesh.material_override = buried if pose.has("slide_R") else null
		if is_inside_tree(): buried.set_shader_parameter("ground", global_position.y)
	if staff != null:
		# Always in the hand, also where an arm falls short of the clips' frames (_staff_arms).
		var held: Basis = pose.grip_R
		staff.transform = Transform3D(held, hands.R.position + held.y * pose.get("slide_R", 0.))
		_face_staff(held, pose.chest.basis)
	if on_back():
		var tip := Gear.GS_BACK_TIP.normalized()
		var back := Vector3(0, _shoulder_rest("L").y - .16, -(TALL_BACK.get(kind, TALL_BACK_SHAFT) if long_legged() else .16) - rear_out)
		if cloaked: back.z -= CLOAK_SHIELD_OUT
		if kind == "stowed_greatsword":
			back -= tip * .29 * weapon_size()
			back.y += BACK_SWORD_RISE
		elif kind == "stowed_greataxe":
			# Head up, over the shoulder.
			tip = -BACK_AXE_FOOT.normalized()
			back -= tip * BACK_AXE_DROP * weapon_size()
		else:
			tip = -tip
			if kind == "stowed_spear": back -= tip * BACK_SPEAR_DROP * weapon_size()
			elif kind == "stowed_rifle": back -= tip * BACK_RIFLE_DROP * weapon_size() + Vector3(0, 0, BACK_RIFLE_OUT)
			# A longer staff is worn higher, its foot as far off the ground.
			elif kind == "stowed_staff": back += tip * (staff_foot() - STAFF_FOOT * weapon_size())
		hands.R.transform = pose.chest * Transform3D(Basis(tip.cross(Vector3.FORWARD), tip, Vector3.FORWARD), back)
		_face_staff(hands.R.basis, pose.chest.basis)
	elif kind == "stowed_dual_daggers":
		for side: String in ["R", "L"]:
			var at := _pelvis() + Vector3(_s(side) * (HIP_DAGGER_GRIP.x + hips_out), HIP_DAGGER_GRIP.y * _belt_scale(), HIP_DAGGER_GRIP.z) + _tall_hip(_s(side))
			hands[side].transform = pose.hips * _on_hip(at, HIP_DAGGER_DROP, HIP_DAGGER_LENGTH * weapon_size(), HIP_DAGGER_FLARE, _s(side))
	elif kind == "stowed_fists":
		for side: String in ["R", "L"]:
			var at := _pelvis() + Vector3(_s(side) * (HIP_GAUNTLET_CUFF.x + hips_out), HIP_GAUNTLET_CUFF.y * _belt_scale(), HIP_GAUNTLET_CUFF.z) + _tall_hip(_s(side))
			hands[side].transform = pose.hips * _on_hip(at, HIP_GAUNTLET_DROP, HIP_GAUNTLET_LENGTH * weapon_size(), HIP_GAUNTLET_FLARE, _s(side))
	elif kind == "stowed_katana":
		_katana_frames()
		hands.R.transform = pose.hips * sheath_rest
	elif kind in ["stowed_sword_only", "stowed_sword_shield"]:
		var at := _pelvis() + HIP_SWORD_GRIP * _belt_scale()
		at.x = HIP_SWORD_GRIP.x + hips_out
		at.z = HIP_SWORD_GRIP.z - (TIPS.sword_only - tip()) * HIP_SWORD_BACK
		at += _tall_hip(1.)
		var drop := TALL_SWORD_DROP if long_legged() else HIP_SWORD_DROP
		var length := tip() + TALL_SWORD_CLEAR if long_legged() else HIP_SWORD_LENGTH * weapon_length()
		hands.R.transform = pose.hips * _on_hip(at, drop, length, HIP_SWORD_FLARE, 1.)
		var back := _shoulder_rest("L") + Vector3(0, -Gear.BACK_SHIELD_DROP, 0)
		back = Vector3(0, back.y, SHOULDER.z - .14 - rear_out)
		var lean := Basis.IDENTITY
		if cloaked:
			back.z -= CLOAK_SHIELD_OUT
			lean = Basis(Vector3.RIGHT, deg_to_rad(CLOAK_SHIELD_TILT))
		hands.L.transform = pose.chest * Transform3D(lean * Basis(Vector3.UP, PI), back)
	for material: ShaderMaterial in materials:
		for key: String in values:
			material.set_shader_parameter(key, values[key])
	rig.set_bone_rest(0, Transform3D(Basis.IDENTITY, (pose.chest as Transform3D) * Vector3(0, joint_neck + neck_offset + torso_offset + HIP.y * (legs - 1.) + .02, 0)))
	rig.reset_bone_poses()


## TALL_HIP on a side (+1 left, -1 right), nothing for the mini's round hips.
func _tall_hip(outward: float) -> Vector3:
	return TALL_HIP.get(kind, Vector3.ZERO) * Vector3(outward, 1, 1) if long_legged() else Vector3.ZERO


## A blade worn flat against a hip (outward: +1 left, -1 right), its grip at a point, its tip back and down by drop (sine), turned out by flare.
## Shorter legs level it, keeping its tip off the ground.
func _on_hip(at: Vector3, drop: float, length: float, flare: float, outward: float) -> Transform3D:
	drop = minf(drop, at.y / length)
	var tip := Vector3(0, -drop, -sqrt(1. - drop * drop))
	var out := Vector3(outward, 0, 0)
	return Transform3D(Basis(Vector3.UP, -outward * deg_to_rad(flare)) * Basis(tip.cross(out), tip, out), at)


## The wrist's turn that closes the fingers around the handle, whichever way round is nearer: a reversed grip is as good,
## unless forehand.
func _wrist_turn(fore: Basis, grip: Basis, axis: Vector3, forehand := false) -> Quaternion:
	var along := Vector3.BACK if forehand or (fore * Vector3.BACK).dot(grip.y) >= 0. else Vector3.FORWARD
	var rest := Basis(axis, along, axis.cross(along))
	var turn := (fore.transposed() * grip * rest.transposed()).get_rotation_quaternion()
	return -turn if turn.w < 0. else turn


## Whether a dagger's hand may change to the reverse grip by now: on the way back to a stance that holds it so. It changes
## at once, in the swing of the arm; left to the stance, the hand would turn over after the body has come to rest.
func _regrips(side: String) -> bool:
	if action.is_empty() or player.is_playing() and player.current_animation_position < keys[action][-2].t: return false
	return _ends_reversed(side)


## Whether the attack ends in a stance with this hand's dagger in the reverse grip.
func _ends_reversed(side: String) -> bool:
	if keys[action][-1].has("blade"): return false
	var pose: Dictionary = clip_poses[-1]
	var upper := Basis(Quaternion(Vector3(_s(side), -1, 0).normalized(), pose["upper_" + side]))
	var fore := Basis(Quaternion(upper * Vector3(_s(side), -1, 0).normalized(), pose["fore_" + side])) * upper
	return (fore * Vector3.BACK).dot((pose["grip_" + side] as Basis).y) < 0.


## A fist on the katana's handle: the whole forearm turned until its thumb side looks along the handle, and what is left
## to the wrist (_handle_bend) only bends it. How the cutting edge looks is the blade's own, never wrung into the arm.
func _handle_roll(side: String, fore: Basis, pose: Dictionary) -> float:
	var along: Vector3 = pose["fore_" + side]
	var handle := _thumb_way(pose, side).slide(along)
	if handle.length() < .05: return handle_rolls[side]
	var roll := (fore * Vector3.BACK).signed_angle_to(handle, along)
	handle_rolls[side] = roll
	return roll


## The way the thumb of a fist looks: along the handle, the rifle's along its grip or its wood.
func _thumb_way(pose: Dictionary, side: String) -> Vector3:
	if kind == "rifle": return ((pose.grip_R as Basis) * (pose["thumb_" + side] as Vector3)).normalized()
	return (pose["grip_" + side] as Basis).y * _thumb(pose)


## Which way along the shaft the thumbs look: toward its foot with the spear turned over.
func _thumb(pose: Dictionary) -> float:
	return -1. if pose.get("flip", 0.) > .5 else 1.


## How much a hand is the katana's: a left one hanging free is left as the arm carries it.
func _handled(pose: Dictionary, side: String) -> float:
	return 1. - pose.get("free_L", 0.) if side == "L" else 1.


func _handle_bend(fore: Basis, handle: Vector3, most := HANDLE_BEND) -> Quaternion:
	var local := (fore.transposed() * handle).normalized()
	var angle := Vector3.BACK.angle_to(local)
	if angle < .001: return Quaternion.IDENTITY
	return Quaternion(Vector3.BACK.cross(local).normalized(), minf(angle, most))


## The rotation taking a leg segment from its rest direction to dir, its front kept toward front.
func _segment(rest: Vector3, dir: Vector3, front: Vector3) -> Basis:
	var y0 := -rest.normalized()
	var z0 := Vector3.BACK.slide(y0).normalized()
	var y1 := -dir.normalized()
	var z1 := front.slide(y1)
	if z1.length_squared() < 1e-6: z1 = Vector3.BACK.slide(y1)
	z1 = z1.normalized()
	return Basis(y1.cross(z1), y1, z1) * Basis(y0.cross(z0), y0, z0).transposed()
