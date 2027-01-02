class_name Cockpit
extends Node3D
## Innenraum: sichtbare Teile, anklickbare Bereiche und die Windschutzscheibe.

const WHEEL_POS := Vector3(-0.4, 0.9, -0.43)
## Aus den beiden Hüllen macht tools/bake.gd zusätzlich hull, trim, door_l und door_r.
const PIECES := ["van_shell", "van_flap", "van_wheel", "shell", "flap", "wheel", "lever", "handbrake", "brake", "gas", "nitro", "hop", "ride", "key", "slider", "needle"]
const EYE := Vector3(0, 1.3, 0.42)
const MASK := Vector2i(120, 50)
const WIPER_REST := 1.52
const W_LOW := Vector3(0.72, 0.99, -0.95)
const W_TOP := Vector3(0.58, 1.54, -0.42)
const MOUTH := Vector3(0.47, 0.86, -0.5)
const SEAT := Vector3(0.42, 0.5, -0.12)
## Ausguss des Kanisters beim Eingießen und Ziel im Maul.
const SPOUT := MOUTH + Vector3(0.0, 0.135, 0.12)
const THROAT := MOUTH + Vector3(0.0, -0.035, 0.0)
const LEVER_POS := Vector3(-0.055, 0.55, -0.27)
const BRAKE_POS := Vector3(0.15, 0.6, 0.06)
## Instrumententafel: steht vor dem Polster und schaut zum Fahrer hinauf, damit nichts die Anzeigen verdeckt.
const DASH := Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0.9211, -0.3894), Vector3(0, 0.3894, 0.9211)), Vector3(-0.005, 0.893, -0.462))
const DIAL := 0.094
## Farben innen: Petrol, Ruß, fleckiges Creme, brauner Karton. Nur die Instrumente leuchten.
const PETROL := Color(0.265, 0.350, 0.360)
const SOOT := Color(0.165, 0.175, 0.185)
const CREAM := Color(0.66, 0.63, 0.55)
const TAN := Color(0.47, 0.375, 0.275)
## Farben im Einsatzbus: schwarzes Armaturenbrett, silberne Riffeltüren mit Holzkante, graue Velourssitze.
const COAL := Color(0.125, 0.128, 0.135)
const SILVER := Color(0.57, 0.57, 0.56)
const VELOUR := Color(0.50, 0.495, 0.49)
const TRIM := Color(0.62, 0.40, 0.20)
const STRIPE := Color(0.56, 0.055, 0.040)
const VAN_GREY := Color(0.46, 0.485, 0.50)
## Nitro-Knopf oben auf dem Armaturenbrett, rechts neben dem Lenkrad unter der Frontscheibe. So verdeckt ihn nichts.
const NITRO_POS := Vector3(-0.08, 1.022, -0.68)
const HOP_POS := Vector3(0.055, 1.022, -0.68)
const RIDE_POS := Vector3(0.30, 1.018, -0.68)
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
var hop := Node3D.new()
var ride := Node3D.new()
var _hop_label: Label3D
var _ride_label: Label3D
var radio_knob := Node3D.new()
var radio_label: Label3D
var gear_label: Label3D
var exit_labels: Array[Label3D] = []
var wheel_icons: Array[MeshInstance3D] = []
const ICONS: Array[Vector3] = [Vector3(-0.738, 0.80, -0.205), Vector3(0.738, 0.80, -0.205), Vector3(-0.738, 0.80, -0.095), Vector3(0.738, 0.80, -0.095)]
var glass: ShaderMaterial
var pane: MeshInstance3D
var mirrors: Array[ShaderMaterial] = []
var zones := {}
var totals := Vector3.ZERO
## Blütenblätter auf der Scheibe, zählt wie totals immer weiter.
var petals := 0.0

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
var _wipe_left := 0.0
var _wipe_from := 0.0
var _gulp := 0.0
var _dome: StandardMaterial3D
var _stream := MeshInstance3D.new()
var _stream_mat := ShaderMaterial.new()
var _splash := CPUParticles3D.new()
var _flow := 0.0
var _flow_end := 0.0
var _icon_mats: Array[StandardMaterial3D] = []


var car := "wagon"
var _look := {}
## Drehpunkte der Türen, links und rechts. Außen und innen schwingen sie gemeinsam.
var doors: Array[Node3D] = []
var _lid := MeshInstance3D.new()
var _outer: Array[Node3D] = []


## Tauscht die Verkleidung. Alles zum Anfassen bleibt an derselben Stelle, so fährt sich jedes Auto mit denselben Griffen.
func set_car(kind: String) -> void:
	if kind == car:
		return
	car = kind
	var van := car == "van"
	for id: String in _look:
		_look[id].mesh = _mesh_of(("van_" if van else "") + id)
	_lid.mesh = _hood(car)
	_hang()
	for l in exit_labels:
		l.modulate = Color(0.86, 0.85, 0.80) if van else Color(0.80, 0.78, 0.70)


func _hang() -> void:
	for i in 2:
		var at := PlayerCar.hinge(car, i)
		doors[i].position = at
		_look[["door_l", "door_r"][i]].position = -at
		if exit_labels.size() > i:
			exit_labels[i].position = Vector3([-1.0, 1.0][i] * 0.744, 0.80, -0.36) - at
	for i in wheel_icons.size():
		wheel_icons[i].position = ICONS[i] - PlayerCar.hinge(car, i % 2)


## open: links und rechts, 0 zu bis 1 offen.
func swing(open: Vector2) -> void:
	for i in 2:
		doors[i].rotation.y = open[i] * [-1.0, 1.0][i] * PlayerCar.SWING


## Diese Teile gehören zum Bild von innen und blenden beim Einsteigen über.
func hull_layer(layer: int) -> void:
	for q: Node in [_look["hull"], _lid] + _outer:
		if q is VisualInstance3D:
			q.layers = layer
		for d: VisualInstance3D in q.find_children("*", "VisualInstance3D", true, false):
			d.layers = layer


## Alles, was von außen die Karosserie zeigt, muss innen so lange weg.
func show_hull(on: bool) -> void:
	if _look["hull"].visible == on:
		return
	_look["hull"].visible = on
	_lid.visible = on
	for q in _outer:
		q.visible = on


static func _mesh_of(id: String) -> ArrayMesh:
	return Kit.baked("cockpit_" + id, piece.bind(id))


static func _hood(kind: String) -> ArrayMesh:
	return Cars.painted("car_player_hood", VAN_GREY if kind == "van" else PlayerCar.LACK)


func _ready() -> void:
	_put("shell", self)
	_put("hull", self)
	_put("trim", self)
	for i in 2:
		var d := Node3D.new()
		add_child(d)
		doors.append(d)
		_put(["door_l", "door_r"][i], d)
	_hang()
	var lid := _lid
	lid.mesh = _hood(car)
	lid.position = Vector3(0, 0.955, -0.9)
	lid.rotation.x = -0.11
	add_child(lid)

	mouth_flap.position = MOUTH + Vector3(0, 0.085, 0.036)
	add_child(mouth_flap)
	_put("flap", mouth_flap)
	wheel.position = WHEEL_POS
	wheel.rotation.x = -0.35
	add_child(wheel)
	var spin := Node3D.new()
	spin.name = "Spin"
	wheel.add_child(spin)
	_put("wheel", spin)
	lever.position = LEVER_POS
	add_child(lever)
	_put("lever", lever)
	handbrake.position = BRAKE_POS
	add_child(handbrake)
	_put("handbrake", handbrake)
	for d: Array in [[brake, -0.42, "brake"], [gas, -0.2, "gas"]]:
		var pedal: Node3D = d[0]
		pedal.position = Vector3(d[1], 0.3, -0.6)
		add_child(pedal)
		_put(d[2], pedal)
	nitro.position = NITRO_POS
	nitro.rotation.x = -0.05
	add_child(nitro)
	_put("nitro", nitro)
	for d: Array in [["hop", hop, HOP_POS], ["ride", ride, RIDE_POS]]:
		d[1].position = d[2]
		d[1].rotation.x = -0.05
		add_child(d[1])
		_put(d[0], d[1])
	_hop_label = _label("", Vector3(0, 0.055, 0.01), 40, Color(1, 0.8, 0.3), hop)
	_ride_label = _label("", Vector3(0, 0.055, 0.01), 40, Color(1, 0.8, 0.3), ride)
	_nitro_label = _label("", Vector3(0, 0.055, 0.01), 40, Color(1, 0.8, 0.3), nitro)
	key.position = KEY_POS
	add_child(key)
	_put("key", key)
	_key_label = _label("START", KEY_POS + Vector3(0.07, 0, 0), 30, Color(1, 0.75, 0.3), self)
	radio_knob.position = Vector3(0.22, 0.745, -0.475)
	add_child(radio_knob)
	_put("slider", radio_knob)
	radio_label = _label("", Vector3(0.03, 0.752, -0.474), 26, Color(0.45, 1.0, 0.7), self)

	_build_dials()
	gear_label = _label("D", Vector3(0.05, 0.624, -0.3), 60, Color(1, 0.90, 0.68), self)
	gear_label.rotation.x = -1.1

	for s: float in [-1.0, 1.0]:
		var l := _label("AUSGANG", Vector3.ZERO, 36, Color(0.80, 0.78, 0.70), doors[0 if s < 0.0 else 1])
		l.rotation.y = -s * PI / 2
		exit_labels.append(l)
	_hang()

	_icon_mats = [_flat(Color(0.95, 0.65, 0.12)), _flat(Color(1.0, 0.16, 0.12))]
	var ring := Kit.new().use(Kit.PLASTER, 0.0, 0.0)
	for i in 10:
		var a := TAU * i / 10
		var b := TAU * (i + 1) / 10
		ring.rod(Vector3(cos(a), sin(a), 0) * 0.03, Vector3(cos(b), sin(b), 0) * 0.03, 0.006, Color.WHITE, 4)
		ring.box(Vector3(cos(a), sin(a), 0) * 0.039, Vector3(0.009, 0.009, 0.006), Color.WHITE, Vector3(0, 0, a))
	for i in 5:
		var a := TAU * i / 5
		ring.rod(Vector3.ZERO, Vector3(cos(a), sin(a), 0) * 0.028, 0.003, Color.WHITE, 4)
	var ring_mesh := ring.mesh()
	for pos: Vector3 in ICONS:
		# Flach auf der Türverkleidung, vorn und hinten wie die Räder. Schwingt mit der Tür mit.
		var icon := MeshInstance3D.new()
		icon.mesh = ring_mesh
		icon.position = pos
		icon.rotation.y = -signf(pos.x) * PI / 2
		icon.visible = false
		doors[0 if pos.x < 0.0 else 1].add_child(icon)
		wheel_icons.append(icon)
	_hang()

	_dome = _flat(Color.WHITE)
	var bulb := Kit.new()
	bulb.box(Vector3(0, 1.532, -0.2), Vector3(0.26, 0.012, 0.09), Color.WHITE)
	var bulb_node := bulb.node(self)
	bulb_node.material_override = _dome
	_outer.append(bulb_node)
	_build_glass()
	_outer.append(pane)
	_build_stream()
	_mirror(Vector3(-0.943, 1.05, -0.652), Vector2(0.19, 0.105), 0.25, Vector2(1.0, 0.62))
	_mirror(Vector3(0.943, 1.05, -0.652), Vector2(0.19, 0.105), -0.25, Vector2(0.38, 0.0))
	for x: float in [-0.45, 0.10]:
		var arm := Node3D.new()
		arm.position = Vector3(x, 1.0, -0.955)
		arm.rotation = Vector3(0.77, 0, -WIPER_REST)
		add_child(arm)
		var ak := Kit.new().use(Kit.RUBBER, 0.0, 0.003)
		ak.rod(Vector3.ZERO, Vector3(0, 0.5, -0.01), 0.006, Color(0.1, 0.1, 0.1), 8)
		ak.box(Vector3(0, 0.3, -0.012), Vector3(0.012, 0.42, 0.012), Color(0.05, 0.05, 0.05))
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
		"nitro": AABB(NITRO_POS - Vector3(0.065, 0.05, 0.04), Vector3(0.13, 0.115, 0.08)),
		"hop": AABB(HOP_POS - Vector3(0.06, 0.05, 0.04), Vector3(0.12, 0.115, 0.08)),
		"ride": AABB(RIDE_POS - Vector3(0.05, 0.05, 0.04), Vector3(0.10, 0.115, 0.08)),
		"exit_l": AABB(Vector3(-0.8, 0.35, -0.85), Vector3(0.05, 0.62, 1.4)),
		"exit_r": AABB(Vector3(0.75, 0.35, -0.85), Vector3(0.05, 0.62, 1.4)),
	}


## Andenken auf dem Armaturenbrett, jedes hat seinen festen Platz.
const KEEP_AT := [Vector3(0.62, 0.985, -0.66), Vector3(0.40, 0.985, -0.70), Vector3(0.20, 0.985, -0.72), Vector3(-0.64, 0.985, -0.66), Vector3(-0.215, 0.985, -0.72)]
var _keeps: Array[Node3D] = []
var _keep_v := 0.0
var _keep_a := Vector2.ZERO


func show_keeps(list: Array) -> void:
	for n in _keeps:
		n.queue_free()
	_keeps.clear()
	for id: int in list:
		var m := MeshInstance3D.new()
		m.mesh = Kit.baked("keep_%d" % id, Perils._keep.bind(id))
		m.position = KEEP_AT[id]
		m.set_meta("id", id)
		add_child(m)
		_keeps.append(m)


## Deko aus der Werkstatt: Würfel unter dem Dach, Dackel auf dem Armaturenbrett, Lichterkette an der Scheibe.
const DICE_AT := Vector3(0.24, 1.435, -0.37)
const DACHS_AT := Vector3(-0.02, 0.985, -0.70)
const CHAIN_AT := Vector3(0, 1.452, -0.352)
var _deco := {}
var _sway := Vector2.ZERO
var _sway_v := Vector2.ZERO


func show_deco(setup: Dictionary) -> void:
	if _deco.is_empty():
		for d: Array in [["dice", DICE_AT], ["dachs_body", DACHS_AT], ["dachs_head", DACHS_AT + Vector3(0, 0.074, -0.052)], ["chain", CHAIN_AT]]:
			var m := MeshInstance3D.new()
			m.mesh = Parts.model(d[0])
			m.position = d[1]
			add_child(m)
			_deco[d[0]] = m
		var k := Kit.new().use(Kit.PLASTER, 0.0, 0.0)
		for n in range(1, 25, 2):
			var u := n / 24.0
			k.blob(Vector3(lerpf(-0.56, 0.56, u), -0.030 * absf(sin(u * PI * 6.0)) - 0.015, 0.0), Vector3(0.0055, 0.008, 0.0055), Color(1.0, 0.72, 0.34), 1, 10, 7, 0.0)
		k.node(_deco["chain"]).material_override = Kit.glow()
	_deco["dice"].visible = setup["hang"] == "dice"
	_deco["dachs_body"].visible = setup["dash"] == "dachs"
	_deco["dachs_head"].visible = setup["dash"] == "dachs"
	_deco["chain"].visible = setup["string"] == "chain"


## Pendeln und Nicken: eine gedämpfte Feder, angestoßen von Lenken, Bremsen und Rütteln.
func _swing_deco(delta: float, kmh: float, steer: float, push: float) -> void:
	if _deco.is_empty():
		return
	var d := minf(delta, 0.05)
	var goal := Vector2(push * 1.6, steer * kmh * 0.0022)
	_sway_v += ((goal - _sway) * 46.0 - _sway_v * 2.4) * d
	_sway = (_sway + _sway_v * d).limit_length(0.7)
	_deco["dice"].rotation = Vector3(_sway.x, sin(Time.get_ticks_msec() * 0.0007) * 0.3, _sway.y)
	var nod := sin(Time.get_ticks_msec() * 0.0075) * clampf(kmh * 0.0016, 0.0, 0.14)
	_deco["dachs_head"].rotation = Vector3(_sway.x * 0.7 + nod, _sway.y * 0.6, sin(Time.get_ticks_msec() * 0.0052) * clampf(kmh * 0.0008, 0.0, 0.07))


## Sie wippen mit, wenn das Auto bremst, lenkt oder rüttelt.
func _wobble(delta: float, kmh: float, steer: float) -> void:
	var push := clampf((kmh - _keep_v) / maxf(delta, 0.004) * 0.006, -0.22, 0.22)
	_keep_v = kmh
	_swing_deco(delta, kmh, steer, push)
	if _keeps.is_empty():
		return
	_keep_a = _keep_a.lerp(Vector2(push, steer * kmh * 0.0006), 1.0 - exp(-6.0 * delta))
	for m in _keeps:
		var t: float = Time.get_ticks_msec() * 0.001 + m.get_meta("id") * 1.7
		var hum := minf(kmh, 90.0) * 0.00035
		m.rotation = Vector3(_keep_a.x + sin(t * 17.0) * hum, -signf(m.position.x) * 0.35, _keep_a.y + sin(t * 13.0) * hum)


func _put(id: String, parent: Node3D) -> void:
	var n := MeshInstance3D.new()
	n.mesh = _mesh_of(id)
	parent.add_child(n)
	if id in ["shell", "flap", "wheel", "hull", "trim", "door_l", "door_r"]:
		_look[id] = n


## Baut ein Teil des Innenraums. Alter Kombi: schwarzes Leder, Wurzelholz, Chromringe, Cordsitze.
static func piece(id: String) -> ArrayMesh:
	var k := Kit.new()
	var black := SOOT
	var grey := PETROL
	var chrome := Color(0.50, 0.51, 0.51)
	var burl := TAN
	var ivory := Color(0.74, 0.68, 0.52)
	var front := Vector3(PI / 2, 0, 0)
	match id:
		"shell":
			_shell(k, black, grey, chrome, burl, ivory)
		"van_shell":
			_van_shell(k)
		"van_flap":
			k.use(Kit.LEATHER, 0.4, 0.007).box(Vector3(0, -0.05, 0), Vector3(0.43, 0.105, 0.016), COAL.lightened(0.07))
			k.use(Kit.CHROME, 0.2, 0.002).box(Vector3(0, -0.101, 0.004), Vector3(0.43, 0.007, 0.014), chrome)
			k.use(Kit.LEATHER, 0.4, 0.005).box(Vector3(0, -0.03, 0.012), Vector3(0.12, 0.016, 0.014), Color(0.05, 0.05, 0.052))
			k.use(Kit.PAINT, 0.2, 0.001).box(Vector3(0, -0.068, 0.0085), Vector3(0.40, 0.005, 0.002), STRIPE)
			k.use(Kit.LEATHER, 0.5)
			for i in 6:
				k.cyl(Vector3(-0.175 + i * 0.07, -0.132, 0), 0.003, 0.021, 0.058, 12, ivory)
		"van_wheel":
			# Großer dünner Kranz, breite flache Speichen, rechteckige Nabe mit rotem Schild
			k.use(Kit.LEATHER, 0.4, 0.02)
			k.ring(Vector3.ZERO, 0.182, 0.0125, COAL.darkened(0.35), Basis.IDENTITY, 52, 12)
			for sgn: float in [-1.0, 1.0]:
				k.tube(PackedVector3Array([Vector3(sgn * 0.03, -0.020, -0.002), Vector3(sgn * 0.09, -0.030, -0.004), Vector3(sgn * 0.14, -0.036, -0.004), Vector3(sgn * 0.176, -0.040, 0)]), PackedFloat32Array([0.036, 0.028, 0.021, 0.014]), COAL, 12)
			k.box(Vector3(0, -0.012, 0.004), Vector3(0.150, 0.094, 0.044), COAL.lightened(0.05))
			k.box(Vector3(0, -0.012, 0.024), Vector3(0.118, 0.066, 0.012), COAL.darkened(0.25))
			k.use(Kit.CHROME, 0.1, 0.002).box(Vector3(0, -0.012, 0.0305), Vector3(0.056, 0.024, 0.003), chrome)
			k.use(Kit.PAINT, 0.1, 0.001).box(Vector3(0, -0.012, 0.0322), Vector3(0.049, 0.017, 0.002), STRIPE)
			k.use(Kit.LEATHER, 0.5).cyl(Vector3(0, 0, -0.05), 0.03, 0.040, 0.09, 16, COAL, front)
			# Langer Hebel an der Lenksäule
			k.use(Kit.CHROME, 0.15).rod(Vector3(0.03, 0.02, -0.06), Vector3(0.125, 0.118, -0.045), 0.0055, chrome, 10)
			k.use(Kit.LEATHER, 0.3).blob(Vector3(0.130, 0.123, -0.045), Vector3(0.012, 0.012, 0.012), COAL.darkened(0.3), 1, 12, 8, 0.0)
		"flap":
			k.use(Kit.PANEL, 1.0, 0.007).box(Vector3(0, -0.05, 0), Vector3(0.43, 0.105, 0.016), CREAM)
			k.use(Kit.CHROME, 0.2, 0.002).box(Vector3(0, -0.101, 0.004), Vector3(0.43, 0.007, 0.014), chrome)
			k.box(Vector3(0, -0.03, 0.012), Vector3(0.09, 0.014, 0.012), chrome)
			k.use(Kit.LEATHER, 0.5)
			for i in 6:
				k.cyl(Vector3(-0.175 + i * 0.07, -0.132, 0), 0.003, 0.021, 0.058, 12, ivory)
		"wheel":
			k.use(Kit.PANEL, 0.6, 0.02)
			k.ring(Vector3.ZERO, 0.175, 0.0145, PETROL, Basis.IDENTITY, 48, 12)
			for a: float in [0.0, PI]:
				k.tube(PackedVector3Array([Vector3(cos(a) * 0.05, -0.006, 0.0), Vector3(cos(a) * 0.11, -0.012, -0.004), Vector3(cos(a) * 0.172, -0.004, 0)]), PackedFloat32Array([0.022, 0.016, 0.011]), PETROL.darkened(0.15), 10)
			k.tube(PackedVector3Array([Vector3(0, -0.02, -0.005), Vector3(0, -0.1, -0.006), Vector3(0, -0.172, 0)]), PackedFloat32Array([0.020, 0.014, 0.011]), PETROL.darkened(0.15), 10)
			k.box(Vector3(0, 0, 0.004), Vector3(0.15, 0.078, 0.034), SOOT)
			k.use(Kit.CHROME, 0.1, 0.002)
			for y: float in [-0.029, 0.029]:
				k.box(Vector3(0, y, 0.0215), Vector3(0.118, 0.0035, 0.003), chrome)
			k.cyl(Vector3(0, 0, 0.022), 0.013, 0.012, 0.005, 16, chrome, front)
			k.use(Kit.LEATHER, 0.5).cyl(Vector3(0, 0, -0.05), 0.03, 0.038, 0.09, 16, black, front)
		"lever":
			k.use(Kit.CHROME, 0.12).rod(Vector3.ZERO, Vector3(0, 0.165, 0), 0.0085, chrome, 12)
			k.use(Kit.LEATHER, 0.5).cyl(Vector3(0, 0.07, 0), 0.035, 0.012, 0.05, 16, black)
			k.blob(Vector3(0, 0.19, 0), Vector3(0.028, 0.034, 0.028), Color(0.08, 0.075, 0.075), 2, 18, 12, 0.0)
			k.use(Kit.CHROME).cyl(Vector3(0, 0.16, 0), 0.015, 0.018, 0.01, 14, chrome)
		"handbrake":
			k.use(Kit.CHROME, 0.2, 0.005).box(Vector3(0, 0.015, -0.06), Vector3(0.02, 0.022, 0.16), chrome)
			k.use(Kit.LEATHER, 0.5, 0.012)
			k.tube(PackedVector3Array([Vector3(0, 0.02, -0.085), Vector3(0, 0.024, -0.12), Vector3(0, 0.021, -0.17), Vector3(0, 0.024, -0.215), Vector3(0, 0.022, -0.235)]), PackedFloat32Array([0.016, 0.021, 0.0185, 0.021, 0.015]), black, 14)
			k.use(Kit.PAINT, 0.1, 0.004).cyl(Vector3(0, 0.022, -0.243), 0.010, 0.009, 0.02, 14, Color(0.62, 0.08, 0.05), front)
		"brake", "gas":
			var w := 0.15 if id == "brake" else 0.105
			var h := 0.15 if id == "brake" else 0.25
			k.use(Kit.CHROME, 0.3, 0.008).box(Vector3(0, 0.12, -0.004), Vector3(w, h, 0.016), Color(0.5, 0.49, 0.47))
			k.use(Kit.RUBBER, 0.0, 0.01).box(Vector3(0, 0.12, 0.006), Vector3(w - 0.014, h - 0.014, 0.016), Color(0.20, 0.195, 0.19))
			for i in (5 if id == "brake" else 8):
				k.box(Vector3(0, 0.12 - h * 0.5 + 0.028 + i * 0.0265, 0.016), Vector3(w - 0.034, 0.010, 0.009), Color(0.30, 0.29, 0.28))
			k.use(Kit.METAL, 0.4).rod(Vector3(0, 0.12, -0.01), Vector3(0, 0.3, -0.14), 0.012, Color(0.25, 0.24, 0.23), 8)
		"nitro":
			k.use(Kit.CHROME).cyl(Vector3(0, 0, -0.008), 0.044, 0.042, 0.02, 20, chrome, front)
			k.use(Kit.PAINT).cyl(Vector3.ZERO, 0.035, 0.03, 0.035, 20, Color(0.65, 0.07, 0.05), front)
		"hop":
			k.use(Kit.CHROME).cyl(Vector3(0, 0, -0.008), 0.044, 0.042, 0.02, 20, chrome, front)
			k.use(Kit.PAINT).cyl(Vector3.ZERO, 0.035, 0.03, 0.035, 20, Color(0.85, 0.58, 0.05), front)
		"ride":
			k.use(Kit.METAL, 0.3, 0.004).box(Vector3(0, 0, -0.01), Vector3(0.062, 0.05, 0.012), Color(0.20, 0.20, 0.20))
			k.use(Kit.CHROME).rod(Vector3(0, 0, -0.005), Vector3(0, 0.012, 0.045), 0.007, chrome, 10)
			k.cyl(Vector3(0, 0.013, 0.05), 0.011, 0.009, 0.018, 12, chrome, front)
		"key":
			k.use(Kit.CHROME, 0.1, 0.003).box(Vector3(0, 0, 0.02), Vector3(0.006, 0.016, 0.03), Color(0.72, 0.66, 0.48))
			k.use(Kit.LEATHER, 0.5, 0.01).box(Vector3(0, 0, 0.05), Vector3(0.012, 0.058, 0.034), Color(0.62, 0.13, 0.08))
			k.use(Kit.CHROME).ring(Vector3(0, -0.036, 0.055), 0.013, 0.0016, chrome, Basis(Vector3.UP, PI / 2), 18, 6)
		"slider":
			k.use(Kit.CHROME, 0.0, 0.004).box(Vector3.ZERO, Vector3(0.036, 0.014, 0.02), chrome)
		"needle":
			k.use(Kit.PAINT, 0.0, 0.0).box(Vector3(-0.026, 0, 0), Vector3(0.05, 0.0035, 0.002), Color(0.95, 0.30, 0.06))
			k.use(Kit.LEATHER, 0.5).cyl(Vector3.ZERO, 0.009, 0.008, 0.006, 14, black, front)
	return k.mesh()


static func _shell(k: Kit, black: Color, grey: Color, chrome: Color, burl: Color, ivory: Color) -> void:
	var front := Vector3(PI / 2, 0, 0)
	# Kotflügel links und rechts der Haube
	k.use(Kit.PAINT, 0.5, 0.03)
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(s * 0.77, 0.875, -1.42), Vector3(0.09, 0.06, 1.1), PlayerCar.LACK, Vector3(-0.09, 0, 0))
	# Armaturenbrett: gepolsterte Oberseite, Holzblende, Lederunterteil
	k.use(Kit.LEATHER, 0.5, 0.035)
	k.use(Kit.PANEL, 0.8, 0.035)
	k.box(Vector3(0, 0.945, -0.765), Vector3(1.52, 0.08, 0.41), PETROL)
	k.tube(PackedVector3Array([Vector3(-0.75, 0.962, -0.575), Vector3(-0.3, 0.968, -0.572), Vector3(0.2, 0.968, -0.572), Vector3(0.75, 0.960, -0.575)]), PackedFloat32Array([0.026, 0.028, 0.028, 0.026]), PETROL, 14)
	k.box(Vector3(0, 0.8, -0.64), Vector3(1.52, 0.27, 0.2), PETROL.darkened(0.12))
	k.box(Vector3(0, 0.665, -0.63), Vector3(1.46, 0.07, 0.26), SOOT)
	# Flache Blende hinter dem Lenkrad
	k.use(Kit.PANEL, 1.0, 0.008).box(Vector3(-0.47, 0.876, -0.545), Vector3(0.50, 0.115, 0.03), TAN)
	# Gehäuse der Instrumente mit brauner Tafel und kurzer Blende darüber
	var tilt := DASH.basis.get_euler()
	k.use(Kit.PANEL, 0.9, 0.018).box(DASH * Vector3(0, -0.006, -0.040), Vector3(0.400, 0.176, 0.075), PETROL.darkened(0.2), tilt)
	k.use(Kit.PANEL, 1.0, 0.006).box(DASH * Vector3(0, -0.004, -0.002), Vector3(0.372, 0.156, 0.010), TAN, tilt)
	k.use(Kit.METAL, 0.3, 0.0)
	for x: float in [-0.176, 0.0, 0.176]:
		for y: float in [-0.071, 0.063]:
			k.cyl(DASH * Vector3(x, y, 0.004), 0.0042, 0.0042, 0.003, 12, Color(0.40, 0.39, 0.36), front + tilt)
	# Lüftungen
	for x: float in [-0.68, 0.72]:
		k.use(Kit.LEATHER, 0.5, 0.006).box(Vector3(x, 0.885, -0.53), Vector3(0.075, 0.1, 0.02), Color(0.05, 0.05, 0.05))
		for n in 5:
			k.box(Vector3(x, 0.847 + n * 0.019, -0.518), Vector3(0.066, 0.005, 0.014), Color(0.36, 0.34, 0.29), Vector3(0.5, 0, 0))
	# Ringe der Instrumente, die leuchtenden Blätter baut _build_dials
	for x: float in [-DIAL, DIAL]:
		k.use(Kit.PANEL, 0.3, 0.0).cyl(DASH * Vector3(x, 0, 0.004), 0.076, 0.076, 0.012, 40, SOOT, front + tilt)
		k.use(Kit.METAL, 0.35, 0.0).ring(DASH * Vector3(x, 0, 0.012), 0.0745, 0.0052, Color(0.42, 0.41, 0.38), DASH.basis, 44, 10)
	# Mittelkonsole mit Holz, Teppichboden, Schaltkulisse
	k.use(Kit.LEATHER, 0.5, 0.03)
	k.use(Kit.PANEL, 0.7, 0.03)
	k.box(Vector3(0.05, 0.43, -0.12), Vector3(0.37, 0.34, 0.95), PETROL.darkened(0.25))
	k.use(Kit.PANEL, 1.0, 0.005).box(Vector3(0.05, 0.6, -0.25), Vector3(0.3, 0.014, 0.42), TAN.darkened(0.12))
	k.use(Kit.CHROME, 0.2, 0.004).box(Vector3(LEVER_POS.x, 0.605, -0.26), Vector3(0.044, 0.012, 0.31), chrome)
	k.use(Kit.LEATHER, 0.5, 0.004).box(Vector3(LEVER_POS.x, 0.611, -0.26), Vector3(0.026, 0.006, 0.28), Color(0.02, 0.02, 0.02))
	k.use(Kit.CARPET)
	k.box(Vector3(0, 0.25, -0.2), Vector3(1.6, 0.04, 1.8), Color(0.30, 0.32, 0.34))
	k.box(Vector3(0, 0.45, -0.98), Vector3(1.6, 0.5, 0.05), Color(0.13, 0.12, 0.115))
	k.use(Kit.RUBBER, 0.0, 0.012)
	k.box(Vector3(-0.34, 0.275, -0.35), Vector3(0.46, 0.02, 0.5), Color(0.18, 0.18, 0.18))
	for n in 7:
		k.box(Vector3(-0.34, 0.288, -0.54 + n * 0.06), Vector3(0.4, 0.008, 0.02), Color(0.24, 0.24, 0.24))
	# Sitze aus Cord mit Wülsten
	var cloth := Color(0.34, 0.40, 0.43)
	for s: float in [-1.0, 1.0]:
		k.use(Kit.TWEED, 0.0, 0.07)
		k.box(Vector3(s * 0.45, 0.36, 0.2), Vector3(0.5, 0.2, 0.6), cloth)
		for x in 5:
			k.tube(PackedVector3Array([Vector3(s * 0.45 - 0.18 + x * 0.09, 0.44, 0.45), Vector3(s * 0.45 - 0.18 + x * 0.09, 0.462, 0.2), Vector3(s * 0.45 - 0.18 + x * 0.09, 0.44, -0.06), Vector3(s * 0.45 - 0.18 + x * 0.09, 0.36, -0.105)]), PackedFloat32Array([0.045, 0.047, 0.045, 0.03]), cloth.lightened(0.05), 10)
		k.box(Vector3(s * 0.45, 0.68, 0.56), Vector3(0.44, 0.66, 0.16), cloth, Vector3(0.16, 0, 0))
		# Lederwangen mit Keder an Lehne und Sitzfläche
		k.use(Kit.LEATHER, 0.5, 0.03)
		for e: float in [-1.0, 1.0]:
			k.box(Vector3(s * 0.45 + e * 0.232, 0.68, 0.55), Vector3(0.055, 0.68, 0.19), SOOT, Vector3(0.16, 0, 0))
			k.box(Vector3(s * 0.45 + e * 0.236, 0.385, 0.2), Vector3(0.05, 0.2, 0.62), SOOT)
		# A-Säulen
		var low := Vector3(s * W_LOW.x, W_LOW.y - 0.03, W_LOW.z)
		var top := Vector3(s * W_TOP.x, W_TOP.y + 0.01, W_TOP.z)
		k.use(Kit.PAINT, 0.45)
		k.tube(PackedVector3Array([low + Vector3(s * 0.05, 0, 0), top + Vector3(s * 0.05, 0, 0)]), PackedFloat32Array([0.034, 0.034]), PlayerCar.LACK.darkened(0.2), 12)
		k.use(Kit.LEATHER, 0.5)
		k.tube(PackedVector3Array([low + Vector3(s * 0.018, 0, 0.035), low.lerp(top, 0.5) + Vector3(s * 0.018, 0.008, 0.035), top + Vector3(s * 0.018, 0, 0.035)]), PackedFloat32Array([0.031, 0.027, 0.03]), SOOT.darkened(0.25), 12)
		# Außenspiegel
		k.use(Kit.PAINT, 0.35, 0.03)
		k.box(Vector3(s * 0.945, 1.05, -0.69), Vector3(0.225, 0.14, 0.07), PlayerCar.LACK, Vector3(0, -s * 0.25, 0))
		k.use(Kit.CHROME, 0.2, 0.008)
		k.box(Vector3(s * 0.943, 1.05, -0.659), Vector3(0.207, 0.122, 0.012), chrome, Vector3(0, -s * 0.25, 0))
		k.use(Kit.METAL, 0.3, 0.012).box(Vector3(s * 0.82, 1.015, -0.71), Vector3(0.12, 0.035, 0.05), Color(0.35, 0.36, 0.35))
		# Sonnenblenden
		k.use(Kit.PANEL, 1.0, 0.012).box(Vector3(s * 0.31, 1.535, -0.3), Vector3(0.5, 0.022, 0.17), CREAM, Vector3(-0.1, 0, 0))
	_rear(k, chrome)
	# Himmel, Dachholm und Lampe
	# Naht auf dem Polster, Falze und Kleinkram auf dem Armaturenbrett
	k.use(Kit.PLASTER, 0.0, 0.0)
	for n in 66:
		k.box(Vector3(-0.72 + n * 0.0222, 0.9862, -0.625), Vector3(0.012, 0.0022, 0.0022), Color(0.36, 0.45, 0.47))
	k.box(Vector3(0.50, 0.989, -0.70), Vector3(0.21, 0.004, 0.13), Color(0.80, 0.74, 0.58), Vector3(0, 0.35, 0))
	k.box(Vector3(0.485, 0.994, -0.695), Vector3(0.10, 0.004, 0.13), Color(0.70, 0.66, 0.50), Vector3(0.02, 0.38, 0.05))
	k.box(Vector3(0.485, 0.9965, -0.695), Vector3(0.012, 0.001, 0.12), Color(0.60, 0.16, 0.10), Vector3(0.02, 0.62, 0.05))
	k.use(Kit.CHROME, 0.2, 0.003).box(Vector3(0.05, 0.665, -0.498), Vector3(0.17, 0.045, 0.012), chrome.darkened(0.25))
	k.use(Kit.LEATHER, 0.4, 0.003).box(Vector3(0.05, 0.665, -0.492), Vector3(0.155, 0.032, 0.008), Color(0.10, 0.09, 0.085))
	k.use(Kit.FELT, 0.0, 0.03)
	k.box(Vector3(0, 1.585, 0.15), Vector3(1.5, 0.05, 1.2), Color(0.29, 0.30, 0.30))
	k.use(Kit.LEATHER, 0.5, 0.02)
	k.box(Vector3(0, 1.553, -0.43), Vector3(1.24, 0.04, 0.07), SOOT.darkened(0.25))
	k.use(Kit.CHROME, 0.2, 0.01).box(Vector3(0, 1.55, -0.2), Vector3(0.3, 0.025, 0.13), chrome)
	# Tankmaul: Lederrahmen, dunkler Rachen, Zähne
	k.use(Kit.PANEL, 0.8, 0.014)
	var gum := Color(0.16, 0.05, 0.045)
	k.box(MOUTH + Vector3(0, 0.105, -0.03), Vector3(0.5, 0.032, 0.12), PETROL.darkened(0.12))
	k.box(MOUTH + Vector3(0, -0.1, -0.03), Vector3(0.5, 0.03, 0.12), PETROL.darkened(0.12))
	for s: float in [-1.0, 1.0]:
		k.box(MOUTH + Vector3(s * 0.235, 0, -0.03), Vector3(0.03, 0.22, 0.12), PETROL.darkened(0.12))
	k.box(MOUTH + Vector3(0, 0, -0.05), Vector3(0.45, 0.19, 0.04), Color(0.035, 0.012, 0.012))
	k.tube(PackedVector3Array([MOUTH + Vector3(-0.21, -0.083, -0.012), MOUTH + Vector3(0, -0.086, -0.004), MOUTH + Vector3(0.21, -0.083, -0.012)]), PackedFloat32Array([0.016, 0.017, 0.016]), gum, 10)
	for i in 5:
		k.cyl(MOUTH + Vector3(-0.14 + i * 0.07, -0.055, -0.006), 0.021, 0.003, 0.058, 12, ivory)
	k.use(Kit.CHROME, 0.25, 0.002)
	for y: float in [0.092, -0.088]:
		k.box(MOUTH + Vector3(0, y, 0.031), Vector3(0.47, 0.004, 0.004), chrome)
	# Radio
	k.use(Kit.LEATHER, 0.5, 0.008).box(Vector3(0.05, 0.745, -0.52), Vector3(0.42, 0.098, 0.07), Color(0.07, 0.07, 0.07))
	k.use(Kit.CHROME, 0.2, 0.002)
	for y: float in [0.698, 0.791]:
		k.box(Vector3(0.05, y, -0.484), Vector3(0.41, 0.004, 0.004), chrome)
	k.box(Vector3(0.03, 0.752, -0.486), Vector3(0.212, 0.058, 0.004), chrome)
	k.use(Kit.GLASS, 0.0, 0.0).box(Vector3(0.03, 0.752, -0.483), Vector3(0.2, 0.048, 0.004), Color(0.05, 0.12, 0.10))
	k.use(Kit.LEATHER, 0.5, 0.0).box(Vector3(0.22, 0.745, -0.484), Vector3(0.008, 0.08, 0.004), Color(0.3, 0.3, 0.3))
	k.use(Kit.CHROME, 0.05).cyl(Vector3(-0.115, 0.745, -0.475), 0.023, 0.021, 0.022, 20, chrome, front)
	k.use(Kit.LEATHER, 0.5).cyl(Vector3(-0.115, 0.745, -0.463), 0.016, 0.015, 0.012, 18, Color(0.45, 0.17, 0.05), front)
	# Nachträglich verlegte Kabel, wie bei einem oft geflickten Auto
	k.use(Kit.RUBBER, 0.0, 0.0)
	k.tube(PackedVector3Array([Vector3(0.725, 0.985, -0.90), Vector3(0.69, 1.12, -0.80), Vector3(0.655, 1.30, -0.62), Vector3(0.595, 1.51, -0.40)]), PackedFloat32Array([0.0045, 0.0045, 0.0045, 0.0045]), Color(0.45, 0.10, 0.07), 8)
	k.tube(PackedVector3Array([Vector3(0.735, 0.985, -0.88), Vector3(0.712, 1.10, -0.785), Vector3(0.668, 1.33, -0.585), Vector3(0.602, 1.51, -0.385)]), PackedFloat32Array([0.004, 0.004, 0.004, 0.004]), Color(0.10, 0.10, 0.11), 8)
	k.tube(PackedVector3Array([Vector3(0.72, 0.99, -0.88), Vector3(0.52, 0.989, -0.82), Vector3(0.30, 0.991, -0.80), Vector3(0.10, 0.989, -0.70), Vector3(0.05, 0.985, -0.60)]), PackedFloat32Array([0.0045, 0.0045, 0.0045, 0.0045, 0.0045]), Color(0.45, 0.10, 0.07), 8)
	# Zündschloss
	k.use(Kit.LEATHER, 0.5, 0.015).box(KEY_POS + Vector3(0, 0.01, -0.03), Vector3(0.12, 0.1, 0.05), black)
	k.use(Kit.CHROME, 0.1).cyl(KEY_POS, 0.03, 0.028, 0.02, 20, chrome, front)
	k.cyl(KEY_POS + Vector3(0, 0, 0.008), 0.016, 0.016, 0.01, 16, Color(0.4, 0.38, 0.34), front)


## Türverkleidung einer Seite. tools/bake.gd schneidet sie am Türumriss: der hintere Teil bleibt am Auto.
static func _door(k: Kit, s: float, van: bool) -> void:
	if van:
		_van_door(k, s)
		return
	var black := SOOT
	var chrome := Color(0.50, 0.51, 0.51)
	# Türen: Stoff oben, Holzleiste, Armlehne aus Leder, Chromgriff, Kurbel
	k.use(Kit.PANEL, 0.9, 0.02).box(Vector3(s * 0.785, 0.64, -0.2), Vector3(0.05, 0.72, 1.72), PETROL)
	# Eingesetztes Feld aus fleckigem Creme mit Prägelinie
	k.use(Kit.PANEL, 1.0, 0.012).box(Vector3(s * 0.758, 0.765, -0.2), Vector3(0.014, 0.165, 1.44), CREAM)
	k.use(Kit.PANEL, 0.0, 0.0).box(Vector3(s * 0.7505, 0.712, -0.2), Vector3(0.002, 0.0035, 1.40), CREAM.darkened(0.45))
	# Lautsprecher und Ziernaht
	k.use(Kit.LEATHER, 0.3, 0.004).cyl(Vector3(s * 0.752, 0.44, -0.66), 0.088, 0.092, 0.02, 32, Color(0.12, 0.11, 0.10), Vector3(0, 0, PI / 2))
	k.use(Kit.CHROME, 0.25, 0.0).ring(Vector3(s * 0.741, 0.44, -0.66), 0.088, 0.005, chrome, Basis(Vector3.UP, PI / 2), 32, 8)
	for r: float in [0.022, 0.040, 0.058, 0.074]:
		k.use(Kit.METAL, 0.3, 0.0).ring(Vector3(s * 0.741, 0.44, -0.66), r, 0.0028, Color(0.30, 0.29, 0.27), Basis(Vector3.UP, PI / 2), 28, 6)
	k.use(Kit.PLASTER, 0.0, 0.0)
	for n in 72:
		k.box(Vector3(s * 0.7317, 0.972, -0.98 + n * 0.0215), Vector3(0.002, 0.0022, 0.011), Color(0.36, 0.45, 0.47))
	k.use(Kit.LEATHER, 0.5, 0.03)
	k.use(Kit.PANEL, 0.8, 0.03)
	k.box(Vector3(s * 0.775, 0.985, -0.2), Vector3(0.085, 0.07, 1.62), PETROL)
	k.box(Vector3(s * 0.765, 0.42, -0.2), Vector3(0.05, 0.26, 1.6), SOOT)
	k.box(Vector3(s * 0.73, 0.645, -0.12), Vector3(0.09, 0.055, 0.62), SOOT)
	k.use(Kit.PANEL, 0.9, 0.006).box(Vector3(s * 0.762, 0.905, -0.2), Vector3(0.014, 0.05, 1.5), PETROL.darkened(0.18))
	k.use(Kit.CHROME, 0.2, 0.003)
	k.box(Vector3(s * 0.762, 0.865, -0.2), Vector3(0.02, 0.006, 1.5), chrome)
	k.box(Vector3(s * 0.755, 0.80, -0.5), Vector3(0.012, 0.045, 0.12), chrome)
	k.box(Vector3(s * 0.742, 0.80, -0.49), Vector3(0.016, 0.016, 0.09), chrome)
	k.rod(Vector3(s * 0.75, 0.55, -0.55), Vector3(s * 0.735, 0.62, -0.62), 0.007, chrome, 10)
	k.cyl(Vector3(s * 0.75, 0.55, -0.55), 0.018, 0.018, 0.02, 16, chrome, Vector3(0, 0, PI / 2))
	k.use(Kit.LEATHER, 0.5).blob(Vector3(s * 0.715, 0.62, -0.62), Vector3(0.018, 0.012, 0.012), black, 1, 12, 8, 0.0)


static func _van_door(k: Kit, s: float) -> void:
	var across := Vector3(0, 0, PI / 2)
	var chrome := Color(0.52, 0.53, 0.53)
	# Tür: silbernes Riffelblech in brauner Holzkante, oben und unten schwarz
	k.use(Kit.METAL, 0.45, 0.02).box(Vector3(s * 0.785, 0.64, -0.2), Vector3(0.05, 0.72, 1.72), SILVER.darkened(0.2))
	k.use(Kit.METAL, 0.40, 0.0)
	for y in 11:
		for z in 34:
			var at := Vector3(s * 0.7595, 0.505 + y * 0.0365, -0.915 + z * 0.0425 + (0.02125 if y % 2 else 0.0))
			if absf(at.y - 0.80) > 0.045 or absf(at.z + 0.36) > 0.16:
				k.cyl(at, 0.0195, 0.0145, 0.006, 6, SILVER, Vector3(0, 0, s * PI / 2))
	k.use(Kit.PANEL, 0.5, 0.006)
	k.box(Vector3(s * 0.758, 0.925, -0.2), Vector3(0.022, 0.024, 1.52), TRIM)
	k.box(Vector3(s * 0.758, 0.472, -0.2), Vector3(0.022, 0.020, 1.52), TRIM)
	k.box(Vector3(s * 0.758, 0.70, 0.548), Vector3(0.022, 0.47, 0.022), TRIM)
	k.use(Kit.LEATHER, 0.45, 0.03)
	k.box(Vector3(s * 0.775, 0.985, -0.2), Vector3(0.085, 0.07, 1.62), COAL)
	k.use(Kit.RUBBER, 0.1, 0.02).box(Vector3(s * 0.765, 0.37, -0.2), Vector3(0.05, 0.17, 1.6), COAL.darkened(0.3))
	# Feld für das Wort AUSGANG, Türgriff, Kurbel und Lautsprecher
	k.use(Kit.LEATHER, 0.4, 0.006).box(Vector3(s * 0.7545, 0.80, -0.36), Vector3(0.012, 0.066, 0.27), COAL.darkened(0.2))
	k.use(Kit.CHROME, 0.15, 0.003)
	for d: Array in [[0.845, -0.70, Vector2(-0.035, 0.105)], [0.66, -0.44, Vector2(0.045, -0.12)]]:
		var hub := Vector3(s * 0.750, d[0], d[1])
		k.cyl(hub, 0.024, 0.024, 0.012, 20, chrome, across)
		k.cyl(hub - Vector3(s * 0.012, 0, 0), 0.013, 0.013, 0.02, 16, chrome, across)
		k.rod(hub - Vector3(s * 0.020, 0, 0), hub + Vector3(-s * 0.026, d[2].x, d[2].y), 0.0065, chrome, 10)
		k.use(Kit.LEATHER, 0.3, 0.003).blob(hub + Vector3(-s * 0.034, d[2].x, d[2].y), Vector3(0.017, 0.011, 0.011), COAL.darkened(0.3), 1, 12, 8, 0.0)
		k.use(Kit.CHROME, 0.15, 0.003)
	k.use(Kit.CLOTH, 0.0, 0.03).box(Vector3(s * 0.728, 0.625, -0.19), Vector3(0.085, 0.085, 0.42), VELOUR.lightened(0.10))
	# Ausstellfenster: senkrechter Steg wie auf dem Bild
	k.use(Kit.RUBBER, 0.0, 0.0).tube(PackedVector3Array([Vector3(s * 0.785, 0.99, -0.50), Vector3(s * 0.725, 1.55, -0.30)]), PackedFloat32Array([0.011, 0.011]), Color(0.05, 0.05, 0.052), 8)


static func door_mesh(s: float, van: bool) -> ArrayMesh:
	var k := Kit.new()
	_door(k, s, van)
	return k.mesh()


## Der Einsatzbus von innen. Griffe, Schlitze und Instrumente sitzen genau wie im Kombi.
static func _van_shell(k: Kit) -> void:
	var front := Vector3(PI / 2, 0, 0)
	var chrome := Color(0.52, 0.53, 0.53)
	var hole := Color(0.022, 0.022, 0.024)
	var ivory := Color(0.74, 0.68, 0.52)
	var rug := Color(0.275, 0.250, 0.225)
	# Haube: graue Flanken mit dem roten Streifen
	k.use(Kit.PAINT, 0.35, 0.03)
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(s * 0.77, 0.875, -1.42), Vector3(0.09, 0.06, 1.1), VAN_GREY, Vector3(-0.09, 0, 0))
		k.box(Vector3(s * 0.80, 0.876, -1.42), Vector3(0.05, 0.066, 1.1), STRIPE, Vector3(-0.09, 0, 0))
	# Armaturenbrett: flache Oberseite, eckige Kante, darunter zurückgesetzt
	k.use(Kit.LEATHER, 0.45, 0.028)
	k.box(Vector3(0, 0.945, -0.765), Vector3(1.52, 0.08, 0.41), COAL)
	k.tube(PackedVector3Array([Vector3(-0.75, 0.962, -0.575), Vector3(-0.3, 0.968, -0.572), Vector3(0.2, 0.968, -0.572), Vector3(0.75, 0.960, -0.575)]), PackedFloat32Array([0.024, 0.026, 0.026, 0.024]), COAL.lightened(0.04), 14)
	k.box(Vector3(0, 0.8, -0.64), Vector3(1.52, 0.27, 0.2), COAL.darkened(0.2))
	k.box(Vector3(0, 0.665, -0.63), Vector3(1.46, 0.07, 0.26), COAL.darkened(0.4))
	# Defrosterschlitze unter der Scheibe
	k.use(Kit.RUBBER, 0.0, 0.0)
	for x: float in [-0.42, 0.30]:
		for n in 14:
			k.box(Vector3(x + (n - 6.5) * 0.026, 0.9862, -0.86), Vector3(0.017, 0.002, 0.035), hole)
	# Blende hinter dem Lenkrad mit zwei kleinen Uhren
	k.use(Kit.METAL, 0.5, 0.008).box(Vector3(-0.47, 0.876, -0.545), Vector3(0.50, 0.115, 0.03), Color(0.085, 0.087, 0.092))
	for x: float in [-0.52, -0.285]:
		k.use(Kit.LEATHER, 0.2, 0.0).cyl(Vector3(x, 0.880, -0.529), 0.030, 0.030, 0.008, 28, hole, front)
		k.use(Kit.CHROME, 0.15, 0.0).ring(Vector3(x, 0.880, -0.524), 0.030, 0.0032, chrome, Basis.IDENTITY, 30, 8)
		k.use(Kit.PAINT, 0.0, 0.0).box(Vector3(x - 0.007, 0.886, -0.523), Vector3(0.024, 0.0028, 0.002), Color(0.95, 0.30, 0.06), Vector3(0, 0, -0.7))
		for n in 7:
			var a := PI * n / 6.0
			k.box(Vector3(x + cos(a) * 0.022, 0.880 + sin(a) * 0.022, -0.5235), Vector3(0.006, 0.0018, 0.001), Color(0.82, 0.80, 0.74), Vector3(0, 0, a))
	# Instrumententafel: schwarz, Rahmen aus Chrom
	var tilt := DASH.basis.get_euler()
	k.use(Kit.LEATHER, 0.45, 0.018).box(DASH * Vector3(0, -0.006, -0.040), Vector3(0.400, 0.176, 0.075), COAL.darkened(0.1), tilt)
	k.use(Kit.CHROME, 0.2, 0.004).box(DASH * Vector3(0, -0.004, -0.004), Vector3(0.380, 0.164, 0.008), chrome.darkened(0.25), tilt)
	k.use(Kit.METAL, 0.45, 0.004).box(DASH * Vector3(0, -0.004, -0.001), Vector3(0.370, 0.154, 0.009), Color(0.075, 0.077, 0.082), tilt)
	for x: float in [-DIAL, DIAL]:
		k.use(Kit.LEATHER, 0.3, 0.0).cyl(DASH * Vector3(x, 0, 0.004), 0.076, 0.076, 0.012, 40, hole, front + tilt)
		k.use(Kit.CHROME, 0.15, 0.0).ring(DASH * Vector3(x, 0, 0.012), 0.0745, 0.0046, chrome, DASH.basis, 44, 10)
	# Lüftungen: außen hochkant im Chromrahmen, unter dem Radio zwei breite in der Konsole
	for v: Array in [[Vector3(-0.725, 0.876, -0.530), Vector2(0.058, 0.115)], [Vector3(0.735, 0.90, -0.530), Vector2(0.050, 0.09)]]:
		k.use(Kit.CHROME, 0.2, 0.004).box(v[0], Vector3(v[1].x + 0.012, v[1].y + 0.012, 0.018), chrome)
		k.use(Kit.LEATHER, 0.3, 0.0).box(v[0] + Vector3(0, 0, 0.006), Vector3(v[1].x, v[1].y, 0.012), hole)
		for n in 6:
			k.box(v[0] + Vector3(0, (n - 2.5) * v[1].y / 6.2, 0.013), Vector3(v[1].x, 0.005, 0.012), COAL.lightened(0.08), Vector3(0.5, 0, 0))
	# Mittelkonsole: vom Armaturenbrett breit herunter, zur Seite abgeschrägt, hinten Ablage mit zwei Becherhaltern
	k.use(Kit.LEATHER, 0.45, 0.03)
	k.box(Vector3(0.05, 0.43, -0.12), Vector3(0.37, 0.34, 0.95), COAL.darkened(0.12))
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(0.05 + s * 0.195, 0.40, -0.13), Vector3(0.07, 0.32, 0.90), COAL.darkened(0.25), Vector3(0, 0, s * 0.16))
		k.tube(PackedVector3Array([Vector3(0.05 + s * 0.205, 0.80, -0.55), Vector3(0.05 + s * 0.200, 0.68, -0.49), Vector3(0.05 + s * 0.185, 0.605, -0.38), Vector3(0.05 + s * 0.180, 0.600, 0.0), Vector3(0.05 + s * 0.180, 0.590, 0.33)]), PackedFloat32Array([0.020, 0.024, 0.021, 0.018, 0.018]), COAL.lightened(0.03), 12)
	k.use(Kit.METAL, 0.4, 0.004).box(Vector3(0.05, 0.6, -0.25), Vector3(0.3, 0.014, 0.42), Color(0.082, 0.084, 0.088))
	k.use(Kit.CHROME, 0.2, 0.004).box(Vector3(LEVER_POS.x, 0.605, -0.26), Vector3(0.044, 0.012, 0.31), chrome)
	k.use(Kit.LEATHER, 0.5, 0.004).box(Vector3(LEVER_POS.x, 0.611, -0.26), Vector3(0.026, 0.006, 0.28), hole)
	k.use(Kit.LEATHER, 0.4, 0.008).box(Vector3(0.05, 0.602, 0.19), Vector3(0.30, 0.012, 0.24), COAL.darkened(0.45))
	for x: float in [-0.025, 0.125]:
		k.use(Kit.LEATHER, 0.2, 0.0).cyl(Vector3(x, 0.609, 0.18), 0.044, 0.044, 0.004, 28, hole)
		k.use(Kit.LEATHER, 0.4, 0.0).ring(Vector3(x, 0.611, 0.18), 0.047, 0.005, COAL.lightened(0.06), Basis(Vector3.RIGHT, PI / 2), 30, 8)
	# Boden: grober brauner Teppich, Gummimatte beim Fahrer
	k.use(Kit.CARPET)
	k.box(Vector3(0, 0.25, -0.2), Vector3(1.6, 0.04, 1.8), rug)
	k.box(Vector3(0, 0.45, -0.98), Vector3(1.6, 0.5, 0.05), rug.darkened(0.55))
	k.use(Kit.RUBBER, 0.0, 0.012).box(Vector3(-0.34, 0.275, -0.35), Vector3(0.46, 0.02, 0.5), Color(0.13, 0.13, 0.13))
	for n in 7:
		k.box(Vector3(-0.34, 0.288, -0.54 + n * 0.06), Vector3(0.4, 0.008, 0.02), Color(0.19, 0.19, 0.19))
	for s: float in [-1.0, 1.0]:
		# Sitz: helle glatte Wangen, dazwischen abgesteppte Velourskissen
		k.use(Kit.TWEED, 0.0, 0.07)
		k.box(Vector3(s * 0.45, 0.355, 0.2), Vector3(0.5, 0.2, 0.6), VELOUR.darkened(0.25))
		k.box(Vector3(s * 0.45, 0.68, 0.565), Vector3(0.44, 0.66, 0.15), VELOUR.darkened(0.25), Vector3(0.16, 0, 0))
		k.use(Kit.TWEED, 0.0, 0.030)
		for x in 3:
			for z in 4:
				k.box(Vector3(s * 0.45 + (x - 1) * 0.108, 0.462, -0.035 + z * 0.118), Vector3(0.110, 0.070, 0.120), VELOUR.darkened(0.12))
			for y in 4:
				k.box(Vector3(s * 0.45 + (x - 1) * 0.108, 0.56 + y * 0.115, 0.462 + y * 0.0186), Vector3(0.110, 0.118, 0.070), VELOUR.darkened(0.12), Vector3(0.16, 0, 0))
		k.use(Kit.CLOTH, 0.0, 0.035)
		for e: float in [-1.0, 1.0]:
			k.box(Vector3(s * 0.45 + e * 0.212, 0.405, 0.18), Vector3(0.090, 0.17, 0.62), VELOUR.lightened(0.12))
			k.box(Vector3(s * 0.45 + e * 0.205, 0.69, 0.545), Vector3(0.080, 0.66, 0.17), VELOUR.lightened(0.12), Vector3(0.16, 0, 0))
		k.box(Vector3(s * 0.45, 0.42, -0.105), Vector3(0.36, 0.13, 0.08), VELOUR.lightened(0.12))
		k.box(Vector3(s * 0.45, 1.06, 0.605), Vector3(0.40, 0.13, 0.15), VELOUR.lightened(0.12), Vector3(0.16, 0, 0))
		# A-Säule: außen grauer Lack, innen schwarz
		var low := Vector3(s * W_LOW.x, W_LOW.y - 0.03, W_LOW.z)
		var top := Vector3(s * W_TOP.x, W_TOP.y + 0.01, W_TOP.z)
		k.use(Kit.PAINT, 0.35)
		k.tube(PackedVector3Array([low + Vector3(s * 0.05, 0, 0), top + Vector3(s * 0.05, 0, 0)]), PackedFloat32Array([0.034, 0.034]), VAN_GREY, 12)
		k.use(Kit.LEATHER, 0.45)
		k.tube(PackedVector3Array([low + Vector3(s * 0.018, 0, 0.035), low.lerp(top, 0.5) + Vector3(s * 0.018, 0.008, 0.035), top + Vector3(s * 0.018, 0, 0.035)]), PackedFloat32Array([0.034, 0.030, 0.033]), COAL.darkened(0.2), 12)
		# Außenspiegel in Wagenfarbe
		k.use(Kit.PAINT, 0.3, 0.03).box(Vector3(s * 0.945, 1.05, -0.69), Vector3(0.225, 0.14, 0.07), VAN_GREY, Vector3(0, -s * 0.25, 0))
		k.use(Kit.CHROME, 0.2, 0.008).box(Vector3(s * 0.943, 1.05, -0.659), Vector3(0.207, 0.122, 0.012), chrome, Vector3(0, -s * 0.25, 0))
		k.use(Kit.METAL, 0.3, 0.012).box(Vector3(s * 0.82, 1.015, -0.71), Vector3(0.12, 0.035, 0.05), Color(0.12, 0.12, 0.125))
		# Sonnenblenden
		k.use(Kit.LEATHER, 0.4, 0.012).box(Vector3(s * 0.31, 1.535, -0.3), Vector3(0.5, 0.022, 0.17), VELOUR.darkened(0.25), Vector3(-0.1, 0, 0))
	# Himmel und Deckenlampe
	k.use(Kit.FELT, 0.0, 0.03).box(Vector3(0, 1.585, 0.15), Vector3(1.5, 0.05, 1.2), Color(0.255, 0.258, 0.265))
	k.use(Kit.LEATHER, 0.45, 0.02).box(Vector3(0, 1.553, -0.43), Vector3(1.24, 0.04, 0.07), COAL.darkened(0.25))
	k.use(Kit.CHROME, 0.2, 0.01).box(Vector3(0, 1.55, -0.2), Vector3(0.3, 0.025, 0.13), chrome)
	# Funkgerät unter der Decke mit Kringelkabel
	k.use(Kit.METAL, 0.4, 0.008).box(Vector3(0.36, 1.505, -0.385), Vector3(0.22, 0.055, 0.12), COAL.darkened(0.2))
	k.use(Kit.CHROME, 0.2, 0.003)
	for x: float in [0.285, 0.325]:
		k.cyl(Vector3(x, 1.505, -0.322), 0.010, 0.009, 0.012, 14, chrome, front)
	k.use(Kit.GLASS, 0.0, 0.0).box(Vector3(0.40, 1.508, -0.324), Vector3(0.085, 0.022, 0.003), Color(0.30, 0.10, 0.03))
	var coil := PackedVector3Array()
	var thick := PackedFloat32Array()
	for n in 90:
		var t := n / 89.0
		var hang := Vector3(lerpf(0.47, 0.575, t), 1.50 - sin(t * PI) * 0.15, -0.35)
		coil.append(hang + Vector3(0, sin(t * TAU * 13.0), cos(t * TAU * 13.0)) * 0.010)
		thick.append(0.0028)
	k.use(Kit.RUBBER, 0.0, 0.0).tube(coil, thick, Color(0.03, 0.03, 0.032), 6)
	# Tankmaul im Handschuhfach
	k.use(Kit.LEATHER, 0.45, 0.014)
	var gum := Color(0.16, 0.05, 0.045)
	k.box(MOUTH + Vector3(0, 0.105, -0.03), Vector3(0.5, 0.032, 0.12), COAL)
	k.box(MOUTH + Vector3(0, -0.1, -0.03), Vector3(0.5, 0.03, 0.12), COAL)
	for s: float in [-1.0, 1.0]:
		k.box(MOUTH + Vector3(s * 0.235, 0, -0.03), Vector3(0.03, 0.22, 0.12), COAL)
	k.box(MOUTH + Vector3(0, 0, -0.05), Vector3(0.45, 0.19, 0.04), Color(0.035, 0.012, 0.012))
	k.tube(PackedVector3Array([MOUTH + Vector3(-0.21, -0.083, -0.012), MOUTH + Vector3(0, -0.086, -0.004), MOUTH + Vector3(0.21, -0.083, -0.012)]), PackedFloat32Array([0.016, 0.017, 0.016]), gum, 10)
	for i in 5:
		k.cyl(MOUTH + Vector3(-0.14 + i * 0.07, -0.055, -0.006), 0.021, 0.003, 0.058, 12, ivory)
	k.use(Kit.CHROME, 0.25, 0.002)
	for y: float in [0.092, -0.088]:
		k.box(MOUTH + Vector3(0, y, 0.031), Vector3(0.47, 0.004, 0.004), chrome)
	# Radio
	k.use(Kit.LEATHER, 0.4, 0.008).box(Vector3(0.05, 0.745, -0.52), Vector3(0.42, 0.098, 0.07), COAL.darkened(0.3))
	k.use(Kit.CHROME, 0.2, 0.002)
	for y: float in [0.698, 0.791]:
		k.box(Vector3(0.05, y, -0.484), Vector3(0.41, 0.004, 0.004), chrome)
	k.box(Vector3(0.03, 0.752, -0.486), Vector3(0.212, 0.058, 0.004), chrome)
	k.use(Kit.GLASS, 0.0, 0.0).box(Vector3(0.03, 0.752, -0.483), Vector3(0.2, 0.048, 0.004), Color(0.05, 0.12, 0.10))
	k.use(Kit.LEATHER, 0.5, 0.0).box(Vector3(0.22, 0.745, -0.484), Vector3(0.008, 0.08, 0.004), Color(0.3, 0.3, 0.3))
	k.use(Kit.CHROME, 0.05).cyl(Vector3(-0.115, 0.745, -0.475), 0.023, 0.021, 0.022, 20, chrome, front)
	k.use(Kit.LEATHER, 0.5).cyl(Vector3(-0.115, 0.745, -0.463), 0.016, 0.015, 0.012, 18, Color(0.45, 0.17, 0.05), front)
	k.use(Kit.LEATHER, 0.3, 0.0).box(Vector3(0.05, 0.665, -0.496), Vector3(0.17, 0.045, 0.010), hole)
	for n in 4:
		k.box(Vector3(0.05, 0.650 + n * 0.0105, -0.489), Vector3(0.165, 0.004, 0.010), COAL.lightened(0.08), Vector3(0.5, 0, 0))
	# Zündschloss
	k.use(Kit.LEATHER, 0.4, 0.015).box(KEY_POS + Vector3(0, 0.01, -0.03), Vector3(0.12, 0.1, 0.05), COAL)
	k.use(Kit.CHROME, 0.1).cyl(KEY_POS, 0.03, 0.028, 0.02, 20, chrome, front)
	k.cyl(KEY_POS + Vector3(0, 0, 0.008), 0.016, 0.016, 0.01, 16, Color(0.4, 0.38, 0.34), front)
	_van_rear(k, chrome, rug, hole)


## Laderaum: geschlossene Wände, zwei Drehsessel, Schrank mit rotem Rahmen, Vorhang, Strahler und Hecktüren mit Fenstern.
static func _van_rear(k: Kit, chrome: Color, rug: Color, hole: Color) -> void:
	var across := Vector3(0, 0, PI / 2)
	k.use(Kit.CARPET).box(Vector3(0, 0.25, 1.45), Vector3(1.6, 0.04, 1.6), rug.lightened(0.08))
	k.use(Kit.FELT, 0.0, 0.03).box(Vector3(0, 1.585, 1.48), Vector3(1.5, 0.05, 1.6), Color(0.255, 0.258, 0.265))
	for s: float in [-1.0, 1.0]:
		k.use(Kit.FELT, 0.0, 0.02).box(Vector3(s * 0.775, 0.92, 1.48), Vector3(0.05, 1.34, 1.56), Color(0.40, 0.41, 0.42))
		k.use(Kit.LEATHER, 0.45, 0.02).box(Vector3(s * 0.752, 0.94, 1.48), Vector3(0.02, 0.035, 1.5), COAL)
		k.use(Kit.PAINT, 0.2, 0.004).box(Vector3(s * 0.744, 0.94, 1.48), Vector3(0.008, 0.012, 1.5), STRIPE)
		# B-Säule und Dachholm
		k.use(Kit.LEATHER, 0.45)
		k.tube(PackedVector3Array([Vector3(s * 0.780, 0.95, 0.72), Vector3(s * 0.735, 1.27, 0.72), Vector3(s * 0.690, 1.57, 0.72)]), PackedFloat32Array([0.050, 0.046, 0.050]), COAL.darkened(0.2), 12)
		k.tube(PackedVector3Array([Vector3(s * 0.665, 1.552, -0.38), Vector3(s * 0.68, 1.556, 0.6), Vector3(s * 0.70, 1.552, 2.2)]), PackedFloat32Array([0.026, 0.028, 0.026]), COAL.darkened(0.2), 10)
		# Zusammengeschobener Vorhang mit Raffband
		k.use(Kit.CLOTH, 0.0, 0.0)
		for n in 6:
			var z := 0.80 + n * 0.030
			k.tube(PackedVector3Array([Vector3(s * (0.70 - (n % 2) * 0.018), 1.54, z), Vector3(s * (0.715 - (n % 2) * 0.014), 1.05, 0.84 + n * 0.012), Vector3(s * (0.715 - (n % 2) * 0.018), 0.50, z)]), PackedFloat32Array([0.019, 0.014, 0.021]), VELOUR.darkened(0.35 + 0.1 * (n % 2)), 8)
		k.box(Vector3(s * 0.708, 1.05, 0.87), Vector3(0.050, 0.035, 0.105), STRIPE.darkened(0.2))
		# Drehsessel mit Armlehnen auf verchromtem Fuß
		var c := Vector3(s * 0.42, 0, 1.22)
		k.use(Kit.CHROME, 0.2, 0.008).box(c + Vector3(0, 0.276, 0), Vector3(0.26, 0.012, 0.26), Color(0.10, 0.10, 0.105))
		k.cyl(c + Vector3(0, 0.33, 0), 0.045, 0.035, 0.10, 20, chrome)
		k.use(Kit.TWEED, 0.0, 0.06)
		k.box(c + Vector3(0, 0.45, 0), Vector3(0.48, 0.17, 0.48), VELOUR)
		k.box(c + Vector3(0, 0.80, 0.25), Vector3(0.46, 0.68, 0.16), VELOUR, Vector3(0.16, 0, 0))
		k.use(Kit.TWEED, 0.0, 0.028)
		for x in 3:
			for y in 4:
				k.box(c + Vector3((x - 1) * 0.105, 0.62 + y * 0.125, 0.140 + y * 0.020), Vector3(0.106, 0.127, 0.07), VELOUR.darkened(0.15), Vector3(0.16, 0, 0))
		k.use(Kit.TWEED, 0.0, 0.045)
		for e: float in [-1.0, 1.0]:
			k.box(c + Vector3(e * 0.235, 0.63, 0.02), Vector3(0.085, 0.10, 0.36), VELOUR.lightened(0.10))
		# Strahler in der Decke
		for z: float in [0.95, 1.55]:
			k.use(Kit.CHROME, 0.1, 0.0).cyl(Vector3(s * 0.36, 1.552, z), 0.036, 0.042, 0.022, 24, chrome)
			k.use(Kit.PLASTER, 0.0, 0.0).cyl(Vector3(s * 0.36, 1.540, z), 0.026, 0.026, 0.004, 20, Color(0.92, 0.88, 0.76))
		# Hecktüren: unten zu, oben Fenster
		k.use(Kit.METAL, 0.4, 0.02).box(Vector3(s * 0.395, 0.66, 2.24), Vector3(0.77, 0.80, 0.05), SILVER.darkened(0.25))
		k.use(Kit.LEATHER, 0.45, 0.015)
		k.box(Vector3(s * 0.395, 1.055, 2.235), Vector3(0.77, 0.05, 0.06), COAL)
		k.box(Vector3(s * 0.395, 1.53, 2.235), Vector3(0.77, 0.08, 0.06), COAL)
		k.box(Vector3(s * 0.735, 1.29, 2.235), Vector3(0.09, 0.50, 0.06), COAL)
		k.use(Kit.CHROME, 0.2, 0.004).box(Vector3(s * 0.09, 0.90, 2.205), Vector3(0.03, 0.12, 0.02), chrome)
	k.use(Kit.LEATHER, 0.45, 0.015).box(Vector3(0, 0.92, 2.235), Vector3(0.09, 1.30, 0.07), COAL)
	# Geräteschrank links hinten, Türen im roten Rahmen, daneben ein runder Lautsprecher
	k.use(Kit.FELT, 0.0, 0.012).box(Vector3(-0.60, 0.72, 1.86), Vector3(0.32, 0.90, 0.44), Color(0.36, 0.37, 0.38))
	k.use(Kit.PAINT, 0.2, 0.006)
	for d: Array in [[Vector3(-0.60, 1.135, 1.632), Vector3(0.29, 0.026, 0.016)], [Vector3(-0.60, 0.305, 1.632), Vector3(0.29, 0.026, 0.016)], [Vector3(-0.735, 0.72, 1.632), Vector3(0.026, 0.85, 0.016)], [Vector3(-0.465, 0.72, 1.632), Vector3(0.026, 0.85, 0.016)]]:
		k.box(d[0], d[1], STRIPE)
	k.use(Kit.METAL, 0.35, 0.006)
	for n in 3:
		k.box(Vector3(-0.60, 0.46 + n * 0.26, 1.630), Vector3(0.225, 0.23, 0.014), SILVER.darkened(0.15))
	k.use(Kit.CHROME, 0.2, 0.003)
	for n in 3:
		k.box(Vector3(-0.60, 0.52 + n * 0.26, 1.618), Vector3(0.08, 0.012, 0.014), chrome)
	k.use(Kit.LEATHER, 0.3, 0.0).cyl(Vector3(0.735, 0.52, 1.86), 0.115, 0.12, 0.05, 32, hole, across)
	k.use(Kit.CHROME, 0.25, 0.0).ring(Vector3(0.708, 0.52, 1.86), 0.112, 0.006, chrome.darkened(0.2), Basis(Vector3.UP, PI / 2), 34, 8)
	# Kiste und Decke auf der rechten Seite
	k.use(Kit.WOOD, 0.5, 0.012).box(Vector3(0.42, 0.40, 1.93), Vector3(0.46, 0.26, 0.34), Color(0.34, 0.25, 0.16))
	k.use(Kit.CLOTH, 0.3, 0.03).box(Vector3(0.42, 0.565, 1.93), Vector3(0.44, 0.07, 0.32), Color(0.42, 0.10, 0.07), Vector3(0, 0.06, 0))


## Alles hinter den Vordersitzen: Säulen, hintere Türen, Rückbank, Kofferraum und Heckklappe.
static func _rear(k: Kit, chrome: Color) -> void:
	var cloth := Color(0.34, 0.40, 0.43)
	k.use(Kit.CARPET)
	k.box(Vector3(0, 0.25, 1.28), Vector3(1.6, 0.04, 1.3), Color(0.30, 0.32, 0.34))
	k.use(Kit.FELT, 0.0, 0.03)
	k.box(Vector3(0, 1.585, 1.24), Vector3(1.5, 0.05, 1.12), Color(0.29, 0.30, 0.30))
	k.use(Kit.LEATHER, 0.5, 0.012)
	for z: float in [0.74, 1.30]:
		k.box(Vector3(0, 1.556, z), Vector3(1.26, 0.016, 0.045), SOOT.darkened(0.2))
	for s: float in [-1.0, 1.0]:
		k.use(Kit.PANEL, 0.9, 0.02).box(Vector3(s * 0.785, 0.64, 1.28), Vector3(0.05, 0.72, 1.20), PETROL)
		k.use(Kit.PANEL, 1.0, 0.012).box(Vector3(s * 0.758, 0.765, 1.02), Vector3(0.014, 0.165, 0.50), CREAM)
		k.use(Kit.PANEL, 0.8, 0.03).box(Vector3(s * 0.775, 0.985, 1.26), Vector3(0.085, 0.07, 1.30), PETROL)
		k.box(Vector3(s * 0.765, 0.42, 1.27), Vector3(0.05, 0.26, 1.24), SOOT)
		k.use(Kit.CHROME, 0.2, 0.003).box(Vector3(s * 0.755, 0.865, 1.02), Vector3(0.02, 0.006, 0.52), chrome)
		k.box(Vector3(s * 0.742, 0.80, 0.86), Vector3(0.016, 0.016, 0.09), chrome)
		# Türfuge
		k.use(Kit.LEATHER, 0.5, 0.0).box(Vector3(s * 0.7585, 0.66, 0.715), Vector3(0.012, 0.68, 0.014), Color(0.04, 0.04, 0.045))
		# B-, C- und D-Säule, dazu der Holm unter dem Dach
		for d: Array in [[0.76, 0.74, 0.040], [1.33, 1.30, 0.036], [1.88, 1.72, 0.046]]:
			k.use(Kit.PAINT, 0.45)
			k.tube(PackedVector3Array([Vector3(s * 0.815, 0.98, d[0]), Vector3(s * 0.70, 1.56, d[1])]), PackedFloat32Array([d[2], d[2]]), PlayerCar.LACK.darkened(0.2), 12)
			k.use(Kit.LEATHER, 0.5)
			k.tube(PackedVector3Array([Vector3(s * 0.775, 0.98, d[0]), Vector3(s * 0.722, 1.27, (d[0] + d[1]) * 0.5), Vector3(s * 0.660, 1.56, d[1])]), PackedFloat32Array([d[2], d[2] * 0.9, d[2]]), SOOT.darkened(0.25), 12)
		k.use(Kit.LEATHER, 0.5)
		k.tube(PackedVector3Array([Vector3(s * 0.665, 1.552, -0.38), Vector3(s * 0.68, 1.556, 0.6), Vector3(s * 0.665, 1.552, 1.74)]), PackedFloat32Array([0.026, 0.028, 0.026]), SOOT.darkened(0.25), 10)
		# Gurt an der B-Säule
		k.use(Kit.CLOTH, 0.2, 0.0).box(Vector3(s * 0.715, 1.13, 0.735), Vector3(0.006, 0.62, 0.042), Color(0.16, 0.15, 0.14), Vector3(0, 0, s * 0.13))
		k.use(Kit.CHROME, 0.2, 0.004).box(Vector3(s * 0.666, 1.44, 0.728), Vector3(0.012, 0.045, 0.062), chrome)
		k.use(Kit.LEATHER, 0.4, 0.004).box(Vector3(s * 0.752, 0.84, 0.735), Vector3(0.018, 0.07, 0.05), Color(0.10, 0.09, 0.09))
	# Rückbank mit Wülsten und Ledersaum
	k.use(Kit.TWEED, 0.0, 0.06)
	k.box(Vector3(0, 0.38, 1.05), Vector3(1.42, 0.20, 0.50), cloth)
	k.box(Vector3(0, 0.72, 1.34), Vector3(1.42, 0.62, 0.15), cloth, Vector3(0.18, 0, 0))
	for x in 14:
		var at := -0.624 + x * 0.096
		k.tube(PackedVector3Array([Vector3(at, 0.70, 1.265), Vector3(at, 0.52, 1.225), Vector3(at, 0.475, 1.16), Vector3(at, 0.47, 0.95), Vector3(at, 0.42, 0.81)]), PackedFloat32Array([0.045, 0.047, 0.045, 0.047, 0.04]), cloth.lightened(0.05), 8)
	k.use(Kit.LEATHER, 0.5, 0.03).box(Vector3(0, 1.02, 1.395), Vector3(1.44, 0.09, 0.17), SOOT, Vector3(0.18, 0, 0))
	# Kofferraum: Abdeckung, Decke und Kiste, dahinter die Heckklappe
	k.use(Kit.PANEL, 1.0, 0.012).box(Vector3(0, 0.80, 1.67), Vector3(1.50, 0.03, 0.42), TAN.darkened(0.35))
	k.use(Kit.WOOD, 0.6, 0.012).box(Vector3(-0.38, 0.90, 1.66), Vector3(0.42, 0.17, 0.27), Color(0.40, 0.27, 0.16), Vector3(0, 0.12, 0))
	k.use(Kit.CLOTH, 0.3, 0.03).box(Vector3(0.34, 0.855, 1.66), Vector3(0.52, 0.08, 0.30), Color(0.42, 0.20, 0.13), Vector3(0, -0.08, 0))
	k.use(Kit.PANEL, 0.9, 0.02).box(Vector3(0, 0.62, 1.905), Vector3(1.58, 0.72, 0.05), PETROL)
	k.use(Kit.PANEL, 0.8, 0.03).box(Vector3(0, 0.985, 1.89), Vector3(1.58, 0.07, 0.085), PETROL)
	k.use(Kit.LEATHER, 0.5, 0.02).box(Vector3(0, 1.553, 1.74), Vector3(1.34, 0.05, 0.08), SOOT.darkened(0.25))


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
	_outer.append(n)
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


func _build_dials() -> void:
	var dash := Node3D.new()
	dash.transform = DASH
	add_child(dash)
	var k := Kit.new().use(Kit.PLASTER, 0.0, 0.0)
	var front := Vector3(PI / 2, 0, 0)
	for x: float in [-DIAL, DIAL]:
		var c := Vector3(x, 0, 0.0108)
		var warm := Color(0.36, 0.070, 0.030) if x < 0.0 else Color(0.38, 0.145, 0.030)
		# Von hinten beleuchtet: außen heller, zur Mitte dunkel
		for n in 7:
			k.cyl(c + Vector3(0, 0, n * 0.0003), 0.071 - n * 0.007, 0.071 - n * 0.007, 0.0006, 40, warm * (1.0 - n * 0.125), front)
		for n in 31:
			var a := PI * n / 30.0
			var long := 0.013 if n % 5 == 0 else 0.007
			var col := Color(1.0, 0.72, 0.42)
			if x > 0.0:
				col = Color(1.0, 0.16, 0.07) if n < 6 else Color(1.0, 0.74, 0.30)
			elif n > 23:
				col = Color(1.0, 0.18, 0.08)
			k.box(c + Vector3(-cos(a) * (0.066 - long * 0.5), 0.004 + sin(a) * (0.062 - long * 0.5), 0.003), Vector3(long, 0.0036 if n % 5 == 0 else 0.0018, 0.0008), col, Vector3(0, 0, -a))
	k.node(dash, Vector3.ZERO, Kit.glow())
	var ink := Color(1.0, 0.80, 0.52)
	for d: Array in [["0", -PI, 0.0], ["50", -PI * 0.6667, 0.0], ["100", -PI * 0.3333, 0.0], ["150", 0.0, 0.0]]:
		_label(d[0], Vector3(-DIAL + cos(d[1]) * 0.043, 0.006 - sin(d[1]) * 0.040, 0.0150), 15, ink.darkened(0.15), dash)
	for d: Array in [["L", -PI], ["V", 0.0]]:
		_label(d[0], Vector3(DIAL + cos(d[1]) * 0.043, 0.008, 0.0150), 17, ink.darkened(0.15), dash)
	_label("km/h", Vector3(-DIAL, -0.050, 0.0150), 16, ink.darkened(0.3), dash)
	_label("TANK", Vector3(DIAL, -0.050, 0.0150), 16, ink.darkened(0.3), dash)
	_speed_label = _label("0", Vector3(-DIAL, -0.029, 0.0152), 42, ink, dash)
	_fuel_label = _label("100%", Vector3(DIAL, -0.029, 0.0152), 34, ink, dash)
	for d: Array in [[_speed_needle, -DIAL], [_fuel_needle, DIAL]]:
		d[0].position = Vector3(d[1], 0.004, 0.0165)
		d[0].scale = Vector3(1.12, 1.25, 1.0)
		dash.add_child(d[0])
		_put("needle", d[0])


## Dieselbe Scheibe noch einmal für die Außenansicht, genau im Fensterrahmen der Karosserie.
static func outer_pane(low: Vector3, top: Vector3, wide: Vector2) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y in 9:
		for x in 13:
			var v := y / 8.0
			var p := low.lerp(top, v)
			var half := lerpf(wide.x, wide.y, v)
			st.set_uv(Vector2(x / 12.0, v))
			st.add_vertex(Vector3(lerpf(-half, half, x / 12.0), p.y, p.z))
			if x < 12 and y < 8:
				var i := y * 13 + x
				for q: int in [i, i + 13, i + 1, i + 1, i + 13, i + 14]:
					st.add_index(q)
	return st.commit()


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
	pane = n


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
		if id == "nitro" and not nitro.visible or id == "hop" and not hop.visible or id == "ride" and not ride.visible:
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
	var col := Color(totals.x, totals.y, totals.z, petals)
	for y in range(maxi(int(c.y - r.y), 0), mini(int(c.y + r.y) + 1, MASK.y)):
		for x in range(maxi(int(c.x - r.x), 0), mini(int(c.x + r.x) + 1, MASK.x)):
			if ((Vector2(x, y) - c) / r).length_squared() < 1.0:
				_img.set_pixel(x, y, col)
	_dirty = true


func clean_glass() -> void:
	totals = Vector3.ZERO
	petals = 0.0
	_img.fill(Color(0, 0, 0, 0))
	_dirty = true


## Durchschnittlich verdeckter Anteil, für Tests und Hinweise.
func covered() -> float:
	var sum := 0.0
	for x in range(5, MASK.x, 10):
		for y in range(5, MASK.y, 10):
			var p := _img.get_pixel(x, y)
			sum += clampf(maxf(maxf(totals.x - p.r, totals.y - p.g), (petals - p.a) * 0.6), 0.0, 1.0)
	return sum / 60.0


func update(delta: float, g: Dictionary) -> void:
	# Ohne Wischen soll der Belag nicht endlos weiterzählen, sonst wird Wischen ungenau.
	glass.set_shader_parameter("total", totals)
	glass.set_shader_parameter("petals", petals)
	glass.set_shader_parameter("light", g["light"])
	_dome.albedo_color = Color(1.0, 0.9, 0.68).lerp(Color(0.5, 0.5, 0.48), smoothstep(0.35, 0.8, g["light"]))
	if _dirty:
		_dirty = false
		_tex.update(_img)
	(wheel.get_node("Spin") as Node3D).rotation.z = -g["steer"]
	_wobble(delta, g["kmh"], g["steer"])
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
	_speed_needle.rotation.z = -clampf(g["kmh"] / 150.0, 0.0, 1.0) * PI
	_fuel_label.text = "%d%%" % ceili(g["fuel"])
	_fuel_needle.rotation.z = -clampf(g["fuel"] / 100.0, 0.0, 1.0) * PI
	gear_label.text = g["gear"]
	nitro.visible = g["has_nitro"]
	_nitro_label.text = g["nitro_text"]
	hop.visible = g["has_hop"]
	_hop_label.text = g["hop_text"]
	ride.visible = g["has_ride"]
	_ride_label.text = "HOCH" if g["high"] else "TIEF"
	ride.rotation.x = lerpf(ride.rotation.x, -0.30 if g["high"] else 0.22, 1.0 - exp(-18.0 * delta))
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
		# Unbenutzt liegen die Wischer flach am unteren Scheibenrand. Ein begonnener Zug läuft immer bis dorthin zurück.
		# Was sie in den Ecken nicht erreichen, hält sie nicht in Bewegung.
		var dirt := totals.x + totals.y + totals.z + petals
		_wipe_left = minf(_wipe_left, dirt)
		if _wipe_t > 0.0 or dirt > _wipe_left + 0.02:
			if _wipe_t == 0.0:
				_wipe_from = dirt
			_wipe_t += delta * 3.2
			if _wipe_t >= TAU:
				var useful := dirt > 0.0 and absf(dirt - _wipe_from) > 0.01
				_wipe_left = dirt
				_wipe_from = dirt
				_wipe_t = _wipe_t - TAU if useful else 0.0
		for a in _wipers:
			a.rotation.z = lerpf(0.35, -WIPER_REST, cos(_wipe_t) * 0.5 + 0.5)
			if absf(sin(_wipe_t)) > 0.25:
				for d: float in [0.18, 0.33, 0.47]:
					var local := a.transform * Vector3(0, d, 0)
					var v := clampf((local.y - W_LOW.y) / (W_TOP.y - W_LOW.y), 0.0, 1.0)
					wipe(Vector2(local.x / (2.0 * lerpf(W_LOW.x, W_TOP.x, v)) + 0.5, v), 0.1)


func covered_any() -> bool:
	return totals != Vector3.ZERO or petals > 0.0
