extends SceneTree
## Prüft die Anhalter: mitnehmen, Ansagen, Schläfer wecken, Angst vor Tempo, Karte, Bezahlung.
## Aufruf: godot --headless --path . -s tests/rider_test.gd -- <seed>
const DT := 1.0 / 60.0
const Jumps := preload("res://tests/jumps.gd")
var g: Node
var r: Rider
var bad := 0
var _why := ""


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
		g._fall = 0.0
		g.fuel = 100.0
		g.damage.fill(0)
		g._simulate(DT)
		if g.state != 2 and g.death_text != _why:
			_why = g.death_text
			print("TOT   ", _why, " s %.0f lat %.1f fall %.1f mark %d" % [g.s, g.lat, g._fall, g.track.main.mark[g.track.index(g.s)]])
		r.update(DT)


## Zur nächsten Gabelung, dort links (-1) oder rechts (1) und bis der andere Ast verschwunden ist.
func fork(way: int, before: Callable) -> void:
	var t: Track = g.track
	for n in 400:
		if t.alt and t.fork_at * Track.STEP - g.s < 230.0:
			break
		Jumps.to(g, g.s + 40.0, 4.0)
		tick(2)
	tick(10)
	before.call()
	tick(10)
	var f := t.fork_at
	# Erst hinter der Gabelung wechseln, wo die Äste auseinander liegen.
	Jumps.to(g, (f + 40) * Track.STEP, 4.0)
	if way < 0:
		t.swaps.append(t.main.pos.size())
		t.swap()
		Jumps.to(g, g.s, 4.0)
	for n in 60:
		Jumps.to(g, g.s + 20.0, 4.0 if t.main.mark[t.index(g.s + 20.0)] == 0 else 0.0)
		tick(2)
		if t.fork_at != f:
			break
	tick(5)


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
	g.engine_on = true
	r = g.rider
	for kind: String in Rider.KINDS:
		r.reset()
		g.handbrake_on = true
		var found := false
		for n in 2500:
			Jumps.to(g, g.s + 40.0, 4.0)
			for b in g.track.bays:
				if r.waiting(b) == kind and b["i"] * Track.STEP > g.s + 50.0:
					found = true
					Jumps.to(g, b["i"] * Track.STEP + 2.0, Track.BAY_CAR)
					break
			if found:
				break
		r.reset()
		g.fuel = 100.0
		tick(10)
		check(found and not r.now.is_empty() and r.now["kind"] == kind and r._asked == r.now["i"], "%s: steht da und fragt (gefunden %s, %s, s %.0f, lat %.1f)" % [kind, found, r.now, g.s, g.lat])
		if r.now.is_empty():
			continue
		g._horn()
		tick(5)
		check(r.aboard() and r._man.get_parent() == g.cargo and r._man.visible, kind + ": sitzt im Auto")
		if kind == "map":
			check(g.jobs.has("map") and "1. Gabelung" in r.directions(), "map: Karte liegt im Auto")
		if kind == "timid":
			for n in 3:
				r._hurry = 0.0
				for k in 240:
					g.vel = Track.dir(g.head) * 28.0
					r._host(DT)
			g.vel = Vector3.ZERO
			check(r.now["st"] == 2 and r.now["fear"] == 3, "timid: will bei Raserei hinaus")
			var cash: int = g.money
			tick(70)
			check(r.now["st"] == 3 and g.money == cash, "timid: steigt ohne Bezahlung aus")
			continue
		var wish: Array = r.now["way"].duplicate()
		for n in 2:
			fork(wish[n], func() -> void:
				if kind == "sleepy":
					check(r.now["nap"] and r._told != g.track.fork_at, "sleepy: schläft vor der Gabelung")
					g._horn()
				tick(3)
				check(r._told == g.track.fork_at, kind + ": sagt an der Gabelung Bescheid"))
			check(r.now["n"] == n + 1 and r.now["good"] == n + 1, "%s: richtig abgebogen (%s)" % [kind, r.now])
		var cash: int = g.money
		g.handbrake_on = true
		Jumps.straight(g)
		tick(80)
		check(not r.aboard() and g.money == cash + 6, "%s: steigt aus und zahlt (%d)" % [kind, g.money - cash])
		check(not g.jobs.has("map"), kind + ": Karte ist weg")
	print("ANHALTER ", "OK" if bad == 0 else "FEHLER %d" % bad)
	quit(bad)
