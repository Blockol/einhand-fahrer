class_name Vista
extends Node3D
## Das Tal unter dem Aquädukt: Fluss, Wald, Dörfer, ferne Berge und ein paar Ballons. Nur zum Ansehen, niemand fährt hier.
## Eigene Achsen: vorn (-z) liegt die andere Talseite, x zeigt quer dazu den Fluss entlang.

const CELL := 24.0
const COLS := 66
const ROWS := 52

## Von Kante zu Kante, und wie viel tiefer die andere Talseite liegt.
var long := (Track.RAIL_LOW - Track.RAIL_HIGH) * Track.STEP
var drop := 0.0
var _track: Track
var _biome := 0
var _noise: FastNoiseLite
var _rng := RandomNumberGenerator.new()
var _steps: Array[Callable] = []
var _heights := PackedFloat32Array()
var _balloons: Array[Node3D] = []
var _windows: MeshInstance3D
var _spots: Array[Vector3] = []


func setup(track: Track, biome: int, noise: FastNoiseLite, luck: int) -> void:
	_track = track
	_biome = biome
	_noise = noise
	_rng.seed = luck
	_heights.resize(COLS * ROWS)
	for part in 4:
		_steps.append(_measure.bind(part * ROWS / 4, (part + 1) * ROWS / 4))
	for part in 4:
		_steps.append(_ground.bind(part * (ROWS - 1) / 4, (part + 1) * (ROWS - 1) / 4))
	_steps.append(_river)
	for n in 2:
		_steps.append(_village)
	_steps.append(_light)
	for n in 4:
		_steps.append(_forest)
	_steps.append(_balloon)


## Je Bild ein Schritt, damit es im Tunnel nicht hakt.
func _process(_delta: float) -> void:
	if not _steps.is_empty():
		_steps.pop_front().call()
	var t := Time.get_ticks_msec() * 0.001
	for n in _balloons.size():
		var b := _balloons[n]
		b.position.y = b.get_meta("y") + sin(t * 0.13 + n * 2.0) * 9.0
		b.position.x = b.get_meta("x") + sin(t * 0.021 + n) * 40.0
	if _windows:
		_windows.visible = _track.get_parent() == null or _track.get_parent().weather.daylight < 0.4


func finish() -> void:
	while not _steps.is_empty():
		_steps.pop_front().call()


## Talseite: 0 mitten im Tal, 1 oben auf der Hochfläche.
func _wall(x: float, z: float) -> float:
	var bend := sin(x / 240.0) * 80.0 * smoothstep(120.0, 420.0, absf(x))
	var off := absf(-z - long * 0.5 - bend)
	# Direkt am Aquädukt steht schon die Steilwand der Strecke, daneben läuft der Hang flacher aus.
	var wide := lerpf(long * 0.5 + 8.0, long * 0.5 - 70.0, smoothstep(50.0, 190.0, absf(x)))
	wide += _noise.get_noise_2d(x * 1.6, signf(-z - long * 0.5) * 700.0) * 26.0 * smoothstep(40.0, 90.0, absf(x))
	return smoothstep(wide, wide + lerpf(24.0, 130.0, smoothstep(50.0, 260.0, absf(x))), off)


func _stream(x: float) -> float:
	return -long * 0.5 + 40.0 + sin(x / 95.0) * 34.0 + sin(x / 41.0) * 9.0


func height(x: float, z: float) -> float:
	var n := _noise.get_noise_2d(x * 0.9 + 500.0, z * 0.9)
	var fine := _noise.get_noise_2d(x * 3.1, z * 3.1 + 900.0)
	var high := _wall(x, z)
	var floor_y := -Track.DEPTH - 3.0 + maxf(n, -0.2) * 9.0 + fine * 1.5
	floor_y -= 5.0 * exp(-pow((z - _stream(x)) / 15.0, 2.0))
	# Nahe der Strecke bleibt die Hochfläche unter der Straße, weiter draußen türmen sich Berge.
	var far := smoothstep(190.0, 430.0, absf(x))
	var top := -16.0 + n * 8.0 + far * (34.0 + absf(n) * 90.0 + fine * 20.0)
	top -= drop * smoothstep(0.25, 0.9, -z / long)
	# Ein Grat am Rand der Hochfläche verdeckt, was dahinter liegt.
	var rim := absf(-z - long * 0.5) - long * 0.5 - 46.0
	top += exp(-pow(rim / 34.0, 2.0)) * (34.0 + n * 26.0 + fine * 9.0) * smoothstep(45.0, 105.0, absf(x))
	var y := lerpf(floor_y, top, high)
	# Weit draußen schließen hohe Berge das Tal ab.
	var end := smoothstep(470.0, 760.0, absf(x))
	var ridge := 1.0 - absf(_noise.get_noise_2d(x * 0.55, z * 0.55 + 300.0)) * 1.9
	return y + end * (40.0 + maxf(ridge, 0.0) * maxf(ridge, 0.0) * 150.0 + n * 30.0 + fine * 12.0)


func _at(c: int, r: int) -> Vector2:
	return Vector2((c - (COLS - 1) * 0.5) * CELL, -long * 0.5 + (r - (ROWS - 1) * 0.5) * CELL)


func _measure(from: int, to: int) -> void:
	for r in range(from, to):
		for c in COLS:
			var q := _at(c, r)
			_heights[r * COLS + c] = height(q.x, q.y)


func _zone(y: float, x: float, z: float) -> Color:
	# Unten am Fluss ist es überall grüner als oben.
	var pure := Color(float(_biome == 0), float(_biome == 1), float(_biome == 2), float(_biome == 3))
	var green := Color(0, 0, 0, 1)
	var near := exp(-pow((z - _stream(x)) / 55.0, 2.0)) * (1.0 - smoothstep(-Track.DEPTH + 4.0, -Track.DEPTH + 22.0, y))
	var c := pure.lerp(green, near * (0.0 if _biome == 2 else 0.85))
	# Gipfel tragen Schnee.
	return c.lerp(Color(0, 0, 1, 0), smoothstep(95.0, 170.0, y))


func _ground(from: int, to: int) -> void:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var extra := PackedVector2Array()
	var index := PackedInt32Array()
	for r in range(from, to + 1):
		for c in COLS:
			var q := _at(c, r)
			var y := _heights[r * COLS + c]
			var dx := _heights[r * COLS + mini(c + 1, COLS - 1)] - _heights[r * COLS + maxi(c - 1, 0)]
			var dz := _heights[mini(r + 1, ROWS - 1) * COLS + c] - _heights[maxi(r - 1, 0) * COLS + c]
			verts.append(Vector3(q.x, y, q.y))
			normals.append(Vector3(-dx, CELL * 2.0, -dz).normalized())
			colors.append(_zone(y, q.x, q.y))
			uvs.append(q)
			extra.append(Vector2(0, y))
			if r < to and c < COLS - 1:
				var v := (r - from) * COLS + c
				index.append_array(PackedInt32Array([v, v + 1, v + COLS, v + 1, v + COLS + 1, v + COLS]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = extra
	arrays[Mesh.ARRAY_INDEX] = index
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	m.surface_set_material(0, Track.material("ground"))
	_show(m)


func _show(m: Mesh) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	return n


func _river() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x0 := -560.0
	for n in 57:
		var x := x0 + n * 20.0
		var z := _stream(x)
		# Breite quer zum Lauf, am Ufer heller
		for w: Array in [[-15.0, 0.0], [0.0, 15.0], [15.0, 0.0]]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(x, z + w[0]))
			st.set_uv2(Vector2(w[1], 0))
			st.add_vertex(Vector3(x, -Track.DEPTH - 4.6, z + w[0]))
	for n in 56:
		for q in 2:
			var v := n * 3 + q
			for i: int in [v, v + 3, v + 1, v + 1, v + 3, v + 4]:
				st.add_index(i)
	_show(st.commit()).material_override = Track.material("water")


## Ein Dorf am Fluss: Häuser mit Giebeldächern um eine kleine Kirche.
func _village() -> void:
	var k := Kit.new()
	var side := 1.0 if _spots.is_empty() else -1.0
	var x := side * _rng.randf_range(95.0, 190.0)
	var z := _stream(x) + (52.0 if _rng.randf() < 0.5 else -52.0)
	_spots.append(Vector3(x, 0, z))
	var wall := [Color(0.78, 0.70, 0.56), Color(0.70, 0.52, 0.38), Color(0.66, 0.62, 0.58), Color(0.80, 0.77, 0.70), Color(0.74, 0.62, 0.56)]
	var roof := [Color(0.48, 0.20, 0.13), Color(0.36, 0.23, 0.16), Color(0.72, 0.76, 0.82), Color(0.42, 0.19, 0.13), Color(0.22, 0.25, 0.30)]
	for n in 11:
		var a := n * 2.4
		var d := 7.0 + sqrt(n) * 11.0
		var at := Vector3(x + cos(a) * d * 1.5, 0, z + sin(a) * d)
		if absf(at.z - _stream(at.x)) < 20.0:
			continue
		at.y = height(at.x, at.z)
		var size := Vector3(_rng.randf_range(6.0, 9.0), _rng.randf_range(4.0, 6.5), _rng.randf_range(7.0, 12.0))
		if n == 0:
			size = Vector3(7.0, 8.0, 14.0)
		var turn := _rng.randf() * PI
		_house(k, at, size, turn, wall[_biome].lightened(_rng.randf() * 0.15), roof[_biome].darkened(_rng.randf() * 0.2))
		if n == 0:
			var b := Basis(Vector3.UP, turn)
			var foot := at + b * Vector3(0, 0, -9.0)
			k.use(Kit.PLASTER, 0.2, 0.0).box(foot + Vector3.UP * 9.0, Vector3(4.6, 20.0, 4.6), wall[_biome], Vector3(0, turn, 0))
			k.use(Kit.PAINT, 0.2, 0.0).cyl(foot + Vector3.UP * 23.0, 3.4, 0.1, 9.0, 8, roof[_biome])
		_spots.append(Vector3(at.x, at.y + size.y * 0.5, at.z))
	_show(k.mesh())


static func _house(k: Kit, at: Vector3, size: Vector3, turn: float, wall: Color, roof: Color) -> void:
	var b := Basis(Vector3.UP, turn)
	k.use(Kit.PLASTER, 0.2, 0.0).box(at + Vector3.UP * (size.y * 0.5 - 1.0), size + Vector3(0, 2.0, 0), wall, Vector3(0, turn, 0))
	k.use(Kit.PAINT, 0.3, 0.0)
	var h := size * 0.5
	var top := size.y + size.x * 0.55
	var mid := at + Vector3.UP * size.y
	for z: float in [-1.0, 1.0]:
		k.tri(at + b * Vector3(-h.x, size.y, h.z * z), at + b * Vector3(h.x, size.y, h.z * z), at + b * Vector3(0, top, h.z * z), wall, mid)
	for x: float in [-1.0, 1.0]:
		k.quad(at + b * Vector3(x * (h.x + 0.5), size.y - 0.4, -h.z - 0.5), at + b * Vector3(x * (h.x + 0.5), size.y - 0.4, h.z + 0.5), at + b * Vector3(0, top + 0.1, h.z + 0.5), at + b * Vector3(0, top + 0.1, -h.z - 0.5), roof, mid)


## Nachts brennt Licht in den Häusern.
func _light() -> void:
	var k := Kit.new()
	for p in _spots:
		if p.y == 0.0:
			continue
		for n in 4:
			var a := n * PI * 0.5 + p.x
			k.box(p + Vector3(cos(a) * 6.3, 0, sin(a) * 6.3), Vector3(1.1, 1.3, 1.1), Color(1.0, 0.70, 0.32))
	_windows = _show(k.mesh(Kit.glow()))
	_windows.visible = false


## Darf hier ein Baum stehen?
func _free(x: float, z: float) -> bool:
	return absf(x) >= 200.0 or _wall(x, z) <= 0.02


func _forest() -> void:
	var kinds: Array = [["sap", "bush", "cactus", "dead", "leaf"], ["pine", "dead", "bush", "sap"], ["fir_snow", "fir_snow", "sap_snow"], ["fir", "fir2", "pine", "leaf", "gold"], ["sakura", "sakura", "sakura_pale", "fir2", "leaf"]][_biome]
	var lists := {}
	for n in 190:
		var x := _rng.randf_range(-1.0, 1.0)
		x = signf(x) * (8.0 + pow(absf(x), 1.3) * 420.0)
		var z := -long * 0.5 + _rng.randf_range(-1.0, 1.0) * long * 0.62
		if absf(z - _stream(x)) < 18.0 or _noise.get_noise_2d(x * 1.5 + 77.0, z * 1.5) < -0.12:
			continue
		if _spots.any(func(p: Vector3) -> bool: return Vector2(p.x - x, p.z - z).length() < 11.0):
			continue
		if not _free(x, z):
			continue
		var kind: String = kinds[_rng.randi() % kinds.size()]
		if not lists.has(kind):
			lists[kind] = []
		lists[kind].append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(1.1, 2.1)), Vector3(x, height(x, z) - 0.8, z)))
	for kind: String in lists:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _track._prop(kind)
		mm.instance_count = lists[kind].size()
		for n in lists[kind].size():
			mm.set_instance_transform(n, lists[kind][n])
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)


func _balloon() -> void:
	var cols := [Color(0.66, 0.16, 0.10), Color(0.82, 0.60, 0.16), Color(0.16, 0.36, 0.42)]
	for n in 3:
		var k := Kit.new().use(Kit.CLOTH, 0.0, 0.0)
		k.blob(Vector3.ZERO, Vector3(9.0, 10.5, 9.0), cols[n], 1, 20, 14, 0.0)
		k.cyl(Vector3(0, -10.5, 0), 2.0, 5.6, 5.0, 20, cols[n].darkened(0.25))
		k.blob(Vector3.ZERO, Vector3(9.15, 2.2, 9.15), Color(0.84, 0.78, 0.62), 1, 20, 10, 0.0)
		k.use(Kit.WOOD, 0.3, 0.0).box(Vector3(0, -17.0, 0), Vector3(2.4, 1.9, 2.4), Color(0.40, 0.28, 0.17))
		for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			k.rod(Vector3(q.x * 1.1, -16.0, q.y * 1.1), Vector3(q.x * 1.5, -12.5, q.y * 1.5), 0.07, Color(0.2, 0.16, 0.12), 4)
		var b := _show(k.mesh())
		b.position = Vector3([-170.0, 130.0, 290.0][n], 0, -long * [0.35, 0.6, 0.3][n])
		b.set_meta("x", b.position.x)
		b.set_meta("y", [22.0, -8.0, 40.0][n])
		_balloons.append(b)
