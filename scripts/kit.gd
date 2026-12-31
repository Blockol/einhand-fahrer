class_name Kit
extends RefCounted
## Sammelt kantige Low-Poly-Teile mit Farben in einem einzigen Mesh.

static var _paint: StandardMaterial3D
static var _glow: StandardMaterial3D

var verts := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()


static func paint() -> StandardMaterial3D:
	if _paint == null:
		_paint = StandardMaterial3D.new()
		_paint.vertex_color_use_as_albedo = true
		_paint.vertex_color_is_srgb = true
		_paint.roughness = 0.85
		_paint.metallic_specular = 0.25
	return _paint


## Für Hand und gehaltene Dinge: rückt beim Zeichnen zur Kamera, damit nichts in Wände oder Armaturen ragt.
static func front(alpha := false) -> StandardMaterial3D:
	var m: StandardMaterial3D = paint().duplicate()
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
		var t := b
		b = c
		c = t
		normal = -normal
	for p: Vector3 in [a, b, c]:
		verts.append(p)
		normals.append(normal)
		colors.append(col)


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, center: Vector3) -> void:
	tri(a, b, c, col, center)
	tri(a, c, d, col, center)


func box(pos: Vector3, size: Vector3, col: Color, rot := Vector3.ZERO) -> void:
	cyl_like(Transform3D(Basis.from_euler(rot), pos), size, col)


func cyl_like(tf: Transform3D, size: Vector3, col: Color) -> void:
	var h := size * 0.5
	var p: Array[Vector3] = []
	for y: float in [-h.y, h.y]:
		for q: Vector2 in [Vector2(-h.x, -h.z), Vector2(h.x, -h.z), Vector2(h.x, h.z), Vector2(-h.x, h.z)]:
			p.append(tf * Vector3(q.x, y, q.y))
	quad(p[0], p[1], p[2], p[3], col, tf.origin)
	quad(p[4], p[5], p[6], p[7], col, tf.origin)
	for i in 4:
		var j := (i + 1) % 4
		quad(p[i], p[j], p[j + 4], p[i + 4], col, tf.origin)


## Zylinder oder Kegel entlang der lokalen Y-Achse, pos ist die Mitte.
func cyl(pos: Vector3, r0: float, r1: float, height: float, sides: int, col: Color, rot := Vector3.ZERO) -> void:
	var tf := Transform3D(Basis.from_euler(rot), pos)
	var up := Vector3(0, height * 0.5, 0)
	for i in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		var da := Vector3(cos(a), 0, sin(a))
		var db := Vector3(cos(b), 0, sin(b))
		quad(tf * (da * r0 - up), tf * (db * r0 - up), tf * (db * r1 + up), tf * (da * r1 + up), col, tf.origin)
		tri(tf * (-up), tf * (da * r0 - up), tf * (db * r0 - up), col, tf.origin)
		tri(tf * up, tf * (da * r1 + up), tf * (db * r1 + up), col, tf.origin)


## Verbindet zwei Punkte mit einem runden Stab.
func rod(a: Vector3, b: Vector3, r: float, col: Color, sides := 6) -> void:
	var dir := (b - a).normalized()
	var side := dir.cross(Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT).normalized()
	var basis := Basis(side, dir, side.cross(dir))
	cyl((a + b) * 0.5, r, r, a.distance_to(b), sides, col, basis.get_euler())


## Unregelmäßiger Brocken.
func blob(pos: Vector3, r: Vector3, col: Color, seed_value := 1, sides := 7, rings := 4, rough := 0.15) -> void:
	var grid: Array[Vector3] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for y in rings + 1:
		var phi := PI * y / rings
		for x in sides:
			var th := TAU * x / sides + (0.3 if y % 2 else 0.0)
			var k := 1.0 + (rng.randf_range(-rough, rough) if y > 0 and y < rings else 0.0)
			grid.append(pos + Vector3(sin(phi) * cos(th), cos(phi), sin(phi) * sin(th)) * r * k)
	for y in rings:
		for x in sides:
			var x2 := (x + 1) % sides
			quad(grid[y * sides + x], grid[y * sides + x2], grid[(y + 1) * sides + x2], grid[(y + 1) * sides + x], col, pos)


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


func add_to(mesh: ArrayMesh, mat: Material) -> void:
	if verts.is_empty():
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(mesh.get_surface_count() - 1, mat)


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
