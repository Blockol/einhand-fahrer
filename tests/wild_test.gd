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
	Jumps.wild(g, task)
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
	var high := 0.0
	var steep := 0.0
	var cut := INF
	for k in range(4, 76):
		for lat in range(-60, 61, 4):
			var s := (i + k) * Track.STEP
			high = maxf(high, absf(t.ground(s, lat)))
			if absf(lat) < 50:
				steep = maxf(steep, absf(t.ground(s, lat + 2.0) - t.ground(s, lat - 2.0)) / 4.0)
		for sgn: float in [-1.0, 1.0]:
			cut = minf(cut, t._free_space(t.main, i + k, sgn, Track.EDGE))
	print("      höchster Punkt %.1f m, steilste Stelle %.2f, freier Platz %.0f m" % [high, steep, cut])
	check(high > 1.5 and high < 14.0, "Hügel im Gelände")
	check(steep < 0.75, "nirgends zu steil")
	check(cut > Track.OPEN_WIDE - Track.EDGE, "Gelände ist überall gezeichnet")
	var plan: Dictionary = w._plan
	check(plan["props"].size() > 20, "Bäume und Felsen: %d" % plan["props"].size())
	# Querfeldein bis an den Rand und ans Ende
	put(Vector2(150.0, 12.0), 12.0, -1.2)
	var far := 0.0
	for k in 500:
		g.grabbed = "gas"
		tick()
		far = maxf(far, absf(g.lat))
	check(g.state == 2 and far < Track.OPEN_WIDE, "am Rand ist Schluss (%.1f m)" % far)
	g.damage.fill(0)
	g.hurt.fill(0)
	put(Vector2(Wild.LONG - 30.0, 45.0), 14.0)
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
		cash = g.money
		put(Wild.GIVER + Vector2(0, -7.0))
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
				put(Wild.GIVER + Vector2(0, -7.0))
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
				g.aiming = true
				g.act("gun", [1.0])
				check(w.now["gun"] == "host", "hunt: Gewehr genommen")
				for n in 3:
					put(Vector2(w.now["pets"][n][0], w.now["pets"][n][1]) + Vector2(0, -30.0 if w.now["pets"][n][1] > 0.0 else 30.0))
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
				put(Wild.GIVER + Vector2(0, -7.0))
				tick(30)
			"sheep":
				# Ein Hütehund, der höchstens 7 m/s fährt
				var car := Vector2(Wild.LONG * 0.5, 0)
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
	put(Wild.GIVER + Vector2(0, -7.0))
	tick(20)
	g._horn()
	Jumps.to(g, (int(w.now["i"]) + Track.OPEN_LEN + 8) * Track.STEP, 4.0)
	tick(3)
	check(w.now["st"] == 3, "wegfahren beendet den Auftrag")
	check(w._trunk.get_child_count() == 0 or w._load_shown == 0, "hinten ist wieder leer")
	print("WILDTEST ", "OK" if bad == 0 else "FEHLER %d" % bad)
	quit(bad)
