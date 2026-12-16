class_name Geo
extends RefCounted
## Geography of Algeria: projection, border polygon, cities and road network.
## World axes: +X = east, +Z = south (so north is -Z, the default Godot "forward").
## Scale: 1 real km = KM_TO_M game metres (default 1:100).  Change KM_TO_M to rescale the whole map.

const KM_TO_M := 10.0
const LON0 := 3.0
const LAT0 := 28.0
const KM_LON := 98.0
const KM_LAT := 111.0
const M_PER_LON := KM_LON * KM_TO_M
const M_PER_LAT := KM_LAT * KM_TO_M

# [id, arabic, french, lon, lat, size(1..3)]
const CITIES := [
	["alger", "الجزائر العاصمة", "Alger", 3.06, 36.75, 3],
	["oran", "وهران", "Oran", -0.64, 35.70, 3],
	["constantine", "قسنطينة", "Constantine", 6.61, 36.36, 3],
	["annaba", "عنابة", "Annaba", 7.77, 36.90, 2],
	["tlemcen", "تلمسان", "Tlemcen", -1.31, 34.88, 2],
	["sba", "سيدي بلعباس", "Sidi Bel Abbès", -0.63, 35.19, 2],
	["mostaganem", "مستغانم", "Mostaganem", 0.09, 35.93, 2],
	["chlef", "الشلف", "Chlef", 1.33, 36.17, 2],
	["blida", "البليدة", "Blida", 2.83, 36.47, 2],
	["medea", "المدية", "Médéa", 2.75, 36.26, 1],
	["tizi", "تيزي وزو", "Tizi Ouzou", 4.05, 36.71, 2],
	["bejaia", "بجاية", "Béjaïa", 5.08, 36.75, 2],
	["bouira", "البويرة", "Bouira", 3.90, 36.37, 1],
	["bba", "برج بوعريريج", "Bordj Bou Arréridj", 4.76, 36.07, 1],
	["setif", "سطيف", "Sétif", 5.41, 36.19, 2],
	["jijel", "جيجل", "Jijel", 5.77, 36.82, 1],
	["skikda", "سكيكدة", "Skikda", 6.90, 36.88, 2],
	["batna", "باتنة", "Batna", 6.17, 35.56, 2],
	["tebessa", "تبسة", "Tébessa", 8.12, 35.40, 1],
	["biskra", "بسكرة", "Biskra", 5.73, 34.85, 2],
	["msila", "المسيلة", "M'Sila", 4.54, 35.70, 1],
	["djelfa", "الجلفة", "Djelfa", 3.25, 34.67, 2],
	["tiaret", "تيارت", "Tiaret", 1.32, 35.37, 1],
	["saida", "سعيدة", "Saïda", 0.15, 34.83, 1],
	["mascara", "معسكر", "Mascara", 0.14, 35.40, 1],
	["elbayadh", "البيض", "El Bayadh", 1.02, 33.68, 1],
	["naama", "النعامة", "Naâma", -0.31, 33.27, 1],
	["laghouat", "الأغواط", "Laghouat", 2.88, 33.80, 2],
	["ghardaia", "غرداية", "Ghardaïa", 3.67, 32.49, 2],
	["elmenia", "المنيعة", "El Menia", 2.88, 30.58, 1],
	["timimoun", "تيميمون", "Timimoun", 0.23, 29.26, 1],
	["adrar", "أدرار", "Adrar", -0.29, 27.87, 2],
	["bechar", "بشار", "Béchar", -2.22, 31.62, 2],
	["tindouf", "تندوف", "Tindouf", -8.15, 27.67, 1],
	["ouargla", "ورقلة", "Ouargla", 5.32, 31.95, 2],
	["hmessaoud", "حاسي مسعود", "Hassi Messaoud", 6.07, 31.68, 1],
	["touggourt", "تقرت", "Touggourt", 6.06, 33.10, 1],
	["eloued", "الوادي", "El Oued", 6.86, 33.36, 2],
	["insalah", "عين صالح", "In Salah", 2.47, 27.20, 1],
	["illizi", "إليزي", "Illizi", 8.48, 26.50, 1],
	["djanet", "جانت", "Djanet", 9.48, 24.55, 1],
	["tamanrasset", "تمنراست", "Tamanrasset", 5.52, 22.79, 2],
	["inguezzam", "عين قزام", "In Guezzam", 5.77, 19.85, 1],
	["khenchela", "خنشلة", "Khenchela", 7.14, 35.43, 1],
	["guelma", "قالمة", "Guelma", 7.43, 36.46, 1],
	["souk", "سوق أهراس", "Souk Ahras", 7.95, 36.29, 1],
]

const ROADS := [
	["alger", "blida"], ["blida", "medea"], ["medea", "bouira"], ["alger", "tizi"], ["tizi", "bejaia"],
	["bejaia", "setif"], ["bouira", "bba"], ["bba", "setif"], ["setif", "constantine"],
	["constantine", "skikda"], ["constantine", "guelma"], ["guelma", "annaba"], ["guelma", "souk"],
	["souk", "tebessa"], ["constantine", "batna"], ["batna", "biskra"], ["batna", "khenchela"],
	["khenchela", "tebessa"], ["setif", "batna"], ["setif", "jijel"], ["jijel", "skikda"],
	["alger", "chlef"], ["chlef", "mostaganem"], ["mostaganem", "oran"], ["oran", "sba"],
	["sba", "tlemcen"], ["sba", "saida"], ["saida", "tiaret"], ["tiaret", "chlef"], ["tiaret", "medea"],
	["mascara", "sba"], ["mascara", "tiaret"], ["saida", "elbayadh"], ["elbayadh", "naama"],
	["naama", "bechar"], ["medea", "djelfa"], ["djelfa", "laghouat"], ["djelfa", "msila"],
	["msila", "setif"], ["djelfa", "biskra"], ["laghouat", "ghardaia"], ["elbayadh", "laghouat"],
	["ghardaia", "elmenia"], ["ghardaia", "ouargla"], ["ouargla", "hmessaoud"], ["ouargla", "touggourt"],
	["touggourt", "eloued"], ["touggourt", "biskra"], ["eloued", "tebessa"], ["elmenia", "timimoun"],
	["timimoun", "adrar"], ["bechar", "adrar"], ["bechar", "tindouf"], ["elmenia", "insalah"],
	["insalah", "adrar"], ["insalah", "tamanrasset"], ["tamanrasset", "inguezzam"],
	["ouargla", "illizi"], ["illizi", "djanet"], ["tamanrasset", "illizi"],
]

# Approximate coastline, west -> east, (lon, lat)
const COAST := [
	Vector2(-2.21, 35.09), Vector2(-1.86, 35.10), Vector2(-1.38, 35.30), Vector2(-1.00, 35.50),
	Vector2(-0.65, 35.80), Vector2(-0.31, 35.90), Vector2(0.10, 36.02), Vector2(0.45, 36.22),
	Vector2(0.95, 36.45), Vector2(1.31, 36.56), Vector2(1.75, 36.60), Vector2(2.19, 36.65),
	Vector2(2.60, 36.65), Vector2(3.06, 36.82), Vector2(3.40, 36.85), Vector2(3.91, 36.96),
	Vector2(4.50, 36.90), Vector2(5.08, 36.80), Vector2(5.77, 36.88), Vector2(6.45, 37.08),
	Vector2(6.90, 36.95), Vector2(7.40, 37.05), Vector2(7.77, 36.98), Vector2(8.45, 36.95),
	Vector2(8.62, 36.94),
]

# Approximate land borders, clockwise from the Tunisian coast back to the Moroccan coast.
const BORDER := [
	Vector2(8.46, 36.62), Vector2(8.25, 36.15), Vector2(8.30, 35.50), Vector2(8.40, 35.00),
	Vector2(8.05, 34.40), Vector2(7.60, 34.00), Vector2(7.65, 33.55), Vector2(8.25, 33.15),
	Vector2(8.75, 32.75), Vector2(9.05, 32.20), Vector2(9.20, 31.70), Vector2(9.52, 30.23),
	Vector2(9.95, 29.40), Vector2(9.85, 27.80), Vector2(9.95, 26.60), Vector2(10.00, 25.20),
	Vector2(11.50, 24.00), Vector2(11.98, 23.52), Vector2(10.60, 22.90), Vector2(8.90, 21.70),
	Vector2(7.80, 21.20), Vector2(5.90, 19.50), Vector2(4.25, 19.15), Vector2(3.25, 19.45),
	Vector2(1.85, 20.55), Vector2(1.15, 21.10), Vector2(-0.50, 21.85), Vector2(-2.50, 23.30),
	Vector2(-4.80, 24.98), Vector2(-8.67, 27.67), Vector2(-8.67, 28.70), Vector2(-7.60, 29.40),
	Vector2(-6.40, 29.65), Vector2(-5.00, 30.05), Vector2(-4.00, 30.70), Vector2(-3.20, 31.35),
	Vector2(-2.95, 31.80), Vector2(-2.30, 32.55), Vector2(-1.95, 33.40), Vector2(-1.75, 34.05),
	Vector2(-1.70, 34.70),
]

static var _ok := false
static var poly := PackedVector2Array()
static var edges: Array = []        # {a, b, coast}
static var city_pos: Array = []     # Vector2 (world) per CITIES index
static var city_ids := {}           # id -> index
static var road_segs: Array = []    # {a, b}


static func ll_to_world(lon: float, lat: float) -> Vector2:
	return Vector2((lon - LON0) * M_PER_LON, (LAT0 - lat) * M_PER_LAT)


static func world_to_ll(p: Vector2) -> Vector2:
	return Vector2(LON0 + p.x / M_PER_LON, LAT0 - p.y / M_PER_LAT)


static func setup() -> void:
	if _ok:
		return
	_ok = true
	var pts: Array = []
	for v in COAST:
		pts.append(ll_to_world(v.x, v.y))
	var nc := pts.size()
	for v in BORDER:
		pts.append(ll_to_world(v.x, v.y))
	poly = PackedVector2Array(pts)
	var n := pts.size()
	for i in n:
		edges.append({"a": pts[i], "b": pts[(i + 1) % n], "coast": i < nc - 1})
	for i in CITIES.size():
		var c: Array = CITIES[i]
		city_pos.append(ll_to_world(c[3], c[4]))
		city_ids[c[0]] = i
	for r in ROADS:
		road_segs.append({"a": city_pos[city_ids[r[0]]], "b": city_pos[city_ids[r[1]]]})


static func point_inside(p: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(p, poly)


static func closest_on_seg(p: Vector2, a: Vector2, b: Vector2) -> Vector2:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 < 0.0001:
		return a
	var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return a + ab * t


static func seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	return p.distance_to(closest_on_seg(p, a, b))


static func seg_intersect(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> bool:
	return Geometry2D.segment_intersects_segment(a, b, c, d) != null


## Liang-Barsky clip of segment a-b to the rectangle mn..mx. Returns [] or [p0, p1].
static func clip_seg(a: Vector2, b: Vector2, mn: Vector2, mx: Vector2) -> Array:
	var t0 := 0.0
	var t1 := 1.0
	var d := b - a
	var p := [-d.x, d.x, -d.y, d.y]
	var q := [a.x - mn.x, mx.x - a.x, a.y - mn.y, mx.y - a.y]
	for i in 4:
		var pi: float = p[i]
		var qi: float = q[i]
		if absf(pi) < 0.000001:
			if qi < 0.0:
				return []
		else:
			var r := qi / pi
			if pi < 0.0:
				if r > t1:
					return []
				t0 = maxf(t0, r)
			else:
				if r < t0:
					return []
				t1 = minf(t1, r)
	return [a + d * t0, a + d * t1]


static func nearest_city(p: Vector2) -> int:
	var best := 0
	var bd := INF
	for i in city_pos.size():
		var d: float = p.distance_squared_to(city_pos[i])
		if d < bd:
			bd = d
			best = i
	return best


static func road_dir_at(ci: int) -> Vector2:
	var cp: Vector2 = city_pos[ci]
	for s in road_segs:
		if s.a.is_equal_approx(cp):
			return (s.b - s.a).normalized()
		if s.b.is_equal_approx(cp):
			return (s.a - s.b).normalized()
	return Vector2(0, -1)
