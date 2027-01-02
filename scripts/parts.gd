class_name Parts
## Alle kaufbaren Teile: Werte, Texte und Modelle.

const ITEMS := {
	"i4": {"slot": "engine", "view": 0, "cat": "Motor", "name": "Serienmotor", "price": 0, "text": "Klein und sparsam. Bringt dich ans Ziel, nur nicht schnell.", "stats": [], "acc": 1.0, "top": 1.0, "fuel": 1.0},
	"v6": {"slot": "engine", "view": 0, "cat": "Motor", "name": "V6", "price": 4, "text": "Mehr Zug aus jeder Kurve.", "stats": [["Beschleunigung", "+20%"], ["Höchstgeschwindigkeit", "+8%"], ["Verbrauch", "+10%"]], "acc": 1.2, "top": 1.08, "fuel": 1.1},
	"v8": {"slot": "engine", "view": 0, "cat": "Motor", "name": "V8", "price": 8, "text": "Ein großer alter V8, stark ab dem ersten Tritt aufs Pedal.", "stats": [["Beschleunigung", "+45%"], ["Höchstgeschwindigkeit", "+16%"], ["Verbrauch", "+25%"]], "acc": 1.45, "top": 1.16, "fuel": 1.25},
	"v8k": {"slot": "engine", "view": 0, "cat": "Motor", "name": "V8 Kompressor", "price": 14, "unlock": 10, "text": "Viel zu groß für das Auto. Schnell, laut und durstig.", "stats": [["Beschleunigung", "+80%"], ["Höchstgeschwindigkeit", "+25%"], ["Verbrauch", "+50%"]], "acc": 1.8, "top": 1.25, "fuel": 1.5},
	"wipers": {"slot": "wipers", "view": 0, "cat": "Scheibe", "name": "Scheibenwischer", "price": 4, "text": "Wischen Regen, Schnee und Schlamm von allein weg.", "stats": [["Hand frei", "ja"]]},
	"plow": {"slot": "plow", "view": 0, "cat": "Front", "name": "Schneeschaufel", "price": 6, "unlock": 6, "text": "Schiebt tiefen Schnee einfach von der Straße.", "stats": [["Tiefschnee", "kein Problem"]]},
	"ram": {"slot": "plow", "view": 0, "cat": "Front", "name": "Kuhfänger", "price": 6, "text": "Dicke Stahlrohre vor dem Kühler. Von einem Aufprall kommt weniger an.", "stats": [["Aufprall von vorn", "-35%"]]},
	"brake1": {"slot": "brakes", "view": 0, "cat": "Bremsen", "name": "Sportbremsen", "price": 5, "text": "Gelochte Scheiben und frische Beläge. Der Wagen steht deutlich früher.", "stats": [["Bremskraft", "+35%"]]},
	"brake2": {"slot": "brakes", "view": 0, "after": "brake1", "cat": "Bremsen", "name": "Rennbremsen", "price": 8, "text": "Große Scheiben mit roten Zangen. Ein Tritt, und du stehst.", "stats": [["Bremskraft", "+70%"]]},
	"airhorn": {"slot": "horn", "view": 1, "cat": "Dach", "name": "Zughupe", "price": 4, "text": "So laut, dass auch Betrunkene und Geisterfahrer wieder in ihre Spur finden.", "stats": [["Reichweite", "doppelt"], ["Gegenverkehr", "weicht aus"]]},
	"tank": {"slot": "tank", "view": 2, "cat": "Heck", "name": "Zusatztank", "price": 7, "text": "Ein zweites Fass am Heck. Der Tank hält deutlich länger.", "stats": [["Verbrauch", "-35%"]]},
	"skid": {"slot": "skid", "view": 1, "cat": "Unterboden", "name": "Unterfahrschutz", "price": 4, "text": "Eine Stahlplatte vor den Achsen. Kies kann den Rädern nichts mehr anhaben.", "stats": [["Radschäden durch Kies", "keine"]]},
	"lamps": {"slot": "lamps", "view": 1, "cat": "Dach", "name": "Scheinwerfer", "price": 5, "text": "Zwei Strahler auf dem Dach für Nacht und Nebel.", "stats": [["Sicht im Dunkeln", "weiter"], ["Sicht im Nebel", "etwas besser"]]},
	"stock": {"slot": "wheels", "view": 1, "cat": "Räder", "name": "Serienräder", "price": 0, "text": "Können alles ein bisschen.", "stats": [], "acc": 1.0, "top": 1.0, "fuel": 1.0},
	"offroad": {"slot": "wheels", "view": 1, "cat": "Räder", "name": "Offroad-Räder", "price": 4, "text": "Graben sich durch Schlamm und Geröll. Auf Asphalt etwas langsamer.", "stats": [["Schlamm und Geröll", "kein Problem"], ["Nassgriff", "+40%"], ["Höchstgeschwindigkeit", "-5%"], ["Verbrauch", "+12%"]], "acc": 1.0, "top": 0.95, "fuel": 1.12},
	"spikes": {"slot": "wheels", "view": 1, "cat": "Räder", "name": "Stachelräder", "price": 5, "text": "Stahlspitzen, die sich ins Eis beißen. Rollen aber schwer.", "stats": [["Eis und Schnee", "viel Griff"], ["Verbrauch", "+35%"]], "acc": 1.0, "top": 1.0, "fuel": 1.35},
	"slicks": {"slot": "wheels", "view": 1, "cat": "Räder", "name": "Renn-Slicks", "price": 6, "text": "Kleben auf trockener Straße. Bei Nässe oder Eis hoffnungslos.", "stats": [["Trockengriff", "+25%"], ["Beschleunigung", "+10%"], ["Regen, Eis, Schlamm", "schlecht"]], "acc": 1.1, "top": 1.0, "fuel": 1.0},
	"nitro": {"slot": "nitro", "view": 2, "cat": "Heck", "name": "Nitro-Rakete", "price": 10, "unlock": 8, "text": "Eine Rakete am Heck. Roten Knopf unter der Frontscheibe halten.", "stats": [["Schub", "3 s"], ["Lädt in", "60 s"]]},
	"drift1": {"slot": "drift", "view": 1, "cat": "Unterboden", "name": "Driftfahrwerk", "price": 7, "text": "Stark einlenken, und das Heck kommt herum. Im Drift bremsen zieht die Kurve enger. Lange Drifts bringen Geld.", "stats": [["Driftwinkel", "bis 30°"], ["Je 100 m Drift", "$1"]]},
	"drift2": {"slot": "drift", "view": 1, "after": "drift1", "cat": "Unterboden", "name": "Driftfahrwerk II", "price": 10, "text": "Mehr Winkel, weniger Tempoverlust. Die Farbe der Unterbodenbeleuchtung suchst du dir aus.", "stats": [["Driftwinkel", "bis 40°"], ["Tempoverlust", "-50%"], ["Je 70 m Drift", "$1"]]},
	"wing1": {"slot": "spoiler", "view": 2, "cat": "Heck", "name": "Mini-Spoiler", "price": 5, "text": "Dicht hinter einem anderen Auto zieht dich der Windschatten mit.", "stats": [["Im Windschatten", "+12% Tempo"]]},
	"wing2": {"slot": "spoiler", "view": 2, "after": "wing1", "cat": "Heck", "name": "Mini-Spoiler II", "price": 8, "text": "Greift schon auf größeren Abstand. Der Schwung hält beim Überholen noch eine Weile an.", "stats": [["Im Windschatten", "+18% Tempo"], ["Reichweite", "+50%"], ["Schwung danach", "3 s"]]},
	"spring1": {"slot": "springs", "view": 2, "cat": "Unterboden", "name": "Sprungfedern", "price": 8, "text": "Gelber Knopf unter der Frontscheibe: Das Auto hüpft über Felsen, Kühe und Schlamm.", "stats": [["Höhe", "1,4 m"], ["Lädt in", "9 s"]]},
	"spring2": {"slot": "springs", "view": 2, "after": "spring1", "cat": "Unterboden", "name": "Sprungfedern II", "price": 11, "text": "Hoch genug für ein ganzes Auto.", "stats": [["Höhe", "2,2 m"], ["Lädt in", "6 s"]]},
	"lift": {"slot": "chassis", "view": 1, "cat": "Fahrwerk", "name": "Verstellbares Fahrwerk", "price": 18, "text": "Der Kippschalter unter der Frontscheibe stellt um: tief für die Straße, hoch fürs Gelände.", "stats": [["Tief: Kurvenhalt", "+10%"], ["Tief: Tempo", "+4%"], ["Hoch: Schlamm, Kies, Schnee", "kein Problem"], ["Hoch: Kurvenhalt", "-12%"]]},
	"sway1": {"slot": "sway", "view": 2, "cat": "Handling", "name": "Stabilisatoren", "price": 7, "text": "Das Auto neigt sich weniger und bleibt in Kurven auf der Linie.", "stats": [["Kurvenhalt", "+12%"], ["Ausbrechen", "fängt sich schneller"]]},
	"sway2": {"slot": "sway", "view": 2, "after": "sway1", "cat": "Handling", "name": "Rennlenkung", "price": 12, "text": "Dicke Stabilisatoren und eine direkte Lenkung. Auch bei vollem Tempo macht der Wagen, was du willst.", "stats": [["Kurvenhalt", "+24%"], ["Lenkung bei Tempo", "direkter"], ["Ausbrechen", "fast nie"]]},
	"wings": {"slot": "wings", "view": 2, "cat": "Dach", "name": "Klappflügel", "price": 16, "text": "Abzweigungen zur Flugstrecke tauchen auf. Dort endet die Straße, und das Auto gleitet über das Tal.", "stats": [["Lenkrad", "Richtung"], ["Gas / Bremse", "steigen / sinken"], ["Je 3 Münzen", "$1"]]},
	"fresh": {"slot": "fresh", "view": 3, "cat": "Räder", "name": "Frische Reifen", "price": 3, "text": "Reifen fahren sich ab, beim Driften und auf Kies schneller. Blanke Reifen halten in Kurven schlechter.", "stats": [["Kurvenhalt", "wie neu"]]},
	"teal": {"slot": "paint", "view": 3, "cat": "Lack", "name": "Altes Türkis", "price": 0, "text": "So stand er beim Händler. Seit dreißig Jahren.", "stats": []},
	"cherry": {"slot": "paint", "view": 3, "cat": "Lack", "name": "Kirschrot", "price": 3, "text": "Sieht gleich zehn km/h schneller aus.", "stats": []},
	"night": {"slot": "paint", "view": 3, "cat": "Lack", "name": "Mitternacht", "price": 3, "text": "Tiefes Blau, fast schwarz.", "stats": []},
	"mustard": {"slot": "paint", "view": 3, "cat": "Lack", "name": "Senfgelb", "price": 3, "text": "Niemand übersieht dich mehr.", "stats": []},
	"blossom": {"slot": "paint", "view": 3, "cat": "Lack", "name": "Kirschblüte", "price": 5, "text": "Passt wunderbar zu einem gewissen Tal.", "stats": []},
	"dice": {"slot": "hang", "view": 3, "cat": "Innenraum", "name": "Plüschwürfel", "price": 2, "text": "Baumeln unter dem Dach und schwingen in jeder Kurve mit.", "stats": []},
	"dachs": {"slot": "dash", "view": 3, "cat": "Innenraum", "name": "Wackeldackel", "price": 3, "text": "Nickt zu allem, was du tust.", "stats": []},
	"chain": {"slot": "string", "view": 3, "cat": "Innenraum", "name": "Lichterkette", "price": 4, "text": "Kleine warme Lichter rund um die Frontscheibe.", "stats": []},
}
const PAINTS := {"teal": Color(0.68, 0.755, 0.72), "cherry": Color(0.62, 0.10, 0.08), "night": Color(0.10, 0.15, 0.30), "mustard": Color(0.84, 0.62, 0.14), "blossom": Color(0.93, 0.62, 0.68)}
const GLOWS := {"blue": Color(0.12, 0.45, 1.0), "violet": Color(0.65, 0.15, 1.0), "green": Color(0.15, 1.0, 0.35), "red": Color(1.0, 0.12, 0.10), "gold": Color(1.0, 0.62, 0.10)}
const TICKET_PRICE := 5
## Bremskraft je Ausbaustufe.
## Handling: wie viele Stufen verbaut sind.
const SWAY := {"": 0.0, "sway1": 1.0, "sway2": 2.0}
const BRAKES := {"": 1.0, "brake1": 1.35, "brake2": 1.7}

## Griff je Untergrund und Radsatz.
const GRIP := {
	"dry": {"stock": 1.0, "offroad": 0.95, "spikes": 0.95, "slicks": 1.25},
	"wet": {"stock": 0.68, "offroad": 0.95, "spikes": 0.75, "slicks": 0.4},
	"snow": {"stock": 0.62, "offroad": 0.75, "spikes": 0.95, "slicks": 0.35},
	"ice": {"stock": 0.16, "offroad": 0.22, "spikes": 0.8, "slicks": 0.1},
	"mud": {"stock": 0.4, "offroad": 0.9, "spikes": 0.55, "slicks": 0.25},
	"gravel": {"stock": 0.38, "offroad": 0.88, "spikes": 0.55, "slicks": 0.28},
	"drift": {"stock": 0.45, "offroad": 0.6, "spikes": 0.75, "slicks": 0.3},
}


static func default_setup() -> Dictionary:
	return {"car": "wagon", "engine": "i4", "wheels": "stock", "wipers": "", "plow": "", "lamps": "", "nitro": "", "horn": "", "tank": "", "skid": "", "drift": "", "spoiler": "", "springs": "", "chassis": "", "brakes": "", "sway": "", "wings": "", "glow": "blue", "ride": "", "fresh": "", "paint": "teal", "hang": "", "dash": "", "string": ""}


## Je Ausbaureihe ist nur die nächste Stufe zu sehen, am Ende die letzte.
static func shown(id: String, setup: Dictionary) -> bool:
	var it: Dictionary = ITEMS[id]
	var now: String = setup[it["slot"]]
	if it.has("after") and not now in [id, it["after"]]:
		return false
	for other: String in ITEMS:
		if ITEMS[other].get("after", "") == id:
			return not now in [id, other]
	return true


## Ein Flügel aus Rippen, Holmen und Stoff, 2,7 m lang, mit einer roten Spitze. Ursprung am Scharnier.
static func _wing(k: Kit, at: Transform3D, sgn: float) -> void:
	var b := at.basis
	var cloth := Color(0.72, 0.62, 0.44)
	for n in 9:
		var x := n * 0.3 + 0.15
		var deep := 1.25 - n * 0.055
		k.use(Kit.CLOTH, 0.35, 0.0).box(at * Vector3(sgn * x, 0.02, 0.06 + n * 0.02), Vector3(0.302, 0.05, deep), cloth if n < 7 else Color(0.60, 0.12, 0.08), b.get_euler())
		k.use(Kit.WOOD, 0.4, 0.0).box(at * Vector3(sgn * (x - 0.15), 0.0, 0.06 + n * 0.02), Vector3(0.035, 0.11, deep + 0.03), Color(0.38, 0.26, 0.16), b.get_euler())
	k.use(Kit.METAL, 0.4, 0.0).rod(at * Vector3(0, 0, -0.50), at * Vector3(sgn * 2.7, 0, -0.28), 0.035, Color(0.34, 0.35, 0.38), 8)


## Rad mit Achse entlang X.
static func wheel_mesh(id: String) -> ArrayMesh:
	return model(id)


static func _wheel(id: String) -> ArrayMesh:
	var k := Kit.new().use(Kit.RUBBER, 0.0, 0.012)
	var rot := Vector3(0, 0, PI / 2)
	var r := 0.33
	match id:
		"offroad":
			r = 0.37
			k.cyl(Vector3.ZERO, r - 0.03, r - 0.03, 0.27, 14, Cars.TIRE, rot)
			for i in 14:
				var a := TAU * i / 14
				k.box(Vector3(0, sin(a), cos(a)) * (r - 0.01), Vector3(0.29, 0.06, 0.08), Color(0.16, 0.16, 0.18), Vector3(-a + PI / 2, 0, 0))
			_rim(k, r * 0.66, 6, Color(0.82, 0.66, 0.38), 0.28)
		"spikes":
			k.cyl(Vector3.ZERO, r, r, 0.24, 14, Cars.TIRE, rot)
			for i in 14:
				var a := TAU * i / 14
				for x: float in [-0.07, 0.07]:
					k.cyl(Vector3(x, sin(a) * (r + 0.02), cos(a) * (r + 0.02)), 0.03, 0.0, 0.07, 4, Color(0.85, 0.88, 0.92), Vector3(-a + PI / 2, 0, 0))
			_rim(k, r * 0.68, 5, Color(0.45, 0.48, 0.55), 0.25)
		"slicks":
			k.cyl(Vector3.ZERO, r, r, 0.3, 18, Color(0.13, 0.13, 0.14), rot)
			k.cyl(Vector3.ZERO, r * 0.88, r * 0.88, 0.305, 18, Color(0.85, 0.2, 0.16), rot)
			k.cyl(Vector3.ZERO, r * 0.83, r * 0.83, 0.31, 18, Color(0.13, 0.13, 0.14), rot)
			_rim(k, r * 0.7, 10, Color(0.93, 0.76, 0.22), 0.315)
		_:
			k.cyl(Vector3.ZERO, r, r, 0.22, 14, Cars.TIRE, rot)
			_rim(k, r * 0.62, 6, Color(0.55, 0.63, 0.74), 0.23)
	return k.mesh()


static func _rim(k: Kit, r: float, spokes: int, col: Color, width: float) -> void:
	var rot := Vector3(0, 0, PI / 2)
	k.use(Kit.CHROME, 0.18, 0.01)
	k.cyl(Vector3.ZERO, r, r, width, 16, col.darkened(0.55), rot)
	for i in spokes:
		var a := TAU * i / spokes
		k.box(Vector3(0, sin(a), cos(a)) * r * 0.52, Vector3(width + 0.02, r * 0.95, r * 1.5 / spokes), col, Vector3(-a + PI / 2, 0, 0))
	k.cyl(Vector3.ZERO, r * 0.22, r * 0.22, width + 0.05, 6, Color(0.75, 0.2, 0.18) if spokes != 6 else col.darkened(0.6), rot)


static var _cache := {}


## Jedes Modell wird nur einmal gebaut.
static func model(id: String) -> ArrayMesh:
	if not _cache.has(id):
		_cache[id] = Kit.baked("part_" + id, _model.bind(id))
	return _cache[id]


static func _model(id: String) -> ArrayMesh:
	var k := Kit.new().use(Kit.METAL, 0.3, 0.012)
	var steel := Color(0.36, 0.38, 0.44)
	var bright := Color(0.75, 0.78, 0.84)
	match id:
		"i4", "v6", "v8", "v8k":
			var cover: Color = {"i4": Color(0.6, 0.2, 0.16), "v6": Color(0.2, 0.48, 0.88), "v8": Color(0.88, 0.16, 0.14), "v8k": Color(0.95, 0.5, 0.1)}[id]
			k.box(Vector3(0, 0.1, 0), Vector3(0.3, 0.2, 0.5), steel)
			k.cyl(Vector3(0, 0.12, -0.28), 0.09, 0.09, 0.05, 8, Cars.DARK, Vector3(PI / 2, 0, 0))
			if id == "i4":
				k.box(Vector3(0, 0.25, 0), Vector3(0.18, 0.1, 0.46), cover)
				k.cyl(Vector3(0, 0.32, 0.05), 0.08, 0.08, 0.05, 8, Color(0.8, 0.65, 0.2))
			else:
				for s: float in [-1.0, 1.0]:
					k.box(Vector3(s * 0.13, 0.25, 0), Vector3(0.13, 0.1, 0.48), cover, Vector3(0, 0, -s * 0.5))
					for i in 3:
						k.box(Vector3(s * 0.15, 0.3, -0.15 + i * 0.15), Vector3(0.1, 0.03, 0.04), Color.WHITE, Vector3(0, 0, -s * 0.5))
			if id == "v8":
				k.cyl(Vector3(0, 0.36, 0), 0.16, 0.16, 0.07, 14, bright)
				k.cyl(Vector3(0, 0.41, 0), 0.03, 0.03, 0.04, 6, cover)
			if id == "v8k":
				k.box(Vector3(0, 0.38, 0), Vector3(0.2, 0.14, 0.32), steel)
				k.box(Vector3(0, 0.52, 0), Vector3(0.3, 0.16, 0.26), cover)
				for i in 3:
					k.cyl(Vector3(-0.1 + i * 0.1, 0.52, -0.14), 0.04, 0.04, 0.04, 8, bright, Vector3(PI / 2, 0, 0))
		"wipers":
			for x: float in [-0.25, 0.25]:
				# In Ruhe flach am unteren Scheibenrand
				k.rod(Vector3(x - 0.22, 0.0, 0.03), Vector3(x + 0.02, 0.035, 0.03), 0.012, steel)
				k.box(Vector3(x + 0.03, 0.035, 0.035), Vector3(0.44, 0.022, 0.022), Cars.DARK, Vector3(0, 0, 0.03))
		"plow":
			var yellow := Color(0.72, 0.50, 0.08)
			k.use(Kit.PAINT, 0.45, 0.015)
			for s: float in [-1.0, 1.0]:
				k.box(Vector3(s * 0.45, 0.3, 0.1), Vector3(0.95, 0.5, 0.06), yellow, Vector3(0.2, -s * 0.25, 0))
				k.box(Vector3(s * 0.45, 0.57, 0.15), Vector3(0.95, 0.06, 0.08), Cars.DARK, Vector3(0.2, -s * 0.25, 0))
				k.box(Vector3(s * 0.45, 0.06, 0.05), Vector3(0.95, 0.07, 0.08), steel, Vector3(0.2, -s * 0.25, 0))
				k.rod(Vector3(s * 0.3, 0.3, 0.1), Vector3(s * 0.4, 0.4, 0.5), 0.04, steel)
		"ram":
			k.use(Kit.CHROME, 0.35, 0.006)
			for y: float in [0.18, 0.40, 0.62]:
				k.tube(PackedVector3Array([Vector3(-0.66, y, 0.30), Vector3(-0.56, y, 0.10), Vector3(0, y, 0.02), Vector3(0.56, y, 0.10), Vector3(0.66, y, 0.30)]), PackedFloat32Array([0.034, 0.034, 0.034, 0.034, 0.034]), Color(0.42, 0.42, 0.42), 12)
			for x: float in [-0.52, -0.20, 0.20, 0.52]:
				k.tube(PackedVector3Array([Vector3(x, 0.10, 0.10), Vector3(x, 0.40, 0.03 + absf(x) * 0.1), Vector3(x * 0.94, 0.70, 0.08)]), PackedFloat32Array([0.030, 0.030, 0.026]), Color(0.36, 0.36, 0.36), 12)
			k.use(Kit.METAL, 0.6, 0.008)
			for x: float in [-0.36, 0.36]:
				k.rod(Vector3(x, 0.30, 0.05), Vector3(x, 0.34, 0.42), 0.030, steel, 10)
				k.cyl(Vector3(x * 0.78, 0.52, -0.03), 0.085, 0.075, 0.09, 18, Cars.DARK, Vector3(PI / 2, 0, 0))
				k.cyl(Vector3(x * 0.78, 0.52, -0.078), 0.070, 0.070, 0.012, 18, Color(0.92, 0.78, 0.42), Vector3(PI / 2, 0, 0))
		"airhorn":
			k.use(Kit.CHROME, 0.25, 0.004)
			for n in 3:
				var x := -0.17 + n * 0.17
				var long: float = [0.46, 0.58, 0.40][n]
				k.tube(PackedVector3Array([Vector3(x, 0.11, 0.22), Vector3(x, 0.11, 0.22 - long * 0.55), Vector3(x, 0.115, 0.22 - long * 0.86), Vector3(x, 0.118, 0.22 - long)]), PackedFloat32Array([0.016, 0.022, 0.042, 0.072]), Color(0.66, 0.55, 0.34), 16)
			k.use(Kit.METAL, 0.5, 0.008)
			k.box(Vector3(0, 0.09, 0.23), Vector3(0.44, 0.07, 0.07), steel)
			k.cyl(Vector3(0, 0.07, 0.34), 0.055, 0.055, 0.40, 16, Color(0.40, 0.12, 0.08), Vector3(0, 0, PI / 2))
			for x: float in [-0.18, 0.18]:
				k.box(Vector3(x, 0.03, 0.18), Vector3(0.05, 0.07, 0.30), Cars.DARK)
		"tank":
			var red := Color(0.46, 0.13, 0.08)
			k.use(Kit.PAINT, 0.6, 0.02)
			k.cyl(Vector3.ZERO, 0.19, 0.19, 0.92, 24, red, Vector3(0, 0, PI / 2))
			for x: float in [-0.46, 0.46]:
				k.cyl(Vector3(x, 0, 0), 0.165, 0.165, 0.05, 24, red.darkened(0.2), Vector3(0, 0, PI / 2))
			k.use(Kit.METAL, 0.5, 0.005)
			for x: float in [-0.27, 0.27]:
				k.cyl(Vector3(x, 0, 0), 0.198, 0.198, 0.045, 24, steel, Vector3(0, 0, PI / 2))
				k.rod(Vector3(x, 0.05, -0.05), Vector3(x, 0.05, -0.36), 0.025, steel, 8)
			k.cyl(Vector3(0.12, 0.20, 0), 0.045, 0.045, 0.05, 16, Color(0.75, 0.62, 0.30))
		"skid":
			k.use(Kit.METAL, 0.8, 0.012)
			k.box(Vector3(0, 0.06, 0), Vector3(1.10, 0.025, 0.60), Color(0.42, 0.42, 0.41), Vector3(0.38, 0, 0))
			k.box(Vector3(0, 0.155, -0.30), Vector3(1.10, 0.06, 0.05), Color(0.34, 0.34, 0.34))
			for x: float in [-0.40, -0.13, 0.13, 0.40]:
				k.box(Vector3(x, 0.075, 0.0), Vector3(0.035, 0.03, 0.55), Color(0.30, 0.30, 0.30), Vector3(0.38, 0, 0))
			for x: float in [-0.48, 0.48]:
				k.cyl(Vector3(x, 0.17, -0.33), 0.022, 0.022, 0.03, 8, bright, Vector3(PI / 2, 0, 0))
		"drift1", "drift2":
			# Rahmen mit Leuchtröhren
			for x: float in [-0.5, 0.5]:
				k.rod(Vector3(x, 0, -0.9), Vector3(x, 0, 0.9), 0.035, steel, 10)
				k.use(Kit.PAINT, 0.0, 0.0).rod(Vector3(x * 1.12, -0.03, -0.75), Vector3(x * 1.12, -0.03, 0.75), 0.03, Color(0.25, 0.62, 1.0) if id == "drift1" else Color(0.72, 0.25, 1.0), 10)
				k.use(Kit.METAL, 0.3, 0.012)
			for z: float in [-0.7, 0.0, 0.7]:
				k.box(Vector3(0, 0, z), Vector3(1.0, 0.05, 0.09), steel)
		"wing1", "wing2":
			var deep := 0.20 if id == "wing1" else 0.28
			k.use(Kit.PAINT, 0.25, 0.01)
			k.box(Vector3(0, 0.17, 0), Vector3(1.12, 0.03, deep), Color(0.14, 0.14, 0.15), Vector3(0.14, 0, 0))
			if id == "wing2":
				k.box(Vector3(0, 0.27, 0.07), Vector3(1.12, 0.022, 0.12), Color(0.62, 0.10, 0.07), Vector3(0.3, 0, 0))
			for x: float in [-0.56, 0.56]:
				k.box(Vector3(x, 0.19, 0.02), Vector3(0.02, 0.17 if id == "wing1" else 0.24, deep + 0.06), Color(0.62, 0.10, 0.07))
			k.use(Kit.METAL, 0.4, 0.008)
			for x: float in [-0.32, 0.32]:
				k.box(Vector3(x, 0.08, 0), Vector3(0.03, 0.17, 0.09), steel)
		"spring1", "spring2":
			for x: float in [-0.42, 0.42]:
				var line := PackedVector3Array()
				var thick := PackedFloat32Array()
				for n in 41:
					var a := n / 40.0 * TAU * 4.0
					line.append(Vector3(x + cos(a) * 0.085, -0.12 + n / 40.0 * 0.26, sin(a) * 0.085))
					thick.append(0.014 if id == "spring1" else 0.019)
				k.use(Kit.PAINT, 0.2, 0.0).tube(line, thick, Color(0.90, 0.62, 0.08) if id == "spring1" else Color(0.80, 0.14, 0.10), 8)
				k.use(Kit.METAL, 0.4, 0.008)
				for y: float in [-0.14, 0.16]:
					k.cyl(Vector3(x, y, 0), 0.11, 0.11, 0.025, 14, steel)
			k.rod(Vector3(-0.42, 0.17, 0), Vector3(0.42, 0.17, 0), 0.025, steel, 8)
		"wings":
			for sgn: float in [-1.0, 1.0]:
				_wing(k, Transform3D(Basis(Vector3.BACK, sgn * 0.10), Vector3(sgn * 0.12, 0, 0)), sgn)
			k.use(Kit.METAL, 0.4, 0.01).box(Vector3.ZERO, Vector3(0.34, 0.16, 0.9), steel)
		"wing_l", "wing_r":
			_wing(k, Transform3D.IDENTITY, -1.0 if id == "wing_l" else 1.0)
		"sway1", "sway2":
			# Gebogener Stab quer unter dem Heck mit Koppelstangen, an Stufe II rot und dicker
			var thick := 0.022 if id == "sway1" else 0.032
			var paint := Color(0.78, 0.60, 0.12) if id == "sway1" else Color(0.72, 0.10, 0.07)
			k.use(Kit.PAINT, 0.15, 0.004).tube(PackedVector3Array([Vector3(-0.48, 0.02, -0.22), Vector3(-0.44, 0, -0.04), Vector3(-0.34, 0, 0), Vector3(0.34, 0, 0), Vector3(0.44, 0, -0.04), Vector3(0.48, 0.02, -0.22)]), PackedFloat32Array([thick, thick, thick, thick, thick, thick]), paint, 12)
			for x: float in [-1.0, 1.0]:
				k.use(Kit.METAL, 0.3, 0.006).box(Vector3(x * 0.24, 0.02, 0), Vector3(0.07, 0.08, 0.09), steel)
				k.rod(Vector3(x * 0.48, 0.02, -0.22), Vector3(x * 0.48, 0.20, -0.22), 0.014, bright, 8)
		"brake1", "brake2":
			# Zwei gelochte Scheiben mit Zange an einer Achse
			var big := 0.15 if id == "brake1" else 0.185
			for x: float in [-0.46, 0.46]:
				k.use(Kit.METAL, 0.15, 0.004).cyl(Vector3(x, 0, 0), big, big, 0.03, 28, bright, Vector3(0, 0, PI / 2))
				k.cyl(Vector3(x, 0, 0), big * 0.48, big * 0.48, 0.07, 18, steel, Vector3(0, 0, PI / 2))
				for n in 12:
					var a := TAU * n / 12.0
					k.cyl(Vector3(x, sin(a) * big * 0.76, cos(a) * big * 0.76), 0.011, 0.011, 0.034, 8, Cars.DARK, Vector3(0, 0, PI / 2))
				k.use(Kit.PAINT, 0.15, 0.01).box(Vector3(x, big * 0.62, -big * 0.62), Vector3(0.09, 0.09, 0.15), Color(0.20, 0.21, 0.23) if id == "brake1" else Color(0.72, 0.10, 0.07), Vector3(PI / 4, 0, 0))
			k.use(Kit.METAL, 0.4, 0.008).rod(Vector3(-0.46, 0, 0), Vector3(0.46, 0, 0), 0.028, steel, 10)
		"lift":
			for x: float in [-0.3, 0.3]:
				k.use(Kit.METAL, 0.3, 0.008).cyl(Vector3(x, -0.12, 0), 0.055, 0.055, 0.28, 14, Color(0.72, 0.50, 0.08))
				k.use(Kit.CHROME, 0.1, 0.004).cyl(Vector3(x, 0.12, 0), 0.025, 0.025, 0.26, 12, bright)
				k.use(Kit.METAL, 0.3, 0.008)
				for y: float in [-0.28, 0.27]:
					k.cyl(Vector3(x, y, 0), 0.045, 0.045, 0.05, 12, steel, Vector3(PI / 2, 0, 0))
			k.box(Vector3(0, -0.28, 0), Vector3(0.7, 0.05, 0.07), steel)
		"lamps":
			for x: float in [-0.3, 0.3]:
				k.cyl(Vector3(x, 0.16, 0), 0.14, 0.11, 0.16, 8, Cars.DARK, Vector3(PI / 2, 0, 0))
				k.cyl(Vector3(x, 0.16, -0.085), 0.1, 0.1, 0.02, 8, Color(0.8, 0.6, 0.2), Vector3(PI / 2, 0, 0))
				k.cyl(Vector3(x, 0.16, -0.1), 0.075, 0.075, 0.02, 8, Color(1, 1, 0.95), Vector3(PI / 2, 0, 0))
				k.box(Vector3(x, 0.02, 0), Vector3(0.12, 0.06, 0.1), steel)
		"nitro":
			k.cyl(Vector3(0, 0, 0), 0.25, 0.25, 0.4, 8, Color(0.16, 0.2, 0.34), Vector3(PI / 2, 0, 0))
			k.cyl(Vector3(0, 0, 0.3), 0.2, 0.25, 0.25, 8, Cars.DARK, Vector3(-PI / 2, 0, 0))
			k.cyl(Vector3(0, 0, 0.46), 0.24, 0.17, 0.12, 8, bright, Vector3(-PI / 2, 0, 0))
			k.cyl(Vector3(0, 0, 0.5), 0.13, 0.13, 0.06, 8, Color(0.05, 0.05, 0.08), Vector3(PI / 2, 0, 0))
			for y: float in [-0.06, 0.1]:
				k.rod(Vector3(-0.22, y, 0), Vector3(-0.5, y - 0.02, -0.15), 0.03, Color(0.85, 0.12, 0.12))
				k.rod(Vector3(-0.5, y - 0.02, -0.15), Vector3(-0.78, y - 0.2, -0.45), 0.03, Color(0.85, 0.12, 0.12))
		"fresh":
			return _wheel("stock")
		"teal", "cherry", "night", "mustard", "blossom":
			k.cyl(Vector3(0, 0.15, 0), 0.15, 0.15, 0.30, 24, bright)
			k.use(Kit.PAINT, 0.1, 0.0).cyl(Vector3(0, 0.15, 0), 0.153, 0.153, 0.18, 24, PAINTS[id])
			k.cyl(Vector3(0, 0.302, 0), 0.135, 0.135, 0.012, 24, PAINTS[id])
			k.cyl(Vector3(0.10, 0.20, -0.14), 0.02, 0.02, 0.16, 10, PAINTS[id])
		"dice":
			k.use(Kit.FELT, 0.2, 0.0)
			for x: float in [-1.0, 1.0]:
				var low := -0.15 - 0.02 * x
				var at := Vector3(x * 0.032, low, 0.008 * x)
				k.rod(Vector3(0, 0, 0), at + Vector3(0, 0.03, 0), 0.0018, Color(0.80, 0.78, 0.72), 5)
				k.box(at, Vector3.ONE * 0.050, Color(0.72, 0.12, 0.10), Vector3(0, 0.4 * x, 0))
				var b := Basis(Vector3.UP, 0.4 * x)
				for d: Array in [[Vector3(0, 0, 1), 5], [Vector3(0, 0, -1), 2], [Vector3(1, 0, 0), 3], [Vector3(-1, 0, 0), 4]]:
					var out: Vector3 = d[0]
					var right := Vector3.UP.cross(out)
					for p: Vector2 in [[], [], [Vector2(-1, -1), Vector2(1, 1)], [Vector2(-1, -1), Vector2(0, 0), Vector2(1, 1)], [Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1)], [Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(0, 0)]][d[1]]:
						k.blob(at + b * (out * 0.025 + (right * p.x + Vector3.UP * p.y) * 0.013), Vector3.ONE * 0.0048, Color(0.93, 0.91, 0.85), 1, 8, 6, 0.0)
		"dachs":
			_dachs(k)
			_dachs_head(k, Vector3(0, 0.074, -0.052))
		"dachs_body":
			_dachs(k)
		"dachs_head":
			_dachs_head(k, Vector3.ZERO)
		"chain":
			# Einmal um die Frontscheibe, mit durchhängenden Bögen
			var pts := PackedVector3Array()
			for n in 25:
				var u := n / 24.0
				pts.append(Vector3(lerpf(-0.56, 0.56, u), -0.030 * absf(sin(u * PI * 6.0)), 0.0))
			for n in 24:
				k.use(Kit.RUBBER, 0.0, 0.0).rod(pts[n], pts[n + 1], 0.0022, Color(0.10, 0.16, 0.10), 5)
			for n in range(1, 25, 2):
				k.use(Kit.PAINT, 0.0, 0.0).cyl(pts[n] - Vector3(0, 0.006, 0), 0.0042, 0.0042, 0.010, 8, Color(0.12, 0.20, 0.12))
		_:
			return _wheel(id)
	return k.mesh()


## Wackeldackel, 16 cm lang, schaut nach -z. Der Kopf sitzt lose auf dem Hals.
static func _dachs(k: Kit) -> void:
	var fur := Color(0.40, 0.21, 0.10)
	k.use(Kit.PAINT, 0.15, 0.0)
	k.tube(PackedVector3Array([Vector3(0, 0.038, 0.062), Vector3(0, 0.042, 0.0), Vector3(0, 0.045, -0.038), Vector3(0, 0.066, -0.052)]), PackedFloat32Array([0.019, 0.023, 0.022, 0.014]), fur, 14)
	k.tube(PackedVector3Array([Vector3(0, 0.044, 0.070), Vector3(0, 0.058, 0.090), Vector3(0, 0.080, 0.098)]), PackedFloat32Array([0.007, 0.005, 0.002]), fur, 8)
	for x: float in [-1.0, 1.0]:
		for z: float in [-0.036, 0.050]:
			k.tube(PackedVector3Array([Vector3(x * 0.014, 0.032, z), Vector3(x * 0.016, 0.006, z - 0.004)]), PackedFloat32Array([0.009, 0.008]), fur.darkened(0.15), 8)


static func _dachs_head(k: Kit, at: Vector3) -> void:
	var fur := Color(0.44, 0.24, 0.12)
	k.use(Kit.PAINT, 0.15, 0.0)
	k.blob(at + Vector3(0, 0.012, -0.004), Vector3(0.020, 0.019, 0.023), fur, 2, 16, 10, 0.0)
	k.tube(PackedVector3Array([at + Vector3(0, 0.010, -0.018), at + Vector3(0, 0.004, -0.050)]), PackedFloat32Array([0.013, 0.008]), fur, 12)
	k.blob(at + Vector3(0, 0.007, -0.052), Vector3(0.006, 0.005, 0.005), Color(0.05, 0.04, 0.04), 1, 10, 7, 0.0)
	for x: float in [-1.0, 1.0]:
		k.blob(at + Vector3(x * 0.020, 0.006, 0.002), Vector3(0.005, 0.019, 0.012), fur.darkened(0.35), 1, 10, 8, 0.0)
		k.blob(at + Vector3(x * 0.011, 0.018, -0.020), Vector3.ONE * 0.0034, Color(0.04, 0.03, 0.03), 1, 8, 6, 0.0)
