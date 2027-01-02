extends SceneTree
## Prüft die neue Straße und die Gleisstrecke: Abschnitte, Balance auf dem Aquädukt, Absturz, Weiterfahren, Umsehen und Aussicht.
## Aufruf: godot --headless --path . -s tests/rails_test.gd -- <seed>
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


## Auf die Gleise stellen, n Wegpunkte hinter der Gabelung.
func to_rails(n: float) -> void:
	var t: Track = g.track
	while t.main.rail < 0 and (t.alt == null or t.alt.rail < 0):
		t._grow()
		t._clear_alt(t.main.pos.size() - Track.AHEAD)
	if t.main.rail < 0:
		t.swaps.append(t.main.pos.size())
		t.swap()
	g.s = (t.main.rail + n) * Track.STEP
	g.lat = 0.0
	g.pos = t.at(g.s, 0.0)
	g.head = t.heading(g.s)
	g.vel = Vector3.ZERO
	g.swing = 0.0
	g.steer = 0.0
	g._fall = 0.0
	g.state = 2
	g.handbrake_on = false
	g.engine_on = true
	g.fuel = 100.0
	t.update(g.s, true)


## Fährt wie ein Mensch: sieht alles eine Viertelsekunde später und lenkt nicht ganz genau.
func ride(kmh: float, aim: float, late: float, sloppy: float) -> Array:
	var seen: Array = []
	var worst := 0.0
	var time := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var error := 0.0
	while g.state == 2 and g.s < (g.track.main.rail + Track.RAIL_LOW) * Track.STEP and time < 120.0:
		quiet()
		time += DT
		var v: float = g.vel.length()
		seen.append([g.lat, wrapf(g.head - g.track.heading(g.s + 3.0 + v * 0.35), -PI, PI)])
		if seen.size() > int(late / DT):
			seen.pop_front()
		if rng.randf() < DT * 1.5:
			error = rng.randfn() * sloppy
		g.grabbed = ""
		if aim > 0.0:
			g.grabbed = "wheel"
			g.steer = clampf((seen[0][1] - seen[0][0] * aim) * 1.9 + error, -2.2, 2.2)
		var want := kmh / 3.6
		g.vel = g.vel.normalized() * move_toward(v, want, 4.0 * DT) if v > 0.5 else Track.dir(g.head)
		g._simulate(DT)
		if g.track.main.mark[g.track.index(g.s)] == 5:
			worst = maxf(worst, absf(g.lat))
	return [g.state == 2, worst, time]


## Auf Rastplätzen und in Parkbuchten ist die Straße nirgends eng.
func lots() -> void:
	var tight := 0
	for luck in range(1, 13):
		var t := Track.new()
		t.setup(luck)
		while t.main.pos.size() < 6000:
			t._grow()
			t._clear_alt(t.main.pos.size() - Track.AHEAD)
		for st: Dictionary in t.stations:
			for i in range(st["i"] - 12, mini(st["i"] + 12, t.main.pos.size())):
				tight += 1 if t.main.slim[i] > 0.0 else 0
		for b: Dictionary in t.bays:
			for i in range(b["i"] - 6, mini(b["i"] + 7, t.main.pos.size())):
				tight += 1 if t.main.slim[i] > 0.0 else 0
		t.free()
	check(tight == 0, "Rastplätze und Parkbuchten sind nirgends verengt (%d)" % tight)


func _run() -> void:
	lots()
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
	_roads()
	g._new_run(luck)
	g.state = 2
	for d: Array in [[40.0, 0.10, 0.22, 0.12], [60.0, 0.09, 0.25, 0.12], [75.0, 0.07, 0.28, 0.15], [90.0, 0.07, 0.28, 0.15], [120.0, 0.07, 0.28, 0.15]]:
		to_rails(Track.RAIL_HIGH - 4)
		var got := ride(d[0], d[1], d[2], d[3])
		print("      %d km/h: %s, höchstens %.2f m neben der Mitte, %.0f s" % [d[0], "drüben" if got[0] else "abgestürzt", got[1], got[2]])
		if d[0] < 70.0:
			check(got[0], "Mit %d km/h kommt man hinüber" % d[0])
		elif d[0] > 80.0:
			check(not got[0], "Mit %d km/h fliegt man hinunter" % d[0])
		if g.state != 2:
			g._on_action("revive", null)
	to_rails(Track.RAIL_HIGH + 4)
	g.lat = 1.3
	g.pos = g.track.at(g.s, 1.3)
	var got := ride(40.0, 0.0, 0.0, 0.0)
	check(not got[0] and "Aquädukt" in g.death_text, "Ohne Gegenlenken stürzt man ab: " + g.death_text)
	var at: float = g.s
	g._on_action("revive", null)
	check(g.state == 2 and absf(g.lat) < 0.1 and g.s < at and g._fall == 0.0, "Weiter geht es auf den Gleisen")
	to_rails(Track.RAIL_LOW - 2)
	g._crossed = g.track.main.rail
	var cash: int = g.money
	for n in 90:
		g.vel = Track.dir(g.head) * 9.0
		g._simulate(DT)
	check(g.money == cash, "drüben gibt es kein Geld")
	# Aussicht auf der Plattform
	to_rails(Track.RAIL_REST + 5)
	g.handbrake_on = true
	for n in 30:
		quiet()
		g._process(DT)
	check(g._at_view() and g.ui._scene_kind == "offer", "Aussicht wird angeboten")
	g._on_action("scene", null)
	for n in 240:
		quiet()
		g._process(DT)
	check(g.scenic and g.outside.visible and not g.cockpit.visible and g.cam.global_position.distance_to(g.pos) > 5.0, "Kamera steht hinter dem Auto")
	check(g.weather.env.fog_density < 0.003 and g.track.vista != null, "Weite Sicht (%.4f)" % g.weather.env.fog_density)
	g.handbrake_on = false
	g.vel = Track.dir(g.head) * 3.0
	g._process(DT)
	g._process(DT)
	check(not g.scenic and g.cockpit.visible, "Losfahren bringt zurück ans Steuer")
	# Umsehen
	g.vel = Vector3.ZERO
	g.handbrake_on = true
	var wide: float = g.get_viewport().get_visible_rect().size.x
	g.mouse = Vector2(wide * 0.1, 300)
	g._look_from = [Vector2(wide * 0.65, 300), 0.0, -0.3]
	for n in 130:
		g._process(DT)
	g._look_from = []
	for n in 60:
		g._process(DT)
	check(absf(g._yaw) > 2.5, "Blick nach hinten bleibt stehen (%.2f)" % g._yaw)
	g._look_front()
	for n in 90:
		g._process(DT)
	check(absf(g._yaw) < 0.9, "Blick kommt zurück")
	# Gegenstände bleiben beim Aussteigen im Auto sichtbar.
	g.spawn_item("can")
	g.spawn_item("ice")
	g._try_exit(1.0)
	for n in 150:
		quiet()
		g._process(DT)
	check(g.state == 3 and g._items.size() == 2 and g._items.all(func(i: Dictionary) -> bool: return i["node"].is_visible_in_tree()), "Beim Aussteigen bleibt alles im Auto liegen")
	print("GLEISTEST OK" if bad == 0 else "GLEISTEST: %d FEHLER" % bad)
	quit(0 if bad == 0 else 1)


## Viele Strecken ohne Auto wachsen lassen: Kommt alles vor, und kreuzt sich die Straße nie selbst?
func _roads() -> void:
	var moods := {}
	var tight := INF
	var rails := 0
	var close := INF
	for n in 8:
		var t := Track.new()
		t.setup(n * 77 + 5)
		var last := ""
		var had := -1
		while t.main.pos.size() < 2600:
			t._grow()
			t._clear_alt(t.main.pos.size() - 120)
			if t.main.rail >= 0 and t.main.rail != had:
				had = t.main.rail
				rails += 1
			var mood: String = t._state.get("mood", "")
			if mood != last:
				moods[mood] = moods.get(mood, 0) + 1
				last = mood
		for i in t.main.curve.size():
			tight = minf(tight, 1.0 / maxf(absf(t.main.curve[i]), 0.0001))
		for i in range(0, t.main.pos.size(), 3):
			for j in range(i + 20, mini(i + 260, t.main.pos.size()), 3):
				var d := t.main.pos[i] - t.main.pos[j]
				close = minf(close, Vector2(d.x, d.z).length())
		t.free()
	print("      Abschnitte ", moods)
	check(moods.size() >= 9, "Alle Abschnitte kommen vor")
	check(tight > 24.0 and tight < 45.0, "Engste Kurve %.0f m" % tight)
	check(close > 24.0, "Straße kommt sich selbst nie näher als %.0f m" % close)
	check(rails > 0, "%d Gleisstrecken auf 8 Strecken" % rails)
