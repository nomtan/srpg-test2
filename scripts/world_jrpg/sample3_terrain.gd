extends RefCounted
## Authored in world metres (east = +X, south = +Z). Render and exploration sample
## the same triangular surface, including sea beds, rock shelves and approach grades.
const EXT := Vector2i(648, 504)
const STEP := 3
const COLS := 217
const ROWS := 169
const CROWN := Vector2(113, 248)
const VILLAGE_AT := Vector2(337, 368)
const BRIDGE_AT := Vector2(484, 345)
const EAST_DECK := 8.5
const WEST_BRIDGE := Vector2(201,242)
const WEST_DECK := 19.0
const CASTLE_DECK := 40.0
const RIVER := [
	Vector2(292,194),Vector2(333,187),Vector2(354,196),Vector2(367,216),Vector2(392,226),
	Vector2(425,222),Vector2(449,233),Vector2(460,250),Vector2(455,268),Vector2(435,277),
	Vector2(407,281),Vector2(388,293),Vector2(384,307),Vector2(395,322),Vector2(421,333),
	Vector2(450,342),Vector2(484,345),Vector2(516,349),Vector2(553,357),Vector2(591,372),Vector2(638,400)]
const COAST := [
	Vector2(20,220),Vector2(31,137),Vector2(68,83),Vector2(120,56),Vector2(227,46),
	Vector2(305,21),Vector2(416,29),Vector2(483,53),Vector2(537,79),Vector2(583,117),
	Vector2(603,172),Vector2(628,220),Vector2(607,253),Vector2(618,299),Vector2(593,335),
	Vector2(604,375),Vector2(575,404),Vector2(580,427),Vector2(536,440),Vector2(496,461),
	Vector2(455,455),Vector2(403,472),Vector2(362,461),Vector2(306,484),Vector2(262,471),
	Vector2(211,482),Vector2(159,457),Vector2(106,454),Vector2(84,421),Vector2(42,394),
	Vector2(48,355),Vector2(22,334),Vector2(31,295),Vector2(15,269)]
# X,Z, ridge height, horizontal footprint, peakedness varies via domain warp.
const RIDGELINE := [
	Vector4(91,104,55,56),Vector4(119,100,78,62),Vector4(143,83,65,51),Vector4(165,96,45,41),
	Vector4(228,72,49,46),Vector4(254,79,67,56),Vector4(278,55,91,57),Vector4(304,77,71,63),
	Vector4(327,65,57,54),Vector4(350,58,91,64),Vector4(374,75,82,68),Vector4(394,65,109,66),
	Vector4(420,83,85,62),Vector4(444,70,104,65),Vector4(471,89,127,68),Vector4(493,98,100,65),
	Vector4(516,109,89,63),Vector4(536,131,114,67),Vector4(553,157,98,62),Vector4(570,183,118,63),
	Vector4(561,207,75,61),Vector4(577,234,66,56),Vector4(563,255,56,51),Vector4(581,278,57,48),
	Vector4(566,304,35,41),Vector4(493,166,52,50),Vector4(467,149,46,54)]
# Terrace islands (center x/z, top, radius), including a small island on the lake horizon.
const ISLES := [Vector4(270,208,24,25),Vector4(283,162,29,17),Vector4(324,170,12,12),Vector4(235,242,19,21)]
const ROADS := [
	[2.4,[Vector2(139,348), Vector2(149,329),Vector2(163,311),Vector2(175,291),Vector2(181,269),Vector2(180,250),Vector2(183,242),Vector2(226,242)]],
	[3.2,[Vector2(113,285), Vector2(113,306),Vector2(118,327),Vector2(139,348),Vector2(167,362),Vector2(199,373),Vector2(217,388),Vector2(250,396),Vector2(282,389),Vector2(313,376),VILLAGE_AT]],
	[2.7,[VILLAGE_AT,Vector2(355,379),Vector2(379,392),Vector2(408,395),Vector2(440,382),Vector2(475,377),Vector2(484,368),Vector2(484,319),Vector2(477,302),Vector2(461,294)]],
	[2.2,[Vector2(217,388),Vector2(202,406),Vector2(181,420),Vector2(161,442)]],
	[2.3,[Vector2(282,389),Vector2(279,411),Vector2(269,434),Vector2(254,448)]],
	[1.8,[Vector2(167,362),Vector2(153,383),Vector2(128,393),Vector2(110,416),Vector2(92,422)]],
	[2.1,[VILLAGE_AT,Vector2(331,347),Vector2(314,326),Vector2(294,316),Vector2(272,304),Vector2(253,297)]],
	[2.1,[Vector2(139,348),Vector2(105,350),Vector2(85,342),Vector2(68,320),Vector2(60,288)]],
	[1.7,[Vector2(379,392),Vector2(383,414),Vector2(407,437),Vector2(432,446)]],
	[1.8,[Vector2(484,319),Vector2(509,299),Vector2(523,280),Vector2(520,258)]],
	[1.7,[Vector2(152,145),Vector2(156,157),Vector2(163,167),Vector2(176,175)]],
	[1.9,[Vector2(60,288),Vector2(47,256),Vector2(53,217),Vector2(75,187),Vector2(93,170),Vector2(127,153),Vector2(152,145),Vector2(167,132),Vector2(179,124)]]]
# Centers, half-lengths and rotation: hand oriented to follow the lanes.
const FIELDS := [
	[Vector2(181,387),Vector2(14,8),0.35],[Vector2(158,397),Vector2(12,9),-0.45],
	[Vector2(207,428),Vector2(17,10),-0.25],[Vector2(234,411),Vector2(13,8),0.22],
	[Vector2(244,429),Vector2(12,7),0.30],[Vector2(297,415),Vector2(10,14),0.34],
	[Vector2(311,443),Vector2(17,8),-0.32],[Vector2(356,425),Vector2(16,10),0.16],
	[Vector2(348,404),Vector2(9,7),0.21],[Vector2(393,376),Vector2(11,8),0.18],
	[Vector2(435,406),Vector2(16,10),-0.25],[Vector2(454,421),Vector2(11,8),-0.21],
	[Vector2(292,350),Vector2(13,8),0.37],[Vector2(263,332),Vector2(16,9),0.18],
	[Vector2(479,282),Vector2(10,7),-0.42],[Vector2(141,421),Vector2(10,7),-0.4]]
const GROVES := [
	Vector3(60,367,44),Vector3(96,370,27),Vector3(81,315,22),Vector3(115,402,23),
	Vector3(133,439,27),Vector3(199,447,20),Vector3(239,458,21),Vector3(309,451,16),
	Vector3(358,447,19),Vector3(473,436,24),Vector3(522,407,31),Vector3(540,381,19),
	Vector3(226,342,32),Vector3(198,302,26),Vector3(307,298,24),Vector3(364,276,19),
	Vector3(478,247,28),Vector3(502,231,32),Vector3(482,193,29),Vector3(437,168,25),
	Vector3(369,143,26),Vector3(305,116,29),Vector3(115,154,19),Vector3(62,192,23),
	Vector3(175,172,17),Vector3(319,244,16),Vector3(521,318,17)]
var relief := FastNoiseLite.new()
var detail := FastNoiseLite.new()
var heightgrid := PackedFloat32Array()
var river_points := PackedVector2Array()
var coast_poly := PackedVector2Array(COAST)

func _init() -> void:
	relief.seed = 194732
	relief.frequency = 0.035
	relief.fractal_octaves = 3
	detail.seed = 782241
	detail.frequency = 0.17
	detail.fractal_octaves = 2
	var curve := Curve2D.new()
	for i in RIVER.size():
		var prev: Vector2 = RIVER[maxi(i - 1,0)]
		var next: Vector2 = RIVER[mini(i + 1,RIVER.size() - 1)]
		var tangent := (next-prev)/6.0
		curve.add_point(RIVER[i],-tangent,tangent)
	curve.bake_interval = 4
	river_points = curve.get_baked_points()
	heightgrid.resize(COLS*ROWS)
	for iz in ROWS:
		for ix in COLS:
			heightgrid[iz*COLS+ix] = _sculpt(Vector2(ix*STEP,iz*STEP))

func _line_dist(p: Vector2, pts: Array, closed := false) -> float:
	var d := INF
	for j in range(pts.size() if closed else pts.size()-1):
		var a: Vector2 = pts[j]
		var b: Vector2 = pts[(j+1)%pts.size()]
		d = minf(d,p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,a,b)))
	return sqrt(d)

func shore(p: Vector2) -> float:
	var dist := _line_dist(p, COAST, true)
	return (dist if Geometry2D.is_point_in_polygon(p,coast_poly) else -dist) + relief.get_noise_2dv(p)*5.0

func river_distance(p: Vector2) -> float:
	var best := INF
	if p.x < 268 or p.y < 160 or p.y > 426: return 100.0
	# Bezier sample spacing is shorter than a river width. Only its nearby
	# segments could reach this bank; exact distance prevents scalloped edges.
	for j in range(river_points.size()-1):
		var a := river_points[j]
		if absf(p.x-a.x)>38.0 or absf(p.y-a.y)>38.0: continue
		best = minf(best,p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,a,river_points[j+1])))
	return sqrt(best)

func stream_x(z: float) -> float:
	return 188.0 + 0.20*(z-106.0) + 4.4*sin((z-106.0)*0.073)
func stream_level(z: float) -> float:
	return 64.0 - 27.0*smoothstep(145.0,149.0,z) - 36.9*smoothstep(175.0,180.0,z)
func stream_width(z: float) -> float:
	return 5.9 + 2.6*sin((z-108.0)*0.084) + 2.8*smoothstep(157,180,z)

func _shelf(p: Vector2, center: Vector2, half: Vector2, top: float, wiggle: float, feather := 0.11) -> float:
	var radial := ((p-center)/half).length() + wiggle
	return top*(1.0-smoothstep(1.0-feather,1.0+feather,radial))

# Only modifies a narrow corridor. A continuous linear grade at the trail centre
# prevents steep terrain/crag noise from silently breaking authored routes.
func _grade(p:Vector2, points:Array, levels:Array, h:float, core:float, verge:float)->float:
	var best:=INF
	var grade:=h
	for i in range(points.size()-1):
		var a:Vector2=points[i];var b:Vector2=points[i+1]
		var v:=b-a
		var t:=clampf((p-a).dot(v)/v.length_squared(),0,1)
		var near:=a+t*v
		var d:=p.distance_squared_to(near)
		if d<best:
			best=d
			grade=lerpf(levels[i],levels[i+1],t)
	return lerpf(h,grade,1.-smoothstep(core,verge,sqrt(best)))

func _sculpt(p: Vector2) -> float:
	var n := relief.get_noise_2dv(p)
	var f := detail.get_noise_2dv(p)
	var coast := shore(p)
	if coast < -8.0: return maxf(-22.0,coast*0.54-2.0)
	var base := 9.0 + 3.2*sin(p.x*0.035+p.y*0.019) + 2.8*cos(p.y*0.050-p.x*0.017) + 4.2*n
	var h := base
	# Scarps rise in steps, rather than a field of smooth identical hills.
	var lp := (p-Vector2(252,210))/Vector2(103,76)
	var lake := lp.length() + n*0.13 + 0.07*sin(atan2(lp.y,lp.x)*3)
	h = lerpf(-8.0-0.6*n, h, smoothstep(0.82,1.12,lake))
	var rd := river_distance(p)
	var rw := 9.6 + 2.4*sin(p.x*0.036+p.y*0.024) + smoothstep(480,610,p.x)*3
	h = lerpf(-5.5,h,smoothstep(rw-3.5,rw+9.0,rd))
	if p.y < 183.0 or p.x > 456:
		var q := p+Vector2(5.8*n,4.7*relief.get_noise_2dv(p+Vector2(281,75)))
		var peaks := 0.0
		for peak: Vector4 in RIDGELINE:
			var dx := (q.x-peak.x)/peak.w
			var dz := (q.y-peak.y)/(peak.w*0.83)
			if absf(dx)>1.1 or absf(dz)>1.1: continue
			var angle := atan2(dz,dx)
			var radi := sqrt(dx*dx+dz*dz)*(1+0.14*sin(4*angle+peak.x)+0.09*cos(7*angle+peak.y))
			peaks = maxf(peaks,maxf(0.0,1.0-radi)*peak.z)
		h += peaks + clampf(peaks*0.05,0,1)*(n*8.0+f*3.0)
	var wiggle := 0.055*n+0.019*f
	# Terrace islands have grass tops, weathered vertical faces and basal aprons.
	for island: Vector4 in ISLES:
		var along := Vector2(1.0,0.72)*island.w
		var rel := p-Vector2(island.x,island.y)
		var rag := 0.07*sin(atan2(rel.y,rel.x)*3+island.x)+wiggle
		h = maxf(h,-6.0 + _shelf(p,Vector2(island.x,island.y),along*1.23,island.z*0.41+6,rag,0.14) + _shelf(p,Vector2(island.x,island.y),along,island.z*0.59,rag,0.09))
	# Cliff-citadel west of the basin. Keep the entire courtyard flat.
	var city_q := (p-CROWN).abs()-Vector2(46,30)
	var city_d := Vector2(maxf(city_q.x,0),maxf(city_q.y,0)).length()+minf(maxf(city_q.x,city_q.y),0) + n*2.5
	h = lerpf(h, CASTLE_DECK, 1.0-smoothstep(20,37,city_d))
	# A second outward-projecting shelf sets the lower bailey beneath the upper castle.
	if p.x>69 and p.x<155 and p.y>287 and p.y<330:
		var shelf:=1.-smoothstep(.75,1.15,((p-Vector2(112,302))/Vector2(42,20)).length()+n*.09)
		h=lerpf(h,33.0,shelf)
	# A real graded causeway from the fields to the southern gate.
	# Raised source mesas and headrace; two falls follow the exact same course as the water.
	if p.y<198 and p.x>123 and p.x<252:
		var mesa1 := _shelf(p,Vector2(182,124),Vector2(51,34),63.0,wiggle,0.10)
		var mesa2 := _shelf(p,Vector2(188,151),Vector2(49,33),37.5,wiggle,0.13)
		h=maxf(h,maxf(mesa1,mesa2))
		if p.y>=100 and p.y<=190:
			var side := absf(p.x-stream_x(p.y))
			var width := stream_width(p.y)
			var lip := stream_level(p.y)
			var bed := lip-2.8 + 6.2*smoothstep(width-2.7,width+3.7,side)
			h=lerpf(h,bed,1.0-smoothstep(width+3.5,width+12.0,side))
	# A shelf road below the castle links the field to the island bridge.
	var trail := [Vector2(139,348),Vector2(149,329),Vector2(163,311),Vector2(175,291),Vector2(181,269),Vector2(180,250),Vector2(183,242)]
	if p.x>122 and p.x<193 and p.y>231 and p.y<358:
		var dist := _line_dist(p,trail)
		var y := lerpf(10.5,WEST_DECK,smoothstep(0,0.95,(348-p.y)/85.0))
		h=lerpf(h,y,1.-smoothstep(5.3,11.,dist))
	if absf(p.y-WEST_BRIDGE.y)<10.0:
		var abut := minf(p.distance_to(Vector2(181,242)),p.distance_to(Vector2(222,242)))
		h=lerpf(h,WEST_DECK,1.0-smoothstep(4.6,10.,abut))
	# A level abutment at both bridge ends blends into the adjacent road, never fills the river.
	if absf(p.x-BRIDGE_AT.x)<16:
		var dz := absf(p.y-BRIDGE_AT.y)
		var weight := smoothstep(11.5,18,dz)*(1.0-smoothstep(21,36,dz))*(1.0-smoothstep(4,14,absf(p.x-BRIDGE_AT.x)))
		h = lerpf(h,EAST_DECK,weight)
	# The west scenic trail, gate approach and waterfall overlook ascend a
	# surveyed ledge. These authored grades remain walkable after triangulation.
	if p.x<154 and p.x>38 and p.y>=270 and p.y<=360:
		h=_grade(p,ROADS[7][1],[10.5,12.,17.,21.,25.],h,5.8,11.)
	if p.x<194 and p.x>31 and p.y>=108 and p.y<=306:
		h=_grade(p,ROADS[11][1],[25.,23.,23.,26.,30.,41.,51.,58.,63.],h,5.8,11.)
	if p.x>140 and p.x<188 and p.y>130 and p.y<186:
		h=_grade(p,ROADS[10][1],[51.,45.,38.,34.],h,5.4,10.)
	# Blend the graded forks first; the broad uphill gate road has final say at the junction.
	if p.y>=278 and p.y<376 and p.x>90 and p.x<183:
		h=_grade(p,[Vector2(113,285),Vector2(113,299),Vector2(114,310),Vector2(118,327),Vector2(139,348),Vector2(167,362)],
			[40.0,33.0,33.0,22.2,10.5,9.5],h,5.9,14.0)
	if p.x>480 and p.x<535 and p.y>=248 and p.y<=315:
		h=_grade(p,[Vector2(503,305),Vector2(523,280),Vector2(520,258)],[8.6,10.0,13.0],h,4.5,9.5)
	h = lerpf(-6.5, h,smoothstep(-5,8+n*2.2,coast))
	return h

func sample(p: Vector2) -> float:
	if p.x<0 or p.y<0 or p.x>=EXT.x or p.y>=EXT.y: return -20
	var u := p/STEP
	var i := floori(u.x)+floori(u.y)*COLS
	var fx := fposmod(u.x,1.0)
	var fz := fposmod(u.y,1.0)
	var a := heightgrid[i]
	var b := heightgrid[i+1]
	var c := heightgrid[i+COLS]
	var d := heightgrid[i+COLS+1]
	return a +(b-a)*fx +(c-a)*fz if fx+fz<=1.0 else d +(c-d)*(1-fx)+(b-d)*(1-fz)

func deck(p: Vector2) -> bool:
	return absf(p.x-BRIDGE_AT.x)<=3.15 and absf(p.y-BRIDGE_AT.y)<=20.1

func water(p: Vector2) -> float:
	if p.y>=101 and p.y<=185 and absf(p.x-stream_x(p.y)) < stream_width(p.y)+0.8:
		return stream_level(p.y)
	return 0.0

func road_distance(p: Vector2) -> float:
	var best := INF
	for lane in ROADS:
		best=minf(best,_line_dist(p,lane[1])-float(lane[0]))
	return best

func field_at(p: Vector2) -> int:
	if p.y<265: return -1
	for i in FIELDS.size():
		var parcel: Array = FIELDS[i]
		var delta := (p-(parcel[0] as Vector2)).rotated(-float(parcel[2])).abs()
		var half: Vector2 = parcel[1]
		if delta.x<half.x and delta.y<half.y: return i
	return -1

func grove(p: Vector2) -> float:
	var best := 0.0
	for g: Vector3 in GROVES:
		var d := Vector2(p.x-g.x,p.y-g.y).length_squared()/g.z/g.z
		if d < 1.44: best=maxf(best,1.0-smoothstep(0.3,1.44,d))
	return best
