class_name Cars
## Alle Fahrzeuge: Verkehr als fertige Meshes, das Spielerauto mit austauschbaren Teilen.

const GLASS := Color(0.08, 0.14, 0.38)
const DARK := Color(0.09, 0.11, 0.16)
const TIRE := Color(0.1, 0.1, 0.12)
const RIM := Color(0.68, 0.73, 0.8)

const TYPES := {
	"hatch": {"name": "einen Kleinwagen", "half": Vector2(0.85, 1.95), "colors": [Color(0.85, 0.68, 0.12), Color(0.7, 0.2, 0.18), Color(0.3, 0.55, 0.75)]},
	"sedan": {"name": "eine Limousine", "half": Vector2(0.9, 2.3), "colors": [Color(0.84, 0.8, 0.5), Color(0.8, 0.82, 0.85), Color(0.35, 0.36, 0.42)]},
	"suv": {"name": "einen Geländewagen", "half": Vector2(0.98, 2.3), "colors": [Color(0.72, 0.74, 0.78), Color(0.16, 0.36, 0.26), Color(0.55, 0.3, 0.16)]},
	"pickup": {"name": "einen Pick-up", "half": Vector2(1.0, 2.6), "colors": [Color(0.75, 0.76, 0.8), Color(0.65, 0.25, 0.15)]},
	"van": {"name": "einen Transporter", "half": Vector2(1.0, 2.6), "colors": [Color(0.12, 0.18, 0.55), Color(0.85, 0.85, 0.85)]},
	"police": {"name": "ein Polizeiauto", "half": Vector2(0.98, 2.3), "colors": [Color(0.12, 0.18, 0.6)]},
	"truck": {"name": "einen Lastwagen", "half": Vector2(1.25, 4.0), "colors": [Color(0.75, 0.12, 0.12), Color(0.15, 0.4, 0.6)]},
	"monster": {"name": "einen Monstertruck", "half": Vector2(1.45, 2.6), "colors": [Color(0.4, 0.16, 0.65)]},
}

static var _cache := {}
static var _halo: StandardMaterial3D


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


## facing: -1 strahlt nach vorn, 1 nach hinten.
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
		_cache[key] = _build(type, colors[variant])
	return _cache[key]


static func _p(points: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(0, points.size(), 2):
		out.append(Vector2(points[i], points[i + 1]))
	return out


static func _build(type: String, col: Color) -> ArrayMesh:
	var k := Kit.new()
	var g := Kit.new()
	var half: Vector2 = TYPES[type]["half"]
	var w := half.x
	var l := half.y
	var wheel := 0.33
	var axle := l * 0.62
	match type:
		"hatch", "sedan", "suv", "police":
			var top := 1.45 if type in ["hatch", "sedan"] else 1.72
			var belt := 0.95 if type in ["hatch", "sedan"] else 1.08
			var back := l - 0.05 if type in ["hatch", "suv", "police"] else l - 0.95
			k.prism(_p([-l, 0.3, -l - 0.02, 0.62, -l + 0.12, belt - 0.15, -l * 0.42, belt, l - 0.02, belt, l, 0.6, l - 0.05, 0.3]), w, w * 0.96, col)
			k.box(Vector3(0, 0.36, 0), Vector3(w * 2.02, 0.2, l * 2.03), DARK)
			cabin(k, -l * 0.42, -l * 0.08, back - 0.45, back, belt, top, w * 0.92, w * 0.76, col)
			if type == "sedan":
				k.box(Vector3(0, belt - 0.12, 0), Vector3(w * 2.01, 0.05, l * 1.9), DARK)
			if type == "police":
				k.box(Vector3(0, 0.72, 0.1), Vector3(w * 2.02, 0.3, 1.5), Color(0.85, 0.88, 0.92))
				g.box(Vector3(-0.3, top + 0.06, 0.1), Vector3(0.5, 0.12, 0.25), Color(0.2, 0.4, 1.0))
				g.box(Vector3(0.3, top + 0.06, 0.1), Vector3(0.5, 0.12, 0.25), Color(1.0, 0.15, 0.15))
			lights(g, w, l, 0.7)
		"pickup", "monster":
			var y := 0.0 if type == "pickup" else 0.75
			if type == "monster":
				wheel = 0.8
			k.prism(_p([-l, 0.4 + y, -l, 0.95 + y, -l + 0.2, 1.08 + y, l, 1.08 + y, l, 0.4 + y]), minf(w, 1.0), minf(w, 1.0) * 0.96, col)
			k.box(Vector3(0, 0.95 + y, l * 0.62), Vector3(1.6, 0.3, l * 0.68), DARK)
			cabin(k, -l * 0.42, -l * 0.18, l * 0.18, l * 0.26, 1.08 + y, 1.75 + y, 0.92, 0.76, col)
			k.box(Vector3(0, 0.75 + y, -l), Vector3(1.0, 0.3, 0.06), DARK)
			lights(g, 1.0, l, 0.85 + y)
			if type == "monster":
				for x: float in [-0.7, 0.7]:
					k.box(Vector3(x, 0.95, 0), Vector3(0.12, 0.12, l * 1.7), DARK)
					k.rod(Vector3(x, 2.2, 0.7), Vector3(x, 3.1, 0.75), 0.05, RIM)
		"van":
			k.prism(_p([-l, 0.35, -l, 0.95, -l + 0.5, 1.2, -l + 1.15, 2.1, l - 0.05, 2.2, l, 0.35]), w, w * 0.9, col)
			k.box(Vector3(0, 0.38, 0), Vector3(w * 2.02, 0.18, l * 2.02), DARK)
			k.quad(Vector3(-0.85, 1.25, -l + 0.51), Vector3(0.85, 1.25, -l + 0.51), Vector3(0.8, 2.02, -l + 1.06), Vector3(-0.8, 2.02, -l + 1.06), GLASS, Vector3(0, 1, 0))
			for s: float in [-1.0, 1.0]:
				k.quad(Vector3(s * 0.96, 1.25, -l + 0.75), Vector3(s * 0.96, 1.25, -l + 1.7), Vector3(s * 0.92, 1.95, -l + 1.7), Vector3(s * 0.92, 1.95, -l + 1.25), GLASS, Vector3.ZERO)
			k.box(Vector3(0, 1.6, l - 0.01), Vector3(1.4, 0.6, 0.06), GLASS)
			lights(g, w, l, 0.8)
		"truck":
			wheel = 0.5
			k.prism(_p([-l, 0.6, -l, 1.7, -l + 0.25, 2.9, -l + 2.1, 3.0, -l + 2.1, 0.6]), w, w * 0.94, col)
			k.quad(Vector3(-1.05, 1.75, -l - 0.01), Vector3(1.05, 1.75, -l - 0.01), Vector3(1.0, 2.7, -l + 0.19), Vector3(-1.0, 2.7, -l + 0.19), GLASS, Vector3(0, 1.5, 0))
			for s: float in [-1.0, 1.0]:
				k.box(Vector3(s * 1.2, 2.1, -l + 1.1), Vector3(0.06, 0.8, 0.9), GLASS)
			for i in 3:
				k.box(Vector3(0, 1.0 + i * 0.18, -l), Vector3(1.6, 0.06, 0.06), DARK)
			k.box(Vector3(0, 0.75, 1.0), Vector3(1.1, 0.3, l * 1.5), DARK)
			k.box(Vector3(0, 2.0, 1.2), Vector3(2.4, 2.1, 5.4), col.lerp(Color.WHITE, 0.75))
			lights(g, w, l, 0.8)
			for x: float in [-1.05, 1.05]:
				tire(k, Vector3(x, wheel, 1.6), wheel, 0.35)
	for z: float in [-axle, axle]:
		for s: float in [-1.0, 1.0]:
			var tw := 0.24 if type != "monster" else 0.55
			tire(k, Vector3(s * (w - tw * 0.4), wheel, z), wheel, tw)
	var m := ArrayMesh.new()
	k.add_to(m, Kit.paint())
	g.add_to(m, Kit.glow())
	var y: float = {"hatch": 0.7, "sedan": 0.7, "suv": 0.7, "police": 0.7, "pickup": 0.85, "monster": 1.6}.get(type, 0.8)
	var spots := []
	for x: float in [-(minf(w, 1.25) - 0.24), minf(w, 1.25) - 0.24]:
		spots.append([Vector3(x, y, -l - 0.12), 1.15, Color(1.0, 0.92, 0.72), -1.0])
		spots.append([Vector3(x, y, l + 0.12), 0.75, Color(1.0, 0.12, 0.06), 1.0])
	glow_quads(m, spots)
	return m


## z0/z3: Unterkante vorn und hinten, z1/z2: Dachkante vorn und hinten.
static func cabin(k: Kit, z0: float, z1: float, z2: float, z3: float, y0: float, y1: float, w0: float, w1: float, col: Color) -> void:
	k.prism(PackedVector2Array([Vector2(z0, y0), Vector2(z1, y1), Vector2(z2, y1), Vector2(z3, y0)]), w0, w1, col)
	var c := Vector3(0, y0, (z0 + z3) * 0.5)
	var e := 0.012
	var a := 0.1
	var b := 0.9
	var wa := lerpf(w0, w1, a) - 0.07
	var wb := lerpf(w0, w1, b) - 0.07
	var ya := lerpf(y0, y1, a)
	var yb := lerpf(y0, y1, b)
	k.quad(Vector3(-wa, ya + e, lerpf(z0, z1, a) - e), Vector3(wa, ya + e, lerpf(z0, z1, a) - e), Vector3(wb, yb + e, lerpf(z0, z1, b) - e), Vector3(-wb, yb + e, lerpf(z0, z1, b) - e), GLASS, c)
	k.quad(Vector3(-wa, ya + e, lerpf(z3, z2, a) + e), Vector3(wa, ya + e, lerpf(z3, z2, a) + e), Vector3(wb, yb + e, lerpf(z3, z2, b) + e), Vector3(-wb, yb + e, lerpf(z3, z2, b) + e), GLASS, c)
	var split := lerpf(z1, z2, 0.55)
	for s: float in [-1.0, 1.0]:
		var xa := s * (lerpf(w0, w1, a) + e)
		var xb := s * (lerpf(w0, w1, b) + e)
		k.quad(Vector3(xa, ya, lerpf(z0, z1, a) + 0.12), Vector3(xa, ya, split - 0.05), Vector3(xb, yb, split - 0.05), Vector3(xb, yb, lerpf(z0, z1, b) + 0.08), GLASS, c)
		k.quad(Vector3(xa, ya, split + 0.05), Vector3(xa, ya, lerpf(z3, z2, a) - 0.12), Vector3(xb, yb, lerpf(z3, z2, b) - 0.08), Vector3(xb, yb, split + 0.05), GLASS, c)


static func lights(g: Kit, w: float, l: float, y: float) -> void:
	for s: float in [-1.0, 1.0]:
		g.box(Vector3(s * (w - 0.24), y, -l), Vector3(0.36, 0.17, 0.08), Color(1.0, 0.97, 0.84))
		g.box(Vector3(s * (w - 0.2), y, l), Vector3(0.3, 0.16, 0.08), Color(0.95, 0.09, 0.05))


static func tire(k: Kit, pos: Vector3, r: float, width: float) -> void:
	var rot := Vector3(0, 0, PI / 2)
	k.cyl(pos, r, r, width, 12, TIRE, rot)
	k.cyl(pos, r * 0.62, r * 0.62, width + 0.03, 6, RIM, rot)
	k.cyl(pos, r * 0.2, r * 0.2, width + 0.06, 6, DARK, rot)
