class_name Mesher
extends RefCounted
## Tiny flat-shaded mesh builder (boxes, cones, quads) with correct Godot (clockwise) winding.

var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var uv := PackedVector2Array()

const WALL_UV := Vector2(0.02, 0.02)


func tri(a: Vector3, b: Vector3, d: Vector3, n_out: Vector3, col: Color,
		ua: Vector2 = WALL_UV, ub: Vector2 = WALL_UV, ud: Vector2 = WALL_UV) -> void:
	if (b - a).cross(d - a).dot(n_out) > 0.0:
		var t := b
		b = d
		d = t
		var tu := ub
		ub = ud
		ud = tu
	var nn := n_out.normalized()
	v.append(a); v.append(b); v.append(d)
	n.append(nn); n.append(nn); n.append(nn)
	c.append(col); c.append(col); c.append(col)
	uv.append(ua); uv.append(ub); uv.append(ud)


## a,b,c,d must be in perimeter order.
func quad(a: Vector3, b: Vector3, cc: Vector3, d: Vector3, n_out: Vector3, col: Color,
		ua: Vector2 = WALL_UV, ub: Vector2 = WALL_UV, uc: Vector2 = WALL_UV, ud: Vector2 = WALL_UV) -> void:
	tri(a, b, cc, n_out, col, ua, ub, uc)
	tri(a, cc, d, n_out, col, ua, uc, ud)


func box(center: Vector3, size: Vector3, col: Color, windows: bool = true) -> void:
	var h := size * 0.5
	var x0 := center.x - h.x
	var x1 := center.x + h.x
	var y0 := center.y - h.y
	var y1 := center.y + h.y
	var z0 := center.z - h.z
	var z1 := center.z + h.z
	var su := size.z / 8.0
	var sx := size.x / 8.0
	var sv := size.y / 7.0
	if not windows:
		su = 0.0
		sx = 0.0
		sv = 0.0
	var o := WALL_UV
	var dark := col * 0.92
	quad(Vector3(x0, y0, z0), Vector3(x0, y0, z1), Vector3(x0, y1, z1), Vector3(x0, y1, z0), Vector3.LEFT, dark,
		Vector2(0, sv) + o, Vector2(su, sv) + o, Vector2(su, 0) + o, Vector2(0, 0) + o)
	quad(Vector3(x1, y0, z0), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3.RIGHT, dark,
		Vector2(0, sv) + o, Vector2(su, sv) + o, Vector2(su, 0) + o, Vector2(0, 0) + o)
	quad(Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1, y1, z0), Vector3(x0, y1, z0), Vector3.FORWARD, col,
		Vector2(0, sv) + o, Vector2(sx, sv) + o, Vector2(sx, 0) + o, Vector2(0, 0) + o)
	quad(Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x0, y1, z1), Vector3.BACK, col,
		Vector2(0, sv) + o, Vector2(sx, sv) + o, Vector2(sx, 0) + o, Vector2(0, 0) + o)
	quad(Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3(x0, y1, z1), Vector3.UP, col * 0.8)


func cone(base_center: Vector3, radius: float, height: float, col: Color, sides: int = 6) -> void:
	var apex := base_center + Vector3(0, height, 0)
	for k in sides:
		var a0 := TAU * k / sides
		var a1 := TAU * (k + 1) / sides
		var p0 := base_center + Vector3(cos(a0), 0, sin(a0)) * radius
		var p1 := base_center + Vector3(cos(a1), 0, sin(a1)) * radius
		var am := (a0 + a1) * 0.5
		tri(apex, p0, p1, Vector3(cos(am), 0.5, sin(am)), col)


func to_mesh(mat: Material) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_COLOR] = c
	arrays[Mesh.ARRAY_TEX_UV] = uv
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	m.surface_set_material(0, mat)
	return m


func is_empty() -> bool:
	return v.is_empty()
