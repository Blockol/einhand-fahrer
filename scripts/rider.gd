class_name Rider
extends Node3D
## Anhalter in leeren Parkbuchten. Sie sitzen hinten links und wollen zwei Gabelungen weit mit.
## Der Host rechnet, now geht an alle: kind, i (Bucht), st (0 wartet, 1 fährt mit, 2 will hinaus, 3 weg), way (je Gabelung -1 links, 1 rechts), n (wievielte), good, fork, nap, fear

const KINDS := {
	"plain": {"who": "Der Anhalter", "ask": "Nimmst du mich zwei Gabelungen mit? Ich sag dir, wo es langgeht.", "hop": "Danke! Ich sag Bescheid, wenn wir abbiegen müssen."},
	"sleepy": {"who": "Der Müde", "ask": "Bin seit drei Tagen wach ... Nimmst du mich zwei Gabelungen mit?", "hop": "Weck mich vor der Gabelung. Einfach hupen ... chrr ..."},
	"timid": {"who": "Der Ängstliche", "ask": "Du fährst doch vorsichtig, oder? Nur zwei Gabelungen!", "hop": "Aber bitte nicht über 90! Mir wird so schnell schlecht."},
	"map": {"who": "Die Wanderin", "ask": "Zwei Gabelungen mitnehmen? Ich hab sogar eine Karte!", "hop": "Hier, lies selbst. Ich kann Karten überhaupt nicht lesen."},
}
const SEAT := Vector3(-0.42, 0.0, 1.13)
const FAST := 25.0
## So viele Wegpunkte hinter der Gabelung sagt er, ob es richtig war.
const SURE := 45
const PAY := [1, 3, 6]

var game: Node
var now := {}
var _man := MeshInstance3D.new()
var _asked := -1
var _calm := 0.0
var _told := -1
var _snore := 0.0
var _hurry := 0.0
## Schnarchen: Zeit bis zum nächsten Mal und der Ton, der gerade läuft. Jeder Rechner für sich.
var _doze := 4.0
var _rasp: AudioStreamPlayer
var _shown := ""
## Wer am Weg steht oder gerade einsteigt, und wer eben ausgestiegen ist. Das Gehen rechnet jeder für sich, es ist nur fürs Auge.
var _walker := Walker.new()
var _gone := Walker.new()
var _was := 0
var _board := -1.0
var _exit := {}
## Wie weit er die Beifahrertür gerade offen hält.
var door := 0.0

const PACE := 2.3
## Einsteigen und durchrutschen nach hinten, in Sekunden.
const DUCK := 0.7
const SLIDE := 0.7


func _ready() -> void:
	_man.visible = false
	add_child(_man)
	add_child(_walker)
	add_child(_gone)


func reset() -> void:
	now = {}
	_asked = -1
	_told = -1
	_hurry = 0.0
	_shown = ""
	_was = 0
	_board = -1.0
	_exit = {}
	door = 0.0
	_walker.visible = false
	_gone.visible = false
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
		_say(KINDS[now["kind"]]["hop"])
		if now["kind"] == "map":
			game.spawn_item("map")
			game._items[-1].merge({"fly": false, "stay": false}, true)
	elif now["st"] == 1 and now["nap"]:
		now["nap"] = false
		_say("Hä? Was? Bin wach!")
		_told = -1


## Wo man ihn im Auto anklickt.
func face() -> Vector3:
	return game.cargo.global_transform * (SEAT + Vector3(0, 1.25, -0.05))


## Angeklickt: Er sagt noch einmal, wohin er will. Einen Schläfer weckt das auch.
func again() -> void:
	if not aboard():
		return
	now["nap"] = false
	if now["st"] == 2:
		_say("Hier möchte ich raus, halt bitte an!")
		return
	# Gerade erst abgebogen: Dann zählt schon die nächste Gabelung.
	var n := int(now["n"])
	if now["fork"] >= 0 and game.s > int(now["fork"]) * Track.STEP + 20.0:
		n += 1
	if n > 1:
		_say("Ich steige gleich aus, nur noch ein Stück!")
		return
	_say("An der nächsten Gabelung " + ("LINKS" if now["way"][n] < 0 else "RECHTS") + (", danach " + ("links" if now["way"][1] < 0 else "rechts") if n == 0 else "") + ".")
	# Kurz vor der Gabelung braucht er es nicht noch einmal zu sagen.
	if game.track.alt and now["fork"] == game.track.fork_at:
		_told = game.track.fork_at


func _close() -> bool:
	return absf(int(now["i"]) * Track.STEP + 7.0 - game.s) < 16.0 and game.lat > 5.5 and game.vel.length() < 2.0


func update(delta: float) -> void:
	if not game.coop.guest and game.state in [2, 6]:
		_host(delta)
	_show(delta)


func _host(delta: float) -> void:
	var t: Track = game.track
	if now.is_empty() or int(now["st"]) in [0, 3]:
		# Der nächste, der am Weg steht
		for b in t.bays:
			var ahead: float = b["i"] * Track.STEP - game.s
			if ahead > -40.0 and ahead < 420.0 and waiting(b) != "" and (now.is_empty() or now["i"] < b["i"]):
				if now.is_empty() or now["st"] == 3 and ahead > 60.0 or now["i"] * Track.STEP < game.s - 40.0:
					now = {"kind": waiting(b), "i": b["i"], "st": 0, "way": [1 if randf() < 0.5 else -1, 1 if randf() < 0.5 else -1], "n": 0, "good": 0, "fork": -1, "nap": false, "fear": 0}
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
		if _calm > 0.8 and not t.on_rails(game.s, game.s) and (t.main.mark[t.index(game.s)] == 0 or t.main.field[t.index(game.s)] != 0):
			_leave()
		return
	_navigate(delta, t)


func _navigate(delta: float, t: Track) -> void:
	# Erst wenn die Äste weit auseinander liegen, steht fest, wo man wirklich abgebogen ist.
	if now["fork"] >= 0 and (t.fork_at != now["fork"] or game.s > (int(now["fork"]) + SURE) * Track.STEP):
		var went := t.taken()
		var right: bool = went == now["way"][now["n"]]
		now["fork"] = -1
		now["n"] += 1
		now["good"] += 1 if right else 0
		if now["n"] >= 2:
			now["st"] = 2
			_calm = 0.0
			_say("Perfekt, genau hier wollte ich hin!" if now["good"] == 2 else ("Diesmal war es richtig, nur vorhin sind wir falsch abgebogen. Lass mich ruhig hier raus." if right else "Das war die falsche Richtung. Aber lass mich ruhig hier raus."), "Halt an, um sie hinauszulassen" if now["kind"] == "map" else "Halt an, um ihn hinauszulassen")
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


func _show(delta: float) -> void:
	door = 0.0
	_step_off(delta)
	_breathe(delta)
	if now.is_empty():
		_man.visible = false
		_walker.visible = false
		_was = 0
		return
	var st := int(now["st"])
	var i := int(now["i"])
	var t: Track = game.track
	# Nur wer das Einsteigen miterlebt, sieht es auch.
	if st == 1 and _was == 0 and _shown != "" and game.vel.length() < 2.0:
		_board = 0.0
	if st == 3 and _was == 2:
		_exit = {"kind": now["kind"], "t": 0.0, "s": game.s, "lat": game.lat, "head": game.head - t.heading(game.s), "cross": now["fear"] >= 3, "out": false}
	_was = st
	_shown = now["kind"]
	_walker.visible = st == 0 and absf(i * Track.STEP - game.s) < 300.0 and i < t.main.pos.size() - 4
	var seat := Transform3D(Basis(Vector3.BACK, -0.20 if now["nap"] else 0.0), SEAT)
	_man.visible = aboard()
	if aboard():
		_sit(now["kind"])
		if _board >= 0.0:
			seat = _climb_in(delta, seat)
		# Wer schläft, dem sinkt der Kopf zur Seite, zur Wagenmitte hin: Zur Tür hin ginge er durch die Scheibe.
		_man.transform = seat
	elif _walker.visible:
		_walker.dress(now["kind"])
		_walker.speed = 0.0
		_walker.duck = 0.0
		_walker.wave = 1.0
		_walker.global_transform = Transform3D(Basis(Vector3.UP, t.heading(i * Track.STEP + 7.0) + 1.1), t.at(i * Track.STEP + 7.0, 12.7))
	_read_map()


## Wer schläft, schnarcht ab und zu leise. Beim Wecken ist sofort Ruhe.
func _breathe(delta: float) -> void:
	if not aboard() or not now["nap"]:
		_doze = 4.0
		if is_instance_valid(_rasp):
			_rasp.queue_free()
			_rasp = null
		return
	if _board >= 0.0 or not game.state in [2, 6]:
		return
	_doze -= delta
	if _doze <= 0.0:
		_doze = randf_range(20.0, 30.0)
		_rasp = game.sfx.local("snore", 0.0 if game.state == 2 else -9.0, randf_range(0.96, 1.03))


func _sit(kind: String) -> void:
	if _man.get_meta("kind", "") != kind:
		_man.set_meta("kind", kind)
		_man.mesh = Kit.baked("rider_%s1" % kind, PARTS["rider_%s1" % kind])
	if _man.get_parent() != game.cargo:
		_man.reparent(game.cargo, false)


## Platz neben der Beifahrertür, vom Auto aus gesehen.
func _beside() -> Vector3:
	return Vector3(game._half().x + 0.50, 0.0, -0.20)


## Zur Beifahrertür gehen, bücken, hinein und auf die Rückbank. Fährt das Auto los, sitzt er sofort.
func _climb_in(delta: float, seat: Transform3D) -> Transform3D:
	var t: Track = game.track
	_board += delta
	var at := int(now["i"]) * Track.STEP + 7.0
	var from: Vector3 = game.body.to_local(t.at(at, 12.7))
	var to := _beside()
	from.x = maxf(from.x, to.x)
	# Steht das Auto weiter weg, läuft er schneller.
	var walk := clampf(from.distance_to(to) / PACE, 0.3, 4.0)
	var u := _board - walk
	if u > DUCK + SLIDE or game.vel.length() > 1.0:
		_board = -1.0
		Sfx.play("door_close")
		return seat
	if u > -0.5 and u - delta <= -0.5:
		Sfx.play("door_open")
	door = smoothstep(-0.5, 0.0, u) * (1.0 - smoothstep(DUCK + 0.15, DUCK + SLIDE, u))
	_man.visible = u > DUCK
	_walker.visible = not _man.visible
	_walker.dress(now["kind"])
	_walker.wave = 1.0 - smoothstep(0.0, 0.4, _board)
	_walker.speed = from.distance_to(to) / walk if u < 0.0 else 0.8 * float(u < DUCK)
	_pose(_walker, game.body.global_transform, from, to, clampf(_board / walk, 0.0, 1.0), u / DUCK)
	return Transform3D(seat.basis, Vector3(0.40, 0.05, 0.35)).interpolate_with(seat, smoothstep(0.0, 1.0, (u - DUCK) / SLIDE))


## Ein Stück Weg von from nach to, danach gebückt durch die Tür (into 0 bis 1).
func _pose(w: Walker, frame: Transform3D, from: Vector3, to: Vector3, way: float, into: float) -> void:
	into = smoothstep(0.0, 1.0, into)
	var d := to - from
	var turn := lerp_angle(atan2(-d.x, -d.z), PI / 2, clampf(into * 2.0 + smoothstep(0.88, 1.0, way) * 0.6, 0.0, 1.0))
	w.duck = into
	var at := from.lerp(to, way) + Vector3(-0.75, 0.12, 0.10) * into
	w.global_transform = frame.orthonormalized() * Transform3D(Basis(Vector3.UP, turn), at)


## Aussteigen: von der Rückbank zur Tür hinaus, ein paar Schritte zur Seite und zum Abschied winken.
func _step_off(delta: float) -> void:
	if _exit.is_empty():
		_gone.visible = false
		return
	var t: Track = game.track
	_exit["t"] += delta
	var u: float = _exit["t"] - SLIDE
	var s: float = _exit["s"]
	if absf(game.s - s) > 90.0 or game.state not in [2, 3, 4, 6]:
		_exit = {}
		_gone.visible = false
		return
	if game.vel.length() > 1.0 and u < DUCK and not _exit["out"]:
		_exit["t"] = SLIDE + DUCK
		u = DUCK
	if u > DUCK + 0.5 and not _exit["out"]:
		_exit["out"] = true
		Sfx.play("door_close")
	elif u > -SLIDE * 0.5 and u - delta <= -SLIDE * 0.5:
		Sfx.play("door_open")
	if not _exit["out"]:
		door = maxf(door, smoothstep(-SLIDE * 0.6, -0.1, u) * (1.0 - smoothstep(DUCK, DUCK + 0.5, u)))
	_gone.visible = true
	_gone.dress(_exit["kind"])
	var beside := _beside()
	var frame := Transform3D(Basis(Vector3.UP, t.heading(s) + _exit["head"]), t.at(s, _exit["lat"]))
	# Auf der Fahrbahn bleibt er am Rand stehen, hinter der Leitplanke hätte er nichts verloren.
	var side := maxf(minf(_exit["lat"] + beside.x + 1.6, t.edges(t.main, t.index(s)).y - 0.55) - _exit["lat"], beside.x)
	var goal := Vector3(side, 0.0, -2.6)
	var long := beside.distance_to(goal) / 1.5
	var way := clampf((u - DUCK) / long, 0.0, 1.0)
	if u < DUCK:
		_pose(_gone, frame, beside, beside + Vector3(0.01, 0, 0), 0.0, 1.0 - clampf(u / DUCK, 0.0, 1.0))
		_gone.speed = 0.8
		_gone.visible = u > 0.0
		return
	_gone.duck = 0.0
	_gone.speed = 1.5 if way < 1.0 else 0.0
	_gone.wave = 0.0 if _exit["cross"] else smoothstep(long, long + 0.5, u - DUCK)
	var d := goal - beside
	var turn := lerp_angle(atan2(-d.x, -d.z), -1.2 if _exit["cross"] else 1.9, smoothstep(0.85, 1.0, way))
	_gone.global_transform = frame * Transform3D(Basis(Vector3.UP, turn), beside.lerp(goal, way))


func _read_map() -> void:
	for it: Dictionary in game._items:
		if it["kind"] == "map":
			for c in it["node"].get_children():
				if c is Label3D:
					c.text = directions()


static var PARTS := {
	"rider_plain1": _look.bind("plain"), "rider_sleepy1": _look.bind("sleepy"), "rider_timid1": _look.bind("timid"), "rider_map1": _look.bind("map"),
}


static func _look(kind: String) -> ArrayMesh:
	var c: Array = Walker.LOOKS[kind]
	return Wild._person(c[0], c[1], c[2], c[3], true)
