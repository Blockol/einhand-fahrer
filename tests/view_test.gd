extends SceneTree
## Aussichtspunkte: wie oft sie kommen, ob man hinauf und wieder zurück fahren kann, das Tal davor und die Aussichtskamera.
## Aufruf: godot --headless --path . -s tests/view_test.gd -- <seed>
const DT := 1.0 / 60.0
var g: Node
var bad := 0


func check(ok: bool, text: String) -> void:
	print("ok    " if ok else "FEHLT ", text)
	bad += 0 if ok else 1


func quiet() -> void:
	g.traffic.clear()
	g.traffic._timer = 999.0
	g.traffic._special = 999.0
	g._item_timer = 999.0
	g.fuel = 100.0
	g.damage.fill(0)
	g.hurt.fill(0)


## Abstände, und ob die Straße dem Tal fern bleibt.
func _often(luck: int) -> void:
	var t := Track.new()
	t.setup(luck)
	var found := {}
	var sights := {}
	var crossed := 0
	while t.main.pos.size() < 9000:
		t._grow()
		t._clear_alt(t.main.pos.size() - Track.AHEAD)
		for f in t.perils:
			if f["kind"] == "view" and not found.has(f["i"]) and t.main.pos.size() > f["i"] + f["len"] + 130:
				found[f["i"]] = true
				sights[Lookout.which(f)] = true
				var mid: int = f["i"] + Lookout.LEN / 2
				var out := Track.side(t.main.head[mid])
				for k in range(maxi(mid - 150, 0), mid + 150):
					var d := t.main.pos[k] - t.main.pos[mid]
					# Dort steht das Tal sichtbar: weiter als 150 m rechts und nicht weit dahinter oder davor
					if d.dot(out) > 150.0 and absf(d.dot(Track.dir(t.main.head[mid]))) < 420.0:
						crossed += 1
		t.perils = t.perils.filter(func(f: Dictionary) -> bool: return f["i"] + f["len"] > t.main.pos.size() - 260)
	check(found.size() >= 5 and found.size() <= 18, "%d Aussichtspunkte auf 36 km, %s" % [found.size(), sights.keys()])
	check(crossed == 0, "Die Straße führt nie durch das Tal (%d)" % crossed)
	t.free()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var luck := int(args[0]) if args.size() else 1
	seed(luck)
	_often(luck)
	_often(luck + 50)
	var jumps: GDScript = load("res://tests/jumps.gd")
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
	# Eine leere Parkbucht ist nichts Besonderes mehr.
	jumps.bay(g, "empty")
	g.handbrake_on = true
	g.vel = Vector3.ZERO
	check(not g._at_view(), "Parkbuchten bieten keine Aussicht an")
	check(jumps.view(g, 4.0), "Aussichtspunkt gefunden")
	var f: Dictionary = g.track.peril("view", g.s, 0.0, 0.0)
	var t: Track = g.track
	check(t.lookout != null and t.lookout._steps.is_empty() and t.lookout.sight == Lookout.which(f), "Das Tal steht: " + Lookout.which(f))
	# Steilste Stelle auf Zufahrten und Platz, und der Platz ist eben
	var steep := 0.0
	for x in range(8, int(Lookout.LONG) - 8, 3):
		for l in range(10, 44, 2):
			if t.main.roam(t.index(f["i"] * Track.STEP + x), 1.0) < l + 2.0:
				continue
			var at: float = f["i"] * Track.STEP + x
			steep = maxf(steep, maxf(absf(t.ground(at, l + 1.0) - t.ground(at, l)), absf(t.ground(at + 1.0, l) - t.ground(at, l))))
	check(steep < 0.85, "Steilste Stelle %.2f" % steep)
	check(absf(t.ground(f["i"] * Track.STEP + 70.0, 40.0) - Lookout.HIGH) < 0.15 and t.ground(f["i"] * Track.STEP + 88.0, 47.0) > 2.5, "Der Platz liegt oben und eben")
	# Über die erste Zufahrt hinauf und über die zweite wieder hinunter
	jumps.to(g, f["i"] * Track.STEP + 10.0, 5.0)
	g.handbrake_on = false
	g.engine_on = true
	g._crank = 0.0
	g.gear = 1
	var goals: Array = [Vector2(33, 9), Vector2(45, 30), Vector2(75, 38), Vector2(100, 38), Vector2(131, 30), Vector2(143, 9), Vector2(165, 4)]
	var high := 0.0
	var time := 0.0
	while not goals.is_empty() and time < 60.0 and g.state == 2:
		quiet()
		time += DT
		var here := Vector2(g.s - f["i"] * Track.STEP, g.lat)
		var to: Vector2 = goals[0] - here
		if to.length() < 5.0:
			goals.pop_front()
			continue
		g.head = lerp_angle(g.head, t.heading(g.s) - atan2(to.y, to.x), 1.0 - exp(-5.0 * DT))
		g.vel = Track.dir(g.head) * 9.0
		g._simulate(DT)
		high = maxf(high, t.ground(g.s, g.lat))
	check(goals.is_empty() and high > 2.7, "Hinauf und zurück auf die Straße in %.0f s (%d übrig, lat %.1f, hoch %.1f)" % [time, goals.size(), g.lat, high])
	# Das Geländer hält
	jumps.to(g, f["i"] * Track.STEP + 110.0, 40.0)
	g.handbrake_on = false
	var far := 0.0
	for n in 120:
		quiet()
		g.head = t.heading(g.s) - PI / 2
		g.vel = Track.dir(g.head) * 7.0
		g._simulate(DT)
		far = maxf(far, g.lat)
	check(far < Lookout.RIM and g._fall == 0.0, "Das Geländer hält (%.1f)" % far)
	# Aussichtskamera
	jumps.to(g, f["i"] * Track.STEP + Lookout.MID + 9.0, 40.0)
	g.vel = Vector3.ZERO
	g.handbrake_on = true
	g.state = 2
	check(g._at_view() and g._outlook() > 1.0, "Aussicht wird angeboten, der Dunst lichtet sich")
	g._enter_scene()
	for n in 400:
		g._scene_camera(DT)
	var look: Vector3 = -g.cam.global_basis.z
	check(g.scenic and look.dot(Track.side(t.heading(g.s))) > 0.75 and g.cam.global_position.y > g.body.position.y + 4.0, "Die Kamera schaut ins Tal (%.2f)" % look.dot(Track.side(t.heading(g.s))))
	g._leave_scene()
	# Weit dahinter ist das Tal wieder weg.
	for n in 14:
		jumps.to(g, g.s + 50.0, 4.0)
	check(t.lookout == null or t._lookout_at != f["i"], "Danach wird aufgeräumt")
	print("AUSSICHTTEST OK" if bad == 0 else "AUSSICHTTEST: %d FEHLER" % bad)
	quit(0 if bad == 0 else 1)


func _initialize() -> void:
	_run()
