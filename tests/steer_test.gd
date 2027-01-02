extends SceneTree
## Prüft Lenken per Linie, den Halt in engen Kurven, wie viel das Auto aushält, das Sakura-Gebiet und seine Blüten.
## Aufruf: godot --headless --path . -s tests/steer_test.gd
const DT := 1.0 / 60.0
var g: Node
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


func fresh() -> void:
	quiet()
	g.state = 2
	g.grabbed = ""
	g.damage.assign([0, 0, 0, 0])
	g.hurt.assign([0, 0, 0, 0])
	g._mercy = 0.0
	g._wreck = false
	g.fuel = 100.0
	g.engine_on = true
	g.handbrake_on = false


func _run() -> void:
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	while g._warming:
		await process_frame
	g.set_process(false)
	g._on_action("start", null)
	g._on_action("drive", null)
	var jumps: GDScript = load("res://tests/jumps.gd")
	_line()
	_grip()
	_knocks()
	# Sakura
	fresh()
	jumps.biome(g, Track.Biome.SAKURA)
	while g.track.roofed(g.s) or g.track.roofed(g.s + 50.0):
		jumps.to(g, g.s + 20.0, 6.2)
	check(g.track.biome_at(g.s) == Track.Biome.SAKURA, "Sakura-Gebiet kommt vor")
	g.weather.set_weather("clear")
	g.cockpit.clean_glass()
	for n in int(3.0 / DT):
		quiet()
		g.track.hazards.clear()
		g.head = g.track.heading(g.s)
		g.vel = Track.dir(g.head) * 16.0
		g._process(DT)
	check(g.cockpit.petals > 0.06 and g.cockpit.totals == Vector3.ZERO, "Blüten sammeln sich auf der Scheibe (%.2f)" % g.cockpit.petals)
	check(g.weather.bloom > 0.3 and g.weather._petals.emitting, "Blüten fallen")
	g.cockpit.petals = 0.8
	var before: float = g.cockpit.covered()
	for x in 12:
		for y in 5:
			g.cockpit.wipe(Vector2(x / 11.0, y / 4.0), 0.2)
	check(before > 0.3 and g.cockpit.covered() < 0.05, "Blüten lassen sich wegwischen (%.2f auf %.2f)" % [before, g.cockpit.covered()])
	print("LENKTEST OK" if bad == 0 else "LENKTEST: %d FEHLER" % bad)
	quit(0 if bad == 0 else 1)


func _line() -> void:
	fresh()
	g.options["line"] = true
	g.vel = Vector3.ZERO
	g.steer = 0.0
	g._process(DT)
	var at: Vector2 = g.cam.unproject_position(g.cockpit.wheel.to_global(Vector3(0.17, 0, 0)))
	g.mouse = at
	g._press()
	check(g.grabbed == "wheel", "Lenkrad gegriffen")
	var got := []
	for x: float in [150.0, 300.0, 500.0, 300.0, 0.0, -150.0, -400.0]:
		g.mouse = at + Vector2(x, 0)
		g._process(DT)
		got.append(snappedf(g.steer / g.MAX_STEER, 0.01))
	check(got == [0.5, 1.0, 1.0, 1.0, 0.0, -0.5, -1.0], "Nur seitliche Mausbewegung lenkt %s" % [got])
	g.mouse = at + Vector2(-400, 120)
	g._process(DT)
	check(is_equal_approx(g.steer, -g.MAX_STEER), "Auf und ab ändert nichts")
	g.grabbed = ""
	g.options["line"] = false
	g.steer = 0.0


## Mit vollem Einschlag müssen die engsten Kurven (55 m) auch schnell zu schaffen sein.
func _grip() -> void:
	for k: Array in [["clear", 100.0, 55.0], ["rain", 80.0, 55.0], ["snow", 80.0, 55.0]]:
		fresh()
		g.weather.kind = k[0]
		load("res://tests/jumps.gd").to(g, 200.0, 0.0)
		g.track.hazards.clear()
		g.head = g.track.heading(g.s)
		g.swing = 0.0
		g.grabbed = "wheel"
		g.steer = g.MAX_STEER
		g.vel = Track.dir(g.head) * k[1] / 3.6
		var way := 0.0
		var from: float = g.head
		for n in 12:
			g._drive(DT)
			way += g.vel.length() * DT
		var radius: float = way / absf(wrapf(g.head - from, -PI, PI))
		check(radius < k[2], "%s mit %d km/h: engster Bogen %.0f m" % [k[0], k[1], radius])
	g.grabbed = ""
	g.weather.kind = "clear"


func _knocks() -> void:
	var ahead := -Track.dir(g.head)
	fresh()
	# Ein Unfall mit vielen Berührungen hintereinander zählt einmal.
	for n in 10:
		g._crash(20.0, "einen Test", ahead)
	check(g.state == 2 and g.damage.count(2) == 2, "Ein Unfall von vorn kostet nur die Vorderräder %s" % [g.damage])
	fresh()
	g.damage.assign([2, 2, 2, 1])
	g._crash(40.0, "einen Test", ahead)
	check(g.state == 2, "Mit Schaden gerammt: Fahrt geht weiter")
	g.damage.assign([2, 2, 2, 2])
	g._mercy = 0.0
	g._crash(20.0, "einen Test", ahead)
	check(g.state == 2 and g._wreck, "Alles kaputt: erst eine Warnung")
	g._crash(40.0, "einen Test", ahead)
	check(g.state == 2, "Direkt danach ist noch Schonzeit")
	g._mercy = 0.0
	g._crash(20.0, "einen Test", ahead)
	check(g.state == 5, "Danach ist die Fahrt zu Ende")
	g._on_action("revive", null)
	# Wer draußen steht, verliert nicht die Fahrt, nur weil jemand gegen das Auto fährt.
	fresh()
	load("res://tests/jumps.gd").to(g, 260.0, 6.2)
	g.vel = Vector3.ZERO
	g.handbrake_on = true
	g.state = 3
	g.out_side = 1.0
	var c: Dictionary = g.traffic.spawn("normal", g.s - 7.0, 6.2, 22.0, 1, "sedan")
	c["alt"] = false
	for n in 90:
		g._process(DT)
	check(g.state == 3 and c["stun"] > 0.0 and g.damage.max() > 0, "Draußen gerammt: Zustand %d, Schaden %s" % [g.state, g.damage])
