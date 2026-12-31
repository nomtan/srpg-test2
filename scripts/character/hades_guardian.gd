extends "res://scripts/character/hades_cat.gd"
## Hades as a guardian of the field (world.gd's GUARDIANS), called out and returned like the others (guardian_character.gd).
## Keeps to the explorer: after it over the terrain, or on the head or a shoulder of the body it wears. A character
## saved with him in the edit screen brings him along by itself, in the place and size chosen there.
signal summoned
signal dismissed

const InkFx := preload("res://scripts/character/guardian_ink_fx.gd")
const Saved := preload("res://scripts/character_edit/saved_character.gd")
const SUMMON_SECONDS := .7
const DISMISS_SECONDS := .55
## Height at the size 1 of the edit (metres).
const HEIGHT := .52
## Beside and behind the explorer (metres), on foot and beside a horse.
const HEEL := Vector2(.62, .95)
const HEEL_RIDING := Vector2(1.35, 1.1)
## Explorer standing still: as near and as far as this he stays where he is, however it turns.
const NEAR := .45
const FAR := 2.4
## Further off than this he is no longer following but left behind: he is there at once.
const LOST := 14.

@export var guardian_id := "hades"
@export var display_name := "ハーデス"
## The explorer (explorer_actor.gd).
var follow_target: Node3D
## "hidden", "appearing", "present" or "leaving".
var state := "hidden"
## Where he is to be; on a body that nothing can sit on he walks.
var seat := "follow"
var ink_fx: Node3D
var _surface := Callable()
var _can_walk := Callable()
var _form := 0. # how much of him is there
var _tween: Tween
var _trail: Array[Vector3] = [] # where the explorer has walked, newest last
var _led_from := Vector3.INF
var _led := Vector3.ZERO # the explorer's velocity


func _ready() -> void:
	super._ready()
	# The explorer walks at 3.8 m/s, sprints at 16 and rides faster.
	gait_speeds = Vector3(3.8, 9., 16.)
	quickest = 2.2
	for mesh: MeshInstance3D in $Model.find_children("*", "MeshInstance3D", true, false):
		if mesh.name.begins_with("Hades"): mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	ink_fx = InkFx.new()
	ink_fx.height = 1.1
	add_child(ink_fx)
	hide()


## The height of the ground at (x, z), and whether one can go to a point from another.
func set_field(surface: Callable, can_walk: Callable) -> void:
	_surface = surface
	_can_walk = can_walk


## As the edit screen saved it with a character (settings of a mini recipe as character_store.gd reads them).
func wear(settings: Dictionary) -> void:
	seat = Guardians.PLACES.keys()[int(settings.get("guardian_place", 0))]
	seat_lift = settings.get("guardian_lift", 0.)
	set_eyes(Guardians.EYES.keys()[int(settings.get("guardian_eyes", 0))])
	set_height(HEIGHT * float(settings.get("guardian_size", 1.)))


func is_summoned() -> bool:
	return state == "appearing" or state == "present"


## False if he is already out (or coming out).
func summon() -> bool:
	if is_summoned() or follow_target == null: return false
	if state == "hidden":
		_form = 0.
		_trail.clear()
		_led_from = Vector3.INF
		attach(null, "alone")
		_keep_to(true)
	state = "appearing"
	show()
	ink_fx.play_summon(SUMMON_SECONDS)
	_grow(1., SUMMON_SECONDS, func() -> void:
		state = "present"
		summoned.emit())
	return true


func dismiss() -> bool:
	if not is_summoned(): return false
	state = "leaving"
	ink_fx.play_dismiss(DISMISS_SECONDS)
	_grow(0., DISMISS_SECONDS, func() -> void:
		state = "hidden"
		hide()
		dismissed.emit())
	return true


func _grow(to: float, seconds: float, done: Callable) -> void:
	if _tween: _tween.kill()
	_tween = create_tween()
	_tween.tween_method(func(share: float) -> void:
		_form = share
		_resize(_size), _form, to, seconds * .8).set_trans(Tween.TRANS_BACK if to > 0. else Tween.TRANS_SINE).set_ease(Tween.EASE_OUT if to > 0. else Tween.EASE_IN)
	_tween.tween_callback(done)


func _resize(size: float) -> void:
	super._resize(size)
	$Model.scale *= maxf(_form, .001)


## The body to sit on, null for a character nothing can sit on (the roster's) or a flat one.
func _seat_body() -> Node3D:
	var shown: Node3D = follow_target.model
	return shown.model if shown is Saved and follow_target.use_3d else null


## Changing the character or its equipment builds a new body: he goes over to it.
func _keep_to(at_once := false) -> void:
	var body := _seat_body()
	var where := seat if body else "follow"
	var to: Node3D = body if body else follow_target
	if where == place:
		carrier = to
		return
	attach(to, where, at_once)


func _process(delta: float) -> void:
	if state == "hidden" or not is_instance_valid(follow_target): return
	_watch(delta)
	_keep_to()
	super._process(delta)


## Notes the explorer's way and speed.
func _watch(delta: float) -> void:
	var at := follow_target.global_position
	if _led_from.is_finite() and at.distance_to(_led_from) < 3.:
		var now := (at - _led_from) / maxf(delta, .001)
		_led = _led.lerp(Vector3(now.x, 0, now.z), 1. - exp(-12. * delta))
	else:
		_led = Vector3.ZERO
		_trail.clear()
	_led_from = at
	if _trail.is_empty() or _trail[-1].distance_to(at) > .25:
		_trail.append(at)
		if _trail.size() > 24: _trail.pop_front()


func _ground(at: Vector3) -> Vector3:
	if _surface.is_valid(): at.y = _surface.call(at.x, at.z)
	return at


## Beside and behind the explorer where there is room, on either side; else where it has just walked.
func _heel() -> Transform3D:
	var ahead: Vector3 = follow_target.world_facing
	ahead = Vector3(ahead.x, 0, ahead.z).normalized() if Vector2(ahead.x, ahead.z).length() > .01 else Vector3.BACK
	var basis := Basis(Vector3.UP, atan2(ahead.x, ahead.z))
	var from := follow_target.global_position
	var off := HEEL_RIDING if follow_target.is_riding() else HEEL
	for side: float in [-1., 1.]:
		var at := from + basis * Vector3(side * off.x, 0, -off.y)
		if not _can_walk.is_valid() or _can_walk.call(at, from): return Transform3D(basis, _ground(at))
	for k in range(_trail.size() - 1, -1, -1):
		if _trail[k].distance_to(from) > off.y: return Transform3D(basis, _ground(_trail[k]))
	return Transform3D(basis, _ground(from))


func _follow(delta: float) -> void:
	var goal := _heel()
	var way := goal.origin - global_position
	way.y = 0.
	if way.length() > LOST:
		global_transform = goal
		velocity = Vector3.ZERO
		return
	var gap := Vector2(follow_target.global_position.x - global_position.x, follow_target.global_position.z - global_position.z).length()
	var resting := _led.length() < .3 and velocity.length() < .3 and gap > NEAR and gap < FAR
	# As fast as the explorer, and a little faster to make up what is missing.
	var wanted := Vector3.ZERO if resting or way.length() < .08 and _led.length() < .3 else _led + (way * CATCH_UP).limit_length(6.)
	velocity = velocity.lerp(wanted, 1. - exp(-9. * delta))
	global_position += velocity * delta
	global_position.y = lerpf(global_position.y, _ground(global_position).y, 1. - exp(-20. * delta))
	var speed := velocity.length()
	var moving := speed > .25
	var facing := atan2(velocity.x, velocity.z) if moving else goal.basis.get_euler().y
	global_rotation = Vector3(0, lerp_angle(global_rotation.y, facing, 1. - exp(-(10. if moving else 3.) * delta)), 0)
	if moving: _go(speed)
	else: _stand(delta)
