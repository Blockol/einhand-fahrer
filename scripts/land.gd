class_name Land
extends RefCounted
## Form eines offenen Gebiets: Es liegt hinter einem Hügelrücken neben der Straße, mit eigenen Höhen und Tiefen.
## Jedes Gebiet würfelt seine Landform, Zufahrten, Pfade und seinen Bewuchs aus dem Startwert, damit keins aussieht wie das andere.
## Orte sind x (Meter ab Beginn) und l (Meter neben der Straßenmitte, immer positiv).

const LONG := Track.OPEN_LEN * Track.STEP
const WIDE := Track.OPEN_WIDE
## Ab hier beginnt das eigentliche Gebiet, davor liegt der Rücken.
const INNER := 52.0
const FORMS := ["Tal", "Kuppe", "Kessel", "Rücken", "Hang", "Buckel"]

static var _known := {}

var form := 0
var side := 1.0
## Fertige Aufstellung aus Wild.plan, damit sie nicht für jedes Streckenstück neu gerechnet wird.
var plan := {}
## Zufahrten: [x an der Straße, Schräge]
var gates: Array[Vector2] = []
## Pfade als Punktfolgen, und je 8 m Länge die Stücke in der Nähe.
var paths: Array[PackedVector2Array] = []
var _bins: Array = []
## Hügel und Mulden: Mitte x, Mitte l, Höhe, Halbmesser längs und quer
var _bumps: Array[PackedFloat32Array] = []
var _noise := FastNoiseLite.new()
var _rough := 5.0
var _base := 0.0
var _tilt := 0.0
var _belt := 6.0
var _belt_at := 30.0
var _phase := 0.0


static func of(p: Dictionary) -> Land:
	var key := hash([p["seed"], p["i"], p["side"]])
	if not _known.has(key):
		if _known.size() > 8:
			_known.erase(_known.keys()[0])
		_known[key] = Land.new()
		_known[key]._roll(key, p["side"])
	return _known[key]


func _roll(luck: int, sgn: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = luck
	side = sgn
	form = rng.randi() % FORMS.size()
	_noise.seed = rng.randi() & 0xffff
	# Ohne feine Oktaven: Keine Welle ist kürzer als etwa dreißig Meter, sonst gäbe es auf dem groben Netz harte Knicke.
	_noise.frequency = 0.012
	_noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	_rough = rng.randf_range(3.5, 6.5)
	_belt = rng.randf_range(4.5, 7.5)
	_belt_at = rng.randf_range(27.0, 32.0)
	_phase = rng.randf() * TAU
	var mid := Vector2(rng.randf_range(120.0, 200.0), rng.randf_range(88.0, 102.0))
	match FORMS[form]:
		"Tal":
			# Eine lange Rinne, die Hänge steigen zu beiden Seiten an.
			_base = 2.0
			for n in 4:
				_bumps.append(PackedFloat32Array([30.0 + n * 86.0, mid.y + rng.randf_range(-14.0, 14.0), -rng.randf_range(8.0, 11.0), 40.0, 21.0]))
		"Kuppe":
			_base = -3.0
			_bumps.append(PackedFloat32Array([mid.x, mid.y, rng.randf_range(12.0, 16.0), rng.randf_range(30.0, 46.0), 25.0]))
		"Kessel":
			_base = 2.5
			_bumps.append(PackedFloat32Array([mid.x, mid.y, -rng.randf_range(12.0, 15.0), rng.randf_range(38.0, 55.0), 25.0]))
		"Rücken":
			# Mehrere Rücken quer, dazwischen Senken.
			for n in 3:
				var at := 62.0 + n * 92.0 + rng.randf_range(-14.0, 14.0)
				_bumps.append(PackedFloat32Array([at, rng.randf_range(80.0, 115.0), rng.randf_range(8.0, 12.0), 18.0, 34.0]))
				_bumps.append(PackedFloat32Array([at + 46.0, rng.randf_range(75.0, 115.0), -rng.randf_range(4.0, 7.0), 18.0, 30.0]))
		"Hang":
			_tilt = rng.randf_range(0.14, 0.22) * (1.0 if rng.randf() < 0.6 else -1.0)
			for n in 3:
				_bumps.append(PackedFloat32Array([rng.randf_range(40.0, 280.0), rng.randf_range(70.0, 120.0), rng.randf_range(-7.0, 7.0), 24.0, 20.0]))
		"Buckel":
			for n in 8:
				_bumps.append(PackedFloat32Array([30.0 + n * 37.0, rng.randf_range(66.0, 126.0), rng.randf_range(5.0, 8.5) * (1.0 if n % 2 else -1.0), rng.randf_range(15.0, 22.0), rng.randf_range(15.0, 22.0)]))
	gates = [Vector2(rng.randf_range(40.0, 100.0), rng.randf_range(0.3, 0.9)), Vector2(rng.randf_range(215.0, 275.0), -rng.randf_range(0.3, 0.9))]
	# Ein Pfad windet sich von einer Zufahrt zur anderen, Abzweige verlieren sich im Wald.
	var main: Array[Vector2] = [Vector2(_gate(0, 6.0), 6.0), Vector2(_gate(0, 28.0), 28.0), Vector2(_gate(0, 50.0), 50.0)]
	var steps := rng.randi_range(3, 5)
	var from := main[2].x
	var to := _gate(1, 50.0)
	for n in steps:
		main.append(Vector2(lerpf(from, to, (n + 1.0) / (steps + 1.0)) + rng.randf_range(-10.0, 10.0), rng.randf_range(62.0, 128.0)))
	main.append_array([Vector2(to, 50.0), Vector2(_gate(1, 28.0), 28.0), Vector2(_gate(1, 6.0), 6.0)] as Array[Vector2])
	_lay(main)
	for n in rng.randi_range(1, 3):
		var a := main[rng.randi_range(3, 2 + steps)]
		var b := Vector2(rng.randf_range(20.0, LONG - 20.0), rng.randf_range(60.0, 130.0))
		_lay([a, a.lerp(b, 0.5) + Vector2(rng.randf_range(-14.0, 14.0), rng.randf_range(-10.0, 10.0)), b] as Array[Vector2])


## Wo die Zufahrt n in diesem Abstand zur Straße liegt.
func _gate(n: int, l: float) -> float:
	return gates[n].x + gates[n].y * (l - 6.0)


func _lay(points: Array[Vector2]) -> void:
	if _bins.is_empty():
		for n in int(LONG / 8.0) + 1:
			_bins.append([])
	var line := PackedVector2Array()
	for n in points.size() - 1:
		var a := points[maxi(n - 1, 0)]
		var d := points[mini(n + 2, points.size() - 1)]
		for k in 5:
			line.append(points[n].cubic_interpolate(points[n + 1], a, d, k / 5.0))
	line.append(points[-1])
	paths.append(line)
	for n in line.size() - 1:
		var low := minf(line[n].x, line[n + 1].x) - 12.0
		var high := maxf(line[n].x, line[n + 1].x) + 12.0
		for b in range(maxi(int(low / 8.0), 0), mini(int(high / 8.0), _bins.size() - 1) + 1):
			_bins[b].append([line[n], line[n + 1]])


## Abstand zum nächsten Pfad, höchstens 12.
func near(x: float, l: float) -> float:
	var best := 12.0
	var at := Vector2(x, l)
	for q: Array in _bins[clampi(int(x / 8.0), 0, _bins.size() - 1)]:
		best = minf(best, at.distance_to(Geometry2D.get_closest_point_to_segment(at, q[0], q[1])))
	return best


## Wie deutlich man den Pfad sieht, 0 bis 1. Drinnen verliert er sich immer wieder.
func worn(x: float, l: float) -> float:
	var d := near(x, l)
	if d > 6.0:
		return 0.0
	var fade := smoothstep(0.0, 0.45, _noise.get_noise_2d(x * 2.2 + 900.0, l * 2.2)) * smoothstep(40.0, 60.0, l)
	return (1.0 - smoothstep(1.0, 5.5, d)) * (0.95 - fade * 0.75)


func height(x: float, l: float) -> float:
	# An beiden Enden läuft alles sanft auf die normale Umgebung zu.
	var ends := smoothstep(0.0, 34.0, x) * smoothstep(0.0, 34.0, LONG - x)
	var h := _base + _tilt * (l - 95.0) + _noise.get_noise_2d(x * 1.1, l * 1.1) * _rough + _noise.get_noise_2d(x * 2.3 + 400.0, l * 2.3) * 0.9
	for b in _bumps:
		var u := (x - b[0]) / b[3]
		var v := (l - b[1]) / b[4]
		h += b[2] * exp(-0.5 * (u * u + v * v))
	h *= smoothstep(24.0, 62.0, l) * lerpf(0.35, 1.0, ends)
	# Der Rücken zur Straße hin, an den Zufahrten eingeschnitten.
	var r := (l - _belt_at) / 9.5
	var open := minf(absf(x - _gate(0, l)), absf(x - _gate(1, l)))
	h += _belt * exp(-r * r) * (0.75 + 0.25 * sin(x * 0.05 + _phase)) * smoothstep(3.0, 17.0, open)
	# Außen schließt ein Hang das Gebiet ab.
	return h * smoothstep(8.5, 22.0, l) + smoothstep(WIDE - 2.0, WIDE + 24.0, l) * 18.0
