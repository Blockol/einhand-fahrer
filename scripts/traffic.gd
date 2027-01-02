class_name Traffic
extends Node3D
## Verkehr mit unterschiedlichen Fahrweisen. Jedes Auto lebt in Streckenkoordinaten (s, lat).

const MAX_CARS := 15

var cars: Array[Dictionary] = []
var track: Track
var density := 1.0
var _timer := 1.0
var _ids := 0
var _special := 9.0
## Fahrzeuge, die auf die Fahrbahn der Spieler geraten, bleiben die Ausnahme.
var _danger := 70.0
var _rng := RandomNumberGenerator.new()
## Wie oft ein Fahrer hinter dem Spieler nicht aufpasst: sonst und bei grundloser Vollbremsung.
const DOZE := 0.05
const DOZE_SUDDEN := 0.35
## Faktor darauf, für Tests.
var careless := 1.0
var _pv := 0.0
var _ps := 0.0
var _slowing := 0.0
var _sudden := false
## So lange hat der Spieler noch einen guten Grund zu bremsen. Dann passen alle hinter ihm auf.
var _excuse := 0.0


func setup(t: Track) -> void:
	track = t
	_rng.randomize()


func clear() -> void:
	for c in cars:
		c["node"].queue_free()
	cars.clear()


func spawn(kind: String, s: float, lat: float, v: float, dir: int, type := "") -> Dictionary:
	if type == "":
		type = ["hatch", "hatch", "sedan", "sedan", "suv", "pickup", "van", "truck", "police", "monster"][_rng.randi() % 10]
	var node := MeshInstance3D.new()
	var variant := _rng.randi() % 4
	node.mesh = Cars.traffic(type, variant)
	_ids += 1
	add_child(node)
	var axles := Cars.axles(type, node)
	var on_alt := track.alt != null and s > track.fork_at * Track.STEP and _rng.randf() < 0.5
	if track.alt and s > track.fork_at * Track.STEP:
		# Auf den alten Gleisen ist sonst niemand unterwegs.
		on_alt = (on_alt or track.main.rail == track.fork_at) and track.alt.rail != track.fork_at
	var c := {"id": _ids, "variant": variant, "kind": kind, "type": type, "s": s, "lat": lat, "goal": lat, "v": v, "cruise": v, "dir": dir, "node": node, "phase": _rng.randf() * TAU, "stun": 0.0, "ghost": 0.0, "spin": 0.0, "push": 0.0, "alt": on_alt, "half": Cars.TYPES[type]["half"], "pos": Vector3.ZERO, "head": 0.0, "honk": 0.0, "axles": axles, "rolled": s}
	cars.append(c)
	_place(c)
	return c


func update(delta: float, ps: float, plat: float, pv: float) -> void:
	_ps = ps
	_timer -= delta
	_special -= delta
	_danger -= delta
	_watch(delta, ps, plat, pv)
	var limit := track.main.pos.size() * Track.STEP - 30.0
	if _timer <= 0.0 and cars.size() < MAX_CARS:
		_timer = _rng.randf_range(1.2, 3.4) / density
		if _rng.randf() < 0.62:
			_try(func() -> void: spawn("normal", ps + 420.0, [-2.1, -6.2][_rng.randi() % 2], _rng.randf_range(13, 20), -1), ps + 420.0, limit)
		elif pv > 8.0:
			_try(func() -> void: spawn("normal", ps + 380.0, [2.1, 6.2][_rng.randi() % 2], _rng.randf_range(9, 14), 1), ps + 380.0, limit)
	if _special <= 0.0 and _alone(ps + 260.0):
		_special = 4.0
	if _special <= 0.0 and cars.size() < MAX_CARS + 3 and pv > 8.0:
		_special = _rng.randf_range(16, 32) / density
		if _danger <= 0.0:
			_danger = _rng.randf_range(80, 150)
			special(["wrong", "cross", "drunk", "drunk_own"][_rng.randi() % 4], ps, plat, pv)
		else:
			special(["overtake", "race"][_rng.randi() % 2], ps, plat, pv)
	for c: Dictionary in cars.duplicate():
		_drive(c, delta, ps, plat, pv)
		var d: float = c["s"] - ps
		if d < -130.0 or d > (280.0 if c["kind"] == "freddy" else 520.0) or c["s"] > limit or c.get("gone", false) or (c["alt"] and track.alt == null):
			c["node"].queue_free()
			cars.erase(c)


## Bremst der Spieler plötzlich, und hat er einen Grund dafür?
func _watch(delta: float, ps: float, plat: float, pv: float) -> void:
	_slowing = lerpf(_slowing, (_pv - pv) / maxf(delta, 0.001), 1.0 - exp(-8.0 * delta))
	_pv = pv
	_sudden = _slowing > 6.0
	_excuse = maxf(_excuse - delta, 0.0)
	if _reason(ps, plat, pv):
		_excuse = 3.0


## Nach einem Unfall nimmt jeder Rücksicht.
func excuse(time: float) -> void:
	_excuse = maxf(_excuse, time)


func _reason(ps: float, plat: float, pv: float) -> bool:
	var far := 35.0 + maxf(pv, 0.0) * 1.8
	for o in track.obstacles:
		var d: float = o["i"] * Track.STEP - ps
		if d > -8.0 and d < far:
			return true
	for list: Array in [track.falls, track.deer, track.works, track.ramps]:
		for w: Dictionary in list:
			var d: float = w["i"] * Track.STEP - ps
			if d > -float(w.get("len", 4)) * Track.STEP and d < far:
				return true
	for p in track.perils:
		var d: float = p["i"] * Track.STEP - ps
		if d > -float(p["len"]) * Track.STEP - 10.0 and d < far:
			return true
	for h in track.hazards:
		if h["s"] - ps > -h["len"] and h["s"] - ps < far and absf(h["lat"] - plat) < h["wid"] + 2.0:
			return true
	# Auch ein langsameres oder entgegenkommendes Auto auf der eigenen Spur ist ein Hindernis.
	for c in cars:
		var d: float = c["s"] - ps
		var closing: float = pv + _slowing - c["v"] * c["dir"]
		if not c["alt"] and d > 0.0 and absf(c["lat"] - plat) < 2.6 and d < 14.0 + maxf(closing, 0.0) * 3.0:
			return true
	return false


## Passt der Fahrer hinter dem Spieler gerade nicht auf? Gewürfelt wird einmal je Annäherung und einmal je Vollbremsung.
func _dozing(c: Dictionary, delta: float, dist: float, pv: float) -> bool:
	var left: float = maxf(c.get("doze", 0.0) - delta, 0.0)
	if not _sudden:
		c["judged"] = false
	if dist > 60.0:
		c["met"] = false
	if _excuse > 0.0:
		left = 0.0
	elif _sudden and not c.get("judged", false):
		c["judged"] = true
		if _rng.randf() < DOZE_SUDDEN * careless:
			left = 2.5
	elif not c.get("met", false) and dist < 16.0 + pv * 0.9 and c["v"] > pv + 2.0:
		c["met"] = true
		if _rng.randf() < DOZE * careless:
			left = 2.5
	c["doze"] = left
	return left > 0.0


## Solange die Spieler auf der Gleisstrecke sind, kommt ihnen niemand entgegen und niemand hinterher.
func _alone(s: float) -> bool:
	return track.alt == null and track.on_rails(minf(s, _ps) - 20.0, maxf(s, _ps) + 20.0)


func _try(f: Callable, s: float, limit: float) -> void:
	if s >= limit or _alone(s):
		return
	for c in cars:
		if absf(c["s"] - s) < 14.0:
			return
	f.call()


func special(kind: String, ps: float, plat: float, pv: float) -> void:
	var ahead := ps + 330.0
	match kind:
		"wrong":
			spawn("wrong", ahead, [2.1, 6.2][_rng.randi() % 2], 17.0, -1)
		"overtake":
			spawn("overtake", ps - 90.0, 2.1 if plat > 4.0 else 6.2, pv + 9.0, 1)
		"race":
			spawn("race", ps - 100.0, -2.1, pv + 13.0, 1, "sedan")
			spawn("race", ps - 108.0, 2.1 if plat > 4.0 else 6.2, pv + 14.0, 1, "hatch")
		"cross":
			spawn("cross", ps + 260.0, -6.2, 15.0, -1)
		"drunk":
			spawn("drunk", ahead, -2.1, 14.0, -1)
		"drunk_own":
			spawn("drunk", ps + 220.0, 4.0, 9.0, 1)


func _drive(c: Dictionary, delta: float, ps: float, plat: float, pv: float) -> void:
	c["phase"] += delta
	if track.main.rail >= 0 and not c["alt"] and track.on_rails(c["s"], c["s"]):
		# Alle anderen nehmen an der Gabelung die Straße.
		c["alt"] = track.alt != null
		c["gone"] = track.alt == null
	elif track.alt and track.alt.rail >= 0 and c["alt"] and c["s"] > (track.alt.rail + 16) * Track.STEP:
		c["alt"] = false
	c["ghost"] = maxf(c["ghost"] - delta, 0.0)
	c["honk"] = maxf(c["honk"] - delta, 0.0)
	if c["stun"] > 0.0:
		c["stun"] -= delta
		if c["stun"] <= 0.0:
			# Nach einem Unfall kurz durchlässig, damit sich niemand festfährt.
			c["ghost"] = 4.0
		c["v"] = move_toward(c["v"], 0.0, 9.0 * delta)
		c["spin"] = lerpf(c["spin"], c["push"], 1.0 - exp(-3.0 * delta))
	else:
		c["spin"] = lerpf(c["spin"], 0.0, 1.0 - exp(-2.0 * delta))
		var want: float = c["cruise"]
		var goal: float = c["goal"]
		var dist: float = (ps - c["s"]) * c["dir"]
		match c["kind"]:
			"cross":
				# Zieht kurz vor dem Spieler auf dessen Fahrbahn.
				if dist < 95.0:
					goal = 4.0
			"drunk":
				goal += sin(c["phase"] * 0.9) * 2.6 + sin(c["phase"] * 2.3) * 0.7
				want *= 1.0 + sin(c["phase"] * 0.6) * 0.25
			"race":
				goal += sin(c["phase"] * 1.4) * 0.5
			"freddy":
				# Schlängelt sich durch: nimmt die erste freie Spur, zur Not kurz die Gegenfahrbahn.
				if not _free(c, c["goal"], ps, plat):
					for lane: float in [2.1, 6.2, -2.1]:
						if _free(c, lane, ps, plat):
							c["goal"] = lane
							break
				elif c["goal"] < 0.0 and _free(c, 2.1, ps, plat):
					c["goal"] = 2.1
				goal = c["goal"]
		# Vor einer Baustelle rechtzeitig auf die linke Spur wechseln, für Wild anhalten.
		if not c["alt"]:
			for w in track.works:
				var to: float = w["i"] * Track.STEP - c["s"]
				if c["dir"] == 1 and to < 85.0 and to > -float(w["len"]) * Track.STEP - 6.0:
					goal = minf(goal, 2.1)
					c["goal"] = minf(c["goal"], 2.1)
					want = minf(want, 12.0)
			for w in track.ramps:
				var to: float = w["i"] * Track.STEP - c["s"]
				if c["dir"] == 1 and to < 70.0 and to > -9.0:
					goal = minf(goal, 2.1)
					c["goal"] = minf(c["goal"], 2.1)
			for w in track.deer:
				var to: float = (w["i"] * Track.STEP - c["s"]) * c["dir"]
				if w["t"] > 0.0 and w["t"] < 3.6 and to > 4.0 and to < 45.0:
					want = minf(want, 0.0 if to < 22.0 else 6.0)
			var told := _perils(c, goal, want, ps)
			goal = told.x
			want = told.y
			if c.get("gone", false):
				return
		# Um einen umgestürzten Baum herumfahren.
		for f in track.falls:
			var to: float = (f["i"] * Track.STEP - c["s"]) * c["dir"]
			if f["t"] > 0.0 and to > -4.0 and to < 75.0 and not c["alt"]:
				goal = -f["side"] * (5.4 if f["side"] > 0.0 else 5.0)
				want = minf(want, 10.0)
		# In engen Kurven langsamer, und im engen Stück mittig auf der eigenen Spur.
		var road := track.alt if c["alt"] and track.alt else track.main
		# Raser und Freddy nehmen Kurven deutlich schneller als die anderen.
		var grip := 17.0 if c["kind"] in ["freddy", "race"] else 6.0
		for step: int in [0, 4, 8]:
			var q := clampi(int(c["s"] / Track.STEP) + step * int(c["dir"]), 0, road.pos.size() - 1)
			want = minf(want, sqrt(grip / maxf(absf(road.curve[q]), 0.001)))
			if step < 8 and road.slim[q] > 0.0 and road.slim[q] < 8.0 and absf(goal) > 0.5:
				goal = signf(goal) * minf(absf(goal), road.slim[q] - 2.6)
		# Hinter langsameren Autos und dem Spieler bremsen.
		for o in cars:
			if o != c and not c.get("rush", false) and o["alt"] == c["alt"] and absf(o["lat"] - c["lat"]) < 2.1:
				var gap: float = (o["s"] - c["s"]) * c["dir"]
				if gap > 0.0 and gap < 8.0 + c["v"] * 1.1:
					want = minf(want, maxf(o["v"] * o["dir"] * c["dir"], 0.0) * clampf((gap - 7.0) / 6.0, 0.0, 1.0))
		var brakes := 11.0
		var wide := maxf(2.1, c["half"].x + 1.1)
		var ahead := maxf(pv, 0.0)
		if c["dir"] == 1 and absf(plat - c["lat"]) < wide and dist > (c["half"].y + 2.0 if absf(plat - c["lat"]) > 1.7 else 0.0) and dist < 24.0 + c["v"] * 2.0 and not _dozing(c, delta, dist, ahead):
			# Wer schon daneben ist, fährt weiter vorbei. Sonst Abstand nach Tempo halten: Bremst der Spieler plötzlich, reicht der Platz meistens noch, mit gutem Grund immer.
			# Wer jemandem knapp vor die Nase zieht, wird trotzdem gerammt.
			var pace := maxf(ahead + (dist - 7.0 - ahead * 0.9) * 0.8, 0.0)
			# Das letzte Stück nicht ewig heranschleichen, sondern stehen bleiben.
			want = minf(want, pace if pace > 1.0 or ahead > 1.0 else 0.0)
			if c["v"] > ahead:
				brakes = clampf((c["v"] * c["v"] - ahead * ahead) / (2.0 * maxf(dist - 6.0, 0.5)) * 1.2, 11.0, 30.0 if _excuse > 0.0 else 16.0)
			# Ist der Spieler deutlich langsamer und die andere Spur frei, daran vorbeifahren.
			if c["kind"] in ["normal", "overtake", "race"] and ahead < c["cruise"] - 3.0:
				var other := 2.1 if plat > 4.0 else 6.2
				if absf(plat - other) > 2.6 and _free(c, other, ps, plat):
					c["goal"] = other
			if c["honk"] == 0.0 and pv < 4.0 and dist < 20.0:
				c["honk"] = 6.0
				Sfx.play("horn", -14.0, _rng.randf_range(0.8, 1.3))
			# Steht der Spieler, daran vorbeifahren.
			if pv < 6.0 and c["kind"] == "normal":
				c["goal"] = minf(2.1, plat - wide - 0.1) if plat > 4.0 else maxf(6.2, plat + wide + 0.1)
		elif c["dir"] == -1 and absf(plat - c["lat"]) < 2.2 and dist > 0.0 and dist < 30.0 and pv < 3.0:
			want = 0.0 if dist < 10.0 else 6.0
			c["goal"] = -6.2 if plat > -4.0 else -2.1
		c["v"] = move_toward(c["v"], want, (brakes if want < c["v"] else 3.5) * delta)
		c["lat"] = move_toward(c["lat"], clampf(goal, -7.2, 7.2), minf(absf(goal - c["lat"]) * 1.6, 5.0 if c["kind"] == "freddy" else 3.6) * delta * clampf(c["v"] / 6.0, 0.0, 1.0))
	c["s"] += c["v"] * c["dir"] * delta
	_place(c)


## Wie der Verkehr mit den großen Ereignissen umgeht: Wunschspur und Wunschtempo.
func _perils(c: Dictionary, goal: float, want: float, ps: float) -> Vector2:
	var s: float = c["s"]
	var dir: int = c["dir"]
	for p in track.perils:
		var at: float = p["i"] * Track.STEP
		var end: float = at + p["len"] * Track.STEP
		if s < at - 110.0 or s > end + 110.0:
			continue
		var to: float = (at - s) * dir
		match p["kind"]:
			"rail":
				if p["t"] > 0.0 and p["t"] < Perils.TRAIN_GONE + 1.6 and to > 7.5 and to < 60.0:
					want = minf(want, 0.0 if to < 22.0 else 7.0)
			"place":
				if s > at - 20.0 and s < end + 20.0:
					want = minf(want, {"bed": 9.0, "ice": 10.0, "hang": 9.0, "town": 12.0, "pass": 12.0}.get(p["task"], 15.0))
			"ford":
				if absf(to) < 16.0:
					want = minf(want, 8.0)
			"cows":
				if Perils.blocked(p) and to > 5.0 and to < 65.0:
					want = minf(want, 0.0 if to < 20.0 else 8.0)
			"bridge":
				# Einspurig: Wer entgegenkommt, wartet, bis das Auto der Spieler durch ist.
				var entry := at - s if dir == 1 else s - end
				var busy := dir == -1 and ps > at - 150.0 and ps < end + 6.0
				for o in cars:
					if o != c and o["dir"] != dir and not o["alt"] and o["s"] > at - 24.0 and o["s"] < end + 24.0 and (dir == -1 or o["s"] < end):
						busy = true
				if entry > 12.0 and entry < 80.0 and busy:
					want = minf(want, 0.0 if entry < 48.0 else 7.0)
				elif entry < 26.0 and entry > -(end - at) - 8.0:
					goal = 0.0
					want = minf(want, 11.0)
			"mist":
				if s > at and s < end:
					want = minf(want, 11.0)
				var w := Perils.wreck(p)
				if dir == 1 and w.x - s < 70.0 and w.x - s > -8.0:
					goal = 2.1 if w.y > 4.0 else 6.2
					c["goal"] = goal
			"slide":
				if p["t"] > 0.0 and p["t"] < Perils.SNOW_TIME and p["a"] <= 0.0:
					var front := Perils.snow_front(p, p["t"])
					# Wer in der Schneewolke steckt, ist nicht mehr zu sehen und verschwindet.
					if s < front - 6.0 and s > front - 40.0:
						c["gone"] = true
					elif dir == 1 and s > front:
						want = maxf(want, 21.0)
	return Vector2(goal, want)


## Ist diese Spur vor dem Wagen frei? Auf der Gegenfahrbahn zählt auch, was von weit her entgegenkommt.
func _free(c: Dictionary, lane: float, ps: float, plat: float) -> bool:
	if absf(plat - lane) < 2.6 and ps - c["s"] > -7.0 and ps - c["s"] < 38.0:
		return false
	for o in cars:
		var gap: float = o["s"] - c["s"]
		if o != c and o["alt"] == c["alt"] and absf(o["lat"] - lane) < 2.5 and gap > -7.0 and gap < (38.0 if o["dir"] == 1 else 150.0):
			return false
	return true


func _place(c: Dictionary) -> void:
	var s: float = c["s"]
	var old: float = c["lat"]
	c["pos"] = track.at(s, old, c["alt"])
	var h := track.heading(s, c["alt"])
	if c["dir"] < 0:
		h += PI
	var lean := clampf((c.get("last", old) - old) * 0.6 * c["dir"], -0.3, 0.3)
	c["last"] = lerpf(c.get("last", old), old, 0.1)
	c["head"] = h + c["spin"] + lean
	var node: MeshInstance3D = c["node"]
	node.position = c["pos"]
	node.rotation = Vector3(atan(track.slope(s)) * c["dir"], c["head"], 0)
	_roll(c)


## Räder nach dem zurückgelegten Weg drehen.
func _roll(c: Dictionary) -> void:
	var way: float = (c["s"] - c["rolled"]) * c["dir"]
	c["rolled"] = c["s"]
	if absf(way) > 4.0:
		return
	for a: Array in c["axles"]:
		a[0].rotation.x = fposmod(a[0].rotation.x - way / a[1], TAU)


## Gast: Fahrzeuge aus dem Stand des Hosts nachführen. Neue Stände kommen mit fresh, lead ist der Vorsprung des Gastes.
func follow(list: Array, delta: float, fresh: bool, lead: float) -> void:
	if fresh:
		var known := {}
		for c in cars:
			known[c["id"]] = c
			c["seen"] = false
		for d: Array in list:
			var id := int(d[0])
			if not Cars.TYPES.has(d[1]):
				continue
			var ahead: float = d[3] + d[8] * d[7] * lead
			if not known.has(id):
				var node := MeshInstance3D.new()
				node.mesh = Cars.traffic(d[1], int(d[2]))
				add_child(node)
				var axles := Cars.axles(d[1], node)
				known[id] = {"id": id, "type": d[1], "node": node, "s": ahead, "lat": d[4], "rel": d[5], "half": Cars.TYPES[d[1]]["half"], "pos": Vector3.ZERO, "head": 0.0, "axles": axles, "rolled": ahead}
				cars.append(known[id])
			var c: Dictionary = known[id]
			c["goal_s"] = ahead
			c["goal_lat"] = d[4]
			c["goal_rel"] = d[5]
			c["alt"] = d[6] == true and track.alt != null
			c["dir"] = int(d[7])
			c["v"] = d[8]
			c["ghost"] = d[9]
			c["seen"] = true
		for c: Dictionary in cars.duplicate():
			if not c["seen"]:
				c["node"].queue_free()
				cars.erase(c)
	var k := 1.0 - exp(-12.0 * delta)
	for c in cars:
		var step: float = c["v"] * c["dir"] * delta
		c["goal_s"] += step
		c["s"] = lerpf(c["s"] + step, c["goal_s"], k)
		c["lat"] = lerpf(c["lat"], c["goal_lat"], k)
		c["rel"] = lerp_angle(c["rel"], c["goal_rel"], k)
		c["pos"] = track.at(c["s"], c["lat"], c["alt"])
		c["head"] = track.heading(c["s"], c["alt"]) + c["rel"]
		c["node"].position = c["pos"]
		c["node"].rotation = Vector3(atan(track.slope(c["s"])) * c["dir"], c["head"], 0)
		_roll(c)


func swap_paths() -> void:
	for c in cars:
		if c["s"] > track.fork_at * Track.STEP:
			c["alt"] = not c["alt"]


## Überlappung zweier gedrehter Rechtecke. Rückgabe: Verschiebung für A oder null.
static func overlap(pa: Vector2, ha: float, a: Vector2, pb: Vector2, hb: float, b: Vector2) -> Vector2:
	var d := pa - pb
	if d.length() > a.length() + b.length():
		return Vector2.ZERO
	var best := INF
	var out := Vector2.ZERO
	var axes: Array[Vector2] = []
	for h: float in [ha, hb]:
		axes.append(Vector2(cos(h), -sin(h)))
		axes.append(Vector2(sin(h), cos(h)))
	for n in axes:
		var ra := absf(axes[0].dot(n)) * a.x + absf(axes[1].dot(n)) * a.y
		var rb := absf(axes[2].dot(n)) * b.x + absf(axes[3].dot(n)) * b.y
		var depth := ra + rb - absf(d.dot(n))
		if depth <= 0.0:
			return Vector2.ZERO
		if depth < best:
			best = depth
			out = n * (depth if d.dot(n) > 0.0 else -depth)
	return out
