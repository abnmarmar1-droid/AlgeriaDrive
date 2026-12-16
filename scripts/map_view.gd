class_name MapView
extends Control
## Full-screen map of Algeria. Tap a city to fast-travel there.

signal travel(city_index: int)
signal closed

var player_pos := Vector2.ZERO
var player_dir := Vector2(0, -1)
var _scale := 0.03
var _origin := Vector2.ZERO
var _poly := PackedVector2Array()
var _close := Rect2()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	Geo.setup()


func open(p: Vector2, d: Vector2) -> void:
	player_pos = p
	player_dir = d
	visible = true
	_fit()
	queue_redraw()


func _fit() -> void:
	var s := get_viewport_rect().size
	var mn := Vector2(INF, INF)
	var mx := Vector2(-INF, -INF)
	for p in Geo.poly:
		mn = mn.min(p)
		mx = mx.max(p)
	_scale = minf((s.x - 40.0) / (mx.x - mn.x), (s.y - 40.0) / (mx.y - mn.y))
	_origin = Vector2((s.x - (mx.x - mn.x) * _scale) * 0.5, (s.y - (my(mx, mn)) * _scale) * 0.5) - mn * _scale
	_poly = PackedVector2Array()
	for p in Geo.poly:
		_poly.append(w2m(p))
	_close = Rect2(s.x - 110, 10, 100, 60)


func my(mx: Vector2, mn: Vector2) -> float:
	return mx.y - mn.y


func w2m(p: Vector2) -> Vector2:
	return p * _scale + _origin


func _gui_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _close.has_point(event.position):
			visible = false
			closed.emit()
			return
		var best := -1
		var bd := 40.0
		for i in Geo.city_pos.size():
			var d := w2m(Geo.city_pos[i]).distance_to(event.position)
			if d < bd:
				bd = d
				best = i
		if best >= 0:
			visible = false
			travel.emit(best)
	accept_event()


func _draw() -> void:
	var s := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, s), Color(0.06, 0.09, 0.13, 0.96))
	if _poly.size() > 2:
		if not Geometry2D.triangulate_polygon(_poly).is_empty():
			draw_colored_polygon(_poly, Color(0.80, 0.72, 0.52))
		var closed_poly := _poly.duplicate()
		closed_poly.append(_poly[0])
		draw_polyline(closed_poly, Color(0.1, 0.5, 0.2), 3.0)
	for sg in Geo.road_segs:
		draw_line(w2m(sg.a), w2m(sg.b), Color(0.35, 0.25, 0.2), 2.0)
	for i in Geo.city_pos.size():
		var c: Array = Geo.CITIES[i]
		var m := w2m(Geo.city_pos[i])
		draw_circle(m, 4.0 + float(c[5]) * 1.5, Color(0.8, 0.1, 0.1))
		draw_string(Global.font, m + Vector2(7, -5), c[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.1, 0.1, 0.1))
	var pm := w2m(player_pos)
	var ang := player_dir.angle()
	var tri := PackedVector2Array([Vector2(14, 0), Vector2(-9, 8), Vector2(-9, -8)])
	for k in tri.size():
		tri[k] = pm + tri[k].rotated(ang)
	draw_colored_polygon(tri, Color(0.1, 0.4, 1.0))
	draw_rect(_close, Color(0.7, 0.1, 0.1, 0.9))
	draw_string(Global.font, _close.position + Vector2(18, 40), "إغلاق", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color.WHITE)
	draw_string(Global.font, Vector2(20, 36), "اضغط على مدينة للانتقال السريع", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color.WHITE)
