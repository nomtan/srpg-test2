extends "res://scripts/world_jrpg/open_field_world.gd"
## JRPGWorldSample2 with its frontier: the designed 400 m square (ルミエール城, the lake, the
## town) stays as it is in the north-west corner of a 1600 m field, and the land carries on
## around the gulf of 碧の海:
##   灰風の大草原   rolling prairie south of the start, 灰瀬川, the wind harps, a broken aqueduct
##   常夜の樹海     the giants' wood and its moon-mirror mere
##   琥珀の砂海     dunes and sandstone tables, and 砂葬都市ザハル half buried among them
##   奈落の墓廊     a walk-in catacomb between the wood and the blight
##   冥蝕の荒野     land the demon realm has eaten into, under the broken ring of 蝕環の門
## This file holds the layout and the landforms; frontier_sites.gd places the landmarks,
## frontier_structures.gd streams them, frontier_mood.gd gives each region its air and
## field_quality.gd keeps the frame rate. Height and biome functions run on worker threads:
## they only read what _init laid out.
const Sites = preload("res://scripts/world_jrpg/frontier_sites.gd")
const Structures = preload("res://scripts/world_jrpg/frontier_structures.gd")
const Mood = preload("res://scripts/world_jrpg/frontier_mood.gd")
const Quality = preload("res://scripts/world_jrpg/field_quality.gd")
const Kit = preload("res://scripts/world_jrpg/frontier_kit.gd")
const MIASMA_SHADER = preload("res://scripts/world_jrpg/frontier_miasma.gdshader")

const FRONTIER := 1600
## The home square hands over to the frontier across these z (south) and x (over the gulf).
const HOME_SOUTH := Vector2(345, 415)
const HOME_EAST := Vector2(620, 740)
## The coast: the home shore as designed, then round the gulf and up its far side.
const GULF := [
	Vector2(600, -260), Vector2(470, -40), Vector2(405, 110), Vector2(380, 190), Vector2(386, 232),
	Vector2(360, 298), Vector2(298, 330), Vector2(245, 362), Vector2(206, 415), Vector2(232, 482),
	Vector2(322, 540), Vector2(445, 585), Vector2(580, 602), Vector2(700, 562), Vector2(800, 482),
	Vector2(856, 380), Vector2(868, 250), Vector2(838, 140), Vector2(850, 0), Vector2(900, -240),
]
const F_PEAKS := [
	[Vector2(985, -190), 125.0, 235.0], [Vector2(1215, -245), 175.0, 280.0], [Vector2(1455, -200), 145.0, 250.0],
	[Vector2(1725, 60), 105.0, 230.0], [Vector2(1735, 1130), 130.0, 235.0], [Vector2(1500, 1765), 135.0, 250.0],
	[Vector2(1090, 1775), 105.0, 235.0], [Vector2(-185, 900), 100.0, 230.0], [Vector2(-190, 1250), 120.0, 250.0],
	[Vector2(480, 1790), 95.0, 240.0],
]
## The giants' wood: start, end, radius. The dunes: center, half extents. The blight: center, radius.
const ELDER := [Vector2(610, 800), Vector2(790, 1000), 205.0]
const DUNES := [Vector2(1265, 410), Vector2(345, 330)]
const BLIGHT_AT := Vector2(1300, 1310)
const BLIGHT_RADIUS := 330.0
## Sandstone tables and the citadel's rock; each upper one stands on the table before it.
const F_MESAS := [
	[Vector2(1050, 215), Vector2(62, 34), 58.0], [Vector2(1040, 206), Vector2(34, 18), 76.0],
	[Vector2(1215, 150), Vector2(36, 28), 84.0], [Vector2(1445, 215), Vector2(74, 46), 62.0],
	[Vector2(1462, 206), Vector2(38, 24), 88.0], [Vector2(1508, 445), Vector2(32, 54), 56.0],
	[Vector2(1010, 590), Vector2(30, 24), 47.0], [Vector2(1420, 665), Vector2(54, 30), 52.0],
	[Vector2(1448, 1452), Vector2(46, 38), 64.0],
]
const F_RAMPS := [[Vector2(1372, 1392), Vector2(1428, 1438), 4.5, 11]]
## The third river: springs in the southern hills, crosses the prairie, ends in the gulf.
const F_RIVERS := [
	[[Vector2(212, 1345), Vector2(248, 1230), Vector2(318, 1110), Vector2(372, 985), Vector2(388, 860), Vector2(424, 740), Vector2(440, 650), Vector2(452, 560)],
		3.5, 9.0, 0.32, 26.0, 4.0, SEA, "灰瀬川", [Vector2(388, 872), Vector2(285, 1165)]],
]
## Still water of its own level: center, half extents, level, "water" or "miasma".
const PONDS := [
	[Vector2(702, 902), Vector2(40, 30), 21.0, "water"], [Vector2(1118, 432), Vector2(27, 19), 18.5, "water"],
	[Vector2(1178, 1232), Vector2(38, 25), 21.0, "miasma"], [Vector2(1408, 1222), Vector2(30, 42), 21.0, "miasma"],
	[Vector2(1232, 1438), Vector2(54, 23), 21.0, "miasma"],
]
const CITY := Vector2(1255, 482)
const CITY_LEVEL := 23.0
const HARPS := Vector2(236, 800)
const GATE := Vector2(1306, 1322)
const GATE_LEVEL := 30.0
const MERE := Vector2(702, 902)
const CATACOMB := Vector2(735, 1330)
const CATACOMB_HALF := Vector2(47.5, 37.5)
const CATACOMB_FLOOR := 25.0
const WATCH := Vector2(152, 604)
const F_PATHS := [
	[1.9, [Vector2(137, 330), Vector2(114, 382), Vector2(106, 450), Vector2(138, 548), Vector2(205, 652), Vector2(262, 742), Vector2(292, 838), Vector2(345, 872), Vector2(432, 876), Vector2(530, 882), Vector2(640, 862)]],
	[1.6, [Vector2(640, 862), Vector2(700, 846), Vector2(772, 850), Vector2(858, 812), Vector2(934, 742), Vector2(1010, 690), Vector2(1110, 640), Vector2(1206, 606), Vector2(1255, 590)]],
	[1.7, [Vector2(292, 838), Vector2(272, 960), Vector2(262, 1080), Vector2(285, 1165), Vector2(372, 1250), Vector2(500, 1318), Vector2(610, 1330), Vector2(680, 1330)]],
	[1.7, [Vector2(790, 1330), Vector2(880, 1322), Vector2(980, 1296), Vector2(1085, 1312), Vector2(1190, 1326), Vector2(1262, 1322)]],
]
const F_CLEARINGS := [[HARPS, 34.0], [CITY, 78.0], [GATE, 62.0], [MERE, 44.0], [CATACOMB, 72.0], [WATCH, 20.0],
	[Vector2(1118, 432), 24.0], [Vector2(1448, 1452), 44.0]]
const F_LABELS := [
	["灰風の大草原", Vector2(180, 690), 22.0], ["風哭きの列石", HARPS, 24.0], ["灰瀬川", Vector2(410, 790), 9.0],
	["常夜の樹海", Vector2(610, 800), 52.0], ["月鏡の泉", MERE, 16.0], ["琥珀の砂海", Vector2(1010, 420), 26.0],
	["砂葬都市ザハル", CITY, 62.0], ["奈落の墓廊", CATACOMB - Vector2(62, 0), 20.0],
	["冥蝕の荒野", Vector2(1060, 1250), 26.0], ["蝕環の門", GATE, 100.0], ["黒曜の砦", Vector2(1448, 1452), 46.0],
]
const F_SHOTS := {
	"steppe": [Vector3(196, 6.0, 706), Vector3(214, 18, 960)],
	"harps": [Vector3(196, 2.6, 842), Vector3(240, 30, 796)],
	"river": [Vector3(418, 6.0, 800), Vector3(384, 8, 900)],
	"wood_edge": [Vector3(448, 6.0, 890), Vector3(640, 34, 860)],
	"wood": [Vector3(592, 2.4, 868), Vector3(660, 34, 858)],
	"mere": [Vector3(655, 3.2, 926), Vector3(712, 25, 898)],
	"dunes": [Vector3(944, 7.0, 520), Vector3(1230, 30, 300)],
	"oasis": [Vector3(1084, 4.0, 462), Vector3(1130, 21, 424)],
	"city": [Vector3(1206, 9.0, 602), Vector3(1258, 40, 470)],
	"avenue": [Vector3(1250, 2.2, 562), Vector3(1256, 44, 440)],
	"catacomb": [Vector3(636, 6.0, 1346), Vector3(700, 30, 1330)],
	"blight": [Vector3(1010, 6.0, 1262), Vector3(1300, 74, 1322)],
	"gate": [Vector3(1214, 5.0, 1352), Vector3(1306, 66, 1322)],
	"citadel": [Vector3(1352, 5.0, 1366), Vector3(1448, 78, 1452)],
}
## Way-points of F8 (fast travel), in order.
const WAYSTONES := [["見晴らしの丘", Vector2(150, 300)], ["灰風の大草原", Vector2(214, 838)], ["常夜の樹海", Vector2(640, 866)],
	["砂葬都市ザハル", Vector2(1255, 584)], ["奈落の墓廊", Vector2(664, 1330)], ["冥蝕の荒野", Vector2(1216, 1326)]]

## The horse waits beside the start: E / A gets on and off, F calls it over. Only mini characters ride.
const Horse = preload("res://scripts/character_edit/preview_horse.gd")
const HORSE_SCALE := Explorer.SavedCharacter.FIELD_SCALE
const HORSE_SPEEDS := Vector2(6.0, 22.0)
const HORSE_REACH := 2.6
const HORSE_GIRTH := 0.9
## From the horse's middle to its nose, kept out of walls and trunks.
const HORSE_NOSE := 1.0
const RIDER_RAISE := 0.8
const NO_RIDER := "この体型のキャラクターは馬に乗れません（V で切替）"
var horse: Horse
# Camera offset easing out after the explorer steps to or from the saddle.
var focus_shift := Vector3.ZERO

var structures: Structures
var mood: Mood
var quality: Quality
var miasma_material: ShaderMaterial
var waystone := 0
## Graphics preset: -1 adapts to the frame rate, 0 low, 1 medium, 2 high (F9 cycles).
@export_range(-1, 2) var graphics_preset := -1

func _init() -> void:
	field_size = FRONTIER
	mesa_specs = MESAS + F_MESAS
	river_specs = RIVERS + F_RIVERS
	path_specs = PATHS + F_PATHS
	label_specs = LABELS + F_LABELS
	shots = SHOTS.merged(F_SHOTS)
	mesa_rows = _rows(mesa_specs)
	ramp_rows = _rows(RAMPS + F_RAMPS)
	# The land's rim peaks are weighed apart from the home range (see _ground).
	open_rows.append_array(_rows(F_CLEARINGS))
	for shot: Array in F_SHOTS.values(): open_rows.append_array([(shot[0] as Vector3).x, (shot[0] as Vector3).z, 7.0])
	sea_polygon = PackedVector2Array(GULF + [Vector2(900, -1200), Vector2(700, -1200)])
	prime_far_biomes = true
	far_proxy_from = 230.0

func _ready() -> void:
	mood = Mood.new()
	structures = Structures.new()
	structures.name = "Frontier"
	super._ready()
	# The fog closes the view well inside this; the parent's 1200 m would clip the gate's ring.
	camera.far = 1500.0
	quality = Quality.new()
	quality.name = "Quality"
	add_child(quality)
	quality.setup(self, graphics_preset)
	_add_horse()

# --- Landforms ----------------------------------------------------------------

var frontier_peaks := _rows(F_PEAKS)
var gulf_line := PackedVector2Array(GULF)

## 1 in the home square's own country, 0 on the frontier.
func _home(p: Vector2) -> float:
	return (1.0 - smoothstep(HOME_SOUTH.x, HOME_SOUTH.y, p.y)) * (1.0 - smoothstep(HOME_EAST.x, HOME_EAST.y, p.x))

## Shares of the wood, the dunes and the blight at p (0..1 each); what is left is prairie.
func _regions(p: Vector2) -> Vector3:
	var warp := noise.get_noise_2d(p.x * 0.45 + 811.0, p.y * 0.45 - 407.0) * 70.0 + noise.get_noise_2d(p.x * 1.8, p.y * 1.8 + 55.0) * 12.0
	var wood := 1.0 - smoothstep(ELDER[2] - 35.0, ELDER[2] + 20.0, _segment_distance(p, ELDER[0], ELDER[1]) + warp)
	var sand := 1.0 - smoothstep(-45.0, 25.0, _rect_sdf(p, DUNES[0], DUNES[1]) + warp)
	var blight := 1.0 - smoothstep(BLIGHT_RADIUS - 60.0, BLIGHT_RADIUS + 30.0, p.distance_to(BLIGHT_AT) + warp)
	sand *= 1.0 - blight
	return Vector3(wood * (1.0 - sand) * (1.0 - blight), sand, blight)

func _coast_distance(p: Vector2) -> float:
	var best := INF
	for i in gulf_line.size() - 1:
		var a := gulf_line[i]
		var ab := gulf_line[i + 1] - a
		best = minf(best, p.distance_squared_to(a + ab * clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)))
	var side := 1.0 if Geometry2D.is_point_in_polygon(p, sea_polygon) else -1.0
	return sqrt(best) * side + noise.get_noise_2d(p.x * 0.8 + 1700.0, p.y * 0.8) * 7.0

func _ground(p: Vector2) -> float:
	var home := _home(p)
	if home >= 1.0: return super._ground(p)
	var h := _shape_sites(p, _apply_sea(p, _open_country(p)))
	return lerpf(h, super._ground(p), home) if home > 0.0 else h

func _open_country(p: Vector2) -> float:
	var r := _regions(p)
	var plain := maxf(1.0 - r.x - r.y - r.z, 0.0)
	var h := 0.0
	if plain > 0.0:
		# Long swells like a slow sea, climbing toward the southern hills.
		var swell := noise.get_noise_2d(p.x * 0.13 + 60.0, p.y * 0.13) * 17.0 + noise.get_noise_2d(p.x * 0.5 - 40.0, p.y * 0.5 + 700.0) * 4.0
		h += plain * (18.0 + swell + 13.0 * smoothstep(980.0, 1450.0, p.y) + noise.get_noise_2d(p.x * 1.6, p.y * 1.6) * 0.9)
	if r.x > 0.0:
		var fold := 1.0 - absf(noise.get_noise_2d(p.x * 0.55 + 19.0, p.y * 0.55)) * 2.0
		h += r.x * (20.0 + noise.get_noise_2d(p.x * 0.3 + 5.0, p.y * 0.3) * 12.0 + fold * fold * 6.0 + noise.get_noise_2d(p.x * 2.2, p.y * 2.2) * 1.4)
	if r.y > 0.0: h += r.y * (17.0 + _dune(p))
	if r.z > 0.0:
		# Torn ground: knife ridges with flats of ash between them.
		var ridge := 1.0 - absf(noise.get_noise_2d(p.x * 0.42 + 320.0, p.y * 0.42 - 90.0)) * 2.0
		h += r.z * (23.0 + pow(maxf(ridge, 0.0), 3.0) * 8.5 + noise.get_noise_2d(p.x * 0.35, p.y * 0.35 + 40.0) * 7.0 + noise.get_noise_2d(p.x * 3.0, p.y * 3.0) * 1.2)
	var edge := minf(minf(p.x, FRONTIER - p.x), minf(FRONTIER - p.y, p.y + 40.0))
	if edge < 80.0:
		var rim := 1.0 - smoothstep(-10.0, 80.0, edge)
		h += rim * rim * (22.0 + noise.get_noise_2d(p.x * 0.7, p.y * 0.7 + 99.0) * 14.0) + maxf(0.0, -edge) * 0.08
	if edge < 130.0: h += _rim_peaks(p)
	return h

## Crescent-backed dunes: a long windward slope, a short lee, crests that wander and break.
func _dune(p: Vector2) -> float:
	var bend := noise.get_noise_2d(p.x * 0.28 + 210.0, p.y * 0.28)
	var cross := noise.get_noise_2d(p.x * 0.55 - 130.0, p.y * 0.55 + 90.0)
	var t := fposmod(p.dot(Vector2(0.86, 0.51)) / 74.0 + bend * 1.7, 1.0)
	var crest := smoothstep(0.0, 0.70, t) if t < 0.70 else 1.0 - smoothstep(0.70, 1.0, t)
	return crest * 11.0 * clampf(0.55 + cross * 1.6, 0.12, 1.15) + bend * 6.0

func _rim_peaks(p: Vector2) -> float:
	var m := 0.0
	for k in range(0, frontier_peaks.size(), 4):
		var t := 1.0 - p.distance_to(Vector2(frontier_peaks[k], frontier_peaks[k + 1])) / frontier_peaks[k + 3]
		if t > 0.0: m = maxf(m, frontier_peaks[k + 2] * pow(t, 1.25))
	return m * (0.8 + 0.32 * (1.0 - absf(noise.get_noise_2d(p.x * 0.45 + 40.0, p.y * 0.45 - 90.0)))) if m > 0.0 else 0.0

## Ground laid out for the landmarks: basins for the still water, a levelled city, the gate's
## dais and the catacomb's mound.
func _shape_sites(p: Vector2, h: float) -> float:
	for pond: Array in PONDS:
		var e := _pond_e(p, pond)
		if e >= 3.2: continue
		var level: float = pond[2]
		h = lerpf(level + 1.6 + minf(e, 3.0) * 0.5, h, smoothstep(1.5, 3.2, e))
		h = lerpf(level - 4.5, h, smoothstep(0.62, 1.25, e))
	if absf(p.x - MERE.x) < 60.0 and absf(p.y - MERE.y) < 14.0:
		# The shrine's islet and the stepping bank leading out to it from the west.
		var level: float = PONDS[0][2]
		h = maxf(h, lerpf(level + 1.0, level - 5.0, smoothstep(6.5, 12.0, p.distance_to(MERE))))
		if p.x < MERE.x: h = maxf(h, lerpf(level + 0.6, level - 5.0, smoothstep(1.6, 5.0, absf(p.y - MERE.y + sin(p.x * 0.12) * 2.0))))
	var city := p.distance_to(CITY) + noise.get_noise_2d(p.x * 1.1, p.y * 1.1) * 10.0
	if city < 135.0: h = lerpf(CITY_LEVEL + noise.get_noise_2d(p.x * 0.9, p.y * 0.9 + 31.0) * 1.6, h, smoothstep(82.0, 135.0, city))
	var gate := p.distance_to(GATE)
	if gate < 92.0: h = lerpf(GATE_LEVEL, h, smoothstep(46.0, 92.0, gate))
	var stones := p.distance_to(HARPS)
	if stones < 60.0: h = lerpf(maxf(h, 24.0) + 3.0, h, smoothstep(26.0, 60.0, stones))
	if absf(p.x - CATACOMB.x) < 100.0 and absf(p.y - CATACOMB.y) < 90.0:
		var sdf := _rect_sdf(p, CATACOMB, CATACOMB_HALF)
		h = lerpf(CATACOMB_FLOOR + 2.0, h, smoothstep(14.0, 40.0, sdf))
		# Earth heaped to the eaves, cut open where the road goes in and comes out.
		var heap := CATACOMB_FLOOR + 7.5 * (1.0 - smoothstep(3.0, 26.0, sdf))
		var cut := 1.0 - smoothstep(5.0, 9.0, absf(p.y - CATACOMB.y))
		h = lerpf(maxf(h, heap), CATACOMB_FLOOR, cut * (1.0 - smoothstep(18.0, 40.0, sdf)))
		h = lerpf(CATACOMB_FLOOR, h, smoothstep(0.0, 2.0, sdf))
	return h

## Elliptical distance over a pond: < 1 is open water.
func _pond_e(p: Vector2, pond: Array) -> float:
	var q: Vector2 = (p - pond[0]) / pond[1]
	if absf(q.x) > 3.5 or absf(q.y) > 3.5: return 9.0
	return q.length() + noise.get_noise_2d(p.x * 1.3 + 900.0, p.y * 1.3) * 0.22

func _water_from(x: int, z: int, hit: Vector2) -> float:
	var level := super._water_from(x, z, hit)
	if z < HOME_SOUTH.x and x < HOME_EAST.x: return level
	for pond: Array in PONDS:
		if _pond_e(Vector2(x, z), pond) < 1.35: level = maxf(level, pond[2])
	return level

## The sea cliffs of the home shore; the frontier's coast is beaches but for the desert's.
func _apply_sea(p: Vector2, h: float) -> float:
	# Far inland the shore profile is above any ground: skip measuring the coast.
	if p.y > 900.0 or p.x > 1130.0: return h
	return super._apply_sea(p, h)

# --- Road grading ---------------------------------------------------------------

## The frontier roads' beds: segment rows (a, b, height at a, height at b), filed by
## MESA_CELL cell. Empty until the rivers are laid out, whose levels follow the raw land.
var bed_rows := PackedFloat32Array()
var bed_cells: Dictionary = {}
const BED_STEP := 3.0
## Level across this half width (m), eased into the land by the outer one.
const BED_HALF := Vector2(3.5, 16.0)

func _build_rivers() -> void:
	super._build_rivers()
	_grade_roads()

## Cuts and fills the land along every frontier road to a smoothed profile, so a road that
## climbs a ridge or drops to a ford can be walked the whole way.
func _grade_roads() -> void:
	var rows := PackedFloat32Array()
	for road: Array in F_PATHS:
		var points := _resample(_smooth(road[1]), BED_STEP)
		var bed := PackedFloat32Array()
		for p: Vector2 in points: bed.append(_expanded_height(p.x, p.y))
		for turn in 34:
			var next := bed.duplicate()
			for i in range(1, bed.size() - 1): next[i] = (bed[i - 1] + bed[i] * 2.0 + bed[i + 1]) * 0.25
			bed = next
		for i in points.size() - 1:
			var a: Vector2 = points[i]
			var b: Vector2 = points[i + 1]
			_file_cells(bed_cells, rows.size() / 6, a.min(b) - Vector2.ONE * BED_HALF.y, a.max(b) + Vector2.ONE * BED_HALF.y)
			rows.append_array([a.x, a.y, b.x, b.y, bed[i], bed[i + 1]])
	bed_rows = rows

func _landform_height(x: float, z: float) -> float:
	var h := super._landform_height(x, z)
	if z < HOME_SOUTH.x or bed_rows.is_empty(): return h
	var near: PackedInt32Array = bed_cells.get(Vector2i(floori(x / MESA_CELL), floori(z / MESA_CELL)), PackedInt32Array())
	if near.is_empty(): return h
	var p := Vector2(x, z)
	var best := BED_HALF.y
	var level := h
	for i in near:
		var k := i * 6
		var a := Vector2(bed_rows[k], bed_rows[k + 1])
		var b := Vector2(bed_rows[k + 2], bed_rows[k + 3])
		var t := _segment_t(p, a, b)
		var d := p.distance_to(a.lerp(b, t))
		if d < best:
			best = d
			level = lerpf(bed_rows[k + 4], bed_rows[k + 5], t)
	return lerpf(h, level, (1.0 - smoothstep(BED_HALF.x, BED_HALF.y, best)) * (1.0 - _home(p)))

# --- Biomes and plants ----------------------------------------------------------

func _biome_signals(x: float, z: float, h: float) -> PackedFloat32Array:
	var p := Vector2(x, z)
	var home := _home(p)
	if home >= 1.0: return super._biome_signals(x, z, h)
	var s := PackedFloat32Array()
	s.resize(Biomes.LANDFORM_COUNT)
	var r := _regions(p)
	var warp := noise.get_noise_2d(x * 1.6 + 611.0, z * 1.6 - 207.0)
	var bare := (1.0 - r.y) * (1.0 - r.z)
	s[Biomes.Landform.STEPPE] = 1.0
	s[Biomes.Landform.ELDER] = r.x
	# Around the giants' wood an ordinary forest, and copses in the prairie's hollows.
	var fringe := 1.0 - smoothstep(ELDER[2] + 10.0, ELDER[2] + 70.0, _segment_distance(p, ELDER[0], ELDER[1]) + warp * 60.0)
	var copse := smoothstep(0.33, 0.44, noise.get_noise_2d(x * 0.42 - 77.0, z * 0.42 + 310.0)) * 0.7 * smoothstep(130.0, 270.0, p.distance_to(HARPS + Vector2(0, 40)))
	s[Biomes.Landform.FOREST] = maxf(fringe, copse) * bare * (1.0 - r.x)
	s[Biomes.Landform.BLIGHT] = r.z
	var oasis := 1.0 - smoothstep(1.5, 2.3, _pond_e(p, PONDS[1]))
	s[Biomes.Landform.DESERT] = r.y * (1.0 - oasis)
	s[Biomes.Landform.WETLAND] = maxf(oasis, 1.0 - smoothstep(1.2, 1.9, _pond_e(p, PONDS[0])))
	s[Biomes.Landform.MOUNTAIN] = smoothstep(50.0, 66.0, h + warp * 8.0) * bare
	s[Biomes.Landform.HIGHLAND] = smoothstep(40.0, 52.0, h + warp * 6.0) * bare
	s[Biomes.Landform.RUINS] = (1.0 - smoothstep(18.0, 32.0, p.distance_to(HARPS) + warp * 9.0)) * 0.7
	if p.y < 900.0 and p.x < 1130.0:
		s[Biomes.Landform.SHORE] = (1.0 - smoothstep(-30.0, -8.0, _coast_distance(p) + warp * 6.0)) * (1.0 - smoothstep(SEA + 3.0, SEA + 8.0, h)) * bare
	if home > 0.0:
		var near := super._biome_signals(x, z, h)
		for i in s.size(): s[i] = lerpf(s[i], near[i], home)
	return s

func _plaza_weight(p: Vector2) -> float:
	var weight := super._plaza_weight(p)
	if p.y < HOME_SOUTH.x: return weight
	weight = maxf(weight, 1.0 - smoothstep(-0.5, 1.0, _rect_sdf(p, CATACOMB, CATACOMB_HALF + Vector2(9, 0)) + smoothstep(7.0, 9.0, absf(p.y - CATACOMB.y)) * 9.0 * float(absf(p.x - CATACOMB.x) > CATACOMB_HALF.x)))
	var avenue := maxf(absf(p.x - CITY.x) - 7.0, absf(p.y - (CITY.y + 26.0)) - 62.0)
	weight = maxf(weight, (1.0 - smoothstep(-1.0, 1.0, avenue + noise.get_noise_2d(p.x * 3.0, p.y * 3.0) * 6.0)) * 0.9)
	return maxf(weight, 1.0 - smoothstep(37.0, 40.0, p.distance_to(GATE) + noise.get_noise_2d(p.x * 4.0, p.y * 4.0) * 5.0))

## Dry thorn and aloe on the sand, burnt trees and glass shards on the blight.
func _native_plant(b: Biomes.Patch, p: Vector2, kind: String, pick: float) -> String:
	var stone := kind == "rock" or kind == "tripo-rock"
	if b.weight(Biomes.Biome.BLIGHT, p.x, p.y) > 0.45: return "shard" if stone else "husk"
	if b.weight(Biomes.Biome.DESERT, p.x, p.y) > 0.45: return "sandrock" if stone else ("aloe" if pick < 0.72 else "husk")
	return ""

## The giants of the wood, one to a 22 m cell, with glowing caps and ferns at their feet.
func _plan_extras(t: Chunks.Tile, trees: Array, rects: Array[Rect2], cover: Dictionary) -> void:
	if t.z0 < 400: return
	var b: Biomes.Patch = t.biome
	if b.weight(Biomes.Biome.ELDERWOOD, t.x0 + 16.0, t.z0 + 16.0) < 0.2 and b.weight(Biomes.Biome.WETLAND, t.x0 + 16.0, t.z0 + 16.0) < 0.2: return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed + 23, t.key.x, t.key.y])
	for k in 2:
		var p := Vector2(t.x0 + 5.0 + rng.randf() * 22.0, t.z0 + 2.0 + k * 16.0 + rng.randf() * 12.0)
		var size := rng.randf_range(2.5, 3.7)
		var roll := rng.randf()
		var turn := rng.randf() * TAU
		if b.weight(Biomes.Biome.ELDERWOOD, p.x, p.y) < 0.6 or _t_path(t, p.x, p.y) < 5.0 or _t_water_depth(t, p.x, p.y) > -1.0 or _clear(p, [], 2.0): continue
		var asset: String = ["seed_tree_b", "seed_tree_g", "seed_tree_k", "seed_tree_l"][int(roll * 4.0)]
		trees.append([asset, Transform3D(Basis(Vector3.UP, turn).scaled(Vector3(size, size * 0.92, size)), Vector3(p.x, _t_height(t, p.x, p.y) - 0.35 * size, p.y))])
		rects.append(Rect2(p - Vector2.ONE * 0.5 * size, Vector2.ONE * size).grow(0.3))
		cover[world_position_to_cell(Vector3(p.x, 0, p.y))] = "TREE"
	for k in 22:
		var p := Vector2(t.x0 + rng.randf() * 31.5, t.z0 + rng.randf() * 31.5)
		var fern := rng.randf() < 0.72
		var size := rng.randf_range(0.8, 1.7) if fern else rng.randf_range(0.5, 1.25)
		var turn := rng.randf() * TAU
		if b.weight(Biomes.Biome.ELDERWOOD, p.x, p.y) < 0.5 or _t_path(t, p.x, p.y) < 0.8 or _t_water_depth(t, p.x, p.y) > -0.3: continue
		if not fern and noise.get_noise_2d(p.x * 1.4 + 9.0, p.y * 1.4) < 0.0: continue
		trees.append(["fern_%d" % (k % 4) if fern else "glowcap_%d" % (k % 4), Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * size), Vector3(p.x, _t_height(t, p.x, p.y) - 0.05, p.y))])

func _plant_range(kind: String) -> float:
	return 75.0 if kind == "fern" or kind == "glowcap" else 0.0

func _plant_mesh(mesh_key: String) -> Mesh:
	var native := Kit.plant(mesh_key)
	return native if native else super._plant_mesh(mesh_key)

func _plant_material(kind: String) -> Material:
	var native := Kit.plant_material(kind)
	return native if native else super._plant_material(kind)

# --- World ------------------------------------------------------------------------

func _build_outlands(parent: Node3D) -> void:
	parent.add_child(structures)
	Sites.lay_out(self, structures)
	structures.start()

## The parent's lake, and every pond on a 2 m grid with the same water (or the miasma).
func _build_lake() -> void:
	super._build_lake()
	miasma_material = ShaderMaterial.new()
	miasma_material.shader = MIASMA_SHADER
	for i in PONDS.size():
		var pond: Array = PONDS[i]
		var center: Vector2 = pond[0]
		var half: Vector2 = pond[1] * 1.45
		var lo := Vector2i(((center - half) / 2.0).floor()) * 2
		var size := Vector2i((half).ceil()) + Vector2i(2, 2)
		var depths := PackedFloat32Array()
		var fades := PackedFloat32Array()
		for j in size.y:
			for k in size.x:
				var p := Vector2(lo.x + k * 2, lo.y + j * 2)
				depths.append(pond[2] - _expanded_height(p.x, p.y) if _pond_e(p, pond) < 1.35 else -10.0)
				fades.append(0.0)
		var sheet := Waterworks.new_sheet()
		Waterworks.add_grid(sheet, lo, 2, size, pond[2], depths, fades, -0.8)
		Waterworks.add_sheet(self, sheet, miasma_material if pond[3] == "miasma" else lake_material, "Pond_%d" % i)

func _apply_biome_maps() -> void:
	super._apply_biome_maps()
	# Dunes and ash run on past the field's edge instead of turning into green hills.
	for material in _field_materials(): material.set_shader_parameter("biome_outside", 0.0)

func _process(delta: float) -> void:
	super._process(delta)
	if player == null or structures == null: return
	var eye := Vector2(camera.position.x, camera.position.z)
	structures.update(eye, Vector2(player.position.x, player.position.z), delta)
	mood.update(self, delta)
	if horse: _update_horse()

## Inside the catacomb's walls.
func in_catacomb(p: Vector2) -> bool:
	return absf(p.x - CATACOMB.x) < CATACOMB_HALF.x and absf(p.y - CATACOMB.y) < CATACOMB_HALF.y

## Under the catacomb's lifted roof the camera looks down over the walls.
func _update_camera() -> void:
	if structures and player and not overview and srpg_saved.is_empty() and in_catacomb(Vector2(player.position.x, player.position.z)):
		var kept := Vector2(pitch, distance)
		pitch = maxf(pitch, 0.92)
		distance = minf(distance, 15.0)
		super._update_camera()
		pitch = kept.x
		distance = kept.y
		return
	super._update_camera()

func _region() -> String:
	var p := Vector2(player.position.x, player.position.z)
	if _home(p) > 0.5: return super._region()
	if in_catacomb(p): return "奈落の墓廊"
	if p.distance_to(GATE) < 60.0: return "蝕環の門"
	if _rect_sdf(p, F_MESAS[8][0], F_MESAS[8][1]) < 4.0: return "黒曜の砦"
	if p.distance_to(CITY) < 95.0: return "砂葬都市ザハル"
	if p.distance_to(MERE) < 58.0: return "月鏡の泉"
	if p.distance_to(HARPS) < 36.0: return "風哭きの列石"
	var r := _regions(p)
	if r.z > 0.5: return "冥蝕の荒野"
	if r.y > 0.5: return "琥珀の砂海"
	if r.x > 0.5: return "常夜の樹海"
	var hit := _river_at(p.x, p.y)
	if not hit.is_empty() and float(hit[2]) < (hit[0].widths as PackedFloat32Array)[hit[1]] + 6.0: return hit[0].name
	return "碧の海岸" if _coast_distance(p) > -30.0 else "灰風の大草原"

## Puts the explorer at a spot with everything around it loaded.
func travel_to(at: Vector2) -> void:
	var ridden: bool = horse != null and player.is_riding()
	player.position = Vector3(at.x, _surface(at.x, at.y) + 0.05, at.y)
	_warm_around_player()
	structures.warm(at)
	if horse and not ridden: _call_horse()
	_focus_player()
	_update_camera()

# --- Horse ----------------------------------------------------------------------

func _add_horse() -> void:
	horse = Horse.new()
	horse.name = "Horse"
	add_child(horse)
	player.ground_height = _surface
	player.unseated.connect(_on_unseated)
	_dye_horse()
	_call_horse()

## The horse wears the colours chosen for the current character.
func _dye_horse() -> void:
	var recipe: Dictionary = player.model.get_meta("field_recipe", {}).get("recipe", {}) if player.model else {}
	horse.dye(recipe.get("settings", {}))

## Open ground next to `at`, tried around it from the side given; Vector3.INF when hemmed in.
func _ground_beside(at: Vector3, side: Vector3, reach: float) -> Vector3:
	for turn: float in [0.0, PI, PI * 0.25, -PI * 0.25, PI * 0.75, -PI * 0.75, PI * 0.5, -PI * 0.5]:
		var way := side.rotated(Vector3.UP, turn)
		var last := at
		var open := true
		for step in 4:
			var next := at + way * reach * (step + 1) / 4.0
			if not _can_walk(next, last):
				open = false
				break
			last = next
		if open: return Vector3(last.x, _surface(last.x, last.z) + 0.05, last.z)
	return Vector3.INF

## Brings the riderless horse to the explorer's side; false when there is no room for it.
func _call_horse() -> bool:
	if player.is_riding(): return false
	var ahead: Vector3 = player.world_facing
	# Out of the way first, or it would block its own new place.
	var before := horse.position
	horse.position = Vector3.INF
	var at := _ground_beside(player.position, Vector3(-ahead.z, 0, ahead.x), 1.8)
	if not at.is_finite():
		horse.position = before
		return false
	var turn := Basis(Vector3.UP, atan2(ahead.x, ahead.z)) * Basis(Vector3.RIGHT, -Horse.slope(_surface, at, ahead))
	horse.transform = Transform3D(turn.scaled(Vector3.ONE * HORSE_SCALE), at)
	return true

func _horse_near() -> bool:
	return horse != null and horse.visible and player.position.distance_to(horse.position) < HORSE_REACH

func _toggle_ride() -> bool:
	var before: Vector3 = player.position
	if player.is_riding():
		var ahead: Vector3 = player.world_facing
		var at := _ground_beside(before, Vector3(ahead.z, 0, -ahead.x), 1.3)
		if not at.is_finite(): return false
		player.dismount(at)
		# A is also the guard: not until it is pressed again.
		guard_after_release = true
	elif not player.mount(horse): return false
	focus_shift += before - player.position
	move_speed = 0.0
	_sync_weapon_buttons()
	return true

## Switched to a character that cannot ride: it stands beside the horse.
func _on_unseated() -> void:
	var ahead: Vector3 = player.world_facing
	var at := _ground_beside(player.position, Vector3(ahead.z, 0, -ahead.x), 1.3)
	if at.is_finite(): player.position = at

func _update_horse() -> void:
	horse.visible = mode != "srpg"
	if mode != "explore": return
	if player.is_riding():
		prompt_text.text = "E / A  :  馬から降りる"
	elif _horse_near():
		prompt_text.text = "E / A  :  馬に乗る" if player.can_ride() else NO_RIDER
	if not player.is_riding():
		horse.advance(0, get_process_delta_time())
		horse.drape()

func _travel_speeds() -> Vector2:
	return HORSE_SPEEDS if horse and player.is_riding() else super._travel_speeds()

func _update_follow_focus(delta: float) -> void:
	focus_shift *= exp(-8.0 * delta)
	var raise := RIDER_RAISE if horse and player.is_riding() else 0.0
	focus.x = player.position.x + focus_shift.x
	focus.z = player.position.z + focus_shift.z
	focus.y = lerpf(focus.y, player.position.y + 1.0 + raise, 1.0 - exp(-10.0 * delta))

func _can_walk(p: Vector3, from: Vector3) -> bool:
	if not super._can_walk(p, from): return false
	if horse == null: return true
	if player.is_riding():
		var way := Vector2(p.x - from.x, p.z - from.z).normalized()
		return not _obstacle_at(Vector2(p.x, p.z) + way * HORSE_NOSE)
	# On foot the horse is in the way, but never holds whoever already stands against it.
	var at := Vector2(horse.position.x, horse.position.z)
	var gap := at.distance_to(Vector2(p.x, p.z))
	return gap > HORSE_GIRTH or gap >= at.distance_to(Vector2(from.x, from.z)) or not horse.visible

func _set_srpg_mode(on: bool) -> void:
	# Battles are fought on foot.
	if on and horse and player.is_riding() and not _toggle_ride(): player.dismount(player.position)
	super._set_srpg_mode(on)

func _input(event: InputEvent) -> void:
	var before: Node3D = player.model if player else null
	super._input(event)
	if horse and player.model != before: _dye_horse()

func _horse_input(event: InputEvent) -> bool:
	if horse == null or mode != "explore": return false
	event = GamepadInput.as_key(event, {JOY_BUTTON_A: KEY_E})
	if not (event is InputEventKey and event.pressed and not event.echo): return false
	if event.keycode == KEY_F: return _call_horse()
	return event.keycode == KEY_E and (player.is_riding() or _horse_near()) and _toggle_ride()

func _unhandled_input(event: InputEvent) -> void:
	if _horse_input(event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and mode == "explore":
		if event.keycode == KEY_F8:
			waystone = (waystone + 1) % WAYSTONES.size()
			travel_to(WAYSTONES[waystone][1])
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_F9:
			quality.cycle()
			get_viewport().set_input_as_handled()
			return
	super._unhandled_input(event)

func _setup_hud() -> void:
	super._setup_hud()
	for label: Label in hud.find_children("*", "Label", true, false):
		if label.text.begins_with("WASD"): label.text += "\nE / A : 馬に乗る・降りる（馬のそばで）　F : 馬を呼ぶ\nF8 : 次の土地へ移動　F9 : 画質切替（自動／低／中／高）"
