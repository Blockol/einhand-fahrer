class_name Lookout
extends Vista
## Aussichtspunkt: Eine Zufahrt führt hinter einen kleinen Rücken auf einen Platz an der Hangkante, davor öffnet sich ein weites Tal.
## Das Tal nutzt Fluss, Dorf, Wald und Ballons aus Vista. Was es dort Besonderes zu sehen gibt, hängt nur vom Ort ab.
## Eigene Achsen wie in Vista: vorn (-z) geht es ins Tal hinaus, die Straße verläuft quer dazu.

const LEN := 44
## So viele Wegpunkte davor und danach fällt der Hang rechts schon ab.
const RUN := 60
const LONG := LEN * Track.STEP
const MID := LONG * 0.5
## Der Platz: Höhe über der Straße, vordere Kante, Geländer.
const HIGH := 3.0
const RIM := 47.6
const GATES: Array[float] = [34.0, 142.0]
const SIGHTS := ["lake", "falls", "arches", "bones", "balloons"]
const TITLES := {"lake": "Der stille See", "falls": "Die drei Wasserfälle", "arches": "Die Felsentore", "bones": "Der alte Riese", "balloons": "Das Tal der Ballons"}

var sight := ""
var _birds: Array[Node3D] = []


## Form des Geländes neben der Straße. x: Meter ab Beginn, l: Meter neben der Straßenmitte.
class Shape:
	func height(x: float, l: float) -> float:
		var open := INF
		for g in GATES:
			open = minf(open, absf(x - Lookout._gate(g, l)))
		var h := smoothstep(11.0, 33.0, l) * HIGH
		# Der Rücken zur Straße hin, an den Zufahrten eingeschnitten.
		var r := (l - 21.0) / 6.0
		h += 3.6 * exp(-r * r) * smoothstep(5.0, 15.0, open)
		return lerpf(h, -Track.DEPTH + 3.0, smoothstep(RIM + 1.5, RIM + 44.0, l))

	func worn(x: float, l: float) -> float:
		if l > RIM:
			return 0.0
		var d := INF
		for g in GATES:
			d = minf(d, absf(x - Lookout._gate(g, l)))
		var path := (1.0 - smoothstep(3.0, 7.0, d)) * (1.0 - smoothstep(34.0, 40.0, l))
		var yard := smoothstep(30.0, 35.0, l) * (1.0 - smoothstep(38.0, 52.0, absf(x - MID)))
		return maxf(path, yard) * 0.95

	## Wie sehr diese Form gilt, an den Enden geht sie in den Hang daneben über.
	func part(x: float) -> float:
		return smoothstep(0.0, 22.0, x) * smoothstep(0.0, 22.0, LONG - x)


## Die Zufahrten laufen schräg auf den Platz zu.
static func _gate(x: float, l: float) -> float:
	return x + (l - 9.0) * (0.55 if x < MID else -0.55)


static func which(f: Dictionary) -> String:
	return SIGHTS[int(f["seed"]) % SIGHTS.size()]


## Wie weit man hier nach rechts darf.
static func room(d: int) -> float:
	# An beiden Enden geht der Platz in den Abhang über, dort steht noch die Leitplanke.
	var into := minf(d, LEN - 1 - d)
	return 0.0 if into < 6.0 else lerpf(12.0, RIM - 0.4, smoothstep(5.0, 12.0, into))


## Bäume und Felsen auf dem Rücken: x, l, Art, Größe, Drehung.
static func props(f: Dictionary, biome: int) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([f["seed"], f["i"], "rücken"])
	var kinds: Array = [["rock", "cactus", "rock"], ["rock", "pine", "rock"], ["fir_snow", "rock", "fir_snow"], ["fir", "rock", "pine"], ["sakura", "sakura_pale", "rock"]][biome]
	var out: Array[Dictionary] = []
	for n in 6:
		out.append({"at": Vector2(MID - 27.0 + n * 10.8 + rng.randf_range(-2.0, 2.0), rng.randf_range(19.0, 22.5)), "kind": kinds[rng.randi() % kinds.size()], "size": rng.randf_range(0.8, 1.15), "turn": rng.randf() * TAU})
	return out


## Was auf dem Platz steht, als Hindernis: Ort (x ab Mitte, l), halbe Größe, Name.
static func solids() -> Array:
	return [[Vector2(-4.5, 45.6), Vector2(0.35, 1.0), "die Bank"], [Vector2(4.5, 45.6), Vector2(0.35, 1.0), "die Bank"], [Vector2(0.0, 46.4), Vector2(0.3, 0.3), "das Fernrohr"], [Vector2(-21.0, 41.0), Vector2(1.7, 1.7), "die Feuerstelle"]]


func prepare(track: Track, f: Dictionary) -> void:
	long = 2.0 * 330.0
	sight = which(f)
	setup(track, track.main.biome[f["i"] + LEN / 2], track._noise, hash([track._noise.seed, f["i"]]))
	match sight:
		"lake":
			_steps.append(_lake)
		"falls":
			_steps.append(_falls)
		"arches":
			_steps.append(_arches)
		"bones":
			_steps.append(_bones)
	_steps.append(_flock)


func _balloon() -> void:
	if sight == "balloons":
		super()
		super()
		for n in _balloons.size():
			var b := _balloons[n]
			b.position = Vector3(-190.0 + n * 76.0, 0, -170.0 - (n * 97) % 210)
			b.set_meta("x", b.position.x)
			b.set_meta("y", -34.0 + (n * 29) % 62)


func _process(delta: float) -> void:
	super(delta)
	var t := Time.get_ticks_msec() * 0.001
	for n in _birds.size():
		var a := t * 0.16 + n * 0.45 + sin(n * 7.0) * 0.2
		var far := 62.0 + sin(n * 3.0) * 16.0
		_birds[n].position = Vector3(sin(a) * far, -6.0 + sin(t * 0.5 + n) * 2.5, -150.0 + cos(a) * far)
		_birds[n].rotation = Vector3(0, a - PI / 2, 0.30)
		var flap := sin(t * 7.0 + n * 2.0) * 0.5 * smoothstep(-0.2, 0.5, sin(t * 0.7 + n))
		for k in 2:
			_birds[n].get_child(k).rotation.z = flap * (1.0 if k else -1.0)


func _at(c: int, r: int) -> Vector2:
	return Vector2((c - (COLS - 1) * 0.5) * CELL, -140.0 - (ROWS - 1 - r) * CELL)


func _stream(x: float) -> float:
	return -330.0 + sin(x / 95.0) * 34.0 + sin(x / 41.0) * 9.0


## Wo in Ufernähe die Talseite beginnt: nur vorn unter dem Platz und an den fernen Bergen.
func _wall(_x: float, z: float) -> float:
	return 1.0 - smoothstep(-190.0, -165.0, -absf(z)) if z < 0.0 else 1.0


func _free(x: float, z: float) -> bool:
	return z < -175.0 and height(x, z) < 20.0 and not (sight == "lake" and _shore(x, z) < 12.0)


## Abstand zum Seeufer, innen negativ.
static func _shore(x: float, z: float) -> float:
	var a := atan2(z + 330.0, x)
	var edge := 1.0 + sin(a * 3.0 + 0.7) * 0.10 + sin(a * 5.0) * 0.05
	return (Vector2(x / 210.0, (z + 330.0) / 105.0).length() - edge) * 105.0


func height(x: float, z: float) -> float:
	var l := -z
	var n := _noise.get_noise_2d(x * 0.9 + 500.0, z * 0.9)
	var fine := _noise.get_noise_2d(x * 3.1, z * 3.1 + 900.0)
	var y := -Track.DEPTH - 3.0 + maxf(n, -0.2) * 9.0 + fine * 1.5
	if sight == "lake":
		y = lerpf(y, -Track.DEPTH - 12.0, 1.0 - smoothstep(-14.0, 10.0, _shore(x, z)))
	else:
		y -= 5.0 * exp(-pow((z - _stream(x)) / 15.0, 2.0))
	if sight == "falls":
		# Eine Felsstufe quer durch das Tal, über die das Wasser stürzt.
		y += (62.0 + n * 14.0) * smoothstep(468.0, 496.0, l + sin(x / 60.0) * 14.0)
	# Nach hinten und zu beiden Seiten schließen Berge das Tal ab.
	var end := maxf(smoothstep(560.0, 980.0, l), smoothstep(330.0, 640.0, absf(x)) * smoothstep(150.0, 290.0, l))
	var ridge := maxf(1.0 - absf(_noise.get_noise_2d(x * 0.26, z * 0.26 + 300.0)) * 1.9, 0.0)
	y += end * (46.0 + ridge * ridge * 130.0 + n * 16.0 + fine * 3.0)
	# Vorn liegt schon das Gelände der Strecke, darunter bleibt dieses hier verborgen.
	return y - 3.0 * (1.0 - smoothstep(160.0, 205.0, l))


func _river() -> void:
	if sight != "lake":
		super()


func _lake() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := [0.0, 0.55, 0.85, 0.95, 1.12]
	for r: float in rings:
		for n in 49:
			var a := TAU * n / 48.0
			var edge := (1.0 + sin(a * 3.0 + 0.7) * 0.10 + sin(a * 5.0) * 0.05) * r
			# Der Winkel gilt im gestauchten Oval, deshalb zuerst die Richtung in Metern.
			var d := Vector2(cos(a), sin(a))
			d /= Vector2(d.x / 210.0, d.y / 105.0).length()
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(d.x * edge, d.y * edge))
			st.set_uv2(Vector2(clampf((1.0 - r) * 60.0, 0.0, 15.0), 0))
			st.add_vertex(Vector3(d.x * edge, -Track.DEPTH - 5.5, -330.0 + d.y * edge))
	for r in rings.size() - 1:
		for n in 48:
			var v := r * 49 + n
			for i: int in [v, v + 49, v + 1, v + 1, v + 49, v + 50]:
				st.add_index(i)
	_show(st.commit()).material_override = Track.material("water")
	# Eine Insel mit verfallener Burg, dazu ein paar Boote
	var k := Kit.new()
	var stone := Color(0.50, 0.47, 0.43)
	var foot := Vector3(30.0, -Track.DEPTH - 6.0, -345.0)
	k.use(Kit.PLASTER, 0.4, 0.0).blob(foot, Vector3(34.0, 9.0, 24.0), Color(0.36, 0.38, 0.27), 3, 28, 12, 0.10)
	for q: Array in [[Vector3(-12, 0, -4), 4.2, 27.0], [Vector3(11, 0, -6), 3.4, 20.0], [Vector3(9, 0, 8), 3.6, 14.0], [Vector3(-11, 0, 9), 3.0, 9.0]]:
		k.cyl(foot + q[0] + Vector3.UP * (6.0 + q[2] * 0.5), q[1], q[1] * 1.12, q[2], 18, stone)
		for n in 7:
			var a := TAU * n / 7.0
			k.box(foot + q[0] + Vector3(cos(a) * q[1] * 0.86, 6.4 + q[2], sin(a) * q[1] * 0.86), Vector3(1.3, 1.6, 1.3), stone.darkened(0.1), Vector3(0, -a, 0))
	k.cyl(foot + Vector3(-12, 38.0, -4), 0.1, 5.4, 11.0, 18, Color(0.40, 0.17, 0.12))
	for q: Array in [[Vector3(0, 11, -5), Vector3(20, 11, 1.8)], [Vector3(-12, 9, 2.5), Vector3(1.8, 8, 10)], [Vector3(10.5, 10, 1), Vector3(1.8, 9, 11)]]:
		k.box(foot + q[0], q[1], stone.darkened(0.06))
	for q: Vector3 in [Vector3(-70, 0, -290), Vector3(-25, 0, -272), Vector3(105, 0, -310)]:
		var at := q + Vector3.DOWN * (Track.DEPTH + 5.0)
		k.use(Kit.WOOD, 0.3, 0.0).blob(at, Vector3(4.4, 1.2, 1.5), Color(0.38, 0.22, 0.13), 2, 16, 8, 0.0)
		k.rod(at, at + Vector3.UP * 9.0, 0.14, Color(0.30, 0.20, 0.12))
		k.use(Kit.CLOTH, 0.0, 0.0)
		for s: float in [1.0, -1.0]:
			k.tri(at + Vector3(0.2 * s, 8.8, 0), at + Vector3(0.2 * s, 1.8, 0), at + Vector3(3.8 * s, 1.8, 0.6), Color(0.88, 0.84, 0.74), at + Vector3(0, 4, 1.5))
			k.tri(at + Vector3(0.2 * s, 8.8, 0), at + Vector3(0.2 * s, 1.8, 0), at + Vector3(3.8 * s, 1.8, 0.6), Color(0.88, 0.84, 0.74), at + Vector3(0, 4, -1.5))
	_show(k.mesh())


## Drei Bäche stürzen über die Felsstufe, unten steht die Gischt.
func _falls() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mist := Kit.new().use(Kit.CLOTH, 0.0, 0.0)
	var row := 0
	for q: Vector2 in [Vector2(-120, 9), Vector2(12, 15), Vector2(128, 7)]:
		var low := INF
		for n in 15:
			var l := 520.0 - n * 5.5
			# Das Wasser fällt freier als der Hang darunter.
			var y := -INF
			for x: float in [-1.0, 0.0, 1.0]:
				y = maxf(y, _seen(q.x + x * q.y, -l))
			low = minf(low, y)
			for w: float in [-1.0, 0.0, 1.0]:
				st.set_normal(Vector3(0, 0.5, 0.86))
				st.set_uv(Vector2(w * q.y, l * 2.0 + y))
				st.set_uv2(Vector2(0.6 if w == 0.0 else 0.0, 0))
				st.add_vertex(Vector3(q.x + w * q.y * (1.0 + n * 0.02), y + 1.6, -l))
			if n > 0:
				for c in 2:
					var v := row + c
					for i: int in [v - 3, v - 2, v, v - 2, v + 1, v]:
						st.add_index(i)
			row += 3
		for n in 7:
			mist.blob(Vector3(q.x + sin(n * 2.4) * q.y, low + 2.5 + n % 3, -446.0 - cos(n * 1.7) * 7.0), Vector3(7.0, 3.6, 5.0), Color(0.88, 0.92, 0.95), n + 1, 12, 7, 0.1)
	_show(st.commit()).material_override = Track.material("water")
	_show(mist.mesh())


## Höhe des gezeichneten Geländes, also zwischen den Gitterpunkten gerade verbunden.
func _seen(x: float, z: float) -> float:
	var c := clampf(x / CELL + (COLS - 1) * 0.5, 0.0, COLS - 1.01)
	var r := clampf((z + 140.0) / CELL + ROWS - 1, 0.0, ROWS - 1.01)
	var a := int(r) * COLS + int(c)
	var u := c - int(c)
	return lerpf(lerpf(_heights[a], _heights[a + 1], u), lerpf(_heights[a + COLS], _heights[a + COLS + 1], u), r - int(r))


func _rock() -> Color:
	return [Color(0.56, 0.36, 0.22), Color(0.52, 0.26, 0.17), Color(0.46, 0.48, 0.52), Color(0.40, 0.38, 0.34), Color(0.48, 0.40, 0.40)][_biome]


func _arches() -> void:
	var k := Kit.new().use(Kit.PLASTER, 0.5, 0.0)
	for q: Array in [[Vector3(-62, 0, -250), 46.0, 66.0, 0.5], [Vector3(48, 0, -292), 62.0, 92.0, -0.35], [Vector3(165, 0, -268), 34.0, 46.0, 0.8]]:
		var line := PackedVector3Array()
		var thick := PackedFloat32Array()
		var b := Basis(Vector3.UP, q[3])
		for n in 15:
			var u := n / 14.0
			var at: Vector3 = q[0] + b * Vector3(-cos(u * PI) * q[1], 0, sin(n * 1.9) * 2.5)
			at.y = -Track.DEPTH - 12.0 + pow(sin(u * PI), 0.72) * (q[2] + 8.0) + sin(n * 2.7) * 1.6
			line.append(at)
			thick.append(q[1] * lerpf(0.30, 0.15, sin(u * PI)) * (1.0 + sin(n * 3.1) * 0.10))
		k.tube(line, thick, _rock(), 16)
	for n in 9:
		var at := Vector3(-215.0 + n * 52.0 + sin(n * 4.0) * 16.0, -Track.DEPTH - 8.0, -395.0 - cos(n * 2.3) * 42.0)
		var tall := 34.0 + absf(sin(n * 5.0)) * 58.0
		k.tube(PackedVector3Array([at, at + Vector3(1, tall * 0.5, 1), at + Vector3(-1, tall * 0.9, 0), at + Vector3(-1, tall, 0)]), PackedFloat32Array([13.0, 8.5, 9.5, 4.0]), _rock().darkened(0.08 * (n % 3)), 14)
	_show(k.mesh())


## Das Gerippe eines Riesen liegt quer im Tal.
func _bones() -> void:
	var k := Kit.new().use(Kit.CLOTH, 0.1, 0.0)
	var bone := Color(0.80, 0.75, 0.63)
	var ground := -Track.DEPTH - 3.0
	var spine := PackedVector3Array()
	var thick := PackedFloat32Array()
	for n in 27:
		var u := n / 26.0
		spine.append(Vector3(-150.0 + u * 260.0, ground + 5.0 + sin(clampf(u * 1.15, 0.0, 1.0) * PI) * 34.0, -262.0 + sin(u * 4.2) * 24.0))
		thick.append(lerpf(0.8, 3.6, sin(minf(u * 1.3, 1.0) * PI * 0.5)))
	k.tube(spine, thick, bone, 12)
	for n in range(2, 26):
		k.blob(spine[n] + Vector3.UP * thick[n] * 0.9, Vector3(1.5, 3.2, 1.5) * (0.5 + thick[n] * 0.2), bone.darkened(0.05), n, 10, 7, 0.06)
	for n in range(11, 22):
		var wide := 24.0 * sin((n - 9.0) / 14.0 * PI) + 7.0
		for s: float in [-1.0, 1.0]:
			var a := spine[n]
			k.tube(PackedVector3Array([a, a + Vector3(0, 1.0, s * wide * 0.65), a + Vector3(1.5, -(a.y - ground) * 0.45, s * wide), Vector3(a.x + 3.0, ground - 1.0, a.z + s * wide * 0.72)]), PackedFloat32Array([1.9, 1.7, 1.4, 0.7]), bone, 10)
	# Der Schädel mit Kiefer, Augenhöhlen und Zähnen schaut zum Platz herüber.
	var skull := Transform3D(Basis(Vector3.UP, 0.75), Vector3(133.0, ground + 13.0, -246.0))
	k.blob(skull.origin, Vector3(17.0, 12.5, 13.0), bone, 5, 26, 16, 0.03)
	k.blob(skull * Vector3(18, -3, 5), Vector3(15.0, 6.5, 8.5), bone, 6, 22, 12, 0.03)
	k.blob(skull * Vector3(15, -12.5, 5), Vector3(17.0, 3.0, 8.0), bone.darkened(0.06), 7, 22, 10, 0.03)
	for s: float in [-1.0, 1.0]:
		k.blob(skull * Vector3(8.5, 3.5, 3.0 + s * 9.3), Vector3(4.2, 4.2, 3.2), Color(0.10, 0.085, 0.07), 8, 16, 10, 0.0)
		k.blob(skull * Vector3(30, -1.0, 5.0 + s * 3.0), Vector3(2.4, 1.6, 1.3), Color(0.12, 0.10, 0.08), 9, 12, 8, 0.0)
		for n in 7:
			var at := skull * Vector3(11.0 + n * 3.2, -7.5, 5.0 + s * (7.6 - n * 0.55))
			k.cyl(at + Vector3.DOWN * 1.4, 1.0, 0.15, 4.2, 8, bone.lightened(0.12))
	_show(k.mesh())


## Ein Schwarm zieht weite Kreise vor dem Geländer.
func _flock() -> void:
	var k := Kit.new()
	var dark := Color(0.10, 0.10, 0.12)
	k.use(Kit.CLOTH, 0.0, 0.0)
	for up: float in [1.0, -1.0]:
		var mid := Vector3(0.8, -up, 0)
		k.tri(Vector3(0, 0, -0.34), Vector3(0, 0, 0.30), Vector3(0.9, 0.12, 0.08), dark, mid)
		k.tri(Vector3(0, 0, -0.34), Vector3(0.9, 0.12, -0.34), Vector3(0.9, 0.12, 0.08), dark, mid)
		k.tri(Vector3(0.9, 0.12, -0.34), Vector3(1.9, 0.0, 0.22), Vector3(0.9, 0.12, 0.08), dark, mid)
	var wing := k.mesh()
	var b := Kit.new().use(Kit.CLOTH, 0.0, 0.0)
	b.blob(Vector3.ZERO, Vector3(0.16, 0.15, 0.62), dark, 1, 10, 7, 0.0)
	var trunk := b.mesh()
	for n in 11:
		var bird := Node3D.new()
		for s: float in [1.0, -1.0]:
			var m := MeshInstance3D.new()
			m.mesh = wing
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var turn := Node3D.new()
			turn.add_child(m)
			if s < 0.0:
				m.rotation.z = PI
			bird.add_child(turn)
		var body := MeshInstance3D.new()
		body.mesh = trunk
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bird.add_child(body)
		add_child(bird)
		_birds.append(bird)


static var PARTS := {"lookout_yard": _yard, "lookout_sign": _post}


## Einrichtung des Platzes. Ursprung in der Mitte, 44 m neben der Straße, x zeigt zum Tal.
static func _yard() -> ArrayMesh:
	var k := Kit.new()
	var wood := Color(0.42, 0.31, 0.20)
	var dark := Color(0.30, 0.22, 0.15)
	k.use(Kit.WOOD, 0.45, 0.012)
	var rim := RIM - 44.0
	for n in 24:
		var z := -46.0 + n * 4.0
		k.cyl(Vector3(rim, 0.32, z), 0.085, 0.10, 1.1, 10, dark)
		if n < 23:
			for y: float in [0.36, 0.72]:
				k.rod(Vector3(rim - 0.02, y, z), Vector3(rim - 0.02, y + sin(n * 5.0 + y) * 0.03, z + 4.0), 0.055, wood.darkened(0.06 * (n % 3)), 9)
	# Zwei Bänke mit Blick ins Tal
	for z: float in [-4.5, 4.5]:
		for n in 3:
			k.box(Vector3(1.43 + n * 0.16, 0.46, z), Vector3(0.145, 0.05, 1.9), wood.darkened(0.05 * n))
		for n in 2:
			k.box(Vector3(1.30 - n * 0.05, 0.70 + n * 0.18, z), Vector3(0.05, 0.15, 1.9), wood.darkened(0.04 * n), Vector3(0, 0, 0.25))
		for q: float in [-0.75, 0.75]:
			k.box(Vector3(1.60, 0.21, z + q), Vector3(0.42, 0.44, 0.09), dark)
			k.box(Vector3(1.29, 0.62, z + q), Vector3(0.06, 0.65, 0.07), dark, Vector3(0, 0, 0.25))
	# Münzfernrohr
	k.use(Kit.METAL, 0.3, 0.008)
	var steel := Color(0.30, 0.42, 0.46)
	k.cyl(Vector3(2.4, 0.05, 0), 0.24, 0.27, 0.10, 20, steel.darkened(0.3))
	k.cyl(Vector3(2.4, 0.62, 0), 0.055, 0.07, 1.15, 16, steel)
	k.blob(Vector3(2.4, 1.34, 0), Vector3(0.20, 0.17, 0.19), steel, 2, 20, 12, 0.0)
	for z: float in [-0.075, 0.075]:
		k.tube(PackedVector3Array([Vector3(2.14, 1.40, z), Vector3(2.44, 1.36, z), Vector3(2.80, 1.30, z)]), PackedFloat32Array([0.045, 0.06, 0.085]), steel, 16)
		k.use(Kit.PAINT, 0.0, 0.0).cyl(Vector3(2.805, 1.299, z), 0.07, 0.07, 0.012, 16, Color(0.10, 0.16, 0.20), Vector3(0, 0, PI / 2 - 0.16))
		k.use(Kit.METAL, 0.3, 0.008)
	# Feuerstelle mit Steinen, Scheiten und Baumstämmen zum Sitzen
	var fire := Vector3(-3.0, 0, 21.0)
	k.use(Kit.PLASTER, 0.4, 0.01)
	for n in 11:
		var a := TAU * n / 11.0
		k.blob(fire + Vector3(cos(a) * 0.62, 0.08, sin(a) * 0.62), Vector3(0.19, 0.15, 0.16), Color(0.40, 0.38, 0.35).darkened(0.07 * (n % 3)), n + 1, 10, 7, 0.14)
	k.use(Kit.WOOD, 0.7, 0.01)
	for n in 5:
		var a := n * 1.26
		k.rod(fire + Vector3(cos(a) * 0.42, 0.06, sin(a) * 0.42), fire + Vector3(-cos(a) * 0.06, 0.48, -sin(a) * 0.06), 0.055, Color(0.20, 0.13, 0.08), 9)
	for n in 3:
		var a := n * 2.1 + 0.4
		var at := fire + Vector3(cos(a), 0, sin(a)) * 1.45 + Vector3.UP * 0.20
		var along := Vector3(-sin(a), 0, cos(a)) * 0.68
		k.rod(at - along, at + along, 0.20, wood, 14)
	# Laternenpfähle am Geländer
	k.use(Kit.WOOD, 0.4, 0.01)
	for z: float in [-15.0, 15.0]:
		k.cyl(Vector3(rim - 0.3, 1.35, z), 0.06, 0.08, 2.7, 10, dark)
		k.rod(Vector3(rim - 0.3, 2.6, z), Vector3(rim - 0.95, 2.66, z), 0.04, dark, 8)
		k.use(Kit.METAL, 0.3, 0.004).cyl(Vector3(rim - 0.92, 2.50, z), 0.05, 0.15, 0.10, 14, Color(0.12, 0.12, 0.12))
		k.use(Kit.WOOD, 0.4, 0.01)
	return k.mesh()


## Wegweiser mit Pfeil nach rechts und einem kleinen Berg darauf.
static func _post() -> ArrayMesh:
	var k := Kit.new()
	k.use(Kit.WOOD, 0.5, 0.01)
	for x: float in [-0.95, 0.95]:
		k.cyl(Vector3(x, 1.15, 0), 0.07, 0.085, 2.5, 10, Color(0.28, 0.20, 0.13))
	k.use(Kit.PAINT, 0.25, 0.012).box(Vector3(0, 1.75, 0), Vector3(2.5, 1.05, 0.07), Color(0.24, 0.17, 0.11))
	for z: float in [0.045, -0.045]:
		var mid := Vector3(0, 1.8, 0)
		var white := Color(0.92, 0.88, 0.76)
		for q: Array in [[-1.05, -0.35, 2.08], [-0.72, -0.10, 1.98]]:
			k.tri(Vector3(q[0], 1.68, z), Vector3(q[1], 1.68, z), Vector3((q[0] + q[1]) * 0.5, q[2], z), white, mid)
		k.box(Vector3(0.40, 1.84, z), Vector3(0.62, 0.11, 0.012), white)
		k.tri(Vector3(0.66, 2.05, z), Vector3(0.66, 1.63, z), Vector3(1.05, 1.84, z), white, mid)
	return k.mesh()


## Glut und Laternen leuchten immer, nachts fällt es auf.
static func _embers() -> ArrayMesh:
	var k := Kit.new()
	for n in 6:
		var a := n * 1.05
		k.blob(Vector3(-3.0 + cos(a) * 0.17, 0.12 + 0.05 * (n % 2), 21.0 + sin(a) * 0.17), Vector3(0.11, 0.07, 0.10), Color(1.0, 0.36 + 0.10 * (n % 3), 0.08), n + 1, 8, 6, 0.2)
	for n in 4:
		k.cyl(Vector3(-3.0 + sin(n * 2.0) * 0.10, 0.40 + 0.05 * (n % 2), 21.0 + cos(n * 2.0) * 0.10), 0.0, 0.11, 0.55 + 0.14 * (n % 3), 8, Color(1.0, 0.55 + 0.09 * n, 0.14), Vector3(0.12 * sin(n * 3.0), 0, 0.14 * cos(n * 3.0)))
	for z: float in [-15.0, 15.0]:
		k.blob(Vector3(RIM - 44.92, 2.42, z), Vector3(0.075, 0.085, 0.075), Color(1.0, 0.78, 0.42), 1, 12, 8, 0.0)
	return k.mesh(Kit.glow())


static func furnish(root: Node3D, track: Track, f: Dictionary, i0: int, origin: Vector3) -> void:
	var mid: int = f["i"] + LEN / 2
	var post: int = f["i"] + 4
	if mid >= i0 and mid < i0 + Track.ROWS:
		var tf := Transform3D(Basis(Vector3.UP, track.main.head[mid]), track.main.pos[mid] + Track.side(track.main.head[mid]) * 44.0 + Vector3.UP * (HIGH - 0.02) - origin)
		for m: Mesh in [Kit.baked("lookout_yard", _yard), _embers()]:
			var n := MeshInstance3D.new()
			n.mesh = m
			n.transform = tf
			root.add_child(n)
	if post >= i0 and post < i0 + Track.ROWS:
		var n := MeshInstance3D.new()
		n.mesh = Kit.baked("lookout_sign", _post)
		n.transform = Transform3D(Basis(Vector3.UP, track.main.head[post] - 0.12), track.main.pos[post] + Track.side(track.main.head[post]) * 10.9 - origin)
		root.add_child(n)
		for face: float in [0.0, PI]:
			var l := Label3D.new()
			l.text = "AUSSICHT"
			l.font = UI.font()
			l.font_size = 72
			l.pixel_size = 0.0042
			l.outline_size = 0
			l.modulate = Color(0.95, 0.90, 0.78)
			l.position = Vector3(0, 1.43, 0.045 if face == 0.0 else -0.045)
			l.rotation.y = face
			n.add_child(l)
