class_name Track
extends Node3D
## Endlose, zufällig erzeugte Straße. Alle Positionen laufen über den Punktindex (alle STEP Meter).
## main ist die befahrene Strecke, alt der zweite Ast hinter einer Weggabelung.

const STEP := 4.0
const ROWS := 20
const EDGE := 8.5
const VIEW := 130
## So viele Punkte wächst die Strecke voraus: Beim Bauen muss schon feststehen, wohin sie sich später dreht.
const AHEAD := VIEW + ROWS * 4
const KINDS := [["cactus", "cactus", "bush", "bush", "rock", "dead", "scrub"], ["rock", "rock", "bush", "dead", "scrub"], ["fir_snow", "fir_snow", "sap_snow", "fir_snow", "rock", "dead"], ["fir", "fir", "fir", "fir2", "fir2", "sap", "sap", "pine", "leaf", "gold", "fern", "fern", "shrub", "log", "rock"], ["sakura", "sakura", "sakura", "sakura", "sakura_pale", "sakura_pale", "sakura_bush", "shrub", "fern", "rock"]]
const PROPS := ["cactus", "bush", "scrub", "rock", "fir", "fir2", "sap", "pine", "leaf", "gold", "fern", "shrub", "fir_snow", "sap_snow", "dead", "log", "grass", "straw", "pole", "sakura", "sakura_pale", "sakura_bush"]
## Bildkarten: Ausschnitt im Atlas (Pixel), Höhe in Metern, Farbe, Schnee, Biegsamkeit, Anzahl Karten.
const CARDS := {
	# Der grüne Wald hat einen eigenen Atlas (art/forest.webp), alle anderen Gebiete nutzen art/plants.webp.
	"fir": [[Rect2(0, 0, 500, 1024), Rect2(500, 0, 500, 1024)], 14.5, Color(0.80, 0.86, 0.80), 0.0, 0.2, "forest"],
	"fir2": [[Rect2(1000, 0, 420, 1024)], 20.0, Color(0.72, 0.82, 0.78), 0.0, 0.2, "forest"],
	"pine": [[Rect2(1420, 0, 420, 1024)], 18.5, Color(0.78, 0.82, 0.74), 0.0, 0.2, "forest"],
	"sap": [[Rect2(500, 0, 500, 1024), Rect2(0, 0, 500, 1024)], 7.0, Color(0.92, 0.98, 0.84), 0.0, 0.3, "forest"],
	"leaf": [[Rect2(0, 1030, 720, 760), Rect2(720, 1030, 720, 760)], 9.0, Color(0.80, 0.82, 0.70), 0.0, 0.35, "forest"],
	"gold": [[Rect2(720, 1030, 720, 760), Rect2(0, 1030, 720, 760)], 8.0, Color(1.30, 0.86, 0.50), 0.0, 0.35, "forest"],
	"fir_snow": [[Rect2(0, 0, 352, 1024), Rect2(352, 0, 352, 1024)], 15.0, Color(0.50, 0.60, 0.64), 0.5, 0.15],
	"sap_snow": [[Rect2(1124, 0, 440, 740), Rect2(1564, 0, 400, 740)], 7.0, Color(0.52, 0.62, 0.65), 0.55, 0.2],
	"bush": [[Rect2(1124, 740, 420, 420), Rect2(1564, 740, 460, 420)], 1.5, Color(0.80, 0.78, 0.55), 0.0, 0.8],
	"scrub": [[Rect2(1124, 1370, 400, 420)], 1.8, Color(0.85, 0.78, 0.55), 0.0, 0.6],
	"fern": [[Rect2(1440, 1460, 500, 300)], 0.85, Color(0.95, 1.0, 0.85), 0.0, 0.4, "forest"],
	"shrub": [[Rect2(1440, 1030, 500, 420)], 1.7, Color(0.80, 0.85, 0.72), 0.0, 0.6, "forest"],
	# Kirschbäume, gemalt mit tools/sakura.py
	"sakura": [[Rect2(0, 0, 970, 1024), Rect2(1000, 0, 970, 1024)], 9.5, Color(0.96, 0.92, 0.94), 0.0, 0.3, "sakura"],
	"sakura_pale": [[Rect2(0, 1040, 900, 950), Rect2(1000, 0, 970, 1024)], 8.2, Color(1.0, 0.98, 0.98), 0.0, 0.35, "sakura"],
	"sakura_bush": [[Rect2(1000, 1040, 700, 588)], 2.0, Color(0.96, 0.92, 0.94), 0.0, 0.5, "sakura"],
}
const FORK_LEN := 90
const LOT := 26
const LOT_EDGE := 36.0
const BAY := 14
const BAY_EDGE := 14.0
## Automat und Parkplatz in der Bucht, quer zur Straße
const BAY_BOX := 13.2
const BAY_CAR := 11.1

const RAIL_WAVE: Array[float] = [0.0, 0.06, 0.05, 0.0, 0.05, 0.06, 0.0]

enum Biome { DESERT, CANYON, SNOW, FOREST, SAKURA }
const NAMES := ["WÜSTE", "CANYON", "SCHNEE", "WALD", "SAKURA"]
const GROUND := [Color(0.66, 0.51, 0.34), Color(0.50, 0.25, 0.17), Color(0.78, 0.84, 0.89), Color(0.22, 0.29, 0.15), Color(0.60, 0.42, 0.46)]
## Hügelhöhe links und rechts der Straße. Negativ bedeutet Abgrund.
const HILLS := [Vector2(16, 16), Vector2(46, -45), Vector2(38, 30), Vector2(17, 15), Vector2(20, 13)]
## Übliche Steigung je Gebiet, im Schnee geht es am steilsten bergauf und bergab.
const GRADES := [0.035, 0.055, 0.11, 0.07, 0.05]
## Höhe des Berges über einem Tunnel.
const ROOF := 10.5

class Path:
	var pos := PackedVector3Array()
	var head := PackedFloat32Array()
	var biome := PackedInt32Array()
	var color := PackedColorArray()
	var zone := PackedColorArray()        # Anteil der ersten vier Gebiete für den Boden, der Rest ist Sakura
	var hills := PackedVector2Array()
	var edge := PackedFloat32Array()      # rechter Fahrbahnrand
	var gap := PackedByteArray()          # Leitplanke rechts fehlt
	var inner := PackedFloat32Array()     # Abstand zur Gabelachse, mit Vorzeichen der Seite, 0 = frei
	var curve := PackedFloat32Array()
	var lake := PackedFloat32Array()      # Seeufer: Vorzeichen = Seite, Betrag = wie weit das Ufer schon abfällt
	var level := PackedFloat32Array()     # Höhe des Wassers
	var roof := PackedByteArray()         # Tunnel
	var dirt := PackedFloat32Array()      # Naturweg statt Asphalt, 0 bis 1
	var cut := PackedFloat32Array()       # wie weit das Gelände hier auf deep eingeebnet ist, 0 bis 1
	var deep := PackedFloat32Array()
	var mark := PackedByteArray()         # 1 Leitplanke fehlt beidseits, 2 Holzbrücke, 3 Bachbett, 4 Gleise, 5 Aquädukt, 6 Plattform darauf
	var slim := PackedFloat32Array()      # halbe Breite, wo die Straße schmaler ist, sonst 0
	var wide := PackedFloat32Array()      # offenes Gelände: so weit darf man zur Seite fahren, sonst 0
	var place := PackedByteArray()        # besondere Strecke, siehe Places
	var blend := PackedFloat32Array()     # wie stark deren Gelände hier gilt, Vorzeichen = Seite
	var brink := PackedFloat32Array()     # Höhe der Gabelachse gegenüber der Straße
	var field := PackedInt32Array()       # offenes Gebiet: laufender Wegpunkt darin ab 1, Vorzeichen = Seite
	var rail := -1                        # Wegpunkt der Gabelung, hinter der dieser Ast auf alten Gleisen weiterführt

	var sky := false                      # statt Gleisen bricht die Straße ab: Flugstrecke (mark 7)

	## So weit darf man hier auf dieser Seite ins Gelände, 0 heißt: nur die Fahrbahn.
	func roam(i: int, sgn: float) -> float:
		return wide[i] if field[i] == 0 or signf(field[i]) == sgn else 0.0

	## Gleis- und Flugstrecke sind bis zur Kante drüben verschieden lang.
	func past(n: int) -> int:
		return n + (SKY_MORE if sky else 0)

	func copy() -> Path:
		var p := Path.new()
		for key: String in ["pos", "head", "biome", "color", "zone", "hills", "edge", "gap", "inner", "curve", "roof", "lake", "level", "dirt", "brink", "cut", "deep", "mark", "slim", "wide", "place", "blend", "field"]:
			p.set(key, get(key).duplicate())
		p.rail = rail
		p.sky = sky
		return p

var main := Path.new()
var alt: Path
var fork_at := -1
var hazards: Array[Dictionary] = []
var stations: Array[Dictionary] = []
## Garagentore der gerade gebauten Rastplätze, nach Wegpunkt.
var gates := {}
## Parkbuchten mit Automat. st: 0 bereit, 1 rollt, 2 gewonnen, 3 leer
var bays: Array[Dictionary] = []
## Krähenschwärme {i, lat, up, hit} und Bäume, die umstürzen {i, side, t, down}
var flocks: Array[Dictionary] = []
var falls: Array[Dictionary] = []
## Wild, das über die Straße läuft {i, side, t, hit}, Baustellen {i, len} und Blitzer {i, used}
var deer: Array[Dictionary] = []
var works: Array[Dictionary] = []
var cams: Array[Dictionary] = []
## Sprungrampen {i, lat}
var ramps: Array[Dictionary] = []
## Große Ereignisse {i, kind, t, a, len, side, seed, drops}. t: Zeit seit dem Auslösen, a: je Art verschieden (siehe perils.gd).
## rail Bahnübergang, slide Lawine, twist Windhose, ford Bach, bridge Holzbrücke, cows Kühe, load Ladung, mist Nebelbank, wave Welle
var perils: Array[Dictionary] = []
## Platz in Wegpunkten samt Anlauf und Anlauf, auf dem die Straße gerade und eben wird.
const PERILS := {"rail": [28, 16], "ford": [27, 16], "bridge": [40, 16], "cows": [28, 14], "slide": [46, 0], "twist": [16, 0], "load": [44, 0], "mist": [42, 0], "open": [150, 24]}
## Gabelungsschild -> besondere Strecke, die auf diesem Ast folgt
const ROADS := {"r_pass": "pass", "r_dam": "dam", "r_ice": "ice", "r_bed": "bed", "r_coast": "coast", "r_mine": "mine", "r_town": "town", "r_hang": "hang"}
## Offenes Gebiet: Länge in Wegpunkten und wie weit es auf seiner Seite von der Straße wegreicht, in Metern. Die Form steht in land.gd.
const OPEN_LEN := 80
const OPEN_WIDE := 140.0
const BRIDGE := 12
## Gleisstrecke, gezählt ab der Gabelung: Tunnel, Aquädukt mit Plattform in der Mitte, zweiter Tunnel, wieder Straße.
const RAIL_ON := 30
const RAIL_TUNNEL := 62
const RAIL_HIGH := 100
const RAIL_REST := 152
const RAIL_LOW := 214
const RAIL_OUT := 232
const RAIL_END := 250
const RAIL_WIDE := 2.6
## Die Flugstrecke ist um so viele Wegpunkte länger und fällt dabei stetig ab: Man landet tiefer, als man abspringt.
const SKY_MORE := 40
const SKY_FALL := -0.04
## Krümmung im Tunnel vor der Flugstrecke. Das Ende sieht man erst, wenn das Tal dahinter fertig gebaut ist.
const SKY_BEND := 1.0 / 130.0
const DECK := 2.1
const DEPTH := 58.0
var _quiet := -1
var _next_wave := -1
## Enges Straßenstück: erster und letzter Wegpunkt.
var _slim_from := -1
var _slim_until := -1
var _forks := 0
var _last_rail := 0
## Ab diesem Wegpunkt gibt es Abzweigungen zur Flugstrecke, -1 solange niemand Flügel hat.
var sky_from := -1
var _last_sky := 0
var _sky_list: Array = []
var _sky_rail := -1
var vista: Vista
var _was_shore := false
var _next_extra := 80
var _recent: Array[String] = []
var _met := {}
var _want_until := 0
var _next_flock := 260
var _next_open := 300
## Aussichtspunkte: wann der nächste kommt, und das Tal davor.
var _next_view := 330
var _view_due := -1
var lookout: Lookout
var _lookout_at := -1
var _bay_due := -1
var _last_shop := 0
## Besondere Strecken: wann die nächste kommt, welche zuletzt dran waren und bis wohin die jetzige reicht.
var _next_place := 190
var _last_places: Array = []
var _place_until := -1
var _last_task := ""
var _next_fall := 420
var _plain_bays := 0
var obstacles: Array[Dictionary] = []
var swaps: Array = []
## Gast: Die Strecke darf nie weiter wachsen als beim Host. Wo er abbiegt, bestimmt, wie sie weitergeht.
var cap := 1 << 30

var _rng := RandomNumberGenerator.new()
var _noise := FastNoiseLite.new()
## Nur große, runde Wellen: das Gelände, durch das man fährt.
## Landform der offenen Gebiete, nach erstem Wegpunkt.
var _lands := {}
var _chunks := {}
var _alt_chunks := {}
## Offene Arbeitsschritte: [Knoten, Aufruf]. Je Bild einer, sonst stockt das Bild bei jedem neuen Streckenstück.
var _jobs: Array[Array] = []
var _rest := 0
var _state := {}
var _alt_state := {}
var _next_station := 170
var _next_fork := 330
var _mid := PackedVector3Array()
var _fork_bend := 0.0
var _fork_turn := 0.0
var _fork_look := 0
var _sign_off := -1
var _sign_dying := -1
var _next_hazard := 90
## Lange Kiesstrecke: erster und letzter Punkt und seitliche Lage.
var _spill_from := -1
var _spill_end := -1
var _spill_lat := 4.0
var _next_tunnel := 130
var _next_bay := 70
var _last_empty := 0
var _bay_from := -1
var _tunnel_until := -1
var _lot_until := -1
var _fork_free := -1
static var _mats := {}
var _moved := Vector3.ZERO
var _prop_cache := {}


func setup(seed_value: int) -> void:
	_rng.seed = seed_value
	_noise.seed = seed_value
	_noise.frequency = 0.012
	_noise.fractal_octaves = 3
	_lands.clear()
	# Jede Fahrt beginnt woanders. Alles hängt am Startwert, damit es bei allen gleich ist.
	var first: int = [Biome.DESERT, Biome.DESERT, Biome.CANYON, Biome.SNOW, Biome.FOREST, Biome.FOREST, Biome.SAKURA, Biome.SAKURA][_rng.randi() % 8]
	_state = {"curve": 0.0, "target": 0.0, "left": 40, "grade": 0.0, "tgrade": 0.0, "gleft": 60, "biome": first, "bleft": 230, "wind": 0, "turn": 1.0, "wait": -1, "lake": 0, "shore": 0.0, "lside": 1.0, "level": 0.0, "plan": [], "to": null, "rate": 0.0011, "moods": ["hairpin", "narrow"], "pos": Vector3.ZERO, "head": 0.0}
	while main.pos.size() < 230:
		_grow()


static func material(id: String) -> ShaderMaterial:
	if not _mats.has(id):
		var values := {}
		match id:
			"road":
				values = {"road": load("res://art/road.webp"), "ground": _ground_layers()}
			"ground":
				values = {"ground": _ground_layers()}
			"plants":
				values = {"atlas": load("res://art/plants.webp")}
			"forest":
				values = {"atlas": load("res://art/forest.webp")}
			"sakura":
				values = {"atlas": load("res://art/sakura.webp")}
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/%s.gdshader" % ("plants" if id in ["forest", "sakura"] else id))
		for key: String in values:
			m.set_shader_parameter(key, values[key])
		_mats[id] = m
	return _mats[id]


static var _layers: Texture2DArray


static func _ground_layers() -> Texture2DArray:
	if _layers == null:
		_layers = Kit.layers("res://art/ground.webp", 7)
	return _layers


# --- Strecke erzeugen ---

func _grow() -> void:
	var i := main.pos.size()
	if alt != null and i < fork_at + FORK_LEN:
		_grow_fork(i)
		return
	if _state.get("rail", -1) >= 0:
		_grow_tracks(i)
		return
	if i > _fork_free and i >= _next_fork and i > _lot_until + 10:
		_start_fork(i)
		return
	var lot := i <= _lot_until
	if not lot and i >= _next_station and i > _fork_free and i + LOT + 20 < _next_fork:
		_lot_until = i + LOT + 8
		_next_station = i + _rng.randi_range(230, 340)
		lot = true
		stations.append({"i": i + 8 + LOT / 2, "built": false, "gate": 0.0, "up": false})
	# Tunnel nur mit Abstand zu Rastplätzen und Weggabelungen.
	if i >= _next_tunnel and i > _fork_free and not lot and i > _lot_until + 12:
		var long := _rng.randi_range(26, 52)
		if i + long + 14 < mini(_next_station, _next_fork) and _state["biome"] != Biome.DESERT and absf(_state["curve"]) < 0.016 and _state["wait"] < 0 and _state["lake"] <= 0 and i > _bay_from + BAY + 6:
			_tunnel_until = i + long
			_next_tunnel = i + long + _rng.randi_range(150, 330)
		else:
			_next_tunnel = i + 12
	if i >= _next_bay and i > _fork_free and not lot and i > _lot_until + 14 and i > _tunnel_until + 6:
		if _bay_due < 0:
			_bay_due = i
		# Wartet eine Bucht schon länger, rücken Rastplatz, Gabelung und alles Große ein Stück nach hinten.
		if i - _bay_due > 30:
			for key: String in ["_next_station", "_next_fork", "_next_place", "_next_open"]:
				set(key, maxi(get(key), i + BAY + 14))
		if i + BAY + 10 < mini(_next_station, _next_fork) and absf(_state["curve"]) < 0.010:
			_bay_due = -1
			_bay_from = i
			_next_bay = i + _rng.randi_range(95, 165)
			# Der Laden steht immer für sich, dazwischen kommen Automaten und leere Buchten mit Picknicktisch.
			var kind := "shop" if _plain_bays >= 3 or (_plain_bays == 2 and _rng.randf() < 0.55) else ("slots" if _rng.randf() < 0.45 else "empty")
			# Jede Etappe braucht ihr Ziel, deshalb kommt spätestens nach gut vier Kilometern eine leere Bucht.
			if i - _last_empty > 1000:
				kind = "empty"
			# Und der alte Kauz soll auch niemandem zu lange fehlen.
			if i - _last_shop > 1400:
				kind = "shop"
			if kind == "shop":
				_last_shop = i
			if kind == "empty":
				_last_empty = i
			_plain_bays = 0 if kind == "shop" else _plain_bays + 1
			# In manchen leeren Buchten liegt ein Andenken aus diesem Gebiet auf dem Tisch.
			var gift: int = _state["biome"] if kind == "empty" and _rng.randf() < 0.5 else -1
			bays.append({"i": i + BAY / 2, "gift": gift, "kind": kind, "st": 0, "win": "", "t": 0.0, "pull": 0.0, "offer": "", "say": ""})
		else:
			_next_bay = i + 3
	var bay := _bay_from >= 0 and i <= _bay_from + BAY
	if bay:
		_next_tunnel = maxi(_next_tunnel, i + 10)
	var quiet := i <= _quiet
	if quiet:
		# Vor Brücke, Bach und Schienen läuft die Straße gerade und eben aus.
		_state["gleft"] = maxi(_state["gleft"], 3)
		_state["bleft"] = maxi(_state["bleft"], 3)
		_state["tgrade"] = 0.0
		_state["grade"] *= 0.80
		_state["wind"] = 0
	_state["at"] = i
	for f in perils:
		if f["kind"] == "place" and f["task"] == "pass" and f["i"] == i:
			_climb(f)
	_advance(main, _state, lot, bay or quiet)
	if i <= _slim_until:
		main.slim[i] = lerpf(5.2, EDGE, 1.0 - smoothstep(0.0, 1.0, clampf(minf(i - _slim_from, _slim_until - i) / 8.0, 0.0, 1.0)))
	if quiet:
		main.gap[i] = 0
	if quiet or i <= _place_until:
		_form(i)
	_add_wave(i)
	if bay:
		main.gap[i] = 0
		main.edge[i] = lerpf(EDGE, BAY_EDGE, smoothstep(0.0, 1.0, clampf(minf(i - _bay_from, _bay_from + BAY - i) / 3.0, 0.0, 1.0)))
	if i <= _tunnel_until:
		main.roof[i] = 1
		main.gap[i] = 0
	if lot:
		var t := i - (_lot_until - LOT)
		main.edge[i] = lerpf(EDGE, LOT_EDGE, clampf(minf(t, _lot_until - i) / 3.0, 0.0, 1.0)) if t > 0 else EDGE
	var free: bool = not lot and not bay and i > _fork_free and i > _tunnel_until + 12 and i + 12 < _next_fork
	if i >= _next_flock and free:
		_next_flock = i + _rng.randi_range(420, 800)
		flocks.append({"i": i, "lat": [4.0, 4.0, 2.0, 6.0][_rng.randi() % 4], "up": -1.0, "hit": false})
	if i >= _next_fall and free and main.lake[i] == 0.0:
		if main.biome[i] in [Biome.SNOW, Biome.FOREST] and absf(main.curve[i]) < 0.006:
			_next_fall = i + _rng.randi_range(550, 1000)
			_next_hazard = maxi(_next_hazard, i + 25)
			# Sonst läge der Baum genau dort, wo gleich Wild oder eine Baustelle kommt.
			_next_extra = maxi(_next_extra, i + 16)
			falls.append({"i": i, "side": 1.0 if _rng.randf() < 0.75 else -1.0, "t": 0.0, "down": false, "kind": "tree"})
		else:
			_next_fall = i + 6
	if i >= _next_open and i > _fork_free and not lot and not bay and not quiet:
		_add_open(i)
	if i >= _next_view and i > _fork_free and i > _quiet and not lot and not bay:
		_add_view(i)
	if i >= _next_place and i > _fork_free and i > _quiet and not lot and not bay:
		_add_place(i)
	if i >= _next_extra and free and i > _place_until and i > _spill_end + 6:
		_add_extra(i)
	if not lot and i >= _next_hazard and i > _tunnel_until + 3 and not bay:
		_add_hazard(i)
	if i <= _spill_end:
		if lot or bay or i <= _tunnel_until + 3:
			_spill_end = i
		elif (i - _spill_from) % 3 == 0:
			_add_spill(i)


## Steinschlag, Wildwechsel, Baustelle oder Blitzer, je nach Gebiet und nie zweimal dasselbe hintereinander.
func _add_extra(i: int) -> void:
	var list: Array = [["twist", "rail", "cows", "load", "ford", "works", "cam", "ramp"],
		["bridge", "rock", "load", "works", "cam", "ramp", "mist"],
		["slide", "deer", "rail", "bridge", "mist", "works", "cam", "ramp"],
		["mist", "ford", "cows", "deer", "bridge", "rail", "load", "works", "cam", "ramp"],
		["mist", "ford", "deer", "bridge", "rail", "works", "cam", "ramp"]][main.biome[i]]
	# Meist soll etwas Großes kommen. Dafür wird ein Stück auf eine passende Stelle gewartet, sonst kämen nur Blitzer.
	if i > _want_until + 4:
		_want_until = i + 40 if _rng.randf() < 0.55 else i
	# Was gerade erst dran war, kommt so bald nicht wieder.
	list = list.filter(func(k: String) -> bool: return not k in _recent and (i >= _want_until or PERILS.has(k) or k in ["deer", "rock"] or i - _met.get(k, 0) > 600) and _fits(k, i))
	if list.is_empty():
		_next_extra = i + 2
		return
	# Am ehesten kommt, was am längsten nicht dran war.
	var kind := ""
	var best := -1.0
	for k: String in list:
		var rank: float = (i - _met.get(k, -300)) * _rng.randf_range(0.5, 1.0) * (1.7 if k in ["slide", "twist"] else 1.0)
		if rank > best:
			best = rank
			kind = k
	_met[kind] = i
	var big := PERILS.has(kind)
	var room := _room(kind)
	_want_until = i
	_recent.append(kind)
	if _recent.size() > 4:
		_recent.pop_front()
	_next_extra = i + room + _rng.randi_range(8, 36)
	for key: String in ["_next_hazard", "_next_flock", "_next_fall", "_next_bay", "_next_tunnel"]:
		set(key, maxi(get(key), i + room + 6))
	if big:
		var lead: int = PERILS[kind][1]
		perils.append({"i": i + lead, "kind": kind, "t": 0.0, "a": 0.0, "len": {"bridge": BRIDGE, "slide": 40, "mist": 36, "load": 40}.get(kind, 0), "side": 1.0 if _rng.randf() < 0.5 else -1.0, "seed": _rng.randi() % 1000, "drops": []})
		if lead > 0:
			_quiet = i + room
		if kind in ["cows", "rail", "load", "ford"] and i > 900 and _rng.randf() < 0.3:
			# Später auf der Reise kommt manches zusammen: Dann taucht es erst aus dem Nebel auf.
			perils.append({"i": maxi(i + lead - 22, 1), "kind": "mist", "bare": true, "t": 0.0, "a": 0.0, "len": 40, "side": 1.0, "seed": _rng.randi() % 1000, "drops": []})
		hazards = hazards.filter(func(h: Dictionary) -> bool: return h["s"] < (i - 6) * STEP)
	if kind in ["works", "ramp", "rock", "deer"]:
		# Kein Hindernis mitten in einer Kehre.
		_quiet = maxi(_quiet, i + room)
	match kind:
		"works":
			works.append({"i": i, "len": 14, "built": false})
			# Die Baustelle selbst bleibt trocken und ohne Hindernisse davor.
			hazards = hazards.filter(func(h: Dictionary) -> bool: return h["s"] < (i - 12) * STEP)
		"ramp":
			ramps.append({"i": i, "lat": 5.6})
			hazards = hazards.filter(func(h: Dictionary) -> bool: return h["s"] < (i - 14) * STEP)
		"cam":
			cams.append({"i": i, "used": false})
		"rock":
			falls.append({"i": i, "side": 1.0 if _rng.randf() < 0.85 else -1.0, "t": 0.0, "down": false, "kind": "rock"})
		"deer":
			deer.append({"i": i, "side": 1.0 if _rng.randf() < 0.5 else -1.0, "t": 0.0, "hit": false})


func _room(kind: String) -> int:
	return PERILS[kind][0] if PERILS.has(kind) else {"works": 26, "ramp": 22, "cam": 6, "rock": 12, "deer": 12}[kind]


## Passt dieses Ereignis genau hier hin?
func _fits(kind: String, i: int) -> bool:
	var room := _room(kind)
	var big := PERILS.has(kind)
	if main.lake[i] != 0.0 or i + room >= mini(_next_fork, _next_station) or absf(main.curve[i]) > {"works": 0.011, "ramp": 0.008}.get(kind, 0.016):
		return false
	if kind in ["works", "ramp"] and (i < _lot_until + 24 or i < _bay_from + BAY + 22):
		return false
	if big and (_state["wait"] >= 0 or _state["lake"] > 0 or main.dirt[i] > 0.0 or _state.get("rough", 0) > 0 or i < _lot_until + 8 or i < _bay_from + BAY + 6):
		return false
	# Diese Dinge passen nur in ihr Gebiet, also darf es bis dahin nicht wechseln.
	return not kind in ["rail", "cows", "slide", "twist", "ford"] or _state["bleft"] > room


## Formt Gelände und Breite rund um ein großes Ereignis, während die Strecke dort wächst.
func _form(i: int) -> void:
	for p in perils:
		var d: int = i - p["i"]
		match p["kind"]:
			"rail":
				if absi(d) <= 3:
					main.cut[i] = [1.0, 1.0, 0.75, 0.3][absi(d)]
					main.deep[i] = -0.32
				if d in [-1, 0]:
					main.mark[i] = 1
			"ford":
				if absi(d) <= 4:
					main.pos[i].y -= 0.42 * (0.5 + 0.5 * cos(PI * d / 4.0))
					main.cut[i] = [1.0, 1.0, 1.0, 0.5, 0.0][absi(d)]
					main.deep[i] = -0.9
					main.mark[i] = 3
			"bridge":
				if d > -7 and d < BRIDGE + 7:
					main.slim[i] = lerpf(3.4, EDGE, smoothstep(0.0, 1.0, clampf(maxf(-1.0 - d, d - BRIDGE - 1.0) / 5.0, 0.0, 1.0)))
				if d >= 0 and d < BRIDGE:
					main.mark[i] = 2
				if d > 0 and d < BRIDGE:
					main.cut[i] = 0.7 if d in [1, BRIDGE - 1] else 1.0
					main.deep[i] = -28.0
			"cows":
				if absi(d) <= 3:
					main.mark[i] = 1
			"open":
				if d >= 0 and d < OPEN_LEN:
					main.mark[i] = 1
					main.wide[i] = OPEN_WIDE
					main.field[i] = (d + 1) * int(p["side"])
					_lands[i - d] = Land.of(p)
			"view":
				_form_view(p, i, d)
			"place":
				Places.form(main, p, i)


## Aussichtspunkt rechts der Straße: Davor und danach fällt der Hang ab, und die Straße dreht sich später vom Tal weg.
func _add_view(i: int) -> void:
	# Wartet einer schon länger, rückt alles andere Große ein Stück nach hinten, sonst fände sich kaum Platz.
	if _view_due < 0:
		_view_due = i
	if i - _view_due > 60:
		for key: String in ["_next_station", "_next_fork", "_next_open", "_next_bay", "_next_extra", "_next_tunnel"]:
			set(key, maxi(get(key), i + 26))
	if main.lake[i] != 0.0 or _state["wait"] >= 0 or _state["lake"] > 0 or absf(main.curve[i]) > 0.016 or absf(_state["head"]) > 0.75 or main.dirt[i] > 0.0 or _state.get("rough", 0) > 0 or i <= maxi(maxi(_lot_until, _tunnel_until), maxi(_bay_from + BAY, _slim_until)) + 8 or i >= mini(_next_fork, _next_station) - 4 or perils.any(func(p: Dictionary) -> bool: return p["i"] + p["len"] > i - 4) or not _open_side(i, 1.0, 190):
		_next_view = i + 3
		return
	var from := i + Lookout.RUN
	var end := from + Lookout.LEN
	perils.append({"i": from, "kind": "view", "t": 0.0, "a": 0.0, "len": Lookout.LEN, "side": 1.0, "seed": _rng.randi() % 1000, "drops": []})
	_view_due = -1
	_next_view = end + _rng.randi_range(460, 740)
	_quiet = end + 3
	_place_until = end + Lookout.RUN
	_state["bleft"] = maxi(_state["bleft"], end - i + 40)
	_next_fork = maxi(_next_fork, end + 110)
	_next_station = maxi(_next_station, end + 80)
	_next_place = maxi(_next_place, end + 40)
	_next_open = maxi(_next_open, end + 90)
	for key: String in ["_next_hazard", "_next_flock", "_next_fall", "_next_bay", "_next_tunnel", "_next_extra"]:
		set(key, maxi(get(key), end + 24))
	_next_tunnel = maxi(_next_tunnel, end + 70)
	_spill_end = mini(_spill_end, i)
	hazards = hazards.filter(func(h: Dictionary) -> bool: return h["s"] < (i - 4) * STEP)


func _form_view(f: Dictionary, i: int, d: int) -> void:
	var n: int = f["len"]
	if d < -Lookout.RUN or d > n + Lookout.RUN:
		return
	var steep := smoothstep(0.0, 24.0, minf(d + Lookout.RUN, n + Lookout.RUN - d))
	main.hills[i] = Vector2(main.hills[i].x, lerpf(main.hills[i].y, -DEPTH + 6.0, steep))
	main.gap[i] = 0
	if d >= 0 and d < n:
		main.wide[i] = Lookout.room(d)
		main.mark[i] = 1 if main.wide[i] > 0.0 else 0
		main.field[i] = d + 1
		_lands[i - d] = Lookout.Shape.new() if d == 0 else _lands[i - d]
	elif d == n + 3:
		# Im weiten Bogen vom Tal weg, sonst führe man später mitten hindurch.
		_state["plan"] = [{"to": _state["head"] + 0.5, "r": 90.0}, {"n": 56}]
		_state["left"] = 0
		_state["to"] = null
		_state["wind"] = 0
		_state["gleft"] = 66
		_state["tgrade"] = 0.0


## Eine besondere Strecke. Steht sie auf dem Gabelungsschild, kommt genau die, sonst eine, die länger nicht dran war.
func _add_place(i: int) -> void:
	var wish: String = _state.get("place", "")
	if main.lake[i] != 0.0 or _state["wait"] >= 0 or _state["lake"] > 0 or absf(main.curve[i]) > 0.016 or main.dirt[i] > 0.0 or _state.get("rough", 0) > 0 or i <= maxi(maxi(_lot_until, _tunnel_until), maxi(_bay_from + BAY, _slim_until)) + 8 or i >= mini(_next_fork, _next_station) - 4 or perils.any(func(p: Dictionary) -> bool: return p["i"] + p["len"] > i - 6):
		_next_place = i + 2
		return
	var list: Array = Places.WHERE[_state["biome"]].filter(func(k: String) -> bool: return not k in _last_places)
	if list.is_empty():
		list = Places.WHERE[_state["biome"]]
	var id: String = wish if wish in Places.WHERE[_state["biome"]] else list[_rng.randi() % list.size()]
	_state.erase("place")
	_last_places = (_last_places + [id]).slice(-3)
	var long: int = Places.LONG[id]
	var end := i + Places.LEAD + long
	perils.append({"i": i + Places.LEAD, "kind": "place", "t": 0.0, "a": 0.0, "len": long, "side": 1.0 if _rng.randf() < 0.5 else -1.0, "seed": _rng.randi() % 1000, "drops": [], "task": id})
	_place_until = end + 9
	# Nur die Passstraße darf sich winden, alles andere liegt gerade und eben.
	_quiet = i + Places.LEAD - 2 if id == "pass" else end + 4
	_next_place = end + _rng.randi_range(350, 540)
	_state["bleft"] = maxi(_state["bleft"], end - i + 30)
	_next_fork = maxi(_next_fork, end + 26)
	_next_station = maxi(_next_station, end + 18)
	_next_open = maxi(_next_open, end + 50)
	for key: String in ["_next_hazard", "_next_flock", "_next_fall", "_next_bay", "_next_tunnel", "_next_extra"]:
		set(key, maxi(get(key), end + 5))
	_spill_end = mini(_spill_end, i)
	hazards = hazards.filter(func(h: Dictionary) -> bool: return h["s"] < (i - 4) * STEP)


## Kehren und Steigung der Passstraße.
func _climb(f: Dictionary) -> void:
	var s := _state
	var n: int = f["len"]
	var way := -signf(s["head"]) if absf(s["head"]) > 0.2 else 1.0
	s["plan"] = [{"n": 4}]
	for q in 5:
		s["plan"].append({"to": way * _rng.randf_range(0.9, 1.15), "r": _rng.randf_range(29.0, 36.0), "rate": 0.0062})
		s["plan"].append({"n": _rng.randi_range(4, 9), "rate": 0.005})
		way = -way
	s["plan"].append({"to": 0.0, "r": 60.0, "rate": 0.004})
	s["left"] = 0
	s["to"] = null
	s["wind"] = 0
	s["hump"] = 0
	s["gleft"] = n
	s["tgrade"] = 0.10


## Kennung der besonderen Strecke an diesem Wegpunkt, sonst leer.
func place_id(i: int) -> String:
	var code: int = main.place[clampi(i, 0, main.place.size() - 1)]
	return "" if code == 0 else Places.CODE.find_key(code)


func _open_side(i: int, sgn: float, past := 60) -> bool:
	var out := side(main.head[i]) * sgn
	for j in range(maxi(i - past, 0), i - 4, 3):
		if (main.pos[j] - main.pos[i]).dot(out) > 45.0:
			return false
	return true


## Offenes Gebiet: Dafür rücken Gabelung und Rastplatz ein Stück weiter weg, sonst fände sich nie genug Platz.
func _add_open(i: int) -> void:
	var room := _room("open")
	if _state["biome"] == Biome.CANYON or main.lake[i] != 0.0 or _state["wait"] >= 0 or _state["lake"] > 0 or absf(main.curve[i]) > 0.016 or main.dirt[i] > 0.0 or _state.get("rough", 0) > 0 or i <= maxi(maxi(_lot_until, _tunnel_until), maxi(_bay_from + BAY, _slim_until)) + 8 or i >= mini(_next_fork, _next_station) - 4 or perils.any(func(p: Dictionary) -> bool: return p["i"] + p["len"] > i - 4):
		_next_open = i + 2
		return
	# Auf der Seite des Gebiets darf die Straße vorher nicht herumgebogen sein.
	var sgn := 1.0 if _rng.randf() < 0.5 else -1.0
	var free := [sgn, -sgn].filter(func(q: float) -> bool: return _open_side(i, q))
	if free.is_empty():
		_next_open = i + 4
		return
	_next_open = i + _rng.randi_range(740, 1050)
	var list: Array = {Biome.DESERT: ["digs", "photo"], Biome.SNOW: ["fawns", "photo", "hunt"], Biome.FOREST: ["fawns", "sheep", "photo", "hunt"], Biome.SAKURA: ["sheep", "fawns", "photo"]}[_state["biome"]].filter(func(k: String) -> bool: return k != _last_task)
	_last_task = list[_rng.randi() % list.size()]
	perils.append({"i": i + PERILS["open"][1], "kind": "open", "t": 0.0, "a": 0.0, "len": OPEN_LEN, "side": free[0], "seed": _rng.randi() % 1000, "drops": [], "task": _last_task})
	_quiet = i + room
	_state["bleft"] = maxi(_state["bleft"], room + 30)
	_next_fork = maxi(_next_fork, i + room + 20)
	_next_station = maxi(_next_station, i + room + 12)
	for key: String in ["_next_hazard", "_next_flock", "_next_fall", "_next_bay", "_next_tunnel", "_next_extra"]:
		set(key, maxi(get(key), i + room + 6))
	_spill_end = mini(_spill_end, i)
	hazards = hazards.filter(func(h: Dictionary) -> bool: return h["s"] < (i - 6) * STEP)


## Am Seeufer schlägt ab und zu eine Riesenwelle über die Straße.
func _add_wave(i: int) -> void:
	var there := absf(main.lake[i]) >= 1.0
	if there and not _was_shore:
		_next_wave = i + _rng.randi_range(8, 26) if _rng.randf() < 0.8 else -1
	_was_shore = there
	# Nur wo das Wasser wirklich neben der Straße liegt: nicht tief darunter, nicht im Tunnel, nicht auf Gleis- und Flugstrecke.
	if there and i == _next_wave and absf(main.pos[i].y - main.level[i]) < 4.0 and main.mark[i] < 4 and main.cut[i] == 0.0 and main.roof[i] == 0 and not on_rails(i * STEP, i * STEP):
		perils.append({"i": i, "kind": "wave", "t": 0.0, "a": 0.0, "len": 0, "side": signf(main.lake[i]), "seed": _rng.randi() % 1000, "drops": []})


## Der große Vorfall, in dem s gerade liegt, höchstens reach Meter davor oder dahinter.
func peril(kind: String, s: float, before: float, after: float) -> Dictionary:
	for p in perils:
		if p["kind"] == kind and s > p["i"] * STEP - before and s < (p["i"] + p["len"]) * STEP + after:
			return p
	return {}


## Wie dicht der Nebel an dieser Stelle ist, 0 bis 1. Hängt nur vom Ort ab.
func mist(s: float) -> float:
	var p := peril("mist", s, 0.0, 0.0)
	if p.is_empty():
		return 0.0
	var into: float = s - p["i"] * STEP
	return smoothstep(0.0, 40.0, into) * smoothstep(0.0, 32.0, p["len"] * STEP - into)


func _advance(p: Path, s: Dictionary, straight := false, calm := false) -> void:
	s["left"] -= 1
	s["wind"] -= 1
	var winding: bool = s["wind"] > 0
	var flat: bool = s["wait"] >= 0 or s["lake"] > 0
	if winding or straight:
		s["plan"] = []
		s["to"] = null
	if s.get("to") != null:
		# Eine Kehre endet nach ihrem Winkel, nicht nach ihrer Länge. Das Ausdrehen zählt schon mit.
		var left: float = (s["to"] - s["head"]) * s["turn"]
		s["left"] = 2
		if left <= s["curve"] * s["curve"] / (2.0 * s["rate"]) * STEP + 0.02:
			s["to"] = null
			s["left"] = 0
	if s["left"] <= 0:
		if winding:
			# Serpentinen: enge Kurven im Wechsel nach links und rechts.
			s["left"] = _rng.randi_range(15, 24)
			s["turn"] = -s["turn"]
			s["target"] = s["turn"] / _rng.randf_range(55.0, 80.0)
		else:
			if s["plan"].is_empty():
				_plan(s, flat)
			var step: Dictionary = s["plan"].pop_front()
			s["rate"] = step.get("rate", 0.0011)
			s["left"] = step.get("n", 1)
			s["to"] = step.get("to")
			s["target"] = step.get("k", 0.0)
			if s["to"] != null:
				s["turn"] = 1.0 if s["to"] > s["head"] else -1.0
				s["target"] = s["turn"] / step["r"]
	# Nie so weit drehen, dass die Straße sich selbst kreuzt.
	if absf(s["head"]) > (0.95 if winding else 1.3) and signf(s["target"]) == signf(s["head"]):
		s["target"] = -s["target"]
		s["turn"] = signf(s["target"])
		s["to"] = null
		s["left"] = mini(s["left"], 12)
	if straight:
		s["wait"] = -1
		s["lake"] = 0
	s["curve"] = 0.0 if straight else move_toward(s["curve"], 0.0 if calm else s["target"], 0.0022 if winding else maxf(s["rate"], absf(s["curve"]) * 0.14 if calm or absf(s["target"]) < absf(s["curve"]) else 0.0))
	# Lange, gleichmäßige Steigungen statt vieler kleiner Hügel, dazwischen bleibt es eben.
	s["gleft"] -= 1
	if s["gleft"] <= 0:
		var g: float = GRADES[s["biome"]]
		var roll := _rng.randf()
		var up := 1.0 if _rng.randf() < 0.5 else -1.0
		if roll > 0.80 and s["biome"] != Biome.CANYON:
			# Ein See braucht eine ebene Straße: erst auslaufen lassen, dann beginnt das Ufer.
			var long := _rng.randi_range(45, 80)
			s["wait"] = 40
			s["lake"] = long
			s["lside"] = up
			s["gleft"] = 40 + long
			s["tgrade"] = 0.0
			s["wind"] = 0
		elif roll < 0.14 and s["biome"] != Biome.DESERT:
			# Ab und zu ein richtig steiler Abhang.
			s["gleft"] = _rng.randi_range(26, 42)
			s["tgrade"] = -_rng.randf_range(0.17, 0.22)
		elif roll < 0.42 and s["biome"] != Biome.DESERT:
			# Steile Serpentinen, hinauf oder hinunter.
			s["gleft"] = _rng.randi_range(70, 110)
			s["wind"] = s["gleft"]
			s["left"] = 0
			s["tgrade"] = _rng.randf_range(0.08, 0.13) * up
		else:
			s["gleft"] = _rng.randi_range(35, 85)
			s["tgrade"] = 0.0 if roll > 0.74 else _rng.randf_range(0.4, 1.0) * g * up
	s["grade"] = lerpf(s["grade"], 0.0 if straight else s["tgrade"], 0.3 if straight or (s["lake"] > 0 and s["wait"] <= 0) else 0.06)
	if s["wait"] > 0:
		s["wait"] -= 1
		if s["wait"] == 0:
			s["level"] = s["pos"].y - 2.3
	elif s["wait"] == 0 and s["lake"] > 0:
		s["lake"] -= 1
		if s["lake"] == 0:
			s["wait"] = -1
	# Kuppen: kurze Wellen, über die man mit Tempo abhebt.
	s["hump"] = maxi(s.get("hump", 0) - 1, 0)
	var bumpy: bool = s["hump"] > 0 and not flat and not straight and not calm and not winding
	s["swell"] = move_toward(s.get("swell", 0.0), 0.13 if bumpy else 0.0, 0.012 if bumpy else 0.03)
	s["roll"] = s.get("roll", 0.0) + TAU / 16.0 if s["swell"] > 0.0 else 0.0
	s["bleft"] -= 1
	if s["bleft"] <= 0 and not straight:
		s["biome"] = _other_biome(s["biome"])
		s["bleft"] = _rng.randi_range(230, 420)
	s["head"] += s["curve"] * STEP
	s["pos"] += dir(s["head"]) * STEP + Vector3.UP * (s["grade"] + sin(s["roll"]) * s["swell"]) * STEP
	_push(p, s)


## Die nächsten Kurven. Jeder Abschnitt hat ein eigenes Fahrgefühl und kommt nie zweimal hintereinander.
## straight Vollgas, sweep weite Bögen, esses schnelles Links-rechts, hairpin Kehren, corner scharfe Ecke, tighten wird immer enger,
## crest Kuppen, narrow enges Stück, drift gemütliche Landstraße. Je weiter die Fahrt, desto enger und häufiger die schweren.
func _plan(s: Dictionary, flat: bool) -> void:
	var i: int = s.get("at", 0)
	var far := clampf(i / 2600.0, 0.0, 1.0)
	var biome: int = s["biome"]
	var loose := (1.3 if biome == Biome.SNOW else 1.0) * lerpf(1.25, 0.95, far)
	var odds := {"straight": 1.0, "sweep": 1.0, "drift": 0.8, "esses": 1.0 + far * 0.5, "corner": 0.6 + far * 0.6, "tighten": 0.6 + far * 0.5, "hairpin": 0.5 + far * 0.7, "crest": 0.9, "narrow": 0.6}
	match biome:
		Biome.DESERT:
			odds["straight"] = 1.8
			odds["crest"] = 1.5
			odds["hairpin"] *= 0.4
		Biome.CANYON:
			odds["hairpin"] *= 1.7
			odds["tighten"] *= 1.5
			odds["crest"] = 0.3
		Biome.FOREST:
			odds["esses"] *= 1.5
			odds["narrow"] = 1.1
		Biome.SAKURA:
			odds["sweep"] = 1.6
	var clear := mini(_next_station, _next_fork) - i
	if flat:
		for id: String in ["esses", "corner", "tighten", "hairpin", "crest", "narrow"]:
			odds.erase(id)
	# Auch nicht mitten auf einem Rastplatz, in einer Parkbucht oder an einer Brücke: Man käme nicht mehr hinein.
	if clear < 62 or s.get("rough", 0) > 0 or i < 120 or i <= maxi(maxi(_lot_until, _tunnel_until), maxi(_bay_from + BAY, maxi(_quiet, _place_until))) + 2:
		odds.erase("narrow")
	# Dicht vor Rastplatz und Gabelung keine Kehre mehr anfangen, und die Fahrt beginnt sanft.
	if mini(_next_station, _next_fork) - i < 45 or i < 90:
		for id: String in ["hairpin", "corner", "tighten"]:
			odds.erase(id)
	for id: String in s.get("moods", []):
		odds.erase(id)
	var all := 0.0
	for id: String in odds:
		all += odds[id]
	var pick := _rng.randf() * all
	var mood := "drift"
	for id: String in odds:
		pick -= odds[id]
		if pick <= 0.0:
			mood = id
			break
	s["moods"] = (s.get("moods", []) + [mood]).slice(-3)
	s["mood"] = mood
	# Erste Richtung: lieber dorthin, wo die Straße wieder geradeaus führt.
	var way := 1.0 if _rng.randf() < 0.5 else -1.0
	if absf(s["head"]) > 0.35:
		way = -signf(s["head"])
	var plan: Array = []
	match mood:
		"straight":
			plan = [{"to": clampf(s["head"] * 0.4, -0.5, 0.5), "r": 160.0}, {"k": way / _rng.randf_range(900.0, 2000.0), "n": _rng.randi_range(45, 85)}]
		"sweep":
			for n in _rng.randi_range(1, 3):
				plan.append({"k": way / _rng.randf_range(130.0, 210.0), "n": _rng.randi_range(26, 44)})
				way = -way
		"esses":
			for n in _rng.randi_range(4, 7):
				plan.append({"k": way / (_rng.randf_range(58.0, 88.0) * loose), "n": _rng.randi_range(9, 14), "rate": 0.0036})
				way = -way
		"hairpin":
			for n in _rng.randi_range(2, 4):
				plan.append({"to": way * _rng.randf_range(0.95, 1.2), "r": _rng.randf_range(27.0, 36.0) * loose, "rate": 0.0062})
				plan.append({"n": _rng.randi_range(7, 16), "rate": 0.005})
				way = -way
			plan.append({"to": way * _rng.randf_range(0.0, 0.3), "r": 60.0, "rate": 0.004})
		"corner":
			plan = [{"n": _rng.randi_range(12, 22)}, {"to": way * _rng.randf_range(0.9, 1.2), "r": _rng.randf_range(28.0, 38.0) * loose, "rate": 0.0062}, {"n": _rng.randi_range(12, 26)}]
		"tighten":
			for d: Array in [[190.0, 9], [105.0, 9], [56.0 * loose, 10]]:
				plan.append({"k": way / d[0], "n": d[1], "rate": 0.002})
			plan.append({"n": 8, "rate": 0.003})
		"crest":
			s["hump"] = _rng.randi_range(40, 72)
			plan = [{"k": way / _rng.randf_range(350.0, 800.0), "n": s["hump"]}]
		"narrow":
			var n := _rng.randi_range(34, 48)
			_slim_from = i
			_slim_until = i + n
			for key: String in ["_next_hazard", "_next_flock", "_next_fall", "_next_extra", "_next_bay", "_next_tunnel"]:
				set(key, maxi(get(key), i + n + 6))
			hazards = hazards.filter(func(h: Dictionary) -> bool: return h["s"] < (i - 4) * STEP)
			_spill_end = mini(_spill_end, i)
			for q in 3:
				plan.append({"k": way / (_rng.randf_range(75.0, 130.0) * loose), "n": n / 3, "rate": 0.0025})
				way = -way
		_:
			for n in 3:
				plan.append({"k": (0.0 if _rng.randf() < 0.18 else way / _rng.randf_range(90.0, 300.0)), "n": _rng.randi_range(12, 30)})
				way = 1.0 if _rng.randf() < 0.5 else -1.0
	s["plan"] = plan


func _push(p: Path, s: Dictionary) -> void:
	var b: int = s["biome"]
	var n := p.pos.size()
	p.pos.append(s["pos"])
	p.head.append(s["head"])
	p.curve.append(s["curve"])
	p.biome.append(b)
	p.color.append(p.color[n - 1].lerp(GROUND[b], 0.09) if n > 0 else GROUND[b])
	var pure := Color(float(b == 0), float(b == 1), float(b == 2), float(b == 3))
	p.zone.append(p.zone[n - 1].lerp(pure, 0.09) if n > 0 else pure)
	p.hills.append(p.hills[n - 1].lerp(HILLS[b], 0.05) if n > 0 else HILLS[b])
	p.edge.append(EDGE)
	p.roof.append(0)
	var wet: bool = s["wait"] == 0 and s["lake"] > 0
	if s["shore"] == 0.0:
		s["lfix"] = s["lside"]
	s["shore"] = move_toward(s["shore"], 1.0 if wet else 0.0, 1.0 / 12.0)
	p.lake.append(s["shore"] * s.get("lfix", 1.0))
	p.level.append(s["level"])
	p.inner.append(0.0)
	p.cut.append(0.0)
	p.deep.append(0.0)
	p.mark.append(0)
	p.slim.append(0.0)
	p.wide.append(0.0)
	p.field.append(0)
	p.brink.append(0.0)
	p.place.append(0)
	p.blend.append(0.0)
	var rough: int = s.get("rough", 0)
	s["rough"] = maxi(rough - 1, 0)
	p.dirt.append(move_toward(p.dirt[n - 1] if n > 0 else 0.0, 1.0 if rough > 0 else 0.0, 0.125))
	# Im Canyon fehlen ab und zu Stücke der Leitplanke am Abgrund.
	p.gap.append(1 if b == Biome.CANYON and p.hills[n].y < -20.0 and posmod(n * 7 + _noise.seed, 61) < 5 and absf(s["curve"]) < 0.012 else 0)


func _other_biome(b: int) -> int:
	return (b + _rng.randi_range(1, Biome.size() - 1)) % Biome.size()


## Charakter eines Astes hinter einer Weggabelung, so steht er auch auf dem Schild.
const STYLES := {"tunnel": "TUNNEL", "curvy": "KURVEN", "lake": "SEE", "steep": "TALFAHRT", "plain": "LANDSTRASSE", "offroad": "NATURWEG", "rails": "GLEISE", "sky": "FLUG", "r_pass": "PASSSTRASSE", "r_dam": "STAUMAUER", "r_ice": "EISSEE", "r_bed": "FLUSSBETT", "r_coast": "KÜSTENDAMM", "r_mine": "BERGWERK", "r_town": "DORF", "r_hang": "HÄNGEBRÜCKE"}


## Vier Formen: symmetrisch, Abzweig nach einer Seite, weites Y, oder beide Äste schwenken zur selben Seite.
func _start_fork(i: int) -> void:
	fork_at = i
	_fork_free = i + FORK_LEN + AHEAD + 5
	main.rail = -1
	main.sky = false
	alt = main.copy()
	_alt_state = _state.duplicate(true)
	# Spätestens an jeder dritten Gabelung führt ein Ast auf die alten Gleise.
	_forks += 1
	var rails := 0.0
	if _forks - _last_rail > 1 or _last_rail == 0:
		if _rng.randf() < 0.5 or _forks - _last_rail >= 2:
			_last_rail = _forks
			rails = 1.0 if _rng.randf() < 0.5 else -1.0
	# Mit Flügeln führt gleich die nächste Gabelung zur Flugstrecke, danach jede zweite.
	var sky := 0.0
	if sky_from >= 0 and i >= sky_from and (_last_sky == 0 or _forks - _last_sky > 1):
		if rails != 0.0:
			_last_rail = _forks - 1
			rails = 0.0
		_last_sky = _forks
		sky = 1.0 if _rng.randf() < 0.5 else -1.0
	var here: int = _state["biome"]
	var wild := here in [Biome.SNOW, Biome.FOREST]
	var same := _rng.randf() < 0.6
	var off := same and wild and _rng.randf() < 0.5 and rails == 0.0 and sky == 0.0
	var shape := 1 if off else _rng.randi_range(0, 3)
	# 1 = nach links. Lieber dorthin abknicken, wo die Straße wieder geradeaus führt.
	var turn := 1.0 if _rng.randf() < 0.5 else -1.0
	if absf(_state["head"]) > 0.3:
		turn = -signf(_state["head"])
	_fork_bend = [1.0 / 150.0, 1.0 / 150.0, 1.0 / 100.0, 1.0 / 180.0][shape]
	_fork_turn = [0.0, _fork_bend, 0.0, _fork_bend * 1.5][shape] * turn
	_fork_look = _rng.randi_range(0, 2)
	if not same:
		_state["biome"] = _other_biome(here)
		# Der andere Ast führt in ein drittes Gebiet.
		_alt_state["biome"] = _other_biome(here)
		while _alt_state["biome"] == _state["biome"]:
			_alt_state["biome"] = _other_biome(here)
	# main führt nach rechts, alt nach links.
	_state["side"] = 1.0
	_alt_state["side"] = -1.0
	var used := ""
	for s: Dictionary in [_state, _alt_state]:
		s["wait"] = -1
		s["lake"] = 0
		s["wind"] = 0
		s["rough"] = 0
		s["plan"] = []
		s["to"] = null
		s["hump"] = 0
		s["swell"] = 0.0
		s["bleft"] = _rng.randi_range(260, 420)
		var pool: Array = ["tunnel", "curvy", "lake", "steep", "plain"]
		if s["biome"] == Biome.DESERT:
			pool = ["curvy", "lake", "plain"]
		elif s["biome"] == Biome.CANYON:
			pool = ["tunnel", "curvy", "steep", "plain"]
		pool.erase(used)
		# Oft führt ein Ast zu einer besonderen Strecke, sie steht dann auf dem Schild.
		if _rng.randf() < 0.6:
			pool = Places.WHERE[s["biome"]].map(func(k: String) -> String: return "r_" + k).filter(func(k: String) -> bool: return k != used)
		s["style"] = pool[_rng.randi() % pool.size()]
		if off and s["side"] == -turn:
			s["style"] = "offroad"
		if rails == s["side"]:
			s["style"] = "rails"
			s["bleft"] = 400
		if sky == s["side"]:
			s["style"] = "sky"
			s["bleft"] = 400
		used = s["style"]
	# Gedachte Mittellinie: Sie trennt das Gelände der beiden Äste und darf selbst abbiegen.
	_mid = PackedVector3Array([main.pos[i - 1]])
	var h: float = _state["head"]
	var g: float = _state["grade"]
	for n in FORK_LEN + 80:
		h += (_fork_turn if n < 18 else 0.0) * STEP
		g = move_toward(g, 0.0, 0.01)
		_mid.append(_mid[n] + dir(h) * STEP + Vector3.UP * g * STEP)
	_grow_fork(i)


func _grow_fork(i: int) -> void:
	var n := i - fork_at
	for pair: Array in [[main, _state], [alt, _alt_state]]:
		var p: Path = pair[0]
		var s: Dictionary = pair[1]
		var style: String = s["style"]
		var apart := _fork_bend if n < 18 else sin(n * 0.09) / 500.0
		var climb := 0.0
		if n >= 22 and style in ["curvy", "offroad"]:
			apart = cos((n - 22) * 0.17) / (72.0 if style == "curvy" else 88.0) * clampf((n - 21) / 6.0, 0.0, 1.0)
		if style == "sky" and n >= 56:
			apart = SKY_BEND * smoothstep(55.0, 63.0, n)
		if n >= 32:
			climb = {"tunnel": 0.07, "steep": -0.10, "offroad": 0.05 * sin(n * 0.21)}.get(style, 0.0)
		s["curve"] = (_fork_turn if n < 18 else 0.0) - apart * s["side"]
		s["grade"] = move_toward(s["grade"], climb, 0.01)
		s["head"] += s["curve"] * STEP
		s["pos"] += dir(s["head"]) * STEP + Vector3.UP * s["grade"] * STEP
		if style == "offroad" and n == 14:
			s["rough"] = _rng.randi_range(130, 175)
		if style == "rails" and n == 22:
			s["rough"] = RAIL_END - 10 - n
			p.rail = fork_at
		if style == "sky" and n == 22:
			p.rail = fork_at
			p.sky = true
		_push(p, s)
		if style in ["rails", "sky"]:
			_lay_tracks(p, i, n)
		p.gap[i] = 0
		if style == "tunnel" and n >= 54 and n < 84:
			p.roof[i] = 1
		var reach := _reach(s["pos"], side(s["head"]) * -s["side"], n)
		p.inner[i] = -s["side"] * maxf(reach.x, 0.01)
		p.brink[i] = reach.y - s["pos"].y
		# Den Canyon-Abgrund erst nach der Gabelung beginnen lassen.
		p.hills[i] = p.hills[i].clampf(6.0, 60.0) if n < FORK_LEN - 1 else p.hills[i]
		s["left"] = 1
		s["target"] = 0.0
		if n == FORK_LEN - 1:
			_set_off(s)
	if n == FORK_LEN - 1:
		_next_station = maxi(_next_station, i + 40)
		_next_fork = i + _rng.randi_range(380, 620)
		_next_hazard = i + 20


## Breite und Art der Gleisstrecke an dieser Stelle.
func _lay_tracks(p: Path, i: int, n: int) -> void:
	if p.sky:
		p.hills[i] = p.hills[i].clampf(6.0, 24.0)
		if n >= RAIL_TUNNEL and n < RAIL_HIGH:
			p.roof[i] = 1
		elif n >= RAIL_HIGH and n < p.past(RAIL_LOW):
			p.cut[i] = 1.0
			# Der Talboden bleibt auf gleicher Höhe, auch wenn die gedachte Straße fällt.
			p.deep[i] = -DEPTH + p.pos[p.rail + RAIL_HIGH].y - p.pos[i].y
			p.mark[i] = 7
		return
	if n >= 23:
		p.slim[i] = lerpf(EDGE, RAIL_WIDE, smoothstep(23.0, 36.0, n)) if n < RAIL_OUT + 3 else lerpf(RAIL_WIDE, EDGE, smoothstep(RAIL_OUT + 3.0, RAIL_END, n))
	p.hills[i] = p.hills[i].clampf(6.0, 24.0)
	if n >= RAIL_ON and n < RAIL_END - 8:
		p.mark[i] = 4
	if n >= RAIL_TUNNEL and n < RAIL_HIGH or n >= RAIL_LOW and n < RAIL_OUT:
		p.roof[i] = 1
	if n >= RAIL_HIGH and n < RAIL_LOW:
		p.cut[i] = 1.0
		p.deep[i] = -DEPTH
		p.mark[i] = 5
		p.slim[i] = DECK
		var d := mini(n - RAIL_REST, RAIL_REST + 10 - n)
		if d >= 0:
			p.slim[i] = lerpf(DECK, 5.4, smoothstep(0.0, 3.0, d))
			p.mark[i] = 6


## Die Gleisstrecke nach der Gabelung: Tunnel, Aquädukt, Tunnel und zurück auf die Straße.
func _grow_tracks(i: int) -> void:
	var s := _state
	var n: int = i - s["rail"]
	var bend := cos((n - RAIL_HIGH) * 0.055) / 420.0 if n >= RAIL_HIGH and n < main.past(RAIL_LOW) else 0.0
	s["curve"] = move_toward(s["curve"], bend, 0.0011)
	s["grade"] = move_toward(s["grade"], SKY_FALL if main.sky and n >= RAIL_HIGH and n < main.past(RAIL_LOW) - 6 else 0.0, 0.01)
	s["head"] += s["curve"] * STEP
	s["pos"] += dir(s["head"]) * STEP + Vector3.UP * s["grade"] * STEP
	_push(main, s)
	main.gap[i] = 0
	_lay_tracks(main, i, n)
	if n >= main.past(RAIL_END):
		s["rail"] = -1
		s["left"] = 14
		s["target"] = 0.0
		s["gleft"] = 30
		s["tgrade"] = 0.0
		s["bleft"] = _rng.randi_range(200, 380)
		_next_hazard = maxi(_next_hazard, i + 24)


## Liegt zwischen diesen Streckenmetern die Gleisstrecke? Dort fährt außer den Spielern niemand.
func on_rails(from: float, to: float) -> bool:
	return main.rail >= 0 and to > (main.rail + 16) * STEP and from < (main.rail + main.past(RAIL_END) + 2) * STEP


## Münzen und Hindernisse der Flugstrecke, auf der die Spieler gerade sind.
func sky_items() -> Array:
	if not main.sky or main.rail < 0:
		return []
	if _sky_rail != main.rail:
		_sky_rail = main.rail
		_sky_list = Soar.plan(hash([_noise.seed, main.rail, "himmel"]))
	return _sky_list


## So geht es nach der Gabelung weiter, damit die Wahl einen Unterschied macht.
func _set_off(s: Dictionary) -> void:
	match s["style"]:
		"tunnel":
			s["gleft"] = 45
			s["tgrade"] = 0.10
		"curvy":
			s["wind"] = 100
			s["left"] = 0
			s["gleft"] = 100
			s["tgrade"] = 0.03
		"lake":
			s["wait"] = 6
			s["lake"] = 70
			s["lside"] = s["side"]
			s["gleft"] = 76
			s["tgrade"] = 0.0
		"steep":
			s["gleft"] = 34
			s["tgrade"] = -0.18
		"rails", "sky":
			s["rail"] = fork_at
		var road when ROADS.has(road):
			s["place"] = ROADS[road]
			s["bleft"] = 520
			s["left"] = 30
			s["gleft"] = 50
			s["tgrade"] = 0.0
		"offroad":
			s["wind"] = s["rough"]
			s["left"] = 0
			s["gleft"] = 24
			s["tgrade"] = 0.07
		_:
			s["left"] = 50
			s["gleft"] = 60
			s["tgrade"] = 0.0


## Abstand vom Punkt in Richtung out bis zur Mittellinie (x) und deren Höhe dort (y).
func _reach(from: Vector3, out: Vector3, n: int) -> Vector2:
	var best := Vector2(INF, from.y)
	for j in range(maxi(n - 2, 0), _mid.size() - 1):
		var a := _mid[j] - from
		var d := _mid[j + 1] - _mid[j]
		var det := out.x * d.z - out.z * d.x
		if absf(det) < 1e-5:
			continue
		var t := (a.x * d.z - a.z * d.x) / det
		var u := (a.x * out.z - a.z * out.x) / det
		if u >= -0.001 and u <= 1.001 and t > -0.5 and t < best.x:
			best = Vector2(t, lerpf(_mid[j].y, _mid[j + 1].y, u))
	if best.x == INF:
		# Kein Schnittpunkt: nächster Punkt der Mittellinie
		for q in _mid:
			var l := Vector2(q.x - from.x, q.z - from.z).length()
			if l < best.x:
				best = Vector2(l, q.y)
	return best


func _add_hazard(i: int) -> void:
	_next_hazard = i + _rng.randi_range(28, 75)
	var kinds: Array = [["gravel"], ["gravel", "gravel", "gravel", "mud"], ["ice", "ice", "drift"], ["gravel", "gravel", "mud"], ["gravel", "mud"]][main.biome[i]]
	# Ab und zu liegt der Kies nicht vereinzelt, sondern 60 bis 140 Meter am Stück.
	if main.biome[i] != Biome.SNOW and _rng.randf() < 0.22:
		_spill_from = i
		_spill_end = i + _rng.randi_range(14, 34)
		_spill_lat = [4.0, 4.0, 3.0, -3.5][_rng.randi() % 4]
		_next_hazard = _spill_end + _rng.randi_range(35, 75)
		return
	var lat: float = [-4.0, 4.0, 4.0, 2.0, 6.0][_rng.randi() % 5]
	hazards.append({"kind": kinds[_rng.randi() % kinds.size()], "s": i * STEP, "lat": lat, "len": _rng.randf_range(7, 16), "wid": _rng.randf_range(2.4, 4.2), "used": false})


## Ein Stück der langen Kiesstrecke. Je weiter hinein, desto tiefer der Kies.
func _add_spill(i: int) -> void:
	var n := (i - _spill_from) / 3
	hazards.append({"kind": "gravel", "s": i * STEP, "lat": _spill_lat + sin(n * 0.9) * 0.5, "len": 17.0, "wid": _rng.randf_range(3.2, 4.0),
		"used": n % 4 != 0, "deep": clampf(n / 6.0, 0.0, 1.0), "lift": 0.012 * (n % 2)})


# --- Abfragen ---



static func dir(h: float) -> Vector3:
	return Vector3(-sin(h), 0, -cos(h))


static func side(h: float) -> Vector3:
	return Vector3(cos(h), 0, -sin(h))


func at(s: float, lat: float, use_alt := false) -> Vector3:
	var p := alt if use_alt and alt else main
	var f := clampf(s / STEP, 0.0, p.pos.size() - 1.001)
	var i := int(f)
	var h := lerpf(p.head[i], p.head[i + 1], f - i)
	return p.pos[i].lerp(p.pos[i + 1], f - i) + side(h) * lat


func heading(s: float, use_alt := false) -> float:
	var p := alt if use_alt and alt else main
	var f := clampf(s / STEP, 0.0, p.pos.size() - 1.001)
	return lerpf(p.head[int(f)], p.head[int(f) + 1], f - int(f))


func slope(s: float) -> float:
	# Zwischen den Punkten weich übergehen, sonst nickt das Auto alle vier Meter.
	var f := clampf(s / STEP - 0.5, 0.0, main.pos.size() - 3.001)
	var i := int(f)
	return lerpf(main.pos[i + 1].y - main.pos[i].y, main.pos[i + 2].y - main.pos[i + 1].y, f - i) / STEP


## Liefert (s, seitlicher Versatz) in der Nähe von near.
func project(pos: Vector3, near: float, use_alt := false) -> Vector2:
	var p := alt if use_alt and alt else main
	var best := Vector2(near, 0)
	var best_d := INF
	var c := int(near / STEP)
	for i in range(maxi(c - 6, 0), mini(c + 7, p.pos.size() - 1)):
		var a := p.pos[i]
		var d := p.pos[i + 1] - a
		d.y = 0
		var r := pos - a
		r.y = 0
		var t := clampf(r.dot(d) / d.length_squared(), 0.0, 1.0)
		var off := r - d * t
		if off.length_squared() < best_d:
			best_d = off.length_squared()
			best = Vector2((i + t) * STEP, off.dot(side(p.head[i])))
	# Genau die Umkehrung von at(): Beim Gast wird ständig hin- und zurückgerechnet, sonst wandert das Auto in Kurven.
	for k in 3:
		var off := pos - at(best.x, best.y, use_alt)
		var h := heading(best.x, use_alt)
		best += Vector2(off.dot(dir(h)), off.dot(side(h)))
	return best


func biome_at(s: float) -> int:
	return main.biome[clampi(int(s / STEP), 0, main.biome.size() - 1)]


func index(s: float) -> int:
	return clampi(int(s / STEP), 0, main.pos.size() - 1)


## Wechselt auf den anderen Ast. Gibt true zurück, wenn getauscht wurde.
func choose(pos: Vector3, s: float) -> bool:
	if alt == null or s < fork_at * STEP + 12.0:
		return false
	var a := absf(project(pos, s).y)
	var b := absf(project(pos, s, true).y)
	if b >= a - 0.5:
		return false
	swaps.append(main.pos.size())
	swap()
	return true


## Auf welchem Ast der letzten Gabelung man ist: -1 links, 1 rechts.
func taken() -> int:
	return int(_state.get("side", 1.0))


## Gast oder später Dazugekommene: dieselbe Strecke bis s nachbauen.
func replay(s: float, list: Array) -> bool:
	var swapped := false
	while swaps.size() < list.size():
		while main.pos.size() < int(list[swaps.size()]):
			_grow()
			_clear_alt(main.pos.size() - AHEAD)
		swaps.append(int(list[swaps.size()]))
		if alt:
			swap()
			swapped = true
	while main.pos.size() < mini(int(s / STEP) + AHEAD, cap):
		_grow()
		_clear_alt(main.pos.size() - AHEAD)
	return swapped


func _clear_alt(here: int) -> void:
	if alt and here > fork_at + FORK_LEN - 5:
		for n: Node3D in _alt_chunks.values():
			n.queue_free()
		_alt_chunks = {}
		alt = null
		fork_at = -1


func swap() -> void:
	var p := main
	main = alt
	alt = p
	var c := _chunks
	_chunks = _alt_chunks
	_alt_chunks = c
	for key: int in c.keys():
		if (key + 1) * ROWS <= fork_at + 1:
			_chunks[key] = c[key]
			c.erase(key)
	var st := _state
	_state = _alt_state
	_alt_state = st
	if main.rail >= 0 and main.rail == fork_at:
		# Was für den anderen Ast schon ausgestreut war, läge sonst auf den Gleisen.
		hazards = hazards.filter(func(h: Dictionary) -> bool: return h["s"] < fork_at * STEP)
		_spill_end = -1


func shift(offset: Vector3) -> void:
	_moved -= offset
	for p: Path in [main, alt]:
		if p:
			for i in p.pos.size():
				p.pos[i] += offset
	for d: Dictionary in [_chunks, _alt_chunks]:
		for n: Node3D in d.values():
			n.position += offset
	for i in _mid.size():
		_mid[i] += offset
	if vista:
		vista.position += offset
	if lookout:
		lookout.position += offset
	for o in obstacles:
		o["pos"] += offset
	for st: Dictionary in [_state, _alt_state]:
		if st.has("pos"):
			st["pos"] += offset


# --- Aufbau der sichtbaren Stücke ---

func update(s: float, all := false) -> void:
	var here := int(s / STEP)
	# Vor und auf der Flugstrecke reicht der Bau bis zur anderen Talseite, sonst sähe man sie entstehen.
	var soon := main.sky and main.rail >= 0 and here > main.rail + 24 and here < main.rail + main.past(RAIL_LOW)
	_show_lookout(here, all)
	while main.pos.size() < mini(here + AHEAD + (SKY_MORE if soon else 0), cap):
		_grow()
	# In einem offenen Gebiet kann man kehrtmachen, dort bleibt alles bis zu seinem Anfang stehen.
	var back := here
	for f in perils:
		if f["kind"] in ["open", "view"] and here >= f["i"] - 2 and here < f["i"] + f["len"] + 8:
			back = f["i"] - 4
	var first := maxi(mini(here - 25, back), 0) / ROWS
	var last := (here + VIEW) / ROWS
	if soon:
		last = maxi(last, (main.rail + main.past(RAIL_OUT) + 10) / ROWS)
	first = _show_heights(here, first, all)
	for key: int in _chunks.keys():
		if key < first - 1:
			_chunks[key].queue_free()
			_chunks.erase(key)
	_clear_alt(here)
	obstacles = obstacles.filter(func(o: Dictionary) -> bool: return o["i"] > mini(here - 40, back))
	bays = bays.filter(func(b: Dictionary) -> bool: return b["i"] > here - 60)
	flocks = flocks.filter(func(f: Dictionary) -> bool: return f["i"] > here - 40)
	falls = falls.filter(func(f: Dictionary) -> bool: return f["i"] > here - 40)
	deer = deer.filter(func(f: Dictionary) -> bool: return f["i"] > here - 40)
	works = works.filter(func(f: Dictionary) -> bool: return f["i"] > here - 50)
	perils = perils.filter(func(f: Dictionary) -> bool: return f["i"] + f["len"] > here - 40)
	ramps = ramps.filter(func(f: Dictionary) -> bool: return f["i"] > here - 40)
	cams = cams.filter(func(f: Dictionary) -> bool: return f["i"] > here - 40)
	hazards = hazards.filter(func(h: Dictionary) -> bool: return h["s"] > s - 120.0)
	# Weit voraus reicht jedes dritte Bild ein Schritt, sonst häuft sich die Arbeit nach einer Weggabelung.
	_rest -= 1
	if not all and not soon and _rest > 0 and not _jobs.is_empty() and _jobs[0][2] > here + 75:
		return
	_rest = 3
	while not _jobs.is_empty():
		var job: Array = _jobs.pop_front()
		if is_instance_valid(job[0]) and not job[0].is_queued_for_deletion():
			job[1].call()
			# Steht ein Stück schon dicht vor dem Auto, wird es sofort ganz fertig.
			if not all and job[2] > here + 45:
				return
	for c in range(first, last + 1):
		if not _chunks.has(c) and (c + 1) * ROWS + 1 < main.pos.size():
			_chunks[c] = _build(main, c, false)
			if not all:
				return
			_finish()
		if alt and (c + 1) * ROWS >= fork_at and not _alt_chunks.has(c) and (c + 1) * ROWS + 1 < alt.pos.size():
			_alt_chunks[c] = _build(alt, c, true)
			if not all:
				return
			_finish()


## Das Tal vor dem nächsten Aussichtspunkt. Es entsteht, solange es noch weit hinter dem Dunst liegt.
func _show_lookout(here: int, all: bool) -> void:
	var f := {}
	for q in perils:
		if q["kind"] == "view" and here > q["i"] - VIEW - 20 and here < q["i"] + q["len"] + 90 and main.pos.size() > q["i"] + q["len"]:
			f = q
			break
	# Wer auf den anderen Ast wechselt oder weit daran vorbei ist, braucht es nicht mehr.
	if lookout and (f.is_empty() or f["i"] != _lookout_at):
		lookout.queue_free()
		lookout = null
	if f.is_empty():
		return
	if lookout == null:
		_lookout_at = f["i"]
		var mid: int = f["i"] + Lookout.LEN / 2
		lookout = Lookout.new()
		lookout.transform = Transform3D(Basis(Vector3.UP, main.head[mid] - PI / 2), main.pos[mid])
		add_child(lookout)
		lookout.prepare(self, f)
	if all:
		lookout.finish()


## Auf dem Aquädukt sieht man weit: Das Tal wird im Tunnel davor gebaut, und der Berg dahinter bleibt stehen.
func _show_heights(here: int, first: int, all: bool) -> int:
	for d: Array in [[main, _chunks], [alt, _alt_chunks]]:
		if d[0] and d[0].rail >= 0 and here < d[0].rail + d[0].past(RAIL_OUT):
			# Von der Straße aus darf man noch nichts davon sehen, dort kann der andere Ast liegen.
			var on: bool = d[0] == main and here >= main.rail + RAIL_TUNNEL - 1
			for key: int in d[1]:
				if key * ROWS >= d[0].rail + RAIL_HIGH - ROWS:
					d[1][key].visible = on
	var n := here - main.rail
	# Im Tunnel sieht man vom anderen Ast nichts mehr, er stünde sonst im Tal herum.
	if main.rail >= 0 and n >= RAIL_TUNNEL - 1 and main.rail == fork_at:
		for key: int in _alt_chunks:
			_alt_chunks[key].visible = false
	if main.rail < 0 or n < RAIL_TUNNEL - 30 or n > main.past(RAIL_OUT) - 4:
		if vista:
			vista.queue_free()
			vista = null
		return first
	if vista == null and main.pos.size() > main.rail + RAIL_HIGH:
		var i := main.rail + RAIL_HIGH
		vista = Vista.new()
		vista.transform = Transform3D(Basis(Vector3.UP, main.head[i]), main.pos[i])
		add_child(vista)
		if main.sky:
			vista.long += SKY_MORE * STEP
			vista.drop = -SKY_FALL * vista.long
		vista.setup(self, main.biome[i], _noise, hash([_noise.seed, main.rail]))
		if main.sky:
			var sky := Soar.new()
			vista.add_child(sky)
			sky.setup(self, sky_items())
	if vista:
		vista.visible = n >= RAIL_TUNNEL - 1
		if all:
			vista.finish()
	return mini(first, (main.rail + RAIL_TUNNEL + 20) / ROWS)


func _finish() -> void:
	for job in _jobs:
		if is_instance_valid(job[0]) and not job[0].is_queued_for_deletion():
			job[1].call()
	_jobs.clear()


## Seitlicher Rand der Fahrbahn: links negativ, rechts positiv.
func edges(p: Path, i: int) -> Vector2:
	var e := Vector2(-EDGE, p.edge[i]) if p.slim[i] == 0.0 else Vector2(-p.slim[i], p.slim[i])
	if p.inner[i] < 0.0:
		e.x = maxf(e.x, p.inner[i])
	elif p.inner[i] > 0.0:
		e.y = minf(e.y, p.inner[i])
	return e


func _height(p: Path, i: int, sgn: float, dist: float) -> float:
	if p.cut[i] > 0.0:
		var low := p.deep[i]
		if low < -10.0:
			low -= (_noise.get_noise_2d(i * STEP, sgn * (dist + 40.0)) * 0.5 + 0.5) * 5.0
		return lerpf(_ground(p, i, sgn, dist), low, p.cut[i])
	var natural := _ground(p, i, sgn, dist)
	if p.place[i] == 0:
		return natural
	return Places.ground(p, i, sgn, dist, natural, _noise.get_noise_2d(i * STEP, sgn * (dist + 40.0)) * 0.5 + 0.5)


func _ground(p: Path, i: int, sgn: float, dist: float) -> float:
	if p.roof[i]:
		# Der Berg über dem Tunnel.
		# Am Aquädukt läuft er zur Seite hin aus und geht in die Hänge des Tals über.
		var fade := smoothstep(55.0, 140.0, dist + _noise.get_noise_2d(i * 9.0, sgn * 300.0) * 30.0) * 62.0 if p.mark[i] == 4 or p.sky and i > p.rail else 0.0
		return ROOF - fade + smoothstep(0.0, 60.0, dist) * 14.0 + (_noise.get_noise_2d(i * STEP, sgn * (dist + 40.0)) + 0.5) * 3.0 * smoothstep(0.0, 14.0, dist)
	if p.field[i] != 0 and signf(p.field[i]) == sgn:
		var k := absi(p.field[i]) - 1
		var land: RefCounted = _lands[i - k]
		var own: float = land.height(k * STEP, dist + EDGE) - 0.12 * smoothstep(0.0, 1.5, dist)
		if land is Lookout.Shape:
			own = lerpf(_slope(p, i, sgn, dist), own, land.part(k * STEP))
		return own
	return _slope(p, i, sgn, dist)


func _slope(p: Path, i: int, sgn: float, dist: float) -> float:
	var h := p.hills[i].x if sgn < 0.0 else p.hills[i].y
	var n := _noise.get_noise_2d(i * STEP, sgn * (dist + 40.0)) * 0.5 + 0.5
	if p.lake[i] * sgn > 0.0:
		# Seeufer: flach zum Wasser hinunter, weit draußen steigt das andere Ufer wieder an.
		var deep := p.level[i] - p.pos[i].y - 1.6
		var bed := deep * smoothstep(3.0, 13.0, dist) + (6.0 - deep + n * 9.0) * smoothstep(88.0, 145.0, dist)
		return lerpf(-0.12 + smoothstep(4.0, 60.0, dist) * absf(h) * 0.5, -0.12 + bed, smoothstep(0.0, 1.0, absf(p.lake[i])))
	if h < 0.0:
		# Am Straßenrand schließt der Hang bündig an, erst danach fällt er ab.
		return -0.1 + (h - n * 6.0) * smoothstep(1.0, 9.0, dist)
	var steep := smoothstep(18.0, 46.0, h)
	var rise := smoothstep(lerpf(4.0, 2.0, steep), lerpf(95.0, 24.0, steep), dist)
	return -0.12 + rise * h * (0.35 + n * 0.95)


const COLS: Array[float] = [0.0, 1.5, 4.0, 8.0, 14.0, 24.0, 40.0, 65.0, 100.0, 150.0]
const FINE: Array[float] = [0.0, 1.5, 4.0, 8.0, 12.0, 16.0, 20.0, 24.0, 28.0, 32.0, 36.0, 40.0, 44.0, 48.0, 52.0, 56.0, 60.0, 64.0, 68.0, 72.0, 76.0, 80.0, 84.0, 88.0, 92.0, 96.0, 100.0, 104.0, 108.0, 112.0, 116.0, 120.0, 124.0, 128.0, 132.0, 137.0, 143.0, 152.0, 166.0, 190.0]


## Höhe des Bodens über der Straße, genau so, wie das Gelände gezeichnet ist. 0 auf der Fahrbahn und überall, wo man nicht hinunter darf.
func ground(s: float, lat: float) -> float:
	var f := clampf(s / STEP, 0.0, main.pos.size() - 2.001)
	var i := int(f)
	var dist := absf(lat) - EDGE - 0.3
	if dist <= 0.0 or main.roam(i, signf(lat)) <= 0.0 and main.roam(i + 1, signf(lat)) <= 0.0:
		return 0.0
	if main.place[i] == Places.ICE and absf(lat) < Places.ICE_WIDE:
		return 0.0
	var c := 0
	while c < FINE.size() - 2 and FINE[c + 1] < dist:
		c += 1
	var sgn := signf(lat)
	var u := (dist - FINE[c]) / (FINE[c + 1] - FINE[c])
	var w := f - i
	var a := _height(main, i, sgn, FINE[c + 1])
	var b := _height(main, i + 1, sgn, FINE[c])
	if u + w <= 1.0:
		var h := _height(main, i, sgn, FINE[c])
		return h + u * (a - h) + w * (b - h)
	var far := _height(main, i + 1, sgn, FINE[c + 1])
	return far + (1.0 - u) * (b - far) + (1.0 - w) * (a - far)


func _build(p: Path, chunk: int, is_alt: bool) -> Node3D:
	var root := Node3D.new()
	var i0 := chunk * ROWS
	var origin := p.pos[i0]
	root.position = origin
	add_child(root)
	# Was Hindernisse anlegt, muss sofort da sein. Der Rest folgt in einzelnen Schritten.
	if not is_alt:
		for st in stations:
			if st["i"] / ROWS == chunk:
				Station.build(root, self, st["i"], p.pos[st["i"]] - origin, p.head[st["i"]])
		for f in perils:
			if f["kind"] == "open" and f["i"] < i0 + ROWS and f["i"] + f["len"] > i0:
				_wild_solids(f, chunk)
			if f["kind"] == "view" and f["i"] < i0 + ROWS and f["i"] + f["len"] > i0:
				_view_solids(f, chunk)
	if fork_at / ROWS == chunk and not is_alt and alt:
		_build_fork_sign(root, origin)
	# Der Ursprung wird erst beim Ausführen gelesen, denn die Welt kann sich dazwischen verschieben.
	var steps: Array[Callable] = [func() -> void: _build_road(root, p, i0, p.pos[i0], is_alt)]
	for sgn: float in [-1.0, 1.0]:
		steps.append(func() -> void: _build_rail(root, p, i0, p.pos[i0], is_alt, sgn))
		for from: int in [0, ROWS / 2]:
			steps.append(func() -> void: _build_terrain(root, p, i0, p.pos[i0], sgn, from, ROWS / 2))
	for from in range(0, ROWS, 2):
		for k in 2:
			if p.roof[i0 + from + k]:
				steps.append(func() -> void: _build_tunnel(root, p, i0, p.pos[i0], from, 2))
				break
	if range(i0, i0 + ROWS + 1).any(func(k: int) -> bool: return p.lake[k] != 0.0 or p.place[k] in [Places.DAM, Places.COAST]):
		steps.append(func() -> void: _build_water(root, p, i0, p.pos[i0]))
	if not is_alt:
		for h in hazards:
			if int(h["s"] / STEP) / ROWS == chunk:
				steps.append(func() -> void: _build_hazard(root, h, p.pos[i0]))
		for b in bays:
			if b["i"] / ROWS == chunk:
				steps.append(func() -> void: _build_bay(root, p, b["i"], p.pos[i0]))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_noise.seed, chunk, p.head[i0]])
	var lists := {}
	steps.append(func() -> void: _add_trees(p, i0, p.pos[i0], rng, lists))
	if not is_alt:
		steps.append(func() -> void: _add_wild(p, i0, p.pos[i0], lists))
		for f in perils:
			if f["kind"] == "view" and f["i"] < i0 + ROWS and f["i"] + f["len"] > i0:
				steps.append(func() -> void: Lookout.furnish(root, self, f, i0, p.pos[i0]))
			if f["kind"] == "place" and f["i"] - 5 < i0 + ROWS and f["i"] + f["len"] + 5 > i0:
				steps.append(func() -> void: Places.build(root, self, f, i0, p.pos[i0]))
				steps.append(func() -> void: Places.plant(self, f, i0, p.pos[i0], lists))
	steps.append(func() -> void: _add_thicket(p, i0, p.pos[i0], rng, lists))
	for part in 3:
		steps.append(func() -> void: _add_grass(p, i0, p.pos[i0], rng, lists))
	if p.lake[i0] != 0.0 or p.lake[i0 + ROWS - 1] != 0.0:
		steps.append(func() -> void: _add_reeds(p, i0, p.pos[i0], rng, lists))
	steps.append(func() -> void: _build_wires(root, p, i0, p.pos[i0]))
	steps.append(func() -> void: _build_warnings(root, p, i0, p.pos[i0]))
	if range(i0, i0 + ROWS).any(func(k: int) -> bool: return p.mark[k] >= 4):
		for from: int in [0, ROWS / 2]:
			steps.append(func() -> void: Tracks.build(root, p, i0 + from, ROWS / 2, p.pos[i0]))
	steps.append(func() -> void: _plant(root, lists))
	for step in steps:
		_jobs.append([root, step, i0])
	return root


func _build_road(root: Node3D, p: Path, i0: int, origin: Vector3, is_alt: bool) -> void:
	# Über dem Tal der Flugstrecke gibt es gar keine Straße. Ein Netz ohne Flächen zeichnete sonst dünne Striche.
	if range(i0, i0 + ROWS).all(func(k: int) -> bool: return p.mark[k] in [2, 7] or p.place[k] == Places.ICE):
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lines := Kit.new()
	var white := Color(0.66, 0.66, 0.63)
	var yellow := Color(0.72, 0.52, 0.13)
	lines.use(Kit.MARKING, 0.4, 0.0)
	# Beide Äste liegen am Anfang übereinander, der zweite minimal tiefer.
	var drop := Vector3.DOWN * (0.02 if is_alt else 0.0)
	for r in ROWS + 1:
		var i := i0 + r
		var e := edges(p, i)
		var right := side(p.head[i])
		for x: float in [e.x - 0.4, e.x + 1.2, e.y - 1.2, e.y + 0.4]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(x / 9.0, i * STEP / 9.0))
			st.set_uv2(Vector2(x, (minf(x - e.x, e.y - x) + 0.4) if not p.roof[i] else -1.0))
			st.set_color(Color(p.color[i], 1.0 - p.dirt[i]))
			st.add_vertex(p.pos[i] - origin + right * x + drop)
		if r == ROWS:
			break
		if p.mark[i] in [2, 7] or p.place[i] == Places.ICE:
			continue
		for q in 3:
			var b := r * 4 + q
			for idx: int in [b, b + 4, b + 1, b + 1, b + 4, b + 5]:
				st.add_index(idx)
		var e2 := edges(p, i + 1)
		var a := p.pos[i] - origin + drop
		var c := p.pos[i + 1] - origin + drop
		var right2 := side(p.head[i + 1])
		var split := absf(p.inner[i])
		if (split == 0.0 or split > 13.0) and p.dirt[i] < 0.4:
			for x: float in [-0.2, 0.2]:
				_stripe(lines, a, c, right, right2, x, 0.075, 0.0, 1.0, yellow)
			for x: float in [-4.1, 4.1]:
				if i % 3 == 0 and (p.slim[i] == 0.0 or p.slim[i] > 7.0):
					_stripe(lines, a, c, right, right2, x, 0.07, 0.0, 0.75, white)
		for sgn: float in [-1.0, 1.0]:
			var ea := e.x if sgn < 0.0 else e.y
			var eb := e2.x if sgn < 0.0 else e2.y
			var inside := signf(p.inner[i]) == sgn
			var next_split := absf(p.inner[i + 1])
			if (inside and split < EDGE + 0.5) or (signf(p.inner[i + 1]) == sgn and next_split < EDGE + 0.5):
				continue
			if p.dirt[i] > 0.4:
				continue
			if absf(ea) <= EDGE + 0.1 and absf(eb) <= EDGE + 0.1:
				_stripe(lines, a, c, right, right2, ea - sgn * 0.5, 0.07, 0.0, 1.0, white)
	var road := MeshInstance3D.new()
	road.mesh = st.commit()
	road.material_override = material("road")
	root.add_child(road)
	lines.node(root)


func _build_rail(root: Node3D, p: Path, i0: int, origin: Vector3, is_alt: bool, sgn: float) -> void:
	var rail := Kit.new().use(Kit.METAL, 0.30, 0.0)
	var drop := Vector3.DOWN * (0.02 if is_alt else 0.0)
	for i in range(i0, i0 + ROWS):
		var e := edges(p, i)
		var e2 := edges(p, i + 1)
		var right := side(p.head[i])
		var right2 := side(p.head[i + 1])
		var a := p.pos[i] - origin + drop
		var c := p.pos[i + 1] - origin + drop
		var ea := e.x if sgn < 0.0 else e.y
		var eb := e2.x if sgn < 0.0 else e2.y
		if (signf(p.inner[i]) == sgn and absf(p.inner[i]) < EDGE + 0.5) or (signf(p.inner[i + 1]) == sgn and absf(p.inner[i + 1]) < EDGE + 0.5):
			continue
		if p.dirt[i] > 0.4:
			continue
		if (sgn > 0.0 and p.gap[i]) or p.roof[i] or (p.mark[i] in [1, 2, 4, 5, 6, 7] and (p.field[i] == 0 or signf(p.field[i]) == sgn)):
			continue
		var ra := a + right * (ea + sgn * 0.15)
		var rb := c + right2 * (eb + sgn * 0.15)
		var inward := -right * sgn * 0.05
		# Wellenprofil mit weichen Übergängen
		var steel := Color(0.70, 0.72, 0.71)
		var nin := inward.normalized()
		for w in 6:
			var y0 := 0.42 + w * 0.075
			var o0 := RAIL_WAVE[w]
			var o1 := RAIL_WAVE[w + 1]
			var n0 := (nin + Vector3.UP * (o0 - (RAIL_WAVE[w - 1] if w > 0 else o0)) * -9.0).normalized()
			var n1 := (nin + Vector3.UP * (o1 - o0) * -9.0).normalized()
			var u0 := Vector3.UP * y0 + nin * o0
			var u1 := Vector3.UP * (y0 + 0.075) + nin * o1
			rail._soft(ra + u0, rb + u0, rb + u1, n0, n0, n1, steel)
			rail._soft(ra + u0, rb + u1, ra + u1, n0, n1, n1, steel)
			rail._soft(ra + u0 - nin * 0.02, rb + u0 - nin * 0.02, rb + u1 - nin * 0.02, -n0, -n0, -n1, steel.darkened(0.3))
			rail._soft(ra + u0 - nin * 0.02, rb + u1 - nin * 0.02, ra + u1 - nin * 0.02, -n0, -n1, -n1, steel.darkened(0.3))
		rail.box(ra + Vector3.UP * 0.35 - inward, Vector3(0.09, 0.8, 0.09), Color(0.34, 0.27, 0.21), Vector3(0, p.head[i], 0))
	if not rail.verts.is_empty():
		rail.node(root).name = "RailL" if sgn < 0.0 else "RailR"


func _stripe(k: Kit, a: Vector3, b: Vector3, ra: Vector3, rb: Vector3, x: float, w: float, t0: float, t1: float, col: Color) -> void:
	var up := Vector3.UP * 0.03
	var p0 := a.lerp(b, t0) + up
	var p1 := a.lerp(b, t1) + up
	k.quad(p0 + ra * (x - w), p1 + rb * (x - w), p1 + rb * (x + w), p0 + ra * (x + w), col, p0 - Vector3.UP * 5.0)


## Blendet beim Aussteigen die Leitplanke aus, die sonst vor dem Auto stünde.
func hide_rail(s: float, sgn: float, layer := 1) -> void:
	var c := int(s / STEP) / ROWS
	for key: int in _chunks:
		for side_name: String in ["RailL", "RailR"]:
			var n := _chunks[key].get_node_or_null(side_name) as MeshInstance3D
			if n:
				var keep := absi(key - c) > 1 or sgn == 0.0 or (sgn < 0.0) != (side_name == "RailL")
				n.visible = keep or layer != 1
				n.layers = 1 if keep else layer


func _build_terrain(root: Node3D, p: Path, first: int, origin: Vector3, sgn: float, from: int, count: int) -> void:
	var i0 := first + from
	var base := p.pos[first] + _moved
	base = Vector3(fposmod(base.x, 1000.0), 0, fposmod(base.z, 1000.0))
	var fields := range(i0, i0 + count + 1).any(func(k: int) -> bool: return p.roam(k, sgn) > 0.0)
	var cols := FINE if fields else COLS
	var n := cols.size()
	var grid := PackedVector3Array()
	for r in range(-1, count + 2):
		var i := clampi(i0 + r, 0, p.pos.size() - 1)
		var e := edges(p, i)
		var start := absf(e.x if sgn < 0.0 else e.y)
		var limit := INF
		if signf(p.inner[i]) == sgn:
			limit = maxf(absf(p.inner[i]) - start, 0.0)
		# In engen Kurven darf die Innenseite nicht über den Kurvenmittelpunkt hinaus.
		if p.curve[i] * -sgn > 0.0:
			limit = minf(limit, maxf(0.85 / absf(p.curve[i]) - start, 0.0))
		# Biegt die Straße später ab, endet das Gelände dort, wo es näher an jenem Stück läge.
		limit = minf(limit, _free_space(p, i, sgn, start))
		for d: float in cols:
			var dd := minf(d, limit)
			var y := _height(p, i, sgn, dd)
			if limit < 200.0 and signf(p.inner[i]) == sgn:
				y *= clampf((limit - dd) / 25.0, 0.0, 1.0)
				y = minf(y, limit * 0.3) - 0.1
				y += p.brink[i] * clampf(1.0 - (limit - dd) / 45.0, 0.0, 1.0) * smoothstep(8.0, 30.0, limit)
			if d > 100.0 and dd < 100.0:
				y -= 9.0
			grid.append(p.pos[i] - origin + side(p.head[i]) * sgn * (start + 0.3 + dd) + Vector3.UP * y)
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var extra := PackedVector2Array()
	var indices := PackedInt32Array()
	for r in range(1, count + 2):
		for c in n:
			var g := r * n + c
			var along := grid[g + n] - grid[g - n]
			var across := grid[g + (1 if c < n - 1 else 0)] - grid[g - (1 if c > 0 else 0)]
			var nor := along.cross(across) * -sgn
			normals.append(nor.normalized() if nor.length_squared() > 1e-6 and nor.y > 0.0 else Vector3.UP)
			verts.append(grid[g])
			uvs.append(Vector2(base.x + grid[g].x, base.z + grid[g].z))
			var bare: float = [1.0, 0.55, 0.12][c] if c < 3 else 0.0
			var row := clampi(i0 + r - 1, 0, p.pos.size() - 1)
			if fields and p.field[row] != 0 and c < n - 4:
				var k := absi(p.field[row]) - 1
				bare = maxf(bare, _lands[row - k].worn(k * STEP, cols[c] + EDGE))
			extra.append(Vector2(bare, grid[g].y))
			var z := p.zone[clampi(i0 + r - 1, 0, p.pos.size() - 1)]
			colors.append(z)
			# Am Beginn einer Gabelung gehört diese Seite dem anderen Ast.
			var here := mini(i0 + r - 1, p.pos.size() - 2)
			var opens := signf(p.inner[here + 1]) == sgn and p.inner[here] == 0.0
			# Neben dem Aquädukt liegt nur die Steilwand an beiden Enden, das Tal baut Vista.
			var high := p.mark[here] >= 5 and p.mark[here + 1] >= 5
			if r <= count and c < n - 1 and not opens and not high:
				var v := (r - 1) * n + c
				var q := [v, v + n, v + 1, v + 1, v + n, v + n + 1]
				if sgn < 0.0:
					q = [v, v + 1, v + n, v + 1, v + n + 1, v + n]
				indices.append_array(PackedInt32Array(q))
	if indices.is_empty():
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = extra
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	m.surface_set_material(0, material("ground"))
	var node := MeshInstance3D.new()
	node.mesh = m
	# Das Gelände wirft keinen Schatten: Bei flacher Sonne legte es sonst schwarze Streifen auf sich selbst.
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(node)


func _free_space(p: Path, i: int, sgn: float, start: float) -> float:
	var out := side(p.head[i]) * sgn
	var a := p.pos[i]
	var best := INF
	for j in range(maxi(i - 60, 0), mini(i + 60, p.pos.size()), 3):
		var d := p.pos[j] - a
		var along := d.x * out.x + d.z * out.z
		if along < 12.0 or absi(j - i) < 5:
			continue
		# Punkt auf dem Strahl, der von beiden Straßenstücken gleich weit entfernt ist.
		best = minf(best, (d.x * d.x + d.z * d.z) / (2.0 * along))
	return maxf(best - start - 1.0, 0.0)


## Betonröhre mit gewölbter Decke, Lampen und Portalen.
func _build_tunnel(root: Node3D, p: Path, i0: int, origin: Vector3, from: int, count: int) -> void:
	var k := Kit.new()
	var lamp := Kit.new()
	var shell := Kit.new()
	var arch: Array[Vector2] = []
	for n in 13:
		var a := PI * n / 12.0
		arch.append(Vector2(-cos(a) * (EDGE + 0.5), 3.4 + sin(a) * 4.0))
	arch.push_front(Vector2(-EDGE - 0.5, -0.3))
	arch.append(Vector2(EDGE + 0.5, -0.3))
	# Der alte Bahntunnel ist nur halb so groß.
	var slim := (p.mark[i0 + from] >= 4 or p.mark[i0 + from + count - 1] >= 4) and not p.sky
	if slim:
		for n in arch.size():
			arch[n] = Vector2(arch[n].x / (EDGE + 0.5) * (RAIL_WIDE + 0.5), arch[n].y if arch[n].y < 0.0 else 2.2 + (arch[n].y - 3.4) * 0.75)
	for r in range(from, from + count):
		var i := i0 + r
		if not p.roof[i]:
			continue
		var a := p.pos[i] - origin
		var b := p.pos[i + 1] - origin
		var ra := side(p.head[i])
		var rb := side(p.head[i + 1])
		# Schatten wirft nur eine Hülle ein Stück außerhalb. Die Röhre selbst bekäme sonst flackernde Streifen von ihrem eigenen Schatten.
		for n in arch.size() - 1:
			var q := arch[n] * 1.16 - Vector2(0, 0.9 if n == 0 else 0.0)
			var w := arch[n + 1] * 1.16 - Vector2(0, 0.9 if n == arch.size() - 2 else 0.0)
			shell.quad(a + ra * q.x + Vector3.UP * q.y, b + rb * q.x + Vector3.UP * q.y, b + rb * w.x + Vector3.UP * w.y, a + ra * w.x + Vector3.UP * w.y, Color.BLACK, (a + b) * 0.5)
		k.use(Kit.PLASTER, 0.0, 0.0)
		for n in arch.size() - 1:
			var q := arch[n]
			var w := arch[n + 1]
			var tone := 0.30 + 0.10 * clampf((q.y + w.y) * 0.5 / 7.0, 0.0, 1.0)
			var col := Color(tone, tone * 0.95, tone * 0.86)
			if p.place[i] == Places.MINE:
				var chip := (absi(hash([i, n])) % 10) * 0.007
				col = Color(0.17 + chip, 0.135 + chip, 0.11 + chip)
			if n == 0 or n == arch.size() - 2:
				col = Color(0.36, 0.33, 0.27) if p.place[i] != Places.MINE else Color(0.15, 0.12, 0.10)
			k.quad(a + ra * q.x + Vector3.UP * q.y, b + rb * q.x + Vector3.UP * q.y, b + rb * w.x + Vector3.UP * w.y, a + ra * w.x + Vector3.UP * w.y, col, (a + b) * 0.5 + (ra * (q.x + w.x) * 0.5 + Vector3.UP * (q.y + w.y) * 0.5) * 2.0)
		# Schmutziger Farbstreifen und Kabelrohr an der Wand
		for sgn: float in ([-1.0, 1.0] if p.place[i] != Places.MINE else []):
			k.use(Kit.PAINT, 0.5, 0.0)
			var x := (arch[-1].x - 0.04) * sgn
			k.quad(a + ra * x + Vector3.UP * 1.0, b + rb * x + Vector3.UP * 1.0, b + rb * x + Vector3.UP * 1.35, a + ra * x + Vector3.UP * 1.35, Color(0.62, 0.42, 0.10), a + ra * x * 2.0)
			k.use(Kit.METAL, 0.5, 0.0).rod(a + ra * x * 0.99 + Vector3.UP * 3.2, b + rb * x * 0.99 + Vector3.UP * 3.2, 0.07, Color(0.30, 0.29, 0.27), 6)
		if i % 4 == 0 and p.place[i] != Places.MINE:
			for sgn: float in ([0.0] if slim else [-1.0, 1.0]):
				var foot := a + ra * 5.4 * sgn + Vector3.UP * (4.85 if slim else 6.25)
				k.use(Kit.METAL, 0.4, 0.02).box(foot + Vector3.UP * 0.12, Vector3(0.5, 0.14, 1.5), Color(0.24, 0.23, 0.21), Vector3(0, p.head[i], 0))
				lamp.box(foot, Vector3(0.34, 0.1, 1.3), Color(1.0, 0.74, 0.38), Vector3(0, p.head[i], 0))
		# Im Bergwerk stützen schon die Balken.
		if i % 5 == 0 and p.place[i] != Places.MINE:
			k.use(Kit.PLASTER, 0.0, 0.0)
			for n in arch.size() - 1:
				k.rod(a + ra * arch[n].x * 0.985 + Vector3.UP * arch[n].y, a + ra * arch[n + 1].x * 0.985 + Vector3.UP * arch[n + 1].y, 0.16, Color(0.27, 0.255, 0.23), 6)
		# Portal am Anfang und am Ende
		for front: float in [1.0, -1.0]:
			var j := i if front > 0.0 else i + 1
			if (front > 0.0 and p.roof[i - 1]) or (front < 0.0 and p.roof[i + 1]):
				continue
			var o := p.pos[j] - origin
			var rt := side(p.head[j])
			var ahead := dir(p.head[j]) * -front
			k.use(Kit.PLASTER, 0.0, 0.0)
			var stone := Color(0.42, 0.39, 0.34)
			var top := ROOF + 2.2
			for n in arch.size() - 1:
				var q := arch[n]
				var w := arch[n + 1]
				var far_q := Vector2(q.x * 1.0, top)
				var far_w := Vector2(w.x * 1.0, top)
				if n == 0:
					far_q = Vector2(-16.0, -0.5)
					far_w = Vector2(-16.0, top)
				elif n == arch.size() - 2:
					far_q = Vector2(16.0, top)
					far_w = Vector2(16.0, -0.5)
				var pts: Array[Vector3] = []
				for v: Vector2 in [q, w, far_w, far_q]:
					pts.append(o + rt * v.x + Vector3.UP * v.y + ahead * 0.35)
				k.quad(pts[0], pts[1], pts[2], pts[3], stone, pts[0] - ahead * 6.0)
				k.rod(o + rt * q.x + Vector3.UP * q.y + ahead * 0.35, o + rt * w.x + Vector3.UP * w.y + ahead * 0.35, 0.34, Color(0.50, 0.46, 0.39), 8)
			for sgn: float in [-1.0, 1.0]:
				var c := arch[1] if sgn < 0.0 else arch[-2]
				k.quad(o + rt * c.x + Vector3.UP * c.y + ahead * 0.35, o + rt * c.x + Vector3.UP * top + ahead * 0.35, o + rt * 16.0 * sgn + Vector3.UP * top + ahead * 0.35, o + rt * 16.0 * sgn + Vector3.UP * c.y + ahead * 0.35, stone, o - ahead * 6.0)
			k.use(Kit.PLASTER, 0.0, 0.05).box(o + Vector3.UP * (top + 0.2) + ahead * 0.4, Vector3(32.6, 0.6, 0.9), Color(0.50, 0.46, 0.39), Vector3(0, p.head[j], 0))
	if not k.verts.is_empty():
		k.node(root).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var s := MeshInstance3D.new()
		s.name = "Shell"
		s.mesh = shell.mesh()
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		root.add_child(s, true)
	if not lamp.verts.is_empty():
		lamp.node(root).material_override = Kit.glow()


func _build_water(root: Node3D, p: Path, i0: int, origin: Vector3) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 0
	var base := p.pos[i0] + _moved
	base = Vector3(fposmod(base.x, 1000.0), 0, fposmod(base.z, 1000.0))
	for r in ROWS:
		var i := i0 + r
		for sgn: float in [-1.0, 1.0]:
			if p.roof[i] or not (signf(p.lake[i]) == sgn or p.lake[i] == 0.0 and signf(p.lake[i + 1]) == sgn or Places.wet(p, i, sgn) and Places.wet(p, i + 1, sgn)):
				continue
			count += 1
			_water_row(st, p, i, origin, base, sgn)
	if count == 0:
		return
	var n := MeshInstance3D.new()
	n.mesh = st.commit()
	n.material_override = material("water")
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(n)


func _water_row(st: SurfaceTool, p: Path, i: int, origin: Vector3, base: Vector3, sgn: float) -> void:
	var cols := [4.0, 12.0, 30.0, 60.0, 100.0, 150.0]
	var rows := []
	for j: int in [i, i + 1]:
		var start := absf(edges(p, j).x if sgn < 0.0 else edges(p, j).y)
		var room := _free_space(p, j, sgn, start)
		if p.curve[j] * -sgn > 0.0:
			room = minf(room, maxf(0.85 / absf(p.curve[j]) - start, 0.0))
		var line := []
		for d: float in cols:
			var dd := minf(d, room)
			var q := p.pos[j] - origin + side(p.head[j]) * sgn * (start + 0.3 + dd)
			q.y = p.level[j] - origin.y
			line.append([q, dd])
		rows.append(line)
	for c in cols.size() - 1:
		var quad: Array = [rows[0][c], rows[1][c], rows[1][c + 1], rows[0][c], rows[1][c + 1], rows[0][c + 1]]
		if sgn < 0.0:
			quad.reverse()
		for q: Array in quad:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(base.x + q[0].x, base.z + q[0].z))
			st.set_uv2(Vector2(maxf(q[1] - 7.0, 0.0), 0))
			st.add_vertex(q[0])


func bay_frame(i: int) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, main.head[i]), main.pos[i]) * Transform3D(Basis.IDENTITY, Vector3(BAY_BOX, 0, 0))


## Gestrichelter Parkplatz vor dem Automaten. Der Automat selbst ist beweglich und steckt in slots.gd.
func _build_bay(root: Node3D, p: Path, i: int, origin: Vector3) -> void:
	var frame := bay_frame(i)
	var kind := ""
	for b in bays:
		if b["i"] == i:
			kind = b["kind"]
	match kind:
		"slots":
			obstacles.append({"pos": frame * Vector3(0, 0, -0.05), "head": p.head[i], "half": Slots.HALF, "i": i, "name": "den Automaten"})
		"shop":
			obstacles.append({"pos": frame * Vector3(1.6, 0, 0), "head": p.head[i], "half": Shop.HALF, "i": i, "name": "den Schuppen"})
		_:
			obstacles.append({"pos": frame * Vector3(0.1, 0, 0), "head": p.head[i], "half": Vector2(0.45, 1.0), "i": i, "name": "den Tisch"})
			var table := MeshInstance3D.new()
			table.mesh = Kit.baked("bay_table", _table)
			table.transform = Transform3D(frame.basis, frame.origin - origin)
			root.add_child(table)
	var k := Kit.new().use(Kit.PLASTER, 0.0, 0.0)
	var cyan := Color(0.25, 0.80, 0.88)
	var local := Transform3D(frame.basis, frame.origin - origin)
	var x0 := BAY_CAR - BAY_BOX - 1.25
	var x1 := BAY_CAR - BAY_BOX + 1.2
	for n in 6:
		var z := -2.75 + n * 1.1
		for x: float in [x0, x1]:
			k.cyl_like(local * Transform3D(Basis.IDENTITY, Vector3(x, 0.03, z)), Vector3(0.09, 0.02, 0.6), cyan)
	for n in 3:
		var x := lerpf(x0, x1, (n + 0.5) / 3.0)
		for z: float in [-3.1, 3.1]:
			k.cyl_like(local * Transform3D(Basis.IDENTITY, Vector3(x, 0.03, z)), Vector3(0.5, 0.02, 0.09), cyan)
	k.node(root).material_override = Kit.glow()


## Verwitterter Picknicktisch mit Mülltonne für die leeren Buchten.
static func _table() -> ArrayMesh:
	var k := Kit.new()
	var wood := Color(0.40, 0.32, 0.23)
	k.use(Kit.WOOD, 0.9, 0.01)
	for n in 4:
		k.box(Vector3(-0.26 + n * 0.18, 0.76, 0), Vector3(0.165, 0.05, 1.8), wood.darkened(0.08 * (n % 3)))
	for z: float in [-0.65, 0.65]:
		k.box(Vector3(0.0, 0.70, z), Vector3(0.75, 0.06, 0.08), wood.darkened(0.2))
		for x: float in [-1.0, 1.0]:
			k.box(Vector3(x * 0.27, 0.36, z), Vector3(0.09, 0.80, 0.07), wood.darkened(0.2), Vector3(0, 0, x * 0.28))
	k.box(Vector3(0.95, 0.44, 0), Vector3(0.30, 0.05, 1.8), wood)
	k.box(Vector3(0.45, 0.40, 0), Vector3(1.0, 0.06, 0.08), wood.darkened(0.2))
	k.use(Kit.PAINT, 0.9, 0.01)
	k.cyl(Vector3(0.25, 0.42, 1.75), 0.24, 0.26, 0.84, 18, Color(0.24, 0.32, 0.27))
	k.cyl(Vector3(0.25, 0.85, 1.75), 0.275, 0.275, 0.05, 18, Color(0.18, 0.22, 0.20))
	return k.mesh()


## Ein Baum ist umgestürzt: Ab jetzt versperrt er seine Seite.
func fell(f: Dictionary) -> void:
	var i: int = f["i"]
	if f["kind"] == "rock":
		obstacles.append({"pos": at(i * STEP, f["side"] * 4.7), "head": main.head[i], "half": Vector2(3.4, 1.2), "i": i, "name": "die Felsen"})
		return
	obstacles.append({"pos": at(i * STEP, f["side"] * (EDGE + 2.0 - 5.9)), "head": main.head[i], "half": Vector2(5.9, 0.4), "i": i, "name": "den umgestürzten Baum"})


## Fester Ort neben der Straße: Bucht (positiv) oder Laster auf dem Rastplatz (negativ).
func place_frame(place: int) -> Transform3D:
	if place >= 0:
		return bay_frame(place)
	var i := -place
	return Transform3D(Basis(Vector3.UP, main.head[i]), main.pos[i]) * Transform3D(Basis.IDENTITY, Station.TRUCK)


## Ist die Straße an dieser Stelle überdacht?
func roofed(s: float) -> bool:
	return main.roof[index(s)] == 1


func _add_trees(p: Path, i0: int, origin: Vector3, rng: RandomNumberGenerator, lists: Dictionary) -> void:
	var trees: int = [46, 40, 90, 170, 120][p.biome[i0]]
	for n in trees:
		var i := i0 + rng.randi_range(0, ROWS - 1)
		var sgn := -1.0 if rng.randf() < 0.5 else 1.0
		var e := edges(p, i)
		var start := absf(e.x if sgn < 0.0 else e.y)
		# Kirschbäume säumen die Straße dicht wie eine Allee.
		var d := 3.0 + pow(rng.randf(), 2.0 if p.biome[i0] == Biome.SAKURA else 1.35) * 75.0
		var hill := p.hills[i].x if sgn < 0.0 else p.hills[i].y
		if p.cut[i] > 0.0 or (p.mark[i] not in [0, 4] and (p.field[i] == 0 or signf(p.field[i]) == sgn)) or p.roof[i] or p.roof[i + 1] or p.lake[i] * sgn > 0.05 or hill < 0.0 or (signf(p.inner[i]) == sgn and d + start > absf(p.inner[i]) - 3.0):
			continue
		if p.curve[i] * -sgn > 0.0 and d + start > 0.8 / absf(p.curve[i]):
			continue
		if d > 12.0 and d > _free_space(p, i, sgn, start) - 3.0:
			continue
		var kind: String = KINDS[p.biome[i]][rng.randi() % KINDS[p.biome[i]].size()]
		if p.biome[i] == Biome.CANYON and d > 6.0:
			continue
		if kind in ["fir", "fir2", "pine", "fir_snow", "leaf", "gold", "sap", "sap_snow", "sakura", "sakura_pale"]:
			d = maxf(d, 5.0)
		var pos := p.pos[i] - origin + side(p.head[i]) * sgn * (start + 0.3 + d) + Vector3.UP * (_height(p, i, sgn, d) - 0.25)
		var tf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.5)), pos)
		if not lists.has(kind):
			lists[kind] = []
		lists[kind].append(tf)


func _plant(root: Node3D, lists: Dictionary) -> void:
	for kind: String in lists:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _prop(kind)
		mm.instance_count = lists[kind].size()
		for n in lists[kind].size():
			mm.set_instance_transform(n, lists[kind][n])
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		if kind in ["grass", "straw", "fern", "bush", "shrub", "sakura_bush"]:
			node.visibility_range_end = 130.0
		root.add_child(node)


## Am Naturweg steht statt der Leitplanke eine dichte Wand aus Bäumen, Felsen und Stämmen.
func _add_thicket(p: Path, i0: int, origin: Vector3, rng: RandomNumberGenerator, lists: Dictionary) -> void:
	var snowy: bool = p.biome[i0] == Biome.SNOW
	var close: Array = ["sap_snow", "sap_snow", "rock", "sap_snow", "log"] if snowy else ["shrub", "sap", "shrub", "sap", "rock", "log", "leaf"]
	var back: Array = ["fir_snow"] if snowy else ["fir", "fir", "fir2", "pine", "leaf", "gold"]
	if p.biome[i0] in [Biome.DESERT, Biome.CANYON]:
		close = ["scrub", "rock", "bush", "scrub"]
		back = ["dead", "bush", "rock"]
	elif p.biome[i0] == Biome.SAKURA:
		close = ["sakura_bush", "shrub", "sakura_bush", "rock"]
		back = ["sakura", "sakura_pale"]
	for r in ROWS:
		var i := i0 + r
		if p.dirt[i] < 0.4 or p.roof[i] or p.mark[i] >= 5 or (p.slim[i] > 0.0 and p.mark[i] != 4):
			continue
		for sgn: float in [-1.0, 1.0]:
			var e := edges(p, i)
			var start := absf(e.x if sgn < 0.0 else e.y)
			var room := INF
			if signf(p.inner[i]) == sgn:
				room = absf(p.inner[i]) - start
				if room < 2.5:
					continue
			for d: Array in [[close, 0.9, 1.6, 0.75, 1.05], [close, 1.2, 2.4, 0.8, 1.2], [back, 3.6, 7.5, 0.75, 1.15], [back, 8.0, 15.0, 0.8, 1.3]]:
				var dist := rng.randf_range(d[1], d[2])
				var kind: String = d[0][rng.randi() % d[0].size()]
				var size := rng.randf_range(d[3], d[4])
				if dist > room - 1.0 or (p.lake[i] * sgn > 0.05 and dist > 3.0):
					continue
				if kind in ["leaf", "log"] and dist < 2.5:
					dist += 0.9
				var spot := p.pos[i] - origin + dir(p.head[i]) * rng.randf_range(0.0, STEP) + side(p.head[i]) * sgn * (start + 0.3 + dist)
				spot.y += _height(p, i, sgn, dist) - 0.25
				var turn := p.head[i] + PI * 0.5 + rng.randf_range(-0.3, 0.3) if kind == "log" else rng.randf() * TAU
				if not lists.has(kind):
					lists[kind] = []
				lists[kind].append(Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * size), spot))


func _wild_solids(f: Dictionary, chunk: int) -> void:
	for q: Dictionary in Wild.plan(f, main.biome[f["i"]])["props"]:
		var s: float = f["i"] * STEP + q["at"].x
		if int(s / STEP) / ROWS == chunk:
			var box := Wild.solid(q)
			obstacles.append({"pos": at(s, q["at"].y), "head": heading(s) + q["turn"], "half": box[0], "i": int(s / STEP), "name": box[1]})


func _view_solids(f: Dictionary, chunk: int) -> void:
	for q in Lookout.props(f, main.biome[f["i"]]):
		var s: float = f["i"] * STEP + q["at"].x
		if int(s / STEP) / ROWS == chunk:
			var box := Wild.solid(q)
			obstacles.append({"pos": at(s, q["at"].y), "head": heading(s) + q["turn"], "half": box[0], "i": int(s / STEP), "name": box[1]})
	for q: Array in Lookout.solids():
		var s: float = f["i"] * STEP + Lookout.MID + q[0].x
		if int(s / STEP) / ROWS == chunk:
			obstacles.append({"pos": at(s, q[0].y), "head": heading(s), "half": q[1], "i": int(s / STEP), "name": q[2]})


## Bäume und Felsen im offenen Gelände und die dichte Reihe ringsherum.
func _add_wild(p: Path, i0: int, origin: Vector3, lists: Dictionary) -> void:
	var put := func(kind: String, s: float, lat: float, size: float, turn: float) -> void:
		var i := int(s / STEP)
		var spot := p.pos[i].lerp(p.pos[i + 1], s / STEP - i) + side(p.head[i]) * lat - origin
		spot.y += ground(s, lat) - 0.25
		if not lists.has(kind):
			lists[kind] = []
		lists[kind].append(Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * size), spot))
	for f in perils:
		if f["kind"] == "view" and f["i"] < i0 + ROWS and f["i"] + f["len"] > i0:
			for q in Lookout.props(f, p.biome[f["i"]]):
				var s: float = f["i"] * STEP + q["at"].x
				if s >= i0 * STEP and s < (i0 + ROWS) * STEP:
					put.call(q["kind"], s, q["at"].y, q["size"], p.head[i0] + q["turn"])
		if f["kind"] != "open" or f["i"] >= i0 + ROWS or f["i"] + f["len"] <= i0:
			continue
		for q: Dictionary in Wild.plan(f, p.biome[f["i"]])["props"]:
			var s: float = f["i"] * STEP + q["at"].x
			if s >= i0 * STEP and s < (i0 + ROWS) * STEP:
				put.call(q["kind"], s, q["at"].y, q["size"], p.head[i0] + q["turn"])
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([f["seed"], i0])
		var land := Land.of(f)
		var side_on: float = f["side"]
		var plan := Wild.plan(f, p.biome[f["i"]])
		var kinds: Array = plan["kinds"]
		var low: Array = plan["low"]
		for i in range(maxi(i0, f["i"]), mini(i0 + ROWS, f["i"] + f["len"])):
			for row in 2:
				var kind: String = kinds[rng.randi() % kinds.size()]
				put.call(kind, (i + rng.randf()) * STEP, side_on * (OPEN_WIDE + 2.0 + row * 7.0 + rng.randf() * 3.0), rng.randf_range(1.0, 1.6) * (2.2 if kind == "rock" else 1.0), rng.randf() * TAU)
			# Quer vor beiden Enden
			if i == f["i"] or i == f["i"] + f["len"] - 1:
				for n in 37:
					var kind: String = kinds[rng.randi() % kinds.size()]
					put.call(kind, (i + (0.1 if i == f["i"] else 0.9)) * STEP, (13.0 + n * 3.4 + rng.randf()) * side_on, rng.randf_range(0.9, 1.4) * (1.6 if kind == "rock" else 1.0), rng.randf() * TAU)
			# Büsche und Gras verstreut im Gelände, die Pfade bleiben frei
			for n in plan["brush"]:
				var x: float = (i - f["i"] + rng.randf()) * STEP
				var l := rng.randf_range(12.0, OPEN_WIDE)
				var kind: String = low[rng.randi() % low.size()]
				var size := rng.randf_range(0.8, 1.7)
				var turn := rng.randf() * TAU
				if land.near(x, l) > 3.2:
					put.call(kind, f["i"] * STEP + x, l * side_on, size, turn)


## Hohes Gras am Straßenrand, in trockenen Gebieten strohig.
func _add_grass(p: Path, i0: int, origin: Vector3, rng: RandomNumberGenerator, lists: Dictionary) -> void:
	var amount: int = [60, 24, 0, 520, 360][p.biome[i0]]
	var kind := "grass" if p.biome[i0] in [Biome.FOREST, Biome.SAKURA] else "straw"
	# Wird dreimal aufgerufen, damit kein Bild zu lang dauert.
	for n in ceili(amount / 3.0):
		var i := i0 + rng.randi_range(0, ROWS - 1)
		var sgn := -1.0 if rng.randf() < 0.5 else 1.0
		var e := edges(p, i)
		var start := absf(e.x if sgn < 0.0 else e.y)
		var d := 0.7 + pow(rng.randf(), 1.7) * 14.0
		if p.cut[i] > 0.5 or p.cut[i + 1] > 0.5 or p.roof[i] or p.roof[i + 1] or (p.hills[i].x if sgn < 0.0 else p.hills[i].y) < 0.0 or p.place[i] in [Places.DAM, Places.ICE, Places.COAST] or p.place[i] == Places.TOWN and d < 4.0 or (signf(p.inner[i]) == sgn and d + start > absf(p.inner[i]) - 1.5):
			continue
		var pos := p.pos[i].lerp(p.pos[i + 1], rng.randf()) - origin + side(p.head[i]) * sgn * (start + 0.3 + d) + Vector3.UP * (_height(p, i, sgn, d) - 0.05)
		if not lists.has(kind):
			lists[kind] = []
		lists[kind].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.6)), pos))


## Schilfgürtel am Seeufer, bis ein Stück ins Wasser hinein.
func _add_reeds(p: Path, i0: int, origin: Vector3, rng: RandomNumberGenerator, lists: Dictionary) -> void:
	for n in 420:
		var i := i0 + rng.randi_range(0, ROWS - 1)
		var sgn := signf(p.lake[i])
		if absf(p.lake[i]) < 0.35 or p.roof[i] or p.biome[i] == Biome.SNOW and n % 4:
			continue
		var d := rng.randf_range(4.5, 11.0)
		# In Gruppen, dazwischen bleibt der Blick aufs Wasser frei.
		if _noise.get_noise_2d(i * 9.0, sgn * 400.0) < -0.05:
			continue
		var e := edges(p, i)
		var pos := p.pos[i].lerp(p.pos[i + 1], rng.randf()) - origin + side(p.head[i]) * sgn * (absf(e.x if sgn < 0.0 else e.y) + 0.3 + d) + Vector3.UP * (_height(p, i, sgn, d) - 0.1)
		var kind := "straw" if rng.randf() < 0.45 else "grass"
		if not lists.has(kind):
			lists[kind] = []
		lists[kind].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1.0, 1.7, 1.0) * rng.randf_range(1.0, 1.7)), pos))


## Schiefe Strommasten mit durchhängenden Leitungen entlang der Strecke.
func _build_wires(root: Node3D, p: Path, i0: int, origin: Vector3) -> void:
	var k := Kit.new().use(Kit.WOOD, 0.0, 0.0)
	var wood := Color(0.27, 0.21, 0.17)
	for r in [0, 10]:
		var i: int = i0 + r
		var ends := []
		for q: int in [i, i + 10]:
			if q >= p.pos.size() or p.cut[q] > 0.0 or p.place[q] > 0 or p.slim[q] > 0.0 or p.roof[q] or p.roof[maxi(q - 5, 0)] or p.wide[q] > 0.0 or p.hills[q].x < 0.0 or p.inner[q] != 0.0 or p.biome[q] == Biome.CANYON or absf(p.curve[q]) > 0.02:
				ends = []
				break
			var lean := sin(q * 12.9) * 0.07
			var foot := p.pos[q] - origin - side(p.head[q]) * (EDGE + 4.2) + Vector3.UP * (_height(p, q, -1.0, 3.9) - 0.4)
			ends.append([foot, Basis(Vector3.UP, p.head[q]) * Basis(Vector3.BACK, lean) * Basis(Vector3.RIGHT, lean * 0.6)])
		if ends.is_empty():
			continue
		var foot: Vector3 = ends[0][0]
		var b: Basis = ends[0][1]
		k.rod(foot, foot + b * Vector3(0, 9.4, 0), 0.15, wood, 10)
		k.rod(foot + b * Vector3(-1.2, 8.6, 0), foot + b * Vector3(1.2, 8.6, 0), 0.07, wood, 4)
		for x: float in [-1.1, 0.0, 1.1]:
			var from := foot + b * Vector3(x, 8.75, 0)
			var to: Vector3 = ends[1][0] + ends[1][1] * Vector3(x, 8.75, 0)
			var last := from
			for n in range(1, 7):
				var t := n / 6.0
				var next := from.lerp(to, t) + Vector3.DOWN * sin(t * PI) * (1.3 + x * 0.25)
				k.rod(last, next, 0.022, Color(0.05, 0.05, 0.06), 3)
				last = next
	if not k.verts.is_empty():
		k.node(root)


## Rot-weiße Pfeiltafeln außen an engen Kurven, damit man sie früh genug sieht.
func _build_warnings(root: Node3D, p: Path, i0: int, origin: Vector3) -> void:
	var k := Kit.new()
	for i in range(i0, i0 + ROWS, 2):
		var bend := p.curve[i]
		if absf(bend) < 1.0 / 66.0 or p.roof[i] or p.dirt[i] > 0.3 or p.cut[i] > 0.0 or p.mark[i] or p.inner[i] != 0.0 or p.edge[i] > EDGE + 0.5:
			continue
		# Außen: in einer Linkskurve rechts.
		var sgn := signf(bend)
		var e := edges(p, i)
		var at := p.pos[i] - origin + side(p.head[i]) * (absf(e.x if sgn < 0.0 else e.y) + 0.75) * sgn
		var turn := Basis(Vector3.UP, p.head[i] - sgn * 0.35)
		k.use(Kit.METAL, 0.4, 0.0).rod(at - Vector3.UP * 0.6, at + Vector3.UP * 1.6, 0.045, Color(0.42, 0.43, 0.43), 6)
		k.use(Kit.PAINT, 0.35, 0.0).box(at + Vector3.UP * 1.65, Vector3(1.75, 0.92, 0.05), Color(0.80, 0.78, 0.72), Vector3(0, p.head[i] - sgn * 0.35, 0))
		for c in 3:
			for v: float in [-1.0, 1.0]:
				k.box(at + turn * Vector3((c - 1) * 0.53, 1.65 + v * 0.20, 0.035), Vector3(0.52, 0.19, 0.02), Color(0.62, 0.07, 0.05), Vector3(0, p.head[i] - sgn * 0.35, v * sgn * 0.85))
	if not k.verts.is_empty():
		k.node(root)


func show_props(stage: Node3D) -> void:
	# Nah an Lampen und weit weg davon: Das sind im Browser verschiedene Shader.
	for at: Vector3 in [Vector3(0, 0.2, -8), Vector3(3, 0.2, -20), Vector3(22, 0.2, -40)]:
		var pond := MeshInstance3D.new()
		pond.mesh = PlaneMesh.new()
		pond.scale = Vector3.ONE * (1.0 if at.z > -10.0 else 5.0)
		pond.material_override = material("water")
		pond.position = at
		stage.add_child(pond)
	var n := 0
	for kind: String in PROPS:
		var m := MeshInstance3D.new()
		m.mesh = _prop(kind)
		m.position = Vector3(n * 3.0 - 10.0, 0, -16)
		stage.add_child(m)
		n += 1


func _prop(kind: String) -> ArrayMesh:
	if not _prop_cache.has(kind):
		_prop_cache[kind] = Kit.baked("prop_" + kind, _make_prop.bind(kind))
	return _prop_cache[kind]


func _make_prop(kind: String) -> ArrayMesh:
	if CARDS.has(kind):
		return _cards(CARDS[kind])
	if kind in ["grass", "straw"]:
		return _blades(kind == "straw")
	var k := Kit.new()
	match kind:
		"cactus":
			k.use(Kit.CLOTH)
			var g := Color(0.30, 0.40, 0.22)
			var arm := func(points: Array, r: float) -> void:
				var p := PackedVector3Array(points)
				var rad := PackedFloat32Array()
				for i in p.size():
					rad.append(r if i < p.size() - 2 else (r * 0.72 if i == p.size() - 2 else 0.01))
				k.tube(p, rad, g, 28, false, 9)
			arm.call([Vector3(0, -0.3, 0), Vector3(0, 0.6, 0), Vector3(0.02, 1.6, 0), Vector3(0.03, 2.8, 0), Vector3(0.03, 3.3, 0), Vector3(0.03, 3.5, 0), Vector3(0.03, 3.56, 0)], 0.3)
			arm.call([Vector3(0.1, 1.2, 0), Vector3(0.55, 1.25, 0), Vector3(0.82, 1.45, 0), Vector3(0.9, 1.8, 0), Vector3(0.9, 2.3, 0), Vector3(0.9, 2.5, 0), Vector3(0.9, 2.56, 0)], 0.17)
			arm.call([Vector3(-0.1, 1.7, 0.02), Vector3(-0.45, 1.75, 0.05), Vector3(-0.7, 1.95, 0.08), Vector3(-0.76, 2.3, 0.1), Vector3(-0.76, 2.8, 0.1), Vector3(-0.76, 2.98, 0.1), Vector3(-0.76, 3.04, 0.1)], 0.15)
		"rock":
			k.use(Kit.PLASTER)
			k.blob(Vector3(0, 0.35, 0), Vector3(1.1, 0.8, 0.9), Color(0.34, 0.32, 0.30), 5, 16, 11, 0.32)
			k.blob(Vector3(1.0, 0.12, 0.4), Vector3(0.5, 0.4, 0.45), Color(0.30, 0.285, 0.27), 6, 14, 9, 0.35)
			k.blob(Vector3(-0.8, 0.08, 0.6), Vector3(0.35, 0.24, 0.3), Color(0.31, 0.295, 0.28), 9, 12, 8, 0.35)
		"dead":
			k.use(Kit.WOOD)
			var bark := Color(0.30, 0.25, 0.22)
			k.tube(PackedVector3Array([Vector3(0, -0.3, 0), Vector3(0.03, 0.4, 0), Vector3(0.1, 2.0, 0.05), Vector3(0.02, 3.8, 0.12), Vector3(0.14, 5.6, 0.1)]), PackedFloat32Array([0.34, 0.22, 0.17, 0.11, 0.02]), bark, 12)
			for n in 9:
				var a := n * 2.4
				var y := 1.7 + n * 0.42
				var out := Vector3(cos(a), 0.3, sin(a)) * (1.6 - n * 0.12)
				var foot := Vector3(0.06, y, 0.08)
				k.tube(PackedVector3Array([foot, foot + out * 0.5 + Vector3.DOWN * 0.08, foot + out + Vector3.UP * 0.25]), PackedFloat32Array([0.05, 0.035, 0.006]), bark, 6)
				k.tube(PackedVector3Array([foot + out * 0.5, foot + out * 0.7 + Vector3.UP * 0.35, foot + out * 0.85 + Vector3.UP * 0.65]), PackedFloat32Array([0.025, 0.015, 0.004]), bark, 5)
		"log":
			k.use(Kit.WOOD)
			k.tube(PackedVector3Array([Vector3(-1.9, 0.26, 0), Vector3(-0.6, 0.24, 0.12), Vector3(0.9, 0.27, 0.05), Vector3(2.1, 0.33, -0.15)]), PackedFloat32Array([0.32, 0.29, 0.25, 0.19]), Color(0.27, 0.21, 0.16), 14)
			k.use(Kit.CLOTH)
			k.blob(Vector3(-0.5, 0.42, 0.1), Vector3(0.8, 0.15, 0.24), Color(0.22, 0.28, 0.10), 3)
		"pole":
			k.use(Kit.WOOD).rod(Vector3.ZERO, Vector3(0, 6, 0), 0.1, Color(0.27, 0.21, 0.17), 10)
	return k.mesh()


## Drei gekreuzte Bildkarten mit weichen, nach außen zeigenden Normalen.
func _cards(d: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tall: float = d[1]
	var count := 3
	for n in count:
		var r: Rect2 = d[0][n % d[0].size()]
		var a := PI * n / count
		var across := Vector3(cos(a), 0, sin(a))
		var face := Vector3(-sin(a), 0, cos(a))
		var half := tall * r.size.x / r.size.y * 0.5
		for c: Vector2 in [Vector2(-1, 0), Vector2(-1, 1), Vector2(1, 1), Vector2(-1, 0), Vector2(1, 1), Vector2(1, 0)]:
			st.set_uv(Vector2((r.position.x + 2.0 + (c.x * 0.5 + 0.5) * (r.size.x - 4.0)) / 2048.0, (r.position.y + 2.0 + (1.0 - c.y) * (r.size.y - 4.0)) / 2048.0))
			st.set_uv2(Vector2(d[3], d[4]))
			st.set_color(d[2])
			st.set_normal((across * c.x + Vector3.UP * (0.2 + c.y * 0.6)).normalized())
			st.set_tangent(Plane(face, 1.0))
			st.add_vertex(across * c.x * half + Vector3.UP * (c.y * tall - 0.05 * tall * 0.2))
	var m := st.commit()
	var id: String = d[5] if d.size() > 5 else "plants"
	m.surface_set_material(0, material(id))
	m.surface_set_name(0, id)
	return m


## Büschel aus breiten, gebogenen Halmen.
func _blades(dry: bool) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for n in 11:
		var a := rng.randf() * TAU
		var foot := Vector3(rng.randfn() * 0.26, 0, rng.randfn() * 0.26)
		var wide := Vector3(cos(a), 0, sin(a)) * (0.024 if dry else 0.034)
		var lean := Vector3(rng.randfn(), 0, rng.randfn()) * 0.17
		var tall := rng.randf_range(0.4, 0.95)
		var col := Color(0.63, 0.50, 0.29) if dry else Color(0.42, 0.50, 0.16).lerp(Color(0.56, 0.58, 0.22), rng.randf())
		st.set_color(col)
		var mid := foot + lean * 0.35 + Vector3.UP * tall * 0.58
		var tip := foot + lean + Vector3.UP * tall
		for q: Array in [[foot - wide, 0.0], [foot + wide, 0.0], [mid - wide * 0.9, 0.55], [mid - wide * 0.9, 0.55], [foot + wide, 0.0], [mid + wide * 0.9, 0.55], [mid - wide * 0.9, 0.55], [mid + wide * 0.9, 0.55], [tip, 1.0]]:
			st.set_uv(Vector2(0, q[1]))
			st.set_normal(Vector3.UP)
			st.add_vertex(q[0])
	var m := st.commit()
	m.surface_set_material(0, material("grass"))
	m.surface_set_name(0, "grass")
	return m


func _build_hazard(root: Node3D, h: Dictionary, origin: Vector3) -> void:
	var col: Color = {"gravel": Color(0.45, 0.38, 0.32), "mud": Color(0.26, 0.17, 0.1), "ice": Color(0.66, 0.86, 0.97), "drift": Color(0.95, 0.97, 1.0)}[h["kind"]]
	var k := Kit.new().use(Kit.PLASTER)
	if h["kind"] == "ice":
		k.use(Kit.GLASS)
		col = Color(0.75, 0.95, 1.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(h["s"])
	var ring: Array[Vector3] = []
	var up: Vector3 = Vector3.UP * (0.045 + h.get("lift", 0.0))
	for n in 14:
		var a := TAU * n / 14
		var q := rng.randf_range(0.78, 1.0)
		ring.append(at(h["s"] + sin(a) * h["len"] * 0.5 * q, h["lat"] + cos(a) * h["wid"] * q) - origin + up)
	var mid := at(h["s"], h["lat"]) - origin + up
	if h["kind"] == "drift":
		mid.y += 0.4
	for n in 14:
		k.tri(mid, ring[n], ring[(n + 1) % 14], col.lightened(rng.randf() * 0.08), mid - Vector3.UP * 5.0)
	if h["kind"] in ["gravel", "mud"]:
		for n in 45:
			var a := rng.randf() * TAU
			var q := sqrt(rng.randf())
			var pos := at(h["s"] + sin(a) * h["len"] * 0.55 * q, h["lat"] + cos(a) * h["wid"] * q) - origin
			var r := rng.randf_range(0.04, 0.13)
			k.box(pos + Vector3.UP * r * 0.6, Vector3(r * 2, r * 1.4, r * 1.7), col.lightened(rng.randf() * 0.25), Vector3(0, rng.randf() * 3.0, 0.3))
	k.node(root)


func _build_fork_sign(root: Node3D, origin: Vector3) -> void:
	var i := fork_at
	while i < alt.pos.size() - 1 and minf(absf(main.inner[i]), absf(alt.inner[i])) < EDGE + 1.5:
		i += 1
	var n := i - fork_at + 1
	var pos := _mid[n]
	var ahead := _mid[n + 1] - _mid[n]
	var h := atan2(-ahead.x, -ahead.z)
	obstacles.append({"pos": pos, "head": h, "half": Vector2(1.2, 0.8), "i": i, "name": "die Weggabelung"})
	var holder := Node3D.new()
	holder.position = pos - origin
	holder.rotation.y = h
	holder.scale = Vector3.ONE * 1.35
	root.add_child(holder)
	var k := Kit.new()
	var texts: Array[String] = []
	var differ: bool = _state["biome"] != _alt_state["biome"]
	for s: Dictionary in [_alt_state, _state]:
		var style: String = STYLES[s["style"]]
		texts.append(NAMES[s["biome"]] + "\n" + style if differ else style)
	# Mal steht auf beiden Seiten ein Schild, mal nur auf einer, und mal flackert eines. Hängt nur an der Strecke, also bei allen gleich.
	var luck := hash([_noise.seed, fork_at, "schild"]) % 100
	_sign_off = -1 if luck < 35 or luck >= 68 else luck % 2
	_sign_dying = luck % 2 if luck >= 68 else -1
	var look := _fork_look
	# Holz flackert nicht.
	if look == 1 and _sign_dying >= 0:
		look = 0 if luck % 4 < 2 else 2
	match look:
		0:
			# Große grüne Tafel über gelben Fässern
			for x: float in [-0.8, 0.0, 0.8]:
				k.cyl(Vector3(x, 0.5, -0.3), 0.4, 0.4, 1.0, 8, Color(0.92, 0.7, 0.12))
				k.cyl(Vector3(x, 0.55, -0.3), 0.42, 0.42, 0.25, 8, Color(0.12, 0.12, 0.14))
			for n2 in 2:
				if n2 == _sign_off:
					continue
				var x := -2.28 if n2 == 0 else 2.28
				for dx: float in [-1.2, 1.2]:
					k.rod(Vector3(x + dx, 0, 0.6), Vector3(x + dx, 5.4, 0.6), 0.09, Color(0.5, 0.55, 0.62))
				k.box(Vector3(x, 4.4, 0.7), Vector3(4.44, 2.2, 0.12), Color(0.1, 0.36, 0.24))
				_sign_text(holder, ["←\n", "→\n"][n2] + texts[n2], Vector3(x, 4.4, 0.78), 0.0070, 0.0, n2 == _sign_dying)
		1:
			# Alter Holzwegweiser zwischen Feldsteinen
			k.use(Kit.WOOD, 0.9, 0.0)
			k.rod(Vector3(0, 0, 0.4), Vector3(0.08, 4.3, 0.4), 0.13, Color(0.30, 0.22, 0.15))
			for d: Array in [[-1.0, 3.6, texts[0]], [1.0, 2.5, texts[1]]]:
				var x: float = d[0]
				if (0 if x < 0.0 else 1) == _sign_off:
					continue
				k.box(Vector3(x * 1.35, d[1], 0.56), Vector3(3.0, 0.92, 0.09), Color(0.46, 0.34, 0.22), Vector3(0, 0, x * 0.05))
				k.box(Vector3(x * 2.85, d[1] + 0.07, 0.56), Vector3(0.65, 0.65, 0.09), Color(0.46, 0.34, 0.22), Vector3(0, 0, PI * 0.25))
				_sign_text(holder, d[2], Vector3(x * 1.45, d[1], 0.64), 0.0044, x * 0.05)
			k.use(Kit.PLASTER, 0.0, 0.05)
			for q: Array in [[-0.9, 0.0, 0.55], [0.7, -0.2, 0.65], [0.1, 0.5, 0.42], [-0.3, -0.5, 0.5]]:
				k.box(Vector3(q[0], q[2] * 0.4, q[1]), Vector3(q[2] * 1.7, q[2] * 1.2, q[2] * 1.5), Color(0.42, 0.39, 0.34), Vector3(q[0] * 0.4, q[0] * 2.0, q[1] * 0.5))
		_:
			# Schwarz-gelbe Warntafeln mit Pfeilen
			for x: float in [-1.0, 1.0]:
				k.rod(Vector3(x * 1.3, 0, 0.5), Vector3(x * 1.3, 3.9, 0.5), 0.08, Color(0.42, 0.44, 0.45))
				k.box(Vector3(x * 1.3, 1.3, 0.62), Vector3(2.3, 0.9, 0.08), Color(0.86, 0.62, 0.08))
				for c in 3:
					for v: float in [-1.0, 1.0]:
						k.box(Vector3(x * (0.75 + c * 0.6), 1.3 + v * 0.2, 0.67), Vector3(0.52, 0.14, 0.03), Color(0.09, 0.09, 0.09), Vector3(0, 0, -v * x * 0.8))
				var n2 := 0 if x < 0.0 else 1
				if n2 != _sign_off:
					k.box(Vector3(x * 1.75, 3.2, 0.62), Vector3(3.2, 1.35, 0.08), Color(0.12, 0.25, 0.42))
					_sign_text(holder, texts[n2], Vector3(x * 1.75, 3.2, 0.7), 0.0050, 0.0, n2 == _sign_dying)
	k.node(holder)


func _sign_text(holder: Node3D, text: String, at_pos: Vector3, size: float, tilt := 0.0, dying := false) -> void:
	if dying:
		holder.add_child(DyingSign.make(text, at_pos, size))
		return
	var l := Label3D.new()
	l.text = text
	l.font = UI.font()
	l.font_size = 90
	l.pixel_size = size
	l.position = at_pos
	l.rotation.z = tilt
	holder.add_child(l)
