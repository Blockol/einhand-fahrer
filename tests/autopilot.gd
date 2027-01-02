extends SceneTree
## Fährt ohne Fenster lange Strecken und prüft Straße, Gabelungen, Rastplätze und Verkehr.
## Aufruf: godot --headless --path . -s tests/autopilot.gd -- <seed>

var game: Node
var seen := {}
var forks := 0
var met := {}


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
		# Nach einem Bach springt der Motor wieder an, wie mit dem Zündschlüssel.
		game.engine_on = true
		if game.dist > mark + 5.0:
			mark = game.dist
			mark_tick = ticks
		elif ticks - mark_tick in [300, 600]:
			# Vor dem Hindernis festgefahren: ein Stück zurücksetzen.
			game.s -= 22.0
			game.pos = game.track.at(game.s, game.lat)
			game.vel = Vector3.ZERO
			game.traffic.clear()
		elif ticks - mark_tick > 900:
			var near := []
			for o in game.track.obstacles:
				if o["pos"].distance_to(game.pos) < 8.0:
					near.append(o["name"])
			for c in game.traffic.cars:
				if absf(c["s"] - game.s) < 14.0:
					near.append([c["kind"], c["s"] - game.s, c["lat"], c["v"], c["stun"]])
			print("STECKT bei ", game.track.perils.filter(func(q: Dictionary) -> bool: return absf(q["i"] * Track.STEP - game.s) < 80.0), " motor ", game.engine_on)
			print("STECKT s=%.0f lat=%.1f v=%.1f kopf=%.2f inner=%.1f fork=%d i=%d state=%d nah=%s" % [game.s, game.lat, game.vel.length(), wrapf(game.head - game.track.heading(game.s), -PI, PI), game.track.main.inner[game.track.index(game.s)], game.track.fork_at, game.track.index(game.s), game.state, near])
			break
		var goal := 4.0
		var cap := 21.0
		for p in game.track.perils:
			var ahead: float = p["i"] * Track.STEP - game.s
			var behind: float = -ahead - p["len"] * Track.STEP
			if behind > 8.0 or ahead > 90.0:
				continue
			if behind > 0.0:
				if not p.has("seen"):
					p["seen"] = true
					met[p["kind"]] = met.get(p["kind"], 0) + 1
			match p["kind"]:
				"rail":
					if p["t"] > 0.0 and p["t"] < Perils.TRAIN_GONE + 2.0 and ahead > 8.0 and ahead < 55.0:
						cap = 0.0 if ahead < 14.0 else 7.0
				"cows":
					if Perils.blocked(p) and ahead > 0.0 and ahead < 65.0:
						cap = 0.0 if ahead < 16.0 else 8.0
						if ahead < 40.0 and p["t"] <= 0.0:
							game.act("horn")
				"place":
					if ahead < 30.0:
						cap = {"ice": 9.0, "pass": 10.0, "hang": 10.0, "bed": 11.0}.get(p["task"], 14.0)
				"ford":
					cap = 11.0 if absf(ahead) < 30.0 else cap
				"bridge":
					if ahead < 45.0:
						goal = 0.0
						cap = 13.0
				"mist":
					var w := Perils.wreck(p)
					if w.x - game.s < 60.0 and w.x - game.s > -6.0:
						goal = 6.3 if w.y < 4.0 else 1.9
						cap = 13.0
		var q: int = game.track.index(game.s + 24.0)
		if game.track.main.slim[q] > 0.0 and game.track.main.mark[q] != 2:
			# Enges Stück oder Gleise
			goal = 2.5 if game.track.main.slim[q] > 4.0 and game.track.main.mark[q] < 4 else 0.0
			cap = 13.0 if goal > 0.0 else 9.0
			if goal == 0.0 and game.track.main.mark[game.track.index(game.s)] >= 5:
				met["hoch"] = met.get("hoch", 0) + 1
		if game.track.obstacles.any(func(o: Dictionary) -> bool: return o["pos"].distance_to(game.pos) < 60.0):
			var free := free_lane(goal)
			if free != goal:
				goal = free
				cap = minf(cap, 9.0)
		if game.vel.length() > cap:
			game.vel = game.vel.move_toward(Vector3.ZERO, 0.4)
		var h: float = game.track.heading(game.s + 8.0)
		var want := wrapf(game.head - h, -PI, PI) + clampf((goal - game.lat) * 0.06, -0.4, 0.4)
		game.steer = clampf(want * 3.0, -2.2, 2.2)
		game.grabbed = "gas" if game.vel.length() < cap else ""
		var a := Time.get_ticks_usec()
		game._simulate(1.0 / 30.0)
		game.events.update(1.0 / 30.0)
		game.perils.update(1.0 / 30.0)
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
	print("EREIGNISSE ", met)
	quit()


## Spur, auf der in den nächsten 45 Metern nichts im Weg steht.
func free_lane(first: float) -> float:
	for lane: float in [first, 4.0, 2.1, 6.2, 0.0, -2.1, -4.2, -6.2]:
		var ok := true
		for n in range(-2, 16):
			var s: float = game.s + n * 3.0
			var at: Vector3 = game.track.at(s, lane)
			for o in game.track.obstacles:
				if ok and at.distance_to(o["pos"]) < 16.0:
					ok = Traffic.overlap(Vector2(at.x, at.z), game.track.heading(s), game._half() + Vector2(0.35, 0.0), Vector2(o["pos"].x, o["pos"].z), o["head"], o["half"]) == Vector2.ZERO
		if ok:
			return lane
	return first
