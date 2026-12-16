class_name HUD
extends Control
## Speed, damage bar, nearest city, coordinates, toast messages.

var speed_l: Label
var city_l: Label
var dmg_bar: ProgressBar
var toast_l: Label
var _toast_t := 0.0


func _mk(size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 8)
	add_child(l)
	return l


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	speed_l = _mk(64)
	speed_l.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	speed_l.position = Vector2(-90, -120)
	city_l = _mk(26)
	city_l.position = Vector2(24, 14)
	dmg_bar = ProgressBar.new()
	dmg_bar.show_percentage = false
	dmg_bar.custom_minimum_size = Vector2(260, 18)
	dmg_bar.position = Vector2(24, 100)
	dmg_bar.max_value = 100
	add_child(dmg_bar)
	toast_l = _mk(40)
	toast_l.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast_l.position = Vector2(-300, 110)
	toast_l.custom_minimum_size = Vector2(600, 0)
	toast_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func update_info(kmh: float, dmg: float, city_ar: String, km: float, lonlat: Vector2) -> void:
	speed_l.text = "%d كم/س" % int(kmh)
	city_l.text = "%s  (%d كم)\n%.2f°N  %.2f°E" % [city_ar, int(km), lonlat.y, lonlat.x]
	dmg_bar.value = dmg * 100.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.2, 0.8, 0.2).lerp(Color(0.9, 0.1, 0.1), dmg)
	dmg_bar.add_theme_stylebox_override("fill", sb)


func toast(t: String, secs: float = 2.5) -> void:
	toast_l.text = t
	_toast_t = secs


func _process(d: float) -> void:
	if _toast_t > 0.0:
		_toast_t -= d
		if _toast_t <= 0.0:
			toast_l.text = ""
