extends SceneTree
## Prüft Ereignisse, Teile, Ziele und die Aufträge Eis und Passbild ohne Fenster.
## Aufruf: godot --headless --path . -s tests/events_test.gd -- <seed>
const DT := 1.0 / 60.0
var g: Node
var bad := 0
var jumps: GDScript


func _initialize() -> void:
	seed(int(OS.get_cmdline_user_args()[0]) if OS.get_cmdline_user_args().size() > 0 else 1)
	_run.call_deferred()


func check(ok: bool, text: String) -> void:
	print("ok    " if ok else "FEHLT ", text)
	bad += 0 if ok else 1


func run(sec: float) -> void:
	for n in int(sec / DT):
		g._process(DT)


func go(v: float) -> void:
	g.handbrake_on = false
	g.engine_on = true
	g.fuel = 100.0
	g.damage.assign([0, 0, 0, 0])
	g.hurt.assign([0, 0, 0, 0])
	g.cracks = 0
	g.steer = 0.0
	g.swing = 0.0
	g.head = g.track.heading(g.s)
	g.vel = Track.dir(g.head) * v


func goal(id: String) -> Array:
	for i in Goals.LIST.size():
		if Goals.LIST[i][0] == id:
			g.save["goals"]["open"][0] = [i, 0, 0]
	return g.save["goals"]["open"][0]


func shop() -> void:
	g.grabbed = ""
	jumps.bay(g, "shop")
	g.vel = Vector3.ZERO
	run(0.5)
	g.act("ring")
	run(1.6)


func quiet() -> void:
	g.traffic.clear()
	g.traffic._timer = 999.0
	g.traffic._special = 999.0
	g._item_timer = 999.0
	g.weather._timer = 999.0


## Zum nächsten großen Ereignis dieser Art, dist Meter davor.
func big(kind: String, dist: float, lat := 4.0) -> Dictionary:
	quiet()
	g.grabbed = ""
	g.weather.set_weather("clear")
	jumps.next(g, "perils", dist, lat, kind)
	for p in g.track.perils:
		if p["kind"] == kind and p["i"] * Track.STEP > g.s:
			return p
	return {"i": 0, "kind": kind, "t": 0.0, "a": 0.0, "len": 0, "seed": 0, "side": 1.0, "drops": []}


## Mit festem Tempo auf einer Spur fahren.
func hold(v: float, sec: float, lat := 4.0) -> void:
	for n in int(sec / DT):
		g.head = g.track.heading(g.s) + clampf((g.lat - lat) * 0.08, -0.3, 0.3)
		g.vel = Track.dir(g.head) * v
		g._process(DT)


func _big() -> void:
	# Bahnübergang: warten, knapp davor durch, getroffen werden
	var p := big("rail", 60.0)
	go(15.0)
	run(0.2)
	check(p["t"] > 0.0, "Zug löst aus")
	hold(12.0, 3.2)
	g.vel = Vector3.ZERO
	var car: Dictionary = g.traffic.spawn("normal", g.s - 25.0, 6.2, 12.0, 1)
	run(4.2)
	check(Perils.gate(p["t"]) > 0.99 and car["v"] < 0.5 and car["s"] < p["i"] * Track.STEP - 5.0, "Schranke zu, Verkehr wartet (%.1f, %.1f m/s, %.0f m davor)" % [Perils.gate(p["t"]), car["v"], p["i"] * Track.STEP - car["s"]])
	run(11.0)
	check(Perils.gate(p["t"]) < 0.01 and g.state == 2, "Schranke wieder offen (Zustand %d, %s)" % [g.state, g.death_text])
	quiet()
	g.money = 0
	var a := goal("train")
	p = big("rail", 70.0)
	go(18.0)
	hold(18.0, 5.0)
	check(a[2] == 1 and g.money == 2, "Knapp vor dem Zug durch (%d, $%d)" % [a[2], g.money])
	p = big("rail", 60.0)
	go(15.0)
	hold(15.0, 4.0)
	g.vel = Vector3.ZERO
	run(6.0)
	check(g.state == 5, "Auf den Schienen erwischt einen der Zug (%s)" % g.death_text)
	g.save["tickets"] = 50
	g._revive()
	# Lawine: davonfahren und eingeholt werden
	a = goal("slide")
	p = big("slide", 5.0)
	go(24.0)
	hold(24.0, 21.0)
	check(p["t"] > 0.0 and p["a"] == 0.0 and a[2] == 1, "Der Lawine davongefahren (t %.1f a %.1f Vorsprung %.0f)" % [p["t"], p["a"], g.s - Perils.snow_front(p, p["t"])])
	p = big("slide", 5.0)
	go(10.0)
	g.cockpit.totals.x = 0.0
	hold(10.0, 9.0)
	check(p["a"] > 0.0 and g.cockpit.totals.x > 0.5, "Lawine holt ein")
	# Windhose
	p = big("twist", 100.0)
	go(18.0)
	var far := 0.0
	for n in 500:
		g._process(DT)
		far = maxf(far, absf(g.lat - 4.0))
		if g.s > p["i"] * Track.STEP - 4.0:
			g.vel = Vector3.ZERO
	check(p["t"] > 0.0 and far > 0.3, "Windhose zerrt am Auto (%.1f m)" % far)
	# Bach: zu langsam, passend, zu schnell
	p = big("ford", 14.0)
	go(9.0)
	hold(9.0, 1.4)
	hold(1.0, 2.0)
	check(not g.engine_on and p["a"] == 1.0, "Im Bach säuft der Motor ab")
	var drift := []
	for v: float in [11.0, 28.0]:
		p = big("ford", 20.0)
		go(v)
		var worst := 0.0
		for n in int(34.0 / v / DT):
			g._process(DT)
			worst = maxf(worst, absf(g.swing))
		drift.append(worst)
	check(g.engine_on and drift[1] > drift[0] + 0.05, "Zu schnell rutscht es im Bach (%.2f, %.2f)" % drift)
	# Holzbrücke: schmal, Gegenverkehr wartet
	a = goal("bridge")
	p = big("bridge", 70.0)
	var end: float = (p["i"] + p["len"]) * Track.STEP
	car = g.traffic.spawn("normal", end + 90.0, -2.1, 14.0, -1)
	go(12.0)
	for n in 15:
		hold(12.0, 0.5, 0.0)
		if OS.has_environment("LAUT"):
			print("  Brücke: Auto %.0f vor dem Ende, wir %.0f, v %.1f %s" % [car["s"] - end, g.s - end, car["v"], car["kind"]])
	check(car["v"] < 1.0 and car["s"] > end + 8.0, "Gegenverkehr wartet vor der Brücke (%.0f m)" % (car["s"] - end))
	check(g.track.edges(g.track.main, g.track.index(g.s)).y < 3.6 and g.track._height(g.track.main, g.track.index(g.s), 1.0, 12.0) < -20.0, "Brücke ist schmal, daneben geht es hinunter")
	hold(12.0, 5.0, 0.0)
	check(a[2] == 1 and g.damage.max() == 0, "Brücke heil überquert")
	# Kühe
	a = goal("cows")
	p = big("cows", 30.0)
	run(4.0)
	check(p["t"] == 0.0 and g.perils.solids().size() >= 5, "Kühe bleiben ohne Hupe stehen (%d)" % g.perils.solids().size())
	g.act("horn")
	run(9.0)
	check(p["t"] > 8.0 and g.perils.solids().is_empty() and a[2] == 1, "Hupe vertreibt die Kühe")
	# Verlorene Ladung
	var kinds := {}
	for n in 12:
		p = big("load", 5.0)
		go(17.0)
		hold(17.0, 11.0, -4.0)
		kinds[int(p["seed"]) % 2] = p["drops"].size()
	check(kinds.size() == 2 and kinds.values().min() == 6, "Fässer und Ballen fallen herunter %s" % kinds)
	# Nebelbank
	p = big("mist", 1.0)
	g.track.update(g.s, true)
	run(0.2)
	var before: float = g.weather.env.fog_density
	jumps.to(g, (p["i"] + 16) * Track.STEP, 4.0)
	run(0.2)
	check(g.weather.env.fog_density > before + 0.05, "Nebelbank ist dicht")
	check(g.track.obstacles.any(func(o: Dictionary) -> bool: return o["name"] == "den Pannenwagen"), "Pannenwagen steht im Nebel")
	# Riesenwelle
	p = big("wave", 34.0)
	go(16.0)
	g.cockpit.totals.z = 0.0
	hold(16.0, 3.0)
	check(p["a"] == 1.0 and g.cockpit.totals.z > 0.5 and g.damage.max() == 0, "Welle macht nass, aber nichts kaputt")
	# Andenken
	g.save["keeps"] = []
	g.keeps = []
	a = goal("keep")
	for n in 40:
		jumps.bay(g, "empty")
		run(0.05)
		if g.perils.has_gift(g.bay):
			break
	check(g.perils.has_gift(g.bay), "Andenken liegt in einer Parkbucht")
	g.vel = Vector3.ZERO
	g.act("keep")
	check(g.keeps.size() == 1 and g.save["keeps"] == g.keeps and a[2] == 1 and g.cockpit._keeps.size() == 1, "Andenken steht auf dem Armaturenbrett")
	g.act("keep")
	check(g.keeps.size() == 1, "Andenken gibt es nur einmal je Bucht")


func _run() -> void:
	jumps = load("res://tests/jumps.gd")
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	while g._warming:
		await process_frame
	g.set_process(false)
	g._on_action("daily", null)
	check(g.daily and g.run_seed == g.day_seed(), "Strecke des Tages hat den Tageswert")
	g._on_action("drive", null)
	quiet()
	# Baustelle: Sperre, Kegel, Verkehr weicht aus
	jumps.next(g, "works", 60.0, 7.5)
	run(0.1)
	check(g.events._sites.size() == 1 and g.track.obstacles.any(func(o: Dictionary) -> bool: return o["name"] == "die Baustelle"), "Baustelle steht")
	var car: Dictionary = g.traffic.spawn("normal", g.s - 25.0, 6.2, 14.0, 1)
	run(4.5)
	check(car["lat"] < 3.0, "Verkehr wechselt vor der Baustelle die Spur (%.1f)" % car["lat"])
	quiet()
	var a := goal("cones")
	jumps.next(g, "works", 22.0, 6.4)
	go(20.0)
	run(1.6)
	check(a[2] >= 1, "Kegel zählen (%d)" % a[2])
	check(g.damage.max() > 0, "Wer in die Baustelle fährt, hat einen Schaden")
	# Blitzer
	a = goal("photo")
	g.money = 5
	jumps.next(g, "cams", 40.0, 5.0)
	go(27.0)
	run(2.0)
	check(a[2] == 1 and g.money < 5, "Blitzer kostet Geld (%d)" % g.money)
	g.money = 5
	jumps.next(g, "cams", 30.0, 5.0)
	go(16.0)
	run(2.5)
	check(g.money == 5, "Langsam wird nicht geblitzt")
	# Wild: getroffen und vorbeigelassen
	var hit := false
	for n in 9:
		if hit:
			break
		jumps.next(g, "deer", 45.0, 3.4)
		go(23.0)
		run(3.2)
		hit = hit or g.damage.max() > 0
	check(hit, "Ungebremst trifft man das Wild")
	a = goal("wild")
	for n in 3:
		jumps.next(g, "deer", 45.0, 5.0)
		go(23.0)
		run(0.3)
		g.vel = Vector3.ZERO
		run(6.0)
		go(14.0)
		run(5.0)
	check(a[2] >= 1, "Ausgewichen zählt (%d)" % a[2])
	# Steinschlag
	jumps.next(g, "falls", 48.0, 5.0, "rock")
	go(20.0)
	run(0.3)
	g.vel = Vector3.ZERO
	run(2.0)
	check(g.track.obstacles.any(func(o: Dictionary) -> bool: return o["name"] == "die Felsen"), "Felsen versperren die Fahrbahn")
	check(g.track.falls.any(func(f: Dictionary) -> bool: return f["kind"] == "rock" and f["down"]), "Steinschlag ist heruntergekommen")
	# Knapp vorbei
	a = goal("near")
	jumps.to(g, g.s + 200.0, 6.0)
	while g.track.perils.any(func(q: Dictionary) -> bool: return absf(q["i"] * Track.STEP - g.s - 250.0) < 550.0):
		jumps.to(g, g.s + 100.0, 6.0)
	quiet()
	g.money = 0
	for n in 12:
		if g.money == 1:
			break
		quiet()
		go(20.0)
		jumps.to(g, g.s + 30.0, 4.0)
		go(20.0)
		var o: Dictionary = g.traffic.spawn("normal", g.s + 60.0, 4.0 - g._half().x - Cars.TYPES["hatch"]["half"].x - 0.55, 14.0, -1, "hatch")
		o["goal"] = o["lat"]
		for i in 150:
			g.head = g.track.heading(g.s)
			g.vel = Track.dir(g.head) * 20.0
			g._process(DT)
	check(a[2] >= 3 and g.money == 1, "Dreimal knapp vorbei bringt einen Dollar (%d, $%d)" % [a[2], g.money])
	# Rampe
	a = goal("jump")
	quiet()
	g.money = 0
	jumps.next(g, "ramps", 30.0, 5.6)
	var top := 0.0
	for i in 260:
		g.head = g.track.heading(g.s)
		g.vel = Track.dir(g.head) * 26.0
		g._process(DT)
		top = maxf(top, g._hop)
	check(a[2] == 1 and top > 1.6 and g._hop == 0.0 and g.money == 1, "Rampe: %.1f m hoch, $%d" % [top, g.money])
	# Teile
	quiet()
	var use := func() -> float:
		go(20.0)
		var before: float = g.fuel
		run(2.0)
		return before - g.fuel
	jumps.to(g, g.s + 100.0, 4.0)
	var thirst: float = use.call()
	g.setup["tank"] = "tank"
	var less: float = use.call()
	check(less < thirst * 0.8, "Zusatztank spart (%.2f statt %.2f)" % [less, thirst])
	go(0.0)
	g._crash(8.5, "Test")
	var without: int = g.damage.max()
	go(0.0)
	g.setup["plow"] = "ram"
	g._crash(8.5, "Test")
	check(without > 0 and g.damage.max() == 0, "Kuhfänger fängt den Aufprall ab")
	var wrong: Dictionary = g.traffic.spawn("wrong", g.s + 80.0, 6.2, 17.0, -1)
	g.setup["horn"] = "airhorn"
	g.act("horn")
	check(wrong["goal"] < 0.0, "Zughupe vertreibt den Geisterfahrer")
	# Wetter
	for kind: String in ["storm", "dust"]:
		quiet()
		a = goal(kind)
		g.weather.set_weather(kind)
		jumps.to(g, g.s + 150.0, 4.0)
		var x := 0.0
		for n in 8:
			go(20.0)
			run(1.0)
			x += absf(g.lat - 4.0)
		check(a[2] > 60, "%s: %d m gezählt, Drift %.2f" % [kind, a[2], x])
	check(g.cockpit.totals.y > 0.05, "Sandsturm verschmutzt die Scheibe")
	g.weather.set_weather("clear")
	# Eis: rechtzeitig, dann zu spät
	for late in [false, true]:
		quiet()
		g._items.clear()
		shop()
		g.job = []
		g.bay["offer"] = "ice"
		g.act("accept")
		run(0.2)
		var ice: Dictionary = g._items.filter(func(it: Dictionary) -> bool: return it["kind"] == "ice")[0]
		g._grab_item(ice)
		g.act("release", [float(ice["id"])])
		g.held = {}
		run(0.8)
		jumps.to(g, g.s + 60.0, 4.0)
		if late:
			g.jobs._melt = 0.5
			run(1.0)
			check(not g.jobs.has("ice") and g.job[2] == 2, "Eis schmilzt")
			shop()
			check("suppe" in g.bay["say"], "Der Alte schimpft über die Suppe")
		else:
			var done: int = g.jobs_done
			shop()
			g._grab_item(ice)
			g.act("give", [float(ice["id"])])
			g.held = {}
			check(g.jobs_done == done + 1, "Eis abgegeben")
	# Passbild
	g._items.clear()
	g.job = ["photo", 0, 0, -1]
	jumps.next(g, "cams", 40.0, 5.0)
	go(27.0)
	run(1.7)
	var pic: Array = g._items.filter(func(it: Dictionary) -> bool: return it["kind"] == "photo")
	check(pic.size() == 1, "Foto fliegt herein")
	if pic.size() == 1:
		g._grab_item(pic[0])
		g.act("release", [float(pic[0]["id"])])
		g.held = {}
		run(5.0)
		check(g.jobs.has("photo"), "Foto bleibt im Auto")
		shop()
		var done: int = g.jobs_done
		g._grab_item(pic[0])
		g.act("give", [float(pic[0]["id"])])
		g.held = {}
		check(g.jobs_done == done + 1, "Foto abgegeben")
	_big()
	# Ziel geschafft: Tickets und ein neues Ziel
	var t: int = g.save["tickets"]
	goal("freddy")
	g.tally("freddy")
	check(g.save["tickets"] == t + 4 and g.save["goals"]["open"].size() == 3, "Ziel bringt Tickets")
	print("EREIGNISSE OK" if bad == 0 else "EREIGNISSE FEHLER %d" % bad)
	quit(0 if bad == 0 else 1)
