class_name Slots
extends Node3D
## Automat in der Parkbucht: Knopf drücken, Bilder rollen, Spender aufziehen, Gewinn herausnehmen.

## Bildfolge auf der Walze und wie oft was gewinnt.
const KINDS := ["can", "two", "money"]
const ROLL := 2.8
## Orte am Automaten, vorne zeigt nach -X (zum Auto), rechts im Bild ist +Z.
const FRONT := -0.33
const BUTTON := Vector3(FRONT - 0.03, 0.93, -0.29)
const HANDLE := Vector3(FRONT - 0.05, 1.27, 0.0)
const TRAY := Vector3(FRONT - 0.13, 1.27, 0.0)
## Hierhin schwebt der Gewinn: vor die offene Klappe, zum Auto hin.
const OUT := Vector3(FRONT - 0.47, 1.40, 0.0)
const HALF := Vector2(0.42, 0.62)

var _drawer := Node3D.new()
var _button := MeshInstance3D.new()
var _icons: Array[Node3D] = []
var _text: Label3D
var _lit: StandardMaterial3D
var _button_mat: StandardMaterial3D
var _shine := MeshInstance3D.new()
var _tick := -1


func _ready() -> void:
	var look := MeshInstance3D.new()
	look.mesh = Kit.baked("slots", _build)
	add_child(look)
	_lit = StandardMaterial3D.new()
	_lit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_lit.vertex_color_use_as_albedo = true
	_lit.vertex_color_is_srgb = true
	# Schublade: am unteren Rand angeschlagen, kippt nach vorn auf.
	_drawer.position = Vector3(FRONT - 0.005, 1.13, 0)
	add_child(_drawer)
	var d := MeshInstance3D.new()
	d.mesh = Kit.baked("slots_drawer", _build_drawer)
	_drawer.add_child(d)
	var k := Kit.new().use(Kit.PLASTER, 0.0, 0.0)
	k.box(Vector3(0.012, 0.14, 0), Vector3(0.004, 0.25, 0.66), Color(1.0, 0.92, 0.70))
	_shine.mesh = k.mesh()
	_shine.material_override = _lit
	_drawer.add_child(_shine)
	k = Kit.new().use(Kit.PLASTER, 0.0, 0.0)
	k.cyl(Vector3.ZERO, 0.058, 0.052, 0.03, 8, Color.WHITE, Vector3(0, 0, PI / 2))
	_button.mesh = k.mesh()
	_button.position = BUTTON
	_button_mat = _lit.duplicate()
	_button.material_override = _button_mat
	add_child(_button)
	for n in 5:
		var holder := Node3D.new()
		add_child(holder)
		for kind: String in KINDS:
			var icon := MeshInstance3D.new()
			icon.mesh = _icon(kind)
			icon.material_override = _lit
			holder.add_child(icon)
		_icons.append(holder)
	_text = _label("", Vector3(FRONT - 0.052, 1.475, 0), 40, Color(0.95, 0.88, 0.66))
	_label("▸", Vector3(FRONT - 0.054, 1.62, -0.145), 50, Color(0.9, 0.9, 0.85))
	_label("◂", Vector3(FRONT - 0.054, 1.62, 0.145), 50, Color(0.9, 0.9, 0.85))
	_label("DRÜCKE", Vector3(FRONT - 0.006, 0.93, 0.1), 118, Color(0.72, 0.74, 0.70)).outline_size = 0
	var sign := _label("P  PREISSTOPP", Vector3(-0.25, 3.62, -0.565), 230, Color(0.95, 0.96, 0.92))
	sign.rotation.y = 0.0
	sign.position = Vector3(-0.55, 3.62, -0.60)
	sign.outline_size = 0


func _label(text: String, at: Vector3, size: int, col: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = UI.font()
	l.font_size = size
	l.pixel_size = 0.001
	l.outline_size = 6
	l.modulate = col
	l.position = at
	l.rotation.y = -PI / 2
	add_child(l)
	return l


static func _build() -> ArrayMesh:
	var k := Kit.new()
	var body := Color(0.33, 0.35, 0.47)
	var dark := Color(0.13, 0.14, 0.19)
	k.use(Kit.PLASTER, 0.0, 0.03).box(Vector3(-0.1, 0.07, -0.1), Vector3(1.5, 0.14, 2.1), Color(0.55, 0.54, 0.51))
	k.use(Kit.PAINT, 0.36, 0.035)
	k.box(Vector3(0, 0.98, 0), Vector3(0.62, 1.72, 0.96), body)
	k.box(Vector3(0.05, 1.85, 0), Vector3(0.56, 0.12, 0.92), body.darkened(0.15), Vector3(0, 0, 0.12))
	k.use(Kit.PAINT, 0.3, 0.008)
	k.box(Vector3(-0.31, 0.80, 0), Vector3(0.03, 0.035, 0.98), Color(0.42, 0.50, 0.62))
	k.box(Vector3(-0.312, 0.45, 0.02), Vector3(0.02, 0.58, 0.72), body.lightened(0.06))
	k.use(Kit.METAL, 0.3, 0.004).box(Vector3(-0.328, 0.52, -0.26), Vector3(0.02, 0.09, 0.04), dark)
	# Bildschirm mit dickem Rahmen
	k.use(Kit.PAINT, 0.25, 0.018)
	for y: float in [1.415, 1.805]:
		k.box(Vector3(FRONT - 0.015, y, 0), Vector3(0.09, 0.05, 0.86), Color(0.30, 0.29, 0.25))
	for z: float in [-0.41, 0.41]:
		k.box(Vector3(FRONT - 0.015, 1.61, z), Vector3(0.09, 0.42, 0.05), Color(0.30, 0.29, 0.25))
	k.use(Kit.GLASS, 0.0, 0.0).box(Vector3(FRONT + 0.0, 1.61, 0), Vector3(0.02, 0.38, 0.8), Color(0.02, 0.02, 0.025))
	# Schacht hinter dem Spender
	k.use(Kit.METAL, 0.3, 0.008)
	for y: float in [1.115, 1.392]:
		k.box(Vector3(FRONT + 0.005, y, 0), Vector3(0.05, 0.022, 0.76), dark)
	for z: float in [-0.37, 0.37]:
		k.box(Vector3(FRONT + 0.005, 1.255, z), Vector3(0.05, 0.28, 0.022), dark)
	k.box(Vector3(FRONT + 0.026, 1.255, 0), Vector3(0.012, 0.26, 0.72), Color(0.03, 0.03, 0.035))
	k.cyl(BUTTON + Vector3(0.02, 0, 0), 0.088, 0.082, 0.04, 8, dark, Vector3(0, 0, PI / 2))
	# Mast mit blauem Schild
	k.use(Kit.METAL, 0.35).rod(Vector3(0.12, 0, -0.68), Vector3(0.12, 4.05, -0.68), 0.055, Color(0.36, 0.40, 0.46), 12)
	k.use(Kit.PAINT, 0.25, 0.02).box(Vector3(-0.55, 3.62, -0.66), Vector3(1.75, 0.52, 0.06), Color(0.10, 0.27, 0.55))
	k.use(Kit.PAINT, 0.2, 0.004)
	for y: float in [3.40, 3.84]:
		k.box(Vector3(-0.55, y, -0.627), Vector3(1.66, 0.018, 0.006), Color(0.85, 0.87, 0.85))
	return k.mesh()


static func _build_drawer() -> ArrayMesh:
	var k := Kit.new()
	k.use(Kit.METAL, 0.25, 0.008)
	k.box(Vector3(0, 0.135, 0), Vector3(0.018, 0.25, 0.71), Color(0.60, 0.66, 0.70))
	for z: float in [-0.335, 0.335]:
		k.box(Vector3(0.07, 0.10, z), Vector3(0.14, 0.17, 0.012), Color(0.24, 0.26, 0.32))
	k.box(Vector3(0.07, 0.012, 0), Vector3(0.14, 0.012, 0.66), Color(0.24, 0.26, 0.32))
	# Griff als Bügel
	k.use(Kit.METAL, 0.3, 0.006)
	for y: float in [0.175, 0.215]:
		k.box(Vector3(-0.042, y, 0), Vector3(0.022, 0.014, 0.22), Color(0.30, 0.38, 0.50))
	for z: float in [-0.105, 0.105]:
		k.box(Vector3(-0.026, 0.195, z), Vector3(0.05, 0.054, 0.016), Color(0.30, 0.38, 0.50))
	return k.mesh()


## Flache Bilder für die Walze, von vorn gesehen (Blick nach +X).
static func _icon(kind: String) -> ArrayMesh:
	var k := Kit.new().use(Kit.PLASTER, 0.0, 0.0)
	var bill := func(at: Vector3, turn: float, lift: float) -> void:
		var tf := Transform3D(Basis(Vector3.RIGHT, turn), at + Vector3(-lift, 0, 0))
		k.cyl_like(tf, Vector3(0.002, 0.075, 0.145), Color(0.19, 0.25, 0.19))
		k.cyl_like(tf * Transform3D(Basis.IDENTITY, Vector3(-0.0015, 0, 0)), Vector3(0.002, 0.060, 0.130), Color(0.60, 0.58, 0.43))
		for z: float in [-0.042, 0.0, 0.042]:
			k.cyl(tf * Vector3(-0.0035, 0, z), 0.015, 0.015, 0.002, 6, Color(0.19, 0.25, 0.19), Vector3(turn, 0, PI / 2))
		k.cyl_like(tf * Transform3D(Basis.IDENTITY, Vector3(-0.005, 0, 0)), Vector3(0.002, 0.078, 0.014), Color(0.48, 0.31, 0.18))
	match kind:
		"money":
			bill.call(Vector3.ZERO, 0.08, 0.0)
		"two":
			bill.call(Vector3(0, 0.035, -0.014), -0.12, 0.0)
			bill.call(Vector3(0, -0.035, 0.014), 0.05, 0.007)
		"can":
			var red := Color(0.72, 0.10, 0.08)
			k.box(Vector3(0, -0.012, 0), Vector3(0.002, 0.15, 0.125), red)
			k.box(Vector3(-0.002, -0.012, 0), Vector3(0.002, 0.125, 0.10), red.darkened(0.22))
			k.box(Vector3(-0.003, -0.012, 0), Vector3(0.002, 0.112, 0.088), red.lightened(0.04))
			for t: float in [-0.70, 0.70]:
				k.box(Vector3(-0.005, -0.012, 0), Vector3(0.002, 0.13, 0.014), red.darkened(0.3), Vector3(t, 0, 0))
			k.box(Vector3(0, 0.083, -0.022), Vector3(0.002, 0.014, 0.07), red.darkened(0.1))
			k.box(Vector3(0, 0.07, -0.05), Vector3(0.002, 0.03, 0.014), red.darkened(0.1))
			k.box(Vector3(0, 0.074, 0.042), Vector3(0.002, 0.032, 0.03), Color(0.13, 0.17, 0.21))
	return k.mesh()


static func pick_win(roll: float) -> String:
	return "money" if roll < 0.5 else ("two" if roll < 0.78 else "can")


## Zeigt den Zustand der Bucht b: st 0 bereit, 1 rollt, 2 gewonnen, 3 leer.
func display(b: Dictionary, frame: Transform3D, light: float) -> void:
	transform = frame
	var goal := 21.0 + KINDS.find(b["win"] if b["win"] != "" else "money")
	var p := 1.0
	match int(b["st"]):
		0:
			p = 1.0
		1:
			p = lerpf(1.0, goal, 1.0 - pow(1.0 - clampf(b["t"] / ROLL, 0.0, 1.0), 2.4))
		_:
			p = goal
	var mid := roundi(p)
	if mid != _tick:
		_tick = mid
		if b["st"] == 1:
			Sfx.play("ratchet", -4.0)
	for n in 5:
		var at := mid + n - 2
		var z := (at - p) * 0.265
		var h := _icons[n]
		h.visible = absf(z) < 0.31
		h.position = Vector3(FRONT - 0.03, 1.635, z)
		h.scale = Vector3.ONE * (1.12 if absf(z) < 0.1 else 0.95)
		for q in 3:
			(h.get_child(q) as Node3D).visible = q == posmod(at, 3)
	_text.text = ["DRÜCKE DEN KNOPF", "ROLLEN...", "Öffne den Spender", "außer Betrieb"][int(b["st"])]
	_text.modulate = Color(0.95, 0.35, 0.28) if b["st"] == 3 else Color(0.95, 0.88, 0.66)
	var blink := 0.55 + 0.45 * sin(Time.get_ticks_msec() * 0.006)
	_button_mat.albedo_color = Color(0.20, 0.85, 0.16) * (0.5 + 0.5 * blink) if b["st"] == 0 else Color(0.16, 0.24, 0.13)
	_button.position.x = BUTTON.x + (0.02 if b["st"] == 1 and b["t"] < 0.4 else 0.0)
	_lit.albedo_color = Color.WHITE * (0.75 if b["st"] == 3 else 1.0)
	_shine.visible = b["st"] == 2
	_shine.position.x = -0.026
	_shine.scale = Vector3(1, 1, 1)
	_shine.transparency = 0.35 + 0.4 * blink
	_drawer.rotation.z = lerpf(_drawer.rotation.z, float(b["pull"]) * 0.62, 0.35)


## Griff in Automaten-Koordinaten, wandert beim Aufziehen mit.
func handle() -> Vector3:
	return _drawer.global_transform * Vector3(-0.045, 0.195, 0)
