class_name RoadEvents
extends Node3D
## Seltene Ereignisse am Weg: Krähenschwarm, umstürzender Baum, Steinschlag, Wild, Baustellen, Blitzer und Gewitterblitze.
## Wo sie liegen, gehört zur Strecke (track.flocks, falls, deer, works, cams) und ist deshalb bei allen gleich.

const FALL := 1.7
const TREE := 12.5

var game: Node
var _birds: Array[Crow] = []
var _tree := Node3D.new()
var _shown := -1
var _rocks := Node3D.new()
var _herd: Array[Deer] = []
## Gerade aufgebaute Baustellen und Blitzer: Wegpunkt -> Knoten
var _sites := {}
var _boxes := {}
var _ramps := {}
var _next_bolt := 6.0
var _thunder: Array = []
const LIMIT := 80
## Wild: Anlauf bis zur Straßenmitte, Tempo
const RUN := 8.8
const FROM := 13.0


func _ready() -> void:
	for n in 7:
		var c := Crow.new()
		c.scale = Vector3.ONE * 1.7
		c.visible = false
		add_child(c)
		_birds.append(c)
	_tree.visible = false
	add_child(_tree)
	_rocks.visible = false
	add_child(_rocks)
	for n in 5:
		var m := MeshInstance3D.new()
		m.mesh = Kit.baked("boulder_%d" % (n % 3), _boulder.bind(n % 3))
		m.scale = Vector3.ONE * [0.75, 1.15, 0.95, 1.25, 0.7][n]
		_rocks.add_child(m)
	for n in 3:
		var d := Deer.new()
		d.visible = false
		add_child(d)
		d.stag(n == 0)
		_herd.append(d)


func reset() -> void:
	_shown = -1
	_thunder.clear()
	for list: Dictionary in [_sites, _boxes, _ramps]:
		for n: Node3D in list.values():
			n.queue_free()
		list.clear()


## Für das Vorbereiten der Shader hinter dem Ladebild.
func show_all(stage: Node3D) -> void:
	var beast := Deer.new()
	beast.position = Vector3(1.6, 0, -4)
	stage.add_child(beast)
	var x := -3.0
	for id: String in ["boulder_0", "works_cone", "works_board", "works_sign", "works_pile", "cam_box", "ramp"]:
		var m := MeshInstance3D.new()
		m.mesh = _model(id)
		m.position = Vector3(x, 0, -5)
		stage.add_child(m)
		x += 1.1


func update(delta: float) -> void:
	_crows(delta)
	_falling(delta)
	_wild(delta)
	_works(delta)
	_cams()
	_show_ramps()
	_storm(delta)


func _crows(delta: float) -> void:
	var t: Track = game.track
	var s: float = game.s
	var best := {}
	for f in t.flocks:
		if best.is_empty() or absf(f["i"] * Track.STEP - s) < absf(best["i"] * Track.STEP - s):
			best = f
	var near: bool = not best.is_empty() and absf(best["i"] * Track.STEP - s) < 170.0
	for b in _birds:
		b.visible = near and best["up"] < 6.0
	if not near:
		return
	var at: float = best["i"] * Track.STEP
	var v: float = game.vel.length()
	if best["up"] < 0.0 and at - s < maxf(9.0, v * 0.75) and at > s - 6.0:
		best["up"] = 0.0
		if not game.coop.guest:
			Sfx.play("caw", 0.0)
			Sfx.play("wings", 0.0)
	if best["up"] >= 0.0:
		best["up"] += delta
		# Wer schnell mitten hindurchfährt, fängt sich eine ein.
		if not game.coop.guest and not best["hit"] and s > at - 2.0:
			best["hit"] = true
			if v > 9.0 and absf(game.lat - best["lat"]) < 3.4:
				game.spawn_item("crow")
				Sfx.play("caw", 3.0)
				game.shout("Eine Krähe im Auto!", "Pack sie und wirf sie aus dem Fenster", true)
	var rng := RandomNumberGenerator.new()
	rng.seed = best["i"]
	for n in _birds.size():
		var b := _birds[n]
		var ds := rng.randf_range(-4.0, 4.0)
		var dl := rng.randf_range(-2.6, 2.6)
		var turn := rng.randf() * TAU
		var delay := rng.randf() * 0.35
		var rise := rng.randf_range(3.2, 5.5)
		var out := rng.randf_range(-6.0, 6.0) + signf(dl) * 3.0
		var u := maxf(best["up"] - delay, 0.0)
		var p := t.at(at + ds + u * 6.5, best["lat"] + dl + out * u * 0.8)
		var hop := absf(sin(Time.get_ticks_msec() * 0.004 + n * 2.0)) * 0.03 if u == 0.0 and n % 3 == 0 else 0.0
		b.position = p + Vector3.UP * (0.19 + hop + rise * u * (0.6 + u * 0.25))
		b.flap = move_toward(b.flap, 1.0 if u > 0.0 else 0.0, delta * 6.0)
		b.rotation = Vector3(0.35 * minf(u * 3.0, 1.0), lerp_angle(turn, t.heading(at) - out * 0.12, minf(u * 3.0, 1.0)), 0)


func _falling(delta: float) -> void:
	var t: Track = game.track
	var s: float = game.s
	var best := {}
	for f in t.falls:
		var ahead: float = f["i"] * Track.STEP - s
		if ahead > -60.0 and ahead < 260.0:
			best = f
			break
	_tree.visible = not best.is_empty() and best["kind"] == "tree"
	_rocks.visible = not best.is_empty() and best["kind"] == "rock" and best["t"] > 0.0
	if best.is_empty():
		return
	var rock: bool = best["kind"] == "rock"
	var i: int = best["i"]
	var ahead: float = i * Track.STEP - s
	var v: float = game.vel.length()
	# Spät genug, dass man sofort reagieren muss: Er schlägt etwa eine gute halbe Sekunde vor dem Auto auf.
	if best["t"] <= 0.0 and v > 6.0 and ahead < 11.0 + v * 1.9 and ahead > 12.0 and not game.coop.guest:
		best["t"] = 0.001
		# Bersten und Aufschlag sind eine Aufnahme, der Aufschlag liegt genau bei FALL.
		Sfx.play("rocks" if rock else "timber")
		game.shout("Achtung, Steinschlag!" if rock else "Achtung, ein Baum!", "Weich nach links aus" if best["side"] > 0.0 else "Weich nach rechts aus")
	if best["t"] > 0.0:
		best["t"] += delta
		if best["t"] >= FALL and not best["down"]:
			best["down"] = true
			t.fell(best)
			if not game.coop.guest and ahead > -30.0:
				game._shake = maxf(game._shake, clampf(1.0 - absf(ahead) / 90.0, 0.0, 1.0) * 0.5)
		if best["down"] and ahead < -6.0 and not best.get("past", false):
			best["past"] = true
			game.tally("rocks")
	if rock:
		_roll_rocks(best, i)
		return
	if _shown != i:
		_shown = i
		for c in _tree.get_children():
			c.queue_free()
		var look := MeshInstance3D.new()
		look.mesh = t._prop("fir_snow" if t.main.biome[i] == Track.Biome.SNOW else "fir2")
		look.scale = Vector3.ONE * (TREE / (15.0 if t.main.biome[i] == Track.Biome.SNOW else 20.0))
		_tree.add_child(look)
		var k := Kit.new().use(Kit.WOOD, 0.6, 0.0)
		var bark := Color(0.40, 0.29, 0.19)
		k.cyl(Vector3(0, TREE * 0.4, 0), 0.36, 0.13, TREE * 0.8, 14, bark)
		# Äste rundum, damit der Baum auch liegend von Weitem als Hindernis zu erkennen ist.
		for n in 26:
			var y := 1.6 + n * 0.34
			var a := n * 2.4
			var long := lerpf(1.9, 0.7, n / 26.0)
			k.rod(Vector3(0, y, 0), Vector3(cos(a) * long, y + 0.45, sin(a) * long), 0.05, bark.darkened(0.15), 6)
		k.node(_tree)
	var side: float = best["side"]
	var fall := clampf(best["t"] / FALL, 0.0, 1.0)
	var lean := pow(fall, 2.4) * 1.49
	if best["down"]:
		# Federt beim Aufschlagen kurz nach.
		var after: float = best["t"] - FALL
		lean -= absf(sin(after * 9.0)) * 0.05 * exp(-after * 4.0)
	_tree.position = t.at(i * Track.STEP, side * (Track.EDGE + 2.0)) + Vector3.UP * (0.15 + 0.25 * fall)
	_tree.basis = Basis(Vector3.UP, t.heading(i * Track.STEP)) * Basis(Vector3.BACK, lean * side)


## Felsbrocken kommen die Wand herunter, springen auf und bleiben auf der Fahrbahn liegen.
func _roll_rocks(best: Dictionary, i: int) -> void:
	var t: Track = game.track
	var side: float = best["side"]
	for n in _rocks.get_child_count():
		var m: Node3D = _rocks.get_child(n)
		var late: float = [0.0, 0.10, 0.05, 0.0, 0.16][n] * FALL
		var u := clampf((best["t"] - late) / (FALL - late), 0.0, 1.0)
		var goal: float = side * [2.0, 3.4, 5.1, 6.6, 7.6][n]
		var r: float = m.scale.x * 0.62
		# In der Schlucht steht die Wand links, die Steine kommen immer von dort.
		var lat := lerpf(-Track.EDGE - 7.0, goal, 1.0 - pow(1.0 - u, 1.5))
		var high := absf(cos(u * PI * 1.5)) * pow(1.0 - u, 1.2) * 15.0
		m.position = t.at(i * Track.STEP + [-0.5, 0.6, -0.8, 0.5, -0.2][n], lat) + Vector3.UP * (r * 0.75 + high)
		m.basis = Basis(Vector3.UP, t.heading(i * Track.STEP) + n * 1.3) * Basis(Vector3.BACK, (1.0 - u) * (9.0 + n) + n) * Basis.from_scale(Vector3.ONE * [0.75, 1.15, 0.95, 1.25, 0.7][n])


## Seitliche Lage eines Tiers u Sekunden nach dem Loslaufen, dazu Tempo (0 bis 1) und Sprunghöhe.
static func path(u: float, stop: float, wait: float) -> Vector3:
	var there := (FROM - stop) / RUN
	if u < there:
		# Über Leitplanke und Graben springt es hinweg.
		return Vector3(FROM - u * RUN, 1.0, maxf(sin(clampf((FROM - u * RUN - 7.2) / 3.2, 0.0, 1.0) * PI), 0.0) * 0.8)
	if u < there + wait:
		return Vector3(stop, 0.0, 0.0)
	var v := u - there - wait
	var l := stop - v * RUN
	return Vector3(l, 1.0, sin(clampf(v / 0.62, 0.0, 1.0) * PI) * 0.9 + maxf(sin(clampf((-l - 7.2) / 3.2, 0.0, 1.0) * PI), 0.0) * 0.8)


## Wild läuft auf die Straße, erstarrt kurz im Scheinwerferlicht und springt dann weiter.
func _wild(delta: float) -> void:
	var t: Track = game.track
	var s: float = game.s
	var best := {}
	for f in t.deer:
		var ahead: float = f["i"] * Track.STEP - s
		if ahead > -50.0 and ahead < 200.0:
			best = f
			break
	if best.is_empty() or best["t"] > 7.0:
		for d in _herd:
			d.visible = false
		if best.is_empty():
			return
	var at: float = best["i"] * Track.STEP
	var ahead := at - s
	var v: float = game.vel.length()
	var host: bool = not game.coop.guest
	if host and best["t"] <= 0.0 and v > 8.0 and ahead > 14.0 and ahead < 15.0 + v * 1.8:
		best["t"] = 0.001
		Sfx.play("hooves")
		game.shout("Achtung, Wild!", "Brems oder weich aus", true)
	if best["t"] > 0.0:
		best["t"] += delta
	if host and best["t"] > 0.0 and ahead < -5.0 and not best["hit"] and not best.get("past", false):
		best["past"] = true
		game.tally("wild")
	var rng := RandomNumberGenerator.new()
	rng.seed = best["i"] * 7
	var many := rng.randi_range(1, 3)
	for n in _herd.size():
		var d := _herd[n]
		var late := n * rng.randf_range(0.35, 0.6)
		var stop := rng.randf_range(2.4, 4.6) - n * 1.6
		var wait := rng.randf_range(0.7, 1.1) - n * 0.25
		var off := n * rng.randf_range(1.7, 2.6)
		var u: float = best["t"] - late
		d.visible = n < many and u > 0.0 and best["t"] < 7.0
		if not d.visible:
			continue
		var p := path(u, stop, wait)
		var side: float = best["side"]
		if absf(p.x) > FROM + 3.0:
			d.visible = false
			continue
		d.gait = move_toward(d.gait, p.y, delta * 6.0)
		d.position = t.at(at + off, side * p.x) + Vector3.UP * p.z
		# Beim Stehen dreht es sich halb zum Auto.
		d.rotation = Vector3(0.16 * cos(clampf(p.z, 0.0, 1.0) * PI) * p.y * float(p.z > 0.02), t.heading(at) + side * (PI / 2 + 0.35 * (1.0 - d.gait)), 0)
		if host and not best["hit"] and absf(at + off - s) < game._half().y + 0.55 and absf(side * p.x - game.lat) < game._half().x + 0.75 and v > 2.0:
			best["hit"] = true
			# Das Tier kommt davon, das Auto nicht.
			best["t"] = maxf(best["t"], late + (FROM - stop) / RUN + wait)
			game.vel *= 0.6
			game._crash(minf(v * 0.6, 12.0), "ein Reh")


# --- Baustelle ---

static func _model(id: String) -> ArrayMesh:
	return Kit.baked(id, {"works_cone": _cone, "works_board": _board, "works_sign": _sign, "works_pile": _pile, "cam_box": _box, "ramp": _ramp}.get(id, _boulder.bind(0)))


static func _boulder(n: int) -> ArrayMesh:
	var k := Kit.new().use(Kit.PLASTER, 0.9, 0.0)
	var stone := Color(0.44, 0.25, 0.17)
	k.blob(Vector3.ZERO, Vector3(0.72, 0.60, 0.66), stone, 11 + n * 7, 15, 10, 0.30)
	k.blob(Vector3(0.22, -0.12, 0.18), Vector3(0.50, 0.42, 0.52), stone.darkened(0.12), 23 + n * 5, 13, 9, 0.32)
	return k.mesh()


static func _cone() -> ArrayMesh:
	var k := Kit.new().use(Kit.RUBBER, 0.3, 0.006)
	var red := Color(0.80, 0.23, 0.07)
	k.box(Vector3(0, 0.02, 0), Vector3(0.38, 0.04, 0.38), Color(0.12, 0.12, 0.12))
	var at := 0.04
	for part: Array in [[0.18, red], [0.14, Color(0.86, 0.83, 0.76)], [0.12, red], [0.12, Color(0.86, 0.83, 0.76)], [0.16, red]]:
		var r0 := lerpf(0.145, 0.032, (at - 0.04) / 0.72)
		var r1 := lerpf(0.145, 0.032, (at + part[0] - 0.04) / 0.72)
		k.cyl(Vector3(0, at + part[0] * 0.5, 0), r0, r1, part[0], 20, part[1])
		at += part[0]
	return k.mesh()


## Schranke mit rot-weißen Balken, dazu zwei Lampen (eigenes Leuchtnetz).
static func _board() -> ArrayMesh:
	var k := Kit.new().use(Kit.PAINT, 0.7, 0.01)
	for y: float in [0.62, 0.98]:
		for n in 6:
			k.box(Vector3(-0.90 + n * 0.36, y, 0), Vector3(0.362, 0.20, 0.035), Color(0.72, 0.16, 0.08) if n % 2 == 0 else Color(0.84, 0.81, 0.74))
	k.use(Kit.METAL, 0.7, 0.006)
	for x: float in [-0.82, 0.82]:
		k.box(Vector3(x, 0.60, 0.035), Vector3(0.055, 1.16, 0.04), Color(0.38, 0.38, 0.36))
		k.box(Vector3(x, 0.03, 0.04), Vector3(0.10, 0.05, 0.80), Color(0.30, 0.30, 0.29))
		k.cyl(Vector3(x, 1.22, 0.03), 0.05, 0.06, 0.08, 12, Color(0.15, 0.15, 0.15))
	return k.mesh()


static func _sign() -> ArrayMesh:
	var k := Kit.new().use(Kit.METAL, 0.6, 0.008)
	for x: float in [-0.35, 0.35]:
		k.rod(Vector3(x, 0, 0.05), Vector3(x * 0.6, 1.9, 0.03), 0.032, Color(0.40, 0.40, 0.38), 8)
	k.use(Kit.PAINT, 0.3, 0.02)
	k.box(Vector3(0, 1.75, 0), Vector3(1.22, 1.22, 0.035), Color(0.12, 0.11, 0.10), Vector3(0, 0, PI / 4))
	k.box(Vector3(0, 1.75, 0.012), Vector3(1.12, 1.12, 0.035), Color(0.86, 0.46, 0.09), Vector3(0, 0, PI / 4))
	return k.mesh()


## Sandhaufen, Rohre und eine Palette mit Säcken.
static func _pile() -> ArrayMesh:
	var k := Kit.new().use(Kit.PLASTER, 0.5, 0.0)
	k.blob(Vector3(0, -0.15, 0), Vector3(1.45, 1.25, 1.7), Color(0.47, 0.36, 0.23), 8, 22, 12, 0.10)
	k.blob(Vector3(0.4, -0.2, 1.3), Vector3(1.1, 0.75, 1.0), Color(0.43, 0.33, 0.21), 9, 20, 11, 0.12)
	k.use(Kit.METAL, 0.8, 0.0)
	for n: Array in [[-0.42, 0.21], [0.0, 0.21], [0.42, 0.21], [-0.21, 0.57], [0.21, 0.57]]:
		k.tube(PackedVector3Array([Vector3(n[0], n[1], 5.0), Vector3(n[0], n[1], 8.0)]), PackedFloat32Array([0.20, 0.20]), Color(0.36, 0.37, 0.35), 18)
		k.cyl(Vector3(n[0], n[1], 8.005), 0.165, 0.165, 0.01, 18, Color(0.05, 0.05, 0.05), Vector3(PI / 2, 0, 0))
		k.cyl(Vector3(n[0], n[1], 4.995), 0.165, 0.165, 0.01, 18, Color(0.05, 0.05, 0.05), Vector3(PI / 2, 0, 0))
	k.use(Kit.WOOD, 0.8, 0.01).box(Vector3(0, 0.09, -5.5), Vector3(1.2, 0.14, 1.1), Color(0.44, 0.33, 0.21))
	k.use(Kit.CLOTH, 0.5, 0.07)
	for n in 9:
		k.box(Vector3(-0.38 + (n % 3) * 0.38, 0.26 + (n / 3) * 0.17, -5.5 + 0.03 * (n % 2)), Vector3(0.37, 0.17, 0.85), Color(0.60, 0.55, 0.45).darkened(0.05 * (n % 4)))
	return k.mesh()


func _put(holder: Node3D, id: String, s: float, lat: float, turn := 0.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = _model(id)
	m.position = game.track.at(s, lat)
	m.rotation.y = game.track.heading(s) + turn
	holder.add_child(m)
	return m


## Dreht sich nicht mit dem Ursprung: Alles hängt an einem Knoten, der beim Versetzen der Welt mitwandert.
func _follow(holder: Node3D, s: float) -> void:
	holder.position = game.track.at(s, 0.0) - (holder.get_meta("home") as Vector3)


func _works(delta: float) -> void:
	var t: Track = game.track
	var s: float = game.s
	var alive := {}
	for w in t.works:
		var from: float = w["i"] * Track.STEP
		var long: float = w["len"] * Track.STEP
		if from - s > 240.0 or s - from - long > 40.0:
			continue
		alive[w["i"]] = true
		if not _sites.has(w["i"]):
			_sites[w["i"]] = _build_site(from, long)
		var site: Node3D = _sites[w["i"]]
		_follow(site, from)
		if not w["built"]:
			w["built"] = true
			for o: Array in [[0.0, 6.4, Vector2(2.2, 0.25), "die Baustelle"], [long * 0.5, 6.7, Vector2(1.5, 2.4), "den Sandhaufen"], [long * 0.5 - 6.5, 6.7, Vector2(0.65, 1.7), "die Rohre"]]:
				t.obstacles.append({"pos": t.at(from + o[0], o[1]), "head": t.heading(from + o[0]), "half": o[2], "i": w["i"] + int(o[0] / Track.STEP), "name": o[3]})
		var on := fmod(Time.get_ticks_msec() * 0.001, 1.1) < 0.55
		for n in (site.get_meta("lamps") as Array).size():
			(site.get_meta("lamps")[n] as Node3D).visible = on == (n % 2 == 0)
		_kick(site, delta)
	for i: int in _sites.keys():
		if not alive.has(i):
			_sites[i].queue_free()
			_sites.erase(i)


func _build_site(from: float, long: float) -> Node3D:
	var site := Node3D.new()
	add_child(site)
	site.set_meta("home", game.track.at(from, 0.0))
	var sign_node := _put(site, "works_sign", from - 62.0, Track.EDGE + 0.1)
	var l := Label3D.new()
	l.text = "BAU-\nSTELLE"
	l.font = UI.font()
	l.font_size = 90
	l.pixel_size = 0.0036
	l.outline_size = 0
	l.modulate = Color(0.10, 0.09, 0.08)
	l.position = Vector3(0, 1.75, 0.034)
	sign_node.add_child(l)
	var cones: Array = []
	for n in 5:
		cones.append(_put(site, "works_cone", from - 20.0 + n * 4.0, lerpf(7.9, 4.5, n / 4.0)))
	for n in int(long / 5.0):
		cones.append(_put(site, "works_cone", from + 3.0 + n * 5.0, 4.15 + 0.12 * sin(n * 2.3), n * 0.7))
	site.set_meta("cones", cones)
	var lamps: Array = []
	for n in 2:
		var b := _put(site, "works_board", from, 5.25 + n * 2.3)
		for x: float in [-0.82, 0.82]:
			var k := Kit.new()
			k.cyl(Vector3(x, 1.34, 0.03), 0.085, 0.085, 0.06, 16, Color(1.0, 0.56, 0.10), Vector3(PI / 2, 0, 0))
			lamps.append(k.node(b, Vector3.ZERO, Kit.glow()))
	site.set_meta("lamps", lamps)
	_put(site, "works_pile", from + long * 0.5, 6.7)
	return site


## Angefahrene Kegel fliegen davon. Rechnet jeder für sich, gezählt wird beim Host.
func _kick(site: Node3D, delta: float) -> void:
	var car: Transform3D = Transform3D(Basis(Vector3.UP, game.head), game.pos)
	var half: Vector2 = game._half()
	for c: MeshInstance3D in site.get_meta("cones"):
		if c.has_meta("v"):
			var v: Vector3 = c.get_meta("v")
			if v == Vector3.ZERO:
				continue
			v.y -= 9.8 * delta
			c.global_position += v * delta
			c.basis = c.basis.rotated(Vector3(v.z, 0.3, -v.x).normalized(), delta * 7.0)
			var floor_y: float = c.get_meta("floor") + site.position.y
			if c.global_position.y < floor_y + 0.1 and v.y < 0.0:
				v = Vector3(v.x * 0.5, -v.y * 0.35, v.z * 0.5)
				c.global_position.y = floor_y + 0.1
				if v.length() < 1.0:
					v = Vector3.ZERO
			c.set_meta("v", v)
			continue
		var d := car.affine_inverse() * c.global_position
		if absf(d.x) < half.x + 0.12 and absf(d.z) < half.y + 0.15 and game.vel.length() > 1.5:
			c.set_meta("floor", c.position.y)
			c.set_meta("v", game.vel * randf_range(0.7, 1.05) + car.basis.x * signf(d.x) * randf_range(1.0, 3.5) + Vector3.UP * (1.5 + game.vel.length() * 0.14))
			if not game.coop.guest:
				Sfx.play("tap", -3.0, randf_range(1.1, 1.35))
				game.tally("cones")


# --- Blitzer ---

static func _box() -> ArrayMesh:
	var k := Kit.new().use(Kit.METAL, 0.6, 0.01)
	k.cyl(Vector3(0, 0.85, 0), 0.075, 0.075, 1.7, 14, Color(0.34, 0.35, 0.34))
	k.use(Kit.PAINT, 0.6, 0.03)
	k.box(Vector3(0, 2.05, 0), Vector3(0.62, 0.86, 0.46), Color(0.40, 0.42, 0.41))
	k.box(Vector3(0, 2.50, 0), Vector3(0.70, 0.07, 0.56), Color(0.24, 0.25, 0.25))
	k.use(Kit.METAL, 0.1, 0.006)
	for y: float in [2.24, 1.88]:
		k.box(Vector3(0, y, 0.235), Vector3(0.42, 0.25, 0.02), Color(0.16, 0.16, 0.16))
	k.use(Kit.CHROME, 0.0, 0.0)
	k.cyl(Vector3(0, 2.24, 0.25), 0.095, 0.095, 0.03, 20, Color(0.10, 0.11, 0.14), Vector3(PI / 2, 0, 0))
	k.cyl(Vector3(0, 2.24, 0.266), 0.060, 0.060, 0.01, 20, Color(0.02, 0.02, 0.03), Vector3(PI / 2, 0, 0))
	k.use(Kit.PLASTER, 0.0, 0.0).box(Vector3(0, 1.88, 0.248), Vector3(0.36, 0.19, 0.01), Color(0.62, 0.20, 0.14))
	return k.mesh()


func _cams() -> void:
	var t: Track = game.track
	var s: float = game.s
	var alive := {}
	for c in t.cams:
		var at: float = c["i"] * Track.STEP
		if at - s > 240.0 or s - at > 40.0:
			continue
		alive[c["i"]] = true
		if not _boxes.has(c["i"]):
			var holder := Node3D.new()
			add_child(holder)
			holder.set_meta("home", t.at(at, 0.0))
			_put(holder, "cam_box", at, Track.EDGE + 0.25, 0.18)
			_limit(holder, at - 78.0)
			_boxes[c["i"]] = holder
		_follow(_boxes[c["i"]], at)
		var kmh: float = game.vel.length() * 3.6
		if not game.coop.guest and not c["used"] and s > at - 9.0 and s < at and game.state in [2, 6]:
			c["used"] = true
			if kmh > LIMIT + 2:
				Sfx.play("flash")
				game.ui.white()
				game.coop.share("flash", [], true)
				game.tally("photo")
				if not game.job.is_empty() and game.job[0] == "photo" and not game.jobs.has("photo"):
					game.spawn_item("photo")
					game.shout("Geblitzt mit %d km/h!" % int(kmh), "Da kommt dein Foto. Fang es!")
				else:
					var fine: int = mini(game.money, 2 if kmh > LIMIT + 20 else 1)
					game.money -= fine
					game.shout("Geblitzt mit %d km/h!" % int(kmh), "Erlaubt sind %d. Das kostet dich $%d" % [LIMIT, fine] if fine > 0 else "Erlaubt sind %d. Zum Glück bist du pleite" % LIMIT)
	for i: int in _boxes.keys():
		if not alive.has(i):
			_boxes[i].queue_free()
			_boxes.erase(i)


## Rundes Schild mit der erlaubten Geschwindigkeit.
func _limit(holder: Node3D, s: float) -> void:
	var n := Node3D.new()
	n.position = game.track.at(s, Track.EDGE + 0.2)
	n.rotation.y = game.track.heading(s)
	holder.add_child(n)
	var k := Kit.new().use(Kit.METAL, 0.6, 0.006)
	k.cyl(Vector3(0, 1.3, -0.04), 0.04, 0.04, 2.6, 10, Color(0.42, 0.42, 0.40))
	k.use(Kit.PAINT, 0.6, 0.004)
	k.cyl(Vector3(0, 2.35, 0), 0.46, 0.46, 0.03, 32, Color(0.66, 0.11, 0.07), Vector3(PI / 2, 0, 0))
	k.cyl(Vector3(0, 2.35, 0.012), 0.36, 0.36, 0.03, 32, Color(0.86, 0.84, 0.77), Vector3(PI / 2, 0, 0))
	k.node(n)
	var l := Label3D.new()
	l.text = str(LIMIT)
	l.font = UI.font()
	l.font_size = 90
	l.pixel_size = 0.0046
	l.outline_size = 0
	l.modulate = Color(0.08, 0.08, 0.08)
	l.position = Vector3(0, 2.35, 0.034)
	n.add_child(l)


# --- Sprungrampe ---

## Zusammengenagelte Bohlenrampe auf Ölfässern, mit aufgemalten Pfeilen.
static func _ramp() -> ArrayMesh:
	var k := Kit.new()
	var wood := Color(0.50, 0.37, 0.23)
	var long := 7.0
	var high := 1.15
	var at := func(f: float) -> Vector3: return Vector3(0, f * f * high * 0.4 + f * high * 0.6, -f * long)
	for n in 22:
		var f0: float = n / 22.0
		var f1: float = (n + 0.93) / 22.0
		var a: Vector3 = at.call(f0)
		var b: Vector3 = at.call(f1)
		k.use(Kit.WOOD, 0.8, 0.006).box((a + b) * 0.5 - Vector3(0, 0.03, 0), Vector3(3.3 + 0.10 * sin(n * 2.7), 0.06, a.distance_to(b)), wood.darkened(0.10 * fposmod(n * 0.37, 1.0)), Vector3(atan2(b.y - a.y, a.z - b.z), 0.012 * sin(n * 1.9), 0))
	for x: float in [-1.45, 0.0, 1.45]:
		for n in 6:
			var a: Vector3 = at.call(n / 6.0) + Vector3(x, -0.13, 0)
			var b: Vector3 = at.call((n + 1) / 6.0) + Vector3(x, -0.13, 0)
			k.box((a + b) * 0.5, Vector3(0.12, 0.14, a.distance_to(b) + 0.02), wood.darkened(0.35), Vector3(atan2(b.y - a.y, a.z - b.z), 0, 0))
	k.use(Kit.PAINT, 0.9, 0.01)
	for x: float in [-1.1, 0.0, 1.1]:
		var col := [Color(0.42, 0.16, 0.09), Color(0.24, 0.33, 0.33), Color(0.50, 0.38, 0.13)][int(x) + 1] as Color
		k.cyl(Vector3(x, 0.44, -6.45), 0.29, 0.29, 0.88, 20, col)
		for y: float in [0.24, 0.60]:
			k.cyl(Vector3(x, y, -6.45), 0.302, 0.302, 0.035, 20, col.darkened(0.2))
	for x: float in [-1.45, 1.45]:
		k.use(Kit.WOOD, 0.8, 0.008).rod(Vector3(x, 0.02, -5.6), Vector3(x, 0.98, -6.7), 0.05, wood.darkened(0.3), 6)
		k.rod(Vector3(x, 0.02, -3.6), Vector3(x, 0.52, -4.1), 0.045, wood.darkened(0.3), 6)
	# Drei Winkel zeigen nach oben
	k.use(Kit.PLASTER, 0.0, 0.0)
	for n in 3:
		var f := 0.24 + n * 0.22
		var p: Vector3 = at.call(f)
		var q: Vector3 = at.call(f + 0.09)
		var tilt := atan2(q.y - p.y, p.z - q.z)
		for s: float in [-1.0, 1.0]:
			k.box(p + Vector3(s * 0.38, 0.018, 0.0), Vector3(0.95, 0.012, 0.17), Color(0.80, 0.30, 0.10), (Basis(Vector3.RIGHT, tilt) * Basis(Vector3.UP, -s * 0.62)).get_euler())
	return k.mesh()


func _show_ramps() -> void:
	var t: Track = game.track
	var alive := {}
	for r in t.ramps:
		var at: float = r["i"] * Track.STEP
		if at - game.s > 240.0 or game.s - at > 40.0:
			continue
		alive[r["i"]] = true
		if not _ramps.has(r["i"]):
			var holder := Node3D.new()
			add_child(holder)
			holder.set_meta("home", t.at(at, 0.0))
			var m := _put(holder, "ramp", at, r["lat"])
			m.rotation.x = atan(t.slope(at))
			_ramps[r["i"]] = holder
		_follow(_ramps[r["i"]], at)
	for i: int in _ramps.keys():
		if not alive.has(i):
			_ramps[i].queue_free()
			_ramps.erase(i)


# --- Gewitter ---

## Der Host lässt es blitzen, der Donner folgt je nach Entfernung.
func _storm(delta: float) -> void:
	if game.coop.guest:
		return
	for b: Array in _thunder.duplicate():
		b[0] -= delta
		if b[0] <= 0.0:
			_thunder.erase(b)
			Sfx.play("thunder", b[1], b[2])
	if game.weather.kind != "storm":
		_next_bolt = 5.0
		return
	_next_bolt -= delta
	if _next_bolt > 0.0:
		return
	_next_bolt = randf_range(5.0, 15.0)
	var near := randf()
	# Meistens vor dem Auto, damit man ihn auch sieht.
	var turn: float = game.head + PI + randf_range(-0.9, 0.9)
	game.weather.strike(turn, near)
	game.coop.share("strike", [turn, near], true)
	_thunder.append([lerpf(2.6, 0.35, near), lerpf(-11.0, 0.0, near), randf_range(0.92, 1.06)])
