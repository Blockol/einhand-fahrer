extends SceneTree
## Prüft die acht besonderen Strecken: Gelände, Durchfahrt in beiden Tempi, Untergrund, Schwanken und wie oft sie kommen.
## Aufruf: godot --headless --path . -s tests/places_test.gd -- <seed>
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


## Fährt ab dem jetzigen Ort bis s, hält lat. Rückgabe: [Zeit, größte Abweichung, Unfälle]
func ride(to: float, kmh: float, lane: float) -> Array:
	var time := 0.0
	var worst := 0.0
	var hits: int = g.stages.now["hits"]
	g.handbrake_on = false
	g.engine_on = true
	g.gear = 2
	while g.s < to and time < 90.0 and g.state == 2:
		quiet()
		time += DT
		g.fuel = 100.0
		var v: float = g.vel.length()
		g.grabbed = "gas" if v < kmh / 3.6 else ""
		if v > kmh / 3.6 + 1.0:
			g.vel = g.vel.move_toward(Vector3.ZERO, 5.0 * DT)
		var want := wrapf(g.head - g.track.heading(g.s + 6.0), -PI, PI) + clampf((lane - g.lat) * 0.06, -0.3, 0.3)
		g.steer = clampf(want * 3.0, -2.2, 2.2)
		g._simulate(DT)
		worst = maxf(worst, absf(g.lat - lane))
	return [time, worst, g.stages.now["hits"] - hits]


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var run_seed := int(args[0]) if args.size() > 0 else 1
	var jumps: GDScript = load("res://tests/jumps.gd")
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	while g._warming:
		await process_frame
	# Der Knopf unter der Teileliste muss immer im Bild liegen, sonst kommt niemand los.
	for mode: bool in [false, true]:
		g.ui.shop(g.save, g.setup, mode)
		for k in 6:
			await process_frame
		var found: Array = g.ui.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.is_visible_in_tree() and b.text in ["LOSFAHREN", "Zurück"])
		check(found.size() == 1 and found[0].get_global_rect().end.y <= root.get_visible_rect().size.y * 0.5 + 450.0, "Knopf unter der Teileliste ist im Bild (%s in %s)" % [found.map(func(b: Button) -> Rect2: return b.get_global_rect()), root.get_visible_rect().size])
	g.set_process(false)
	g._on_action("start", null)
	g._on_action("drive", null)
	for id: String in Places.LONG:
		g._new_run(run_seed)
		g.state = 2
		quiet()
		if not jumps.place(g, id, -40.0, 4.0):
			check(false, id + " kommt nicht vor")
			continue
		var t: Track = g.track
		var f: Dictionary = {}
		for q in t.perils:
			if q["kind"] == "place" and q["task"] == id:
				f = q
		var from: float = f["i"] * Track.STEP
		var end: float = from + f["len"] * Track.STEP
		var ok := true
		var steep := 0.0
		for i in range(f["i"] - 8, f["i"] + f["len"] + 8):
			var gap := t.main.pos[i].distance_to(t.main.pos[i + 1])
			ok = ok and gap > 3.2 and gap < 5.2
			steep = maxf(steep, absf(t.main.pos[i + 1].y - t.main.pos[i].y) / 4.0)
			for sgn: float in [-1.0, 1.0]:
				for d: float in [0.0, 5.0, 30.0, 90.0]:
					ok = ok and is_finite(t._height(t.main, i, sgn, d))
		check(ok and steep < 0.24, "%s: Strecke ist stetig, steilste Stelle %.0f %%" % [id, steep * 100.0])
		check(t.stations.all(func(q: Dictionary) -> bool: return q["i"] < f["i"] - 14 or q["i"] > f["i"] + f["len"] + 10) and t.bays.all(func(q: Dictionary) -> bool: return q["i"] < f["i"] - 8 or q["i"] > f["i"] + f["len"] + 6), id + ": kein Rastplatz und keine Bucht mittendrin")
		var calm: float = {"pass": 38.0, "ice": 30.0, "bed": 40.0}.get(id, 50.0)
		var lane := 2.4
		jumps.to(g, from - 40.0, lane)
		var r := ride(end + 20.0, calm, lane)
		check(g.s >= end and g.state == 2 and r[2] <= 0, "%s: mit %d km/h heil hinüber in %.0f s, Abweichung %.1f m, Schaden %s" % [id, calm, r[0], r[1], r[2]])
		match id:
			"ice":
				jumps.to(g, from + 100.0, 0.0)
				g._find_surface()
				var road: String = g.surface
				jumps.to(g, from + 100.0, 25.0)
				g._find_surface()
				check(road == "snow" and g.surface == "ice" and g.track.ground(g.s, 25.0) == 0.0, "ice: Spur geräumt, daneben blankes Eis")
				g.vel = Track.side(g.head) * 14.0
				for n in 400:
					quiet()
					g._simulate(DT)
				check(absf(g.lat) < Places.ICE_WIDE, "ice: das Ufer hält das Auto auf, lat %.1f" % g.lat)
			"bed":
				jumps.to(g, from + 90.0, 2.0)
				g._find_surface()
				check(g.surface == "wet" and g._water > 0.2 and g._water < 0.6, "bed: Wasser %.2f tief" % g._water)
			"hang":
				var big := 0.0
				var small := 0.0
				for n in 120:
					big = maxf(big, absf(Places.push(t, from + n, 22.0)))
					small = maxf(small, absf(Places.push(t, from + n, 6.0)))
				check(big > 1.0 and small < 0.3, "hang: schnell schwankt sie %.1f, langsam %.1f" % [big, small])
			"dam", "coast":
				check(Places.wet(t.main, f["i"] + 10, f["side"]) and t.main.level[f["i"] + 2] == t.main.level[f["i"] + f["len"] - 2], id + ": Wasser liegt eben")
			"mine":
				check(t.roofed(from + 60.0) and not t.roofed(from - 20.0), "mine: unter Tage")
			"pass":
				var up: float = t.main.pos[f["i"] + f["len"]].y - t.main.pos[f["i"]].y
				var turns := 0
				var last := 0.0
				for i in range(f["i"], f["i"] + f["len"]):
					if absf(t.main.curve[i]) > 0.018 and signf(t.main.curve[i]) != last:
						last = signf(t.main.curve[i])
						turns += 1
				check(up > 18.0 and turns >= 3, "pass: %.0f m hinauf, %d Kehren" % [up, turns])
		# Gegen die Brüstung darf man nicht hindurch.
		if Places.RIM.has(id):
			jumps.to(g, from + 60.0, 2.0)
			g.vel = Track.side(g.head) * 9.0
			for n in 90:
				quiet()
				g._simulate(DT)
			check(absf(g.lat) < Track.EDGE and g._fall == 0.0, "%s: der Rand hält, lat %.1f" % [id, g.lat])
	# Wie oft begegnet man ihnen auf 30 km?
	g._new_run(run_seed + 40)
	g.state = 2
	var met := {}
	var signs := 0
	var fork := -1
	while g.s < 30000.0:
		jumps.to(g, g.s + 60.0, 4.0)
		for q in g.track.perils:
			if q["kind"] == "place":
				met[q["i"]] = q["task"]
		if g.track.alt and g.track.fork_at != fork:
			fork = g.track.fork_at
			for st: Dictionary in [g.track._state, g.track._alt_state]:
				signs += 1 if Track.ROADS.has(st["style"]) else 0
	var kinds := {}
	for id: String in met.values():
		kinds[id] = kinds.get(id, 0) + 1
	check(met.size() >= 9 and kinds.size() >= 5, "auf 30 km %d besondere Strecken %s, %d Schilder" % [met.size(), kinds, signs])
	print("STRECKEN OK" if bad == 0 else "STRECKEN FEHLER %d" % bad)
	quit(1 if bad else 0)
