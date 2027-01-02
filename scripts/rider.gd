class_name Rider
extends Node3D
## Anhalter in leeren Parkbuchten. Sie sitzen hinten links und wollen zwei Gabelungen weit mit.
## Der Host rechnet, now geht an alle: kind, i (Bucht), st (0 wartet, 1 fährt mit, 2 will hinaus, 3 weg), way (je Gabelung -1 links, 1 rechts), n (wievielte), good, fork, swaps, nap, fear

const KINDS := {
	"plain": {"who": "Der Anhalter", "ask": "Nimmst du mich zwei Gabelungen mit? Ich sag dir, wo es langgeht.", "hop": "Danke! Ich sag Bescheid, wenn wir abbiegen müssen."},
	"sleepy": {"who": "Der Müde", "ask": "Bin seit drei Tagen wach ... Nimmst du mich zwei Gabelungen mit?", "hop": "Weck mich vor der Gabelung. Einfach hupen ... chrr ..."},
	"timid": {"who": "Der Ängstliche", "ask": "Du fährst doch vorsichtig, oder? Nur zwei Gabelungen!", "hop": "Aber bitte nicht über 90! Mir wird so schnell schlecht."},
	"map": {"who": "Die Wanderin", "ask": "Zwei Gabelungen mitnehmen? Ich hab sogar eine Karte!", "hop": "Hier, lies selbst. Ich kann Karten überhaupt nicht lesen."},
}
const SEAT := Vector3(-0.42, 0.0, 1.13)
const FAST := 25.0
const PAY := [1, 3, 6]

var game: Node
var now := {}
var _man := MeshInstance3D.new()
var _asked := -1
var _calm := 0.0
var _told := -1
var _snore := 0.0
var _hurry := 0.0
var _shown := ""


func _ready() -> void:
	_man.visible = false
	add_child(_man)


func reset() -> void:
	now = {}
	_asked = -1
	_told = -1
	_hurry = 0.0
	_shown = ""
	if _man.get_parent() != self:
		_man.reparent(self, false)
	_man.visible = false


## Wer in dieser Bucht steht, folgt aus der Strecke und ist bei allen gleich. "" heißt: niemand.
func waiting(b: Dictionary) -> String:
	if b["kind"] != "empty":
		return ""
	var luck := absi(hash([game.run_seed, b["i"], "anhalter"])) % 100
	return "" if luck >= 88 else ["plain", "sleepy", "timid", "map"][luck % 4]


func aboard() -> bool:
	return not now.is_empty() and int(now["st"]) in [1, 2]


func _say(text: String, more := "") -> void:
	Sfx.play("mumble", -3.0, {"plain": 0.95, "sleepy": 0.8, "timid": 1.25, "map": 1.35}[now["kind"]])
	game.shout(KINDS[now["kind"]]["who"], text + ("\n" + more if more != "" else ""))


## Hupen: nimmt jemanden mit oder weckt den Schläfer.
func honk() -> void:
	if now.is_empty():
		return
	if now["st"] == 0 and _close():
		now["st"] = 1
		now["nap"] = now["kind"] == "sleepy"
		_told = -1
		Sfx.play("door_close")
		_say(KINDS[now["kind"]]["hop"])
		if now["kind"] == "map":
			game.spawn_item("map")
			game._items[-1].merge({"fly": false, "stay": false}, true)
	elif now["st"] == 1 and now["nap"]:
		now["nap"] = false
		_say("Hä? Was? Bin wach!")
		_told = -1


func _close() -> bool:
	return absf(int(now["i"]) * Track.STEP + 7.0 - game.s) < 16.0 and game.lat > 5.5 and game.vel.length() < 2.0


func update(delta: float) -> void:
	if not game.coop.guest and game.state in [2, 6]:
		_host(delta)
	_show()


func _host(delta: float) -> void:
	var t: Track = game.track
	if now.is_empty() or int(now["st"]) in [0, 3]:
		# Der nächste, der am Weg steht
		for b in t.bays:
			var ahead: float = b["i"] * Track.STEP - game.s
			if ahead > -40.0 and ahead < 420.0 and waiting(b) != "" and (now.is_empty() or now["i"] < b["i"]):
				if now.is_empty() or now["st"] == 3 and ahead > 60.0 or now["i"] * Track.STEP < game.s - 40.0:
					now = {"kind": waiting(b), "i": b["i"], "st": 0, "way": [1 if randf() < 0.5 else -1, 1 if randf() < 0.5 else -1], "n": 0, "good": 0, "fork": -1, "swaps": 0, "nap": false, "fear": 0}
				break
		if not now.is_empty() and now["st"] == 0 and _asked != now["i"] and _close():
			_asked = now["i"]
			_say(KINDS[now["kind"]]["ask"], "Hupe, wenn du jemanden mitnimmst")
		return
	var v: float = game.vel.length()
	if now["kind"] == "timid" and now["st"] == 1:
		_hurry = _hurry + delta if v > FAST else maxf(_hurry - delta, 0.0)
		if _hurry > 2.5:
			_hurry = -6.0
			now["fear"] += 1
			if now["fear"] >= 3:
				now["st"] = 2
				now["good"] = 0
				_say("Aufhören! Lass mich raus, sofort!", "Halt an")
			else:
				_say(["Langsamer! Bitte! Unter 90!", "Hilfe, wir sterben! Noch einmal und ich steige aus!"][now["fear"] - 1])
	if now["st"] == 2:
		_calm = _calm + delta if v < 1.0 else 0.0
		if _calm > 0.8 and not t.on_rails(game.s, game.s) and t.main.mark[t.index(game.s)] == 0:
			_leave()
		return
	_navigate(delta, t)


func _navigate(delta: float, t: Track) -> void:
	# Erst wenn der andere Ast weg ist, steht fest, wo man wirklich abgebogen ist.
	if now["fork"] >= 0 and t.fork_at != now["fork"]:
		var went := -1 if (t.swaps.size() - int(now["swaps"])) % 2 == 1 else 1
		var right: bool = went == now["way"][now["n"]]
		now["fork"] = -1
		now["n"] += 1
		now["good"] += 1 if right else 0
		if now["n"] >= 2:
			now["st"] = 2
			_calm = 0.0
			_say("Perfekt, genau hier wollte ich hin!" if now["good"] == 2 else "Hm, nicht ganz mein Ziel. Aber lass mich ruhig hier raus.", "Halt an, um sie hinauszulassen" if now["kind"] == "map" else "Halt an, um ihn hinauszulassen")
		else:
			_say("Richtig abgebogen! Noch eine Gabelung." if right else "Das war falsch! Na ja, noch eine Gabelung.")
		return
	var ahead: float = t.fork_at * Track.STEP - game.s if t.alt and t.fork_at >= 0 else 9999.0
	if now["kind"] == "sleepy" and now["fork"] < 0 and ahead > 340.0:
		now["nap"] = true
	if ahead > 340.0 or now["fork"] < 0 and ahead < 20.0:
		return
	if now["fork"] < 0:
		now["fork"] = t.fork_at
		now["swaps"] = t.swaps.size()
	if now["nap"]:
		_snore -= delta
		if _snore <= 0.0 and ahead > 20.0:
			_snore = 9.0
			game.shout(KINDS["sleepy"]["who"], "Chrrr ... zzz ...\nGleich kommt die Gabelung, weck ihn mit der Hupe!")
	elif _told != t.fork_at and ahead < 240.0:
		_told = t.fork_at
		if now["kind"] == "map":
			_say("Gleich kommt eine Gabelung. Was sagt die Karte?")
		else:
			_say("An der Gabelung " + ("LINKS!" if now["way"][now["n"]] < 0 else "RECHTS!"))


func _leave() -> void:
	var pay: int = 0 if now["fear"] >= 3 else PAY[now["good"]]
	now["st"] = 3
	Sfx.play("door_open")
	_say("Nie wieder fahre ich mit dir!" if pay == 0 else "Danke fürs Mitnehmen, gute Fahrt!", "Du bekommst $%d" % pay if pay > 0 else "")
	if pay > 0:
		game.money += pay
		Sfx.play("coin")
		game.tally("ride")
	game.jobs._lose("map")


func directions() -> String:
	if now.is_empty() or not now.has("way"):
		return ""
	var out := ""
	for n in 2:
		out += "%d. Gabelung: %s%s" % [n + 1, "links" if now["way"][n] < 0 else "rechts", "\n" if n == 0 else ""]
	return out


func _show() -> void:
	if now.is_empty():
		_man.visible = false
		return
	var st := int(now["st"])
	var i := int(now["i"])
	var t: Track = game.track
	var key := "%s%d" % [now["kind"], 1 if aboard() else 0]
	if key != _shown:
		_shown = key
		_man.mesh = Kit.baked("rider_" + key, PARTS["rider_" + key])
		_man.reparent(game.cargo if aboard() else self, false)
	_man.visible = st == 1 or st == 2 or st == 0 and absf(i * Track.STEP - game.s) < 300.0 and i < t.main.pos.size() - 4
	if aboard():
		# Wer schläft, dem sinkt der Kopf zur Seite.
		_man.transform = Transform3D(Basis(Vector3.BACK, 0.22 if now["nap"] else 0.0), SEAT)
	elif _man.visible:
		_man.transform = Transform3D(Basis(Vector3.UP, t.heading(i * Track.STEP + 7.0) + 1.1), t.at(i * Track.STEP + 7.0, 12.7))
	for it: Dictionary in game._items:
		if it["kind"] == "map":
			for c in it["node"].get_children():
				if c is Label3D:
					c.text = directions()


static var PARTS := {
	"rider_plain0": _look.bind("plain", false), "rider_sleepy0": _look.bind("sleepy", false), "rider_timid0": _look.bind("timid", false), "rider_map0": _look.bind("map", false),
	"rider_plain1": _look.bind("plain", true), "rider_sleepy1": _look.bind("sleepy", true), "rider_timid1": _look.bind("timid", true), "rider_map1": _look.bind("map", true),
}


static func _look(kind: String, sits: bool) -> ArrayMesh:
	match kind:
		"sleepy":
			return Wild._person(Color(0.36, 0.34, 0.44), Color(0.24, 0.22, 0.20), Color(0.30, 0.28, 0.36), false, sits)
		"timid":
			return Wild._person(Color(0.74, 0.66, 0.40), Color(0.38, 0.30, 0.22), Color(0.58, 0.48, 0.30), false, sits)
		"map":
			return Wild._person(Color(0.66, 0.26, 0.14), Color(0.30, 0.32, 0.22), Color(0.26, 0.38, 0.30), true, sits)
	return Wild._person(Color(0.22, 0.38, 0.46), Color(0.20, 0.24, 0.34), Color(0.40, 0.20, 0.14), false, sits)
