class_name Jobs
extends RefCounted
## Aufträge des alten Kauzes. Nur der Host rechnet; game.job, game.jobs_done und der Zustand der Bucht gehen an alle.
## game.job = [Name, Bucht der Annahme, Zustand (0 läuft, 1 geschafft, 2 verpatzt), Ort des Lasters oder -1]

const JOBS := {
	"can": {"title": "Voller Kanister", "need": "can", "pay": 2,
		"ask": "Mein Generator säuft mehr als ich! Bring mir einen vollen Kanister. Den spuckt manchmal so ein Preisstopp-Kasten aus.",
		"wait": "Wo bleibt mein Kanister? Ich sitz hier im Dunkeln!"},
	"radio": {"title": "Das alte Radio", "need": "radio", "pay": 3,
		"ask": "Ich hab mein Radio beim Picknick auf einem Rastplatz vergessen. Schau auf die Tische in den Parkbuchten!",
		"wait": "Hörst du das? Nein? Eben! Mein Radio fehlt noch."},
	"eggs": {"title": "Rohe Eier", "need": "eggs", "pay": 3,
		"ask": "Diese Eier müssen zu meinem anderen Schuppen. Nimm sie mit, und wehe, du fährst irgendwo dagegen!",
		"wait": "Die Eier! Stell sie auf die Theke, ganz sachte."},
	"ice": {"title": "Eis am Stiel", "need": "ice", "pay": 4,
		"ask": "Zwanzig Erdbeereis für meinen anderen Schuppen! Die Kühlbox ist undicht. Trödelst du, fahren wir Suppe spazieren!",
		"wait": "Es tropft! Es tropft! Bring das Eis endlich zu meinem anderen Schuppen!"},
	"photo": {"title": "Passbild", "need": "photo", "pay": 4,
		"ask": "Ich brauch ein schönes Foto für die Wand! Unterwegs stehen graue Kästen. Fahr mit über 80 dran vorbei, dann drücken die ab!",
		"wait": "Kein Foto? Such dir einen grauen Kasten am Straßenrand und gib Gas! Über 80, hehe."},
	"drunk": {"title": "Fahr wie ich", "need": "", "pay": 3,
		"ask": "Trink einen Schluck hiervon, hehe! Links wird rechts, oben wird unten. Schaff es so bis zu meinem nächsten Schuppen!",
		"wait": "Na, dreht sich alles? Fahr weiter, der nächste Schuppen wartet!"},
	"dog": {"title": "Hund entlaufen", "need": "dog", "pay": 4,
		"ask": "Mein Hund Schraube ist mir davongelaufen! Er sitzt gern auf den Tischen in leeren Parkbuchten. Bring ihn mir heim!",
		"wait": "Schraube! Schraaaube! Hast du ihn denn noch nicht gefunden?"},
	"parcel": {"title": "Die Ladung", "need": "parcel", "pay": 4,
		"ask": "Meine Lieferung kam nie an! Dem Laster ist das Benzin ausgegangen. Er steht bestimmt an einer Tankstelle. Hol mein Paket von der Ladefläche!",
		"wait": "Laster, Tankstelle, Ladefläche, Paket! So schwer ist das nicht."},
	"freddy": {"title": "Der alte Freddy", "need": "note", "pay": 6,
		"ask": "Der alte Freddy hält sich für den Schnellsten hier. Pinker Wagen mit Punkten! Wenn er dich überholt: hol ihn ein und bring mir den Beweis!",
		"wait": "Freddy fährt noch immer mit erhobener Nase herum. Pinker Wagen, Punkte! Gib Gas!"},
	"bet_clean": {"title": "Wette: Ohne Kratzer, Einsatz $3", "need": "", "pay": 7, "bet": true,
		"ask": "Wetten, du schaffst es nicht ohne Unfall bis zu meinem nächsten Schuppen? Drei Dollar Einsatz, sieben zurück!",
		"wait": "Noch stehst du ja am selben Schuppen! Los, und fahr mir ja nirgends dagegen."},
	"bet_fast": {"title": "Wette: Bleifuß, Einsatz $3", "need": "", "pay": 8, "bet": true,
		"ask": "Deine Kiste schafft doch keine 95! Halt das eine halbe Minute am Stück, bevor du mich wiedersiehst. Drei Dollar Einsatz, acht zurück!",
		"wait": "Hier stehst du nur herum! Über 95, eine halbe Minute am Stück, hehe."},
	"bet_near": {"title": "Wette: Haarscharf, Einsatz $3", "need": "", "pay": 9, "bet": true,
		"ask": "Traust du dich? Fünfmal haarscharf an anderen Autos vorbei, bis zum nächsten Schuppen! Drei Dollar Einsatz, neun zurück!",
		"wait": "Fünfmal haarscharf vorbei, hab ich gesagt! Die fahren nicht hier bei mir herum."},
}
const BETS := ["bet_clean", "bet_fast", "bet_near"]
const STAKE := 3
const EASY := ["can", "eggs", "drunk", "radio", "parcel", "dog", "ice", "photo"]
## So lange hält das Eis.
const MELT := 170.0
const PRAISE := ["Hey, das hast du gut gemacht!", "Potzblitz, auf dich ist Verlass!", "Hehe! Ich wusste, du bist genauso verrückt wie ich!", "Donnerwetter! Komm, das hast du dir verdient."]
## Diese Dinge bleiben im Auto liegen, bis man sie abgibt. Platz auf dem Beifahrersitz oder davor.
const REST := {"can": Vector3(0.42, 0.5, -0.12), "dog": Vector3(0.44, 0.50, -0.02), "radio": Vector3(0.36, 0.52, -0.20), "parcel": Vector3(0.44, 0.52, -0.10), "eggs": Vector3(0.40, 0.47, -0.16), "note": Vector3(0.27, 0.62, -0.50), "ice": Vector3(0.44, 0.50, -0.12), "photo": Vector3(0.27, 0.62, -0.50), "map": Vector3(0.34, 0.64, -0.44)}

var game: Node
var _last := ""
var _next := 0.0
var _misses := 0
var _tried := {}
var _bag: Array = []
var _racer := {}
var _wait := 35.0
var _again := 0.0
var _melt := 0.0
var _bet := ""
var _score := 0.0


func _init(g: Node) -> void:
	game = g


func reset() -> void:
	_last = ""
	_misses = 0
	_tried = {}
	_bag = []
	_racer = {}
	_wait = 35.0
	_bet = ""
	_score = 0.0


func has(kind: String) -> bool:
	for it: Dictionary in game._items:
		if it["kind"] == kind:
			return true
	return false


func say(b: Dictionary, text: String) -> void:
	b["say"] = text
	Sfx.play("mumble", -3.0, randf_range(0.9, 1.1))


func ring(b: Dictionary) -> void:
	Sfx.play("bell")
	if b["st"] == 0:
		b["st"] = 1
		b["t"] = 0.0
		b["offer"] = ""
		b["say"] = ""
		Sfx.play("ratchet", 2.0)


## Der Kauz steht am Fenster und sagt, was Sache ist.
func greet(b: Dictionary) -> void:
	var job: Array = game.job
	if job.is_empty():
		offer(b, "Kundschaft! Komm ran, ich beiße nicht. Meistens. " if game.jobs_done == 0 else "Du schon wieder! Gut so. ")
		return
	if JOBS[job[0]].get("bet", false) and (job[2] == 2 or job[1] != b["i"]):
		if job[2] == 1 or job[2] == 0 and job[0] == "bet_clean":
			finish(b)
		else:
			game.job = []
			say(b, "Hahaha! Wette verloren! Deine drei Dollar hab ich schon in Erdnüsse angelegt.")
			_next = 5.0
		return
	if job[2] == 2:
		game.job = []
		say(b, "Erdbeersuppe?! Ich wollte Eis! Ach, vergiss es ..." if job[0] == "ice" else "Rührei?! Ich wollte ganze Eier! Ach, vergiss es ...")
		_next = 5.0
	elif job[0] == "drunk" and job[1] != b["i"]:
		finish(b)
	else:
		var need: String = JOBS[job[0]]["need"]
		say(b, "Du hast ja was für mich! Leg es hier auf die Theke." if need != "" and has(need) and job[1] != b["i"] else JOBS[job[0]]["wait"])


func offer(b: Dictionary, hello := "") -> void:
	if _bag.is_empty():
		_bag = EASY.duplicate()
		_bag.shuffle()
		if game.jobs_done == 0:
			# Der erste Auftrag soll leicht sein.
			_bag.erase("dog")
			_bag.push_back("dog")
	var id: String = b["offer"]
	if id == "":
		if game.jobs_done >= 1 and game.money >= STAKE and not _last in BETS and randf() < 0.3:
			id = BETS.filter(func(k: String) -> bool: return k != _bet)[randi() % (BETS.size() - (1 if _bet in BETS else 0))]
		elif game.jobs_done >= 3 and _last != "freddy" and (game.jobs_done == 3 or randf() < 0.25):
			id = "freddy"
		else:
			id = _bag.pop_front()
			if id == _last and not _bag.is_empty():
				_bag.push_back(id)
				id = _bag.pop_front()
	b["offer"] = id
	say(b, hello + JOBS[id]["ask"])


func accept(b: Dictionary) -> void:
	if b["st"] != 2 or b["offer"] == "" or not game.job.is_empty():
		return
	var id: String = b["offer"]
	if id in BETS:
		if game.money < STAKE:
			say(b, "Ohne Einsatz keine Wette! Komm wieder, wenn du drei Dollar hast.")
			return
		game.money -= STAKE
		_bet = id
		_score = 0.0
	b["offer"] = ""
	game.job = [id, b["i"], 0, -1]
	_last = id
	_misses = 0
	_tried = {}
	_wait = randf_range(25.0, 45.0)
	Sfx.play("coin")
	say(b, {"eggs": "Da stehen sie. Nimm sie mit, aber vorsichtig!", "ice": "Da steht die Box. Los, los, los, es tropft schon!", "drunk": "Prost! Hehehe ... und schön auf der Straße bleiben!"}.get(id, "Abgemacht! Bis zum nächsten Mal, und trödel nicht!"))
	_melt = MELT
	if id in ["eggs", "ice"]:
		put(id, b["i"], Shop.GIVE + Vector3(0, 0.0 if id == "eggs" else 0.06, 0.0))


## Einen Gegenstand am Automaten, im Laden, auf dem Tisch oder auf dem Laster ablegen.
func put(kind: String, place: int, spot: Vector3, back := false) -> void:
	game.spawn_item(kind)
	var it: Dictionary = game._items[-1]
	it.merge({"spot": spot, "bay": place, "fly": false, "stay": false}, true)
	if back:
		it["home"] = spot


func give(b: Dictionary, it: Dictionary) -> bool:
	var job: Array = game.job
	if b["st"] != 2 or job.is_empty() or job[2] != 0 or it["kind"] != JOBS[job[0]]["need"]:
		return false
	if job[0] in ["eggs", "ice"] and job[1] == b["i"]:
		say(b, "Doch nicht hier! Zu meinem ANDEREN Schuppen!")
		return false
	it["node"].queue_free()
	game._items.erase(it)
	finish(b)
	return true


func finish(b: Dictionary) -> void:
	var id: String = game.job[0]
	game.job = []
	game.jobs_done += 1
	game.tally("jobs")
	var pay: int = JOBS[id]["pay"]
	var extra := {"photo": "Haha, dieses Gesicht! Das kommt über die Kasse! ", "ice": "Noch gefroren! Schleck, schleck! ", "note": "Haha! Freddy gibt sich geschlagen! Das häng ich mir übers Bett. ", "dog": "Schraube! Da bist du ja, du Halunke! ", "drunk": "Du lebst ja noch! "}.get(JOBS[id]["need"] if id != "drunk" else "drunk", "") as String
	say(b, extra + PRAISE[randi() % PRAISE.size()])
	Sfx.play("coin")
	var can := id != "can" and randf() < 0.35
	if can:
		pay = maxi(pay - 2, 1)
		put("can", b["i"], Vector3(-0.32, 1.13, 0.72), true)
	for n in pay:
		put("money", b["i"], Vector3(-0.38, 1.05 + 0.012 * n, -0.12 + 0.13 * n), true)
	_next = 7.0


func _betting(id: String) -> bool:
	return not game.job.is_empty() and game.job[0] == id and game.job[2] == 0


## Ein echter Unfall, kein Anstupsen.
func crashed() -> void:
	if _betting("bet_clean"):
		game.job[2] = 2
		game.shout("Wette verloren!", "Ohne Kratzer war das nicht")


func near() -> void:
	if not _betting("bet_near"):
		return
	_score += 1.0
	if _score >= 5.0:
		_won()
	else:
		game.shout("Haarscharf: %d von 5" % int(_score), "", true)


func _won() -> void:
	game.job[2] = 1
	Sfx.play("coin")
	game.shout("Wette gewonnen!", "Hol dir beim nächsten Schuppen dein Geld")


## Unfall: Eier zerbrechen.
func bump(hit: float) -> void:
	if hit > 6.5 and not game.job.is_empty() and game.job[0] == "eggs" and game.job[2] == 0 and has("eggs"):
		game.job[2] = 2
		_lose("eggs")
		Sfx.play("splash", 0.0, 1.4)
		game.shout("Die Eier sind hin!", "Das wird dem Alten nicht gefallen")


func _lose(kind: String) -> void:
	for it: Dictionary in game._items.duplicate():
		if it["kind"] == kind:
			it["node"].queue_free()
			game._items.erase(it)


func update(delta: float) -> void:
	var t: Track = game.track
	var s: float = game.s
	for b in t.bays:
		if b["kind"] != "shop" or b["st"] == 0:
			continue
		b["t"] += delta
		if absf(b["i"] * Track.STEP - s) > 22.0:
			b["st"] = 0
			b["offer"] = ""
			b["say"] = ""
		elif b["st"] == 1 and b["t"] > 1.1:
			b["st"] = 2
			greet(b)
		elif b["st"] == 2 and _next > 0.0:
			_next -= delta
			if _next <= 0.0 and game.job.is_empty():
				offer(b, "Und wenn du schon da bist: ")
	var job: Array = game.job
	if job.is_empty() or job[2] != 0:
		return
	match job[0]:
		"dog", "radio":
			if not has(job[0]):
				for b in t.bays:
					var ahead: float = b["i"] * Track.STEP - s
					if b["kind"] == "empty" and ahead > 40.0 and ahead < 420.0 and not _tried.has(b["i"]):
						_tried[b["i"]] = true
						_misses += 1
						if randf() < 0.55 or _misses > 2:
							put(job[0], b["i"], Vector3(-0.12, 0.80 + (0.115 if job[0] == "radio" else 0.16), 0.0))
							break
		"parcel":
			if not has("parcel"):
				for st in t.stations:
					var ahead: float = st["i"] * Track.STEP - s
					if ahead > 60.0 and ahead < 480.0 and not _tried.has(st["i"]):
						_tried[st["i"]] = true
						_misses += 1
						if randf() < 0.65 or _misses > 1:
							job[3] = st["i"]
							put("parcel", -st["i"], Vector3(-0.10, 1.19, 0.4))
							break
		"ice":
			var before := _melt
			_melt -= delta
			for left: float in [90.0, 40.0]:
				if before > left and _melt <= left:
					game.shout("Das Eis schmilzt!", "Noch etwa %d Sekunden bis zum nächsten Schuppen" % int(left))
			if _melt <= 0.0:
				job[2] = 2
				_lose("ice")
				Sfx.play("splash", -4.0, 1.2)
				game.shout("Das Eis ist geschmolzen!", "Das wird dem Alten nicht gefallen")
		"bet_fast":
			var before := _score
			_score = _score + delta if game.vel.length() > 26.4 else 0.0
			if before < 10.0 and _score >= 10.0:
				game.shout("Bleifuß!", "Noch 20 Sekunden so weiter", true)
			elif before < 20.0 and _score >= 20.0:
				game.shout("Bleifuß!", "Noch 10 Sekunden!", true)
			elif _score >= 30.0:
				_won()
		"freddy":
			_race(delta)


## Freddy zieht vorbei, danach muss man ihn einholen und überholen.
func _race(delta: float) -> void:
	var tr: Traffic = game.traffic
	if has("note"):
		_again = 14.0
		return
	if _racer.get("won", false):
		# Zettel verpasst? Er flattert noch einmal vorbei.
		_again -= delta
		if _again <= 0.0:
			_again = 14.0
			game.spawn_item("note")
		return
	if _racer.is_empty() or not _racer["car"] in tr.cars:
		if not _racer.is_empty():
			_racer = {}
			_wait = randf_range(35.0, 60.0)
			if game.state == 2:
				game.shout("Freddy ist weg", "Er kommt wieder vorbei. Dann gib mehr Gas")
		_wait -= delta
		if _wait <= 0.0 and game.vel.length() > 9.0 and (game.track.alt == null or game.track.fork_at * Track.STEP > game.s + 350.0) and game.state == 2 and not game.track.on_rails(game.s - 80.0, game.s + 100.0):
			_racer = {"car": tr.spawn("freddy", game.s - 60.0, 2.1 if game.lat > 4.0 else 6.2, game.vel.length() + 11.0, 1, "freddy"), "t": 0.0, "ahead": false}
		return
	var c: Dictionary = _racer["car"]
	var gap: float = c["s"] - game.s
	if not _racer["ahead"]:
		c["cruise"] = clampf(game.vel.length() + 11.0, 14.0, 39.0)
		# Weit hinter dem Spieler lässt er sich vom übrigen Verkehr nicht aufhalten.
		c["rush"] = gap < -16.0
		if gap > 16.0:
			_racer["ahead"] = true
			Sfx.play("horn", -4.0, 1.35)
			game.shout("Da ist der alte Freddy!", "Pinker Wagen mit Punkten: Hol ihn ein und überhol ihn")
		return
	_racer["t"] += delta
	# Schnell, aber mit Vollgas zu schaffen. Ist er zu weit weg, lässt er einen wieder herankommen.
	var tired := clampf((_racer["t"] - 25.0) / 30.0, 0.0, 1.0)
	c["cruise"] = clampf(game.vel.length() * 0.95 + 1.0, 14.0, lerpf(25.5, 22.5, tired)) if gap < 90.0 else 17.0
	if _racer["t"] > 90.0:
		c["cruise"] = 36.0
	if gap < -7.0:
		_racer = {"won": true, "car": c}
		c["cruise"] = 9.0
		_again = 14.0
		Sfx.play("horn", -4.0, 0.8)
		game.spawn_item("note")
		game.tally("freddy")
		game.shout("Freddy geschlagen!", "Er wirft dir einen Zettel zu. Fang ihn!")
