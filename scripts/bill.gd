class_name Bill
## Geldschein: ein paar abgegriffene, leicht gewellte Scheine mit brauner Banderole. Bild aus tools/blender/bill.py.

const SIZE := Vector2(0.172, 0.0914)
const THICK := 0.011
## Bleibt bestehen: Sonst wirft Godot den Shader mit dem letzten Schein weg und der nächste ruckelt.
static var _world: StandardMaterial3D
static var _shape: ArrayMesh


## Schein, der in der Welt liegt oder fliegt.
static func node() -> MeshInstance3D:
	if _world == null:
		_world = material()
		_shape = mesh(1.25)
	var n := MeshInstance3D.new()
	n.mesh = _shape
	n.material_override = _world
	return n


## clip für alles in der Hand (liegt immer vor dem Innenraum), alpha zum Ausblenden des Stapels.
static func material(clip := false, alpha := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://art/bill.webp")
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.albedo_color = Color(0.74, 0.74, 0.72)
	m.roughness = 0.94
	m.metallic_specular = 0.15
	if clip:
		m.use_z_clip_scale = true
		m.z_clip_scale = 0.3
	if alpha:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	return m


static func mesh(zoom := 1.0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := SIZE * 0.5
	var note := Rect2(0, 0, 1, 0.531)
	for face: float in [1.0, -1.0]:
		_strip(st, 14, func(t: float, v: float) -> Vector3: return _at(lerpf(-half.x, half.x, t) * face, lerpf(half.y, -half.y, v), THICK * 0.5 * face), note, zoom)
	var edge := Rect2(0, 0.54, 1, 0.17)
	for face: float in [1.0, -1.0]:
		_strip(st, 14, func(t: float, v: float) -> Vector3: return _at(lerpf(-half.x, half.x, t) * face, half.y * face, 0.0) + Vector3(0, 0, lerpf(-0.5, 0.5, v) * THICK), edge, zoom)
		_strip(st, 1, func(t: float, v: float) -> Vector3: return _at(half.x * face, lerpf(-half.y, half.y, t) * face, 0.0) + Vector3(0, 0, lerpf(0.5, -0.5, v) * THICK), edge, zoom)
	# Banderole etwas neben der Mitte, damit das Bild frei bleibt
	var band := Rect2(0.02, 0.74, 0.4, 0.24)
	for face: float in [1.0, -1.0]:
		_strip(st, 1, func(t: float, v: float) -> Vector3: return _at(0.049 + lerpf(-0.008, 0.008, v), lerpf(-half.y - 0.0008, half.y + 0.0008, t) * face, (THICK * 0.5 + 0.0009) * face), band, zoom)
		_strip(st, 1, func(t: float, v: float) -> Vector3: return _at(0.049 + lerpf(0.008, -0.008, t) * face, (half.y + 0.0008) * face, 0.0) + Vector3(0, 0, lerpf(-0.5, 0.5, v) * (THICK + 0.0018)), band, zoom)
	st.generate_normals()
	return st.commit()


## Die Scheine sind längs leicht gewellt.
static func _at(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z + sin(x * 24.0 + 0.6) * 0.0032 + y * x * 0.35)


static func _strip(st: SurfaceTool, n: int, at: Callable, uv: Rect2, zoom: float) -> void:
	for i in n:
		for q: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			var t := (i + q.x) / n
			st.set_uv(uv.position + uv.size * Vector2(t, q.y))
			st.set_smooth_group(0 if n > 1 else -1)
			st.add_vertex(at.call(t, q.y) * zoom)
