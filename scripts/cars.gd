class_name Cars
## Alle Fahrzeuge. Die Karosserien entstehen in Blender (tools/blender/cars.py) und liegen fertig in models/.

const GLASS := Color(0.08, 0.14, 0.38)
const DARK := Color(0.09, 0.11, 0.16)
const TIRE := Color(0.1, 0.1, 0.12)
const RIM := Color(0.68, 0.73, 0.8)

const TYPES := {
	"hatch": {"name": "einen Kleinwagen", "half": Vector2(0.85, 1.95), "colors": [Color(0.66, 0.50, 0.16), Color(0.50, 0.16, 0.12), Color(0.34, 0.47, 0.52)]},
	"sedan": {"name": "eine Limousine", "half": Vector2(0.9, 2.3), "colors": [Color(0.66, 0.61, 0.44), Color(0.68, 0.69, 0.66), Color(0.24, 0.27, 0.29)]},
	"suv": {"name": "einen Geländewagen", "half": Vector2(0.98, 2.3), "colors": [Color(0.55, 0.56, 0.54), Color(0.20, 0.31, 0.25), Color(0.45, 0.27, 0.15)]},
	"pickup": {"name": "einen Pick-up", "half": Vector2(1.0, 2.6), "colors": [Color(0.42, 0.52, 0.54), Color(0.50, 0.20, 0.12)]},
	"van": {"name": "einen Transporter", "half": Vector2(1.0, 2.6), "colors": [Color(0.20, 0.31, 0.38), Color(0.70, 0.68, 0.61)]},
	"police": {"name": "ein Polizeiauto", "half": Vector2(0.98, 2.3), "colors": [Color(0.09, 0.12, 0.16)]},
	"freddy": {"name": "den alten Freddy", "half": Vector2(0.9, 2.3), "colors": [Color(0.86, 0.26, 0.48)]},
	"truck": {"name": "einen Lastwagen", "half": Vector2(1.25, 4.0), "colors": [Color(0.48, 0.12, 0.09), Color(0.18, 0.33, 0.40)]},
	"monster": {"name": "einen Monstertruck", "half": Vector2(1.45, 2.6), "colors": [Color(0.36, 0.17, 0.44)]},
}

static var _cache := {}
static var _halo: StandardMaterial3D
static var _lamp: ShaderMaterial


## Weicher Lichthof um Scheinwerfer und Rücklichter, stärker bei Nacht und Nebel.
static func halo() -> StandardMaterial3D:
	if _halo == null:
		var grad := Gradient.new()
		grad.colors = PackedColorArray([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.22), Color(1, 1, 1, 0)])
		grad.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
		var tex := GradientTexture2D.new()
		tex.gradient = grad
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		tex.width = 64
		tex.height = 64
		_halo = StandardMaterial3D.new()
		_halo.albedo_texture = tex
		_halo.vertex_color_use_as_albedo = true
		_halo.vertex_color_is_srgb = true
		_halo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_halo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_halo.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_halo.disable_fog = true
	return _halo


static func night(dark: float, fog: float) -> void:
	halo().albedo_color.a = clampf(dark * 0.85 + fog * 14.0 - 0.04, 0.0, 1.0)
	lamp().set_shader_parameter("power", halo().albedo_color.a)


## facing: -1 strahlt nach vorn, 1 nach hinten.
static func lamp_quads(m: ArrayMesh, spots: Array) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: Array in spots:
		for c: Vector2 in [Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(1, 0)]:
			st.set_color((s[2] as Color).srgb_to_linear())
			st.set_uv(c)
			st.set_uv2(Vector2(s[1], 0))
			st.set_normal(Vector3(0, 0, s[3]))
			# Die Ecken spreizt erst der Shader. Ein wenig Ausdehnung braucht es trotzdem, damit das Netz nicht aus dem Bild fällt.
			st.add_vertex(s[0])
	st.commit(m)
	m.custom_aabb = m.get_aabb().grow(1.2)
	m.surface_set_material(m.get_surface_count() - 1, lamp())


## Derselbe Hof für Lampen, immer dem Betrachter zugewandt.
static func lamp() -> ShaderMaterial:
	if _lamp == null:
		_lamp = ShaderMaterial.new()
		_lamp.shader = load("res://shaders/halo.gdshader")
		_lamp.set_shader_parameter("tex", halo().albedo_texture)
	return _lamp


## Flach liegender Lichtschein, etwa unter dem Auto.
static func glow_quads(m: ArrayMesh, spots: Array) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: Array in spots:
		var p: Vector3 = s[0]
		var r: float = s[1]
		var f: float = s[3]
		for c: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1)]:
			st.set_color(s[2])
			st.set_uv(c * 0.5 + Vector2(0.5, 0.5))
			st.set_normal(Vector3(0, 0, f))
			st.add_vertex(p + Vector3(c.x * f, c.y, 0) * r)
	st.commit(m)
	m.surface_set_material(m.get_surface_count() - 1, halo())


static func traffic(type: String, variant: int) -> ArrayMesh:
	var colors: Array = TYPES[type]["colors"]
	variant %= colors.size()
	var key := "%s%d" % [type, variant]
	if not _cache.has(key):
		var m := painted("car_" + ("sedan" if type == "freddy" else type), colors[variant])
		if type == "freddy":
			_dots(m)
		var half: Vector2 = TYPES[type]["half"]
		var y: float = {"hatch": 0.62, "sedan": 0.6, "suv": 0.82, "police": 0.62, "pickup": 0.8, "monster": 1.55}.get(type, 0.8)
		var x := minf(half.x, 1.2) - 0.27
		lamp_quads(m, [
			[Vector3(-x, y, -half.y - 0.14), 1.15, Color(1.0, 0.92, 0.72), -1.0], [Vector3(x, y, -half.y - 0.14), 1.15, Color(1.0, 0.92, 0.72), -1.0],
			[Vector3(-x, y, half.y + 0.14), 0.75, Color(1.0, 0.12, 0.06), 1.0], [Vector3(x, y, half.y + 0.14), 0.75, Color(1.0, 0.12, 0.06), 1.0]])
		_cache[key] = m
	return _cache[key]


## Achsen mit ihren Rädern als eigene drehbare Knoten: [[Knoten, Radius], ...]
static func axles(type: String, parent: Node3D) -> Array:
	var key := "axles_" + type
	if not _cache.has(key):
		var list := []
		var src: ArrayMesh = load("res://models/car_%s_axles.res" % ("sedan" if type == "freddy" else type))
		for i in src.get_surface_count():
			var at := src.surface_get_name(i).split("_")
			var m := ArrayMesh.new()
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, src.surface_get_arrays(i))
			m.surface_set_material(0, Kit.paint())
			list.append([m, Vector3(0, float(at[2]), float(at[1])), float(at[3])])
		_cache[key] = list
	var out := []
	for a: Array in _cache[key]:
		var n := MeshInstance3D.new()
		n.mesh = a[0]
		n.position = a[1]
		parent.add_child(n)
		out.append([n, a[2]])
	return out


## Weiße Punkte rundum: Den alten Freddy erkennt man sofort.
static func _dots(m: ArrayMesh) -> void:
	var k := Kit.new().use(Kit.PAINT, 0.2, 0.0)
	var white := Color(0.93, 0.90, 0.84)
	for sgn: float in [-1.0, 1.0]:
		for d: Array in [[0.62, -1.75, 0.10], [0.80, -1.15, 0.13], [0.55, -0.45, 0.14], [0.82, 0.10, 0.11], [0.58, 0.72, 0.14], [0.80, 1.25, 0.11], [0.66, 1.90, 0.12]]:
			k.cyl(Vector3(sgn * 0.885, d[0], d[1]), d[2], d[2], 0.05, 20, white, Vector3(0, 0, PI / 2))
	for d: Array in [[-0.5, -1.55, 0.14], [0.35, -1.25, 0.17], [0.05, -1.85, 0.12], [-0.45, 0.25, 0.16], [0.40, 0.55, 0.14], [0.0, 0.0, 0.12], [0.45, 1.85, 0.12], [-0.35, 1.95, 0.13]]:
		var y := 1.36 if absf(d[1]) < 0.9 else 0.90
		k.cyl(Vector3(d[0], y, d[1]), d[2], d[2], 0.05, 20, white)
	k.add_to(m, Kit.paint())


## Karosserie aus Blender laden und die Lackfläche einfärben.
static func painted(file: String, col: Color) -> ArrayMesh:
	var src: ArrayMesh = load("res://models/%s.res" % file)
	var m := ArrayMesh.new()
	for i in src.get_surface_count():
		var arrays := src.surface_get_arrays(i)
		var id := src.surface_get_name(i)
		if id == "body":
			var c: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
			for n in c.size():
				c[n] = Color(col.r, col.g, col.b, c[n].a)
			arrays[Mesh.ARRAY_COLOR] = c
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		m.surface_set_name(i, id)
		m.surface_set_material(i, Kit.by_name(id))
	return m
