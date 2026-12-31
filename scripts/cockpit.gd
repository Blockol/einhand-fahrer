class_name Cockpit
extends Node3D
## Innenraum: sichtbare Teile, anklickbare Bereiche und die Windschutzscheibe.

const WHEEL_POS := Vector3(-0.4, 0.9, -0.43)
const EYE := Vector3(0, 1.3, 0.42)
const MASK := Vector2i(120, 50)
const W_LOW := Vector3(0.72, 0.99, -0.95)
const W_TOP := Vector3(0.58, 1.54, -0.42)
const MOUTH := Vector3(0.47, 0.86, -0.5)
const SEAT := Vector3(0.42, 0.5, -0.12)
## Ausguss des Kanisters beim Eingießen und Ziel im Maul.
const SPOUT := MOUTH + Vector3(0.0, 0.135, 0.12)
const THROAT := MOUTH + Vector3(0.0, -0.035, 0.0)
const LEVER_POS := Vector3(-0.055, 0.55, -0.27)
const BRAKE_POS := Vector3(0.15, 0.6, 0.06)
const KEY_POS := Vector3(0.215, 0.655, -0.43)

var wheel := Node3D.new()
var lever := Node3D.new()
var handbrake := Node3D.new()
var key := Node3D.new()
var _key_label: Label3D
var gas := Node3D.new()
var brake := Node3D.new()
var mouth_flap := Node3D.new()
var nitro := Node3D.new()
var radio_knob := Node3D.new()
var radio_label: Label3D
var gear_label: Label3D
var exit_labels: Array[Label3D] = []
var wheel_icons: Array[MeshInstance3D] = []
var glass: ShaderMaterial
var mirrors: Array[ShaderMaterial] = []
var zones := {}
var totals := Vector3.ZERO

var _speed_label: Label3D
var _fuel_label: Label3D
var _speed_needle := Node3D.new()
var _fuel_needle := Node3D.new()
var _nitro_label: Label3D
var _radio_glow: MeshInstance3D
var _wipers: Array[Node3D] = []
var _img: Image
var _tex: ImageTexture
var _dirty := false
var _wipe_t := 0.0
var _gulp := 0.0
var _dome: StandardMaterial3D
var _stream := MeshInstance3D.new()
var _stream_mat := ShaderMaterial.new()
var _splash := CPUParticles3D.new()
var _flow := 0.0
var _flow_end := 0.0
var _icon_mats: Array[StandardMaterial3D] = []


func _ready() -> void:
	var k := Kit.new()
	var navy := Color(0.13, 0.18, 0.32)
	var black := Color(0.085, 0.10, 0.145)
	var grey := Color(0.2, 0.23, 0.3)
	var green := PlayerCar.GREEN
	# Motorhaube, Armaturenbrett, Boden, Sitze
	k.box(Vector3(0, 0.93, -1.5), Vector3(1.4, 0.05, 1.05), green.lightened(0.12), Vector3(-0.08, 0, 0))
	k.box(Vector3(0, 0.95, -0.74), Vector3(1.5, 0.08, 0.44), grey)
	k.box(Vector3(0, 0.8, -0.63), Vector3(1.5, 0.24, 0.2), black)
	k.box(Vector3(0, 0.66, -0.66), Vector3(1.42, 0.06, 0.2), grey.darkened(0.4))
	k.box(Vector3(0, 0.25, -0.2), Vector3(1.6, 0.04, 1.8), Color(0.06, 0.07, 0.11))
	k.box(Vector3(0, 0.45, -0.98), Vector3(1.6, 0.5, 0.05), Color(0.05, 0.06, 0.09))
	k.box(Vector3(0.05, 0.43, -0.12), Vector3(0.36, 0.34, 0.95), navy)
	k.box(Vector3(LEVER_POS.x, 0.605, -0.26), Vector3(0.035, 0.012, 0.3), Color(0.55, 0.6, 0.7))
	k.box(Vector3(LEVER_POS.x, 0.61, -0.26), Vector3(0.022, 0.012, 0.28), Color(0.03, 0.04, 0.07))
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(s * 0.43, 0.34, 0.22), Vector3(0.52, 0.2, 0.6), Color(0.25, 0.23, 0.27))
		k.box(Vector3(s * 0.78, 0.64, -0.2), Vector3(0.05, 0.72, 1.7), black)
		k.box(Vector3(s * 0.77, 1.0, -0.2), Vector3(0.07, 0.035, 1.6), green)
		var low := Vector3(s * W_LOW.x, W_LOW.y - 0.02, W_LOW.z)
		var top := Vector3(s * W_TOP.x, W_TOP.y, W_TOP.z)
		k.rod(low + Vector3(s * 0.045, 0, 0), top + Vector3(s * 0.045, 0, 0), 0.028, green, 4)
		k.rod(low + Vector3(s * 0.012, 0, 0.03), top + Vector3(s * 0.012, 0, 0.03), 0.022, black, 4)
		k.box(Vector3(s * 0.95, 1.05, -0.68), Vector3(0.22, 0.13, 0.05), black, Vector3(0, -s * 0.25, 0))
		k.box(Vector3(s * 0.8, 1.03, -0.7), Vector3(0.12, 0.04, 0.04), black)
	k.box(Vector3(0, 1.575, 0.15), Vector3(1.5, 0.05, 1.15), Color(0.27, 0.3, 0.35))
	# Deckenlampe, Lüftung, Türgriffe, Fensterkurbeln und Armlehnen
	k.box(Vector3(0, 1.55, -0.2), Vector3(0.32, 0.03, 0.14), black)
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(s * 0.735, 0.86, -0.2), Vector3(0.05, 0.05, 0.6), grey.darkened(0.2))
		k.rod(Vector3(s * 0.74, 0.5, -0.62), Vector3(s * 0.7, 0.58, -0.62), 0.012, Color(0.5, 0.53, 0.58), 5)
		k.box(Vector3(s * 0.43, 0.6, 0.5), Vector3(0.5, 0.6, 0.12), Color(0.2, 0.19, 0.22), Vector3(0.2, 0, 0))
		k.box(Vector3(s * 0.62, 0.99, -0.72), Vector3(0.16, 0.012, 0.1), black)
		for x in 3:
			k.box(Vector3(s * 0.62, 0.998, -0.75 + x * 0.03), Vector3(0.14, 0.006, 0.008), grey)
	k.box(Vector3(0, 0.985, -0.55), Vector3(1.46, 0.03, 0.05), navy.lightened(0.06))
	# Instrumente
	for x: float in [-0.11, 0.09]:
		k.box(Vector3(x, 0.92, -0.53), Vector3(0.15, 0.16, 0.08), grey.lightened(0.08))
		k.cyl(Vector3(x, 0.9, -0.488), 0.066, 0.066, 0.012, 16, Color(0.86, 0.87, 0.85), Vector3(PI / 2, 0, 0))
		k.box(Vector3(x, 0.853, -0.482), Vector3(0.14, 0.045, 0.02), grey)
	k.box(Vector3(0.05, 0.89, -0.48), Vector3(0.02, 0.008, 0.004), Color(0.75, 0.1, 0.1), Vector3(0, 0, -0.5))
	k.box(Vector3(0.13, 0.89, -0.48), Vector3(0.02, 0.008, 0.004), Color(0.1, 0.7, 0.25), Vector3(0, 0, 0.5))
	# Tankmaul
	k.box(MOUTH + Vector3(0, 0.1, -0.02), Vector3(0.46, 0.03, 0.14), navy.lightened(0.05))
	k.box(MOUTH + Vector3(0, -0.095, -0.02), Vector3(0.46, 0.025, 0.12), navy)
	for s: float in [-1.0, 1.0]:
		k.box(MOUTH + Vector3(s * 0.22, 0, -0.02), Vector3(0.025, 0.2, 0.12), navy)
	k.box(MOUTH + Vector3(0, 0, -0.025), Vector3(0.42, 0.18, 0.04), Color(0.01, 0.01, 0.02))
	for i in 6:
		k.tri(MOUTH + Vector3(-0.21 + i * 0.07 - 0.03, -0.085, 0.008), MOUTH + Vector3(-0.21 + i * 0.07 + 0.03, -0.085, 0.008), MOUTH + Vector3(-0.21 + i * 0.07, -0.032, 0.008), Color(0.62, 0.62, 0.6), MOUTH - Vector3(0, 0, 1))
	# Radio
	k.box(Vector3(0.05, 0.745, -0.515), Vector3(0.42, 0.095, 0.06), Color(0.1, 0.1, 0.11))
	k.box(Vector3(0.03, 0.752, -0.483), Vector3(0.2, 0.05, 0.004), Color(0.05, 0.09, 0.07))
	k.box(Vector3(0.22, 0.745, -0.484), Vector3(0.012, 0.08, 0.004), Color(0.4, 0.42, 0.45))
	k.node(self)

	mouth_flap.position = MOUTH + Vector3(0, 0.085, 0.012)
	add_child(mouth_flap)
	var f := Kit.new()
	for i in 6:
		var x := -0.21 + i * 0.07
		f.quad(Vector3(x, 0, 0), Vector3(x + 0.07, 0, 0), Vector3(x + 0.07, -0.105, 0), Vector3(x, -0.105, 0), Color(0.25, 0.29, 0.41), Vector3(0, 0, -1))
		f.tri(Vector3(x, -0.105, 0), Vector3(x + 0.07, -0.105, 0), Vector3(x + 0.035, -0.168, 0), Color(0.25, 0.29, 0.41), Vector3(0, 0, -1))
	f.node(mouth_flap)

	wheel.position = WHEEL_POS
	wheel.rotation.x = -0.35
	add_child(wheel)
	var spin := Node3D.new()
	spin.name = "Spin"
	wheel.add_child(spin)
	var w := Kit.new()
	for i in 10:
		var a := TAU * i / 10
		var b := TAU * (i + 1) / 10
		w.rod(Vector3(cos(a), sin(a), 0) * 0.175, Vector3(cos(b), sin(b), 0) * 0.175, 0.026, Color(0.27, 0.25, 0.245), 6)
	for a: float in [0.1, PI - 0.1, -PI / 2]:
		w.rod(Vector3.ZERO, Vector3(cos(a), sin(a), 0) * 0.17, 0.018, Color(0.28, 0.32, 0.44), 4)
	w.cyl(Vector3(0, 0, 0.01), 0.042, 0.035, 0.04, 6, Color(0.3, 0.34, 0.46), Vector3(PI / 2, 0, 0))
	w.node(spin)

	lever.position = LEVER_POS
	add_child(lever)
	var lv := Kit.new()
	lv.rod(Vector3.ZERO, Vector3(0, 0.17, 0), 0.011, Color(0.7, 0.73, 0.8))
	lv.blob(Vector3(0, 0.19, 0), Vector3(0.034, 0.036, 0.034), Color(0.1, 0.11, 0.16), 2, 8, 5, 0.0)
	lv.node(lever)
	handbrake.position = BRAKE_POS
	add_child(handbrake)
	var hb := Kit.new()
	hb.box(Vector3(0, 0.015, -0.06), Vector3(0.026, 0.026, 0.16), Color(0.5, 0.53, 0.6))
	hb.box(Vector3(0, 0.02, -0.16), Vector3(0.04, 0.044, 0.15), Color(0.09, 0.1, 0.15))
	hb.box(Vector3(0, 0.022, -0.24), Vector3(0.03, 0.03, 0.02), Color(0.9, 0.2, 0.16))
	hb.node(handbrake)

	for d: Array in [[brake, -0.42], [gas, -0.2]]:
		var pedal: Node3D = d[0]
		pedal.position = Vector3(d[1], 0.3, -0.6)
		add_child(pedal)
		var p := Kit.new()
		p.box(Vector3(0, 0.12, 0), Vector3(0.14, 0.26, 0.025), Color(0.15, 0.26, 0.6))
		if pedal == brake:
			for i in 6:
				p.cyl(Vector3(-0.04 + (i % 3) * 0.04, 0.16 + (i / 3) * 0.045, 0.014), 0.012, 0.012, 0.006, 8, Color(0.06, 0.08, 0.2), Vector3(PI / 2, 0, 0))
		else:
			for i in 3:
				p.box(Vector3(0, 0.07 + i * 0.06, 0.014), Vector3(0.11, 0.008, 0.005), Color(0.09, 0.15, 0.4))
		p.node(pedal)

	nitro.position = Vector3(-0.63, 0.86, -0.51)
	add_child(nitro)
	var nk := Kit.new()
	nk.cyl(Vector3.ZERO, 0.035, 0.03, 0.035, 10, Color(0.85, 0.1, 0.1), Vector3(PI / 2, 0, 0))
	nk.node(nitro)
	_nitro_label = _label("", Vector3(0, 0.055, 0.01), 40, Color(1, 0.8, 0.3), nitro)

	var lock := Kit.new()
	lock.box(Vector3(0, 0.01, -0.03), Vector3(0.12, 0.1, 0.05), Color(0.08, 0.09, 0.15))
	lock.cyl(Vector3.ZERO, 0.034, 0.032, 0.02, 12, Color(0.6, 0.62, 0.68), Vector3(PI / 2, 0, 0))
	key.position = KEY_POS
	lock.node(self, key.position)
	add_child(key)
	var kk := Kit.new()
	kk.box(Vector3(0, 0, 0.02), Vector3(0.008, 0.02, 0.03), Color(0.85, 0.8, 0.6))
	kk.box(Vector3(0, 0, 0.05), Vector3(0.014, 0.062, 0.035), Color(0.85, 0.2, 0.14))
	kk.node(key)
	_key_label = _label("START", KEY_POS + Vector3(0.08, 0, 0), 40, Color(1, 0.75, 0.3), self)

	var rk := Kit.new()
	rk.cyl(Vector3.ZERO, 0.02, 0.018, 0.025, 10, Color(0.75, 0.35, 0.12), Vector3(PI / 2, 0, 0))
	rk.node(self, Vector3(-0.115, 0.745, -0.475))
	radio_knob.position = Vector3(0.22, 0.745, -0.475)
	add_child(radio_knob)
	var rs := Kit.new()
	rs.box(Vector3.ZERO, Vector3(0.036, 0.014, 0.02), Color(0.85, 0.86, 0.9))
	rs.node(radio_knob)
	radio_label = _label("", Vector3(0.03, 0.752, -0.478), 26, Color(0.4, 1.0, 0.6), self)

	_speed_label = _label("0", Vector3(-0.11, 0.935, -0.478), 58, Color(0.05, 0.06, 0.1), self)
	_fuel_label = _label("100%", Vector3(0.09, 0.935, -0.478), 50, Color(0.05, 0.06, 0.1), self)
	for d: Array in [[_speed_needle, -0.11], [_fuel_needle, 0.09]]:
		d[0].position = Vector3(d[1], 0.868, -0.474)
		add_child(d[0])
		var n := Kit.new()
		n.box(Vector3(-0.026, 0, 0), Vector3(0.05, 0.007, 0.004), Color(0.95, 0.4, 0.08))
		n.cyl(Vector3.ZERO, 0.014, 0.014, 0.012, 6, Color(0.1, 0.12, 0.18), Vector3(PI / 2, 0, 0))
		n.node(d[0])
	gear_label = _label("D", Vector3(0.065, 0.63, -0.3), 60, Color(1, 0.96, 0.85), self)
	gear_label.rotation.x = -1.1

	for s: float in [-1.0, 1.0]:
		var l := _label("AUSGANG", Vector3(s * 0.75, 0.68, -0.16), 160, Color.WHITE, self)
		l.rotation.y = -s * PI / 2
		exit_labels.append(l)

	_icon_mats = [_flat(Color(0.95, 0.65, 0.12)), _flat(Color(1.0, 0.16, 0.12))]
	var ring := Kit.new()
	for i in 10:
		var a := TAU * i / 10
		var b := TAU * (i + 1) / 10
		ring.rod(Vector3(cos(a), sin(a), 0) * 0.03, Vector3(cos(b), sin(b), 0) * 0.03, 0.006, Color.WHITE, 4)
		ring.box(Vector3(cos(a), sin(a), 0) * 0.039, Vector3(0.009, 0.009, 0.006), Color.WHITE, Vector3(0, 0, a))
	for i in 5:
		var a := TAU * i / 5
		ring.rod(Vector3.ZERO, Vector3(cos(a), sin(a), 0) * 0.028, 0.003, Color.WHITE, 4)
	var ring_mesh := ring.mesh()
	for pos: Vector3 in [Vector3(-0.68, 0.77, -0.5), Vector3(0.7, 0.72, -0.5), Vector3(-0.66, 0.5, -0.22), Vector3(0.66, 0.5, -0.22)]:
		var icon := MeshInstance3D.new()
		icon.mesh = ring_mesh
		icon.position = pos
		icon.rotation.x = -0.4
		icon.visible = false
		add_child(icon)
		wheel_icons.append(icon)

	_dome = _flat(Color.WHITE)
	var bulb := Kit.new()
	bulb.box(Vector3(0, 1.532, -0.2), Vector3(0.26, 0.012, 0.09), Color.WHITE)
	bulb.node(self).material_override = _dome
	_build_glass()
	_build_stream()
	_mirror(Vector3(-0.943, 1.05, -0.652), Vector2(0.19, 0.105), 0.25, Vector2(1.0, 0.62))
	_mirror(Vector3(0.943, 1.05, -0.652), Vector2(0.19, 0.105), -0.25, Vector2(0.38, 0.0))
	for x: float in [-0.35, 0.3]:
		var arm := Node3D.new()
		arm.position = Vector3(x, 1.0, -0.955)
		arm.rotation.x = 0.77
		add_child(arm)
		var ak := Kit.new()
		ak.rod(Vector3.ZERO, Vector3(0, 0.5, -0.01), 0.008, Color(0.1, 0.1, 0.12), 4)
		ak.node(arm)
		arm.visible = false
		_wipers.append(arm)

	# Bereiche: Mitte und halbe Größe. Kleine Bedienteile gewinnen gegen große Flächen.
	zones = {
		"horn": AABB(WHEEL_POS - Vector3(0.055, 0.055, 0.03), Vector3(0.11, 0.11, 0.08)),
		"wheel": AABB(WHEEL_POS - Vector3(0.22, 0.2, 0.06), Vector3(0.44, 0.45, 0.12)),
		"brake": AABB(Vector3(-0.51, 0.27, -0.66), Vector3(0.18, 0.32, 0.14)),
		"gas": AABB(Vector3(-0.29, 0.27, -0.66), Vector3(0.18, 0.32, 0.14)),
		"handbrake": AABB(Vector3(BRAKE_POS.x - 0.05, 0.59, -0.2), Vector3(0.1, 0.24, 0.24)),
		"mouth": AABB(MOUTH - Vector3(0.23, 0.12, 0.05), Vector3(0.46, 0.24, 0.1)),
		"radio": AABB(Vector3(-0.15, 0.71, -0.5), Vector3(0.07, 0.07, 0.05)),
		"volume": AABB(Vector3(0.19, 0.695, -0.5), Vector3(0.065, 0.105, 0.05)),
		"lever": AABB(Vector3(LEVER_POS.x - 0.055, 0.6, -0.4), Vector3(0.11, 0.18, 0.26)),
		"key": AABB(KEY_POS - Vector3(0.055, 0.055, 0.03), Vector3(0.11, 0.1, 0.09)),
		"nitro": AABB(Vector3(-0.68, 0.81, -0.53), Vector3(0.1, 0.1, 0.06)),
		"exit_l": AABB(Vector3(-0.8, 0.35, -0.85), Vector3(0.05, 0.62, 1.4)),
		"exit_r": AABB(Vector3(0.75, 0.35, -0.85), Vector3(0.05, 0.62, 1.4)),
	}


func _mirror(pos: Vector3, size: Vector2, yaw: float, part: Vector2) -> void:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/mirror.gdshader")
	m.set_shader_parameter("range", part)
	var q := QuadMesh.new()
	q.size = size
	var n := MeshInstance3D.new()
	n.mesh = q
	n.material_override = m
	n.position = pos
	n.rotation.y = yaw
	n.layers = 2
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	mirrors.append(m)


func _flat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


func _label(text: String, pos: Vector3, size: int, col: Color, parent: Node3D) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = UI.font()
	l.font_size = size
	l.pixel_size = 0.0006 if size < 100 else 0.0012
	l.modulate = col
	l.outline_size = 0
	l.position = pos
	parent.add_child(l)
	return l


## Benzinstrahl vom Kanister ins Maul, dazu ein paar Spritzer.
func _build_stream() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y in 15:
		var v := y / 14.0
		var p := SPOUT.lerp(THROAT, v)
		p.y = SPOUT.y + (THROAT.y - SPOUT.y) * v * v
		var radius := lerpf(0.017, 0.011, v)
		for x in 9:
			var a := TAU * x / 8.0
			var n := Vector3(cos(a), sin(a) * 0.8, sin(a) * 0.6)
			st.set_uv(Vector2(x / 8.0, v))
			st.set_normal(n.normalized())
			st.add_vertex(p + n * radius)
			if x < 8 and y < 14:
				var i := y * 9 + x
				for q: int in [i, i + 1, i + 9, i + 1, i + 10, i + 9]:
					st.add_index(q)
	_stream.mesh = st.commit()
	_stream_mat.shader = load("res://shaders/fuel.gdshader")
	_stream.material_override = _stream_mat
	_stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stream.visible = false
	add_child(_stream)
	var drop := SphereMesh.new()
	drop.radius = 0.0045
	drop.height = 0.012
	drop.radial_segments = 6
	drop.rings = 3
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.95, 0.62, 0.16)
	m.roughness = 0.1
	drop.material = m
	_splash.mesh = drop
	_splash.amount = 14
	_splash.lifetime = 0.35
	_splash.direction = Vector3(0, 0.6, 1)
	_splash.spread = 38
	_splash.initial_velocity_min = 0.35
	_splash.initial_velocity_max = 0.8
	_splash.gravity = Vector3(0, -5, 0)
	_splash.position = THROAT + Vector3(0, 0.01, 0.02)
	_splash.emitting = false
	add_child(_splash)


func _build_glass() -> void:
	_img = Image.create(MASK.x, MASK.y, false, Image.FORMAT_RGBAH)
	_tex = ImageTexture.create_from_image(_img)
	glass = ShaderMaterial.new()
	glass.shader = load("res://shaders/windshield.gdshader")
	glass.set_shader_parameter("wiped", _tex)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y in 9:
		for x in 13:
			var v := y / 8.0
			var p := W_LOW.lerp(W_TOP, v)
			st.set_uv(Vector2(x / 12.0, v))
			st.add_vertex(Vector3(lerpf(-p.x, p.x, x / 12.0), p.y, p.z))
			if x < 12 and y < 8:
				var i := y * 13 + x
				for q: int in [i, i + 13, i + 1, i + 1, i + 13, i + 14]:
					st.add_index(q)
	var n := MeshInstance3D.new()
	n.mesh = st.commit()
	n.material_override = glass
	add_child(n)


## Trifft der Strahl die Scheibe, kommt (u, v) zurück, sonst (-1, -1).
func glass_uv(from: Vector3, ray: Vector3) -> Vector2:
	var plane := Plane(Vector3(0, W_LOW.y, W_LOW.z), Vector3(1, W_LOW.y, W_LOW.z), Vector3(0, W_TOP.y, W_TOP.z))
	var hit: Variant = plane.intersects_ray(from, ray)
	if hit == null:
		return -Vector2.ONE
	var v: float = (hit.y - W_LOW.y) / (W_TOP.y - W_LOW.y)
	var u: float = hit.x / (2.0 * lerpf(W_LOW.x, W_TOP.x, v)) + 0.5
	return Vector2(u, v) if u >= 0.0 and u <= 1.0 and v >= 0.0 and v <= 1.0 else -Vector2.ONE


func glass_point(uv: Vector2) -> Vector3:
	var p := W_LOW.lerp(W_TOP, uv.y)
	return Vector3((uv.x - 0.5) * 2.0 * p.x, p.y, p.z)


## Ausrichtung einer flach auf der Scheibe liegenden Hand.
static func glass_basis() -> Basis:
	var up := Vector3(0, W_TOP.y - W_LOW.y, W_TOP.z - W_LOW.z).normalized()
	return Basis(Vector3.RIGHT, up, Vector3.RIGHT.cross(up))


func pick(from: Vector3, ray: Vector3) -> Dictionary:
	for id: String in zones:
		if id == "nitro" and not nitro.visible:
			continue
		var hit: Variant = zones[id].intersects_ray(from, ray)
		if hit != null:
			return {"id": id, "pos": hit}
	var uv := glass_uv(from, ray)
	if uv.x >= 0.0:
		return {"id": "glass", "pos": glass_point(uv), "uv": uv}
	# Sonst ruht die Hand auf einer gedachten Fläche im Innenraum.
	for box: AABB in [AABB(Vector3(-0.75, 0.66, -0.7), Vector3(1.5, 0.32, 0.2)), AABB(Vector3(-0.13, 0.3, -0.6), Vector3(0.26, 0.3, 0.9)), AABB(Vector3(-0.8, 0.2, -0.95), Vector3(1.6, 0.07, 1.6))]:
		var hit: Variant = box.intersects_ray(from, ray)
		if hit != null:
			return {"id": "", "pos": hit}
	return {"id": "", "pos": from + ray * 0.8}


func wipe(uv: Vector2, radius := 0.13) -> void:
	var c := Vector2(uv.x * MASK.x, uv.y * MASK.y)
	var r := Vector2(radius * MASK.x * 0.55, radius * MASK.y * 1.3)
	var col := Color(totals.x, totals.y, totals.z)
	for y in range(maxi(int(c.y - r.y), 0), mini(int(c.y + r.y) + 1, MASK.y)):
		for x in range(maxi(int(c.x - r.x), 0), mini(int(c.x + r.x) + 1, MASK.x)):
			if ((Vector2(x, y) - c) / r).length_squared() < 1.0:
				_img.set_pixel(x, y, col)
	_dirty = true


func clean_glass() -> void:
	totals = Vector3.ZERO
	_img.fill(Color(0, 0, 0))
	_dirty = true


## Durchschnittlich verdeckter Anteil, für Tests und Hinweise.
func covered() -> float:
	var sum := 0.0
	for x in range(5, MASK.x, 10):
		for y in range(5, MASK.y, 10):
			var p := _img.get_pixel(x, y)
			sum += clampf(maxf(totals.x - p.r, totals.y - p.g), 0.0, 1.0)
	return sum / 60.0


func update(delta: float, g: Dictionary) -> void:
	# Ohne Wischen soll der Belag nicht endlos weiterzählen, sonst wird Wischen ungenau.
	glass.set_shader_parameter("total", totals)
	glass.set_shader_parameter("light", g["light"])
	_dome.albedo_color = Color(1.0, 0.9, 0.68).lerp(Color(0.5, 0.5, 0.48), smoothstep(0.35, 0.8, g["light"]))
	if _dirty:
		_dirty = false
		_tex.update(_img)
	(wheel.get_node("Spin") as Node3D).rotation.z = -g["steer"]
	var pos: float = g["lever"]
	lever.rotation.x = lerpf(lever.rotation.x, lerpf(-0.55, 0.55, pos), 1.0 - exp(-16.0 * delta))
	handbrake.rotation.x = lerpf(handbrake.rotation.x, g["pull"] * 0.85, 1.0 - exp(-24.0 * delta))
	# Der Strahl wächst vom Ausguss ins Maul und reißt am Ende oben zuerst ab.
	if g["flow"] > 0.0:
		_flow = move_toward(_flow, 1.0, delta * 5.0)
		_flow_end = 0.0
	else:
		_flow_end = move_toward(_flow_end, 1.0, delta * 5.0)
		if _flow_end >= 1.0:
			_flow = 0.0
	_stream.visible = _flow > 0.0
	_splash.emitting = _flow >= 1.0 and _flow_end <= 0.0
	_stream_mat.set_shader_parameter("head", _flow)
	_stream_mat.set_shader_parameter("tail", _flow_end)
	key.rotation.z = -g["key"] * 1.2
	_key_label.visible = not g["engine"]
	gas.rotation.x = -0.45 - g["gas"] * 0.35
	brake.rotation.x = -0.45 - g["brake"] * 0.35
	_gulp += delta * 11.0
	# Beim Trinken schmatzt die Klappe im Takt der Schlucke.
	var open := 0.85 + 0.4 * sin(_gulp) if g["drink"] else (1.2 if g["mouth"] else 0.0)
	mouth_flap.rotation.x = lerpf(mouth_flap.rotation.x, open, 1.0 - exp(-14.0 * delta))
	_speed_label.text = str(int(g["kmh"]))
	_speed_needle.rotation.z = -clampf(g["kmh"] / 150.0, 0.0, 1.0) * PI * 0.85 - 0.2
	_fuel_label.text = "%d%%" % ceili(g["fuel"])
	_fuel_needle.rotation.z = -clampf(g["fuel"] / 100.0, 0.0, 1.0) * PI * 0.85 - 0.2
	gear_label.text = g["gear"]
	nitro.visible = g["has_nitro"]
	_nitro_label.text = g["nitro_text"]
	radio_label.text = g["radio"]
	radio_knob.position.y = lerpf(0.712, 0.778, g["volume"])
	for i in 4:
		wheel_icons[i].visible = g["damage"][i] > 0
		if g["damage"][i] > 0:
			wheel_icons[i].material_override = _icon_mats[g["damage"][i] - 1]
	for l in exit_labels:
		l.modulate = Color(0.85, 0.85, 0.85) if g["handbrake"] else Color(0.5, 0.16, 0.14, g["exit_hint"])
	for a in _wipers:
		a.visible = g["wipers"]
	if g["wipers"]:
		_wipe_t += delta * (1.0 if covered_any() else 0.0)
		var swing := sin(_wipe_t * 3.2)
		for a in _wipers:
			a.rotation.z = swing * 0.9
			if absf(cos(_wipe_t * 3.2)) > 0.25:
				for d: float in [0.18, 0.33, 0.47]:
					var local := a.transform * Vector3(0, d, 0)
					var v := clampf((local.y - W_LOW.y) / (W_TOP.y - W_LOW.y), 0.0, 1.0)
					wipe(Vector2(local.x / (2.0 * lerpf(W_LOW.x, W_TOP.x, v)) + 0.5, v), 0.1)


func covered_any() -> bool:
	return totals != Vector3.ZERO
