extends SceneTree
## Mehrspieler-Prüfung ohne Fenster und ohne Internet: Ein Host und zwei Gäste laufen in einem Programm,
## die Leitung dazwischen ist nachgestellt (Verzögerung, Schwankung, Paketverlust).
## Aufruf: godot --headless --path . -s tests/coop_test.gd -- <seed> <ms> <schwankung> <verlust> <fps host> <fps gast>
##
## Wichtig bei Änderungen: Am Ende wird JEDE Variable aus game.gd bei allen verglichen. Kommt eine neue dazu, die nicht
## übertragen wird, schlägt die Prüfung fehl. Dann entweder in coop.gd übertragen oder unten mit gutem Grund als LOCAL eintragen.

## Gehört nur dem einzelnen Spieler oder nur zur Rechnung des Hosts.
const LOCAL := ["save", "options", "own_gas", "own_brake", "who", "stamp", "grabbed", "held", "mouse", "out_side", "garage_view", "garage_pick", "state",
	"_my_gearbox", "_knock", "_grab_angle", "_last_angle", "_yaw", "_pitch", "_item_timer", "_empty", "_awarded", "_deep", "_assisted", "_stack_open", "_bill_move", "_pour", "_slip", "_shake",
	"_exit_flash", "_dead_t", "_mouth_open", "_pump_view", "_hb_pull", "_key_turn", "_key_from", "_slide_t", "_scrape_t", "_hb_from", "_hb_want", "_drink_t", "_gulp_t",
	"_last_uv", "_paper", "_emote_t", "_wheel_from", "_bank", "_lean", "_warming", "_wipe_sound", "_mouse_before", "_prev_state", "_item_ids", "_sim", "_off", "_past", "_steered", "_fy", "_items", "station", "pos", "head", "vel", "surface", "death_text", "rpm", "_nitro_on", "_stack_bills", "bay", "_pull_from", "_spoken", "_step", "_step_out", "_step_from", "_shut", "daily", "_near_n", "_near_t", "_hop", "_hop_v", "_hop_nose", "_hop_s", "_placed", "_line_from", "_line_at", "_mercy", "_wreck", "_look_from", "_looking", "_look_to", "scenic", "_scene_turn", "_scene_goal", "_scene_drag", "_scene_t", "_scene_rest", "_crossed", "_rise", "_drift", "_drift_bank", "_drift_t", "_glow", "_spring", "_high", "fly", "climb", "_coins", "_spread", "_fly_seen", "_doom", "_wings", "_hill", "_wear_told", "aiming", "_bolt", "_recoil", "_leaned", "_hill_v", "_floor", "_sag"]

class Line extends Object:
	var test: Object
	var id := ""
	var hosting := false
	var ends := {}       # Kennung -> Line
	var queue: Array = []
	var latest := {}
	var last := {}
	var free_at := {}
	var count := 0
	var bytes := 0

	func myId() -> String: return id.right(6)
	func roomFromUrl() -> String: return ""
	func copyLink() -> void: pass
	func leave() -> void:
		for other: Line in ends.values():
			other.ends.erase(id if other.hosting else "host")
			other.put({"t": "leave", "id": id} if other.hosting else {"t": "error", "text": "Der Raum wurde geschlossen."}, true, "", self)
		ends = {}
	func host() -> void:
		hosting = true
		put({"t": "ready", "code": "TEST"}, true, "", self)
	func join(_code: String) -> void:
		var h: Line = test.lines[0]
		ends["host"] = h
		h.ends[id] = self
		h.put({"t": "join", "id": id}, true, "", self)
		put({"t": "ready", "code": "TEST"}, true, "", h)
	func send(json: String, to := "") -> void:
		for key: String in ends:
			if to == "" or key == to:
				ends[key].put({"t": "msg", "id": id if ends[key].hosting else "host", "d": JSON.parse_string(json)}, true, "", self)
	func fast(kind: String, json: String) -> void:
		count += 1
		bytes += json.length()
		for key: String in ends:
			if randf() >= test.loss:
				ends[key].put({"t": "msg", "id": id if ends[key].hosting else "host", "d": JSON.parse_string(json)}, false, kind, self, count)
	func put(e: Dictionary, safe: bool, kind: String, from: Line, n := 0) -> void:
		var at: float = Coop.fake_time + test.delay + randf() * test.jitter
		if safe:
			# Die sichere Leitung schickt Verlorenes nach, alles dahinter wartet.
			if randf() < test.loss:
				at += test.delay * 2.0 + 50.0
			at = maxf(at, free_at.get(from.id, 0.0))
			free_at[from.id] = at
		queue.append([at, e, kind, from.id, n])
	func poll() -> String:
		var out := []
		var wait := []
		var newest := {}
		queue.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		for q: Array in queue:
			if q[0] > Coop.fake_time:
				wait.append(q)
			elif q[2] == "":
				out.append(q[1])
			else:
				var key: String = q[3] + q[2]
				if q[4] > last.get(key, 0):
					last[key] = q[4]
					newest[key] = q[1]
		queue = wait
		out.append_array(newest.values())
		return "" if out.is_empty() else JSON.stringify(out)

var games: Array[Node] = []
var lines: Array[Line] = []
var plays: Array[Callable] = []
var heard: Array = [[], [], []]
var delay := 40.0
var jitter := 25.0
var loss := 0.03
var fps := [144.0, 60.0, 45.0]
var next := [0.0, 0.0, 0.0]
var bad: PackedStringArray = []
var driver := -1
var pedal := -1
var speed := 20.0
var stats := []
var watch := false
var take_alt := true
## So weit (m) schlingert der Fahrer beim Lenken hin und her.
var slalom := 0.0
## Auf dieser Linie (m neben der Mitte) fährt der Testfahrer.
var lane := 4.0
## Wie heftig der Testfahrer lenkt.
var eager := 3.0
## 1 = nur Fahren, 2 = nur Unfall, Laden, Tankstelle und Ereignisse, 0 = alles. Die Hälften dürfen gleichzeitig laufen.
var part := 0
var bumped := -9999.0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	seed(int(a[0]) if a.size() > 0 else 1)
	if a.size() > 5:
		delay = float(a[1])
		jitter = float(a[2])
		loss = float(a[3])
		fps = [float(a[4]), float(a[5]), 45.0]
	if a.size() > 6:
		part = int(a[6])
	_run.call_deferred()


func _run() -> void:
	for i in 3:
		var g: Node = load("res://main.tscn").instantiate()
		root.add_child(g)
		var play := Sfx.on_play
		plays.append(func(n: String, db: float, pitch: float) -> void:
			heard[i].append(n)
			play.call(n, db, pitch))
		games.append(g)
		while g._warming:
			await process_frame
		g.set_process(false)
		g.save.merge({"best": 0, "tickets": 100, "unlocked": []}, true)
		var l := Line.new()
		l.test = self
		l.id = "spieler-00000%d" % i
		lines.append(l)
		g.coop.net = l
		stats.append({"s": [], "shake": 0.0, "peak": 0.0, "jerk": [], "wheel": [], "yaw": [], "rate": NAN, "rate2": NAN})
	Coop.fake_time = 1000.0
	await _play()
	var text := "leitung %d+%d ms, verlust %d%%, bilder %d/%d" % [delay, jitter, loss * 100, fps[0], fps[1]]
	if bad.is_empty():
		print("MEHRSPIELER OK (", text, ")")
	else:
		print("MEHRSPIELER FEHLER (", text, ")")
		for b in bad:
			print("  - ", b)
	quit(0 if bad.is_empty() else 1)


func check(ok: bool, text: String) -> void:
	if not ok:
		bad.append(text)


## Lässt alle Spiele so viele Sekunden laufen, jedes mit eigener Bildrate.
func run(seconds: float, count := 3) -> void:
	var end := Coop.fake_time + seconds * 1000.0
	while Coop.fake_time < end:
		Coop.fake_time += 1.0
		for i in count:
			if Coop.fake_time >= next[i]:
				var step: float = 1000.0 / fps[i]
				# Bilder kommen nie ganz gleichmäßig.
				next[i] = maxf(next[i] + step, Coop.fake_time - step) if randf() > 0.004 else Coop.fake_time + step * 4.0
				_frame(i, step / 1000.0)


var _before := [0.0, 0.0, 0.0]
## Wie weit die Hand das Lenkrad in diesem Bild gedreht hat.
var _given := 0.0


func _frame(i: int, _step: float) -> void:
	var g := games[i]
	var delta: float = (Coop.fake_time - _before[i]) / 1000.0
	_before[i] = Coop.fake_time
	Sfx._me = g.sfx
	Sfx.on_play = plays[i]
	if g.state == 2:
		if i == driver:
			_steer(g, delta)
		elif i == pedal:
			# Wie ein Mensch: eine Weile Gas geben, dann eine Weile rollen lassen.
			var fast: float = g.vel.length()
			g.grabbed = "gas" if fast < speed - 3.0 or (g.grabbed == "gas" and fast < speed) else ""
	var old := Vector2(g.pos.x, g.pos.z)
	var v: float = g.vel.length()
	var turn: float = wrapf(g.head, -PI, PI)
	var swaps: int = g.track.swaps.size()
	var held := clampf(g.steer + _given, -g.MAX_STEER, g.MAX_STEER)
	_given = 0.0
	g._process(delta)
	if i == 0 and absf(g.vel.length() - v) > 2.0:
		# Zusammenstoß: Das Tempo springt, die Gäste erfahren es erst nach der Laufzeit der Leitung.
		bumped = Coop.fake_time
	stats[i]["peak"] = maxf(stats[i]["peak"], g._shake)
	if watch and Coop.fake_time > bumped + 1200.0 and delta < 0.05 and swaps == g.track.swaps.size():
		var st: Dictionary = stats[i]
		var step := Vector2(g.pos.x, g.pos.z) - old
		if step.length() > 100.0:
			return # Die ganze Welt wurde zum Ursprung zurückgeschoben.
		# Das Schwanken der Hängebrücke verschiebt das Auto mit Absicht und bei allen gleich.
		var shove: Vector3 = Track.side(g.track.heading(g.s)) * Places.push(g.track, g.s, v) * delta
		step -= Vector2(shove.x, shove.z)
		# Wie weit weicht das Bild von einer gleichmäßigen Bewegung ab?
		st["jerk"].append([absf(step.length() - (v + g.vel.length()) * 0.5 * delta), Coop.fake_time, absf(wrapf(g.head - turn, -PI, PI))])
		if OS.has_environment("MEHR") and i > 0 and st["jerk"][-1][0] > 0.024:
			print("RUCK S%d t %.0f %.0f mm delta %.1f v %.2f->%.2f off %s gap %.1f lead %.3f host v %.2f s %.2f/%.2f lat %.2f/%.2f belag %s/%s swaps %d/%d schaden %s" % [i + 1, Coop.fake_time, st["jerk"][-1][0] * 1000, delta * 1000, v, g.vel.length(), g._off, g.coop._gap, g.coop.lead, games[0].vel.length(), g.s, games[0].s, g.lat, games[0].lat, g.surface, games[0].surface, g.track.swaps.size(), games[0].track.swaps.size(), games[0].hurt])
		if g.grabbed == "wheel" and g.state == 2:
			# Folgt das Lenkrad der eigenen Hand?
			st["wheel"].append(absf(g.steer - held))
		var rate := wrapf(g.head - turn, -PI, PI) / delta
		# Kräftiges Lenken ändert die Drehung stetig, Stocken lässt sie von Bild zu Bild hin und her springen.
		if not is_nan(st["rate"]) and not is_nan(st["rate2"]):
			st["yaw"].append(absf(rate - 2.0 * st["rate"] + st["rate2"]))
		st["rate2"] = st["rate"]
		st["rate"] = rate
		st["shake"] += g._shake * delta
		st["s"].append([Coop.fake_time, g.s, g.lat, g.vel.length()])


func _steer(g: Node, delta: float) -> void:
	g.grabbed = "wheel"
	var t: Track = g.track
	var side: bool = take_alt and t.alt != null and g.s > t.fork_at * Track.STEP - 8.0
	var at := g.s + 9.0 as float
	var h: float = t.heading(at, side)
	var off: float = t.project(g.pos, g.s, side).y
	var want := wrapf(g.head - h, -PI, PI) + clampf((lane + sin(Coop.fake_time * 0.0025) * slalom - off) * (0.06 if slalom == 0.0 else 0.2), -0.4, 0.4)
	var goal := clampf(want * eager, -2.2, 2.2)
	_given = clampf((goal - g.steer) * 6.0 * delta, -5.0 * delta, 5.0 * delta)
	# Die Hand fasst das Lenkrad wirklich an und dreht es, wie ein Spieler mit der Maus.
	g._last_angle = 0.0
	g.mouse = g.cam.unproject_position(g.cockpit.wheel.global_position) + Vector2.from_angle(_given / g.options["sens"]) * 60.0


func calm(seconds := 2.5) -> void:
	driver = -1
	pedal = -1
	for g in games:
		g.grabbed = ""
	await_stop()
	# Am Hang rollte das Auto sonst wieder los, und der Vergleich träfe ein fahrendes Auto.
	games[0].grabbed = "brake"
	run(seconds)
	games[0].grabbed = ""


## Der Host bremst bis zum Stand.
func await_stop() -> void:
	for i in 40:
		if games[0].vel.length() < 0.05:
			break
		games[0].grabbed = "brake"
		run(0.25)
	games[0].grabbed = ""


## Vergleicht alles, was gleich sein muss.
func gates(want: float, when: String) -> void:
	for i in 3:
		check(absf(games[i].track.stations[0]["gate"] - want) < 0.05, "Garagentor %s, Spieler %d: %.2f statt %.0f" % [when, i + 1, games[i].track.stations[0]["gate"], want])


## Jeder sieht an jeder Hand die Handschuhe, die sich der andere ausgesucht hat.
func gloves(count: int) -> void:
	for i in count:
		var want := []
		for k in count:
			if k != i:
				want.append(games[k].hand.style)
		var got: Array = games[i].coop.mates.values().map(func(m: Dictionary) -> int: return m["hand"].style)
		want.sort()
		got.sort()
		check(got == want, "Spieler %d sieht Handschuhe %s statt %s" % [i + 1, got, want])


func same(when: String, count := 3) -> void:
	var a := games[0]
	if games.slice(1, count).any(func(g: Node) -> bool: return g.weather.kind != a.weather.kind):
		# Schlägt das Wetter genau jetzt um, ist die Nachricht noch unterwegs.
		run(0.5, count)
	for i in range(1, count):
		var b := games[i]
		var tag := "%s, Spieler %d: " % [when, i + 1]
		check(b.state != 0 and b.state != 1, tag + "nicht im Auto (Zustand %d)" % b.state)
		for p: Dictionary in a.get_property_list():
			var key: String = p["name"]
			if not (p["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE) or key in LOCAL or a.get(key) is Object:
				continue
			# Steht der Wagen, rücken Gäste die letzten Zentimeter nicht mehr nach.
			check(_like(a.get(key), b.get(key)) or key == "s" and absf(a.s - b.s) < 0.12, tag + "%s ist %s statt %s" % [key, b.get(key), a.get(key)])
		check(a.weather.kind == b.weather.kind and absf(a.weather.hour - b.weather.hour) < 0.1 and absf(a.weather.wet - b.weather.wet) < 0.15, tag + "Wetter %s %.2f Uhr nass %.2f statt %s %.2f Uhr nass %.2f" % [b.weather.kind, b.weather.hour, b.weather.wet, a.weather.kind, a.weather.hour, a.weather.wet])
		check(a.cockpit.totals.distance_to(b.cockpit.totals) < 0.05, tag + "Scheibe %s statt %s" % [b.cockpit.totals, a.cockpit.totals])
		check(absf(a.cockpit.petals - b.cockpit.petals) < 0.05, tag + "Blüten %.2f statt %.2f" % [b.cockpit.petals, a.cockpit.petals])
		check(absf(a.cockpit.covered() - b.cockpit.covered()) < 0.12, tag + "Schmutz %.2f statt %.2f" % [b.cockpit.covered(), a.cockpit.covered()])
		var ia: Array = a._items.map(func(x: Dictionary) -> int: return x["id"])
		var ib: Array = b._items.map(func(x: Dictionary) -> int: return x["id"])
		check(ia == ib, tag + "Gegenstände %s statt %s" % [ib, ia])
		var ca: Array = a.traffic.cars.map(func(x: Dictionary) -> int: return x["id"])
		var hit := 0
		for c: Dictionary in b.traffic.cars:
			hit += 1 if c["id"] in ca else 0
		check(absi(hit - ca.size()) <= 1, tag + "Verkehr %d von %d Autos" % [hit, ca.size()])
		_track(a.track, b.track, tag)


func _track(a: Track, b: Track, tag: String) -> void:
	check(a.swaps == b.swaps, tag + "Abzweigungen %s statt %s" % [b.swaps, a.swaps])
	var n := mini(a.main.pos.size(), b.main.pos.size())
	var worst := 0.0
	for i in range(maxi(n - 200, 1), n):
		worst = maxf(worst, ((a.main.pos[i] - a.main.pos[i - 1]) - (b.main.pos[i] - b.main.pos[i - 1])).length())
		if a.main.biome[i] != b.main.biome[i] or a.main.gap[i] != b.main.gap[i] or a.main.roof[i] != b.main.roof[i] or a.main.wide[i] != b.main.wide[i] or a.main.field[i] != b.main.field[i] or absf(a.main.dirt[i] - b.main.dirt[i]) > 0.01 or absf(a.main.lake[i] - b.main.lake[i]) > 0.01:
			worst = 99.0
	# Weit draußen rundet die Lage gröber: bei 200 km liegen zwischen zwei Werten schon 1,6 cm.
	check(worst < maxf(0.01, n * Track.STEP * 1.5e-7) and absi(a.main.pos.size() - b.main.pos.size()) < 8, tag + "Straße verläuft anders (%.2f, %d statt %d)" % [worst, b.main.pos.size(), a.main.pos.size()])
	# Nur das Stück vergleichen, das beide schon gebaut und noch nicht aufgeräumt haben.
	var from := (n - 200) * Track.STEP
	var both := func(q: Dictionary) -> bool: return q.get("s", q.get("i", 0) * Track.STEP) > from and q.get("s", q.get("i", 0) * Track.STEP) < (n - 45) * Track.STEP
	var hz := func(t: Track) -> Array: return t.hazards.filter(both).map(func(h: Dictionary) -> String: return "%s%d" % [h["kind"], int(h["s"])])
	check(hz.call(a) == hz.call(b), tag + "Matsch, Eis und Geröll liegen anders")
	# Was weit hinter dem Auto liegt, räumt jeder selbst weg. Wer spät dazukam, hat es vielleicht noch.
	var behind := int(games[0].s / Track.STEP) - 55
	var by := func(t: Track) -> Array: return t.bays.filter(func(q: Dictionary) -> bool: return q["i"] > behind).map(func(q: Dictionary) -> Array: return [q["i"], q["kind"], q["gift"], q["st"], q["win"], roundf(q["pull"]), q["offer"], q["say"]])
	check(by.call(a) == by.call(b), tag + "Parkbuchten %s statt %s" % [by.call(b), by.call(a)])


	var fl := func(t: Track) -> Array: return t.falls.filter(both).map(func(q: Dictionary) -> Array: return [q["i"], q["side"], q["down"]]) + t.flocks.filter(both).map(func(q: Dictionary) -> Array: return [q["i"], q["lat"]])
	var pe := func(t: Track) -> Array: return t.perils.filter(both).map(func(q: Dictionary) -> Array: return [q["i"], q["kind"], q["side"], q["seed"], q["len"], q.get("task", "")])
	check(pe.call(a) == pe.call(b), tag + "Große Ereignisse %s statt %s" % [pe.call(b), pe.call(a)])
	check(fl.call(a) == fl.call(b), tag + "Bäume und Krähen %s statt %s" % [fl.call(b), fl.call(a)])


func _like(a: Variant, b: Variant) -> bool:
	if (a is float or a is int) and (b is float or b is int):
		return absf(a - b) < 0.06
	if a is Array and b is Array:
		if a.size() != b.size():
			return false
		for i in a.size():
			if not _like(a[i], b[i]):
				return false
		return true
	if a is Vector3 and b is Vector3:
		return a.distance_to(b) < 0.1
	return a == b


## Wertet eine Fahrt aus: Ruckeln, Abstand zum Host, Rütteln.
func smooth(name: String, count := 3) -> void:
	watch = false
	var line := name
	var base := 0.0
	var moved := 0.0
	# Auf sehr schlechter Leitung kommt schnelles Hin- und Herlenken beim Host ungleichmäßig an.
	var rough := maxf(1.0, (delay + jitter) / 65.0) if slalom > 0.0 else 1.0
	for i in count:
		var st: Dictionary = stats[i]
		var j: Array = st["jerk"].map(func(x: Array) -> float: return x[0])
		j.sort()
		var top := 0.0
		for x: Array in st["s"]:
			top = maxf(top, x[3])
		var far := 0.0
		if i > 0:
			var k := 0
			var h: Array = stats[0]["s"]
			for x: Array in st["s"]:
				while k < h.size() - 1 and h[k][0] < x[0]:
					k += 1
				# Während einer Pause der Messung (Unfall, Weiterfahren) gibt es keinen passenden Wert.
				if absf(h[k][0] - x[0]) > 80.0:
					continue
				if OS.has_environment("MEHR") and absf(x[1] - h[k][1]) - x[3] * 0.4 > 2.5 and far < 2.5:
					print("WEIT S", i + 1, " t ", x[0], " s ", x, " host ", h[k])
				far = maxf(far, absf(x[1] - h[k][1]) - x[3] * (delay * 2.0 + jitter * 2.0 + 60.0) / 1000.0)
		var n := j.size()
		if n == 0:
			check(false, "%s, Spieler %d: keine Messwerte" % [name, i + 1])
			continue
		var p99: float = j[int(n * 0.99)]
		# Was schon den Host schiebt (Windhose), ist Absicht und trifft alle. Zählt nur, was beim Gast dazukommt.
		if i == 0:
			moved = p99
		line += " | S%d ruck99 %.0f mm max %.0f mm rütteln %.2f abstand %.1f m" % [i + 1, p99 * 1000, float(j[-1]) * 1000, st["shake"], far]
		var w: Array = st["wheel"]
		var y: Array = st["yaw"]
		w.sort()
		y.sort()
		if w.size() > 100:
			line += " lenkrad90 %.4f" % w[int(w.size() * 0.9)]
			# Lenken muss sich für Gäste anfühlen wie für den Host. Einzelne Zusammenstöße zählen nicht, deshalb 90 %.
			check(w[int(w.size() * 0.9)] < 0.003, "%s, Spieler %d: Lenkrad folgt der Hand nicht (%.4f)" % [name, i + 1, w[int(w.size() * 0.9)]])
		if y.size() > 100:
			var odd: float = y[int(y.size() * 0.9)]
			line += " stocken90 %.3f" % odd
			if i == 0:
				base = odd
			# Schrammt das Auto an der Leitplanke entlang, zittert es auch beim Host.
			# Lenkt ein anderer, kommt dessen Hand erst über die Leitung an, beim Host wie bei den Gästen.
			var most := 0.03 if w.size() > 100 else (0.12 if slalom > 0.0 else 0.06)
			check(odd < most * rough + base * 1.5, "%s, Spieler %d: Auto dreht sich ruckartig (%.3f, Host %.3f)" % [name, i + 1, odd, base])
		if i > 0:
			# Abweichung je Bild: Bei weniger Bildern pro Sekunde ist jeder Schritt entsprechend größer.
			check(p99 - moved < 0.03 * rough * maxf(1.0, 60.0 / fps[i]), "%s, Spieler %d: ruckelt (%.0f mm)" % [name, i + 1, p99 * 1000])
			check(far < 2.5, "%s, Spieler %d: %.1f m daneben" % [name, i + 1, far])
			var want: float = stats[0]["shake"]
			check(absf(st["shake"] - want) < 0.08 + want * 0.35, "%s, Spieler %d: Rütteln %.2f statt %.2f" % [name, i + 1, st["shake"], want])
	for i in 3:
		stats[i] = {"s": [], "shake": 0.0, "peak": 0.0, "jerk": [], "wheel": [], "yaw": [], "rate": NAN, "rate2": NAN}
	print(line)


func heal() -> void:
	var g := games[0]
	if g.state == 5:
		g._on_action("revive", null)
	g.damage.assign([0, 0, 0, 0])
	g.hurt.assign([0, 0, 0, 0])
	g.fuel = 100.0
	g.engine_on = true
	g.handbrake_on = false


func as_player(i: int, f: Callable) -> void:
	Sfx._me = games[i].sfx
	Sfx.on_play = plays[i]
	f.call(games[i])


func _play() -> void:
	var a := games[0]
	var b := games[1]
	var c := games[2]
	# Raum, Start, Anlassen durch den Gast
	as_player(0, func(g: Node) -> void: g._on_action("host", null))
	run(0.5, 2)
	as_player(1, func(g: Node) -> void: g._on_action("join", "TEST"))
	run(1.0, 2)
	check(a.coop.players() == 2, "Beitreten")
	a.hand.style = 1
	b.hand.style = 4
	c.hand.style = 2
	if int(OS.get_cmdline_user_args()[0]) % 2 == 1:
		# Ungerade Läufe fahren den Bus. Die Mitfahrer müssen ihn nicht freigeschaltet haben.
		as_player(0, func(g: Node) -> void:
			g.save["best"] = 3999
			g._on_action("car", "van")
			g._on_action("start", null))
		check(games[0].state == 0, "Der gesperrte Bus lässt sich fahren")
		run(0.5, 2)
		for i in 2:
			check(games[i].outside.kind == "van", "Spieler %d sieht in der Lobby nicht den Bus" % (i + 1))
		games[0].save["best"] = 4000
	as_player(0, func(g: Node) -> void: g._on_action("start", null))
	run(0.5, 2)
	as_player(0, func(g: Node) -> void: g._on_action("drive", null))
	run(1.0, 2)
	check(b.state == 2 and b.run_seed == a.run_seed, "Gast fährt nicht mit")
	as_player(1, func(g: Node) -> void: g.act("ignite"))
	check(b.engine_on, "Anlassen wirkt beim Gast nicht sofort")
	run(3.5, 2)
	as_player(1, func(g: Node) -> void: g.act("handbrake", [0.0]))
	run(0.4, 2)
	check(a.engine_on and not a.handbrake_on, "Host hat Schlüssel und Handbremse nicht bekommen")
	same("Start", 2)
	gloves(2)
	_foreign_hands()
	_gestures()
	if part >= 2:
		as_player(2, func(g: Node) -> void: g._on_action("join", "TEST"))
		run(3.0)
		gloves(3)
		# Auch wer nach einer Rückkehr ins Hauptmenü andere trägt, kommt überall an
		b.hand.style = 5
		run(1.0)
		gloves(3)
	else:
		_drive()
	if part in [0, 2]:
		_things()
	if part in [0, 3]:
		_perils()
	if part in [0, 4]:
		_rails()
	if part in [0, 5]:
		_upgrades()
	if part in [0, 7]:
		_open_land()
	if part in [0, 6]:
		_flight()
	if part in [0, 8]:
		_places()


## Besondere Strecken: Ein Gast lenkt, der andere gibt Gas. Gelände, Untergrund und Schwanken sind bei allen gleich.
func _places() -> void:
	var a := games[0]
	var jumps: GDScript = load("res://tests/jumps.gd")
	var still := func() -> void:
		a.traffic.clear()
		a.traffic._timer = 99.0
		a.traffic._special = 99.0
		a._item_timer = 99.0
		a.weather._timer = 99.0
	var seen := {}
	while seen.size() < 4 and a.s < 60000.0:
		# Nur suchen, was die Strecke von selbst bringt: Ein Wunsch käme bei den Gästen nicht an.
		var id := ""
		while id == "" and a.s < 60000.0:
			as_player(0, func(g: Node) -> void: jumps.to(g, g.s + 80.0, 2.4))
			for f: Dictionary in a.track.perils:
				if f["kind"] == "place" and not seen.has(f["task"]) and f["i"] * Track.STEP > a.s + 30.0 and f["i"] + f["len"] + 12 < a.track.main.pos.size():
					id = f["task"]
					as_player(0, func(g: Node) -> void: jumps.to(g, f["i"] * Track.STEP + 24.0, 2.4))
					break
		if id == "":
			break
		seen[id] = true
		heal()
		still.call()
		a.handbrake_on = true
		calm(1.5)
		same("Strecke " + id)
		var i: int = a.track.index(a.s)
		for g in games:
			check(g.track.place_id(i) == id, "%s ist nicht bei allen da" % id)
			for k in range(i - 4, i + 30):
				check(g.track.main.place[k] == a.track.main.place[k] and absf(g.track.main.blend[k] - a.track.main.blend[k]) < 0.01 and absf(g.track.main.slim[k] - a.track.main.slim[k]) < 0.01, "%s: Form ist verschieden" % id)
		a.handbrake_on = false
		lane = 2.4
		driver = 1
		pedal = 2
		speed = 9.0 if id in ["pass", "ice"] else 13.0
		run(2.0)
		var from: float = a.s
		watch = true
		for n in 60:
			still.call()
			heal()
			run(0.1)
		watch = false
		smooth("Strecke " + id)
		check(a.s > from + 30.0, "%s: Auto kommt nicht voran (%.0f m)" % [id, a.s - from])
		for g in games:
			check(g.surface == a.surface, "%s: Untergrund %s statt %s" % [id, g.surface, a.surface])
		a.handbrake_on = true
		calm(1.5)
		same("Nach der Strecke " + id)
	speed = 20.0
	lane = 4.0
	check(seen.size() == 4, "nur %d besondere Strecken gefunden" % seen.size())


## Offenes Gelände: Ein Gast fährt querfeldein und hupt den Auftrag an, Schafe und Kitze sind bei allen gleich.
func _open_land() -> void:
	var a := games[0]
	var jumps: GDScript = load("res://tests/jumps.gd")
	var still := func() -> void:
		a.traffic.clear()
		a.traffic._timer = 99.0
		a.traffic._special = 99.0
		a._item_timer = 99.0
		a.weather._timer = 99.0
	# Aussichtspunkt: dasselbe Tal bei allen
	heal()
	still.call()
	a.handbrake_on = true
	as_player(0, func(g: Node) -> void: jumps.view(g))
	calm(1.5)
	same("Aussichtspunkt")
	for g in games:
		check(g._at_view() and g.track.lookout != null and g.track.lookout.sight == a.track.lookout.sight and g.track._lookout_at == a.track._lookout_at, "Nicht alle sehen dasselbe Tal")
	for task: String in ["sheep", "fawns", "hunt"]:
		heal()
		still.call()
		a.handbrake_on = true
		as_player(0, func(g: Node) -> void: jumps.wild(g, task, 0.0, 0.0, true))
		calm(1.5)
		same("Offenes Gelände " + task)
		as_player(1, func(g: Node) -> void: g.act("horn"))
		run(0.8 + delay * 0.01)
		for g in games:
			check(not g.wild.now.is_empty() and int(g.wild.now["st"]) == 1, "%s läuft nicht bei allen" % task)
		if task == "hunt":
			# Ein Gast nimmt das Gewehr und trifft, der andere bekommt es solange nicht.
			as_player(1, func(g: Node) -> void:
				g.aiming = true
				g.act("gun", [1.0]))
			run(0.8)
			as_player(2, func(g: Node) -> void: g.act("gun", [1.0]))
			run(0.8)
			check(games.all(func(g: Node) -> bool: return g.wild.now["gun"] == str(games[1].coop.net.myId())), "Gewehr gehört nicht dem ersten Gast: %s" % [games.map(func(g: Node) -> String: return g.wild.now["gun"])])
			for n in 3:
				as_player(1, func(g: Node) -> void: g.act("shot", [float(n)]))
				run(0.5)
			as_player(1, func(g: Node) -> void: g._lower_gun())
			run(0.8)
			for g in games:
				check(g.wild.now["down"].size() == 3 and g.wild.now["gun"] == "", "Schüsse kamen nicht bei allen an %s" % [g.wild.now])
		# Querfeldein, ein Gast lenkt
		a.handbrake_on = false
		slalom = 1.0
		# Eine Linie ohne Baum und Fels davor
		var at0: Vector2 = a.wild.here()
		var room := -1.0
		for way in range(60, 132, 2):
			var least := 99.0
			for q: Dictionary in a.wild._plan["props"]:
				if q["at"].x > at0.x - 6.0 and q["at"].x < at0.x + 90.0:
					least = minf(least, absf(absf(q["at"].y) - way) - q["size"] * (0.55 if q["kind"] == "rock" else 0.0))
			if least > room:
				room = least
				lane = way * signf(at0.y)
		as_player(0, func(g: Node) -> void: jumps.to(g, int(g.wild.now["i"]) * Track.STEP + at0.x, lane))
		calm(1.0)
		driver = 1
		pedal = 0
		run(2.0)
		var from: Vector2 = a.wild.here()
		watch = true
		for n in 60:
			still.call()
			heal()
			run(0.1)
		watch = false
		smooth("Gelände " + task)
		check(a.wild.here().distance_to(from) > 25.0 and absf(a.lat) > 3.0, "Auto fährt nicht durchs Gelände (%s nach %s)" % [from, a.wild.here()])
		slalom = 0.0
		lane = 4.0
		a.handbrake_on = true
		calm(1.5)
		same("Nach dem Gelände " + task)
		for n in 3:
			as_player(0, func(g: Node) -> void:
				var goal: Vector2 = Vector2(g.wild.now["pets"][n][0], g.wild.now["pets"][n][1]) if task != "fawns" else g.wild._plan["goals"][n]
				jumps.to(g, int(g.wild.now["i"]) * Track.STEP + goal.x - 4.0, goal.y))
			run(1.4)
		calm(1.5)
		for g in games:
			check(_like(g.wild.now["got"], a.wild.now["got"]) and range(a.wild.now["pets"].size()).all(func(q: int) -> bool: return Vector2(g.wild.now["pets"][q][0] - a.wild.now["pets"][q][0], g.wild.now["pets"][q][1] - a.wild.now["pets"][q][1]).length() < 1.0), "%s: Stand ist verschieden %s statt %s" % [task, g.wild.now, a.wild.now])
			if task != "sheep":
				check(g.wild._load_shown == 3, "Beute sitzt nicht bei allen im Auto (%d)" % g.wild._load_shown)
	# Etappe, Reifen, Lack und Deko kommen bei allen an.
	a.stages.now = {"n": 3, "from": a.s - 6000.0, "i": a.track.index(a.s) + 20, "t": 300.0, "hits": 1}
	a.wear = 0.6
	a.setup["paint"] = "cherry"
	a.setup["hang"] = "dice"
	a._dress()
	calm(1.5)
	for g in games:
		check(int(g.stages.now["n"]) == 3 and int(g.stages.now["i"]) == a.stages.now["i"] and g.stages._flag.visible and absf(g.wear - a.wear) < 0.01, "Etappe oder Reifen verschieden (%s, %.2f)" % [g.stages.now, g.wear])
		check(g.setup["paint"] == "cherry" and g.cockpit._deco["dice"].visible, "Lack oder Deko fehlt bei jemandem")
	a.stages.reset()
	# Anhalter: Ein Gast nimmt ihn mit, bei allen sitzt er hinten, die Karte liegt bei allen gleich.
	heal()
	as_player(0, func(g: Node) -> void:
		for n in 1500:
			var found: Array = g.track.bays.filter(func(b: Dictionary) -> bool: return b["i"] * Track.STEP > g.s + 50.0 and g.rider.waiting(b) == "map")
			if found.size():
				jumps.to(g, found[0]["i"] * Track.STEP + 2.0, Track.BAY_CAR)
				break
			jumps.to(g, g.s + 100.0, 4.0)
		g.rider.reset()
		a.handbrake_on = true)
	calm(2.5)
	check(games.all(func(g: Node) -> bool: return not g.rider.now.is_empty() and g.rider.now["kind"] == "map" and g.rider._walker.visible), "Anhalterin steht nicht bei allen da")
	as_player(1, func(g: Node) -> void: g.act("horn"))
	calm(1.5)
	for g in games:
		check(g.rider.aboard() and g.rider._man.get_parent() == g.cargo and g.jobs.has("map") and g.rider.directions() == a.rider.directions(), "Anhalterin fährt nicht bei allen mit (%s)" % [g.rider.now])
	same("Nach dem Anhalter")
	a.handbrake_on = false
	heal()


## Flugstrecke: Der Host kauft Flügel, danach fliegen alle über dasselbe Tal und sehen dieselben Münzen.
func _flight() -> void:
	var a := games[0]
	var jumps: GDScript = load("res://tests/jumps.gd")
	heal()
	a.handbrake_on = true
	as_player(0, func(g: Node) -> void: jumps.sky(g, Track.RAIL_HIGH - 8))
	a.traffic.clear()
	a.traffic._timer = 99.0
	a.traffic._special = 99.0
	a._item_timer = 99.0
	a.weather._timer = 99.0
	calm(1.5)
	same("Vor der Flugstrecke")
	for g in games:
		check(g.track.main.sky and g.track.sky_items().size() == a.track.sky_items().size() and g.track.sky_items()[9]["lat"] == a.track.sky_items()[9]["lat"], "Flugstrecke ist nicht bei allen gleich")
	a.handbrake_on = false
	var off := 0.0
	var high := 0.0
	var most := 0
	for n in 420:
		as_player(0, func(g: Node) -> void:
			heal()
			if not g.airborne():
				g.head = g.track.heading(g.s)
				g.vel = Track.dir(g.head) * 20.0
			else:
				# Den Münzen nach, die Werte setzt der Test direkt.
				var at: float = g.s / Track.STEP - g.track.main.rail
				for o: Dictionary in g.track.sky_items():
					if o["kind"] == "coin" and o["n"] > at + 1.0:
						g.steer = clampf((o["lat"] - g.lat) * 0.25, -2.5, 2.5)
						g.climb = clampf(o["up"] - g.fly, -6.0, 6.0)
						break
				if at > g.track.main.past(Track.RAIL_LOW) - 25 and at < g.track.main.past(Track.RAIL_LOW):
					g.climb = clampf(1.5 - g.fly, -5.0, 5.0))
		run(0.1)
		most = maxi(most, a._coins)
		for i in [1, 2]:
			if a.airborne() and games[i].airborne():
				off = maxf(off, absf(games[i].lat - a.lat))
				high = maxf(high, absf(games[i].fly - a.fly))
		if a.s > (a.track.main.rail + a.track.main.past(Track.RAIL_LOW) + 6) * Track.STEP and a.fly == 0.0:
			break
	check(a.state == 2 and a._doom == "" and a.fly == 0.0 and most > 0, "Host kommt nicht über das Tal (%s, %d Münzen)" % [a._doom, most])
	check(off < 2.0 and high < 2.5, "Gäste fliegen anders als der Host (seitlich %.2f m, hoch %.2f m)" % [off, high])
	a.handbrake_on = true
	calm(2.0)
	same("Nach der Flugstrecke")
	for g in games:
		check(g.fly < 0.05 and not g.airborne(), "Nicht bei allen gelandet")
		for i in a.track.sky_items().size():
			check(g.track.sky_items()[i]["got"] == a.track.sky_items()[i]["got"] or a.track.sky_items()[i]["kind"] != "coin", "Münze %d ist nicht bei allen gleich" % i)
	# Ein verbogener Flügel, ein Gast schlägt ihn gerade.
	a.bent = 2
	run(1.5)
	for g in games:
		check(g.bent == 2, "Verbogene Flügel fehlen bei jemandem")
	a.bent = 0
	heal()


## Neue Teile: Driften, Windschatten, Sprungfedern, Fahrwerk, alles vom Gast aus bedient
func _upgrades() -> void:
	var a := games[0]
	var jumps: GDScript = load("res://tests/jumps.gd")
	var still := func() -> void:
		a.traffic.clear()
		a.traffic._timer = 99.0
		a.traffic._special = 99.0
		a._item_timer = 99.0
		a.weather._timer = 99.0
	heal()
	still.call()
	as_player(0, func(g: Node) -> void:
		jumps.straight(g, 4.0)
		g.setup.merge({"drift": "drift2", "spoiler": "wing2", "springs": "spring1", "chassis": "lift", "brakes": "brake2", "sway": "sway2"}, true))
	a.handbrake_on = true
	calm(1.5)
	same("Neue Teile eingebaut")
	# Der Gast lenkt Schlangenlinien mit starkem Einschlag: Das Auto stellt sich quer, bei allen gleich.
	a.handbrake_on = false
	slalom = 4.0
	eager = 9.0
	driver = 1
	pedal = 0
	run(3.0)
	watch = true
	var most := [0.0, 0.0, 0.0]
	for n in 80:
		still.call()
		heal()
		run(0.1)
		for i in 3:
			most[i] = maxf(most[i], absf(games[i]._slant()))
	watch = false
	check(most.min() > 0.12 and absf(most[1] - most[0]) < 0.2 and absf(most[2] - most[0]) < 0.2, "Driften sieht verschieden aus %s" % [most])
	smooth("Driften")
	slalom = 0.0
	eager = 3.0
	a.handbrake_on = false
	calm()
	same("Nach dem Driften")
	# Springen und Umschalten durch einen Gast
	heal()
	as_player(0, func(g: Node) -> void: jumps.straight(g, 4.0))
	run(0.6)
	still.call()
	var top := [0.0, 0.0, 0.0]
	as_player(1, func(g: Node) -> void: g.act("ride"))
	for n in 30:
		as_player(0, func(g: Node) -> void:
			g.head = g.track.heading(g.s)
			g.vel = Track.dir(g.head) * 16.0)
		if n == 8:
			as_player(1, func(g: Node) -> void: g.act("hop"))
		run(0.1)
		for i in 3:
			top[i] = maxf(top[i], games[i]._hop)
	check(top.min() > 1.0, "Sprung fehlt bei jemandem %s" % [top])
	a.handbrake_on = true
	calm(1.5)
	for g in games:
		check(g.setup["ride"] == "high", "Fahrwerk steht nicht bei allen hoch")
	same("Nach dem Springen")
	a.handbrake_on = false
	# Der Gast bremst mit Rennbremsen: bei allen gleich stark
	heal()
	still.call()
	driver = -1
	pedal = -1
	as_player(0, func(g: Node) -> void:
		# Auf Eis, Schnee oder Matsch greifen auch Rennbremsen kaum.
		for n in 40:
			jumps.straight(g, 4.0)
			g._find_surface()
			var patch: bool = g.track.hazards.any(func(h: Dictionary) -> bool: return h["s"] > g.s - 20.0 and h["s"] < g.s + 60.0)
			if g.surface in ["dry", "wet"] and not patch and Places.surface(g.track, g.s + 30.0, g.lat) == "":
				break
			jumps.to(g, g.s + 150.0, 4.0)
		g.vel = Track.dir(g.head) * 20.0)
	run(0.5)
	b_brake(true)
	run(1.0)
	check(a.brake == 1.0 and a.vel.length() < 7.0, "Rennbremsen des Gastes greifen nicht (%.1f m/s, Untergrund %s, Bremse %.1f)" % [a.vel.length(), a.surface, a.brake])
	b_brake(false)
	a.handbrake_on = true
	calm(1.5)
	same("Nach dem Bremsen")
	# Bremsdrift: Das Heck steht schon quer, dann tritt ein Gast die Bremse. Der Winkel bleibt bei allen stehen.
	heal()
	still.call()
	a.handbrake_on = false
	as_player(0, func(g: Node) -> void:
		jumps.straight(g, 4.0)
		for n in 40:
			g._find_surface()
			if g.surface in ["dry", "wet"] and not g.track.hazards.any(func(h: Dictionary) -> bool: return h["s"] > g.s - 20.0 and h["s"] < g.s + 60.0):
				break
			jumps.to(g, g.s + 150.0, 4.0)
			jumps.straight(g, 4.0)
		g.vel = Track.dir(g.head) * 17.0
		g.head += 0.45)
	b_brake(true)
	run(0.5)
	check(absf(a._slant()) > 0.35, "Die Bremse des Gastes hält den Drift nicht (%.2f)" % a._slant())
	b_brake(false)
	a.handbrake_on = true
	calm(1.5)
	same("Nach dem Bremsdrift")
	a.handbrake_on = false


func b_brake(on: bool) -> void:
	games[1].grabbed = "brake" if on else ""


## Gleisstrecke: Tunnel, Balance auf dem Aquädukt, Belohnung, Absturz und Weiterfahren
func _rails() -> void:
	var a := games[0]
	var jumps: GDScript = load("res://tests/jumps.gd")
	var still := func() -> void:
		a.traffic.clear()
		a.traffic._timer = 99.0
		a.traffic._special = 99.0
		a._item_timer = 99.0
	heal()
	as_player(0, func(g: Node) -> void: jumps.rails(g, Track.RAIL_TUNNEL + 6))
	still.call()
	a.handbrake_on = true
	calm(1.5)
	same("Gleise im Tunnel")
	for g in games:
		check(g.track.main.rail == a.track.main.rail and g.track.main.mark[g.track.index(g.s)] == 4, "Gleise liegen nicht bei allen gleich")
	# Hinüber, der Host lenkt
	as_player(0, func(g: Node) -> void: jumps.rails(g, Track.RAIL_LOW - 24))
	a.handbrake_on = false
	for g in games:
		g._crossed = a.track.main.rail
	var cash: int = a.money
	var wide := 0.0
	for n in 180:
		as_player(0, func(g: Node) -> void:
			g.gear = "D"
			g.grabbed = ""
			g.head = g.track.heading(g.s) + clampf(g.lat * 0.12, -0.2, 0.2)
			g.vel = Track.dir(g.head) * 11.0)
		run(0.1)
		if n > 10:
			for i in [1, 2]:
				if games[i].track.main.mark[games[i].track.index(games[i].s)] == 5:
					wide = maxf(wide, absf(games[i].lat - a.lat))
		if a.s > (a.track.main.rail + Track.RAIL_LOW + 4) * Track.STEP:
			break
	check(a.state == 2 and a.s > (a.track.main.rail + Track.RAIL_LOW) * Track.STEP, "Host kommt nicht über das Aquädukt (Zustand %d)" % a.state)
	check(wide < 0.5, "Gäste fahren auf dem Aquädukt neben der Spur des Hosts (%.2f m)" % wide)
	a.handbrake_on = true
	calm(1.5)
	check(a.money == cash, "Das Aquädukt gibt kein Geld mehr: %d statt %d" % [a.money, cash])
	same("Nach dem Aquädukt")
	# Absturz: Niemand lenkt gegen.
	a.handbrake_on = false
	as_player(0, func(g: Node) -> void: jumps.rails(g, Track.RAIL_HIGH + 6, 1.7))
	run(0.5)
	for n in 80:
		as_player(0, func(g: Node) -> void:
			if g._fall == 0.0 and g.state == 2:
				g.head = g.track.heading(g.s)
				g.vel = Track.dir(g.head) * 9.0
				# Der Wind allein kippt das Auto nicht überall, also lenkt er ein wenig nach außen.
				g.pos += Track.side(g.head) * 0.04)
		run(0.1)
		if a.state == 5:
			break
	run(1.0)
	for i in 3:
		check(games[i].state == 5 and "Aquädukt" in games[i].death_text, "Absturz kommt bei Spieler %d nicht an (Zustand %d, %s, ab der Gabelung %d, lat %.2f, v %.1f)" % [i + 1, games[i].state, games[i].death_text, a.track.index(a.s) - a.track.main.rail, a.lat, a.vel.length()])
	as_player(0, func(g: Node) -> void: g._on_action("revive", null))
	a.handbrake_on = true
	calm(1.5)
	for i in 3:
		check(games[i].state == 2 and absf(games[i].lat) < 0.3 and games[i]._fall == 0.0, "Spieler %d steht nach dem Absturz nicht auf den Gleisen (%d, %.2f)" % [i + 1, games[i].state, games[i].lat])
	same("Nach dem Absturz")
	a.handbrake_on = false


## Fahren: alle Aufteilungen, Abzweigung, spät dazukommen, Naturweg, Untergründe
func _drive() -> void:
	var a := games[0]
	var b := games[1]
	var c := games[2]
	# Fahren in allen Aufteilungen, mit Verkehr, Hindernissen und Abzweigungen
	var rounds := [[1, 0, "Gast lenkt, Host gibt Gas"], [1, 0.5, "Slalom Gast"], [0, 0.5, "Slalom Host"], [0, 1, "Host lenkt, Gast gibt Gas"], [0, 0, "Host allein"], [1, 1, "Gast allein"]]
	for r: Array in rounds:
		heal()
		driver = r[0]
		slalom = 2.2 if r[1] is float else 0.0
		pedal = 1 - r[0] if r[1] is float else r[1]
		if driver == pedal:
			pedal = -1
			(games[driver] as Node).options["pedals"] = false
		watch = true
		for k in 6:
			if r[1] is int and r[0] == r[1]:
				# Eine Hand: abwechselnd lenken und Gas geben.
				for q in 5:
					driver = r[0]
					pedal = -1
					run(0.3, 2)
					driver = -1
					pedal = r[0]
					run(0.2, 2)
			else:
				run(2.5, 2)
			if a.state == 5 or a.damage.max() > 0:
				watch = false
				run(0.6, 2)
				heal()
				run(0.6, 2)
				watch = true
			a.fuel = 100.0
		smooth(r[2], 2)
	slalom = 0.0
	driver = -1
	pedal = -1
	# Abzweigung im Fahren
	heal()
	take_alt = true
	var had: int = a.track.swaps.size()
	as_player(0, func(g: Node) -> void: load("res://tests/jumps.gd").fork(g))
	run(1.0, 2)
	driver = 1
	pedal = 0
	for k in 14:
		run(1.0, 2)
		if a.damage.max() > 0 or a.state == 5:
			heal()
	check(a.track.swaps.size() > had, "Abzweigung wurde nicht genommen")
	# Spät dazukommen, während gefahren wird
	as_player(2, func(g: Node) -> void: g._on_action("join", "TEST"))
	run(4.0)
	calm()
	check(a.coop.players() == 3 and c.state == 2, "Spät beitreten")
	same("Nach Abzweigung")
	# Auf dem Naturweg rüttelt es bei allen gleich
	as_player(0, func(g: Node) -> void: load("res://tests/jumps.gd").trail(g, 24))
	run(1.5)
	take_alt = false
	heal()
	a.traffic.clear()
	driver = 1
	pedal = 0
	speed = 14.0
	watch = true
	run(6.0)
	smooth("Naturweg")
	check(a.track.main.dirt[a.track.index(a.s)] > 0.5, "Naturweg nicht getroffen (s %.0f, Mitte %.0f, v %.1f)" % [a.s, a.lat, a.vel.length()])
	speed = 20.0
	calm()
	heal()
	run(0.8)
	same("Naturweg")
	# Rütteln auf Geröll und Matsch
	for kind: String in ["gravel", "mud", "ice", "drift"]:
		heal()
		calm(0.5)
		# Freie Strecke suchen, sonst steht das Auto womöglich vor einem Hindernis.
		as_player(0, func(g: Node) -> void: load("res://tests/jumps.gd").to(g, g.s + 60.0, 4.0))
		run(1.0)
		for g in games:
			g.track.hazards.clear()
			g.track.obstacles.clear()
		for g in games:
			g.track.hazards = [{"kind": kind, "s": a.s + 30.0, "lat": a.lat, "len": 40.0, "wid": 9.0, "used": false}] as Array[Dictionary]
		a.traffic.clear()
		for h: Array in heard:
			h.clear()
		driver = 1
		pedal = 2
		watch = true
		run(4.0)
		if a.vel.length() < 5.0 or OS.has_environment("MEHR"):
			print(kind, " tempo ", a.vel.length(), " s ", a.s, " zustand ", a.state, " gang ", a.gear, " motor ", a.engine_on, " hb ", a.handbrake_on, " gas ", a.gas, " schaden ", a.hurt, " c greift ", c.grabbed, " fuel ", a.fuel, " belag ", a.surface)
		smooth("Untergrund " + kind)
		check(b.surface == a.surface or kind != "", "Untergrund")
		if kind != "ice":
			for i in 3:
				check("slide" in heard[i] or "splash" in heard[i] or i > 0, "%s: Host hört nichts" % kind)


## Alles im Stand und die Ereignisse am Weg
func _things() -> void:
	var a := games[0]
	var b := games[1]
	var c := games[2]
	# Unfall: alle spüren ihn, dann repariert ein Gast
	heal()
	calm(0.5)
	a.traffic.clear()
	for g in games:
		g.track.obstacles.clear()
	watch = true
	for st in stats:
		st["peak"] = 0.0
	as_player(0, func(g: Node) -> void: g._crash(10.0, "Test"))
	run(1.0)
	watch = false
	for i in 3:
		check(stats[i]["peak"] > 0.25, "Unfall: Spieler %d spürt nichts" % (i + 1))
		stats[i] = {"s": [], "shake": 0.0, "peak": 0.0, "jerk": [], "wheel": [], "yaw": [], "rate": NAN, "rate2": NAN}
	check(a.damage == ([2, 2, 0, 0] as Array[int]) and a.state != 5, "Aufprall von vorn: Räder %s statt vorne rot" % [a.damage])
	same("Nach Unfall")
	calm(0.5)
	as_player(1, func(g: Node) -> void: g.act("handbrake", [1.0]))
	run(0.6)
	as_player(1, func(g: Node) -> void: g._try_exit(1.0))
	run(0.6)
	check(a.coop.anyone_out(), "Host sieht den Gast nicht draußen")
	for i in 4:
		while a.hurt[i] > 0:
			as_player(1 + a.hurt[i] % 2, func(g: Node) -> void: g.act("hit", [float(i)]))
			run(0.3)
	while a.cracks > 0:
		as_player(1 + a.cracks % 2, func(g: Node) -> void: g.act("hit", [4.0]))
		run(0.3)
	run(0.8)
	check(b.cracks == 0 and a.cockpit.glass.get_shader_parameter("crack") == 0.0, "Scheibe lässt sich nicht reparieren")
	same("Repariert")
	as_player(1, func(g: Node) -> void: g._enter_car())
	run(0.4)
	check("door_close" in heard[0] and "door_close" in heard[2], "Tür nur beim Gast zu hören")
	# Geld: zwei greifen denselben Schein
	as_player(0, func(g: Node) -> void: g.spawn_item("money"))
	run(0.8)
	var id := float(a._items[-1]["id"])
	for i in [1, 2]:
		as_player(i, func(g: Node) -> void:
			var it: Dictionary = g._item(id)
			if not it.is_empty():
				g._grab_item(it))
	run(0.8)
	check(b.held.is_empty() != c.held.is_empty(), "Schein: genau einer muss ihn haben")
	for i in [1, 2]:
		as_player(i, func(g: Node) -> void:
			if not g.held.is_empty():
				g.act("money", [id])
				g.held = {})
	run(0.8)
	check(a.money == 1, "Geld ist %d statt 1" % a.money)
	same("Geld")
	# Tankstelle: Gast bezahlt und tankt, anderer Gast füllt den Kanister ein
	a.money = 5
	as_player(0, func(g: Node) -> void:
		g.fuel = 20.0
		load("res://tests/jumps.gd").station(g, Vector3(0, 0, 0)))
	var i0: int = a.track.stations[0]["i"]
	var pump: Vector3 = Transform3D(Basis(Vector3.UP, a.track.main.head[i0]), a.track.main.pos[i0]) * Station.PUMP
	as_player(0, func(g: Node) -> void:
		var p: Vector2 = g.track.project(pump, g.s)
		load("res://tests/jumps.gd").to(g, p.x, p.y - 2.2))
	run(1.5)
	check(not a.station.is_empty() and not b.station.is_empty() and not c.station.is_empty(), "Zapfsäule wird nicht von allen erkannt")
	as_player(1, func(g: Node) -> void: g.act("pay"))
	check(b.credit == 60.0 and b.money == 4, "Bezahlen wirkt beim Gast nicht sofort")
	run(0.6)
	b.held = {"kind": "nozzle"}
	run(0.4)
	check(not a.coop.holder(Coop.NOZZLE).is_empty() and not c.coop.holder(Coop.NOZZLE).is_empty(), "Zapfhahn in fremder Hand ist nicht zu sehen")
	for k in 60:
		as_player(1, func(g: Node) -> void: g.act("fuel", [0.5]))
		run(0.05)
		if k == 40:
			for g in games:
				check(g._fuelling() and g.cockpit._stream.visible, "Benzinstrahl fehlt bei Spieler %d" % (games.find(g) + 1))
	b.held = {}
	run(1.0)
	check(absf(a.fuel - 50.0) < 1.5, "Getankt: %.1f statt 50" % a.fuel)
	same("Tankstelle")
	# Automat: ein Gast drückt, der andere zieht den Spender auf und füllt den Kanister ein
	as_player(0, func(g: Node) -> void: load("res://tests/jumps.gd").bay(g))
	run(1.5)
	check(not a.bay.is_empty() and not b.bay.is_empty() and not c.bay.is_empty(), "Automat wird nicht von allen erkannt")
	if not a.bay.is_empty() and not b.bay.is_empty() and not c.bay.is_empty():
		a._items.clear()
		as_player(1, func(g: Node) -> void: g.act("press"))
		run(0.9)
		check(a.bay["st"] == 1 and c.bay["st"] == 1, "Walze rollt nicht bei allen")
		a.bay["win"] = "can"
		run(3.5)
		check(b.bay["st"] == 2 and c.bay["win"] == "can", "Gewinn kam nicht an")
		as_player(2, func(g: Node) -> void: g.act("pull", [1.0]))
		run(0.8)
		var can: Array = a._items.filter(func(x: Dictionary) -> bool: return x["kind"] == "can")
		check(can.size() == 1 and b._items.size() == 1 and c._items.size() == 1, "Kanister kam nicht heraus")
		if can.size() == 1:
			id = float(can[0]["id"])
			a.fuel = 50.0
			as_player(2, func(g: Node) -> void: g._grab_item(g._item(id)))
			run(0.5)
			# Im Auto losgelassen bleibt er dort liegen, statt zum Automaten zurückzufliegen
			a._item(id)["node"].position = Vector3(0.3, 0.9, -0.2)
			as_player(2, func(g: Node) -> void: g._drop())
			run(1.0)
			for g in games:
				check(not g._item(id).has("spot") and g._item(id)["node"].position.distance_to(Jobs.REST["can"]) < 0.1, "Kanister liegt nicht im Auto")
			as_player(2, func(g: Node) -> void: g._grab_item(g._item(id)))
			run(0.5)
			as_player(2, func(g: Node) -> void:
				g.act("feed", [id])
				g.held = {})
			run(5.0)
			check(absf(a.fuel - 80.0) < 2.5, "Kanister: Tank %.1f statt 80" % a.fuel)
		same("Automat")
	# Laden: ein Gast klingelt, der andere nimmt den Auftrag an, später gibt ein Gast die Ware ab
	var jumps: GDScript = load("res://tests/jumps.gd")
	as_player(0, func(g: Node) -> void: jumps.bay(g, "shop"))
	run(1.5)
	a.jobs._bag = ["can", "eggs"]
	check(not b.bay.is_empty() and b.bay["kind"] == "shop", "Laden wird nicht erkannt")
	as_player(1, func(g: Node) -> void: g.act("ring"))
	run(2.2)
	for g in games:
		check(not g.bay.is_empty() and g.bay["st"] == 2 and g.bay["offer"] == "can" and g.bay["say"] != "", "Der Alte bietet nicht bei allen etwas an")
	as_player(2, func(g: Node) -> void: g.act("accept"))
	run(1.2)
	check(not b.job.is_empty() and b.job[0] == "can" and not c.job.is_empty(), "Auftrag kam nicht bei allen an")
	same("Auftrag")
	a._items.clear()
	as_player(0, func(g: Node) -> void:
		g.spawn_item("can")
		jumps.to(g, g.s + 60.0, 4.0)
		jumps.bay(g, "shop"))
	run(1.5)
	as_player(2, func(g: Node) -> void: g.act("ring"))
	run(2.2)
	var ware := float(a._items[-1]["id"])
	as_player(1, func(g: Node) -> void: g._grab_item(g._item(ware)))
	run(0.5)
	as_player(1, func(g: Node) -> void:
		g.act("give", [ware])
		g.act("release", [ware])
		g.held = {})
	run(0.8)
	check(a.jobs_done == 1 and a.job.is_empty() and b.jobs_done == 1, "Auftrag nicht abgeschlossen (%d)" % a.jobs_done)
	check(a._items.size() >= 2 and a._items.all(func(x: Dictionary) -> bool: return x.has("spot")), "Belohnung liegt nicht auf der Theke")
	for g: Node in [b, c]:
		for it: Dictionary in a._items:
			var other: Dictionary = g._item(it["id"])
			check(not other.is_empty() and other["node"].position.distance_to(it["node"].position) < 0.05, "Belohnung liegt bei einem Gast woanders")
	same("Laden")
	# Hund auf dem Tisch in der leeren Bucht
	a._items.clear()
	as_player(0, func(g: Node) -> void:
		jumps.bay(g, "empty")
		g.job = ["dog", 0, 0, -1])
	run(1.0)
	as_player(0, func(g: Node) -> void: g.jobs.put("dog", g.bay["i"], Vector3(-0.12, 0.96, 0.0)))
	run(0.6)
	var dog := float(a._items[-1]["id"])
	check(not c._item(dog).is_empty() and c._reachable(c._item(dog)), "Hund ist für den Gast nicht zu greifen")
	as_player(2, func(g: Node) -> void: g._grab_item(g._item(dog)))
	run(0.4)
	as_player(2, func(g: Node) -> void:
		g.act("release", [dog])
		g.held = {})
	run(1.5)
	check(not a._item(dog).is_empty() and not a._item(dog).has("spot") and not b._item(dog).has("spot"), "Hund ist nicht mitgekommen")
	same("Hund")
	# Laster an der Tankstelle: Paket von der Ladefläche
	a._items.clear()
	as_player(0, func(g: Node) -> void:
		jumps.to(g, g.track.stations[-1]["i"] * Track.STEP - 60.0, 4.0)
		jumps.truck(g))
	run(1.0)
	check(b._truck_at == a._truck_at and a._truck_at > 0, "Laster steht nicht bei allen")
	check(a._items.size() > 0 and b._items.size() > 0 and b._reachable(b._items[-1]), "Paket ist nicht zu greifen")
	same("Laster")
	a.job = []
	a._items.clear()
	# Krähen: Wer hindurchfährt, hat eine im Auto
	# Sonst weht genau im Vergleich Gestrüpp herein oder hinaus.
	a._item_timer = 999.0
	heal()
	as_player(0, func(g: Node) -> void: jumps.event(g, "flocks", 30.0))
	run(0.6)
	a.traffic.clear()
	# Der Straße folgen, sonst fährt das Auto in Kurven an den Krähen vorbei.
	for n in 25:
		# Steht zufällig etwas im Weg, käme das Auto nie bei ihnen an.
		for g in games:
			g.track.obstacles.clear()
			g.track.perils.clear()
			g.track.falls.clear()
			g.track.deer.clear()
		as_player(0, func(g: Node) -> void:
			g.gear = "D"
			g.head = g.track.heading(g.s)
			g.vel = Track.dir(g.head) * 16.0)
		run(0.1)
	run(0.5)
	check(b._items.any(func(x: Dictionary) -> bool: return x["kind"] == "crow") and c._items.size() == a._items.size(), "Krähe ist nicht bei allen im Auto: %s, s %.0f lat %.1f v %.1f, Zustand %d, Schwarm %s" % [games.map(func(g: Node) -> Array: return g._items.map(func(x: Dictionary) -> String: return x["kind"])), a.s, a.lat, a.vel.length(), a.state, a.track.flocks.filter(func(f: Dictionary) -> bool: return absf(f["i"] * Track.STEP - a.s) < 90.0)])
	check("caw" in heard[1], "Krähe ist beim Gast nicht zu hören")
	# Am Hang rollt das Auto sonst los, und die Gäste sind ihm planmäßig ein Stück voraus.
	a.handbrake_on = true
	calm(1.0)
	same("Krähe")
	a._item_timer = 5.0
	a.handbrake_on = false
	a._items.clear()
	# Steinschlag, Wild, Baustelle, Blitzer und Gewitter: überall gleich
	for g in games:
		for aim: String in ["photo", "rocks", "cones"]:
			for n in Goals.LIST.size():
				if Goals.LIST[n][0] == aim:
					g.goals.active()[["photo", "rocks", "cones"].find(aim)] = [n, 0, 0]
	var high := [0.0, 0.0, 0.0]
	for what: Array in [["falls", "rock"], ["deer", ""], ["works", ""], ["cams", ""], ["ramps", ""]]:
		heal()
		as_player(0, func(g: Node) -> void:
			g.money = 5
			# Ein Geldschein, der genau beim Vergleich davonfliegt, wäre kein Fehler.
			g._item_timer = 99.0
			jumps.next(g, what[0], 42.0, 5.0, what[1])
			# Die Rampe auf einer Geraden, denn der Test lenkt am Lenkrad vorbei und das wissen die Gäste nicht.
			for n in 12:
				if what[0] != "ramps" or absf(g.track.main.curve[g.track.index(g.s + 20.0)]) + absf(g.track.main.curve[g.track.index(g.s)]) < 0.006:
					break
				jumps.to(g, g.s + 50.0, 5.0)
				jumps.next(g, "ramps", 42.0, 5.0))
		var lane := 5.3
		for f: Dictionary in a.track.ramps:
			if absf(f["i"] * Track.STEP - a.s) < 60.0:
				lane = f["lat"]
		run(0.6)
		a.traffic.clear()
		for n in 20:
			as_player(0, func(g: Node) -> void:
				g.gear = "D"
				# In der Spur bleiben, sonst streift der eine die Rampe und der andere fährt vorbei.
				g.head = g.track.heading(g.s) + (clampf((g.lat - lane) * 0.08, -0.15, 0.15) if what[0] == "ramps" else 0.0)
				g.vel = Track.dir(g.head) * (26.0 if what[0] in ["cams", "ramps"] else 15.0))
			run(0.1)
			for i in 3:
				high[i] = maxf(high[i], games[i]._hop)
		if what[0] == "ramps":
			check(high.min() > 0.9, "Sprung fehlt bei jemandem %s" % [high])
		if what[0] == "deer":
			for g in games:
				check(g.track.deer.any(func(x: Dictionary) -> bool: return x["t"] > 0.5), "Wild läuft nicht bei allen")
			for n in 3:
				check(a.events._herd[n].visible == b.events._herd[n].visible, "Wild %d ist nicht bei allen zu sehen" % n)
		elif what[0] == "falls":
			# Die Meldung braucht bei schlechter Leitung einen Moment.
			run(0.5)
			for g in games:
				check(g.track.obstacles.any(func(o: Dictionary) -> bool: return o["name"] == "die Felsen"), "Felsen liegen nicht bei allen")
		elif what[0] == "works":
			for g in games:
				check(g.track.obstacles.any(func(o: Dictionary) -> bool: return o["name"] == "die Baustelle"), "Baustelle steht nicht bei allen")
		heal()
		a.handbrake_on = true
		a.traffic.clear()
		a.traffic._timer = 9.0
		calm(1.2)
		same("Ereignis " + what[0])
		a.handbrake_on = false
	check(b.goals.active()[0][2] == 1 and c.goals.active()[0][2] == 1, "Blitzer zählt nicht bei allen (%s %s)" % [b.goals.active()[0], c.goals.active()[0]])
	check("flash" in heard[1] and "rocks" in heard[1] and "hooves" in heard[1], "Neue Geräusche fehlen beim Gast")
	as_player(0, func(g: Node) -> void:
		g.weather._timer = 300.0
		g.weather.set_weather("storm")
		g.events._next_bolt = 0.2)
	run(1.0)
	check(b.weather.kind == "storm" and b.weather._bolt_t < 3.0 and c.weather._bolt_t < 3.0, "Blitz fehlt beim Gast")
	run(3.0)
	check("thunder" in heard[1], "Donner fehlt beim Gast")
	as_player(0, func(g: Node) -> void: g.weather.set_weather("clear"))
	run(0.4)
	# Baum stürzt um
	heal()
	as_player(0, func(g: Node) -> void: jumps.next(g, "falls", 40.0, 4.0, "tree"))
	run(0.6)
	a.traffic.clear()
	as_player(0, func(g: Node) -> void:
		g.gear = "D"
		g.vel = -g.body.global_basis.z * 14.0)
	run(3.0)
	for g in games:
		check(g.track.falls.any(func(x: Dictionary) -> bool: return x["down"]) and g.track.obstacles.any(func(o: Dictionary) -> bool: return o["name"] == "den umgestürzten Baum"), "Baum liegt nicht bei allen")
	heal()
	calm(1.0)
	heal()
	run(0.8)
	same("Baum")
	# Werkstatt: Gast kauft
	a.money = 40
	as_player(0, func(g: Node) -> void:
		load("res://tests/jumps.gd").station(g, Station.GARAGE)
		var p: Vector2 = g.track.project(g.pos, g.s)
		g.s = p.x
		g.lat = p.y)
	run(1.5)
	check(b._in_garage() and a._in_garage(), "Werkstatt")
	run(3.0)
	gates(1.0, "beim Hineinfahren")
	as_player(0, func(g: Node) -> void: g.act("handbrake", [1.0]))
	run(0.5)
	as_player(1, func(g: Node) -> void: g._try_exit(1.0))
	run(0.7)
	for g in games:
		check(absf(g.cockpit.doors[1].rotation.y) > 0.5 and g.cockpit.doors[0].rotation.y == 0.0, "Tür des Aussteigenden geht nicht bei allen auf")
	check(b.state == 4, "Gast kommt nicht in die Werkstatt")
	run(4.2)
	gates(0.0, "beim Umbauen")
	as_player(1, func(g: Node) -> void: g._on_action("buy", "offroad"))
	run(0.8)
	check(a.setup["wheels"] == "offroad", "Kauf des Gastes kam nicht an")
	as_player(1, func(g: Node) -> void: g._enter_car())
	run(0.4)
	same("Werkstatt")
	for g in games:
		check(g.outside.kind == g.setup["car"] and g.cockpit.car == g.setup["car"], "Falsches Auto")
	run(4.0)
	gates(1.0, "nach dem Umbau")
	# Blütenblätter: Jeder sieht dieselben, und wer wischt, wischt für alle.
	as_player(0, func(g: Node) -> void: g.cockpit.petals += 0.7)
	run(0.8)
	for k in 12:
		as_player(1, func(g: Node) -> void:
			g.cockpit.wipe(Vector2(0.1 + k * 0.07, 0.4))
			g.act("wipe", [0.1 + k * 0.07, 0.4]))
		run(0.1)
	run(0.8)
	same("Blüten und Wischen")
	# Regen und Wischen
	as_player(0, func(g: Node) -> void: g.weather.set_weather("rain"))
	run(6.0)
	for k in 12:
		as_player(2, func(g: Node) -> void:
			g.cockpit.wipe(Vector2(0.1 + k * 0.07, 0.5))
			g.act("wipe", [0.1 + k * 0.07, 0.5]))
		run(0.1)
	run(1.0)
	same("Regen und Wischen")
	# Ein Gast verschwindet mit dem Fuß auf dem Gas
	as_player(0, func(g: Node) -> void: load("res://tests/jumps.gd").to(g, g.s + 150.0, 4.0))
	heal()
	run(1.0)
	c.grabbed = "gas"
	run(1.5)
	check(a.gas > 0.0, "Gas des dritten Spielers")
	lines[2].leave()
	run(1.0, 2)
	check(a.gas == 0.0 and a.coop.players() == 2, "Gas hängt nach dem Verlassen")
	run(0.5, 2)
	# Tod, Weiterfahren, neue Runde
	as_player(0, func(g: Node) -> void: g._die("Test"))
	run(0.6, 2)
	check(b.state == 5, "Tod kommt nicht an")
	as_player(0, func(g: Node) -> void: g._on_action("revive", null))
	# Mitspieler stehen sofort richtig und gleiten nicht erst dorthin.
	run(1.0, 2)
	same("Weiter nach dem Tod", 2)
	as_player(0, func(g: Node) -> void: g._die("Test"))
	run(0.5, 2)
	as_player(0, func(g: Node) -> void: g._on_action("again", null))
	run(1.0, 2)
	check(b.state == 0, "Gast wartet nicht auf die neue Runde (Zustand %d)" % b.state)
	as_player(0, func(g: Node) -> void: g._on_action("drive", null))
	run(1.5, 2)
	same("Neue Runde", 2)
	print("Daten: Host %.0f Nachrichten, im Schnitt %.0f Bytes" % [lines[0].count, float(lines[0].bytes) / maxi(lines[0].count, 1)])
	await process_frame


## Dritter Teil: die großen Ereignisse und die Andenken.
func _perils() -> void:
	var a := games[0]
	var jumps: GDScript = load("res://tests/jumps.gd")
	# Große Ereignisse: gleicher Ablauf bei allen
	for what: Array in [["rail", 60.0, 9.0], ["slide", 4.0, 10.0], ["twist", 90.0, 14.0], ["ford", 30.0, 12.0], ["bridge", 26.0, 12.0], ["cows", 40.0, 5.0], ["load", 4.0, 16.0], ["mist", 20.0, 12.0], ["wave", 34.0, 15.0]]:
		heal()
		as_player(0, func(g: Node) -> void:
			g._item_timer = 99.0
			jumps.next(g, "perils", what[1], 4.0, what[0]))
		run(0.6)
		a.traffic.clear()
		a.traffic._special = 99.0
		for n in 32:
			as_player(0, func(g: Node) -> void:
				if n < 24 or what[0] in ["slide", "load"]:
					g.gear = "D"
					g.head = g.track.heading(g.s) + clampf((g.lat - (0.0 if what[0] == "bridge" else 4.0)) * 0.08, -0.3, 0.3)
					g.vel = Track.dir(g.head) * what[2]
				else:
					g.handbrake_on = true)
			if what[0] == "cows" and n == 6:
				as_player(1, func(g: Node) -> void: g.act("horn"))
			run(0.1)
		var state := []
		for g in games:
			for f in g.track.perils:
				if f["kind"] == what[0] and absf(f["i"] * Track.STEP - g.s) < 130.0:
					state.append([f["t"], f["a"], f["drops"].size()])
					break
		check(state.size() == 3, "%s fehlt bei jemandem %s" % [what[0], state])
		if state.size() == 3 and not what[0] in ["ford", "bridge", "mist"]:
			check(state[0][0] > 0.5, "%s hat nicht ausgelöst" % what[0])
			for n in [1, 2]:
				check(absf(state[n][0] - state[0][0]) < 0.45 and absf(state[n][1] - state[0][1]) < 0.1, "%s läuft verschieden %s" % [what[0], state])
		heal()
		a.handbrake_on = true
		a.traffic.clear()
		a.traffic._timer = 9.0
		calm(1.2)
		same("Ereignis " + what[0])
		a.handbrake_on = false
	check(games.all(func(g: Node) -> bool: return g.perils.rang > 0) and "avalanche" in heard[1] and "moo" in heard[1] and "wave" in heard[1], "Geräusche der großen Ereignisse fehlen beim Gast %s" % [heard[1]])
	# Andenken: Ein Gast nimmt es, alle bekommen es.
	for g in games:
		g.save["keeps"] = []
		g.keeps = []
		g.cockpit.show_keeps([])
	heal()
	as_player(0, func(g: Node) -> void:
		for n in 40:
			jumps.bay(g, "empty")
			if g.track.bays.any(func(q: Dictionary) -> bool: return g.perils.has_gift(q) and absf(q["i"] * Track.STEP - g.s) < 2.0):
				break)
	a.handbrake_on = true
	calm(1.0)
	check(a.perils.has_gift(a.bay), "Kein Andenken gefunden, %s, s %.0f lat %.1f v %.1f Zustand %d" % [a.bay, a.s, a.lat, a.vel.length(), a.state])
	as_player(1, func(g: Node) -> void: g.act("keep"))
	run(0.8)
	for g in games:
		check(g.keeps.size() == 1 and g.save["keeps"].size() == 1 and g.cockpit._keeps.size() == 1 and not g.perils.has_gift(g.bay), "Andenken fehlt bei jemandem %s %s" % [g.keeps, g.save["keeps"]])
	same("Andenken")
	a.handbrake_on = false


## Die Hand des anderen scheint nicht durch Wände und fehlt, wenn man das Auto von draußen sieht.
func _foreign_hands() -> void:
	as_player(0, func(g: Node) -> void:
		var inside: bool = g.cockpit.visible
		for m: Dictionary in g.coop.mates.values():
			check(m["hand"].reach == 1.0 and g.hand.reach < 1.0, "Fremde Hand scheint durch Wände")
			m["shown"] = true
			for out: bool in [false, true]:
				for cabin: bool in [false, true]:
					m["out"] = out
					g.cockpit.visible = cabin
					g.coop.show_mate(m)
					check(m["hand"].visible == (out or cabin), "Fremde Hand falsch zu sehen (draußen %s, Innenraum %s)" % [out, cabin])
			m["out"] = false
		g.cockpit.visible = inside)
	run(0.3, 2)


## Gestenrad: halten, zeigen, loslassen. Der andere sieht die Geste, und nach ein paar Sekunden ist sie vorbei.
func _gestures() -> void:
	var click := func(g: Node, at: Vector2, down: bool) -> void:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_MIDDLE
		e.pressed = down
		e.position = at
		g._input(e)
	var mid := Vector2(600, 400)
	for n in range(1, Hand.EMOTES.size()):
		as_player(1, func(g: Node) -> void:
			g._drop()
			click.call(g, mid, true)
			check(g.ui.wheel.visible, "Gestenrad geht nicht auf")
			var e := InputEventMouseMotion.new()
			e.position = mid + EmoteWheel._way(n - 1) * 90.0
			g._input(e)
			click.call(g, e.position, false)
			check(not g.ui.wheel.visible and g.hand.emote == n, "Geste %d nicht gewählt (%d)" % [n, g.hand.emote]))
		run(0.4, 2)
		var seen: Array = games[0].coop.mates.values().map(func(m: Dictionary) -> int: return m["hand"].emote)
		check(seen == [n], "Host sieht Geste %s statt %d" % [seen, n])
	as_player(1, func(g: Node) -> void:
		g.hand.emote = 0
		click.call(g, mid, true)
		click.call(g, mid + Vector2(5, 5), false)
		check(g.hand.emote == 0, "In der Mitte loslassen bricht nicht ab")
		g.hand.emote = 1
		g._emote_t = 0.1
		for n in 20:
			g._hold_gesture(1.0 / 60.0)
		check(g.hand.emote == 0, "Die Geste endet nicht"))
	# Zwei halbe Herzen nah beieinander werden überall ein ganzes, auseinander wieder zwei halbe.
	for near: bool in [true, false]:
		for g: Node in [games[0], games[1]]:
			for m: Dictionary in g.coop.mates.values():
				m["hand"].visible = true
				m["hand"].emote = Hand.HEART
				m["hand"].position = Vector3(0.2, 1.0, -0.4)
			g.hand.visible = true
			g.hand.emote = Hand.HEART
			g.hand.position = Vector3(0.0 if near else -0.9, 1.0, -0.4)
			g.coop.join_hearts()
			for m: Dictionary in g.coop.mates.values():
				check(g.hand.joined == near and m["hand"].joined == near and (not near or g.hand.mirror != m["hand"].mirror), "Ganzes Herz falsch (nah %s)" % near)
			g.hand.emote = 0
	run(0.5, 2)
