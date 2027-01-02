extends SceneTree
## Prüft Etappen, Wetten, Reifenverschleiß, Lack und Deko ohne Fenster.
## Aufruf: godot --headless --path . -s tests/extras_test.gd -- <seed>
const DT := 1.0 / 60.0
const Jumps := preload("res://tests/jumps.gd")
var g: Node
var bad := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, text: String) -> void:
	print("ok    " if ok else "FEHLT ", text)
	bad += 0 if ok else 1


func tick(n := 1) -> void:
	for k in n:
		g.traffic.clear()
		g.traffic._timer = 999.0
		g.traffic._special = 999.0
		g._item_timer = 999.0
		g.state = 2
		g.fuel = 100.0
		g._fall = 0.0
		g._simulate(DT)
		g.state = 2
		g._present(DT)


func bet(id: String) -> Dictionary:
	Jumps.bay(g, "shop")
	g.handbrake_on = true
	var b: Dictionary = {}
	for q in g.track.bays:
		if q["kind"] == "shop" and absf(q["i"] * Track.STEP - g.s) < 30.0:
			b = q
	if b.is_empty():
		print("KEIN SCHUPPEN s ", g.s)
		return b
	b["st"] = 2
	b["offer"] = id
	g.jobs.accept(b)
	return b


## Zum nächsten Schuppen, dort klingeln.
func collect() -> int:
	var old: float = g.s
	while g.s < old + 300.0:
		Jumps.to(g, g.s + 100.0, 4.0)
	Jumps.bay(g, "shop")
	g.handbrake_on = true
	for q in g.track.bays:
		if q["kind"] == "shop" and absf(q["i"] * Track.STEP - g.s) < 3.0:
			q["st"] = 2
			g.jobs.greet(q)
	var notes: int = g._items.filter(func(it: Dictionary) -> bool: return it["kind"] == "money").size()
	for it in g._items:
		it["node"].queue_free()
	g._items.clear()
	return notes


func _run() -> void:
	var luck := int(OS.get_cmdline_user_args()[0]) if OS.get_cmdline_user_args().size() else 1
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
	g.state = 2
	g.engine_on = true
	# Etappen
	var st: Stages = g.stages
	tick()
	check(int(st.now["n"]) == 1 and st.now["i"] == -1, "Etappe 1 beginnt")
	var begin: float = g.s
	for n in 1500:
		Jumps.to(g, g.s + 20.0, 4.0)
		tick()
		if st.now["i"] >= 0:
			break
	check(st.now["i"] > 0 and g.s - begin > 4990.0, "Nach fünf Kilometern gibt es ein Ziel (%.0f m)" % (g.s - begin))
	var first: int = st.now["i"]
	check(st._flag.visible, "Die Fahne steht")
	Jumps.to(g, first * Track.STEP + 80.0, 4.0)
	tick(2)
	check(st.now["i"] == -1, "Vorbeifahren kostet nichts")
	for n in 3000:
		Jumps.to(g, g.s + 20.0, 4.0)
		tick()
		if st.now["i"] >= 0:
			break
	check(st.now["i"] > first, "Dann ist die nächste Bucht das Ziel")
	g._mercy = 0.0
	g._crash(20.0, "einen Test")
	check(st.now["hits"] == 1, "Unfälle zählen")
	var cash: int = g.money
	Jumps.to(g, st.now["i"] * Track.STEP, Track.BAY_CAR)
	g.handbrake_on = true
	tick(5)
	check(int(st.now["n"]) == 2 and g.money == cash + 3, "Angekommen: $%d" % (g.money - cash))
	g.damage.fill(0)
	g.hurt.fill(0)
	# Wetten
	g.money = 2
	var b := bet("bet_clean")
	check(g.job.is_empty() and g.money == 2, "Ohne Einsatz keine Wette")
	g.money = 10
	b = bet("bet_clean")
	check(not g.job.is_empty() and g.money == 7, "Einsatz ist bezahlt")
	check(collect() > 0 and g.job.is_empty(), "Ohne Kratzer gewonnen")
	bet("bet_clean")
	g._mercy = 0.0
	g._crash(20.0, "einen Test")
	check(g.job[2] == 2 and collect() == 0 and g.job.is_empty(), "Mit Unfall verloren")
	g.damage.fill(0)
	g.hurt.fill(0)
	bet("bet_near") if g.money >= 3 else null
	g.money = 10
	if g.job.is_empty():
		bet("bet_near")
	for n in 5:
		g.jobs.near()
	check(g.job[2] == 1 and collect() > 0, "Fünfmal haarscharf gewonnen")
	g.money = 10
	bet("bet_fast")
	g.state = 2
	for n in 31 * 60:
		g.vel = Track.dir(g.head) * 28.0
		g.jobs.update(DT)
	check(g.job[2] == 1 and collect() > 0, "Bleifuß gewonnen")
	g.money = 10
	bet("bet_fast")
	check(collect() == 0 and g.job.is_empty(), "Bleifuß ohne Tempo verloren")
	# Reifen
	g.wear = 0.0
	g._hop = 0.0
	g._fall = 0.0
	for n in 60 * 60:
		g.vel = Track.dir(g.head) * 25.0
		g._wear_down(DT)
	check(absf(g.wear - 1500.0 / 14000.0) < 0.06, "Reifen fahren sich ab (%.2f nach 1,5 km)" % g.wear)
	# Lack und Deko
	var look: Dictionary = g.setup.duplicate()
	look["paint"] = "cherry"
	g.outside.apply(look)
	var red: Mesh = g.outside._shell.mesh
	look["paint"] = "teal"
	g.outside.apply(look)
	check(red != g.outside._shell.mesh, "Lack wechselt")
	for part: Array in [["hang", "dice", "dice"], ["dash", "dachs", "dachs_head"], ["string", "chain", "chain"]]:
		g.setup[part[0]] = part[1]
		g.cockpit.show_deco(g.setup)
		check(g.cockpit._deco[part[2]].visible, part[1] + " ist zu sehen")
	tick(60)
	check(g.cockpit._deco["dice"].rotation.length() < 1.2, "Würfel schwingen ruhig")
	# Vor der Fahrt mit Tickets gekaufte Deko hängt gleich im Auto.
	g._on_action("start", null)
	g.save["tickets"] = 50
	for d: Array in [["dice", "dice"], ["dachs", "dachs_body"], ["chain", "chain"]]:
		g._on_action("prebuy", d[0])
		check(g.cockpit._deco[d[1]].visible, "%s ist nach dem Ticketkauf im Auto" % d[0])
	g._on_action("drive", null)
	check(g.cockpit._deco["dice"].visible and g.cockpit._deco["dachs_head"].visible and g.cockpit._deco["chain"].visible, "Die Deko bleibt beim Losfahren")
	g.dist = 4300.0
	g._awarded = 0
	var had: int = g.save["tickets"]
	g._die("Test")
	check(g.save["tickets"] == had + 3, "4,3 km bringen drei Tickets")
	print("EXTRATEST ", "OK" if bad == 0 else "FEHLER %d" % bad)
	quit(bad)
