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
		check(r.aboard() and r._walker.visible and not r._man.visible and r._walker.speed > 1.0, kind + ": geht zur Tür")
		var wide := 0.0
		for n in 500:
			tick(1)
			wide = maxf(wide, r.door)
		check(r._man.get_parent() == g.cargo and r._man.visible and not r._walker.visible and wide > 0.9 and r.door == 0.0, kind + ": sitzt im Auto, die Tür war offen und ist wieder zu (%s %s %.2f %.2f board %.2f v %.2f)" % [r._man.visible, r._walker.visible, wide, r.door, r._board, g.vel.length()])
		r._told = -1
		r.now["nap"] = kind == "sleepy"
		if kind == "sleepy":
			# Er schnarcht bald nach dem Einschlafen und dann nur ab und zu, beim Wecken ist Ruhe.
			var times := 0
			var before: AudioStreamPlayer = null
			for n in 3600:
				r.now["nap"] = true
				r._breathe(DT)
				if is_instance_valid(r._rasp) and r._rasp != before:
					before = r._rasp
					times += 1
			check(times in [2, 3], "sleepy: schnarcht ab und zu (%d mal in einer Minute)" % times)
			r.now["nap"] = false
			r._breathe(DT)
			check(r._rasp == null, "sleepy: wach schnarcht er nicht")
			r.now["nap"] = true
		g.ui.hush()
		g.act("ask")
		check(r.aboard() and not r.now["nap"] and ("LINKS" if r.now["way"][0] < 0 else "RECHTS") in _said(), kind + ": sagt auf Anklicken noch einmal den Weg")
		# Steht die Gabelung schon kurz bevor, schliefe er von selbst nicht mehr ein.
		r.now["nap"] = kind == "sleepy"
		r._told = -1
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
					check(r.now["nap"] and r._told != g.track.fork_at, "sleepy: schläft vor der Gabelung (%s, told %d, Gabelung %d, s %.0f)" % [r.now, r._told, g.track.fork_at, g.s])
					g._horn()
				tick(3)
				check(r._told == g.track.fork_at, kind + ": sagt an der Gabelung Bescheid"))
			check(r.now["n"] == n + 1 and r.now["good"] == n + 1, "%s: richtig abgebogen (%s)" % [kind, r.now])
		var cash: int = g.money
		g.handbrake_on = true
		Jumps.straight(g)
		tick(80)
		check(not r.aboard() and g.money == cash + 6, "%s: steigt aus und zahlt (%d, Art %d, Gebiet %d, Tempo %.1f, Gleise %s, %s)" % [kind, g.money - cash, g.track.main.mark[g.track.index(g.s)], g.track.main.field[g.track.index(g.s)], g.vel.length(), g.track.on_rails(g.s, g.s), r.now])
		check(not g.jobs.has("map"), kind + ": Karte ist weg")
	_steered()
	print("ANHALTER ", "OK" if bad == 0 else "FEHLER %d" % bad)
	quit(bad)


func _said() -> String:
	return g.ui._toast_text.text


## Wirklich gefahrene Gabelungen: Das Auto bleibt auf seiner Spur und biegt ab, das Urteil muss zu der Seite passen, auf der es landet.
func _steered() -> void:
	var t: Track = g.track
	var wrong := 0
	var all := 0
	for n in 10:
		for k in 500:
			if t.alt and t.fork_at * Track.STEP - g.s < 330.0 and t.fork_at * Track.STEP - g.s > 60.0:
				break
			Jumps.to(g, g.s + 40.0, 4.0)
		if not t.alt:
			continue
		var want: int = 1 if n % 2 else -1
		var wish: int = 1 if n % 4 < 2 else -1
		r.now = {"kind": "plain", "i": 0, "st": 1, "way": [wish, 1], "n": 0, "good": 0, "fork": -1, "nap": false, "fear": 0}
		var f := t.fork_at
		Jumps.to(g, f * Track.STEP - 40.0, 4.0)
		r._host(DT)
		var start_n: int = r.now["n"]
		for k in 2000:
			# In der Mitte des gewünschten Astes entlang, den Wechsel erledigt das Spiel selbst.
			var s: float = g.s + 0.4
			var p: Track.Path = t.main
			if t.alt and s > f * Track.STEP and t.taken() != want:
				p = t.alt
			var i := int(s / Track.STEP)
			g.pos = p.pos[i].lerp(p.pos[i + 1], s / Track.STEP - i)
			t.choose(g.pos, s)
			g.s = s
			t.update(s)
			r._host(DT)
			if int(r.now["n"]) != start_n:
				break
		all += 1
		if t.taken() != want or int(r.now["good"]) != int(want == wish):
			wrong += 1
			print("      gefahren ", want, " gelandet ", t.taken(), " gewollt ", wish, " ", r.now)
	check(all >= 8 and wrong == 0, "gefahrene Gabelungen richtig erkannt (%d von %d)" % [all - wrong, all])
