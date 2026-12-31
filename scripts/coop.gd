class_name Coop
extends Node
## Gemeinsam in einem Auto: Der Host rechnet alles, Gäste steuern je eine weitere Hand bei.

## Bewegungen gehen oft und klein über die schnelle Leitung, der Rest seltener über die sichere.
const FAST := 1.0 / 60.0
const HOST_FAST := 1.0 / 40.0
const SLOW := 1.0 / 15.0
## Diese Befehle führt ein Gast sofort selbst aus. Der Host bestätigt sie, bis dahin gilt der eigene Stand.
const PREDICT := {"handbrake": "hb", "ignite": "en", "gear": "gear", "hit": "hurt", "pay": "money", "money": "items", "radio": "radio"}
const TINTS := [Color(0.93, 0.95, 0.99), Color(1.0, 0.72, 0.6), Color(0.62, 0.85, 1.0), Color(0.75, 0.95, 0.65)]
const BUSY := ["", "wheel", "gas", "brake", "lever", "nitro", "glass", "volume", "handbrake", "horn", "money", "key"]

var game: Node
var net: JavaScriptObject
var hosting := false
var guest := false
var room := ""
var mates := {}
var target := {}
var synced := false
var fresh_car := false
var fresh_world := false
## Zeit, die der Gast dem Stand des Hosts voraus ist.
var lead := 0.0
var _timer := 0.0
var _slow := 0.0
var _events: Array = []
var _origin := ""
## Gast: Summen statt einzelner Schritte, so schadet kein verlorenes Paket.
var _steer := 0.0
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
	_steer = 0.0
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


func players() -> int:
	return mates.size() + 1


func _remove(id: String) -> void:
	var m: Dictionary = mates[id]
	if m["item"] >= 0:
		game.apply("release", [m["item"]])
	m["hand"].queue_free()
	mates.erase(id)


func _mate(id: String, color: int) -> Dictionary:
	if not mates.has(id):
		var h := Hand.new()
		h.tint = TINTS[clampi(color, 0, 3)]
		game.body.add_child(h)
		h.visible = false
		mates[id] = {"hand": h, "pos": Vector3.ZERO, "rot": Quaternion.IDENTITY, "grab": "", "out": false, "item": -1, "color": color, "gas": false, "brake": false, "steer": 0.0, "fuel": 0.0, "input": 0, "at": 0, "cmd": 0}
	return mates[id]


# --- Abfragen für die Fahrphysik des Hosts ---

func grabbing(what: String) -> bool:
	for m: Dictionary in mates.values():
		if m["grab"] == what or m.get(what, false) == true:
			return true
	return false


func anyone_out() -> bool:
	for m: Dictionary in mates.values():
		if m["out"]:
			return true
	return false


# --- Senden ---

func command(cmd: String, args: Array) -> void:
	if cmd == "steer":
		_steer += args[0]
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
func share(kind: String, args: Array) -> void:
	if hosting and not mates.is_empty():
		_events.append([kind, args, _origin])


func send_start() -> void:
	if hosting:
		net.send(JSON.stringify(_start_message()))


func _start_message() -> Dictionary:
	return {"start": str(game.run_seed), "swaps": game.track.swaps, "s": game.s}


func _hand_data() -> Array:
	var h: Hand = game.hand
	var q := h.basis.get_rotation_quaternion()
	var item: int = game.held["item"]["id"] if game.held.get("kind", "") == "item" else -1
	return [_r(h.position.x), _r(h.position.y), _r(h.position.z), _r(q.x), _r(q.y), _r(q.z), _r(q.w), _r(h.target_curl), game.grabbed, game.is_out(), item, h.visible]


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
			_sent[_input] = Time.get_ticks_msec()
			_sent.erase(_input - 240)
			net.fast(JSON.stringify({"i": _input, "h": _hand_data(), "s": snappedf(_steer, 0.0001), "f": _r(_fuel), "g": game.own_gas, "b": game.own_brake}))
		if not _out.is_empty() and (tick or _out[-1][0] != "wipe"):
			net.send(JSON.stringify({"c": _number, "l": _out}))
			_out = []
	elif not mates.is_empty():
		if tick:
			_timer = maxf(_timer + HOST_FAST, 0.0)
			net.fast(JSON.stringify(_car_state()))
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
		game.follow_start(int(str(d["start"])), d.get("swaps", []), float(d.get("s", 120.0)))
	elif d.has("lobby"):
		game.follow_lobby()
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
					game.ui.toast(str(ev[1][0]), str(ev[1][1]))
				"wipe":
					game.cockpit.wipe(Vector2(ev[1][0], ev[1][1]))
	elif d.has("car") or d.has("world"):
		var acks: Array = d["ack"].get(str(net.myId()), [0, 0, 0])
		target.merge(d, true)
		if d.has("car"):
			fresh_car = true
			target["fc"] = acks[1]
			target["at"] = -1
			if _sent.has(int(acks[0])):
				# Diesem Augenblick beim Gast entspricht der Stand des Hosts.
				# Die Leitung schwankt, deshalb wird der Abstand beider Uhren geglättet statt jedes Paket einzeln zu nehmen.
				var gap: float = _sent[int(acks[0])] + acks[2] - d["t"]
				_seen += 1
				_gap = gap if _seen == 1 or absf(gap - _gap) > 400.0 else lerpf(_gap, gap, maxf(0.04, 1.0 / _seen))
				target["at"] = int(d["t"] + _gap)
				var ahead := (Time.get_ticks_msec() - int(target["at"])) / 1000.0
				lead = lerpf(lead, clampf(ahead, 0.0, 0.5), 0.1 if lead > 0.0 else 1.0)
		else:
			fresh_world = true
			target["wc"] = acks[1]
		synced = target.has("car") and target.has("world")


func _read_hand(m: Dictionary, h: Array) -> void:
	if h.size() < 12:
		return
	for i in 8:
		if not h[i] is float or not is_finite(h[i]):
			return
	m["pos"] = Vector3(h[0], h[1], h[2]).clampf(-6.0, 6.0)
	var q := Quaternion(h[3], h[4], h[5], h[6])
	if q.length_squared() > 0.5:
		m["rot"] = q.normalized()
	m["hand"].target_curl = clampf(h[7], 0.0, 1.0)
	m["grab"] = str(h[8]) if str(h[8]) in BUSY else ""
	m["out"] = h[9] == true
	m["item"] = int(h[10])
	m["hand"].visible = h[11] == true


func _read_input(id: String, d: Dictionary) -> void:
	for key: String in ["i", "s", "f"]:
		if not d.get(key) is float or not is_finite(d[key]):
			return
	var m: Dictionary = mates[id]
	m["input"] = int(d["i"])
	m["at"] = Time.get_ticks_msec()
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
	var counts := {"radio": 1, "handbrake": 1, "ignite": 0, "horn": 0, "gear": 2, "wipe": 2, "money": 1, "take": 1, "release": 1, "pay": 0, "feed": 1, "hit": 1, "buy": 1}
	if game.state in [0, 1, 5, 6] or counts.get(cmd, -1) != args.size():
		return
	for i in args.size():
		if cmd == "buy":
			if not Parts.ITEMS.has(str(args[i])):
				return
		elif not (args[i] is float) or not is_finite(args[i]):
			return
	if cmd == "hit":
		mates[id]["hand"].punch = 1.0
	_origin = id.right(6) if PREDICT.has(cmd) or cmd in ["wipe", "horn"] else ""
	game.apply(cmd, args)
	_origin = ""


## Je Gast: letzte Eingabe, letzter Befehl, Millisekunden seit dieser Eingabe.
func _acks() -> Dictionary:
	var out := {}
	for id: String in mates:
		var m: Dictionary = mates[id]
		out[id.right(6)] = [m["input"], m["cmd"], Time.get_ticks_msec() - m["at"]]
	return out


## Klein und oft: alles, was sich beim Fahren ständig bewegt.
func _car_state() -> Dictionary:
	var g := game
	var hands := {"host": _hand_data() + [0]}
	for id: String in mates:
		var m: Dictionary = mates[id]
		var p: Vector3 = m["pos"]
		var q: Quaternion = m["rot"]
		hands[id.right(6)] = [_r(p.x), _r(p.y), _r(p.z), _r(q.x), _r(q.y), _r(q.z), _r(q.w), _r(m["hand"].target_curl), m["grab"], m["out"], m["item"], m["hand"].visible, m["color"]]
	return {"car": 1, "t": Time.get_ticks_msec(), "ack": _acks(), "s": _r(g.s), "lat": _r(g.lat), "rh": snappedf(g.head - g.track.heading(g.s), 0.0001), "v": _r(g.vel.dot(Track.dir(g.head))), "fy": _r(g.pos.y - g.track.at(g.s, 0.0).y), "fall": g._fall > 0.0, "sw": g.track.swaps.size(),
		"steer": snappedf(g.steer, 0.0001), "gear": g.gear, "lev": _r(g._lever_pos), "hb": g.handbrake_on, "en": g.engine_on, "crank": _r(g._crank), "drink": g.drinking(), "hg": g.own_gas, "hbr": g.own_brake, "non": g._nitro_on, "nitro": _r(g._nitro), "fuel": _r(g.fuel), "credit": _r(g.credit), "hands": hands}


## Größer und seltener: Verkehr, Gegenstände, Wetter, Zustand des Autos.
func _world_state() -> Dictionary:
	var g := game
	var cars := []
	for c: Dictionary in g.traffic.cars:
		cars.append([c["id"], c["type"], c["variant"], _r(c["s"]), _r(c["lat"]), _r(c["head"] - g.track.heading(c["s"], c["alt"])), c["alt"], c["dir"], _r(c["v"])])
	var items := []
	for it: Dictionary in g._items:
		var p: Vector3 = it["node"].position
		items.append([it["id"], it["kind"], _r(p.x), _r(p.y), _r(p.z), it["held"], _r(it["feed"])])
	return {"world": 1, "ack": _acks(), "st": g.state, "gb": g.options["gearbox"], "money": g.money, "dist": _r(g.dist), "hurt": g.hurt, "crack": g.cracks, "setup": g.setup, "w": g.weather.kind, "hour": _r(g.weather.hour),
		"tot": [_r(g.cockpit.totals.x), _r(g.cockpit.totals.y), _r(g.cockpit.totals.z)], "swaps": g.track.swaps, "cars": cars, "items": items, "why": g.death_text, "radio": g.sfx.radio_state()}


## Gäste: den eigenen Eintrag nicht doppelt zeichnen.
func show_hands(own: String) -> void:
	var hands: Dictionary = target["hands"]
	for id: String in hands:
		if id == own:
			continue
		var h: Array = hands[id]
		_read_hand(_mate(id, int(h[12])), h)
	for id: String in mates.keys():
		if not hands.has(id):
			mates[id]["hand"].queue_free()
			mates.erase(id)
