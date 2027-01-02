extends RefCounted
## Sprünge zu bestimmten Orten für Testbilder.


static func to(g: Node, s: float, lat: float) -> void:
	g.s = s
	for i in 6:
		g.track.update(g.s, true)
	g.pos = g.track.at(g.s, lat)
	g.lat = lat
	g.head = g.track.heading(g.s)
	g.vel = Vector3.ZERO


static func biome(g: Node, b: int) -> void:
	for i in 400:
		to(g, g.s + 60.0, 6.2)
		if g.track.biome_at(g.s) == b and g.track.biome_at(g.s - 100.0) == b and not g.track.alt:
			return


static func station(g: Node, local: Vector3) -> void:
	var i: int = g.track.stations[0]["i"]
	to(g, i * Track.STEP, 6.2)
	g.pos = Transform3D(Basis(Vector3.UP, g.track.main.head[i]), g.track.main.pos[i]) * local


static func fork(g: Node) -> void:
	for i in 100:
		if g.track.alt:
			break
		to(g, g.s + 40.0, 6.2)
	to(g, g.track.fork_at * Track.STEP - 5.0, 2.1)


## Bis zur nächsten Stelle vorspulen, an der die Reihe des Wegs (roof, lake ...) nicht null ist.
static func feature(g: Node, key: String, ahead := 0) -> void:
	for n in 1500:
		var from: int = g.track.index(g.s) + 1
		var list: Variant = g.track.main.get(key)
		for i in range(from, from + 90):
			if absf(list[i]) >= 1.0:
				to(g, (i + ahead) * Track.STEP, 6.2)
				return
		to(g, g.s + 300.0, 6.2)


static func bay(g: Node, kind := "slots") -> void:
	for n in 300:
		for b in g.track.bays:
			if b["i"] * Track.STEP > g.s and b["kind"] == kind:
				to(g, b["i"] * Track.STEP + 0.3, Track.BAY_CAR)
				return
		to(g, g.s + 300.0, 6.2)


## Steilste Stelle der nächsten Kilometer.
static func steep(g: Node) -> void:
	for n in 60:
		var from: int = g.track.index(g.s) + 5
		for i in range(from, from + 80):
			if absf(g.track.slope(i * Track.STEP)) > 0.12:
				to(g, (i - 14) * Track.STEP, 6.2)
				return
		to(g, g.s + 280.0, 6.2)


## Ein Stück in den nächsten Tunnel hinein.
static func tunnel(g: Node, deep := 12) -> void:
	for n in 400:
		var here: int = g.track.index(g.s)
		for i in range(here + 5, mini(here + 100, g.track.main.pos.size() - 20)):
			if g.track.main.roof[i] and not g.track.main.roof[i - 1]:
				to(g, (i + deep) * Track.STEP, 2.0)
				return
		to(g, g.s + 100.0, 2.0)


## Zum Vergleich: Röhre wirft selbst Schatten wie früher.
static func old_shadow(g: Node) -> void:
	for n: Node in g.track.find_children("Shell*", "MeshInstance3D", true, false):
		var tube := n.get_parent().get_child(n.get_index() - 1) as MeshInstance3D
		tube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		n.visible = false


## Vor die nächste lange Kiesstrecke.
static func spill(g: Node, back := 5.0) -> void:
	for n in 300:
		for h: Dictionary in g.track.hazards:
			if h.get("deep", -1.0) == 0.0 and h["s"] > g.s + 20.0:
				to(g, h["s"] - back, h["lat"])
				return
		to(g, g.s + 60.0, 6.2)


## Nächste Gabelung, kurz davor.
static func next_fork(g: Node, back := 12) -> void:
	var last: int = g.track.fork_at
	for i in 200:
		to(g, g.s + 40.0, 6.2)
		if g.track.alt and g.track.fork_at != last:
			break
	to(g, (g.track.fork_at + back) * Track.STEP, 2.1)
	print("GABEL ", g.track._state["style"], " ", g.track._alt_state["style"], " ", g.track._state["biome"], g.track._alt_state["biome"], " blick ", g.track._fork_look)


## Auf den nächsten Naturweg.
static func trail(g: Node, ahead := 30) -> void:
	for n in 200:
		next_fork(g, 2)
		var t: Track = g.track
		for own: bool in [true, false]:
			if (t._state if own else t._alt_state)["style"] == "offroad":
				if not own:
					t.swaps.append(t.main.pos.size())
					t.swap()
				to(g, (t.fork_at + ahead) * Track.STEP, 2.1)
				return


## Auf die nächste Gleisstrecke, n Punkte hinter ihrem Anfang.
static func rails(g: Node, n: int, lat := 0.0) -> void:
	var t: Track = g.track
	for k in 400:
		if t.main.rail > t.index(g.s) - 300 and t.main.rail >= 0:
			break
		if t.alt and t.alt.rail >= 0:
			t.swaps.append(t.main.pos.size())
			t.swap()
			break
		to(g, g.s + 40.0, 6.2)
	while t.main.pos.size() < t.main.rail + n + 60:
		t._grow()
	to(g, (t.main.rail + n) * Track.STEP, lat)


## Vor den nächsten Krähenschwarm oder Baum.
static func event(g: Node, key: String, back: float) -> void:
	for n in 100:
		for f: Dictionary in g.track.get(key):
			if f["i"] * Track.STEP > g.s + back:
				to(g, f["i"] * Track.STEP - back, 4.0)
				return
		to(g, g.s + 300.0, 6.2)


## Neben den Laster an der nächsten Tankstelle.
static func truck(g: Node) -> void:
	var i: int = g.track.stations[-1]["i"]
	g.job = ["parcel", 0, 0, i]
	var p: Vector2 = g.track.project(g.track.place_frame(-i) * Vector3(-1.75, 0, 0.4), i * Track.STEP - Station.TRUCK.z)
	to(g, p.x, p.y)
	g.jobs.put("parcel", -i, Vector3(-0.10, 1.19, 0.4))


## Zum nächsten Eintrag einer Streckenliste (works, cams, deer, falls), dist Meter davor. kind filtert Stürze.
static func next(g: Node, key: String, dist: float, lat := 5.0, kind := "") -> void:
	for n in 2500:
		for f in g.track.get(key):
			if f["i"] * Track.STEP > g.s + dist and not g.track.on_rails(f["i"] * Track.STEP - dist, f["i"] * Track.STEP + 150.0) and (kind == "" or f.get("kind", "") == kind) and not f.get("bare", false):
				to(g, f["i"] * Track.STEP - dist, lat)
				return
		to(g, g.s + 100.0, lat)
	print("NICHT GEFUNDEN ", key, kind)


## Hinter die Gleisstrecke, falls eine im Weg ist.
static func off_rails(g: Node, ahead := 400.0, lat := 4.0) -> void:
	while g.track.on_rails(g.s - 20.0, g.s + ahead):
		to(g, g.s + 100.0, lat)


## Auf ein gerades Stück Straße, auf dem niemand wegen einer Kurve bremst.
static func straight(g: Node, lat := 4.0) -> void:
	for n in 300:
		to(g, g.s + 60.0, lat)
		var bent := g.track.on_rails(g.s - 100.0, g.s + 300.0) as bool
		for i in range(g.track.index(g.s - 90.0), g.track.index(g.s + 170.0)):
			bent = bent or absf(g.track.main.curve[i]) > 0.009 or g.track.main.slim[i] > 0.0
		if not bent:
			return
	print("KEINE GERADE")


## Das nächste Ereignis vor dem Auto von Hand auslösen.
static func poke(g: Node, key: String, t := 0.001) -> void:
	for f in g.track.get(key):
		if f["i"] * Track.STEP > g.s:
			f["t"] = t
			return


## Auf die nächste Flugstrecke, n Punkte hinter ihrer Gabelung. Baut dafür Flügel ein.
static func sky(g: Node, n: int) -> void:
	var t: Track = g.track
	g.setup["wings"] = "wings"
	g._open_sky()
	for k in 600:
		if t.main.sky and t.main.rail > t.index(g.s) - 300:
			break
		if t.alt and t.alt.sky:
			t.swaps.append(t.main.pos.size())
			t.swap()
			break
		to(g, g.s + 40.0, 6.2)
	while t.main.pos.size() < t.main.rail + n + 60:
		t._grow()
	to(g, (t.main.rail + n) * Track.STEP, 0.0)


## Zum nächsten offenen Gebiet mit dieser Aufgabe, auf die Straße davor.
## giver: gleich neben die Person, die Hilfe braucht
static func wild(g: Node, task := "", ahead := 20.0, lat := 4.0, giver := false) -> void:
	for n in 3000:
		for f in g.track.perils:
			if f["kind"] == "open" and f["i"] * Track.STEP > g.s + 40.0 and f["i"] < g.track.main.pos.size() and (task == "" or f["task"] == task):
				if giver:
					var who: Vector2 = Wild.plan(f, g.track.main.biome[f["i"]])["giver"]
					to(g, f["i"] * Track.STEP + who.x, who.y - 7.0 * signf(who.y))
					return
				to(g, f["i"] * Track.STEP + ahead, lat)
				return
		to(g, g.s + 100.0, lat)
	print("KEIN GEBIET ", task)


## Zur nächsten besonderen Strecke dieser Art, ahead Meter hinter ihren Anfang. Notfalls wird sie herbeigewünscht.
static func place(g: Node, task: String, ahead := 10.0, lat := 4.0) -> bool:
	for n in 1500:
		for f in g.track.perils:
			if f["kind"] == "place" and f["task"] == task and f["i"] * Track.STEP > g.s + 30.0 and f["i"] + f["len"] + 12 < g.track.main.pos.size():
				to(g, f["i"] * Track.STEP + ahead, lat)
				return true
		g.track._state["place"] = task
		if g.track._alt_state:
			g.track._alt_state["place"] = task
		to(g, g.s + 60.0, lat)
	print("KEINE STRECKE ", task)
	return false


## Auf den Platz des nächsten Aussichtspunkts.
static func view(g: Node, lat := 40.0) -> bool:
	for n in 3000:
		for f in g.track.perils:
			if f["kind"] == "view" and f["i"] * Track.STEP > g.s + 40.0 and f["i"] + f["len"] + 4 < g.track.main.pos.size():
				to(g, f["i"] * Track.STEP + Lookout.MID + 9.0, lat)
				return true
		to(g, g.s + 100.0, 4.0)
	print("KEINE AUSSICHT")
	return false
