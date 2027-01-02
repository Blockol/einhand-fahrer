extends SceneTree
## Prüft die Flugstrecke: hinüberkommen, Münzen, Hindernisse, verbogene Flügel, Reparatur, Absturz und Weiterfahren.
## Aufruf: godot --headless --path . -s tests/sky_test.gd -- <seed>
const DT := 1.0 / 60.0
const Jumps := preload("res://tests/jumps.gd")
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


func start() -> void:
	Jumps.sky(g, Track.RAIL_HIGH - 20)
	g.state = 2
	g.handbrake_on = false
	g.engine_on = true
	g.fuel = 100.0
	g.fly = 0.0
	g.climb = 0.0
	g.bent = 0
	g._coins = 0
	g._doom = ""
	g._fall = 0.0
	g.steer = 0.0
	g.vel = Track.dir(g.head) * 20.0
	for o: Dictionary in g.track.sky_items():
		o["got"] = false


## how: "coins" fliegt den Münzen nach, "none" tut nichts, "dive" bremst nur, "hit" steuert auf Hindernisse zu.
## late: Reaktionszeit, sloppy: wie ungenau die Hand ist.
func glide(how: String, late := 0.25, sloppy := 0.25) -> Dictionary:
	var out := {"coins": 0, "time": 0.0, "bent": 0, "jump": 0.0, "max": 0.0}
	var seen: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var error := 0.0
	var hand := ""
	var move := 0.0
	while g.state == 2 and out["time"] < 60.0 and (g.s < (g.track.main.rail + g.track.main.past(Track.RAIL_LOW) + 8) * Track.STEP or g.fly > 0.0):
		quiet()
		out["time"] += DT
		var n: float = g.s / Track.STEP - g.track.main.rail
		var aim: Variant = null
		for o: Dictionary in g.track.sky_items():
			if (o["kind"] == "coin") == (how == "coins") and o["n"] > n + 0.5 and (aim == null or o["n"] < aim["n"]):
				aim = o
		g.grabbed = ""
		if g.airborne():
			seen.append([g.lat, g.fly])
			if seen.size() > int(late / DT):
				seen.pop_front()
			if rng.randf() < DT * 1.5:
				error = rng.randfn() * sloppy
			if how == "dive":
				g.grabbed = "brake"
			elif how != "none" and aim != null and n < g.track.main.past(Track.RAIL_LOW) - 30:
				var left := maxf((aim["n"] - n) * Track.STEP / 22.0, 0.35)
				var turn := clampf((aim["lat"] - seen[0][0]) / left / 21.0 * g.MAX_STEER * 1.15 + error, -g.MAX_STEER, g.MAX_STEER)
				var need: float = (aim["up"] - 0.5 - seen[0][1]) / left
				# Nur eine Hand: entweder lenken oder ein Pedal, und das Umgreifen kostet Zeit.
				move -= DT
				if move <= 0.0:
					var now := "wheel" if absf(turn - g.steer) * 2.2 >= absf(need - g.climb) else ("gas" if need > g.climb else "brake")
					if now != hand:
						move = 0.35
						hand = now
					else:
						g.grabbed = hand
				if g.grabbed == "wheel":
					g.steer = move_toward(g.steer, turn, 9.0 * DT)
			elif n >= g.track.main.past(Track.RAIL_LOW) - 30:
				g.grabbed = "gas" if g.fly < 0.5 else ""
		else:
			g.head = g.track.heading(g.s) + clampf(g.lat * 0.05, -0.2, 0.2)
			g.vel = Track.dir(g.head) * 20.0
		var was: Vector3 = g.pos
		var before: int = g._coins
		g._simulate(DT)
		out["coins"] += maxi(g._coins - before, 0)
		out["bent"] = maxi(out["bent"], g.bent)
		out["max"] = maxf(out["max"], absf(g.lat))
		# Ab 2,5 km rückt die Welt zurück zum Nullpunkt, das ist kein Sprung.
		if (g.pos - was).length() < 200.0:
			out["jump"] = maxf(out["jump"], (g.pos - was).length())
	return out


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
	g.state = 2
	check(g.track.sky_from < 0, "ohne Flügel keine Flugstrecke")
	g.money = 50
	g.setup["wings"] = ""
	start()
	var t: Track = g.track
	check(t.main.sky and t.main.mark[t.main.rail + Track.RAIL_HIGH + 5] == 7, "mit Flügeln kommt eine Flugstrecke")
	var cash: int = g.money
	var r := glide("coins")
	print("      ", r, " Geld ", g.money - cash)
	check(g.state == 2 and g.fly == 0.0 and g._fall == 0.0, "den Münzen nach: heil gelandet")
	check(r["coins"] >= 5, "Münzen eingesammelt: %d von 18" % r["coins"])
	check(g.money - cash == r["coins"] / 2, "Geld für die Münzen")
	check(r["jump"] < 1.2, "keine Sprünge in der Bewegung (%.2f m)" % r["jump"])
	var fall: float = t.main.pos[t.main.rail + Track.RAIL_HIGH].y - t.main.pos[t.main.rail + t.main.past(Track.RAIL_LOW)].y
	check(fall > 15.0 and fall < 35.0, "drüben liegt die Straße %.0f m tiefer" % fall)
	check(r["time"] > 20.0 and r["time"] < 38.0, "Flug dauert %.0f Sekunden" % r["time"])
	start()
	var ahead: Dictionary = t.sky_items().filter(func(o: Dictionary) -> bool: return o["kind"] == "balloon" or o["r"] > 3.0)[0]
	Jumps.to(g, (t.main.rail + ahead["n"]) * Track.STEP - 12.0, ahead["lat"] + 1.0)
	g.fly = ahead["up"] - 2.0
	g.vel = Track.dir(g.head) * 22.0
	for k in 60:
		g._simulate(DT)
	check(g.bent == 3 and g._fall == 0.0, "harter Treffer verbiegt die Flügel (%d)" % g.bent)
	g.steer = 0.0
	g.bent = 3
	for k in 3:
		g._hit_wings()
	check(g.bent == 0, "durch Draufhauen wieder gerade")
	start()
	r = glide("none")
	print("      ", r, " ", g._doom)
	start()
	glide("dive")
	check(g.state != 2 and g._doom != "", "nur sinken endet im Tal: %s" % g._doom)
	g._revive()
	check(g.state == 2 and g.fly == 0.0 and g.track.main.mark[g.track.index(g.s)] != 7, "weiter im Tunnel davor")
	g.handbrake_on = false
	g.vel = Track.dir(g.head) * 20.0
	g._mercy = 0.0
	glide("coins")
	check(g.state == 2 and g.fly == 0.0, "zweiter Versuch gelingt")
	# Nach der Flugstrecke geht die Straße normal weiter.
	Jumps.to(g, (t.main.rail + t.main.past(Track.RAIL_END) + 40) * Track.STEP, 4.0)
	check(not g.airborne() and t.main.mark[t.index(g.s)] != 7 and t.main.slim[t.index(g.s)] == 0.0, "danach wieder Straße")
	_ready_in_time()
	print("SKYTEST ", "OK" if bad == 0 else "FEHLER %d" % bad)
	quit(bad)


## Bei flotter Anfahrt mit 30 Bildern je Sekunde steht alles, bevor man das Tunnelende sehen kann.
func _ready_in_time() -> void:
	g._new_run(7)
	g.state = 2
	Jumps.sky(g, 4)
	var t: Track = g.track
	var s: float = g.s
	var vista := INF
	var built := INF
	for k in 1200:
		s += 27.0 / 30.0
		t.update(s)
		if t.vista:
			t.vista._process(1.0 / 30.0)
		var n: float = s / Track.STEP - t.main.rail
		if vista == INF and t.vista and t.vista.visible and t.vista._steps.is_empty():
			vista = n
		var key: int = (t.main.rail + t.main.past(Track.RAIL_LOW) + 2) / Track.ROWS
		if built == INF and t._chunks.has(key) and not t._jobs.any(func(j: Array) -> bool: return int(j[2]) <= (key + 1) * Track.ROWS):
			built = n
		if n > Track.RAIL_HIGH:
			break
	# Ab welchem Wegpunkt ist das Ende durch die Kurve zu sehen?
	var sight := INF
	var out: Vector3 = t.main.pos[t.main.rail + Track.RAIL_HIGH]
	for n in range(Track.RAIL_TUNNEL - 10, Track.RAIL_HIGH):
		var eye: Vector3 = t.main.pos[t.main.rail + n]
		var free := true
		for q in range(n, Track.RAIL_HIGH):
			var i: int = t.main.rail + q
			var u := (t.main.pos[i] - eye).dot((out - eye).normalized())
			free = free and ((eye + (out - eye).normalized() * u) - t.main.pos[i]).length() < Track.EDGE
		if free:
			sight = n
			break
	print("      Tal fertig bei %.0f, drüben gebaut bei %.0f, Ende sichtbar ab %.0f" % [vista, built, sight])
	check(vista < sight and built < sight, "das Tal steht, bevor man es sieht")
