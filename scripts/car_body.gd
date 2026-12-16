class_name CarBody
extends MeshInstance3D
## Procedural low-poly car body whose vertices can be dented on impact (soft-body style crumpling).
## Vertices are stored per triangle (non-indexed) and displaced by a function of their REST position only,
## so duplicated vertices always move together (no cracks).

const K_PAINT := 0
const K_GLASS := 1
const K_LIGHT_F := 2
const K_LIGHT_R := 3
const K_TRIM := 4

const C_GLASS := Color(0.10, 0.15, 0.20)
const C_CRACK := Color(0.78, 0.84, 0.86)
const C_TRIM := Color(0.07, 0.07, 0.08)
const C_DARK := Color(0.16, 0.13, 0.11)

var rest := PackedVector3Array()
var kinds := PackedByteArray()
var disp := PackedVector3Array()
var dmg := PackedFloat32Array()
var paint := Color.WHITE
var total_dmg := 0.0
var _mat: StandardMaterial3D
var _center := Vector3.ZERO


func build(spec: Dictionary, paint_color: Color) -> void:
	paint = paint_color
	var L: float = spec.L
	var W: float = spec.W
	var wr: float = spec.wr
	var ground := -(CarDB.REST_LEN + wr)
	var y0 := ground + float(spec.clear)
	var y1 := y0 + float(spec.low_h)
	var cab_h: float = spec.cab_h
	var hw := W * 0.5
	_center = Vector3(0, (y0 + y1 + cab_h) * 0.5, 0)
	# lower body (0)
	_part(0, _box(y0, y1, L * 0.5, -L * 0.5, L * 0.5 - float(spec.hood), -L * 0.5 + float(spec.trunk), hw, hw * 0.96), Vector3(0, (y0 + y1) * 0.5, 0))
	# cabin (1)
	var fb := L * 0.5 - float(spec.cab0) * L
	var bb := L * 0.5 - float(spec.cab1) * L
	var cc := Vector3(0, y1 + cab_h * 0.5, (fb + bb) * 0.5 * CarDB.FRONT_SIGN)
	_part(1, _box(y1 - 0.02, y1 + cab_h, fb, bb, fb - float(spec.roof_f), bb + float(spec.roof_b), hw * 0.92, hw * 0.78), cc)
	# pickup bed (2)
	if int(spec.bed) == 1:
		var bf := L * 0.5 - float(spec.cab1) * L - 0.05
		var bbk := -L * 0.5 + 0.05
		_part(2, _box(y1 - 0.02, y1 + 0.30, bf, bbk, bf, bbk, hw * 0.97, hw * 0.97), Vector3(0, y1 + 0.14, (bf + bbk) * 0.5 * CarDB.FRONT_SIGN))
	disp.resize(rest.size())
	dmg.resize(rest.size())
	_mat = StandardMaterial3D.new()
	_mat.vertex_color_use_as_albedo = true
	_mat.roughness = 0.45
	_mat.metallic = 0.1
	_rebuild()


## 8 corners; index = ix + 2*iy + 4*iz ; ix 0=left 1=right ; iy 0=bottom 1=top ; iz 0=front 1=back.
## f values are distances toward the front (positive = front).
func _box(yb: float, yt: float, f_front_b: float, f_back_b: float, f_front_t: float, f_back_t: float, w_b: float, w_t: float) -> Array:
	var s := CarDB.FRONT_SIGN
	var c: Array = []
	c.resize(8)
	for iz in 2:
		for iy in 2:
			for ix in 2:
				var w := w_b if iy == 0 else w_t
				var f := 0.0
				if iz == 0:
					f = f_front_b if iy == 0 else f_front_t
				else:
					f = f_back_b if iy == 0 else f_back_t
				c[ix + 2 * iy + 4 * iz] = Vector3((-w if ix == 0 else w), (yb if iy == 0 else yt), f * s)
	return c


func _bil(p00: Vector3, p10: Vector3, p01: Vector3, p11: Vector3, u: float, v: float) -> Vector3:
	return p00.lerp(p10, u).lerp(p01.lerp(p11, u), v)


func _part(part: int, c: Array, pc: Vector3) -> void:
	# faces: 0 front 1 back 2 left 3 right 4 top  -> [p00 p10 p01 p11] with u,v axes
	var faces := [
		[c[0], c[1], c[2], c[3]],
		[c[4], c[5], c[6], c[7]],
		[c[0], c[4], c[2], c[6]],
		[c[1], c[5], c[3], c[7]],
		[c[2], c[3], c[6], c[7]],
	]
	for fi in 5:
		var f: Array = faces[fi]
		var nu := clampi(int(ceil(f[0].distance_to(f[1]) / 0.38)), 2, 14)
		var nv := clampi(int(ceil(f[0].distance_to(f[2]) / 0.38)), 2, 8)
		for iv in nv:
			for iu in nu:
				var q00 := _bil(f[0], f[1], f[2], f[3], float(iu) / nu, float(iv) / nv)
				var q10 := _bil(f[0], f[1], f[2], f[3], float(iu + 1) / nu, float(iv) / nv)
				var q01 := _bil(f[0], f[1], f[2], f[3], float(iu) / nu, float(iv + 1) / nv)
				var q11 := _bil(f[0], f[1], f[2], f[3], float(iu + 1) / nu, float(iv + 1) / nv)
				var kd := _kind(part, fi, (iu + 0.5) / nu, (iv + 0.5) / nv)
				_add_tri(q00, q10, q11, kd, pc)
				_add_tri(q00, q11, q01, kd, pc)


func _add_tri(a: Vector3, b: Vector3, c: Vector3, kd: int, pc: Vector3) -> void:
	var g := (b - a).cross(c - a)
	var cen := (a + b + c) / 3.0
	if g.dot(cen - pc) > 0.0:
		var t := b
		b = c
		c = t
	for p in [a, b, c]:
		rest.append(p)
		kinds.append(kd)


func _kind(part: int, face: int, u: float, v: float) -> int:
	if part == 0:
		match face:
			0:
				if v < 0.28:
					return K_TRIM
				if v >= 0.42 and v < 0.85 and (u < 0.26 or u > 0.74):
					return K_LIGHT_F
				if v >= 0.35 and v < 0.7 and u > 0.34 and u < 0.66:
					return K_TRIM
			1:
				if v < 0.28:
					return K_TRIM
				if v >= 0.45 and v < 0.9 and (u < 0.22 or u > 0.78):
					return K_LIGHT_R
			2, 3:
				if v < 0.10:
					return K_TRIM
		return K_PAINT
	if part == 1:
		match face:
			0:
				if u > 0.07 and u < 0.93 and v > 0.06 and v < 0.92:
					return K_GLASS
			1:
				if u > 0.12 and u < 0.88 and v > 0.10 and v < 0.90:
					return K_GLASS
			2, 3:
				if u > 0.08 and u < 0.92 and v > 0.12 and v < 0.90:
					return K_GLASS
		return K_PAINT
	if face == 4:
		return K_TRIM
	return K_PAINT


func _hash(p: Vector3) -> float:
	return fposmod(sin(p.x * 127.1 + p.y * 311.7 + p.z * 74.7) * 43758.5453, 1.0)


func _vcol(i: int) -> Color:
	var d := dmg[i]
	match kinds[i]:
		K_PAINT:
			var cdn := paint.lerp(C_DARK, clampf(d * 0.85, 0.0, 0.9))
			if d > 0.2:
				cdn = cdn.lerp(Color(0.45, 0.25, 0.12), 0.35 * _hash(rest[i] * 3.0))
			return cdn
		K_GLASS:
			if d > 0.35:
				return C_CRACK
			return C_GLASS.lerp(C_CRACK, clampf(d * 1.5, 0.0, 0.5))
		K_LIGHT_F:
			return Color(1.0, 0.95, 0.72) if d < 0.3 else C_TRIM
		K_LIGHT_R:
			return Color(0.80, 0.05, 0.05) if d < 0.3 else Color(0.2, 0.02, 0.02)
	return C_TRIM.lerp(C_DARK, clampf(d, 0.0, 1.0))


func _rebuild() -> void:
	var cnt := rest.size()
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	verts.resize(cnt)
	norms.resize(cnt)
	cols.resize(cnt)
	for i in cnt:
		verts[i] = rest[i] + disp[i]
		cols[i] = _vcol(i)
	for t in range(0, cnt, 3):
		var nn := -(verts[t + 1] - verts[t]).cross(verts[t + 2] - verts[t])
		var l := nn.length()
		nn = nn / l if l > 0.000001 else Vector3.UP
		norms[t] = nn
		norms[t + 1] = nn
		norms[t + 2] = nn
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	m.surface_set_material(0, _mat)
	mesh = m


## p and dir are in the car's local space. sev ~ speed change in m/s.
func apply_dent(p: Vector3, dir: Vector3, sev: float) -> void:
	var depth := clampf(sev * 0.035, 0.04, 0.55)
	var r := clampf(0.6 + sev * 0.08, 0.6, 2.6)
	dir = dir.normalized()
	var any := false
	for i in rest.size():
		var cur := rest[i] + disp[i]
		var d := cur.distance_to(p)
		if d < r:
			var w := pow(1.0 - d / r, 1.6)
			var hs := _hash(rest[i])
			var push := dir * depth * w * (0.7 + 0.6 * hs)
			push += Vector3(sin(hs * 40.0), cos(hs * 53.0) * 0.5, sin(hs * 71.0)) * depth * w * 0.35
			if absf(dir.y) < 0.5 and cur.y > p.y:
				push.y += depth * w * 0.35 * hs
			var nd := disp[i] + push
			if nd.length() > 0.75:
				nd = nd.normalized() * 0.75
			disp[i] = nd
			dmg[i] += w * clampf(sev * 0.12, 0.05, 1.0)
			any = true
	if any:
		total_dmg = clampf(total_dmg + sev * 0.012, 0.0, 1.0)
		_rebuild()


func repair() -> void:
	for i in rest.size():
		disp[i] = Vector3.ZERO
		dmg[i] = 0.0
	total_dmg = 0.0
	_rebuild()


static func make_wheel(spec: Dictionary) -> Node3D:
	var wr: float = spec.wr
	var root := Node3D.new()
	var tw := 0.22
	var tire := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = wr
	cm.bottom_radius = wr
	cm.height = tw
	cm.radial_segments = 14
	cm.rings = 1
	var tm := StandardMaterial3D.new()
	tm.albedo_color = Color(0.06, 0.06, 0.07)
	tm.roughness = 1.0
	cm.material = tm
	tire.mesh = cm
	tire.rotation_degrees = Vector3(0, 0, 90)
	root.add_child(tire)
	var bar := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(tw + 0.03, wr * 1.25, wr * 0.22)
	var hm := StandardMaterial3D.new()
	hm.albedo_color = Color(0.7, 0.72, 0.75)
	bm.material = hm
	bar.mesh = bm
	root.add_child(bar)
	return root
