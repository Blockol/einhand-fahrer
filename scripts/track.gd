class_name Track
extends Node3D
## Endlose, zufällig erzeugte Straße. Alle Positionen laufen über den Punktindex (alle STEP Meter).
## main ist die befahrene Strecke, alt der zweite Ast hinter einer Weggabelung.

const STEP := 4.0
const ROWS := 20
const EDGE := 8.5
const VIEW := 130
const KINDS := [["cactus", "cactus", "bush", "bush", "rock", "dead", "scrub"], ["rock", "rock", "bush", "dead", "scrub"], ["fir_snow", "fir_snow", "sap_snow", "fir_snow", "rock", "dead"], ["fir", "fir", "fir", "fir2", "fir2", "sap", "sap", "pine", "leaf", "gold", "fern", "fern", "bush", "log", "rock"]]
const PROPS := ["cactus", "bush", "scrub", "rock", "fir", "fir2", "sap", "pine", "leaf", "gold", "fern", "fir_snow", "sap_snow", "dead", "log", "grass", "straw", "pole"]
## Bildkarten: Ausschnitt im Atlas (Pixel), Höhe in Metern, Farbe, Schnee, Biegsamkeit, Anzahl Karten.
const CARDS := {
	"fir": [[Rect2(0, 0, 352, 1024), Rect2(352, 0, 352, 1024)], 16.5, Color(0.62, 0.74, 0.66), 0.0, 0.25],
	"fir2": [[Rect2(352, 0, 352, 1024), Rect2(0, 0, 352, 1024)], 20.0, Color(0.50, 0.64, 0.60), 0.0, 0.25],
	"pine": [[Rect2(704, 0, 420, 1024)], 18.5, Color(0.95, 1.05, 0.85), 0.0, 0.2],
	"sap": [[Rect2(1124, 0, 440, 740), Rect2(1564, 0, 400, 740)], 7.5, Color(0.72, 0.85, 0.66), 0.0, 0.35],
	"leaf": [[Rect2(0, 1024, 460, 720), Rect2(460, 1024, 640, 720)], 8.0, Color(0.74, 0.76, 0.50), 0.0, 0.5],
	"gold": [[Rect2(0, 1024, 460, 720), Rect2(460, 1024, 640, 720)], 7.0, Color(2.0, 1.05, 0.40), 0.0, 0.5],
	"fir_snow": [[Rect2(0, 0, 352, 1024), Rect2(352, 0, 352, 1024)], 15.0, Color(0.50, 0.60, 0.64), 0.5, 0.15],
	"sap_snow": [[Rect2(1124, 0, 440, 740), Rect2(1564, 0, 400, 740)], 7.0, Color(0.52, 0.62, 0.65), 0.55, 0.2],
	"bush": [[Rect2(1124, 740, 420, 420), Rect2(1564, 740, 460, 420)], 1.5, Color(0.80, 0.78, 0.55), 0.0, 0.8],
	"scrub": [[Rect2(1124, 1370, 400, 420)], 1.8, Color(0.85, 0.78, 0.55), 0.0, 0.6],
	"fern": [[Rect2(1124, 1170, 440, 190), Rect2(1564, 1170, 440, 190)], 0.75, Color(0.75, 0.85, 0.6), 0.0, 0.5],
}
const FORK_LEN := 90
const LOT := 26
const LOT_EDGE := 36.0

const RAIL_WAVE: Array[float] = [0.0, 0.06, 0.05, 0.0, 0.05, 0.06, 0.0]

enum Biome { DESERT, CANYON, SNOW, FOREST }
const NAMES := ["WÜSTE", "CANYON", "SCHNEE", "WALD"]
const GROUND := [Color(0.66, 0.51, 0.34), Color(0.50, 0.25, 0.17), Color(0.78, 0.84, 0.89), Color(0.22, 0.29, 0.15)]
## Hügelhöhe links und rechts der Straße. Negativ bedeutet Abgrund.
const HILLS := [Vector2(16, 16), Vector2(46, -45), Vector2(38, 30), Vector2(17, 15)]
## Steigung je Gebiet. Nur im Schnee geht es richtig bergauf und bergab.
const GRADES := [0.008, 0.012, 0.075, 0.02]

class Path:
	var pos := PackedVector3Array()
	var head := PackedFloat32Array()
	var biome := PackedInt32Array()
	var color := PackedColorArray()
	var zone := PackedColorArray()        # Anteil der vier Gebiete für den Boden
	var hills := PackedVector2Array()
	var edge := PackedFloat32Array()      # rechter Fahrbahnrand
	var gap := PackedByteArray()          # Leitplanke rechts fehlt
	var inner := PackedFloat32Array()     # Abstand zur Gabelachse, mit Vorzeichen der Seite, 0 = frei
	var curve := PackedFloat32Array()

	func copy() -> Path:
		var p := Path.new()
		for key: String in ["pos", "head", "biome", "color", "zone", "hills", "edge", "gap", "inner", "curve"]:
			p.set(key, get(key).duplicate())
		return p

var main := Path.new()
var alt: Path
var fork_at := -1
var hazards: Array[Dictionary] = []
var stations: Array[Dictionary] = []
var obstacles: Array[Dictionary] = []
var swaps: Array = []

var _rng := RandomNumberGenerator.new()
var _noise := FastNoiseLite.new()
var _chunks := {}
var _alt_chunks := {}
var _state := {}
var _alt_state := {}
var _next_station := 170
var _next_fork := 330
var _next_hazard := 90
var _lot_until := -1
var _fork_free := -1
static var _mats := {}
var _moved := Vector3.ZERO
var _prop_cache := {}


func setup(seed_value: int) -> void:
	_rng.seed = seed_value
	_noise.seed = seed_value
	_noise.frequency = 0.012
	_noise.fractal_octaves = 3
	_state = {"curve": 0.0, "target": 0.0, "left": 40, "grade": 0.0, "tgrade": 0.0, "gleft": 60, "biome": Biome.DESERT, "bleft": 230, "pos": Vector3.ZERO, "head": 0.0}
	while main.pos.size() < 160:
		_grow()


static func material(id: String) -> ShaderMaterial:
	if not _mats.has(id):
		var values := {}
		match id:
			"road":
				values = {"road": load("res://art/road.webp"), "ground": _ground_layers()}
			"ground":
				values = {"ground": _ground_layers()}
			"plants":
				values = {"atlas": load("res://art/plants.webp")}
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/%s.gdshader" % id)
		for key: String in values:
			m.set_shader_parameter(key, values[key])
		_mats[id] = m
	return _mats[id]


static var _layers: Texture2DArray


static func _ground_layers() -> Texture2DArray:
	if _layers == null:
		_layers = Kit.layers("res://art/ground.webp", 7)
	return _layers


# --- Strecke erzeugen ---

func _grow() -> void:
	var i := main.pos.size()
	if alt != null and i < fork_at + FORK_LEN:
		_grow_fork(i)
		return
	if i > _fork_free and i >= _next_fork and i > _lot_until + 10:
		_start_fork(i)
		return
	var lot := i <= _lot_until
	if not lot and i >= _next_station and i > _fork_free and i + LOT + 20 < _next_fork:
		_lot_until = i + LOT + 8
		_next_station = i + _rng.randi_range(230, 340)
		lot = true
		stations.append({"i": i + 8 + LOT / 2, "built": false})
	_advance(main, _state, lot)
	if lot:
		var t := i - (_lot_until - LOT)
		main.edge[i] = lerpf(EDGE, LOT_EDGE, clampf(minf(t, _lot_until - i) / 3.0, 0.0, 1.0)) if t > 0 else EDGE
	elif i >= _next_hazard:
		_add_hazard(i)


func _advance(p: Path, s: Dictionary, straight := false) -> void:
	s["left"] -= 1
	if s["left"] <= 0:
		s["left"] = _rng.randi_range(12, 45)
		var k := _rng.randf_range(1.0 / 420.0, 1.0 / 115.0) * (1.0 if _rng.randf() < 0.5 else -1.0)
		if _rng.randf() < 0.22:
			k = 0.0
		# Nie so weit drehen, dass die Straße sich selbst kreuzt.
		if absf(s["head"]) > 0.7:
			k = -signf(s["head"]) * absf(k)
		s["target"] = k
	if absf(s["head"]) > 1.15 and signf(s["target"]) == signf(s["head"]):
		s["target"] = -s["target"]
	s["curve"] = 0.0 if straight else move_toward(s["curve"], s["target"], 0.0007)
	# Lange, gleichmäßige Steigungen statt vieler kleiner Hügel, dazwischen bleibt es eben.
	s["gleft"] -= 1
	if s["gleft"] <= 0:
		s["gleft"] = _rng.randi_range(70, 140)
		var g: float = GRADES[s["biome"]]
		s["tgrade"] = 0.0 if _rng.randf() < 0.4 else _rng.randf_range(0.5, 1.0) * g * (1.0 if _rng.randf() < 0.5 else -1.0)
	s["grade"] = lerpf(s["grade"], 0.0 if straight else s["tgrade"], 0.3 if straight else 0.06)
	s["bleft"] -= 1
	if s["bleft"] <= 0 and not straight:
		s["biome"] = _other_biome(s["biome"])
		s["bleft"] = _rng.randi_range(230, 420)
	s["head"] += s["curve"] * STEP
	s["pos"] += dir(s["head"]) * STEP + Vector3.UP * s["grade"] * STEP
	_push(p, s)


func _push(p: Path, s: Dictionary) -> void:
	var b: int = s["biome"]
	var n := p.pos.size()
	p.pos.append(s["pos"])
	p.head.append(s["head"])
	p.curve.append(s["curve"])
	p.biome.append(b)
	p.color.append(p.color[n - 1].lerp(GROUND[b], 0.09) if n > 0 else GROUND[b])
	var pure := Color(float(b == 0), float(b == 1), float(b == 2), float(b == 3))
	p.zone.append(p.zone[n - 1].lerp(pure, 0.09) if n > 0 else pure)
	p.hills.append(p.hills[n - 1].lerp(HILLS[b], 0.05) if n > 0 else HILLS[b])
	p.edge.append(EDGE)
	p.inner.append(0.0)
	# Im Canyon fehlen ab und zu Stücke der Leitplanke am Abgrund.
	p.gap.append(1 if b == Biome.CANYON and p.hills[n].y < -20.0 and posmod(n * 7 + _noise.seed, 61) < 5 else 0)


func _other_biome(b: int) -> int:
	return (b + _rng.randi_range(1, 3)) % 4


func _start_fork(i: int) -> void:
	fork_at = i
	_fork_free = i + FORK_LEN + VIEW + ROWS * 2 + 5
	alt = main.copy()
	_alt_state = _state.duplicate()
	var here: int = _state["biome"]
	_state["biome"] = _other_biome(here)
	_alt_state["biome"] = (_state["biome"] + 1) % 4
	if _alt_state["biome"] == here:
		_alt_state["biome"] = (here + 1) % 4 if (here + 1) % 4 != _state["biome"] else (here + 2) % 4
	for s: Dictionary in [_state, _alt_state]:
		s["bleft"] = _rng.randi_range(260, 420)
	# main führt nach rechts, alt spiegelbildlich nach links.
	_state["side"] = 1.0
	_alt_state["side"] = -1.0
	_state["axis"] = _state["head"]
	_grow_fork(i)


func _grow_fork(i: int) -> void:
	var n := i - fork_at
	var origin := main.pos[fork_at - 1]
	var axis: float = _state["axis"]
	var right := side(axis)
	var bend := 1.0 / 150.0 if n < 18 else sin(n * 0.09) / 500.0
	for pair: Array in [[main, _state], [alt, _alt_state]]:
		var p: Path = pair[0]
		var s: Dictionary = pair[1]
		s["curve"] = -bend * s["side"]
		s["grade"] = move_toward(s["grade"], 0.0, 0.01)
		s["head"] += s["curve"] * STEP
		s["pos"] += dir(s["head"]) * STEP + Vector3.UP * s["grade"] * STEP
		_push(p, s)
		p.gap[i] = 0
		p.inner[i] = -s["side"] * maxf(absf((s["pos"] - origin).dot(right)), 0.01)
		# Den Canyon-Abgrund erst nach der Gabelung beginnen lassen.
		p.hills[i] = p.hills[i].clampf(6.0, 60.0) if n < FORK_LEN - 1 else p.hills[i]
		s["left"] = 1
		s["target"] = 0.0
	if n == FORK_LEN - 1:
		_next_station = maxi(_next_station, i + 40)
		_next_fork = i + _rng.randi_range(380, 620)
		_next_hazard = i + 20


func _add_hazard(i: int) -> void:
	_next_hazard = i + _rng.randi_range(28, 75)
	var kinds: Array = [["gravel"], ["mud", "gravel"], ["ice", "ice", "drift"], ["mud"]][main.biome[i]]
	var lat: float = [-4.0, 4.0, 4.0, 2.0, 6.0][_rng.randi() % 5]
	hazards.append({"kind": kinds[_rng.randi() % kinds.size()], "s": i * STEP, "lat": lat, "len": _rng.randf_range(7, 16), "wid": _rng.randf_range(2.4, 4.2), "used": false})


# --- Abfragen ---



static func dir(h: float) -> Vector3:
	return Vector3(-sin(h), 0, -cos(h))


static func side(h: float) -> Vector3:
	return Vector3(cos(h), 0, -sin(h))


func at(s: float, lat: float, use_alt := false) -> Vector3:
	var p := alt if use_alt and alt else main
	var f := clampf(s / STEP, 0.0, p.pos.size() - 1.001)
	var i := int(f)
	var h := lerpf(p.head[i], p.head[i + 1], f - i)
	return p.pos[i].lerp(p.pos[i + 1], f - i) + side(h) * lat


func heading(s: float, use_alt := false) -> float:
	var p := alt if use_alt and alt else main
	var f := clampf(s / STEP, 0.0, p.pos.size() - 1.001)
	return lerpf(p.head[int(f)], p.head[int(f) + 1], f - int(f))


func slope(s: float) -> float:
	# Zwischen den Punkten weich übergehen, sonst nickt das Auto alle vier Meter.
	var f := clampf(s / STEP - 0.5, 0.0, main.pos.size() - 3.001)
	var i := int(f)
	return lerpf(main.pos[i + 1].y - main.pos[i].y, main.pos[i + 2].y - main.pos[i + 1].y, f - i) / STEP


## Liefert (s, seitlicher Versatz) in der Nähe von near.
func project(pos: Vector3, near: float, use_alt := false) -> Vector2:
	var p := alt if use_alt and alt else main
	var best := Vector2(near, 0)
	var best_d := INF
	var c := int(near / STEP)
	for i in range(maxi(c - 6, 0), mini(c + 7, p.pos.size() - 1)):
		var a := p.pos[i]
		var d := p.pos[i + 1] - a
		d.y = 0
		var r := pos - a
		r.y = 0
		var t := clampf(r.dot(d) / d.length_squared(), 0.0, 1.0)
		var off := r - d * t
		if off.length_squared() < best_d:
			best_d = off.length_squared()
			best = Vector2((i + t) * STEP, off.dot(side(p.head[i])))
	return best


func biome_at(s: float) -> int:
	return main.biome[clampi(int(s / STEP), 0, main.biome.size() - 1)]


func index(s: float) -> int:
	return clampi(int(s / STEP), 0, main.pos.size() - 1)


## Wechselt auf den anderen Ast. Gibt true zurück, wenn getauscht wurde.
func choose(pos: Vector3, s: float) -> bool:
	if alt == null or s < fork_at * STEP + 12.0:
		return false
	var a := absf(project(pos, s).y)
	var b := absf(project(pos, s, true).y)
	if b >= a - 0.5:
		return false
	swaps.append(main.pos.size())
	swap()
	return true


## Gast oder später Dazugekommene: dieselbe Strecke bis s nachbauen.
func replay(s: float, list: Array) -> bool:
	var swapped := false
	while swaps.size() < list.size():
		while main.pos.size() < int(list[swaps.size()]):
			_grow()
			_clear_alt(main.pos.size() - VIEW - ROWS * 2)
		swaps.append(int(list[swaps.size()]))
		if alt:
			swap()
			swapped = true
	while main.pos.size() < int(s / STEP) + VIEW + ROWS * 2:
		_grow()
		_clear_alt(main.pos.size() - VIEW - ROWS * 2)
	return swapped


func _clear_alt(here: int) -> void:
	if alt and here > fork_at + FORK_LEN - 5:
		for n: Node3D in _alt_chunks.values():
			n.queue_free()
		_alt_chunks = {}
		alt = null
		fork_at = -1


func swap() -> void:
	var p := main
	main = alt
	alt = p
	var c := _chunks
	_chunks = _alt_chunks
	_alt_chunks = c
	for key: int in c.keys():
		if (key + 1) * ROWS <= fork_at + 1:
			_chunks[key] = c[key]
			c.erase(key)
	var st := _state
	_state = _alt_state
	_alt_state = st


func shift(offset: Vector3) -> void:
	_moved -= offset
	for p: Path in [main, alt]:
		if p:
			for i in p.pos.size():
				p.pos[i] += offset
	for d: Dictionary in [_chunks, _alt_chunks]:
		for n: Node3D in d.values():
			n.position += offset
	for o in obstacles:
		o["pos"] += offset
	for st: Dictionary in [_state, _alt_state]:
		if st.has("pos"):
			st["pos"] += offset


# --- Aufbau der sichtbaren Stücke ---

func update(s: float, all := false) -> void:
	var here := int(s / STEP)
	while main.pos.size() < here + VIEW + ROWS * 2:
		_grow()
	var first := maxi(here - 25, 0) / ROWS
	var last := (here + VIEW) / ROWS
	for key: int in _chunks.keys():
		if key < first - 1:
			_chunks[key].queue_free()
			_chunks.erase(key)
	_clear_alt(here)
	obstacles = obstacles.filter(func(o: Dictionary) -> bool: return o["i"] > here - 40)
	hazards = hazards.filter(func(h: Dictionary) -> bool: return h["s"] > s - 120.0)
	for c in range(first, last + 1):
		if not _chunks.has(c) and (c + 1) * ROWS + 1 < main.pos.size():
			_chunks[c] = _build(main, c, false)
			if not all:
				return
		if alt and (c + 1) * ROWS >= fork_at and not _alt_chunks.has(c) and (c + 1) * ROWS + 1 < alt.pos.size():
			_alt_chunks[c] = _build(alt, c, true)
			if not all:
				return


## Seitlicher Rand der Fahrbahn: links negativ, rechts positiv.
func edges(p: Path, i: int) -> Vector2:
	var e := Vector2(-EDGE, p.edge[i])
	if p.inner[i] < 0.0:
		e.x = maxf(e.x, p.inner[i])
	elif p.inner[i] > 0.0:
		e.y = minf(e.y, p.inner[i])
	return e


func _height(p: Path, i: int, sgn: float, dist: float) -> float:
	var h := p.hills[i].x if sgn < 0.0 else p.hills[i].y
	var n := _noise.get_noise_2d(i * STEP, sgn * (dist + 40.0)) * 0.5 + 0.5
	if h < 0.0:
		# Am Straßenrand schließt der Hang bündig an, erst danach fällt er ab.
		return -0.1 + (h - n * 6.0) * smoothstep(1.0, 9.0, dist)
	var steep := smoothstep(18.0, 46.0, h)
	var rise := smoothstep(lerpf(4.0, 2.0, steep), lerpf(95.0, 24.0, steep), dist)
	return -0.12 + rise * h * (0.35 + n * 0.95)


func _build(p: Path, chunk: int, is_alt: bool) -> Node3D:
	var root := Node3D.new()
	var i0 := chunk * ROWS
	var origin := p.pos[i0]
	root.position = origin
	add_child(root)
	_build_road(root, p, i0, origin, is_alt)
	for sgn: float in [-1.0, 1.0]:
		_build_terrain(root, p, i0, origin, sgn)
	_build_props(root, p, i0, origin, chunk)
	for h in hazards:
		if not is_alt and int(h["s"] / STEP) / ROWS == chunk:
			_build_hazard(root, h, origin)
	if not is_alt:
		for st in stations:
			if st["i"] / ROWS == chunk:
				Station.build(root, self, st["i"], p.pos[st["i"]] - origin, p.head[st["i"]])
	if fork_at / ROWS == chunk and not is_alt and alt:
		_build_fork_sign(root, origin)
	return root


func _build_road(root: Node3D, p: Path, i0: int, origin: Vector3, is_alt: bool) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lines := Kit.new()
	var rails := {-1.0: Kit.new(), 1.0: Kit.new()}
	var white := Color(0.66, 0.66, 0.63)
	var yellow := Color(0.72, 0.52, 0.13)
	lines.use(Kit.MARKING, 0.4, 0.0)
	for sgn: float in rails:
		rails[sgn].use(Kit.METAL, 0.42, 0.0)
	# Beide Äste liegen am Anfang übereinander, der zweite minimal tiefer.
	var drop := Vector3.DOWN * (0.02 if is_alt else 0.0)
	for r in ROWS + 1:
		var i := i0 + r
		var e := edges(p, i)
		var right := side(p.head[i])
		for x: float in [e.x - 0.4, e.x + 1.2, e.y - 1.2, e.y + 0.4]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(x / 9.0, i * STEP / 9.0))
			st.set_uv2(Vector2(x, minf(x - e.x, e.y - x) + 0.4))
			st.set_color(p.color[i])
			st.add_vertex(p.pos[i] - origin + right * x + drop)
		if r == ROWS:
			break
		for q in 3:
			var b := r * 4 + q
			for idx: int in [b, b + 4, b + 1, b + 1, b + 4, b + 5]:
				st.add_index(idx)
		var e2 := edges(p, i + 1)
		var a := p.pos[i] - origin + drop
		var c := p.pos[i + 1] - origin + drop
		var right2 := side(p.head[i + 1])
		var split := absf(p.inner[i])
		if split == 0.0 or split > 13.0:
			for x: float in [-0.2, 0.2]:
				_stripe(lines, a, c, right, right2, x, 0.075, 0.0, 1.0, yellow)
			for x: float in [-4.1, 4.1]:
				if i % 3 == 0:
					_stripe(lines, a, c, right, right2, x, 0.07, 0.0, 0.75, white)
		for sgn: float in [-1.0, 1.0]:
			var rail: Kit = rails[sgn]
			var ea := e.x if sgn < 0.0 else e.y
			var eb := e2.x if sgn < 0.0 else e2.y
			var inside := signf(p.inner[i]) == sgn
			var next_split := absf(p.inner[i + 1])
			if (inside and split < EDGE + 0.5) or (signf(p.inner[i + 1]) == sgn and next_split < EDGE + 0.5):
				continue
			if absf(ea) <= EDGE + 0.1 and absf(eb) <= EDGE + 0.1:
				_stripe(lines, a, c, right, right2, ea - sgn * 0.5, 0.07, 0.0, 1.0, white)
			if sgn > 0.0 and p.gap[i]:
				continue
			var ra := a + right * (ea + sgn * 0.15)
			var rb := c + right2 * (eb + sgn * 0.15)
			var inward := -right * sgn * 0.05
			# Wellenprofil mit weichen Übergängen
			var steel := Color(0.50, 0.53, 0.54)
			var nin := inward.normalized()
			for w in 6:
				var y0 := 0.42 + w * 0.075
				var o0 := RAIL_WAVE[w]
				var o1 := RAIL_WAVE[w + 1]
				var n0 := (nin + Vector3.UP * (o0 - (RAIL_WAVE[w - 1] if w > 0 else o0)) * -9.0).normalized()
				var n1 := (nin + Vector3.UP * (o1 - o0) * -9.0).normalized()
				var u0 := Vector3.UP * y0 + nin * o0
				var u1 := Vector3.UP * (y0 + 0.075) + nin * o1
				rail._soft(ra + u0, rb + u0, rb + u1, n0, n0, n1, steel)
				rail._soft(ra + u0, rb + u1, ra + u1, n0, n1, n1, steel)
				rail._soft(ra + u0 - nin * 0.02, rb + u0 - nin * 0.02, rb + u1 - nin * 0.02, -n0, -n0, -n1, steel.darkened(0.3))
				rail._soft(ra + u0 - nin * 0.02, rb + u1 - nin * 0.02, ra + u1 - nin * 0.02, -n0, -n1, -n1, steel.darkened(0.3))
			rail.box(ra + Vector3.UP * 0.35 - inward, Vector3(0.09, 0.8, 0.09), Color(0.34, 0.27, 0.21), Vector3(0, p.head[i], 0))
	var road := MeshInstance3D.new()
	road.mesh = st.commit()
	road.material_override = material("road")
	root.add_child(road)
	lines.node(root)
	for sgn: float in rails:
		if not rails[sgn].verts.is_empty():
			rails[sgn].node(root).name = "RailL" if sgn < 0.0 else "RailR"


func _stripe(k: Kit, a: Vector3, b: Vector3, ra: Vector3, rb: Vector3, x: float, w: float, t0: float, t1: float, col: Color) -> void:
	var up := Vector3.UP * 0.03
	var p0 := a.lerp(b, t0) + up
	var p1 := a.lerp(b, t1) + up
	k.quad(p0 + ra * (x - w), p1 + rb * (x - w), p1 + rb * (x + w), p0 + ra * (x + w), col, p0 - Vector3.UP * 5.0)


## Blendet beim Aussteigen die Leitplanke aus, die sonst vor dem Auto stünde.
func hide_rail(s: float, sgn: float) -> void:
	var c := int(s / STEP) / ROWS
	for key: int in _chunks:
		for side_name: String in ["RailL", "RailR"]:
			var n := _chunks[key].get_node_or_null(side_name) as Node3D
			if n:
				n.visible = absi(key - c) > 1 or sgn == 0.0 or (sgn < 0.0) != (side_name == "RailL")


func _build_terrain(root: Node3D, p: Path, i0: int, origin: Vector3, sgn: float) -> void:
	var base := p.pos[i0] + _moved
	base = Vector3(fposmod(base.x, 1000.0), 0, fposmod(base.z, 1000.0))
	var cols := [0.0, 1.5, 4.0, 8.0, 14.0, 24.0, 40.0, 65.0, 100.0, 150.0]
	var n := cols.size()
	var grid := PackedVector3Array()
	for r in range(-1, ROWS + 2):
		var i := clampi(i0 + r, 0, p.pos.size() - 1)
		var e := edges(p, i)
		var start := absf(e.x if sgn < 0.0 else e.y)
		var limit := INF
		if signf(p.inner[i]) == sgn:
			limit = maxf(absf(p.inner[i]) - start, 0.0)
		# In engen Kurven darf die Innenseite nicht über den Kurvenmittelpunkt hinaus.
		if p.curve[i] * -sgn > 0.0:
			limit = minf(limit, maxf(0.85 / absf(p.curve[i]) - start, 0.0))
		for d: float in cols:
			var dd := minf(d, limit)
			var y := _height(p, i, sgn, dd)
			if limit < 200.0 and signf(p.inner[i]) == sgn:
				y *= clampf((limit - dd) / 25.0, 0.0, 1.0)
				y = minf(y, limit * 0.3) - 0.1
			grid.append(p.pos[i] - origin + side(p.head[i]) * sgn * (start + 0.3 + dd) + Vector3.UP * y)
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var extra := PackedVector2Array()
	var indices := PackedInt32Array()
	for r in range(1, ROWS + 2):
		for c in n:
			var g := r * n + c
			var along := grid[g + n] - grid[g - n]
			var across := grid[g + (1 if c < n - 1 else 0)] - grid[g - (1 if c > 0 else 0)]
			var nor := along.cross(across) * -sgn
			normals.append(nor.normalized() if nor.length_squared() > 1e-6 and nor.y > 0.0 else Vector3.UP)
			verts.append(grid[g])
			uvs.append(Vector2(base.x + grid[g].x, base.z + grid[g].z))
			extra.append(Vector2([1.0, 0.55, 0.12][c] if c < 3 else 0.0, grid[g].y))
			var z := p.zone[clampi(i0 + r - 1, 0, p.pos.size() - 1)]
			colors.append(z)
			# Am Beginn einer Gabelung gehört diese Seite dem anderen Ast.
			var here := mini(i0 + r - 1, p.pos.size() - 2)
			var opens := signf(p.inner[here + 1]) == sgn and p.inner[here] == 0.0
			if r <= ROWS and c < n - 1 and not opens:
				var v := (r - 1) * n + c
				var q := [v, v + n, v + 1, v + 1, v + n, v + n + 1]
				if sgn < 0.0:
					q = [v, v + 1, v + n, v + 1, v + n + 1, v + n]
				indices.append_array(PackedInt32Array(q))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = extra
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	m.surface_set_material(0, material("ground"))
	var node := MeshInstance3D.new()
	node.mesh = m
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	root.add_child(node)


func _build_props(root: Node3D, p: Path, i0: int, origin: Vector3, chunk: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_noise.seed, chunk, p.head[i0]])
	var lists := {}
	var trees: int = [46, 40, 90, 170][p.biome[i0]]
	for n in trees:
		var i := i0 + rng.randi_range(0, ROWS - 1)
		var sgn := -1.0 if rng.randf() < 0.5 else 1.0
		var e := edges(p, i)
		var start := absf(e.x if sgn < 0.0 else e.y)
		var d := 3.0 + pow(rng.randf(), 1.35) * 75.0
		var hill := p.hills[i].x if sgn < 0.0 else p.hills[i].y
		if hill < 0.0 or (signf(p.inner[i]) == sgn and d + start > absf(p.inner[i]) - 3.0):
			continue
		if p.curve[i] * -sgn > 0.0 and d + start > 0.8 / absf(p.curve[i]):
			continue
		var kind: String = KINDS[p.biome[i]][rng.randi() % KINDS[p.biome[i]].size()]
		if p.biome[i] == Biome.CANYON and d > 6.0:
			continue
		if kind in ["fir", "fir2", "pine", "fir_snow", "leaf", "gold", "sap", "sap_snow"]:
			d = maxf(d, 5.0)
		var pos := p.pos[i] - origin + side(p.head[i]) * sgn * (start + 0.3 + d) + Vector3.UP * (_height(p, i, sgn, d) - 0.25)
		var tf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.5)), pos)
		if not lists.has(kind):
			lists[kind] = []
		lists[kind].append(tf)
	_add_grass(p, i0, origin, rng, lists)
	_build_wires(root, p, i0, origin)
	for kind: String in lists:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _prop(kind)
		mm.instance_count = lists[kind].size()
		for n in lists[kind].size():
			mm.set_instance_transform(n, lists[kind][n])
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		if kind in ["grass", "straw", "fern", "bush"]:
			node.visibility_range_end = 130.0
		root.add_child(node)


## Hohes Gras am Straßenrand, in trockenen Gebieten strohig.
func _add_grass(p: Path, i0: int, origin: Vector3, rng: RandomNumberGenerator, lists: Dictionary) -> void:
	var amount: int = [60, 24, 0, 520][p.biome[i0]]
	var kind := "grass" if p.biome[i0] == Biome.FOREST else "straw"
	for n in amount:
		var i := i0 + rng.randi_range(0, ROWS - 1)
		var sgn := -1.0 if rng.randf() < 0.5 else 1.0
		var e := edges(p, i)
		var start := absf(e.x if sgn < 0.0 else e.y)
		var d := 0.7 + pow(rng.randf(), 1.7) * 14.0
		if (p.hills[i].x if sgn < 0.0 else p.hills[i].y) < 0.0 or (signf(p.inner[i]) == sgn and d + start > absf(p.inner[i]) - 1.5):
			continue
		var pos := p.pos[i].lerp(p.pos[i + 1], rng.randf()) - origin + side(p.head[i]) * sgn * (start + 0.3 + d) + Vector3.UP * (_height(p, i, sgn, d) - 0.05)
		if not lists.has(kind):
			lists[kind] = []
		lists[kind].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.6)), pos))


## Schiefe Strommasten mit durchhängenden Leitungen entlang der Strecke.
func _build_wires(root: Node3D, p: Path, i0: int, origin: Vector3) -> void:
	var k := Kit.new().use(Kit.WOOD, 0.0, 0.0)
	var wood := Color(0.27, 0.21, 0.17)
	for r in [0, 10]:
		var i: int = i0 + r
		var ends := []
		for q: int in [i, i + 10]:
			if q >= p.pos.size() or p.hills[q].x < 0.0 or p.inner[q] != 0.0 or p.biome[q] == Biome.CANYON or absf(p.curve[q]) > 0.02:
				ends = []
				break
			var lean := sin(q * 12.9) * 0.07
			var foot := p.pos[q] - origin - side(p.head[q]) * (EDGE + 4.2) + Vector3.UP * (_height(p, q, -1.0, 3.9) - 0.4)
			ends.append([foot, Basis(Vector3.UP, p.head[q]) * Basis(Vector3.BACK, lean) * Basis(Vector3.RIGHT, lean * 0.6)])
		if ends.is_empty():
			continue
		var foot: Vector3 = ends[0][0]
		var b: Basis = ends[0][1]
		k.rod(foot, foot + b * Vector3(0, 9.4, 0), 0.15, wood, 10)
		k.rod(foot + b * Vector3(-1.2, 8.6, 0), foot + b * Vector3(1.2, 8.6, 0), 0.07, wood, 4)
		for x: float in [-1.1, 0.0, 1.1]:
			var from := foot + b * Vector3(x, 8.75, 0)
			var to: Vector3 = ends[1][0] + ends[1][1] * Vector3(x, 8.75, 0)
			var last := from
			for n in range(1, 7):
				var t := n / 6.0
				var next := from.lerp(to, t) + Vector3.DOWN * sin(t * PI) * (1.3 + x * 0.25)
				k.rod(last, next, 0.022, Color(0.05, 0.05, 0.06), 3)
				last = next
	if not k.verts.is_empty():
		k.node(root)


func show_props(stage: Node3D) -> void:
	var n := 0
	for kind: String in PROPS:
		var m := MeshInstance3D.new()
		m.mesh = _prop(kind)
		m.position = Vector3(n * 3.0 - 10.0, 0, -16)
		stage.add_child(m)
		n += 1


func _prop(kind: String) -> ArrayMesh:
	if not _prop_cache.has(kind):
		_prop_cache[kind] = Kit.baked("prop_" + kind, _make_prop.bind(kind))
	return _prop_cache[kind]


func _make_prop(kind: String) -> ArrayMesh:
	if CARDS.has(kind):
		return _cards(CARDS[kind])
	if kind in ["grass", "straw"]:
		return _blades(kind == "straw")
	var k := Kit.new()
	match kind:
		"cactus":
			k.use(Kit.CLOTH)
			var g := Color(0.30, 0.40, 0.22)
			var arm := func(points: Array, r: float) -> void:
				var p := PackedVector3Array(points)
				var rad := PackedFloat32Array()
				for i in p.size():
					rad.append(r if i < p.size() - 2 else (r * 0.72 if i == p.size() - 2 else 0.01))
				k.tube(p, rad, g, 28, false, 9)
			arm.call([Vector3(0, -0.3, 0), Vector3(0, 0.6, 0), Vector3(0.02, 1.6, 0), Vector3(0.03, 2.8, 0), Vector3(0.03, 3.3, 0), Vector3(0.03, 3.5, 0), Vector3(0.03, 3.56, 0)], 0.3)
			arm.call([Vector3(0.1, 1.2, 0), Vector3(0.55, 1.25, 0), Vector3(0.82, 1.45, 0), Vector3(0.9, 1.8, 0), Vector3(0.9, 2.3, 0), Vector3(0.9, 2.5, 0), Vector3(0.9, 2.56, 0)], 0.17)
			arm.call([Vector3(-0.1, 1.7, 0.02), Vector3(-0.45, 1.75, 0.05), Vector3(-0.7, 1.95, 0.08), Vector3(-0.76, 2.3, 0.1), Vector3(-0.76, 2.8, 0.1), Vector3(-0.76, 2.98, 0.1), Vector3(-0.76, 3.04, 0.1)], 0.15)
		"rock":
			k.use(Kit.PLASTER)
			k.blob(Vector3(0, 0.35, 0), Vector3(1.1, 0.8, 0.9), Color(0.34, 0.32, 0.30), 5, 16, 11, 0.32)
			k.blob(Vector3(1.0, 0.12, 0.4), Vector3(0.5, 0.4, 0.45), Color(0.30, 0.285, 0.27), 6, 14, 9, 0.35)
			k.blob(Vector3(-0.8, 0.08, 0.6), Vector3(0.35, 0.24, 0.3), Color(0.31, 0.295, 0.28), 9, 12, 8, 0.35)
		"dead":
			k.use(Kit.WOOD)
			var bark := Color(0.30, 0.25, 0.22)
			k.tube(PackedVector3Array([Vector3(0, -0.3, 0), Vector3(0.03, 0.4, 0), Vector3(0.1, 2.0, 0.05), Vector3(0.02, 3.8, 0.12), Vector3(0.14, 5.6, 0.1)]), PackedFloat32Array([0.34, 0.22, 0.17, 0.11, 0.02]), bark, 12)
			for n in 9:
				var a := n * 2.4
				var y := 1.7 + n * 0.42
				var out := Vector3(cos(a), 0.3, sin(a)) * (1.6 - n * 0.12)
				var foot := Vector3(0.06, y, 0.08)
				k.tube(PackedVector3Array([foot, foot + out * 0.5 + Vector3.DOWN * 0.08, foot + out + Vector3.UP * 0.25]), PackedFloat32Array([0.05, 0.035, 0.006]), bark, 6)
				k.tube(PackedVector3Array([foot + out * 0.5, foot + out * 0.7 + Vector3.UP * 0.35, foot + out * 0.85 + Vector3.UP * 0.65]), PackedFloat32Array([0.025, 0.015, 0.004]), bark, 5)
		"log":
			k.use(Kit.WOOD)
			k.tube(PackedVector3Array([Vector3(-1.9, 0.26, 0), Vector3(-0.6, 0.24, 0.12), Vector3(0.9, 0.27, 0.05), Vector3(2.1, 0.33, -0.15)]), PackedFloat32Array([0.32, 0.29, 0.25, 0.19]), Color(0.27, 0.21, 0.16), 14)
			k.use(Kit.CLOTH)
			k.blob(Vector3(-0.5, 0.42, 0.1), Vector3(0.8, 0.15, 0.24), Color(0.22, 0.28, 0.10), 3)
		"pole":
			k.use(Kit.WOOD).rod(Vector3.ZERO, Vector3(0, 6, 0), 0.1, Color(0.27, 0.21, 0.17), 10)
	return k.mesh()


## Drei gekreuzte Bildkarten mit weichen, nach außen zeigenden Normalen.
func _cards(d: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tall: float = d[1]
	var count := 3
	for n in count:
		var r: Rect2 = d[0][n % d[0].size()]
		var a := PI * n / count
		var across := Vector3(cos(a), 0, sin(a))
		var face := Vector3(-sin(a), 0, cos(a))
		var half := tall * r.size.x / r.size.y * 0.5
		for c: Vector2 in [Vector2(-1, 0), Vector2(-1, 1), Vector2(1, 1), Vector2(-1, 0), Vector2(1, 1), Vector2(1, 0)]:
			st.set_uv(Vector2((r.position.x + 2.0 + (c.x * 0.5 + 0.5) * (r.size.x - 4.0)) / 2048.0, (r.position.y + 2.0 + (1.0 - c.y) * (r.size.y - 4.0)) / 2048.0))
			st.set_uv2(Vector2(d[3], d[4]))
			st.set_color(d[2])
			st.set_normal((across * c.x + Vector3.UP * (0.2 + c.y * 0.6)).normalized())
			st.set_tangent(Plane(face, 1.0))
			st.add_vertex(across * c.x * half + Vector3.UP * (c.y * tall - 0.05 * tall * 0.2))
	var m := st.commit()
	m.surface_set_material(0, material("plants"))
	m.surface_set_name(0, "plants")
	return m


## Büschel aus breiten, gebogenen Halmen.
func _blades(dry: bool) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for n in 11:
		var a := rng.randf() * TAU
		var foot := Vector3(rng.randfn() * 0.26, 0, rng.randfn() * 0.26)
		var wide := Vector3(cos(a), 0, sin(a)) * (0.024 if dry else 0.034)
		var lean := Vector3(rng.randfn(), 0, rng.randfn()) * 0.17
		var tall := rng.randf_range(0.4, 0.95)
		var col := Color(0.63, 0.50, 0.29) if dry else Color(0.42, 0.50, 0.16).lerp(Color(0.56, 0.58, 0.22), rng.randf())
		st.set_color(col)
		var mid := foot + lean * 0.35 + Vector3.UP * tall * 0.58
		var tip := foot + lean + Vector3.UP * tall
		for q: Array in [[foot - wide, 0.0], [foot + wide, 0.0], [mid - wide * 0.9, 0.55], [mid - wide * 0.9, 0.55], [foot + wide, 0.0], [mid + wide * 0.9, 0.55], [mid - wide * 0.9, 0.55], [mid + wide * 0.9, 0.55], [tip, 1.0]]:
			st.set_uv(Vector2(0, q[1]))
			st.set_normal(Vector3.UP)
			st.add_vertex(q[0])
	var m := st.commit()
	m.surface_set_material(0, material("grass"))
	m.surface_set_name(0, "grass")
	return m


func _build_hazard(root: Node3D, h: Dictionary, origin: Vector3) -> void:
	var col: Color = {"gravel": Color(0.45, 0.38, 0.32), "mud": Color(0.26, 0.17, 0.1), "ice": Color(0.66, 0.86, 0.97), "drift": Color(0.95, 0.97, 1.0)}[h["kind"]]
	var k := Kit.new().use(Kit.PLASTER)
	if h["kind"] == "ice":
		k.use(Kit.GLASS)
		col = Color(0.75, 0.95, 1.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(h["s"])
	var ring: Array[Vector3] = []
	var up := Vector3.UP * 0.045
	for n in 14:
		var a := TAU * n / 14
		var q := rng.randf_range(0.78, 1.0)
		ring.append(at(h["s"] + sin(a) * h["len"] * 0.5 * q, h["lat"] + cos(a) * h["wid"] * q) - origin + up)
	var mid := at(h["s"], h["lat"]) - origin + up
	if h["kind"] == "drift":
		mid.y += 0.4
	for n in 14:
		k.tri(mid, ring[n], ring[(n + 1) % 14], col.lightened(rng.randf() * 0.08), mid - Vector3.UP * 5.0)
	if h["kind"] in ["gravel", "mud"]:
		for n in 45:
			var a := rng.randf() * TAU
			var q := sqrt(rng.randf())
			var pos := at(h["s"] + sin(a) * h["len"] * 0.55 * q, h["lat"] + cos(a) * h["wid"] * q) - origin
			var r := rng.randf_range(0.04, 0.13)
			k.box(pos + Vector3.UP * r * 0.6, Vector3(r * 2, r * 1.4, r * 1.7), col.lightened(rng.randf() * 0.25), Vector3(0, rng.randf() * 3.0, 0.3))
	k.node(root)


func _build_fork_sign(root: Node3D, origin: Vector3) -> void:
	var i := fork_at
	while i < alt.pos.size() - 1 and absf(main.inner[i]) < EDGE + 1.5:
		i += 1
	var pos := (main.pos[i] + alt.pos[i]) * 0.5
	var h: float = _state["axis"]
	obstacles.append({"pos": pos, "head": h, "half": Vector2(1.2, 0.8), "i": i, "name": "die Weggabelung"})
	var holder := Node3D.new()
	holder.position = pos - origin
	holder.rotation.y = h
	root.add_child(holder)
	var k := Kit.new()
	for x: float in [-0.8, 0.0, 0.8]:
		k.cyl(Vector3(x, 0.5, -0.3), 0.4, 0.4, 1.0, 8, Color(0.92, 0.7, 0.12))
		k.cyl(Vector3(x, 0.55, -0.3), 0.42, 0.42, 0.25, 8, Color(0.12, 0.12, 0.14))
	k.rod(Vector3(-2, 0, 0.6), Vector3(-2, 5.4, 0.6), 0.1, Color(0.5, 0.55, 0.62))
	k.rod(Vector3(2, 0, 0.6), Vector3(2, 5.4, 0.6), 0.1, Color(0.5, 0.55, 0.62))
	k.box(Vector3(0, 4.4, 0.7), Vector3(9.0, 2.0, 0.12), Color(0.1, 0.36, 0.24))
	k.node(holder)
	var right_name: String = NAMES[main.biome[mini(fork_at + 20, main.biome.size() - 1)]]
	var left_name: String = NAMES[alt.biome[mini(fork_at + 20, alt.biome.size() - 1)]]
	for d: Array in [[-2.2, "←\n" + left_name], [2.2, "→\n" + right_name]]:
		var l := Label3D.new()
		l.text = d[1]
		l.font = UI.font()
		l.font_size = 90
		l.pixel_size = 0.0085
		l.position = Vector3(d[0], 4.4, 0.78)
		holder.add_child(l)
