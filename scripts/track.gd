class_name Track
extends Node3D
## Endlose, zufällig erzeugte Straße. Alle Positionen laufen über den Punktindex (alle STEP Meter).
## main ist die befahrene Strecke, alt der zweite Ast hinter einer Weggabelung.

const STEP := 4.0
const ROWS := 20
const EDGE := 8.5
const VIEW := 130
const FORK_LEN := 90
const LOT := 26
const LOT_EDGE := 36.0

enum Biome { DESERT, CANYON, SNOW, FOREST }
const NAMES := ["WÜSTE", "CANYON", "SCHNEE", "WALD"]
const GROUND := [Color(0.80, 0.66, 0.46), Color(0.56, 0.28, 0.19), Color(0.86, 0.91, 0.97), Color(0.36, 0.52, 0.24)]
## Hügelhöhe links und rechts der Straße. Negativ bedeutet Abgrund.
const HILLS := [Vector2(16, 16), Vector2(46, -45), Vector2(38, 30), Vector2(17, 15)]
const GRADES := [0.025, 0.045, 0.1, 0.06]

class Path:
	var pos := PackedVector3Array()
	var head := PackedFloat32Array()
	var biome := PackedInt32Array()
	var color := PackedColorArray()
	var hills := PackedVector2Array()
	var edge := PackedFloat32Array()      # rechter Fahrbahnrand
	var gap := PackedByteArray()          # Leitplanke rechts fehlt
	var inner := PackedFloat32Array()     # Abstand zur Gabelachse, mit Vorzeichen der Seite, 0 = frei
	var curve := PackedFloat32Array()

	func copy() -> Path:
		var p := Path.new()
		for key: String in ["pos", "head", "biome", "color", "hills", "edge", "gap", "inner", "curve"]:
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
var _road_mat: StandardMaterial3D
var _line_mat: StandardMaterial3D
var _prop_cache := {}


func setup(seed_value: int) -> void:
	_rng.seed = seed_value
	_noise.seed = seed_value
	_noise.frequency = 0.012
	_noise.fractal_octaves = 3
	_state = {"curve": 0.0, "target": 0.0, "left": 40, "grade": 0.0, "tgrade": 0.0, "biome": Biome.DESERT, "bleft": 230, "pos": Vector3.ZERO, "head": 0.0}
	_road_mat = StandardMaterial3D.new()
	_road_mat.albedo_texture = _asphalt()
	_road_mat.roughness = 0.95
	_road_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_line_mat = Kit.paint()
	while main.pos.size() < 160:
		_grow()


func _asphalt() -> ImageTexture:
	var img := Image.create(256, 256, true, Image.FORMAT_RGB8)
	var n := FastNoiseLite.new()
	n.frequency = 0.03
	n.fractal_octaves = 4
	var soft := n.get_seamless_image(256, 256)
	for y in 256:
		for x in 256:
			var v := 0.27 + soft.get_pixel(x, y).r * 0.16 + randf() * 0.05
			img.set_pixel(x, y, Color(v, v * 0.96, v * 0.95))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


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
		var g: float = GRADES[s["biome"]]
		s["tgrade"] = _rng.randf_range(-g, g)
	if absf(s["head"]) > 1.15 and signf(s["target"]) == signf(s["head"]):
		s["target"] = -s["target"]
	s["curve"] = 0.0 if straight else move_toward(s["curve"], s["target"], 0.0007)
	s["grade"] = move_toward(s["grade"], 0.0 if straight else s["tgrade"], 0.02 if straight else 0.006)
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
	var i := clampi(int(s / STEP), 0, main.pos.size() - 2)
	return (main.pos[i + 1].y - main.pos[i].y) / STEP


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
		return -0.1 + h * smoothstep(1.0, 9.0, dist) - n * 6.0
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
	var white := Color(0.87, 0.88, 0.88)
	# Beide Äste liegen am Anfang übereinander, der zweite minimal tiefer.
	var drop := Vector3.DOWN * (0.02 if is_alt else 0.0)
	for r in ROWS + 1:
		var i := i0 + r
		var e := edges(p, i)
		var right := side(p.head[i])
		for x: float in [e.x - 0.4, e.y + 0.4]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(x / 9.0, i * STEP / 9.0))
			st.add_vertex(p.pos[i] - origin + right * x + drop)
		if r == ROWS:
			break
		var b := r * 2
		for idx: int in [b, b + 2, b + 1, b + 1, b + 2, b + 3]:
			st.add_index(idx)
		var e2 := edges(p, i + 1)
		var a := p.pos[i] - origin + drop
		var c := p.pos[i + 1] - origin + drop
		var right2 := side(p.head[i + 1])
		var split := absf(p.inner[i])
		if split == 0.0 or split > 13.0:
			for x: float in [-0.2, 0.2]:
				_stripe(lines, a, c, right, right2, x, 0.07, 0.0, 1.0, white)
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
			for y: float in [0.5, 0.75]:
				var mid := (ra + rb) * 0.5 + Vector3.UP * y
				var up := Vector3.UP * 0.1
				var blue := Color(0.56, 0.72, 0.86)
				rail.quad(ra + Vector3.UP * y - up, rb + Vector3.UP * y - up, rb + Vector3.UP * y + inward, ra + Vector3.UP * y + inward, blue, mid - inward * 9.0)
				rail.quad(ra + Vector3.UP * y + inward, rb + Vector3.UP * y + inward, rb + Vector3.UP * y + up, ra + Vector3.UP * y + up, blue.lightened(0.25), mid - inward * 9.0)
				rail.quad(ra + Vector3.UP * y - up, rb + Vector3.UP * y - up, rb + Vector3.UP * y + up, ra + Vector3.UP * y + up, blue.darkened(0.3), mid + inward * 9.0)
			rail.box(ra + Vector3.UP * 0.35 - inward, Vector3(0.09, 0.8, 0.09), Color(0.5, 0.58, 0.7), Vector3(0, p.head[i], 0))
	var road := MeshInstance3D.new()
	road.mesh = st.commit()
	road.material_override = _road_mat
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
	var cols := [0.0, 1.5, 4.0, 8.0, 14.0, 24.0, 40.0, 65.0, 100.0, 150.0]
	var n := cols.size()
	var grid := PackedVector3Array()
	var tint := PackedColorArray()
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
			var c := p.color[i]
			var v := _noise.get_noise_2d(i * 17.0, sgn * (dd * 5.0 + 9.0))
			c = c.lightened(v * 0.18) if v > 0.0 else c.darkened(-v * 0.2)
			if p.biome[i] == Biome.SNOW and y > 9.0 and v > 0.05:
				c = Color(0.42, 0.45, 0.54)
			tint.append(c)
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for r in range(1, ROWS + 2):
		for c in n:
			var g := r * n + c
			var along := grid[g + n] - grid[g - n]
			var across := grid[g + (1 if c < n - 1 else 0)] - grid[g - (1 if c > 0 else 0)]
			var nor := along.cross(across) * -sgn
			normals.append(nor.normalized() if nor.length_squared() > 1e-6 and nor.y > 0.0 else Vector3.UP)
			verts.append(grid[g])
			colors.append(tint[g])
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
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	m.surface_set_material(0, Kit.paint())
	var node := MeshInstance3D.new()
	node.mesh = m
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	root.add_child(node)


func _build_props(root: Node3D, p: Path, i0: int, origin: Vector3, chunk: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_noise.seed, chunk, p.head[i0]])
	var lists := {}
	for n in 46:
		var i := i0 + rng.randi_range(0, ROWS - 1)
		var sgn := -1.0 if rng.randf() < 0.5 else 1.0
		var e := edges(p, i)
		var start := absf(e.x if sgn < 0.0 else e.y)
		var d := 3.0 + pow(rng.randf(), 1.6) * 75.0
		var hill := p.hills[i].x if sgn < 0.0 else p.hills[i].y
		if hill < 0.0 or (signf(p.inner[i]) == sgn and d + start > absf(p.inner[i]) - 3.0):
			continue
		if p.curve[i] * -sgn > 0.0 and d + start > 0.8 / absf(p.curve[i]):
			continue
		var kind: String = [["cactus", "cactus", "bush", "rock"], ["rock", "rock", "bush"], ["pine_snow", "pine_snow", "pine_snow", "rock"], ["pine", "tree", "tree", "bush"]][p.biome[i]][rng.randi() % (3 if p.biome[i] == Biome.CANYON else 4)]
		if p.biome[i] == Biome.CANYON and d > 6.0:
			continue
		var pos := p.pos[i] - origin + side(p.head[i]) * sgn * (start + 0.3 + d) + Vector3.UP * (_height(p, i, sgn, d) - 0.25)
		var tf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.5)), pos)
		if not lists.has(kind):
			lists[kind] = []
		lists[kind].append(tf)
	for kind: String in lists:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _prop(kind)
		mm.instance_count = lists[kind].size()
		for n in lists[kind].size():
			mm.set_instance_transform(n, lists[kind][n])
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		root.add_child(node)


func _prop(kind: String) -> ArrayMesh:
	if _prop_cache.has(kind):
		return _prop_cache[kind]
	var k := Kit.new()
	match kind:
		"cactus":
			var g := Color(0.27, 0.62, 0.25)
			k.cyl(Vector3(0, 1.4, 0), 0.32, 0.26, 2.8, 7, g)
			k.cyl(Vector3(0, 2.9, 0), 0.26, 0.08, 0.25, 7, g.lightened(0.1))
			k.rod(Vector3(0, 1.1, 0), Vector3(0.85, 1.3, 0), 0.17, g)
			k.rod(Vector3(0.85, 1.2, 0), Vector3(0.9, 2.3, 0), 0.18, g)
			k.rod(Vector3(0, 1.6, 0), Vector3(-0.7, 1.75, 0.1), 0.15, g)
			k.rod(Vector3(-0.7, 1.65, 0.1), Vector3(-0.75, 2.5, 0.1), 0.16, g)
		"bush":
			k.blob(Vector3(0, 0.3, 0), Vector3(0.7, 0.5, 0.7), Color(0.38, 0.5, 0.22), 3)
		"rock":
			k.blob(Vector3(0, 0.4, 0), Vector3(1.1, 0.8, 0.9), Color(0.5, 0.42, 0.38), 5, 6, 3)
		"tree":
			k.cyl(Vector3(0, 1.2, 0), 0.28, 0.2, 2.6, 6, Color(0.4, 0.27, 0.18))
			k.blob(Vector3(0, 3.6, 0), Vector3(1.7, 1.6, 1.7), Color(0.28, 0.55, 0.2), 7)
			k.blob(Vector3(0.9, 2.9, 0.4), Vector3(1.0, 0.9, 1.0), Color(0.34, 0.6, 0.24), 8)
		_:
			k.cyl(Vector3(0, 0.8, 0), 0.32, 0.26, 1.8, 6, Color(0.4, 0.24, 0.17))
			for n in 4:
				var y := 1.7 + n * 1.25
				var r := 2.0 - n * 0.42
				k.cyl(Vector3(0, y + 0.7, 0), r, 0.15, 1.7, 7, Color(0.13, 0.32, 0.2))
				if kind == "pine_snow":
					k.cyl(Vector3(0, y + 0.86, 0), r * 0.86, 0.12, 1.55, 7, Color(0.88, 0.94, 0.99))
	_prop_cache[kind] = k.mesh()
	return _prop_cache[kind]


func _build_hazard(root: Node3D, h: Dictionary, origin: Vector3) -> void:
	var col: Color = {"gravel": Color(0.45, 0.38, 0.32), "mud": Color(0.26, 0.17, 0.1), "ice": Color(0.66, 0.86, 0.97), "drift": Color(0.95, 0.97, 1.0)}[h["kind"]]
	var k := Kit.new()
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
