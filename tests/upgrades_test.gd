extends SceneTree
## Prüft die Teile aus Paket 2: Stufen, Driften, Windschatten, Sprungfedern, Fahrwerk.
## Aufruf: godot --headless --path . -s tests/upgrades_test.gd -- <seed>
const DT := 1.0 / 60.0
var g: Node
var bad := 0
var jumps: GDScript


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
	g.track.obstacles.clear()
	g.track.perils.clear()
	g.track.hazards.clear()
	g.track.falls.clear()
	g.track.deer.clear()


func fresh(v: float, lat := 4.0) -> void:
	jumps.straight(g, lat)
	quiet()
	g.state = 2
	g.engine_on = true
	g._crank = 0.0
	g.handbrake_on = false
	g.fuel = 100.0
	g.gear = 1
	g.steer = 0.0
	g.swing = 0.0
	g.damage.assign([0, 0, 0, 0])
	g.hurt.assign([0, 0, 0, 0])
	g.grabbed = "gas"
	g.head = g.track.heading(g.s)
	g.vel = Track.dir(g.head) * v


## Stark einlenken und halten: [größter Winkel, gedrehter Kurs, Resttempo, Drift in m]
func drift(kit: String) -> Array:
	g.setup["drift"] = kit
	fresh(21.0, 0.0)
	var from: float = atan2(-g.vel.x, -g.vel.z)
	var most := 0.0
	for n in 78:
		quiet()
		g.grabbed = "wheel"
		g.steer = 2.6
		# Auf freier Fläche rechnen, damit keine Leitplanke stört
		g.pos = g.track.at(g.s, 0.0)
		g._simulate(DT)
		most = maxf(most, absf(g._slant()))
	var course := absf(wrapf(atan2(-g.vel.x, -g.vel.z) - from, -PI, PI))
	return [most, course, g.vel.length(), g._drift]


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	seed(int(args[0]) if args.size() else 1)
	jumps = load("res://tests/jumps.gd")
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	while g._warming:
		await process_frame
	g.set_process(false)
	g._on_action("start", null)
	g._on_action("drive", null)
	# Stufen
	check(Parts.shown("drift1", g.setup) and not Parts.shown("drift2", g.setup), "Erst nur Stufe 1")
	var i: int = g.track.stations[0]["i"]
	jumps.station(g, Station.GARAGE)
	g.money = 50
	check(g._in_garage(), "Steht in der Werkstatt")
	g.act("buy", ["drift2"])
	check(g.setup["drift"] == "" and g.money == 50, "Stufe 2 gibt es nicht ohne Stufe 1")
	g.act("buy", ["drift1"])
	check(g.setup["drift"] == "drift1" and g.money == 43 and Parts.shown("drift2", g.setup) and not Parts.shown("drift1", g.setup), "Nach Stufe 1 kommt Stufe 2")
	g.act("buy", ["drift2"])
	g.act("glow", [2])
	check(g.setup["drift"] == "drift2" and g.setup["glow"] == "green", "Stufe 2 mit eigener Farbe")
	# Driften
	var plain := drift("")
	var one := drift("drift1")
	var two := drift("drift2")
	print("      ohne %s, I %s, II %s" % [plain, one, two])
	check(plain[0] < 0.15 and one[0] > 0.25 and one[0] < 0.75 and two[0] > one[0] and two[0] < 0.95, "Driftwinkel wächst mit der Stufe und bleibt beherrschbar")
	check(one[1] > plain[1] * 0.8 and two[2] > 12.0, "Im Drift kommt man noch um die Kurve und bleibt schnell")
	g.grabbed = ""
	for n in 90:
		quiet()
		g.steer = 0.0
		g.pos = g.track.at(g.s, 0.0)
		g._simulate(DT)
	check(absf(g._slant()) < 0.05 and absf(g.swing) < 0.1, "Losgelassen fängt sich das Auto (%.2f)" % g._slant())
	g.setup["drift"] = "drift2"
	g.money = 0
	g._drift_bank = 0.0
	g._drift = 150.0
	g._drift_t = 0.0
	for n in 60:
		g._count_drift(DT)
	check(g.money == 2, "150 m Drift bringen $2 (%d)" % g.money)
	g.setup["drift"] = ""
	# Windschatten
	var speeds := []
	for part: String in ["", "wing1", "wing2"]:
		g.setup["spoiler"] = part
		fresh(24.0, 4.0)
		var c: Dictionary = g.traffic.spawn("normal", g.s + 15.0, 4.0, 24.0, 1, "sedan")
		for n in 150:
			c["s"] = g.s + 15.0
			c["lat"] = g.lat
			c["v"] = 24.0
			c["alt"] = false
			g.track.obstacles.clear()
			g.head = g.track.heading(g.s)
			g.vel = Track.dir(g.head) * g.vel.length()
			g.grabbed = "gas"
			g._simulate(DT)
		speeds.append(g.vel.length())
	check(speeds[1] > speeds[0] + 0.8 and speeds[2] > speeds[1] + 0.3, "Windschatten zieht (%.1f, %.1f, %.1f m/s)" % speeds)
	var left: float = g.draft
	quiet()
	for n in 60:
		quiet()
		g._simulate(DT)
	check(left > 0.5 and g.draft > 0.2 and g.draft < left, "Stufe II: Der Schwung klingt langsam ab (%.2f auf %.2f)" % [left, g.draft])
	g.setup["spoiler"] = ""
	# Sprungfedern
	for part: String in ["spring1", "spring2"]:
		g.setup["springs"] = part
		g._spring = 0.0
		fresh(18.0)
		var rock := {"pos": g.track.at(g.s + 14.0, 4.0), "head": 0.0, "half": Vector2(1.0, 0.8), "name": "die Felsen", "i": g.track.index(g.s + 14.0)}
		var top := 0.0
		for n in 110:
			quiet()
			g.track.obstacles.append(rock)
			if n == 20:
				g.act("hop")
			g.head = g.track.heading(g.s)
			g.vel = Track.dir(g.head) * 18.0
			g._simulate(DT)
			g._present(DT)
			top = maxf(top, g._hop)
		check(g.damage.max() == 0 and top > (1.2 if part == "spring1" else 1.9) and g._hop == 0.0, "%s trägt über den Felsen (%.1f m)" % [part, top])
		var wait: float = g._spring
		g.act("hop")
		check(wait > 0.0 and g._hop == 0.0, "Danach laden die Federn nach (%.0f s)" % wait)
	# Fahrwerk
	g.setup["springs"] = ""
	var grips := []
	var from := 0.0
	for mode: Array in [["", ""], ["lift", ""], ["lift", "high"]]:
		g.setup["chassis"] = mode[0]
		g.setup["ride"] = mode[1]
		fresh(20.0)
		# Immer dieselbe Stelle, sonst entscheidet das Gefälle.
		if grips.is_empty():
			from = g.s
		jumps.to(g, from, 4.0)
		g.vel = Track.dir(g.head) * 20.0
		for n in 90:
			quiet()
			g.track.hazards.append({"kind": "mud", "s": g.s, "lat": g.lat, "len": 30.0, "wid": 6.0, "used": true})
			g.head = g.track.heading(g.s)
			g._simulate(DT)
		grips.append(g.vel.length())
	check(grips[2] > grips[0] + 2.0 and absf(grips[1] - grips[0]) < 1.0, "Hoch kommt es durch den Schlamm (%.1f, %.1f, %.1f m/s)" % grips)
	g.setup["ride"] = ""
	g.act("ride")
	check(g.setup["ride"] == "high", "Kippschalter stellt um")
	g.setup["ride"] = ""
	g.setup["chassis"] = ""
	# Bremsen: jede Stufe steht früher, auf derselben Stelle gemessen.
	check(Parts.shown("brake1", g.setup) and not Parts.shown("brake2", g.setup), "Erst nur die Sportbremsen")
	var ways := []
	for part: String in ["", "brake1", "brake2"]:
		g.setup["brakes"] = part
		fresh(24.0)
		jumps.to(g, from, 4.0)
		g.vel = Track.dir(g.head) * 24.0
		g.grabbed = "brake"
		var way := 0.0
		for n in 400:
			quiet()
			g.head = g.track.heading(g.s)
			g._simulate(DT)
			way += g.vel.length() * DT
			if g.vel.length() < 0.2:
				break
		ways.append(way)
	check(ways[1] < ways[0] * 0.82 and ways[2] < ways[1] * 0.86 and ways[2] > 5.0, "Bremsweg aus 86 km/h wird kürzer (%.1f, %.1f, %.1f m)" % ways)
	g.grabbed = ""
	g.setup["brakes"] = ""
	# Bremsdrift: Heck herumreißen, dann Bremse statt Lenkrad. Die Kurve wird enger, als wenn man nur loslässt oder weiterlenkt.
	for kit: String in ["drift1", "drift2"]:
		var bends := {}
		for how: String in ["los", "lenken", "bremse"]:
			g.setup["drift"] = kit
			fresh(24.0)
			jumps.to(g, from, 4.0)
			g.vel = Track.dir(g.head) * 24.0
			var was := 0.0
			var turned_by := 0.0
			var way := 0.0
			var angle := 0.0
			for n in 120:
				quiet()
				g.grabbed = "wheel" if n < 40 or how == "lenken" else ("brake" if how == "bremse" else "")
				g.brake = 1.0 if g.grabbed == "brake" else 0.0
				if g.grabbed == "wheel":
					g.steer = -g.MAX_STEER * 0.8
				was = atan2(-g.vel.x, -g.vel.z)
				g._drive(DT)
				if n >= 40:
					turned_by += absf(wrapf(atan2(-g.vel.x, -g.vel.z) - was, -PI, PI))
					way += g.vel.length() * DT
					if g.vel.length() > 6.0:
						angle = maxf(angle, absf(atan2(g.vel.dot(Track.side(g.head)), g.vel.dot(Track.dir(g.head)))))
			bends[how] = way / maxf(turned_by, 0.001)
			if how == "bremse":
				check(angle > 0.5 and angle < 1.15 and g.vel.length() > 4.2, "%s: im Bremsdrift steht das Heck weit draußen (%.0f°, noch %.0f km/h)" % [kit, rad_to_deg(angle), g.vel.length() * 3.6])
		check(bends["bremse"] < bends["lenken"] * 0.85 and bends["bremse"] < bends["los"] * 0.85, "%s: Bremsen zieht den Drift enger (Halbmesser %.0f m, nur lenken %.0f m, loslassen %.0f m)" % [kit, bends["bremse"], bends["lenken"], bends["los"]])
	g.brake = 0.0
	g.setup["drift"] = ""
	# Handling: dieselbe Kurve wird mit jeder Stufe enger, und ein Schleudern klingt schneller ab.
	check(Parts.shown("sway1", g.setup) and not Parts.shown("sway2", g.setup), "Erst nur die Stabilisatoren")
	var turned := []
	var spun := []
	for part: String in ["", "sway1", "sway2"]:
		g.setup["sway"] = part
		fresh(24.0)
		jumps.to(g, from, 4.0)
		g.vel = Track.dir(g.head) * 24.0
		var start: float = g.head
		for n in 45:
			quiet()
			g.grabbed = "wheel"
			g.steer = g.MAX_STEER * 0.6
			g._drive(DT)
		turned.append(absf(wrapf(g.head - start, -PI, PI)))
		fresh(24.0)
		jumps.to(g, from, 4.0)
		g.vel = Track.dir(g.head) * 24.0
		g.swing = 0.8
		for n in 24:
			quiet()
			g._drive(DT)
		spun.append(absf(g.swing))
	check(turned[1] > turned[0] * 1.07 and turned[2] > turned[1] * 1.06, "Kurven werden mit jeder Stufe enger (%.2f, %.2f, %.2f)" % turned)
	check(spun[1] < spun[0] * 0.85 and spun[2] < spun[1] * 0.85, "Schleudern klingt schneller ab (%.2f, %.2f, %.2f)" % spun)
	g.setup["sway"] = ""
	g.grabbed = ""
	# Benzinstrahl: beim Zapfhahn zu sehen, solange es läuft, danach nicht mehr.
	g.held = {"kind": "nozzle"}
	g._drink_t = 0.25
	check(g._fuelling(), "Aus dem Zapfhahn läuft Benzin")
	g.held = {}
	check(not g._fuelling(), "Losgelassen läuft nichts mehr")
	print("TEILETEST OK" if bad == 0 else "TEILETEST: %d FEHLER" % bad)
	quit(0 if bad == 0 else 1)
