class_name TouchControls
extends Control
## Multi-touch on-screen controls + keyboard + optional tilt steering.

signal pressed_cam
signal pressed_reset
signal pressed_map
signal pressed_pause

const TILT_SIGN := 1.0   # flip to -1.0 if tilt steering feels inverted on your phone

var steer := 0.0
var throttle := 0.0
var brake := 0.0
var handbrake := false
var tilt_enabled := false
var _rects := {}
var _held := {}
var _labels := {"left": "", "right": "", "gas": "بنزين", "brake": "فرامل", "hb": "فرملة اليد",
	"cam": "كاميرا", "reset": "إعادة", "map": "خريطة", "pause": "II"}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	get_viewport().size_changed.connect(_layout)
	_layout()


func _layout() -> void:
	var s := get_viewport_rect().size
	var m := 24.0
	var bw := 150.0
	_rects = {
		"left": Rect2(m, s.y - bw - m, bw, bw),
		"right": Rect2(m + bw + 16, s.y - bw - m, bw, bw),
		"gas": Rect2(s.x - 190 - m, s.y - 250 - m, 190, 250),
		"brake": Rect2(s.x - 190 - m - 160 - 16, s.y - 150 - m, 160, 150),
		"hb": Rect2(s.x - 190 - m - 160 - 16, s.y - 150 - m - 100, 160, 84),
		"cam": Rect2(s.x - 100, 16, 90, 70),
		"reset": Rect2(s.x - 200, 16, 90, 70),
		"map": Rect2(s.x - 300, 16, 90, 70),
		"pause": Rect2(s.x - 400, 16, 90, 70),
	}
	queue_redraw()


func _hit(pos: Vector2) -> String:
	for k in _rects:
		if _rects[k].has_point(pos):
			return k
	return ""


func _is_hold(b: String) -> bool:
	return b in ["left", "right", "gas", "brake", "hb"]


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			var b := _hit(event.position)
			if b != "":
				if _is_hold(b):
					_held[event.index] = b
				else:
					_tap(b)
		else:
			_held.erase(event.index)
	elif event is InputEventScreenDrag:
		var b := _hit(event.position)
		if _is_hold(b):
			_held[event.index] = b
		else:
			_held.erase(event.index)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_C: pressed_cam.emit()
			KEY_R: pressed_reset.emit()
			KEY_M: pressed_map.emit()
			KEY_ESCAPE: pressed_pause.emit()


func _tap(b: String) -> void:
	match b:
		"cam": pressed_cam.emit()
		"reset": pressed_reset.emit()
		"map": pressed_map.emit()
		"pause": pressed_pause.emit()


func _process(_d: float) -> void:
	var vals := _held.values()
	var l := vals.has("left") or Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A)
	var r := vals.has("right") or Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D)
	steer = (1.0 if r else 0.0) - (1.0 if l else 0.0)
	if tilt_enabled and not l and not r:
		var a := Input.get_accelerometer()
		var sgn := TILT_SIGN * (-1.0 if DisplayServer.screen_get_orientation() == DisplayServer.SCREEN_LANDSCAPE else 1.0)
		steer = clampf(a.y / 5.0 * sgn, -1.0, 1.0)
		if absf(steer) < 0.08:
			steer = 0.0
	throttle = 1.0 if (vals.has("gas") or Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W)) else 0.0
	brake = 1.0 if (vals.has("brake") or Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S)) else 0.0
	handbrake = vals.has("hb") or Input.is_key_pressed(KEY_SPACE)
	queue_redraw()


func _draw() -> void:
	var act := _held.values()
	for k in _rects:
		var r: Rect2 = _rects[k]
		var on := act.has(k)
		var col := Color(1, 1, 1, 0.38 if on else 0.16)
		draw_rect(r, col, true)
		draw_rect(r, Color(1, 1, 1, 0.5), false, 2.0)
		var c := r.get_center()
		if k == "left" or k == "right":
			var d := -1.0 if k == "left" else 1.0
			draw_colored_polygon(PackedVector2Array([c + Vector2(-d * 34, 0), c + Vector2(d * 22, -38), c + Vector2(d * 22, 38)]), Color(1, 1, 1, 0.8))
		else:
			var t: String = _labels[k]
			var fs := 26 if r.size.x > 100 else 20
			var sz := Global.font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
			draw_string(Global.font, c + Vector2(-sz.x * 0.5, sz.y * 0.25), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.9))
