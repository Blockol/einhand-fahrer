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

const BLACK := Color(0.085, 0.085, 0.10)
const SHINE := Color(0.13, 0.15, 0.21)

var _folds: Array[MeshInstance3D] = []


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
		var fold := MeshInstance3D.new()
		fold.mesh = Kit.baked("crow_fold", _fold)
		fold.scale.x = sgn
		add_child(fold)
		_folds.append(fold)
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
		# Sitzt sie, liegt der gefaltete Flügel an. Erst beim Auffliegen klappt der große auf.
		_folds[i].visible = flap < 0.25
		_wings[i].visible = flap >= 0.25
		# Angelegt liegen die Flügel nach hinten am Körper, im Flug schlagen sie auf und ab.
		_wings[i].rotation = Vector3(0, lerpf(-1.25, 0.0, flap) * sgn, lerpf(-0.75, 0.25 + beat * 0.85, flap) * sgn)
		_tips[i].rotation = Vector3(0, lerpf(-0.25, 0.0, flap), lerpf(0.0, -0.25 + sin(_t - 0.9) * 0.55, flap))
	_head.rotation = Vector3(sin(_t * 0.7) * 0.25 * (1.0 - flap * 0.6), sin(_t * 0.43) * 0.7 * (1.0 - flap * 0.5), 0)


## Weicher Körper aus Ringen [Mitte, halbe Breite, halbe Höhe], dazwischen gerundet.
static func _loft(k: Kit, rings: Array, col: Color, sides := 22, fine := 5) -> void:
	var grid: Array[Vector3] = []
	var mids: Array[Vector3] = []
	var n := (rings.size() - 1) * fine + 1
	for q in n:
		var i := mini(q / fine, rings.size() - 2)
		var f := q / float(fine) - i
		var r: Array = []
		for part in 3:
			var p0: Variant = rings[maxi(i - 1, 0)][part]
			var p1: Variant = rings[i][part]
			var p2: Variant = rings[i + 1][part]
			var p3: Variant = rings[mini(i + 2, rings.size() - 1)][part]
			r.append(p1.cubic_interpolate(p2, p0, p3, f) if part == 0 else maxf(cubic_interpolate(p1, p2, p0, p3, f), 0.0005))
		mids.append(r[0])
		for x in sides:
			var a := TAU * x / sides
			grid.append(r[0] + Vector3(cos(a) * r[1], sin(a) * r[2], 0))
	var nor: Array[Vector3] = []
	for y in n:
		for x in sides:
			var dx := grid[y * sides + (x + 1) % sides] - grid[y * sides + (x + sides - 1) % sides]
			var dy := grid[mini(y + 1, n - 1) * sides + x] - grid[maxi(y - 1, 0) * sides + x]
			var g := dx.cross(dy).normalized()
			nor.append(g * signf(g.dot(grid[y * sides + x] - mids[y])))
	for y in n - 1:
		for x in sides:
			var a := y * sides + x
			var b := y * sides + (x + 1) % sides
			k._soft(grid[a], grid[b], grid[b + sides], nor[a], nor[b], nor[b + sides], col)
			k._soft(grid[a], grid[b + sides], grid[a + sides], nor[a], nor[b + sides], nor[a + sides], col)


## Eine Feder: schmal am Kiel, rund am Ende, quer gewölbt, von beiden Seiten sichtbar.
static func _feather(k: Kit, base: Vector3, along: Vector3, up: Vector3, long: float, wide: float, col: Color, bend := 0.0, back := false) -> void:
	along = along.normalized()
	var side := along.cross(up).normalized()
	up = side.cross(along).normalized()
	var shape := [0.35, 0.85, 1.0, 0.98, 0.78, 0.0]
	var last := []
	for q in shape.size():
		var t: float = [0.0, 0.22, 0.48, 0.72, 0.90, 1.0][q]
		var mid := base + along * long * t - up * bend * t * t * long
		var w: float = shape[q] * wide * 0.5
		var now := [mid - side * w - up * w * 0.28, mid, mid + side * w - up * w * 0.28]
		if q > 0:
			for h in 2:
				var tone := col if h == 0 else col.lightened(0.05)
				var n0 := (up + side * (-0.45 if h == 0 else 0.0)).normalized()
				var n1 := (up + side * (0.0 if h == 0 else 0.45)).normalized()
				k._soft(last[h], last[h + 1], now[h + 1], n0, n1, n1, tone)
				k._soft(last[h], now[h + 1], now[h], n0, n1, n0, tone)
				if back:
					k._soft(last[h], last[h + 1], now[h + 1], -n0, -n1, -n1, tone.darkened(0.25))
					k._soft(last[h], now[h + 1], now[h], -n0, -n1, -n0, tone.darkened(0.25))
		last = now


## Schuppig übereinanderliegendes Gefieder auf einem Körper aus Ringen.
static func _plumage(k: Kit, rings: Array, from: int, till: int, around: int, long: float, wide: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = around * 31 + rings.size()
	# Von hinten nach vorn, damit die vorderen Federn oben liegen.
	for row in range(till, from - 1, -1):
		var f := row / 3.0
		var i := mini(int(f), rings.size() - 2)
		f -= i
		var c: Vector3 = rings[i][0].lerp(rings[i + 1][0], f)
		var rx := lerpf(rings[i][1], rings[i + 1][1], f)
		var ry := lerpf(rings[i][2], rings[i + 1][2], f)
		var flow: Vector3 = (rings[i + 1][0] - rings[i][0]).normalized()
		for n in around:
			var a := TAU * (n + 0.5 * (row % 2) + rng.randf_range(-0.15, 0.15)) / around
			var out := Vector3(cos(a) * ry, sin(a) * rx, 0).normalized()
			var at := c + Vector3(cos(a) * rx, sin(a) * ry, 0) * 1.01
			var shrink: float = (lerpf(rings[i + 1][1], rings[i][1], 0.0) - rings[i][1]) / maxf(rings[i][0].distance_to(rings[i + 1][0]), 0.001)
			var along := (flow + out * (shrink + 0.10)).normalized()
			_feather(k, at, along, out, long * rng.randf_range(0.85, 1.2), wide, BLACK.lerp(SHINE, rng.randf() * (0.9 if out.y > 0.0 else 0.4)), 0.12)


static func _body() -> ArrayMesh:
	var k := Kit.new().use(Kit.PLASTER, 0.0, 0.0)
	var rings := [[Vector3(0, 0.098, -0.138), 0.020, 0.022], [Vector3(0, 0.088, -0.112), 0.032, 0.035], [Vector3(0, 0.068, -0.076), 0.046, 0.049], [Vector3(0, 0.046, -0.030), 0.058, 0.057],
		[Vector3(0, 0.032, 0.025), 0.057, 0.053], [Vector3(0, 0.026, 0.075), 0.043, 0.038], [Vector3(0, 0.024, 0.115), 0.026, 0.020], [Vector3(0, 0.022, 0.150), 0.011, 0.007]]
	_loft(k, rings, BLACK)
	# Schwanz: gestaffelte Fächerfedern
	for n in [0, 8, 1, 7, 2, 6, 3, 5, 4]:
		var a: float = (n - 4) * 0.085
		_feather(k, Vector3((n - 4) * 0.0035, 0.024 + (4 - absi(n - 4)) * 0.0012, 0.115), Vector3(sin(a), -0.10, cos(a)), Vector3.UP, 0.165 - absf(a) * 0.06, 0.030, SHINE if n % 2 else BLACK, 0.05, true)
	_plumage(k, rings, 2, 18, 13, 0.040, 0.024)
	var horn := Color(0.075, 0.07, 0.07)
	for x: float in [-0.026, 0.026]:
		# Befiederter Schenkel, dünner Lauf, Zehen mit Krallen
		var hip := Vector3(x, 0.000, 0.018)
		var heel := Vector3(x, -0.050, 0.022)
		var foot := Vector3(x, -0.103, 0.004)
		k.tube(PackedVector3Array([hip, hip.lerp(heel, 0.55), heel]), PackedFloat32Array([0.021, 0.014, 0.006]), BLACK, 12)
		k.tube(PackedVector3Array([heel, heel.lerp(foot, 0.5), foot]), PackedFloat32Array([0.0048, 0.0038, 0.0045]), horn, 8)
		for a: float in [-0.5, 0.0, 0.5, PI]:
			var d := Vector3(sin(a), 0, -cos(a))
			var long := 0.036 if a < 3.0 else 0.024
			k.tube(PackedVector3Array([foot, foot + d * long * 0.5 + Vector3.UP * 0.003, foot + d * long, foot + d * (long + 0.010) - Vector3.UP * 0.004]), PackedFloat32Array([0.0042, 0.0036, 0.0028, 0.0006]), horn, 7)
	return k.mesh()


static func _skull() -> ArrayMesh:
	var k := Kit.new().use(Kit.PLASTER, 0.0, 0.0)
	var rings := [[Vector3(0, -0.004, 0.034), 0.027, 0.030], [Vector3(0, 0.014, 0.012), 0.034, 0.036], [Vector3(0, 0.026, -0.010), 0.0345, 0.035], [Vector3(0, 0.028, -0.032), 0.028, 0.028], [Vector3(0, 0.022, -0.050), 0.016, 0.017], [Vector3(0, 0.018, -0.060), 0.009, 0.010]]
	_loft(k, rings, BLACK)
	var back := rings.duplicate()
	back.reverse()
	_plumage(k, back, 3, 13, 13, 0.024, 0.014)
	# Kräftiger, vorn gebogener Schnabel aus Ober- und Unterteil
	var horn := Color(0.075, 0.072, 0.078)
	_loft(k, [[Vector3(0, 0.023, -0.044), 0.0135, 0.0125], [Vector3(0, 0.022, -0.066), 0.0115, 0.0120], [Vector3(0, 0.017, -0.090), 0.0080, 0.0095], [Vector3(0, 0.008, -0.108), 0.0040, 0.0055], [Vector3(0, -0.001, -0.117), 0.0008, 0.0012]], horn, 16)
	_loft(k, [[Vector3(0, 0.010, -0.044), 0.0110, 0.0065], [Vector3(0, 0.008, -0.068), 0.0085, 0.0052], [Vector3(0, 0.004, -0.092), 0.0050, 0.0036], [Vector3(0, 0.001, -0.106), 0.0010, 0.0010]], horn.darkened(0.2), 14)
	# Borsten über der Schnabelwurzel
	for n in 9:
		var a := (n - 4) * 0.32
		_feather(k, Vector3(sin(a) * 0.012, 0.024 + cos(a) * 0.010, -0.046), Vector3(sin(a) * 0.18, 0.05, -1.0), Vector3(sin(a), cos(a), 0), 0.026, 0.006, BLACK, 0.15)
	for x: float in [-1.0, 1.0]:
		k.blob(Vector3(x * 0.0265, 0.0345, -0.0300), Vector3(0.0050, 0.0068, 0.0068), Color(0.05, 0.035, 0.03), 1, 16, 12, 0.0)
		k.blob(Vector3(x * 0.0312, 0.0368, -0.0322), Vector3(0.0010, 0.0015, 0.0015), Color(0.95, 0.96, 1.0), 1, 8, 6, 0.0)
	return k.mesh()


## Gefalteter Flügel an der rechten Körperseite.
static func _fold() -> ArrayMesh:
	var k := Kit.new().use(Kit.PLASTER, 0.0, 0.0)
	_loft(k, [[Vector3(0.034, 0.062, -0.082), 0.008, 0.012], [Vector3(0.045, 0.058, -0.060), 0.017, 0.028], [Vector3(0.049, 0.050, -0.015), 0.017, 0.034], [Vector3(0.044, 0.040, 0.040), 0.014, 0.028], [Vector3(0.032, 0.032, 0.090), 0.008, 0.016], [Vector3(0.022, 0.028, 0.130), 0.002, 0.004]], BLACK, 18)
	var out := Vector3(1.0, 0.30, 0.0)
	# Lange Handschwingen bis über den Schwanzansatz, darüber drei Lagen Deckfedern
	for n in 7:
		_feather(k, Vector3(0.050 - n * 0.0015, 0.020 + n * 0.0075, 0.030 - n * 0.004), Vector3(-0.20, 0.02 - n * 0.022, 1.0), out, 0.165 - n * 0.010, 0.021, SHINE if n % 2 else BLACK, 0.02, true)
	for row in 3:
		for n in 7:
			var y := 0.024 + n * 0.0098
			var bulge := 1.0 - pow((n - 3.0) / 4.4, 2.0)
			_feather(k, Vector3(0.046 + bulge * 0.020 - row * 0.0005, y, 0.020 - row * 0.034 - absf(n - 3.0) * 0.003), Vector3(-0.10, -0.06, 1.0), Vector3(1.0, (n - 3) * 0.16, 0), 0.064 - row * 0.010, 0.019, BLACK.lerp(SHINE, fposmod(n * 0.37 + row * 0.51, 1.0)), 0.08)
	return k.mesh()


## Flügelstück entlang +X: vorn der Arm, dahinter Schwungfedern und Deckfedern. Außen spreizen sich die Finger.
static func _wing(outer: bool) -> ArrayMesh:
	var k := Kit.new().use(Kit.PLASTER, 0.0, 0.0)
	var long := 0.15 if outer else 0.17
	k.tube(PackedVector3Array([Vector3(-0.01, 0, -0.012), Vector3(long * 0.5, 0.002, -0.026), Vector3(long, 0, -0.018 if outer else -0.024)]), PackedFloat32Array([0.013, 0.011, 0.004 if outer else 0.009]), BLACK, 12)
	var count := 9 if outer else 8
	for n in count:
		var f := (n + 0.3) / count
		var a := lerpf(0.10, 1.35, pow(f, 1.25)) if outer else 0.06 * f
		var len := lerpf(0.150, 0.195, sin(f * PI * 0.75)) if outer else lerpf(0.125, 0.150, f)
		_feather(k, Vector3(long * (f * 0.92), -0.002 - n * 0.0005, -0.016), Vector3(sin(a), 0, cos(a)), Vector3.UP, len, 0.022 if outer else 0.030, SHINE if n % 2 else BLACK, 0.10, true)
	for row in 2:
		for n in count + 1:
			var f := (n + 0.2 * row) / count
			var a := lerpf(0.10, 1.20, pow(minf(f, 1.0), 1.25)) if outer else 0.05
			_feather(k, Vector3(long * f * 0.92, 0.004 + row * 0.003, -0.022 - row * 0.004), Vector3(sin(a), 0, cos(a)), Vector3.UP, 0.078 - row * 0.028, 0.026, BLACK.lerp(SHINE, fposmod(n * 0.43 + row * 0.3, 1.0)), 0.10)
			_feather(k, Vector3(long * f * 0.92, -0.006 - row * 0.003, -0.022), Vector3(sin(a), 0, cos(a)), Vector3.DOWN, 0.062 - row * 0.02, 0.026, BLACK.darkened(0.1), 0.10)
	return k.mesh()
