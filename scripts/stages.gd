class_name Stages
extends Node3D
## Etappen innerhalb einer Fahrt: Nach jeweils gut fünf Kilometern wartet eine Aussichtsbucht mit Fahne. Wer dort hält, bekommt Geld.
## Wer vorbeifährt, verliert nichts: Dann wird die nächste leere Bucht zum Ziel. Der Host rechnet, now geht an alle.
## now: n (Nummer), from (Beginn in m), i (Zielbucht oder -1), t (Fahrzeit in s), hits (Unfälle)

const LONG := 5000.0

var game: Node
var now := {}
var _flag := Node3D.new()
var _cloth := MeshInstance3D.new()
var _words: Array[Label3D] = []
var _passed := -1


func _ready() -> void:
	var pole := MeshInstance3D.new()
	pole.mesh = Kit.baked("stage_pole", PARTS["stage_pole"])
	_flag.add_child(pole)
	_cloth.mesh = Kit.baked("stage_cloth", PARTS["stage_cloth"])
	_cloth.position = Vector3(0, 3.35, 0)
	_flag.add_child(_cloth)
	for z: float in [1.0, -1.0]:
		var l := Label3D.new()
		l.font = UI.font()
		l.font_size = 72
		l.pixel_size = 0.0042
		l.outline_size = 0
		l.modulate = Color(0.16, 0.08, 0.05)
		l.position = Vector3(0.62, 0.0, 0.03 * z)
		l.rotation.y = 0.0 if z > 0.0 else PI
		_cloth.add_child(l)
		_words.append(l)
	_flag.visible = false
	add_child(_flag)


func reset() -> void:
	now = {"n": 1, "from": game.s, "i": -1, "t": 0.0, "hits": 0}
	_passed = -1
	_flag.visible = false


func crashed() -> void:
	if not now.is_empty():
		now["hits"] += 1


func update(delta: float) -> void:
	if now.is_empty():
		return
	if not game.coop.guest and game.state in [2, 6]:
		_host(delta)
	_show()


func _host(delta: float) -> void:
	var t: Track = game.track
	if game.vel.length() > 1.0:
		now["t"] += delta
	if now["i"] < 0:
		if game.s - now["from"] < LONG:
			return
		for b in t.bays:
			var ahead: float = b["i"] * Track.STEP - game.s
			if b["kind"] == "empty" and b["i"] > _passed and ahead > 140.0 and ahead < 460.0:
				now["i"] = b["i"]
				game.shout("Etappe %d endet gleich" % now["n"], "In %d m rechts: ein schöner Platz zum Anhalten" % (int(ahead / 50.0) * 50))
				break
		return
	var gap: float = game.s - now["i"] * Track.STEP
	if gap > 50.0 or t.alt == null and gap < -900.0:
		# Vorbeigefahren: Die nächste Bucht tut es auch.
		_passed = now["i"]
		now["i"] = -1
	elif absf(gap) < 24.0 and game.lat > 6.0 and game.handbrake_on and game.vel.length() < 0.3:
		_arrive()


func _arrive() -> void:
	var clean: bool = now["hits"] == 0
	var pay := mini(2 + int(now["n"]), 6) + (2 if clean else 0)
	game.money += pay
	Sfx.play("coin")
	game.tally("stage")
	game.shout("Etappe %d geschafft!" % now["n"], "%s km in %d:%02d, %s. Du bekommst $%d" % [("%.1f" % ((game.s - now["from"]) / 1000.0)).replace(".", ","), int(now["t"]) / 60, int(now["t"]) % 60, "ganz ohne Unfall" if clean else ("ein Unfall" if now["hits"] == 1 else "%d Unfälle" % now["hits"]), pay])
	_passed = now["i"]
	now = {"n": now["n"] + 1, "from": game.s, "i": -1, "t": 0.0, "hits": 0}


func _show() -> void:
	var i := int(now["i"])
	var t: Track = game.track
	# Nach der Ankunft bleibt die Fahne stehen, bis man weiterfährt.
	if i < 0 and _flag.visible and absf(_flag.get_meta("s") - game.s) < 60.0:
		return
	_flag.visible = i >= 0 and i < t.main.pos.size() - 4 and absf(i * Track.STEP - game.s) < 460.0
	if not _flag.visible:
		return
	_flag.set_meta("s", i * Track.STEP)
	_flag.global_transform = Transform3D(Basis(Vector3.UP, t.main.head[i]), t.at(i * Track.STEP + 15.0, 13.2))
	_cloth.rotation.y = sin(Time.get_ticks_msec() * 0.0016) * 0.22
	for l in _words:
		l.text = "ETAPPE %d" % int(now["n"])


static var PARTS := {"stage_pole": _pole, "stage_cloth": _banner}


static func _pole() -> ArrayMesh:
	var k := Kit.new().use(Kit.WOOD, 0.5, 0.0)
	k.rod(Vector3(0, -0.4, 0), Vector3(0, 3.9, 0), 0.055, Color(0.42, 0.30, 0.19), 10)
	k.use(Kit.PAINT, 0.2, 0.0).blob(Vector3(0, 3.95, 0), Vector3.ONE * 0.10, Color(0.85, 0.62, 0.16), 1, 14, 9, 0.0)
	return k.mesh()


static func _banner() -> ArrayMesh:
	var k := Kit.new().use(Kit.CLOTH, 0.3, 0.0)
	for n in 6:
		k.box(Vector3(0.11 + n * 0.205, 0, sin(n * 1.1) * 0.012), Vector3(0.208, 0.62, 0.02), Color(0.90, 0.58, 0.18) if n % 2 == 0 else Color(0.88, 0.80, 0.62))
	return k.mesh()
