extends SceneTree
## Spielt die Aufträge des alten Kauzes durch, die eine Fahrt brauchen: Freddy, Eier, vertauschte Maus.
## Aufruf: godot --headless --path . -s tests/jobs_test.gd -- <seed>
const DT := 1.0 / 60.0
var g: Node
var bad := 0
var stuck := 0.0
var jumps: GDScript


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	seed(int(a[0]) if a.size() > 0 else 1)
	_run.call_deferred()


func check(ok: bool, text: String) -> void:
	print("ok    " if ok else "FEHLT ", text)
	bad += 0 if ok else 1


func run(sec: float) -> void:
	for n in int(sec / DT):
		g._process(DT)


## Lenkt wie ein Mensch der eigenen Spur nach und gibt Vollgas.
func drive(sec: float, until: Callable) -> bool:
	for n in int(sec / DT):
		if until.call():
			return true
		g.damage.assign([0, 0, 0, 0])
		g.hurt.assign([0, 0, 0, 0])
		g.fuel = 100.0
		if g.state == 5:
			g._on_action("revive", null)
		g.engine_on = true
		g.handbrake_on = false
		g.gear = "D" if g.gear is String else g.gear
		g.grabbed = "gas"
		var t: Track = g.track
		var lane := 4.0
		for c: Dictionary in g.traffic.cars:
			if c["s"] > g.s and c["s"] < g.s + 40.0 and absf(c["lat"] - 4.0) < 2.4:
				lane = 6.3 if c["lat"] < 4.0 else 1.8
		jumps.off_rails(g, 30.0)
		var want := wrapf(g.head - t.heading(g.s + 9.0), -PI, PI) + clampf((lane - g.lat) * 0.06, -0.4, 0.4)
		g.act("steer", [clampf((clampf(want * 3.0, -2.2, 2.2) - g.steer) * 0.1, -0.09, 0.09)])
		g._process(DT)
		# Wer irgendwo davorsteht, würde zurücksetzen. Die Testfahrt springt ein Stück weiter und sagt, woran es lag.
		stuck = stuck + DT if g.vel.length() < 1.0 else 0.0
		if stuck > 4.0:
			stuck = 0.0
			var near: Array = g.track.obstacles.filter(func(o: Dictionary) -> bool: return o["pos"].distance_to(g.pos) < 9.0).map(func(o: Dictionary) -> String: return o["name"])
			print("steht bei %.0f, seitlich %.1f, vor: %s, Autos %s, Zustand %d" % [g.s, g.lat, near, g.traffic.cars.filter(func(c: Dictionary) -> bool: return absf(c["s"] - g.s) < 9.0).size(), g.state])
			jumps.to(g, g.s + 25.0, 4.0)
	return until.call()


func shop() -> void:
	g.grabbed = ""
	jumps.bay(g, "shop")
	g.vel = Vector3.ZERO
	run(0.5)
	g.act("ring")
	run(1.6)


func _run() -> void:
	jumps = load("res://tests/jumps.gd")
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	while g._warming:
		await process_frame
	g.set_process(false)
	# Ungerade Läufe fahren den Bus.
	if int(OS.get_cmdline_user_args()[0]) % 2 == 1:
		g.save["best"] = 4000
		g._on_action("car", "van")
	g._on_action("start", null)
	g._on_action("drive", null)
	run(0.5)
	# Eier: heil ankommen, danach noch einmal mit Unfall
	for crash in [false, true]:
		shop()
		g.job = []
		g.bay["offer"] = "eggs"
		g.act("accept")
		run(0.2)
		check(g.jobs.has("eggs"), "Eier stehen auf der Theke")
		var egg: Dictionary = g._items.filter(func(x: Dictionary) -> bool: return x["kind"] == "eggs")[0]
		check(g._reachable(egg), "Eier sind zu greifen")
		g._grab_item(egg)
		g.act("release", [float(egg["id"])])
		g.held = {}
		run(1.0)
		check(not egg.has("spot"), "Eier sind im Auto")
		jumps.to(g, g.s + 60.0, 4.0)
		if crash:
			g._crash(9.0, "Test")
			g.damage.assign([0, 0, 0, 0])
			check(not g.jobs.has("eggs") and g.job[2] == 2, "Eier zerbrechen beim Unfall")
			shop()
			check(g.job.is_empty() and "Rührei" in g.bay["say"], "Der Alte schimpft")
			run(6.0)
			check(g.bay["offer"] != "", "Danach gibt es einen neuen Auftrag")
		else:
			var done: int = g.jobs_done
			shop()
			g._grab_item(egg)
			g.act("give", [float(egg["id"])])
			g.held = {}
			check(g.jobs_done == done + 1 and g._items.any(func(x: Dictionary) -> bool: return x["kind"] == "money"), "Eier abgegeben, Geld liegt da")
	# Besoffen: Maus vertauscht bis zum nächsten Laden
	shop()
	g.job = []
	g.bay["offer"] = "drunk"
	g.act("accept")
	var size: Vector2 = g.get_viewport().get_visible_rect().size
	check(g._aim(Vector2(100, 50)).is_equal_approx(size - Vector2(100, 50)), "Maus ist vertauscht")
	g.jobs.greet(g.bay)
	check(not g.job.is_empty(), "Derselbe Laden löst den Rausch nicht")
	jumps.to(g, g.s + 60.0, 4.0)
	shop()
	check(g.job.is_empty() and g._aim(Vector2(100, 50)) == Vector2(100, 50), "Beim nächsten Laden wieder nüchtern")
	# Freddy: kommt vorbei, wird eingeholt, wirft den Zettel, der sich fangen und abgeben lässt
	jumps.to(g, g.s + 60.0, 4.0)
	g._items.clear()
	g.job = ["freddy", 0, 0, -1]
	g.jobs._wait = 5.0
	var time: float = g.s
	check(drive(160.0, func() -> bool: return not g.jobs._racer.is_empty() and g.jobs._racer.get("ahead", false)), "Freddy überholt")
	var won := false
	for tries in 3:
		if drive(150.0, func() -> bool: return g.jobs._racer.get("won", false)):
			won = true
			break
	check(won, "Freddy lässt sich einholen (nach %.0f m)" % (g.s - time))
	run(1.2)
	var note: Array = g._items.filter(func(x: Dictionary) -> bool: return x["kind"] == "note")
	check(note.size() == 1, "Zettel fliegt herein")
	if note.size() == 1:
		g._grab_item(note[0])
		g.act("release", [float(note[0]["id"])])
		g.held = {}
		run(4.0)
		check(g.jobs.has("note"), "Gefangener Zettel bleibt im Auto")
		shop()
		g._grab_item(note[0])
		var before: int = g.jobs_done
		g.act("give", [float(note[0]["id"])])
		g.held = {}
		check(g.jobs_done == before + 1 and "Freddy" in g.bay["say"], "Zettel als Beweis angenommen")
	print("AUFTRÄGE OK" if bad == 0 else "AUFTRÄGE FEHLER %d" % bad)
	quit(0 if bad == 0 else 1)
