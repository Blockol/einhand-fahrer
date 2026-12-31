class_name Hand
extends Node3D
## Eine Hand im Handschuh: weiches Netz mit Knochen für jeden Finger. Die Finger krümmen, spreizen und legen sich flach an.

const PRESS := Color(1.4, 1.25, 1.0)
## Auswahl im Startmenü: Name, Form, Farbton
const STYLES := [
	["Braunes Leder", "brown", Color(0.46, 0.335, 0.25)],
	["Schwarzes Leder", "black", Color(0.50, 0.50, 0.52)],
	["Graue Wolle", "wool", Color(0.27, 0.265, 0.265)],
	["Helles Leder", "brown", Color(1.05, 0.98, 0.62)],
	["Rote Wolle", "wool", Color(1.25, 0.24, 0.20)],
	["Blaue Wolle", "wool", Color(0.28, 0.55, 0.80)],
]
## Finger: Ort, Spreizung, Länge des ersten Glieds. Gleiche Werte wie in tools/blender/gloves.py.
const DEFS := [[-0.0295, 0.032, 0.13, 0.034], [-0.0105, 0.038, 0.035, 0.039], [0.0095, 0.037, -0.055, 0.036], [0.028, 0.029, -0.17, 0.028], [-0.033, -0.012, 0.78, 0.034]]

var curl := 0.1
var target_curl := 0.1
var punch := 0.0
## 1 = Finger weit gespreizt und flach, etwa auf der Scheibe.
var flat := 0.0
var target_flat := 0.0
var press := 0.0
var target_press := 0.0
var style := 0:
	set(v):
		style = clampi(v, 0, STYLES.size() - 1)
		if _skin:
			_dress()
var _model := Node3D.new()
var _bones := Skeleton3D.new()
var _skin: MeshInstance3D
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
	_dress()


func _dress() -> void:
	var id: String = STYLES[style][1]
	_skin.mesh = load("res://models/glove_%s.res" % id)
	_mat.set_shader_parameter("albedo_map", load("res://art/glove_%s.webp" % id))
	_mat.set_shader_parameter("height_map", load("res://art/glove_%s_h.webp" % id))
	_mat.set_shader_parameter("fuzz", 1.0 if id == "wool" else 0.0)
	_mat.set_shader_parameter("relief", 0.8 if id == "wool" else 1.0)
	_mat.set_shader_parameter("tone", STYLES[style][2] * Color.WHITE.lerp(PRESS, press))
	# Ab hier (im Bild von oben gemessen) ist die offene Unterkante des Handschuhs.
	_mat.set_shader_parameter("hem", {"brown": 0.930, "black": 0.747, "wool": 0.922}[id])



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
