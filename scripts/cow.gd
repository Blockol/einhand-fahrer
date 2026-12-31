class_name Cow
extends Node3D
## Eine Kuh auf der Straße. gait: 0 steht und kaut, 1 trottet.

var gait := 0.0
var _t := randf() * TAU
var _legs: Array[Node3D] = []
var _shins: Array[Node3D] = []
var _trunk := Node3D.new()
var _skull := Node3D.new()
var _tail := Node3D.new()

const DARK := Color(0.10, 0.08, 0.07)
const HORN := Color(0.70, 0.64, 0.52)
const COATS := [[Color(0.46, 0.27, 0.16), Color(0.80, 0.76, 0.68)], [Color(0.15, 0.13, 0.12), Color(0.78, 0.75, 0.68)], [Color(0.62, 0.48, 0.32), Color(0.74, 0.66, 0.52)]]
const HIPS := [Vector3(-0.22, 0.80, -0.62), Vector3(0.22, 0.80, -0.62), Vector3(-0.23, 0.84, 0.68), Vector3(0.23, 0.84, 0.68)]
const NECK := Vector3(0, 1.22, -0.92)


func dress(coat: int) -> void:
	add_child(_trunk)
	_piece("cow_body_%d" % coat, _body.bind(coat), _trunk)
	_skull.position = NECK
	_trunk.add_child(_skull)
	_piece("cow_head_%d" % coat, _head.bind(coat), _skull)
	_tail.position = Vector3(0, 1.30, 1.02)
	_trunk.add_child(_tail)
	_piece("cow_tail_%d" % coat, _whip.bind(coat), _tail)
	for i in 4:
		var hip := Node3D.new()
		hip.position = HIPS[i]
		_trunk.add_child(hip)
		_piece("cow_thigh_%d" % coat, _thigh.bind(coat), hip)
		var knee := Node3D.new()
		knee.position = Vector3(0, -0.40, 0)
		hip.add_child(knee)
		_piece("cow_shin_%d" % coat, _shin.bind(coat), knee)
		_legs.append(hip)
		_shins.append(knee)


func _piece(id: String, make: Callable, to: Node3D) -> void:
	var m := MeshInstance3D.new()
	m.mesh = Kit.baked(id, make)
	to.add_child(m)


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta * lerpf(1.0, 6.2, gait)
	for i in 4:
		# Schritt: diagonal versetzt, immer drei Beine am Boden.
		var a: float = _t + [0.0, PI, PI * 1.5, PI * 0.5][i]
		_legs[i].rotation.x = sin(a) * 0.42 * gait
		_shins[i].rotation.x = -maxf(cos(a), 0.0) * 0.75 * gait
	_trunk.position.y = absf(sin(_t)) * 0.025 * gait
	_trunk.rotation.z = sin(_t) * 0.025 * gait
	_skull.rotation = Vector3(-0.10 + sin(_t * (0.5 if gait < 0.5 else 1.0)) * 0.10, sin(_t * 0.31) * 0.35 * (1.0 - gait), 0)
	_tail.rotation = Vector3(0.12, 0, sin(_t * 1.3) * 0.35)


## Große, scharf umrissene Flecken wie gemalt.
static func _spots(k: Kit, coat: int, from := 0) -> void:
	var n := FastNoiseLite.new()
	n.seed = 17 + coat * 5
	n.frequency = 0.95
	var pale: Color = COATS[coat][1]
	for i in range(from, k.verts.size()):
		var v := k.verts[i]
		var under := smoothstep(0.35, 0.9, -k.normals[i].y)
		var patch := smoothstep(0.02, 0.10, n.get_noise_3dv(v)) if coat < 2 else smoothstep(0.1, 0.5, n.get_noise_3dv(v)) * 0.35
		k.colors[i] = Color(k.colors[i].darkened(smoothstep(0.6, 1.0, k.normals[i].y) * 0.12).lerp(pale, clampf(maxf(patch, under * 0.8), 0.0, 1.0)).darkened(under * 0.18), k.colors[i].a)


static func _body(coat: int) -> ArrayMesh:
	var k := Kit.new().use(Kit.PLASTER, 0.0, 0.0)
	var fur: Color = COATS[coat][0]
	Crow._loft(k, [[Vector3(0, 1.16, 1.10), 0.03, 0.04], [Vector3(0, 1.10, 1.02), 0.24, 0.30], [Vector3(0, 1.07, 0.75), 0.345, 0.37], [Vector3(0, 1.00, 0.25), 0.375, 0.43], [Vector3(0, 0.98, -0.20), 0.375, 0.44],
		[Vector3(0, 1.02, -0.58), 0.325, 0.41], [Vector3(0, 1.10, -0.80), 0.215, 0.33], [Vector3(0, 1.20, -0.98), 0.145, 0.235], [Vector3(0, 1.24, -1.10), 0.10, 0.16]], fur, 28, 7)
	for s: float in [-1.0, 1.0]:
		k.blob(Vector3(s * 0.22, 1.02, 0.70), Vector3(0.17, 0.32, 0.27), fur, 4, 18, 12, 0.0)
		k.blob(Vector3(s * 0.21, 0.96, -0.60), Vector3(0.14, 0.30, 0.20), fur, 5, 18, 12, 0.0)
		k.blob(Vector3(s * 0.20, 1.36, 0.80), Vector3(0.07, 0.06, 0.10), fur, 6, 12, 8, 0.0)
	_spots(k, coat)
	k.blob(Vector3(0, 0.60, 0.52), Vector3(0.17, 0.13, 0.20), Color(0.72, 0.50, 0.44), 2, 16, 10, 0.0)
	for s: Vector2 in [Vector2(-0.07, 0.45), Vector2(0.07, 0.45), Vector2(-0.07, 0.59), Vector2(0.07, 0.59)]:
		k.cyl(Vector3(s.x, 0.46, s.y), 0.016, 0.020, 0.09, 8, Color(0.66, 0.42, 0.37))
	return k.mesh()


static func _head(coat: int) -> ArrayMesh:
	var k := Kit.new().use(Kit.PLASTER, 0.0, 0.0)
	var fur: Color = COATS[coat][0]
	Crow._loft(k, [[Vector3(0, 0.00, 0.12), 0.05, 0.10], [Vector3(0, 0.05, 0.00), 0.115, 0.165], [Vector3(0, 0.10, -0.14), 0.135, 0.165], [Vector3(0, 0.04, -0.30), 0.112, 0.135], [Vector3(0, -0.06, -0.46), 0.090, 0.105],
		[Vector3(0, -0.13, -0.58), 0.098, 0.092], [Vector3(0, -0.16, -0.65), 0.078, 0.070], [Vector3(0, -0.17, -0.68), 0.01, 0.01]], fur, 22, 6)
	for i in k.verts.size():
		var v := k.verts[i]
		# Blesse und rosa Maul
		var blaze := smoothstep(0.055, 0.035, absf(v.x)) * smoothstep(-0.1, 0.4, k.normals[i].y)
		k.colors[i] = Color(k.colors[i].lerp(COATS[coat][1], blaze * float(coat < 2)).lerp(Color(0.62, 0.45, 0.40) if coat != 1 else Color(0.22, 0.18, 0.18), smoothstep(-0.50, -0.55, v.z)), k.colors[i].a)
	for s: float in [-1.0, 1.0]:
		k.blob(Vector3(s * 0.20, 0.13, -0.07), Vector3(0.13, 0.045, 0.06), fur, 3, 14, 9, 0.0)
		k.blob(Vector3(s * 0.21, 0.12, -0.09), Vector3(0.10, 0.028, 0.045), Color(0.58, 0.42, 0.36), 3, 12, 8, 0.0)
		k.blob(Vector3(s * 0.108, 0.09, -0.24), Vector3(0.020, 0.026, 0.030), Color(0.02, 0.015, 0.012), 1, 12, 8, 0.0)
		k.blob(Vector3(s * 0.045, -0.125, -0.655), Vector3(0.017, 0.014, 0.014), DARK, 1, 10, 7, 0.0)
		k.tube(PackedVector3Array([Vector3(s * 0.08, 0.23, -0.07), Vector3(s * 0.17, 0.28, -0.08), Vector3(s * 0.23, 0.37, -0.12)]), PackedFloat32Array([0.027, 0.020, 0.004]), HORN, 10)
	return k.mesh()


static func _whip(coat: int) -> ArrayMesh:
	var k := Kit.new().use(Kit.PLASTER, 0.0, 0.0)
	k.tube(PackedVector3Array([Vector3(0, 0.02, 0.02), Vector3(0, -0.10, 0.09), Vector3(0, -0.45, 0.10), Vector3(0, -0.70, 0.08)]), PackedFloat32Array([0.035, 0.022, 0.014, 0.012]), COATS[coat][0], 10)
	k.blob(Vector3(0, -0.78, 0.08), Vector3(0.035, 0.12, 0.035), DARK, 2, 12, 8, 0.1)
	return k.mesh()


static func _thigh(coat: int) -> ArrayMesh:
	var k := Kit.new().use(Kit.PLASTER, 0.0, 0.0)
	k.tube(PackedVector3Array([Vector3(0, 0.06, 0), Vector3(0, -0.15, 0.0), Vector3(0, -0.32, 0.0), Vector3(0, -0.40, 0)]), PackedFloat32Array([0.13, 0.105, 0.070, 0.060]), COATS[coat][0], 14)
	return k.mesh()


static func _shin(coat: int) -> ArrayMesh:
	var k := Kit.new().use(Kit.PLASTER, 0.0, 0.0)
	k.tube(PackedVector3Array([Vector3(0, 0.03, 0), Vector3(0, -0.08, 0), Vector3(0, -0.24, 0.0), Vector3(0, -0.32, -0.01)]), PackedFloat32Array([0.062, 0.052, 0.042, 0.052]), COATS[coat][1].darkened(0.12), 12)
	k.cyl(Vector3(0, -0.365, -0.015), 0.068, 0.054, 0.09, 14, DARK)
	return k.mesh()
