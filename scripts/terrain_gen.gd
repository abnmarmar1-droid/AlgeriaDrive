class_name TerrainGen
extends RefCounted
## Procedural terrain for all of Algeria: heights, colours, road flattening, coast/sea.

const ROAD_HALF := 4.5
const ROAD_FLAT := 14.0
const ROAD_BLEND := 46.0
const SEA_H := -6.0
const CITY_R := {1: 110.0, 2: 180.0, 3: 280.0}

var n_low := FastNoiseLite.new()
var n_mid := FastNoiseLite.new()
var n_dune := FastNoiseLite.new()
var n_col := FastNoiseLite.new()
var segs: Array = []      # {a, b, i}
var cities: Array = []    # {pos, r, h, size, idx}
var last_inside := true


func _init() -> void:
	Geo.setup()
	n_low.seed = 11
	n_low.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n_low.frequency = 0.00012
	n_mid.seed = 23
	n_mid.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n_mid.frequency = 0.0035
	n_mid.fractal_type = FastNoiseLite.FRACTAL_FBM
	n_mid.fractal_octaves = 3
	n_dune.seed = 5
	n_dune.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n_dune.frequency = 0.007
	n_dune.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	n_dune.fractal_octaves = 2
	n_col.seed = 77
	n_col.frequency = 0.02
	for i in Geo.CITIES.size():
		var c: Array = Geo.CITIES[i]
		var p: Vector2 = Geo.city_pos[i]
		cities.append({"pos": p, "r": CITY_R[c[5]], "h": base_h(p.x, p.y), "size": c[5], "idx": i})
	var k := 0
	for s in Geo.road_segs:
		segs.append({"a": s.a, "b": s.b, "i": k})
		k += 1


func _g(lon: float, lat: float, cx: float, cy: float, sx: float, sy: float) -> float:
	var dx := (lon - cx) / sx
	var dy := (lat - cy) / sy
	return exp(-(dx * dx + dy * dy) * 0.5)


func base_h2(x: float, z: float, lon: float, lat: float) -> float:
	var h := n_low.get_noise_2d(x, z) * 14.0 + 26.0
	h += 35.0 * smoothstep(33.0, 35.0, lat) * (1.0 - smoothstep(36.0, 37.0, lat))
	h += 70.0 * _g(lon, lat, 5.6, 23.4, 2.2, 1.8)    # Hoggar
	h += 40.0 * _g(lon, lat, 8.7, 25.5, 1.5, 1.5)    # Tassili n'Ajjer
	h += 35.0 * _g(lon, lat, 6.3, 35.3, 0.8, 0.5)    # Aures
	return h


func base_h(x: float, z: float) -> float:
	var ll := Geo.world_to_ll(Vector2(x, z))
	return base_h2(x, z, ll.x, ll.y)


func detail_amp(lon: float, lat: float) -> float:
	var a := 5.0
	a += 50.0 * smoothstep(35.0, 36.0, lat)
	a += 55.0 * _g(lon, lat, 5.6, 23.4, 2.2, 1.8)
	a += 35.0 * _g(lon, lat, 8.7, 25.5, 1.5, 1.5)
	a += 40.0 * _g(lon, lat, 6.3, 35.3, 0.9, 0.6)
	a += 15.0 * smoothstep(33.5, 34.5, lat) * (1.0 - smoothstep(35.0, 35.8, lat))
	return a


func dune_amp(lon: float, lat: float) -> float:
	var e := maxf(_g(lon, lat, -0.5, 30.5, 2.2, 1.4), _g(lon, lat, 7.0, 31.0, 1.8, 1.8))
	e = maxf(e, _g(lon, lat, -3.0, 25.5, 2.5, 1.5))
	return 24.0 * e


func _raw(x: float, z: float, lon: float, lat: float) -> float:
	var h := base_h2(x, z, lon, lat)
	h += n_mid.get_noise_2d(x, z) * detail_amp(lon, lat)
	var da := dune_amp(lon, lat)
	if da > 0.5:
		h += (n_dune.get_noise_2d(x, z) * 0.5 + 0.5) * da
	return h


func _is_sea(lon: float, lat: float) -> bool:
	return lat > 34.95 and lon > -2.35 and lon < 8.75


## Per-chunk context: only the cities / roads / border edges near the chunk (keeps sampling cheap).
func make_ctx(cmin: Vector2, cmax: Vector2) -> Dictionary:
	var c := (cmin + cmax) * 0.5
	var rad := (cmax - cmin).length() * 0.5 + 8.0
	var cs: Array = []
	for ci in cities:
		if c.distance_to(ci.pos) < ci.r + 90.0 + rad:
			cs.append(ci)
	var ss: Array = []
	for s in segs:
		if Geo.seg_dist(c, s.a, s.b) < ROAD_BLEND + rad:
			ss.append(s)
	var es: Array = []
	var has_coast := false
	for e in Geo.edges:
		if Geo.seg_dist(c, e.a, e.b) < rad + 60.0:
			es.append(e)
			if e.coast:
				has_coast = true
	return {"center": c, "cities": cs, "segs": ss, "edges": es, "has_coast": has_coast,
		"near_edge": not es.is_empty(), "inside0": Geo.point_inside(c)}


func height(x: float, z: float, ctx: Dictionary) -> float:
	var p := Vector2(x, z)
	var ll := Geo.world_to_ll(p)
	var h := _raw(x, z, ll.x, ll.y)
	for c in ctx.cities:
		var d: float = p.distance_to(c.pos)
		if d < c.r + 90.0:
			h = lerpf(h, c.h, 1.0 - smoothstep(c.r, c.r + 90.0, d))
	for s in ctx.segs:
		var cp := Geo.closest_on_seg(p, s.a, s.b)
		var d2 := p.distance_to(cp)
		if d2 < ROAD_BLEND:
			h = lerpf(h, base_h(cp.x, cp.y), 1.0 - smoothstep(ROAD_FLAT, ROAD_BLEND, d2))
	var inside: bool = ctx.inside0
	if ctx.near_edge:
		var cnt := 0
		for e in ctx.edges:
			if Geo.seg_intersect(ctx.center, p, e.a, e.b):
				cnt += 1
		inside = (ctx.inside0 != (cnt % 2 == 1))
	last_inside = inside
	if ctx.near_edge or not inside:
		var sd := INF
		if ctx.has_coast:
			var dm := INF
			for e in ctx.edges:
				if e.coast:
					dm = minf(dm, Geo.seg_dist(p, e.a, e.b))
			sd = dm if inside else -dm
		elif not inside:
			sd = -INF
		if inside or _is_sea(ll.x, ll.y):
			if sd < 40.0:
				h = lerpf(SEA_H, maxf(h, 0.8), smoothstep(-20.0, 40.0, sd))
	return h


func color_at(x: float, z: float, h: float, slope: float, inside: bool, ctx: Dictionary) -> Color:
	var ll := Geo.world_to_ll(Vector2(x, z))
	var lon := ll.x
	var lat := ll.y
	var n := n_col.get_noise_2d(x, z)
	if h < -0.3:
		return Color(0.20, 0.34, 0.40)
	if not inside:
		return Color(0.43, 0.42, 0.40) * (1.0 + n * 0.08)
	if h < 1.8 and ctx.has_coast:
		return Color(0.88, 0.80, 0.60)
	var steppe := smoothstep(32.5, 33.8, lat)
	var green := smoothstep(34.6, 35.8, lat)
	var base := Color(0.86, 0.72, 0.46).lerp(Color(0.62, 0.58, 0.36), steppe).lerp(Color(0.34, 0.48, 0.24), green)
	var hog := clampf(_g(lon, lat, 5.6, 23.4, 2.2, 1.8) * 1.6, 0.0, 0.8)
	base = base.lerp(Color(0.42, 0.30, 0.22), hog)
	base = base.lerp(Color(0.46, 0.41, 0.36), smoothstep(0.22, 0.45, slope))
	base *= 1.0 + n * 0.12
	var p := Vector2(x, z)
	for c in ctx.cities:
		var d: float = p.distance_to(c.pos)
		if d < c.r:
			base = base.lerp(Color(0.56, 0.54, 0.50), 0.65 * (1.0 - d / c.r))
	for s in ctx.segs:
		var dd := Geo.seg_dist(p, s.a, s.b)
		if dd < 12.0:
			base = base.lerp(Color(0.28, 0.28, 0.29), 1.0 - smoothstep(5.0, 12.0, dd))
	return base
