extends Node
## Keeps the open field's frame rate. Three presets trade resolution, antialiasing, shadow
## reach and mesh detail; in automatic mode the preset follows the measured frame time, down
## after a few slow seconds and up again only after a long smooth stretch, so it settles
## instead of hunting. The layout, collision and SRPG grid never change with it.
const PRESETS := [
	{"name": "低", "scale": 0.67, "msaa": Viewport.MSAA_DISABLED, "shadow": 45.0, "lod": 4.0, "atlas": 1024},
	{"name": "中", "scale": 0.85, "msaa": Viewport.MSAA_DISABLED, "shadow": 65.0, "lod": 2.0, "atlas": 2048},
	{"name": "高", "scale": 1.0, "msaa": Viewport.MSAA_2X, "shadow": 80.0, "lod": 1.0, "atlas": 4096},
]
## Seconds averaged per decision, and the frame times (ms) that count as slow and as smooth.
const WINDOW := 1.5
const SLOW_MS := 21.0
const SMOOTH_MS := 12.5
var world: Node3D
var automatic := true
var level := 2
var clock := 0.0
var frames := 0
var slow := 0
var smooth := 0

func setup(field: Node3D, preset: int) -> void:
	world = field
	automatic = preset < 0
	apply(2 if automatic else preset)
	# Only the camera turns under this sky: a small, spread-out reflection map is enough.
	var sky: Sky = world.world_environment.sky
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL

func apply(index: int) -> void:
	level = clampi(index, 0, PRESETS.size() - 1)
	var p: Dictionary = PRESETS[level]
	var view := get_viewport()
	view.scaling_3d_scale = p.scale
	view.msaa_3d = p.msaa
	view.mesh_lod_threshold = p.lod
	world.field_weather.sun.directional_shadow_max_distance = p.shadow
	RenderingServer.directional_shadow_atlas_set_size(p.atlas, true)

## Automatic -> low -> medium -> high -> automatic.
func cycle() -> void:
	if automatic:
		automatic = false
		apply(0)
	elif level < PRESETS.size() - 1: apply(level + 1)
	else: automatic = true
	slow = 0
	smooth = 0
	print("[Frontier] 画質: ", "自動" if automatic else PRESETS[level].name)

func _process(delta: float) -> void:
	# A single long frame (fast travel, a window drag) says nothing about the scene.
	if not automatic or delta > 0.25 or DisplayServer.get_name() == "headless" or world.mode == "capture": return
	clock += delta
	frames += 1
	if clock < WINDOW: return
	var ms := clock * 1000.0 / frames
	clock = 0.0
	frames = 0
	slow = slow + 1 if ms > SLOW_MS else 0
	smooth = smooth + 1 if ms < SMOOTH_MS else 0
	if slow >= 3 and level > 0:
		apply(level - 1)
		slow = 0
	elif smooth >= 14 and level < PRESETS.size() - 1:
		apply(level + 1)
		smooth = 0
