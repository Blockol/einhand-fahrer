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
	"airhorn": {"slot": "horn", "view": 1, "cat": "Dach", "name": "Zughupe", "price": 4, "text": "So laut, dass auch Betrunkene und Geisterfahrer wieder in ihre Spur finden.", "stats": [["Reichweite", "doppelt"], ["Gegenverkehr", "weicht aus"]]},
	"tank": {"slot": "tank", "view": 2, "cat": "Heck", "name": "Zusatztank", "price": 7, "text": "Ein zweites Fass am Heck. Der Tank hält deutlich länger.", "stats": [["Verbrauch", "-35%"]]},
	"skid": {"slot": "skid", "view": 1, "cat": "Unterboden", "name": "Unterfahrschutz", "price": 4, "text": "Eine Stahlplatte vor den Achsen. Kies kann den Rädern nichts mehr anhaben.", "stats": [["Radschäden durch Kies", "keine"]]},
	"lamps": {"slot": "lamps", "view": 1, "cat": "Dach", "name": "Scheinwerfer", "price": 5, "text": "Zwei Strahler auf dem Dach für Nacht und Nebel.", "stats": [["Sicht im Dunkeln", "weiter"], ["Sicht im Nebel", "etwas besser"]]},
	"stock": {"slot": "wheels", "view": 1, "cat": "Räder", "name": "Serienräder", "price": 0, "text": "Können alles ein bisschen.", "stats": [], "acc": 1.0, "top": 1.0, "fuel": 1.0},
	"offroad": {"slot": "wheels", "view": 1, "cat": "Räder", "name": "Offroad-Räder", "price": 4, "text": "Graben sich durch Schlamm und Geröll. Auf Asphalt etwas langsamer.", "stats": [["Schlamm und Geröll", "kein Problem"], ["Nassgriff", "+40%"], ["Höchstgeschwindigkeit", "-5%"], ["Verbrauch", "+12%"]], "acc": 1.0, "top": 0.95, "fuel": 1.12},
	"spikes": {"slot": "wheels", "view": 1, "cat": "Räder", "name": "Stachelräder", "price": 5, "text": "Stahlspitzen, die sich ins Eis beißen. Rollen aber schwer.", "stats": [["Eis und Schnee", "viel Griff"], ["Verbrauch", "+35%"]], "acc": 1.0, "top": 1.0, "fuel": 1.35},
	"slicks": {"slot": "wheels", "view": 1, "cat": "Räder", "name": "Renn-Slicks", "price": 6, "text": "Kleben auf trockener Straße. Bei Nässe oder Eis hoffnungslos.", "stats": [["Trockengriff", "+25%"], ["Beschleunigung", "+10%"], ["Regen, Eis, Schlamm", "schlecht"]], "acc": 1.1, "top": 1.0, "fuel": 1.0},
	"nitro": {"slot": "nitro", "view": 2, "cat": "Heck", "name": "Nitro-Rakete", "price": 10, "unlock": 8, "text": "Eine Rakete am Heck. Roten Knopf unter der Frontscheibe halten.", "stats": [["Schub", "3 s"], ["Lädt in", "60 s"]]},
}
const TICKET_PRICE := 5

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
	return {"car": "wagon", "engine": "i4", "wheels": "stock", "wipers": "", "plow": "", "lamps": "", "nitro": "", "horn": "", "tank": "", "skid": ""}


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
		_:
			return _wheel(id)
	return k.mesh()
