extends Node
## Autoload "Global": persistent settings + UI font/theme.

const SAVE_PATH := "user://settings.cfg"

var car_index: int = 0
var paint_index: int = 0
var start_city: String = "alger"
var quality: int = 1          # 0 low, 1 medium, 2 high
var use_tilt: bool = false
var font: Font = null
var ui_theme: Theme = null


func _ready() -> void:
	load_settings()
	_setup_font()


func _setup_font() -> void:
	var p := "res://assets/fonts/NotoSansArabic-Regular.ttf"
	if ResourceLoader.exists(p):
		var f := load(p) as FontFile
		if f != null:
			f.fallbacks = [ThemeDB.fallback_font]
			font = f
	if font == null:
		font = ThemeDB.fallback_font
	ui_theme = Theme.new()
	ui_theme.default_font = font
	ui_theme.default_font_size = 26
	get_tree().root.theme = ui_theme


func load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) != OK:
		return
	car_index = cf.get_value("game", "car", 0)
	paint_index = cf.get_value("game", "paint", 0)
	start_city = cf.get_value("game", "city", "alger")
	quality = cf.get_value("game", "quality", 1)
	use_tilt = cf.get_value("game", "tilt", false)


func save_settings() -> void:
	var cf := ConfigFile.new()
	cf.set_value("game", "car", car_index)
	cf.set_value("game", "paint", paint_index)
	cf.set_value("game", "city", start_city)
	cf.set_value("game", "quality", quality)
	cf.set_value("game", "tilt", use_tilt)
	cf.save(SAVE_PATH)
