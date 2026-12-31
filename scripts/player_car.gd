class_name PlayerCar
extends Node3D
## Außenansicht des Spielerautos mit sichtbaren Umbauten.

const LACK := Color(0.68, 0.755, 0.72)
const WHEEL_POS: Array[Vector3] = [Vector3(-0.76, 0.33, -1.22), Vector3(0.76, 0.33, -1.22), Vector3(-0.76, 0.33, 1.2), Vector3(0.76, 0.33, 1.2)]

var wheels: Array[MeshInstance3D] = []
var door_labels: Array[Label3D] = []
var _hood := Node3D.new()
var _parts := {}
var _red: StandardMaterial3D
var _worn: StandardMaterial3D


func _ready() -> void:
	var shell := MeshInstance3D.new()
	shell.mesh = Cars.painted("car_player", LACK)
	add_child(shell)
	var halo := ArrayMesh.new()
	Cars.glow_quads(halo, [[Vector3(-0.5, 0.68, -2.08), 0.95, Color(1.0, 0.92, 0.72), -1.0], [Vector3(0.5, 0.68, -2.08), 0.95, Color(1.0, 0.92, 0.72), -1.0], [Vector3(-0.7, 0.86, 2.08), 0.75, Color(1.0, 0.12, 0.06), 1.0], [Vector3(0.7, 0.86, 2.08), 0.75, Color(1.0, 0.12, 0.06), 1.0]])
	var shine := MeshInstance3D.new()
	shine.mesh = halo
	add_child(shine)

	_hood.position = Vector3(0, 0.98, -0.88)
	add_child(_hood)
	var lid := MeshInstance3D.new()
	lid.mesh = Cars.painted("car_player_hood", LACK)
	_hood.add_child(lid)
	set_hood(false)

	for i in 4:
		var w := MeshInstance3D.new()
		w.position = WHEEL_POS[i]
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
		l.position = Vector3(s * 0.87, 0.62, -0.25)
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
	# Etwas größer als das Rad, sonst flackern beide Flächen ineinander.
	m.grow = true
	m.grow_amount = 0.012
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


## left: fehlende Schläge je Rad. Mit jedem Schlag sitzt es ein Stück gerader.
func show_damage(damage: Array[int], left: Array[int]) -> void:
	for i in 4:
		var bad := left[i] / 9.0
		wheels[i].material_overlay = [null, _worn, _red][damage[i]]
		wheels[i].rotation.z = 0.12 * bad
		wheels[i].position.x = WHEEL_POS[i].x * (1.0 + 0.07 * bad)


func roll(angle: float) -> void:
	for w in wheels:
		w.rotation.x -= angle
