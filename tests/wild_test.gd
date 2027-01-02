extends SceneTree
## Prüft die offenen Gebiete: Gelände, Ränder, Kisten und jeden Auftrag bis zur Belohnung.
## Aufruf: godot --headless --path . -s tests/wild_test.gd -- <seed>
const DT := 1.0 / 60.0
const Jumps := preload("res://tests/jumps.gd")
var g: Node
var w: Wild
var bad := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, text: String) -> void:
	print("ok    " if ok else "FEHLT ", text)
	bad += 0 if ok else 1


func quiet() -> void:
	g.traffic.clear()
	g.traffic._timer = 999.0
	g.traffic._special = 999.0
	g._item_timer = 999.0
	g.weather._timer = 999.0


func tick(n := 1) -> void:
	for k in n:
		quiet()
		g._simulate(DT)
		w.update(DT)


## Auto an diese Stelle des Gebiets setzen.
func put(at: Vector2, v := 0.0, turn := 0.0) -> void:
	Jumps.to(g, int(w.now["i"]) * Track.STEP + at.x, at.y)
	g.head += turn
	g.vel = Track.dir(g.head) * v
	g.handbrake_on = v == 0.0


func visit(task: String) -> void:
	# Manche Aufträge sind selten. Kommt auf dieser Strecke keiner, auf einer anderen suchen.
	for n in 4:
		Jumps.wild(g, task)
		var f: Dictionary = g.track.peril("open", g.s, 30.0, 0.0)
		if not f.is_empty() and (task == "" or f["task"] == task):
			break
		g._new_run(g.run_seed + 1000)
	w.reset()
	g.state = 2
	g.engine_on = true
	g.fuel = 100.0
	g.handbrake_on = true
	tick(30)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var luck := int(args[0]) if args.size() else 1
	seed(luck)
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	while g._warming:
		await process_frame
	g.set_process(false)
	g._on_action("start", null)
	g._on_action("drive", null)
	g._new_run(luck)
	w = g.wild
	var t: Track = g.track
	# Gelände
	visit("")
	var i: int = w.now["i"]
	var land := Land.of(g.track.perils.filter(func(f: Dictionary) -> bool: return f["kind"] == "open" and f["i"] == i)[0])
	var sd := land.side
	var high := -INF
	var deep := INF
	var steep := 0.0
	var cut := INF
	var off := 0.0
	for k in range(1, 79):
		for l in range(10, 136, 4):
			var s := (i + k) * Track.STEP
			var y := t.ground(s, l * sd)
			high = maxf(high, y)
			deep = minf(deep, y)
			steep = maxf(steep, maxf(absf(t.ground(s, (l + 2.0) * sd) - t.ground(s, (l - 2.0) * sd)), absf(t.ground(s + 2.0, l * sd) - t.ground(s - 2.0, l * sd))) / 4.0)
			off = maxf(off, absf(t.ground(s, -l * sd)))
		cut = minf(cut, t._free_space(t.main, i + k, sd, Track.EDGE))
	print("      %s, %.1f bis %.1f m, steilste Stelle %.2f, freier Platz %.0f m" % [Land.FORMS[land.form], deep, high, steep, cut])
	check(high - deep > 9.0 and high < 24.0 and deep > -22.0, "eigene Höhen und Tiefen")
	check(steep < 0.95, "nirgends zu steil")
	check(off == 0.0, "gegenüber bleibt die Leitplanke")
	check(cut > Track.OPEN_WIDE - Track.EDGE, "Gelände ist überall gezeichnet")
	check(absf(w._plan["giver"].y) > 55.0, "der Auftrag wartet abseits der Straße (%.0f m)" % absf(w._plan["giver"].y))
	# Über beide Zufahrten kommt man ohne Anstoßen hinein.
	for n in 2:
		var line := land.paths[0] if n == 0 else land.paths[0].duplicate()
		if n == 1:
			line.reverse()
		put(line[0] * Vector2(1, sd), 0.1)
		g.damage.fill(0)
		g.hurt.fill(0)
		var aim := 1
		for k in 2400:
			var at: Vector2 = Vector2(w.here().x, w.here().y * sd)
			while aim < line.size() - 1 and at.distance_to(line[aim]) < 5.0:
				aim += 1
			if aim >= line.size() / 3:
				break
			var to: Vector2 = line[aim] - at
			g.head = t.heading(g.s) - atan2(to.y * sd, to.x)
			g.vel = Track.dir(g.head) * 7.0
			tick()
		check(aim >= line.size() / 3 and g.hurt.all(func(x: float) -> bool: return x == 0.0), "Zufahrt %d führt frei hinein (%s)" % [n + 1, w.here()])
	var plan: Dictionary = w._plan
	check(plan["props"].size() > 20, "Bäume und Felsen: %d" % plan["props"].size())
	# Querfeldein bis an den Rand und ans Ende
	put(Vector2(land.gates[0].x + 6.0, 12.0 * sd), 12.0, -1.2 * sd)
	var far := 0.0
	for k in 500:
		g.grabbed = "gas"
		tick()
		far = maxf(far, absf(g.lat))
	check(g.state == 2 and far < Track.OPEN_WIDE, "am Rand ist Schluss (%.1f m)" % far)
	g.damage.fill(0)
	g.hurt.fill(0)
	put(Vector2(Wild.LONG - 30.0, 100.0 * sd), 14.0)
	var jump := 0.0
	for k in 260:
		g.grabbed = "gas"
		g._mercy = 1.0
		var was: float = g.s
		tick()
		jump = maxf(jump, absf(g.s - was))
	check(g.s <= (i + Track.OPEN_LEN) * Track.STEP + 0.2 and jump < 1.0, "das Ende hält das Auto auf (%.1f m, Sprung %.2f)" % [g.s - (i + Track.OPEN_LEN) * Track.STEP, jump])
	g.grabbed = ""
	# Kisten
	w.now["box"].clear()
	var cash: int = g.money
	for n in 3:
		put(plan["crates"][n])
		tick(2)
	check(w.now["box"].size() == 3 and g.money == cash + 4 and g._items.any(func(x: Dictionary) -> bool: return x["kind"] == "can"), "drei Kisten: Kanister und $4")
	# Aufträge
	for task: String in Wild.TASKS:
		visit(task)
		if w._plan.is_empty() or w._plan["task"] != task:
			check(false, task + " gefunden")
			continue
		# Kisten am Weg zählen hier nicht mit
		w.now["box"] = [0, 1, 2]
		cash = g.money
		put(w._plan["giver"] - Vector2(0, 7.0) * signf(w._plan["giver"].y))
		tick(20)
		check(w._said and w.now["st"] == 0, task + ": spricht einen an")
		g._horn()
		check(w.now["st"] == 1, task + ": Hupen nimmt an")
		plan = w._plan
		var time := 0.0
		match task:
			"fawns", "digs":
				for goal: Vector2 in plan["goals"]:
					put(goal + Vector2(-3.0, 0))
					tick(90)
				check(w.now["got"].size() == plan["goals"].size(), task + ": alles eingesammelt")
				check(w._trunk.get_child_count() >= plan["goals"].size(), task + ": liegt hinten im Auto")
				put(w._plan["giver"] - Vector2(0, 7.0) * signf(w._plan["giver"].y))
				tick(30)
			"photo":
				put(Vector2(w.now["pets"][0][0] - 25.0, w.now["pets"][0][1]), 12.0)
				g.handbrake_on = false
				tick(3)
				check(int(w.now.get("hop", 0)) == 1, "photo: Rasen verscheucht ihn")
				for n in 3:
					put(Vector2(4.0, 2.0))
					for k in 40:
						if w.now["pets"][0][3] == 0.0 and k > 0:
							break
						tick(60)
					put(Vector2(w.now["pets"][0][0], w.now["pets"][0][1]) + Vector2(-15.0, 0))
					tick(60)
			"hunt":
				g._present(DT)
				check(w._gun.visible and w.now["gun"] == "", "hunt: Gewehr lehnt im Auto")
				# Im Innenraum gemessen: weit genug rechts der Handbremse, weit genug links vom Geldstapel in der Bildecke.
				var grip: Vector3 = g.body.to_local(w.gun_at())
				check(grip.x > Cockpit.BRAKE_POS.x + 0.15 and grip.x < 0.45, "hunt: Gewehr liegt frei zwischen Handbremse und Geld (%.2f)" % grip.x)
				g.aiming = true
				g.act("gun", [1.0])
				check(w.now["gun"] == "host", "hunt: Gewehr genommen")
				for n in 3:
					put(Vector2(w.now["pets"][n][0], w.now["pets"][n][1]) + Vector2(0, -30.0 if absf(w.now["pets"][n][1]) * signf(w.now["pets"][n][1]) > 0.0 else 30.0))
					for k in 30:
						g._present(DT)
					var pet: Node3D = w._things["pets"][n]
					var eye: Vector3 = g.pos + Vector3.UP * 1.3
					var dir := (pet.global_position + Vector3.UP * 0.45 - eye).normalized()
					check(w.aimed(eye, dir) == n and w.aimed(eye, dir.rotated(Vector3.UP, 0.2)) != n, "hunt: Zielen trifft Schwein %d" % n)
					g.act("shot", [float(n)])
					put(Vector2(w.now["pets"][n][0], w.now["pets"][n][1]) + Vector2(-4.0, 0))
					tick(60)
				check(w.now["got"].size() == 3 and w._trunk.get_child_count() >= 3, "hunt: alle eingeladen (%s)" % [w.now])
				g._lower_gun()
				check(w.now["gun"] == "", "hunt: Gewehr weggelegt")
				put(w._plan["giver"] - Vector2(0, 7.0) * signf(w._plan["giver"].y))
				tick(30)
			"sheep":
				# Ein Hütehund, der höchstens 7 m/s fährt
				var car: Vector2 = plan["giver"]
				while w.now["st"] == 1 and time < 240.0:
					time += DT
					var goal := Vector2.ZERO
					var best := INF
					for n in 4:
						var q := Vector2(w.now["pets"][n][0], w.now["pets"][n][1])
						if not n in w.now["got"] and q.distance_to(plan["pen"]) < best:
							best = q.distance_to(plan["pen"])
							goal = q
					var back: Vector2 = (goal - plan["pen"]).normalized()
					var to := goal + back * 10.0 - car
					# Um das Schaf herum, nicht hindurch
					var now: Vector2 = (car - goal).normalized()
					if now.dot(back) < 0.8:
						to = goal + now.rotated(clampf(now.angle_to(back), -0.5, 0.5)) * 21.0 - car
					car += to.limit_length(7.0 * DT)
					g.s = int(w.now["i"]) * Track.STEP + car.x
					g.lat = car.y
					g.vel = Vector3.ZERO
					w._host(DT)
				print("      Schafe drin nach %.0f s" % time)
		check(w.now["st"] == 2 and g.money == cash + Wild.TASKS[task]["pay"], "%s: geschafft und bezahlt (Zustand %s, $%d)" % [task, w.now["st"], g.money - cash])
	_road()
	# Hinten ablegen
	g.spawn_item("can")
	var it: Dictionary = g._items[-1]
	g.act("take", [float(it["id"])])
	it["node"].position = Vector3(0.3, 0.9, 1.2)
	g.act("release", [float(it["id"])])
	tick(60)
	g._update_items(DT)
	check(it["node"].position.distance_to(Vector3(0.3, 0.6, 1.2)) < 0.3 and it in g._items, "Kanister bleibt hinten liegen (%s)" % it["node"].position)
	# Wegfahren bricht ab
	visit("")
	put(w._plan["giver"] - Vector2(0, 7.0) * signf(w._plan["giver"].y))
	tick(20)
	g._horn()
	Jumps.to(g, (int(w.now["i"]) + Track.OPEN_LEN + 8) * Track.STEP, 4.0)
	tick(3)
	check(w.now["st"] == 3, "wegfahren beendet den Auftrag")
	check(w._trunk.get_child_count() == 0 or w._load_shown == 0, "hinten ist wieder leer")
	print("WILDTEST ", "OK" if bad == 0 else "FEHLER %d" % bad)
	quit(bad)


## Tiere bleiben im Gebiet, fern der Straße, auch wenn man sie darauf zutreibt. Durch das Auto laufen sie nicht.
func _road() -> void:
	visit("hunt")
	w.now["st"] = 1
	w.now.merge({"gun": "", "down": []}, true)
	var from: float = int(w.now["i"]) * Track.STEP
	var sd := signf(w._plan["giver"].y)
	var inside := 0
	var near := INF
	var ran := 0.0
	for round_n in 8:
		for n in 3:
			w.now["pets"][n] = [60.0 + n * 60.0, (62.0 + n * 3.0) * sd, 0.0, 0.0]
			w._pace[n] = 0.0
		for k in 500:
			w.now["t"] += DT
			g.s = from + 40.0 + k * 0.3
			g.lat = 78.0 * sd
			g.pos = t_at()
			g.head = g.track.heading(g.s)
			g.vel = Track.dir(g.head) * 18.0
			for n in 3:
				w._scare[n] = 1.0
			var was: Array = w.now["pets"].map(func(q: Array) -> Vector2: return Vector2(q[0], q[1]))
			w._roam(DT, w.here())
			for n in 3:
				var at := Vector2(w.now["pets"][n][0], w.now["pets"][n][1])
				ran += at.distance_to(was[n])
				near = minf(near, at.y * sd)
				inside += int(at.distance_to(w.here()) < 1.0)
	print("      gelaufen %.0f m, nächste Stelle zur Straße %.0f m" % [ran, near])
	check(inside == 0, "Tiere laufen nicht durch das Auto (%d)" % inside)
	check(near > 40.0 and ran > 300.0, "Tiere bleiben weg von der Straße")
	# Kein Gebiet gleicht dem anderen.
	var looks := {}
	for n in 12:
		var l := Land.new()
		l._roll(hash([n, "probe"]), 1.0)
		looks["%d %.0f %.0f" % [l.form, l.height(150.0, 95.0), l.gates[0].x]] = true
	check(looks.size() > 9, "Gebiete sehen verschieden aus (%d von 12)" % looks.size())


func t_at() -> Vector3:
	return g.track.at(g.s, g.lat)
