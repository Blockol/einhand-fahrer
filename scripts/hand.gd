class_name Hand
extends Node3D
## Eine Hand im Handschuh: weiches Netz mit Knochen für jeden Finger. Die Finger krümmen, spreizen und legen sich flach an.

const PRESS := Color(1.4, 1.25, 1.0)
## Auswahl im Startmenü: Name, Form, Farbton
const STYLES := [
	["Braunes Leder", "brown", Color(0.46, 0.335, 0.25)],
	["Schwarzes Leder", "black", Color(0.50, 0.50, 0.52)],
	["Graue Wolle", "wool", Color(0.52, 0.52, 0.54)],
	["Helles Leder", "brown", Color(1.05, 0.98, 0.62)],
	["Rote Wolle", "wool", Color(1.25, 0.24, 0.20)],
	["Blaue Wolle", "wool", Color(0.28, 0.55, 0.80)],
]
## Finger: Ort, Spreizung, Länge des ersten Glieds. Gleiche Werte wie in tools/blender/gloves.py.
const DEFS := [[-0.0295, 0.032, 0.13, 0.034], [-0.0105, 0.038, 0.035, 0.039], [0.0095, 0.037, -0.055, 0.036], [0.028, 0.029, -0.17, 0.028], [-0.033, -0.012, 0.78, 0.034]]
const SLEEVE := Color(0.30, 0.35, 0.36)

var curl := 0.1
var target_curl := 0.1
var punch := 0.0
## 1 = Finger weit gespreizt und flach, etwa auf der Scheibe.
var flat := 0.0
var target_flat := 0.0
var press := 0.0
var target_press := 0.0
## Farbe des Jackenärmels, daran erkennt man die Mitfahrer.
var tint := Color.WHITE
var style := 0:
	set(v):
		style = clampi(v, 0, STYLES.size() - 1)
		if _skin:
			_dress()
var _model := Node3D.new()
var _bones := Skeleton3D.new()
var _skin: MeshInstance3D
var _sleeve := MeshInstance3D.new()
var _shown := 0.0
var _mat := ShaderMaterial.new()


func _ready() -> void:
	add_child(_model)
	_model.add_child(_bones)
	_bones.add_bone("hand")
	for i in 5:
		var d: Array = DEFS[i]
		var a := _bones.add_bone("f%d" % i)
		_bones.set_bone_parent(a, 0)
		_bones.set_bone_rest(a, Transform3D(Basis(Vector3.BACK, d[2]), Vector3(d[0], d[1], 0)))
		var b := _bones.add_bone("t%d" % i)
		_bones.set_bone_parent(b, a)
		_bones.set_bone_rest(b, Transform3D(Basis.IDENTITY, Vector3(0, d[3], 0)))
	_bones.reset_bone_poses()
	_mat.shader = load("res://shaders/glove.gdshader")
	_skin = MeshInstance3D.new()
	_skin.material_override = _mat
	_skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Gekrümmte Finger ragen über die Ruheform hinaus.
	_skin.custom_aabb = AABB(Vector3(-0.2, -0.2, -0.2), Vector3(0.4, 0.4, 0.4))
	_bones.add_child(_skin)
	_skin.skin = _bones.create_skin_from_rest_transforms()
	_skin.skeleton = NodePath("..")
	var cloth := Kit.paint().duplicate() as ShaderMaterial
	cloth.set_shader_parameter("clip", 0.3)
	cloth.set_shader_parameter("tone", tint)
	var k := Kit.new().use(Kit.CLOTH)
	_limb(k, [[-0.170, 0.044, 0.037], [-0.135, 0.040, 0.033], [-0.106, 0.0345, 0.0290], [-0.100, 0.0320, 0.0262], [-0.102, 0.024, 0.018]], 24, SLEEVE)
	_sleeve.mesh = k.mesh()
	_sleeve.material_override = cloth
	_sleeve.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_model.add_child(_sleeve)
	_dress()


func _dress() -> void:
	var id: String = STYLES[style][1]
	_skin.mesh = load("res://models/glove_%s.res" % id)
	_mat.set_shader_parameter("albedo_map", load("res://art/glove_%s.webp" % id))
	_mat.set_shader_parameter("height_map", load("res://art/glove_%s_h.webp" % id))
	_mat.set_shader_parameter("fuzz", 1.0 if id == "wool" else 0.0)
	_mat.set_shader_parameter("relief", 0.8 if id == "wool" else 1.0)
	_mat.set_shader_parameter("tone", STYLES[style][2] * Color.WHITE.lerp(PRESS, press))
	# Der kurze schwarze Handschuh endet am Handgelenk, dort beginnt gleich der Ärmel.
	_sleeve.position.y = 0.040 if id == "black" else 0.0
	_sleeve.scale = Vector3(0.88, 1.0, 0.88) if id == "black" else Vector3.ONE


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
		_mat.set_shader_parameter("tone", STYLES[style][2] * Color.WHITE.lerp(PRESS, press))
	_model.position.z = -sin(punch * PI) * 0.12
	# Auf der Scheibe drückt sich die Hand platt und wird dadurch breiter.
	_model.scale = Vector3(1.0 + flat * 0.14, 1.0 + flat * 0.05, 1.0 - flat * 0.35)
	for i in 5:
		# Jeder Finger krümmt sich etwas anders, sonst wirkt die Hand wie eine Puppe.
		var c: float = (curl + 0.05 * (1.0 - flat)) * [0.88, 0.98, 1.05, 1.12, 0.45][i]
		var turn: float = DEFS[i][2] * (1.0 + flat * (1.5 if i < 4 else 0.35))
		_bones.set_bone_pose_rotation(1 + i * 2, (Basis(Vector3.BACK, turn) * Basis(Vector3.RIGHT, -c * 1.45)).get_rotation_quaternion())
		_bones.set_bone_pose_rotation(2 + i * 2, Quaternion(Vector3.RIGHT, -c * 1.65 - 0.10 * (1.0 - flat)))
