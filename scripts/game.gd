extends Node3D
## Main gameplay scene: builds environment, world, car, camera, HUD and handles fast travel / pause.

var world: World
var car: Car
var cam: CameraRig
var touch: TouchControls
var hud: HUD
var map: MapView
var pause_panel: Control
var loading: Label
var sun: DirectionalLight3D
var _info_t := 0.0
var _safe_t := 0.0
var _last_safe := Vector3.ZERO
var _busy := false


func _ready() -> void:
	Geo.setup()
	_make_environment()
	world = World.new()
	world.name = "World"
	add_child(world)
	world.set_quality(Global.quality)

	var layer := CanvasLayer.new()
	add_child(layer)
	hud = HUD.new()
	layer.add_child(hud)
	touch = TouchControls.new()
	touch.tilt_enabled = Global.use_tilt
	layer.add_child(touch)
	map = MapView.new()
	layer.add_child(map)
	_build_pause(layer)
	loading = Label.new()
	loading.text = "جاري تحميل الجزائر..."
	loading.add_theme_font_size_override("font_size", 48)
	loading.set_anchors_preset(Control.PRESET_CENTER)
	loading.position = Vector2(-250, -30)
	layer.add_child(loading)

	touch.pressed_cam.connect(func(): cam.cycle())
	touch.pressed_reset.connect(func(): car.reset_upright())
	touch.pressed_map.connect(_open_map)
	touch.pressed_pause.connect(_toggle_pause)
	map.travel.connect(_on_travel)
	map.closed.connect(func(): get_tree().paused = false)

	var spec: Dictionary = CarDB.CARS[Global.car_index]
	car = Car.new()
	car.setup(spec, CarDB.PAINTS[Global.paint_index % CarDB.PAINTS.size()])
	add_child(car)
	cam = CameraRig.new()
	cam.target = car
	add_child(cam)
	car.crashed.connect(func(sev: float):
		cam.add_shake(sev)
		hud.toast("اصطدام!" if sev > 6.0 else "", 1.2))
	await _spawn(Geo.city_ids.get(Global.start_city, 0))


func _make_environment() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.25, 0.5, 0.85)
	sm.sky_horizon_color = Color(0.72, 0.82, 0.90)
	sm.ground_horizon_color = Color(0.72, 0.78, 0.82)
	sm.ground_bottom_color = Color(0.50, 0.55, 0.55)
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.fog_enabled = true
	env.fog_light_color = Color(0.75, 0.83, 0.90)
	env.fog_density = [0.0048, 0.0036, 0.0028][Global.quality]
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.light_energy = 1.1
	sun.shadow_enabled = Global.quality >= 2
	sun.directional_shadow_max_distance = 90.0
	add_child(sun)


func _build_pause(layer: CanvasLayer) -> void:
	pause_panel = PanelContainer.new()
	pause_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	pause_panel.set_anchors_preset(Control.PRESET_CENTER)
	pause_panel.position = Vector2(-200, -170)
	pause_panel.custom_minimum_size = Vector2(400, 0)
	pause_panel.visible = false
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	pause_panel.add_child(vb)
	var items := [["متابعة", _toggle_pause], ["إصلاح السيارة", func():
		car.repair()
		_toggle_pause()], ["القائمة الرئيسية", _to_menu]]
	for it in items:
		var b := Button.new()
		b.text = it[0]
		b.custom_minimum_size = Vector2(0, 80)
		b.pressed.connect(it[1])
		vb.add_child(b)
	layer.add_child(pause_panel)


func _toggle_pause() -> void:
	if map.visible or _busy:
		return
	pause_panel.visible = not pause_panel.visible
	get_tree().paused = pause_panel.visible


func _to_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func _open_map() -> void:
	if _busy or pause_panel.visible:
		return
	var p := Vector2(car.global_position.x, car.global_position.z)
	var f := car.fwd()
	map.open(p, Vector2(f.x, f.z))
	get_tree().paused = true


func _on_travel(ci: int) -> void:
	get_tree().paused = false
	await _spawn(ci)


func _spawn(ci: int) -> void:
	_busy = true
	loading.visible = true
	car.freeze = true
	var p2: Vector2 = Geo.city_pos[ci]
	var dir2 := Geo.road_dir_at(ci)
	world.target = null
	world.focus = Vector3(p2.x, 0, p2.y)
	var h := world.ground_height(p2)
	var pos := Vector3(p2.x, h + 1.8, p2.y)
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.global_transform = Transform3D(Basis.IDENTITY, pos)
	car.set_heading(Vector3(dir2.x, 0, dir2.y))
	await world.preload_around(pos, 3)
	world.target = car
	car.freeze = false
	_last_safe = pos
	cam.snap()
	loading.visible = false
	_busy = false
	hud.toast("مرحباً في " + String(Geo.CITIES[ci][1]), 3.0)


func _physics_process(delta: float) -> void:
	if car == null or _busy:
		return
	car.steer_in = touch.steer
	car.throttle_in = touch.throttle
	car.brake_in = touch.brake
	car.handbrake_in = touch.handbrake
	_info_t -= delta
	if _info_t <= 0.0:
		_info_t = 0.25
		var p := Vector2(car.global_position.x, car.global_position.z)
		var ci := Geo.nearest_city(p)
		var km := p.distance_to(Geo.city_pos[ci]) / Geo.KM_TO_M
		hud.update_info(car.speed_kmh(), car.damage, Geo.CITIES[ci][1], km, Geo.world_to_ll(p))
	_safe_t -= delta
	if _safe_t <= 0.0:
		_safe_t = 1.0
		var p2 := Vector2(car.global_position.x, car.global_position.z)
		if Geo.point_inside(p2):
			if car.global_position.y > -3.0:
				_last_safe = car.global_position + Vector3.UP * 1.0
		else:
			var ed := INF
			for e in Geo.edges:
				ed = minf(ed, Geo.seg_dist(p2, e.a, e.b))
			if ed > 60.0:
				hud.toast("خارج حدود الجزائر!", 2.0)
				car.linear_velocity = Vector3.ZERO
				car.global_position = _last_safe
		var gh := world.ground_height(p2)
		if car.global_position.y < gh - 25.0:
			car.linear_velocity = Vector3.ZERO
			car.global_position = Vector3(p2.x, gh + 2.0, p2.y)
