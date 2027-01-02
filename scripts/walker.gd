class_name Walker
extends Node3D
## Ein Mensch mit Gelenken: geht, winkt und steigt ein. Schaut nach -z, steht auf dem Ursprung.

const HIP := 0.92
const KNEE := 0.43
## Hemd, Hose, Hut, lange Haare
const LOOKS := {
	"plain": [Color(0.22, 0.38, 0.46), Color(0.20, 0.24, 0.34), Color(0.40, 0.20, 0.14), false],
	"sleepy": [Color(0.36, 0.34, 0.44), Color(0.24, 0.22, 0.20), Color(0.30, 0.28, 0.36), false],
	"timid": [Color(0.74, 0.66, 0.40), Color(0.38, 0.30, 0.22), Color(0.58, 0.48, 0.30), false],
	"map": [Color(0.66, 0.26, 0.14), Color(0.30, 0.32, 0.22), Color(0.26, 0.38, 0.30), true],
}

var kind := ""
## Tempo über dem Boden in m/s, wie sehr er winkt und wie tief er sich bückt (beides 0 bis 1).
var speed := 0.0
var wave := 0.0
var duck := 0.0
var _phase := 0.0
var _clock := randf() * 9.0
var _trunk := Node3D.new()
var _body := MeshInstance3D.new()
var _legs: Array[Node3D] = []
var _shins: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _skins: Array[Array] = []


func _ready() -> void:
	add_child(_trunk)
	_trunk.add_child(_body)
	for x: float in [-1.0, 1.0]:
		var leg := _joint(_trunk, Vector3(x * 0.10, HIP, 0), "thigh")
		_legs.append(leg)
		_shins.append(_joint(leg, Vector3(0, -KNEE, 0), "shin"))
		_arms.append(_joint(_trunk, Vector3(x * 0.19, 1.36, 0), "arm"))
	_arms[0].scale.x = -1.0
	visible = false


func _joint(to: Node3D, at: Vector3, part: String) -> Node3D:
	var n := Node3D.new()
	n.position = at
	to.add_child(n)
	var m := MeshInstance3D.new()
	n.add_child(m)
	_skins.append([m, part])
	return n


func dress(who: String) -> void:
	if who == kind:
		return
	kind = who
	_body.mesh = Kit.baked("walk_%s_body" % who, PARTS["walk_%s_body" % who])
	for q: Array in _skins:
		var id := "walk_%s_%s" % [who, q[1]]
		q[0].mesh = Kit.baked(id, PARTS[id])


func _process(delta: float) -> void:
	if not visible:
		return
	_clock += delta
	var go := smoothstep(0.05, 0.6, speed)
	var reach := lerpf(0.30, 0.52, smoothstep(0.8, 2.6, speed))
	# Ein Doppelschritt ist so lang, wie die Beine ausgreifen. So rutschen die Schuhe nicht.
	_phase = fposmod(_phase + speed * delta / (4.0 * HIP * sin(reach)), 1.0)
	for i in 2:
		var a := sin((_phase + i * 0.5) * TAU)
		var lift := maxf(cos((_phase + i * 0.5) * TAU), 0.0)
		_legs[i].rotation.x = a * reach * go + lift * 0.35 * go + duck * 1.1
		_shins[i].rotation.x = -lift * 0.95 * go - duck * 1.5
		var swing := -a * reach * 0.9 * go
		_arms[i].rotation = Vector3(swing + duck * 0.5, 0, 0)
	# Mit rechts winken: Arm hoch, Hand hin und her.
	_arms[1].rotation = _arms[1].rotation.lerp(Vector3(0.15, 0, 2.45 + sin(_clock * 6.0) * 0.28), wave)
	_trunk.position.y = -absf(sin(_phase * TAU)) * 0.035 * go - duck * 0.34 + sin(_clock * 1.7) * 0.004
	_trunk.rotation = Vector3(-duck * 0.55 - 0.05 * go, 0, sin(_phase * TAU) * 0.025 * go)


static var PARTS := _parts()


static func _parts() -> Dictionary:
	var out := {}
	for who: String in LOOKS:
		for part: String in ["body", "thigh", "shin", "arm"]:
			out["walk_%s_%s" % [who, part]] = _piece.bind(who, part)
	return out


static func _piece(who: String, part: String) -> ArrayMesh:
	var look: Array = LOOKS[who]
	var shirt: Color = look[0]
	var trousers: Color = look[1]
	var k := Kit.new()
	match part:
		"body":
			return Wild._person(shirt, trousers, look[2], look[3], false, false)
		"thigh":
			k.use(Kit.CLOTH, 0.5, 0.0)
			k.tube(PackedVector3Array([Vector3(0, 0.02, 0), Vector3(0, -0.2, -0.005), Vector3(0, -KNEE, 0)]), PackedFloat32Array([0.098, 0.088, 0.072]), trousers, 14)
			k.blob(Vector3(0, -KNEE, 0), Vector3(0.071, 0.071, 0.071), trousers, 2, 14, 9, 0.0)
		"shin":
			k.use(Kit.CLOTH, 0.5, 0.0)
			k.tube(PackedVector3Array([Vector3(0, 0.0, 0), Vector3(0, -0.2, 0.01), Vector3(0, -0.41, 0.005)]), PackedFloat32Array([0.071, 0.067, 0.060]), trousers, 14)
			k.use(Kit.LEATHER, 0.5, 0.0).blob(Vector3(0, 0.055 - HIP + KNEE, -0.055), Vector3(0.065, 0.06, 0.14), Color(0.17, 0.11, 0.07), 2, 14, 8, 0.0)
		"arm":
			var skin := Color(0.66, 0.45, 0.34)
			var line := PackedVector3Array([Vector3.ZERO, Vector3(0.055, -0.24, 0.015), Vector3(0.05, -0.45, -0.05)])
			k.use(Kit.CLOTH, 0.4, 0.0).blob(line[0], Vector3(0.072, 0.072, 0.068), shirt.lightened(0.02), 2, 14, 9, 0.0)
			k.tube(line, PackedFloat32Array([0.062, 0.052, 0.041]), shirt.lightened(0.04), 12)
			k.use(Kit.PLASTER, 0.0, 0.0).blob(line[2] + Vector3(0, -0.065, -0.012), Vector3(0.040, 0.060, 0.034), skin, 4, 12, 8, 0.0)
	return k.mesh()
