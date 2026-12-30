extends RefCounted
## Hand equipment and authored full-body clips for the Tripo rigs (Rigify or Mixamo names).
## The imported character and equipment resources are never modified.
const SWORD = preload("res://assets/weapons/onehand_sword/001/model.glb")
const SHIELD = preload("res://assets/weapons/shield/001/model.glb")
const GREATSWORD = preload("res://assets/weapons/gread_sword/001/model.glb")
const GREATAXE = preload("res://assets/weapons/gread_sword/002/model.glb")
const DAGGER = preload("res://assets/weapons/short_sword/001/model.glb")
const BOW = preload("res://assets/weapons/bow/001/bow.glb")
const ARROW = preload("res://assets/weapons/allow/001/model.glb")
const KATANA = preload("res://assets/weapons/katana/001/model.glb")
const KATANA_SHEATHED = preload("res://assets/weapons/katana/001/saya.model.glb")
const KATANA_SCABBARD = preload("res://assets/weapons/katana/001/scabbard.glb")
const SlashPlayer = preload("res://scripts/world_jrpg/sword_slash_player.gd")
const BowShotFx = preload("res://scripts/world_jrpg/bow_shot_fx.gd")
const SkillFx = preload("res://scripts/world_jrpg/sword_skill_fx.gd")
const TwoHandGrip = preload("res://scripts/world_jrpg/greatsword_grip.gd")
const SwordGait = preload("res://scripts/world_jrpg/sword_gait.gd")
const GaitCycle = preload("res://scripts/world_jrpg/gait_cycle.gd")
# The staff is the character edit's: its prop, casting clips and spell effects (preview_arsenal.gd).
const StaffArsenal = preload("res://scripts/character_edit/preview_arsenal.gd")
const StaffClips = preload("res://scripts/character_edit/attack_clips.gd")
const ST_CAST := "showcase/staff_1"
const ST_RIPPLE := "showcase/staff_2"
const ST_HIT := {"hit_stop": false, "hit_slow": true, "hit_hold": 0.12, "hit_scale": 1.0}
const CHARACTER_TOON = preload("res://assets/characters/_shared/materials/character_toon.gdshader")
const SLASH := "sword/slash"
const OVERHEAD := "sword/overhead"
const GUARD := "sword/guard"
const SKILL := "sword/skill"
const GS_SWEEP := "greatsword/sweep"
const GS_SMASH := "greatsword/smash"
const GS_GUARD := "greatsword/guard"
const DG_SLASH := "dagger/slash"
const DG_SLASH_L := "dagger/slash_l"
const DG_OVERHEAD := "dagger/overhead"
const DG_GUARD := "dagger/guard"
const BW_SHOT := "bow/shot"
const BW_ARC := "bow/arc_shot"
const BW_GUARD := "bow/guard"
const KT_IAI := "katana/iai"
const KT_KESA := "katana/kesa"
const KT_GUARD := "katana/guard"
# Equipment per character; anyone not listed carries the one-handed sword and shield. A model's "loadout"
# meta overrides it ("none" for bare hands), even on a model marked weapon_enabled = false.
const LOADOUTS := {"charcter001": "greatsword", "charcter002": "dual_daggers", "charcter003": "staff", "charcter005": "greataxe",
	"charcter006": "bow", "character007": "katana", "standalone_test": "sword_shield",
	"standalone_test2": "sword_shield", "standalone_test3": "sword_shield", "standalone_test4": "sword_shield",
	"standalone_test5": "sword_shield", "standalone_test6": "sword_shield", "standalone_test7": "sword_shield"}
# The sword stands tip-down along +Y; its handle is just above the guard.
const GRIP := Vector3(0.0, 0.9, 0.0)
const SWORD_SCALE := 0.9
const SHIELD_SCALE := 0.62 * 1.3 * 1.2 * 0.78
const SHIELD_GRIP := Vector3(0.0, 0.56, 0.0)
const SHIELD_WRIST_CLEARANCE := 0.08
# Idle shield face: out to the left side and turned a little forward, standing nearly upright.
const SHIELD_FACE := Vector3(1.0, 0.0, 0.55)
const READY_BLADE := Vector3(-0.55, 0.24, 1.0)
# One-handed sword at rest: tip raised well up and forward, a little outward, instead of lying level.
const SWORD_REST_BLADE := Vector3(-0.3, 0.8, 0.75)
# Mesh weight on the hand and its fingers above which a vertex counts as part of the fist.
const FIST_WEIGHT := 0.6
# Loadouts that can be sheathed (the model's "sheathed" meta): worn with no clips, moving as bare hands. The sword and
# shield wear the shield on the back and the sword at the left hip, the daggers cross at the small of the back
# (DG_BACK_*), the greatsword and greataxe hang across the back (GS_BACK_*, GA_BACK_*).
const SHEATHABLE := ["sword_shield", "sword_only", "dual_daggers", "greatsword", "greataxe"]
# Sheathed shield on the back, from the middle of the back surface at chest height, in character axes
# (+Z forward, -X right) leaned back along the surface. The shield hangs face out, its grip point BACK_SHIELD_DROP below
# and BACK_SHIELD_OUT behind.
const BACK_SHIELD_DROP := 0.06
const BACK_SHIELD_OUT := 0.11
const BACK_SHIELD_TILT := 0.0 # Degrees the shield's top leans further out from the back.
# Sheathed sword at the left hip, hung from the pelvis: the grip point HIP_SWORD_GRIP from the pelvis (leg lengths,
# character space, +X left; x is the clearance past the body's left side at that height, measured on the mesh),
# hilt forward and the tip along HIP_SWORD_TIP (back and down), the flat against the hip.
const HIP_SWORD_GRIP := Vector3(0.04, 0.25, 0.2)
const HIP_SWORD_TIP := Vector3(0.0, -0.6, -1.0)
# Height bands the back surface is sampled in, and the most it may lean back (degrees, flaring out below).
const BACK_BAND := 0.05
const BACK_MAX_LEAN := 30.0
# Rig-neutral roles mapped to each supported skeleton's bone names.
const RIGS := [
	{"spine": "spine", "head": "head", "upper_arm.R": "upper_arm.R", "forearm.R": "forearm.R", "hand.R": "hand.R",
		"upper_arm.L": "upper_arm.L", "forearm.L": "forearm.L", "hand.L": "hand.L", "palm": 0.02},
	{"spine": "mixamorig_Spine", "head": "head", "upper_arm.R": "mixamorig_RightArm", "forearm.R": "mixamorig_RightForeArm",
		"hand.R": "mixamorig_RightHand", "upper_arm.L": "mixamorig_LeftArm", "forearm.L": "mixamorig_LeftForeArm",
		"hand.L": "mixamorig_LeftHand", "palm": 0.04},
]
# Optional lower body; without it the clips still play as upper-body swings.
const LEGS := [
	{"hips": "spine", "thigh.R": "thigh.R", "shin.R": "shin.R", "foot.R": "foot.R",
		"thigh.L": "thigh.L", "shin.L": "shin.L", "foot.L": "foot.L"},
	{"hips": "mixamorig_Hips", "thigh.R": "mixamorig_RightUpLeg", "shin.R": "mixamorig_RightLeg", "foot.R": "mixamorig_RightFoot",
		"thigh.L": "mixamorig_LeftUpLeg", "shin.L": "mixamorig_LeftLeg", "foot.L": "mixamorig_LeftFoot"},
]
# Character space: +Z forward, -X is the sword (right) side. Angles in degrees, offsets in leg lengths.
# yaw/pitch: torso twist and lean. hip_yaw/hip: pelvis turn and shift. step/back: right/left foot plant.
# arm/off: right/left upper-arm and forearm directions. blade: sword direction. Keys without blade are idle.
const SLASH_KEYS := [
	{"t": 0.0},
	{"t": 0.04, "yaw": -38.0, "pitch": -5.0, "hip_yaw": -22.0, "hip": Vector3(.02,-.12,-.04), "back": Vector3(0,0,-.06),
		"arm": [Vector3(-.85,.45,-.25), Vector3(-.4,.8,-.45)], "blade": Vector3(-.6,.7,-.7),
		"off": [Vector3(.35,-.35,.9), Vector3(.1,.1,1)]},
	{"t": 0.07, "yaw": -50.0, "pitch": -3.0, "hip_yaw": -28.0, "hip": Vector3(.03,-.16,-.05), "back": Vector3(0,0,-.08),
		"arm": [Vector3(-.8,.55,-.35), Vector3(-.3,.85,-.6)], "blade": Vector3(-.45,.75,-.85),
		"off": [Vector3(.3,-.3,1), Vector3(.05,.15,1)]},
	{"t": 0.10, "yaw": -18.0, "pitch": 5.0, "hip_yaw": -8.0, "hip": Vector3(-.02,-.2,.12), "step": Vector3(-.08,0,.32), "back": Vector3(0,0,-.16),
		"arm": [Vector3(-.75,.25,.6), Vector3(-.4,.25,1)], "blade": Vector3(-.8,.4,.6),
		"off": [Vector3(.6,-.4,.4), Vector3(.3,-.2,.7)]},
	{"t": 0.13, "yaw": 30.0, "pitch": 12.0, "hip_yaw": 12.0, "hip": Vector3(-.03,-.26,.24), "step": Vector3(-.1,0,.52), "back": Vector3(0,0,-.22),
		"arm": [Vector3(-.1,-.15,1), Vector3(.6,-.1,.8)], "blade": Vector3(.9,-.25,.5),
		"off": [Vector3(.9,-.35,-.3), Vector3(.5,-.4,-.6)]},
	{"t": 0.18, "yaw": 55.0, "pitch": 14.0, "hip_yaw": 20.0, "hip": Vector3(-.03,-.28,.26), "step": Vector3(-.1,0,.55), "back": Vector3(0,0,-.22),
		"arm": [Vector3(.35,-.3,.85), Vector3(1,-.25,.05)], "blade": Vector3(.75,-.5,-.45),
		"off": [Vector3(.8,-.45,-.45), Vector3(.35,-.6,-.7)]},
	{"t": 0.30, "yaw": 48.0, "pitch": 11.0, "hip_yaw": 18.0, "hip": Vector3(-.03,-.26,.25), "step": Vector3(-.1,0,.55), "back": Vector3(0,0,-.22),
		"arm": [Vector3(.2,-.5,.75), Vector3(.8,-.45,.2)], "blade": Vector3(.6,-.6,-.3),
		"off": [Vector3(.8,-.5,-.35), Vector3(.35,-.65,-.6)]},
	{"t": 0.42, "yaw": 22.0, "pitch": 5.0, "hip_yaw": 8.0, "hip": Vector3(-.02,-.12,.12), "step": Vector3(-.05,0,.27), "back": Vector3(0,0,-.11),
		"arm": [Vector3(-.25,-.6,.65), Vector3(.3,-.4,.8)], "blade": Vector3(.35,.05,1)},
	{"t": 0.60},
]
# The overhead cut is one-handed: the off hand lifts partway with the windup, then drops back to the side.
const OVERHEAD_OFF := [Vector3(.3,-.95,.05), Vector3(.2,-.85,.35)]
const OVERHEAD_KEYS := [
	{"t": 0.0},
	{"t": 0.03, "yaw": -12.0, "pitch": 8.0, "hip_yaw": -6.0, "hip": Vector3(0,-.14,-.02),
		"arm": [Vector3(-.5,-.3,.5), Vector3(-.1,-.2,.9)], "blade": Vector3(-.3,-.2,1), "off": OVERHEAD_OFF},
	{"t": 0.08, "yaw": -14.0, "pitch": -16.0, "hip_yaw": -8.0, "hip": Vector3(0,.02,-.04), "back": Vector3(0,0,-.04),
		"arm": [Vector3(-.3,.95,-.05), Vector3(.1,.8,-.55)], "blade": Vector3(0,.15,-1),
		"off": [Vector3(.5,.1,.3), Vector3(.25,.6,.45)]},
	{"t": 0.11, "yaw": -10.0, "pitch": -22.0, "hip_yaw": -6.0, "hip": Vector3(0,.05,-.02), "back": Vector3(0,.04,-.06), "step": Vector3(0,.06,.04),
		"arm": [Vector3(-.3,.95,-.15), Vector3(.12,.7,-.7)], "blade": Vector3(0,-.25,-1),
		"off": [Vector3(.5,.25,.2), Vector3(.2,.75,.35)]},
	{"t": 0.13, "yaw": -6.0, "pitch": -8.0, "hip_yaw": -3.0, "hip": Vector3(-.01,-.02,.06), "step": Vector3(-.02,.04,.18), "back": Vector3(0,0,-.08),
		"arm": [Vector3(-.3,.95,.2), Vector3(.12,.85,.3)], "blade": Vector3(0,.95,-.3),
		"off": [Vector3(.5,.05,.4), Vector3(.25,.4,.6)]},
	{"t": 0.15, "yaw": -2.0, "pitch": 4.0, "hip_yaw": 0.0, "hip": Vector3(-.02,-.08,.14), "step": Vector3(-.04,.02,.32), "back": Vector3(0,0,-.12),
		"arm": [Vector3(-.3,.55,.8), Vector3(.12,.45,1)], "blade": Vector3(0,1,.35),
		"off": [Vector3(.45,-.35,.45), Vector3(.25,-.15,.8)]},
	{"t": 0.18, "yaw": 6.0, "pitch": 24.0, "hip_yaw": 4.0, "hip": Vector3(-.03,-.26,.24), "step": Vector3(-.06,0,.46), "back": Vector3(0,0,-.2),
		"arm": [Vector3(-.25,-.35,1), Vector3(.1,-.45,1)], "blade": Vector3(0,-.9,.55),
		"off": [Vector3(.35,-.9,-.15), Vector3(.25,-.85,-.05)]},
	{"t": 0.31, "yaw": 8.0, "pitch": 22.0, "hip_yaw": 5.0, "hip": Vector3(-.03,-.25,.23), "step": Vector3(-.06,0,.46), "back": Vector3(0,0,-.2),
		"arm": [Vector3(-.25,-.4,1), Vector3(.1,-.5,1)], "blade": Vector3(.05,-.95,.5),
		"off": [Vector3(.35,-.9,-.15), Vector3(.25,-.85,-.05)]},
	{"t": 0.45, "yaw": 5.0, "pitch": 8.0, "hip_yaw": 3.0, "hip": Vector3(-.02,-.11,.11), "step": Vector3(-.03,0,.22), "back": Vector3(0,0,-.1),
		"arm": [Vector3(-.55,-.6,.3), Vector3(-.1,-.6,.55)], "blade": Vector3(.12,-.1,1), "off": OVERHEAD_OFF},
	{"t": 0.63},
]
# Guard: left side forward, knees bent, shield raised square in front of the chest, sword held back low.
const GUARD_KEYS := [
	{"t": 0.0},
	{"t": 0.12, "yaw": -22.0, "pitch": 8.0, "hip_yaw": -12.0, "hip": Vector3(0,-.1,-.02), "step": Vector3(0,0,-.1), "back": Vector3(0,0,.12),
		"arm": [Vector3(-.55,-.75,-.25), Vector3(-.35,-.3,.9)], "blade": Vector3(-.35,.45,1),
		"off": [Vector3(.45,-.6,.65), Vector3(-.6,.2,.8)], "shield": Vector3(.15,.05,1)},
]
# Impact moment (seconds) for each clip: a connecting blow lands here, and the slash profiles' full swing is lined up with it.
# Sword, with or without the shield: no hit-stop on every swing; the clip freezes only when it connects ("hit_slow", see
# ExplorerActor.hold_attack), and a miss plays through at normal speed. The other blades do the same; their keys may add
# "hit_hold" (seconds the blow freezes, the world's HIT_STOP by default), "hit_tilt" (the hit effect's on-screen turn in
# degrees, the world's own by default) and "hit_scale" (the hit effect's size, 1 by default).
const SWORD_FX := {SLASH: {"impact": 0.13, "hit_stop": false, "hit_slow": true}, OVERHEAD: {"impact": 0.18, "hit_stop": false, "hit_slow": true}}
# Slash effects per clip (one profile per blade), tuned in the inspector; see scripts/world_jrpg/sword_slash_profile.gd.
const SLASH_FX := {
	SLASH: [preload("res://assets/fx/sword_slash/sword_slash.tres")],
	OVERHEAD: [preload("res://assets/fx/sword_slash/sword_overhead.tres")],
}

# Skill (sword and shield only): spinning cuts, a vertical crescent cut and a leaping plunge; see _skill_keys().
# The crescent cut is the clip's impact; sword_skill_fx.gd adds the plunge's hit-stop and the flame effects.
const SKILL_IMPACT := 1.86
const SKILL_TRAIL_COLORS := [Color(0.86, 0.97, 1.0), Color(0.35, 0.7, 1.0), Color(0.08, 0.25, 0.95)]

# Greatsword, held in both hands. The source stands tip-down along +Y with the handle between the guard and pommel.
const GS_SCALE := 1.5
const GS_GRIP := Vector3(0.0, 0.825, 0.0) # Right hand, just below the guard.
const GS_HAND_SPACING := 0.065 # Left hand sits this far toward the pommel; hands keep this gap whatever the weapon scale.
# Two-handed axe, swung with the greatsword clips. The source stands head-up along +Y with the haft below,
# its bit spreading along X like the greatsword's edges, so it needs no flip.
const GA_SCALE := 2.1
# Right hand low on the haft; the left hand (GS_HAND_SPACING below) stays clear of the pommel.
const GA_GRIP := Vector3(0.0, 0.25, 0.0)
# Elbow bend directions for the two-handed arm IK (character space).
const GS_POLES := {"R": Vector3(-.7,-1,-.3), "L": Vector3(.7,-1,-.3)}
# Greatsword keys use the shared body keys, plus "grip": the right hand's handle point, offset from the
# shoulder midpoint in arm lengths (character space), and "blade": the sword direction. Both hands follow by IK,
# except in "one_hand" keys, where only the right hand holds the sword and the left arm hangs free.
# "elbow" overrides the right elbow's bend direction; "ready" keys take the ready stance.
# "edge" turns the blade's edges toward a direction (character space) instead of along the arms' line, which
# turns them sideways when the arms reach along the blade, as at the bottom of the downward cut.
# Ready stance: half-turned with the sword shoulder back, the right hand raised beside the head with the elbow out,
# and the blade laid on the shoulder, slanting inward behind the head. Clips start and end here.
# "off_bend": degrees the free left forearm swings forward at the elbow.
# Standing (idle) only, not over the walk cycle: "hip" drops into a half crouch, "hip_yaw" turns the pelvis and legs
# to the right with "feet_turn" pivoting the feet along, and "stance" sets each foot that far further out (leg lengths).
# "yaw" counter-turns the upper body, so its total turn (yaw + hip_yaw) is the same standing or walking.
const GS_READY := {"yaw": 5.0, "hip_yaw": -30.0, "feet_turn": -30.0, "stance": .08, "hip": Vector3(0,-.12,0),
	"grip": Vector3(-.8,.26,.26), "blade": Vector3(.55,.25,-.8), "elbow": Vector3(-1,-.3,.1), "off_bend": 30.0, "one_hand": true}
# Horizontal sweep: wind back to the right, swing across the front and follow through to the left.
const GS_SWEEP_KEYS := [
	{"t": 0.0, "ready": true},
	{"t": 0.18, "yaw": -42.0, "pitch": -4.0, "hip_yaw": -20.0, "hip": Vector3(.02,-.14,-.04), "back": Vector3(0,0,-.06),
		"grip": Vector3(-.4,-.5,.12), "blade": Vector3(-.75,.3,-.6)},
	{"t": 0.25, "yaw": -48.0, "pitch": -2.0, "hip_yaw": -24.0, "hip": Vector3(.03,-.17,-.05), "back": Vector3(0,0,-.08),
		"grip": Vector3(-.42,-.52,.08), "blade": Vector3(-.65,.25,-.72)},
	{"t": 0.30, "yaw": -12.0, "pitch": 6.0, "hip_yaw": -5.0, "hip": Vector3(-.02,-.2,.12), "step": Vector3(-.08,0,.3), "back": Vector3(0,0,-.16),
		"grip": Vector3(-.12,-.5,.6), "blade": Vector3(-.85,.05,.55)},
	{"t": 0.34, "yaw": 25.0, "pitch": 12.0, "hip_yaw": 12.0, "hip": Vector3(-.03,-.26,.22), "step": Vector3(-.1,0,.5), "back": Vector3(0,0,-.22),
		"grip": Vector3(.16,-.38,.48), "blade": Vector3(.45,-.05,.9)},
	{"t": 0.39, "yaw": 50.0, "pitch": 14.0, "hip_yaw": 20.0, "hip": Vector3(-.03,-.28,.24), "step": Vector3(-.1,0,.52), "back": Vector3(0,0,-.22),
		"grip": Vector3(.35,-.44,.08), "blade": Vector3(.85,-.1,-.5)},
	{"t": 0.54, "yaw": 45.0, "pitch": 11.0, "hip_yaw": 18.0, "hip": Vector3(-.03,-.26,.23), "step": Vector3(-.1,0,.52), "back": Vector3(0,0,-.22),
		"grip": Vector3(.32,-.49,.1), "blade": Vector3(.8,-.25,-.45)},
	# Let go with the left hand and bring the blade up in front and back onto the shoulder.
	{"t": 0.68, "pitch": 6.0, "hip": Vector3(-.01,-.1,.1), "step": Vector3(-.05,0,.24), "back": Vector3(0,0,-.1),
		"grip": Vector3(-.2,-.32,.45), "blade": Vector3(-.2,.8,.55), "one_hand": true},
	{"t": 0.80, "ready": true},
]
# Heavy downward cut: from the shoulder, heave the blade up beside the head and cock it far back behind the shoulders
# (the big head leaves no room overhead), then whip it over and drive it down with a lunge.
const GS_SMASH_KEYS := [
	{"t": 0.0, "ready": true},
	# Dip under the weight with the blade still shouldered; the left hand joins on the heave up.
	{"t": 0.10, "yaw": 0.0, "pitch": 6.0, "hip_yaw": -30.0, "feet_turn": GS_READY.feet_turn, "stance": GS_READY.stance, "hip": Vector3(0,-.16,-.02),
		"grip": Vector3(-.64,.18,.32), "blade": Vector3(.42,.3,-.86), "elbow": GS_READY.elbow, "off_bend": GS_READY.off_bend, "one_hand": true},
	# From the cock back on, the edges lead the swing (vertical, front to back), so the blade cuts and does not slap.
	{"t": 0.22, "yaw": -26.0, "pitch": -16.0, "hip_yaw": -13.0, "hip": Vector3(0,-.02,-.04), "back": Vector3(0,.02,-.05),
		"grip": Vector3(-.33,.12,.18), "blade": Vector3(-.3,.2,-.93), "edge": Vector3(0,.93,.2)},
	{"t": 0.30, "yaw": -28.0, "pitch": -19.0, "hip_yaw": -14.0, "hip": Vector3(0,0,-.05), "back": Vector3(0,.04,-.07), "step": Vector3(0,.06,.04),
		"grip": Vector3(-.33,.16,.14), "blade": Vector3(-.25,-.25,-.93), "edge": Vector3(0,.93,-.25)},
	{"t": 0.35, "yaw": -8.0, "pitch": 2.0, "hip_yaw": -4.0, "hip": Vector3(-.02,-.1,.14), "step": Vector3(-.04,.02,.3), "back": Vector3(0,0,-.12),
		"grip": Vector3(-.1,-.05,.7), "blade": Vector3(-.1,.6,.8), "edge": Vector3(0,-.8,.6)},
	{"t": 0.39, "yaw": 4.0, "pitch": 24.0, "hip_yaw": 3.0, "hip": Vector3(-.03,-.28,.24), "step": Vector3(-.06,0,.48), "back": Vector3(0,0,-.22),
		"grip": Vector3(.01,-.43,.58), "blade": Vector3(-.05,-.6,.8), "edge": Vector3(0,-.8,-.6)},
	{"t": 0.56, "yaw": 5.0, "pitch": 22.0, "hip_yaw": 4.0, "hip": Vector3(-.03,-.26,.23), "step": Vector3(-.06,0,.48), "back": Vector3(0,0,-.22),
		"grip": Vector3(.01,-.46,.56), "blade": Vector3(-.03,-.65,.76), "edge": Vector3(0,-.76,-.65)},
	# Let go with the left hand and lift the blade up in front and back onto the shoulder.
	{"t": 0.72, "pitch": 6.0, "hip": Vector3(-.01,-.1,.1), "step": Vector3(-.03,0,.24), "back": Vector3(0,0,-.1),
		"grip": Vector3(-.2,-.32,.45), "blade": Vector3(-.2,.8,.55), "one_hand": true},
	{"t": 0.85, "ready": true},
]
# Guard: turn the left shoulder back, crouch and hold the blade across the front, tip up to the right.
const GS_GUARD_KEYS := [
	{"t": 0.0, "ready": true},
	{"t": 0.14, "yaw": 15.0, "pitch": 6.0, "hip_yaw": 8.0, "hip": Vector3(0,-.12,-.02), "step": Vector3(0,0,.06), "back": Vector3(0,0,-.1),
		"grip": Vector3(.21,-.24,.54), "blade": Vector3(-.6,.75,.2)},
]
# Heavier blows freeze longer on contact, with a bigger burst; the axe bites harder still.
const GS_FX := {GS_SWEEP: {"impact": 0.34, "hit_stop": false, "hit_slow": true, "hit_hold": 0.2, "hit_scale": 1.3},
	GS_SMASH: {"impact": 0.39, "hit_stop": false, "hit_slow": true, "hit_hold": 0.22, "hit_scale": 1.35}}
const GA_FX := {GS_SWEEP: {"impact": 0.34, "hit_stop": false, "hit_slow": true, "hit_hold": 0.21, "hit_scale": 1.4},
	GS_SMASH: {"impact": 0.39, "hit_stop": false, "hit_slow": true, "hit_hold": 0.24, "hit_scale": 1.45}}
# Sheathed greatsword across the back from the right shoulder: the grip point (just below the guard) at GS_BACK_GRIP in
# the back frame (see _back_frame: metres, +X left, +Y up, -Z out of the back), the tip along GS_BACK_TIP (down to the
# left), the flat against the back. The axe hangs the other way up: the hand's place low on the haft by the left hip and
# the head (GA_BACK_TIP) up behind the right shoulder.
const GS_BACK_GRIP := Vector3(-0.22, 0.26, -0.07)
const GS_BACK_TIP := Vector3(0.62, -1.0, 0.0)
const GA_BACK_GRIP := Vector3(0.2, -0.5, -0.07)
const GA_BACK_TIP := Vector3(-0.9, 1.0, 0.0)
const GS_SLASH_FX := {
	GS_SWEEP: [preload("res://assets/fx/sword_slash/greatsword_sweep.tres")],
	GS_SMASH: [preload("res://assets/fx/sword_slash/greatsword_smash.tres")],
}
# The axe reaches further along the same clips.
const GA_SLASH_FX := {
	GS_SWEEP: [preload("res://assets/fx/sword_slash/greataxe_sweep.tres")],
	GS_SMASH: [preload("res://assets/fx/sword_slash/greataxe_smash.tres")],
}
const GS_CLIPS := {GS_SWEEP: GS_SWEEP_KEYS, GS_SMASH: GS_SMASH_KEYS, GS_GUARD: GS_GUARD_KEYS}

# Dual daggers, one in each hand. The source stands tip-down along +Y like the one-handed sword.
const DG_SCALE := 0.63
const DG_GRIP := Vector3(0.0, 0.84, 0.0)
# Quick, light blows: a short freeze on contact and a smaller burst, its long points along each hand's swing.
const DG_HIT := {"hit_stop": false, "hit_slow": true, "hit_hold": 0.1, "hit_scale": 0.8}
const DG_FX := {DG_SLASH: {"impact": 0.13, "hit_tilt": -45.0}, DG_SLASH_L: {"impact": 0.13, "hit_tilt": 45.0},
	DG_OVERHEAD: {"impact": 0.18, "hit_hold": 0.13, "hit_scale": 0.95}}
# Sheathed daggers crossed at the small of the back, hung from the pelvis, hilts out to their own sides for the draw:
# per hand the grip point from the pelvis (leg lengths, character space, +X left; z is the clearance behind the back
# surface at that height) and the tip direction (across the back to the other side, a little down).
const DG_BACK_GRIP := {"R": Vector3(-0.2, 0.2, 0.05), "L": Vector3(0.2, 0.12, 0.09)}
const DG_BACK_TIP := {"R": Vector3(1.0, -0.35, 0.0), "L": Vector3(-1.0, -0.35, 0.0)}
# Both blades land together in the double cut, each with its own arc (the hit-stop still lands once).
const DG_SLASH_FX := {
	DG_SLASH: [preload("res://assets/fx/sword_slash/dagger_slash.tres")],
	DG_SLASH_L: [preload("res://assets/fx/sword_slash/dagger_slash_l.tres")],
	DG_OVERHEAD: [preload("res://assets/fx/sword_slash/dagger_overhead_r.tres"), preload("res://assets/fx/sword_slash/dagger_overhead_l.tres")],
}
# Ready stance: the greatsword's, with the right hand carried a little lower and its tip pointing forward,
# and the left arm held as in the crossed guard, swung about 15 degrees lower at the shoulder
# ("off"/"blade_l" as in the dagger keys, replacing "off_bend").
const DG_READY := {"yaw": 5.0, "hip_yaw": -30.0, "feet_turn": -30.0, "stance": .08, "hip": Vector3(0,-.12,0),
	"grip": Vector3(-.8,0,.26), "blade": Vector3(0,.3,1), "elbow": Vector3(-1,-.3,.1), "one_hand": true,
	"off": [Vector3(.3,-.64,.66), Vector3(-.3,.47,.95)], "blade_l": Vector3(-.9,.65,.48)}
# The right-hand slash reuses SLASH_KEYS; the left-hand slash is its mirror image (see _mirror_keys).
# Double downward cut: both daggers raised behind the head together, then driven down in front at once.
# Keys give the right arm and blade; _both() mirrors them onto the left arm.
const DG_OVERHEAD_KEYS := [
	{"t": 0.0},
	{"t": 0.03, "pitch": 8.0, "hip": Vector3(0,-.14,-.02),
		"arm": [Vector3(-.6,-.3,.5), Vector3(-.25,-.2,.9)], "blade": Vector3(-.35,-.2,1)},
	{"t": 0.09, "pitch": -16.0, "hip": Vector3(0,.02,-.04), "back": Vector3(0,0,-.04),
		"arm": [Vector3(-.45,.9,-.05), Vector3(-.1,.8,-.55)], "blade": Vector3(-.15,.15,-1)},
	{"t": 0.13, "pitch": -22.0, "hip": Vector3(0,.05,-.02), "back": Vector3(0,.04,-.06), "step": Vector3(0,.06,.04),
		"arm": [Vector3(-.45,.9,-.15), Vector3(-.1,.7,-.7)], "blade": Vector3(-.1,-.25,-1)},
	{"t": 0.15, "pitch": -8.0, "hip": Vector3(-.01,-.02,.06), "step": Vector3(-.02,.04,.18), "back": Vector3(0,0,-.08),
		"arm": [Vector3(-.45,.9,.2), Vector3(-.1,.85,.3)], "blade": Vector3(-.1,.95,-.3)},
	{"t": 0.17, "pitch": 4.0, "hip": Vector3(-.02,-.08,.14), "step": Vector3(-.04,.02,.32), "back": Vector3(0,0,-.12),
		"arm": [Vector3(-.45,.55,.75), Vector3(-.1,.45,1)], "blade": Vector3(-.1,1,.35)},
	{"t": 0.20, "pitch": 24.0, "hip": Vector3(-.03,-.26,.24), "step": Vector3(-.06,0,.46), "back": Vector3(0,0,-.2),
		"arm": [Vector3(-.35,-.35,1), Vector3(-.05,-.45,1)], "blade": Vector3(-.1,-.9,.55)},
	{"t": 0.33, "pitch": 22.0, "hip": Vector3(-.03,-.25,.23), "step": Vector3(-.06,0,.46), "back": Vector3(0,0,-.2),
		"arm": [Vector3(-.35,-.4,1), Vector3(-.05,-.5,1)], "blade": Vector3(-.05,-.95,.5)},
	{"t": 0.47, "pitch": 8.0, "hip": Vector3(-.02,-.11,.11), "step": Vector3(-.03,0,.22), "back": Vector3(0,0,-.1),
		"arm": [Vector3(-.6,-.6,.3), Vector3(-.25,-.6,.55)], "blade": Vector3(-.2,-.1,1)},
	{"t": 0.65},
]
# Guard: crouch with both forearms raised in front of the chest, the daggers crossed in an X before the face.
# Not a mirror pair: the rig's left forearm is shorter, so the left blade leans further forward to meet the right one mid-blade.
const DG_GUARD_KEYS := [
	{"t": 0.0},
	{"t": 0.12, "pitch": 6.0, "hip": Vector3(0,-.12,-.02), "step": Vector3(0,0,.06), "back": Vector3(0,0,-.1),
		"arm": [Vector3(-.3,-.45,.85), Vector3(.3,.7,.85)], "blade": Vector3(.9,.75,.1),
		"off": [Vector3(.3,-.45,.8), Vector3(-.3,.7,.8)], "blade_l": Vector3(-.9,.75,.22)},
]

# Bow in the left hand, arrows drawn with the right. The bow source stands along +Y with its string side toward +X
# and no modelled string; the arrow source points its head along +Y with the nock at the origin.
const BOW_SCALE := 1.2
const BOW_GRIP := Vector3(-0.026, 0.5, 0.0)
# Bow-local string ends (inside the tip hooks) and the arrow rest just above the fist.
const BOW_STRING_TOP := Vector3(0.064, 0.94, 0.0)
const BOW_STRING_BOTTOM := Vector3(0.064, 0.04, 0.0)
const BOW_ARROW_REST := Vector3(-0.02, 0.54, 0.0)
const ARROW_SCALE := 0.75
# Bow keys use the shared body keys, plus "bow": the left palm on the grip, offset from the shoulder midpoint
# in arm lengths (character space), and "bow_up": the upper limb's direction. The string faces back along the arm.
# "draw": the right palm (the arrow's nock), in the same offsets, with "elbow" as its bend direction;
# "hold": the right hand on the upper limb, this many arm lengths above the grip; otherwise the right arm hangs.
# "look": how far the head turns back toward the front against the body's turn (default .7).
# Clips start and end in the ready stance ("ready" keys), held outside them by the grip modifier.
const BW_DRAW_ELBOW := Vector3(-.4, .35, -1)
# Ready stance: bow held low at the left side, upper limb forward, the body barely turned.
const BW_READY := {"yaw": 0.0, "hip_yaw": -10.0, "feet_turn": -10.0, "stance": .05, "hip": Vector3(0,-.05,0),
	"bow": Vector3(.55,-.8,.35), "bow_up": Vector3(-.1,.5,1)}
# Side-on stance for aiming: feet across the line of fire, the left shoulder toward the target (+Z).
const BW_AIM := {"yaw": -40.0, "hip_yaw": -45.0, "feet_turn": -60.0, "stance": .1, "hip": Vector3(0,-.08,0), "look": .95}
# Straight shot: raise the bow and nock, draw to the cheek, a short aim, loose, follow through, and lower the bow.
const BW_SHOT_KEYS := [
	{"t": 0.0, "ready": true},
	{"t": 0.10, "yaw": -30.0, "hip_yaw": -40.0, "feet_turn": -55.0, "stance": .1, "hip": Vector3(0,-.07,0), "look": .9,
		"bow": Vector3(.2,-.2,.8), "bow_up": Vector3(.25,1,.1), "draw": Vector3(.05,-.2,.32)},
	{"t": 0.24, "yaw": -40.0, "hip_yaw": -45.0, "feet_turn": -60.0, "stance": .1, "hip": Vector3(0,-.08,0), "look": .95,
		"bow": Vector3(-.1,.05,1.15), "bow_up": Vector3(.08,1,0), "draw": Vector3(-.25,.1,.05)},
	{"t": 0.34, "yaw": -40.0, "hip_yaw": -45.0, "feet_turn": -60.0, "stance": .1, "hip": Vector3(0,-.08,0), "look": .95,
		"bow": Vector3(-.1,.05,1.15), "bow_up": Vector3(.08,1,0), "draw": Vector3(-.27,.1,-.02)},
	# Loosed: the drawing hand springs back past the ear and the bow tips forward.
	{"t": 0.39, "yaw": -44.0, "pitch": -3.0, "hip_yaw": -45.0, "feet_turn": -60.0, "stance": .1, "hip": Vector3(0,-.08,0), "look": .95,
		"bow": Vector3(-.1,.03,1.18), "bow_up": Vector3(.08,1,.18), "draw": Vector3(-.35,.14,-.35)},
	{"t": 0.52, "yaw": -42.0, "pitch": -2.0, "hip_yaw": -45.0, "feet_turn": -60.0, "stance": .1, "hip": Vector3(0,-.08,0), "look": .95,
		"bow": Vector3(-.1,0,1.15), "bow_up": Vector3(.08,1,.15), "draw": Vector3(-.4,.08,-.4)},
	{"t": 0.75, "ready": true},
]
# Charged high shot: lean back and aim steeply up, hold the full draw while it charges, then loose into a long arc.
const BW_ARC_KEYS := [
	{"t": 0.0, "ready": true},
	{"t": 0.12, "yaw": -30.0, "hip_yaw": -40.0, "feet_turn": -55.0, "stance": .12, "hip": Vector3(0,-.1,0), "look": .9,
		"bow": Vector3(.2,-.1,.8), "bow_up": Vector3(.25,1,-.1), "draw": Vector3(.05,-.1,.45)},
	{"t": 0.32, "yaw": -40.0, "pitch": -14.0, "hip_yaw": -45.0, "feet_turn": -60.0, "stance": .12, "hip": Vector3(0,-.1,-.02), "look": .95,
		"bow": Vector3(-.1,.7,.95), "bow_up": Vector3(.08,.8,-.6), "draw": Vector3(-.25,.15,.05)},
	{"t": 0.55, "yaw": -40.0, "pitch": -16.0, "hip_yaw": -45.0, "feet_turn": -60.0, "stance": .12, "hip": Vector3(0,-.12,-.02), "look": .95,
		"bow": Vector3(-.1,.72,.95), "bow_up": Vector3(.08,.8,-.6), "draw": Vector3(-.27,.13,0)},
	{"t": 0.60, "yaw": -44.0, "pitch": -18.0, "hip_yaw": -45.0, "feet_turn": -60.0, "stance": .12, "hip": Vector3(0,-.12,-.02), "look": .95,
		"bow": Vector3(-.1,.75,.98), "bow_up": Vector3(.08,.8,-.45), "draw": Vector3(-.35,.2,-.35)},
	{"t": 0.75, "yaw": -42.0, "pitch": -12.0, "hip_yaw": -45.0, "feet_turn": -60.0, "stance": .12, "hip": Vector3(0,-.1,-.02), "look": .95,
		"bow": Vector3(-.1,.65,.98), "bow_up": Vector3(.08,.8,-.4), "draw": Vector3(-.4,.1,-.4)},
	{"t": 1.0, "ready": true},
]
# Guard: crouch and hold the bow across the front of the body, the right hand bracing the upper limb.
const BW_GUARD_KEYS := [
	{"t": 0.0, "ready": true},
	{"t": 0.12, "yaw": -10.0, "pitch": 6.0, "hip_yaw": -10.0, "hip": Vector3(0,-.12,-.02), "step": Vector3(0,0,.06), "back": Vector3(0,0,-.1),
		"bow": Vector3(.35,-.1,.75), "bow_up": Vector3(-1,.7,.1), "hold": .45},
]
# Arrow nocked from "nock" until loosed at "release" (seconds), then flying at "speed" (m/s) dropping by "gravity";
# "flash" sizes the release star, "trail" colours the arrow's wake.
const BW_FX := {
	BW_SHOT: {"nock": 0.10, "release": 0.35, "speed": 28.0, "gravity": 2.0, "flash": 0.45, "trail": Color(1, 1, 1, 0.8)},
	BW_ARC: {"nock": 0.12, "release": 0.56, "speed": 18.0, "gravity": 14.0, "flash": 0.9, "trail": Color(1, 0.86, 0.45, 0.9)},
}

# Katana, worn sheathed at the left hip and drawn only inside its clips. All three sources stand tip-down along +Y
# with the blade edges along Z; saya.model.glb (sheathed) and scabbard.glb (cut from it) sit KT_SHEATH_DROP lower.
const KT_SCALE := 1.235 # 0.95 * 1.3
const KT_GRIP := Vector3(0.0, 0.84, 0.0) # Right hand, just above the guard.
const KT_SHEATH_DROP := Vector3(0.0, 0.02, 0.0)
# The right hand on the hilt at the left hip. The sheathed katana is placed exactly where this key holds the drawn one,
# so the swap between the two models at the draw and the sheathing is invisible. "hilt" keys take this pose.
const KT_HILT := {"yaw": 14.0, "pitch": 8.0, "hip": Vector3(0,-.06,0), "grip": Vector3(.1,-.62,.4), "blade": Vector3(.5,-.3,-1),
	"elbow": Vector3(-1,-.2,.6), "one_hand": true}
# Worn, the sheath hangs clear of the left hip, level and parallel to the facing direction (hilt forward):
# the hilt grip point sits this far from the pelvis (leg lengths, character space). Around the hilt keys the left hand
# pulls it in to where KT_HILT holds the hilt, and lets it back out as the blade leaves or once it is home.
const KT_SHEATH_REST := Vector3(.46,.19,.27)
# Left hand on the scabbard just behind the guard (koiguchi), this far along the scabbard from the hilt grip point.
const KT_SAYA_HOLD := 0.12
# Keys use the greatsword keys' "grip"/"blade"; "one_hand" keys leave the left hand off the handle,
# and "saya" keys put it on the scabbard mouth instead.
# The katana's stance, held standing idle and as the draw-cut's charge: sunk low over the bent front knee,
# the right hand on the hilt and the left on the pulled-in scabbard. Only the pelvis and feet move from KT_HILT,
# so the hand stays on the hilt where the scabbard holds it.
const KT_STANCE := {"hilt": true, "saya": true, "hip": Vector3(0,-.16,.02), "step": Vector3(-.04,0,.16), "back": Vector3(0,0,-.08)}
# Draw-cut: from the stance, charge for a second, draw straight into a horizontal cut from left to right,
# hold, then sheathe and sink back into the stance. The left hand keeps hold of the scabbard throughout.
const KT_IAI_NOD := 15.0
const KT_IAI_KEYS := [
	# The charge looks down at the ground; the head comes back up with the draw.
	{"t": 0.0, "kamae": true, "nod": KT_IAI_NOD},
	{"t": 1.14, "kamae": true, "nod": KT_IAI_NOD},
	# The draw and cut run at double speed: through to the end of the cut by 1.25, then held dead still until 1.36.
	{"t": 1.19, "yaw": 22.0, "pitch": 10.0, "hip": Vector3(0,-.14,.06), "step": Vector3(-.04,0,.18), "back": Vector3(0,0,-.06),
		"grip": Vector3(0,-.55,.7), "blade": Vector3(.75,-.15,.65), "elbow": Vector3(-1,-.3,.3), "one_hand": true, "saya": true},
	{"t": 1.22, "yaw": -18.0, "pitch": 12.0, "hip_yaw": -8.0, "hip": Vector3(-.02,-.24,.18), "step": Vector3(-.08,0,.46), "back": Vector3(0,0,-.18),
		"grip": Vector3(-.4,-.35,.6), "blade": Vector3(-.3,.05,1), "elbow": Vector3(-1,-.4,0), "one_hand": true, "saya": true},
	{"t": 1.25, "yaw": -46.0, "pitch": 12.0, "hip_yaw": -18.0, "hip": Vector3(-.03,-.27,.22), "step": Vector3(-.1,0,.52), "back": Vector3(0,0,-.2),
		"grip": Vector3(-.85,-.25,.3), "blade": Vector3(-.95,.05,-.3), "elbow": Vector3(-.5,-1,0), "one_hand": true, "saya": true},
	{"t": 1.36, "yaw": -46.0, "pitch": 12.0, "hip_yaw": -18.0, "hip": Vector3(-.03,-.27,.22), "step": Vector3(-.1,0,.52), "back": Vector3(0,0,-.2),
		"grip": Vector3(-.85,-.25,.3), "blade": Vector3(-.95,.05,-.3), "elbow": Vector3(-.5,-1,0), "one_hand": true, "saya": true},
	{"t": 1.56, "yaw": -42.0, "pitch": 10.0, "hip_yaw": -16.0, "hip": Vector3(-.03,-.25,.2), "step": Vector3(-.1,0,.52), "back": Vector3(0,0,-.2),
		"grip": Vector3(-.85,-.3,.3), "blade": Vector3(-.9,-.15,-.35), "elbow": Vector3(-.5,-1,0), "one_hand": true, "saya": true},
	# Shake the blade off and bring the tip back to the scabbard mouth.
	{"t": 1.70, "yaw": 0.0, "pitch": 8.0, "hip": Vector3(0,-.12,.06), "step": Vector3(-.04,0,.2),
		"grip": Vector3(-.2,-.5,.6), "blade": Vector3(.45,-.35,.8), "elbow": Vector3(-1,-.3,.3), "one_hand": true, "saya": true},
	{"t": 1.84, "hilt": true, "saya": true},
	{"t": 2.02, "kamae": true},
]
# Kesa cut: draw, take the blade up two-handed behind the right shoulder, cut diagonally down to the left, then sheathe
# and sink back into the stance.
const KT_KESA_KEYS := [
	{"t": 0.0, "one_hand": true},
	{"t": 0.14, "hilt": true, "saya": true},
	{"t": 0.30, "yaw": -24.0, "pitch": -14.0, "hip_yaw": -12.0, "hip": Vector3(0,-.04,-.04), "back": Vector3(0,.02,-.05),
		"grip": Vector3(-.36,.14,.2), "blade": Vector3(-.35,.3,-.88)},
	{"t": 0.40, "yaw": -28.0, "pitch": -18.0, "hip_yaw": -14.0, "hip": Vector3(0,-.02,-.05), "back": Vector3(0,.04,-.07), "step": Vector3(0,.05,.04),
		"grip": Vector3(-.38,.18,.15), "blade": Vector3(-.3,-.15,-.94)},
	{"t": 0.45, "yaw": -6.0, "pitch": 4.0, "hip_yaw": -3.0, "hip": Vector3(-.02,-.12,.14), "step": Vector3(-.04,.02,.3), "back": Vector3(0,0,-.12),
		"grip": Vector3(-.2,-.02,.75), "blade": Vector3(-.45,.6,.65)},
	{"t": 0.50, "yaw": 22.0, "pitch": 22.0, "hip_yaw": 10.0, "hip": Vector3(-.03,-.28,.24), "step": Vector3(-.06,0,.5), "back": Vector3(0,0,-.22),
		"grip": Vector3(.1,-.4,.45), "blade": Vector3(.6,-.55,.55)},
	{"t": 0.66, "yaw": 20.0, "pitch": 20.0, "hip_yaw": 9.0, "hip": Vector3(-.03,-.26,.23), "step": Vector3(-.06,0,.5), "back": Vector3(0,0,-.22),
		"grip": Vector3(.1,-.42,.43), "blade": Vector3(.62,-.6,.5)},
	{"t": 0.80, "yaw": 4.0, "pitch": 8.0, "hip": Vector3(0,-.12,.06), "step": Vector3(-.04,0,.2),
		"grip": Vector3(-.2,-.5,.6), "blade": Vector3(.45,-.35,.8), "elbow": Vector3(-1,-.3,.3), "one_hand": true},
	{"t": 0.94, "hilt": true, "saya": true},
	{"t": 1.12, "kamae": true},
]
# Guard: draw into a two-handed middle stance, the tip at the opponent's throat; held until released.
const KT_GUARD_KEYS := [
	{"t": 0.0, "one_hand": true},
	{"t": 0.10, "hilt": true, "saya": true},
	{"t": 0.24, "yaw": -8.0, "pitch": 6.0, "hip_yaw": -6.0, "hip": Vector3(0,-.12,-.02), "step": Vector3(0,0,.12), "back": Vector3(0,0,-.1),
		"grip": Vector3(-.05,-.4,.62), "blade": Vector3(.05,.5,.86)},
]
# Hits freeze only on contact, as the other blades: the draw-cut longest (its burst leaning along the left-to-right cut,
# the sword slash's mirror), the kesa cut a little shorter.
const KT_FX := {KT_IAI: {"impact": 1.23, "hit_stop": false, "hit_slow": true, "hit_hold": 0.22, "hit_tilt": 45.0, "hit_scale": 1.15},
	KT_KESA: {"impact": 0.50, "hit_stop": false, "hit_slow": true, "hit_hold": 0.17, "hit_scale": 1.1}}
# The stance breathes as the sword's does (SwordGait.STANCE): the hips rise and fall and the weight drifts between the
# feet (leg lengths), the head nods a little (degrees). The whole body moves together, so the hand stays on the hilt.
const KT_BREATH := {"length": 3.6, "bob": 0.006, "shift": 0.012, "nod": 1.2}
const KT_SLASH_FX := {
	KT_IAI: [preload("res://assets/fx/sword_slash/katana_iai.tres")],
	KT_KESA: [preload("res://assets/fx/sword_slash/katana_kesa.tres")],
}
const KT_CLIPS := {KT_IAI: KT_IAI_KEYS, KT_KESA: KT_KESA_KEYS, KT_GUARD: KT_GUARD_KEYS}
# Time span of each clip in which the blade is out of the scabbard (from the draw's hilt key to the closing hilt key).
const KT_DRAWN := {KT_IAI: Vector2(1.14, 1.84), KT_KESA: Vector2(0.14, 0.94), KT_GUARD: Vector2(0.10, INF)}

var skeleton: Skeleton3D
var socket: BoneAttachment3D
var grip: Node3D
var rig: Dictionary
var legs: Dictionary
var leg_length := 1.0
var _idle: Dictionary = {}
var _idle_global: Dictionary = {}
# Per shared clip: the bones it leaves unkeyed, as [bone index, keeps rotation, keeps position].
var _unkeyed: Dictionary = {}
var has_shield := false
# The installed equipment: a LOADOUTS value or "sword_shield".
var loadout := ""
# Sheathed (a SHEATHABLE loadout worn on the back): no clips are added, and the actor moves as if bare-handed.
var stowed := false
var two_handed := false
# Clips for the equipped weapon; the guard clip is empty when the loadout cannot guard.
var slash_clip := SLASH
var overhead_clip := OVERHEAD
var guard_clip := ""
# Skill clip; empty when the loadout has none.
var skill_clip := ""
# Second one-handed slash for the other hand; attacks alternate between the two when set.
var alt_slash_clip := ""
var _alt_next := false
# Attacks only some bodies have (the mini's thrust_clip): field -> clip.
var more_clips: Dictionary = {}
# Attack clip → contact moment in seconds (an arrow's release for the bow).
var impacts: Dictionary = {}
# Left-hand weapon grip for dual wielding.
var off_grip: Node3D
# Bow loadout: the bow model (authored frame) and the drawing hand's nock point.
var bow_model: Node3D
var nock: Node3D
## A weapon other than the bow that strikes from afar (the mini body's rifle).
var shoots := false
# Skeleton-space shield orientation in the idle pose; the guard pose rotates the hand from it.
var _shield_rest := Basis.IDENTITY
# Right arm length to the palm; ready-stance and greatsword grip offsets are measured in it.
var arm_reach := 1.0
# Right-hand weapon direction in the idle pose (character space); clip keys turn the hand from it.
var _rest_blade := READY_BLADE
# The model's "sword_grip_blade" meta: the one-handed sword's direction out of the fist in the bind pose (skeleton
# space), for fists modelled around a handle, whose idle twist would not hold SWORD_REST_BLADE through the fist;
# zero keeps SWORD_REST_BLADE.
var _bind_blade := Vector3.ZERO
# The model's "weapon_lit" meta: the weapons keep their imported (lit) materials instead of the characters' toon.
var _weapon_lit := false
# The model's "night_shade" meta: the weapons' toon darkens with the night (character_toon's night_amount 1).
var _night_shade := false
# Per hand: maps (fingers, blade) back to the hand bone's local axes for the two-handed grip.
var _hand_frame: Dictionary = {}
# Ready stance held outside the weapon's clips by the grip modifier; empty leaves those clips as animated.
var ready_stance: Dictionary = GS_READY
# Whole-body pose held standing idle instead of a ready stance (the katana stance); empty when there is none.
var idle_hold: Dictionary = {}
# Clips whose keys decide how firmly the left hand holds the handle.
var two_hand_clips: Dictionary = GS_CLIPS
# The loadout's own stance and gait (sword and shield, see SwordGait) in place of the Body's idle, walk and run;
# empty when it keeps the Body's. rest_pose is the stance's first pose, which keys without a blade take instead of the idle.
var idle_clip := ""
var walk_clip := ""
var run_clip := ""
var rest_pose: Dictionary = {}
# Katana: the sheathed model at the hip, and the drawn blade with the empty scabbard left behind.
var sheathed: Node3D
var drawn: Array[Node3D] = []
# The scabbard's frame (blade along +Y, the hilt grip point at the origin), the bone it hangs from,
# and its placements on that bone: worn at the hip, and pulled in to the hilt pose.
var sheath: Node3D
var sheath_bone := ""
var _sheath_rest := Transform3D.IDENTITY
var _sheath_drawn := Transform3D.IDENTITY
# One toon material per weapon texture (and night_shade), shared by every character carrying it.
static var _toon_materials: Dictionary = {}
# Staff loadout: the edit's weapon layer that moves the staff and both arms and draws the spells.
var staff_caster: SkeletonModifier3D

func install(model: Node3D, player: AnimationPlayer) -> bool:
	loadout = model.get_meta("loadout", "")
	if loadout.is_empty():
		if not model.get_meta("weapon_enabled", true):
			return false
		loadout = LOADOUTS.get(model.get("character_id"), "sword_shield")
	if loadout == "none":
		return false
	_bind_blade = model.get_meta("sword_grip_blade", Vector3.ZERO)
	_weapon_lit = model.get_meta("weapon_lit", false)
	_night_shade = model.get_meta("night_shade", false)
	skeleton = model.find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton == null or player == null or not player.has_animation("idle"):
		return false
	rig = {}
	for candidate: Dictionary in RIGS:
		if candidate.keys().all(func(role: String) -> bool: return role == "palm" or skeleton.find_bone(candidate[role]) >= 0):
			rig = candidate
			break
	if rig.is_empty(): return false
	legs = {}
	for candidate: Dictionary in LEGS:
		if candidate.values().all(func(bone: String) -> bool: return skeleton.find_bone(bone) >= 0):
			legs = candidate
			break
	player.play("idle", 0)
	player.advance(0)
	for index in skeleton.get_bone_count():
		var bone := skeleton.get_bone_name(index)
		_idle[bone] = skeleton.get_bone_pose(index)
		_idle_global[bone] = skeleton.get_bone_global_pose(index)
	var upper: Transform3D = _idle_global[rig["upper_arm.R"]]
	var forearm: Transform3D = _idle_global[rig["forearm.R"]]
	var wrist: Transform3D = _idle_global[rig["hand.R"]]
	arm_reach = (forearm.origin - upper.origin).length() + (wrist.origin - forearm.origin).length() + rig["palm"]
	if not legs.is_empty():
		leg_length = maxf((_idle_global[legs.hips] as Transform3D).origin.y - (_idle_global[legs["foot.R"]] as Transform3D).origin.y, 0.01)
	var path := player.get_node(player.root_node).get_path_to(skeleton)
	var library := AnimationLibrary.new()
	match loadout:
		"greatsword", "greataxe":
			var axe := loadout == "greataxe"
			if model.get_meta("sheathed", false):
				_stow_greatsword(axe)
				return true
			_attach_greatsword(axe)
			_add_slashes(model, player, GA_SLASH_FX if axe else GS_SLASH_FX, GA_FX if axe else GS_FX)
			# Its own stance and gait, the weapon shouldered; the clips start from and end in the stance.
			_install_gait(player, SwordGait.GREATSWORD, {"R": grip.basis})
			library.add_animation("sweep", _make_clip(path, "大剣・横薙ぎ", GS_SWEEP_KEYS))
			library.add_animation("smash", _make_clip(path, "大剣・振り下ろし", GS_SMASH_KEYS))
			library.add_animation("guard", _make_clip(path, "大剣・防御", GS_GUARD_KEYS))
			player.add_animation_library("greatsword", library)
			slash_clip = GS_SWEEP
			overhead_clip = GS_SMASH
			guard_clip = GS_GUARD
			# Keeps both hands on the handle during every clip, and holds the ready stance outside the greatsword clips
			# when the Body has no stance of its own.
			var holder: SkeletonModifier3D = TwoHandGrip.new()
			holder.name = "GreatswordTwoHandGrip"
			holder.setup(self, player, "greatsword/")
			skeleton.add_child(holder)
			return true
		"dual_daggers":
			if model.get_meta("sheathed", false):
				_stow_daggers()
				return true
			_attach_daggers()
			var dagger_fx: Dictionary = {}
			for clip: String in DG_FX: dagger_fx[clip] = DG_HIT.merged(DG_FX[clip], true)
			_add_slashes(model, player, DG_SLASH_FX, dagger_fx)
			_install_gait(player, SwordGait.DAGGER, {"R": grip.basis, "L": off_grip.basis})
			library.add_animation("slash", _make_clip(path, "短剣・右横薙ぎ", SLASH_KEYS))
			library.add_animation("slash_l", _make_clip(path, "短剣・左横薙ぎ", _mirror_keys(SLASH_KEYS)))
			library.add_animation("overhead", _make_clip(path, "短剣・二刀振り下ろし", _both(DG_OVERHEAD_KEYS)))
			library.add_animation("guard", _make_clip(path, "短剣・十字防御", DG_GUARD_KEYS))
			player.add_animation_library("dagger", library)
			slash_clip = DG_SLASH
			alt_slash_clip = DG_SLASH_L
			overhead_clip = DG_OVERHEAD
			guard_clip = DG_GUARD
			# Without a stance of its own, holds the greatsword-style ready stance outside the dagger clips.
			if rest_pose.is_empty(): ready_stance = DG_READY
			var holder: SkeletonModifier3D = TwoHandGrip.new()
			holder.name = "DaggerReadyGrip"
			holder.setup(self, player, "dagger/")
			skeleton.add_child(holder)
			return true
		"bow":
			_attach_bow()
			var shot_fx := BowShotFx.new()
			shot_fx.name = "BowShotFx"
			shot_fx.setup(bow_model, nock, player, BW_FX, _make_arrow, BOW_STRING_TOP, BOW_STRING_BOTTOM, BOW_ARROW_REST)
			model.add_child(shot_fx)
			for clip: String in BW_FX: impacts[clip] = {"impact": BW_FX[clip].release}
			library.add_animation("shot", _make_clip(path, "弓・射撃", BW_SHOT_KEYS))
			library.add_animation("arc_shot", _make_clip(path, "弓・曲射", BW_ARC_KEYS))
			library.add_animation("guard", _make_clip(path, "弓・防御", BW_GUARD_KEYS))
			player.add_animation_library("bow", library)
			slash_clip = BW_SHOT
			overhead_clip = BW_ARC
			guard_clip = BW_GUARD
			# Holds the bow low at the side outside the bow clips.
			ready_stance = BW_READY
			var holder: SkeletonModifier3D = TwoHandGrip.new()
			holder.name = "BowReadyGrip"
			holder.setup(self, player, "bow/")
			skeleton.add_child(holder)
			return true
		"katana":
			_attach_katana()
			_add_slashes(model, player, KT_SLASH_FX, KT_FX)
			library.add_animation("iai", _make_clip(path, "刀・抜刀横薙ぎ", KT_IAI_KEYS))
			library.add_animation("kesa", _make_clip(path, "刀・袈裟斬り", KT_KESA_KEYS))
			library.add_animation("guard", _make_clip(path, "刀・中段構え", KT_GUARD_KEYS))
			player.add_animation_library("katana", library)
			slash_clip = KT_IAI
			overhead_clip = KT_KESA
			guard_clip = KT_GUARD
			# Sheathed outside its clips, so no ready stance: standing idle takes the stance whole, hand on the hilt.
			# The modifier joins the left hand and swaps the models.
			ready_stance = {}
			idle_hold = _pose(KT_STANCE)
			two_hand_clips = KT_CLIPS
			# Walks and runs with the bare-handed gait instead of the Body's stiff walk; the modifier keeps the left hand
			# on the scabbard mouth (walk_saya) while the right arm swings.
			if GaitCycle.install(player, skeleton):
				idle_clip = "idle"
				walk_clip = GaitCycle.WALK
				run_clip = GaitCycle.RUN
			var holder: SkeletonModifier3D = TwoHandGrip.new()
			holder.name = "KatanaGrip"
			holder.setup(self, player, "katana/")
			skeleton.add_child(holder)
			return true
		"staff":
			_attach_staff(model, player)
			return true
		_:
			if model.get_meta("sheathed", false):
				_stow_on_back()
				return true
			_attach_sword()
			has_shield = loadout != "sword_only"
			if has_shield:
				_attach_shield()
				guard_clip = GUARD
			var shield_grip: Basis = (_idle_global[rig["hand.L"]] as Transform3D).basis.inverse() * _shield_rest
			rest_pose = SwordGait.install_armed(player, skeleton, grip.basis, shield_grip, float(model.get_meta("sword_walk_swing", 1.0)), model.get_meta("sword_walk_wrist", Vector3.ZERO), has_shield)
			if not rest_pose.is_empty():
				idle_clip = SwordGait.STANCE_CLIP
				walk_clip = SwordGait.ARMED_WALK
				run_clip = SwordGait.ARMED_RUN
	if has_shield:
		_add_slashes(model, player, SLASH_FX.merged({SKILL: _skill_trails()}), SWORD_FX.merged({SKILL: {"impact": SKILL_IMPACT}}))
	else:
		_add_slashes(model, player, SLASH_FX, SWORD_FX)
	library.add_animation("slash", _make_clip(path, "横薙ぎ", SLASH_KEYS))
	library.add_animation("overhead", _make_clip(path, "上段斬り", OVERHEAD_KEYS))
	if has_shield:
		library.add_animation("guard", _make_clip(path, "防御", GUARD_KEYS))
		library.add_animation("skill", _make_clip(path, "蒼炎三段", _skill_keys()))
		skill_clip = SKILL
		var skill_fx := SkillFx.new()
		skill_fx.name = "SwordSkillFx"
		skill_fx.setup(player, skeleton, SKILL)
		model.add_child(skill_fx)
	player.add_animation_library("sword", library)
	return true

## The loadout's own stance, walk and run (see SwordGait.install_loadout) in place of the Body's; its first pose is the
## rest pose the weapon clips start from and end in ("ready" keys included, so the grip modifier holds no ready stance).
## Leaves the Body's clips and the ready stance when the Body cannot take it. Call before making the clips.
func _install_gait(player: AnimationPlayer, spec: Dictionary, grips: Dictionary) -> void:
	rest_pose = SwordGait.install_loadout(player, skeleton, spec, grips)
	if rest_pose.is_empty(): return
	ready_stance = {}
	idle_clip = spec.library + "/idle"
	walk_clip = spec.library + "/walk"
	run_clip = spec.library + "/run"

## Attack clips' slash effects, placed in skeleton space (the frame the clip keys use), with their hit-stops.
func _add_slashes(model: Node3D, player: AnimationPlayer, profiles: Dictionary, clip_impacts: Dictionary) -> void:
	impacts = clip_impacts
	var fx := SlashPlayer.new()
	fx.name = "SwordSlashFx"
	fx.setup(player, skeleton, profiles, clip_impacts)
	model.add_child(fx)

func _attach_sword() -> void:
	socket = BoneAttachment3D.new()
	socket.name = "SwordHandSocket"
	socket.bone_name = rig["hand.R"]
	skeleton.add_child(socket)
	grip = Node3D.new()
	grip.name = "SwordGrip"
	# The handle runs through the fist itself; the Tripo hand meshes often sit off the bone's axis.
	grip.position = _fist_center("R")
	var hand: Transform3D = _idle_global[rig["hand.R"]]
	_rest_blade = SWORD_REST_BLADE
	if not _bind_blade.is_zero_approx():
		# The model's own grip: the bind-pose direction carried into the idle pose; the clips then turn the hand
		# from where that grip leaves the blade.
		var hand_index := skeleton.find_bone(rig["hand.R"])
		var local := skeleton.get_bone_global_rest(hand_index).basis.orthonormalized().inverse() * _bind_blade
		_rest_blade = hand.basis.orthonormalized() * local.normalized()
	var blade := _rest_blade.normalized()
	# Edges (the guard, along X) line up with the knuckles: the hand's finger axis, square to the blade.
	var fingers := hand.basis.y.normalized()
	fingers = (fingers - blade * blade.dot(fingers)).normalized()
	grip.basis = hand.basis.inverse() * Basis(fingers, blade, fingers.cross(blade))
	socket.add_child(grip)
	var sword := SWORD.instantiate() as Node3D
	_apply_character_toon(sword)
	sword.name = "EquippedSword"
	# Flip the tip-down source blade to +Y about X (keeps the guard along X) and put its handle at the origin.
	sword.basis = Basis(Vector3.RIGHT, PI).scaled(Vector3.ONE * SWORD_SCALE)
	sword.position = -(sword.basis * GRIP)
	grip.add_child(sword)

## Next horizontal slash; alternates right and left hands when the loadout has two.
func next_slash_clip() -> String:
	if alt_slash_clip.is_empty(): return slash_clip
	_alt_next = not _alt_next
	return slash_clip if _alt_next else alt_slash_clip

## Contact moment of an attack clip in seconds, or -1 when the clip has none.
func impact_time(clip: String) -> float:
	return float((impacts.get(clip, {}) as Dictionary).get("impact", -1.0))

## True when the clip freezes only on a connecting blow instead of a hit-stop on every swing.
func slows_on_hit(clip: String) -> bool:
	return bool((impacts.get(clip, {}) as Dictionary).get("hit_slow", false))

## Seconds a connecting blow of the clip freezes (its "hit_hold"), or fallback.
func hit_hold(clip: String, fallback: float) -> float:
	return float((impacts.get(clip, {}) as Dictionary).get("hit_hold", fallback))

## On-screen turn of the clip's hit effect in degrees (its "hit_tilt"), or fallback.
func hit_tilt(clip: String, fallback: float) -> float:
	return float((impacts.get(clip, {}) as Dictionary).get("hit_tilt", fallback))

## Size of the clip's hit effect (its "hit_scale", 1 by default).
func hit_scale(clip: String) -> float:
	return float((impacts.get(clip, {}) as Dictionary).get("hit_scale", 1.0))

## Seconds the clip's blow leaves its target stunned (its "stun"), 0 for most.
func stun_time(clip: String) -> float:
	return float((impacts.get(clip, {}) as Dictionary).get("stun", 0.0))

## Whether the weapon strikes from afar, or one of its clips does (the bayonet's stab does not).
func is_ranged(clip := "") -> bool:
	return (bow_model != null or shoots) and not bool((impacts.get(clip, {}) as Dictionary).get("melee", false))

func is_attack_clip(clip: String) -> bool:
	return not clip.is_empty() and (clip in [slash_clip, alt_slash_clip, overhead_clip, skill_clip] or clip in more_clips.values())

## The clip an attack field names (CharacterMotion.ATTACKS), "" when the loadout has none.
func clip_for(field: String) -> String:
	var clip: Variant = get(field)
	return clip if clip is String else str(more_clips.get(field, ""))

func _attach_daggers() -> void:
	for side in ["R", "L"]:
		var hand_socket := BoneAttachment3D.new()
		hand_socket.name = "DaggerHandSocket" + side
		hand_socket.bone_name = rig["hand." + side]
		skeleton.add_child(hand_socket)
		var hand_grip := Node3D.new()
		hand_grip.name = "DaggerGrip" + side
		hand_grip.position = Vector3(0, rig["palm"], 0)
		var hand: Transform3D = _idle_global[rig["hand." + side]]
		hand_grip.basis = hand.basis.inverse() * Basis(Quaternion(Vector3.UP, _ready_blade(side)))
		hand_socket.add_child(hand_grip)
		# Hand frame for the ready stance's hold: the blade exactly as gripped, fingers as close to the bone axis as allows.
		var local_blade := (hand.basis.orthonormalized().inverse() * _ready_blade(side)).normalized()
		var local_fingers := (Vector3.UP - local_blade * local_blade.dot(Vector3.UP)).normalized()
		_hand_frame[side] = Basis(local_fingers, local_blade, local_fingers.cross(local_blade)).inverse()
		var dagger := DAGGER.instantiate() as Node3D
		_apply_character_toon(dagger)
		dagger.name = "EquippedDagger" + side
		# Same flip as the one-handed sword: tip up along +Y, handle at the grip.
		dagger.basis = Basis(Vector3.RIGHT, PI).scaled(Vector3.ONE * DG_SCALE)
		dagger.position = -(dagger.basis * DG_GRIP)
		hand_grip.add_child(dagger)
		if side == "R":
			socket = hand_socket
			grip = hand_grip
		else:
			off_grip = hand_grip

## Idle blade direction per hand; the left hand mirrors the right across the character's X axis.
func _ready_blade(side: String) -> Vector3:
	return (_rest_blade * (Vector3(-1, 1, 1) if side == "L" else Vector3.ONE)).normalized()

## Center of the fist mesh (the hand and its fingers) in the hand bone's frame; the palm on the bone axis without skin data.
func _fist_center(side: String) -> Vector3:
	var hand := skeleton.find_bone(rig["hand." + side])
	var bones := [hand]
	var index := 0
	while index < bones.size():
		bones.append_array(skeleton.get_bone_children(bones[index]))
		index += 1
	var vertices := _part_vertices(hand, bones)
	if vertices.is_empty(): return Vector3(0, rig["palm"], 0)
	var sum := Vector3.ZERO
	for vertex in vertices:
		sum += vertex
	return sum / vertices.size()

## Mesh vertices weighted more than FIST_WEIGHT to the given bones, in the frame bone's bind frame; empty without skin data.
func _part_vertices(frame: int, bones: Array) -> PackedVector3Array:
	var result := PackedVector3Array()
	for node in skeleton.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		var skin := mesh.skin
		if skin == null or mesh.mesh == null: continue
		# Per bind: whether it moves with the part, and the frame bind that brings bind-pose vertices into the frame.
		var in_part: Array[bool] = []
		var to_frame := Transform3D()
		var has_frame := false
		for bind in skin.get_bind_count():
			var bone := skin.get_bind_bone(bind)
			if bone < 0: bone = skeleton.find_bone(skin.get_bind_name(bind))
			in_part.append(bone in bones)
			if bone == frame:
				to_frame = skin.get_bind_pose(bind)
				has_frame = true
		if not has_frame: continue
		for surface in mesh.mesh.get_surface_count():
			var arrays := mesh.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			if arrays[Mesh.ARRAY_BONES] == null or vertices.is_empty(): continue
			var vertex_bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			@warning_ignore("integer_division")
			var per := vertex_bones.size() / vertices.size()
			for vertex in vertices.size():
				var weight := 0.0
				for slot in per:
					var bind := vertex_bones[vertex * per + slot]
					if bind < in_part.size() and in_part[bind]: weight += weights[vertex * per + slot]
				if weight > FIST_WEIGHT:
					result.append(to_frame * vertices[vertex])
	return result

## Mirror one-handed keys onto the other side: the left arm swings as the right did, and the body turns the other way.
func _mirror_keys(keys: Array) -> Array:
	var flip := Vector3(-1, 1, 1)
	var result: Array = []
	for key: Dictionary in keys:
		var mirrored := {"t": key.t}
		if key.has("blade"):
			var off: Array = key.get("off", [Vector3(.65,-.55,.25), Vector3(-.2,.3,.8)])
			mirrored["arm"] = [off[0] * flip, off[1] * flip]
			mirrored["off"] = [key.arm[0] * flip, key.arm[1] * flip]
			mirrored["blade_l"] = key.blade * flip
			mirrored["pitch"] = key.get("pitch", 0.0)
			mirrored["yaw"] = -key.get("yaw", 0.0)
			mirrored["hip_yaw"] = -key.get("hip_yaw", 0.0)
			mirrored["hip"] = key.get("hip", Vector3.ZERO) * flip
			# Feet swap too: the left foot lunges and the right one braces.
			mirrored["step"] = key.get("back", Vector3.ZERO) * flip
			mirrored["back"] = key.get("step", Vector3.ZERO) * flip
		result.append(mirrored)
	return result

## Same motion in both arms at once: the left arm and blade mirror the right.
func _both(keys: Array) -> Array:
	var flip := Vector3(-1, 1, 1)
	var result: Array = []
	for key: Dictionary in keys:
		var both := key.duplicate()
		if key.has("blade"):
			both["off"] = [key.arm[0] * flip, key.arm[1] * flip]
			both["blade_l"] = key.blade * flip
		result.append(both)
	return result

## The character edit's staff: a model that carries the edit's weapon layer (the edit preview) equips its own, any
## other mixamo rig gets one fitted to its size. Its clips play from this AnimationPlayer like the others.
func _attach_staff(model: Node3D, player: AnimationPlayer) -> void:
	var own: Variant = model.get("arsenal")
	if own is StaffArsenal:
		staff_caster = own
	else:
		staff_caster = StaffArsenal.new()
		staff_caster.name = "StaffCaster"
		skeleton.add_child(staff_caster)
		staff_caster.setup(player, String(model.get_meta("body_id", "")).contains("_female_"), true)
	# The owner (ExplorerActor, the edit screen) plays what comes after an attack.
	staff_caster.auto_return = false
	staff_caster.equip("staff")
	grip = staff_caster.props[0]
	grip.name = "EquippedStaff"
	slash_clip = ST_CAST
	overhead_clip = ST_RIPPLE
	guard_clip = ""
	impacts = {}
	for index in 2:
		impacts[[ST_CAST, ST_RIPPLE][index]] = ST_HIT.merged({"impact": StaffClips.CONTACT["staff"][index]})

func _attach_greatsword(axe := false) -> void:
	two_handed = true
	_set_thumb_frames()
	socket = BoneAttachment3D.new()
	socket.name = "GreatswordHandSocket"
	socket.bone_name = rig["hand.R"]
	skeleton.add_child(socket)
	grip = Node3D.new()
	grip.name = "GreatswordGrip"
	grip.position = Vector3(0, rig["palm"], 0)
	# Blade along the thumb axis, edges along the fingers.
	grip.basis = (_hand_frame["R"] as Basis).inverse()
	socket.add_child(grip)
	var sword := (GREATAXE if axe else GREATSWORD).instantiate() as Node3D
	_apply_character_toon(sword)
	sword.name = "EquippedGreataxe" if axe else "EquippedGreatsword"
	# Same flip as the one-handed sword: tip up along +Y, handle at the grip. The axe already stands head-up.
	sword.basis = (Basis.IDENTITY if axe else Basis(Vector3.RIGHT, PI)).scaled(Vector3.ONE * (GA_SCALE if axe else GS_SCALE))
	sword.position = -(sword.basis * (GA_GRIP if axe else GS_GRIP))
	grip.add_child(sword)

func _attach_katana() -> void:
	two_handed = true
	_set_thumb_frames()
	socket = BoneAttachment3D.new()
	socket.name = "KatanaHandSocket"
	socket.bone_name = rig["hand.R"]
	skeleton.add_child(socket)
	grip = Node3D.new()
	grip.name = "KatanaGrip"
	grip.position = Vector3(0, rig["palm"], 0)
	# Blade along the thumb axis, edges along the fingers.
	grip.basis = (_hand_frame["R"] as Basis).inverse()
	socket.add_child(grip)
	# Tip up along +Y with the edges turned from Z onto X (the fingers), handle at the grip.
	var blade_basis := (Basis(Vector3.RIGHT, PI) * Basis(Vector3.UP, PI / 2)).scaled(Vector3.ONE * KT_SCALE)
	var katana := _katana_part(KATANA, "EquippedKatana", blade_basis, KT_GRIP)
	grip.add_child(katana)
	# The sheath hangs from the pelvis; pulled in, it lies where the hilt key holds the drawn katana.
	sheath_bone = legs.hips if not legs.is_empty() else rig["spine"]
	var hip_socket := BoneAttachment3D.new()
	hip_socket.name = "KatanaHipSocket"
	hip_socket.bone_name = sheath_bone
	skeleton.add_child(hip_socket)
	var pose := _pose(KT_HILT)
	var hand := _global(pose, skeleton.find_bone(rig["hand.R"])) * grip.transform
	sheath = Node3D.new()
	sheath.name = "KatanaSheath"
	_sheath_drawn = _global(pose, skeleton.find_bone(sheath_bone)).affine_inverse() * hand
	# Worn: the same scabbard turned level along character back (the least turn, so it keeps its roll) and moved out.
	var hips := _global(_idle, skeleton.find_bone(sheath_bone))
	var worn := hips * _sheath_drawn
	worn.basis = Basis(Quaternion(worn.basis.y.normalized(), Vector3.FORWARD)) * worn.basis
	worn.origin = hips.origin + KT_SHEATH_REST * leg_length
	_sheath_rest = hips.affine_inverse() * worn
	sheath.transform = _sheath_rest
	hip_socket.add_child(sheath)
	sheathed = _katana_part(KATANA_SHEATHED, "SheathedKatana", blade_basis, KT_GRIP - KT_SHEATH_DROP)
	sheath.add_child(sheathed)
	var scabbard := _katana_part(KATANA_SCABBARD, "EmptyScabbard", blade_basis, KT_GRIP - KT_SHEATH_DROP)
	sheath.add_child(scabbard)
	drawn = [katana, scabbard]
	update_sheath("", 0.0)

func _katana_part(scene: PackedScene, part_name: String, part_basis: Basis, handle: Vector3) -> Node3D:
	var part := scene.instantiate() as Node3D
	_apply_character_toon(part)
	part.name = part_name
	part.basis = part_basis
	part.position = -(part_basis * handle)
	return part

## Katana in the scabbard except between the hilt keys of its clips; run each frame by the grip modifier.
func update_sheath(clip: String, time: float) -> void:
	if sheathed == null: return
	var window: Vector2 = KT_DRAWN.get(clip, Vector2(INF, INF))
	var out := time >= window.x and time < window.y
	sheathed.visible = not out
	for part in drawn:
		part.visible = out

## Each hand holds a handle across its palm: fingers perpendicular to the handle, thumb along it.
## The thumb side comes from the idle hand (mirrored for the left), so each rig keeps its natural roll.
func _set_thumb_frames() -> void:
	for side in ["R", "L"]:
		var hand: Basis = (_idle_global[rig["hand." + side]] as Transform3D).basis.orthonormalized()
		var thumb := READY_BLADE * (Vector3(-1, 1, 1) if side == "L" else Vector3.ONE)
		thumb = (thumb - hand.y * hand.y.dot(thumb)).normalized()
		var local_thumb := hand.inverse() * thumb
		_hand_frame[side] = Basis(Vector3.UP, local_thumb, Vector3.UP.cross(local_thumb)).inverse()

func _attach_bow() -> void:
	_set_thumb_frames()
	var bow_socket := BoneAttachment3D.new()
	bow_socket.name = "BowHandSocket"
	bow_socket.bone_name = rig["hand.L"]
	skeleton.add_child(bow_socket)
	grip = Node3D.new()
	grip.name = "BowGrip"
	grip.position = Vector3(0, rig["palm"], 0)
	# Upper limb along the thumb axis, fingers wrapped across the grip.
	grip.basis = (_hand_frame["L"] as Basis).inverse()
	bow_socket.add_child(grip)
	bow_model = BOW.instantiate() as Node3D
	_apply_character_toon(bow_model)
	bow_model.name = "EquippedBow"
	# Half-turned about the limbs so the string side faces back along the fingers, toward the archer.
	bow_model.basis = Basis(Vector3.UP, PI).scaled(Vector3.ONE * BOW_SCALE)
	bow_model.position = -(bow_model.basis * BOW_GRIP)
	grip.add_child(bow_model)
	socket = BoneAttachment3D.new()
	socket.name = "BowDrawSocket"
	socket.bone_name = rig["hand.R"]
	skeleton.add_child(socket)
	nock = Node3D.new()
	nock.name = "BowNock"
	nock.position = Vector3(0, rig["palm"], 0)
	socket.add_child(nock)

## A new arrow for the bow effect: nock at the pivot, head along +Y, at the character's scale before display scaling.
func _make_arrow() -> Node3D:
	var pivot := Node3D.new()
	var arrow := ARROW.instantiate() as Node3D
	_apply_character_toon(arrow)
	arrow.scale = Vector3.ONE * ARROW_SCALE
	pivot.add_child(arrow)
	return pivot

func _attach_shield() -> void:
	var shield_socket := BoneAttachment3D.new()
	shield_socket.name = "ShieldLeftWristSocket"
	shield_socket.bone_name = rig["hand.L"]
	skeleton.add_child(shield_socket)
	var shield_grip := Node3D.new()
	shield_grip.name = "ShieldGrip"
	var forearm: Transform3D = _idle_global[rig["forearm.L"]]
	var hand: Transform3D = _idle_global[rig["hand.L"]]
	# The hand bone starts at the wrist. Keep the shield mostly upright, leaning only slightly with the hanging forearm.
	var up := (Vector3.UP * 2.0 + (forearm.origin - hand.origin).normalized()).normalized()
	var face := (SHIELD_FACE - up * up.dot(SHIELD_FACE)).normalized()
	_shield_rest = Basis(up.cross(face), up, face)
	shield_grip.basis = hand.basis.inverse() * _shield_rest
	shield_socket.add_child(shield_grip)
	var shield := SHIELD.instantiate() as Node3D
	_apply_character_toon(shield)
	shield.name = "EquippedShield"
	shield.scale = Vector3.ONE * SHIELD_SCALE
	shield.position = Vector3(0, 0, SHIELD_WRIST_CLEARANCE) - SHIELD_GRIP * SHIELD_SCALE
	shield_grip.add_child(shield)

## A frame on the back surface at chest height with character axes, leaning back along it, hung from the chest (the
## bone the shoulders hang from), so placements in it do not depend on the rig's bone axes. Its -Z points out of the back.
func _back_frame() -> Node3D:
	var chest := skeleton.get_bone_parent(skeleton.get_bone_parent(skeleton.find_bone(rig["upper_arm.R"])))
	var back_socket := BoneAttachment3D.new()
	back_socket.name = "BackSocket"
	back_socket.bone_name = skeleton.get_bone_name(chest)
	skeleton.add_child(back_socket)
	var chest_pose: Transform3D = _idle_global[back_socket.bone_name]
	var back := _back_line(chest)
	var frame := Node3D.new()
	frame.name = "BackFrame"
	frame.transform = chest_pose.affine_inverse() * Transform3D(Basis(Vector3.RIGHT, atan(back.y)), Vector3(0, chest_pose.origin.y, back.x))
	back_socket.add_child(frame)
	return frame

## A sheathed weapon: the source scene flipped and scaled as in hand (weapon_basis), its handle point (handle, source
## units) at the holder's origin with the tip along the holder's +Y.
func _worn(scene: PackedScene, part_name: String, holder: Node3D, weapon_basis: Basis, handle: Vector3) -> Node3D:
	var weapon := scene.instantiate() as Node3D
	_apply_character_toon(weapon)
	weapon.name = part_name
	weapon.basis = weapon_basis
	weapon.position = -(weapon_basis * handle)
	holder.add_child(weapon)
	return weapon

## Sheathed greatsword (or greataxe) across the back (see GS_BACK_*, GA_BACK_*), the flat of the blade against it.
func _stow_greatsword(axe: bool) -> void:
	stowed = true
	var frame := _back_frame()
	var out := Vector3.FORWARD
	var tip := (GA_BACK_TIP if axe else GS_BACK_TIP).normalized()
	var holder := Node3D.new()
	holder.name = "BackGreatswordGrip"
	holder.transform = Transform3D(Basis(tip.cross(out), tip, out), GA_BACK_GRIP if axe else GS_BACK_GRIP)
	frame.add_child(holder)
	# Same flip and scale as in hand (_attach_greatsword); the axe already stands head-up.
	var weapon_basis := (Basis.IDENTITY if axe else Basis(Vector3.RIGHT, PI)).scaled(Vector3.ONE * (GA_SCALE if axe else GS_SCALE))
	_worn(GREATAXE if axe else GREATSWORD, "SheathedGreataxe" if axe else "SheathedGreatsword", holder, weapon_basis, GA_GRIP if axe else GS_GRIP)

## Sheathed daggers crossed at the small of the back (see DG_BACK_*), hung from the pelvis, the flats against the back.
func _stow_daggers() -> void:
	stowed = true
	var hip_bone: String = legs.hips if not legs.is_empty() else rig["spine"]
	var hip_socket := BoneAttachment3D.new()
	hip_socket.name = "HipSocket"
	hip_socket.bone_name = hip_bone
	skeleton.add_child(hip_socket)
	var hips: Transform3D = _idle_global[hip_bone]
	var chest := skeleton.get_bone_parent(skeleton.get_bone_parent(skeleton.find_bone(rig["upper_arm.R"])))
	var chest_y := (_idle_global[skeleton.get_bone_name(chest)] as Transform3D).origin.y
	var back := _back_line(chest)
	var out := Vector3.FORWARD
	for side in ["R", "L"]:
		var at: Vector3 = hips.origin + (DG_BACK_GRIP[side] as Vector3) * leg_length
		# Out behind the back surface, extended down from the chest along its lean.
		at.z = back.x + back.y * (at.y - chest_y) - (DG_BACK_GRIP[side] as Vector3).z * leg_length
		var tip: Vector3 = (DG_BACK_TIP[side] as Vector3).normalized()
		var holder := Node3D.new()
		holder.name = "BackDaggerGrip" + side
		# Leaning back along the surface like the back frame, so the flats lie on it.
		var lean := Basis(Vector3.RIGHT, atan(back.y))
		holder.transform = hips.affine_inverse() * Transform3D(lean * Basis(tip.cross(out), tip, out), at)
		hip_socket.add_child(holder)
		_worn(DAGGER, "SheathedDagger" + side, holder, Basis(Vector3.RIGHT, PI).scaled(Vector3.ONE * DG_SCALE), DG_GRIP)

## Sheathed shield on the back (see BACK_*), hung from the chest, and sword at the left hip (see HIP_SWORD_*).
func _stow_on_back() -> void:
	stowed = true
	if loadout != "sword_only":
		_stow_shield()
	_stow_sword()


func _stow_shield() -> void:
	# The BACK_* offsets are in the back frame.
	var frame := _back_frame()
	var out := Vector3.FORWARD
	var shield_grip := Node3D.new()
	shield_grip.name = "BackShieldGrip"
	var lean := Basis(Vector3.RIGHT, deg_to_rad(-BACK_SHIELD_TILT))
	var up := lean * Vector3.UP
	var face := lean * out
	shield_grip.transform = Transform3D(Basis(up.cross(face), up, face), out * BACK_SHIELD_OUT + Vector3.DOWN * BACK_SHIELD_DROP)
	frame.add_child(shield_grip)
	var shield := SHIELD.instantiate() as Node3D
	_apply_character_toon(shield)
	shield.name = "SheathedShield"
	shield.scale = Vector3.ONE * SHIELD_SCALE
	shield.position = -SHIELD_GRIP * SHIELD_SCALE
	shield_grip.add_child(shield)


func _stow_sword() -> void:
	# The sword hangs from the pelvis so it follows the hips rather than the chest.
	var hip_bone: String = legs.hips if not legs.is_empty() else rig["spine"]
	var hip_socket := BoneAttachment3D.new()
	hip_socket.name = "HipSocket"
	hip_socket.bone_name = hip_bone
	skeleton.add_child(hip_socket)
	var hips: Transform3D = _idle_global[hip_bone]
	var sword_grip := Node3D.new()
	sword_grip.name = "HipSwordGrip"
	var tip := HIP_SWORD_TIP.normalized()
	# Flat of the blade against the hip (facing out to the left), the guard across the facing direction.
	var side := (Vector3.RIGHT - tip * tip.dot(Vector3.RIGHT)).normalized()
	var at := hips.origin + HIP_SWORD_GRIP * leg_length
	at.x = _body_left(hips.origin.x, at.y) + HIP_SWORD_GRIP.x * leg_length
	var worn := Transform3D(Basis(tip.cross(side), tip, side), at)
	sword_grip.transform = hips.affine_inverse() * worn
	hip_socket.add_child(sword_grip)
	var sword := SWORD.instantiate() as Node3D
	_apply_character_toon(sword)
	sword.name = "SheathedSword"
	# Same flip as in hand: tip along +Y, handle at the grip.
	sword.basis = Basis(Vector3.RIGHT, PI).scaled(Vector3.ONE * SWORD_SCALE)
	sword.position = -(sword.basis * GRIP)
	sword_grip.add_child(sword)

## The body's leftmost X (character space, idle pose) within a band around the given height, arms left out (they hang
## free of the hip); without skin data, a fallback from the left thigh.
func _body_left(center_x: float, height: float) -> float:
	var arms: Array[int] = [skeleton.find_bone(rig["upper_arm.L"]), skeleton.find_bone(rig["upper_arm.R"])]
	var body := []
	for bone in skeleton.get_bone_count():
		var up := bone
		while up >= 0 and up not in arms: up = skeleton.get_bone_parent(up)
		if up < 0: body.append(bone)
	var frame := skeleton.find_bone(legs.hips if not legs.is_empty() else rig["spine"])
	var frame_pose: Transform3D = _idle_global[skeleton.get_bone_name(frame)]
	var left := -INF
	for vertex in _part_vertices(frame, body):
		var point := frame_pose * vertex
		if absf(point.y - height) < BACK_BAND * 2.0: left = maxf(left, point.x)
	if left == -INF:
		var thigh: Vector3 = (_idle_global[legs["thigh.L"]] as Transform3D).origin if not legs.is_empty() else Vector3(center_x, 0, 0)
		return thigh.x + 0.25 * leg_length
	return left

## The back surface down the middle of the torso in the idle pose, as a line in character space: x is its Z at chest
## height, y how much Z grows per unit of height (positive where clothing flares out below). Fitted through the
## rearmost torso mesh point in each BACK_BAND of height, up to the chest.
func _back_line(chest: int) -> Vector2:
	var chest_pose: Transform3D = _idle_global[skeleton.get_bone_name(chest)]
	# The spine from the chest down to the pelvis.
	var spine := []
	var bone := chest
	while bone >= 0:
		spine.append(bone)
		bone = skeleton.get_bone_parent(bone)
	var half_width := absf((_idle_global[rig["upper_arm.R"]] as Transform3D).origin.x - chest_pose.origin.x) * 0.5
	var rearmost: Dictionary = {}
	for vertex in _part_vertices(chest, spine):
		var point := chest_pose * vertex
		if absf(point.x - chest_pose.origin.x) > half_width or point.y > chest_pose.origin.y + BACK_BAND: continue
		var band := floori((point.y - chest_pose.origin.y) / BACK_BAND)
		if not rearmost.has(band) or point.z < (rearmost[band] as Vector3).z: rearmost[band] = point
	if rearmost.size() < 2:
		return Vector2(chest_pose.origin.z - 0.1 * leg_length, 0.0)
	# Least squares Z = depth + slope * (Y - chest height).
	var n := float(rearmost.size())
	var sy := 0.0
	var sz := 0.0
	var syy := 0.0
	var syz := 0.0
	for point: Vector3 in rearmost.values():
		var y := point.y - chest_pose.origin.y
		sy += y
		sz += point.z
		syy += y * y
		syz += y * point.z
	var slope := clampf((n * syz - sy * sz) / maxf(n * syy - sy * sy, 1e-6), 0.0, tan(deg_to_rad(BACK_MAX_LEAN)))
	return Vector2((sz - slope * sy) / n, slope)

## Weapons use the characters' toon shading so they keep the same brightness at night instead of going black.
## Only instance-level overrides are set; the imported weapon resources are left untouched.
## A model whose own materials take the scene's lights (the "weapon_lit" meta) keeps the weapons' imported, lit
## materials to match. A "night_shade" model's weapons get their own toon that darkens with the night.
func _apply_character_toon(root: Node3D) -> void:
	if _weapon_lit: return
	apply_weapon_toon(root, _night_shade)

## painted: only the shading painted into the texture, no light bands or received shadows. On the small bumps of a Tripo
## model the hard bands break into ragged patches.
static func apply_weapon_toon(root: Node3D, night_shade: bool, painted := false) -> void:
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.mesh == null: continue
		for surface in mesh.mesh.get_surface_count():
			var source := mesh.get_active_material(surface) as BaseMaterial3D
			if source == null or source.albedo_texture == null: continue
			var key := [source.albedo_texture, night_shade, painted]
			if not _toon_materials.has(key):
				var toon := ShaderMaterial.new()
				toon.shader = CHARACTER_TOON
				toon.set_shader_parameter("base_color_texture", source.albedo_texture)
				toon.set_shader_parameter("night_amount", 1.0 if night_shade else 0.0)
				if painted: toon.set_shader_parameter("shade_strength", 0.0)
				_toon_materials[key] = toon
			mesh.set_surface_override_material(surface, _toon_materials[key])

func _make_clip(path: NodePath, title: String, keys: Array) -> Animation:
	var animation := Animation.new()
	animation.resource_name = title
	animation.length = keys[-1].t
	animation.loop_mode = Animation.LOOP_NONE
	var tracks: Dictionary = {}
	for index in skeleton.get_bone_count():
		var bone := skeleton.get_bone_name(index)
		var rotation_track := animation.add_track(Animation.TYPE_ROTATION_3D)
		animation.track_set_path(rotation_track, NodePath(str(path) + ":" + bone))
		var position_track := animation.add_track(Animation.TYPE_POSITION_3D)
		animation.track_set_path(position_track, NodePath(str(path) + ":" + bone))
		tracks[bone] = [rotation_track, position_track]
	for key: Dictionary in keys:
		var pose := _pose(key)
		if key.has("spin"): _spin_pose(pose, key.spin)
		for bone: String in tracks:
			var transform: Transform3D = pose[bone]
			animation.rotation_track_insert_key(tracks[bone][0], key.t, transform.basis.get_rotation_quaternion())
			animation.position_track_insert_key(tracks[bone][1], key.t, transform.origin)
	return animation

## Turns the whole pose about the pelvis by degrees (feet included), for spins past what the torso twist allows.
func _spin_pose(pose: Dictionary, degrees: float) -> void:
	var pivot: Vector3 = (_idle_global[legs.hips] as Transform3D).origin if not legs.is_empty() else Vector3.ZERO
	pivot.y = 0.0
	var turn := Basis(Vector3.UP, deg_to_rad(degrees))
	var around := Transform3D(turn, pivot - turn * pivot)
	for index in skeleton.get_bone_count():
		if skeleton.get_bone_parent(index) < 0:
			var bone := skeleton.get_bone_name(index)
			pose[bone] = around * (pose[bone] as Transform3D)

## The skill: two spinning cuts and a low wide spin, a dash into an overhead crescent cut with a deep lunge,
## then a leaping spin that plunges the blade into the ground. "spin" turns the whole body (see _spin_pose).
func _skill_keys() -> Array:
	var keys: Array = [{"t": 0.0}]
	var windup := {"yaw": -45.0, "pitch": 10.0, "hip_yaw": -20.0, "hip": Vector3(0,-.16,-.02), "step": Vector3(-.06,0,.18), "back": Vector3(.04,0,-.14),
		"arm": [Vector3(-.7,.2,-.6), Vector3(-.3,.1,-.95)], "blade": Vector3(.2,.05,-1), "off": [Vector3(.6,-.4,.6), Vector3(.3,-.2,.9)]}
	# Blade held level out to the right and a little forward, so it leads the turn; off arm out the other way.
	var cut := {"yaw": 10.0, "pitch": 12.0, "hip": Vector3(0,-.2,0), "stance": .1, "step": Vector3(-.04,0,.1), "back": Vector3(.04,0,-.1), "look": 0.0,
		"arm": [Vector3(-.9,.1,.35), Vector3(-.85,.05,.5)], "blade": Vector3(-.9,.05,.45), "off": [Vector3(.8,-.3,-.4), Vector3(.6,-.4,-.6)]}
	var low_cut := cut.merged({"pitch": 20.0, "hip": Vector3(0,-.3,0), "stance": .14,
		"arm": [Vector3(-.9,-.15,.35), Vector3(-.85,-.3,.45)], "blade": Vector3(-.85,-.3,.45)}, true)
	keys.append(windup.merged({"t": 0.08}))
	_add_spin(keys, cut, 0.12, 0.72, 720.0)
	keys.append(windup.merged({"t": 0.84, "yaw": -50.0, "hip": Vector3(0,-.24,-.02),
		"arm": [Vector3(-.7,0,-.6), Vector3(-.3,-.2,-.95)], "blade": Vector3(.2,-.25,-1)}, true))
	_add_spin(keys, low_cut, 0.92, 1.22, 360.0)
	keys.append({"t": 1.34, "yaw": 10.0, "hip": Vector3(0,-.12,0), "step": Vector3(-.04,0,.1), "back": Vector3(.04,0,-.1),
		"arm": [Vector3(-.5,-.4,.6), Vector3(-.2,-.3,.95)], "blade": Vector3(-.2,.1,1)})
	# Overhead crescent: the sword cut's windup with a deeper lunge into the impact.
	var raised_off := [Vector3(.5,.1,.3), Vector3(.25,.6,.45)]
	keys.append({"t": 1.5, "yaw": -14.0, "pitch": -16.0, "hip_yaw": -8.0, "hip": Vector3(0,.02,-.04), "back": Vector3(0,0,-.04),
		"arm": [Vector3(-.3,.95,-.05), Vector3(.1,.8,-.55)], "blade": Vector3(0,.15,-1), "off": raised_off})
	keys.append({"t": 1.68, "yaw": -10.0, "pitch": -22.0, "hip_yaw": -6.0, "hip": Vector3(0,.05,-.02), "back": Vector3(0,.04,-.06), "step": Vector3(0,.06,.04),
		"arm": [Vector3(-.3,.95,-.15), Vector3(.12,.7,-.7)], "blade": Vector3(0,-.25,-1), "off": raised_off})
	keys.append({"t": 1.77, "yaw": -6.0, "pitch": -8.0, "hip_yaw": -3.0, "hip": Vector3(-.01,-.02,.08), "step": Vector3(-.02,.06,.25), "back": Vector3(0,0,-.1),
		"arm": [Vector3(-.3,.95,.2), Vector3(.12,.85,.3)], "blade": Vector3(0,.95,-.3), "off": [Vector3(.5,.05,.4), Vector3(.25,.4,.6)]})
	keys.append({"t": 1.81, "yaw": -2.0, "pitch": 6.0, "hip": Vector3(-.02,-.12,.2), "step": Vector3(-.05,.03,.45), "back": Vector3(0,0,-.18),
		"arm": [Vector3(-.3,.55,.8), Vector3(.12,.45,1)], "blade": Vector3(0,1,.35), "off": [Vector3(.45,-.35,.45), Vector3(.25,-.15,.8)]})
	var lunge := {"yaw": 6.0, "pitch": 26.0, "hip_yaw": 4.0, "hip": Vector3(-.03,-.32,.3), "step": Vector3(-.06,0,.6), "back": Vector3(0,0,-.28),
		"arm": [Vector3(-.25,-.35,1), Vector3(.1,-.45,1)], "blade": Vector3(0,-.9,.55), "off": [Vector3(.35,-.9,-.15), Vector3(.25,-.85,-.05)]}
	keys.append(lunge.merged({"t": SKILL_IMPACT}))
	keys.append(lunge.merged({"t": 2.12, "pitch": 24.0, "blade": Vector3(.05,-.95,.5)}, true))
	keys.append({"t": 2.4, "yaw": 5.0, "pitch": 8.0, "hip": Vector3(-.02,-.12,.1), "step": Vector3(-.03,0,.2), "back": Vector3(0,0,-.1),
		"arm": [Vector3(-.55,-.6,.3), Vector3(-.1,-.6,.55)], "blade": Vector3(.12,-.1,1)})
	# Leap: crouch, spring up spinning with the blade raised, plunge it into the ground on landing.
	keys.append({"t": 2.55, "yaw": -20.0, "pitch": 18.0, "hip": Vector3(0,-.32,0), "step": Vector3(-.04,0,.12), "back": Vector3(.04,0,-.12),
		"arm": [Vector3(-.6,-.3,-.5), Vector3(-.3,-.5,-.8)], "blade": Vector3(.1,-.4,-1), "off": [Vector3(.6,-.5,.3), Vector3(.4,-.4,.6)]})
	var leap := {"pitch": -5.0, "hip": Vector3(0,.55,0), "step": Vector3(-.04,.5,.05), "back": Vector3(.04,.45,-.08), "look": 0.0,
		"arm": [Vector3(-.25,.97,0), Vector3(-.05,1,.1)], "blade": Vector3(0,1,.1), "off": [Vector3(.7,.3,.1), Vector3(.6,.6,.2)]}
	_add_spin(keys, leap, 2.64, 2.9, 360.0)
	var plunge := {"pitch": 30.0, "hip": Vector3(0,-.34,.08), "step": Vector3(-.06,0,.3), "back": Vector3(.04,0,-.25),
		"arm": [Vector3(-.2,-.45,.9), Vector3(0,-.9,.45)], "blade": Vector3(0,-1,.15), "off": [Vector3(.5,-.5,.6), Vector3(.15,-.7,.7)]}
	keys.append(plunge.merged({"t": SkillFx.FINISH}))
	keys.append(plunge.merged({"t": 3.25, "pitch": 26.0, "hip": Vector3(0,-.3,.06)}, true))
	keys.append({"t": 3.55, "yaw": 5.0, "pitch": 8.0, "hip": Vector3(0,-.1,.04), "step": Vector3(-.03,0,.12), "back": Vector3(0,0,-.08),
		"arm": [Vector3(-.55,-.6,.3), Vector3(-.1,-.6,.55)], "blade": Vector3(.12,-.1,1)})
	keys.append({"t": 3.75})
	return keys

## Keys of pose turning a full degrees between start and end, at most 45 degrees apart so each step interpolates the short way.
func _add_spin(keys: Array, pose: Dictionary, start: float, end: float, degrees: float) -> void:
	var steps := ceili(degrees / 45.0)
	for index in steps + 1:
		var along := float(index) / steps
		keys.append(pose.merged({"t": lerpf(start, end, along), "spin": degrees * along}))

## Blue blade trails over the skill's cuts (spins, the crescent and the plunge), in the slash player's format.
func _skill_trails() -> Array:
	var spin := Vector3(0, 180, 0)
	# Arc plane standing along character forward: starts overhead and sweeps forward and down.
	var vertical := Basis(Vector3(0,1,0), Vector3(1,0,0), Vector3(0,0,-1)).get_euler() * 180.0 / PI
	return [
		_skill_trail(0.12, Vector3(0,.45,0), spin, 1.2, 0.7, 340.0, 0.2, 0.15),
		_skill_trail(0.42, Vector3(0,.45,0), spin, 1.2, 0.7, 340.0, 0.2, 0.15),
		_skill_trail(0.96, Vector3(0,.3,0), spin + Vector3(8,0,0), 1.3, 0.75, 340.0, 0.24, 0.18),
		_skill_trail(1.76, Vector3(-.15,.7,.1), vertical, 1.25, 0.75, 200.0, 0.09, 0.25),
		_skill_trail(2.88, Vector3(-.1,.5,.15), vertical, 1.0, 0.6, 140.0, 0.08, 0.2),
	]

func _skill_trail(start: float, offset: Vector3, degrees: Vector3, radius: float, width: float, sweep: float, swing: float, afterglow: float) -> SwordSlashProfile:
	var profile := SwordSlashProfile.new()
	profile.start_time = start
	profile.swing_time = swing
	profile.afterglow_time = afterglow
	profile.offset = offset
	profile.rotation_degrees = degrees
	profile.radius = radius
	profile.width = width
	profile.sweep_degrees = sweep
	profile.core_color = SKILL_TRAIL_COLORS[0]
	profile.glow_color = SKILL_TRAIL_COLORS[1]
	profile.fade_color = SKILL_TRAIL_COLORS[2]
	profile.intensity = 1.8
	return profile

func _pose(key: Dictionary) -> Dictionary:
	# "ready" keys take the equipped loadout's ready stance (the greatsword's for the greatsword clips).
	key = gs_key(key) if not key.get("ready", false) else ready_stance.merged(key)
	var pose := _idle.duplicate()
	if not key.has("blade") and not key.has("blade_l") and not key.has("bow"):
		return pose if rest_pose.is_empty() else rest_pose.duplicate()
	var hip_yaw: float = key.get("hip_yaw", 0.0)
	if not legs.is_empty():
		# Drop and shift the pelvis (in leg lengths), then keep the feet planted with leg IK.
		var hips: Transform3D = _idle_global[legs.hips]
		hips.origin += (key.get("hip", Vector3.ZERO) as Vector3) * leg_length
		hips.basis = Basis(Vector3.UP, deg_to_rad(hip_yaw)) * hips.basis
		_set_global(pose, legs.hips, hips)
		var turn := deg_to_rad(key.get("feet_turn", 0.0))
		var feet := _stance_feet([(_idle_global[legs["foot.R"]] as Transform3D).origin, (_idle_global[legs["foot.L"]] as Transform3D).origin],
			(_idle_global[legs.hips] as Transform3D).origin, turn, key.get("stance", 0.0))
		for index in 2:
			var side: String = ["R", "L"][index]
			var step: Vector3 = key.get("step" if side == "R" else "back", Vector3.ZERO)
			_plant_leg(pose, side, feet[index] + step * leg_length, turn)
	else:
		hip_yaw = 0.0
	# Twist in character space so the result does not depend on each rig's local bone axes.
	var yaw: float = key.get("yaw", 0.0)
	var spine := _global(pose, skeleton.find_bone(rig["spine"]))
	spine.basis = Basis.from_euler(Vector3(deg_to_rad(key.get("pitch", 0.0)), deg_to_rad(yaw), 0)) * spine.basis
	_set_global(pose, rig["spine"], spine)
	# Counter-rotate the head so the eyes stay on the target while the body turns.
	var head := _global(pose, skeleton.find_bone(rig["head"]))
	head.basis = Basis(Vector3.UP, deg_to_rad(-(yaw + hip_yaw) * key.get("look", .7))) * head.basis
	# "nod": degrees the head tips forward to look down.
	head.basis = Basis(Vector3.RIGHT, deg_to_rad(key.get("nod", 0.0))) * head.basis
	_set_global(pose, rig["head"], head)
	if key.has("bow"):
		_bow_arms(pose, key)
		return pose
	if key.has("grip"):
		_grip_arms(pose, key.grip, key.blade, not key.get("one_hand", false), key.get("elbow", Vector3.ZERO), key.get("edge", Vector3.ZERO))
		_bend_off_arm(pose, key.get("off_bend", 0.0))
		return pose
	_aim_arm(pose, "R", key.arm[0], key.arm[1])
	var off: Array = key.get("off", [Vector3(.65,-.55,.25), Vector3(-.2,.3,.8)])
	_aim_arm(pose, "L", off[0], off[1])
	if key.has("shield"):
		# Turn the off hand so the attached shield faces the given direction, upright.
		var shield_face: Vector3 = (key.shield as Vector3).normalized()
		var shield_up := (Vector3.UP - shield_face * shield_face.y).normalized()
		var off_hand := _global(pose, skeleton.find_bone(rig["hand.L"]))
		var idle_off_hand: Transform3D = _idle_global[rig["hand.L"]]
		off_hand.basis = Basis(shield_up.cross(shield_face), shield_up, shield_face) * _shield_rest.inverse() * idle_off_hand.basis
		_set_global(pose, rig["hand.L"], off_hand)
	# Turn each hand so its weapon points along the keyed blade direction.
	for spec in [["R", "blade"], ["L", "blade_l"]]:
		if key.has(spec[1]):
			_aim_blade(pose, spec[0], key[spec[1]])
	return pose

## Turn one hand so its one-handed weapon points along the given character-space direction.
func _aim_blade(pose: Dictionary, side: String, blade: Vector3) -> void:
	var bone: String = rig["hand." + side]
	var hand := _global(pose, skeleton.find_bone(bone))
	var idle_hand: Transform3D = _idle_global[bone]
	hand.basis = Basis(Quaternion(_ready_blade(side), blade.normalized())) * idle_hand.basis
	_set_global(pose, bone, hand)

## Feet [R, L] set "stance" leg lengths further apart, then pivoted by turn (radians) about the pelvis.
func _stance_feet(feet: Array, pivot: Vector3, turn: float, stance: float) -> Array:
	var spin := Basis(Vector3.UP, turn)
	var result: Array = []
	for index in 2:
		var foot: Vector3 = feet[index] + Vector3(-stance if index == 0 else stance, 0, 0) * leg_length
		var offset := foot - pivot
		offset.y = 0.0
		result.append(foot - offset + spin * offset)
	return result

## Two-bone IK with the knee bending toward character forward, turned by turn (radians) along with the foot.
func _plant_leg(pose: Dictionary, side: String, target: Vector3, turn := 0.0) -> void:
	var names: Array = [legs["thigh." + side], legs["shin." + side], legs["foot." + side]]
	var rest: Array = names.map(func(bone: String) -> Transform3D: return _idle_global[bone])
	var thigh := _global(pose, skeleton.find_bone(names[0]))
	var a: float = (rest[1].origin - rest[0].origin).length()
	var b: float = (rest[2].origin - rest[1].origin).length()
	var reach := target - thigh.origin
	var d := clampf(reach.length(), absf(a - b) + 0.001, (a + b) * 0.999)
	var direction := reach.normalized()
	var forward := Basis(Vector3.UP, turn) * Vector3.BACK
	var pole := (forward - direction * direction.dot(forward)).normalized()
	var bend := clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0)
	var knee := thigh.origin + (direction * bend + pole * sqrt(1.0 - bend * bend)) * a
	var foot := thigh.origin + direction * d
	for index in 2:
		var joint := _global(pose, skeleton.find_bone(names[index]))
		var from: Vector3 = (rest[index + 1].origin - rest[index].origin).normalized()
		var to := (knee - joint.origin) if index == 0 else (foot - joint.origin)
		joint.basis = Basis(Quaternion(from, to.normalized())) * rest[index].basis
		_set_global(pose, names[index], joint)
	# Feet stay flat on the ground regardless of how the legs bend.
	var planted := _global(pose, skeleton.find_bone(names[2]))
	planted.basis = Basis(Vector3.UP, turn) * rest[2].basis
	_set_global(pose, names[2], planted)

## A two-handed clip key with the ready stance, the katana stance or its hilt pose filled in when it is marked so.
static func gs_key(key: Dictionary) -> Dictionary:
	if key.get("kamae", false): key = KT_STANCE.merged(key)
	if key.get("hilt", false): return KT_HILT.merged(key)
	return GS_READY.merged(key) if key.get("ready", false) else key

## How firmly the left hand holds the handle at this point of a greatsword clip:
## 0 in "one_hand" keys, 1 in two-handed keys, blended linearly between them.
func two_hand_weight(clip: String, time: float) -> float:
	return _key_weight(clip, time, func(key: Dictionary) -> float: return 0.0 if key.get("one_hand", false) else 1.0)

## How firmly the left hand holds the scabbard mouth: 1 in "saya" keys, 0 elsewhere, blended linearly between them.
func saya_weight(clip: String, time: float) -> float:
	if sheath == null: return 0.0
	return _key_weight(clip, time, func(key: Dictionary) -> float: return 1.0 if key.get("saya", false) else 0.0)

## A per-key weight of a two-handed clip, interpolated linearly between its keys.
func _key_weight(clip: String, time: float, weight_of: Callable) -> float:
	var keys: Array = (two_hand_clips.get(clip, []) as Array).map(gs_key)
	if keys.is_empty(): return 0.0
	var previous: Dictionary = keys[0]
	for key: Dictionary in keys:
		var weight: float = weight_of.call(key)
		if key.t >= time:
			if key.t <= previous.t: return weight
			return lerpf(weight_of.call(previous), weight, inverse_lerp(previous.t, key.t, time))
		previous = key
	return weight_of.call(previous)

## How far a katana clip has come back into the idle stance: 1 at a closing "kamae" key, 0 at the keys before it.
## Earlier "kamae" keys are left as keyed (the draw-cut's charge looks down).
func stance_weight(clip: String, time: float) -> float:
	var keys: Array = two_hand_clips.get(clip, [])
	if idle_hold.is_empty() or keys.is_empty() or not keys[-1].get("kamae", false): return 0.0
	var closing: float = keys[-1].t
	return _key_weight(clip, time, func(key: Dictionary) -> float: return 1.0 if key.t == closing else 0.0)

## How firmly the left hand holds the worn scabbard outside the katana's clips: 1 over its walk and run, 0 elsewhere.
func walk_saya(clip: String) -> float:
	return 1.0 if sheath != null and not walk_clip.is_empty() and clip in [walk_clip, run_clip] else 0.0

## How far the left hand has pulled the scabbard in to the hilt pose: 1 at "hilt" keys, 0 elsewhere.
func sheath_pull(clip: String, time: float) -> float:
	if sheath == null: return 0.0
	return _key_weight(clip, time, func(key: Dictionary) -> float: return 1.0 if key.get("hilt", false) else 0.0)

## The left hand's hold on the scabbard in skeleton space: [palm point, scabbard direction toward the tip].
func saya_hold(pose: Dictionary) -> Array:
	var frame := _global(pose, skeleton.find_bone(sheath_bone)) * sheath.transform
	var along := frame.basis.y.normalized()
	return [frame.origin + along * KT_SAYA_HOLD, along]

## The shared clips (idle, walk, hit) key only some bones; the rest keep whatever the last clip left, so after a
## weapon clip they would hold its final pose and the ready stance would be added on top of it twice.
## Moves those bones from where the weapon clip left them (residue, filled in on the first call) back to the idle
## pose by weight. Run right after the animation is applied, so the bones themselves are reset, not just one frame.
func settle_unkeyed(target: Skeleton3D, animation: Animation, weight: float, residue: Dictionary) -> void:
	if not _unkeyed.has(animation):
		var keyed: Dictionary = {}
		for track in animation.get_track_count():
			keyed[[str(animation.track_get_path(track)).get_slice(":", 1), animation.track_get_type(track)]] = true
		var bones: Array = []
		for index in target.get_bone_count():
			var bone := target.get_bone_name(index)
			var rotation := not keyed.has([bone, Animation.TYPE_ROTATION_3D])
			var position := not keyed.has([bone, Animation.TYPE_POSITION_3D])
			if rotation or position: bones.append([index, rotation, position])
		_unkeyed[animation] = bones
	for entry: Array in _unkeyed[animation]:
		var current := target.get_bone_pose(entry[0])
		if not residue.has(entry[0]): residue[entry[0]] = current
		var settled := (residue[entry[0]] as Transform3D).interpolate_with(_idle[target.get_bone_name(entry[0])], weight)
		if not entry[1]: settled.basis = current.basis
		if not entry[2]: settled.origin = current.origin
		target.set_bone_pose(entry[0], settled)

## Live weapon hold, run by the skeleton modifier after the animation each frame.
## ready_weight blends the torso turn and the right arm into the loadout's ready stance;
## crouch blends in the stance's half crouch; two_hand blends the left hand onto the handle, saya onto the scabbard,
## pull moves the scabbard from the hip in to the hilt pose, and stance blends the whole body into idle_hold, breathing
## (KT_BREATH) at breath seconds into its cycle.
func apply_grip(target: Skeleton3D, ready_weight: float, two_hand: float, crouch := 0.0, saya := 0.0, pull := 0.0, stance := 0.0, breath := 0.0) -> void:
	if sheath != null:
		sheath.transform = _sheath_rest.interpolate_with(_sheath_drawn, pull)
	var pose: Dictionary = {}
	for index in target.get_bone_count():
		var bone := target.get_bone_name(index)
		pose[bone] = target.get_bone_pose(index)
		if stance > 0.0 and bone in idle_hold:
			pose[bone] = (pose[bone] as Transform3D).interpolate_with(idle_hold[bone], stance)
			target.set_bone_pose(index, pose[bone])
	if stance > 0.0 and not legs.is_empty():
		_breathe(target, pose, stance, breath)
	var right: Array = ["upper_arm.R", "forearm.R", "hand.R"].map(func(role: String) -> String: return rig[role])
	var left: Array = ["upper_arm.L", "forearm.L", "hand.L"].map(func(role: String) -> String: return rig[role])
	var torso: Array = [rig["spine"], rig["head"]]
	if crouch > 0.0 and not legs.is_empty():
		# Lower and turn the pelvis, and set the animated feet wider and turned along with it by leg IK.
		var hips := _global(pose, skeleton.find_bone(legs.hips))
		var turn := deg_to_rad(ready_stance.feet_turn) * crouch
		var feet := _stance_feet(["R", "L"].map(func(side: String) -> Vector3: return _global(pose, skeleton.find_bone(legs["foot." + side])).origin),
			hips.origin, turn, ready_stance.stance * crouch)
		hips.origin += (ready_stance.hip as Vector3) * leg_length * crouch
		hips.basis = Basis(Vector3.UP, deg_to_rad(ready_stance.hip_yaw) * crouch) * hips.basis
		_set_global(pose, legs.hips, hips)
		_plant_leg(pose, "R", feet[0], turn)
		_plant_leg(pose, "L", feet[1], turn)
		torso += [legs.hips, legs["thigh.R"], legs["shin.R"], legs["foot.R"], legs["thigh.L"], legs["shin.L"], legs["foot.L"]]
	if ready_weight > 0.0:
		# Half-turn the torso as _pose does, the head counter-turned to keep facing forward. Without the crouch the
		# pelvis stays square, so the spine takes the pelvis turn as well.
		var crouch_turn := deg_to_rad(ready_stance.hip_yaw) * (0.0 if legs.is_empty() else crouch)
		var yaw := deg_to_rad(ready_stance.yaw + ready_stance.hip_yaw) * ready_weight - crouch_turn
		for spec in [[rig["spine"], yaw], [rig["head"], -(yaw + crouch_turn) * .7]]:
			var bone := _global(pose, skeleton.find_bone(spec[0]))
			bone.basis = Basis(Vector3.UP, spec[1]) * bone.basis
			_set_global(pose, spec[0], bone)
		if ready_stance.has("bow"):
			# Hold the bow as keyed, blended from the animated left arm; the right arm keeps its own swing.
			var animated_left: Array = left.map(func(bone: String) -> Transform3D: return pose[bone])
			_bow_arms(pose, ready_stance)
			for index in left.size():
				pose[left[index]] = (animated_left[index] as Transform3D).interpolate_with(pose[left[index]], ready_weight)
			for bone: String in torso + left:
				target.set_bone_pose(target.find_bone(bone), pose[bone])
			return
		if ready_stance.has("off"):
			# Hold the left arm and its weapon as keyed, blended from the animated arm.
			var animated_left: Array = left.map(func(bone: String) -> Transform3D: return pose[bone])
			_aim_arm(pose, "L", ready_stance.off[0], ready_stance.off[1])
			_aim_blade(pose, "L", ready_stance.blade_l)
			for index in left.size():
				pose[left[index]] = (animated_left[index] as Transform3D).interpolate_with(pose[left[index]], ready_weight)
		else:
			_bend_off_arm(pose, ready_stance.off_bend * ready_weight)
		var animated: Array = right.map(func(bone: String) -> Transform3D: return pose[bone])
		_grip_arms(pose, ready_stance.grip, ready_stance.blade, false, ready_stance.elbow)
		for index in right.size():
			pose[right[index]] = (animated[index] as Transform3D).interpolate_with(pose[right[index]], ready_weight)
	if two_hand > 0.0:
		var animated: Array = left.map(func(bone: String) -> Transform3D: return pose[bone])
		var hand := _global(pose, skeleton.find_bone(rig["hand.R"]))
		var blade := (hand.basis * (_hand_frame["R"] as Basis).inverse().y).normalized()
		_hold(pose, "L", hand * Vector3(0, rig["palm"], 0) - blade * GS_HAND_SPACING, blade)
		for index in left.size():
			pose[left[index]] = (animated[index] as Transform3D).interpolate_with(pose[left[index]], two_hand)
	if saya > 0.0:
		var animated: Array = left.map(func(bone: String) -> Transform3D: return pose[bone])
		var hold := saya_hold(pose)
		_hold(pose, "L", hold[0], hold[1])
		for index in left.size():
			pose[left[index]] = (animated[index] as Transform3D).interpolate_with(pose[left[index]], saya)
	for bone: String in torso + right + left:
		target.set_bone_pose(target.find_bone(bone), pose[bone])

## The katana stance's breath (KT_BREATH), by weight: the pelvis rises and falls and drifts sideways with the feet kept
## planted, and the head nods. Everything above the pelvis (the hands, the scabbard) moves with it, so the hold stays.
func _breathe(target: Skeleton3D, pose: Dictionary, weight: float, seconds: float) -> void:
	var phase := TAU * seconds / KT_BREATH.length
	var feet: Array = ["R", "L"].map(func(side: String) -> Vector3: return _global(pose, skeleton.find_bone(legs["foot." + side])).origin)
	var hips := _global(pose, skeleton.find_bone(legs.hips))
	hips.origin += Vector3(KT_BREATH.shift * sin(phase + 1.3), KT_BREATH.bob * sin(phase), 0) * leg_length * weight
	_set_global(pose, legs.hips, hips)
	_plant_leg(pose, "R", feet[0])
	_plant_leg(pose, "L", feet[1])
	var head := _global(pose, skeleton.find_bone(rig["head"]))
	head.basis = Basis(Vector3.RIGHT, deg_to_rad(KT_BREATH.nod * sin(phase - 0.6) * weight)) * head.basis
	_set_global(pose, rig["head"], head)
	for bone: String in [legs.hips, legs["thigh.R"], legs["shin.R"], legs["foot.R"], legs["thigh.L"], legs["shin.L"], legs["foot.L"], rig["head"]]:
		target.set_bone_pose(target.find_bone(bone), pose[bone])

## Left hand on the bow grip; the right hand draws the string, braces the upper limb, or is left as it is.
func _bow_arms(pose: Dictionary, key: Dictionary) -> void:
	var shoulders := _shoulders(pose)
	var up: Vector3 = (key.bow_up as Vector3).normalized()
	var bow_point: Vector3 = shoulders + (key.bow as Vector3) * arm_reach
	_hold(pose, "L", bow_point, up)
	if key.has("draw"):
		var hand_point: Vector3 = shoulders + (key.draw as Vector3) * arm_reach
		var aim := (bow_point - hand_point).normalized()
		_reach(pose, "R", hand_point - aim * rig["palm"], key.get("elbow", BW_DRAW_ELBOW))
		# The hand carries on from the wrist toward the bow, fingers hooked on the string.
		var hand := _global(pose, skeleton.find_bone(rig["hand.R"]))
		hand.basis = Basis(Quaternion(hand.basis.y.normalized(), aim)) * hand.basis
		_set_global(pose, rig["hand.R"], hand)
	elif key.has("hold"):
		_hold(pose, "R", bow_point + up * (key.hold as float) * arm_reach, up)

func _shoulders(pose: Dictionary) -> Vector3:
	return (_global(pose, skeleton.find_bone(rig["upper_arm.R"])).origin + _global(pose, skeleton.find_bone(rig["upper_arm.L"])).origin) * 0.5

## Swing the left forearm forward at the elbow (about the character's side axis), keeping whatever the upper arm does.
func _bend_off_arm(pose: Dictionary, degrees: float) -> void:
	if is_zero_approx(degrees): return
	var forearm := _global(pose, skeleton.find_bone(rig["forearm.L"]))
	forearm.basis = Basis(Vector3.RIGHT, deg_to_rad(-degrees)) * forearm.basis
	_set_global(pose, rig["forearm.L"], forearm)

## The right hand at the grip point (offset from the shoulders in arm lengths); with both, the left hand just below it.
func _grip_arms(pose: Dictionary, offset: Vector3, blade: Vector3, both := true, elbow := Vector3.ZERO, edge := Vector3.ZERO) -> void:
	var point := _shoulders(pose) + offset * arm_reach
	blade = blade.normalized()
	# The right hand sets the edges; the left arm keeps its own line so it still reaches the handle.
	_hold(pose, "R", point, blade, elbow, edge)
	if both:
		_hold(pose, "L", point - blade * GS_HAND_SPACING, blade)

## Put the palm center of one hand on a handle point, fingers wrapping across the blade axis.
## The fingers (and the blade's edges) point along edge when given.
func _hold(pose: Dictionary, side: String, point: Vector3, blade: Vector3, elbow := Vector3.ZERO, edge := Vector3.ZERO) -> void:
	var shoulder := _global(pose, skeleton.find_bone(rig["upper_arm." + side])).origin
	# The fingers continue the arm's line toward the handle, turned square to the blade.
	var fingers := point - shoulder
	fingers = (fingers - blade * blade.dot(fingers)).normalized()
	edge = edge - blade * blade.dot(edge)
	if not edge.is_zero_approx():
		fingers = edge.normalized()
	var hand_basis := Basis(fingers, blade, fingers.cross(blade)) * (_hand_frame[side] as Basis)
	_reach(pose, side, point - fingers * rig["palm"], elbow)
	var hand := _global(pose, skeleton.find_bone(rig["hand." + side]))
	hand.basis = hand_basis
	_set_global(pose, rig["hand." + side], hand)

## Two-bone arm IK to a wrist position, the elbow bending toward the given direction or else the side's pole.
func _reach(pose: Dictionary, side: String, wrist: Vector3, bend_toward := Vector3.ZERO) -> void:
	var names: Array = [rig["upper_arm." + side], rig["forearm." + side], rig["hand." + side]]
	var rest: Array = names.map(func(bone: String) -> Transform3D: return _idle_global[bone])
	var upper := _global(pose, skeleton.find_bone(names[0]))
	var a: float = (rest[1].origin - rest[0].origin).length()
	var b: float = (rest[2].origin - rest[1].origin).length()
	var reach := wrist - upper.origin
	var d := clampf(reach.length(), absf(a - b) + 0.001, (a + b) * 0.999)
	var direction := reach.normalized()
	var hint: Vector3 = GS_POLES[side] if bend_toward == Vector3.ZERO else bend_toward
	var pole := (hint - direction * direction.dot(hint)).normalized()
	var bend := clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0)
	var elbow := upper.origin + (direction * bend + pole * sqrt(1.0 - bend * bend)) * a
	var joints := [elbow, upper.origin + direction * d]
	for index in 2:
		var joint := _global(pose, skeleton.find_bone(names[index]))
		var from: Vector3 = (rest[index + 1].origin - rest[index].origin).normalized()
		joint.basis = Basis(Quaternion(from, (joints[index] - joint.origin).normalized())) * rest[index].basis
		_set_global(pose, names[index], joint)

func _aim_arm(pose: Dictionary, side: String, upper: Vector3, fore: Vector3) -> void:
	for spec in [["upper_arm." + side, upper], ["forearm." + side, fore], ["hand." + side, fore]]:
		var bone: String = rig[spec[0]]
		var transform := _global(pose, skeleton.find_bone(bone))
		var reference: Transform3D = _idle_global[bone]
		transform.basis = Basis(Quaternion(reference.basis.y.normalized(), (spec[1] as Vector3).normalized())) * reference.basis
		_set_global(pose, bone, transform)

func _set_global(pose: Dictionary, bone: String, transform: Transform3D) -> void:
	var parent := skeleton.get_bone_parent(skeleton.find_bone(bone))
	pose[bone] = _global(pose, parent).affine_inverse() * transform

func _global(pose: Dictionary, index: int) -> Transform3D:
	if index < 0: return Transform3D.IDENTITY
	return _global(pose, skeleton.get_bone_parent(index)) * (pose[skeleton.get_bone_name(index)] as Transform3D)
