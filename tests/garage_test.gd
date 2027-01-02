extends SceneTree
## Fährt mit beiden Autos schief und versetzt in die Werkstatt, steigt links und rechts aus und wieder ein.
## Aufruf: godot --headless --path . -s tests/garage_test.gd
const DT := 1.0 / 60.0
var g: Node
var bad := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, text: String) -> void:
	bad += 0 if ok else 1
	if not ok:
		print("FEHLT ", text)


func run(sec: float) -> void:
	for n in int(sec / DT):
		g._process(DT)


func local(at: Vector3) -> Vector3:
	var i: int = g.track.stations[0]["i"]
	return Transform3D(Basis(Vector3.UP, g.track.main.head[i]), g.track.main.pos[i]).affine_inverse() * at - Station.GARAGE


func _run() -> void:
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	while g._warming:
		await process_frame
	g.set_process(false)
	g.save["best"] = 9000
	var worst := 0.0
	for car: String in ["wagon", "van"]:
		g._on_action("car", car)
		g._on_action("start", null)
		g._on_action("drive", null)
		for x: float in [-4.5, -2.0, 0.0, 2.0, 4.5]:
			for a: float in [-0.35, 0.0, 0.35]:
				# Wer an der Einfahrt vorbeizielt, wird nicht hineingezogen.
				if absf(x - tan(a) * 8.7) > 4.5:
					continue
				load("res://tests/jumps.gd").station(g, Station.GARAGE + Vector3(x, 0, 13.5))
				var i: int = g.track.stations[0]["i"]
				g.head = g.track.main.head[i] + a
				g.traffic.clear()
				g.state = 2
				g.handbrake_on = false
				g.damage.fill(0)
				g.hurt.fill(0)
				for st in g.track.stations:
					st["gate"] = 1.0
					st["up"] = true
				var tag := "%s versetzt %.1f schief %.2f" % [car, x, a]
				for n in 400:
					if local(g.pos).z < 1.0:
						break
					g.vel = Track.dir(g.head) * 5.0
					g._process(DT)
				var d := local(g.pos)
				worst = maxf(worst, absf(d.x))
				check(d.z < 1.05 and absf(d.x) < 1.0 and g.damage.max() == 0, tag + ": steht bei %s, Schaden %s" % [d, g.damage])
				check(absf(wrapf(g.head - g.track.main.head[i], -PI, PI)) < 0.3, tag + ": steht schräg")
		for speed: float in [2.0, 6.0, 12.0]:
			for back: bool in [false, true]:
				load("res://tests/jumps.gd").station(g, Station.GARAGE + Vector3(0.3, 0, 12.0))
				var i: int = g.track.stations[0]["i"]
				g.head = g.track.main.head[i] + (PI if back else 0.0)
				g.traffic.clear()
				g.handbrake_on = false
				g.damage.fill(0)
				var go := Track.dir(g.track.main.head[i])
				g.vel = go * speed
				g.engine_on = true
				g.gear = -1 if back else 1
				var hardest := 0.0
				for n in 900:
					if g.handbrake_on:
						break
					var was: float = g.vel.length()
					# Wer unterwegs stehen bleibt, gibt wieder Gas.
					if was < 0.8 and local(g.pos).z - g._half().y - Station.BENCH > 1.6:
						g.vel = go * 1.5
						was = 1.5
					g._process(DT)
					hardest = maxf(hardest, (was - g.vel.length()) / DT)
				run(0.5)
				var d := local(g.pos)
				var gap: float = d.z - g._half().y - Station.BENCH
				var tag := "%s mit %.0f m/s%s" % [car, speed, " rückwärts" if back else ""]
				check(g.handbrake_on and gap > 0.6 and gap < 1.1 and g.vel.length() < 0.05 and g.damage.max() == 0 and g._in_garage(), tag + ": Abstand zur Bank %.2f, Handbremse %s" % [gap, g.handbrake_on])
				if speed < 12.0:
					check(hardest < 36.0, tag + ": bremst zu hart, %.0f" % hardest)
				# Drinnen bleibt die Scheibe, wie sie war.
				var sky: String = g.weather.kind
				var glass: Vector3 = g.cockpit.totals
				for kind: String in ["rain", "snow", "dust"]:
					g.weather.kind = kind
					g._update_glass(1.0)
				check(g.cockpit.totals == glass, tag + ": Scheibe wird drinnen schmutzig")
				g.weather.kind = sky
				# Die Handbremse muss sich danach lösen lassen, und hinaus geht es ungehindert.
				g.act("handbrake", [0.0])
				run(0.4)
				check(not g.handbrake_on, tag + ": Handbremse geht von selbst wieder zu")
				for n in 90:
					g.vel = -go * 4.0
					g._process(DT)
				check(local(g.pos).z > d.z + 4.0, tag + ": kommt nicht mehr hinaus")
				load("res://tests/jumps.gd").station(g, Station.GARAGE)
				g.head = g.track.main.head[i]
		for side: float in [-1.0, 1.0]:
			g.vel = Vector3.ZERO
			g.handbrake_on = true
			g._try_exit(side)
			check(g.stepping() and g.state == 4, car + ": Aussteigen beginnt nicht")
			run(0.6)
			check(absf(g.cockpit.doors[0 if side < 0.0 else 1].rotation.y) > 1.0 and g.cockpit.doors[1 if side < 0.0 else 0].rotation.y == 0.0, car + ": falsche Tür")
			run(1.5)
			var c: Vector3 = g.body.to_local(g.cam.global_position)
			check(not g.stepping() and c.x * side > 2.0 and not g.cockpit.visible and g.outside.visible, "%s: Kamera steht nach dem Aussteigen bei %s" % [car, c])
			check(g.cockpit.doors[0].rotation.y == 0.0 and g.cockpit.doors[1].rotation.y == 0.0, car + ": Tür bleibt offen")
			g._on_action("view", 0)
			run(1.0)
			g._enter_car()
			run(2.1)
			c = g.body.to_local(g.cam.global_position)
			check(g.state == 2 and not g.stepping() and c.distance_to(Cockpit.EYE) < 0.1 and g.cockpit.visible and not g.outside.visible, "%s: Kamera sitzt nach dem Einsteigen bei %s" % [car, c])
	_outside()
	print("Größter Abstand zur Mitte %.2f m" % worst)
	print("WERKSTATT OK" if bad == 0 else "WERKSTATT FEHLER")
	quit(0 if bad == 0 else 1)


## Tor und Lenkhilfe lassen in Ruhe, wer nicht in die Werkstatt will.
func _outside() -> void:
	var jumps: GDScript = load("res://tests/jumps.gd")
	# [Ort von der Halle aus, Richtung, Tor offen erwartet]
	for k: Array in [[Vector3(-20.5, 0, 5), "Straße", false], [Vector3(-14, 0, 20), "Auffahrt", false], [Vector3(-9, 0, 8), "links daneben", false], [Vector3(0, 0, 32), "weit davor", false], [Vector3(0, 0, 12), "vor dem Tor", true]]:
		_place(jumps, k[0], 0.0)
		g.handbrake_on = true
		for st in g.track.stations:
			st["gate"] = 0.0
			st["up"] = false
		run(2.5)
		var gate: float = g.track.stations[0]["gate"]
		check((gate > 0.5) == k[2], "Tor bei Auto %s: %.2f" % [k[1], gate])
	# Schnell darauf zu: Das Tor ist rechtzeitig offen.
	_place(jumps, Vector3(0, 0, 36), 0.0)
	g.track.stations[0]["gate"] = 0.0
	g.track.stations[0]["up"] = false
	for n in 400:
		if local(g.pos).z < 3.0:
			break
		if local(g.pos).z > 14.0:
			g.vel = Track.dir(g.head) * 11.0
		elif g.vel.length() < 2.0:
			g.vel = Track.dir(g.head) * 2.0
		g._process(DT)
	check(g.damage.max() == 0 and local(g.pos).z < 3.0, "Mit Tempo hinein: steht bei %s, Schaden %s" % [local(g.pos), g.damage])
	# Nach links an der Werkstatt vorbei: schräg gezielt, und selbst gelenkt aus der Mitte heraus.
	_place(jumps, Vector3(-3, 0, 12), 0.5)
	var from: float = g.head
	for n in 60:
		g.vel = Track.dir(g.head) * 5.0
		g._process(DT)
	check(absf(wrapf(g.head - from, -PI, PI)) < 0.05 and local(g.pos).x < -4.5, "Schräg vorbei wird umgelenkt: %.2f bei %s" % [g.head - from, local(g.pos)])
	_place(jumps, Vector3(0, 0, 12), 0.0)
	from = g.head
	for n in 60:
		g.steer = -g.MAX_STEER * 0.6
		g.vel = Track.dir(g.head) * 4.0
		g._process(DT)
	var with_help: float = wrapf(g.head - from, -PI, PI)
	check(with_help > 0.35, "Selbst nach links lenken kommt nicht durch: %.2f" % with_help)
	# Rückwärts hinaus: Ab dem Tor führt nichts mehr.
	_place(jumps, Vector3(1.5, 0, 7.5), 0.3)
	from = g.head
	for n in 40:
		g.vel = Track.dir(g.head) * -4.0
		g._process(DT)
	check(absf(wrapf(g.head - from, -PI, PI)) < 0.05, "Hinaus wird noch gelenkt: %.2f" % (g.head - from))


func _place(jumps: GDScript, at: Vector3, turn: float) -> void:
	jumps.station(g, Station.GARAGE + at)
	g.head = g.track.main.head[g.track.stations[0]["i"]] + turn
	var p: Vector2 = g.track.project(g.pos, g.s)
	g.s = p.x
	g.lat = p.y
	g.traffic.clear()
	g.state = 2
	g.steer = 0.0
	g.swing = 0.0
	g.vel = Vector3.ZERO
	g.handbrake_on = false
	g.engine_on = true
	g.gear = 1
	g.damage.fill(0)
	g.hurt.fill(0)
	for st in g.track.stations:
		st["gate"] = 1.0
		st["up"] = true
