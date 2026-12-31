class_name Station
## Rastplatz neben der Straße: Zapfsäule zum Tanken und Werkstatt für Umbauten.

const PUMP := Vector3(17.5, 0, 14)
const GARAGE := Vector3(24.5, 0, -30)
const GARAGE_HALF := Vector2(5.5, 5.0)


static func build(root: Node3D, track: Track, i: int, local: Vector3, head: float) -> void:
	var n := Node3D.new()
	n.position = local
	n.rotation.y = head
	root.add_child(n)
	var k := Kit.new()
	var g := Kit.new()
	var wall := Color(0.86, 0.83, 0.77)
	var orange := Color(0.85, 0.3, 0.1)
	var concrete := Color(0.62, 0.62, 0.6)

	# Zapfsäule unter dem Dach
	var red := Color(0.62, 0.1, 0.1)
	k.box(PUMP + Vector3(0, 0.95, 0), Vector3(0.7, 1.9, 1.3), red)
	k.box(PUMP + Vector3(0, 0.08, 0), Vector3(1.2, 0.16, 2.4), concrete)
	k.box(PUMP + Vector3(-0.36, 1.35, -0.2), Vector3(0.04, 0.62, 0.7), Cars.DARK)
	k.box(PUMP + Vector3(-0.37, 0.86, -0.2), Vector3(0.06, 0.24, 0.62), Color(0.32, 0.3, 0.28))
	k.box(PUMP + Vector3(-0.41, 0.86, -0.2), Vector3(0.02, 0.05, 0.34), Color(0.02, 0.02, 0.02))
	k.box(PUMP + Vector3(-0.36, 1.35, 0.4), Vector3(0.04, 0.62, 0.36), Color(0.2, 0.17, 0.14))
	for z: float in [-4.5, 4.5]:
		k.box(PUMP + Vector3(0.6, 2.2, z), Vector3(0.45, 4.4, 0.45), Color(0.75, 0.76, 0.78))
	k.box(PUMP + Vector3(-0.5, 4.6, 0), Vector3(8.5, 0.5, 12), Color(0.9, 0.9, 0.9))
	g.box(PUMP + Vector3(-0.5, 4.6, 0), Vector3(8.6, 0.16, 12.1), Color(0.95, 0.15, 0.12))
	g.box(PUMP + Vector3(-1.5, 4.33, 0), Vector3(0.4, 0.06, 6), Color(1, 0.96, 0.85))

	# Kiosk
	var shop := Vector3(30, 0, 14)
	k.box(shop + Vector3(0, 1.7, 0), Vector3(7, 3.4, 13), wall)
	k.box(shop + Vector3(0, 0.6, 0), Vector3(7.1, 1.2, 13.1), orange)
	k.box(shop + Vector3(-3.52, 2.0, 1), Vector3(0.08, 1.2, 8), Cars.GLASS)
	k.box(shop + Vector3(0, 3.6, 0), Vector3(7.6, 0.4, 13.6), Color(0.75, 0.15, 0.13))
	k.box(shop + Vector3(-3.4, 4.6, 0), Vector3(0.25, 1.5, 7), Cars.DARK)
	_text(n, "TANKSTELLE", shop + Vector3(-3.55, 4.6, 0), -PI / 2, 0.0075, Color(1, 0.35, 0.3))
	_text(n, "TANKSTELLE", shop + Vector3(0, 4.4, 6.9), 0.0, 0.0075, Color(1, 0.35, 0.3))

	# Werkstatt, offen zur Anfahrt hin
	var w := GARAGE_HALF.x
	var d := GARAGE_HALF.y
	for s: float in [-1.0, 1.0]:
		k.box(GARAGE + Vector3(s * w, 2.9, 0), Vector3(0.3, 3.2, d * 2), wall)
		k.box(GARAGE + Vector3(s * w, 0.65, 0), Vector3(0.32, 1.3, d * 2), orange)
	k.box(GARAGE + Vector3(0, 2.9, -d), Vector3(w * 2, 3.2, 0.3), wall)
	k.box(GARAGE + Vector3(0, 0.65, -d), Vector3(w * 2, 1.3, 0.32), orange)
	k.box(GARAGE + Vector3(0, 4.6, 0), Vector3(w * 2 + 0.6, 0.3, d * 2 + 0.6), Color(0.3, 0.32, 0.38))
	k.box(GARAGE + Vector3(0, 0.02, 0), Vector3(w * 2, 0.05, d * 2), concrete)
	k.box(GARAGE + Vector3(0, 5.3, d), Vector3(7, 1.2, 0.25), Cars.DARK)
	g.box(GARAGE + Vector3(0, 4.4, 0), Vector3(0.3, 0.05, 6), Color(1, 0.97, 0.88))
	_text(n, "WERKSTATT", GARAGE + Vector3(0, 5.3, d + 0.15), 0.0, 0.0085, Color(1, 0.8, 0.25))
	_text(n, "$1 = 60%\nGeld in den Schlitz", PUMP + Vector3(-0.385, 1.37, -0.2), -PI / 2, 0.0006, Color(0.6, 1, 0.6))
	k.node(n)
	g.node(n, Vector3.ZERO, Kit.glow())
	for l: Array in [[PUMP + Vector3(-1.5, 3.9, 0), 9.0], [GARAGE + Vector3(0, 4.0, 1.0), 11.0]]:
		var lamp := OmniLight3D.new()
		lamp.position = l[0]
		lamp.omni_range = l[1]
		lamp.light_energy = 1.7
		lamp.light_color = Color(1, 0.93, 0.8)
		n.add_child(lamp)

	var frame := Transform3D(Basis(Vector3.UP, head), track.main.pos[i])
	for o: Array in [
			[PUMP, Vector2(0.45, 1.1), "eine Zapfsäule"], [shop, Vector2(3.6, 6.6), "die Tankstelle"],
			[PUMP + Vector3(0.6, 0, -4.5), Vector2(0.25, 0.25), "einen Pfeiler"], [PUMP + Vector3(0.6, 0, 4.5), Vector2(0.25, 0.25), "einen Pfeiler"],
			[GARAGE + Vector3(-w, 0, 0), Vector2(0.2, d), "die Werkstatt"], [GARAGE + Vector3(w, 0, 0), Vector2(0.2, d), "die Werkstatt"],
			[GARAGE + Vector3(0, 0, -d), Vector2(w, 0.2), "die Werkstatt"]]:
		track.obstacles.append({"pos": frame * o[0], "head": head, "half": o[1], "i": i, "name": o[2]})


static func _text(parent: Node3D, text: String, pos: Vector3, yaw: float, size: float, col: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = UI.font()
	l.font_size = 110
	l.pixel_size = size
	l.modulate = col
	l.position = pos
	l.rotation.y = yaw
	parent.add_child(l)
