class_name Hand
extends Node3D
## Die eine Hand. Finger bestehen aus zwei Gliedern und krümmen sich je nach Haltung.

var curl := 0.1
var target_curl := 0.1
var punch := 0.0
var tint := Color(0.93, 0.95, 0.99)
var _fingers: Array[Node3D] = []
var _tips: Array[Node3D] = []
var _model := Node3D.new()


func _ready() -> void:
	add_child(_model)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = 0.9
	mat.metallic_specular = 0.1
	# Handfläche liegt am Ursprung, Finger zeigen nach oben, der Handrücken zur Kamera.
	var palm := _part(_model, Vector3(0, -0.002, 0), 0.034, 0.088, mat)
	palm.scale = Vector3(1.22, 1.0, 0.5)
	var wrist := _part(_model, Vector3(0.002, -0.048, 0), 0.026, 0.07, mat)
	wrist.scale = Vector3(1.05, 1, 0.7)
	var defs := [[-0.03, 0.03, 0.2, 0.031], [-0.011, 0.038, 0.06, 0.036], [0.01, 0.037, -0.07, 0.033], [0.029, 0.028, -0.22, 0.026]]
	for d: Array in defs:
		_finger(Vector3(d[0], d[1], 0), d[2], d[3], 0.0098, mat)
	_finger(Vector3(-0.034, -0.02, 0), 0.95, 0.03, 0.0115, mat)


func _finger(pos: Vector3, spread: float, length: float, r: float, mat: Material) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.z = spread
	_model.add_child(root)
	var bend := Node3D.new()
	root.add_child(bend)
	_part(bend, Vector3(0, length * 0.5, 0), r, length + r * 1.6, mat)
	var tip := Node3D.new()
	tip.position.y = length
	bend.add_child(tip)
	_part(tip, Vector3(0, length * 0.42, 0), r * 0.9, length * 0.85 + r * 1.6, mat)
	_fingers.append(bend)
	_tips.append(tip)


func _part(parent: Node3D, pos: Vector3, r: float, h: float, mat: Material) -> MeshInstance3D:
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = maxf(h, r * 2.0)
	m.radial_segments = 12
	m.rings = 4
	m.material = mat
	var n := MeshInstance3D.new()
	n.mesh = m
	n.position = pos
	parent.add_child(n)
	return n


func _process(delta: float) -> void:
	curl = lerpf(curl, target_curl, 1.0 - exp(-18.0 * delta))
	punch = maxf(punch - delta * 5.0, 0.0)
	_model.position.z = -sin(punch * PI) * 0.12
	for i in 5:
		var k := curl if i < 4 else curl * 0.45
		_fingers[i].rotation.x = -k * 1.5
		_tips[i].rotation.x = -k * 1.7 - 0.08
