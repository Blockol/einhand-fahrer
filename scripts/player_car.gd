class_name PlayerCar
extends Node3D
## Außenansicht des Spielerautos mit sichtbaren Umbauten.

const GREEN := Color(0.12, 0.33, 0.19)
const WHEEL_POS: Array[Vector3] = [Vector3(-0.76, 0.33, -1.22), Vector3(0.76, 0.33, -1.22), Vector3(-0.76, 0.33, 1.2), Vector3(0.76, 0.33, 1.2)]

var wheels: Array[MeshInstance3D] = []
var door_labels: Array[Label3D] = []
var _hood := Node3D.new()
var _parts := {}
var _red: StandardMaterial3D
var _worn: StandardMaterial3D


func _ready() -> void:
	var k := Kit.new()
	var g := Kit.new()
	var dark := Cars.DARK
	# Hinter dem Motorraum ein Stück, davor einzelne Wände um den offenen Raum.
	k.prism(PackedVector2Array([Vector2(-0.85, 0.3), Vector2(-0.85, 0.98), Vector2(1.9, 0.98), Vector2(1.96, 0.6), Vector2(1.9, 0.3)]), 0.83, 0.8, GREEN)
	for s: float in [-1.0, 1.0]:
		k.quad(Vector3(s * 0.83, 0.3, -1.93), Vector3(s * 0.83, 0.3, -0.85), Vector3(s * 0.8, 0.97, -0.85), Vector3(s * 0.8, 0.8, -1.88), GREEN, Vector3(0, 0.5, -1.4))
		k.quad(Vector3(s * 0.8, 0.97, -0.85), Vector3(s * 0.8, 0.8, -1.88), Vector3(s * 0.66, 0.8, -1.88), Vector3(s * 0.66, 0.97, -0.85), GREEN, Vector3(0, 0, -1.4))
		k.quad(Vector3(s * 0.66, 0.4, -1.88), Vector3(s * 0.66, 0.4, -0.85), Vector3(s * 0.66, 0.97, -0.85), Vector3(s * 0.66, 0.8, -1.88), Color(0.4, 0.42, 0.48), Vector3(s * 2.0, 0.5, -1.4))
		k.box(Vector3(s * 0.79, 1.06, -0.62), Vector3(0.22, 0.13, 0.08), dark)
		k.box(Vector3(s * 0.825, 0.84, 0.42), Vector3(0.05, 0.04, 0.2), dark)
		for z: float in [-0.72, 0.58]:
			k.box(Vector3(s * 0.815, 0.68, z), Vector3(0.03, 0.56, 0.012), dark)
		for z: float in [-1.22, 1.2]:
			k.cyl(Vector3(s * 0.7, 0.36, z), 0.42, 0.42, 0.29, 10, Color(0.05, 0.06, 0.09), Vector3(0, 0, PI / 2))
		g.box(Vector3(s * 0.5, 0.68, -1.95), Vector3(0.36, 0.16, 0.06), Color(0.93, 0.94, 0.9))
		g.box(Vector3(s * 0.75, 0.68, -1.92), Vector3(0.17, 0.16, 0.12), Color(0.85, 0.42, 0.1))
		for i in 3:
			g.box(Vector3(s * 0.7, 0.86 - i * 0.09, 1.93), Vector3(0.24, 0.09, 0.08), [Color(1.0, 0.1, 0.06), Color(0.9, 0.42, 0.1), Color(0.75, 0.8, 0.88)][i])
	k.box(Vector3(0, 0.6, -1.9), Vector3(1.62, 0.4, 0.08), GREEN)
	k.box(Vector3(0, 0.5, -1.95), Vector3(0.9, 0.05, 0.03), dark)
	k.box(Vector3(0, 0.36, -1.4), Vector3(1.4, 0.06, 1.1), Color(0.35, 0.36, 0.4))
	k.box(Vector3(0, 0.34, -1.93), Vector3(1.72, 0.2, 0.16), dark)
	k.box(Vector3(0, 0.34, 1.93), Vector3(1.72, 0.22, 0.14), dark)
	k.box(Vector3(0, 0.29, 0), Vector3(1.68, 0.16, 1.7), dark)
	k.box(Vector3(0, 0.62, 1.97), Vector3(0.4, 0.12, 0.02), Color(0.85, 0.87, 0.9))
	k.box(Vector3(-0.45, 0.6, -1.65), Vector3(0.3, 0.2, 0.22), Color(0.35, 0.62, 0.82))
	k.box(Vector3(-0.42, 0.6, -1.28), Vector3(0.34, 0.22, 0.32), Color(0.85, 0.45, 0.47))
	k.box(Vector3(0.48, 0.58, -1.1), Vector3(0.16, 0.18, 0.34), Color(0.9, 0.8, 0.5))
	k.box(Vector3(0.42, 0.55, -1.62), Vector3(0.4, 0.18, 0.34), dark)
	# Feinheiten: Zierleisten, Schweller, Dachreling, Antenne, Türgriffe, Heckwischer
	var chrome := Color(0.55, 0.58, 0.6)
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(s * 0.823, 0.62, 0.0), Vector3(0.025, 0.045, 1.72), dark)
		k.box(Vector3(s * 0.823, 0.62, 1.79), Vector3(0.025, 0.045, 0.22), dark)
		k.box(Vector3(s * 0.808, 0.955, 0.3), Vector3(0.03, 0.03, 2.5), chrome)
		k.box(Vector3(s * 0.84, 0.85, 0.42), Vector3(0.02, 0.025, 0.16), chrome)
		k.rod(Vector3(s * 0.58, 1.585, -0.1), Vector3(s * 0.58, 1.585, 1.25), 0.018, dark, 4)
		for z: float in [-0.05, 0.6, 1.2]:
			k.rod(Vector3(s * 0.58, 1.52, z), Vector3(s * 0.58, 1.585, z), 0.014, dark, 4)
		k.box(Vector3(s * 0.5, 0.68, -1.93), Vector3(0.42, 0.22, 0.04), dark)
		k.quad(Vector3(s * 0.675, 1.0, -0.78), Vector3(s * 0.675, 1.09, -0.62), Vector3(s * 0.75, 1.09, -0.62), Vector3(s * 0.75, 1.0, -0.72), dark, Vector3(0, 0.9, 0))
	for x: float in [-0.35, 0.0, 0.35]:
		k.box(Vector3(x, 1.59, 0.58), Vector3(0.05, 0.02, 1.3), dark)
	for y: float in [0.6, 0.66, 0.72]:
		k.box(Vector3(0, y, -1.95), Vector3(0.56, 0.025, 0.03), dark)
	k.rod(Vector3(-0.6, 1.5, -0.1), Vector3(-0.62, 2.15, 0.25), 0.008, dark, 3)
	k.rod(Vector3(0.05, 1.03, 1.9), Vector3(-0.3, 1.2, 1.79), 0.012, dark, 3)
	k.cyl(Vector3(0.5, 0.25, 2.0), 0.035, 0.035, 0.16, 8, chrome, Vector3(PI / 2, 0, 0))
	Cars.cabin(k, -0.9, -0.28, 1.4, 1.9, 0.97, 1.52, 0.79, 0.66, GREEN)
	k.node(self)
	g.node(self, Vector3.ZERO, Kit.glow())
	var halo := ArrayMesh.new()
	Cars.glow_quads(halo, [[Vector3(-0.5, 0.68, -2.08), 0.95, Color(1.0, 0.92, 0.72), -1.0], [Vector3(0.5, 0.68, -2.08), 0.95, Color(1.0, 0.92, 0.72), -1.0], [Vector3(-0.7, 0.86, 2.08), 0.75, Color(1.0, 0.12, 0.06), 1.0], [Vector3(0.7, 0.86, 2.08), 0.75, Color(1.0, 0.12, 0.06), 1.0]])
	var shine := MeshInstance3D.new()
	shine.mesh = halo
	add_child(shine)

	_hood.position = Vector3(0, 0.98, -0.88)
	add_child(_hood)
	var h := Kit.new()
	h.box(Vector3(0, 0, -0.5), Vector3(1.4, 0.035, 1.02), GREEN)
	h.node(_hood)
	set_hood(false)

	for i in 4:
		var w := MeshInstance3D.new()
		w.position = WHEEL_POS[i]
		add_child(w)
		wheels.append(w)
	_red = _overlay(Color(0.9, 0.1, 0.08, 0.6))
	_worn = _overlay(Color(0.95, 0.65, 0.1, 0.3))
	for s: float in [-1.0, 1.0]:
		var l := Label3D.new()
		l.text = "EINSTEIGEN"
		l.font = UI.font()
		l.font_size = 48
		l.pixel_size = 0.0028
		l.position = Vector3(s * 0.87, 0.7, -0.08)
		l.rotation.y = s * PI / 2
		l.outline_size = 12
		add_child(l)
		door_labels.append(l)
	for slot: String in ["engine", "wipers", "plow", "lamps", "nitro"]:
		var m := MeshInstance3D.new()
		add_child(m)
		_parts[slot] = m
	_parts["engine"].position = Vector3(0, 0.4, -1.35)
	_parts["wipers"].position = Vector3(0, 1.0, -0.93)
	_parts["plow"].position = Vector3(0, 0.05, -2.25)
	_parts["lamps"].position = Vector3(0, 1.53, -0.12)
	_parts["nitro"].position = Vector3(0, 1.15, 1.95)
	apply(Parts.default_setup())


func _overlay(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


func set_hood(open: bool) -> void:
	_hood.rotation.x = 0.85 if open else -0.17


func apply(setup: Dictionary) -> void:
	for slot: String in _parts:
		_parts[slot].mesh = Parts.model(setup[slot]) if setup[slot] != "" else null
	# Der Kompressor ragt durch die Haube.
	_parts["engine"].scale = Vector3.ONE * (1.15 if setup["engine"] == "v8k" else 0.95)
	var mesh := Parts.wheel_mesh(setup["wheels"])
	for w in wheels:
		w.mesh = mesh


func show_damage(damage: Array[int]) -> void:
	for i in 4:
		wheels[i].material_overlay = [null, _worn, _red][damage[i]]
		wheels[i].rotation.z = [0.0, 0.04, 0.1][damage[i]]
		wheels[i].position.x = WHEEL_POS[i].x * [1.0, 1.02, 1.07][damage[i]]


func roll(angle: float) -> void:
	for w in wheels:
		w.rotation.x -= angle
