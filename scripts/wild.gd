class_name Wild
extends Node3D
## Offene Gebiete neben der Straße: Man darf hinunter ins Gelände. Dort stehen Bäume und Felsen, liegen Kisten, und jemand braucht Hilfe.
## Was wo steht, folgt aus dem Startwert des Gebiets. Der Host rechnet den Ablauf, now geht an alle.
## Orte sind Vector2(Meter ab Beginn des Gebiets, seitliche Lage).

const LONG := Track.OPEN_LEN * Track.STEP
const WIDE := Track.OPEN_WIDE
## Wo jemand steht, der Hilfe braucht.
const GIVER := Vector2(46.0, 15.0)
const TALK := 13.0
const TASKS := {
	"fawns": {"who": "Die Försterin", "pay": 4, "ask": "Drei Rehkitze haben sich verlaufen! Ich hab Fähnchen aufgestellt.", "go": "Halt neben den Kitzen an, sie springen hinten rein. Und fahr sanft!", "done": "Alle drei wohlauf! Danke, das war Rettung in letzter Minute."},
	"sheep": {"who": "Die Bäuerin", "pay": 5, "ask": "Meine Schafe sind ausgebüxt! Treib sie mir in den Pferch zurück.", "go": "Sie laufen vor dem Auto weg. Fahr langsam von hinten an sie heran!", "done": "Alle wieder drin! Du bist ja der reinste Hütehund."},
	"digs": {"who": "Die Archäologin", "pay": 5, "ask": "Unter dem Sand liegt ein ganzes Skelett! Nimm meinen Detektor mit.", "go": "Je schneller er piept, desto näher bist du. Halt an, wenn er durchpiept!", "done": "Vollständig! Das wird eine Sensation. Hier, dein Anteil."},
	"photo": {"who": "Der Fotograf", "pay": 5, "ask": "Hier lebt ein scheuer Hirsch. Ich brauche drei Bilder von ihm!", "go": "Fahr ganz langsam heran und halt kurz an. Wer rast, verscheucht ihn.", "done": "Gestochen scharf! Die Zeitung wird sich darum reißen."},
	"hunt": {"who": "Der Jäger", "pay": 7, "ask": "Drei Wildschweine wühlen hier alles um. Ich seh nicht mehr gut genug zum Schießen!", "go": "Nimm mein Gewehr, es lehnt am Beifahrersitz. Lad die Schweine hinten ein!", "done": "Drei Stück! Heute Abend gibt es Braten. Hier, für dich."},
}

## Was in welcher Landschaft herumsteht.
const TREES := [["rock", "rock", "cactus", "cactus", "dead"], ["rock"], ["fir_snow", "fir_snow", "sap_snow", "fir_snow"], ["fir", "fir2", "pine", "leaf", "gold", "log"], ["sakura", "sakura_pale", "fir2", "sakura", "leaf"]]

var game: Node
## Gerade nahes Gebiet: i, st (0 wartet, 1 läuft, 2 geschafft, 3 vorbei), t, got (erledigte Ziele), pets [u, lat, blick, gang], box (geöffnete Kisten)
var now := {}
var _root: Node3D
var _plan := {}
var _shown := -1
var _said := false
var _calm := 0.0
var _beep := 0.0
var _things := {}
var _trunk := Node3D.new()
var _load_shown := -1
var _seen: Array = []
var _scare: Array = [0.0, 0.0, 0.0]
var _gun := MeshInstance3D.new()


func reset() -> void:
	now = {}
	_shown = -1
	_load_shown = -1
	if _root:
		_root.queue_free()
		_root = null


## Alles, was im Gebiet p steht. Rechnet nur aus dem Startwert.
static func plan(p: Dictionary, biome: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([p["seed"], p["i"], "wild"])
	var task: String = p["task"]
	var out := {"task": task, "goals": [], "crates": [], "pen": Vector2.ZERO, "props": []}
	var used: Array[Vector2] = [GIVER]
	var spot := func(gap: float, near: float) -> Vector2:
		for n in 60:
			var q := Vector2(rng.randf_range(20.0, LONG - 20.0), rng.randf_range(near, WIDE - 7.0) * (1.0 if rng.randf() < 0.5 else -1.0))
			if used.all(func(o: Vector2) -> bool: return o.distance_to(q) > gap):
				used.append(q)
				return q
		return Vector2(LONG * 0.5, WIDE * 0.5)
	if task == "sheep":
		out["pen"] = Vector2(LONG * 0.5, 34.0 * (1.0 if rng.randf() < 0.5 else -1.0))
		used.append(out["pen"])
	for n in {"fawns": 3, "sheep": 4, "digs": 4, "photo": 5, "hunt": 3}[task]:
		out["goals"].append(spot.call(38.0, 20.0))
	for n in 3:
		out["crates"].append(spot.call(20.0, 20.0))
	var kinds: Array = TREES[biome] + ["rock", "rock"]
	for n in 40 if biome == Track.Biome.DESERT else 54:
		var q := Vector2(rng.randf_range(4.0, LONG - 4.0), rng.randf_range(16.0, WIDE - 1.0) * (1.0 if rng.randf() < 0.5 else -1.0))
		var kind: String = kinds[rng.randi() % kinds.size()]
		if used.any(func(o: Vector2) -> bool: return o.distance_to(q) < (13.0 if o == out["pen"] else 8.0)):
			continue
		out["props"].append({"at": q, "kind": kind, "size": rng.randf_range(1.5, 2.6) if kind == "rock" else rng.randf_range(0.85, 1.4), "turn": rng.randf() * TAU})
	return out


func area(s: float, room := 0.0) -> Dictionary:
	return game.track.peril("open", s, room, room)


## Ort im Gebiet: Meter ab Beginn und seitliche Lage.
func here() -> Vector2:
	return Vector2(game.s - int(now["i"]) * Track.STEP, game.lat)


func _place(n: Node3D, at: Vector2, turn := 0.0, up := 0.0) -> void:
	var t: Track = game.track
	var s: float = int(now["i"]) * Track.STEP + at.x
	n.position = t.at(s, at.y) + Vector3.UP * (t.ground(s, at.y) + up)
	n.rotation.y = t.heading(s) + turn


func task() -> Dictionary:
	return TASKS[_plan["task"]]


func update(delta: float) -> void:
	var p := area(game.s, 480.0)
	if p.is_empty():
		if _root:
			reset()
		_load(0, "")
		_gun.visible = false
		return
	if not game.coop.guest and (now.is_empty() or now["i"] != p["i"]):
		now = {"i": p["i"], "st": 0, "t": 0.0, "got": [], "box": [], "pets": []}
		_said = false
	if now.is_empty() or now["i"] != p["i"]:
		return
	if _shown != p["i"]:
		_build(p)
	if not game.coop.guest and game.state in [2, 6]:
		_host(delta)
	_show(delta)


func _say(text: String, more := "") -> void:
	Sfx.play("mumble", -3.0, {"photo": 1.0, "hunt": 0.85}.get(_plan["task"], 1.35))
	game.shout(task()["who"], text + ("\n" + more if more != "" else ""))


## Hupen neben der wartenden Person nimmt den Auftrag an.
func honk() -> void:
	if now.is_empty() or _plan.is_empty() or now["st"] != 0 or here().distance_to(GIVER) > TALK:
		return
	now["st"] = 1
	now["t"] = 0.0
	if _plan["task"] == "hunt":
		now.merge({"gun": "", "down": []}, true)
		_scare = [0.0, 0.0, 0.0]
	_calm = 0.0
	Sfx.play("coin")
	_say(task()["go"])


func _finish() -> void:
	now["st"] = 2
	game.money += task()["pay"]
	Sfx.play("coin")
	_say(task()["done"], "Du bekommst $%d" % task()["pay"])
	game.tally("aid")


func _host(delta: float) -> void:
	var h := here()
	var v: float = game.vel.length()
	var inside := h.x > -4.0 and h.x < LONG + 4.0
	for n in _plan["crates"].size():
		if not n in now["box"] and h.distance_to(_plan["crates"][n]) < 3.4:
			now["box"].append(n)
			Sfx.play("barrel", 0.0, 1.2)
			if n == 0:
				game.spawn_item("can")
				game.shout("Kiste gefunden", "Ein voller Kanister liegt im Auto")
			else:
				game.money += 2
				Sfx.play("coin")
				game.shout("Kiste gefunden", "Darin waren $2")
	if now["st"] == 0:
		if inside and not _said and v < 4.0 and h.distance_to(GIVER) < TALK:
			_said = true
			_say(task()["ask"], "Hupe, wenn du hilfst")
		if _plan["task"] in ["sheep", "hunt"] and now["pets"].is_empty():
			for g: Vector2 in _plan["goals"]:
				now["pets"].append([g.x, g.y, 0.0, 0.0])
		elif _plan["task"] == "photo" and now["pets"].is_empty():
			var g: Vector2 = _plan["goals"][0]
			now["pets"].append([g.x, g.y, 0.0, 0.0])
		return
	if now["st"] != 1:
		return
	now["t"] += delta
	if h.x > LONG + 12.0 or h.x < -12.0:
		now["st"] = 3
		game.shout(task()["who"], "Schade, dann vielleicht ein andermal!")
		return
	_calm = _calm + delta if v < 1.5 else 0.0
	match _plan["task"]:
		"fawns":
			for n in 3:
				if not n in now["got"] and _calm > 0.4 and h.distance_to(_plan["goals"][n]) < 6.0:
					now["got"].append(n)
					_calm = 0.0
					Sfx.play("hooves", -4.0, 1.5)
					game.shout("Ein Kitz springt hinten rein", "%d von 3" % now["got"].size() if now["got"].size() < 3 else "Alle da, zurück zur Försterin!")
			if now["got"].size() == 3 and _calm > 0.3 and h.distance_to(GIVER) < TALK:
				_finish()
		"digs":
			for n in 4:
				if not n in now["got"] and _calm > 1.2 and h.distance_to(_plan["goals"][n]) < 5.0:
					now["got"].append(n)
					_calm = 0.0
					Sfx.play("rocks", -8.0, 1.5)
					game.shout("Ausgegraben!", "%s, %d von 4" % [["Ein Oberschenkel", "Ein Haufen Rippen", "Ein Wirbel", "Der Schädel"][n], now["got"].size()] if now["got"].size() < 4 else "Das letzte Stück, zurück zur Archäologin!")
			if now["got"].size() == 4 and _calm > 0.3 and h.distance_to(GIVER) < TALK:
				_finish()
		"sheep":
			_drive_sheep(delta, h)
		"photo":
			_stalk(delta, h, v)
		"hunt":
			_roam(delta, h)


## Schafe laufen vor dem Auto davon und bleiben dabei halbwegs beisammen. Wer im Pferch ist, bleibt drin.
func _drive_sheep(delta: float, h: Vector2) -> void:
	var pen: Vector2 = _plan["pen"]
	for n in now["pets"].size():
		var q: Array = now["pets"][n]
		var at := Vector2(q[0], q[1])
		var go := Vector2.ZERO
		if n in now["got"]:
			var home := pen + Vector2.from_angle(n * TAU / 4.0) * 2.6
			go = (home - at).limit_length(2.0)
			if go.length() < 0.3:
				go = Vector2.ZERO
		else:
			var away := at - h
			var near := clampf((17.0 - away.length()) / 9.0, 0.0, 1.0)
			if near > 0.0:
				# Ist der Pferch schon nah, wollen sie von selbst hinein.
				var to := (pen - at).normalized()
				var lure := 0.55 if at.distance_to(pen) < 24.0 and to.dot(away.normalized()) > -0.2 else 0.12
				go = (away.normalized() + to * lure).normalized() * near * 6.5
			if at.distance_to(pen) < 7.0:
				now["got"].append(n)
				Sfx.play("coin")
				game.shout("Ein Schaf ist drin", "%d von %d" % [now["got"].size(), now["pets"].size()])
		var next := at + go * delta
		next = Vector2(clampf(next.x, 8.0, LONG - 8.0), clampf(next.y, -WIDE + 5.0, WIDE - 5.0))
		q[0] = next.x
		q[1] = next.y
		if go.length() > 0.3:
			q[2] = atan2(-go.y, go.x)
		q[3] = clampf(go.length() / 5.0, 0.0, 1.0)
	if now["got"].size() == now["pets"].size():
		_finish()


func hunting() -> bool:
	return not now.is_empty() and not _plan.is_empty() and _plan["task"] == "hunt" and now["st"] == 1 and now.has("gun")


## Gewehr nehmen oder zurücklegen. Es gibt nur eins.
func take_gun(who: String, up: bool) -> void:
	if hunting() and now["gun"] == ("" if up else who):
		now["gun"] = who if up else ""


## Welches Wildschwein liegt auf dieser Linie? -1: keins. Jeder rechnet mit dem, was er selbst sieht.
func aimed(from: Vector3, dir: Vector3) -> int:
	var best := -1
	var near := 110.0
	for n in _things.get("pets", []).size():
		var pet: Node3D = _things["pets"][n]
		if _has("down", n) or not pet.visible:
			continue
		var to := pet.global_position + Vector3.UP * 0.45 - from
		var along := to.dot(dir)
		if along > 1.0 and along < near and (to - dir * along).length() < 0.62 + along * 0.004:
			best = n
			near = along
	return best


func shot(n: int) -> void:
	if not hunting():
		return
	for k in 3:
		_scare[k] = 3.5
	if n >= 0 and n < 3 and not _has("down", n):
		now["down"].append(n)
		game.shout("Getroffen!", "Fahr hin und halt an, um es einzuladen")


## Wildschweine wühlen herum, laufen vor dem Auto davon und nach jedem Schuss noch weiter.
func _roam(delta: float, h: Vector2) -> void:
	# Wer das Gewehr hatte und gegangen ist, hat es dagelassen.
	if now["gun"] != "" and now["gun"] != "host" and not game.coop.mates.keys().any(func(id: String) -> bool: return id.right(6) == now["gun"] or id == now["gun"]):
		now["gun"] = ""
	for n in 3:
		var q: Array = now["pets"][n]
		var at := Vector2(q[0], q[1])
		if _has("down", n):
			q[3] = 0.0
			if not _has("got", n) and _calm > 0.5 and h.distance_to(at) < 6.5:
				now["got"].append(n)
				_calm = 0.0
				Sfx.play("thud", 0.0, 0.8)
				game.shout("Eingeladen", "%d von 3" % now["got"].size() if now["got"].size() < 3 else "Das war das letzte, zurück zum Jäger!")
			continue
		_scare[n] = maxf(_scare[n] - delta, 0.0)
		var away := at - h
		var go := Vector2.ZERO
		if away.length() < 15.0 or _scare[n] > 0.0 and away.length() < 55.0:
			go = away.normalized().rotated(sin(now["t"] * 0.9 + n * 2.0) * 0.7) * 6.0
		else:
			# Gemächlich um die eigene Stelle
			var spot: Vector2 = _plan["goals"][n] + Vector2.from_angle(now["t"] * 0.13 + n * 2.0) * 7.0
			go = (spot - at).limit_length(1.3)
		var next := at + go * delta
		var fit := Vector2(clampf(next.x, 10.0, LONG - 10.0), clampf(next.y, -WIDE + 6.0, WIDE - 6.0))
		if fit != next and go.length() > 2.0:
			# Am Rand entlang statt dagegen
			fit += Vector2(signf(away.x + 0.01) * 4.0 * delta if fit.x == next.x else 0.0, signf(away.y + 0.01) * 4.0 * delta if fit.y == next.y else 0.0)
		q[0] = clampf(fit.x, 10.0, LONG - 10.0)
		q[1] = clampf(fit.y, -WIDE + 6.0, WIDE - 6.0)
		if go.length() > 0.3:
			q[2] = atan2(-go.y, go.x)
		q[3] = clampf(go.length() / 5.0, 0.0, 1.0)
	if now["got"].size() == 3 and _calm > 0.3 and h.distance_to(GIVER) < TALK:
		_finish()


## Der Hirsch hält nur still, wenn man sich langsam nähert. Nach jedem Bild zieht er weiter.
func _stalk(delta: float, h: Vector2, v: float) -> void:
	var q: Array = now["pets"][0]
	var at := Vector2(q[0], q[1])
	var goal: Vector2 = _plan["goals"][int(now["hop"]) % 5] if now.has("hop") else _plan["goals"][0]
	var left := goal - at
	if left.length() > 0.5:
		var step := left.normalized() * minf(13.0 * delta, left.length())
		q[0] += step.x
		q[1] += step.y
		q[2] = atan2(-left.y, left.x)
		q[3] = 1.0
		return
	q[3] = 0.0
	var far := at.distance_to(h)
	if far < 9.0 or far < 36.0 and v > 8.0:
		now["hop"] = int(now.get("hop", 0)) + 1
		Sfx.play("hooves", -3.0)
		game.shout("Verscheucht!", "Langsamer heranfahren", true)
	elif far < 24.0 and _calm > 0.7:
		_calm = 0.0
		now["got"].append(now["got"].size())
		now["hop"] = int(now.get("hop", 0)) + 1
		Sfx.play("flash")
		if now["got"].size() == 3:
			_finish()
		else:
			game.shout("Klick!", "%d von 3 Bildern" % now["got"].size())


# --- Was man sieht ---

func _build(p: Dictionary) -> void:
	if _root:
		_root.queue_free()
	_shown = p["i"]
	_plan = plan(p, game.track.main.biome[p["i"]])
	_root = Node3D.new()
	add_child(_root)
	_things = {"goals": [], "crates": [], "pets": []}
	_seen = []
	var who := _add("wild_lady" if _plan["task"] == "sheep" else "wild_" + _plan["task"])
	_things["who"] = who
	_things["camp"] = _add("wild_camp")
	for n in 3:
		_things["crates"].append(_add("wild_crate"))
	match _plan["task"]:
		"fawns":
			for n in 3:
				var kid := Deer.new()
				_root.add_child(kid)
				kid.stag(false)
				kid.scale = Vector3.ONE * 0.52
				_things["goals"].append([kid, _add("wild_flag")])
		"digs":
			for n in 4:
				_things["goals"].append([_add("wild_hole"), null])
		"sheep":
			_things["pen"] = _add("wild_pen")
			for n in 4:
				_things["pets"].append(_add("wild_sheep"))
		"hunt":
			for n in 3:
				_things["pets"].append(_add("wild_boar"))
		"photo":
			var d := Deer.new()
			_root.add_child(d)
			d.stag(true)
			_things["pets"].append(d)


func _add(id: String) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = Kit.baked(id, PARTS[id])
	_root.add_child(m)
	return m


func _show(delta: float) -> void:
	var h := here()
	var t: Track = game.track
	var who: Node3D = _things["who"]
	var to := h - GIVER
	_place(who, GIVER, atan2(-to.y, to.x) if to.length() < 60.0 else PI / 2)
	_place(_things["camp"], GIVER + Vector2(5.0, 5.5), 0.5)
	for n in 3:
		_things["crates"][n].visible = not _has("box", n)
		_place(_things["crates"][n], _plan["crates"][n], n * 1.3)
	for n in _things["goals"].size():
		var pair: Array = _things["goals"][n]
		var got := _has("got", n)
		pair[0].visible = got if _plan["task"] == "digs" else not got
		_place(pair[0], _plan["goals"][n], n * 2.1)
		if pair[1]:
			pair[1].visible = not got
			_place(pair[1], _plan["goals"][n] + Vector2(1.6, 1.0))
	if _things.has("pen"):
		_place(_things["pen"], _plan["pen"])
	for n in mini(_things["pets"].size(), now["pets"].size()):
		var q: Array = now["pets"][n]
		if _seen.size() <= n:
			_seen.append([q[0], q[1], q[2]])
		var w: Array = _seen[n]
		var k := 1.0 - exp(-9.0 * delta)
		w[0] = lerpf(w[0], q[0], k)
		w[1] = lerpf(w[1], q[1], k)
		w[2] = lerp_angle(w[2], q[2], 1.0 - exp(-5.0 * delta))
		var pet: Node3D = _things["pets"][n]
		var trot := absf(sin(Time.get_ticks_msec() * 0.011 + n)) * 0.12 * float(q[3]) if _plan["task"] in ["sheep", "hunt"] else 0.0
		_place(pet, Vector2(w[0], w[1]), w[2], trot)
		if _plan["task"] == "hunt":
			var lies := now.has("down") and _has("down", n)
			pet.visible = not _has("got", n)
			pet.rotation.z = lerpf(pet.rotation.z, 1.45 if lies else 0.0, 1.0 - exp(-8.0 * delta))
			if lies:
				pet.position.y += 0.16
		if pet is Deer:
			pet.gait = move_toward(pet.gait, q[3], delta * 3.0)
	# Der Detektor piept umso schneller, je näher das nächste Stück liegt.
	if _plan["task"] == "digs" and now["st"] == 1 and not game.coop.guest:
		var near := 999.0
		for n in 4:
			if not _has("got", n):
				near = minf(near, h.distance_to(_plan["goals"][n]))
		_beep -= delta
		if _beep <= 0.0 and near < 75.0:
			_beep = clampf(near / 42.0, 0.09, 1.7)
			Sfx.play("tap", -9.0, 2.6 if near > 5.0 else 3.4)
	_load(now["got"].size() if now["st"] == 1 else 0, _plan["task"])
	_hold_gun()


## Das Gewehr lehnt am Beifahrersitz, liegt im Anschlag oder schaut bei einem Mitspieler zum Fenster hinaus.
func _hold_gun() -> void:
	_gun.visible = hunting()
	if not _gun.visible:
		return
	if _gun.mesh == null:
		_gun.mesh = Kit.baked("wild_gun", PARTS["wild_gun"])
	if _gun.get_parent() == null:
		game.cargo.add_child(_gun)
	if game.aiming:
		return
	_gun.transform = Transform3D(Basis.from_euler(Vector3(1.22, 0.25, 0.0)), Vector3(0.52, 0.66, -0.02)) if now["gun"] == "" else Transform3D(Basis(Vector3.UP, -PI / 2 + 0.25), Vector3(0.86, 1.14, -0.05))


func gun_at() -> Vector3:
	return _gun.global_position + game.body.global_basis.y * 0.12


func _has(list: String, n: int) -> bool:
	return now.get(list, []).any(func(x: float) -> bool: return int(x) == n)


## Was man eingesammelt hat, sitzt oder liegt hinten im Auto. Dort rollt nichts.
func _load(count: int, kind: String) -> void:
	if count == _load_shown or _trunk.get_parent() == null and count == 0:
		return
	if _trunk.get_parent() == null:
		game.cargo.add_child(_trunk)
	_load_shown = count
	for c in _trunk.get_children():
		c.queue_free()
	if not kind in ["fawns", "digs", "hunt"]:
		return
	for n in count:
		var m: Node3D
		if kind == "fawns":
			m = Deer.new()
			_trunk.add_child(m)
			m.stag(false)
			m.scale = Vector3.ONE * 0.29
			m.rotation.y = [0.2, -0.25, 0.05][n]
			m.position = Vector3([0.1 if game.rider.aboard() else -0.42, 0.45, 0.02][n], 0.40, [1.12, 1.16, 1.20][n])
		elif kind == "hunt":
			m = MeshInstance3D.new()
			m.mesh = Kit.baked("wild_boar", PARTS["wild_boar"])
			_trunk.add_child(m)
			m.scale = Vector3.ONE * 0.44
			m.rotation = Vector3(0, [0.3, -0.2, PI / 2][n], 1.45)
			m.position = Vector3([0.12 if game.rider.aboard() else -0.34, 0.40, 0.25][n], [0.58, 0.58, 0.74][n], [1.12, 1.15, 1.22][n])
		else:
			m = MeshInstance3D.new()
			m.mesh = Kit.baked("wild_bone_%d" % n, PARTS["wild_bone_%d" % n])
			_trunk.add_child(m)
			m.position = Vector3([-0.40, 0.35, -0.05, 0.1][n], 0.60, [1.0, 1.05, 1.35, 0.95][n])


## Feste Dinge, an denen man hängen bleibt: [Ort, halbe Größe, Name]
static func solid(prop: Dictionary) -> Array:
	match prop["kind"]:
		"rock":
			return [Vector2.ONE * prop["size"] * 0.55, "den Felsen"]
		"log":
			return [Vector2(1.5, 0.35) * prop["size"], "den Baumstamm"]
		"cactus":
			return [Vector2.ONE * 0.35, "den Kaktus"]
	return [Vector2.ONE * 0.38, "den Baum"]


# --- Formen ---

static var PARTS := {
	"wild_fawns": _person.bind(Color(0.24, 0.34, 0.20), Color(0.30, 0.25, 0.18), Color(0.20, 0.27, 0.16), true),
	"wild_lady": _person.bind(Color(0.62, 0.24, 0.20), Color(0.24, 0.28, 0.40), Color(0.80, 0.68, 0.38), true),
	"wild_digs": _person.bind(Color(0.72, 0.62, 0.44), Color(0.46, 0.38, 0.26), Color(0.66, 0.55, 0.36), true),
	"wild_photo": _person.bind(Color(0.20, 0.30, 0.42), Color(0.22, 0.22, 0.24), Color(0.15, 0.15, 0.17), false),
	"wild_hunt": _person.bind(Color(0.30, 0.34, 0.22), Color(0.26, 0.20, 0.14), Color(0.16, 0.22, 0.13), false),
	"wild_boar": _boar, "wild_gun": _rifle, "wild_camp": _camp, "wild_crate": _crate, "wild_flag": _flag, "wild_hole": _hole, "wild_pen": _pen, "wild_sheep": _sheep,
	"wild_bone_0": _bone.bind(0), "wild_bone_1": _bone.bind(1), "wild_bone_2": _bone.bind(2), "wild_bone_3": _bone.bind(3),
}


## Eine Person, 1,75 m groß, schaut nach -z und winkt.
static func _person(shirt: Color, trousers: Color, hat: Color, long_hair: bool, sits := false) -> ArrayMesh:
	var k := Kit.new()
	var skin := Color(0.66, 0.45, 0.34)
	var hair := Color(0.28, 0.17, 0.10)
	for x: float in [-1.0, 1.0]:
		var leg := PackedVector3Array([Vector3(x * 0.10, 0.92, 0), Vector3(x * 0.11, 0.50, -0.02), Vector3(x * 0.12, 0.10, 0.01)])
		if sits:
			leg = PackedVector3Array([Vector3(x * 0.09, 0.93, 0), Vector3(x * 0.11, 0.98, -0.40), Vector3(x * 0.12, 0.56, -0.46)])
		k.use(Kit.CLOTH, 0.5, 0.0).tube(leg, PackedFloat32Array([0.095, 0.075, 0.062]), trousers, 14)
		k.use(Kit.LEATHER, 0.5, 0.0).blob(leg[2] + Vector3(0, -0.05, -0.06), Vector3(0.065, 0.06, 0.14), Color(0.17, 0.11, 0.07), 2, 14, 8, 0.0)
	k.use(Kit.CLOTH, 0.4, 0.0)
	k.blob(Vector3(0, 1.17, 0), Vector3(0.20, 0.32, 0.135), shirt, 3, 20, 12, 0.03)
	k.blob(Vector3(0, 0.95, 0), Vector3(0.175, 0.12, 0.125), trousers, 3, 18, 10, 0.02)
	# Ein Arm hängt, der andere winkt. Im Sitzen liegen beide Hände auf den Knien.
	var arms := [[Vector3(-0.19, 1.36, 0), Vector3(-0.27, 1.12, 0.02), Vector3(-0.25, 0.92, -0.07)], [Vector3(0.19, 1.36, 0), Vector3(0.36, 1.44, -0.04), Vector3(0.40, 1.70, -0.08)]]
	if sits:
		arms = [[Vector3(-0.19, 1.36, 0), Vector3(-0.25, 1.14, -0.05), Vector3(-0.13, 1.07, -0.28)], [Vector3(0.19, 1.36, 0), Vector3(0.25, 1.14, -0.05), Vector3(0.13, 1.07, -0.28)]]
	for arm: Array in arms:
		k.use(Kit.CLOTH, 0.4, 0.0).blob(arm[0], Vector3(0.072, 0.072, 0.068), shirt.lightened(0.02), 2, 14, 9, 0.0)
		k.use(Kit.CLOTH, 0.4, 0.0).tube(PackedVector3Array(arm), PackedFloat32Array([0.062, 0.052, 0.041]), shirt.lightened(0.04), 12)
		k.use(Kit.PLASTER, 0.0, 0.0).blob(arm[2] + (arm[2] - arm[1]).normalized() * 0.07, Vector3(0.040, 0.060, 0.034), skin, 4, 12, 8, 0.0)
	k.use(Kit.PLASTER, 0.0, 0.0)
	k.tube(PackedVector3Array([Vector3(0, 1.40, 0.01), Vector3(0, 1.53, 0)]), PackedFloat32Array([0.055, 0.05]), skin, 12)
	k.blob(Vector3(0, 1.62, 0), Vector3(0.088, 0.118, 0.100), skin, 2, 20, 14, 0.0)
	k.blob(Vector3(0, 1.605, -0.104), Vector3(0.015, 0.020, 0.020), skin.darkened(0.06), 2, 10, 8, 0.0)
	k.blob(Vector3(0, 1.560, -0.090), Vector3(0.026, 0.006, 0.010), Color(0.44, 0.20, 0.17), 2, 10, 6, 0.0)
	for x: float in [-1.0, 1.0]:
		k.blob(Vector3(x * 0.034, 1.635, -0.089), Vector3(0.013, 0.010, 0.008), Color(0.93, 0.92, 0.88), 1, 10, 7, 0.0)
		k.blob(Vector3(x * 0.034, 1.635, -0.096), Vector3(0.006, 0.007, 0.004), Color(0.05, 0.04, 0.03), 1, 8, 6, 0.0)
		k.blob(Vector3(x * 0.088, 1.62, 0.0), Vector3(0.014, 0.026, 0.018), skin, 1, 10, 7, 0.0)
	k.use(Kit.CLOTH, 0.2, 0.0)
	k.blob(Vector3(0, 1.655, 0.022), Vector3(0.096, 0.105, 0.098), hair, 5, 18, 12, 0.03)
	if long_hair:
		k.tube(PackedVector3Array([Vector3(0, 1.64, 0.09), Vector3(0.02, 1.50, 0.14), Vector3(0.05, 1.28, 0.145)]), PackedFloat32Array([0.05, 0.042, 0.014]), hair, 12)
	k.use(Kit.FELT, 0.3, 0.0)
	k.cyl(Vector3(0, 1.705, 0.005), 0.175, 0.165, 0.014, 24, hat)
	k.cyl(Vector3(0, 1.755, 0.005), 0.105, 0.085, 0.10, 20, hat)
	k.cyl(Vector3(0, 1.722, 0.005), 0.107, 0.106, 0.026, 20, hat.darkened(0.5))
	if sits:
		# Ursprung unter dem Sitz: Die Sitzfläche liegt 0,42 m darüber.
		for n in k.verts.size():
			k.verts[n].y -= 0.46
	return k.mesh()


## Wildschwein, schaut nach -z, 1,3 m lang.
static func _boar() -> ArrayMesh:
	var k := Kit.new()
	var fur := Color(0.46, 0.34, 0.25)
	k.use(Kit.CLOTH, 0.1, 0.0)
	k.blob(Vector3(0, 0.56, 0.12), Vector3(0.23, 0.28, 0.48), fur, 4, 20, 13, 0.05)
	k.blob(Vector3(0, 0.62, -0.18), Vector3(0.22, 0.30, 0.30), fur.darkened(0.12), 6, 18, 12, 0.05)
	k.tube(PackedVector3Array([Vector3(0, 0.60, -0.36), Vector3(0, 0.52, -0.58), Vector3(0, 0.45, -0.78)]), PackedFloat32Array([0.19, 0.125, 0.065]), fur.lightened(0.03), 16)
	k.tube(PackedVector3Array([Vector3(0, 0.84, 0.35), Vector3(0, 0.92, 0.0), Vector3(0, 0.88, -0.30)]), PackedFloat32Array([0.02, 0.055, 0.025]), fur.darkened(0.55), 8)
	k.tube(PackedVector3Array([Vector3(0, 0.66, 0.56), Vector3(0.02, 0.56, 0.68), Vector3(0.0, 0.42, 0.68)]), PackedFloat32Array([0.022, 0.014, 0.02]), fur.darkened(0.3), 7)
	for x: float in [-1.0, 1.0]:
		k.tube(PackedVector3Array([Vector3(x * 0.10, 0.70, -0.40), Vector3(x * 0.15, 0.82, -0.41)]), PackedFloat32Array([0.055, 0.008]), fur.darkened(0.2), 8)
		for z: float in [-0.24, 0.38]:
			k.tube(PackedVector3Array([Vector3(x * 0.13, 0.46, z), Vector3(x * 0.13, 0.22, z + 0.02), Vector3(x * 0.13, 0.03, z)]), PackedFloat32Array([0.085, 0.045, 0.035]), fur.darkened(0.3), 10)
	k.use(Kit.PLASTER, 0.0, 0.0)
	k.blob(Vector3(0, 0.45, -0.80), Vector3(0.062, 0.058, 0.03), Color(0.36, 0.24, 0.21), 2, 12, 8, 0.0)
	for x: float in [-1.0, 1.0]:
		k.blob(Vector3(x * 0.088, 0.60, -0.55), Vector3(0.014, 0.016, 0.014), Color(0.03, 0.02, 0.02), 1, 8, 6, 0.0)
		k.tube(PackedVector3Array([Vector3(x * 0.055, 0.41, -0.69), Vector3(x * 0.10, 0.44, -0.72), Vector3(x * 0.105, 0.51, -0.71)]), PackedFloat32Array([0.013, 0.011, 0.003]), Color(0.88, 0.84, 0.72), 7)
	return k.mesh()


## Jagdgewehr, Lauf nach -z, Ursprung am Abzug.
static func _rifle() -> ArrayMesh:
	var k := Kit.new()
	var steel := Color(0.22, 0.22, 0.24)
	var wood := Color(0.34, 0.19, 0.10)
	k.use(Kit.WOOD, 0.4, 0.0)
	k.tube(PackedVector3Array([Vector3(0, -0.075, 0.40), Vector3(0, -0.045, 0.22), Vector3(0, -0.02, 0.06), Vector3(0, -0.008, -0.16), Vector3(0, -0.004, -0.36)]), PackedFloat32Array([0.052, 0.040, 0.026, 0.028, 0.019]), wood, 14)
	k.use(Kit.PAINT, 0.2, 0.0)
	k.box(Vector3(0, 0.014, -0.02), Vector3(0.034, 0.040, 0.20), steel)
	k.rod(Vector3(0, 0.020, -0.10), Vector3(0, 0.020, -0.80), 0.0095, steel, 12)
	k.rod(Vector3(0, 0.062, -0.12), Vector3(0, 0.062, 0.10), 0.017, steel, 14)
	k.rod(Vector3(0, 0.062, -0.17), Vector3(0, 0.062, -0.12), 0.024, steel, 14)
	k.rod(Vector3(0, 0.062, 0.10), Vector3(0, 0.062, 0.14), 0.022, steel, 14)
	k.rod(Vector3(0.015, 0.018, 0.04), Vector3(0.065, 0.004, 0.05), 0.006, steel.lightened(0.3), 8)
	k.blob(Vector3(0.07, 0.002, 0.05), Vector3.ONE * 0.012, steel.lightened(0.2), 1, 10, 7, 0.0)
	k.tube(PackedVector3Array([Vector3(0, -0.02, -0.05), Vector3(0, -0.055, -0.03), Vector3(0, -0.055, 0.01), Vector3(0, -0.03, 0.04)]), PackedFloat32Array([0.004, 0.004, 0.004, 0.004]), steel, 6)
	return k.mesh()


## Zelt, Klapptisch und Kiste neben der Person.
static func _camp() -> ArrayMesh:
	var k := Kit.new()
	var cloth := Color(0.62, 0.52, 0.34)
	k.use(Kit.CLOTH, 0.5, 0.0)
	for x: float in [-1.0, 1.0]:
		k.quad(Vector3(x * 1.35, -0.1, -1.6), Vector3(x * 1.35, -0.1, 1.6), Vector3(0, 1.75, 1.6), Vector3(0, 1.75, -1.6), cloth, Vector3(0, 0.3, 0))
		k.quad(Vector3(x * 1.33, -0.1, -1.6), Vector3(x * 1.33, -0.1, 1.6), Vector3(0, 1.73, 1.6), Vector3(0, 1.73, -1.6), cloth.darkened(0.3), Vector3(x * 5.0, 2.0, 0))
		k.tri(Vector3(x * 1.35, -0.1, 1.6), Vector3(0, -0.1, 1.6), Vector3(0, 1.75, 1.6), cloth.darkened(0.08), Vector3(0, 0.3, 0))
	k.tri(Vector3(-1.35, -0.1, -1.6), Vector3(-0.35, -0.1, -1.6), Vector3(0, 1.75, -1.6), cloth.darkened(0.12), Vector3(0, 0.3, 0))
	k.use(Kit.WOOD, 0.6, 0.0)
	for z: float in [-1.65, 1.65]:
		k.rod(Vector3(0, -0.1, z), Vector3(0, 1.9, z), 0.035, Color(0.36, 0.25, 0.15), 8)
	k.use(Kit.WOOD, 0.5, 0.02).box(Vector3(2.5, 0.72, -0.8), Vector3(1.3, 0.05, 0.7), Color(0.46, 0.33, 0.21))
	for x: float in [1.95, 3.05]:
		for z: float in [-1.08, -0.52]:
			k.rod(Vector3(x, 0.7, z), Vector3(x, -0.1, z), 0.025, Color(0.36, 0.25, 0.15), 6)
	k.use(Kit.PAINT, 0.4, 0.02).box(Vector3(2.3, 0.84, -0.8), Vector3(0.34, 0.20, 0.24), Color(0.20, 0.36, 0.34))
	k.use(Kit.METAL, 0.3, 0.0).cyl(Vector3(2.85, 0.81, -0.7), 0.06, 0.05, 0.13, 14, Color(0.62, 0.62, 0.60))
	return k.mesh()


static func _crate() -> ArrayMesh:
	var k := Kit.new().use(Kit.WOOD, 0.6, 0.015)
	var wood := Color(0.52, 0.37, 0.22)
	k.box(Vector3(0, 0.42, 0), Vector3(1.0, 0.84, 0.78), wood.darkened(0.25))
	for y: float in [0.12, 0.42, 0.72]:
		for z: float in [-1.0, 1.0]:
			k.box(Vector3(0, y, z * 0.40), Vector3(1.04, 0.24, 0.05), wood)
		for x: float in [-1.0, 1.0]:
			k.box(Vector3(x * 0.51, y, 0), Vector3(0.05, 0.24, 0.80), wood)
	k.box(Vector3(0, 0.87, 0), Vector3(1.10, 0.06, 0.90), wood.lightened(0.08))
	k.use(Kit.METAL, 0.5, 0.01)
	for x: float in [-0.35, 0.35]:
		k.box(Vector3(x, 0.45, 0), Vector3(0.07, 0.93, 0.93), Color(0.28, 0.27, 0.26))
	return k.mesh()


static func _flag() -> ArrayMesh:
	var k := Kit.new().use(Kit.WOOD, 0.3, 0.0)
	k.rod(Vector3(0, -0.4, 0), Vector3(0, 4.6, 0), 0.045, Color(0.75, 0.70, 0.60), 8)
	k.use(Kit.CLOTH, 0.1, 0.0)
	for n in 6:
		var x := n * 0.24
		var wave := sin(n * 1.1) * 0.09
		k.box(Vector3(x + 0.14, 4.15, wave), Vector3(0.26, 0.72 - n * 0.05, 0.02), Color(0.95, 0.30, 0.06), Vector3(0, -cos(n * 1.1) * 0.35, 0))
	return k.mesh()


static func _hole() -> ArrayMesh:
	var k := Kit.new().use(Kit.PLASTER, 0.6, 0.0)
	k.cyl(Vector3(0, 0.03, 0), 1.0, 0.8, 0.10, 18, Color(0.20, 0.13, 0.08))
	for n in 11:
		var a := n * TAU / 11.0
		k.blob(Vector3(cos(a) * 1.15, 0.06, sin(a) * 1.15), Vector3(0.38, 0.22 + 0.08 * (n % 3), 0.32), Color(0.62, 0.46, 0.28).darkened(0.05 * (n % 4)), n, 10, 7, 0.25)
	return k.mesh()


## Runder Pferch mit breiter Öffnung zur Straße und einem Trog.
static func _pen() -> ArrayMesh:
	var k := Kit.new()
	var wood := Color(0.48, 0.36, 0.24)
	var old := Vector3.ZERO
	for n in 19:
		var a := PI * 0.28 + n * (TAU - PI * 0.56) / 18.0
		var at := Vector3(sin(a) * 7.0, 0, -cos(a) * 7.0)
		k.use(Kit.WOOD, 0.7, 0.0).rod(at + Vector3.DOWN * 0.8, at + Vector3.UP * 1.25, 0.075, wood.darkened(0.2), 8)
		if n > 0:
			for y: float in [0.45, 0.85, 1.15]:
				k.rod(old + Vector3.UP * (y + 0.03 * (n % 3)), at + Vector3.UP * y, 0.05, wood, 6)
		old = at
	k.use(Kit.WOOD, 0.6, 0.02).box(Vector3(0, 0.28, 4.6), Vector3(2.4, 0.42, 0.55), wood.lightened(0.05))
	k.use(Kit.PLASTER, 0.1, 0.0).box(Vector3(0, 0.46, 4.6), Vector3(2.2, 0.08, 0.40), Color(0.76, 0.64, 0.30))
	return k.mesh()


static func _sheep() -> ArrayMesh:
	var k := Kit.new().use(Kit.CLOTH, 0.0, 0.0)
	var wool := Color(0.86, 0.83, 0.75)
	var dark := Color(0.13, 0.11, 0.10)
	k.blob(Vector3(0, 0.72, 0.05), Vector3(0.33, 0.31, 0.52), wool, 3, 20, 14, 0.16)
	for n in 18:
		var a := n * 2.4
		var z := -0.36 + (n % 6) * 0.16
		k.blob(Vector3(cos(a) * 0.25, 0.76 + sin(a) * 0.20, z), Vector3(0.15, 0.14, 0.15), wool.darkened(0.03 * (n % 3)), n, 10, 7, 0.2)
	k.blob(Vector3(0, 0.98, -0.44), Vector3(0.17, 0.16, 0.17), wool, 8, 14, 9, 0.2)
	k.use(Kit.PLASTER, 0.0, 0.0)
	k.blob(Vector3(0, 0.90, -0.62), Vector3(0.10, 0.115, 0.17), dark, 2, 14, 10, 0.0)
	for x: float in [-1.0, 1.0]:
		k.blob(Vector3(x * 0.15, 0.94, -0.52), Vector3(0.075, 0.028, 0.04), dark.lightened(0.06), 2, 10, 7, 0.0)
		k.blob(Vector3(x * 0.075, 0.94, -0.69), Vector3(0.016, 0.018, 0.016), Color(0.85, 0.72, 0.30), 1, 8, 6, 0.0)
		for z: float in [-0.26, 0.34]:
			k.tube(PackedVector3Array([Vector3(x * 0.17, 0.55, z), Vector3(x * 0.17, 0.0, z)]), PackedFloat32Array([0.05, 0.035]), dark, 10)
	k.use(Kit.CLOTH, 0.0, 0.0).blob(Vector3(0, 0.78, 0.60), Vector3(0.07, 0.13, 0.07), wool, 4, 10, 7, 0.15)
	return k.mesh()


static func _bone(n: int) -> ArrayMesh:
	var k := Kit.new().use(Kit.PLASTER, 0.3, 0.0)
	var col := Color(0.82, 0.76, 0.62)
	match n:
		0:
			k.tube(PackedVector3Array([Vector3(-0.30, 0, 0), Vector3(0, 0.02, 0.02), Vector3(0.30, 0, 0)]), PackedFloat32Array([0.045, 0.032, 0.045]), col, 12)
			for x: float in [-0.32, 0.32]:
				for z: float in [-0.04, 0.04]:
					k.blob(Vector3(x, 0, z), Vector3(0.055, 0.05, 0.05), col, 2, 12, 8, 0.05)
		1:
			for q in 5:
				var z := q * 0.07 - 0.14
				k.tube(PackedVector3Array([Vector3(-0.20, 0.0, z), Vector3(-0.10, 0.13, z), Vector3(0.08, 0.14, z + 0.01), Vector3(0.20, 0.02, z)]), PackedFloat32Array([0.012, 0.018, 0.018, 0.010]), col.darkened(0.04 * (q % 3)), 8)
		2:
			for q in 4:
				k.cyl(Vector3(q * 0.10 - 0.15, 0.03, 0), 0.055, 0.055, 0.07, 12, col, Vector3(0, 0, PI / 2))
				k.box(Vector3(q * 0.10 - 0.15, 0.10, 0), Vector3(0.03, 0.10, 0.025), col)
		3:
			k.blob(Vector3(0, 0.08, 0.06), Vector3(0.12, 0.11, 0.15), col, 3, 16, 12, 0.06)
			k.blob(Vector3(0, 0.04, -0.12), Vector3(0.075, 0.06, 0.15), col.darkened(0.05), 3, 14, 10, 0.05)
			for x: float in [-1.0, 1.0]:
				k.blob(Vector3(x * 0.075, 0.11, -0.03), Vector3(0.035, 0.035, 0.03), Color(0.10, 0.07, 0.05), 1, 10, 8, 0.0)
				k.tube(PackedVector3Array([Vector3(x * 0.07, 0.17, 0.06), Vector3(x * 0.17, 0.25, 0.02), Vector3(x * 0.20, 0.34, -0.08)]), PackedFloat32Array([0.03, 0.022, 0.006]), col.darkened(0.2), 8)
	return k.mesh()
