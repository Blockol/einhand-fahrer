class_name Coop
extends Node
## Gemeinsam in einem Auto: Der Host rechnet alles, Gäste steuern je eine weitere Hand bei.

const RATE := 1.0 / 20.0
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
var _timer := 0.0
var _events: Array = []
var _steer := 0.0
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
		mates[id] = {"hand": h, "pos": Vector3.ZERO, "rot": Quaternion.IDENTITY, "grab": "", "out": false, "item": -1, "color": color, "big": false}
	return mates[id]


# --- Abfragen für die Fahrphysik des Hosts ---

func grabbing(what: String) -> bool:
	for m: Dictionary in mates.values():
		if m["grab"] == what:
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
	else:
		net.send(JSON.stringify({"c": cmd, "a": args}))


## Töne und Hinweise, die alle im Auto mitbekommen sollen.
func share(kind: String, args: Array) -> void:
	if hosting and not mates.is_empty():
		_events.append([kind, args])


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
	if raw != "[]":
		var list: Variant = JSON.parse_string(raw)
		if list is Array:
			for e: Variant in list:
				if e is Dictionary:
					_event(e)
	if room == "":
		return
	_timer -= delta
	if _timer <= 0.0:
		_timer = RATE
		if guest:
			net.send(JSON.stringify({"q": 1, "h": _hand_data()}))
			# Lenkbewegung einzeln senden, damit nichts davon verloren geht.
			if _steer != 0.0:
				net.send(JSON.stringify({"c": "steer", "a": [_r(_steer)]}))
				_steer = 0.0
		elif not mates.is_empty():
			net.send(JSON.stringify(_snapshot()))
			if not _events.is_empty():
				net.send(JSON.stringify({"ev": _events}))
				_events = []
	var k := 1.0 - exp(-16.0 * delta)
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
		elif d.has("c") and d.get("a") is Array:
			_guest_command(id, str(d["c"]), d["a"])
		return
	if d.has("start"):
		target = {}
		synced = false
		game.follow_start(int(str(d["start"])), d.get("swaps", []), float(d.get("s", 120.0)))
	elif d.has("lobby"):
		game.follow_lobby()
	elif d.get("ev") is Array:
		for ev: Array in d["ev"]:
			match str(ev[0]):
				"snd":
					Sfx.play(str(ev[1][0]), ev[1][1], ev[1][2])
				"toast":
					game.ui.toast(str(ev[1][0]), str(ev[1][1]))
				"wipe":
					game.cockpit.wipe(Vector2(ev[1][0], ev[1][1]))
	elif d.has("st"):
		target = d
		synced = true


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


## Befehle kommen aus fremden Browsern: nur Bekanntes mit passenden Zahlen zulassen.
func _guest_command(id: String, cmd: String, args: Array) -> void:
	var counts := {"steer": 1, "handbrake": 1, "ignite": 0, "horn": 0, "gear": 2, "wipe": 2, "money": 1, "take": 1, "release": 1, "pay": 0, "fuel": 1, "feed": 1, "hit": 1, "buy": 1}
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
	game.apply(cmd, args)


func _snapshot() -> Dictionary:
	var g := game
	var cars := []
	for c: Dictionary in g.traffic.cars:
		cars.append([c["id"], c["type"], c["variant"], _r(c["s"]), _r(c["lat"]), _r(c["head"] - g.track.heading(c["s"], c["alt"])), c["alt"], c["dir"], _r(c["v"])])
	var items := []
	for it: Dictionary in g._items:
		var p: Vector3 = it["node"].position
		items.append([it["id"], it["kind"], _r(p.x), _r(p.y), _r(p.z), it["held"], _r(it["feed"])])
	var hands := {"host": _hand_data() + [0]}
	for id: String in mates:
		var m: Dictionary = mates[id]
		var p: Vector3 = m["pos"]
		var q: Quaternion = m["rot"]
		hands[id.right(6)] = [_r(p.x), _r(p.y), _r(p.z), _r(q.x), _r(q.y), _r(q.z), _r(q.w), _r(m["hand"].target_curl), m["grab"], m["out"], m["item"], m["hand"].visible, m["color"]]
	return {"q": 1, "st": g.state, "s": _r(g.s), "lat": _r(g.lat), "rh": _r(g.head - g.track.heading(g.s)), "v": _r(g.vel.dot(Track.dir(g.head))), "fy": _r(g.pos.y - g.track.at(g.s, 0.0).y),
		"steer": _r(g.steer), "gear": g.gear, "lev": _r(g._lever_pos), "gb": g.options["gearbox"], "hb": g.handbrake_on, "en": g.engine_on, "crank": _r(g._crank), "drink": g.drinking(), "gas": g.gas, "brk": g.brake, "fuel": _r(g.fuel), "money": g.money, "dist": _r(g.dist), "dmg": g.damage, "crack": g.cracks,
		"setup": g.setup, "credit": _r(g.credit), "w": g.weather.kind, "hour": _r(g.weather.hour), "tot": [_r(g.cockpit.totals.x), _r(g.cockpit.totals.y), _r(g.cockpit.totals.z)], "nitro": _r(g._nitro), "rpm": _r(g.rpm),
		"swaps": g.track.swaps, "cars": cars, "items": items, "hands": hands, "why": g.death_text, "me": mates.keys().map(func(i: String) -> String: return i.right(6))}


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
