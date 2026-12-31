class_name Crow
extends Node3D
## Eine Krähe mit schlagenden Flügeln: sitzt auf der Straße, fliegt auf oder flattert im Auto herum.

## 0 = sitzt mit angelegten Flügeln, 1 = schlägt wild
var flap := 0.0
var pace := 13.0
var _wings: Array[Node3D] = []
var _tips: Array[Node3D] = []
var _head := Node3D.new()
var _t := randf() * TAU

const BLACK := Color(0.135, 0.135, 0.155)
const SHINE := Color(0.175, 0.185, 0.225)


func _ready() -> void:
	var look := MeshInstance3D.new()
	look.mesh = Kit.baked("crow_body", _body)
	add_child(look)
	_head.position = Vector3(0, 0.075, -0.115)
	add_child(_head)
	var h := MeshInstance3D.new()
	h.mesh = Kit.baked("crow_head", _skull)
	_head.add_child(h)
	for sgn: float in [-1.0, 1.0]:
		var side := Node3D.new()
		side.position = Vector3(0.035 * sgn, 0.045, -0.035)
		side.scale.x = sgn
		add_child(side)
		var inner := MeshInstance3D.new()
		inner.mesh = Kit.baked("crow_wing", _wing.bind(false))
		side.add_child(inner)
		var tip := Node3D.new()
		tip.position = Vector3(0.16, 0, 0)
		side.add_child(tip)
		var outer := MeshInstance3D.new()
		outer.mesh = Kit.baked("crow_tip", _wing.bind(true))
		tip.add_child(outer)
		_wings.append(side)
		_tips.append(tip)
	_pose()


func _process(delta: float) -> void:
	_t += delta * lerpf(2.0, pace, flap)
	_pose()


func _pose() -> void:
	var beat := sin(_t)
	for i in 2:
		var sgn := -1.0 if i == 0 else 1.0
		# Angelegt liegen die Flügel nach hinten am Körper, im Flug schlagen sie auf und ab.
		_wings[i].rotation = Vector3(0, lerpf(-1.25, 0.0, flap) * sgn, lerpf(-0.75, 0.25 + beat * 0.85, flap) * sgn)
		_tips[i].rotation = Vector3(0, lerpf(-0.25, 0.0, flap), lerpf(0.0, -0.25 + sin(_t - 0.9) * 0.55, flap))
	_head.rotation = Vector3(sin(_t * 0.7) * 0.25 * (1.0 - flap * 0.6), sin(_t * 0.43) * 0.7 * (1.0 - flap * 0.5), 0)


static func _body() -> ArrayMesh:
	var k := Kit.new().use(Kit.PLASTER, 0.0, 0.0)
	k.blob(Vector3(0, 0.03, 0), Vector3(0.062, 0.062, 0.135), BLACK, 3, 14, 9, 0.05)
	k.blob(Vector3(0, 0.055, -0.085), Vector3(0.045, 0.05, 0.06), BLACK, 5, 14, 9, 0.05)
	# Schwanzfedern
	for n in 5:
		var a := (n - 2) * 0.15
		k.box(Vector3(sin(a) * 0.17, 0.018, 0.12 + cos(a) * 0.09), Vector3(0.03, 0.006, 0.16), SHINE if n % 2 else BLACK, Vector3(-0.12, a, 0))
	for x: float in [-0.024, 0.024]:
		k.rod(Vector3(x, -0.02, 0.01), Vector3(x, -0.10, 0.0), 0.005, Color(0.10, 0.09, 0.08))
		for a: float in [-0.5, 0.0, 0.5]:
			k.rod(Vector3(x, -0.10, 0.0), Vector3(x + sin(a) * 0.03, -0.104, -cos(a) * 0.035), 0.004, Color(0.10, 0.09, 0.08))
	return k.mesh()


static func _skull() -> ArrayMesh:
	var k := Kit.new().use(Kit.PLASTER, 0.0, 0.0)
	k.blob(Vector3(0, 0.02, -0.01), Vector3(0.036, 0.036, 0.044), BLACK, 7, 14, 9, 0.04)
	k.use(Kit.PLASTER, 0.0, 0.0)
	k.cyl(Vector3(0, 0.014, -0.078), 0.002, 0.013, 0.062, 10, Color(0.15, 0.14, 0.14), Vector3(-PI / 2 - 0.12, 0, 0))
	for x: float in [-1.0, 1.0]:
		k.blob(Vector3(x * 0.029, 0.03, -0.028), Vector3(0.007, 0.007, 0.007), Color(0.75, 0.70, 0.55), 1, 8, 6, 0.0)
		k.blob(Vector3(x * 0.033, 0.03, -0.031), Vector3(0.004, 0.004, 0.004), Color(0.01, 0.01, 0.01), 1, 8, 6, 0.0)
	return k.mesh()


## Flügelstück entlang +X mit einzelnen Schwungfedern.
static func _wing(outer: bool) -> ArrayMesh:
	var k := Kit.new().use(Kit.PLASTER, 0.0, 0.0)
	var long := 0.20 if outer else 0.17
	k.box(Vector3(long * 0.45, 0, -0.02), Vector3(long, 0.014, 0.045), BLACK, Vector3(0, 0.1 if outer else 0.0, 0))
	for n in 6:
		var f := (n + 0.5) / 6.0
		var a := f * 0.75 if outer else 0.05
		var len := lerpf(0.14, 0.17, f)
		k.box(Vector3(long * f + sin(a) * len * 0.4, -0.003 - n * 0.0006, 0.005 + cos(a) * len * 0.45), Vector3(0.036, 0.004, len), SHINE if n % 2 else BLACK, Vector3(0, a, 0))
	return k.mesh()
