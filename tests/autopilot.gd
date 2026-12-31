extends SceneTree
## Fährt ohne Fenster lange Strecken und prüft Straße, Gabelungen, Rastplätze und Verkehr.
## Aufruf: godot --headless --path . -s tests/autopilot.gd -- <seed>

var game: Node
var seen := {}
var forks := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	seed(int(args[0]) if args.size() else 1)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	_run.call_deferred()


func _run() -> void:
	game.set_process(false)
	# Ungerade Läufe fahren den Bus.
	if int(OS.get_cmdline_user_args()[0]) % 2 == 1:
		game.save["best"] = 4000
		game._on_action("car", "van")
	game._on_action("start", null)
	game._on_action("drive", null)
	game.handbrake_on = false
	game.engine_on = true
	var t0 := Time.get_ticks_msec()
	var worst := 0
	var had := false
	var deaths := {}
	var kinds := {}
	var ticks := 0
	var mark := 0.0
	var mark_tick := 0
	while game.dist < 9000.0 and Time.get_ticks_msec() - t0 < 45000:
		ticks += 1
		game.fuel = 100.0
		if game.dist > mark + 5.0:
			mark = game.dist
			mark_tick = ticks
		elif ticks - mark_tick > 900:
			var near := []
			for o in game.track.obstacles:
				if o["pos"].distance_to(game.pos) < 8.0:
					near.append(o["name"])
			for c in game.traffic.cars:
				if absf(c["s"] - game.s) < 14.0:
					near.append([c["kind"], c["s"] - game.s, c["lat"], c["v"], c["stun"]])
			print("STECKT s=%.0f lat=%.1f v=%.1f kopf=%.2f inner=%.1f fork=%d i=%d state=%d nah=%s" % [game.s, game.lat, game.vel.length(), wrapf(game.head - game.track.heading(game.s), -PI, PI), game.track.main.inner[game.track.index(game.s)], game.track.fork_at, game.track.index(game.s), game.state, near])
			break
		var goal := 4.0
		var h: float = game.track.heading(game.s + 8.0)
		var want := wrapf(game.head - h, -PI, PI) + clampf((goal - game.lat) * 0.06, -0.4, 0.4)
		game.steer = clampf(want * 3.0, -2.2, 2.2)
		game.grabbed = "gas" if game.vel.length() < 21.0 else ""
		var a := Time.get_ticks_usec()
		game._simulate(1.0 / 30.0)
		worst = maxi(worst, Time.get_ticks_usec() - a)
		seen[game.track.biome_at(game.s)] = true
		for c in game.traffic.cars:
			kinds[c["kind"]] = true
		if game.track.alt and not had:
			forks += 1
		had = game.track.alt != null
		var line: float = absf(game.lat)
		if not is_finite(game.pos.x) or line > 40.0:
			printerr("FEHLER: Position ", game.pos, " lat ", game.lat)
			break
		if game.state == 5:
			var why: String = "Canyon" if game._fall > 0.0 else "Unfall"
			deaths[why] = deaths.get(why, 0) + 1
			game._revive()
			game.handbrake_on = false
			game.engine_on = true
		if game.damage.max() > 0:
			game.damage.assign([0, 0, 0, 0])
	print("ERGEBNIS dist=%d ticks=%d echt=%d ms schlimmster=%d us biome=%d gabeln=%d rast=%d verkehr=%s tode=%s" % [game.dist, ticks, Time.get_ticks_msec() - t0, worst, seen.size(), forks, game.track.stations.size(), kinds.keys(), deaths])
	quit()
