class_name Deer
extends Node3D
## Ein Hirsch oder eine Hirschkuh, die über die Straße läuft. gait: 0 steht, 1 galoppiert.

var gait := 0.0
var _t := randf() * TAU
var _legs: Array[Node3D] = []
var _shins: Array[Node3D] = []
var _trunk := Node3D.new()
var _crown := MeshInstance3D.new()

const FUR := Color(0.50, 0.385, 0.275)
const PALE := Color(0.78, 0.70, 0.57)
const DARK := Color(0.12, 0.085, 0.06)
## Hüfte und Schulter: x, y, z
const HIPS := [Vector3(-0.13, 0.96, -0.36), Vector3(0.13, 0.96, -0.36), Vector3(-0.13, 1.00, 0.60), Vector3(0.13, 1.00, 0.60)]


func _ready() -> void:
	add_child(_trunk)
	var look := MeshInstance3D.new()
	look.mesh = Kit.baked("deer_body", _body)
	_trunk.add_child(look)
	_crown.mesh = Kit.baked("deer_crown", _antlers)
	_trunk.add_child(_crown)
	for i in 4:
		var hip := Node3D.new()
		hip.position = HIPS[i]
		_trunk.add_child(hip)
		var thigh := MeshInstance3D.new()
		thigh.mesh = Kit.baked("deer_thigh_%d" % (i / 2), _thigh.bind(i / 2))
		hip.add_child(thigh)
		var knee := Node3D.new()
		knee.position = Vector3(0, -0.46, -0.02 if i < 2 else 0.09)
		hip.add_child(knee)
		var shin := MeshInstance3D.new()
		shin.mesh = Kit.baked("deer_shin", _shin)
		knee.add_child(shin)
		_legs.append(hip)
		_shins.append(knee)
	_pose()


func stag(yes: bool) -> void:
	_crown.visible = yes


func _process(delta: float) -> void:
	_t += delta * lerpf(1.2, 13.5, gait)
	_pose()


func _pose() -> void:
	for i in 4:
		# Galopp: Vorder- und Hinterbeine greifen gegeneinander, die Paare leicht versetzt.
		var a := _t + (0.0 if i < 2 else 2.5) + (0.45 if i % 2 else 0.0)
		_legs[i].rotation.x = sin(a) * 0.72 * gait + (0.05 if i < 2 else -0.05)
		var lift := maxf(cos(a), 0.0)
		_shins[i].rotation.x = (-1.0 if i < 2 else 1.0) * lift * 1.05 * gait - (0.0 if i < 2 else 0.12)
	_trunk.position.y = sin(_t * 2.0) * 0.05 * gait + 0.02 * gait
	_trunk.rotation.x = sin(_t + 0.6) * 0.10 * gait + sin(_t * 0.7) * 0.008 * (1.0 - gait)


## Rücken dunkler, Bauch, Kehle und Spiegel hell.
static func _shade(k: Kit) -> void:
	for n in k.verts.size():
		var v := k.verts[n]
		var under := smoothstep(0.2, 0.95, -k.normals[n].y)
		var rump := smoothstep(0.70, 0.84, v.z) * smoothstep(0.24, 0.02, absf(v.y - 1.06))
		var spine := smoothstep(0.55, 1.0, k.normals[n].y) * 0.30
		var throat := smoothstep(-0.45, -0.8, v.z) * under * 0.5
		var nose := smoothstep(-1.24, -1.30, v.z)
		k.colors[n] = Color(k.colors[n].darkened(spine).lerp(PALE, clampf(under * 0.45 + rump * 0.9 + throat, 0.0, 1.0)).lerp(DARK, nose), k.colors[n].a)


static func _body() -> ArrayMesh:
	var k := Kit.new().use(Kit.PLASTER, 0.0, 0.0)
	Crow._loft(k, [[Vector3(0, 1.08, 0.87), 0.02, 0.03], [Vector3(0, 1.06, 0.80), 0.135, 0.17], [Vector3(0, 1.05, 0.60), 0.205, 0.235], [Vector3(0, 1.03, 0.25), 0.205, 0.225], [Vector3(0, 1.00, -0.08), 0.215, 0.255],
		[Vector3(0, 1.03, -0.38), 0.20, 0.27], [Vector3(0, 1.14, -0.58), 0.145, 0.25], [Vector3(0, 1.32, -0.74), 0.095, 0.185], [Vector3(0, 1.49, -0.86), 0.075, 0.135], [Vector3(0, 1.575, -0.96), 0.086, 0.105],
		[Vector3(0, 1.555, -1.08), 0.066, 0.080], [Vector3(0, 1.515, -1.20), 0.045, 0.055], [Vector3(0, 1.49, -1.30), 0.036, 0.040], [Vector3(0, 1.485, -1.325), 0.006, 0.006]], FUR, 20, 4)
	_shade(k)
	for s: float in [-1.0, 1.0]:
		k.blob(Vector3(s * 0.165, 1.66, -0.90), Vector3(0.095, 0.045, 0.028), FUR.darkened(0.15), 3, 14, 9, 0.0)
		k.blob(Vector3(s * 0.165, 1.655, -0.915), Vector3(0.070, 0.028, 0.022), PALE, 3, 12, 8, 0.0)
		k.blob(Vector3(s * 0.074, 1.60, -1.005), Vector3(0.012, 0.017, 0.020), Color(0.02, 0.015, 0.01), 1, 10, 8, 0.0)
		k.blob(Vector3(s * 0.13, 0.98, 0.58), Vector3(0.10, 0.22, 0.20), FUR, 4, 16, 11, 0.0)
		k.blob(Vector3(s * 0.13, 0.96, -0.36), Vector3(0.085, 0.20, 0.13), FUR, 5, 16, 11, 0.0)
	k.tube(PackedVector3Array([Vector3(0, 1.14, 0.84), Vector3(0, 1.08, 0.92), Vector3(0, 0.98, 0.93)]), PackedFloat32Array([0.035, 0.04, 0.012]), FUR, 10)
	return k.mesh()


static func _thigh(back: int) -> ArrayMesh:
	var k := Kit.new().use(Kit.PLASTER, 0.0, 0.0)
	var knee := Vector3(0, -0.46, 0.09 if back else -0.02)
	k.tube(PackedVector3Array([Vector3(0, 0.02, 0), Vector3(0, -0.16, -0.03 if back else 0.0), Vector3(0, -0.32, 0.03 if back else 0.0), knee]), PackedFloat32Array([0.095 if back else 0.075, 0.085 if back else 0.062, 0.050, 0.034]), FUR, 14)
	return k.mesh()


static func _shin() -> ArrayMesh:
	var k := Kit.new().use(Kit.PLASTER, 0.0, 0.0)
	k.tube(PackedVector3Array([Vector3(0, 0.02, 0), Vector3(0, -0.10, 0.005), Vector3(0, -0.36, -0.01), Vector3(0, -0.45, -0.025)]), PackedFloat32Array([0.034, 0.026, 0.021, 0.027]), FUR.darkened(0.2), 12)
	k.blob(Vector3(0, -0.485, -0.04), Vector3(0.030, 0.032, 0.046), DARK, 1, 12, 8, 0.0)
	return k.mesh()


static func _antlers() -> ArrayMesh:
	var k := Kit.new().use(Kit.WOOD, 0.3, 0.0)
	var horn := Color(0.52, 0.46, 0.37)
	for s: float in [-1.0, 1.0]:
		var beam := PackedVector3Array([Vector3(s * 0.045, 1.66, -0.95), Vector3(s * 0.13, 1.82, -0.86), Vector3(s * 0.27, 2.00, -0.84), Vector3(s * 0.30, 2.20, -0.93), Vector3(s * 0.24, 2.36, -1.02)])
		k.tube(beam, PackedFloat32Array([0.026, 0.021, 0.018, 0.014, 0.005]), horn, 10)
		for t: Array in [[0.0, Vector3(s * 0.08, 1.78, -1.16)], [0.30, Vector3(s * 0.16, 1.98, -1.10)], [0.62, Vector3(s * 0.38, 2.20, -1.04)], [0.80, Vector3(s * 0.40, 2.38, -0.86)]]:
			var f: float = t[0] * 4.0
			var from := beam[int(f)].lerp(beam[mini(int(f) + 1, 4)], f - int(f)) + Vector3(0, 0.03, 0)
			k.tube(PackedVector3Array([from, from.lerp(t[1], 0.55) + Vector3(0, -0.02, 0), t[1]]), PackedFloat32Array([0.014, 0.011, 0.003]), horn.lightened(0.08), 8)
	return k.mesh()
