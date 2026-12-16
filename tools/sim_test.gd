extends SceneTree
## Headless physics sanity test:  godot --headless --fixed-fps 60 -s tools/sim_test.gd
## Checks drive direction, steering sign, top speed, braking and crash deformation.

var car: Car
var t := 0.0
var phase := 0
var log_t := 0.0
var wall: StaticBody3D
var start_pos := Vector3.ZERO


func _initialize() -> void:
	var g := StaticBody3D.new()
	g.collision_layer = 1
	var gs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(2000, 2, 2000)
	gs.shape = bx
	gs.position = Vector3(0, -1, 0)
	g.add_child(gs)
	root.add_child(g)
	var idx := 3
	for a in OS.get_cmdline_user_args():
		if a.begins_with("car="):
			idx = int(a.substr(4))
	car = Car.new()
	car.setup(CarDB.CARS[idx], Color.WHITE)
	root.add_child(car)
	car.position = Vector3(0, 1.2, 0)
	start_pos = car.position
	print("TEST car: ", CarDB.CARS[idx].name)


func _physics_process(delta: float) -> bool:
	t += delta
	log_t += delta
	var kmh := car.speed_kmh()
	match phase:
		0: # settle then accelerate straight
			if t > 1.0:
				car.throttle_in = 1.0
			if log_t > 2.0:
				log_t = 0.0
				print("t=%.1f pos=(%.1f,%.1f,%.1f) kmh=%.1f" % [t, car.global_position.x, car.global_position.y, car.global_position.z, kmh])
			if t > 25.0:
				var dz := car.global_position.z - start_pos.z
				print(">> phase0 done: moved dz=%.1f (negative means -Z is forward) speed=%.1f km/h" % [dz, kmh])
				phase = 1
				t = 0.0
		1: # steering right test
			car.steer_in = 1.0
			if t > 2.5:
				print(">> steer_in=+1 angular_velocity.y=%.3f (negative = turns right when driving -Z)  pos.x=%.1f" % [car.angular_velocity.y, car.global_position.x])
				car.steer_in = 0.0
				phase = 2
				t = 0.0
		2: # brake test
			car.throttle_in = 0.0
			car.brake_in = 1.0
			if log_t > 1.0:
				log_t = 0.0
				print("brake t=%.1f kmh=%.1f" % [t, kmh])
			if kmh < 1.0 or t > 10.0:
				print(">> braking finished at t=%.1f" % t)
				car.brake_in = 0.0
				phase = 3
				t = 0.0
		3: # build a wall and crash into it
			wall = StaticBody3D.new()
			wall.collision_layer = 1
			var ws := CollisionShape3D.new()
			var wb := BoxShape3D.new()
			wb.size = Vector3(30, 4, 1)
			ws.shape = wb
			wall.add_child(ws)
			root.add_child(wall)
			var f := car.fwd()
			wall.global_position = car.global_position + f * 60.0
			wall.global_position.y = 2.0
			wall.look_at(wall.global_position + f)
			car.reset_upright()
			car.set_heading(f)
			phase = 4
			t = 0.0
		4:
			car.throttle_in = 1.0
			if log_t > 1.0:
				log_t = 0.0
				print("crash-run t=%.1f kmh=%.1f dmg=%.2f" % [t, kmh, car.damage])
			if car.damage > 0.0 or t > 14.0:
				print(">> crash: damage=%.3f total_dmg=%.3f" % [car.damage, car.body_vis.total_dmg])
				var mx := 0.0
				for d in car.body_vis.disp:
					mx = maxf(mx, d.length())
				print(">> max vertex displacement = %.2f m, verts=%d" % [mx, car.body_vis.rest.size()])
				phase = 5
				t = 0.0
		5:
			if t > 1.0:
				quit()
	return false
