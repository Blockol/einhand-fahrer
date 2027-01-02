class_name Goals
extends RefCounted
## Dauerhafte Ziele über alle Fahrten hinweg. Jeder Spieler zählt für sich; was nur der Host merkt, meldet er mit game.tally().

## Kennung, Text, Menge, Tickets. Nach einem Durchgang kommen sie mit höherer Menge wieder.
const LIST := [
	["trip", "Schaffe %d m in einer Fahrt", 2000, 2], ["near", "Fahr %d-mal knapp vorbei", 5, 2], ["money", "Sammle %d Geldscheine ein", 12, 2],
	["cones", "Räum %d Warnkegel ab", 12, 2], ["jobs", "Erledige %d Aufträge", 2, 3], ["night", "Fahr %d m bei Nacht", 3000, 2],
	["wild", "Weiche %d-mal dem Wild aus", 3, 2], ["clean", "Fahr %d m ohne Unfall", 2500, 3], ["photo", "Lass dich %d-mal blitzen", 3, 2],
	["storm", "Fahr %d m im Gewitter", 1500, 2], ["wheels", "Repariere %d Räder", 4, 2], ["dust", "Fahr %d m im Sandsturm", 1500, 2],
	["rocks", "Komm an %d Steinschlägen oder Bäumen vorbei", 3, 3], ["jump", "Spring %d-mal über eine Rampe", 3, 2], ["freddy", "Schlag Freddy %d-mal", 1, 4], ["total", "Fahr zusammen %d m", 15000, 4],
	["train", "Überquere %d Bahnübergänge", 2, 2], ["slide", "Entkomm %d Lawinen", 1, 3], ["cows", "Hup %d Kuhherden von der Straße", 2, 2],
	["bridge", "Fahr über %d alte Holzbrücken", 2, 2], ["ford", "Durchquere %d Bäche", 2, 2], ["keep", "Finde %d Andenken", 1, 3], ["drift", "Drifte %d m", 400, 3], ["stage", "Beende %d Etappen", 2, 4], ["ride", "Nimm %d Anhalter mit", 2, 4], ["place", "Fahr über %d besondere Strecken", 2, 3], ["aid", "Hilf %d Leuten im offenen Gelände", 2, 4], ["fly", "Flieg %d-mal heil über ein Tal", 1, 4],
]
const OPEN := 3

var game: Node
var _last := 0.0
var _part := 0.0
var _clean := 0.0
var _saved := 0.0


func _init(g: Node) -> void:
	game = g


## [[Nummer, Stufe, Stand], ...]
func active() -> Array:
	var d: Dictionary = game.save["goals"]
	while d["open"].size() < OPEN:
		d["open"].append([d["next"] % LIST.size(), d["next"] / LIST.size(), 0])
		d["next"] += 1
	return d["open"]


static func need(a: Array) -> int:
	return int(LIST[a[0]][2] * (1.0 + 0.75 * a[1]))


static func text(a: Array) -> String:
	return LIST[a[0]][1] % need(a)


func reset() -> void:
	_last = 0.0
	_part = 0.0
	_clean = 0.0
	_saved = 0.0


func crashed() -> void:
	_clean = 0.0


func count(id: String, n := 1) -> void:
	_raise(id, n, false)


func _raise(id: String, n: int, best: bool) -> void:
	var list := active()
	for i in list.size():
		var a: Array = list[i]
		if LIST[a[0]][0] != id:
			continue
		a[2] = maxi(a[2], n) if best else a[2] + n
		if a[2] >= need(a):
			var pay: int = LIST[a[0]][3] + int(a[1])
			game.save["tickets"] += pay
			game.ui.toast("Ziel geschafft: " + text(a), "+%d Tickets" % pay)
			game.sfx.local("coin")
			var d: Dictionary = game.save["goals"]
			list[i] = [int(d["next"]) % LIST.size(), int(d["next"]) / LIST.size(), 0]
			d["next"] += 1
			game._store()
		return


## Gefahrene Strecke auf die passenden Ziele verteilen.
func update() -> void:
	var d: float = game.dist - _last
	_last = game.dist
	if d <= 0.0 or d > 200.0:
		return
	_clean += d
	_part += d
	if _part < 10.0:
		return
	var n := int(_part)
	_part -= n
	game.save["total"] += n
	count("total", n)
	_raise("trip", int(game.dist), true)
	_raise("clean", int(_clean), true)
	if game.weather.daylight < 0.3:
		count("night", n)
	if game.weather.kind in ["storm", "dust"]:
		count(game.weather.kind, n)
	_saved += n
	if _saved > 500.0:
		_saved = 0.0
		game._store()
