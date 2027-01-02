class_name Coop
extends Node
## Gemeinsam in einem Auto: Der Host rechnet alles, Gäste steuern je eine weitere Hand bei.

## Bewegungen gehen oft und klein über die schnelle Leitung, der Rest seltener über die sichere.
const FAST := 1.0 / 60.0
const HOST_FAST := 1.0 / 40.0
const HOST_CARS := 1.0 / 20.0
const SLOW := 1.0 / 15.0
## So lange gilt die letzte Eingabe eines Gastes, wenn nichts Neues kommt.
const STALE := 600
## Geräusche, die ein Gast selbst auslöst und die die anderen sonst nicht hören würden.
const NOISES := ["door_open", "door_close", "wipe", "bill"]
const NOZZLE := -2
const BILL := -3
## Diese Befehle führt ein Gast sofort selbst aus. Der Host bestätigt sie, bis dahin gilt der eigene Stand.
const PREDICT := {"handbrake": "hb", "ignite": "en", "gear": "gear", "hit": "hurt", "pay": "money", "money": "items", "take": "items", "release": "items", "feed": "items", "radio": "radio", "press": "bay", "pull": "bay"}
const BUSY := ["", "wheel", "gas", "brake", "lever", "nitro", "glass", "volume", "handbrake", "horn", "money", "key", "drawer"]

var game: Node
## Im Browser web/net.js, im Test eine nachgestellte Leitung (tests/coop_test.gd).
var net: Object
## Testuhr in Millisekunden, sonst gilt die echte Zeit.
static var fake_time := -1.0
var hosting := false
var guest := false
var room := ""
var mates := {}
var target := {}
var synced := false
var fresh_car := false
var fresh_world := false
var fresh_cars := false
## Wann der letzte Stand vom Host ankam.
var heard := 0
## Zeit, die der Gast dem Stand des Hosts voraus ist.
var lead := 0.0
var _timer := 0.0
var _slow := 0.0
var _cars_t := 0.0
var _events: Array = []
var _origin := ""
## Gast: Summen statt einzelner Schritte, so schadet kein verlorenes Paket.
var steered := 0.0
var _fuel := 0.0
var _out: Array = []
var _number := 0
var _input := 0
var _sent := {}
var _dirty := {}
var _gap := 0.0
var _seen := 0
var _next_color := 1


func _ready() -> void:
	if OS.has_feature("web"):
		net = JavaScriptBridge.get_interface("Net")


func host() -> void:
	leave()
	hosting = true
	net.host()


func join(code: String) -> void:
	leave()
	guest = true
	game.sfx.led = true
	net.join(code)


func leave() -> void:
	for id: String in mates.keys():
		_remove(id)
	if net and (hosting or guest):
		net.leave()
	hosting = false
	guest = false
	synced = false
	room = ""
	target = {}
	fresh_car = false
	fresh_world = false
	fresh_cars = false
	steered = 0.0
	_fuel = 0.0
	_out = []
	_events = []
	_number = 0
	_input = 0
	_sent = {}
	_dirty = {}
	lead = 0.0
	_seen = 0
	game.sfx.led = false


## Nummer der letzten gesendeten Eingabe.
func sent() -> int:
	return _input


## Gast: Wie viele Sekunden ist dieser Augenblick des Hosts hier schon her?
func ahead(stamp: Variant) -> float:
	return clampf((now() - float(stamp) - _gap) / 1000.0, 0.0, 0.6) if _seen > 0 and stamp != null else lead


func players() -> int:
	return mates.size() + 1


func _remove(id: String) -> void:
	var m: Dictionary = mates[id]
	if m["item"] >= 0 and hosting:
		game.who = id.right(6)
		game.apply("release", [float(m["item"])])
		game.who = "host"
	m["hand"].queue_free()
	mates.erase(id)


func _mate(id: String, color: int) -> Dictionary:
	if not mates.has(id):
		var h := Hand.new()
		game.body.add_child(h)
		h.visible = false
		h.reach = 1.0
		mates[id] = {"hand": h, "pos": Vector3.ZERO, "rot": Quaternion.IDENTITY, "grab": "", "out": false, "shown": false, "step": -1.0, "side": -1.0, "item": -1, "color": color, "mouth": false, "gas": false, "brake": false, "steer": 0.0, "fuel": 0.0, "input": 0, "at": 0, "cmd": 0}
	return mates[id]


# --- Abfragen für die Fahrphysik des Hosts ---

func grabbing(what: String) -> bool:
	for m: Dictionary in mates.values():
		if hosting and now() - m["at"] > STALE:
			continue
		if m["grab"] == what or m.get(what, false) == true:
			return true
	return false


func anyone_out() -> bool:
	for m: Dictionary in mates.values():
		if m["out"]:
			return true
	return false


## Wer hält gerade Zapfhahn oder Schein? Leer, wenn niemand außer einem selbst.
func holder(what: int) -> Dictionary:
	for m: Dictionary in mates.values():
		if m["item"] == what:
			return m
	return {}


static func now() -> int:
	return int(fake_time) if fake_time >= 0.0 else Time.get_ticks_msec()


# --- Senden ---

func command(cmd: String, args: Array) -> void:
	if cmd == "steer":
		steered += args[0]
	elif cmd == "fuel":
		_fuel += args[0]
	else:
		_number += 1
		_out.append([cmd, args])
		if PREDICT.has(cmd):
			_dirty[PREDICT[cmd]] = _number
			if cmd in ["money", "pay"]:
				_dirty["money"] = _number


## Hat der Host alles verarbeitet, was der Gast an diesem Wert geändert hat?
func settled(field: String, world: bool) -> bool:
	return int(target.get("wc" if world else "fc", 0)) >= int(_dirty.get(field, 0))


## Töne und Hinweise, die alle im Auto mitbekommen sollen.
func share(kind: String, args: Array, everyone := false) -> void:
	if hosting and not mates.is_empty():
		_events.append([kind, args, "" if everyone else _origin])


func send_start() -> void:
	if hosting:
		net.send(JSON.stringify(_start_message()))


func _start_message() -> Dictionary:
	return {"start": str(game.run_seed), "swaps": game.track.swaps, "s": game.s, "car": game.setup["car"], "sky": game.track.sky_from}


func _hand_data() -> Array:
	var h: Hand = game.hand
	var q := h.basis.get_rotation_quaternion()
	var item := -1
	match game.held.get("kind", ""):
		"item":
			item = game.held["item"]["id"]
		"nozzle":
			item = NOZZLE
		"bill":
			item = BILL
	return [_r(h.position.x), _r(h.position.y), _r(h.position.z), _r(q.x), _r(q.y), _r(q.z), _r(q.w), _r(h.target_curl), _r(h.target_flat), h.target_press, game.grabbed, game.is_out(), item, h.visible, game._mouth_open, h.style, h.emote]


static func _r(v: float) -> float:
	return snappedf(v, 0.001)


func process(delta: float) -> void:
	if net == null or not (hosting or guest):
		return
	var raw := str(net.poll())
	if raw != "":
		var list: Variant = JSON.parse_string(raw)
		if list is Array:
			for e: Variant in list:
				if e is Dictionary:
					_event(e)
	if room == "":
		return
	_timer -= delta
	_slow -= delta
	var tick := _timer <= 0.0
	if guest:
		if tick:
			_timer = maxf(_timer + FAST, 0.0)
			_input += 1
			_sent[_input] = now()
			_sent.erase(_input - 240)
			net.fast("in", JSON.stringify({"i": _input, "h": _hand_data(), "s": snappedf(steered, 0.0001), "f": _r(_fuel), "g": game.own_gas, "b": game.own_brake}))
		if not _out.is_empty() and (tick or _out[-1][0] != "wipe"):
			net.send(JSON.stringify({"c": _number, "l": _out}))
			_out = []
	elif not mates.is_empty() and game.state in [0, 1]:
		_events = []
	elif not mates.is_empty():
		_cars_t -= delta
		if tick:
			_timer = maxf(_timer + HOST_FAST, 0.0)
			net.fast("car", JSON.stringify(_car_state()))
		if _cars_t <= 0.0:
			_cars_t = maxf(_cars_t + HOST_CARS, 0.0)
			net.fast("cars", JSON.stringify(_cars_state()))
		if _slow <= 0.0:
			_slow = maxf(_slow + SLOW, 0.0)
			net.send(JSON.stringify(_world_state()))
		if not _events.is_empty():
			net.send(JSON.stringify({"ev": _events}))
			_events = []
	var k := 1.0 - exp(-30.0 * delta)
	for m: Dictionary in mates.values():
		var h: Hand = m["hand"]
		h.position = h.position.lerp(m["pos"], k)
		h.basis = Basis(h.basis.get_rotation_quaternion().slerp(m["rot"], k))
		h.scale = Vector3.ONE * (2.3 if m["out"] else 1.55)
		show_mate(m)


## Zwei halbe Herzen, die man nah zusammenhält, legen sich zu einem ganzen aneinander. Nur Bild, jeder Rechner macht das für sich.
func join_hearts() -> void:
	var free: Array[Hand] = []
	for h: Hand in [game.hand] + mates.values().map(func(m: Dictionary) -> Hand: return m["hand"]):
		if h.visible and h.emote == Hand.HEART:
			free.append(h)
		else:
			h.joined = false
	while free.size() > 1:
		var best := INF
		var pair: Array[Hand] = []
		for i in free.size():
			for j in range(i + 1, free.size()):
				var d := free[i].position.distance_to(free[j].position)
				if d < best:
					best = d
					pair = [free[i], free[j]]
		var was := pair[0].joined and pair[1].joined
		if best > (0.60 if was else 0.45) * pair[0].scale.x / 1.55:
			break
		# In Blickrichtung dieses Spielers, damit er das Herz von vorn sieht.
		var look: Basis = (game.body.global_basis.inverse() * game.cam.global_basis).orthonormalized()
		if not was and (pair[1].position - pair[0].position).dot(look.x) < 0.0 or was and pair[0].mirror:
			pair.reverse()
		var size: float = pair[0].scale.x
		var mid: Vector3 = (pair[0].position + pair[1].position) * 0.5 + look.z * 0.10
		for n in 2:
			pair[n].mirror = n == 1
			pair[n].dock = Transform3D(look.scaled(Vector3.ONE * size), mid + look.x * Hand.HEART_WIDE * size * (-1.0 if n == 0 else 1.0))
			pair[n].joined = true
			free.erase(pair[n])
		if not was:
			game.sfx.local("tap", 0.0, 1.3)
	for h in free:
		h.joined = false


## Von draußen ist der Innenraum nicht zu sehen, also auch keine Hand darin.
func show_mate(m: Dictionary) -> void:
	m["hand"].visible = m["shown"] and (m["out"] or game.cockpit.visible)


func _event(e: Dictionary) -> void:
	match str(e.get("t")):
		"ready":
			room = str(e.get("code"))
			game.on_room_ready()
		"error":
			var text := str(e.get("text"))
			leave()
			game.on_room_closed(text)
		"join":
			var id := str(e.get("id"))
			_mate(id, _next_color)
			_next_color = _next_color % 3 + 1
			if game.state not in [0, 1]:
				net.send(JSON.stringify(_start_message()), id)
			game.on_mates_changed()
		"leave":
			var id := str(e.get("id"))
			if mates.has(id):
				_remove(id)
			game.on_mates_changed()
		"msg":
			if e.get("d") is Dictionary:
				_message(str(e.get("id")), e["d"])


func _message(id: String, d: Dictionary) -> void:
	if hosting:
		if not mates.has(id):
			return
		if d.get("h") is Array:
			_read_hand(mates[id], d["h"])
			_read_input(id, d)
		elif d.get("c") is float and d.get("l") is Array:
			for c: Variant in d["l"]:
				if c is Array and c.size() == 2 and c[1] is Array:
					_guest_command(id, str(c[0]), c[1])
			mates[id]["cmd"] = int(d["c"])
		return
	if d.has("start"):
		target = {}
		synced = false
		game.follow_start(int(str(d["start"])), d.get("swaps", []), float(d.get("s", 120.0)), str(d.get("car", "")), int(d.get("sky", -1)))
	elif d.has("lobby"):
		target = {}
		synced = false
		game.follow_lobby(str(d.get("text", "")), str(d.get("car", "")))
	elif d.get("ev") is Array:
		var own := str(net.myId())
		for ev: Array in d["ev"]:
			# Was der Gast selbst ausgelöst hat, hat er schon gehört und gesehen.
			if str(ev[2]) == own:
				continue
			match str(ev[0]):
				"snd":
					Sfx.play(str(ev[1][0]), ev[1][1], ev[1][2])
				"toast":
					game.ui.toast(str(ev[1][0]), str(ev[1][1]), 5.0, ev[1].size() > 2 and ev[1][2] == true)
				"drop":
					game._drop()
					game.goals.crashed()
				"punch":
					if mates.has(str(ev[1][0])):
						mates[str(ev[1][0])]["hand"].punch = 1.0
				"tally":
					game.goals.count(str(ev[1][0]), int(ev[1][1]))
				"sky":
					var list: Array = game.track.sky_items()
					if int(ev[1][0]) in range(list.size()):
						list[int(ev[1][0])]["got"] = true
				"unsky":
					for o: Dictionary in game.track.sky_items():
						o["got"] = false
				"hop":
					game.bounce(float(ev[1][0]))
				"near":
					game.ui.near(int(ev[1][0]))
				"keep":
					if int(ev[1][0]) in range(Perils.GIFTS.size()):
						game.keep(int(ev[1][0]))
				"flash":
					game.ui.white()
				"strike":
					game.weather.strike(float(ev[1][0]), float(ev[1][1]))
				"wipe":
					game.cockpit.wipe(Vector2(ev[1][0], ev[1][1]))
	elif d.has("cars"):
		# Gehört der Stand noch zur alten Straße vor einer Abzweigung, passt er nicht mehr.
		if d["run"] == game.run_seed and int(d["sw"]) == game.track.swaps.size():
			target["traffic"] = d["cars"]
			target["cars_t"] = d["t"]
			fresh_cars = true
	elif (d.has("car") or d.has("world")) and d["run"] == game.run_seed:
		heard = now()
		var acks: Array = d["ack"].get(str(net.myId()), [0, 0, 0])
		target.merge(d, true)
		if d.has("car"):
			fresh_car = true
			target["fc"] = acks[1]
			target["in"] = acks[0]
			target["at"] = -1
			if _sent.has(int(acks[0])):
				# Diesem Augenblick beim Gast entspricht der Stand des Hosts.
				# Die Leitung schwankt, deshalb wird der Abstand beider Uhren geglättet statt jedes Paket einzeln zu nehmen.
				var gap: float = _sent[int(acks[0])] + acks[2] - d["t"]
				_seen += 1
				_gap = gap if _seen == 1 or absf(gap - _gap) > 400.0 else lerpf(_gap, gap, maxf(0.04, 1.0 / _seen))
				target["at"] = int(d["t"] + _gap)
				var ahead := (now() - int(target["at"])) / 1000.0
				lead = lerpf(lead, clampf(ahead, 0.0, 0.5), 0.1 if lead > 0.0 else 1.0)
		else:
			fresh_world = true
			target["wc"] = acks[1]
			target["world_t"] = d["wt"]
		synced = target.has("car") and target.has("world")


func _read_hand(m: Dictionary, h: Array) -> void:
	if h.size() < 17:
		return
	for i in 10:
		if not h[i] is float or not is_finite(h[i]):
			return
	m["pos"] = Vector3(h[0], h[1], h[2]).clampf(-6.0, 6.0)
	var q := Quaternion(h[3], h[4], h[5], h[6])
	if q.length_squared() > 0.5:
		m["rot"] = q.normalized()
	m["hand"].target_curl = clampf(h[7], 0.0, 1.0)
	m["hand"].target_flat = clampf(h[8], 0.0, 1.0)
	m["hand"].target_press = clampf(h[9], 0.0, 1.0)
	m["grab"] = str(h[10]) if str(h[10]) in BUSY else ""
	if m["out"] != (h[11] == true):
		# Seine Tür geht auf und wieder zu.
		m["step"] = 0.0
		m["side"] = -1.0 if m["pos"].x < 0.0 else 1.0
	m["out"] = h[11] == true
	m["item"] = int(h[12]) if h[12] is float else -1
	m["shown"] = h[13] == true
	m["mouth"] = h[14] == true
	m["hand"].emote = clampi(int(h[16]), 0, Hand.EMOTES.size() - 1) if h[16] is float else 0
	if h[15] is float and int(h[15]) != m["hand"].style:
		m["hand"].style = int(h[15])


func _read_input(id: String, d: Dictionary) -> void:
	for key: String in ["i", "s", "f"]:
		if not d.get(key) is float or not is_finite(d[key]):
			return
	var m: Dictionary = mates[id]
	m["input"] = int(d["i"])
	m["at"] = now()
	m["gas"] = d.get("g") == true
	m["brake"] = d.get("b") == true
	var turned: float = d["s"] - m["steer"]
	var filled: float = d["f"] - m["fuel"]
	m["steer"] = d["s"]
	m["fuel"] = d["f"]
	if game.state in [0, 1, 5, 6]:
		return
	if turned != 0.0:
		game.apply("steer", [clampf(turned, -3.0, 3.0)])
	if filled > 0.0:
		game.apply("fuel", [filled])


## Befehle kommen aus fremden Browsern: nur Bekanntes mit passenden Zahlen zulassen.
func _guest_command(id: String, cmd: String, args: Array) -> void:
	var counts := {"noise": 3, "radio": 1, "handbrake": 1, "ignite": 0, "horn": 0, "gear": 2, "wipe": 2, "money": 1, "take": 1, "release": 1, "pay": 0, "feed": 1, "hit": 1, "buy": 1, "glow": 1, "hop": 0, "gun": 1, "shot": 1, "ride": 0, "press": 0, "pull": 1, "keep": 0, "ring": 0, "accept": 0, "give": 1, "ask": 0}
	if game.state in [0, 1, 5, 6] or counts.get(cmd, -1) != args.size():
		return
	for i in args.size():
		if cmd == "buy":
			if not Parts.ITEMS.has(str(args[i])):
				return
		elif not (args[i] is float) or not is_finite(args[i]):
			return
	_origin = id.right(6) if PREDICT.has(cmd) or cmd in ["wipe", "horn", "noise", "shot"] else ""
	game.who = id.right(6)
	if cmd == "noise":
		Sfx.play(NOISES[clampi(int(args[0]), 0, NOISES.size() - 1)], clampf(args[1], -40.0, 6.0), clampf(args[2], 0.5, 2.0))
	else:
		if cmd == "hit":
			mates[id]["hand"].punch = 1.0
			share("punch", [id.right(6)])
		game.apply(cmd, args)
	game.who = "host"
	_origin = ""


## Je Gast: letzte Eingabe, letzter Befehl, Millisekunden seit dieser Eingabe.
func _acks() -> Dictionary:
	var out := {}
	for id: String in mates:
		var m: Dictionary = mates[id]
		out[id.right(6)] = [m["input"], m["cmd"], game.stamp - m["at"]]
	return out


## Klein und oft: alles, was sich beim Fahren ständig bewegt.
func _car_state() -> Dictionary:
	var g := game
	var hands := {"host": _hand_data() + [0]}
	for id: String in mates:
		var m: Dictionary = mates[id]
		var p: Vector3 = m["pos"]
		var q: Quaternion = m["rot"]
		hands[id.right(6)] = [_r(p.x), _r(p.y), _r(p.z), _r(q.x), _r(q.y), _r(q.z), _r(q.w), _r(m["hand"].target_curl), _r(m["hand"].target_flat), m["hand"].target_press, m["grab"], m["out"], m["item"], m["shown"], m["mouth"], m["hand"].style, m["hand"].emote, m["color"]]
	return {"car": 1, "run": g.run_seed, "n": g.track.main.pos.size(), "swaps": g.track.swaps, "t": g.stamp, "ack": _acks(), "s": _r(g.s), "lat": _r(g.lat), "rh": snappedf(g.head - g.track.heading(g.s), 0.0001), "v": _r(g.vel.dot(Track.dir(g.head))), "vr": _r(g.vel.dot(Track.side(g.head))), "swing": snappedf(g.swing, 0.001), "fy": _r(g.pos.y - g.track.at(g.s, 0.0).y), "fall": _r(g._fall), "shk": _r(g._shake),
		"steer": snappedf(g.steer, 0.0001), "gear": g.gear, "lev": _r(g._lever_pos), "hb": g.handbrake_on, "en": g.engine_on, "crank": _r(g._crank), "drink": g.drinking(), "hg": g.own_gas, "hbr": g.own_brake, "non": g._nitro_on, "nitro": _r(g._nitro), "draft": _r(g.draft), "spring": _r(g._spring), "sky": g.track.sky_from, "fly": _r(g.fly), "climb": _r(g.climb), "fuel": _r(g.fuel), "credit": _r(g.credit), "hands": hands}


## Verkehr
func _cars_state() -> Dictionary:
	var g := game
	var cars := []
	for c: Dictionary in g.traffic.cars:
		cars.append([c["id"], c["type"], c["variant"], _r(c["s"]), _r(c["lat"]), _r(c["head"] - g.track.heading(c["s"], c["alt"])), c["alt"], c["dir"], _r(c["v"]), _r(c["ghost"])])
	return {"cars": cars, "t": g.stamp, "run": g.run_seed, "sw": g.track.swaps.size()}


## Größer und seltener: Gegenstände, Wetter, Zustand des Autos.
func _world_state() -> Dictionary:
	var g := game
	var items := []
	for it: Dictionary in g._items:
		var p: Vector3 = it["node"].position
		var e: Vector3 = it["node"].rotation
		items.append([it["id"], it["kind"], _r(p.x), _r(p.y), _r(p.z), _r(e.x), _r(e.y), _r(e.z), it.get("by", ""), _r(it["feed"]), [it["bay"], _r(it["spot"].x), _r(it["spot"].y), _r(it["spot"].z), it.has("home")] if it.has("spot") else null])
	return {"world": 1, "wt": g.stamp, "run": g.run_seed, "ack": _acks(), "st": g.state, "gb": g.options["gearbox"], "money": g.money, "dist": _r(g.dist), "hurt": g.hurt, "crack": g.cracks, "bent": g.bent, "setup": g.setup, "w": g.weather.kind, "hour": _r(g.weather.hour),
		"tot": [_r(g.cockpit.totals.x), _r(g.cockpit.totals.y), _r(g.cockpit.totals.z), _r(g.cockpit.petals)], "wet": _r(g.weather.wet), "bays": g.track.bays.filter(func(b: Dictionary) -> bool: return b["st"] > 0).map(func(b: Dictionary) -> Array: return [b["i"], b["st"], b["win"], _r(b["t"]), b["pull"], b["offer"], b["say"]]), "job": g.job, "jobs": g.jobs_done, "falls": g.track.falls.filter(func(f: Dictionary) -> bool: return f["t"] > 0.0).map(func(f: Dictionary) -> Array: return [f["i"], _r(f["t"])]), "deer": g.track.deer.filter(func(f: Dictionary) -> bool: return f["t"] > 0.0).map(func(f: Dictionary) -> Array: return [f["i"], _r(f["t"])]), "keeps": g.keeps, "perils": g.track.perils.filter(func(f: Dictionary) -> bool: return f["t"] > 0.0 and f["t"] < 60.0).map(func(f: Dictionary) -> Array: return [f["i"], _r(f["t"]), _r(f["a"]), f["drops"].map(func(d: Array) -> Array: return d.map(func(x: float) -> float: return _r(x)))]), "items": items, "wild": g.wild.now, "stage": g.stages.now, "wear": snappedf(g.wear, 0.001), "rider": g.rider.now, "why": g.death_text, "radio": g.sfx.radio_state()}


## Gäste: den eigenen Eintrag nicht doppelt zeichnen.
func show_hands(own: String) -> void:
	var hands: Dictionary = target["hands"]
	for id: String in hands:
		if id == own:
			continue
		var h: Array = hands[id]
		_read_hand(_mate(id, int(h[17])), h)
	for id: String in mates.keys():
		if not hands.has(id):
			mates[id]["hand"].queue_free()
			mates.erase(id)
