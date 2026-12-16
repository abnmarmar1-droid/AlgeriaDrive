class_name Car
extends VehicleBody3D
## Drivable car: VehicleBody3D + deformable body + impact damage, debris, sparks, smoke, sound.

signal crashed(severity: float)

var spec: Dictionary = {}
var body_vis: CarBody
var wheel_nodes: Array = []
var rear_wheels: Array = []
var steer_in := 0.0          # -1 left .. +1 right
var throttle_in := 0.0
var brake_in := 0.0
var handbrake_in := false
var damage := 0.0            # 0..1
var top_ms := 50.0
var power := 1500.0
var wb_len := 2.6

var _prev_vel := Vector3.ZERO
var _acc_sev := 0.0
var _acc_pos := Vector3.ZERO
var _acc_n := 0
var _acc_dir := Vector3.ZERO
var _dent_cd := 0.0
var _flip_t := 0.0
var _engine: AudioStreamPlayer
var _crash: AudioStreamPlayer
var _smoke: CPUParticles3D
var _paint := Color.WHITE
var _rng := RandomNumberGenerator.new()


func fwd() -> Vector3:
	return global_transform.basis.z * CarDB.FRONT_SIGN


func speed_kmh() -> float:
	return linear_velocity.length() * 3.6


func setup(sp: Dictionary, paint: Color) -> void:
	spec = sp
	_paint = paint
	_rng.randomize()
	var L: float = sp.L
	var W: float = sp.W
	var wr: float = sp.wr
	mass = sp.mass
	power = float(sp.power) * 2.4
	top_ms = float(sp.top) / 3.6
	linear_damp = 0.02
	angular_damp = 0.6
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 8
	collision_layer = 2
	collision_mask = 1
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, -0.30, 0)

	body_vis = CarBody.new()
	body_vis.build(sp, paint)
	add_child(body_vis)

	var ground := -(CarDB.REST_LEN + wr)
	var y0 := ground + float(sp.clear)
	var y1 := y0 + float(sp.low_h)
	# collision shapes
	var cs1 := CollisionShape3D.new()
	var b1 := BoxShape3D.new()
	b1.size = Vector3(W - 0.08, float(sp.low_h) - 0.04, L - 0.12)
	cs1.shape = b1
	cs1.position = Vector3(0, (y0 + y1) * 0.5, 0)
	add_child(cs1)
	var cs2 := CollisionShape3D.new()
	var b2 := BoxShape3D.new()
	var cl := (float(sp.cab1) - float(sp.cab0)) * L
	b2.size = Vector3(W * 0.78, float(sp.cab_h) * 0.85, cl * 0.82)
	cs2.shape = b2
	var fb := L * 0.5 - float(sp.cab0) * L
	var bb := L * 0.5 - float(sp.cab1) * L
	cs2.position = Vector3(0, y1 + float(sp.cab_h) * 0.45, (fb + bb) * 0.5 * CarDB.FRONT_SIGN)
	add_child(cs2)

	# wheels
	var wbase: float = float(sp.get("wb", 0.61)) * L
	wb_len = wbase
	var track := W * 0.5 - 0.11
	for sz in [1.0, -1.0]:
		for sx in [-1.0, 1.0]:
			var front: bool = sz > 0.0
			var w := VehicleWheel3D.new()
			w.position = Vector3(sx * track, 0.0, sz * wbase * 0.5 * CarDB.FRONT_SIGN)
			w.wheel_radius = wr
			w.wheel_rest_length = CarDB.REST_LEN
			w.suspension_travel = 0.22
			w.suspension_stiffness = sp.stiff
			w.suspension_max_force = float(sp.mass) * 7.0
			w.damping_compression = 0.9
			w.damping_relaxation = 1.1
			w.wheel_friction_slip = 4.5
			w.wheel_roll_influence = 0.25
			var drive: String = sp.drive
			w.use_as_steering = front
			w.use_as_traction = (drive == "awd") or (drive == "fwd" and front) or (drive == "rwd" and not front)
			w.add_child(CarBody.make_wheel(sp))
			add_child(w)
			wheel_nodes.append(w)
			if not front:
				rear_wheels.append(w)

	# smoke when badly damaged
	_smoke = CPUParticles3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.2
	sm.height = 0.4
	sm.radial_segments = 6
	sm.rings = 3
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.vertex_color_use_as_albedo = true
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.material = smat
	_smoke.mesh = sm
	_smoke.amount = 18
	_smoke.lifetime = 1.8
	_smoke.local_coords = false
	_smoke.direction = Vector3.UP
	_smoke.spread = 18.0
	_smoke.initial_velocity_min = 1.2
	_smoke.initial_velocity_max = 2.2
	_smoke.gravity = Vector3(0, 0.6, 0)
	_smoke.scale_amount_min = 0.8
	_smoke.scale_amount_max = 2.2
	var gr := Gradient.new()
	gr.set_color(0, Color(0.25, 0.25, 0.25, 0.7))
	gr.set_color(1, Color(0.5, 0.5, 0.5, 0.0))
	_smoke.color_ramp = gr
	_smoke.position = Vector3(0, y1 + 0.1, L * 0.3 * CarDB.FRONT_SIGN)
	_smoke.emitting = false
	add_child(_smoke)

	# sound
	_engine = AudioStreamPlayer.new()
	_engine.stream = AudioGen.engine_loop()
	_engine.volume_db = -14.0
	add_child(_engine)
	_crash = AudioStreamPlayer.new()
	_crash.stream = AudioGen.crash()
	add_child(_crash)


func _ready() -> void:
	if _engine != null and is_inside_tree():
		_engine.play()


func _physics_process(delta: float) -> void:
	var v := linear_velocity
	var spd := v.length()
	var fs := v.dot(fwd())
	var dm := 1.0 - 0.45 * damage

	# steering (less lock at speed)
	var max_st := lerpf(0.55, 0.11, clampf(spd / 33.0, 0.0, 1.0))
	var pull := 0.0
	if damage > 0.5:
		pull = 0.03 * (damage - 0.5) * 2.0 * signf(sin(float(spec.mass)))
	var target := (steer_in * max_st + pull) * CarDB.STEER_SIGN
	steering = move_toward(steering, target, delta * (3.0 + 2.0 * (1.0 - clampf(spd / 25.0, 0.0, 1.0))))

	# throttle / brake / reverse
	var ef := 0.0
	var br := 0.0
	if throttle_in > 0.05:
		if fs < -1.0:
			br = throttle_in * 30.0
		else:
			ef = throttle_in * power * dm * clampf(1.0 - pow(maxf(fs, 0.0) / top_ms, 3.0), 0.0, 1.0)
	if brake_in > 0.05:
		if fs > 1.0:
			br = maxf(br, brake_in * 11.0)
		else:
			ef = -brake_in * power * 0.55 * clampf(1.0 - maxf(-fs, 0.0) / 11.0, 0.0, 1.0)
	engine_force = ef
	brake = br
	var hb := 40.0 if handbrake_in else 0.0
	for w in rear_wheels:
		w.brake = hb
		w.wheel_friction_slip = 2.2 if handbrake_in else 4.5

	# aero drag + downforce
	if spd > 0.5:
		apply_central_force(-v * spd * 0.13)
		apply_central_force(Vector3.DOWN * mass * minf(spd * spd * 0.0012, 10.0))

	# apply buffered impact
	_dent_cd -= delta
	if _acc_n > 0 and _dent_cd <= 0.0:
		_apply_impact()

	# auto-unflip
	if global_transform.basis.y.y < 0.35 and spd < 2.0:
		_flip_t += delta
		if _flip_t > 3.0:
			reset_upright()
	else:
		_flip_t = 0.0

	_update_sound(spd, fs)
	_smoke.emitting = damage > 0.55 and spd > 0.5 or damage > 0.8


func _update_sound(spd: float, fs: float) -> void:
	if _engine == null:
		return
	var kmh := spd * 3.6
	var gears := [0.0, 28.0, 52.0, 82.0, 118.0, 160.0, 400.0]
	var g := 0
	for i in range(1, gears.size()):
		if kmh >= gears[i]:
			g = i
	g = mini(g, gears.size() - 2)
	var ratio := clampf((kmh - gears[g]) / (gears[g + 1] - gears[g]), 0.0, 1.0)
	_engine.pitch_scale = 0.55 + ratio * 1.25 + throttle_in * 0.18
	_engine.volume_db = -16.0 + throttle_in * 5.0


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var v := state.linear_velocity
	var cc := state.get_contact_count()
	if cc > 0:
		var dv := v - _prev_vel
		var sev := dv.length()
		if sev > 1.2:
			var pos := Vector3.ZERO
			var n := 0
			for i in cc:
				var nrm := state.get_contact_local_normal(i)
				if nrm.y > 0.85 and sev < 9.0:
					continue
				pos += state.get_contact_local_position(i)
				n += 1
			if n > 0:
				_acc_sev += sev
				_acc_pos += pos / n
				_acc_n += 1
				_acc_dir += dv
	_prev_vel = v


func _apply_impact() -> void:
	var sev := _acc_sev
	var gpos := _acc_pos / _acc_n
	var gdir := _acc_dir
	_acc_sev = 0.0
	_acc_pos = Vector3.ZERO
	_acc_n = 0
	_acc_dir = Vector3.ZERO
	_dent_cd = 0.10
	if sev < 1.5:
		return
	var inv := global_transform.affine_inverse()
	var lp := inv * gpos
	# if the contact point is reported relative to the body already, keep it
	if lp.length() > 6.0:
		lp = gpos
	var ld := global_transform.basis.inverse() * gdir
	if ld.length() < 0.01:
		ld = (-lp).normalized()
	# keep the dent point on the body surface
	lp = Vector3(clampf(lp.x, -1.2, 1.2), clampf(lp.y, -0.6, 1.2), clampf(lp.z, -3.0, 3.0))
	body_vis.apply_dent(lp, ld, sev)
	damage = body_vis.total_dmg
	crashed.emit(sev)
	_crash.pitch_scale = _rng.randf_range(0.8, 1.2)
	_crash.volume_db = linear_to_db(clampf(sev / 14.0, 0.12, 1.0))
	_crash.play()
	var wpos := global_transform * lp
	_spark(wpos, sev)
	if sev > 5.0:
		_debris(wpos, gdir, int(clampf(sev / 4.0, 1.0, 4.0)))


func _spark(pos: Vector3, sev: float) -> void:
	var p := CPUParticles3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.05, 0.05, 0.05)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.7, 0.2)
	bm.material = mat
	p.mesh = bm
	p.one_shot = true
	p.amount = int(clampf(sev * 2.0, 8.0, 40.0))
	p.lifetime = 0.6
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 80.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 7.0
	p.gravity = Vector3(0, -9.8, 0)
	p.emitting = true
	p.finished.connect(p.queue_free)
	get_parent().add_child(p)
	p.global_position = pos


func _debris(pos: Vector3, dir: Vector3, count: int) -> void:
	var parent := get_parent()
	var group := get_tree().get_nodes_in_group("debris")
	while group.size() > 14:
		group[0].queue_free()
		group.remove_at(0)
	for i in count:
		var rb := RigidBody3D.new()
		rb.add_to_group("debris")
		rb.collision_layer = 4
		rb.collision_mask = 1
		rb.mass = 4.0
		var sz := Vector3(_rng.randf_range(0.15, 0.45), _rng.randf_range(0.05, 0.12), _rng.randf_range(0.15, 0.4))
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = sz
		var mat := StandardMaterial3D.new()
		mat.albedo_color = _paint if _rng.randf() < 0.7 else Color(0.1, 0.1, 0.1)
		bm.material = mat
		mi.mesh = bm
		rb.add_child(mi)
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = sz
		cs.shape = bx
		rb.add_child(cs)
		parent.add_child(rb)
		rb.global_position = pos + Vector3(_rng.randf_range(-0.2, 0.2), 0.2, _rng.randf_range(-0.2, 0.2))
		rb.linear_velocity = linear_velocity * 0.6 + dir.normalized() * 2.5 + Vector3(_rng.randf_range(-2, 2), _rng.randf_range(1.5, 4.0), _rng.randf_range(-2, 2))
		rb.angular_velocity = Vector3(_rng.randf_range(-6, 6), _rng.randf_range(-6, 6), _rng.randf_range(-6, 6))
		var tm := get_tree().create_timer(9.0)
		tm.timeout.connect(rb.queue_free)


func set_heading(front: Vector3) -> void:
	front.y = 0.0
	if front.length() < 0.01:
		front = Vector3(0, 0, -1)
	var d := front.normalized() * -CarDB.FRONT_SIGN
	global_transform = Transform3D(Basis.looking_at(d, Vector3.UP), global_position)


func reset_upright() -> void:
	var f := fwd()
	var p := global_position + Vector3.UP * 1.5
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_transform = Transform3D(Basis.IDENTITY, p)
	set_heading(f)
	_flip_t = 0.0


func repair() -> void:
	body_vis.repair()
	damage = 0.0
