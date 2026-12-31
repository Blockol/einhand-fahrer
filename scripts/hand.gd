class_name Hand
extends Node3D
## Die eine Hand: weiche, leicht kantige Glieder, die sich krümmen, spreizen und flach anlegen.

const PRESS := Color(0.5, 0.72, 1.0)

var curl := 0.1
var target_curl := 0.1
var punch := 0.0
## 1 = Finger weit gespreizt und flach, etwa auf der Scheibe.
var flat := 0.0
var target_flat := 0.0
var press := 0.0
var target_press := 0.0
var tint := Color(0.93, 0.95, 0.99)
var _fingers: Array[Node3D] = []
var _tips: Array[Node3D] = []
var _roots: Array[Node3D] = []
var _spread: Array[float] = []
var _model := Node3D.new()
var _mat := StandardMaterial3D.new()


func _ready() -> void:
	add_child(_model)
	_mat.albedo_color = tint
	_mat.roughness = 0.8
	_mat.metallic_specular = 0.2
	_mat.emission_enabled = true
	_mat.emission = tint
	_mat.emission_energy_multiplier = 0.1
	_mat.use_z_clip_scale = true
	_mat.z_clip_scale = 0.3
	# Handfläche liegt am Ursprung, Finger zeigen nach oben, der Handrücken zur Kamera.
	_limb(_model, [[-0.098, 0.022, 0.015], [-0.09, 0.0255, 0.0175], [-0.062, 0.0225, 0.0165], [-0.042, 0.0285, 0.0185], [-0.015, 0.0385, 0.02], [0.012, 0.0415, 0.0185], [0.032, 0.039, 0.0155], [0.043, 0.03, 0.01]], 12)
	var heel := _limb(_model, [[-0.03, 0.006, 0.006], [-0.022, 0.014, 0.014], [0.0, 0.0165, 0.0165], [0.02, 0.012, 0.012], [0.028, 0.005, 0.005]], 8)
	heel.position = Vector3(-0.026, -0.02, 0.002)
	heel.rotation.z = 0.5
	var defs := [[-0.0295, 0.032, 0.13, 0.034, 0.0098], [-0.0105, 0.038, 0.035, 0.039, 0.0102], [0.0095, 0.037, -0.055, 0.036, 0.0098], [0.028, 0.029, -0.17, 0.028, 0.0086]]
	for d: Array in defs:
		_finger(Vector3(d[0], d[1], 0), d[2], d[3], d[4])
	_finger(Vector3(-0.033, -0.012, 0.002), 0.78, 0.034, 0.0118)


func _finger(pos: Vector3, spread: float, length: float, r: float) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.z = spread
	_model.add_child(root)
	var bend := Node3D.new()
	root.add_child(bend)
	_limb(bend, [[-r * 1.1, r * 0.7, r * 0.7], [-r * 0.3, r * 1.08, r * 1.05], [length * 0.45, r * 0.94, r * 0.92], [length, r * 1.02, r], [length + r * 0.6, r * 0.75, r * 0.72]], 8)
	var tip := Node3D.new()
	tip.position.y = length
	bend.add_child(tip)
	var l := length * 0.88
	_limb(tip, [[-r * 0.8, r * 0.6, r * 0.6], [0.0, r * 0.98, r * 0.96], [l * 0.6, r * 0.88, r * 0.84], [l, r * 0.74, r * 0.68], [l + r * 0.45, r * 0.34, r * 0.3]], 8)
	_roots.append(root)
	_spread.append(spread)
	_fingers.append(bend)
	_tips.append(tip)


## Ringe [Höhe, halbe Breite, halbe Dicke] zu einem weichen Glied verbinden.
func _limb(parent: Node3D, rings: Array, sides: int) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring: Array in rings:
		for i in sides:
			var a := TAU * i / sides
			st.add_vertex(Vector3(cos(a) * ring[1], ring[0], sin(a) * ring[2]))
	st.add_vertex(Vector3(0, rings[0][0], 0))
	st.add_vertex(Vector3(0, rings[-1][0] + rings[-1][2] * 0.4, 0))
	var bottom := rings.size() * sides
	for r in rings.size() - 1:
		for i in sides:
			var j := (i + 1) % sides
			var a := r * sides
			for q: int in [a + i, a + j, a + sides + i, a + j, a + sides + j, a + sides + i]:
				st.add_index(q)
	for i in sides:
		var j := (i + 1) % sides
		var a := (rings.size() - 1) * sides
		for q: int in [bottom, j, i, bottom + 1, a + i, a + j]:
			st.add_index(q)
	st.generate_normals()
	var n := MeshInstance3D.new()
	n.mesh = st.commit()
	n.material_override = _mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(n)
	return n


func _process(delta: float) -> void:
	var k := 1.0 - exp(-18.0 * delta)
	curl = lerpf(curl, target_curl * (1.0 - target_flat), k)
	flat = lerpf(flat, target_flat, 1.0 - exp(-14.0 * delta))
	press = lerpf(press, target_press, k)
	punch = maxf(punch - delta * 5.0, 0.0)
	_mat.albedo_color = tint.lerp(PRESS, press * 0.75)
	_mat.emission = _mat.albedo_color
	_model.position.z = -sin(punch * PI) * 0.12
	# Auf der Scheibe drückt sich die Hand platt und wird dadurch breiter.
	_model.scale = Vector3(1.0 + flat * 0.14, 1.0 + flat * 0.05, 1.0 - flat * 0.35)
	for i in 5:
		var c := curl if i < 4 else curl * 0.45
		_roots[i].rotation.z = _spread[i] * (1.0 + flat * (1.5 if i < 4 else 0.35))
		_fingers[i].rotation.x = -c * 1.5
		_tips[i].rotation.x = -c * 1.7 - 0.08 * (1.0 - flat)
