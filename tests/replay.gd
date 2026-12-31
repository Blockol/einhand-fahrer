extends SceneTree
## Prüft, dass ein später beigetretener Gast exakt dieselbe Strecke aufbaut wie der Host.


func _initialize() -> void:
	for sd in 12:
		var a := Track.new()
		root.add_child(a)
		a.setup(sd)
		var s := 120.0
		var rng := RandomNumberGenerator.new()
		rng.seed = sd
		var last := -1
		while s < 9000.0:
			s += rng.randf_range(0.2, 9.0)
			a.update(s)
			# An jeder Gabelung zufällig den linken Ast nehmen.
			if a.alt and a.fork_at != last and s > a.fork_at * 4.0 + 80.0:
				last = a.fork_at
				if rng.randf() < 0.6:
					a.choose(a.at(s, 0.0, true), s)
		var b := Track.new()
		root.add_child(b)
		b.setup(sd)
		b.replay(s, a.swaps)
		var n := mini(a.main.pos.size(), b.main.pos.size())
		var worst := 0.0
		for i in n:
			worst = maxf(worst, a.main.pos[i].distance_to(b.main.pos[i]))
		print("REPLAY seed=%d wechsel=%d punkte=%d/%d abweichung=%.4f %s" % [sd, a.swaps.size(), a.main.pos.size(), b.main.pos.size(), worst, "ok" if worst < 0.001 and a.stations.size() == b.stations.size() else "FEHLER"])
		a.free()
		b.free()
	quit()
