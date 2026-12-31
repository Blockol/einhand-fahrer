class_name Station
## Rastplatz neben der Straße: Zapfsäule zum Tanken und Werkstatt für Umbauten.

const PUMP := Vector3(17.5, 0, 14)
const GARAGE := Vector3(24.5, 0, -30)
## Linke Kante der Ladefläche, falls hier der Laster ohne Benzin steht.
const TRUCK := Vector3(19.6, 0, 33)
const GARAGE_HALF := Vector2(5.5, 5.0)
## Vorderkante der Werkbank, von der Mitte der Halle aus.
const BENCH := -4.0
## Überdachte Bereiche als Mitte und halbe Größe, dort regnet es nicht.
const ROOFS := [[Vector3(17.0, 2.4, 14), Vector3(4.2, 2.5, 5.9)], [Vector3(24.5, 2.3, -30), Vector3(5.9, 2.5, 5.4)], [Vector3(30, 1.8, 14), Vector3(3.9, 1.9, 6.9)]]


static func build(root: Node3D, track: Track, i: int, local: Vector3, head: float) -> void:
	var n := Node3D.new()
	n.position = local
	n.rotation.y = head
	root.add_child(n)
	var look := MeshInstance3D.new()
	look.mesh = _mesh()
	n.add_child(look)
	_details(n, track, i, head)


## Pritschenwagen ohne Benzin, Ladefläche zur Fahrbahn hin offen. Ursprung an der linken Kante der Ladefläche.
static func truck() -> ArrayMesh:
	var k := Kit.new()
	var paint := Color(0.36, 0.42, 0.33)
	k.use(Kit.METAL, 0.5, 0.01)
	k.box(Vector3(1.15, 0.72, -0.4), Vector3(1.1, 0.22, 7.0), Color(0.15, 0.15, 0.15))
	k.use(Kit.LEATHER, 0.2, 0.0)
	for z: float in [-3.1, 1.2, 2.3]:
		for x: float in [0.18, 2.12]:
			k.cyl(Vector3(x, 0.5, z), 0.5, 0.5, 0.34, 26, Color(0.075, 0.075, 0.08), Vector3(0, 0, PI / 2))
			k.cyl(Vector3(x, 0.5, z), 0.25, 0.25, 0.36, 18, Color(0.45, 0.42, 0.37), Vector3(0, 0, PI / 2))
	# Ladefläche: links heruntergeklappt
	k.use(Kit.WOOD, 0.9, 0.008)
	for n in 9:
		k.box(Vector3(0.13 + n * 0.257, 1.0, 1.0), Vector3(0.25, 0.07, 4.9), Color(0.40, 0.31, 0.21).darkened(0.07 * (n % 3)))
	k.use(Kit.PAINT, 0.8, 0.012)
	k.box(Vector3(2.32, 1.33, 1.0), Vector3(0.06, 0.6, 4.9), paint)
	for z: float in [-1.45, 3.45]:
		k.box(Vector3(1.15, 1.38, z), Vector3(2.35, 0.7, 0.06), paint.darkened(0.08))
	k.box(Vector3(-0.045, 0.70, 1.0), Vector3(0.05, 0.56, 4.8), paint)
	# Führerhaus
	k.use(Kit.PAINT, 0.8, 0.09)
	k.box(Vector3(1.15, 1.15, -2.85), Vector3(2.2, 0.95, 2.1), paint)
	k.box(Vector3(1.15, 1.95, -2.55), Vector3(2.05, 0.95, 1.45), paint)
	k.box(Vector3(1.15, 1.02, -4.0), Vector3(1.9, 0.7, 0.5), paint.darkened(0.05))
	k.use(Kit.GLASS, 0.0, 0.01)
	k.box(Vector3(1.15, 1.98, -3.27), Vector3(1.75, 0.58, 0.05), Color(0.07, 0.09, 0.10))
	for x: float in [0.12, 2.18]:
		k.box(Vector3(x, 1.98, -2.55), Vector3(0.05, 0.56, 1.0), Color(0.07, 0.09, 0.10))
	k.use(Kit.METAL, 0.4, 0.01)
	k.box(Vector3(1.15, 0.62, -4.32), Vector3(2.2, 0.24, 0.16), Color(0.48, 0.47, 0.44))
	for x: float in [0.45, 1.85]:
		k.cyl(Vector3(x, 1.02, -4.27), 0.13, 0.13, 0.06, 18, Color(0.80, 0.78, 0.66), Vector3(PI / 2, 0, 0))
	# Restliche Fracht
	k.use(Kit.WOOD, 0.8, 0.012)
	for d: Array in [[1.75, 0.35, -0.9, 0.7], [1.7, 0.3, 0.1, 0.6], [1.7, 0.42, 2.7, 0.8], [0.75, 0.3, 2.9, 0.6], [1.75, 0.27, 1.5, 0.5]]:
		k.box(Vector3(d[0], 1.04 + d[1], d[2]), Vector3(d[3], d[1] * 2.0, d[3]), Color(0.45, 0.34, 0.22).darkened(0.1 * d[1]), Vector3(0, d[2] * 0.2, 0))
	return k.mesh()


static var _cached: ArrayMesh


static func _mesh() -> ArrayMesh:
	if _cached == null:
		_cached = Kit.baked("station", _build_mesh)
	return _cached


static func _build_mesh() -> ArrayMesh:
	var k := Kit.new()
	var g := Kit.new()
	var wall := Color(0.68, 0.65, 0.58)
	var orange := Color(0.70, 0.46, 0.27)
	var concrete := Color(0.62, 0.62, 0.6)

	var dark := Cars.DARK
	var steel := Color(0.42, 0.45, 0.48)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11

	# --- Zapfsäule: roter Schrank mit Bildschirm, Geldschlitz, Hahnhalter und Leuchtaufsatz
	var red := Color(0.46, 0.06, 0.05)
	k.use(Kit.PAINT, 0.36, 0.03)
	var p := PUMP
	k.box(p + Vector3(0, 0.08, 0), Vector3(1.3, 0.16, 2.9), concrete)
	k.box(p + Vector3(0, 0.17, 0), Vector3(1.32, 0.03, 2.92), Color(0.75, 0.6, 0.12))
	k.box(p + Vector3(0, 0.98, 0), Vector3(0.62, 1.7, 1.24), red)
	k.box(p + Vector3(0, 0.3, 0), Vector3(0.7, 0.28, 1.32), dark)
	for z: float in [-0.64, 0.64]:
		k.box(p + Vector3(0, 1.0, z), Vector3(0.7, 1.75, 0.06), red.darkened(0.35))
	k.box(p + Vector3(0, 1.9, 0), Vector3(0.74, 0.1, 1.36), dark)
	k.box(p + Vector3(0, 2.1, 0), Vector3(0.5, 0.3, 1.2), Color(0.85, 0.83, 0.76))
	g.box(p + Vector3(-0.255, 2.1, 0), Vector3(0.02, 0.24, 1.1), Color(1.0, 0.24, 0.14))
	# Bildschirm mit Rahmen, Tasten, Schlitz
	k.box(p + Vector3(-0.33, 1.38, -0.2), Vector3(0.05, 0.72, 0.8), dark)
	g.box(p + Vector3(-0.357, 1.4, -0.2), Vector3(0.01, 0.56, 0.66), Color(0.03, 0.07, 0.06))
	k.box(p + Vector3(-0.35, 0.86, -0.2), Vector3(0.08, 0.26, 0.66), Color(0.38, 0.36, 0.33))
	k.box(p + Vector3(-0.395, 0.88, -0.2), Vector3(0.02, 0.05, 0.36), Color(0.01, 0.01, 0.01))
	g.box(p + Vector3(-0.395, 0.94, -0.2), Vector3(0.012, 0.014, 0.4), Color(0.4, 1.0, 0.5))
	for x in 3:
		k.box(p + Vector3(-0.395, 0.785, -0.32 + x * 0.12), Vector3(0.02, 0.04, 0.08), Color(0.7, 0.68, 0.6))
	# Nische für den Zapfhahn
	k.box(p + Vector3(-0.33, 1.3, 0.4), Vector3(0.05, 0.88, 0.38), Color(0.1, 0.09, 0.09))
	for z: float in [0.22, 0.58]:
		k.box(p + Vector3(-0.37, 1.3, z), Vector3(0.12, 0.9, 0.03), steel)
	k.box(p + Vector3(-0.37, 1.74, 0.4), Vector3(0.12, 0.03, 0.38), steel)
	k.box(p + Vector3(-0.4, 1.17, 0.4), Vector3(0.1, 0.03, 0.2), steel)
	for z: float in [-1.75, 1.75]:
		k.cyl(p + Vector3(-0.35, 0.55, z), 0.09, 0.09, 1.0, 8, Color(0.85, 0.62, 0.1))
		k.cyl(p + Vector3(-0.35, 0.75, z), 0.095, 0.095, 0.14, 8, dark)

	# --- Dach auf Stützen mit Lichtband
	k.use(Kit.PAINT, 0.42, 0.03)
	for z: float in [-4.5, 4.5]:
		k.box(p + Vector3(0.6, 2.2, z), Vector3(0.34, 4.4, 0.34), steel)
		k.box(p + Vector3(0.6, 0.5, z), Vector3(0.5, 1.0, 0.5), Color(0.55, 0.12, 0.08))
		k.rod(p + Vector3(0.6, 3.4, z), p + Vector3(-1.2, 4.35, z), 0.07, steel, 4)
	k.box(p + Vector3(-0.5, 4.62, 0), Vector3(8.4, 0.5, 11.8), Color(0.55, 0.54, 0.5))
	k.box(p + Vector3(-0.5, 4.9, 0), Vector3(7.6, 0.08, 11), Color(0.3, 0.3, 0.3))
	for y: float in [4.5, 4.74]:
		g.box(p + Vector3(-0.5, y, 0), Vector3(8.5, 0.045, 11.9), Color(1.0, 0.2, 0.12))
	for x: float in [-2.6, 0.9]:
		for z: float in [-3.6, 0.0, 3.6]:
			k.box(p + Vector3(x, 4.34, z), Vector3(0.6, 0.08, 1.7), dark)
			g.box(p + Vector3(x, 4.29, z), Vector3(0.42, 0.03, 1.5), Color(1.0, 0.95, 0.8))

	k.use(Kit.PLASTER, 0.0, 0.03)
	# --- Kiosk mit erleuchtetem Fenster und Regalen dahinter
	var shop := Vector3(30, 0, 14)
	k.box(shop + Vector3(0.6, 1.7, 0), Vector3(5.8, 3.4, 13), wall)
	k.box(shop + Vector3(-2.9, 0.45, 0), Vector3(1.2, 0.9, 13), orange)
	k.box(shop + Vector3(-2.9, 3.05, 0), Vector3(1.2, 0.7, 13), wall)
	for z: float in [-6.4, -2.2, 0.0, 2.2, 4.4, 6.4]:
		k.box(shop + Vector3(-3.42, 1.8, z), Vector3(0.14, 1.9, 0.14), dark)
	g.box(shop + Vector3(-2.33, 1.8, 0), Vector3(0.05, 1.8, 12.6), Color(0.88, 0.62, 0.32))
	for z in 18:
		for y in 3:
			var c := Color.from_hsv(rng.randf(), 0.55, rng.randf_range(0.25, 0.6))
			k.box(shop + Vector3(-2.5, 1.12 + y * 0.55, -5.9 + z * 0.69), Vector3(0.2, rng.randf_range(0.18, 0.36), rng.randf_range(0.25, 0.55)), c)
	for y in 3:
		k.box(shop + Vector3(-2.5, 0.95 + y * 0.55, 0), Vector3(0.34, 0.04, 12.6), dark)
	k.box(shop + Vector3(-3.5, 1.15, -4.3), Vector3(0.1, 2.3, 1.7), Color(0.16, 0.24, 0.26))
	k.box(shop + Vector3(-3.57, 1.1, -3.65), Vector3(0.05, 0.5, 0.06), steel)
	k.box(shop + Vector3(0, 3.55, 0), Vector3(7.8, 0.3, 13.7), Color(0.5, 0.11, 0.08))
	k.box(shop + Vector3(-4.0, 3.2, 0), Vector3(1.3, 0.1, 13.2), Color(0.42, 0.1, 0.08))
	k.box(shop + Vector3(-3.4, 4.6, 0), Vector3(0.25, 1.5, 7.4), dark)
	g.box(shop + Vector3(-3.54, 5.3, 0), Vector3(0.03, 0.05, 7.2), Color(1, 0.2, 0.12))
	g.box(shop + Vector3(-3.54, 3.92, 0), Vector3(0.03, 0.05, 7.2), Color(1, 0.2, 0.12))
	k.box(shop + Vector3(1.5, 4.0, -4), Vector3(1.6, 0.8, 1.6), steel)
	k.cyl(shop + Vector3(1.5, 4.45, -4), 0.55, 0.55, 0.12, 10, dark)
	k.use(Kit.PAINT, 0.4, 0.04)
	# Eisbox, Mülltonne, Reifenstapel und Fässer
	k.box(shop + Vector3(-4.0, 0.65, 4.6), Vector3(0.9, 1.3, 2.0), Color(0.72, 0.76, 0.78))
	k.box(shop + Vector3(-4.46, 0.75, 4.6), Vector3(0.03, 0.8, 1.7), Color(0.16, 0.36, 0.5))
	k.cyl(shop + Vector3(-4.1, 0.5, 1.9), 0.32, 0.36, 1.0, 8, Color(0.2, 0.28, 0.22))
	k.use(Kit.RUBBER)
	for t in 4:
		k.cyl(shop + Vector3(-4.1 + rng.randf() * 0.1, 0.13 + t * 0.24, -1.6), 0.38, 0.38, 0.22, 10, Cars.TIRE)

	k.use(Kit.METAL, 0.45, 0.02)
	# --- Preismast an der Straße, weithin sichtbar
	var mast := Vector3(12.6, 0, 26)
	for z: float in [-0.9, 0.9]:
		k.box(mast + Vector3(z, 3.0, 0), Vector3(0.18, 6.0, 0.18), steel)
	# Schilder quer zur Straße, damit man sie beim Heranfahren liest
	k.box(mast + Vector3(0, 6.6, 0), Vector3(2.8, 3.0, 0.36), dark)
	g.box(mast + Vector3(0, 7.7, 0), Vector3(2.6, 0.7, 0.42), Color(0.95, 0.2, 0.12))
	g.box(mast + Vector3(0, 6.45, 0), Vector3(2.5, 1.5, 0.4), Color(0.92, 0.86, 0.68))

	k.use(Kit.PLASTER, 0.0, 0.03)
	# --- Werkstatt, offen zur Anfahrt hin
	var w := GARAGE_HALF.x
	var d := GARAGE_HALF.y
	var o := GARAGE
	var plaster := Color(0.62, 0.60, 0.55)
	for s: float in [-1.0, 1.0]:
		k.box(o + Vector3(s * w, 2.9, 0), Vector3(0.3, 3.2, d * 2), plaster)
		k.box(o + Vector3(s * w, 0.65, 0), Vector3(0.34, 1.3, d * 2), orange)
		k.box(o + Vector3(s * w, 1.32, 0), Vector3(0.38, 0.07, d * 2), dark)
		k.box(o + Vector3(s * w, 2.4, d), Vector3(0.5, 4.8, 0.4), steel)
		for z: float in [-3.2, 0.0, 3.2]:
			k.box(o + Vector3(s * (w - 0.2), 2.3, z), Vector3(0.14, 4.6, 0.2), steel)
	k.box(o + Vector3(0, 2.9, -d), Vector3(w * 2, 3.2, 0.3), plaster)
	k.box(o + Vector3(0, 0.65, -d), Vector3(w * 2, 1.3, 0.34), orange)
	k.box(o + Vector3(0, 1.32, -d), Vector3(w * 2, 0.07, 0.38), dark)
	k.box(o + Vector3(0, 4.7, 0), Vector3(w * 2 + 0.8, 0.25, d * 2 + 0.8), Color(0.24, 0.27, 0.3))
	for z: float in [-3.2, 0.0, 3.2]:
		k.box(o + Vector3(0, 4.45, z), Vector3(w * 2, 0.22, 0.16), steel)
	k.box(o + Vector3(0, 0.02, 0), Vector3(w * 2, 0.05, d * 2), Color(0.42, 0.42, 0.41))
	for s: float in [-1.0, 1.0]:
		k.box(o + Vector3(s * 1.55, 0.05, 0.2), Vector3(0.1, 0.012, 7.4), Color(0.8, 0.6, 0.1))
		k.box(o + Vector3(s * 0.78, 0.06, -0.1), Vector3(0.46, 0.03, 4.4), Color(0.3, 0.31, 0.33))
	for t in 9:
		k.cyl(o + Vector3(rng.randf_range(-4, 4), 0.049, rng.randf_range(-4, 4)), rng.randf_range(0.15, 0.5), 0.1, 0.004, 9, Color(0.27, 0.26, 0.26))
	k.use(Kit.METAL, 0.4, 0.02)
	# Rollkasten, in dem das Tor verschwindet, Führungsschienen, Motor und Schild
	k.box(o + Vector3(0, 4.33, d - 0.32), Vector3(w * 2 - 0.3, 0.68, 0.62), Color(0.36, 0.37, 0.37))
	k.box(o + Vector3(0, 3.985, d - 0.02), Vector3(w * 2 - 0.3, 0.05, 0.06), dark)
	for s: float in [-1.0, 1.0]:
		k.box(o + Vector3(s * (w - 0.2), 2.05, d - 0.18), Vector3(0.10, 4.1, 0.20), Color(0.40, 0.39, 0.37))
	k.box(o + Vector3(w - 0.75, 4.3, d - 0.78), Vector3(0.5, 0.36, 0.34), Color(0.62, 0.45, 0.12))
	k.box(o + Vector3(0, 5.45, d), Vector3(7.4, 1.3, 0.25), dark)
	for y: float in [4.86, 6.04]:
		g.box(o + Vector3(0, y, d + 0.14), Vector3(7.2, 0.05, 0.03), Color(1.0, 0.62, 0.15))
	k.use(Kit.PAINT, 0.38, 0.015)
	# Werkbank mit Schubladen, Lochwand und Werkzeug an der Rückwand
	k.use(Kit.WOOD, 0.0, 0.015).box(o + Vector3(1.8, 0.92, -d + 0.62), Vector3(5.0, 0.1, 0.8), Color(0.42, 0.28, 0.17))
	k.use(Kit.PAINT, 0.38, 0.015)
	for x in 5:
		k.box(o + Vector3(-0.2 + x * 1.0, 0.46, -d + 0.62), Vector3(0.94, 0.84, 0.7), Color(0.5, 0.1, 0.08) if x % 2 == 0 else dark)
		for y in 3:
			k.box(o + Vector3(-0.2 + x * 1.0, 0.25 + y * 0.25, -d + 0.985), Vector3(0.5, 0.03, 0.03), steel)
	k.box(o + Vector3(1.8, 2.1, -d + 0.2), Vector3(4.8, 1.3, 0.05), Color(0.33, 0.24, 0.16))
	for t in 12:
		var x := -0.4 + t * 0.39
		var l := 0.3 + 0.35 * absf(sin(t * 2.3))
		k.box(o + Vector3(x, 2.55 - l * 0.5, -d + 0.25), Vector3(0.05, l, 0.03), steel)
		k.box(o + Vector3(x, 2.55 - l, -d + 0.25), Vector3(0.09, 0.16, 0.05), [Color(0.7, 0.12, 0.1), Color(0.8, 0.6, 0.1), dark][t % 3])
	k.box(o + Vector3(0.4, 1.08, -d + 0.6), Vector3(0.5, 0.24, 0.3), Color(0.6, 0.1, 0.08))
	k.box(o + Vector3(3.2, 1.06, -d + 0.6), Vector3(0.3, 0.18, 0.4), steel)
	k.use(Kit.PAINT, 0.5, 0.015)
	# Reifenregal, Fässer, Schlauchtrommel
	for y: float in [0.35, 1.25, 2.15]:
		k.box(o + Vector3(w - 0.62, y, -1.6), Vector3(0.7, 0.05, 3.4), steel)
		for t in 6:
			k.use(Kit.RUBBER)
			k.cyl(o + Vector3(w - 0.62, y + 0.39, -3.0 + t * 0.56), 0.34, 0.34, 0.24, 10, Cars.TIRE, Vector3(PI / 2, 0, 0))
			k.use(Kit.PAINT, 0.5, 0.015)
			k.cyl(o + Vector3(w - 0.62, y + 0.39, -3.0 + t * 0.56), 0.2, 0.2, 0.26, 6, Color(0.6, 0.64, 0.68), Vector3(PI / 2, 0, 0))
	for t in 3:
		var at := o + Vector3(-w + 0.75, 0.48, -4.1 + t * 0.85)
		var c: Color = [Color(0.12, 0.3, 0.42), Color(0.6, 0.35, 0.08), Color(0.45, 0.1, 0.08)][t]
		k.cyl(at, 0.33, 0.33, 0.9, 12, c)
		for y: float in [-0.18, 0.18]:
			k.cyl(at + Vector3(0, y, 0), 0.35, 0.35, 0.04, 12, c.darkened(0.25))
	k.cyl(o + Vector3(-w + 0.35, 2.4, 0.6), 0.34, 0.34, 0.22, 12, Color(0.7, 0.14, 0.1), Vector3(0, 0, PI / 2))
	k.cyl(o + Vector3(-w + 0.38, 2.4, 0.6), 0.24, 0.24, 0.26, 12, dark, Vector3(0, 0, PI / 2))
	for x: float in [-2.4, 2.4]:
		k.box(o + Vector3(x, 4.22, 0), Vector3(0.5, 0.12, 5.4), dark)
		g.box(o + Vector3(x, 4.15, 0), Vector3(0.3, 0.04, 5.2), Color(1.0, 0.95, 0.82))
	var m := ArrayMesh.new()
	k.add_to(m, Kit.paint())
	g.add_to(m, Kit.glow())
	return m


## Rolltor: einzelne Lamellen, die nach oben in den Kasten laufen. Ursprung mittig auf der Schwelle.
const GATE := GARAGE + Vector3(0, 0, GARAGE_HALF.y - 0.18)
const SLAT := 0.41
const SLATS := 10


static func _slat() -> ArrayMesh:
	var k := Kit.new()
	var wide := GARAGE_HALF.x * 2.0 - 0.5
	k.use(Kit.PAINT, 0.55, 0.008)
	k.box(Vector3(0, SLAT * 0.5, 0), Vector3(wide, SLAT - 0.012, 0.035), Color(0.30, 0.40, 0.41))
	for y: float in [0.09, 0.205, 0.32]:
		k.box(Vector3(0, y, 0), Vector3(wide, 0.045, 0.062), Color(0.34, 0.45, 0.46))
	return k.mesh()


static func _sill() -> ArrayMesh:
	var k := Kit.new()
	var wide := GARAGE_HALF.x * 2.0 - 0.5
	k.use(Kit.RUBBER).box(Vector3(0, 0.025, 0), Vector3(wide, 0.05, 0.07), Color(0.05, 0.05, 0.05))
	k.use(Kit.PAINT, 0.45, 0.004)
	var n := 30
	for i in n:
		k.box(Vector3((i + 0.5) / n * wide - wide * 0.5, 0.12, 0), Vector3(wide / n, 0.14, 0.078), Color(0.74, 0.54, 0.10) if i % 2 == 0 else Color(0.09, 0.09, 0.09))
	for s: float in [-1.0, 1.0]:
		k.use(Kit.METAL, 0.3, 0.006).box(Vector3(s * 0.45, 0.33, 0.055), Vector3(0.24, 0.035, 0.035), Color(0.5, 0.49, 0.46))
	return k.mesh()


static func build_gate(parent: Node3D) -> Node3D:
	var gate := Node3D.new()
	gate.position = GATE
	parent.add_child(gate)
	for i in SLATS + 1:
		var m := MeshInstance3D.new()
		m.mesh = Kit.baked("gate_slat", _slat) if i < SLATS else Kit.baked("gate_sill", _sill)
		gate.add_child(m)
	show_gate(gate, 0.0)
	return gate


## open: 0 zu, 1 ganz im Kasten.
static func show_gate(gate: Node3D, open: float) -> void:
	var lift := smoothstep(0.0, 1.0, open) * 3.9
	# In Bewegung klappert es ein wenig in den Schienen.
	var shake := sin(lift * 46.0) * 0.006 if open > 0.0 and open < 1.0 else 0.0
	for i in gate.get_child_count():
		var slat := gate.get_child(i) as Node3D
		var y := lift + (i * SLAT if i < SLATS else 0.0)
		slat.position = Vector3(0, y, shake * (1.0 if i % 2 == 0 else -1.0))
		slat.visible = i == SLATS or y < 4.22


static func _details(n: Node3D, track: Track, i: int, head: float) -> void:
	var p := PUMP
	var o := GARAGE
	var d := GARAGE_HALF.y
	var w := GARAGE_HALF.x
	var shop := Vector3(30, 0, 14)
	var mast := Vector3(12.6, 0, 26)
	track.gates[i] = build_gate(n)
	_text(n, "TANKSTELLE", shop + Vector3(-3.56, 4.6, 0), -PI / 2, 0.0075, Color(1, 0.35, 0.25))
	_text(n, "OFFEN", shop + Vector3(-3.66, 2.45, 1.1), -PI / 2, 0.003, Color(0.4, 1.0, 0.75))
	_text(n, "TANKEN", mast + Vector3(0, 7.7, 0.23), 0.0, 0.0042, Color.WHITE)
	_text(n, "$1 = 60%", mast + Vector3(0, 6.75, 0.23), 0.0, 0.004, Color(0.12, 0.1, 0.1))
	_text(n, "WERKSTATT", mast + Vector3(0, 6.1, 0.23), 0.0, 0.0031, Color(0.62, 0.12, 0.08))
	_text(n, "WERKSTATT", o + Vector3(0, 5.45, d + 0.15), 0.0, 0.0085, Color(1, 0.72, 0.22))
	_text(n, "$1 = 60%\nGeld in den Schlitz\n↓", p + Vector3(-0.366, 1.42, -0.2), -PI / 2, 0.00052, Color(0.6, 1, 0.6))
	for l: Array in [[PUMP + Vector3(-1.5, 3.7, 0), 9.5, Color(1, 0.86, 0.66), 2.4], [GARAGE + Vector3(0, 3.7, 0.6), 11.0, Color(1, 0.9, 0.74), 3.2], [shop + Vector3(-5.5, 4.4, 0), 12.0, Color(1, 0.18, 0.1), 1.6]]:
		var lamp := OmniLight3D.new()
		lamp.position = l[0]
		lamp.omni_range = l[1]
		lamp.light_energy = l[3]
		lamp.light_color = l[2]
		n.add_child(lamp)

	var frame := Transform3D(Basis(Vector3.UP, head), track.main.pos[i])
	for q: Array in [
			[mast, Vector2(1.4, 0.9), "den Preismast"],
			[PUMP, Vector2(0.45, 1.1), "eine Zapfsäule"], [shop, Vector2(3.6, 6.6), "die Tankstelle"],
			[PUMP + Vector3(0.6, 0, -4.5), Vector2(0.25, 0.25), "einen Pfeiler"], [PUMP + Vector3(0.6, 0, 4.5), Vector2(0.25, 0.25), "einen Pfeiler"],
			[GARAGE + Vector3(-w, 0, 0), Vector2(0.2, d), "die Werkstatt"], [GARAGE + Vector3(w, 0, 0), Vector2(0.2, d), "die Werkstatt"],
			[GARAGE + Vector3(0, 0, -d), Vector2(w, 0.2), "die Werkstatt"]]:
		track.obstacles.append({"pos": frame * q[0], "head": head, "half": q[1], "i": i, "name": q[2]})


static func _text(parent: Node3D, text: String, pos: Vector3, yaw: float, size: float, col: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = UI.font()
	l.font_size = 110
	l.pixel_size = size
	l.modulate = col
	l.position = pos
	l.rotation.y = yaw
	parent.add_child(l)
