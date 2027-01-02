class_name Soar
extends Node3D
## Was über dem Tal der Flugstrecke schwebt: Münzen, Felsnadeln und Ballons. Alles steht fest und folgt aus dem Startwert,
## damit es bei allen Spielern gleich ist.

const GOLD := Color(0.86, 0.56, 0.08)
## Abschnitte der Münzlinie.
const LEGS := 7
## Abmessungen des Autos in der Luft beim Streifen von Hindernissen.
const BODY := 1.5

var _track: Track
var _list: Array = []
var _coins: Array[Node3D] = []
static var _meshes := {}


## {n: Wegpunkte ab der Gabelung, lat, up, kind, r, got}. Die Münzen liegen auf einer Linie, die man mit einer Hand fliegen kann.
static func plan(luck: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = luck
	var line: Array[Vector3] = [Vector3(Track.RAIL_HIGH + 4, 0.0, 0.5)]
	var lat := 0.0
	var up := 0.0
	for k in LEGS:
		lat = clampf(lat + (1.0 if rng.randf() < 0.5 - lat * 0.03 else -1.0) * rng.randf_range(4.5, 9.5), -18.0, 18.0)
		# Aus eigener Kraft steigt das Auto kaum: Die Linie fällt in Schwüngen und steigt nur sanft.
		up = clampf(up + rng.randf_range(-6.0, 4.0), -7.0, 9.0)
		if k == LEGS - 2:
			up = maxf(up, -2.0)
		if k == LEGS - 1:
			lat *= 0.35
			up = 2.0
		line.append(Vector3(Track.RAIL_HIGH + 17 + k * 20, lat, up))
	var out: Array = []
	for k in range(1, line.size()):
		for c in 2 + k % 2:
			var p := line[k - 1].lerp(line[k], 0.62 + c * 0.17)
			out.append({"n": p.x, "lat": p.y, "up": p.z, "kind": "coin", "r": 1.9, "got": false})
	for k in range(2, line.size()):
		# Neben der Linie der Münzen steht immer etwas. Wer ihr folgt, kommt knapp vorbei.
		var p := line[k - 1].lerp(line[k], 0.3)
		var way := 1.0 if rng.randf() < 0.5 else -1.0
		if rng.randf() < 0.6:
			var r := rng.randf_range(2.6, 3.8)
			out.append({"n": p.x, "lat": p.y + way * (r + rng.randf_range(4.0, 6.0)), "up": p.z + rng.randf_range(2.0, 7.0), "kind": "rock", "r": r, "got": false})
		else:
			out.append({"n": p.x, "lat": p.y + way * rng.randf_range(9.5, 12.0), "up": p.z + 1.0, "kind": "balloon", "r": 5.0, "got": false})
	# Weiter draußen noch ein paar Felsnadeln, nur wer weit abkommt, trifft sie.
	for k in 10:
		out.append({"n": Track.RAIL_HIGH + 12.0 + k * 13.0, "lat": (26.0 + rng.randf() * 9.0) * (1.0 if k % 2 else -1.0), "up": rng.randf_range(-22.0, 14.0), "kind": "rock", "r": rng.randf_range(3.5, 5.5), "got": false})
	return out


## Wie weit das Auto in einem Hindernis steckt: seitlicher Schub, 0 wenn nichts.
static func push(o: Dictionary, n: float, lat: float, up: float) -> float:
	var r: float = o["r"]
	var along: float = absf(n - o["n"]) * Track.STEP
	if along > r + 1.5:
		return 0.0
	var wide := r
	if o["kind"] == "rock":
		# Nach oben spitz, nach unten breiter
		if up > o["up"] + 0.5:
			return 0.0
		wide = r * clampf(0.45 + (o["up"] - up) * 0.06, 0.45, 1.5)
	elif absf(up - o["up"]) > r + 0.8:
		return 0.0
	wide = wide * sqrt(maxf(1.0 - pow(along / (r + 1.5), 2.0), 0.0)) + BODY
	var off: float = lat - o["lat"]
	return (wide - absf(off)) * (1.0 if off >= 0.0 else -1.0) if absf(off) < wide else 0.0


## Böen über dem Tal: x drückt zur Seite, y hebt oder senkt, in m/s. Hängt nur vom Ort ab, damit es bei allen gleich ist.
## Nach dem Absprung und vor der Landung ist die Luft ruhig.
static func gust(t: Track, s: float) -> Vector2:
	var n := s / Track.STEP - t.main.rail
	var on := smoothstep(Track.RAIL_HIGH + 4.0, Track.RAIL_HIGH + 16.0, n) * (1.0 - smoothstep(-34.0, -18.0, n - t.main.past(Track.RAIL_LOW)))
	if on <= 0.0:
		return Vector2.ZERO
	var at := t.main.rail * 1.7
	# Ruhige Strecken wechseln mit ruppigen: lange Auf- und Abwinde, darüber kurzes Rütteln.
	var rough := 0.35 + 0.65 * smoothstep(-0.2, 0.7, sin(s * 0.031 + at * 2.0))
	var up := sin(s * 0.043 + at) * 2.6 + (sin(s * 0.17 + at) + sin(s * 0.29 + at * 3.0)) * 2.2 * rough
	var out := sin(s * 0.036 + at * 1.3) * 2.4 + sin(s * 0.13 + at * 2.3) * 3.4 * rough
	return Vector2(out, up) * on


func setup(track: Track, list: Array) -> void:
	_track = track
	_list = list
	var base := track.main.rail
	for o: Dictionary in list:
		var node := MeshInstance3D.new()
		node.mesh = mesh(o["kind"])
		var s: float = (base + o["n"]) * Track.STEP
		add_child(node)
		node.global_position = track.global_transform * (track.at(s, o["lat"]) + Vector3.UP * o["up"])
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		match o["kind"]:
			"coin":
				_coins.append(node)
				node.material_override = Kit.glow()
				node.set_meta("o", o)
			"rock":
				node.scale = Vector3(o["r"], 1.0, o["r"])
				node.rotation.y = o["n"]
			"balloon":
				node.scale = Vector3.ONE * o["r"] / 9.0


func _process(_delta: float) -> void:
	var t := Time.get_ticks_msec() * 0.003
	for c in _coins:
		c.visible = not c.get_meta("o")["got"]
		c.rotation.y = t


static func mesh(kind: String) -> ArrayMesh:
	if not _meshes.has(kind):
		_meshes[kind] = Kit.baked("sky_" + kind, make.bind(kind))
	return _meshes[kind]


static func make(kind: String) -> ArrayMesh:
	var k := Kit.new()
	match kind:
		"coin":
			k.use(Kit.PAINT, 0.0, 0.0)
			k.cyl(Vector3.ZERO, 1.0, 1.0, 0.18, 24, GOLD, Vector3(PI / 2, 0, 0))
			k.cyl(Vector3.ZERO, 0.74, 0.74, 0.24, 24, GOLD.darkened(0.12), Vector3(PI / 2, 0, 0))
			k.box(Vector3.ZERO, Vector3(0.16, 0.85, 0.30), GOLD.lightened(0.25))
		"rock":
			# Ursprung an der Spitze, Breite 1 auf halber Höhe
			k.use(Kit.PLASTER, 0.5, 0.0)
			var rng := RandomNumberGenerator.new()
			rng.seed = 5
			var y := 0.0
			var r := 0.35
			while y > -62.0:
				var h := rng.randf_range(3.5, 6.5)
				var wide := minf(r + 0.16, 1.5) + rng.randf_range(-0.06, 0.06)
				k.cyl(Vector3(rng.randf_range(-0.07, 0.07), y - h * 0.5, rng.randf_range(-0.07, 0.07)), wide, r, h, 11, Color(0.47, 0.36, 0.27).lerp(Color(0.58, 0.44, 0.31), rng.randf()))
				r = minf(wide * 1.01, 1.5)
				y -= h
		"balloon":
			var col := Color(0.20, 0.42, 0.50)
			k.use(Kit.CLOTH, 0.0, 0.0)
			k.blob(Vector3.ZERO, Vector3(9.0, 10.0, 9.0), col, 1, 20, 14, 0.0)
			k.blob(Vector3.ZERO, Vector3(9.15, 2.2, 9.15), Color(0.86, 0.72, 0.34), 1, 20, 10, 0.0)
			k.cyl(Vector3(0, -10.0, 0), 2.0, 5.6, 5.0, 20, col.darkened(0.25))
			k.use(Kit.WOOD, 0.3, 0.0).box(Vector3(0, -16.5, 0), Vector3(2.4, 1.9, 2.4), Color(0.40, 0.28, 0.17))
			for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				k.rod(Vector3(q.x * 1.1, -15.5, q.y * 1.1), Vector3(q.x * 1.5, -12.0, q.y * 1.5), 0.07, Color(0.2, 0.16, 0.12), 4)
	return k.mesh()
