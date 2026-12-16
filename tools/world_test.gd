extends SceneTree
## Headless world test:  godot --headless --fixed-fps 60 -s tools/world_test.gd

var world: World
var car: Car
var step := 0
var names := ["alger", "oran", "tamanrasset", "tindouf"]
var ci := 0
var frames := 0


func _initialize() -> void:
	Geo.setup()
	world = World.new()
	root.add_child(world)
	car = Car.new()
	car.setup(CarDB.CARS[0], Color.WHITE)
	root.add_child(car)
	_go.call_deferred()


func _go() -> void:
	var idx: int = Geo.city_ids[names[ci]]
	var p2: Vector2 = Geo.city_pos[idx]
	var t0 := Time.get_ticks_msec()
	car.freeze = true
	world.target = null
	var h := world.ground_height(p2)
	car.global_position = Vector3(p2.x, h + 1.8, p2.y)
	car.linear_velocity = Vector3.ZERO
	await world.preload_around(car.global_position, 3)
	print("%s: ground=%.1f chunks=%d load=%d ms" % [names[ci], h, world.chunks.size(), Time.get_ticks_msec() - t0])
	world.target = car
	car.freeze = false
	frames = 0


func _physics_process(_d: float) -> bool:
	frames += 1
	if frames == 150 and ci < names.size():
		print("   car y after settle=%.2f (ground %.2f) speed=%.2f" % [car.global_position.y, world.ground_height(Vector2(car.global_position.x, car.global_position.z)), car.linear_velocity.length()])
		ci += 1
		if ci >= names.size():
			# drive Algiers -> east on the road for a while
			quit()
		else:
			_go()
	return false
