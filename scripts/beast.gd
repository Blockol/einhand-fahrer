class_name Beast
extends Node3D
## Ein Vierbeiner mit Gelenken. speed bestimmt Schritt oder Galopp, die Hufe laufen passend zum Weg und rutschen nicht.
## Schaut nach -z, steht auf dem Ursprung.

## Tempo über dem Boden in m/s.
var speed := 0.0
## Liegt erlegt da.
var still := false
## Beinlänge, und ab wann es vom Schritt in den Galopp wechselt.
var long := 0.95
var paces := Vector2(2.4, 5.5)
var _t := randf()
var _clock := randf() * 20.0
var _graze := 0.0
var _turned := 0.0
var _roll := 0.0
var _legs: Array[Node3D] = []
var _shins: Array[Node3D] = []
var _trunk := Node3D.new()
var _skull: Node3D
var _kind := ""

## Wann im Takt ein Huf aufsetzt: vorn links, vorn rechts, hinten links, hinten rechts.
const WALK := [0.25, 0.75, 0.0, 0.5]
const RUN := [0.42, 0.55, 0.0, 0.13]
const KINDS := {
	"boar": {"long": 0.47, "paces": Vector2(1.6, 3.8), "skull": Vector3(0, 0.62, -0.40), "graze": -0.50, "x": 0.12, "front": Vector2(0.47, -0.25), "back": Vector2(0.48, 0.38)},
	"sheep": {"long": 0.56, "paces": Vector2(1.6, 4.0), "skull": Vector3(0, 0.92, -0.44), "graze": -1.15, "x": 0.15, "front": Vector2(0.56, -0.27), "back": Vector2(0.57, 0.34)},
}


static func make(kind: String) -> Beast:
	var b := Beast.new()
	b._kind = kind
	return b


func _ready() -> void:
	add_child(_trunk)
	var d: Dictionary = KINDS[_kind]
	long = d["long"]
	paces = d["paces"]
	_part(_trunk, _kind + "_body")
	_skull = Node3D.new()
	_skull.position = d["skull"]
	_trunk.add_child(_skull)
	_part(_skull, _kind + "_head")
	for i in 4:
		var at: Vector2 = d["front"] if i < 2 else d["back"]
		_leg(Vector3(d["x"] * (1.0 if i % 2 else -1.0), at.x, at.y), Vector3(0, -long * 0.48, 0.0 if i < 2 else 0.03), _kind + ("_arm" if i < 2 else "_thigh"), _kind + "_shin")
	_pose(0.0)


func _part(to: Node3D, id: String) -> void:
	var m := MeshInstance3D.new()
	m.mesh = Kit.baked(id, PARTS[id])
	to.add_child(m)


func _leg(hip: Vector3, knee: Vector3, upper: String, lower: String) -> void:
	var a := Node3D.new()
	a.position = hip
	_trunk.add_child(a)
	_part(a, upper)
	var b := Node3D.new()
	b.position = knee
	a.add_child(b)
	_part(b, lower)
	_legs.append(a)
	_shins.append(b)


func _process(delta: float) -> void:
	_pose(delta)


func _pose(delta: float) -> void:
	if still:
		for i in 4:
			_legs[i].rotation.x = [0.30, 0.12, -0.25, -0.05][i]
			_shins[i].rotation.x = [-0.35, -0.15, 0.25, 0.10][i]
		_trunk.position = Vector3.ZERO
		_trunk.rotation = Vector3.ZERO
		if _skull:
			_skull.rotation = Vector3(-0.15, 0, 0)
		return
	_clock += delta
	# Ein kleines Tier macht kürzere und dafür schnellere Schritte.
	var v := speed / maxf(scale.y, 0.1)
	var run := smoothstep(paces.x, paces.y, v)
	var move := smoothstep(0.05, 0.5, v)
	var reach := lerpf(0.36, 0.74, run)
	var hold := lerpf(0.62, 0.36, run)
	# Solange ein Huf steht, legt der Körper genau dessen Weg zurück.
	_t = fposmod(_t + v * delta * hold / (2.0 * sin(reach) * long), 1.0)
	for i in 4:
		var p := fposmod(_t - lerpf(WALK[i], RUN[i], run), 1.0)
		var a := reach * (1.0 - 2.0 * p / hold)
		var bend := 0.0
		if p > hold:
			var u := (p - hold) / (1.0 - hold)
			a = lerpf(-reach, reach, smoothstep(0.0, 1.0, u))
			bend = sin(PI * pow(u, 0.8)) * lerpf(0.75, 1.5, run)
		if i < 2:
			_legs[i].rotation.x = (a + bend * 0.30) * move + 0.03
			_shins[i].rotation.x = -bend * move
		else:
			_legs[i].rotation.x = (a - bend * 0.12) * move - 0.05
			_shins[i].rotation.x = bend * 0.85 * move + 0.06
	var beat := _t * TAU
	# Im Galopp hebt erst die Vorhand ab, dann streckt sich der Rücken und die Hinterhand folgt.
	_trunk.position.y = (-long * (1.0 - cos(reach * 0.55)) + long * lerpf(0.012 * sin(beat * 2.0), 0.11 * (0.5 - 0.5 * cos(beat - 1.0)), run)) * move
	_trunk.rotation.x = (sin(beat - 0.2) * 0.13 * run + sin(beat * 2.0) * 0.012 * (1.0 - run)) * move + sin(_clock * 1.7) * 0.006 * (1.0 - move)
	# In der Kurve legt es sich hinein.
	if delta > 0.0:
		var rate := clampf(wrapf(rotation.y - _turned, -PI, PI) / delta, -4.0, 4.0)
		_turned = rotation.y
		_roll = lerpf(_roll, clampf(rate * v * 0.018, -0.30, 0.30), 1.0 - exp(-6.0 * delta))
	_trunk.rotation.z = _roll + sin(beat) * 0.03 * move * (1.0 - run)
	if _skull:
		# Stehend frisst es und schaut zwischendurch auf.
		var eats := move < 0.1 and sin(_clock * 0.37) > -0.45
		_graze = move_toward(_graze, 1.0 if eats else 0.0, delta * (1.3 if move < 0.1 else 4.0))
		var g := smoothstep(0.0, 1.0, _graze)
		_skull.rotation.x = float(KINDS[_kind]["graze"]) * g + sin(_clock * 5.5) * 0.06 * g - _trunk.rotation.x * 0.7 + sin(beat * (1.0 if run > 0.5 else 2.0)) * 0.05 * move
		_skull.rotation.y = sin(_clock * 0.8) * 0.30 * (1.0 - move) * (1.0 - g * 0.6)


# --- Formen ---

static var PARTS := {
	"boar_body": _boar, "boar_head": _boar_head, "boar_arm": _limb.bind(0.225, 0.082, 0.040, 0.0, BOAR_LEG), "boar_thigh": _limb.bind(0.225, 0.105, 0.042, 0.03, BOAR_LEG), "boar_shin": _shin_of.bind(0.245, 0.037, 0.024, BOAR_LEG.darkened(0.35)),
	"sheep_body": _sheep, "sheep_head": _sheep_head, "sheep_arm": _limb.bind(0.269, 0.085, 0.040, 0.0, SHEEP_LEG), "sheep_thigh": _limb.bind(0.269, 0.105, 0.042, 0.03, SHEEP_LEG), "sheep_shin": _shin_of.bind(0.291, 0.036, 0.024, SHEEP_LEG.darkened(0.3)),
}
const BOAR_LEG := Color(0.27, 0.20, 0.15)
const SHEEP_LEG := Color(0.13, 0.11, 0.10)
const BRISTLE := Color(0.40, 0.30, 0.22)


static func _limb(down: float, top: float, low: float, back: float, col: Color) -> ArrayMesh:
	var k := Kit.new().use(Kit.CLOTH, 0.1, 0.0)
	k.blob(Vector3(0, 0.0, 0), Vector3(top * 0.85, top * 1.35, top * 1.2), col, 2, 14, 10, 0.03)
	k.tube(PackedVector3Array([Vector3(0, 0.02, 0), Vector3(0, -down * 0.5, back * 0.2), Vector3(0, -down, back)]), PackedFloat32Array([top, lerpf(top, low, 0.62), low]), col, 12)
	return k.mesh()


static func _shin_of(down: float, top: float, low: float, col: Color) -> ArrayMesh:
	var k := Kit.new().use(Kit.CLOTH, 0.1, 0.0)
	k.blob(Vector3.ZERO, Vector3.ONE * top * 1.06, col, 2, 12, 8, 0.0)
	k.tube(PackedVector3Array([Vector3.ZERO, Vector3(0, -down * 0.55, -0.004), Vector3(0, -down + 0.035, -0.008)]), PackedFloat32Array([top, low, low * 1.12]), col, 10)
	k.use(Kit.PLASTER, 0.0, 0.0)
	for x: float in [-1.0, 1.0]:
		k.blob(Vector3(x * low * 0.48, -down + 0.018, -0.022), Vector3(low * 0.62, 0.024, 0.036), Color(0.06, 0.05, 0.045), 1, 10, 7, 0.0)
	return k.mesh()


## Oben dunkler, unten heller.
static func _tone(k: Kit, from := 0) -> void:
	for n in range(from, k.verts.size()):
		var up := k.normals[n].y
		k.colors[n] = Color(k.colors[n].darkened(smoothstep(0.3, 1.0, up) * 0.35).lightened(smoothstep(0.3, 1.0, -up) * 0.10), k.colors[n].a)


## Wildschwein, hohe Schultern, schmales Hinterteil, Borstenkamm.
static func _boar() -> ArrayMesh:
	var k := Kit.new().use(Kit.CLOTH, 0.1, 0.0)
	Crow._loft(k, [[Vector3(0, 0.63, 0.60), 0.02, 0.03], [Vector3(0, 0.62, 0.55), 0.115, 0.14], [Vector3(0, 0.60, 0.38), 0.175, 0.205], [Vector3(0, 0.585, 0.10), 0.195, 0.225], [Vector3(0, 0.62, -0.16), 0.20, 0.265], [Vector3(0, 0.645, -0.32), 0.17, 0.235], [Vector3(0, 0.63, -0.45), 0.12, 0.165], [Vector3(0, 0.62, -0.50), 0.04, 0.06]], BRISTLE, 20, 4)
	_tone(k)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for n in 46:
		var u := n / 45.0
		var z := lerpf(-0.44, 0.44, u)
		var top := 0.60 + lerpf(0.235, 0.205, u) + 0.055 * sin(clampf(1.0 - u * 1.3, 0.0, 1.0) * PI)
		var tall := lerpf(0.085, 0.035, u)
		var x := rng.randf_range(-0.022, 0.022)
		k.tube(PackedVector3Array([Vector3(x, top - 0.04, z), Vector3(x * 1.6, top + tall * 0.5, z + 0.022), Vector3(x * 2.2, top + tall, z + 0.065)]), PackedFloat32Array([0.016, 0.010, 0.001]), BRISTLE.darkened(rng.randf_range(0.45, 0.65)), 5)
	k.tube(PackedVector3Array([Vector3(0, 0.70, 0.56), Vector3(0.02, 0.62, 0.66), Vector3(0.01, 0.48, 0.67)]), PackedFloat32Array([0.018, 0.010, 0.008]), BRISTLE.darkened(0.3), 7)
	k.blob(Vector3(0.01, 0.46, 0.67), Vector3(0.018, 0.05, 0.018), BRISTLE.darkened(0.6), 3, 8, 6, 0.1)
	return k.mesh()


static func _boar_head() -> ArrayMesh:
	var k := Kit.new().use(Kit.CLOTH, 0.1, 0.0)
	Crow._loft(k, [[Vector3(0, 0.0, 0.10), 0.03, 0.05], [Vector3(0, 0.0, 0.05), 0.135, 0.185], [Vector3(0, -0.01, -0.06), 0.135, 0.175], [Vector3(0, -0.055, -0.19), 0.105, 0.130], [Vector3(0, -0.11, -0.32), 0.066, 0.082], [Vector3(0, -0.15, -0.44), 0.050, 0.056], [Vector3(0, -0.155, -0.475), 0.048, 0.052], [Vector3(0, -0.155, -0.48), 0.005, 0.005]], BRISTLE.darkened(0.12), 18, 4)
	_tone(k)
	for x: float in [-1.0, 1.0]:
		# Spitze, abstehende Ohren mit hellerer Innenseite
		k.tube(PackedVector3Array([Vector3(x * 0.085, 0.10, -0.03), Vector3(x * 0.125, 0.18, -0.025), Vector3(x * 0.150, 0.255, -0.05)]), PackedFloat32Array([0.046, 0.034, 0.003]), BRISTLE.darkened(0.35), 9)
		k.blob(Vector3(x * 0.118, 0.155, -0.055), Vector3(0.018, 0.045, 0.012), Color(0.42, 0.28, 0.23), 2, 8, 6, 0.0)
	k.use(Kit.PLASTER, 0.0, 0.0)
	k.cyl(Vector3(0, -0.155, -0.484), 0.050, 0.047, 0.016, 18, Color(0.34, 0.22, 0.20), Vector3(PI / 2, 0, 0))
	for x: float in [-1.0, 1.0]:
		k.blob(Vector3(x * 0.018, -0.155, -0.492), Vector3(0.010, 0.013, 0.005), Color(0.07, 0.04, 0.04), 1, 8, 6, 0.0)
		k.blob(Vector3(x * 0.094, 0.005, -0.195), Vector3(0.013, 0.014, 0.015), Color(0.03, 0.02, 0.02), 1, 10, 7, 0.0)
		k.tube(PackedVector3Array([Vector3(x * 0.045, -0.185, -0.36), Vector3(x * 0.078, -0.175, -0.385), Vector3(x * 0.088, -0.125, -0.385), Vector3(x * 0.078, -0.085, -0.37)]), PackedFloat32Array([0.011, 0.012, 0.009, 0.001]), Color(0.88, 0.83, 0.68), 8)
	return k.mesh()


static func _sheep() -> ArrayMesh:
	var k := Kit.new().use(Kit.CLOTH, 0.0, 0.0)
	var wool := Color(0.86, 0.83, 0.75)
	k.blob(Vector3(0, 0.76, 0.05), Vector3(0.28, 0.27, 0.47), wool, 3, 20, 14, 0.08)
	# Locken in versetzten Reihen rundherum
	for row in 8:
		var z := -0.38 + row * 0.12
		var fat := sqrt(maxf(1.0 - pow((z - 0.05) / 0.56, 2.0), 0.05))
		for n in 11:
			var a := TAU * (n + 0.5 * (row % 2)) / 11.0
			k.blob(Vector3(cos(a) * 0.27 * fat, 0.76 + sin(a) * 0.255 * fat, z), Vector3(0.088, 0.080, 0.082), wool.darkened(0.02 * ((n * 3 + row) % 4)), n + row * 11, 9, 6, 0.18)
	_tone(k)
	k.tube(PackedVector3Array([Vector3(0, 0.86, 0.52), Vector3(0, 0.78, 0.60), Vector3(0, 0.66, 0.61)]), PackedFloat32Array([0.05, 0.055, 0.035]), wool.darkened(0.06), 10)
	return k.mesh()


static func _sheep_head() -> ArrayMesh:
	var k := Kit.new().use(Kit.CLOTH, 0.0, 0.0)
	var wool := Color(0.86, 0.83, 0.75)
	k.blob(Vector3(0, 0.0, 0.0), Vector3(0.145, 0.165, 0.15), wool, 8, 16, 11, 0.12)
	for n in 7:
		k.blob(Vector3(sin(n * 2.4) * 0.06, 0.115 + cos(n * 1.7) * 0.02, -0.07 + cos(n * 2.4) * 0.05), Vector3(0.055, 0.045, 0.055), wool.darkened(0.02 * (n % 3)), n + 90, 9, 6, 0.18)
	k.use(Kit.PLASTER, 0.0, 0.0)
	Crow._loft(k, [[Vector3(0, 0.03, -0.06), 0.06, 0.06], [Vector3(0, 0.03, -0.11), 0.082, 0.095], [Vector3(0, 0.0, -0.20), 0.070, 0.082], [Vector3(0, -0.045, -0.30), 0.048, 0.056], [Vector3(0, -0.07, -0.355), 0.036, 0.040], [Vector3(0, -0.075, -0.37), 0.004, 0.004]], SHEEP_LEG, 16, 4)
	for x: float in [-1.0, 1.0]:
		k.tube(PackedVector3Array([Vector3(x * 0.07, 0.06, -0.10), Vector3(x * 0.14, 0.055, -0.10), Vector3(x * 0.205, 0.015, -0.11)]), PackedFloat32Array([0.018, 0.028, 0.004]), SHEEP_LEG.lightened(0.06), 9)
		k.blob(Vector3(x * 0.069, 0.035, -0.185), Vector3(0.013, 0.016, 0.017), Color(0.82, 0.66, 0.26), 1, 10, 7, 0.0)
		k.blob(Vector3(x * 0.078, 0.035, -0.188), Vector3(0.007, 0.006, 0.011), Color(0.02, 0.02, 0.02), 1, 8, 6, 0.0)
		k.blob(Vector3(x * 0.015, -0.06, -0.358), Vector3(0.006, 0.005, 0.007), Color(0.03, 0.02, 0.02), 1, 8, 5, 0.0)
	return k.mesh()
