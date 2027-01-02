class_name Kit
extends RefCounted
## Sammelt abgerundete Teile mit Farben und Oberflächen in einem einzigen Mesh.

enum { PAINT, METAL, BURL, LEATHER, CLOTH, PLASTER, RUST, WOOD, CHROME, RUBBER, GLASS, MARKING, TWEED, FELT, CARPET, VINYL, PANEL }

static var _paint: ShaderMaterial
static var _front: StandardMaterial3D
static var _glow: StandardMaterial3D
static var _skins: Texture2DArray

var verts := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var uvs := PackedVector2Array()
## Oberfläche und Abnutzung für alle folgenden Teile.
var skin := PLASTER
var wear := 0.0
## Rundung der Kanten in Metern.
var bevel := 0.02


static func layers(path: String, count: int, format := Image.FORMAT_RGB8) -> Texture2DArray:
	var img: Image = load(path).get_image()
	if img.is_compressed():
		img.decompress()
	var w := img.get_width()
	var list: Array[Image] = []
	for n in count:
		var part := img.get_region(Rect2i(0, n * w, w, w))
		part.convert(format)
		part.generate_mipmaps()
		list.append(part)
	var t := Texture2DArray.new()
	t.create_from_images(list)
	return t


static func paint() -> ShaderMaterial:
	if _paint == null:
		_skins = layers("res://art/skins.webp", 8)
		_paint = ShaderMaterial.new()
		_paint.shader = load("res://shaders/paint.gdshader")
		_paint.set_shader_parameter("skins", _skins)
		_paint.set_shader_parameter("cabin", layers("res://art/cabin.webp", 6, Image.FORMAT_R8))
	return _paint


## Wählt die Oberfläche für die folgenden Teile.
func use(s: int, w := 0.0, b := 0.02) -> Kit:
	skin = s
	wear = w
	bevel = b
	return self


## Für Hand und gehaltene Dinge: rückt beim Zeichnen zur Kamera, damit nichts in Wände oder Armaturen ragt.
static func front(alpha := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.85
	m.use_z_clip_scale = true
	m.z_clip_scale = 0.3
	if alpha:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	return m


static func glow() -> StandardMaterial3D:
	if _glow == null:
		_glow = StandardMaterial3D.new()
		_glow.vertex_color_use_as_albedo = true
		_glow.vertex_color_is_srgb = true
		_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return _glow


## center liegt im Inneren des Teils: Die Fläche zeigt immer davon weg.
func tri(a: Vector3, b: Vector3, c: Vector3, col: Color, center: Vector3) -> void:
	var normal := (c - a).cross(b - a)
	if normal.length_squared() < 1e-12:
		return
	normal = normal.normalized()
	if normal.dot((a + b + c) / 3.0 - center) < 0.0:
		_face(a, c, b, -normal, -normal, -normal, col, 0.0)
	else:
		_face(a, b, c, normal, normal, normal, col, 0.0)


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, center: Vector3) -> void:
	tri(a, b, c, col, center)
	tri(a, c, d, col, center)


func _face(a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, col: Color, edge: float) -> void:
	verts.append(a)
	verts.append(b)
	verts.append(c)
	normals.append(na)
	normals.append(nb)
	normals.append(nc)
	col.a = 1.0 - edge
	var uv := Vector2(skin, wear)
	for n in 3:
		colors.append(col)
		uvs.append(uv)


## Dreieck mit weichen Normalen, richtet sich selbst nach außen aus.
func _soft(a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, col: Color, edge := 0.0) -> void:
	var n := (c - a).cross(b - a)
	if n.length_squared() < 1e-14:
		return
	if n.dot(na + nb + nc) < 0.0:
		_face(a, c, b, na, nc, nb, col, edge)
	else:
		_face(a, b, c, na, nb, nc, col, edge)


func box(pos: Vector3, size: Vector3, col: Color, rot := Vector3.ZERO) -> void:
	cyl_like(Transform3D(Basis.from_euler(rot), pos), size, col)


## Quader mit gebrochenen, weich schattierten Kanten.
func cyl_like(tf: Transform3D, size: Vector3, col: Color) -> void:
	var h := size * 0.5
	var small := minf(h.x, minf(h.y, h.z))
	var b := minf(bevel, small * 0.5)
	if b < 0.0012:
		b = 0.0
	var ax: Array[Vector3] = [tf.basis.x, tf.basis.y, tf.basis.z]
	var o := tf.origin
	var hs: Array[float] = [h.x, h.y, h.z]
	for i in 3:
		var u := (i + 1) % 3
		var v := (i + 2) % 3
		for s: float in [-1.0, 1.0]:
			var n := ax[i] * s
			var m := o + n * hs[i]
			var du: Vector3 = ax[u] * (hs[u] - b)
			var dv: Vector3 = ax[v] * (hs[v] - b)
			var p0 := m - du - dv
			var p1 := m + du - dv
			var p2 := m + du + dv
			var p3 := m - du + dv
			_soft(p0, p1, p2, n, n, n, col)
			_soft(p0, p2, p3, n, n, n, col)
			if b == 0.0:
				continue
			# Kante zur Nachbarfläche u, jede der 12 Kanten genau einmal
			for t: float in [-1.0, 1.0]:
				var nu := ax[u] * t
				var c1 := m + nu * (hs[u] - b)
				var c2: Vector3 = o + nu * hs[u] + n * (hs[i] - b)
				_soft(c1 - dv, c1 + dv, c2 + dv, n, n, nu, col, 1.0)
				_soft(c1 - dv, c2 + dv, c2 - dv, n, nu, nu, col, 1.0)
	if b > 0.0:
		for x: float in [-1.0, 1.0]:
			for y: float in [-1.0, 1.0]:
				for z: float in [-1.0, 1.0]:
					var q := Vector3(x * (h.x - b), y * (h.y - b), z * (h.z - b))
					_soft(tf * (q + Vector3(x * b, 0, 0)), tf * (q + Vector3(0, y * b, 0)), tf * (q + Vector3(0, 0, z * b)), ax[0] * x, ax[1] * y, ax[2] * z, col, 1.0)


## Zylinder oder Kegel entlang der lokalen Y-Achse, pos ist die Mitte.
func cyl(pos: Vector3, r0: float, r1: float, height: float, sides: int, col: Color, rot := Vector3.ZERO) -> void:
	var tf := Transform3D(Basis.from_euler(rot), pos)
	var up := Vector3(0, height * 0.5, 0)
	if sides >= 5 and maxf(r0, r1) > 0.012:
		sides = maxi(sides, 20 if maxf(r0, r1) > 0.05 else 12)
	var slope := (r0 - r1) / maxf(height, 0.0001)
	var top := tf.basis.y
	for i in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		var da := Vector3(cos(a), 0, sin(a))
		var db := Vector3(cos(b), 0, sin(b))
		var na := (tf.basis * Vector3(da.x, slope, da.z)).normalized()
		var nb := (tf.basis * Vector3(db.x, slope, db.z)).normalized()
		var p0 := tf * (da * r0 - up)
		var p1 := tf * (db * r0 - up)
		var p2 := tf * (db * r1 + up)
		var p3 := tf * (da * r1 + up)
		_soft(p0, p1, p2, na, nb, nb, col)
		_soft(p0, p2, p3, na, nb, na, col)
		_soft(tf * (-up), p0, p1, -top, -top, -top, col)
		_soft(tf * up, p3, p2, top, top, top, col)


## Weicher Schlauch durch mehrere Punkte. radii je Punkt, squash drückt ihn flach.
func tube(points: PackedVector3Array, radii: PackedFloat32Array, col: Color, sides := 14, closed := false, ribs := 0) -> void:
	var rings: Array = []
	var n := points.size()
	var side := Vector3.ZERO
	for i in n:
		var prev := points[(i - 1 + n) % n] if closed or i > 0 else points[i]
		var next := points[(i + 1) % n] if closed or i < n - 1 else points[i]
		var dir := (next - prev).normalized()
		if side == Vector3.ZERO:
			side = dir.cross(Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT).normalized()
		side = (side - dir * side.dot(dir)).normalized()
		var other := dir.cross(side)
		var ring := []
		for q in sides + 1:
			var a := TAU * q / sides
			var out := side * cos(a) + other * sin(a)
			var k := 1.0 + (0.13 * cos(a * ribs) if ribs else 0.0)
			ring.append([points[i] + out * radii[i] * k, out])
		rings.append(ring)
	for i in (n if closed else n - 1):
		var r0: Array = rings[i]
		var r1: Array = rings[(i + 1) % n]
		for q in sides:
			var shade := col.darkened(0.28 * (0.5 - 0.5 * cos(TAU * q / sides * ribs))) if ribs else col
			_soft(r0[q][0], r0[q + 1][0], r1[q + 1][0], r0[q][1], r0[q + 1][1], r1[q + 1][1], shade)
			_soft(r0[q][0], r1[q + 1][0], r1[q][0], r0[q][1], r1[q + 1][1], r1[q][1], shade)


func ring(center: Vector3, r: float, thick: float, col: Color, basis := Basis.IDENTITY, parts := 40, sides := 12) -> void:
	var p := PackedVector3Array()
	var rad := PackedFloat32Array()
	for i in parts:
		var a := TAU * i / parts
		p.append(center + basis * Vector3(cos(a) * r, sin(a) * r, 0))
		rad.append(thick)
	tube(p, rad, col, sides, true)


## Verbindet zwei Punkte mit einem runden Stab.
func rod(a: Vector3, b: Vector3, r: float, col: Color, sides := 6) -> void:
	var dir := (b - a).normalized()
	var side := dir.cross(Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT).normalized()
	var basis := Basis(side, dir, side.cross(dir))
	cyl((a + b) * 0.5, r, r, a.distance_to(b), sides, col, basis.get_euler())


## Unregelmäßiger, weich schattierter Brocken.
func blob(pos: Vector3, r: Vector3, col: Color, seed_value := 1, sides := 7, rings := 4, rough := 0.15) -> void:
	sides = maxi(sides, 14)
	rings = maxi(rings, 9)
	var grid: Array[Vector3] = []
	var nor: Array[Vector3] = []
	var n := FastNoiseLite.new()
	n.seed = seed_value
	n.frequency = 0.9
	for y in rings + 1:
		var phi := PI * y / rings
		for x in sides:
			var th := TAU * x / sides
			var d := Vector3(sin(phi) * cos(th), cos(phi), sin(phi) * sin(th))
			grid.append(pos + d * r * (1.0 + n.get_noise_3dv(d) * rough * 2.2))
	for y in rings + 1:
		for x in sides:
			var dx := grid[y * sides + (x + 1) % sides] - grid[y * sides + (x + sides - 1) % sides]
			var dy := grid[mini(y + 1, rings) * sides + x] - grid[maxi(y - 1, 0) * sides + x]
			var g := dx.cross(dy)
			var away := grid[y * sides + x] - pos
			g = away if g.length_squared() < 1e-12 else g * signf(g.dot(away))
			nor.append(g.normalized())
	for y in rings:
		for x in sides:
			var a := y * sides + x
			var b := y * sides + (x + 1) % sides
			var c := b + sides
			var d := a + sides
			_soft(grid[a], grid[b], grid[c], nor[a], nor[b], nor[c], col)
			_soft(grid[a], grid[c], grid[d], nor[a], nor[c], nor[d], col)


## Seitenprofil aus (z, y)-Punkten, quer zur Fahrtrichtung ausgezogen.
## Die halbe Breite läuft von w0 (unten) nach w1 (oben).
func prism(profile: PackedVector2Array, w0: float, w1: float, col: Color) -> void:
	var lo := INF
	var hi := -INF
	var mid := Vector2.ZERO
	for p in profile:
		lo = minf(lo, p.y)
		hi = maxf(hi, p.y)
		mid += p / profile.size()
	var center := Vector3(0, mid.y, mid.x)
	var left: Array[Vector3] = []
	var right: Array[Vector3] = []
	for p in profile:
		var w := lerpf(w0, w1, (p.y - lo) / maxf(hi - lo, 0.001))
		left.append(Vector3(-w, p.y, p.x))
		right.append(Vector3(w, p.y, p.x))
	for i in profile.size():
		var j := (i + 1) % profile.size()
		quad(left[i], left[j], right[j], right[i], col, center)
	var tris := Geometry2D.triangulate_polygon(profile)
	for i in range(0, tris.size(), 3):
		tri(left[tris[i]], left[tris[i + 1]], left[tris[i + 2]], col, center)
		tri(right[tris[i]], right[tris[i + 1]], right[tris[i + 2]], col, center)


static var baking := false


## Fertig berechnetes Mesh laden, sonst bauen. tools/bake.gd legt sie vor dem Export in models/ ab.
static func baked(key: String, make: Callable) -> ArrayMesh:
	var path := "res://models/%s.res" % key
	if not baking and ResourceLoader.exists(path):
		var m: ArrayMesh = load(path)
		for i in m.get_surface_count():
			m.surface_set_material(i, by_name(m.surface_get_name(i)))
		return m
	return make.call()


static func by_name(id: String) -> Material:
	match id:
		"glow":
			return glow()
		"halo":
			return Cars.halo()
		"plants", "forest", "sakura", "grass":
			return Track.material(id)
	return paint()


func add_to(mesh: ArrayMesh, mat: Material) -> void:
	if verts.is_empty():
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
	if mat == _glow:
		mesh.surface_set_name(mesh.get_surface_count() - 1, "glow")


func mesh(mat: Material = null) -> ArrayMesh:
	var m := ArrayMesh.new()
	add_to(m, mat if mat else paint())
	return m


func node(parent: Node3D, pos := Vector3.ZERO, mat: Material = null) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh(mat)
	n.position = pos
	parent.add_child(n)
	return n
