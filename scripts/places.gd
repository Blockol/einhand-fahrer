class_name Places
extends RefCounted
## Besondere Strecken: Passstraße, Staumauer, zugefrorener See, Flussbett, Küstendamm, Bergwerk, Dorf und Hängebrücke.
## Alles folgt aus der Strecke und ihrem Zufall, deshalb muss im Mehrspieler nichts übertragen werden.
## Ein Abschnitt ist ein Eintrag in track.perils mit kind "place" und der Kennung in task.

enum { NONE, PASS, DAM, ICE, BED, COAST, MINE, TOWN, HANG }
const CODE := {"pass": PASS, "dam": DAM, "ice": ICE, "bed": BED, "coast": COAST, "mine": MINE, "town": TOWN, "hang": HANG}
## Länge in Wegpunkten (je 4 m).
const LONG := {"pass": 84, "dam": 50, "ice": 60, "bed": 46, "coast": 70, "mine": 56, "town": 48, "hang": 30}
const LEAD := 18
## Wo es was gibt, je Gebiet: Wüste, Canyon, Schnee, Wald, Sakura.
const WHERE := [["bed", "coast", "mine", "town"], ["pass", "dam", "bed", "mine", "hang"], ["pass", "dam", "ice", "mine", "town"], ["pass", "dam", "bed", "coast", "town", "hang"], ["coast", "town", "hang"]]
const SIGNS := {"pass": "PASSSTRASSE", "dam": "STAUMAUER", "ice": "EISSEE", "bed": "FLUSSBETT", "coast": "KÜSTENDAMM", "mine": "BERGWERK", "town": "DORF", "hang": "HÄNGEBRÜCKE"}
const TELL := {"pass": ["Passstraße", "Enge Kehren bis ganz nach oben"], "dam": ["Staumauer", "Links und rechts geht es weit hinunter"], "ice": ["Zugefrorener See", "Die weiße Spur ist geräumt, daneben ist blankes Eis"],
	"bed": ["Hier fließt der Fluss auf der Straße", "Nicht zu schnell, sonst schwimmt das Auto auf"], "coast": ["Küstendamm", "Wasser auf beiden Seiten. Achte auf die Wellen"], "mine": ["Altes Bergwerk", "Es ist eng und dunkel"],
	"town": ["Ein Dorf", "Hier wohnen Leute, fahr gemütlich"], "hang": ["Hängebrücke", "Sie schwankt. Je schneller du fährst, desto mehr"]}
const RIM := {"dam": "die Mauerbrüstung", "coast": "die Felsblöcke", "mine": "die Stollenwand", "town": "die Gartenmauer", "hang": "das Brückenseil"}
const SLIM := {"pass": 6.4, "dam": 6.2, "mine": 6.6, "hang": 5.3}
const TOWNS := [["STAUBINGEN", "DÜNENHAUSEN", "SANDORF"], ["FELSBACH"], ["FROSTHEIM", "OBERSCHNEE", "WINTERLACH"], ["MOOSBACH", "TANNRODE", "UNTERHOLZ"], ["KIRSCHAU", "BLÜTENTAL", "ROSENFELD"]]
const ICE_WIDE := 46.0
const LANE := 4.9
const STONE := Color(0.47, 0.45, 0.41)
const CEMENT := Color(0.56, 0.55, 0.52)
const WOOD := Color(0.30, 0.22, 0.15)


## Formt die Strecke, während sie wächst.
static func form(p: Track.Path, f: Dictionary, i: int) -> void:
	var id: String = f["task"]
	var d: int = i - f["i"]
	var n: int = f["len"]
	if d < -8 or d > n + 8:
		return
	var code: int = CODE[id]
	var inside := d >= 0 and d < n
	# 0 außerhalb, 1 im Abschnitt, dazwischen ein paar Wegpunkte Übergang
	var ease_in := smoothstep(0.0, 1.0, clampf(minf(d + 4.0, n + 3.0 - d) / 4.0, 0.0, 1.0))
	p.gap[i] = 0
	if SLIM.has(id):
		var narrow := smoothstep(0.0, 1.0, clampf(minf(d + 7.0, n + 6.0 - d) / 6.0, 0.0, 1.0))
		if narrow > 0.0:
			p.slim[i] = lerpf(Track.EDGE, SLIM[id], narrow)
	match id:
		"pass":
			if inside:
				p.place[i] = code
				var goal := Vector2(42.0, -38.0) if f["side"] < 0.0 else Vector2(-38.0, 42.0)
				p.hills[i] = p.hills[i - 1].lerp(goal, 0.14)
		"ice":
			if inside:
				p.place[i] = code
				p.blend[i] = 1.0
				p.wide[i] = ICE_WIDE
				p.mark[i] = 1
		"mine":
			if inside:
				p.place[i] = code
				p.roof[i] = 1
		"bed":
			if ease_in > 0.0:
				p.place[i] = code
				p.blend[i] = ease_in
				p.dirt[i] = ease_in
		"hang":
			if inside:
				p.place[i] = code
				p.mark[i] = 2
				# Die Brücke hängt in der Mitte durch.
				p.pos[i].y -= 2.6 * sin(PI * clampf(d / float(n - 1), 0.0, 1.0))
			if d > 0 and d < n - 1:
				p.cut[i] = 0.6 if d in [1, n - 2] else 1.0
				p.deep[i] = -46.0
		_:
			if ease_in > 0.0:
				if id != "town" and p.place[i - 1] != code:
					p.level[i] = p.pos[i].y - (3.4 if id == "dam" else 2.0)
				elif id != "town":
					p.level[i] = p.level[i - 1]
				p.place[i] = code
				p.blend[i] = ease_in * f["side"]
				if inside:
					p.mark[i] = 1


## Liegt hier auf dieser Seite Wasser?
static func wet(p: Track.Path, i: int, sgn: float) -> bool:
	return p.place[i] == COAST or p.place[i] == DAM and p.blend[i] * sgn > 0.0


## Höhe des Geländes über der Straße. natural ist die Höhe, die es ohne die besondere Strecke hätte.
static func ground(p: Track.Path, i: int, sgn: float, dist: float, natural: float, n: float) -> float:
	var want := natural
	match p.place[i]:
		DAM:
			if p.blend[i] * sgn > 0.0:
				want = -8.0 + smoothstep(85.0, 150.0, dist) * (26.0 + n * 14.0)
			else:
				want = -47.0 + smoothstep(30.0, 150.0, dist) * (30.0 + n * 16.0) + n * 3.0
		COAST:
			want = -0.15 - 5.0 * smoothstep(1.5, 9.0, dist) + smoothstep(95.0, 150.0, dist) * (3.0 + n * 9.0)
		ICE:
			want = -0.3 + smoothstep(ICE_WIDE - 9.0, ICE_WIDE + 26.0, dist) * (15.0 + n * 9.0)
		BED:
			want = -0.15 + smoothstep(2.0, 30.0, dist) * (4.0 + n * 9.0)
		TOWN:
			want = -0.08 + smoothstep(30.0, 90.0, dist) * (4.0 + n * 14.0)
		_:
			return natural
	return lerpf(natural, want, absf(p.blend[i]))


## Wassertiefe im Flussbett, 0 bis 1 wie beim Bach. Hängt nur vom Ort ab.
static func depth(t: Track, s: float) -> float:
	var i := t.index(s)
	if t.main.place[i] != BED:
		return 0.0
	var f := s / Track.STEP - i
	var b := lerpf(t.main.blend[i], t.main.blend[mini(i + 1, t.main.blend.size() - 1)], clampf(f, 0.0, 1.0))
	return smoothstep(0.5, 1.0, b) * (0.42 + 0.08 * sin(s * 0.055))


## Untergrund auf dem See, sonst leer.
static func surface(t: Track, s: float, lat: float) -> String:
	if t.main.place[t.index(s)] != ICE:
		return ""
	return "snow" if absf(lat) < LANE else "ice"


## Die Hängebrücke schiebt das Auto hin und her. Hängt nur von Ort und Tempo ab, damit es bei allen gleich ist.
static func push(t: Track, s: float, v: float) -> float:
	if t.main.place[t.index(s)] != HANG:
		return 0.0
	return sin(s * 0.11) * clampf((v - 5.0) * 0.11, 0.0, 1.9)


static func here(t: Track, s: float) -> Dictionary:
	return t.peril("place", s, 0.0, 0.0)


# --- Aufbau der sichtbaren Teile, ein Streckenstück nach dem anderen ---

static func build(root: Node3D, t: Track, f: Dictionary, i0: int, origin: Vector3) -> void:
	var p := t.main
	var k := Kit.new()
	var glow := Kit.new()
	# Im Dorf und im Bergwerk wirft eine etwas kleinere Hülle den Schatten. Große glatte Wände bekämen sonst bei flachem Licht helle Streifen von ihrem eigenen.
	var shade := Kit.new()
	var from := maxi(i0, f["i"] - 1)
	var to := mini(i0 + Track.ROWS, f["i"] + f["len"] + 1)
	for i in range(from, to):
		var d: int = i - f["i"]
		var a := p.pos[i] - origin
		var b := p.pos[i + 1] - origin
		var ra := Track.side(p.head[i])
		var rb := Track.side(p.head[i + 1])
		match f["task"]:
			"pass":
				_pass(root, k, p, f, i, d, a, ra)
			"dam":
				_dam(k, glow, p, f, i, d, a, b, ra, rb)
			"ice":
				if d >= 0 and d < f["len"]:
					_ice(k, p, f, i, d, a, b, ra, rb)
			"coast":
				_coast(k, glow, p, f, i, d, a, b, ra, rb)
			"mine":
				if d >= 0 and d < f["len"]:
					_mine(k, glow, shade, p, f, i, d, a, b, ra, rb)
			"town":
				_town(root, k, glow, shade, p, f, i, d, a, b, ra, rb)
			"hang":
				if d >= 0 and d < f["len"]:
					_hang(k, glow, p, f, i, d, a, b, ra, rb)
	if f["task"] == "hang" and to > f["i"] + f["len"] / 2 and from <= f["i"] + f["len"] / 2:
		_river(root, p, f["i"] + f["len"] / 2, origin)
	if f["task"] == "bed":
		_stream(root, p, maxi(i0, f["i"] - 4), mini(i0 + Track.ROWS, f["i"] + f["len"] + 3), origin)
	if not k.verts.is_empty():
		var made := k.node(root)
		if not shade.verts.is_empty():
			made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			shade.node(root).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	if not glow.verts.is_empty():
		glow.node(root, Vector3.ZERO, Kit.glow())


static func _luck(f: Dictionary, i: int, more := 0) -> int:
	return absi(hash([f["seed"], i - f["i"], more])) % 1000


static func _board(root: Node3D, k: Kit, at: Vector3, head: float, text: String, col: Color, ink: Color, size: Vector2) -> void:
	var b := Basis(Vector3.UP, head)
	k.use(Kit.METAL, 0.4, 0.0)
	for x: float in [-size.x * 0.36, size.x * 0.36]:
		k.rod(at + b * Vector3(x, -0.4, -0.05), at + b * Vector3(x, 2.1 + size.y, -0.05), 0.05, Color(0.42, 0.43, 0.43), 6)
	k.use(Kit.PAINT, 0.3, 0.01).box(at + Vector3.UP * (2.0 + size.y * 0.5), Vector3(size.x, size.y, 0.06), col, Vector3(0, head, 0))
	var l := Label3D.new()
	l.text = text
	l.font = UI.font()
	l.font_size = 90
	l.pixel_size = 0.0046
	l.outline_size = 0
	l.modulate = ink
	l.position = at + b * Vector3(0, 2.0 + size.y * 0.5, 0.05)
	l.rotation.y = head
	root.add_child(l)


## Passstraße: rot-weiße Schneestangen, zum Abgrund hin Steinpoller, oben das Schild mit der Höhe.
static func _pass(root: Node3D, k: Kit, p: Track.Path, f: Dictionary, i: int, d: int, a: Vector3, ra: Vector3) -> void:
	if d < 0 or d >= f["len"]:
		return
	var turn := Vector3(0, p.head[i], 0)
	var drop: float = f["side"]
	if i % 2 == 0:
		var foot := a - ra * drop * (p.slim[i] + 0.9)
		for q in 5:
			k.use(Kit.PAINT, 0.4, 0.0).rod(foot + Vector3.UP * (q * 0.55 - 0.3), foot + Vector3.UP * (q * 0.55 + 0.25), 0.045, Color(0.72, 0.10, 0.07) if q % 2 else Color(0.82, 0.81, 0.77), 6)
	var stone := a + ra * drop * (p.slim[i] + 0.75)
	k.use(Kit.PLASTER, 0.2, 0.05).box(stone + Vector3.UP * 0.1, Vector3(0.5, 1.1, 0.7), STONE.darkened((_luck(f, i) % 20) * 0.01), turn)
	k.use(Kit.PAINT, 0.5, 0.0).box(stone + Vector3.UP * 0.52, Vector3(0.52, 0.16, 0.72), Color(0.80, 0.79, 0.75), turn)
	if d == f["len"] - 6:
		_board(root, k, a + ra * (p.slim[i] + 2.1), p.head[i], "PASSHÖHE\n%d m" % (1400 + f["seed"]), Color(0.33, 0.21, 0.12), Color(0.95, 0.91, 0.80), Vector2(2.9, 1.25))


## Staumauer: auf der einen Seite dicht das Wasser, auf der anderen fällt die Mauer tief ins Tal.
static func _dam(k: Kit, glow: Kit, p: Track.Path, f: Dictionary, i: int, d: int, a: Vector3, b: Vector3, ra: Vector3, rb: Vector3) -> void:
	var lake: float = f["side"]
	var n: int = f["len"]
	if d >= n:
		return
	var ea := Track.EDGE if p.slim[i] == 0.0 else p.slim[i]
	var eb := Track.EDGE if p.slim[i + 1] == 0.0 else p.slim[i + 1]
	var head := atan2(-(b - a).x, -(b - a).z)
	var long := a.distance_to(b) + 0.03
	var tint := CEMENT.darkened((_luck(f, i) % 12) * 0.008)
	k.use(Kit.PLASTER, 0.15, 0.03)
	for sgn: float in [-1.0, 1.0]:
		var q := a + ra * sgn * (ea + 0.35)
		var w := b + rb * sgn * (eb + 0.35)
		var mid := (q + w) * 0.5
		# Brüstung mit Abdeckplatte
		k.box(mid + Vector3.UP * 0.3, Vector3(0.42, 1.3, long), tint, Vector3(0, head, 0))
		k.box(mid + Vector3.UP * 0.99, Vector3(0.62, 0.14, long), CEMENT.lightened(0.10), Vector3(0, head, 0))
		if sgn == lake:
			k.quad(q + Vector3.DOWN * 0.2, w + Vector3.DOWN * 0.2, w + rb * sgn * 5.5 + Vector3.DOWN * 8.5, q + ra * sgn * 5.5 + Vector3.DOWN * 8.5, tint.darkened(0.15), (q + w) * 0.5 - ra * sgn * 4.0 - Vector3.UP * 9.0)
			continue
		# Die Mauer wird nach unten breiter, in drei Absätzen.
		var old_q := q + Vector3.DOWN * 0.3
		var old_w := w + Vector3.DOWN * 0.3
		for step: Array in [[0.9, 13.0, 0.0], [3.4, 29.0, 0.05], [9.0, 50.0, 0.11]]:
			var new_q: Vector3 = a + ra * sgn * (ea + 0.35 + step[0]) + Vector3.DOWN * step[1]
			var new_w: Vector3 = b + rb * sgn * (eb + 0.35 + step[0]) + Vector3.DOWN * step[1]
			k.quad(old_q, old_w, new_w, new_q, tint.darkened(step[2]), (old_q + new_w) * 0.5 - ra * sgn * 12.0)
			k.box((new_q + new_w) * 0.5, Vector3(0.5, 0.4, long), tint.darkened(0.12), Vector3(0, head, 0))
			old_q = new_q
			old_w = new_w
		if d % 5 == 0:
			k.box(mid + ra * sgn * 0.9 + Vector3.DOWN * 8.0, Vector3(2.4, 15.0, 1.1), tint.darkened(0.06), Vector3(0, head, 0))
	# Laternen und in der Mitte zwei Schieberhäuser
	if d > 1 and d % 6 == 3:
		var foot := a + ra * lake * (ea + 0.35) + Vector3.UP * 1.0
		k.use(Kit.METAL, 0.4, 0.0).rod(foot, foot + Vector3.UP * 3.6, 0.07, Color(0.15, 0.17, 0.17), 8)
		k.rod(foot + Vector3.UP * 3.6, foot + Vector3.UP * 3.8 - ra * lake * 1.1, 0.05, Color(0.15, 0.17, 0.17), 6)
		glow.box(foot + Vector3.UP * 3.72 - ra * lake * 1.2, Vector3(0.6, 0.12, 0.26), Color(1.0, 0.82, 0.5), Vector3(0, head, 0))
	if d in [n / 2 - 7, n / 2 + 7]:
		var at: Vector3 = a + ra * lake * (ea + 3.4)
		var turn := Vector3(0, head, 0)
		k.use(Kit.PLASTER, 0.2, 0.05).box(at + Vector3.DOWN * 3.5, Vector3(5.2, 11.0, 6.0), CEMENT.darkened(0.08), turn)
		k.box(at + Vector3.UP * 3.9, Vector3(4.2, 4.0, 5.0), Color(0.58, 0.56, 0.51), turn)
		k.use(Kit.PAINT, 0.5, 0.04).box(at + Vector3.UP * 6.1, Vector3(5.0, 0.5, 5.8), Color(0.30, 0.13, 0.09), turn)
		for z: float in [-1.3, 1.3]:
			k.use(Kit.PAINT, 0.1, 0.0).box(at - ra * lake * 2.1 + Basis(Vector3.UP, head) * Vector3(0, 4.3, z), Vector3(0.1, 1.5, 1.0), Color(0.08, 0.11, 0.13), turn)


## Zugefrorener See: eine große Eisfläche, in der Mitte die geräumte Spur zwischen Birkenstangen.
static func _ice(k: Kit, p: Track.Path, f: Dictionary, i: int, d: int, a: Vector3, b: Vector3, ra: Vector3, rb: Vector3) -> void:
	var under := (a + b) * 0.5 + Vector3.DOWN * 9.0
	var out := ICE_WIDE + 12.0
	k.use(Kit.GLASS, 0.0, 0.0)
	var blue := Color(0.40, 0.50, 0.55)
	k.quad(a - ra * out, b - rb * out, b + rb * out, a + ra * out, blue, under)
	# Spur aus festgefahrenem Schnee, die Ränder fransen aus.
	k.use(Kit.RUBBER, 0.0, 0.0)
	var up := Vector3.UP * 0.015
	var l0 := LANE + 0.5 + (_luck(f, i) % 10) * 0.05
	var l1 := LANE + 0.5 + (_luck(f, i + 1) % 10) * 0.05
	var r0 := LANE + 0.5 + (_luck(f, i, 1) % 10) * 0.05
	var r1 := LANE + 0.5 + (_luck(f, i + 1, 1) % 10) * 0.05
	k.quad(a - ra * l0 + up, b - rb * l1 + up, b + rb * r1 + up, a + ra * r0 + up, Color(0.80, 0.85, 0.89), under)
	# Schneeflecken, Risse und aufgeschobene Schneewälle
	for q in 3:
		var luck := _luck(f, i, 10 + q)
		var sgn := 1.0 if luck % 2 else -1.0
		var spot := a + ra * sgn * (9.0 + luck % 36) + Vector3.UP * 0.012
		if q < 2:
			var r := 1.2 + (luck / 7) % 30 * 0.11
			for e in 20:
				var c := TAU * e / 20.0
				var c2 := TAU * (e + 1) / 20.0
				var w := r * (0.75 + 0.18 * sin(c * 2.0 + luck) + 0.12 * sin(c * 5.0 + luck * 0.7))
				var w2 := r * (0.75 + 0.18 * sin(c2 * 2.0 + luck) + 0.12 * sin(c2 * 5.0 + luck * 0.7))
				k.tri(spot, spot + Vector3(cos(c) * w * 1.6, 0, sin(c) * w), spot + Vector3(cos(c2) * w2 * 1.6, 0, sin(c2) * w2), Color(0.78, 0.84, 0.88), under)
		else:
			var at := spot + Vector3.UP * 0.004
			var way := luck * 0.37
			for e in 5:
				way += sin(luck + e * 1.9) * 0.7
				var next := at + Vector3(cos(way), 0, sin(way)) * (1.4 + e * 0.3)
				var side := Vector3(-sin(way), 0, cos(way)) * 0.035
				k.quad(at - side, next - side, next + side, at + side, Color(0.80, 0.90, 0.94), under)
				at = next
	for sgn: float in [-1.0, 1.0]:
		if d % 3 == 0:
			var foot := a + ra * sgn * (LANE + 1.6)
			k.use(Kit.WOOD, 0.4, 0.0).rod(foot, foot + Vector3(0.06 * sgn, 1.9, 0.04), 0.045, Color(0.74, 0.71, 0.64), 6)
			k.rod(foot + Vector3(0.05 * sgn, 1.3, 0.03), foot + Vector3(0.34 * sgn, 1.85, 0.12), 0.02, Color(0.22, 0.17, 0.13), 4)
			k.use(Kit.PAINT, 0.2, 0.0).box(foot + Vector3(0.05 * sgn, 1.62, 0.03), Vector3(0.14, 0.16, 0.14), Color(0.72, 0.10, 0.06))
	# Zwei kleine Anglerhütten weit draußen
	if d in [18, 40]:
		var sgn: float = f["side"] * (1.0 if d == 18 else -1.0)
		var at := a + ra * sgn * 31.0
		var turn := Vector3(0, p.head[i] + 0.5 * sgn, 0)
		var col := Color(0.48, 0.14, 0.10) if d == 18 else Color(0.16, 0.30, 0.38)
		k.use(Kit.WOOD, 0.5, 0.03).box(at + Vector3.UP * 1.15, Vector3(2.4, 2.1, 2.8), col, turn)
		for v: float in [-1.0, 1.0]:
			k.use(Kit.PLASTER, 0.0, 0.04).box(at + Basis(Vector3.UP, turn.y) * Vector3(0.72 * v, 2.5, 0), Vector3(1.8, 0.16, 3.3), Color(0.84, 0.88, 0.92), Vector3(0, turn.y, -0.6 * v))
		k.use(Kit.WOOD, 0.3, 0.0).box(at + Basis(Vector3.UP, turn.y) * Vector3(-1.22 * sgn, 0.95, 0), Vector3(0.06, 1.7, 0.9), WOOD, turn)


## Küstendamm: Felsblöcke links und rechts, darunter das Meer, unterwegs ein kleiner Leuchtturm.
static func _coast(k: Kit, glow: Kit, p: Track.Path, f: Dictionary, i: int, d: int, a: Vector3, b: Vector3, ra: Vector3, _rb: Vector3) -> void:
	if d < 0 or d >= f["len"]:
		return
	k.use(Kit.PLASTER, 0.2, 0.06)
	for sgn: float in [-1.0, 1.0]:
		for q in 5:
			var luck := _luck(f, i, q * 2 + int(sgn > 0.0))
			var low := q >= 2
			var at := a.lerp(b, (q % 3 + 0.3) / 3.0) + ra * sgn * (Track.EDGE + (4.0 + luck % 30 * 0.1 if low else 0.8 + luck % 10 * 0.05)) + Vector3.UP * (-1.7 if low else 0.15)
			var big := (1.5 if low else 0.9) * (0.8 + luck % 50 * 0.01)
			k.box(at, Vector3(big * 1.2, big, big * 1.35), STONE.darkened(luck % 16 * 0.012 + (0.14 if low else 0.0)), Vector3(sin(luck) * 0.3, luck * 0.1, cos(luck) * 0.3))
	if d == f["len"] / 2:
		var at: Vector3 = a + ra * f["side"] * -(Track.EDGE + 13.0) + Vector3.DOWN * 2.5
		k.use(Kit.PLASTER, 0.2, 0.05)
		for q in 9:
			var w := TAU * q / 9.0
			k.box(at + Vector3(cos(w) * 4.6, 0.6, sin(w) * 4.6), Vector3(3.4, 3.2, 3.0), STONE.darkened(q % 4 * 0.03), Vector3(q, w, q * 0.7))
		for q in 5:
			k.use(Kit.PAINT, 0.45, 0.0).cyl(at + Vector3.UP * (3.4 + q * 2.6), 2.1 - q * 0.2, 1.9 - q * 0.2, 2.62, 18, Color(0.62, 0.09, 0.07) if q % 2 else Color(0.84, 0.82, 0.76))
		k.use(Kit.METAL, 0.3, 0.0).cyl(at + Vector3.UP * 15.3, 1.8, 1.8, 0.25, 18, Color(0.14, 0.15, 0.15))
		k.cyl(at + Vector3.UP * 17.7, 1.25, 0.1, 1.0, 14, Color(0.50, 0.08, 0.06))
		glow.cyl(at + Vector3.UP * 16.3, 0.85, 0.85, 1.7, 12, Color(1.0, 0.87, 0.55))


## Bergwerk: Stützbalken, Hängelampen, Loren auf einem Gleis und Kristalle in den Wänden.
static func _mine(k: Kit, glow: Kit, shade: Kit, p: Track.Path, f: Dictionary, i: int, d: int, a: Vector3, b: Vector3, ra: Vector3, rb: Vector3) -> void:
	var turn := Vector3(0, p.head[i], 0)
	var basis := Basis(Vector3.UP, p.head[i])
	var e := p.slim[i] + 0.35
	var e2 := p.slim[i + 1] + 0.35
	# Der Boden zwischen Fahrbahn und Röhre
	k.use(Kit.PLASTER, 0.3, 0.0)
	for sgn: float in [-1.0, 1.0]:
		k.quad(a + ra * sgn * e + Vector3.DOWN * 0.03, b + rb * sgn * e2 + Vector3.DOWN * 0.03, b + rb * sgn * 9.3 + Vector3.UP * 0.12, a + ra * sgn * 9.3 + Vector3.UP * 0.12, Color(0.20, 0.16, 0.13), a - Vector3.UP * 6.0)
	if d % 3 == 0:
		k.use(Kit.WOOD, 0.22, 0.03)
		shade.box(a + Vector3.UP * 5.5, Vector3(16.0, 0.2, 0.2), WOOD, turn)
		var wood := WOOD.lightened((_luck(f, i) % 10) * 0.01)
		for sgn: float in [-1.0, 1.0]:
			k.box(a + ra * sgn * 7.55 + Vector3.UP * 2.6, Vector3(0.42, 5.6, 0.42), wood, turn + Vector3(0, 0, 0.03 * sgn))
			shade.box(a + ra * sgn * 7.55 + Vector3.UP * 2.6, Vector3(0.18, 5.6, 0.18), WOOD, turn + Vector3(0, 0, 0.03 * sgn))
			k.box(a + ra * sgn * 6.75 + Vector3.UP * 4.75, Vector3(0.28, 2.1, 0.28), wood.darkened(0.1), turn + Vector3(0, 0, 0.85 * sgn))
		k.box(a + Vector3.UP * 5.5, Vector3(16.0, 0.46, 0.46), wood.darkened(0.05), turn)
		if d % 6 == 0:
			k.use(Kit.METAL, 0.5, 0.0).rod(a + Vector3.UP * 5.3, a + Vector3.UP * 4.75, 0.02, Color(0.1, 0.1, 0.1), 4)
			k.cyl(a + Vector3.UP * 4.72, 0.34, 0.08, 0.22, 10, Color(0.12, 0.14, 0.13))
			glow.cyl(a + Vector3.UP * 4.55, 0.13, 0.15, 0.2, 10, Color(1.0, 0.76, 0.38))
	# Gleis und Loren auf einer Seite
	var at: Vector3 = a + ra * f["side"] * 8.0
	k.use(Kit.METAL, 0.8, 0.0)
	var luck := _luck(f, i, 3)
	if d % 9 == 4:
		var c := at + Vector3.UP * 0.15
		var rust := Color(0.34, 0.19, 0.12)
		shade.box(c + Vector3.UP * 0.7, Vector3(0.7, 0.8, 1.6), rust, turn)
		k.use(Kit.RUST, 0.7, 0.04).box(c + Vector3.UP * 0.85, Vector3(0.95, 0.85, 1.9), rust, turn)
		k.box(c + Vector3.UP * 1.3, Vector3(1.08, 0.10, 2.05), rust.lightened(0.07), turn)
		for z: float in [-0.6, 0.6]:
			k.use(Kit.METAL, 0.8, 0.0).cyl(c + basis * Vector3(0, 0.25, z), 0.24, 0.24, 0.9, 12, Color(0.16, 0.14, 0.13), Vector3(0, p.head[i], PI / 2))
		k.use(Kit.PLASTER, 0.2, 0.03)
		for q in 5:
			k.box(c + basis * Vector3(sin(q * 2.1) * 0.25, 1.38, (q - 2) * 0.36), Vector3(0.42, 0.34, 0.4), Color(0.30, 0.26, 0.23).lightened(q % 3 * 0.05), Vector3(q, q * 1.3, q * 0.6))
	if luck % 3 == 0:
		# Kristalle leuchten schwach im Dunkeln.
		var sgn := 1.0 if luck % 2 else -1.0
		var col: Color = [Color(0.20, 0.62, 0.72), Color(0.55, 0.28, 0.72), Color(0.75, 0.52, 0.15)][f["seed"] % 3]
		for q in 5:
			var foot := a + ra * sgn * 8.85 + basis * Vector3(0, 0.9 + luck % 20 * 0.06, (q - 2) * 0.22)
			glow.rod(foot, foot + basis * Vector3(-sgn * (0.35 + q % 3 * 0.16), 0.22 + q % 2 * 0.3, (q - 2) * 0.14), 0.05 + q % 2 * 0.03, col.darkened(q % 3 * 0.16), 5)


## Dorf: Gehwege, Gartenmauern, Häuser, Laternen und ein Ortsschild.
static func _town(root: Node3D, k: Kit, glow: Kit, shade: Kit, p: Track.Path, f: Dictionary, i: int, d: int, a: Vector3, b: Vector3, ra: Vector3, rb: Vector3) -> void:
	var n: int = f["len"]
	if d < 0 or d >= n:
		return
	var biome: int = p.biome[f["i"]]
	var head := p.head[i]
	var turn := Vector3(0, head, 0)
	if d == 1:
		var names: Array = TOWNS[biome]
		_board(root, k, a + ra * (Track.EDGE + 1.5), head, names[f["seed"] % names.size()], Color(0.86, 0.68, 0.10), Color(0.06, 0.05, 0.04), Vector2(3.1, 1.0))
	for sgn: float in [-1.0, 1.0]:
		k.use(Kit.PLASTER, 0.15, 0.02)
		var q := a + ra * sgn * (Track.EDGE + 0.1)
		var w := b + rb * sgn * (Track.EDGE + 0.1)
		k.box((q + w) * 0.5 + Vector3.UP * 0.02, Vector3(0.26, 0.30, q.distance_to(w)), Color(0.58, 0.56, 0.52), turn)
		k.quad(q + Vector3.UP * 0.14, w + Vector3.UP * 0.14, w + rb * sgn * 2.6 + Vector3.UP * 0.14, q + ra * sgn * 2.6 + Vector3.UP * 0.14, Color(0.46, 0.44, 0.41), q - Vector3.UP * 9.0)
		var gate := d % 6 in [2, 3]
		if not gate:
			k.box((q + w) * 0.5 + ra * sgn * 2.8 + Vector3.UP * 0.42, Vector3(0.34, 1.0, 4.02), [Color(0.62, 0.48, 0.33), STONE, Color(0.55, 0.57, 0.58), STONE, Color(0.60, 0.50, 0.46)][biome], turn)
			shade.box((q + w) * 0.5 + ra * sgn * 2.8 + Vector3.UP * 0.32, Vector3(0.10, 0.95, 4.02), STONE, turn)
		if d % 8 == (2 if sgn > 0.0 else 6):
			var foot := q + ra * sgn * 0.5
			k.use(Kit.METAL, 0.3, 0.0).rod(foot, foot + Vector3.UP * 4.3, 0.06, Color(0.09, 0.11, 0.10), 8)
			shade.rod(foot, foot + Vector3.UP * 4.3, 0.025, STONE, 6)
			shade.cyl(foot + Vector3.UP * 4.72, 0.28, 0.05, 0.12, 8, STONE)
			k.cyl(foot + Vector3.UP * 4.75, 0.34, 0.05, 0.2, 8, Color(0.09, 0.11, 0.10))
			glow.cyl(foot + Vector3.UP * 4.5, 0.17, 0.24, 0.36, 8, Color(1.0, 0.82, 0.48))
		if d % 6 == 2 and d < n - 3:
			var luck := _luck(f, i, int(sgn) + 5)
			var at := a.lerp(b, 0.5) + ra * sgn * (Track.EDGE + 9.0 + luck % 3)
			if d == 2 + 6 * ((n / 12)) and sgn == f["side"]:
				_church(k, glow, shade, at + ra * sgn * 3.0, head, biome)
			else:
				_house(k, glow, shade, at, head - PI / 2 * sgn, biome, luck)
			# Weg zur Tür
			k.use(Kit.PLASTER, 0.2, 0.0).box(q + ra * sgn * 4.0 + Vector3.UP * 0.02, Vector3(5.0, 0.2, 1.6), Color(0.50, 0.46, 0.40), turn)


## Fünfeckige Wand: unten gerade, oben spitz. out zeigt von der Hausmitte zur Wand, wing zur Hausecke.
static func _gable(k: Kit, at: Vector3, out: Vector3, wing: Vector3, tall: float, high: float, col: Color) -> void:
	var foot := at + out + Vector3.DOWN * 0.4
	var top := at + out + Vector3.UP * tall
	var mid := at + Vector3.UP * tall * 0.5
	k.use(Kit.PLASTER, 0.0, 0.0)
	k.quad(foot - wing, foot + wing, top + wing, top - wing, col, mid)
	k.tri(top - wing, top + wing, top + Vector3.UP * high, col, at + Vector3.UP * tall)


## Haus mit Satteldach. Die Vorderseite zeigt zur Straße (+Z), jedes Gebiet hat seine eigenen Farben und Dächer.
static func _house(k: Kit, glow: Kit, shade: Kit, at: Vector3, head: float, biome: int, luck: int) -> void:
	var b := Basis(Vector3.UP, head)
	var turn := Vector3(0, head, 0)
	var wide := 8.0 + luck % 3
	var deep := 7.0
	var tall := 3.2 if luck % 4 == 0 or biome == 0 else 5.6
	var walls: Array = [[Color(0.72, 0.52, 0.34), Color(0.78, 0.62, 0.44), Color(0.64, 0.42, 0.28)], [Color(0.6, 0.4, 0.3)], [Color(0.34, 0.22, 0.14), Color(0.42, 0.29, 0.19), Color(0.70, 0.66, 0.58)], [Color(0.76, 0.70, 0.56), Color(0.66, 0.46, 0.30), Color(0.72, 0.74, 0.66)], [Color(0.78, 0.74, 0.66), Color(0.70, 0.52, 0.50), Color(0.58, 0.64, 0.62)]][biome]
	var wall: Color = walls[luck % walls.size()]
	var beam := WOOD.darkened(0.15)
	wall = wall.lerp(Color(0.70, 0.66, 0.59), 0.38)
	k.use(Kit.PLASTER, 0.0, 0.02).box(at + Vector3.UP * (tall * 0.5 - 0.2), Vector3(wide, tall + 0.4, deep), wall, turn)
	shade.box(at + Vector3.UP * (tall * 0.5 - 0.2), Vector3(wide - 0.7, tall + 0.2, deep - 0.7), wall, turn)
	k.box(at + Vector3.UP * 0.15, Vector3(wide + 0.3, 0.7, deep + 0.3), STONE, turn)
	if biome == 0:
		# Flachdach mit Brüstung und Balkenköpfen
		shade.box(at + Vector3.UP * tall, Vector3(wide - 0.1, 0.2, deep - 0.1), wall, turn)
		k.use(Kit.PLASTER, 0.0, 0.04).box(at + Vector3.UP * (tall + 0.15), Vector3(wide + 0.4, 0.5, deep + 0.4), wall.darkened(0.08), turn)
		for q in 6:
			k.use(Kit.WOOD, 0.6, 0.0).box(at + b * Vector3((q - 2.5) * wide / 6.2, tall - 0.35, deep * 0.5 + 0.25), Vector3(0.2, 0.2, 0.7), beam, turn)
	else:
		var high := 2.6 if biome != 2 else 3.2
		var tile: Color = {1: Color(0.4, 0.2, 0.15), 2: Color(0.82, 0.87, 0.91), 3: Color(0.44, 0.17, 0.11), 4: Color(0.20, 0.25, 0.30)}[biome]
		var half := deep * 0.5
		var slope := atan2(high, half + 0.0)
		shade.box(at + Vector3.UP * (tall + high * 0.30), Vector3(wide - 0.7, high * 0.6, deep * 0.38), wall, turn)
		for v: float in [-1.0, 1.0]:
			shade.box(at + b * Vector3(0, tall + high * 0.5 - 0.20, v * (half * 0.5 + 0.1)), Vector3(wide + 0.8, 0.08, Vector2(half, high).length() + 0.55), tile, Vector3(0, head, 0) + Vector3(slope * v, 0, 0))
			k.use(Kit.CLOTH if biome == 2 else Kit.WOOD, 0.0 if biome == 2 else 0.4, 0.05).box(at + b * Vector3(0, tall + high * 0.5 + 0.02, v * (half * 0.5 + 0.1)), Vector3(wide + 1.1, 0.24 if biome != 2 else 0.42, Vector2(half, high).length() + 0.9), tile, Vector3(0, head, 0) + Vector3(slope * v, 0, 0))
			# Giebelwand aus einem Stück bis unters Dach, ohne Naht
			_gable(k, at, b * Vector3(v * (wide * 0.5 + 0.012), 0, 0), b.z * half, tall, high, wall)
		k.use(Kit.PLASTER, 0.4, 0.03).box(at + b * Vector3(wide * 0.28, tall + high * 0.9, -0.9), Vector3(0.8, 2.0, 0.8), Color(0.40, 0.24, 0.19), turn)
		if biome in [2, 3] and wall != walls[0] or biome == 4:
			for q in 5:
				k.use(Kit.WOOD, 0.5, 0.0).box(at + b * Vector3((q - 2) * (wide - 0.3) / 4.0, tall * 0.5 + 0.2, half + 0.03), Vector3(0.2, tall - 0.4, 0.1), beam, turn)
			k.box(at + b * Vector3(0, tall * 0.53, half + 0.04), Vector3(wide, 0.2, 0.1), beam, turn)
	# Tür, Fenster und Blumenkästen. In manchen brennt Licht.
	k.use(Kit.WOOD, 0.4, 0.02).box(at + b * Vector3(0, 1.25, deep * 0.5 + 0.08), Vector3(1.15, 2.2, 0.14), [Color(0.16, 0.32, 0.30), Color(0.38, 0.12, 0.09), Color(0.24, 0.17, 0.11)][luck % 3], turn)
	for floor_y: float in ([1.7] if tall < 4.0 else [1.7, 4.3]):
		for x: float in ([-0.32, 0.32] if floor_y < 2.0 else [-0.32, 0.0, 0.32]):
			var c: Vector3 = at + b * Vector3(x * wide, floor_y, deep * 0.5 + 0.07)
			k.use(Kit.PAINT, 0.3, 0.0).box(c, Vector3(1.25, 1.35, 0.12), Color(0.82, 0.79, 0.72), turn)
			if absi(hash([luck, x, floor_y])) % 3 == 0:
				glow.box(c + b * Vector3(0, 0, 0.04), Vector3(1.0, 1.1, 0.1), Color(0.95, 0.66, 0.30), turn)
			else:
				k.use(Kit.PAINT, 0.0, 0.0).box(c + b * Vector3(0, 0, 0.04), Vector3(1.0, 1.1, 0.1), Color(0.07, 0.10, 0.13), turn)
			k.use(Kit.PAINT, 0.3, 0.0).box(c + b * Vector3(0, 0, 0.1), Vector3(0.07, 1.1, 0.04), Color(0.82, 0.79, 0.72), turn)
			if biome in [3, 4]:
				k.use(Kit.WOOD, 0.4, 0.0).box(c + b * Vector3(0, -0.78, 0.2), Vector3(1.3, 0.24, 0.3), WOOD, turn)
				k.use(Kit.CLOTH, 0.0, 0.05).box(c + b * Vector3(0, -0.6, 0.22), Vector3(1.2, 0.22, 0.3), Color(0.66, 0.13, 0.18) if luck % 2 else Color(0.76, 0.50, 0.14), turn)


## Kleine Kirche mit Turm und Uhr.
static func _church(k: Kit, glow: Kit, shade: Kit, at: Vector3, head: float, biome: int) -> void:
	var b := Basis(Vector3.UP, head)
	var turn := Vector3(0, head, 0)
	var white := Color(0.80, 0.77, 0.70) if biome else Color(0.76, 0.62, 0.46)
	var roof := Color(0.82, 0.87, 0.91) if biome == 2 else Color(0.28, 0.16, 0.13)
	k.use(Kit.PLASTER, 0.0, 0.02).box(at + Vector3.UP * 2.8, Vector3(7.0, 6.4, 12.0), white, turn)
	shade.box(at + Vector3.UP * 2.7, Vector3(6.3, 6.3, 11.3), white, turn)
	shade.box(at + Vector3.UP * 6.8, Vector3(2.6, 2.4, 11.3), white, turn)
	for v: float in [-1.0, 1.0]:
		k.use(Kit.WOOD, 0.4, 0.05).box(at + b * Vector3(v * 1.95, 7.6, 0), Vector3(5.6, 0.3, 13.0), roof, Vector3(0, head, -0.78 * v))
		shade.box(at + b * Vector3(v * 1.95, 7.38, 0), Vector3(5.3, 0.08, 12.7), roof, Vector3(0, head, -0.78 * v))
		_gable(k, at, b * Vector3(0, 0, 6.012 * v), b.x * 3.5, 5.9, 3.5, white)
	var tower := at + b * Vector3(0, 0, -7.4)
	k.use(Kit.PLASTER, 0.0, 0.03).box(tower + Vector3.UP * 6.8, Vector3(3.8, 14.0, 3.8), white, turn)
	shade.box(tower + Vector3.UP * 6.8, Vector3(3.1, 13.8, 3.1), white, turn)
	shade.cyl(tower + Vector3.UP * 16.7, 2.4, 0.03, 5.6, 4, roof, turn + Vector3(0, PI / 4, 0))
	k.box(tower + Vector3.UP * 13.9, Vector3(4.3, 0.4, 4.3), STONE, turn)
	k.use(Kit.WOOD, 0.4, 0.0).cyl(tower + Vector3.UP * 17.0, 2.7, 0.05, 6.0, 4, roof, turn + Vector3(0, PI / 4, 0))
	for w: float in [0.0, PI / 2, PI, -PI / 2]:
		var side := Basis(Vector3.UP, head + w)
		k.use(Kit.PAINT, 0.1, 0.0).box(tower + side * Vector3(0, 11.6, 1.92), Vector3(1.9, 1.9, 0.08), Color(0.10, 0.12, 0.15), turn + Vector3(0, w, 0))
		k.box(tower + side * Vector3(0, 11.9, 1.98), Vector3(0.10, 0.75, 0.06), Color(0.85, 0.66, 0.22), turn + Vector3(0, w, 0))
		k.box(tower + side * Vector3(0.25, 11.6, 1.98), Vector3(0.55, 0.10, 0.06), Color(0.85, 0.66, 0.22), turn + Vector3(0, w, 0))
	for z: float in [-3.5, 0.0, 3.5]:
		for v: float in [-1.0, 1.0]:
			glow.box(at + b * Vector3(3.52 * v, 3.2, z), Vector3(0.1, 2.6, 0.9), Color(0.62, 0.36, 0.20), turn)


## Hängebrücke: Bohlen an Tragseilen zwischen zwei hohen Holztürmen, tief darunter die Schlucht.
static func _hang(k: Kit, glow: Kit, p: Track.Path, f: Dictionary, i: int, d: int, a: Vector3, b: Vector3, ra: Vector3, rb: Vector3) -> void:
	var n: int = f["len"]
	var head := atan2(-(b - a).x, -(b - a).z)
	var tilt := asin(clampf((b.y - a.y) / a.distance_to(b), -1.0, 1.0))
	var turn := Vector3(tilt, head, 0)
	var wide: float = p.slim[i] + 0.5
	k.use(Kit.WOOD, 0.8, 0.015)
	for q in 8:
		var luck := _luck(f, i, q)
		var at := a.lerp(b, (q + 0.5) / 8.0)
		k.box(at + Vector3.DOWN * 0.07, Vector3(wide * 2.0 + (luck % 9) * 0.03, 0.12, 0.47), WOOD.lightened(luck % 12 * 0.011), turn + Vector3(0, (luck % 7 - 3) * 0.004, 0))
	k.use(Kit.METAL, 0.6, 0.0)
	var steel := Color(0.19, 0.19, 0.19)
	# Höhe des Tragseils über der Brücke: oben an den Türmen, in der Mitte fast unten
	var cable := func(x: float) -> float: return 1.5 + 8.6 * pow(absf(x / float(n) * 2.0 - 1.0), 2.0)
	for sgn: float in [-1.0, 1.0]:
		var q := a + ra * sgn * wide
		var w := b + rb * sgn * wide
		k.box((q + w) * 0.5 + Vector3.DOWN * 0.3, Vector3(0.2, 0.36, q.distance_to(w) + 0.05), steel.lightened(0.05), turn)
		k.rod(q + Vector3.UP * cable.call(d), w + Vector3.UP * cable.call(d + 1), 0.085, steel, 7)
		k.rod(q, q + Vector3.UP * cable.call(d), 0.03, steel, 5)
		var mid := q.lerp(w, 0.5)
		k.rod(mid, mid + Vector3.UP * cable.call(d + 0.5), 0.03, steel, 5)
		for y: float in [0.5, 1.0]:
			k.rod(q + Vector3.UP * y, w + Vector3.UP * y, 0.035, Color(0.44, 0.35, 0.23), 5)
	# Boden der Schlucht genau unter der Brücke, dort reicht das Gelände nicht hin
	var floor_y := Vector3.DOWN * 46.6
	k.use(Kit.PLASTER, 0.1, 0.0).quad(a - ra * 7.5 + floor_y, b - rb * 7.5 + floor_y, b + rb * 7.5 + floor_y, a + ra * 7.5 + floor_y, Color(0.27, 0.24, 0.19), a + floor_y * 1.2)
	if d in [0, 1, n - 2, n - 1]:
		k.use(Kit.PLASTER, 0.2, 0.0).box(a + Vector3.DOWN * 24.0, Vector3(12.6, 47.0, 4.4), Color(0.33, 0.28, 0.22), Vector3(0, head, 0))
	if d == 0 or d == n - 1:
		var at := a if d == 0 else b
		var r := ra if d == 0 else rb
		var back := Basis(Vector3.UP, head) * Vector3(0, 0, 1.0 if d == 0 else -1.0)
		for sgn: float in [-1.0, 1.0]:
			var foot := at + r * sgn * (wide + 0.45)
			k.use(Kit.PLASTER, 0.2, 0.06).box(foot + Vector3.DOWN * 3.0, Vector3(1.9, 7.4, 2.2), STONE, Vector3(0, head, 0))
			k.use(Kit.WOOD, 0.6, 0.04).box(foot + Vector3.UP * 5.4, Vector3(0.62, 10.6, 0.62), WOOD, Vector3(0, head, 0))
			k.use(Kit.METAL, 0.6, 0.0).rod(foot + Vector3.UP * 10.2, foot + back * 17.0 + Vector3.DOWN * 0.5, 0.085, steel, 7)
			glow.box(foot + Vector3.UP * 3.0 + back * 0.45, Vector3(0.26, 0.38, 0.26), Color(1.0, 0.75, 0.38), Vector3(0, head, 0))
		for y: float in [7.4, 10.0]:
			k.use(Kit.WOOD, 0.6, 0.04).box(at + Vector3.UP * y, Vector3(wide * 2.0 + 2.2, 0.5, 0.5), WOOD.darkened(0.08), Vector3(0, head, 0))


## Fließendes Wasser über der ganzen Fahrbahn, am Anfang und Ende läuft es flach aus.
static func _stream(root: Node3D, p: Track.Path, from: int, to: int, origin: Vector3) -> void:
	if to <= from:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols := [-9.6, -5.0, 0.0, 5.0, 9.6]
	for i in range(from, to):
		for c in cols.size() - 1:
			for q: Array in [[0, 0], [1, 1], [1, 0], [0, 0], [0, 1], [1, 1]]:
				# Reihenfolge so, dass die Fläche nach oben zeigt.
				var j: int = i + q[1]
				var x: float = cols[c + q[0]]
				var v := p.pos[j] - origin + Track.side(p.head[j]) * x
				v.y += lerpf(-0.25, 0.09, smoothstep(0.3, 1.0, p.blend[j]))
				st.set_normal(Vector3.UP)
				# Entlang der Straße gestreckt, damit es nach Strömung aussieht
				st.set_uv(Vector2(x * 1.6, j * Track.STEP * 0.8))
				st.set_uv2(Vector2(maxf(9.0 - absf(x), 0.0), 0.0))
				st.add_vertex(v)
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = Track.material("water")
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(m)


## Bäume am Seeufer und hinter den Häusern.
static func plant(t: Track, f: Dictionary, i0: int, origin: Vector3, lists: Dictionary) -> void:
	if not f["task"] in ["ice", "town"]:
		return
	var p := t.main
	var kinds: Array = [["cactus", "bush", "scrub"], ["rock"], ["fir_snow", "fir_snow", "sap_snow"], ["fir", "fir2", "leaf", "gold"], ["sakura", "sakura_pale"]][p.biome[i0]]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([f["seed"], i0])
	for n in 70:
		var i := i0 + rng.randi_range(0, Track.ROWS - 1)
		var sgn := -1.0 if rng.randf() < 0.5 else 1.0
		var d := rng.randf_range(ICE_WIDE + 3.0, 95.0) if f["task"] == "ice" else rng.randf_range(18.0, 80.0)
		if i < f["i"] + 1 or i >= f["i"] + f["len"] - 1:
			continue
		var kind: String = kinds[rng.randi() % kinds.size()]
		var spot := p.pos[i] - origin + Track.side(p.head[i]) * sgn * (Track.EDGE + 0.3 + d) + Vector3.UP * (t._height(p, i, sgn, d) - 0.25)
		if not lists.has(kind):
			lists[kind] = []
		lists[kind].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.3)), spot))


## Breiter Fluss am Grund der Schlucht, quer unter der Hängebrücke hindurch.
static func _river(root: Node3D, p: Track.Path, i: int, origin: Vector3) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var along := Track.dir(p.head[i])
	var out := Track.side(p.head[i])
	for n in 15:
		for q: Array in [[0, 0], [1, 1], [1, 0], [0, 0], [0, 1], [1, 1]]:
			var x: float = -150.0 + (n + q[0]) * 20.0
			var z: float = (q[1] * 2.0 - 1.0) * 13.0 + sin(x * 0.045) * 6.0
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(z, x))
			st.set_uv2(Vector2(6.0, 0.0))
			st.add_vertex(p.pos[i] - origin + out * x + along * z + Vector3.DOWN * 43.0)
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = Track.material("water")
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(m)
