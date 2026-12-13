extends "res://scripts/world_jrpg/open_field_world.gd"
## JRPGWorldSample4: a wide open field (2560 m square, about ten times its first 800 m design).
## 風の草原 and 見晴らしの丘 in the south, 星見の湖 in the middle fed by 銀嶺川 from the
## 北嶺山脈, アステリア城 on its crag with the walled 城下町 below it, 蒼流川 running east off
## the sea cliffs into 群青の海, 断崖の台地 (a cliff-walled mesa), 竜骨の洞窟 cut into a hill at
## the mountains' foot, 古代樹 in the western woods and 黄昏の墓地 on a low hill.
## JRPGWorldSample2's explorer, camera, HUD, weather, streaming, water and vegetation are
## reused: only the layout tables, the landforms and the landmarks are replaced. Every
## layout constant carries a W_ prefix (the parent's constants cannot be overridden).

## Side of the streamed field (m).
const FIELD := 2560

# --- Layout -------------------------------------------------------------------
# The macro layout (coast, lake, rivers, mountains, ridges, woods, roads between places) is
# the original 800 m design scaled 3.2 times; each landmark (見晴らしの丘, the castle and its
# town, the graveyard, the ancient tree, the cave, the plateau) keeps its own size and
# was moved whole to its scaled spot.

const W_SPAWN := Vector2(1056, 2035)
const W_SPAWN_HILL := Vector2(1056, 2040)
const W_SPAWN_RISE := 14.0
const W_SPAWN_RADIUS := 60.0
const W_LAKE_CENTER := Vector2(1056, 1280)
const W_LAKE_RADIUS := Vector2(320, 198)
## Coastline from north to south; the sea lies on its east side and fills the south-east.
const W_COAST := [
	Vector2(3136, -832), Vector2(2560, -128), Vector2(2352, 352), Vector2(2278, 736), Vector2(2256, 1024),
	Vector2(2278, 1280), Vector2(2208, 1600), Vector2(2080, 1920), Vector2(1888, 2208), Vector2(1664, 2432),
	Vector2(1504, 2656), Vector2(1344, 3520),
]
## Sea cliffs line the coast between these z (north of them and south of them: beaches).
const W_SEA_CLIFFS := Vector4(192, 352, 1248, 1408)
## The castle crag and its town are JRPGWorldSample2's, moved by W_SHIFT (its castle is built
## by the parent and shifted; the town is laid out again at the same relative spots).
const W_CRAG := Vector2(1664, 1504)
const W_CRAG_TOP := 44.0
const W_SHIFT := W_CRAG - Vector2(205, 121)
const W_TOWN_RECT := Rect2(1639, 1529, 50, 54)
const W_TOWN_PLAZA := Vector2(1664, 1561)
## 断崖の台地: a mesa walled by cliffs on the north-east, one ramp up from the south-west.
const W_PLATEAU := Vector2(1920, 608)
const W_MILL := Vector2(1158, 1978)
const W_BEACON := Vector2(2050, 1910)
const W_SHRINE := Vector2(1940, 593)
const W_MAZE := [
	"###########",
	"#...#.....#",
	"#.#.#.###.#",
	"#.#...#...#",
	"#.###.#.###",
	"#...#...#.#",
	"###.#.###.#",
	"#...#.....#",
	"#.#########",
]
const W_GRAVEYARD := Vector2(480, 1792)
const W_GRAVE_HALF := Vector2(22, 16)
const W_ANCIENT := Vector2(352, 1152)
const W_ANCIENT_SCALE := 6.0
## 竜骨の洞窟: a passage cut north into a hill from CAVE_OUT (open air, where the cut starts) past
## the mouth to a round chamber at CAVE_END; rock slabs roof it from the mouth on.
const W_CAVE_HILL := Vector2(448, 528)
const W_CAVE_HILL_RISE := 38.0
const W_CAVE_HILL_RADIUS := 75.0
const W_CAVE_OUT := Vector2(461, 603)
const W_CAVE_MOUTH := Vector2(458, 577)
const W_CAVE_END := Vector2(448, 541)
const W_CAVE_HALF := 7.0
const W_CAVE_CHAMBER := 12.0
const W_CAVE_ROOF := 9.0
const W_WETLAND := Vector2(752, 1466)
const W_WETLAND_RADIUS := 100.0
const W_FARMLAND_CENTER := Vector2(1664, 1615)
const W_FARMLAND_HALF := Vector2(40, 22)
## Mesas: center, half extents, top height. 0: the castle crag, 1: 断崖の台地.
const W_MESAS := [
	[W_CRAG, Vector2(19, 17), W_CRAG_TOP],
	[W_PLATEAU, Vector2(45, 38), 40.0],
]
## Ramps: start, end (on top), half width, mesa index.
const W_RAMPS := [
	[Vector2(1664, 1554), Vector2(1664, 1519), 3.0, 0],
	[Vector2(1868, 682), Vector2(1904, 634), 4.5, 1],
]
## Rivers: control points (source first), half width at source and mouth, valley wall slope,
## valley width, fall step, the still water it ends in, name, and fords (points where a
## road crosses; the bed is wadeable there).
const W_RIVERS := [
	[[Vector2(960, 128), Vector2(954, 256), Vector2(976, 416), Vector2(1011, 592), Vector2(1043, 768), Vector2(1062, 928), Vector2(1069, 1104)],
		4.0, 7.0, 0.8, 16.0, 5.0, LAKE, "銀嶺川", [Vector2(1059, 915)]],
	[[Vector2(1318, 1280), Vector2(1440, 1254), Vector2(1600, 1232), Vector2(1792, 1197), Vector2(1984, 1174), Vector2(2176, 1158), Vector2(2384, 1158)],
		9.0, 12.0, 0.3, 32.0, 4.0, SEA, "蒼流川", [Vector2(1574, 1235)]],
]
## Dirt roads: half width, control points (smoothed with Catmull-Rom).
const W_PATHS := [
	# 0: spawn across 風の草原 to the town gate.
	[2.3, [Vector2(1056, 2029), Vector2(1158, 1978), Vector2(1296, 1942), Vector2(1424, 1923), Vector2(1536, 1915), Vector2(1610, 1860), Vector2(1645, 1760), Vector2(1652, 1660), Vector2(1662, 1624), Vector2(1664, 1611), Vector2(1664, 1597), Vector2(1664, 1587)]],
	# 1-4: main street, cross streets and the lanes out to the farms (JRPGWorldSample2's, shifted).
	[2.6, [Vector2(1664, 1589), Vector2(1664, 1511)]],
	[1.5, [Vector2(1642, 1573), Vector2(1686, 1573)]],
	[1.4, [Vector2(1643, 1543), Vector2(1685, 1543)]],
	[1.3, [Vector2(1664, 1594), Vector2(1649, 1597), Vector2(1631, 1601)]],
	[1.3, [Vector2(1664, 1594), Vector2(1679, 1597), Vector2(1697, 1601)]],
	# 6: spawn to the graveyard gate.
	[1.7, [Vector2(1056, 2029), Vector2(960, 1990), Vector2(832, 1939), Vector2(710, 1882), Vector2(624, 1830), Vector2(504, 1794)]],
	# 7: spawn past the lake's south-west shore and the wetland to the ancient tree.
	[1.8, [Vector2(1056, 2029), Vector2(1030, 1888), Vector2(986, 1754), Vector2(912, 1638), Vector2(800, 1584), Vector2(678, 1536), Vector2(592, 1446), Vector2(560, 1376), Vector2(480, 1264), Vector2(374, 1168)]],
	# 8: north through the western woods to the cave.
	[1.6, [Vector2(560, 1376), Vector2(582, 1216), Vector2(570, 1024), Vector2(531, 880), Vector2(490, 740), Vector2(464, 611), Vector2(461, 599)]],
	# 9: up the lake's east shore, over the 蒼流川 ford, to the plateau ramp.
	[1.9, [Vector2(1424, 1923), Vector2(1446, 1760), Vector2(1478, 1600), Vector2(1498, 1440), Vector2(1530, 1312), Vector2(1574, 1235), Vector2(1616, 1126), Vector2(1670, 1011), Vector2(1728, 915), Vector2(1800, 790), Vector2(1868, 682), Vector2(1886, 658), Vector2(1904, 634)]],
	# 10: along the north shore from the cave road over the 銀嶺川 ford to the east road.
	[1.5, [Vector2(531, 880), Vector2(672, 934), Vector2(832, 960), Vector2(960, 947), Vector2(1059, 915), Vector2(1184, 947), Vector2(1344, 1018), Vector2(1504, 1088), Vector2(1616, 1126)]],
	# 11: mountain trail up beside the 銀嶺川 falls.
	[1.2, [Vector2(1059, 915), Vector2(1107, 800), Vector2(1107, 656), Vector2(1082, 512), Vector2(1062, 410)]],
	[1.8, [Vector2(1536, 1915), Vector2(1690, 1940), Vector2(1830, 1880), Vector2(1960, 1892), W_BEACON]],
	[1.5, [Vector2(986, 1754), Vector2(1050, 1640), Vector2(1030, 1540), Vector2(1056, 1490)]],
	[1.4, [Vector2(1664, 1594), Vector2(1722, 1612), Vector2(1815, 1710), Vector2(1830, 1880)]],
	[1.5, [Vector2(1904, 634), Vector2(1900, 633), Vector2(1900, 623)]],
]
## Crop fields outside the town walls: center, half extents.
const W_FIELDS := [
	[Vector2(1128, 1969), Vector2(9, 6)], [Vector2(1185, 1990), Vector2(10, 7)],
	[Vector2(1643, 1609), Vector2(8, 6)], [Vector2(1683, 1609), Vector2(8, 6)],
	[Vector2(1633, 1623), Vector2(6, 5)], [Vector2(1691, 1623), Vector2(7, 5)],
]
## Cobbled plazas: center, radius.
const W_PLAZAS := [[W_CRAG, 10.0], [W_TOWN_PLAZA, 8.0]]
## Open ground kept free of trees and boulders: center, radius.
const W_CLEARINGS := [
	[W_MILL, 24.0], [W_BEACON, 19.0], [W_PLATEAU, 37.0],
	[W_SPAWN_HILL, 9.0], [W_SPAWN, 7.0], [W_SPAWN + Vector2(3, -9), 14.0], [W_CRAG, 22.0], [W_SHIFT + Vector2(205, 172), 40.0],
	[W_SHIFT + Vector2(205, 228), 32.0], [W_GRAVEYARD, 30.0], [W_ANCIENT, 26.0], [W_CAVE_OUT, 10.0], [W_CAVE_MOUTH, 12.0],
	[W_CAVE_END, 15.0], [Vector2(453, 559), 11.0], [Vector2(1059, 915), 8.0], [Vector2(1574, 1235), 8.0], [Vector2(1062, 410), 8.0],
]
## Ridges: start, end, half width, crest height.
const W_RIDGES := [
	[Vector2(96, 384), Vector2(192, 1056), 144.0, 27.0],
	[Vector2(800, 2240), Vector2(192, 2496), 112.0, 15.0],
]
## 北嶺山脈 inside the field and the far ranges around it: position, height, radius.
const W_PEAKS := [
	[Vector2(640, 96), 136.0, 416.0], [Vector2(1376, 48), 178.0, 480.0], [Vector2(2048, 160), 128.0, 384.0],
	[Vector2(1056, -960), 352.0, 800.0], [Vector2(384, -704), 225.0, 608.0], [Vector2(1792, -800), 262.0, 640.0],
	[Vector2(-384, -384), 180.0, 640.0], [Vector2(-640, 800), 135.0, 640.0], [Vector2(-576, 1792), 105.0, 640.0],
	[Vector2(2496, -512), 195.0, 576.0], [Vector2(-480, 2816), 90.0, 640.0],
]
## Woodland regions as capsules (start, end, radius).
const W_WOODS := [
	[Vector2(675, 1190), Vector2(690, 1440), 86.0],
	[Vector2(1240, 1660), Vector2(1350, 1850), 88.0],
	[Vector2(1780, 1520), Vector2(1970, 1780), 105.0],
	[Vector2(192, 800), Vector2(384, 1536), 240.0], [Vector2(64, 640), Vector2(896, 624), 160.0],
	[Vector2(1216, 688), Vector2(1696, 768), 144.0], [Vector2(96, 2048), Vector2(384, 2496), 192.0],
	[Vector2(1216, 2432), Vector2(1536, 2528), 128.0], [Vector2(-64, 288), Vector2(2496, 224), 176.0],
]
## Deep-forest core around the ancient tree.
const W_DEEP_CORE := [Vector2(224, 928), Vector2(320, 1376)]
## View corridors kept free of trees: from, to, half width at each end.
const W_SIGHTLINES := [
	[W_SPAWN_HILL + Vector2(-4, 14), W_CRAG, 30.0, 60.0],
	[Vector2(1056, 2027), Vector2(1056, 1056), 24.0, 60.0],
	[Vector2(1504, 1104), W_PLATEAU, 14.0, 30.0],
	[Vector2(570, 1056), W_CAVE_MOUTH, 10.0, 18.0],
]
## Named viewpoints (from, look-at); `from` heights are above the ground or water.
const W_SHOTS := {
	"mill": [Vector3(1130, 3, 1997), Vector3(1158, 21, 1963)],
	"beacon": [Vector3(2018, 5, 1924), Vector3(2050, 15, 1910)],
	"maze": [Vector3(1902, 48, 654), Vector3(1920, 40, 608)],
	"hero": [Vector3(1052, 5.0, 2054), Vector3(1664, 40, 1504)],
	"plains": [Vector3(1152, 2.5, 1984), Vector3(1056, 20, 1280)],
	"lake": [Vector3(1000, 2.2, 1515), Vector3(1056, 40, 800)],
	"castle": [Vector3(1664, 2.0, 1644), Vector3(1664, 45, 1504)],
	"cave": [Vector3(468, 2.0, 625), Vector3(454, 22, 563)],
	"graveyard": [Vector3(530, 2.5, 1810), Vector3(480, 12, 1788)],
	"ancient_tree": [Vector3(368, 1.8, 1174), Vector3(352, 30, 1152)],
	"cliffs": [Vector3(1850, 3.0, 718), Vector3(1920, 38, 608)],
	"mountain": [Vector3(1056, 4.0, 960), Vector3(1376, 176, 48)],
	"falls": [Vector3(1088, 3.0, 864), Vector3(998, 30, 512)],
	"river_mouth": [Vector3(2208, 8.0, 1344), Vector3(2278, 4, 1158)],
	"coast": [Vector3(1920, 4.0, 2048), Vector3(2240, 2, 1792)],
}
## Place names over the landmarks: text, position, height above the ground or water.
const W_LABELS := [
	["麦風の村", W_MILL, 18.0], ["潮待ちの灯台", W_BEACON, 25.0],
	["アステリア城", W_CRAG, 44.0], ["城下町アステリア", W_TOWN_PLAZA, 16.0], ["星見の湖", Vector2(960, 1344), 6.0],
	["竜骨の洞窟", W_CAVE_MOUTH, 14.0], ["黄昏の墓地", W_GRAVEYARD, 14.0], ["古代樹ユグラ", W_ANCIENT, 12.0],
	["星環の迷宮", W_PLATEAU, 13.0], ["見晴らしの丘", W_SPAWN_HILL, 9.0], ["北嶺山脈", Vector2(1376, 128), 24.0],
	["銀嶺川", Vector2(1018, 640), 10.0], ["蒼流川", Vector2(1888, 1184), 8.0], ["群青の海", Vector2(2368, 1920), 8.0],
	["風の草原", Vector2(1344, 2112), 6.0],
]
## Tiles of the landmarks built on the visual heights at start-up: castle and town, the
## graveyard, the cave, the ancient tree.
const W_LANDMARK_AREAS := [Rect2(1599, 1474, 130, 175), Rect2(450, 1767, 60, 55), Rect2(418, 513, 70, 100), Rect2(322, 1122, 60, 60)]

## Cave floor height at CAVE_OUT (worked out in _ready, before streaming starts).
var cave_floor := 18.0
## Will-o'-wisps over the graveyard and motes around the ancient tree: node, base height, phase.
var floaters: Array = []

func _init() -> void:
	field_size = FIELD
	mesa_rows = _rows(W_MESAS)
	ramp_rows = _rows(W_RAMPS)
	ridge_rows = _rows(W_RIDGES)
	peak_rows = _rows(W_PEAKS)
	wood_rows = _rows(W_WOODS)
	sightline_rows = _rows(W_SIGHTLINES)
	plaza_rows = _rows(W_PLAZAS)
	field_rows = _rows(W_FIELDS)
	open_rows = _rows(W_CLEARINGS)
	for shot: Array in W_SHOTS.values():
		var from: Vector3 = shot[0]
		open_rows.append_array([from.x, from.z, 7.0])
	sea_polygon = PackedVector2Array(W_COAST + [Vector2(960, 5120), Vector2(7040, 5120), Vector2(7040, -3840), Vector2(3136, -3840)])

func _ready() -> void:
	# The cave floor is read by the height field, so it is fixed before any tile is generated.
	noise.seed = world_seed
	noise.frequency = 0.025
	noise.fractal_octaves = 3
	cave_floor = _ground(W_CAVE_OUT) - 0.3
	super._ready()
	# The parent's 1200 m far plane would cut the field (and the overview) off well short of its far side.
	camera.far = FIELD * 1.5
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--view=") and W_SHOTS.has(arg.get_slice("=", 1)): _shot(arg.get_slice("=", 1))

# --- Height field -------------------------------------------------------------

func _landform_height(x: float, z: float) -> float:
	return _cave_cut(Vector2(x, z), super._landform_height(x, z))

func _town_mask(p: Vector2) -> float:
	var dx := absf(p.x - W_CRAG.x) + noise.get_noise_2d(p.x * 1.5 + 300.0, p.y * 1.5) * 4.0
	return (1.0 - smoothstep(30.0, 42.0, dx)) * smoothstep(W_CRAG.y - 3.0, W_CRAG.y + 13.0, p.y) * (1.0 - smoothstep(W_CRAG.y + 107.0, W_CRAG.y + 137.0, p.y))

func _town_height(p: Vector2) -> float:
	return 13.5 + 10.5 * (1.0 - smoothstep(W_TOWN_RECT.position.y, W_TOWN_RECT.position.y + 86.0, p.y)) + noise.get_noise_2d(p.x * 2.0, p.y * 2.0 - 60.0) * 0.4

## Macro terrain: the swelling plain carrying 見晴らしの丘, the graveyard hill, the cave hill,
## the ancient tree's knoll, the west and south-west ridges, the wetland, the northern
## foothills and 北嶺山脈, with a rim of hills at the field edge, then the coast.
func _ground(p: Vector2) -> float:
	var h := 16.0 + noise.get_noise_2d(p.x * 0.22, p.y * 0.22) * 5.0 + noise.get_noise_2d(p.x * 1.4 + 500.0, p.y * 1.4 - 300.0) * 1.2
	h += W_SPAWN_RISE * _dome(p.distance_to(W_SPAWN_HILL) / W_SPAWN_RADIUS)
	for i in ridge_rows.size() / 6:
		h += _ridge(p, i)
	h += 7.0 * _dome(p.distance_to(W_GRAVEYARD) / 48.0)
	h += W_CAVE_HILL_RISE * _dome(p.distance_to(W_CAVE_HILL) / W_CAVE_HILL_RADIUS)
	h += 4.0 * _dome(p.distance_to(W_ANCIENT) / 32.0)
	h -= 4.0 * _dome(p.distance_to(W_WETLAND) / W_WETLAND_RADIUS)
	var north := 1.0 - smoothstep(-32.0, 608.0, p.y)
	var crest := 1.0 - absf(noise.get_noise_2d(p.x * 0.45 + 77.0, p.y * 1.1))
	h += north * north * (26.0 + crest * 34.0)
	h += _peaks(p)
	var edge := minf(minf(p.x, FIELD - p.x), minf(FIELD - p.y, p.y + 128.0))
	var rim := 1.0 - smoothstep(-20.0, 110.0, edge)
	h += rim * rim * (20.0 + noise.get_noise_2d(p.x * 0.7, p.y * 0.7 + 99.0) * 12.0) + maxf(0.0, -edge) * 0.08
	return _apply_sea(p, h)

func _coast_distance(p: Vector2) -> float:
	var best := INF
	for i in W_COAST.size() - 1:
		best = minf(best, _segment_distance(p, W_COAST[i], W_COAST[i + 1]))
	var side := 1.0 if Geometry2D.is_point_in_polygon(p, sea_polygon) else -1.0
	return best * side + noise.get_noise_2d(p.x * 0.8 + 1700.0, p.y * 0.8) * 7.0

## As the parent's, with the sea cliffs along the north-east coast (W_SEA_CLIFFS).
func _apply_sea(p: Vector2, h: float) -> float:
	var d := _coast_distance(p)
	var seabed := maxf(SEA + 1.0 - d * 0.14, SEA - 24.0)
	var land := SEA + 1.0 - d * 0.05 + maxf(-d - 18.0, 0.0) * 0.45 + maxf(-d - 60.0, 0.0) * 2.0
	var beach := minf(h, seabed if d > 0.0 else land)
	var cliff_foot := minf(seabed, SEA - 2.5)
	var cliff := minf(h, lerpf(cliff_foot, h, 1.0 - smoothstep(-6.0, -1.0, d)))
	return lerpf(beach, cliff, smoothstep(W_SEA_CLIFFS.x, W_SEA_CLIFFS.y, p.y) * (1.0 - smoothstep(W_SEA_CLIFFS.z, W_SEA_CLIFFS.w, p.y)))

func _lake_e(p: Vector2) -> float:
	return ((p - W_LAKE_CENTER) / W_LAKE_RADIUS).length() + noise.get_noise_2d(p.x * 0.6 + 900.0, p.y * 0.6) * 0.16

## 0..1: inside the cave's cut (the passage capsule and the round chamber).
func _cave_mask(p: Vector2) -> float:
	var d := _segment_distance(p, W_CAVE_OUT, W_CAVE_END)
	var m := 1.0 - smoothstep(W_CAVE_HALF, W_CAVE_HALF + 3.0, d)
	return maxf(m, 1.0 - smoothstep(W_CAVE_CHAMBER, W_CAVE_CHAMBER + 3.0, p.distance_to(W_CAVE_END)))

## The cave floor, rising gently from CAVE_OUT to the chamber.
func _cave_floor_at(p: Vector2) -> float:
	return cave_floor + 1.5 * _segment_t(p, W_CAVE_OUT, W_CAVE_END)

## Cuts the cave passage and chamber down to the floor; its walls are near-vertical rock.
func _cave_cut(p: Vector2, h: float) -> float:
	if p.distance_to(W_CAVE_END) > 80.0: return h
	var m := _cave_mask(p)
	if m <= 0.0: return h
	return minf(h, lerpf(h, _cave_floor_at(p), m))

func _biome_signals(x: float, z: float, h: float) -> PackedFloat32Array:
	var p := Vector2(x, z)
	var warp := noise.get_noise_2d(x * 1.6 + 611.0, z * 1.6 - 207.0) + noise.get_noise_2d(x * 4.0 - 90.0, z * 4.0 + 33.0) * 0.35
	var s := PackedFloat32Array()
	s.resize(Biomes.LANDFORM_COUNT)
	var town := 1.0 - smoothstep(-2.0, 6.0, _rect_sdf(p, W_TOWN_RECT.get_center(), W_TOWN_RECT.size * 0.5 + Vector2(3, 3)) + warp * 4.0)
	s[Biomes.Landform.SETTLEMENT] = maxf(town, _mesa_mask(p, 0))
	# The graveyard and the trampled ground before the cave read as bare, stony ground.
	var graves := 1.0 - smoothstep(26.0, 38.0, p.distance_to(W_GRAVEYARD) + warp * 6.0)
	var cave := 1.0 - smoothstep(8.0, 16.0, _segment_distance(p, W_CAVE_OUT, W_CAVE_END) + warp * 4.0)
	s[Biomes.Landform.RUINS] = maxf(graves, cave)
	s[Biomes.Landform.FARMLAND] = maxf(_field_weight(p), 1.0 - smoothstep(-4.0, 8.0, _rect_sdf(p, W_FARMLAND_CENTER, W_FARMLAND_HALF) + warp * 6.0))
	var e := ((p - W_LAKE_CENTER) / W_LAKE_RADIUS).length() + warp * 0.07
	s[Biomes.Landform.SHORE] = (1.0 - smoothstep(1.0, 1.25, e)) * (1.0 - smoothstep(LAKE + 3.0, LAKE + 7.0, h))
	var coast := (1.0 - smoothstep(-30.0, -8.0, _coast_distance(p) + warp * 6.0)) * (1.0 - smoothstep(SEA + 3.0, SEA + 8.0, h))
	s[Biomes.Landform.SHORE] = maxf(s[Biomes.Landform.SHORE], coast)
	s[Biomes.Landform.WETLAND] = 1.0 - smoothstep(W_WETLAND_RADIUS * 0.65, W_WETLAND_RADIUS * 1.05, p.distance_to(W_WETLAND) + warp * 20.0)
	s[Biomes.Landform.MOUNTAIN] = smoothstep(44.0, 58.0, h + warp * 8.0)
	var forest := 0.0
	for k in range(0, wood_rows.size(), 5):
		var radius := wood_rows[k + 4]
		var d := _segment_distance(p, Vector2(wood_rows[k], wood_rows[k + 1]), Vector2(wood_rows[k + 2], wood_rows[k + 3]))
		forest = maxf(forest, 1.0 - smoothstep(radius * 0.55, radius, d + warp * 30.0))
	s[Biomes.Landform.FOREST] = forest
	s[Biomes.Landform.DEEP] = 1.0 - smoothstep(30.0, 90.0, _segment_distance(p, W_DEEP_CORE[0], W_DEEP_CORE[1]) + warp * 25.0)
	s[Biomes.Landform.HIGHLAND] = maxf(_mesa_mask(p, 1), smoothstep(38.0, 48.0, h + warp * 6.0))
	return s

# --- Rivers and roads -----------------------------------------------------------

## The parent's river layout (stepped water profile, falls, ribbon fades) over W_RIVERS, with
## a ford wherever a road crosses (W_RIVERS' last column) besides the one in the longest reach.
func _build_rivers() -> void:
	for spec: Array in W_RIVERS:
		var points := _resample(_smooth(spec[0]), 1.0)
		var count := points.size()
		var step: float = spec[5]
		var end: float = spec[6]
		var widths := PackedFloat32Array()
		var levels := PackedFloat32Array()
		var run := LAKE if end == SEA else INF
		for i in count:
			var c: Vector2 = points[i]
			var width: float = lerpf(spec[1], spec[2], float(i) / (count - 1)) * lerpf(0.45, 1.0, smoothstep(0.0, 16.0, i))
			var side := _river_side(points, i) * width
			var bank := minf(_landform_height(c.x, c.y), minf(_landform_height(c.x + side.x, c.y + side.y), _landform_height(c.x - side.x, c.y - side.y)))
			if end == SEA and _lake_e(c) < 1.5: bank = LAKE + 0.6
			run = minf(run, bank - 0.6)
			widths.append(width)
			levels.append(maxf(end, end + floorf((run - end) / step + 0.001) * step))
		var fords: Array[int] = []
		var longest := 0
		var start := -1
		var middle := -1.0
		for i in count + 1:
			var usable := i < count and levels[i] > end + 0.01 and _lake_e(points[i]) > 1.3 and _coast_distance(points[i]) < -12.0
			if usable and start >= 0 and is_equal_approx(levels[i], levels[start]): continue
			if start >= 0 and i - start > longest:
				longest = i - start
				middle = start + longest * 0.5
			start = i if usable else -1
		if middle >= 0.0: fords.append(int(middle))
		for at: Vector2 in spec[8]:
			var nearest := 0
			for i in count:
				if (points[i] as Vector2).distance_to(at) < (points[nearest] as Vector2).distance_to(at): nearest = i
			fords.append(nearest)
		var depths := PackedFloat32Array()
		var foams := PackedFloat32Array()
		var fades := PackedFloat32Array()
		var foam := 0.0
		for i in count:
			var c: Vector2 = points[i]
			var near := INF
			for f in fords: near = minf(near, absf(i - f))
			depths.append(lerpf(2.4, 0.6, 1.0 - smoothstep(3.0, 6.0, near)))
			if i > 0: foam = maxf(foam - 0.14, clampf((levels[i - 1] - levels[i]) / 3.0, 0.0, 1.0))
			foams.append(foam)
			var spring := 1.0 if end == SEA else smoothstep(0.0, 5.0, i)
			fades.append(spring * smoothstep(0.75, 0.98, _lake_e(c)) * (1.0 - smoothstep(2.0, 14.0, _coast_distance(c))))
		rivers.append({"name": spec[7], "points": points, "widths": widths, "levels": levels, "depths": depths,
			"foams": foams, "fades": fades, "slope": spec[3], "valley": spec[4], "ford": float(fords[0]) if not fords.is_empty() else -100.0})
		var falls := 0
		for i in range(1, count):
			if levels[i] < levels[i - 1]: falls += 1
		var spots := fords.map(func(f: int) -> String: return "%s (%.1f m)" % [points[f], levels[f]])
		print("[JRPGWorld4] River ", spec[7], ": ", count, " m, ", falls, " falls, ", levels[0], " m -> ", levels[count - 1], " m, fords at ", ", ".join(PackedStringArray(spots)))
	_index_rivers()

func _build_paths() -> void:
	for path: Array in W_PATHS:
		var half: float = path[0]
		var dense := _smooth(path[1])
		path_points.append(dense)
		for i in dense.size() - 1:
			var a: Vector2 = dense[i]
			var b: Vector2 = dense[i + 1]
			var lo := Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2(6, 6)
			var hi := Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2(6, 6)
			var box_lo := Vector2i(maxi(0, floori(lo.x)), maxi(0, floori(lo.y)))
			var box_hi := Vector2i(mini(extent, ceili(hi.x)), mini(extent, ceili(hi.y)))
			_bucket(path_buckets, path_rows.size() / PATH_ROW, box_lo, box_hi)
			path_rows.append_array([box_lo.x, box_lo.y, box_hi.x, box_hi.y, a.x, a.y, b.x, b.y, half])

# --- Water ----------------------------------------------------------------------

## The lake surface over W_LAKE's basin (the parent's streamed build, on a 4 m grid: the lake is large).
func _build_lake() -> void:
	lake_material = ShaderMaterial.new()
	lake_material.shader = LAKE_SHADER
	var step := 4
	var reach := W_LAKE_RADIUS * 1.4
	var lo := Vector2i(maxi(0, floori((W_LAKE_CENTER.x - reach.x) / step)), maxi(0, floori((W_LAKE_CENTER.y - reach.y) / step))) * step
	var hi := Vector2i(mini(extent / step, ceili((W_LAKE_CENTER.x + reach.x) / step)), mini(extent / step, ceili((W_LAKE_CENTER.y + reach.y) / step))) * step
	var size := (hi - lo) / step + Vector2i.ONE
	var grid := _water_grid(lo, step, size, LAKE, true)
	var depths: PackedFloat32Array = grid[0]
	var fades: PackedFloat32Array = grid[1]
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	for j in size.y:
		for i in size.x:
			var k := j * size.x + i
			vertices.append(Vector3(lo.x + i * step, LAKE, lo.y + j * step))
			normals.append(Vector3.UP)
			colors.append(Color(clampf(depths[k] / 8.0, 0.0, 1.0), fades[k], 0))
	var indices := PackedInt32Array()
	for j in size.y - 1:
		for i in size.x - 1:
			var k := j * size.x + i
			if maxf(maxf(depths[k], depths[k + 1]), maxf(depths[k + size.x], depths[k + size.x + 1])) < -1.5: continue
			indices.append_array([k, k + 1, k + size.x, k + 1, k + size.x + 1, k + size.x])
	var water := MeshInstance3D.new()
	water.name = "Lake"
	water.mesh = _array_mesh(vertices, normals, colors, indices, lake_material)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)

## 群青の海: a 4 m grid over the coastal strip of the field (the coast lies far east of the
## parent's 400 m square) plus a coarse 16 m sheet out to the horizon.
func _build_sea() -> void:
	sea_material = ShaderMaterial.new()
	sea_material.shader = LAKE_SHADER
	sea_material.set_shader_parameter("shallow", Color(0.52, 0.88, 0.80))
	sea_material.set_shader_parameter("mid", Color(0.22, 0.66, 0.76))
	sea_material.set_shader_parameter("deep", Color(0.08, 0.42, 0.70))
	sea_material.set_shader_parameter("abyss", Color(0.04, 0.26, 0.56))
	sea_material.set_shader_parameter("band_depths", Vector3(0.8, 2.6, 7.0))
	sea_material.set_shader_parameter("wave_size", 2.2)
	sea_material.set_shader_parameter("surf", 1.0)
	# The fine grid covers x from fine_lo to the field's east edge (every coast point lies east of it).
	# fine_lo sits on the coarse grid (-480 + 16 k), so the two meet without overlap.
	var fine_lo := 1520
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for grid: Array in [[Vector2i(fine_lo, 0), 4, Vector2i((extent - fine_lo) / 4 + 1, extent / 4 + 1)], [Vector2i(-480, -480), 16, Vector2i((extent + 960) / 16 + 1, (extent + 960) / 16 + 1)]]:
		var lo: Vector2i = grid[0]
		var step: int = grid[1]
		var count: Vector2i = grid[2]
		var base := vertices.size()
		var data := _water_grid(lo, step, count, SEA, false)
		var depths: PackedFloat32Array = data[0]
		var fades: PackedFloat32Array = data[1]
		for j in count.y:
			for i in count.x:
				var k := j * count.x + i
				vertices.append(Vector3(lo.x + i * step, SEA, lo.y + j * step))
				normals.append(Vector3.UP)
				colors.append(Color(clampf(depths[k] / 8.0, 0.0, 1.0), fades[k], 0))
		for j in count.y - 1:
			for i in count.x - 1:
				var x0 := lo.x + i * step
				var z0 := lo.y + j * step
				# The coarse sheet only covers what lies outside the fine grid.
				if step > 4 and x0 >= fine_lo and x0 + step <= extent and z0 >= 0 and z0 + step <= extent: continue
				var k := j * count.x + i
				if maxf(maxf(depths[k], depths[k + 1]), maxf(depths[k + count.x], depths[k + count.x + 1])) < -0.6: continue
				indices.append_array([base + k, base + k + 1, base + k + count.x, base + k + 1, base + k + count.x + 1, base + k + count.x])
	var water := MeshInstance3D.new()
	water.name = "Sea"
	water.mesh = _array_mesh(vertices, normals, colors, indices, sea_material)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)

# --- World ----------------------------------------------------------------------

func _build_world() -> void:
	var started := Time.get_ticks_msec()
	terrain_material = ShaderMaterial.new()
	terrain_material.shader = TERRAIN_SHADER
	lamp_material = Props.flat(Color("ffd58a"), 0.5, Color("ffb54d"))
	chunks.prefetch(_landmark_tiles())
	var prefetched := Time.get_ticks_msec()
	_build_far_terrain()
	_build_lake()
	_build_sea()
	_build_river_meshes()
	var landmarks := Node3D.new()
	landmarks.name = "Landmarks"
	add_child(landmarks)
	_build_w_castle(landmarks)
	_build_w_town(landmarks)
	_build_graveyard(landmarks)
	_build_cave(landmarks)
	_build_ancient_tree(landmarks)
	_build_w_roadside(landmarks)
	_build_frontier(landmarks)
	_index_obstacles()
	obstacles_ready = true
	_build_cliffs()
	terrain_root = Node3D.new()
	terrain_root.name = "Terrain"
	add_child(terrain_root)
	field_root = Node3D.new()
	field_root.name = "Field"
	add_child(field_root)
	meadow_root = Node3D.new()
	meadow_root.name = "Meadow"
	add_child(meadow_root)
	_build_labels(landmarks)
	_apply_biome_maps()
	_preload_vegetation()
	print("[JRPGWorld4] Built the fixed world in ", Time.get_ticks_msec() - started, " ms (landmark tiles ", prefetched - started, " ms); seed=", world_seed)

func _landmark_tiles() -> Array[Vector2i]:
	var areas: Array = W_LANDMARK_AREAS.duplicate()
	areas.append_array([Rect2(1890, 580, 60, 55), Rect2(1135, 1955, 46, 46), Rect2(2030, 1890, 40, 40)])
	for entry: Array in W_LABELS: areas.append(Rect2(entry[1], Vector2.ONE))
	var keys: Array[Vector2i] = []
	for area: Rect2 in areas:
		for kz in range(floori(area.position.y / CHUNK), floori(area.end.y / CHUNK) + 1):
			for kx in range(floori(area.position.x / CHUNK), floori(area.end.x / CHUNK) + 1):
				var key := Vector2i(kx, kz)
				if chunks.in_field(key) and not key in keys: keys.append(key)
	return keys

## JRPGWorldSample2's castle: it stands on a level crag top at the same height, so it is built
## at its own spot and moved by W_SHIFT with its obstacles.
func _build_w_castle(parent: Node3D) -> void:
	var shifted := Node3D.new()
	shifted.name = "AsteriaCastle"
	shifted.position = Vector3(W_SHIFT.x, W_CRAG_TOP - CRAG_TOP, W_SHIFT.y)
	parent.add_child(shifted)
	var first := obstacles.size()
	_build_castle(shifted)
	for i in range(first, obstacles.size()):
		var rect := obstacles[i]
		rect.position += W_SHIFT
		obstacles[i] = rect

## The walled castle town (JRPGWorldSample2's layout, at W_SHIFT), on the slope below the crag.
func _build_w_town(parent: Node3D) -> void:
	var root := Node3D.new()
	root.name = "CastleTown"
	parent.add_child(root)
	var o := W_SHIFT
	var stone := Props.rock_material(Color("cfc8b8"), 0.3)
	var slate := Props.flat(Color("4a5d78"), 0.7)
	var brown := Props.flat(Color("7f5236"), 0.8)
	var w := W_TOWN_RECT.position.x
	var e := W_TOWN_RECT.end.x
	var n := W_TOWN_RECT.position.y
	var s := W_TOWN_RECT.end.y
	for run in [[o + Vector2(189, 133), Vector2(w, n)], [Vector2(w, n), Vector2(w, s)], [Vector2(w, s), Vector2(W_CRAG.x - 3.0, s)],
			[Vector2(W_CRAG.x + 3.0, s), Vector2(e, s)], [Vector2(e, s), Vector2(e, n)], [Vector2(e, n), o + Vector2(221, 133)]]:
		_wall_run(root, run[0], run[1], stone)
	var mid := (n + s) * 0.5
	for at in [Vector2(w, n), Vector2(w, mid), Vector2(w, s), Vector2(e, s), Vector2(e, mid), Vector2(e, n)]:
		_round_tower(root, at, 2.2, 8.5, stone, slate)
	_town_gate(root, Vector2(W_CRAG.x, s), TOWN_GATE_SCALE)
	var lot := 0
	for side in [-1, 1]:
		for spot in [[195.0, 192.0, 3.6], [190.5, 154.5, 5.0]]:
			var x: float = spot[0] if side < 0 else 2.0 * 205.0 - spot[0]
			_house(root, o + Vector2(x, spot[1]), side * -PI / 2.0, TOWN_HOUSES[lot % TOWN_HOUSES.size()], spot[2], 4.0)
			lot += 1
	_manor(root, o + Vector2(186.5, 167.0), PI / 2.0)
	_cathedral(root, Vector2(W_TOWN_PLAZA.x + 15.0, W_TOWN_PLAZA.y), stone, slate)
	_town_building(root, "church1", Vector2(W_TOWN_PLAZA.x - 15.0, W_TOWN_PLAZA.y), PI / 2.0, 9.5)
	_fountain(root, W_TOWN_PLAZA, stone)
	_town_building(root, "shop1", o + Vector2(198.5, 182.0), PI / 2.0, 4.0)
	_town_building(root, "shop1", o + Vector2(211.5, 174.0), -PI / 2.0, 4.0)
	for at in [Vector2(201.4, 197), Vector2(208.6, 197), Vector2(201.4, 186.5), Vector2(208.6, 169.5)]:
		_lamp(root, o + at)
	var farms := [[Vector2(190, 207.5), 0.0], [Vector2(220, 207.5), 0.0], [Vector2(162, 228), PI / 2.0], [Vector2(248, 228), -PI / 2.0]]
	for i in farms.size():
		var farm: Array = farms[i]
		_house(root, o + (farm[0] as Vector2), farm[1], TOWN_HOUSES[(i + 1) % TOWN_HOUSES.size()], 5.0, 3.6)
	_round_tower(root, o + Vector2(240, 212), 2.0, 11.0, Props.rock_material(Color("b9ad98"), 0.4), brown)

## 黄昏の墓地: an iron-fenced graveyard on a low hill, gate on the east toward the road, a
## chapel at the far end, a mausoleum, rows of headstones and crosses, dead trees and
## will-o'-wisps.
func _build_graveyard(parent: Node3D) -> void:
	var root := Node3D.new()
	root.name = "TwilightGraveyard"
	parent.add_child(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed + 909
	var g := W_GRAVEYARD
	var half := W_GRAVE_HALF
	var stone := Props.rock_material(Color("a8a69e"), 0.55)
	var dark_stone := Props.rock_material(Color("6f6e6a"), 0.7)
	var soil := Props.flat(Color("4d3f33"))
	var iron := Props.flat(Color("26282c"), 0.6)
	# Fence: posts all round with two rails, a 5 m gate gap mid-way along the east side.
	var posts: Array[Transform3D] = []
	var rails: Array[Transform3D] = []
	var corners := [g + Vector2(half.x, -half.y), g + Vector2(-half.x, -half.y), g + Vector2(-half.x, half.y), g + Vector2(half.x, half.y)]
	var runs := [[g + Vector2(half.x, -2.5), corners[0]], [corners[0], corners[1]], [corners[1], corners[2]], [corners[2], corners[3]], [corners[3], g + Vector2(half.x, 2.5)]]
	for run: Array in runs:
		var a: Vector2 = run[0]
		var b: Vector2 = run[1]
		var count := maxi(1, ceili(a.distance_to(b) / 1.6))
		var previous := Vector3.INF
		for i in count + 1:
			var p := a.lerp(b, float(i) / count)
			var point := Vector3(p.x, _height(p.x, p.y), p.y)
			posts.append(Transform3D(Basis.IDENTITY, point + Vector3(0, 0.8, 0)))
			_block(p, Vector2(0.25, 0.25))
			if previous != Vector3.INF:
				var span := point - previous
				var basis := Basis.looking_at(span.normalized(), Vector3.UP) * Basis.from_scale(Vector3(1, 1, span.length()))
				for y in [0.5, 1.35]:
					rails.append(Transform3D(basis, previous.lerp(point, 0.5) + Vector3(0, y, 0)))
				_block(Vector2(previous.x, previous.z).lerp(p, 0.5), Vector2(0.3, 0.3))
			previous = point
	_multimesh(root, _shape("box", Vector3(0.12, 1.6, 0.12)), posts, iron, "FencePosts")
	_multimesh(root, _shape("box", Vector3(0.06, 0.06, 1.0)), rails, iron, "FenceRails")
	# Gate pillars with lanterns.
	for side: float in [-1.0, 1.0]:
		var at := g + Vector2(half.x, side * 2.8)
		var pillar := _anchor(root, at)
		_part(pillar, "box", Vector3(0.8, 2.6, 0.8), Vector3(0, 1.1, 0), stone)
		_part(pillar, "prism", Vector3(0.9, 0.5, 0.9), Vector3(0, 2.65, 0), dark_stone)
		_part(pillar, "box", Vector3(0.3, 0.4, 0.3), Vector3(0, 3.1, 0), lamp_material)
		_block(at, Vector2(0.45, 0.45))
	# Headstones and crosses in rows either side of the central east-west aisle.
	var x := -half.x + 11.0
	while x < half.x - 3.0:
		var z := -half.y + 2.5
		while z < half.y - 2.0:
			if absf(z) < 2.2 or (x > half.x - 12.0 and z < -half.y + 9.0):
				z += 3.2
				continue
			var at := g + Vector2(x + rng.randf_range(-0.3, 0.3), z + rng.randf_range(-0.2, 0.2))
			# Each stone faces east (local +X), toward the gate, with its grave east of it.
			var grave := _anchor(root, at, rng.randf_range(-0.12, 0.12))
			grave.rotation.z = rng.randf_range(-0.08, 0.08)
			var tall := rng.randf_range(0.8, 1.25)
			var kind := rng.randi_range(0, 3)
			var material: Material = stone if rng.randf() < 0.7 else dark_stone
			if kind == 0:
				_part(grave, "box", Vector3(0.18, 1.5 * tall, 0.18), Vector3(0, 0.75 * tall, 0), material)
				_part(grave, "box", Vector3(0.18, 0.16, 0.8), Vector3(0, 1.1 * tall, 0), material)
			elif kind == 1:
				_part(grave, "box", Vector3(1.9, 0.7, 0.95), Vector3(1.0, 0.3, 0), material)
			else:
				_part(grave, "box", Vector3(0.22, 1.0 * tall, 0.9), Vector3(0, 0.5 * tall, 0), material)
				_part(grave, "cylinder", Vector3(0.45, 0.22, 0.45), Vector3(0, 1.0 * tall, 0), material, Vector3(0, 0, PI / 2.0))
			if kind != 1: _part(grave, "box", Vector3(1.9, 0.18, 0.9), Vector3(1.2, 0.02, 0), soil)
			_block(at + Vector2(0.6, 0), Vector2(1.0, 0.5))
			z += 3.2
		x += 3.4
	# The chapel at the west end of the aisle, its door facing the gate; a mausoleum in the north-east.
	_town_building(root, "church1", g + Vector2(-half.x + 5.5, 0), PI / 2.0, 9.5)
	var tomb_at := g + Vector2(half.x - 6.0, -half.y + 5.0)
	var tomb := _anchor(root, tomb_at, PI)
	_part(tomb, "box", Vector3(4.6, 0.5, 5.6), Vector3(0, 0.0, 0), dark_stone)
	_part(tomb, "box", Vector3(3.8, 3.2, 4.4), Vector3(0, 1.8, -0.3), stone)
	_part(tomb, "prism", Vector3(4.4, 1.4, 5.0), Vector3(0, 4.1, -0.3), dark_stone)
	_part(tomb, "box", Vector3(1.4, 2.2, 0.1), Vector3(0, 1.3, 1.95), Props.flat(Color("1c1e22")))
	for side in [-1.4, 1.4]:
		_part(tomb, "cylinder", Vector3(0.28, 3.2, 0.28), Vector3(side, 1.8, 2.4), stone)
	_block(tomb_at, Vector2(2.4, 2.9))
	# Gnarled dead trees.
	for at in [g + Vector2(-8, -12), g + Vector2(6, 12.5), g + Vector2(half.x + 6, -9), g + Vector2(-half.x - 5, 10)]:
		_dead_tree(root, at, rng)
	# Will-o'-wisps drifting over the graves.
	var glow := Props.flat(Color("b9f3ff"), 0.2, Color("5fd2ff"))
	glow.emission_energy_multiplier = 2.5
	for k in 5:
		var at := g + Vector2(rng.randf_range(-12, 14), rng.randf_range(-12, 12))
		var wisp := Node3D.new()
		var lift := _height(at.x, at.y) + rng.randf_range(1.6, 2.8)
		wisp.position = Vector3(at.x, lift, at.y)
		root.add_child(wisp)
		var orb := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.22
		sphere.height = 0.44
		orb.mesh = sphere
		orb.material_override = glow
		orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wisp.add_child(orb)
		if k < 3:
			var light := OmniLight3D.new()
			light.light_color = Color("7fdcff")
			light.light_energy = 0.9
			light.omni_range = 6.0
			wisp.add_child(light)
		floaters.append([wisp, lift, rng.randf() * TAU])

func _dead_tree(parent: Node3D, at: Vector2, rng: RandomNumberGenerator) -> void:
	var root := _anchor(parent, at, rng.randf() * TAU)
	var bark := Props.flat(Color("3e3832"))
	var tall := rng.randf_range(4.5, 6.5)
	_part(root, "cylinder", Vector3(0.38, tall, 0.2), Vector3(0, tall * 0.5 - 0.2, 0), bark, Vector3(rng.randf_range(-0.08, 0.08), 0, rng.randf_range(-0.08, 0.08)))
	for k in 5:
		var arm := Node3D.new()
		arm.position = Vector3(0, tall * rng.randf_range(0.45, 0.9), 0)
		arm.rotation = Vector3(0, k * TAU / 5.0 + rng.randf_range(-0.3, 0.3), 0)
		root.add_child(arm)
		var length := rng.randf_range(1.4, 2.6)
		_part(arm, "cylinder", Vector3(0.12, length, 0.05), Vector3(0, length * 0.4, length * 0.3), bark, Vector3(rng.randf_range(0.6, 1.0), 0, 0))
	_block(at, Vector2(0.45, 0.45))

## 竜骨の洞窟: rock slabs roof the passage cut into the hill (see _cave_cut) from the mouth to
## the chamber, between flanking boulders and torches at the mouth; inside, glowing crystals
## and the arching ribs of an old dragon's skeleton.
func _build_cave(parent: Node3D) -> void:
	var root := Node3D.new()
	root.name = "DragonboneCave"
	parent.add_child(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed + 313
	var axis := (W_CAVE_END - W_CAVE_MOUTH).normalized()
	var side := Vector2(-axis.y, axis.x)
	var heading := atan2(axis.x, axis.y)
	var slabs: Array = [[], [], [], []]
	var length := W_CAVE_MOUTH.distance_to(W_CAVE_END)
	var s := 0.0
	while s <= length:
		var p := W_CAVE_MOUTH + axis * s
		var basis := Basis(Vector3.UP, heading + rng.randf_range(-0.15, 0.15)) * Basis.from_scale(Vector3(W_CAVE_HALF + 5.5, rng.randf_range(2.6, 3.6), rng.randf_range(3.0, 3.8)))
		slabs[rng.randi_range(0, 3)].append(Transform3D(basis, Vector3(p.x, _cave_floor_at(p) + W_CAVE_ROOF + rng.randf_range(-0.4, 0.4), p.y)))
		s += 4.2
	# The chamber's vault: a ring of slabs and a capstone.
	for k in 6:
		var angle := k * TAU / 6.0
		var p := W_CAVE_END + Vector2(cos(angle), sin(angle)) * 8.0
		var basis := Basis(Vector3.UP, -angle) * Basis.from_scale(Vector3(6.5, 3.4, 6.0))
		slabs[k % 4].append(Transform3D(basis, Vector3(p.x, _cave_floor_at(W_CAVE_END) + W_CAVE_ROOF + 0.8, p.y)))
	slabs[0].append(Transform3D(Basis.from_scale(Vector3(8.0, 3.6, 8.0)), Vector3(W_CAVE_END.x, _cave_floor_at(W_CAVE_END) + W_CAVE_ROOF + 2.4, W_CAVE_END.y)))
	# Boulders flank the mouth and pile over it.
	for k in 2:
		var flank := -1.0 if k == 0 else 1.0
		var p := W_CAVE_MOUTH + side * flank * (W_CAVE_HALF + 2.0)
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(3.4, W_CAVE_ROOF + 4.0, 3.4))
		slabs[k + 1].append(Transform3D(basis, Vector3(p.x, _cave_floor_at(W_CAVE_MOUTH) - 1.0, p.y)))
		_block(p, Vector2(2.4, 2.4))
	var lintel := Basis(Vector3.UP, heading) * Basis.from_scale(Vector3(W_CAVE_HALF + 7.0, 4.0, 4.0))
	slabs[3].append(Transform3D(lintel, Vector3(W_CAVE_MOUTH.x, _cave_floor_at(W_CAVE_MOUTH) + W_CAVE_ROOF + 0.2, W_CAVE_MOUTH.y)))
	for v in 4:
		_multimesh(root, Props.mesh("rock", v), slabs[v], Props.rock_material(Color("6f747e"), 0.45), "CaveRock_%d" % v)
	# Torches either side of the mouth.
	var wood := Props.flat(Color("5a3f2c"))
	var flame := Props.flat(Color("ffcf73"), 0.4, Color("ff8a2a"))
	flame.emission_energy_multiplier = 3.0
	for flank: float in [-1.0, 1.0]:
		var at := W_CAVE_MOUTH - axis * 3.0 + side * flank * (W_CAVE_HALF - 1.6)
		var torch := _anchor(root, at)
		_part(torch, "cylinder", Vector3(0.1, 2.2, 0.08), Vector3(0, 1.1, 0), wood)
		_part(torch, "cone", Vector3(0.22, 0.5, 0), Vector3(0, 2.45, 0), flame)
		var light := OmniLight3D.new()
		light.light_color = Color("ff9e4a")
		light.light_energy = 1.4
		light.omni_range = 9.0
		light.position = Vector3(0, 2.6, 0)
		torch.add_child(light)
		_block(at, Vector2(0.25, 0.25))
	# Crystal clusters glowing in the chamber and along the passage walls.
	var glow := Props.flat(Color("c49bff"), 0.15, Color("8a5cff"))
	glow.emission_energy_multiplier = 2.2
	var spots: Array[Vector2] = []
	for k in 7:
		var angle := k * TAU / 7.0 + 0.3
		spots.append(W_CAVE_END + Vector2(cos(angle), sin(angle)) * W_CAVE_CHAMBER * 0.82)
	for t in [0.35, 0.65]:
		for flank: float in [-1.0, 1.0]:
			spots.append(W_CAVE_MOUTH + axis * length * t + side * flank * (W_CAVE_HALF - 0.8))
	for at in spots:
		var cluster := _anchor(root, at, rng.randf() * TAU, _cave_floor_at(at))
		for c in 3:
			var tall := rng.randf_range(1.2, 2.6)
			_part(cluster, "cone", Vector3(0.32, tall, 0), Vector3(rng.randf_range(-0.4, 0.4), tall * 0.45, rng.randf_range(-0.4, 0.4)), glow,
				Vector3(rng.randf_range(-0.35, 0.35), 0, rng.randf_range(-0.35, 0.35)))
		_block(at, Vector2(0.6, 0.6))
	for t in [0.5, 1.0]:
		var light := OmniLight3D.new()
		light.light_color = Color("a77bff")
		light.light_energy = 1.6
		light.omni_range = 14.0
		var p := W_CAVE_MOUTH.lerp(W_CAVE_END, t)
		light.position = Vector3(p.x, _cave_floor_at(p) + 4.0, p.y)
		root.add_child(light)
	# The dragon's ribs arch over the chamber floor; its skull lies at the far side.
	var bone := Props.flat(Color("e9e1cf"), 0.7)
	for k in 5:
		var along := -4.0 + k * 2.0
		var at := W_CAVE_END + axis * along
		var rib := _anchor(root, at, heading, _cave_floor_at(at))
		var span := 4.6 - absf(along) * 0.35
		for flank: float in [-1.0, 1.0]:
			_part(rib, "cylinder", Vector3(0.22, 5.4, 0.14), Vector3(flank * span * 0.62, 2.3, 0), bone, Vector3(0, 0, flank * 0.5))
			_block(at + side * flank * span, Vector2(0.35, 0.35))
	var skull_at := W_CAVE_END + axis * 7.5
	var skull := _anchor(root, skull_at, heading + PI, _cave_floor_at(skull_at))
	_part(skull, "box", Vector3(2.4, 1.6, 3.4), Vector3(0, 0.7, 0), bone, Vector3(0.15, 0, 0))
	_part(skull, "prism", Vector3(1.8, 1.0, 2.6), Vector3(0, 0.3, 2.6), bone, Vector3(PI / 2.0, 0, 0))
	for flank: float in [-1.0, 1.0]:
		_part(skull, "cone", Vector3(0.3, 2.2, 0), Vector3(flank * 0.9, 2.0, -1.0), bone, Vector3(-0.6, 0, flank * 0.3))
	_block(skull_at, Vector2(1.6, 1.6))

## 古代樹ユグラ: one of the field's own trees grown W_ANCIENT_SCALE times over its knoll, with
## buttress roots, a ring of standing stones and drifting motes of light.
func _build_ancient_tree(parent: Node3D) -> void:
	var root := Node3D.new()
	root.name = "AncientTree"
	parent.add_child(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed + 1111
	var base := _height(W_ANCIENT.x, W_ANCIENT.y)
	# The solid toon oak: leaf-card crowns keep their cards at a fixed size and would thin out at this scale.
	var asset: String = Vegetation.TOON_SWAP["oak_a"]
	# Its full-detail mesh at every distance: the tile trees' LOD bands are sized for trees a
	# sixth of its height and would swap it out while the explorer stands under its crown.
	var giant := [Transform3D(Basis(Vector3.UP, 0.6).scaled(Vector3.ONE * W_ANCIENT_SCALE), Vector3(W_ANCIENT.x, base - 0.8, W_ANCIENT.y))]
	for part in Vegetation._tree_instances(root, asset, 0, giant, "AncientTreeCrown", true):
		part.extra_cull_margin = maxf(part.extra_cull_margin, Vegetation.CARD_CULL_MARGIN * W_ANCIENT_SCALE)
	var bark := Props.flat(Color("7a3a24"))
	var moss := Props.rock_material(Color("8c8e86"), 1.0)
	for k in 9:
		var angle := k * TAU / 9.0 + rng.randf_range(-0.2, 0.2)
		var length := rng.randf_range(6.0, 9.0)
		var at := W_ANCIENT + Vector2(sin(angle), cos(angle)) * 2.6
		var holder := _anchor(root, at, angle, _height(at.x, at.y) - 0.3)
		# Leaning out and down: thick against the trunk, its tip reaching the ground.
		_part(holder, "cone", Vector3(1.0, length, 0), Vector3(0, 0.9, length * 0.42), bark, Vector3(deg_to_rad(104.0), 0, 0))
	_block(W_ANCIENT, Vector2(3.6, 3.6))
	for k in 8:
		var angle := k * TAU / 8.0 + 0.2
		var at := W_ANCIENT + Vector2(cos(angle), sin(angle)) * 15.0
		var tall := rng.randf_range(1.8, 3.2)
		var stone := _anchor(root, at, -angle)
		_part(stone, "box", Vector3(1.1, tall, 0.7), Vector3(0, tall * 0.5 - 0.2, 0), moss, Vector3(0, 0, rng.randf_range(-0.08, 0.08)))
		_block(at, Vector2(0.7, 0.7))
	var glow := Props.flat(Color("e8ffb8"), 0.2, Color("a8ff6a"))
	glow.emission_energy_multiplier = 2.0
	for k in 12:
		var at := W_ANCIENT + Vector2(rng.randf_range(-12, 12), rng.randf_range(-12, 12))
		var mote := Node3D.new()
		var lift := base + rng.randf_range(2.0, 9.0)
		mote.position = Vector3(at.x, lift, at.y)
		root.add_child(mote)
		var orb := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.12
		sphere.height = 0.24
		orb.mesh = sphere
		orb.material_override = glow
		orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mote.add_child(orb)
		floaters.append([mote, lift, rng.randf() * TAU])
	var light := OmniLight3D.new()
	light.light_color = Color("c8ff8a")
	light.light_energy = 1.2
	light.omni_range = 18.0
	light.position = Vector3(W_ANCIENT.x, base + 5.0, W_ANCIENT.y)
	root.add_child(light)

## Lamps, signposts and a rail fence along the roads.
func _build_w_roadside(parent: Node3D) -> void:
	var root := Node3D.new()
	root.name = "Roadside"
	parent.add_child(root)
	for at in [Vector2(1060.5, 2025), Vector2(1428, 1926), Vector2(1660, 1602), Vector2(1668, 1618), Vector2(1579, 1231), Vector2(508, 1794)]:
		_lamp(root, at)
	for spot in [[Vector2(1051, 2016), 0.8], [Vector2(1419, 1917), -0.4], [Vector2(555, 1382), 0.3], [Vector2(525, 887), 1.2], [Vector2(1066, 908), -0.6], [Vector2(1623, 1131), 0.5]]:
		_signpost(root, spot[0], spot[1])
	var wood := Props.flat(Color("8b6440"))
	for at in [Vector2(1062.5, 2040), Vector2(1063.4, 2041.1), Vector2(1063.8, 2039.6)]:
		var barrel := _anchor(root, at)
		_part(barrel, "cylinder", Vector3(0.42, 1.0, 0.42), Vector3(0, 0.5, 0), wood)
		for y in [0.2, 0.8]: _part(barrel, "cylinder", Vector3(0.44, 0.07, 0.44), Vector3(0, y, 0), Props.flat(Color("3b3430"), 0.5))
		_block(at, Vector2(0.45, 0.45))
	var posts: Array[Transform3D] = []
	var rails: Array[Transform3D] = []
	for run: Array in [[0, 14, 48, 1.0], [0, 20, 60, -1.0], [6, 8, 40, 1.0]]:
		var dense: Array = path_points[run[0]]
		var half: float = W_PATHS[run[0]][0]
		var previous := Vector3.INF
		for i in range(run[1], mini(run[2], dense.size() - 1), 2):
			var a: Vector2 = dense[i]
			var direction: Vector2 = (dense[i + 1] - a).normalized()
			var p: Vector2 = a + Vector2(-direction.y, direction.x) * (half + 1.3) * float(run[3])
			var point := Vector3(p.x, _height(p.x, p.y), p.y)
			posts.append(Transform3D(Basis.IDENTITY, point + Vector3(0, 0.55, 0)))
			_block(p, Vector2(0.25, 0.25))
			if previous != Vector3.INF:
				var span := point - previous
				var basis := Basis.looking_at(span.normalized(), Vector3.UP) * Basis.from_scale(Vector3(1, 1, span.length()))
				for y in [0.45, 0.85]:
					rails.append(Transform3D(basis, previous.lerp(point, 0.5) + Vector3(0, y, 0)))
				for k in 3:
					var q := previous.lerp(point, (k + 0.5) / 3.0)
					_block(Vector2(q.x, q.z), Vector2(0.25, 0.25))
			previous = point
	_multimesh(root, _shape("box", Vector3(0.16, 1.1, 0.16)), posts, wood, "FencePosts")
	_multimesh(root, _shape("box", Vector3(0.08, 0.1, 1.0)), rails, wood, "FenceRails")

## Rock slabs stacked along the mesa cliffs (the castle crag and 断崖の台地), leaving the ramps open.
func _build_cliffs() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed + 17
	var transforms: Array = [[], [], [], []]
	for index in W_MESAS.size():
		var mesa: Array = W_MESAS[index]
		var lo: Vector2 = mesa[0] - mesa[1] - Vector2(8, 8)
		var hi: Vector2 = mesa[0] + mesa[1] + Vector2(8, 8)
		var top: float = mesa[2]
		var z := lo.y
		while z < hi.y:
			var x := lo.x
			while x < hi.x:
				var p := Vector2(x + rng.randf_range(-0.8, 0.8), z + rng.randf_range(-0.8, 0.8))
				var m := _mesa_mask(p, index)
				x += 2.3
				if m < 0.15 or m > 0.85 or _near_ramp(p, 2.0): continue
				var low := _base(p)
				if top - low < 2.0: continue
				var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(rng.randf_range(1.8, 2.8), (top - low) * rng.randf_range(0.75, 0.95), rng.randf_range(1.8, 2.8)))
				transforms[rng.randi_range(0, 3)].append(Transform3D(basis, Vector3(p.x, low - 0.6, p.y)))
			z += 2.3
	var root := Node3D.new()
	root.name = "Cliffs"
	add_child(root)
	for v in 4:
		_multimesh(root, Props.mesh("rock", v), transforms[v], Props.rock_material(Color("8a929e"), 0.8), "CliffRock_%d" % v)

func _build_labels(parent: Node3D) -> void:
	for entry: Array in W_LABELS:
		var label := Label3D.new()
		label.text = entry[0]
		var p: Vector2 = entry[1]
		label.position = Vector3(p.x, maxf(_height(p.x, p.y), _water_level(p.x, p.y)) + entry[2], p.y)
		label.font_size = 42
		label.pixel_size = 0.03
		label.visibility_range_begin = 45.0
		label.modulate = Color("fff2cb")
		label.outline_modulate = Color("243e47")
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		parent.add_child(label)

# --- Camera and regions ---------------------------------------------------------

func _preset(index: int) -> void:
	overview = true
	match index:
		1:
			focus = Vector3(FIELD * 0.5, 10, FIELD * 0.52)
			yaw = 0.35
			pitch = 0.75
			distance = FIELD * 1.05
		2:
			focus = Vector3(W_GRAVEYARD.x, 24, W_GRAVEYARD.y)
			yaw = 0.95
			pitch = 0.4
			distance = 60
		3:
			focus = Vector3(W_CRAG.x, 26, W_CRAG.y + 47.0)
			yaw = 0.0
			pitch = 0.42
			distance = 120
		4:
			focus = Vector3(W_CAVE_MOUTH.x, 26, W_CAVE_MOUTH.y)
			yaw = 0.3
			pitch = 0.35
			distance = 50
		5:
			_shot("hero")
			return
	_update_camera()

func _shot(shot_name: String) -> void:
	if not W_SHOTS.has(shot_name): return
	var shot: Array = W_SHOTS[shot_name]
	var from: Vector3 = shot[0]
	from.y += maxf(_height(from.x, from.z), _water_level(from.x, from.z))
	var direction := ((shot[1] as Vector3) - from).normalized()
	overview = true
	distance = 20.0
	focus = from + direction * distance
	yaw = atan2(-direction.x, -direction.z)
	pitch = asin(-direction.y)
	_update_camera()

func _region() -> String:
	var p := Vector2(player.position.x, player.position.z)
	if _mesa_mask(p, 0) > 0.5: return "アステリア城"
	if W_TOWN_RECT.grow(1.0).has_point(p): return "城下町アステリア"
	if p.distance_to(W_MILL) < 32: return "麦風の村"
	if p.distance_to(W_BEACON) < 32: return "潮待ちの灯台"
	if _mesa_mask(p, 1) > 0.5: return "星環の迷宮"
	if _cave_mask(p) > 0.5 and _segment_t(p, W_CAVE_OUT, W_CAVE_END) > 0.3: return "竜骨の洞窟"
	if p.distance_to(W_GRAVEYARD) < 30.0: return "黄昏の墓地"
	if p.distance_to(W_ANCIENT) < 32.0: return "古代樹ユグラ"
	var hit := _river_at(p.x, p.y)
	if not hit.is_empty() and float(hit[2]) < (hit[0].widths as PackedFloat32Array)[hit[1]] + 6.0: return hit[0].name
	if _coast_distance(p) > -30.0: return "群青の海岸"
	if p.y < 416.0: return "北嶺山脈"
	if p.distance_to(W_SPAWN_HILL) < 40.0: return "見晴らしの丘"
	if ((p - W_LAKE_CENTER) / W_LAKE_RADIUS).length() < 1.3: return "星見の湖畔"
	var biome_id := get_biome_at(p.x, p.y)
	if biome_id == Biomes.Biome.PLAINS: return "風の草原"
	return REGION_NAMES.get(biome_id, "風の草原")

var star_shard: Node3D
var shrine_star: Node3D
var star_stage := 0

func _build_frontier(parent: Node3D) -> void:
	var stone := Props.rock_material(Color("ded1b5"), 0.42)
	var slate := Props.rock_material(Color("43566a"), 0.35)
	var red := Props.flat(Color("b44838"))
	var gold := Props.flat(Color("e7af59"))
	# Striped market awnings facing the fountain, clear of the north-south street.
	for side: float in [-1.0, 1.0]:
		var lot := W_TOWN_PLAZA + Vector2(side * 6, 5)
		var stall := _anchor(parent, lot, -side * PI / 2)
		var wood := Props.flat(Color("75462e"))
		var cloth := red if side < 0 else Props.flat(Color("247d79"))
		for x: float in [-1.5, 1.5]:
			for z: float in [-0.8, 0.8]:
				_part(stall, "box", Vector3(0.12, 2.8, 0.12), Vector3(x, 1.2, z), wood)
		for i in 7:
			var fabric: Material = cloth if i % 2 == 0 else stone
			_part(stall, "box", Vector3(0.5, 0.1, 2.35), Vector3((i-3)*0.5, 2.65, 0), fabric, Vector3(0.14, 0, 0))
			_part(stall, "box", Vector3(0.5, 0.3, 0.08), Vector3((i-3)*0.5, 2.36, 1.15), fabric)
		_part(stall, "box", Vector3(3.1, 1.2, 1), Vector3(0, 0.4, 0.35), wood)
		for i in 3:
			_part(stall, "box", Vector3(0.86, 0.18, 0.8), Vector3(i-1, 1.08, 0.35), gold)
			for j in 3:
				_part(stall, "cylinder", Vector3(0.11, 0.28, 0.14), Vector3(i-1+(j-1)*0.25, 1.29, 0.4), [red, cloth, gold][i])
		_block(lot, Vector2(1, 1.65))
	# Offshore stacks frame the bay, with a broken pair at the river mouth.
	var stacks: Array[Transform3D] = []
	for center: Vector2 in [Vector2(2142, 1900), Vector2(2175, 1880), Vector2(2298, 1110), Vector2(2318, 1210)]:
		for i in 5:
			var scale_x := 11.0 - i * 1.7
			var basis := Basis(Vector3.UP, i * 2.4) * Basis.from_scale(Vector3(scale_x, scale_x * 1.7, scale_x * 0.8))
			stacks.append(Transform3D(basis, Vector3(center.x + sin(i * 2.4) * i * 5, SEA - 1, center.y + cos(i * 2.4) * i * 5)))
	_multimesh(parent, Props.mesh("rock", 2), stacks, slate, "SeaStacks")
	_windmill(parent, W_MILL + Vector2(-5, -16), -0.45)
	var lots := [Vector2(-15, -5), Vector2(10, -15), Vector2(16, 6), Vector2(2, 15), Vector2(-12, 16)]
	for i in lots.size():
		var offset: Vector2 = lots[i]
		_house(parent, W_MILL + offset, atan2(-offset.x, -offset.y), TOWN_HOUSES[i % TOWN_HOUSES.size()], 5, 4)
	for at: Vector2 in [W_MILL + Vector2(-5, 8), W_MILL + Vector2(6, -7), W_BEACON + Vector2(-9, 4), Vector2(1570, 1241), Vector2(1054, 911), Vector2(1064, 919)]:
		_lamp(parent, at)
	_signpost(parent, Vector2(1538, 1920), -0.6)
	_signpost(parent, Vector2(988, 1750), 0.4)
	# Matching pennants mark the castle approach, village road and two river fords.
	for at: Vector2 in [Vector2(1659, 1589), Vector2(1669, 1589), Vector2(1659, 1520), Vector2(1669, 1520), Vector2(1140, 1991), Vector2(1169, 1979), Vector2(1564, 1247), Vector2(1585, 1222), Vector2(1047, 921), Vector2(1072, 916)]:
		var post := _anchor(parent, at)
		_part(post, "cylinder", Vector3(0.11, 5.8, 0.08), Vector3(0, 2.8, 0), slate)
		_part(post, "cone", Vector3(0.19, 0.65, 0), Vector3(0, 6, 0), gold)
		_part(post, "box", Vector3(1.7, 0.09, 0.09), Vector3(0, 5.3, 0), gold)
		_part(post, "box", Vector3(1.35, 2.45, 0.06), Vector3(0, 4.05, 0), red)
		_part(post, "box", Vector3(0.6, 0.6, 0.09), Vector3(0, 4.1, 0), gold, Vector3(0, 0, PI/4))
		_block(at, Vector2.ONE * 0.15)
	var tower := _anchor(parent, W_BEACON)
	tower.name = "Tidewatch"
	_block(W_BEACON, Vector2.ONE * 3.8)
	_house(parent, W_BEACON + Vector2(-10, -9), 0.4, TOWN_HOUSES[0], 5, 4)
	_part(tower, "cylinder", Vector3(4, 4, 3.5), Vector3.ZERO, slate)
	for i in 5:
		var radius := 3.5 - i * 0.3
		_part(tower, "cylinder", Vector3(radius, 3, radius - 0.3), Vector3(0, 3.5 + i * 3, 0), stone if i % 2 == 0 else red)
	for y in [17, 20]:
		_part(tower, "cylinder", Vector3(2.9, 0.55, 2.9), Vector3(0, y, 0), slate)
	_part(tower, "cylinder", Vector3(1.75, 2.6, 1.75), Vector3(0, 18.5, 0), lamp_material)
	for i in 8:
		var angle := i * TAU / 8
		_part(tower, "cylinder", Vector3(0.12, 3, 0.12), Vector3(2*cos(angle), 18.5, 2*sin(angle)), slate)
	_part(tower, "cone", Vector3(3, 3.7, 0), Vector3(0, 22, 0), red)
	_part(tower, "cone", Vector3(0.35, 2, 0), Vector3(0, 24, 0), gold)
	_build_star_maze(parent, stone, slate)

func _build_star_maze(parent: Node3D, stone: Material, slate: Material) -> void:
	var walls: Array[Transform3D] = []
	var caps: Array[Transform3D] = []
	for z in W_MAZE.size():
		for x in W_MAZE[z].length():
			if W_MAZE[z][x] != "#": continue
			var p := W_PLATEAU + Vector2(x - 5, z - 4) * 5
			var top: float = _height(p.x, p.y) + 3.3 + 0.25 * ((x * 7 + z * 3) % 4)
			_block(p, Vector2.ONE * 2.5)
			walls.append(Transform3D(Basis.IDENTITY, Vector3(p.x, top - 3, p.y)))
			caps.append(Transform3D(Basis.IDENTITY, Vector3(p.x, top, p.y)))
	_multimesh(parent, _shape("box", Vector3(5, 6, 5)), walls, slate, "MazeWalls")
	_multimesh(parent, _shape("box", Vector3(4.98, 0.32, 4.98)), caps, stone, "MazeCoping")
	for x in [1895, 1905]:
		_round_tower(parent, Vector2(x, 628), 2.45, 8, stone, slate)
	_lamp(parent, Vector2(1898, 631))
	_lamp(parent, Vector2(1902, 631))
	var glow := Props.flat(Color("9afff2"), 0.2, Color("31dacb"))
	glow.emission_energy_multiplier = 2.5
	for p: Vector2 in [W_CAVE_END, W_SHRINE]:
		var altar := _anchor(parent, p)
		_part(altar, "cylinder", Vector3(1.1, 0.5, 0.9), Vector3(0, 0.18, 0), slate)
		_part(altar, "cylinder", Vector3(0.65, 0.65, 0.86), Vector3(0, 0.7, 0), stone)
		_block(p, Vector2.ONE)
		var gem := Node3D.new()
		altar.add_child(gem)
		gem.position.y = 2
		for sign_y: float in [-1.0, 1.0]:
			_part(gem, "cone", Vector3(0.46, 0.8, 0), Vector3(0, sign_y * 0.4, 0), glow, Vector3(PI if sign_y < 0 else 0.0, 0, 0))
		var light := OmniLight3D.new()
		light.light_color = Color("66ffdf")
		light.omni_range = 8
		gem.add_child(light)
		if p == W_SHRINE:
			shrine_star = gem
			gem.hide()
		else:
			star_shard = gem

func _process(delta: float) -> void:
	super._process(delta)
	var now := Time.get_ticks_msec() * 0.001
	for entry: Array in floaters:
		var node: Node3D = entry[0]
		var phase: float = entry[2]
		node.position.y = entry[1] + sin(now * 1.3 + phase) * 0.35
		node.position.x += cos(now * 0.7 + phase) * delta * 0.25
		node.position.z += sin(now * 0.6 + phase * 1.7) * delta * 0.25
	if mode != "explore" or not star_shard: return
	var p := Vector2(player.position.x, player.position.z)
	if star_stage == 0 and p.distance_to(W_CAVE_END) < 3.0:
		star_shard.hide()
		star_stage = 1
	elif star_stage == 1 and p.distance_to(W_SHRINE) < 2.5:
		shrine_star.show()
		star_stage = 2
	if prompt_text and not prompt_text.text.begins_with("E /"):
		prompt_text.text = ["北西の森へ ― 竜骨の洞窟の奥で星の結晶を探そう", "星の結晶を入手 ― 北東の台地にある星環の迷宮の祭壇へ", "星環の祭壇に光が戻った ― 自由に旅を続けよう"][star_stage]
