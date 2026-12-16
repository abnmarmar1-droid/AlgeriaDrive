extends Control
## Main menu: pick car, colour, start city, quality, tilt steering.

var idx := 0
var paint_i := 0
var preview_vp: SubViewport
var preview_root: Node3D
var name_l: Label
var stats_l: Label
var city_opt: OptionButton
var q_opt: OptionButton
var tilt_cb: CheckBox


func _ready() -> void:
	Geo.setup()
	if "--autotest" in OS.get_cmdline_user_args():
		call_deferred("_start")
		return
	idx = Global.car_index
	paint_i = Global.paint_index
	_build_ui()
	_show_car()


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.12, 0.09)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var hb := HBoxContainer.new()
	hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	hb.offset_left = 20
	hb.offset_top = 20
	hb.offset_right = -20
	hb.offset_bottom = -20
	hb.add_theme_constant_override("separation", 20)
	add_child(hb)

	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	svc.size_flags_stretch_ratio = 1.3
	hb.add_child(svc)
	preview_vp = SubViewport.new()
	preview_vp.own_world_3d = true
	preview_vp.transparent_bg = false
	svc.add_child(preview_vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.10, 0.18, 0.16)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.75, 0.8)
	env.ambient_light_energy = 0.7
	var we := WorldEnvironment.new()
	we.environment = env
	preview_vp.add_child(we)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35, -40, 0)
	preview_vp.add_child(light)
	var cam := Camera3D.new()
	cam.position = Vector3(5.2, 1.9, 5.8)
	preview_vp.add_child(cam)
	cam.look_at(Vector3(0, 0.3, 0))
	preview_root = Node3D.new()
	preview_vp.add_child(preview_root)

	var vb := VBoxContainer.new()
	vb.custom_minimum_size = Vector2(500, 0)
	vb.add_theme_constant_override("separation", 10)
	hb.add_child(vb)
	var title := Label.new()
	title.text = "Algeria Drive\nقيادة الجزائر"
	title.add_theme_font_size_override("font_size", 44)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)
	name_l = Label.new()
	name_l.add_theme_font_size_override("font_size", 34)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(name_l)
	stats_l = Label.new()
	stats_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(stats_l)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for d in [-1, 1]:
		var b := Button.new()
		b.text = "<  السابقة" if d < 0 else "التالية  >"
		b.custom_minimum_size = Vector2(200, 70)
		b.pressed.connect(_change.bind(d))
		row.add_child(b)
	vb.add_child(row)
	var crow := HBoxContainer.new()
	crow.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in CarDB.PAINTS.size():
		var cb := Button.new()
		cb.text = "●"
		cb.custom_minimum_size = Vector2(60, 60)
		cb.add_theme_font_size_override("font_size", 40)
		cb.add_theme_color_override("font_color", CarDB.PAINTS[i])
		cb.pressed.connect(_set_paint.bind(i))
		crow.add_child(cb)
	vb.add_child(crow)
	city_opt = OptionButton.new()
	for c in Geo.CITIES:
		city_opt.add_item(c[1])
	city_opt.select(Geo.city_ids.get(Global.start_city, 0) if Geo.city_ids.size() > 0 else 0)
	vb.add_child(_labeled("مدينة البداية", city_opt))
	q_opt = OptionButton.new()
	q_opt.add_item("منخفضة")
	q_opt.add_item("متوسطة")
	q_opt.add_item("عالية")
	q_opt.select(Global.quality)
	vb.add_child(_labeled("الجودة", q_opt))
	tilt_cb = CheckBox.new()
	tilt_cb.text = "التوجيه بإمالة الهاتف"
	tilt_cb.button_pressed = Global.use_tilt
	vb.add_child(tilt_cb)
	var go := Button.new()
	go.text = "ابدأ القيادة"
	go.custom_minimum_size = Vector2(0, 90)
	go.add_theme_font_size_override("font_size", 36)
	go.pressed.connect(_start)
	vb.add_child(go)


func _labeled(t: String, c: Control) -> Control:
	var h := HBoxContainer.new()
	var l := Label.new()
	l.text = t
	l.custom_minimum_size = Vector2(180, 0)
	h.add_child(l)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(c)
	return h


func _change(d: int) -> void:
	idx = posmod(idx + d, CarDB.CARS.size())
	_show_car()


func _set_paint(i: int) -> void:
	paint_i = i
	_show_car()


func _show_car() -> void:
	for c in preview_root.get_children():
		c.queue_free()
	var spec: Dictionary = CarDB.CARS[idx]
	var body := CarBody.new()
	body.build(spec, CarDB.PAINTS[paint_i])
	preview_root.add_child(body)
	var wr: float = spec.wr
	var track: float = float(spec.W) * 0.5 - 0.11
	var wb: float = float(spec.get("wb", 0.61)) * float(spec.L)
	for sz in [1.0, -1.0]:
		for sx in [-1.0, 1.0]:
			var w := CarBody.make_wheel(spec)
			w.position = Vector3(sx * track, -CarDB.REST_LEN, sz * wb * 0.5 * CarDB.FRONT_SIGN)
			preview_root.add_child(w)
	name_l.text = "%s\n%s" % [spec.ar, spec.name]
	stats_l.text = "السرعة القصوى %d كم/س  •  الوزن %d كغ  •  الدفع %s" % [spec.top, spec.mass, String(spec.drive).to_upper()]


func _process(delta: float) -> void:
	if preview_root != null:
		preview_root.rotate_y(delta * 0.6)


func _start() -> void:
	if city_opt != null:
		Global.car_index = idx
		Global.paint_index = paint_i
		Global.start_city = Geo.CITIES[city_opt.selected][0]
		Global.quality = q_opt.selected
		Global.use_tilt = tilt_cb.button_pressed
		Global.save_settings()
	get_tree().change_scene_to_file("res://scenes/game.tscn")
