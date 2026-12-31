extends RefCounted
## Schneidet Türen aus fertigen Formen. Eine Fläche ist ein Feld [Punkte, Normalen, Farben, UV] ohne Index.


static func soup(arrays: Array) -> Array:
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var c: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var u: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	if arrays[Mesh.ARRAY_INDEX] == null or arrays[Mesh.ARRAY_INDEX].is_empty():
		return [v, n, c, u]
	var out := empty()
	for i: int in arrays[Mesh.ARRAY_INDEX]:
		_add(out, [v[i], n[i], c[i], u[i]])
	return out


static func empty() -> Array:
	return [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedVector2Array()]


static func _add(s: Array, p: Array) -> void:
	for i in 4:
		s[i].append(p[i])


static func _fan(s: Array, poly: Array) -> void:
	for i in range(1, poly.size() - 1):
		if (poly[i][0] - poly[0][0]).cross(poly[i + 1][0] - poly[0][0]).length_squared() < 1e-14:
			continue
		for p: Array in [poly[0], poly[i], poly[i + 1]]:
			_add(s, p)


static func _halves(poly: Array, n: Vector3, d: float) -> Array:
	var a := []
	var b := []
	for i in poly.size():
		var p: Array = poly[i]
		var q: Array = poly[(i + 1) % poly.size()]
		var dp := n.dot(p[0]) - d
		var dq := n.dot(q[0]) - d
		if absf(dp) < 1e-6:
			a.append(p)
			b.append(p)
			continue
		(a if dp < 0.0 else b).append(p)
		if absf(dq) >= 1e-6 and (dp < 0.0) != (dq < 0.0):
			var t := dp / (dp - dq)
			var m := [p[0].lerp(q[0], t), p[1].lerp(q[1], t).normalized(), p[2].lerp(q[2], t), p[3].lerp(q[3], t)]
			# Die Oberflächenart darf sich beim Schneiden nicht vermischen.
			m[3].x = p[3].x
			a.append(m)
			b.append(m)
	return [a, b]


## Trennt nach dem Türumriss (z, y) auf der Seite s, ab |x| = from. Zurück: [Tür, Rest].
static func door(src: Array, outline: Array, s: float, from: float) -> Array:
	var planes := [[Vector3(-s, 0, 0), -from]]
	var mid := Vector2.ZERO
	for p: Vector2 in outline:
		mid += p / outline.size()
	for i in outline.size():
		var a: Vector2 = outline[i]
		var b: Vector2 = outline[(i + 1) % outline.size()]
		var n := (b - a).orthogonal().normalized()
		if n.dot(mid - a) > 0.0:
			n = -n
		planes.append([Vector3(0, n.y, n.x), n.dot(a)])
	return carve(src, planes)


## Trennt am Körper, den die Ebenen [Normale, Abstand] einschließen. Zurück: [innen, außen].
static func carve(src: Array, planes: Array) -> Array:
	var inside := empty()
	var rest := empty()
	for i in range(0, src[0].size(), 3):
		var poly := []
		for k in 3:
			poly.append([src[0][i + k], src[1][i + k], src[2][i + k], src[3][i + k]])
		var bits := []
		for pl: Array in planes:
			var h := _halves(poly, pl[0], pl[1])
			if h[1].size() > 2:
				bits.append(h[1])
			poly = h[0]
			if poly.size() < 3:
				break
		if poly.size() < 3:
			_fan(rest, [[src[0][i], src[1][i], src[2][i], src[3][i]], [src[0][i + 1], src[1][i + 1], src[2][i + 1], src[3][i + 1]], [src[0][i + 2], src[1][i + 2], src[2][i + 2], src[3][i + 2]]])
		else:
			_fan(inside, poly)
			for b: Array in bits:
				_fan(rest, b)
	return [inside, rest]


## Teilt ganze Dreiecke: test(Mitte, Normale, UV) entscheidet. Zurück: [ja, nein].
static func pick(src: Array, test: Callable) -> Array:
	var out := [empty(), empty()]
	for i in range(0, src[0].size(), 3):
		var c: Vector3 = (src[0][i] + src[0][i + 1] + src[0][i + 2]) / 3.0
		var t: Array = out[0 if test.call(c, src[1][i], src[3][i]) else 1]
		for k in 3:
			for q in 4:
				t[q].append(src[q][i + k])
	return out


## Dunkle Innenseite des Blechs, sichtbar nur durch die offene Tür.
static func liner(src: Array) -> Array:
	var out := empty()
	for i in range(0, src[0].size(), 3):
		var a: Vector3 = src[0][i]
		var b: Vector3 = src[0][i + 1]
		var c: Vector3 = src[0][i + 2]
		if (b - a).cross(c - a).length() < 0.003 or minf(a.y, minf(b.y, c.y)) < 0.30 or int(src[3][i].x + 0.5) == Kit.GLASS:
			continue
		for k: int in [0, 2, 1]:
			_add(out, [src[0][i + k], -src[1][i + k], Color(0.075, 0.075, 0.08, 1.0), Vector2(Kit.LEATHER, 0.2)])
	return out


static func surface(m: ArrayMesh, s: Array, id: String) -> void:
	if s[0].is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in s[0].size():
		st.set_normal(s[1][i])
		st.set_color(s[2][i])
		st.set_uv(s[3][i])
		st.add_vertex(s[0][i])
	st.index()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays())
	m.surface_set_name(m.get_surface_count() - 1, id)


static func join(a: Array, b: Array) -> void:
	for i in 4:
		a[i].append_array(b[i])
