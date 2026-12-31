class_name Hand
extends Node3D
## Die eine Hand im abgenutzten Arbeitshandschuh. Die Finger krümmen, spreizen und legen sich flach an.

const PRESS := Color(1.45, 1.25, 0.95)
const LEATHER := Color(0.72, 0.53, 0.34)
const PATCH := Color(0.62, 0.42, 0.25)
const CUFF := Color(0.42, 0.36, 0.29)
const SEAM := Color(0.82, 0.72, 0.52)

var curl := 0.1
var target_curl := 0.1
var punch := 0.0
## 1 = Finger weit gespreizt und flach, etwa auf der Scheibe.
var flat := 0.0
var target_flat := 0.0
var press := 0.0
var target_press := 0.0
var tint := Color.WHITE
var _fingers: Array[Node3D] = []
var _tips: Array[Node3D] = []
var _roots: Array[Node3D] = []
var _spread: Array[float] = []
var _model := Node3D.new()
var _shown := 0.0
var _mat: ShaderMaterial


func _ready() -> void:
	add_child(_model)
	_mat = Kit.paint().duplicate()
	_mat.set_shader_parameter("clip", 0.3)
	_mat.set_shader_parameter("tone", tint)
	# Handfläche liegt am Ursprung, Finger zeigen nach oben, der Handrücken zur Kamera.
	var k := Kit.new().use(Kit.LEATHER, 0.55)
	_limb(k, [[-0.05, 0.024, 0.0175], [-0.038, 0.0295, 0.0195], [-0.015, 0.0385, 0.021], [0.012, 0.042, 0.0195], [0.032, 0.0395, 0.0165], [0.044, 0.031, 0.011]], 20, LEATHER)
	# Daumenballen
	_limb(k, [[-0.03, 0.006, 0.006], [-0.022, 0.0145, 0.0145], [0.0, 0.0172, 0.017], [0.02, 0.0125, 0.0125], [0.028, 0.005, 0.005]], 14, LEATHER, Transform3D(Basis(Vector3.BACK, 0.5), Vector3(-0.026, -0.02, 0.002)))
	# Verstärkung über den Knöcheln, zur Kamera hin
	k.use(Kit.LEATHER, 0.8)
	for d: Array in DEFS:
		k.blob(Vector3(d[0], d[1] - 0.004, 0.0125), Vector3(0.0092, 0.0105, 0.0065), PATCH, 3, 14, 9, 0.0)
	k.tube(PackedVector3Array([Vector3(-0.036, 0.012, 0.0125), Vector3(-0.018, 0.017, 0.0195), Vector3(0.002, 0.018, 0.021), Vector3(0.022, 0.015, 0.0175), Vector3(0.037, 0.009, 0.0105)]), PackedFloat32Array([0.0022, 0.0028, 0.0028, 0.0028, 0.0022]), PATCH.darkened(0.2), 8)
	# Drei Ziernähte auf dem Handrücken
	k.use(Kit.CLOTH, 0.0, 0.0)
	for x: float in [-0.018, 0.0, 0.018]:
		for n in 6:
			var y := -0.022 + n * 0.0062
			var z := 0.0212 * sqrt(maxf(1.0 - pow(x / 0.041, 2.0), 0.0)) + 0.0006
			k.rod(Vector3(x * 0.92, y, z), Vector3(x * 0.95, y + 0.0038, z), 0.0008, SEAM, 5)
	# Riemen am Handgelenk mit Schnalle, darunter Strickbund und Jackenärmel
	k.use(Kit.LEATHER, 0.7)
	_limb(k, [[-0.066, 0.0262, 0.0195], [-0.064, 0.0275, 0.0208], [-0.053, 0.0275, 0.0208], [-0.051, 0.0262, 0.0195]], 20, PATCH)
	k.use(Kit.CHROME, 0.2, 0.0015).box(Vector3(0.004, -0.0585, 0.0215), Vector3(0.0135, 0.0125, 0.0025), Color(0.66, 0.60, 0.48))
	k.use(Kit.LEATHER, 0.5).box(Vector3(0.004, -0.0585, 0.0226), Vector3(0.0085, 0.0075, 0.002), PATCH)
	k.use(Kit.CLOTH)
	_limb(k, [[-0.096, 0.0265, 0.0205], [-0.09, 0.0285, 0.0225], [-0.075, 0.0272, 0.021], [-0.062, 0.0245, 0.018]], 20, CUFF, Transform3D.IDENTITY, 10)
	_limb(k, [[-0.150, 0.041, 0.034], [-0.120, 0.038, 0.031], [-0.094, 0.0345, 0.028], [-0.089, 0.0315, 0.0252], [-0.092, 0.024, 0.018]], 20, Color(0.38, 0.44, 0.40))
	_show(k, _model)
	for d: Array in DEFS:
		_finger(Vector3(d[0], d[1], 0), d[2], d[3], d[4])
	_finger(Vector3(-0.033, -0.012, 0.002), 0.78, 0.034, 0.0122)


## Finger: Ort, Spreizung, Länge des ersten Glieds, Dicke
const DEFS := [[-0.0295, 0.032, 0.13, 0.034, 0.0102], [-0.0105, 0.038, 0.035, 0.039, 0.0106], [0.0095, 0.037, -0.055, 0.036, 0.0102], [0.028, 0.029, -0.17, 0.028, 0.009]]


func _finger(pos: Vector3, spread: float, length: float, r: float) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.z = spread
	_model.add_child(root)
	var bend := Node3D.new()
	root.add_child(bend)
	var k := Kit.new().use(Kit.LEATHER, 0.45)
	_limb(k, [[-r * 1.1, r * 0.7, r * 0.7], [-r * 0.3, r * 1.08, r * 1.05], [length * 0.45, r * 0.95, r * 0.93], [length, r * 1.03, r], [length + r * 0.6, r * 0.75, r * 0.72]], 14, LEATHER)
	_show(k, bend)
	var tip := Node3D.new()
	tip.position.y = length
	bend.add_child(tip)
	var l := length * 0.88
	k = Kit.new().use(Kit.LEATHER, 0.45)
	_limb(k, [[-r * 0.8, r * 0.6, r * 0.6], [0.0, r * 1.0, r * 0.98], [l * 0.42, r * 0.92, r * 0.88]], 14, LEATHER)
	# Dunkle, aufgesetzte Fingerkuppe mit Naht
	k.use(Kit.LEATHER, 0.8)
	_limb(k, [[l * 0.36, r * 0.94, r * 0.9], [l * 0.40, r * 1.0, r * 0.96], [l * 0.75, r * 0.95, r * 0.9], [l, r * 0.80, r * 0.74], [l + r * 0.42, r * 0.42, r * 0.38]], 14, PATCH)
	k.use(Kit.CLOTH, 0.0, 0.0)
	k.ring(Vector3(0, l * 0.39, 0), r * 0.96, 0.0007, SEAM, Basis(Vector3.RIGHT, PI / 2), 18, 4)
	_show(k, tip)
	_roots.append(root)
	_spread.append(spread)
	_fingers.append(bend)
	_tips.append(tip)


func _show(k: Kit, parent: Node3D) -> void:
	var n := k.node(parent)
	n.material_override = _mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Ringe [Höhe, halbe Breite, halbe Dicke] zu einem weichen Glied verbinden. ribs strickt Rippen hinein.
func _limb(k: Kit, rings: Array, sides: int, col: Color, tf := Transform3D.IDENTITY, ribs := 0) -> void:
	# Zwischenringe machen die Form weich.
	var fine: Array[Vector3] = []
	for r in rings.size() - 1:
		var p: Array[Vector3] = []
		for q in [r - 1, r, r + 1, r + 2]:
			var o: Array = rings[clampi(q, 0, rings.size() - 1)]
			p.append(Vector3(o[0], o[1], o[2]))
		for n in 3:
			fine.append(p[1].cubic_interpolate(p[2], p[0], p[3], n / 3.0))
	fine.append(Vector3(rings[-1][0], rings[-1][1], rings[-1][2]))
	var points := []
	for f in fine:
		var ring := []
		for i in sides + 1:
			var a := TAU * i / sides
			var w := 1.0 + (0.05 * cos(a * ribs) if ribs else 0.0)
			ring.append(Vector3(cos(a) * f.y * w, f.x, sin(a) * f.z * w))
		points.append(ring)
	var normals := []
	for r in points.size():
		var ring := []
		for i in sides + 1:
			var along: Vector3 = points[mini(r + 1, points.size() - 1)][i] - points[maxi(r - 1, 0)][i]
			var around: Vector3 = points[r][(i + 1) % sides] - points[r][(i + sides - 1) % sides]
			var n := around.cross(along).normalized()
			if n.dot(Vector3(points[r][i].x, 0, points[r][i].z)) < 0.0:
				n = -n
			ring.append(tf.basis * n)
		normals.append(ring)
	for r in points.size() - 1:
		for i in sides:
			var j := i + 1
			k._soft(tf * points[r][i], tf * points[r][j], tf * points[r + 1][j], normals[r][i], normals[r][j], normals[r + 1][j], col)
			k._soft(tf * points[r][i], tf * points[r + 1][j], tf * points[r + 1][i], normals[r][i], normals[r + 1][j], normals[r + 1][i], col)
	for e: Array in [[0, Vector3.DOWN], [points.size() - 1, Vector3.UP]]:
		var f: Vector3 = fine[e[0]]
		var top: Vector3 = Vector3(0, f.x, 0) + e[1] * f.z * 0.4
		var n: Vector3 = tf.basis * e[1]
		for i in sides:
			k._soft(tf * points[e[0]][i], tf * points[e[0]][i + 1], tf * top, normals[e[0]][i], normals[e[0]][i + 1], n, col)


func _process(delta: float) -> void:
	var k := 1.0 - exp(-18.0 * delta)
	curl = lerpf(curl, target_curl * (1.0 - target_flat), k)
	flat = lerpf(flat, target_flat, 1.0 - exp(-14.0 * delta))
	press = lerpf(press, target_press, k)
	punch = maxf(punch - delta * 5.0, 0.0)
	if absf(press - _shown) > 0.004:
		_shown = press
		_mat.set_shader_parameter("tone", tint * Color.WHITE.lerp(PRESS, press))
	_model.position.z = -sin(punch * PI) * 0.12
	# Auf der Scheibe drückt sich die Hand platt und wird dadurch breiter.
	_model.scale = Vector3(1.0 + flat * 0.14, 1.0 + flat * 0.05, 1.0 - flat * 0.35)
	for i in 5:
		var c := curl if i < 4 else curl * 0.45
		_roots[i].rotation.z = _spread[i] * (1.0 + flat * (1.5 if i < 4 else 0.35))
		_fingers[i].rotation.x = -c * 1.5
		_tips[i].rotation.x = -c * 1.7 - 0.08 * (1.0 - flat)
