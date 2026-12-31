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
		for side: float in [-1.0, 1.0]:
			g.vel = Vector3.ZERO
			g.handbrake_on = true
			g._try_exit(side)
			check(g.stepping() and g.state == 4, car + ": Aussteigen beginnt nicht")
			run(0.6)
			check(absf(g.cockpit.doors[0 if side < 0.0 else 1].rotation.y) > 1.0 and g.cockpit.doors[1 if side < 0.0 else 0].rotation.y == 0.0, car + ": falsche Tür")
			run(1.2)
			var c: Vector3 = g.body.to_local(g.cam.global_position)
			check(not g.stepping() and c.x * side > 2.0 and not g.cockpit.visible and g.outside.visible, "%s: Kamera steht nach dem Aussteigen bei %s" % [car, c])
			check(g.cockpit.doors[0].rotation.y == 0.0 and g.cockpit.doors[1].rotation.y == 0.0, car + ": Tür bleibt offen")
			g._on_action("view", 0)
			run(1.0)
			g._enter_car()
			run(1.7)
			c = g.body.to_local(g.cam.global_position)
			check(g.state == 2 and not g.stepping() and c.distance_to(Cockpit.EYE) < 0.1 and g.cockpit.visible and not g.outside.visible, "%s: Kamera sitzt nach dem Einsteigen bei %s" % [car, c])
	print("Größter Abstand zur Mitte %.2f m" % worst)
	print("WERKSTATT OK" if bad == 0 else "WERKSTATT FEHLER")
	quit(0 if bad == 0 else 1)
