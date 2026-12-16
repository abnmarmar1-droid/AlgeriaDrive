class_name CameraRig
extends Camera3D
## Chase / far / hood camera with crash shake.

var target: Car
var mode := 0
var shake := 0.0
var _yaw := 0.0
var _first := true


func _ready() -> void:
	far = 1500.0
	near = 0.15
	fov = 72.0
	current = true


func cycle() -> void:
	mode = (mode + 1) % 3


func add_shake(sev: float) -> void:
	shake = minf(shake + sev * 0.02, 0.6)


func snap() -> void:
	_first = true


func _physics_process(delta: float) -> void:
	if target == null:
		return
	var f := target.fwd()
	f.y = 0.0
	if f.length() < 0.01:
		return
	var heading := Vector2(f.x, f.z).angle()
	if _first:
		_yaw = heading
	_yaw = lerp_angle(_yaw, heading, 1.0 - exp(-4.0 * delta))
	var d := Vector3(cos(_yaw), 0.0, sin(_yaw))
	var cp := target.global_position
	if mode == 2:
		var xf := target.global_transform * Transform3D(Basis(Vector3.UP, 0.0 if CarDB.FRONT_SIGN < 0.0 else PI), Vector3(0, 0.62, -0.1 * CarDB.FRONT_SIGN))
		global_transform = xf
	else:
		var dist := 7.0 if mode == 0 else 12.0
		var hgt := 2.7 if mode == 0 else 5.0
		var goal := cp - d * dist + Vector3.UP * hgt
		if _first:
			global_position = goal
		else:
			global_position = global_position.lerp(goal, 1.0 - exp(-9.0 * delta))
		look_at(cp + d * 4.0 + Vector3.UP * 1.0, Vector3.UP)
	_first = false
	if shake > 0.001:
		h_offset = randf_range(-shake, shake) * 0.5
		v_offset = randf_range(-shake, shake) * 0.5
		shake = move_toward(shake, 0.0, delta * 1.2)
	else:
		h_offset = 0.0
		v_offset = 0.0
