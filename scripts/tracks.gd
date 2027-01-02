class_name Tracks
extends RefCounted
## Die alte Bahnstrecke: Schwellen und Schienen, das Aquädukt mit seinen Bögen und die Plattform in der Mitte.

const STONE := Color(0.50, 0.45, 0.37)
const DARK := Color(0.37, 0.33, 0.28)
## Abstand der Pfeiler in Wegpunkten.
const SPAN := 6


static func build(root: Node3D, p: Track.Path, from: int, count: int, origin: Vector3) -> void:
	var k := Kit.new()
	for i in range(from, from + count):
		if p.mark[i] < 4:
			continue
		if p.mark[i] == 7:
			_cliff(root, p, i, origin)
			continue
		var a := p.pos[i] - origin
		var b := p.pos[i + 1] - origin
		var ra := Track.side(p.head[i])
		var rb := Track.side(p.head[i + 1])
		k.use(Kit.WOOD, 0.8, 0.0)
		for n in 6:
			var t := (n + 0.5) / 6.0
			# Manche Schwellen sind verrutscht oder fehlen ganz.
			var luck := absi(hash([i, n])) % 100
			if luck < 5:
				continue
			k.box(a.lerp(b, t) + Vector3.UP * 0.045, Vector3(2.35, 0.09, 0.24), Color(0.25, 0.19, 0.14).lightened((luck % 7) * 0.012), Vector3(0, p.head[i] + (luck % 9 - 4) * 0.012, 0))
		k.use(Kit.METAL, 0.75, 0.0)
		for x: float in [-0.74, 0.74]:
			k.box((a + b) * 0.5 + (ra + rb) * 0.5 * x + Vector3.UP * 0.13, Vector3(0.065, 0.09, a.distance_to(b) + 0.02), Color(0.40, 0.30, 0.24), Vector3(asin(clampf((b.y - a.y) / a.distance_to(b), -1.0, 1.0)), p.head[i], 0))
		if p.mark[i] >= 5:
			_edge(k, p, i, a, b, ra, rb)
			if (i - p.rail - Track.RAIL_HIGH) % SPAN == 0:
				_arch(k, p, i, origin)
		if i - p.rail == Track.RAIL_REST:
			var glow := Kit.new()
			_tower(k, glow, p, i + 5, origin)
			glow.node(root, Vector3.ZERO, Kit.glow())
		# Widerlager: schließt die Lücke unter der Fahrbahn an beiden Steilwänden.
		if i - p.rail in [Track.RAIL_HIGH, Track.RAIL_LOW - 1]:
			k.use(Kit.PLASTER, 0.12, 0.0).box(a - Vector3.UP * (Track.DEPTH * 0.5 + 0.2), Vector3(7.0, Track.DEPTH, 7.0), DARK, Vector3(0, p.head[i], 0))
	if not k.verts.is_empty():
		k.node(root)


## Flugstrecke: An beiden Steilwänden endet die Straße über einer Mauer, drüben leuchten Lampen zum Landen.
static func _cliff(root: Node3D, p: Track.Path, i: int, origin: Vector3) -> void:
	var n := i - p.rail
	if not n in [Track.RAIL_HIGH, p.past(Track.RAIL_LOW) - 1]:
		return
	var k := Kit.new()
	var j := i if n == Track.RAIL_HIGH else i + 1
	var at := p.pos[j] - origin
	var out := 1.0 if n == Track.RAIL_HIGH else -1.0
	var b := Basis(Vector3.UP, p.head[j])
	var turn := Vector3(0, p.head[j], 0)
	k.use(Kit.PLASTER, 0.3, 0.0).box(at + b * Vector3(0, -Track.DEPTH * 0.5 - 0.35, 1.0 * out), Vector3(Track.EDGE * 2.0 + 3.0, Track.DEPTH, 3.4), DARK, turn)
	# Abgebrochener Asphalt mit Bewehrung
	for q in 13:
		var luck := absi(hash([i, q])) % 100
		var x := -Track.EDGE + (q + 0.5) * Track.EDGE * 2.0 / 13.0
		k.use(Kit.PLASTER, 0.4, 0.0).box(at + b * Vector3(x, -0.24, -(0.5 + luck * 0.012) * out), Vector3(1.38, 0.34, 1.0 + luck * 0.024), Color(0.20, 0.19, 0.18).lightened(luck * 0.0008), turn)
		k.use(Kit.METAL, 0.8, 0.0).rod(at + b * Vector3(x, -0.25, -0.6 * out), at + b * Vector3(x + (luck % 7 - 3) * 0.05, -0.28 - (luck % 5) * 0.08, -(1.9 + luck * 0.02) * out), 0.025, Color(0.36, 0.22, 0.14), 5)
	k.node(root)
	if out < 0.0:
		var glow := Kit.new()
		for q in 8:
			for x: float in [-Track.EDGE - 0.4, Track.EDGE + 0.4]:
				glow.box(at + b * Vector3(x, 0.5, -q * 9.0), Vector3(0.45, 0.9, 0.45), Color(1.0, 0.72, 0.25), turn)
		# Lichterbogen um das Landeloch, damit man es von weitem sieht.
		for q in 15:
			var a := PI * q / 14.0
			glow.box(at + b * Vector3(-cos(a) * (Track.EDGE + 1.6), 2.6 + sin(a) * 6.2, 1.4), Vector3(1.3, 1.3, 0.6), Color(1.0, 0.72, 0.25) if q % 2 else Color(1.0, 0.32, 0.12), turn)
		glow.node(root, Vector3.ZERO, Kit.glow())


## Niedriger Bordstein auf dem Aquädukt, auf der Plattform eine richtige Brüstung.
static func _edge(k: Kit, p: Track.Path, i: int, a: Vector3, b: Vector3, ra: Vector3, rb: Vector3) -> void:
	var rest := p.mark[i] == 6
	k.use(Kit.PLASTER, 0.12, 0.0)
	for sgn: float in [-1.0, 1.0]:
		var q := a + ra * sgn * (p.slim[i] + 0.27)
		var w := b + rb * sgn * (p.slim[i + 1] + 0.27)
		var luck := absi(hash([i, sgn])) % 100
		var turn := atan2(-(w - q).x, -(w - q).z)
		var long := q.distance_to(w)
		if rest and p.slim[i] > 3.0:
			k.box((q + w) * 0.5 + Vector3.UP * 0.34, Vector3(0.34, 0.95, long + 0.05), STONE, Vector3(0, turn, 0))
			k.box((q + w) * 0.5 + Vector3.UP * 0.88, Vector3(0.50, 0.14, long + 0.08), STONE.lightened(0.10), Vector3(0, turn, 0))
		elif luck > 12:
			# Ein paar Steine sind längst hinuntergefallen.
			k.box((q + w) * 0.5 + Vector3.UP * 0.06, Vector3(0.36, 0.30, long * (0.97 if luck > 30 else 0.6)), STONE.darkened((luck % 5) * 0.03), Vector3(0, turn, 0))


## Zwei Reihen Bögen übereinander, darunter ein Pfeiler bis auf den Talboden.
static func _arch(k: Kit, p: Track.Path, i: int, origin: Vector3) -> void:
	var last := mini(i + SPAN, p.rail + Track.RAIL_LOW - 1)
	var wide := Track.DECK + 0.5
	k.use(Kit.PLASTER, 0.12, 0.0)
	var at := p.pos[i] - origin
	var turn := Vector3(0, p.head[i], 0)
	k.box(at - Vector3.UP * (Track.DEPTH * 0.5 + 1.0), Vector3(wide * 2.0 - 0.1, Track.DEPTH, 3.0), DARK.lightened(0.05), turn)
	k.box(at - Vector3.UP * (Track.DEPTH - 7.0), Vector3(wide * 2.0 + 2.4, 18.0, 5.0), DARK, turn)
	for tier in 2:
		var top := -0.06 - tier * 27.0
		var out := wide + tier * 0.55
		k.box(at + Vector3.UP * (top - 7.2), Vector3(out * 2.0 + 0.5, 0.6, 3.5), STONE.lightened(0.05), turn)
		var old: Array = []
		for n in 15:
			var t := n / 14.0
			var f := lerpf(i, last, t)
			var j := mini(int(f), p.pos.size() - 2)
			var c := p.pos[j].lerp(p.pos[j + 1], f - j) - origin
			var r := Track.side(lerpf(p.head[j], p.head[j + 1], f - j))
			# Halbkreis zwischen den Pfeilern
			var x := clampf((t * 2.0 - 1.0) / 0.875, -1.0, 1.0)
			var low := top - 1.5 - (1.0 - sqrt(1.0 - x * x)) * 9.5
			var now := [c - r * out + Vector3.UP * top, c - r * out + Vector3.UP * low, c + r * out + Vector3.UP * low, c + r * out + Vector3.UP * top, c + Vector3.UP * (top - 0.6)]
			if n > 0:
				var mid: Vector3 = (now[4] + old[4]) * 0.5
				k.quad(old[0], now[0], now[1], old[1], STONE, mid)
				k.quad(old[3], now[3], now[2], old[2], STONE, mid)
				k.quad(old[1], now[1], now[2], old[2], DARK, mid)
				if tier == 1:
					k.quad(old[0], now[0], now[3], old[3], STONE.darkened(0.1), mid - Vector3.UP * 2.0)
				# Kranz aus helleren Steinen um den Bogen
				for side: int in [0, 1]:
					var q: Vector3 = old[1 if side == 0 else 2]
					var w: Vector3 = now[1 if side == 0 else 2]
					k.rod(q, w, 0.16, STONE.lightened(0.16), 4)
			old = now


## Der breite Turm in der Mitte trägt die Plattform zum Anhalten. Darauf Bank und Laternen.
static func _tower(k: Kit, glow: Kit, p: Track.Path, i: int, origin: Vector3) -> void:
	var at := p.pos[i] - origin
	var b := Basis(Vector3.UP, p.head[i])
	var turn := Vector3(0, p.head[i], 0)
	k.use(Kit.PLASTER, 0.12, 0.0)
	k.box(at - Vector3.UP * (Track.DEPTH * 0.5 + 0.6), Vector3(9.4, Track.DEPTH, 20.0), DARK.lightened(0.06), turn)
	k.box(at - Vector3.UP * 1.0, Vector3(11.9, 1.8, 29.0), STONE, turn)
	k.box(at - Vector3.UP * 2.6, Vector3(10.6, 1.4, 24.0), STONE.darkened(0.12), turn)
	for y: float in [14.0, 30.0, 46.0]:
		k.box(at - Vector3.UP * y, Vector3(9.9, 0.7, 20.6), STONE, turn)
	# Fensternischen
	for y: float in [9.0, 24.0, 40.0]:
		for z: float in [-5.5, 0.0, 5.5]:
			for x: float in [-4.72, 4.72]:
				k.box(at + b * Vector3(x, -y, z), Vector3(0.12, 4.2, 1.7), Color(0.11, 0.10, 0.10), turn)
	for z: float in [-9.0, 9.0]:
		for x: float in [-4.7, 4.7]:
			var foot := at + b * Vector3(x, 0, z)
			k.use(Kit.METAL, 0.5, 0.0).rod(foot, foot + Vector3.UP * 3.1, 0.06, Color(0.12, 0.13, 0.13), 8)
			glow.box(foot + Vector3.UP * 3.25, Vector3(0.28, 0.34, 0.28), Color(1.0, 0.80, 0.45), turn)
			k.use(Kit.METAL, 0.5, 0.0).cyl(foot + Vector3.UP * 3.5, 0.26, 0.04, 0.18, 8, Color(0.12, 0.13, 0.13))
	k.use(Kit.WOOD, 0.7, 0.02)
	var seat := at + b * Vector3(4.35, 0, 0)
	for z: float in [-0.75, 0.75]:
		k.box(seat + b * Vector3(0, 0.22, z), Vector3(0.45, 0.44, 0.10), Color(0.30, 0.22, 0.15), turn)
	k.box(seat + Vector3.UP * 0.47, Vector3(0.50, 0.07, 1.9), Color(0.42, 0.31, 0.20), turn)
