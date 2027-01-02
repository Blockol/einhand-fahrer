class_name Perils
extends Node3D
## Große Ereignisse: Bahnübergang, Lawine, Windhose, Bach, Holzbrücke, Kühe, verlorene Ladung, Nebelbank und Riesenwelle.
## Ort und Art gehören zur Strecke (track.perils), ausgelöst werden sie beim Host. Alles Weitere folgt aus der Zeit t und ist deshalb bei allen gleich.

## Bahnübergang: Schranken zu, Zug erreicht die Straße, Zug ist durch, Schranken wieder offen
const SHUT := 3.2
const TRAIN := 7.4
const TRAIN_V := 21.0
const TRAIN_LONG := 127.0
const TRAIN_GONE := TRAIN + (TRAIN_LONG + 19.0) / TRAIN_V
const STOP_LINE := 5.6
## Lawine: Vorsprung und Dauer
const SNOW_LEAD := 52.0
const SNOW_TIME := 17.0
## Welle: Sekunden vom Auftauchen bis zum Aufprall
const WAVE_HIT := 2.2
const GIFTS := [["Kleiner Kaktus", "aus der Wüste"], ["Ammonit", "aus dem Canyon"], ["Schneekugel", "aus dem Schnee"], ["Geschnitzte Eule", "aus dem Wald"], ["Kirsch-Bonsai", "aus dem Sakura-Tal"]]
const SAND := Color(0.80, 0.60, 0.38)
const FOAM := Color(0.90, 0.94, 0.93)

var game: Node
## Auf dem Aquädukt schon vor dem Tempo gewarnt?
var _warned := false
static var _puff: ShaderMaterial
static var _swell: ShaderMaterial
static var _wave_mesh: ArrayMesh
static var _gust: MultiMesh
var _built := {}
var _cloud := MultiMeshInstance3D.new()
var _spray := MultiMeshInstance3D.new()
var _wave := MeshInstance3D.new()
var _clumps: Array[MeshInstance3D] = []
var _junk: Array[MeshInstance3D] = []
var _herd: Array[Cow] = []
var _pieces: Array[MeshInstance3D] = []
var _gift := MeshInstance3D.new()
var _gift_shown := -2
## Gischt am Auto: wie stark sie gerade spritzt
var _wet := 0.0
var _clack := 0.0
var _in_water := 0.0
var _was_in := false


static func puff() -> ShaderMaterial:
	if _puff == null:
		_puff = ShaderMaterial.new()
		_puff.shader = load("res://shaders/puff.gdshader")
	return _puff


func _swarm(node: MultiMeshInstance3D, count: int) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var q := QuadMesh.new()
	q.material = puff()
	mm.mesh = q
	mm.instance_count = count
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-90, -20, -90), Vector3(180, 80, 180))
	node.visible = false
	add_child(node)


func _ready() -> void:
	_swarm(_cloud, 130)
	_swarm(_spray, 46)
	if _wave_mesh == null:
		_wave_mesh = _grid()
		_swell = ShaderMaterial.new()
		_swell.shader = load("res://shaders/wave.gdshader")
	_wave.mesh = _wave_mesh
	_wave.material_override = _swell
	_wave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wave.custom_aabb = AABB(Vector3(-15, -5, -35), Vector3(30, 20, 70))
	_wave.visible = false
	add_child(_wave)
	for n in 12:
		_clumps.append(_hidden("snow_clump", _clump))
		_junk.append(_hidden("twist_plank" if n % 3 else "hay", _plank if n % 3 else _hay))
	for n in 7:
		var c := Cow.new()
		c.dress([0, 1, 2, 0, 1, 0, 2][n])
		c.scale = Vector3.ONE * [1.0, 1.06, 0.95, 0.92, 1.0, 1.08, 0.70][n]
		c.visible = false
		add_child(c)
		_herd.append(c)
	for n in 6:
		_pieces.append(_hidden("hay", _hay))
	_gift.visible = false
	add_child(_gift)


## Alle Ballen einer Wolke werden gesammelt und auf einmal übertragen, das ist deutlich schneller als einzeln.
var _balls := PackedFloat32Array()


func _ball(n: int, size: float, at: Vector3, col: Color) -> void:
	var o := n * 16
	if _balls.size() < o + 16:
		_balls.resize(o + 16)
	_balls[o] = size
	_balls[o + 5] = size
	_balls[o + 10] = size
	for q in [1, 2, 4, 6, 8, 9]:
		_balls[o + q] = 0.0
	_balls[o + 3] = at.x
	_balls[o + 7] = at.y
	_balls[o + 11] = at.z
	_balls[o + 12] = col.r
	_balls[o + 13] = col.g
	_balls[o + 14] = col.b
	_balls[o + 15] = col.a


func _flush(mm: MultiMesh) -> void:
	_balls.resize(mm.instance_count * 16)
	mm.buffer = _balls


func _hidden(id: String, make: Callable) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = Kit.baked(id, make)
	m.visible = false
	add_child(m)
	return m


## Laufende Geräusche eines Zuges: [Abspieler, Lautstärke, Ort der Gleise]. Jeder hört sie nach dem eigenen Abstand.
var _noises: Array = []
## So viele Zuggeräusche hat man gehört.
var rang := 0


func _noise(sound: String, db: float, at: float) -> void:
	rang += 1
	var p: AudioStreamPlayer = game.sfx.local(sound, db)
	if p:
		_noises.append([p, p.volume_db, at])
		p.volume_db += fade(at - game.s)


## Wie viel leiser es in dieser Entfernung ist. Vor den Gleisen hört man den Zug weit, dahinter nur noch kurz.
static func fade(ahead: float) -> float:
	return -maxf(ahead - 40.0, 0.0) * 0.07 if ahead > 0.0 else -maxf(-ahead - 12.0, 0.0) * 0.75


func _hear() -> void:
	for n: Array in _noises.duplicate():
		if not is_instance_valid(n[0]) or n[0].is_queued_for_deletion():
			_noises.erase(n)
			continue
		var far := fade(n[2] - game.s)
		n[0].volume_db = n[1] + far
		if far < -45.0:
			n[0].queue_free()
			_noises.erase(n)


func reset() -> void:
	for n: Array in _noises:
		if is_instance_valid(n[0]):
			n[0].queue_free()
	_noises.clear()
	for n: Node3D in _built.values():
		n.queue_free()
	_built.clear()
	for list: Array in [_clumps, _junk, _herd, _pieces]:
		for n: Node3D in list:
			n.visible = false
	for n: Node3D in [_cloud, _spray, _wave, _gift]:
		n.visible = false
	_wet = 0.0
	_in_water = 0.0
	_was_in = false


## Für das Vorbereiten der Shader hinter dem Ladebild.
func show_all(stage: Node3D) -> void:
	var x := -4.0
	for id: String in PARTS:
		var m := MeshInstance3D.new()
		m.mesh = Kit.baked(id, PARTS[id])
		m.position = Vector3(x, 0, -9)
		stage.add_child(m)
		x += 0.5
	# Das Gleis steht als Schwarm im Bild, dafür braucht der Lack eine eigene Shader-Fassung.
	# Einmal im Schein der Innenlampe und zweimal weit weg davon, das sind jeweils andere Fassungen.
	for z: float in [-6.0, -28.0, -60.0]:
		var bed := MultiMeshInstance3D.new()
		bed.multimesh = MultiMesh.new()
		bed.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		bed.multimesh.mesh = Kit.baked("rail_bed", _bed)
		bed.multimesh.instance_count = 1
		bed.multimesh.set_instance_transform(0, Transform3D(Basis.IDENTITY, Vector3(0, -0.5, z)))
		stage.add_child(bed)
	var cow := Cow.new()
	cow.dress(0)
	cow.position = Vector3(-1.4, 0, -4)
	stage.add_child(cow)
	for n in 4:
		var w := MeshInstance3D.new()
		w.mesh = _wave_mesh
		w.material_override = _swell
		w.position = Vector3(1.0, 0, -7 - n * 14)
		w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stage.add_child(w)
		var mm := MultiMeshInstance3D.new()
		mm.multimesh = MultiMesh.new()
		mm.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		mm.multimesh.use_colors = true
		mm.multimesh.mesh = _spray.multimesh.mesh
		mm.multimesh.instance_count = 24
		for i in mm.multimesh.instance_count:
			mm.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(i * 0.1 - 1.2, 1.0, -4 - n * 14)))
			mm.multimesh.set_instance_color(i, FOAM)
		mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stage.add_child(mm)
	_swell.set_shader_parameter("high", 3.0)


func _host() -> bool:
	return not game.coop.guest


func _live() -> bool:
	return game.state in [2, 6]


# --- Einfluss aufs Fahren, beim Host und bei der Vorhersage der Gäste gleich ---

## Steht das Auto im Bach? 0 bis 1
func depth(s: float) -> float:
	var p: Dictionary = game.track.peril("ford", s, 9.0, 9.0)
	if p.is_empty():
		return Places.depth(game.track, s)
	return smoothstep(8.5, 5.5, absf(p["i"] * Track.STEP - s))


## Windhose und Welle schieben und drehen das Auto.
func sway(delta: float) -> void:
	var t: Track = game.track
	var s: float = game.s
	var w := t.peril("wave", s, 30.0, 30.0)
	if not w.is_empty() and w["t"] > WAVE_HIT and w["t"] < WAVE_HIT + 1.6:
		var u: float = w["t"] - WAVE_HIT
		game.pos -= Track.side(t.heading(s)) * w["side"] * 5.2 * sin(u * 9.0) * exp(-u * 2.2) * delta
	var i := t.index(s)
	if t.main.mark[i] in [5, 6]:
		# Seitenwind auf dem Aquädukt und Schienen, die schnelle Autos von einer Seite zur anderen werfen. Hängt nur vom Ort und Tempo ab.
		var v: float = game.vel.length()
		var push := sin(s * 0.043) * sin(s * 0.0171 + 1.0) * 0.50 * clampf(v / 6.0, 0.0, 1.0)
		push += sin(s * 0.19) * clampf((v - 15.0) * 0.13, 0.0, 1.6)
		# Ab etwa 65 km/h verlieren die Räder auf den Schienen den Halt: Der Wagen schlingert, je schneller, desto wilder.
		var wild := clampf((v - 18.0) / 9.0, 0.0, 1.8)
		if wild > 0.0 and t.main.mark[i] == 5:
			push += sin(s * 0.071 + 0.6) * wild * 2.6
			game.head += sin(s * 0.118 + 2.0) * wild * 0.34 * delta
			game._shake = maxf(game._shake, wild * 0.35)
			if wild > 0.25 and not _warned:
				_warned = true
				game.shout("Zu schnell!", "Auf den Schienen verlierst du den Halt, runter vom Gas")
		elif v < 16.0:
			_warned = false
		game.pos += Track.side(t.heading(s)) * push * delta
	var shove := Places.push(t, s, game.vel.length())
	if shove != 0.0:
		game.pos += Track.side(t.heading(s)) * shove * delta
	w = t.peril("twist", s, 40.0, 40.0)
	if not w.is_empty() and w["t"] > 0.0 and w["t"] < 15.0:
		var c := eye(w)
		var d := Vector2(c.x - s, c.y - game.lat)
		var m := smoothstep(19.0, 4.0, d.length())
		if m > 0.0:
			var spin := Vector2(-d.y, d.x).normalized()
			var way := (d.normalized() * 2.0 + spin * 3.4) * m
			game.pos += (Track.dir(t.heading(s)) * way.x * 0.5 + Track.side(t.heading(s)) * way.y) * delta
			game.swing = clampf(game.swing + spin.y * m * 1.5 * delta, -0.9, 0.9)


## Was gerade beweglich im Weg steht: [Ort, Richtung, halbe Größe, Name]
func solids() -> Array:
	var out := []
	var p: Dictionary = game.track.peril("cows", game.s, 45.0, 45.0)
	if not p.is_empty():
		for n in _herd.size():
			var c := cow_at(p, n)
			if absf(c.y) < 9.5:
				out.append([game.track.at(c.x, c.y), game.track.heading(c.x) + c.z, Vector2(0.42, 1.15) * _herd[n].scale.x, "eine Kuh"])
	return out


# --- Bild für Bild ---

func update(delta: float) -> void:
	var t: Track = game.track
	var s: float = game.s
	_hear()
	var seen := {}
	var alive := {}
	_cloud.visible = false
	for p in t.perils:
		var from: float = p["i"] * Track.STEP
		var to: float = from + p["len"] * Track.STEP
		if from - s > 330.0 or s - to > 90.0:
			continue
		var kind: String = p["kind"]
		if p["t"] > 0.0:
			p["t"] += delta
		if kind in ["rail", "ford", "bridge", "mist"]:
			alive[p["i"]] = true
			if not _built.has(p["i"]):
				_built[p["i"]] = _build(p, from)
			var home: Node3D = _built[p["i"]]
			home.position = t.at(from, 0.0)
		if seen.has(kind):
			continue
		seen[kind] = true
		match kind:
			"rail":
				_rail(p, from, delta)
			"slide":
				_slide(p, from)
			"twist":
				_twist(p, from, delta)
			"ford":
				_ford(p, from, delta)
			"bridge":
				_bridge(p, from, to)
			"cows":
				_cows(p, from)
			"load":
				_load(p, from)
			"mist":
				_mist(p)
			"wave":
				_surge(p, from)
			"place":
				_place(p, from, to)
	for i: int in _built.keys():
		if not alive.has(i):
			_built[i].queue_free()
			_built.erase(i)
	for pair: Array in [["slide", _clumps], ["twist", _junk], ["cows", _herd], ["load", _pieces]]:
		if not seen.has(pair[0]):
			for n: Node3D in pair[1]:
				n.visible = false
	if not seen.has("wave"):
		_wave.visible = false
	_splash(delta)
	_show_gift()


## Einmal zählen, wenn das Auto heil vorbei ist.
func _passed(p: Dictionary, at: float, id: String) -> bool:
	if not _host() or p.get("past", false) or game.s < at or not _live():
		return false
	p["past"] = true
	if id != "":
		game.tally(id)
	return true


func _warn(p: Dictionary, title: String, text: String) -> void:
	if _host() and not p.get("told", false):
		p["told"] = true
		game.shout(title, text)


# --- Bahnübergang ---

## Wie weit die Schranken unten sind, 0 bis 1.
static func gate(t: float) -> float:
	if t <= 0.0:
		return 0.0
	return smoothstep(1.2, SHUT, t) * (1.0 - smoothstep(TRAIN_GONE + 0.3, TRAIN_GONE + 2.0, t))


func _rail(p: Dictionary, at: float, delta: float) -> void:
	var home: Node3D = _built[p["i"]]
	var ahead: float = at - game.s
	var v: float = game.vel.length()
	if _host() and p["t"] <= 0.0 and ahead > 24.0 and v > 1.0 and ahead < 48.0 + v * 4.3 and _live():
		p["t"] = 0.001
		game.shout("Ein Zug kommt!", "Warte vor der Schranke, oder schaffst du es noch?", true)
	var t: float = p["t"]
	for n: Array in [["bell", 0.0, "bell_rail", -4.0], ["horn_a", 3.4, "trainhorn", -5.0], ["horn_b", 6.0, "trainhorn", 0.0], ["roll", 5.2, "train", 2.0]]:
		if t > n[1] and t < n[1] + 1.0 and not p.has(n[0]):
			p[n[0]] = true
			if ahead > -45.0:
				_noise(n[2], n[3], at)
	var shut := gate(t)
	var arms: Array = home.get_meta("arms")
	for n in 2:
		var arm: Node3D = arms[n]
		if n == 0 and int(p["a"]) & 1:
			# Durchbrochen: fliegt davon und bleibt liegen.
			var fly: float = home.get_meta("fly", 0.0) + delta
			home.set_meta("fly", fly)
			arm.position = home.get_meta("hinge") + Vector3(-1.5 * minf(fly, 0.9), maxf(3.4 * fly - 4.9 * fly * fly, -0.85), -7.0 * minf(fly, 0.9))
			arm.rotation = Vector3(0, minf(fly, 0.9) * 2.6, 0)
		else:
			arm.rotation.z = (1.0 - shut) * 1.42 * (-1.0 if n == 0 else 1.0) + sin(t * 23.0) * 0.012 * float(shut > 0.05 and shut < 0.98)
	var on := t > 0.0 and t < TRAIN_GONE + 0.6
	var lamps: Array = home.get_meta("lamps")
	for n in lamps.size():
		(lamps[n] as Node3D).visible = on and (fmod(t, 1.0) < 0.5) == (n % 2 == 0)
	var side: float = p["side"]
	var nose: float = side * (Track.EDGE - (t - TRAIN) * TRAIN_V)
	var train: Array = home.get_meta("train")
	var tail := 0.0
	for n in train.size():
		var car: Node3D = train[n]
		var long: float = car.get_meta("long")
		var mid: float = nose + side * (tail + long * 0.5)
		tail += long + 0.7
		car.visible = t > 0.0 and absf(mid) < 150.0
		car.position = Vector3(mid, 0.10, 0.0) + Vector3(0, sin(t * 11.0 + n * 2.0) * 0.012, 0)
		car.rotation = Vector3(0, side * PI / 2, sin(t * 7.0 + n) * 0.006)
	if t > TRAIN - 1.0 and t < TRAIN_GONE and absf(ahead) < 70.0:
		game._shake = maxf(game._shake, 0.16 * (1.0 - absf(ahead) / 70.0))
	if not _host():
		return
	var nose_s: float = game.s + game._half().y
	if shut > 0.55 and not int(p["a"]) & 1 and nose_s > at - STOP_LINE and nose_s < at - STOP_LINE + 3.0 and v > 2.5 and game.lat > 0.0:
		p["a"] = float(int(p["a"]) | 1)
		game._crash(4.0, "die Schranke")
		Sfx.play("plank")
	var hits: bool = t > TRAIN and t < TRAIN_GONE and absf(ahead) < game._half().y + 1.5 and not int(p["a"]) & 2 and side * (game.lat - nose) > -game._half().x and side * (game.lat - nose) < TRAIN_LONG
	if hits and game.state in [2, 3, 6]:
		p["a"] = float(int(p["a"]) | 2)
		Sfx.play("crash")
		game._die("Der Güterzug war schneller als du")
	if _passed(p, at + 6.0, "train") and t > SHUT and t < TRAIN + 0.6 and not int(p["a"]) & 2:
		game.money += 2
		Sfx.play("coin")
		game.shout("Gerade noch vor dem Zug!", "Das gibt $2")


# --- Lawine ---

## Vorderkante der Lawine in Streckenmetern.
static func snow_front(p: Dictionary, t: float) -> float:
	var ramp := minf(t, 4.0)
	return p["i"] * Track.STEP - SNOW_LEAD + 9.0 * t + 1.2 * ramp * ramp + 9.6 * maxf(t - 4.0, 0.0)


func _slide(p: Dictionary, at: float) -> void:
	var s: float = game.s
	var track: Track = game.track
	if _host() and p["t"] <= 0.0 and s > at and s < at + 40.0 and _live() and game.vel.length() > 3.0:
		p["t"] = 0.001
		Sfx.play("avalanche", 2.0)
		game.shout("Eine Lawine!", "Sie kommt von hinten. Gib Gas!")
	var t: float = p["t"]
	# a merkt sich, wann sie das Auto erreicht hat.
	var fade := 1.0 - smoothstep(SNOW_TIME - 1.5, SNOW_TIME + 1.5, t)
	if p["a"] > 0.0:
		fade = 1.0 - smoothstep(p["a"] + 1.2, p["a"] + 4.0, t)
	var on := t > 0.0 and fade > 0.0
	_cloud.visible = _cloud.visible or on
	if t > 0.0 and (fade <= 0.0 or s > at + (p["len"] + 12) * Track.STEP) and p["a"] <= 0.0 and _host() and not p.get("past", false):
		p["past"] = true
		if _live():
			game.money += 2
			Sfx.play("coin")
			game.tally("slide")
			game.shout("Der Lawine entkommen!", "Das gibt $2")
	if not on:
		for c in _clumps:
			c.visible = false
		return
	var front := snow_front(p, t)
	var gap := s - front
	game._shake = maxf(game._shake, 0.42 * smoothstep(70.0, 5.0, gap) * fade)
	if _host() and gap < game._half().y + 1.0 and p["a"] <= 0.0 and t < SNOW_TIME and game.state in [2, 3, 6]:
		p["a"] = t
		game.vel *= 0.35
		game.cockpit.totals.x += 0.65
		game._crash(9.6, "eine Lawine", Track.dir(game.head))
		game.shout("Verschüttet!", "Wisch den Schnee von der Scheibe", true)
	_cloud.position = track.at(clampf(front, 8.0, INF), 0.0)
	_cloud.rotation.y = 0.0
	var mm := _cloud.multimesh
	for n in mm.instance_count:
		var f := n / float(mm.instance_count)
		var h1 := fposmod(n * 0.6180, 1.0)
		var h2 := fposmod(n * 0.7549, 1.0)
		var roll := fposmod(t * (0.35 + h2 * 0.3) + h1, 1.0)
		# Vorn niedrig und quellend, dahinter türmt sie sich auf.
		var back := f * 30.0
		var ds := front - back + sin(t * 1.7 + n) * 1.6
		var lat := (h1 * 2.0 - 1.0) * (15.0 + f * 9.0)
		var size := lerpf(4.0, 13.0, f) * lerpf(0.7, 1.15, roll) * (0.4 + 0.6 * minf(t / 2.0, 1.0))
		var up := lerpf(0.9, 15.0, f * sqrt(h2)) + sin(roll * PI) * 1.8
		_ball(n, size, track.at(maxf(ds, 4.0), lat) - _cloud.position + Vector3.UP * up, Color(0.94, 0.96, 1.0, 0.97 * fade * sin(clampf(roll, 0.14, 0.86) * PI)))
	_flush(mm)
	for n in _clumps.size():
		var c := _clumps[n]
		c.visible = p["a"] <= 0.0
		var lat := (fposmod(n * 0.618, 1.0) * 2.0 - 1.0) * 10.0
		var size := 0.5 + fposmod(n * 0.37, 1.0) * 1.0
		var ds := front + 1.5 + sin(t * 1.3 + n * 2.0) * 2.5
		c.position = track.at(maxf(ds, 4.0), lat) + Vector3.UP * (size * 0.55 + absf(sin(t * 3.1 + n * 1.9)) * 0.9)
		c.basis = Basis(Vector3.UP, track.heading(ds)) * Basis(Vector3.RIGHT, -t * (7.0 + n % 3) + n) * Basis.from_scale(Vector3.ONE * size)


# --- Windhose ---

## Fuß der Windhose: Strecke und seitliche Lage.
static func eye(p: Dictionary) -> Vector2:
	var t: float = p["t"]
	return Vector2(p["i"] * Track.STEP + sin(t * 0.9 + p["seed"]) * 7.0, p["side"] * (43.0 - 6.4 * t) + sin(t * 1.7) * 2.0)


func _twist(p: Dictionary, at: float, delta: float) -> void:
	var track: Track = game.track
	var ahead: float = at - game.s
	var v: float = game.vel.length()
	if _host() and p["t"] <= 0.0 and ahead > 20.0 and v > 5.0 and ahead < 24.0 + v * 6.2 and _live():
		p["t"] = 0.001
		Sfx.play("twister", 1.0)
		game.shout("Eine Windhose!", "Halt das Lenkrad fest, sie zieht über die Straße", true)
	var t: float = p["t"]
	var on := t > 0.0 and t < 15.5
	_cloud.visible = _cloud.visible or on
	for j in _junk:
		j.visible = on
	if t > 15.0 and _host() and not p.get("past", false):
		p["past"] = true
	if not on:
		return
	var c := eye(p)
	var ground := track._height(track.main, track.index(c.x), signf(c.y), maxf(absf(c.y) - Track.EDGE, 0.0)) if absf(c.y) > Track.EDGE else 0.0
	_cloud.position = track.at(c.x, c.y) + Vector3.UP * ground
	_cloud.rotation.y = 0.0
	var fade := smoothstep(0.0, 1.6, t) * (1.0 - smoothstep(13.0, 15.5, t))
	var mm := _cloud.multimesh
	for n in mm.instance_count:
		var f := n / float(mm.instance_count)
		var skirt := n % 5 == 0
		var h := 0.0 if skirt else pow(f, 1.15) * 36.0
		var r := (2.6 + 3.2 * fposmod(n * 0.618, 1.0)) if skirt else 1.1 + h * 0.25
		var a := n * 2.39996 - t * (6.5 - h * 0.09)
		var bend := Vector3(sin(t * 0.8 + h * 0.10), 0, cos(t * 0.6 + h * 0.09)) * h * 0.10
		var size := (2.3 if skirt else 2.3 + h * 0.24) * (0.85 + 0.3 * sin(n * 1.7))
		_ball(n, size, Vector3(cos(a) * r, h + (0.8 if skirt else 0.5), sin(a) * r) + bend, Color(SAND.darkened(0.24 + 0.20 * fposmod(n * 0.37, 1.0)), (0.50 if skirt else lerpf(0.92, 0.55, f)) * fade))
	_flush(mm)
	for n in _junk.size():
		var h := 1.2 + n * 1.35 + sin(t * 1.1 + n) * 0.9
		var r := 2.3 + h * 0.26
		var a := n * 1.9 - t * (4.6 - n * 0.12)
		_junk[n].position = _cloud.position + Vector3(cos(a) * r, h, sin(a) * r)
		_junk[n].rotation = Vector3(t * 5.0 + n, t * 3.1, n * 1.3)
		_junk[n].scale = Vector3.ONE * (0.75 if n % 3 == 0 else 1.0) * maxf(fade, 0.01)
	var near := smoothstep(20.0, 4.0, Vector2(c.x - game.s, c.y - game.lat).length())
	if near > 0.0:
		game._shake = maxf(game._shake, near * 0.55)
		if _host():
			game.cockpit.totals.y += near * 0.16 * delta


# --- Bach ---

func _ford(p: Dictionary, at: float, delta: float) -> void:
	var s: float = game.s
	var v: float = game.vel.length()
	if at - s < 75.0 and at - s > 20.0 and v > 5.0:
		_warn(p, "Ein Bach auf der Straße", "Nicht zu schnell, sonst rutschst du. Nicht zu langsam, sonst säuft der Motor ab")
	var deep := depth(s)
	var inside := deep > 0.5
	if inside and not _was_in and v > 4.0 and _host():
		Sfx.play("plash", minf(v * 0.4, 9.0) - 8.0, randf_range(0.92, 1.05))
		game.cockpit.totals.z += clampf(v / 30.0, 0.1, 0.8)
		game.jobs.bump(v * 0.25)
	_was_in = inside
	_wet = maxf(_wet, deep * clampf(v / 13.0, 0.0, 1.5))
	if not _host():
		return
	_in_water = _in_water + delta if inside and v < 3.5 and game.engine_on and p["a"] == 0.0 and _live() else 0.0
	if _in_water > 1.1:
		_in_water = 0.0
		p["a"] = 1.0
		game.engine_on = false
		Sfx.play("gulp", 2.0, 0.6)
		game.shout("Der Motor ist abgesoffen", "Dreh den Zündschlüssel, dann springt er wieder an", true)
	_passed(p, at + 12.0, "ford")


# --- Besondere Strecken ---

func _place(p: Dictionary, from: float, to: float) -> void:
	var s: float = game.s
	var v: float = game.vel.length()
	if from - s < 80.0 and s < from and v > 4.0:
		_warn(p, Places.TELL[p["task"]][0], Places.TELL[p["task"]][1])
	if p["task"] == "bed":
		var deep := Places.depth(game.track, s)
		_wet = maxf(_wet, deep * 1.3 * clampf(v / 13.0, 0.0, 1.2))
	elif p["task"] == "hang" and s > from and s < to and absf(s - _clack) > 2.6 and v > 0.8:
		_clack = s
		game.sfx.local("plank", clampf(v * 0.45 - 10.0, -9.0, 0.0), randf_range(0.8, 1.05))
	_passed(p, to, "place")


# --- Holzbrücke ---

func _bridge(p: Dictionary, from: float, to: float) -> void:
	var s: float = game.s
	var v: float = game.vel.length()
	if from - s < 110.0 and from - s > 30.0 and v > 5.0:
		_warn(p, "Alte Holzbrücke", "Sie ist schmal. Halt dich in der Mitte")
	var on := s > from - 1.5 and s < to + 1.5
	var deck: Node3D = _built[p["i"]].get_meta("deck")
	var load := smoothstep(from - 6.0, from + 6.0, s) * smoothstep(to + 6.0, to - 6.0, s)
	var time := Coop.now() * 0.001
	deck.rotation.z = sin(time * 2.3) * 0.004 + sin(time * 9.0) * 0.0035 * load * minf(v / 10.0, 1.0)
	deck.position.y = -0.05 * load + sin(time * 13.0) * 0.012 * load * minf(v / 10.0, 1.0)
	# Bohlen klappern im Takt des Wegs.
	if on and absf(s - _clack) > 2.6 and v > 0.8:
		_clack = s
		game.sfx.local("plank", clampf(v * 0.45 - 10.0, -9.0, 0.0), randf_range(0.86, 1.14))
	_passed(p, to + 4.0, "bridge")


# --- Kühe ---

## Kuh n: Strecke, seitliche Lage, Blickrichtung zur Straße
static func cow_at(p: Dictionary, n: int) -> Vector3:
	var h := fposmod(p["seed"] * 0.137 + n * 0.618, 1.0)
	var lat: float = [-6.4, -3.4, -0.6, 1.9, 4.5, 7.1, 3.1][n] + (h - 0.5) * 1.1
	var s: float = p["i"] * Track.STEP + [-1.0, 2.6, -3.2, 1.0, -1.6, 2.4, 4.6][n] + (h - 0.5) * 1.6
	var turn := h * TAU
	# Jede geht auf ihrer Seite von der Straße, die mittleren zuletzt.
	var way := -1.0 if n < 3 else 1.0
	var pace: float = 1.9 if p["a"] < 1.5 else 3.2
	var u: float = maxf(p["t"] - 0.25 - (9.0 - absf(lat)) * 0.10, 0.0)
	var goal := 12.5 + h * 4.0
	var gone := minf(u * pace, goal - absf(lat) if signf(lat) == way else goal + absf(lat))
	var face := -way * PI / 2
	return Vector3(s + sin(gone * 0.5 + n) * 0.25 * minf(gone, 1.0), lat + way * gone, lerp_angle(turn, face, smoothstep(0.0, 0.9, u)))


## Ist die Straße noch versperrt?
static func blocked(p: Dictionary) -> bool:
	return p["t"] < (7.4 if p["a"] < 1.5 else 4.8)


func honk(loud: bool) -> void:
	var p: Dictionary = game.track.peril("cows", game.s, 85.0 if loud else 55.0, 0.0)
	if p.is_empty() or p["t"] > 0.0:
		return
	p["t"] = 0.001
	p["a"] = 2.0 if loud else 1.0
	game.tally("cows")


func _cows(p: Dictionary, at: float) -> void:
	var ahead: float = at - game.s
	if ahead < 120.0 and ahead > 10.0:
		_warn(p, "Kühe auf der Straße", "Brems und hup, damit sie Platz machen")
	if _host() and p["t"] <= 0.0 and absf(ahead) < 60.0 and fmod(Coop.now() * 0.001, 7.0) < 0.02 and not p.get("lowed", false):
		p["lowed"] = true
		Sfx.play("moo", -7.0, randf_range(0.85, 1.0))
	# Erst hier statt beim Hupen: Was ein Gast auslöst, bekäme er sonst selbst nicht zu hören.
	if _host() and p["t"] > 0.1 and not p.get("answered", false):
		p["answered"] = true
		Sfx.play("moo", 0.0, randf_range(0.92, 1.05))
	var track: Track = game.track
	for n in _herd.size():
		var c := cow_at(p, n)
		var cow := _herd[n]
		var out := absf(c.y) - Track.EDGE
		var y := track._height(track.main, track.index(c.x), signf(c.y), out) if out > 0.0 else 0.0
		var there := track.at(c.x, c.y) + Vector3.UP * y
		var moved := cow.position.distance_to(there)
		cow.gait = move_toward(cow.gait, 1.0 if cow.visible and p["t"] > 0.0 and moved > 0.003 and moved < 0.5 else 0.0, 0.06)
		cow.position = there
		cow.rotation.y = track.heading(c.x) + c.z
		cow.visible = true


# --- Verlorene Ladung ---

const SLOTS := [Vector3(-0.42, 0.98, 1.05), Vector3(0.42, 0.98, 1.05), Vector3(0.0, 1.62, 1.1), Vector3(-0.42, 0.98, 1.95), Vector3(0.42, 0.98, 1.95), Vector3(0.0, 1.62, 1.95)]


## Wo ein gefallenes Stück u Sekunden nach dem Abwurf liegt: Strecke, Seite, Höhe
static func piece_at(d: Array, u: float) -> Vector3:
	var slow := 1.0 - exp(-u / 0.75)
	return Vector3(d[0] + d[2] * 0.75 * slow, d[1] + d[5] * slow, absf(cos(minf(u * 2.9, PI * 2.5))) * 1.25 * exp(-u * 1.5) if u < 2.7 else 0.0)


func _load(p: Dictionary, at: float) -> void:
	var s: float = game.s
	var v: float = game.vel.length()
	var barrels: bool = int(p["seed"]) % 2 == 1
	if _host() and p["t"] <= 0.0 and s > at and s < at + 60.0 and v > 7.0 and game.state == 2:
		var free := true
		for c in game.traffic.cars:
			free = free and (absf(c["s"] - s - 72.0) > 15.0 or c["dir"] < 0 or c["alt"])
		if free:
			var car: Dictionary = game.traffic.spawn("loader", s + 72.0, 5.6 if game.lat > 3.2 else 2.4, clampf(v, 12.0, 18.0), 1, "pickup")
			car["alt"] = false
			p["a"] = float(car["id"])
			p["t"] = 0.001
	var car := {}
	for c in game.traffic.cars:
		if p["t"] > 0.0 and c["id"] == int(p["a"]):
			car = c
	var drops: Array = p["drops"]
	var t: float = p["t"]
	if _host() and not car.is_empty() and drops.size() < SLOTS.size() and t > 2.2 + drops.size() * 0.75 and car["stun"] <= 0.0 and car["v"] > 4.0:
		var way := [0.6, -1.5, 1.7, -0.3, -2.0, 1.2][(drops.size() + int(p["seed"])) % 6] as float
		drops.append([car["s"] - 3.2, car["lat"], car["v"], t, 0.0, way])
		Sfx.play("barrel" if barrels else "bump", -5.0 if barrels else -9.0, randf_range(0.9, 1.1))
		if drops.size() == 1:
			game.shout("Der verliert seine Ladung!", "Weich den " + ("Fässern" if barrels else "Strohballen") + " aus", true)
		if drops.size() == SLOTS.size():
			car["kind"] = "normal"
	var track: Track = game.track
	for n in _pieces.size():
		var m := _pieces[n]
		var want := Kit.baked("barrel", _barrel) if barrels and not m.has_meta("barrel") else null
		if barrels != m.has_meta("barrel"):
			m.mesh = want if want else Kit.baked("hay", _hay)
			if barrels:
				m.set_meta("barrel", true)
			else:
				m.remove_meta("barrel")
		if n >= drops.size():
			# Noch auf der Ladefläche. Zuletzt geladen fällt zuerst.
			m.visible = not car.is_empty()
			if m.visible:
				var node: Node3D = car["node"]
				m.global_transform = node.global_transform * Transform3D(Basis(Vector3.UP, PI / 2 if n % 2 else 0.0), SLOTS[SLOTS.size() - 1 - n] + Vector3(0, absf(sin(t * 9.0 + n)) * 0.03, 0))
			continue
		var d: Array = drops[n]
		var u: float = t - d[3]
		if d[4] > 0.0:
			# Getroffen: platzt auf oder fliegt davon.
			var w: float = m.get_meta("hit", 0.0) + get_process_delta_time()
			m.set_meta("hit", w)
			m.visible = barrels and w < 3.0
			if m.visible:
				m.position += (Track.dir(track.heading(s)) * 9.0 + Vector3.UP * (4.5 - 9.8 * w)) * get_process_delta_time()
				m.rotate_x(-get_process_delta_time() * 9.0)
			continue
		m.set_meta("hit", 0.0)
		m.visible = true
		var q := piece_at(d, u)
		var spin := (1.0 - exp(-u / 0.75))
		m.position = track.at(q.x, q.y) + Vector3.UP * (q.z + (0.30 if barrels else 0.27))
		m.basis = Basis(Vector3.UP, track.heading(q.x) + d[5] * spin * 0.8) * (Basis(Vector3.RIGHT, -spin * d[2] * 2.2) * Basis(Vector3.BACK, PI / 2) if barrels else Basis(Vector3.RIGHT, -spin * TAU))
		if not _host() or u < 0.25 or q.z > 0.9:
			continue
		var ds := absf(q.x - s)
		if ds < game._half().y + 0.45 and absf(q.y - game.lat) < game._half().x + 0.40 and v > 1.0:
			d[4] = 1.0
			if barrels:
				Sfx.play("barrel", 2.0)
				game._crash(v * 0.42, "ein Fass")
				game.vel *= 0.85
			else:
				game._shake = maxf(game._shake, 0.45)
				game.cockpit.totals.y += 0.14
				Sfx.play("bump", -3.0, 0.8)
				game.vel *= 0.82
				game.jobs.bump(3.5)
			continue
		for c in game.traffic.cars:
			if c != car and not c["alt"] and absf(c["s"] - q.x) < 2.6 and absf(c["lat"] - q.y) < 1.3:
				d[4] = 1.0


# --- Nebelbank ---

func _mist(p: Dictionary) -> void:
	if game.s > p["i"] * Track.STEP - 10.0:
		_warn(p, "Dichter Nebel", "Taste dich vor. Hier könnte etwas auf der Straße stehen")
	var home: Node3D = _built[p["i"]]
	var on := fmod(Coop.now() * 0.001, 0.9) < 0.45
	for l: Node3D in home.get_meta("lamps"):
		l.visible = on
	_passed(p, (p["i"] + p["len"]) * Track.STEP, "mist")


## Liegengebliebener Wagen in der Nebelbank: Strecke und Seite
static func wreck(p: Dictionary) -> Vector2:
	# Verhüllt der Nebel ein anderes Ereignis, steht dort kein Wagen: Er stünde sonst mitten darin.
	if p.get("bare", false):
		return Vector2(-99999.0, 6.0)
	return Vector2((p["i"] + 19 + p["seed"] % 7) * Track.STEP, 6.0 if p["seed"] % 3 else 2.4)


# --- Riesenwelle ---

func _surge(p: Dictionary, at: float) -> void:
	var track: Track = game.track
	var ahead: float = at - game.s
	var v: float = game.vel.length()
	if _host() and p["t"] <= 0.0 and v > 6.0 and ahead > 2.0 and ahead < 3.0 + v * WAVE_HIT and not game.airborne() and _live():
		p["t"] = 0.001
		Sfx.play("wave", 2.0)
	var t: float = p["t"]
	_wave.visible = t > 0.0 and t < 4.0
	if not _wave.visible:
		return
	_cloud.visible = true
	var side: float = p["side"]
	var i: int = p["i"]
	# Läuft vom See heran, überschlägt sich an der Leitplanke und zerläuft auf der Straße.
	var lat := lerpf(Track.EDGE + 30.0, Track.EDGE + 1.0, clampf(t / WAVE_HIT, 0.0, 1.0)) if t < WAVE_HIT else lerpf(Track.EDGE + 1.0, -1.0, 1.0 - exp(-(t - WAVE_HIT) * 2.6))
	var level := track.main.level[i] - track.main.pos[i].y
	_wave.position = track.at(at, side * lat) + Vector3.UP * lerpf(level, 0.05, smoothstep(1.3, WAVE_HIT, t))
	_wave.rotation.y = track.heading(at) + (0.0 if side > 0.0 else PI)
	# Gischt weht vom Kamm und spritzt beim Aufprall hoch.
	_cloud.transform = _wave.transform
	var burst := clampf((t - WAVE_HIT + 0.25) / 1.3, 0.0, 1.0)
	var tall := 5.4 * smoothstep(0.0, 1.6, t)
	var mm := _cloud.multimesh
	for n in mm.instance_count:
		var h1 := fposmod(n * 0.6180, 1.0)
		var h2 := fposmod(n * 0.7549, 1.0)
		var z := (n / float(mm.instance_count) * 2.0 - 1.0) * 25.0
		var ends := 1.0 - smoothstep(0.45, 1.0, absf(z) / 30.0)
		var u := fposmod(t * (0.9 + h1) + h2, 1.0)
		var up := tall * ends * (0.95 + 0.22 * u)
		var x := -1.2 - u * 2.2
		var fade := (1.0 - u) * ends * smoothstep(0.5, 1.4, t)
		if burst > 0.0:
			up = tall * ends * (1.0 - burst * burst) * (0.5 + h1) + 0.4
			x = -1.0 - burst * (3.0 + h2 * 9.0)
			fade = (1.0 - burst) * ends
		_ball(n, lerpf(0.7, 2.3, burst if burst > 0.0 else u) * (0.7 + h2 * 0.8), Vector3(x, up, z), Color(FOAM, 0.75 * fade))
	_flush(mm)
	_swell.set_shader_parameter("high", 7.0 * smoothstep(0.0, 1.6, t) * lerpf(1.0, 0.0, smoothstep(WAVE_HIT - 0.05, WAVE_HIT + 0.9, t)))
	_swell.set_shader_parameter("dry", smoothstep(WAVE_HIT + 0.5, 4.0, t))
	_swell.set_shader_parameter("curl", smoothstep(1.0, WAVE_HIT, t))
	if absf(ahead) < 28.0 and t > WAVE_HIT - 0.1 and t < WAVE_HIT + 0.9:
		_wet = maxf(_wet, 1.9 * (1.0 - (t - WAVE_HIT) * 0.8))
	if _host() and t > WAVE_HIT and p["a"] == 0.0:
		p["a"] = 1.0
		if absf(ahead) < 28.0:
			game._shake = maxf(game._shake, 0.95)
			game.cockpit.totals.z += 0.85
			game.jobs.bump(3.0)


## Gischt rund ums Auto, rechnet jeder aus der Uhr.
func _splash(delta: float) -> void:
	_wet = move_toward(_wet, 0.0, delta * 2.4)
	_spray.visible = _wet > 0.03
	if not _spray.visible:
		return
	_spray.global_transform = Transform3D(Basis(Vector3.UP, game.head), game.pos)
	var mm := _spray.multimesh
	var time := Coop.now() * 0.001
	for n in mm.instance_count:
		var u := fposmod(time * 1.7 + n / float(mm.instance_count), 1.0)
		var side := -1.0 if n % 2 else 1.0
		var h := fposmod(n * 0.618, 1.0)
		var far := (0.9 + h * 2.4) * u * _wet
		var at := Vector3(side * (0.95 + far), 0.1 + (3.4 * u - 3.5 * u * u) * (0.7 + h) * _wet, lerpf(-1.7, 0.4, h) + u * 2.4)
		_ball(n, lerpf(0.35, 1.5, u) * minf(_wet, 1.4), at, Color(FOAM, 0.85 * (1.0 - u) * minf(_wet * 1.5, 1.0)))
	_flush(mm)


# --- Andenken ---

func gift_at(b: Dictionary) -> Vector3:
	return game.track.bay_frame(b["i"]) * Vector3(0.02, 0.785, -0.35)


func has_gift(b: Dictionary) -> bool:
	return not b.is_empty() and b["kind"] == "empty" and b["gift"] >= 0 and b["st"] == 0


func _show_gift() -> void:
	var best := {}
	for b in game.track.bays:
		if has_gift(b) and b["i"] < game.track.main.pos.size() - 2 and absf(b["i"] * Track.STEP - game.s) < 120.0:
			best = b
			break
	_gift.visible = not best.is_empty()
	if not _gift.visible:
		return
	if _host() and game.state == 2 and absf(best["i"] * Track.STEP - game.s) < 12.0 and game.vel.length() < 6.0 and game.lat > 9.0 and not best.get("told", false):
		best["told"] = true
		game.shout("Da liegt etwas auf dem Tisch", "Steig rechts aus und nimm es mit", true)
	if _gift_shown != best["gift"]:
		_gift_shown = best["gift"]
		_gift.mesh = Kit.baked("keep_%d" % _gift_shown, _keep.bind(_gift_shown))
	_gift.position = gift_at(best)
	_gift.rotation.y = game.track.main.head[best["i"]] - PI / 2
	_gift.scale = Vector3.ONE * 1.7


# --- Aufbau ---

func _part(home: Node3D, id: String, at: Vector3, turn := 0.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = Kit.baked(id, PARTS[id])
	m.position = at
	m.rotation.y = turn
	home.add_child(m)
	return m


func _glow(to: Node3D, at: Vector3, r: float, col: Color) -> MeshInstance3D:
	var k := Kit.new()
	k.cyl(at, r, r, 0.05, 16, col, Vector3(PI / 2, 0, 0))
	return k.node(to, Vector3.ZERO, Kit.glow())


func _write(to: Node3D, text: String, at: Vector3, size: float) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = UI.font()
	l.font_size = 90
	l.pixel_size = size
	l.outline_size = 0
	l.modulate = Color(0.10, 0.09, 0.08)
	l.position = at
	to.add_child(l)


## Gelbes Warnschild am rechten Rand, back Meter davor.
func _sign(home: Node3D, from: float, back: float, text: String) -> void:
	var t: Track = game.track
	var local := Basis(Vector3.UP, -t.heading(from)) * (t.at(from - back, Track.EDGE + 0.1) - t.at(from, 0.0))
	var m := _part(home, "works_sign", local, t.heading(from - back) - t.heading(from))
	_write(m, text, Vector3(0, 1.75, 0.034), 0.0031)


func _build(p: Dictionary, from: float) -> Node3D:
	var t: Track = game.track
	var home := Node3D.new()
	home.position = t.at(from, 0.0)
	home.rotation.y = t.heading(from)
	add_child(home)
	match p["kind"]:
		"rail":
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = Kit.baked("rail_bed", _bed)
			mm.instance_count = 14
			for n in 14:
				mm.set_instance_transform(n, Transform3D(Basis.IDENTITY, Vector3((n - 6.5) * 20.0, 0, 0)))
			var bed := MultiMeshInstance3D.new()
			bed.multimesh = mm
			home.add_child(bed)
			_part(home, "rail_deck", Vector3.ZERO)
			var lamps := []
			var arms := []
			for n in 2:
				var s := 1.0 if n == 0 else -1.0
				var post := _part(home, "rail_post", Vector3(s * (Track.EDGE + 0.9), 0, s * STOP_LINE), 0.0 if n == 0 else PI)
				lamps.append(_glow(post, Vector3(-0.30, 2.35, 0.17), 0.13, Color(1.0, 0.13, 0.06)))
				lamps.append(_glow(post, Vector3(0.30, 2.35, 0.17), 0.13, Color(1.0, 0.13, 0.06)))
				var arm := _part(home, "rail_arm", Vector3(s * (Track.EDGE + 0.45), 1.02, s * (STOP_LINE + 0.05)))
				if n == 1:
					arm.scale.x = -1.0
				arms.append(arm)
			home.set_meta("hinge", arms[0].position)
			home.set_meta("lamps", lamps)
			home.set_meta("arms", arms)
			var train := []
			for n in 9:
				var id: String = "train_loco" if n == 0 else ["train_box", "train_tank", "train_open"][(n * 7 + int(p["seed"])) % 3]
				var car := _part(home, id, Vector3.ZERO)
				car.set_meta("long", 15.0 if n == 0 else 13.2)
				car.visible = false
				train.append(car)
			var beam := _glow(train[0], Vector3(0, 3.0, -7.72), 0.20, Color(1.0, 0.93, 0.72))
			beam.name = "Beam"
			home.set_meta("train", train)
			_sign(home, from, 85.0, "BAHN")
		"ford":
			var water := MeshInstance3D.new()
			water.mesh = _sheet(Vector2(160, 31), 6)
			water.material_override = Track.material("water")
			water.position.y = 0.23
			water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			home.add_child(water)
			for n in 14:
				var a: float = n * 2.4 + p["seed"]
				var r := _part(home, "brook_rock", Vector3((1.0 if n % 2 else -1.0) * (10.0 + fposmod(n * 5.3, 16.0)), 0.12, sin(a) * 7.0), a)
				r.scale = Vector3.ONE * (0.5 + fposmod(n * 0.37, 0.9))
			_sign(home, from, 70.0, "FURT")
		"bridge":
			var deck := _part(home, "bridge_deck", Vector3.ZERO)
			home.set_meta("deck", deck)
			_part(home, "bridge_legs", Vector3.ZERO)
			var river := MeshInstance3D.new()
			river.mesh = _sheet(Vector2(260, 40), 8)
			river.material_override = Track.material("water")
			river.position = Vector3(0, -27.0, -Track.BRIDGE * Track.STEP * 0.5)
			river.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			home.add_child(river)
			_sign(home, from, 60.0, "ALTE\nBRÜCKE")
		"mist" when p.get("bare", false):
			home.set_meta("lamps", [])
		"mist":
			var w := wreck(p)
			var car := MeshInstance3D.new()
			car.mesh = Cars.traffic("sedan", p["seed"] % 3)
			var local := Basis(Vector3.UP, -t.heading(from)) * (t.at(w.x, w.y) - t.at(from, 0.0))
			car.position = local
			car.rotation = Vector3(atan(t.slope(w.x)), t.heading(w.x) - t.heading(from) + 0.12, 0)
			home.add_child(car)
			Cars.axles("sedan", car)
			var lamps := []
			for x: float in [-0.72, 0.72]:
				lamps.append(_glow(car, Vector3(x, 0.72, 2.32), 0.11, Color(1.0, 0.50, 0.05)))
			home.set_meta("lamps", lamps)
			t.obstacles.append({"pos": t.at(w.x, w.y), "head": t.heading(w.x) + 0.12, "half": Vector2(0.9, 2.3), "i": int(w.x / Track.STEP), "name": "den Pannenwagen"})
	return home


## Wasserfläche mit Streckenmetern als UV, wie die Seen.
static func _sheet(size: Vector2, parts: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for n in parts:
		var x0 := (n / float(parts) - 0.5) * size.x
		var x1 := ((n + 1) / float(parts) - 0.5) * size.x
		var z := size.y * 0.5
		for v: Vector2 in [Vector2(x0, z), Vector2(x0, -z), Vector2(x1, -z), Vector2(x0, z), Vector2(x1, -z), Vector2(x1, z)]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(v.y * 2.0, v.x))
			st.set_uv2(Vector2(20.0, 0))
			st.add_vertex(Vector3(v.x, 0, v.y))
	return st.commit()


static func _grid() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := 30
	var nz := 44
	for z in nz + 1:
		for x in nx + 1:
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(x / float(nx), 0, z / float(nz) * 2.0 - 1.0))
	for z in nz:
		for x in nx:
			var a := z * (nx + 1) + x
			for i: int in [a, a + 1, a + nx + 1, a + 1, a + nx + 2, a + nx + 1]:
				st.add_index(i)
	return st.commit()


# --- Formen ---

static var PARTS := {"snow_clump": _clump, "twist_plank": _plank, "hay": _hay, "barrel": _barrel, "rail_bed": _bed, "rail_deck": _rail_deck, "rail_post": _post, "rail_arm": _arm,
	"train_loco": _loco, "train_box": _boxcar, "train_tank": _tankcar, "train_open": _opencar, "works_sign": RoadEvents._sign, "brook_rock": _pebble, "bridge_deck": _deck, "bridge_legs": _legs,
	"keep_0": _keep.bind(0), "keep_1": _keep.bind(1), "keep_2": _keep.bind(2), "keep_3": _keep.bind(3), "keep_4": _keep.bind(4)}


static func _clump() -> ArrayMesh:
	var k := Kit.new().use(Kit.PLASTER, 0.1, 0.0)
	k.blob(Vector3.ZERO, Vector3(0.62, 0.55, 0.58), Color(0.86, 0.90, 0.95), 5, 16, 11, 0.28)
	k.blob(Vector3(0.3, 0.1, 0.2), Vector3(0.38, 0.34, 0.40), Color(0.80, 0.86, 0.93), 9, 14, 9, 0.3)
	return k.mesh()


static func _pebble() -> ArrayMesh:
	var k := Kit.new().use(Kit.PLASTER, 0.5, 0.0)
	k.blob(Vector3.ZERO, Vector3(0.62, 0.36, 0.52), Color(0.36, 0.36, 0.33), 21, 16, 10, 0.22)
	return k.mesh()


static func _plank() -> ArrayMesh:
	var k := Kit.new().use(Kit.WOOD, 0.8, 0.008)
	k.box(Vector3.ZERO, Vector3(0.20, 0.035, 1.5), Color(0.44, 0.34, 0.23))
	k.box(Vector3(0.12, 0.03, 0.2), Vector3(0.16, 0.03, 0.8), Color(0.37, 0.28, 0.19), Vector3(0, 0.5, 0))
	return k.mesh()


## Strohballen: gebündelte Halme mit zwei Schnüren
static func _hay() -> ArrayMesh:
	var k := Kit.new().use(Kit.CLOTH, 0.4, 0.07)
	var straw := Color(0.74, 0.58, 0.28)
	k.box(Vector3.ZERO, Vector3(0.74, 0.52, 0.98), straw)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	k.use(Kit.PLASTER, 0.2, 0.0)
	for n in 130:
		var face := n % 3
		var p := Vector3(rng.randf_range(-0.36, 0.36), rng.randf_range(-0.25, 0.25), rng.randf_range(-0.48, 0.48))
		p[face] = [0.37, 0.26, 0.49][face] * (1.0 if rng.randf() < 0.5 else -1.0)
		var d := Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 0.075
		d[face] *= 0.35
		k.rod(p - d, p + d, 0.0055, straw.lightened(rng.randf_range(-0.18, 0.22)) if rng.randf() < 0.7 else straw.darkened(0.3), 4)
	for z: float in [-0.24, 0.24]:
		k.box(Vector3(0, 0, z), Vector3(0.755, 0.535, 0.018), Color(0.42, 0.24, 0.12))
	return k.mesh()


static func _barrel() -> ArrayMesh:
	var k := Kit.new().use(Kit.PAINT, 0.85, 0.01)
	var col := Color(0.50, 0.17, 0.09)
	k.cyl(Vector3.ZERO, 0.29, 0.29, 0.86, 28, col)
	for y: float in [-0.42, -0.14, 0.14, 0.42]:
		k.cyl(Vector3(0, y, 0), 0.302, 0.302, 0.034, 28, col.darkened(0.25))
	k.use(Kit.METAL, 0.6, 0.004)
	k.cyl(Vector3(0, 0.425, 0), 0.265, 0.265, 0.02, 28, Color(0.34, 0.33, 0.31))
	k.cyl(Vector3(0.14, 0.445, 0), 0.035, 0.035, 0.03, 12, Color(0.22, 0.22, 0.21))
	return k.mesh()


## 20 m Gleis: Schotterdamm, Schwellen, zwei Schienen
static func _bed() -> ArrayMesh:
	var k := Kit.new().use(Kit.PLASTER, 0.9, 0.0)
	var stone := Color(0.33, 0.31, 0.28)
	for n in 20:
		var x0 := n - 10.0
		var pts: Array[Vector2] = [Vector2(-3.0, -0.55), Vector2(-1.75, -0.10), Vector2(1.75, -0.10), Vector2(3.0, -0.55)]
		for q in 3:
			var c := stone.darkened(0.08 * fposmod(n * 0.618 + q * 0.3, 1.0))
			k.quad(Vector3(x0, pts[q].y, pts[q].x), Vector3(x0 + 1, pts[q].y, pts[q].x), Vector3(x0 + 1, pts[q + 1].y, pts[q + 1].x), Vector3(x0, pts[q + 1].y, pts[q + 1].x), c, Vector3(x0, -4, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	for n in 14:
		var z := rng.randf_range(-2.2, 2.2)
		k.blob(Vector3(rng.randf_range(-10, 10), -0.10 - maxf(absf(z) - 1.75, 0.0) * 0.36, z), Vector3(0.10, 0.06, 0.09) * rng.randf_range(0.7, 1.4), stone.lightened(rng.randf_range(-0.1, 0.12)), n, 7, 5, 0.3)
	k.use(Kit.WOOD, 0.9, 0.0)
	for n in 32:
		k.box(Vector3(-9.7 + n * 0.625, -0.06, sin(n * 3.1) * 0.03), Vector3(0.24, 0.13, 2.6), Color(0.27, 0.21, 0.16).darkened(0.1 * (n % 3)), Vector3(0, sin(n * 5.0) * 0.02, 0))
	k.use(Kit.METAL, 0.7, 0.0)
	for z: float in [-0.76, 0.76]:
		k.box(Vector3(0, 0.02, z), Vector3(20.0, 0.03, 0.13), Color(0.32, 0.20, 0.13))
		k.box(Vector3(0, 0.07, z), Vector3(20.0, 0.10, 0.025), Color(0.32, 0.20, 0.13))
		k.box(Vector3(0, 0.125, z), Vector3(20.0, 0.035, 0.065), Color(0.62, 0.60, 0.57))
	return k.mesh()


## Bohlenbelag zwischen und neben den Schienen auf der Fahrbahn
static func _rail_deck() -> ArrayMesh:
	var k := Kit.new().use(Kit.WOOD, 0.85, 0.008)
	for z: Vector2 in [Vector2(-1.36, 0.95), Vector2(0.0, 1.28), Vector2(1.36, 0.95)]:
		for n in 9:
			for q in 3:
				k.box(Vector3(-7.4 + n * 1.85, 0.075, z.x + (q - 1) * z.y / 3.0), Vector3(1.82, 0.12, z.y / 3.0 - 0.02), Color(0.34, 0.27, 0.20).darkened(0.12 * fposmod(n * 0.6 + q * 0.37, 1.0)))
	k.use(Kit.PLASTER, 0.7, 0.0)
	for s: float in [-1.0, 1.0]:
		k.quad(Vector3(-8.4, 0.135, s * 1.84), Vector3(8.4, 0.135, s * 1.84), Vector3(8.4, -0.01, s * 3.1), Vector3(-8.4, -0.01, s * 3.1), Color(0.19, 0.18, 0.17), Vector3(0, -4, 0))
		k.use(Kit.MARKING, 0.5, 0.0)
		var x := s * 4.2
		k.box(Vector3(x, 0.02, s * (STOP_LINE + 0.9)), Vector3(7.6, 0.012, 0.34), Color(0.66, 0.66, 0.63))
		k.use(Kit.PLASTER, 0.7, 0.0)
	return k.mesh()


## Mast mit Andreaskreuz, Glocke und zwei Blinkleuchten
static func _post() -> ArrayMesh:
	var k := Kit.new().use(Kit.METAL, 0.6, 0.008)
	var iron := Color(0.36, 0.37, 0.36)
	k.cyl(Vector3(0, 1.75, 0), 0.065, 0.075, 3.5, 16, iron)
	k.cyl(Vector3(0, 0.08, 0), 0.22, 0.24, 0.16, 18, iron.darkened(0.3))
	k.box(Vector3(-0.45, 0.72, 0.05), Vector3(0.42, 0.95, 0.42), Color(0.42, 0.43, 0.40))
	k.use(Kit.PAINT, 0.6, 0.006)
	for a: float in [0.72, -0.72]:
		k.box(Vector3(0, 3.05, 0.09 + a * 0.01), Vector3(1.50, 0.21, 0.025), Color(0.84, 0.82, 0.75), Vector3(0, 0, a))
		for e: float in [-1.0, 1.0]:
			k.box(Vector3(cos(a) * 0.63 * e, 3.05 + sin(a) * 0.63 * e, 0.095 + a * 0.01), Vector3(0.23, 0.212, 0.026), Color(0.66, 0.13, 0.08), Vector3(0, 0, a))
	k.box(Vector3(0, 2.35, 0.06), Vector3(1.0, 0.09, 0.05), Color(0.14, 0.14, 0.14))
	for x: float in [-0.30, 0.30]:
		k.use(Kit.PAINT, 0.4, 0.0)
		k.cyl(Vector3(x, 2.35, 0.08), 0.24, 0.24, 0.03, 26, Color(0.07, 0.07, 0.07), Vector3(PI / 2, 0, 0))
		k.cyl(Vector3(x, 2.35, 0.12), 0.145, 0.145, 0.07, 20, Color(0.22, 0.03, 0.02), Vector3(PI / 2, 0, 0))
		k.tube(PackedVector3Array([Vector3(x - 0.15, 2.37, 0.20), Vector3(x - 0.10, 2.47, 0.21), Vector3(x, 2.505, 0.215), Vector3(x + 0.10, 2.47, 0.21), Vector3(x + 0.15, 2.37, 0.20)]), PackedFloat32Array([0.018, 0.018, 0.018, 0.018, 0.018]), Color(0.07, 0.07, 0.07), 8)
	k.use(Kit.CHROME, 0.3, 0.0)
	k.blob(Vector3(0, 3.58, 0), Vector3(0.14, 0.11, 0.14), Color(0.55, 0.50, 0.38), 1, 18, 12, 0.0)
	return k.mesh()


## Schrankenbaum, Drehpunkt im Ursprung, zeigt nach links über die Fahrbahn
static func _arm() -> ArrayMesh:
	var k := Kit.new().use(Kit.PAINT, 0.6, 0.012)
	for n in 11:
		k.box(Vector3(-0.35 - n * 0.70, 0, 0), Vector3(0.702, lerpf(0.15, 0.085, n / 11.0), 0.05), Color(0.70, 0.13, 0.08) if n % 2 == 0 else Color(0.85, 0.83, 0.76))
	k.use(Kit.METAL, 0.6, 0.02)
	k.box(Vector3(0.52, 0, 0), Vector3(0.50, 0.34, 0.26), Color(0.30, 0.30, 0.29))
	return k.mesh()


static func _bogie(k: Kit, z: float) -> void:
	k.use(Kit.METAL, 0.8, 0.02)
	var iron := Color(0.17, 0.155, 0.145)
	for a: float in [-0.85, 0.85]:
		for x: float in [-0.76, 0.76]:
			k.cyl(Vector3(x, 0.50, z + a), 0.46, 0.46, 0.12, 28, Color(0.30, 0.27, 0.25), Vector3(0, 0, PI / 2))
			k.cyl(Vector3(x * 1.10, 0.50, z + a), 0.34, 0.34, 0.05, 24, iron, Vector3(0, 0, PI / 2))
		k.cyl(Vector3(0, 0.50, z + a), 0.08, 0.08, 1.6, 12, iron, Vector3(0, 0, PI / 2))
	for x: float in [-1.0, 1.0]:
		k.box(Vector3(x, 0.60, z), Vector3(0.14, 0.24, 2.3), iron)
		k.box(Vector3(x, 0.52, z), Vector3(0.18, 0.40, 0.55), iron.lightened(0.05))


static func _frame(k: Kit, long: float) -> void:
	for z: float in [-long * 0.5 + 2.4, long * 0.5 - 2.4]:
		_bogie(k, z)
	k.use(Kit.METAL, 0.8, 0.02)
	k.box(Vector3(0, 1.05, 0), Vector3(2.5, 0.28, long - 0.5), Color(0.16, 0.14, 0.13))
	for z: float in [-1.0, 1.0]:
		k.box(Vector3(0, 0.95, z * (long * 0.5 + 0.05)), Vector3(0.30, 0.26, 0.75), Color(0.13, 0.12, 0.11))


static func _loco() -> ArrayMesh:
	var k := Kit.new()
	var long := 15.0
	_frame(k, long)
	var red := Color(0.46, 0.13, 0.08)
	var cream := Color(0.74, 0.68, 0.54)
	k.use(Kit.PAINT, 0.7, 0.05)
	k.box(Vector3(0, 1.32, 0), Vector3(3.0, 0.30, long - 0.4), Color(0.18, 0.17, 0.16))
	# Kurze Nase, Führerhaus, langer Motorvorbau
	k.box(Vector3(0, 2.15, -6.0), Vector3(2.0, 1.40, 2.6), red)
	k.box(Vector3(0, 2.75, -3.6), Vector3(2.95, 2.70, 2.5), red)
	k.box(Vector3(0, 4.14, -3.6), Vector3(3.1, 0.16, 2.8), Color(0.24, 0.23, 0.22))
	k.box(Vector3(0, 2.55, 2.3), Vector3(2.1, 2.25, 9.2), red)
	k.box(Vector3(0, 3.72, 2.3), Vector3(1.7, 0.14, 8.8), Color(0.22, 0.21, 0.20))
	for part: Array in [[Vector3(0, 1.95, -6.0), Vector3(2.03, 0.34, 2.63)], [Vector3(0, 1.95, -3.6), Vector3(2.98, 0.34, 2.53)], [Vector3(0, 1.95, 2.3), Vector3(2.13, 0.34, 9.23)]]:
		k.box(part[0], part[1], cream)
	k.use(Kit.METAL, 0.6, 0.01)
	for n in 14:
		for x: float in [-1.06, 1.06]:
			k.box(Vector3(x, 2.85, -1.6 + n * 0.55), Vector3(0.03, 1.05, 0.40), Color(0.25, 0.09, 0.06) if n % 5 else Color(0.14, 0.13, 0.12))
	for z: float in [-0.6, 2.2, 4.8]:
		k.cyl(Vector3(0, 3.86, z), 0.50, 0.55, 0.20, 26, Color(0.15, 0.14, 0.13))
	k.cyl(Vector3(0, 3.95, 1.0), 0.17, 0.20, 0.42, 18, Color(0.09, 0.085, 0.08))
	# Fenster
	k.use(Kit.GLASS, 0.0, 0.01)
	var pane := Color(0.10, 0.14, 0.15)
	for x: float in [-0.95, 0.95]:
		k.box(Vector3(x, 3.45, -4.86), Vector3(0.75, 0.70, 0.03), pane)
	for x: float in [-1.485, 1.485]:
		k.box(Vector3(x, 3.38, -3.6), Vector3(0.03, 0.72, 1.35), pane)
	# Geländer, Bahnräumer, Lampen
	k.use(Kit.METAL, 0.3, 0.0)
	for x: float in [-1.42, 1.42]:
		var p := PackedVector3Array([Vector3(x, 2.45, -7.2), Vector3(x, 2.45, -5.1)])
		k.tube(p, PackedFloat32Array([0.025, 0.025]), cream, 8)
		k.tube(PackedVector3Array([Vector3(x, 2.45, -2.1), Vector3(x, 2.45, 7.1)]), PackedFloat32Array([0.025, 0.025]), cream, 8)
		for n in 8:
			var z := -7.2 + n * 2.05
			if z < -5.0 or z > -2.3:
				k.rod(Vector3(x, 1.45, z), Vector3(x, 2.45, z), 0.022, cream, 8)
	k.use(Kit.PAINT, 0.7, 0.02)
	for n in 9:
		var x := -1.28 + n * 0.32
		k.box(Vector3(x, 0.72, -7.48 - 0.25 * (1.0 - absf(x) / 1.3)), Vector3(0.18, 0.95, 0.10), cream if n % 2 else red, Vector3(-0.35, 0, 0))
	k.use(Kit.CHROME, 0.2, 0.0)
	k.cyl(Vector3(0, 3.0, -7.66), 0.26, 0.26, 0.10, 24, Color(0.5, 0.48, 0.42), Vector3(PI / 2, 0, 0))
	k.use(Kit.METAL, 0.6, 0.02).box(Vector3(0, 2.98, -7.35), Vector3(0.62, 0.62, 0.5), Color(0.20, 0.19, 0.18))
	return k.mesh()


static func _boxcar() -> ArrayMesh:
	var k := Kit.new()
	var long := 13.2
	_frame(k, long)
	var col := Color(0.42, 0.20, 0.12)
	k.use(Kit.PAINT, 0.95, 0.03)
	k.box(Vector3(0, 2.72, 0), Vector3(2.85, 3.0, long - 0.5), col)
	k.box(Vector3(0, 4.27, 0), Vector3(2.95, 0.14, long - 0.4), Color(0.30, 0.29, 0.27))
	for n in 13:
		for x: float in [-1.45, 1.45]:
			if absi(n - 6) > 1:
				k.box(Vector3(x, 2.72, (n - 6) * 1.0), Vector3(0.09, 2.95, 0.09), col.darkened(0.2))
	for x: float in [-1.0, 1.0]:
		k.box(Vector3(x * 1.46, 2.60, 0), Vector3(0.10, 2.70, 2.3), Color(0.36, 0.33, 0.26))
		for y: float in [1.8, 2.6, 3.4]:
			k.box(Vector3(x * 1.52, y, 0), Vector3(0.05, 0.10, 2.2), Color(0.28, 0.26, 0.21))
		k.use(Kit.METAL, 0.8, 0.0).box(Vector3(x * 1.50, 1.24, 0), Vector3(0.08, 0.07, 5.2), Color(0.20, 0.17, 0.15))
		k.use(Kit.PAINT, 0.95, 0.03)
	return k.mesh()


static func _tankcar() -> ArrayMesh:
	var k := Kit.new()
	var long := 13.2
	_frame(k, long)
	var col := Color(0.20, 0.215, 0.215)
	k.use(Kit.PAINT, 0.75, 0.0)
	k.tube(PackedVector3Array([Vector3(0, 2.62, -6.1), Vector3(0, 2.62, -6.02), Vector3(0, 2.62, -5.75), Vector3(0, 2.62, -5.2), Vector3(0, 2.62, 5.2), Vector3(0, 2.62, 5.75), Vector3(0, 2.62, 6.02), Vector3(0, 2.62, 6.1)]), PackedFloat32Array([0.02, 0.75, 1.22, 1.42, 1.42, 1.22, 0.75, 0.02]), col, 34)
	for z: float in [-4.2, -1.4, 1.4, 4.2]:
		k.cyl(Vector3(0, 2.62, z), 1.45, 1.45, 0.10, 34, col.darkened(0.3), Vector3(PI / 2, 0, 0))
	k.cyl(Vector3(0, 2.62, 0), 1.435, 1.435, 0.9, 34, Color(0.66, 0.60, 0.46), Vector3(PI / 2, 0, 0))
	k.use(Kit.METAL, 0.7, 0.01)
	k.cyl(Vector3(0, 4.16, 0), 0.45, 0.50, 0.42, 26, Color(0.24, 0.24, 0.23))
	for x: float in [-0.95, 0.95]:
		k.box(Vector3(x, 1.45, 0), Vector3(0.20, 0.60, long - 3.0), Color(0.15, 0.14, 0.13))
		k.rod(Vector3(x * 0.6, 4.35, -1.4), Vector3(x * 0.6, 4.35, 1.4), 0.025, Color(0.5, 0.48, 0.42), 8)
	return k.mesh()


## Offener Wagen mit Kohle
static func _opencar() -> ArrayMesh:
	var k := Kit.new()
	var long := 13.2
	_frame(k, long)
	var col := Color(0.24, 0.32, 0.33)
	k.use(Kit.PAINT, 0.95, 0.03)
	for x: float in [-1.0, 1.0]:
		k.box(Vector3(x * 1.38, 2.05, 0), Vector3(0.12, 1.75, long - 0.6), col)
		k.box(Vector3(x * 1.42, 2.95, 0), Vector3(0.20, 0.12, long - 0.5), col.darkened(0.2))
		for n in 11:
			k.box(Vector3(x * 1.47, 2.02, (n - 5) * 1.18), Vector3(0.10, 1.70, 0.12), col.darkened(0.15))
	for z: float in [-1.0, 1.0]:
		k.box(Vector3(0, 2.05, z * (long * 0.5 - 0.35)), Vector3(2.8, 1.75, 0.12), col)
	k.use(Kit.PLASTER, 0.9, 0.0)
	for n in 5:
		k.blob(Vector3(0, 2.55, (n - 2) * 2.4), Vector3(1.32, 0.72, 1.55), Color(0.085, 0.082, 0.085), 30 + n, 18, 11, 0.16)
	return k.mesh()


# --- Holzbrücke ---

## Bohlen, Seitenbalken und Geländer. Beginnt im Ursprung und läuft nach -z.
static func _deck() -> ArrayMesh:
	var k := Kit.new()
	var long := Track.BRIDGE * Track.STEP
	var wood := Color(0.42, 0.33, 0.23)
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	k.use(Kit.WOOD, 0.9, 0.012)
	for n in int(long / 0.36) + 2:
		if n in [31, 78, 101]:
			continue
		var bad := rng.randf() < 0.10
		k.box(Vector3(rng.randf_range(-0.07, 0.07), -0.05 + rng.randf_range(-0.012, 0.008), 0.18 - n * 0.36), Vector3(7.0 + rng.randf_range(-0.25, 0.25), 0.10, 0.325), wood.darkened(rng.randf_range(0.0, 0.22)) if not bad else Color(0.50, 0.42, 0.31), Vector3(rng.randf_range(-0.012, 0.012), rng.randf_range(-0.012, 0.012), rng.randf_range(-0.004, 0.004)))
	for x: float in [-1.55, 1.55]:
		for n in 24:
			k.box(Vector3(x + sin(n * 2.0) * 0.02, 0.022, -1.0 - n * 2.0), Vector3(0.62, 0.05, 1.97), wood.darkened(0.28 + 0.1 * (n % 2)))
	k.use(Kit.WOOD, 0.8, 0.03)
	for x: float in [-2.7, 0.0, 2.7]:
		for n in 12:
			k.box(Vector3(x, -0.36, -2.0 - n * 4.0), Vector3(0.34, 0.46, 4.05), wood.darkened(0.45))
	for s: float in [-1.0, 1.0]:
		for n in 13:
			var z := -n * 4.0
			var tilt := sin(n * 2.7 + s) * 0.05
			k.box(Vector3(s * 3.42 + tilt * 0.5, 0.48, z), Vector3(0.18, 1.35, 0.18), wood.darkened(0.22), Vector3(tilt * 0.6, 0.05, -tilt))
			k.rod(Vector3(s * 3.42, 0.95, z), Vector3(s * 4.1, -0.32, z), 0.055, wood.darkened(0.35), 8)
			if n < 12:
				var next := sin((n + 1) * 2.7 + s) * 0.05
				for y: float in [0.62, 1.05]:
					if n == 7 and s > 0.0 and y < 0.8:
						k.rod(Vector3(s * 3.36, y, z), Vector3(s * 3.45, -0.15, z - 2.9), 0.05, wood.darkened(0.1), 8)
						continue
					k.rod(Vector3(s * 3.40 + tilt, y, z + 0.1), Vector3(s * 3.40 + next, y + sin(n * 1.7) * 0.03, z - 4.1), 0.058, wood.darkened(0.05 + 0.1 * (n % 2)), 8)
	return k.mesh()


## Gekreuzte Böcke bis auf den Grund, dazu die gemauerten Widerlager
static func _legs() -> ArrayMesh:
	var k := Kit.new()
	var long := Track.BRIDGE * Track.STEP
	var wood := Color(0.30, 0.235, 0.17)
	k.use(Kit.WOOD, 0.7, 0.02)
	for n in 5:
		var z := -8.0 - n * 8.0
		var foot := -21.0 if n in [0, 4] else -29.0
		for x: float in [-1.0, 0.0, 1.0]:
			k.rod(Vector3(x * 2.7, -0.55, z), Vector3(x * 4.6, foot, z), 0.20, wood, 10)
		k.box(Vector3(0, -0.70, z), Vector3(6.6, 0.34, 0.40), wood)
		var levels := 4 if foot > -25.0 else 5
		for q in levels:
			var y0 := lerpf(-1.0, foot + 1.0, q / float(levels))
			var y1 := lerpf(-1.0, foot + 1.0, (q + 1) / float(levels))
			var w0 := lerpf(2.7, 4.6, -y0 / -foot)
			var w1 := lerpf(2.7, 4.6, -y1 / -foot)
			k.rod(Vector3(-w0, y0, z + 0.2), Vector3(w1, y1, z + 0.2), 0.10, wood.lightened(0.05), 8)
			k.rod(Vector3(w0, y0, z - 0.2), Vector3(-w1, y1, z - 0.2), 0.10, wood.darkened(0.1), 8)
			k.box(Vector3(0, y1, z), Vector3(w1 * 2.0 + 0.6, 0.24, 0.24), wood)
		if n < 4:
			for x: float in [-3.2, 3.2]:
				k.rod(Vector3(x, -1.6, z), Vector3(x * 1.1, -9.0, z - 8.0), 0.09, wood.darkened(0.1), 8)
				k.rod(Vector3(x * 1.1, -9.0, z), Vector3(x, -1.6, z - 8.0), 0.09, wood, 8)
	k.use(Kit.PLASTER, 0.8, 0.05)
	var stone := Color(0.36, 0.33, 0.29)
	for end: float in [0.0, -long]:
		var way := -1.0 if end == 0.0 else 1.0
		for y in 9:
			for x in 5:
				k.box(Vector3((x - 2) * 1.7 + (0.4 if y % 2 else -0.4), -0.95 - y * 1.1, end + way * (0.6 + y * 0.42)), Vector3(1.66, 1.06, 2.6), stone.darkened(0.16 * fposmod(x * 0.61 + y * 0.37, 1.0)))
		k.box(Vector3(0, -14.0, end - way * 1.4), Vector3(8.6, 26.0, 5.0), stone.darkened(0.3))
	return k.mesh()


# --- Andenken fürs Armaturenbrett ---

static func _keep(kind: int) -> ArrayMesh:
	var k := Kit.new()
	match kind:
		0:
			# Kaktus im Tontopf, mit Blüte
			k.use(Kit.PLASTER, 0.3, 0.002)
			var clay := Color(0.60, 0.29, 0.17)
			k.cyl(Vector3(0, 0.020, 0), 0.021, 0.028, 0.040, 24, clay)
			k.cyl(Vector3(0, 0.042, 0), 0.032, 0.032, 0.010, 24, clay.darkened(0.12))
			k.cyl(Vector3(0, 0.046, 0), 0.027, 0.027, 0.004, 20, Color(0.20, 0.14, 0.09))
			var green := Color(0.33, 0.40, 0.25)
			k.use(Kit.PLASTER, 0.0, 0.0)
			k.tube(PackedVector3Array([Vector3(0, 0.044, 0), Vector3(0, 0.060, 0), Vector3(0, 0.095, 0), Vector3(0, 0.112, 0), Vector3(0, 0.119, 0)]), PackedFloat32Array([0.014, 0.0185, 0.018, 0.012, 0.002]), green, 40, false, 9)
			for s: Array in [[1.0, 0.070, 0.098], [-1.0, 0.080, 0.106]]:
				k.tube(PackedVector3Array([Vector3(s[0] * 0.012, s[1], 0), Vector3(s[0] * 0.030, s[1] + 0.001, 0), Vector3(s[0] * 0.036, s[1] + 0.010, 0), Vector3(s[0] * 0.036, s[2], 0), Vector3(s[0] * 0.036, s[2] + 0.007, 0)]), PackedFloat32Array([0.008, 0.009, 0.0095, 0.009, 0.001]), green.lightened(0.05), 28, false, 7)
			for n in 7:
				var a := TAU * n / 7
				k.blob(Vector3(cos(a) * 0.008, 0.121, sin(a) * 0.008), Vector3(0.0065, 0.004, 0.0065), Color(0.78, 0.36, 0.40), n, 10, 7, 0.0)
			k.blob(Vector3(0, 0.123, 0), Vector3(0.004, 0.003, 0.004), Color(0.92, 0.72, 0.25), 1, 10, 7, 0.0)
		1:
			# Ammonit auf einem Steinsockel
			var stone := Color(0.55, 0.36, 0.24)
			k.use(Kit.PLASTER, 0.7, 0.004)
			k.blob(Vector3(0, 0.010, 0), Vector3(0.046, 0.013, 0.028), stone.darkened(0.35), 6, 18, 10, 0.18)
			k.use(Kit.PLASTER, 0.0, 0.0)
			var pts := PackedVector3Array()
			var rad := PackedFloat32Array()
			for n in 64:
				var a: float = n * 0.30
				var r := 0.0035 * exp(a * 0.125)
				pts.append(Vector3(cos(a) * r, 0.060 + sin(a) * r, 0))
				rad.append(r * 0.40 * (1.0 + 0.10 * (n % 2)))
			k.tube(pts, rad, Color(0.58, 0.47, 0.35), 14)
		2:
			# Schneekugel mit Tanne und Häuschen
			k.use(Kit.BURL, 0.1, 0.003)
			k.cyl(Vector3(0, 0.010, 0), 0.036, 0.032, 0.020, 30, Color(0.80, 0.70, 0.60))
			k.use(Kit.PLASTER, 0.0, 0.0)
			k.blob(Vector3(0, 0.024, 0), Vector3(0.029, 0.008, 0.029), Color(0.90, 0.93, 0.96), 3, 20, 10, 0.05)
			for n in 4:
				k.cyl(Vector3(-0.009, 0.036 + n * 0.0085, 0.0), 0.0135 - n * 0.0028, 0.002, 0.013, 14, Color(0.13, 0.30, 0.20))
			k.use(Kit.PLASTER, 0.0, 0.001)
			k.box(Vector3(0.012, 0.036, 0.003), Vector3(0.015, 0.012, 0.013), Color(0.52, 0.17, 0.11))
			k.box(Vector3(0.0085, 0.0455, 0.003), Vector3(0.013, 0.003, 0.017), Color(0.93, 0.95, 0.97), Vector3(0, 0, 0.7))
			k.box(Vector3(0.0165, 0.0455, 0.003), Vector3(0.013, 0.003, 0.017), Color(0.93, 0.95, 0.97), Vector3(0, 0, -0.7))
			for n in 26:
				var h := fposmod(n * 0.618, 1.0)
				var a := n * 2.4
				var r := 0.030 * sqrt(1.0 - pow(h * 1.5 - 0.6, 2.0))
				k.blob(Vector3(cos(a) * r * 0.9, 0.050 + (h * 1.5 - 0.6) * 0.030, sin(a) * r * 0.9), Vector3.ONE * 0.0011, Color(0.97, 0.98, 1.0), 1, 6, 4, 0.0)
			# Glas nur als Glanzbögen, damit innen alles sichtbar bleibt
			k.use(Kit.CHROME, 0.0, 0.0)
			for a: float in [0.0, PI / 2]:
				k.ring(Vector3(0, 0.050, 0), 0.0335, 0.0006, Color(0.75, 0.85, 0.90), Basis(Vector3.UP, a), 48, 6)
		4:
			# Blühender Kirsch-Bonsai in blauer Schale
			var glaze := Color(0.16, 0.25, 0.36)
			k.use(Kit.PLASTER, 0.1, 0.002)
			k.box(Vector3(0, 0.012, 0), Vector3(0.066, 0.016, 0.044), glaze)
			k.box(Vector3(0, 0.0215, 0), Vector3(0.072, 0.005, 0.050), glaze.lightened(0.12))
			for s: float in [-1.0, 1.0]:
				k.box(Vector3(s * 0.022, 0.002, 0), Vector3(0.012, 0.005, 0.036), glaze.darkened(0.3))
			k.use(Kit.PLASTER, 0.0, 0.0)
			k.blob(Vector3(0, 0.024, 0), Vector3(0.031, 0.006, 0.020), Color(0.27, 0.34, 0.15), 2, 16, 8, 0.1)
			var bark := Color(0.25, 0.18, 0.16)
			k.use(Kit.WOOD, 0.0, 0.0)
			k.tube(PackedVector3Array([Vector3(-0.006, 0.022, 0), Vector3(0.006, 0.038, 0.002), Vector3(-0.006, 0.055, 0), Vector3(0.004, 0.074, -0.002), Vector3(0.006, 0.088, 0)]), PackedFloat32Array([0.0085, 0.0062, 0.005, 0.0036, 0.001]), bark, 12)
			k.tube(PackedVector3Array([Vector3(-0.003, 0.050, 0), Vector3(-0.018, 0.058, 0.004), Vector3(-0.028, 0.061, 0.004)]), PackedFloat32Array([0.0038, 0.0028, 0.001]), bark, 8)
			k.tube(PackedVector3Array([Vector3(0.002, 0.066, 0), Vector3(0.016, 0.069, -0.004), Vector3(0.026, 0.073, -0.003)]), PackedFloat32Array([0.0032, 0.0022, 0.001]), bark, 8)
			k.use(Kit.PLASTER, 0.0, 0.0)
			for c: Array in [[Vector3(-0.028, 0.067, 0.004), 0.017], [Vector3(0.027, 0.080, -0.003), 0.016], [Vector3(0.002, 0.096, 0.0), 0.021]]:
				k.blob(c[0], Vector3(c[1], c[1] * 0.56, c[1] * 0.9), Color(0.80, 0.42, 0.54), 3, 16, 10, 0.25)
				for n in 16:
					var a := n * 2.4
					var h := (n + 0.5) / 16.0
					var q := Vector3(cos(a) * sqrt(1.0 - h * h), h * 0.60, sin(a) * sqrt(1.0 - h * h) * 0.9) * float(c[1])
					k.blob(c[0] + q, Vector3.ONE * 0.0034, Color(0.96, 0.70, 0.78).lerp(Color(1.0, 0.88, 0.91), fposmod(n * 0.37, 1.0)), n, 7, 5, 0.2)
		_:
			# Aus einem Aststück geschnitzte Eule
			var wood := Color(0.50, 0.34, 0.20)
			k.use(Kit.WOOD, 0.3, 0.002)
			k.cyl(Vector3(0, 0.006, 0), 0.031, 0.029, 0.012, 26, wood.darkened(0.35))
			k.use(Kit.WOOD, 0.1, 0.0)
			k.tube(PackedVector3Array([Vector3(0, 0.010, 0), Vector3(0, 0.020, 0), Vector3(0, 0.045, 0), Vector3(0, 0.066, 0), Vector3(0, 0.084, 0), Vector3(0, 0.099, 0), Vector3(0, 0.106, 0)]), PackedFloat32Array([0.016, 0.025, 0.029, 0.0245, 0.026, 0.019, 0.002]), wood, 26)
			for s: float in [-1.0, 1.0]:
				k.tube(PackedVector3Array([Vector3(s * 0.013, 0.096, 0.004), Vector3(s * 0.021, 0.111, 0.002), Vector3(s * 0.024, 0.118, 0.001)]), PackedFloat32Array([0.009, 0.005, 0.001]), wood.darkened(0.1), 10)
				k.cyl(Vector3(s * 0.0105, 0.084, 0.0225), 0.0105, 0.0105, 0.006, 22, Color(0.80, 0.66, 0.44), Vector3(PI / 2, 0, 0))
				k.cyl(Vector3(s * 0.0105, 0.084, 0.026), 0.0055, 0.0055, 0.003, 18, Color(0.06, 0.045, 0.035), Vector3(PI / 2, 0, 0))
				k.blob(Vector3(s * 0.027, 0.045, -0.002), Vector3(0.008, 0.024, 0.017), wood.darkened(0.28), 2, 14, 10, 0.0)
			k.tube(PackedVector3Array([Vector3(0, 0.080, 0.025), Vector3(0, 0.074, 0.031), Vector3(0, 0.068, 0.029)]), PackedFloat32Array([0.004, 0.0035, 0.0005]), Color(0.72, 0.50, 0.22), 10)
			for y in 3:
				for x in 4 - y % 2:
					var a: float = (x - (3 - y % 2) * 0.5) * 0.30
					k.blob(Vector3(sin(a) * 0.028, 0.032 + y * 0.010, cos(a) * 0.028), Vector3(0.0045, 0.0055, 0.002), wood.lightened(0.22), 1, 10, 7, 0.0)
	return k.mesh()
