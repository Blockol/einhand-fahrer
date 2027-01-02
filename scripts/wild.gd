class_name Wild
extends Node3D
## Offene Gebiete abseits der Straße: Hinter einem Hügelrücken darf man ins Gelände, die Form kommt aus land.gd. Dort stehen Bäume und Felsen, liegen Kisten, und jemand braucht Hilfe.
## Was wo steht, folgt aus dem Startwert des Gebiets. Der Host rechnet den Ablauf, now geht an alle.
## Orte sind Vector2(Meter ab Beginn des Gebiets, seitliche Lage).

const LONG := Track.OPEN_LEN * Track.STEP
const WIDE := Track.OPEN_WIDE
const TALK := 13.0
const TASKS := {
	"fawns": {"who": "Die Försterin", "pay": 4, "ask": "Drei Rehkitze haben sich verlaufen! Ich hab Fähnchen aufgestellt.", "go": "Halt neben den Kitzen an, sie springen hinten rein. Und fahr sanft!", "done": "Alle drei wohlauf! Danke, das war Rettung in letzter Minute."},
	"sheep": {"who": "Die Bäuerin", "pay": 5, "ask": "Meine Schafe sind ausgebüxt! Treib sie mir in den Pferch zurück.", "go": "Sie laufen vor dem Auto weg. Fahr langsam von hinten an sie heran!", "done": "Alle wieder drin! Du bist ja der reinste Hütehund."},
	"digs": {"who": "Die Archäologin", "pay": 5, "ask": "Unter dem Sand liegt ein ganzes Skelett! Nimm meinen Detektor mit.", "go": "Je schneller er piept, desto näher bist du. Halt an, wenn er durchpiept!", "done": "Vollständig! Das wird eine Sensation. Hier, dein Anteil."},
	"photo": {"who": "Der Fotograf", "pay": 5, "ask": "Hier lebt ein scheuer Hirsch. Ich brauche drei Bilder von ihm!", "go": "Fahr ganz langsam heran und halt kurz an. Wer rast, verscheucht ihn.", "done": "Gestochen scharf! Die Zeitung wird sich darum reißen."},
	"hunt": {"who": "Der Jäger", "pay": 7, "ask": "Drei Wildschweine wühlen hier alles um. Ich seh nicht mehr gut genug zum Schießen!", "go": "Nimm mein Gewehr, es lehnt neben der Handbremse. Lad die Schweine hinten ein!", "done": "Drei Stück! Heute Abend gibt es Braten. Hier, für dich."},
}

## Was in welcher Landschaft herumsteht.
const TREES := [["rock", "rock", "cactus", "cactus", "dead"], ["rock"], ["fir_snow", "fir_snow", "sap_snow", "fir_snow"], ["fir", "fir2", "pine", "leaf", "gold", "log"], ["sakura", "sakura_pale", "fir2", "sakura", "leaf"]]

## Büsche und Gras dazwischen.
const LOW := [["straw", "straw", "scrub", "bush"], ["scrub"], ["sap_snow"], ["grass", "grass", "fern", "shrub"], ["grass", "grass", "sakura_bush", "shrub"]]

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
## Nur beim Host: Tempo jedes Tiers.
var _pace: Array = [0.0, 0.0, 0.0, 0.0, 0.0]
var _hinted := false


func reset() -> void:
	now = {}
	_shown = -1
	_load_shown = -1
	if _root:
		_root.queue_free()
		_root = null


## Alles, was im Gebiet p steht. Rechnet nur aus dem Startwert.
static func plan(p: Dictionary, biome: int) -> Dictionary:
	var land := Land.of(p)
	if not land.plan.is_empty():
		return land.plan
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([p["seed"], p["i"], "wild"])
	var sd: float = p["side"]
	var task: String = p["task"]
	var out := {"task": task, "goals": [], "crates": [], "pen": Vector2.ZERO, "props": [], "gates": land.gates}
	# Wer Hilfe braucht, steht irgendwo am Pfad, jedes Mal woanders.
	var line := land.paths[0]
	var n0 := rng.randi_range(int(line.size() * 0.34), int(line.size() * 0.62))
	while line[n0].y < Land.INNER + 8.0 and n0 < line.size() - 1:
		n0 += 1
	var giver := Vector2(clampf(line[n0].x, 30.0, LONG - 30.0), clampf(line[n0].y + 8.0, Land.INNER + 8.0, WIDE - 14.0))
	out["giver"] = giver * Vector2(1, sd)
	var used: Array[Vector2] = [giver]
	var spot := func(gap: float) -> Vector2:
		for n in 80:
			var q := Vector2(rng.randf_range(20.0, LONG - 20.0), rng.randf_range(Land.INNER + 4.0, WIDE - 9.0))
			if used.all(func(o: Vector2) -> bool: return o.distance_to(q) > gap):
				used.append(q)
				return q
		return Vector2(LONG * 0.5, 95.0)
	if task == "sheep":
		var pen := Vector2(rng.randf_range(110.0, 210.0), rng.randf_range(84.0, 108.0))
		if pen.distance_to(giver) < 22.0:
			pen.x += 34.0 * (1.0 if pen.x >= giver.x else -1.0)
		out["pen"] = pen * Vector2(1, sd)
		used.append(pen)
	for n in {"fawns": 3, "sheep": 4, "digs": 4, "photo": 5, "hunt": 3}[task]:
		out["goals"].append(spot.call(38.0 if task != "sheep" else 26.0) * Vector2(1, sd))
	for n in 3:
		out["crates"].append(spot.call(20.0) * Vector2(1, sd))
	# Jeder Wald hat seine eigene Mischung: zwei, drei Arten, mal dicht, mal licht.
	var pool: Array = TREES[biome].filter(func(k: String) -> bool: return not k in ["rock", "log"])
	var kinds: Array = []
	for n in 3 if pool.size() else 0:
		kinds.append(pool[rng.randi() % pool.size()])
	if kinds.is_empty() or biome == Track.Biome.DESERT:
		kinds.append("rock")
	out["kinds"] = kinds
	var green: Array = LOW[biome]
	out["low"] = [green[rng.randi() % green.size()], green[rng.randi() % green.size()], green[rng.randi() % green.size()]]
	out["brush"] = rng.randi_range(2, 4) if biome == Track.Biome.DESERT else (rng.randi_range(1, 3) if biome == Track.Biome.SNOW else rng.randi_range(9, 18))
	var put := func(q: Vector2, kind: String, size: float) -> void:
		var wide := size * 0.55 if kind in ["rock", "log"] else 0.4
		if q.x < 4.0 or q.x > LONG - 4.0 or q.y < 15.0 or q.y > WIDE - 1.0 or land.near(q.x, q.y) < 3.6 + wide:
			return
		for o in used:
			if o.distance_to(q) < (13.0 if task == "sheep" and o == used[1] else 7.0) + wide:
				return
		for o: Dictionary in out["props"]:
			if absf(o["at"].x - q.x) < 3.2 + wide and absf(o["at"].y * sd - q.y) < 3.2 + wide:
				return
		out["props"].append({"at": q * Vector2(1, sd), "kind": kind, "size": size, "turn": rng.randf() * TAU})
	# Felsen säumen die Zufahrten.
	for g in land.gates:
		for way: float in [-1.0, 1.0]:
			for n in rng.randi_range(1, 3):
				var l := rng.randf_range(18.0, 44.0)
				var size := rng.randf_range(3.0, 5.5)
				put.call(Vector2(g.x + g.y * (l - 6.0) + way * (size * 0.55 + rng.randf_range(5.0, 9.0)), l), "rock", size)
	for n in rng.randi_range(4, 16):
		put.call(Vector2(rng.randf_range(8.0, LONG - 8.0), rng.randf_range(18.0, WIDE - 4.0)), "rock", rng.randf_range(1.5, 5.0))
	# Auf dem Rücken stehen die Bäume dicht, dahinter in Gruppen mit Lichtungen dazwischen.
	var thick := rng.randf_range(0.6, 1.3) * (0.55 if biome == Track.Biome.DESERT else 1.0)
	for n in int(54 * thick):
		put.call(Vector2(rng.randf_range(4.0, LONG - 4.0), rng.randf_range(17.0, 48.0)), kinds[rng.randi() % kinds.size()], rng.randf_range(0.9, 1.7))
	for n in int(rng.randf_range(8.0, 15.0) * thick):
		var mid := Vector2(rng.randf_range(10.0, LONG - 10.0), rng.randf_range(Land.INNER, WIDE - 4.0))
		var kind: String = kinds[rng.randi() % kinds.size()]
		for k in rng.randi_range(4, 10):
			put.call(mid + Vector2(rng.randfn() * 9.0, rng.randfn() * 8.0), kind if rng.randf() < 0.7 else kinds[rng.randi() % kinds.size()], rng.randf_range(0.8, 1.9))
	if "log" in TREES[biome]:
		for n in rng.randi_range(1, 5):
			put.call(Vector2(rng.randf_range(10.0, LONG - 10.0), rng.randf_range(Land.INNER, WIDE - 6.0)), "log", rng.randf_range(0.9, 1.4))
	land.plan = out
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
		_pace.fill(0.0)
		_said = false
		_hinted = false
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
	if now.is_empty() or _plan.is_empty() or now["st"] != 0 or here().distance_to(_plan["giver"]) > TALK:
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
		if not _hinted and h.x > _plan["gates"][0].x - 110.0 and h.x < LONG:
			_hinted = true
			game.shout(task()["who"], "Braucht Hilfe, abseits der Straße hinter dem Hügel. Beim Schild geht es hinein", true)
		if inside and not _said and v < 4.0 and h.distance_to(_plan["giver"]) < TALK:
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
			if now["got"].size() == 3 and _calm > 0.3 and h.distance_to(_plan["giver"]) < TALK:
				_finish()
		"digs":
			for n in 4:
				if not n in now["got"] and _calm > 1.2 and h.distance_to(_plan["goals"][n]) < 5.0:
					now["got"].append(n)
					_calm = 0.0
					Sfx.play("rocks", -8.0, 1.5)
					game.shout("Ausgegraben!", "%s, %d von 4" % [["Ein Oberschenkel", "Ein Haufen Rippen", "Ein Wirbel", "Der Schädel"][n], now["got"].size()] if now["got"].size() < 4 else "Das letzte Stück, zurück zur Archäologin!")
			if now["got"].size() == 4 and _calm > 0.3 and h.distance_to(_plan["giver"]) < TALK:
				_finish()
		"sheep":
			_drive_sheep(delta, h)
		"photo":
			_stalk(delta, h, v)
		"hunt":
			_roam(delta, h)


## Fahrzeuge in der Nähe: [Ort, Tempo entlang der Strecke, halbe Größe]. Das eigene Auto zuletzt.
func _vehicles() -> Array:
	var from: float = int(now["i"]) * Track.STEP
	var list := []
	for c: Dictionary in game.traffic.cars:
		if not c["alt"] and c["s"] > from - 150.0 and c["s"] < from + LONG + 150.0:
			list.append([Vector2(c["s"] - from, c["lat"]), c["v"] * c["dir"], c["half"]])
	list.append([here(), game.vel.dot(Track.dir(game.track.heading(game.s))), game._half()])
	return list


## Ein Tier möchte mit want (m/s) los. Es dreht sich wie ein Lebewesen, meidet Bäume und Autos und bleibt im Gebiet, weg von der Straße.
func _walk(n: int, want: Vector2, delta: float) -> void:
	var q: Array = now["pets"][n]
	var at := Vector2(q[0], q[1])
	var v := want.length()
	var dir := want.normalized() if v > 0.01 else Vector2.ZERO
	var sd := signf(_plan["giver"].y)
	if v > 0.05:
		# Am Rand des Gebiets entlang statt dagegen
		if absf(at.y) > WIDE - 9.0 and dir.y * sd > 0.0:
			dir = Vector2(signf(dir.x) if absf(dir.x) > 0.05 else 1.0, -sd * 0.15).normalized()
		elif absf(at.y) < Land.INNER + 2.0 and dir.y * sd < 0.0:
			dir = Vector2(signf(dir.x) if absf(dir.x) > 0.05 else 1.0, sd * 0.15).normalized()
		if (at.x < 13.0 and dir.x < 0.0 or at.x > LONG - 13.0 and dir.x > 0.0) and v > 2.0:
			dir = Vector2(-signf(dir.x) * 0.15, signf(dir.y) if absf(dir.y) > 0.05 and absf(at.y) > Land.INNER + 8.0 and absf(at.y) < WIDE - 15.0 else (sd if absf(at.y) < 95.0 else -sd)).normalized()
		# Um Bäume und Felsen herum
		for p: Dictionary in _plan["props"]:
			var to: Vector2 = p["at"] - at
			if to.length_squared() > 20.0 or to.dot(dir) < 0.0:
				continue
			var off := dir.cross(to)
			var wide: float = 1.0 + (p["size"] if p["kind"] in ["rock", "log"] else 0.0)
			if absf(off) < wide:
				dir = (dir + dir.orthogonal() * (1.0 if off > 0.0 else -1.0) * (1.4 - absf(off) / wide)).normalized()
	# Erst drehen, dann rennen: Gelaufen wird immer dorthin, wohin das Tier schaut.
	var pace: float = _pace[n]
	if v > 0.05 and dir != Vector2.ZERO:
		var turn := atan2(-dir.y, dir.x)
		var off := absf(angle_difference(q[2], turn))
		q[2] = rotate_toward(q[2], turn, (3.2 + 9.0 / (pace + 1.5)) * delta)
		v *= clampf(1.25 - off * 0.55, 0.15, 1.0)
	pace = move_toward(pace, v, (12.0 if v > pace else 16.0) * delta)
	_pace[n] = pace
	var next := at + Vector2(cos(q[2]), -sin(q[2])) * pace * delta
	# Niemals in einem Auto stecken: im letzten Moment zur Seite springen.
	for c: Array in _vehicles():
		var off: Vector2 = next - c[0]
		var room: Vector2 = Vector2(c[2].y + 0.75, c[2].x + 0.65)
		if absf(off.x) < room.x and absf(off.y) < room.y:
			if c[2] == game._half() and c[0] == here() and absf(c[0].y) > Track.EDGE:
				# Im Gelände steht das eigene Auto beliebig schräg, dort einfach weg vom Mittelpunkt.
				next = c[0] + off.normalized() * maxf(off.length(), room.x * 0.85) if off.length() > 0.05 else next
			else:
				next.y = c[0].y + room.y * (signf(off.y) if off.y != 0.0 else sd)
	q[0] = clampf(next.x, 8.0, LONG - 8.0)
	q[1] = sd * clampf(next.y * sd, Land.INNER - 3.0, WIDE - 5.0)
	q[3] = clampf(pace / 5.0, 0.0, 1.0) if pace > 0.05 else 0.0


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
		_walk(n, go, delta)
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
			_pace[n] = 0.0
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
			go = away.normalized().rotated(sin(now["t"] * 0.9 + n * 2.0) * 0.5) * 6.8
		else:
			# Gemächlich um die eigene Stelle
			var spot: Vector2 = _plan["goals"][n] + Vector2.from_angle(now["t"] * 0.13 + n * 2.0) * 7.0
			go = (spot - at).limit_length(1.3)
			if go.length() < 0.35:
				go = Vector2.ZERO
		_walk(n, go, delta)
	if now["got"].size() == 3 and _calm > 0.3 and h.distance_to(_plan["giver"]) < TALK:
		_finish()


## Der Hirsch hält nur still, wenn man sich langsam nähert. Nach jedem Bild zieht er weiter.
func _stalk(delta: float, h: Vector2, v: float) -> void:
	var q: Array = now["pets"][0]
	var at := Vector2(q[0], q[1])
	var goal: Vector2 = _plan["goals"][int(now["hop"]) % 5] if now.has("hop") else _plan["goals"][0]
	var left := goal - at
	if left.length() > 1.5:
		_walk(0, left.normalized() * clampf(left.length() * 2.0, 2.0, 12.0), delta)
		return
	_pace[0] = 0.0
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
	for n in 2:
		_things["sign_%d" % n] = _sign(n)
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
				_things["pets"].append(_beast("sheep"))
		"hunt":
			for n in 3:
				_things["pets"].append(_beast("boar"))
		"photo":
			var d := Deer.new()
			_root.add_child(d)
			d.stag(true)
			d.paced = true
			_things["pets"].append(d)


## Holzschild an der Zufahrt mit einem Pfeil ins Gelände.
func _sign(_n: int) -> Node3D:
	var node := Node3D.new()
	_root.add_child(node)
	node.scale = Vector3.ONE * 1.45
	var m := MeshInstance3D.new()
	var sd := signf(_plan["giver"].y)
	var id := "wild_sign_r" if sd > 0.0 else "wild_sign_l"
	m.mesh = Kit.baked(id, PARTS[id])
	node.add_child(m)
	for face: float in [0.0, PI]:
		var l := Label3D.new()
		l.text = task()["who"].get_slice(" ", 1).to_upper()
		l.font = UI.font()
		l.font_size = 72
		l.pixel_size = 0.0036
		l.outline_size = 0
		l.modulate = Color(0.95, 0.90, 0.78)
		l.position = Vector3(-0.16 * sd, 1.72, 0.075 if face == 0.0 else -0.075)
		l.rotation.y = face
		node.add_child(l)
	return node


func _beast(kind: String) -> Beast:
	var b := Beast.make(kind)
	_root.add_child(b)
	return b


func _add(id: String) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = Kit.baked(id, PARTS[id])
	_root.add_child(m)
	return m


func _show(delta: float) -> void:
	var h := here()
	var t: Track = game.track
	var who: Node3D = _things["who"]
	var to: Vector2 = h - _plan["giver"]
	_place(who, _plan["giver"], atan2(-to.y, to.x) if to.length() < 60.0 else PI / 2)
	_place(_things["camp"], _plan["giver"] + Vector2(5.0, 5.5 * signf(_plan["giver"].y)), 0.5)
	for n in 2:
		_place(_things["sign_%d" % n], Vector2(_plan["gates"][n].x - (7.0 if n == 0 else -7.0), signf(_plan["giver"].y) * (Track.EDGE + 1.6)))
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
		var was := Vector2(w[0], w[1])
		w[0] = lerpf(w[0], q[0], k)
		w[1] = lerpf(w[1], q[1], k)
		w[2] = lerp_angle(w[2], q[2], 1.0 - exp(-10.0 * delta))
		var pet: Beast = _things["pets"][n]
		_place(pet, Vector2(w[0], w[1]), w[2] - PI / 2)
		# Die Beine richten sich nach dem Weg, den man wirklich sieht.
		if delta > 0.0:
			pet.speed = lerpf(pet.speed, minf(Vector2(w[0], w[1]).distance_to(was) / delta, 15.0), 1.0 - exp(-12.0 * delta))
		# Am Hang steht es schräg.
		var s: float = int(now["i"]) * Track.STEP + w[0]
		var nose := Vector2(cos(w[2]), -sin(w[2])) * 0.7
		pet.rotation.x = lerp_angle(pet.rotation.x, atan((t.ground(s + nose.x, w[1] + nose.y) - t.ground(s - nose.x, w[1] - nose.y)) / 1.4), 1.0 - exp(-8.0 * delta))
		if _plan["task"] == "hunt":
			var lies := now.has("down") and _has("down", n)
			pet.visible = not _has("got", n)
			pet.rotation.z = lerpf(pet.rotation.z, 1.45 if lies else 0.0, 1.0 - exp(-8.0 * delta))
			pet.still = lies
			if lies:
				pet.position.y += 0.16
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
	_gun.transform = Transform3D(Basis.from_euler(Vector3(1.22, -0.10, 0.0)), Vector3(0.375, 0.70, -0.06)) if now["gun"] == "" else Transform3D(Basis(Vector3.UP, -PI / 2 + 0.25), Vector3(0.86, 1.14, -0.05))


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
			m = Beast.make("boar")
			m.still = true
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
	"wild_gun": _rifle, "wild_camp": _camp, "wild_crate": _crate, "wild_flag": _flag, "wild_hole": _hole, "wild_pen": _pen, "wild_sign_l": _post.bind(-1.0), "wild_sign_r": _post.bind(1.0),
	"wild_bone_0": _bone.bind(0), "wild_bone_1": _bone.bind(1), "wild_bone_2": _bone.bind(2), "wild_bone_3": _bone.bind(3),
}


## Eine Person, 1,75 m groß, schaut nach -z und winkt.
static func _person(shirt: Color, trousers: Color, hat: Color, long_hair: bool, sits := false, limbs := true) -> ArrayMesh:
	var k := Kit.new()
	var skin := Color(0.66, 0.45, 0.34)
	var hair := Color(0.28, 0.17, 0.10)
	for x: float in [-1.0, 1.0] if limbs else []:
		var leg := PackedVector3Array([Vector3(x * 0.10, 0.92, 0), Vector3(x * 0.11, 0.50, -0.02), Vector3(x * 0.12, 0.10, 0.01)])
		if sits:
			leg = PackedVector3Array([Vector3(x * 0.09, 0.93, 0), Vector3(x * 0.11, 1.07, -0.37), Vector3(x * 0.12, 0.85, -0.50)])
		k.use(Kit.CLOTH, 0.5, 0.0).tube(leg, PackedFloat32Array([0.095, 0.075, 0.062]), trousers, 14)
		k.use(Kit.LEATHER, 0.5, 0.0).blob(leg[2] + Vector3(0, -0.05, -0.06), Vector3(0.065, 0.06, 0.14), Color(0.17, 0.11, 0.07), 2, 14, 8, 0.0)
	k.use(Kit.CLOTH, 0.4, 0.0)
	k.blob(Vector3(0, 1.17, 0), Vector3(0.20, 0.32, 0.135), shirt, 3, 20, 12, 0.03)
	k.blob(Vector3(0, 0.95, 0), Vector3(0.175, 0.12, 0.125), trousers, 3, 18, 10, 0.02)
	# Ein Arm hängt, der andere winkt. Im Sitzen liegen beide Hände auf den Knien.
	var arms := [[Vector3(-0.19, 1.36, 0), Vector3(-0.27, 1.12, 0.02), Vector3(-0.25, 0.92, -0.07)], [Vector3(0.19, 1.36, 0), Vector3(0.36, 1.44, -0.04), Vector3(0.40, 1.70, -0.08)]]
	if sits:
		arms = [[Vector3(-0.19, 1.36, 0), Vector3(-0.26, 1.17, -0.06), Vector3(-0.13, 1.17, -0.26)], [Vector3(0.19, 1.36, 0), Vector3(0.26, 1.17, -0.06), Vector3(0.13, 1.17, -0.26)]]
	for arm: Array in arms if limbs else []:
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
		# Ursprung unter dem Sitz: Die Sitzfläche liegt 0,42 m darüber, die Schuhe stehen auf dem Wagenboden bei 0,3 m.
		for n in k.verts.size():
			k.verts[n].y -= 0.46
	return k.mesh()


## Jagdgewehr mit Zielfernrohr, Lauf nach -z, Ursprung am Abzug, 1,25 m lang.
static func _rifle() -> ArrayMesh:
	var k := Kit.new()
	var blue := Color(0.20, 0.21, 0.235)
	var bright := Color(0.62, 0.63, 0.65)
	var wood := Color(0.50, 0.33, 0.19)
	var black := Color(0.085, 0.083, 0.082)
	# Schaft aus einem Stück: schmal und hoch, vorn mit dunkler Spitze
	k.use(Kit.WOOD, 0.25, 0.0)
	Crow._loft(k, [[Vector3(0, -0.078, 0.415), 0.0205, 0.066], [Vector3(0, -0.072, 0.34), 0.0225, 0.060], [Vector3(0, -0.054, 0.24), 0.0215, 0.046], [Vector3(0, -0.032, 0.14), 0.0185, 0.029], [Vector3(0, -0.018, 0.06), 0.0190, 0.025], [Vector3(0, -0.006, -0.03), 0.0225, 0.027], [Vector3(0, -0.005, -0.16), 0.0230, 0.026], [Vector3(0, -0.003, -0.30), 0.0200, 0.022], [Vector3(0, 0.000, -0.40), 0.0170, 0.018]], wood, 20, 4)
	Crow._loft(k, [[Vector3(0, 0.000, -0.398), 0.0174, 0.0184], [Vector3(0, 0.001, -0.43), 0.0165, 0.0175], [Vector3(0, 0.004, -0.455), 0.0120, 0.0125], [Vector3(0, 0.005, -0.462), 0.002, 0.002]], Color(0.10, 0.055, 0.035), 20, 3)
	# Backe und Pistolengriff
	k.blob(Vector3(-0.011, -0.030, 0.265), Vector3(0.018, 0.024, 0.085), wood.lightened(0.03), 2, 16, 10, 0.0)
	k.tube(PackedVector3Array([Vector3(0, -0.020, 0.055), Vector3(0, -0.055, 0.078), Vector3(0, -0.090, 0.105)]), PackedFloat32Array([0.019, 0.0185, 0.0200]), wood, 16)
	k.blob(Vector3(0, -0.0935, 0.108), Vector3(0.0205, 0.008, 0.0205), Color(0.10, 0.055, 0.035), 2, 14, 7, 0.0)
	# Fischhaut: feine dunkle Kerben an Griff und Vorderschaft
	for x: float in [-1.0, 1.0]:
		for n in 9:
			var z := -0.18 - n * 0.013
			k.rod(Vector3(x * 0.0224, 0.007, z), Vector3(x * 0.0212, -0.014, z - 0.016), 0.0011, wood.darkened(0.6), 4)
			k.rod(Vector3(x * 0.0224, 0.007, z - 0.016), Vector3(x * 0.0212, -0.014, z), 0.0011, wood.darkened(0.6), 4)
	# Gummikappe am Kolben
	k.use(Kit.RUBBER, 0.1, 0.0)
	Crow._loft(k, [[Vector3(0, -0.078, 0.414), 0.0208, 0.0665], [Vector3(0, -0.079, 0.430), 0.0208, 0.0665], [Vector3(0, -0.079, 0.438), 0.016, 0.060], [Vector3(0, -0.079, 0.440), 0.002, 0.005]], black, 20, 3)
	# Hülse mit Schiene, Auswurf und Schrauben
	var along := Vector3(PI / 2, 0, 0)
	k.use(Kit.METAL, 0.12, 0.002)
	k.tube(PackedVector3Array([Vector3(0, 0.024, 0.078), Vector3(0, 0.024, 0.074), Vector3(0, 0.024, 0.010), Vector3(0, 0.024, -0.130), Vector3(0, 0.024, -0.145)]), PackedFloat32Array([0.0140, 0.0168, 0.0172, 0.0172, 0.0140]), blue, 36)
	k.box(Vector3(0, 0.010, -0.03), Vector3(0.031, 0.018, 0.19), blue)
	k.box(Vector3(0, 0.0420, -0.036), Vector3(0.0150, 0.0050, 0.172), blue.lightened(0.03))
	for n in 17:
		k.box(Vector3(0, 0.0462, 0.046 - n * 0.0102), Vector3(0.0170, 0.0042, 0.0056), blue.lightened(0.07))
	k.box(Vector3(0.0140, 0.029, -0.055), Vector3(0.0080, 0.0150, 0.070), Color(0.02, 0.02, 0.02))
	k.use(Kit.CHROME, 0.10, 0.001).cyl(Vector3(0.0100, 0.029, -0.055), 0.0085, 0.0085, 0.064, 24, bright, along)
	for z: float in [0.045, -0.118]:
		for x: float in [-1.0, 1.0]:
			k.cyl(Vector3(x * 0.0158, 0.010, z), 0.0034, 0.0034, 0.0020, 16, bright.darkened(0.2), Vector3(0, 0, PI / 2))
			k.box(Vector3(x * 0.0169, 0.010, z), Vector3(0.0006, 0.0050, 0.0009), black)
	# Verschluss: gerillte Kappe, Schlagbolzenmutter, gebogener Stängel mit Rautenkugel
	k.tube(PackedVector3Array([Vector3(0, 0.024, 0.060), Vector3(0, 0.024, 0.084)]), PackedFloat32Array([0.0116, 0.0116]), bright, 32)
	k.use(Kit.METAL, 0.10, 0.0).tube(PackedVector3Array([Vector3(0, 0.024, 0.083), Vector3(0, 0.024, 0.085), Vector3(0, 0.024, 0.108), Vector3(0, 0.024, 0.117), Vector3(0, 0.024, 0.121)]), PackedFloat32Array([0.0100, 0.0135, 0.0130, 0.0095, 0.002]), blue.lightened(0.03), 32)
	for n in 4:
		k.ring(Vector3(0, 0.024, 0.089 + n * 0.0045), 0.0133, 0.0008, black, Basis.IDENTITY, 32, 6)
	k.use(Kit.CHROME, 0.05, 0.0).cyl(Vector3(0, 0.024, 0.1205), 0.0042, 0.0036, 0.004, 20, Color(0.70, 0.14, 0.08), along)
	k.tube(PackedVector3Array([Vector3(0.008, 0.024, 0.052), Vector3(0.018, 0.0235, 0.053), Vector3(0.029, 0.020, 0.056), Vector3(0.039, 0.013, 0.060), Vector3(0.048, 0.004, 0.065), Vector3(0.055, -0.007, 0.069), Vector3(0.060, -0.017, 0.072)]), PackedFloat32Array([0.0070, 0.0062, 0.0056, 0.0051, 0.0047, 0.0045, 0.0050]), bright, 20)
	k.use(Kit.METAL, 0.10, 0.0)
	k.blob(Vector3(0.0635, -0.0245, 0.0745), Vector3.ONE * 0.0118, blue, 1, 28, 20, 0.0)
	# Lauf: Ansatz, sechs tiefe Längsrillen, Ringe und glatte Mündung
	k.tube(PackedVector3Array([Vector3(0, 0.024, -0.130), Vector3(0, 0.024, -0.178), Vector3(0, 0.024, -0.200), Vector3(0, 0.024, -0.235), Vector3(0, 0.024, -0.262)]), PackedFloat32Array([0.0150, 0.0148, 0.0135, 0.0120, 0.0117]), blue, 40)
	k.tube(PackedVector3Array([Vector3(0, 0.024, -0.262), Vector3(0, 0.024, -0.690)]), PackedFloat32Array([0.0108, 0.0094]), blue.lightened(0.05), 72, false, 6)
	k.tube(PackedVector3Array([Vector3(0, 0.024, -0.688), Vector3(0, 0.024, -0.694), Vector3(0, 0.024, -0.752)]), PackedFloat32Array([0.0088, 0.0102, 0.0098]), blue, 40)
	for z: float in [-0.262, -0.690]:
		k.ring(Vector3(0, 0.024, z), 0.0112 if z > -0.5 else 0.0100, 0.0011, blue.lightened(0.12), Basis.IDENTITY, 40, 8)
	# Mündungsbremse mit Schlitzen
	k.tube(PackedVector3Array([Vector3(0, 0.024, -0.750), Vector3(0, 0.024, -0.753), Vector3(0, 0.024, -0.822), Vector3(0, 0.024, -0.826)]), PackedFloat32Array([0.0100, 0.0128, 0.0128, 0.0108]), blue.darkened(0.15), 40)
	k.ring(Vector3(0, 0.024, -0.757), 0.0128, 0.0009, bright.darkened(0.2), Basis.IDENTITY, 40, 6)
	for n in 4:
		for x: float in [-1.0, 1.0]:
			k.box(Vector3(x * 0.0112, 0.028, -0.771 - n * 0.0125), Vector3(0.0040, 0.0120, 0.0060), Color(0.008, 0.008, 0.008), Vector3(0, 0, -x * 0.45))
	k.cyl(Vector3(0, 0.024, -0.8265), 0.0058, 0.0058, 0.002, 24, Color(0.01, 0.01, 0.01), along)
	# Kimme und Korn
	k.use(Kit.METAL, 0.10, 0.001)
	k.box(Vector3(0, 0.0370, -0.300), Vector3(0.0100, 0.0060, 0.044), blue)
	k.box(Vector3(-0.0052, 0.0440, -0.284), Vector3(0.0062, 0.0092, 0.0030), blue)
	k.box(Vector3(0.0052, 0.0440, -0.284), Vector3(0.0062, 0.0092, 0.0030), blue)
	k.prism(PackedVector2Array([Vector2(-0.700, 0.0330), Vector2(-0.746, 0.0330), Vector2(-0.746, 0.0420), Vector2(-0.738, 0.0420)]), 0.0042, 0.0026, blue)
	k.box(Vector3(0, 0.0465, -0.742), Vector3(0.0018, 0.0100, 0.0070), blue)
	k.use(Kit.PAINT, 0.0, 0.0).blob(Vector3(0, 0.0515, -0.7395), Vector3.ONE * 0.0022, Color(0.95, 0.30, 0.10), 1, 14, 10, 0.0)
	# Zielfernrohr, von hinten nach vorn
	var mid := 0.082
	k.use(Kit.METAL, 0.05, 0.0)
	k.tube(PackedVector3Array([Vector3(0, mid, 0.108), Vector3(0, mid, 0.066), Vector3(0, mid, 0.046), Vector3(0, mid, 0.036), Vector3(0, mid, -0.118), Vector3(0, mid, -0.134), Vector3(0, mid, -0.166), Vector3(0, mid, -0.226)]), PackedFloat32Array([0.0196, 0.0196, 0.0160, 0.0132, 0.0132, 0.0150, 0.0222, 0.0236]), black.lightened(0.02), 48)
	# Gummimuschel am Auge, innen hohl: gestufte Ringe bis zur Linse
	k.use(Kit.RUBBER, 0.05, 0.0)
	k.tube(PackedVector3Array([Vector3(0, mid, 0.096), Vector3(0, mid, 0.099), Vector3(0, mid, 0.117), Vector3(0, mid, 0.121)]), PackedFloat32Array([0.0196, 0.0212, 0.0216, 0.0206]), Color(0.045, 0.045, 0.045), 48)
	for n in 3:
		k.ring(Vector3(0, mid, 0.102 + n * 0.0052), 0.0215, 0.0010, Color(0.030, 0.030, 0.030), Basis.IDENTITY, 48, 8)
	k.ring(Vector3(0, mid, 0.1205), 0.0192, 0.0018, Color(0.060, 0.058, 0.055), Basis.IDENTITY, 48, 10)
	k.use(Kit.METAL, 0.0, 0.0)
	k.cyl(Vector3(0, mid, 0.1195), 0.0184, 0.0184, 0.0016, 48, Color(0.012, 0.012, 0.014), along)
	k.ring(Vector3(0, mid, 0.1203), 0.0160, 0.0007, Color(0.30, 0.24, 0.12), Basis.IDENTITY, 48, 6)
	# Linse: dunkler Rand, zur Mitte heller, feines Fadenkreuz
	k.use(Kit.PAINT, 0.0, 0.0)
	for n in 7:
		k.cyl(Vector3(0, mid, 0.1204 + n * 0.00012), 0.0154 - n * 0.0021, 0.0154 - n * 0.0021, 0.0002, 48, Color(0.05, 0.08, 0.12).lerp(Color(0.34, 0.46, 0.52), n / 6.0), along)
	k.box(Vector3(0, mid, 0.1215), Vector3(0.0290, 0.00032, 0.0001), Color.BLACK)
	k.box(Vector3(0, mid, 0.1215), Vector3(0.00032, 0.0290, 0.0001), Color.BLACK)
	for x: float in [-1.0, 1.0]:
		k.box(Vector3(x * 0.0112, mid, 0.1216), Vector3(0.0072, 0.0011, 0.0001), Color.BLACK)
	k.box(Vector3(0, mid - 0.0112, 0.1216), Vector3(0.0011, 0.0072, 0.0001), Color.BLACK)
	# Vergrößerungsring: Rändel und weiße Striche
	k.use(Kit.METAL, 0.05, 0.0)
	k.cyl(Vector3(0, mid, 0.076), 0.0206, 0.0206, 0.016, 48, black.lightened(0.05), along)
	for n in 30:
		var a := TAU * n / 30.0
		k.box(Vector3(cos(a) * 0.0207, mid + sin(a) * 0.0207, 0.076), Vector3(0.0016, 0.0020, 0.0145), black.lightened(0.10), Vector3(0, 0, a))
	k.use(Kit.PAINT, 0.0, 0.0)
	for n in 7:
		var a := PI * (0.22 + n * 0.093)
		k.box(Vector3(cos(a) * 0.0198, mid + sin(a) * 0.0198, 0.0905), Vector3(0.0006, 0.0008, 0.0045 if n % 3 else 0.0070), Color(0.88, 0.87, 0.82), Vector3(0, 0, a))
	# Verstelltürme mit Rändel
	for side: int in 2:
		var turn := Basis(Vector3.BACK, -PI / 2 * side)
		var hub := Vector3(0, mid, -0.042)
		k.use(Kit.METAL, 0.05, 0.0)
		k.cyl(hub + turn * Vector3(0, 0.0150, 0), 0.0122, 0.0110, 0.008, 36, black.lightened(0.03), turn.get_euler())
		k.cyl(hub + turn * Vector3(0, 0.0245, 0), 0.0100, 0.0100, 0.013, 36, black.lightened(0.05), turn.get_euler())
		for n in 20:
			var a := TAU * n / 20.0
			k.box(hub + turn * Vector3(cos(a) * 0.0101, 0.0250, sin(a) * 0.0101), Vector3(0.0013, 0.0100, 0.0013), black.lightened(0.12), (turn * Basis(Vector3.UP, -a)).get_euler())
		k.ring(hub + turn * Vector3(0, 0.0192, 0), 0.0108, 0.0005, Color(0.80, 0.79, 0.74), turn * Basis(Vector3.RIGHT, PI / 2), 36, 5)
		k.use(Kit.CHROME, 0.05, 0.0).cyl(hub + turn * Vector3(0, 0.0312, 0), 0.0040, 0.0040, 0.0008, 20, bright.darkened(0.3), turn.get_euler())
	k.use(Kit.METAL, 0.05, 0.0)
	k.ring(Vector3(0, mid, -0.172), 0.0226, 0.0008, black.lightened(0.14), Basis.IDENTITY, 48, 6)
	k.ring(Vector3(0, mid, -0.216), 0.0238, 0.0012, Color(0.55, 0.42, 0.18), Basis.IDENTITY, 48, 8)
	k.use(Kit.CHROME, 0.0, 0.0).cyl(Vector3(0, mid, -0.2262), 0.0216, 0.0216, 0.002, 48, Color(0.24, 0.16, 0.36), along)
	# Montageringe mit Schrauben auf der Schiene
	for z: float in [0.014, -0.092]:
		k.use(Kit.METAL, 0.10, 0.001)
		k.cyl(Vector3(0, mid, z), 0.0164, 0.0164, 0.015, 40, blue.lightened(0.06), along)
		k.box(Vector3(0, 0.0590, z), Vector3(0.0200, 0.0230, 0.0160), blue.lightened(0.06))
		k.box(Vector3(0, mid, z), Vector3(0.0410, 0.0070, 0.0150), blue.lightened(0.06))
		for x: float in [-1.0, 1.0]:
			k.use(Kit.CHROME, 0.10, 0.0).cyl(Vector3(x * 0.0180, mid + 0.0040, z), 0.0024, 0.0024, 0.0016, 16, bright, Vector3.ZERO)
			k.use(Kit.METAL, 0.0, 0.0).cyl(Vector3(x * 0.0180, mid + 0.0049, z), 0.0012, 0.0012, 0.0004, 6, black)
	# Abzug, Bügel und Magazinboden
	k.use(Kit.METAL, 0.15, 0.001)
	k.tube(PackedVector3Array([Vector3(0, -0.030, -0.052), Vector3(0, -0.052, -0.046), Vector3(0, -0.063, -0.018), Vector3(0, -0.058, 0.014), Vector3(0, -0.040, 0.030)]), PackedFloat32Array([0.0034, 0.0030, 0.0030, 0.0030, 0.0034]), blue, 8)
	k.box(Vector3(0, -0.033, -0.095), Vector3(0.024, 0.006, 0.085), blue)
	k.use(Kit.CHROME, 0.1, 0.0).tube(PackedVector3Array([Vector3(0, -0.026, -0.004), Vector3(0, -0.040, -0.010), Vector3(0, -0.052, -0.006)]), PackedFloat32Array([0.0030, 0.0026, 0.0018]), Color(0.75, 0.58, 0.28), 8)
	# Trageriemen aus Leder, hängt unten durch
	k.use(Kit.METAL, 0.2, 0.0)
	k.ring(Vector3(0, -0.128, 0.335), 0.0085, 0.0018, bright, Basis(Vector3.UP, PI / 2), 16, 6)
	k.ring(Vector3(0, -0.028, -0.345), 0.0085, 0.0018, bright, Basis(Vector3.UP, PI / 2), 16, 6)
	k.use(Kit.LEATHER, 0.35, 0.0)
	var old := Vector3(0, -0.034, -0.345)
	for n in range(1, 33):
		var u := n / 32.0
		var at := Vector3(0.004 * sin(u * 9.0), lerpf(-0.034, -0.134, u) - sin(u * PI) * 0.055, lerpf(-0.345, 0.335, u))
		k.box((old + at) * 0.5, Vector3(0.021, 0.0035, old.distance_to(at) + 0.003), Color(0.27, 0.15, 0.075), Vector3(atan2(old.y - at.y, at.z - old.z), 0, 0))
		old = at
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


static func _post(way: float) -> ArrayMesh:
	var k := Kit.new().use(Kit.WOOD, 0.35, 0.02)
	var wood := Color(0.34, 0.23, 0.14)
	k.rod(Vector3(0, -0.5, 0), Vector3(0, 2.15, 0), 0.07, wood.darkened(0.25), 10)
	k.box(Vector3(-0.16 * way, 1.72, 0), Vector3(1.55, 0.42, 0.12), wood)
	# Pfeilspitze ins Gelände
	for v: float in [-1.0, 1.0]:
		k.box(Vector3(0.66 * way, 1.72 + v * 0.07, 0), Vector3(0.36, 0.24, 0.115), wood, Vector3(0, 0, -v * way * 0.72))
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
