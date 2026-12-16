class_name World
extends Node3D
## Open world manager: streams 128 m terrain chunks around the player (terrain, roads, cities, trees, collision).

const CHUNK := 128.0
const CELLS := 16
const CELL := CHUNK / CELLS

class Chunk extends Node3D:
	var key := Vector2i.ZERO
	var has_col := false
	var faces := PackedVector3Array()
	var boxes: Array = []          # [center(Vector3 local), size(Vector3)]

var gen: TerrainGen
var target: Node3D = null
var focus := Vector3.ZERO
var view_r := 4
var col_r := 2
var chunks := {}
var _last_c := Vector2i(1 << 29, 1 << 29)
var _queue: Array = []
var _mat_terrain: StandardMaterial3D
var _mat_road: StandardMaterial3D
var _mat_bld: StandardMaterial3D
var _mat_tree: StandardMaterial3D
var _water: MeshInstance3D


func _init() -> void:
	gen = TerrainGen.new()
	_make_materials()


func _ready() -> void:
	_water = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(7000, 7000)
	_water.mesh = pm
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.10, 0.36, 0.55, 0.85)
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.roughness = 0.2
	_water.material_override = wm
	_water.position.y = -0.4
	add_child(_water)


func set_quality(q: int) -> void:
	view_r = [3, 4, 5][clampi(q, 0, 2)]


func _make_materials() -> void:
	_mat_terrain = StandardMaterial3D.new()
	_mat_terrain.vertex_color_use_as_albedo = true
	_mat_terrain.roughness = 1.0
	_mat_terrain.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	_mat_road = StandardMaterial3D.new()
	_mat_road.albedo_texture = _road_texture()
	_mat_road.roughness = 0.95
	_mat_road.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	_mat_bld = StandardMaterial3D.new()
	_mat_bld.vertex_color_use_as_albedo = true
	_mat_bld.albedo_texture = _window_texture()
	_mat_bld.roughness = 0.9
	_mat_tree = StandardMaterial3D.new()
	_mat_tree.vertex_color_use_as_albedo = true
	_mat_tree.roughness = 1.0
	_mat_tree.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX


func _road_texture() -> ImageTexture:
	var w := 64
	var h := 128
	var img := Image.create(w, h, true, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for y in h:
		for x in w:
			var g := 0.22 + rng.randf() * 0.05
			var col := Color(g, g, g * 1.03, 1.0)
			if x < 3 or x >= w - 3:
				col = Color(0.9, 0.9, 0.9)
			elif (x >= 31 and x <= 32) and (y % 64) < 36:
				col = Color(0.95, 0.85, 0.3)
			img.set_pixel(x, y, col)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _window_texture() -> ImageTexture:
	var s := 64
	var img := Image.create(s, s, true, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 1))
	for by in 2:
		for bx in 2:
			for y in range(8, 24):
				for x in range(9, 23):
					var shade := 0.20 + 0.10 * float(y - 8) / 16.0
					img.set_pixel(bx * 32 + x, by * 32 + y, Color(shade * 0.9, shade * 1.05, shade * 1.25, 1))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func ground_height(p: Vector2) -> float:
	var ctx := gen.make_ctx(p - Vector2(2, 2), p + Vector2(2, 2))
	return gen.height(p.x, p.y, ctx)


func _process(_delta: float) -> void:
	var p := focus
	if target != null:
		p = target.global_position
	var c := Vector2i(floori(p.x / CHUNK), floori(p.z / CHUNK))
	if c != _last_c:
		_last_c = c
		_refresh_queue(c)
	var t0 := Time.get_ticks_usec()
	while not _queue.is_empty():
		var k: Vector2i = _queue.pop_front()
		if not chunks.has(k):
			_build_chunk(k, c)
		if Time.get_ticks_usec() - t0 > 3500:
			break
	# lazily add collision to chunks that came into range
	for dz in range(-col_r, col_r + 1):
		for dx in range(-col_r, col_r + 1):
			var k := Vector2i(c.x + dx, c.y + dz)
			if chunks.has(k) and not chunks[k].has_col:
				_add_collision(chunks[k])
				break
	_water.position.x = snappedf(p.x, 200.0)
	_water.position.z = snappedf(p.z, 200.0)


func _refresh_queue(c: Vector2i) -> void:
	_queue.clear()
	var drop: Array = []
	for k in chunks:
		if maxi(absi(k.x - c.x), absi(k.y - c.y)) > view_r + 1:
			drop.append(k)
	for k in drop:
		chunks[k].queue_free()
		chunks.erase(k)
	var want: Array = []
	for dz in range(-view_r, view_r + 1):
		for dx in range(-view_r, view_r + 1):
			var k := Vector2i(c.x + dx, c.y + dz)
			if not chunks.has(k):
				want.append([dx * dx + dz * dz, k])
	want.sort_custom(func(a, b): return a[0] < b[0])
	for w in want:
		_queue.append(w[1])


## Builds every chunk around `pos` immediately (used at spawn / fast-travel). Yields every few chunks.
func preload_around(pos: Vector3, radius: int = 3) -> void:
	focus = pos
	var c := Vector2i(floori(pos.x / CHUNK), floori(pos.z / CHUNK))
	_last_c = c
	_refresh_queue(c)
	var n := 0
	var list: Array = []
	for dz in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			list.append(Vector2i(c.x + dx, c.y + dz))
	for k in list:
		if not chunks.has(k):
			_build_chunk(k, c)
			n += 1
			if n % 4 == 0 and is_inside_tree():
				await get_tree().process_frame
	for dz in range(-col_r, col_r + 1):
		for dx in range(-col_r, col_r + 1):
			var k := Vector2i(c.x + dx, c.y + dz)
			if chunks.has(k):
				_add_collision(chunks[k])


func _build_chunk(k: Vector2i, center_chunk: Vector2i) -> void:
	var cmin := Vector2(k.x, k.y) * CHUNK
	var cmax := cmin + Vector2(CHUNK, CHUNK)
	var ctx := gen.make_ctx(cmin, cmax)
	var ch := Chunk.new()
	ch.key = k
	ch.position = Vector3(cmin.x, 0.0, cmin.y)

	# ---- heights (with 1-cell border for normals)
	var n := CELLS + 3
	var hs := PackedFloat32Array()
	hs.resize(n * n)
	var ins := PackedByteArray()
	ins.resize(n * n)
	for j in n:
		for i in n:
			var x := cmin.x + (i - 1) * CELL
			var z := cmin.y + (j - 1) * CELL
			hs[j * n + i] = gen.height(x, z, ctx)
			ins[j * n + i] = 1 if gen.last_inside else 0

	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var m1 := CELLS + 1
	verts.resize(m1 * m1)
	norms.resize(m1 * m1)
	cols.resize(m1 * m1)
	for j in m1:
		for i in m1:
			var gi := (j + 1) * n + (i + 1)
			var h := hs[gi]
			var nrm := Vector3(hs[gi - 1] - hs[gi + 1], 2.0 * CELL, hs[gi - n] - hs[gi + n]).normalized()
			var idx := j * m1 + i
			verts[idx] = Vector3(i * CELL, h, j * CELL)
			norms[idx] = nrm
			cols[idx] = gen.color_at(cmin.x + i * CELL, cmin.y + j * CELL, h, 1.0 - nrm.y, ins[gi] == 1, ctx)
	var indices := PackedInt32Array()
	var faces := PackedVector3Array()
	for j in CELLS:
		for i in CELLS:
			var a := j * m1 + i
			var b := a + 1
			var c := a + m1
			var d := c + 1
			indices.append_array([a, b, c, b, d, c])
			faces.append_array([verts[a], verts[b], verts[c], verts[b], verts[d], verts[c]])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = indices
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	am.surface_set_material(0, _mat_terrain)
	var mi := MeshInstance3D.new()
	mi.mesh = am
	ch.add_child(mi)
	ch.faces = faces

	# ---- roads
	var rm := _road_mesh(ctx, cmin, cmax)
	if rm != null:
		var ri := MeshInstance3D.new()
		ri.mesh = rm
		ri.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ch.add_child(ri)

	# ---- cities, trees, labels
	_props(ch, ctx, cmin, cmax)

	add_child(ch)
	chunks[k] = ch
	if maxi(absi(k.x - center_chunk.x), absi(k.y - center_chunk.y)) <= col_r:
		_add_collision(ch)


func _road_mesh(ctx: Dictionary, cmin: Vector2, cmax: Vector2) -> ArrayMesh:
	if ctx.segs.is_empty():
		return null
	var m := Mesher.new()
	var hw := TerrainGen.ROAD_HALF
	for s in ctx.segs:
		var cl := Geo.clip_seg(s.a, s.b, cmin - Vector2(0.5, 0.5), cmax + Vector2(0.5, 0.5))
		if cl.is_empty():
			continue
		var a: Vector2 = cl[0]
		var b: Vector2 = cl[1]
		var length := a.distance_to(b)
		if length < 0.5:
			continue
		var dir := (b - a) / length
		var nrm := Vector2(-dir.y, dir.x)
		var steps := maxi(1, int(ceil(length / 8.0)))
		var voff: float = (a - s.a).length() / 12.0
		var yoff: float = 0.10 + 0.012 * float(int(s.i) % 7)
		var pl := Vector3.ZERO
		var pr := Vector3.ZERO
		var pv := 0.0
		for i in range(steps + 1):
			var t := float(i) / steps
			var p := a.lerp(b, t)
			var l2 := p + nrm * hw
			var r2 := p - nrm * hw
			var vl := Vector3(l2.x - cmin.x, gen.height(l2.x, l2.y, ctx) + yoff, l2.y - cmin.y)
			var vr := Vector3(r2.x - cmin.x, gen.height(r2.x, r2.y, ctx) + yoff, r2.y - cmin.y)
			var vv: float = voff + length * t / 12.0
			if i > 0:
				m.quad(pl, vl, vr, pr, Vector3.UP, Color.WHITE,
					Vector2(0, pv), Vector2(0, vv), Vector2(1, vv), Vector2(1, pv))
			pl = vl
			pr = vr
			pv = vv
	if m.is_empty():
		return null
	return m.to_mesh(_mat_road)


func _props(ch: Chunk, ctx: Dictionary, cmin: Vector2, cmax: Vector2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(ch.key.x * 7919, ch.key.y * 104729))
	var bm := Mesher.new()
	var palette := [Color(0.95, 0.94, 0.90), Color(0.92, 0.88, 0.78), Color(0.85, 0.85, 0.86),
		Color(0.93, 0.80, 0.62), Color(0.80, 0.84, 0.88), Color(0.96, 0.96, 0.96)]
	# city buildings on a 32 m lot grid
	if not ctx.cities.is_empty():
		var lot := 32.0
		var i0 := floori(cmin.x / lot)
		var i1 := floori((cmax.x - 0.001) / lot)
		var j0 := floori(cmin.y / lot)
		var j1 := floori((cmax.y - 0.001) / lot)
		for j in range(j0, j1 + 1):
			for i in range(i0, i1 + 1):
				var p := Vector2((i + 0.5) * lot, (j + 0.5) * lot)
				var best = null
				var bd := INF
				for c in ctx.cities:
					var d: float = p.distance_to(c.pos)
					if d < c.r and d < bd:
						bd = d
						best = c
				if best == null or bd < 28.0 or rng.randf() < 0.22:
					continue
				var near_road := false
				for s in ctx.segs:
					if Geo.seg_dist(p, s.a, s.b) < 15.0:
						near_road = true
						break
				if near_road:
					continue
				var gh := gen.height(p.x, p.y, ctx)
				if not gen.last_inside or gh < 2.0:
					continue
				var hmax: float = [0.0, 12.0, 24.0, 40.0][best.size]
				var hgt := (lerpf(hmax, 5.0, bd / best.r) + 4.0) * rng.randf_range(0.55, 1.0)
				hgt = maxf(hgt, 5.0)
				var sz := Vector3(rng.randf_range(11.0, 21.0), hgt + 1.5, rng.randf_range(11.0, 21.0))
				var lc := Vector3(p.x - cmin.x + rng.randf_range(-3, 3), gh + hgt * 0.5 - 0.75, p.y - cmin.y + rng.randf_range(-3, 3))
				bm.box(lc, sz, palette[rng.randi() % palette.size()])
				ch.boxes.append([lc, sz])
	if not bm.is_empty():
		var bi := MeshInstance3D.new()
		bi.mesh = bm.to_mesh(_mat_bld)
		ch.add_child(bi)

	# trees in the green north
	var lat := Geo.world_to_ll((cmin + cmax) * 0.5).y
	if lat > 35.3:
		var tm := Mesher.new()
		for t in 12:
			var p := Vector2(cmin.x + rng.randf() * CHUNK, cmin.y + rng.randf() * CHUNK)
			var skip := false
			for c in ctx.cities:
				if p.distance_to(c.pos) < c.r + 30.0:
					skip = true
			for s in ctx.segs:
				if Geo.seg_dist(p, s.a, s.b) < 22.0:
					skip = true
			if skip:
				continue
			var gh := gen.height(p.x, p.y, ctx)
			if not gen.last_inside or gh < 3.0:
				continue
			var base := Vector3(p.x - cmin.x, gh, p.y - cmin.y)
			var sc := rng.randf_range(0.8, 1.5)
			tm.box(base + Vector3(0, 1.0 * sc, 0), Vector3(0.5, 2.0 * sc, 0.5) , Color(0.35, 0.24, 0.15), false)
			tm.cone(base + Vector3(0, 1.6 * sc, 0), 2.1 * sc, 5.5 * sc, Color(0.16, 0.36, 0.17) * rng.randf_range(0.85, 1.15))
		if not tm.is_empty():
			var ti := MeshInstance3D.new()
			ti.mesh = tm.to_mesh(_mat_tree)
			ch.add_child(ti)

	# city name boards
	for c in ctx.cities:
		var cp: Vector2 = c.pos
		if cp.x >= cmin.x and cp.x < cmax.x and cp.y >= cmin.y and cp.y < cmax.y:
			var l := Label3D.new()
			var cd: Array = Geo.CITIES[c.idx]
			l.text = cd[1]
			var gl := get_node_or_null("/root/Global")
			if gl != null:
				l.font = gl.font
			l.font_size = 96
			l.pixel_size = 0.05
			l.outline_size = 24
			l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			l.modulate = Color(1, 0.95, 0.6)
			l.position = Vector3(cp.x - cmin.x, c.h + 22.0 + c.size * 6.0, cp.y - cmin.y)
			l.no_depth_test = true
			ch.add_child(l)


func _add_collision(ch: Chunk) -> void:
	if ch.has_col:
		return
	ch.has_col = true
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var sh := ConcavePolygonShape3D.new()
	sh.set_faces(ch.faces)
	sh.backface_collision = true
	cs.shape = sh
	body.add_child(cs)
	for b in ch.boxes:
		var bs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = b[1]
		bs.shape = bx
		bs.position = b[0]
		body.add_child(bs)
	ch.add_child(body)
