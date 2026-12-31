class_name Shop
extends Node3D
## Krimskrams-Schuppen am Straßenrand: Klingel auf der Theke, Glasluke, dahinter ein alter Kauz mit weißem Bart.
## Vorn zeigt nach -X (zum Auto), +Z liegt hinten.

const BELL := Vector3(-0.42, 1.10, -0.52)
const SLIP := Vector3(-0.46, 1.17, 0.50)
const GIVE := Vector3(-0.42, 1.10, 0.0)
const HALF := Vector2(2.15, 2.7)

var _pane := MeshInstance3D.new()
var _man := Node3D.new()
var _head := Node3D.new()
var _jaw := Node3D.new()
var _slip := Node3D.new()
var _slip_text: Label3D
var _lamp := OmniLight3D.new()
var _bell := MeshInstance3D.new()
var _ding := 0.0
var _seen := ""
var _talk := 0.0
var _open := 0.0


func _ready() -> void:
	var look := MeshInstance3D.new()
	look.mesh = Kit.baked("shop", _build)
	add_child(look)
	var k := Kit.new().use(Kit.PLASTER, 0.0, 0.004)
	k.cyl(Vector3.ZERO, 0.05, 0.028, 0.045, 18, Color(0.72, 0.56, 0.20))
	k.cyl(Vector3(0, 0.03, 0), 0.008, 0.008, 0.02, 8, Color(0.85, 0.80, 0.65))
	k.cyl(Vector3(0, -0.028, 0), 0.058, 0.058, 0.012, 18, Color(0.16, 0.12, 0.10))
	_bell.mesh = k.mesh()
	_bell.position = BELL
	add_child(_bell)
	k = Kit.new().use(Kit.GLASS, 0.0, 0.0)
	k.box(Vector3.ZERO, Vector3(0.02, 0.84, 1.56), Color(0.10, 0.12, 0.11))
	k.use(Kit.WOOD, 0.6, 0.004)
	for y: float in [-0.43, 0.0, 0.43]:
		k.box(Vector3(-0.004, y, 0), Vector3(0.035, 0.045, 1.6), Color(0.40, 0.30, 0.20))
	for z: float in [-0.79, 0.0, 0.79]:
		k.box(Vector3(-0.004, 0, z), Vector3(0.035, 0.88, 0.045), Color(0.40, 0.30, 0.20))
	_pane.mesh = k.mesh()
	add_child(_pane)
	_build_man()
	k = Kit.new().use(Kit.PLASTER, 0.0, 0.0)
	k.box(Vector3.ZERO, Vector3(0.26, 0.006, 0.36), Color(0.82, 0.74, 0.55), Vector3(0, 0.12, 0))
	k.node(_slip)
	_slip.position = SLIP
	_slip.rotation.z = 0.95
	_slip.scale = Vector3.ONE * 1.25
	add_child(_slip)
	_slip_text = _label("", Vector3(0, 0.008, 0), 34, Color(0.16, 0.10, 0.07), 0.00085)
	remove_child(_slip_text)
	_slip.add_child(_slip_text)
	_slip_text.rotation = Vector3(-PI / 2, -PI / 2, 0)
	_label("KRIMSKRAMS", Vector3(-0.17, 2.30, 0), 150, Color(0.86, 0.76, 0.52), 0.0021)
	_label("AN- & VERKAUF", Vector3(-0.17, 2.06, 0), 60, Color(0.70, 0.60, 0.42), 0.0018)
	_label("BITTE KLINGELN", Vector3(-0.565, 0.86, -0.42), 40, Color(0.80, 0.72, 0.55), 0.0016)
	_lamp.position = Vector3(0.05, 1.93, 0)
	_lamp.light_color = Color(1.0, 0.72, 0.38)
	_lamp.omni_range = 3.6
	_lamp.light_specular = 0.0
	_lamp.light_energy = 0.0
	add_child(_lamp)


func _label(text: String, at: Vector3, size: int, col: Color, pixel: float) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = UI.font()
	l.font_size = size
	l.pixel_size = pixel
	l.outline_size = 0
	l.modulate = col
	l.position = at
	l.rotation.y = -PI / 2
	add_child(l)
	return l


func bell() -> Vector3:
	return global_transform * BELL


func slip() -> Vector3:
	return global_transform * SLIP


func give() -> Vector3:
	return global_transform * GIVE


## b: Zustand der Bucht (st 0 zu, 1 geht auf, 2 redet), eye: wohin der Kauz schaut
func display(b: Dictionary, frame: Transform3D, eye: Vector3, delta: float, dark: float) -> void:
	global_transform = frame
	var st: int = b["st"]
	_open = move_toward(_open, 1.0 if st > 0 else 0.0, delta / 1.25)
	var slide := smoothstep(0.0, 1.0, _open)
	_pane.position = Vector3(-0.05, 1.50, lerpf(0.0, 1.62, slide))
	# Erst mit etwas Abstand hinter der Theke hochkommen, dann vortreten und die Hände auflegen.
	var up := smoothstep(0.25, 0.74, _open)
	var lean := smoothstep(0.72, 1.0, _open)
	_man.visible = _open > 0.05
	var t := Time.get_ticks_msec() * 0.001
	_man.scale = Vector3.ONE * 1.12
	_man.position = Vector3(lerpf(0.93, 0.50, lean), lerpf(-0.95, -0.13, up) + sin(lean * PI) * 0.05, sin(t * 0.7) * 0.02)
	_man.rotation = Vector3(sin(t * 1.1) * 0.015, 0, sin(t * 0.8) * 0.02)
	if b["say"] != _seen:
		_seen = b["say"]
		_talk = clampf(_seen.length() * 0.055, 0.0, 5.0)
	_talk = maxf(_talk - delta, 0.0)
	var chat := absf(sin(t * 11.0)) * absf(sin(t * 3.7)) if _talk > 0.0 else 0.0
	_jaw.position.y = -0.045 * chat
	# Er schaut einem in die Augen, zuckt aber ab und zu mit dem Kopf.
	var to := _man.to_local(eye) - _head.position
	var yaw := clampf(atan2(-to.x, -to.z) - PI / 2, -0.9, 0.9)
	var tic := 0.35 * signf(sin(t * 2.3)) if fmod(t, 5.3) < 0.28 else 0.0
	_head.rotation = Vector3(0, lerp_angle(_head.rotation.y, yaw + tic, 1.0 - exp(-9.0 * delta)), sin(t * 1.7) * 0.05 + chat * 0.05)
	_slip.visible = st == 2 and b["offer"] != ""
	if _slip.visible:
		_slip_text.text = "AUFTRAG\n%s\n\nEinschlagen?" % Jobs.JOBS[b["offer"]]["title"]
	_ding = maxf(_ding - delta * 3.0, 0.0)
	_bell.scale = Vector3(1.0 + _ding * 0.08, 1.0 - _ding * 0.25, 1.0 + _ding * 0.08)
	_lamp.light_energy = lerpf(1.3, 1.7, dark) * (0.45 + 0.55 * _open)


func ding() -> void:
	_ding = 1.0


func _build_man() -> void:
	add_child(_man)
	var body := MeshInstance3D.new()
	body.mesh = Kit.baked("kauz_body", _man_body)
	_man.add_child(body)
	_head.position = Vector3(-0.02, 1.52, 0)
	_man.add_child(_head)
	var h := MeshInstance3D.new()
	h.mesh = Kit.baked("kauz_head", _man_head)
	_head.add_child(h)
	_head.add_child(_jaw)
	var j := MeshInstance3D.new()
	j.mesh = Kit.baked("kauz_beard", _man_beard)
	_jaw.add_child(j)


## Gesicht zeigt nach -X.
static func _man_head() -> ArrayMesh:
	var k := Kit.new().use(Kit.PLASTER, 0.0, 0.0)
	var skin := Color(0.80, 0.60, 0.48)
	var white := Color(0.86, 0.84, 0.78)
	k.blob(Vector3(0, 0, 0), Vector3(0.125, 0.155, 0.115), skin, 4, 20, 14, 0.05)
	k.blob(Vector3(-0.09, -0.035, 0), Vector3(0.05, 0.06, 0.085), skin.darkened(0.04), 6, 16, 10, 0.05)
	# Knollennase, Ohren, Wangen
	k.blob(Vector3(-0.150, -0.015, 0), Vector3(0.045, 0.036, 0.032), Color(0.80, 0.47, 0.38), 2, 14, 10, 0.08)
	k.blob(Vector3(-0.115, 0.018, 0), Vector3(0.026, 0.042, 0.018), skin, 2, 12, 8, 0.05)
	for z: float in [-1.0, 1.0]:
		k.blob(Vector3(0.01, -0.005, z * 0.118), Vector3(0.022, 0.042, 0.017), skin.darkened(0.08), 3, 12, 8, 0.1)
		k.blob(Vector3(-0.102, -0.030, z * 0.056), Vector3(0.026, 0.026, 0.028), Color(0.82, 0.55, 0.45), 5, 12, 8, 0.05)
		# Aufgerissene, verschieden große Augen
		var big := 0.031 if z > 0.0 else 0.025
		k.blob(Vector3(-0.106, 0.034, z * 0.046), Vector3(0.018, big, big), Color(0.90, 0.88, 0.82), 1, 14, 10, 0.0)
		k.blob(Vector3(-0.121, 0.032, z * 0.043), Vector3(0.006, 0.0115, 0.0115), Color(0.22, 0.42, 0.46), 1, 10, 8, 0.0)
		k.blob(Vector3(-0.1255, 0.032, z * 0.043), Vector3(0.004, 0.0055, 0.0055), Color(0.02, 0.02, 0.02), 1, 10, 8, 0.0)
		# Augenlid und buschige Braue
		k.blob(Vector3(-0.100, 0.052, z * 0.046), Vector3(0.022, 0.016, 0.034), skin.darkened(0.12), 2, 12, 8, 0.05)
		for n in 5:
			var f := (n - 2) / 2.0
			k.blob(Vector3(-0.122 + absf(f) * 0.012, 0.078 + (0.014 if z > 0.0 else 0.0) - f * f * 0.008, z * 0.05 + f * 0.027), Vector3(0.013, 0.013, 0.013), white, n + 3, 10, 7, 0.35)
		# Zottelige Haare an den Seiten
		for n in 7:
			var a := n / 6.0
			k.blob(Vector3(0.02 + a * 0.10, 0.045 - fposmod(n * 0.37, 1.0) * 0.12, z * (0.118 - a * 0.045)), Vector3(0.036, 0.055, 0.032), white.darkened(0.06 * (n % 3)), n + 9, 10, 7, 0.35)
	# Zerbeulter Hut, schief
	var hat := Color(0.50, 0.38, 0.25)
	var lean := Vector3(0.10, 0, -0.10)
	k.use(Kit.LEATHER, 0.7, 0.004)
	k.cyl(Vector3(0.0, 0.098, 0), 0.205, 0.195, 0.014, 26, hat, lean)
	k.cyl(Vector3(0.008, 0.165, 0.006), 0.130, 0.106, 0.125, 22, hat.lightened(0.04), lean)
	k.cyl(Vector3(0.004, 0.118, 0.003), 0.1335, 0.130, 0.030, 22, Color(0.45, 0.16, 0.09), lean)
	return k.mesh()


static func _man_beard() -> ArrayMesh:
	var k := Kit.new().use(Kit.PLASTER, 0.0, 0.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	for n in 46:
		var a := rng.randf_range(-1.0, 1.0)
		var d := pow(rng.randf(), 0.8)
		var wide := lerpf(0.105, 0.028, d)
		var at := Vector3(lerpf(-0.098, -0.075, d) + absf(a) * 0.075, -0.075 - d * 0.235, a * wide)
		var tone := Color(0.90, 0.88, 0.82).darkened(rng.randf() * 0.16)
		k.blob(at, Vector3(0.027, lerpf(0.034, 0.055, d), 0.024), tone, n, 9, 7, 0.3)
	# Schnauzer über dem Mund
	for z: float in [-1.0, 1.0]:
		for n in 5:
			k.blob(Vector3(-0.140 + n * 0.011, -0.058 - n * 0.009, z * (0.014 + n * 0.021)), Vector3(0.020, 0.018, 0.021), Color(0.92, 0.90, 0.85), n + 60, 9, 7, 0.3)
	return k.mesh()


static func _man_body() -> ArrayMesh:
	var k := Kit.new().use(Kit.CLOTH, 0.7, 0.0)
	var shirt := Color(0.58, 0.27, 0.18)
	k.blob(Vector3(0.06, 1.06, 0), Vector3(0.19, 0.33, 0.27), shirt, 3, 20, 12, 0.05)
	k.blob(Vector3(0.05, 1.31, 0), Vector3(0.10, 0.10, 0.11), Color(0.62, 0.41, 0.31), 3, 14, 10, 0.05)
	for z: float in [-1.0, 1.0]:
		# Hosenträger, Ärmel, Hände auf der Theke
		k.box(Vector3(-0.125, 1.12, z * 0.115), Vector3(0.02, 0.36, 0.036), Color(0.24, 0.17, 0.10), Vector3(0, 0, -0.12))
		var pts := PackedVector3Array([Vector3(0.07, 1.27, z * 0.22), Vector3(-0.02, 1.14, z * 0.35), Vector3(-0.22, 1.09, z * 0.40), Vector3(-0.42, 1.08, z * 0.36)])
		k.tube(pts, PackedFloat32Array([0.075, 0.066, 0.055, 0.045]), shirt.lightened(0.03), 14)
		k.blob(Vector3(-0.485, 1.075, z * 0.345), Vector3(0.058, 0.026, 0.045), Color(0.64, 0.42, 0.32), 8, 14, 8, 0.08)
		for n in 4:
			k.rod(Vector3(-0.52, 1.075, z * 0.345 + (n - 1.5) * 0.022), Vector3(-0.585, 1.062, z * 0.345 + (n - 1.5) * 0.029), 0.010, Color(0.64, 0.42, 0.32), 8)
	return k.mesh()


static func _build() -> ArrayMesh:
	var k := Kit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var wood := Color(0.60, 0.48, 0.35)
	var dark := Color(0.30, 0.23, 0.17)
	# Fundament reicht tief, damit es auch am Hang aufsitzt.
	k.use(Kit.PLASTER, 0.0, 0.03).box(Vector3(1.55, -0.85, 0), Vector3(3.5, 2.0, 5.3), Color(0.40, 0.38, 0.34))
	k.use(Kit.PLASTER, 0.0, 0.03).box(Vector3(-0.45, 0.06, 0), Vector3(1.0, 0.12, 4.2), Color(0.44, 0.42, 0.38))
	# Bretterwände, vorn mit Luke von 1,6 m Breite
	k.use(Kit.WOOD, 0.85, 0.008)
	for n in 20:
		var z := -2.5 + n * 0.263
		var col := wood.darkened(rng.randf() * 0.28).lerp(Color(0.42, 0.55, 0.49), 0.45 if rng.randf() < 0.3 else 0.0)
		var tilt := Vector3(rng.randf_range(-0.012, 0.012), 0, 0)
		if absf(z) < 0.80:
			k.box(Vector3(0.0, 0.57, z), Vector3(0.05, 0.90, 0.255), col, tilt)
			k.box(Vector3(0.0, 2.28, z), Vector3(0.05, 0.72, 0.255), col, tilt)
		else:
			k.box(Vector3(0.0, 1.38, z), Vector3(0.05, 2.52, 0.255), col, tilt)
		k.box(Vector3(3.1, 1.25, z), Vector3(0.05, 2.3, 0.255), col.darkened(0.1))
	for sgn: float in [-1.0, 1.0]:
		for n in 12:
			k.box(Vector3(0.14 + n * 0.263, 1.32, sgn * 2.6), Vector3(0.255, 2.45, 0.05), wood.darkened(rng.randf() * 0.3))
	# Innen: dunkle Rückwand mit vollgestopftem Regal
	k.use(Kit.WOOD, 0.4, 0.0).box(Vector3(1.42, 1.4, 0), Vector3(0.04, 1.9, 3.0), dark)
	for y: float in [1.25, 1.62, 1.98]:
		k.box(Vector3(1.25, y, 0), Vector3(0.30, 0.03, 2.8), wood.darkened(0.2))
		k.use(Kit.PAINT, 0.6, 0.006)
		for n in 9:
			var c := Color.from_hsv(rng.randf_range(0.02, 0.16) if rng.randf() < 0.7 else rng.randf_range(0.4, 0.6), rng.randf_range(0.3, 0.65), rng.randf_range(0.45, 0.85))
			var z := -1.2 + n * 0.3 + rng.randf_range(-0.05, 0.05)
			var h := rng.randf_range(0.10, 0.26)
			if rng.randf() < 0.5:
				k.box(Vector3(1.2, y + 0.015 + h * 0.5, z), Vector3(0.14, h, rng.randf_range(0.10, 0.22)), c, Vector3(0, rng.randf_range(-0.4, 0.4), 0))
			else:
				k.cyl(Vector3(1.2, y + 0.015 + h * 0.5, z), rng.randf_range(0.04, 0.075), rng.randf_range(0.03, 0.07), h, 14, c)
		k.use(Kit.WOOD, 0.6, 0.0)
	k.box(Vector3(0.7, 0.2, 0), Vector3(1.4, 0.05, 5.0), dark)
	# Theke und Lukenrahmen
	k.use(Kit.WOOD, 0.8, 0.012)
	k.box(Vector3(-0.22, 0.99, 0), Vector3(0.66, 0.07, 1.95), Color(0.70, 0.51, 0.33))
	k.box(Vector3(-0.50, 0.86, 0), Vector3(0.05, 0.20, 1.86), Color(0.34, 0.25, 0.17))
	for z: float in [-0.84, 0.84]:
		k.box(Vector3(-0.02, 1.48, z), Vector3(0.12, 0.98, 0.09), Color(0.43, 0.31, 0.20))
		k.box(Vector3(-0.30, 0.72, z * 0.95), Vector3(0.42, 0.06, 0.06), Color(0.34, 0.25, 0.17), Vector3(0, 0, -0.85))
	k.box(Vector3(-0.02, 1.96, 0), Vector3(0.14, 0.10, 1.78), Color(0.43, 0.31, 0.20))
	k.box(Vector3(-0.06, 1.965, 1.6), Vector3(0.05, 0.05, 1.7), Color(0.30, 0.22, 0.15))
	k.box(Vector3(-0.06, 1.035, 1.75), Vector3(0.05, 0.05, 1.5), Color(0.30, 0.22, 0.15))
	# Schild
	k.box(Vector3(-0.12, 2.20, 0), Vector3(0.07, 0.62, 2.7), Color(0.34, 0.17, 0.11), Vector3(0.015, 0, 0))
	# Rostiges Wellblechdach mit Vordach
	k.use(Kit.METAL, 1.0, 0.006)
	for n in 30:
		var z := -2.85 + n * 0.197
		var rust := Color(0.46, 0.27, 0.17).lerp(Color(0.42, 0.43, 0.42), rng.randf())
		k.box(Vector3(1.25, 2.86 + 0.018 * (n % 2), z), Vector3(4.7, 0.025, 0.205), rust, Vector3(0, 0, -0.07))
	k.use(Kit.WOOD, 0.8, 0.01)
	for z: float in [-2.45, 2.45]:
		k.rod(Vector3(-0.85, 0.0, z), Vector3(-0.85, 2.95, z), 0.06, wood, 8)
	k.box(Vector3(-0.85, 2.94, 0), Vector3(0.10, 0.12, 5.4), wood.darkened(0.15))
	# Gerümpel: Fass, Reifen, Kisten, Radkappen, Geweih, Milchkanne
	k.use(Kit.PAINT, 0.9, 0.012)
	k.cyl(Vector3(-0.42, 0.56, -1.75), 0.29, 0.29, 0.88, 20, Color(0.22, 0.34, 0.36))
	for y: float in [0.34, 0.78]:
		k.cyl(Vector3(-0.42, y, -1.75), 0.302, 0.302, 0.03, 20, Color(0.19, 0.29, 0.31))
	k.use(Kit.LEATHER, 0.3, 0.0)
	for n in 3:
		k.ring(Vector3(-0.40, 0.22 + n * 0.19, 1.72), 0.27, 0.095, Color(0.085, 0.085, 0.09), Basis(Vector3.RIGHT, PI / 2), 26, 10)
	k.use(Kit.WOOD, 0.9, 0.01)
	k.box(Vector3(-0.36, 0.92, 1.72), Vector3(0.42, 0.26, 0.46), Color(0.42, 0.31, 0.19), Vector3(0, 0.3, 0))
	k.box(Vector3(-0.5, 0.33, -1.15), Vector3(0.4, 0.42, 0.42), Color(0.38, 0.28, 0.18), Vector3(0, -0.2, 0))
	k.use(Kit.METAL, 0.6, 0.003)
	for d: Array in [[1.72, -1.45, 0.17], [1.35, -1.12, 0.12], [1.42, -1.95, 0.14], [2.02, -2.15, 0.13]]:
		k.cyl(Vector3(-0.05, d[0], d[1]), d[2], d[2] * 0.9, 0.035, 22, Color(0.52, 0.53, 0.52), Vector3(0, 0, PI / 2))
		k.cyl(Vector3(-0.075, d[0], d[1]), d[2] * 0.35, d[2] * 0.25, 0.03, 16, Color(0.40, 0.30, 0.22), Vector3(0, 0, PI / 2))
	k.cyl(Vector3(-0.68, 0.33, 0.95), 0.12, 0.12, 0.40, 16, Color(0.50, 0.52, 0.50))
	k.cyl(Vector3(-0.68, 0.58, 0.95), 0.12, 0.07, 0.10, 16, Color(0.50, 0.52, 0.50))
	k.use(Kit.PLASTER, 0.0, 0.0)
	for z: float in [-1.0, 1.0]:
		k.tube(PackedVector3Array([Vector3(-0.10, 2.62, z * 0.03), Vector3(-0.20, 2.76, z * 0.20), Vector3(-0.16, 2.92, z * 0.34), Vector3(-0.22, 3.08, z * 0.32)]), PackedFloat32Array([0.026, 0.022, 0.016, 0.006]), Color(0.70, 0.62, 0.48), 8)
		k.tube(PackedVector3Array([Vector3(-0.19, 2.78, z * 0.21), Vector3(-0.30, 2.90, z * 0.20)]), PackedFloat32Array([0.015, 0.005]), Color(0.70, 0.62, 0.48), 8)
	return k.mesh()
