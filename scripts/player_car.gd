class_name PlayerCar
extends Node3D
## Außenansicht des Spielerautos mit sichtbaren Umbauten.

const LACK := Color(0.68, 0.755, 0.72)
## Die wählbaren Autos. half: halbe Breite und Länge, soft: wie viel von einem Aufprall ankommt, unlock: nötige Bestweite in Metern.
## low, top, pane: Mitte unten und oben der Frontscheibe, dazu ihre halbe Breite dort.
const CARS := {
	"wagon": {"name": "Kombi", "text": "Der alte Treue", "unlock": 0, "half": Vector2(0.84, 1.95), "soft": 1.0, "body": "car_player", "hood": "car_player_hood",
		"wheels": [Vector3(-0.76, 0.33, -1.22), Vector3(0.76, 0.33, -1.22), Vector3(-0.76, 0.33, 1.2), Vector3(0.76, 0.33, 1.2)], "wheel": "", "size": 1.0,
		"hinge": Vector3(0, 0.98, -0.88), "shut": -0.17, "low": Vector3(0, 1.0077, -0.8725), "top": Vector3(0, 1.4862, -0.3331), "pane": Vector2(0.697, 0.589), "tall": 1.55,
		"lights": Vector3(0.5, 0.68, -2.08), "tails": Vector3(0.7, 0.86, 2.08), "label": Vector3(0.87, 0.62, -0.25), "door": Vector2(-0.8, 0.6),
		"parts": {"engine": Vector3(0, 0.4, -1.35), "wipers": Vector3(0, 1.0, -0.93), "plow": Vector3(0, 0.05, -2.25), "lamps": Vector3(0, 1.53, -0.12), "nitro": Vector3(0, 1.15, 1.95), "horn": Vector3(0, 1.55, 0.50), "tank": Vector3(0, 0.42, 2.20), "skid": Vector3(0, 0.17, -1.86), "drift": Vector3(0, 0.22, 0), "spoiler": Vector3(0, 1.47, 1.72), "springs": Vector3(0, 0.33, 1.2), "chassis": Vector3(0, 0.34, -1.2), "brakes": Vector3(0, 0.33, -1.22), "sway": Vector3(0, 0.24, 1.72)}, "engine": 1.0, "wiper": 0.0},
	"van": {"name": "Einsatzbus", "text": "Etwas robuster", "unlock": 4000, "half": Vector2(0.95, 2.3), "soft": 0.78, "body": "car_bus", "hood": "car_bus_hood",
		"wheels": [Vector3(-0.83, 0.365, -1.45), Vector3(0.83, 0.365, -1.45), Vector3(-0.83, 0.365, 1.4), Vector3(0.83, 0.365, 1.4)], "wheel": "car_bus_wheel", "size": 1.106,
		"hinge": Vector3(0, 1.165, -1.405), "shut": -0.085, "low": Vector3(0, 1.2245, -1.3685), "top": Vector3(0, 1.8465, -0.8775), "pane": Vector2(0.817, 0.722), "tall": 2.0,
		"lights": Vector3(0.665, 0.745, -2.42), "tails": Vector3(0.8, 0.95, 2.42), "label": Vector3(0.948, 0.86, -0.52), "door": Vector2(-1.1, 0.7),
		"parts": {"engine": Vector3(0, 0.55, -1.78), "wipers": Vector3(0, 1.21, -1.42), "plow": Vector3(0, 0.05, -2.72), "lamps": Vector3(0, 2.0, -0.2), "nitro": Vector3(0, 1.30, 2.34), "horn": Vector3(0, 2.02, 0.45), "tank": Vector3(0, 0.46, 2.56), "skid": Vector3(0, 0.20, -2.20), "drift": Vector3(0, 0.26, 0), "spoiler": Vector3(0, 1.96, 2.0), "springs": Vector3(0, 0.37, 1.4), "chassis": Vector3(0, 0.38, -1.45), "brakes": Vector3(0, 0.365, -1.45), "sway": Vector3(0, 0.28, 2.02)}, "engine": 0.86, "wiper": -0.176},
}

const SWING := 1.15
## Umriss der Türen als (z, y), hinten am weitesten. Der erste Punkt liegt am Scharnier.
const DOORS := {"wagon": [Vector2(-0.77, 0.36), Vector2(0.30, 0.36), Vector2(0.30, 1.46), Vector2(-0.25, 1.46), Vector2(-0.77, 0.98)],
	"van": [Vector2(-1.06, 0.42), Vector2(0.05, 0.42), Vector2(0.05, 1.84), Vector2(-0.74, 1.84), Vector2(-1.06, 1.12)]}
var kind := ""
var _doors: Array[Node3D] = []
var _door_meshes: Array[MeshInstance3D] = []
var _liner := MeshInstance3D.new()
var wheels: Array[MeshInstance3D] = []
var _shell := MeshInstance3D.new()
var _lid := MeshInstance3D.new()
var _shine := MeshInstance3D.new()
var _pane := MeshInstance3D.new()
static var _stock := {}
var door_labels: Array[Label3D] = []
var _hood := Node3D.new()
var _light := MeshInstance3D.new()
var _parts := {}
var _red: StandardMaterial3D
var _worn: StandardMaterial3D


func _ready() -> void:
	for n: Node3D in [_shell, _liner, _shine, _hood, _pane]:
		add_child(n)
	_hood.add_child(_lid)
	for i in 4:
		var w := MeshInstance3D.new()
		add_child(w)
		wheels.append(w)
	_red = _overlay(Color(0.8, 0.1, 0.06, 0.45))
	_worn = _overlay(Color(0.9, 0.6, 0.1, 0.25))
	for s: float in [-1.0, 1.0]:
		var l := Label3D.new()
		l.text = "EINSTEIGEN"
		l.font = UI.font()
		l.font_size = 30
		l.pixel_size = 0.0028
		l.rotation.y = s * PI / 2
		l.outline_size = 12
		var d := Node3D.new()
		add_child(d)
		_doors.append(d)
		var m := MeshInstance3D.new()
		d.add_child(m)
		_door_meshes.append(m)
		d.add_child(l)
		door_labels.append(l)
	for slot: String in ["engine", "wipers", "plow", "lamps", "nitro", "horn", "tank", "skid", "drift", "spoiler", "springs", "chassis", "brakes", "sway"]:
		var m := MeshInstance3D.new()
		add_child(m)
		_parts[slot] = m
	_light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_light.visible = false
	_light.rotation.x = -PI / 2
	add_child(_light)
	apply(Parts.default_setup())


## Lichtschein unter dem Auto beim Driften. power: 0 aus, 1 voll.
func glow(color: String, power: float) -> void:
	_light.visible = power > 0.02
	if not _light.visible:
		return
	_light.mesh = _glow_mesh(color)
	_light.scale = Vector3(spec()["half"].x * 2.1, spec()["half"].y * 1.5, 1.0) * (0.6 + power * 0.4)


static func _glow_mesh(color: String) -> ArrayMesh:
	if not _stock.has("glow_" + color):
		var m := ArrayMesh.new()
		Cars.glow_quads(m, range(7).map(func(n: int) -> Array: return [Vector3([0.0, 0.0, 0.0, -0.42, 0.42, -0.42, 0.42][n], [0.0, -0.3, 0.3, 0.25, 0.25, -0.25, -0.25][n], n * 0.002), 1.0 if n < 3 else 0.75, Parts.GLOWS[color], 1.0]))
		_stock["glow_" + color] = m
	return _stock["glow_" + color]


## Verstellbares Fahrwerk: Das Auto hebt oder senkt sich, die Räder bleiben am Boden.
func ride(height: float) -> void:
	for i in 4:
		wheels[i].position.y = spec()["wheels"][i].y - height
	_light.position = Vector3(0, 0.06 - height, 0)


## Werte des gewählten Autos.
func spec() -> Dictionary:
	return CARS[kind if kind != "" else "wagon"]


static func hinge(id: String, i: int) -> Vector3:
	return Vector3([-1.0, 1.0][i] * (CARS[id]["half"].x - 0.015), 0, DOORS[id][0].x)


func swing(open: Vector2) -> void:
	_liner.visible = open != Vector2.ZERO
	for i in 2:
		_doors[i].rotation.y = open[i] * [-1.0, 1.0][i] * SWING


static func door_mesh(id: String, i: int) -> ArrayMesh:
	return _once(CARS[id]["body"] + ["_door_l", "_door_r"][i])


func set_glass(mat: Material) -> void:
	_pane.material_override = mat


static func body_mesh(id: String) -> ArrayMesh:
	return _once(CARS[id]["body"])


static func _once(name: String, col := LACK) -> ArrayMesh:
	# Jede Farbe wird einmal angemischt und dann behalten.
	var file := name if col == LACK else name + col.to_html()
	if not _stock.has(file):
		_stock[file] = Cars.painted(name, col)
	return _stock[file]


func _build(id: String) -> void:
	kind = id
	var c := spec()
	_shell.mesh = _once(c["body"])
	_liner.mesh = _once(c["body"] + "_liner")
	_liner.visible = false
	for i in 2:
		_doors[i].position = hinge(id, i)
		_door_meshes[i].position = -hinge(id, i)
		_door_meshes[i].mesh = door_mesh(id, i)
		door_labels[i].position = c["label"] * Vector3([-1.0, 1.0][i], 1, 1) - hinge(id, i)
	_lid.mesh = _once(c["hood"])
	_hood.position = c["hinge"]
	set_hood(false)
	var f: Vector3 = c["lights"]
	var b: Vector3 = c["tails"]
	var flip := Vector3(-1, 1, 1)
	var halo := ArrayMesh.new()
	Cars.lamp_quads(halo, [[f * flip, 0.95, Color(1.0, 0.92, 0.72), -1.0], [f, 0.95, Color(1.0, 0.92, 0.72), -1.0], [b * flip, 0.75, Color(1.0, 0.12, 0.06), 1.0], [b, 0.75, Color(1.0, 0.12, 0.06), 1.0]])
	_shine.mesh = halo
	_pane.mesh = Cockpit.outer_pane(c["low"], c["top"], c["pane"])
	for i in 4:
		wheels[i].position = c["wheels"][i]
		wheels[i].scale = Vector3.ONE * c["size"]
	for slot: String in _parts:
		_parts[slot].position = c["parts"][slot]
	_parts["wipers"].rotation.x = c["wiper"]


func _overlay(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# Etwas größer als das Rad, sonst flackern beide Flächen ineinander.
	m.grow = true
	m.grow_amount = 0.012
	return m


func set_hood(open: bool) -> void:
	_hood.rotation.x = 0.85 if open else float(spec()["shut"])


func apply(setup: Dictionary) -> void:
	if setup["car"] != kind:
		_build(setup["car"])
	var col: Color = Parts.PAINTS.get(setup.get("paint", "teal"), LACK)
	_shell.mesh = _once(spec()["body"], col)
	_lid.mesh = _once(spec()["hood"], col)
	for i in 2:
		_door_meshes[i].mesh = _once(spec()["body"] + ["_door_l", "_door_r"][i], col)
	for slot: String in _parts:
		_parts[slot].mesh = Parts.model(setup[slot]) if setup[slot] != "" else null
	# Der Kompressor ragt durch die Haube.
	_parts["engine"].scale = Vector3.ONE * (1.15 if setup["engine"] == "v8k" else 0.95) * float(spec()["engine"])
	var own: String = spec()["wheel"]
	var mesh := _once(own) if own != "" and setup["wheels"] == "stock" else Parts.wheel_mesh(setup["wheels"])
	for w in wheels:
		w.mesh = mesh


## left: fehlende Schläge je Rad. Mit jedem Schlag sitzt es ein Stück gerader.
func show_damage(damage: Array[int], left: Array[int]) -> void:
	for i in 4:
		var bad := left[i] / 9.0
		wheels[i].material_overlay = [null, _worn, _red][damage[i]]
		wheels[i].rotation.z = 0.12 * bad
		wheels[i].position.x = spec()["wheels"][i].x * (1.0 + 0.07 * bad)


func roll(angle: float) -> void:
	for w in wheels:
		w.rotation.x -= angle / float(spec()["size"])
