extends Node3D
## Spielablauf: Fahrphysik, Bedienung mit der Hand, Aussteigen, Tanken, Werkstatt und Menüs.

enum State { LOBBY, SHOP, DRIVE, OUT, GARAGE, DEAD, PAUSE }

const START_S := 120.0
const MAX_STEER := 3.6
## Seitenhalt in Kurven. Reicht trocken auch bei voller Fahrt für die engsten Serpentinen (55 m), auf Eis und Geröll bleibt es rutschig.
const CORNER := 16.0
const CORNER_LOOSE := 11.5
## Lenken nur nach links und rechts: So viele Bildpunkte sind es von der Mitte bis zum vollen Einschlag.
const LINE := 300.0
## So lange (s) nach einem Schaden richtet der nächste Stoß keinen weiteren an. Sonst zerlegt ein einziger Unfall das ganze Auto.
const MERCY := 3.0
const TOP_SPEED := 30.0
const REVIVE := 5
## Meter je Ticket am Ende einer Fahrt.
const TICKET_WAY := 1400.0
## So lange bleibt eine Geste stehen, in Sekunden.
const EMOTE_TIME := 3.5
var _emote_t := 0.0
var _wheel_from := Vector2.ZERO
const CAN_FUEL := 30.0
const PUMP_RATE := 11.0
const HURT_MAX := 9
const HURT_LOOSE := 4
const SLOT := Vector3(-0.41, 0.88, -0.2)
## So viele Schläge braucht eine gesprungene Scheibe.
const CRACKS := 5
## Stöße: So viel vom Aufprall eines anderen Autos kommt an, so viel schneller (m/s) macht ein Stoß höchstens,
## und so schnell prallt man höchstens von etwas Festem zurück.
const SHARE := 0.55
const SHOVE := 3.0
const REBOUND := 2.0
## So hoch muss das Auto springen, um über Felsen und Kühe oder über ein anderes Auto zu kommen.
const OVER_LOW := 0.75
const OVER_CAR := 1.25
const SAVE_PATH := "user://einhand.cfg"
const HINTS := {"horn": "Hupen", "wheel": "Lenkrad", "brake": "Bremse", "gas": "Gas", "lever": "Ganghebel", "handbrake": "Handbremse", "mouth": "Tankklappe", "radio": "Radio", "volume": "Lautstärke", "nitro": "Nitro halten", "hop": "Springen", "ride": "Fahrwerk umstellen", "rider": "Nach dem Weg fragen", "key": "Zündschlüssel", "glass": ""}  # Hinweise an der Hand

var state := State.LOBBY
var track: Track
var traffic: Traffic
var weather := Weather.new()
var ui := UI.new()
var sfx := Sfx.new()
var body := Node3D.new()
var outside := PlayerCar.new()
var cockpit := Cockpit.new()
## Was lose im Auto liegt. Hängt am Auto und nicht am Innenraum, der von draußen ausgeblendet ist.
var cargo := Node3D.new()
var hand := Hand.new()
var slots := Slots.new()
var shop := Shop.new()
var events := RoadEvents.new()
var perils := Perils.new()
var wild := Wild.new()
var rider := Rider.new()
## Lehnt sich rechts aus dem Fenster und zielt mit dem Gewehr.
var aiming := false
var stages := Stages.new()
## Wie abgefahren die Reifen sind: 0 neu, 1 blank.
var wear := 0.0
var _wear_told := false
var _bolt := 0.0
var _recoil := 0.0
var _leaned := 0.0
## Höhe über der Straße im offenen Gelände, nur fürs Bild.
var _hill := 0.0
## Federung im Gelände: Bewegung des Aufbaus, letzte Bodenhöhe, Neigung samt Bewegung.
var _hill_v := 0.0
var _floor := 0.0
var _sag := Vector2.ZERO
var goals := Goals.new(self)
## Fahrt auf der Strecke des Tages
var daily := false
## Knapp vorbei: wie oft hintereinander und wie lange die Serie noch gilt.
var _near_n := 0
var _near_t := 0.0
## Sprung über eine Rampe: Höhe, Steigtempo, Nase und Absprungort. Nur fürs Auge, die Fahrt rechnet flach weiter und bleibt so bei allen gleich.
var _hop := 0.0
## Andenken auf dem Armaturenbrett, im Mehrspieler die des Hosts. _water: wie tief das Auto im Bach steht.
var keeps: Array = []
var _water := 0.0
var _hop_v := 0.0
var _hop_nose := 0.0
var _hop_s := -1.0
var jobs := Jobs.new(self)
## Laufender Auftrag des alten Kauzes, siehe jobs.gd
var job: Array = []
var jobs_done := 0
var _truck := MeshInstance3D.new()
var _truck_at := -1
var _spoken := ""
## Parkbucht, neben der das Auto gerade steht.
var bay := {}
var _pull_from := 0.0
var cam := Camera3D.new()
var coop := Coop.new()
var run_seed := 0
var death_text := ""

var save := {"best": 0, "tickets": 10, "unlocked": [], "goals": {"open": [], "next": 0}, "total": 0, "runs": 0, "day": "", "day_best": 0, "keeps": []}
var options := {"gearbox": 0, "pedals": false, "code": "", "glove": 0, "sens": 1.0, "line": false, "car": "wagon", "hints": UI.Hints.ALL}
var setup := Parts.default_setup()

var pos := Vector3.ZERO
var head := 0.0
var vel := Vector3.ZERO
var s := START_S
var lat := 6.2
var steer := 0.0
## Lenken per Linie: Mausstelle und Lenkung beim Zugreifen, und der zuletzt daraus gelenkte Winkel.
var _line_from := Vector2.ZERO
var _line_at := 0.0
var _mercy := 0.0
## Alle Räder kaputt und schon einmal heftig gekracht: Der nächste heftige Aufprall beendet die Fahrt.
var _wreck := false
var gas := 0.0
var brake := 0.0
var gear := 1
var handbrake_on := true
var engine_on := false
var fuel := 100.0
var money := 0
var dist := 0.0
var damage: Array[int] = [0, 0, 0, 0]
var cracks := 0
var rpm := 0.0
var surface := "dry"

var grabbed := ""
var held := {}
var mouse := Vector2(800, 500)
var credit := 0.0
var station: Dictionary = {}
var out_side := -1.0
## Ein- und Aussteigen: Fortschritt 0 bis 1, unter 0 läuft nichts. _step_from: Kamera beim Losgehen, bezogen auf das Auto.
const STEP_TIME := 1.8
## Beim Durchqueren der Tür werden zwei Bilder überblendet: eines mit Karosserie, eines mit Innenraumhülle.
const OUTER := 4
const HULL := 8
var _veil := SubViewport.new()
var _veil_cam := Camera3D.new()
var _veil_rect := TextureRect.new()
var _step := -1.0
var _step_out := true
var _step_from := Transform3D.IDENTITY
var _shut := false
var garage_view := 1
var garage_pick := "stock"

var _grab_angle := 0.0
var _last_angle := 0.0
var _lever_pos := 0.0
var _yaw := 0.0
var _pitch := -0.36
## Freies Umsehen mit gehaltener rechter Maustaste: [Mausstelle, Drehung, Neigung] beim Drücken, sonst leer.
var _look_from: Array = []
## Der Blick bleibt so stehen, bis man kurz rechts klickt oder losfährt.
var _looking := false
var _look_to := Vector2.ZERO
## Aussichtskamera hinter dem stehenden Auto: Drehung, Höhe und wie weit sie schon hinausgeglitten ist.
var scenic := false
var _scene_turn := Vector2(0.5, 0.22)
var _scene_goal := Vector2(0.5, 0.22)
var _scene_drag: Variant = null
var _scene_t := 0.0
## Blickrichtung, zu der die Kamera zurückkehrt, INF: dreht sich immer weiter.
var _scene_rest := INF
## Strecke bis zum Ende des Aquädukts, für die Belohnung.
var _crossed := -1
var _rise := 0.0
## Driftfahrwerk: Strecke des laufenden Drifts, noch nicht ausgezahlte Strecke, Zeit seit dem letzten Querstehen, Stärke des Leuchtens.
var _drift := 0.0
var _drift_bank := 0.0
var _drift_t := 0.0
var _glow := 0.0
## Windschatten 0 bis 1. Rechnet der Host, damit alle gleich schnell sind.
var draft := 0.0
## Sprungfedern: Restzeit bis zum nächsten Sprung.
var _spring := 0.0
var _high := 0.0
## Fliegen: Höhe über der gedachten Straße, Steigtempo, verbogene Flügel (0 heil bis 9), Münzen dieses Flugs und wie weit die Flügel ausgeklappt sind.
var fly := 0.0
var climb := 0.0
## Nase und Querlage in der Luft, nur zum Ansehen.
var _bank := Vector2.ZERO
var bent := 0
var _coins := 0
var _spread := 0.0
var _fly_seen := 0.0
var _doom := ""
var _wings: Array[MeshInstance3D] = []
var _items: Array[Dictionary] = []
var _item_timer := 7.0
var _nitro := 3.0
var _nitro_on := false
var _fall := 0.0
var _empty := 0.0
var _awarded := 0
## In dieser Runde wurde mit W und S gefahren: zählt nicht für die Bestweite.
var _assisted := false
## Fehlende Schläge je Rad. Ab 5 ist es kaputt (rot), darunter locker (gelb), 0 ist heil.
var hurt: Array[int] = [0, 0, 0, 0]
## Drückt die eigene Hand oder Taste gerade Gas oder Bremse?
var own_gas := false
var own_brake := false
## Wer die Handlung gerade ausführt: "host" oder die Kennung eines Gastes.
var who := "host"
## Eigenes Getriebe eines Gastes, solange im fremden Auto das des Hosts gilt.
var _my_gearbox := -1
var _knock := 0.0
var _tunnel := 0.0
## Zeitpunkt, für den der gerechnete Stand gilt.
var stamp := 0
## Schleudern: wie schnell sich das Auto gerade von selbst dreht.
var swing := 0.0
## Wie tief der Kies hier liegt: 0 einzelner Fleck, 1 mitten in einer langen Strecke.
var _deep := 0.0
var _head_lamp := SpotLight3D.new()
var _cabin_lamp := OmniLight3D.new()
var _bill := Node3D.new()
var _nozzle := Node3D.new()
var _stack := Node3D.new()
var _stack_bills: Array[MeshInstance3D] = []
var _stack_mat: StandardMaterial3D
var _stack_open := 0.0
var _front: StandardMaterial3D
var _bill_move := {}  # Schein auf dem Weg in den Schlitz oder zurück zum Stapel
var _pour := 0.0
var _slip := 0.0
var _hose := MeshInstance3D.new()
var _shake := 0.0
var _exit_flash := 0.0
var _dead_t := 0.0
var _mouth_open := false
var _pump_view := false
var _hb_pull := 1.0
var _key_turn := 0.0
var _key_from := 0.0
var _crank := 0.0  # Restzeit, bis der Motor nach dem Drehen läuft
var _slide_t := 0.0
var _scrape_t := 0.0
var _hb_from := Vector2.ZERO
var _hb_want := true
var _drink_t := 0.0
var _gulp_t := 0.0
var _last_uv := -Vector2.ONE
var _lean := 0.0
var _warming := false
var _wipe_sound := 0.0
var _mouse_before := Vector2.ZERO
var _rear := SubViewport.new()
var _rear_cam := Camera3D.new()
var _prev_state := State.DRIVE
var _item_ids := 0


func _ready() -> void:
	_load()
	add_child(sfx)
	add_child(weather)
	add_child(body)
	body.add_child(outside)
	body.add_child(cockpit)
	body.add_child(cargo)
	add_child(slots)
	slots.visible = false
	add_child(shop)
	shop.visible = false
	events.game = self
	add_child(events)
	perils.game = self
	add_child(perils)
	wild.game = self
	add_child(wild)
	rider.game = self
	add_child(rider)
	stages.game = self
	add_child(stages)
	_truck.visible = false
	add_child(_truck)
	# Dieselbe Scheibe von außen, damit man Risse und Schmutz auch dort sieht.
	outside.set_glass(cockpit.glass)
	add_child(cam)
	cam.near = 0.04
	cam.far = 1000
	cam.fov = 76
	body.add_child(hand)
	_head_lamp.position = Vector3(0, 0.9, -2.3)
	_head_lamp.rotation.x = -0.07
	_head_lamp.spot_angle = 40
	_head_lamp.spot_attenuation = 0.7
	_head_lamp.light_color = Color(1.0, 0.80, 0.52)
	# Gras, Pfosten und Bäume werfen lange Schatten im Scheinwerferlicht.
	_head_lamp.shadow_enabled = true
	_head_lamp.shadow_bias = 0.06
	_head_lamp.distance_fade_enabled = false
	body.add_child(_head_lamp)
	_cabin_lamp.position = Vector3(0, 1.42, -0.2)
	_cabin_lamp.omni_range = 2.2
	_cabin_lamp.light_color = Color(1, 0.86, 0.66)
	cockpit.add_child(_cabin_lamp)
	_make_tools()
	_make_mirror()
	_make_veil()
	coop.game = self
	add_child(coop)
	Sfx.on_play = func(n: String, db: float, pitch: float) -> void:
		# Schlucken hört jeder am eigenen Trinken, Klicken gehört nur zum Menü.
		if coop.guest and n in Coop.NOISES:
			coop.command("noise", [Coop.NOISES.find(n), db, pitch])
		elif n not in ["click", "gulp", "ratchet"]:
			coop.share("snd", [n, db, pitch])
	add_child(ui)
	ui.action.connect(_on_action)
	_new_run()
	if coop.net:
		options["code"] = str(coop.net.roomFromUrl())
	_to_lobby()
	_warm_up()
	if OS.is_debug_build() and OS.has_feature("web") and ResourceLoader.exists("res://tests/bridge.gd"):
		var bridge: Node = load("res://tests/bridge.gd").new()
		bridge.set("game", self)
		add_child(bridge)


## Eine Kamera am Heck versorgt alle drei Rückspiegel.
func _make_veil() -> void:
	_veil.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_veil.msaa_3d = get_viewport().msaa_3d
	_veil.positional_shadow_atlas_size = get_viewport().positional_shadow_atlas_size
	add_child(_veil)
	_veil.add_child(_veil_cam)
	_veil_cam.near = cam.near
	_veil_cam.far = cam.far
	_veil_cam.fov = cam.fov
	_veil_cam.cull_mask = cam.cull_mask & ~HULL
	_veil_cam.current = true
	var sheet := CanvasLayer.new()
	sheet.layer = -1
	add_child(sheet)
	_veil_rect.texture = _veil.get_texture()
	_veil_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_veil_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_veil_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil_rect.visible = false
	sheet.add_child(_veil_rect)
	for n: VisualInstance3D in outside.find_children("*", "VisualInstance3D", true, false):
		n.layers = OUTER
	cockpit.hull_layer(HULL)


## amount: 1 zeigt nur das Bild von innen, 0 nur das von außen.
func _blend(amount: float) -> void:
	var on := amount > 0.0 and amount < 1.0
	cam.cull_mask = 0xFFFFF & ~OUTER if on else 0xFFFFF
	_veil_rect.visible = on
	_veil.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	if on:
		if _veil.size != get_window().size:
			_veil.size = get_window().size
		_veil_cam.global_transform = cam.global_transform
		_veil_rect.modulate.a = 1.0 - amount


func _make_mirror() -> void:
	_rear.size = Vector2i(640, 200)
	_rear.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_rear)
	_rear_cam.keep_aspect = Camera3D.KEEP_WIDTH
	_rear_cam.fov = 100
	_rear_cam.far = 260
	_rear_cam.cull_mask = 1
	_rear.add_child(_rear_cam)
	for m in cockpit.mirrors:
		m.set_shader_parameter("view", _rear.get_texture())


## Zeigt hinter einem Ladebild einmal alles, was später plötzlich auftaucht. Der Browser übersetzt
## Shader und lädt Modelle erst beim ersten Zeichnen, sonst ruckelt es mitten im Spiel.
func _warm_up() -> void:
	ui.loading(true)
	var stage := Node3D.new()
	add_child(stage)
	var n := 0
	for id: String in Parts.ITEMS:
		ui.icon(id)
		var m := MeshInstance3D.new()
		m.mesh = Parts.model(id)
		m.position = Vector3(n * 0.8 - 5.0, 0.5, -3.0)
		m.material_overlay = [null, outside._red, outside._worn][n % 3]
		stage.add_child(m)
		n += 1
	# Auch das gerade nicht gewählte Auto samt Innenraum einmal zeigen.
	for id: String in PlayerCar.CARS:
		ui.car_icon(id)
		var other := PlayerCar.new()
		stage.add_child(other)
		var look := Parts.default_setup()
		look["car"] = id
		other.apply(look)
		other.position = Vector3(5.0 if n % 2 else -5.0, 0.2, -4.0)
		n += 1
	for id: String in ["shell", "van_shell", "van_wheel", "van_flap", "van_hull", "van_trim", "van_door_l", "van_door_r"]:
		var cab := MeshInstance3D.new()
		cab.mesh = Cockpit._mesh_of(id)
		cab.position = Vector3(0, 1.0, -2.0)
		stage.add_child(cab)
	n = 0
	for type: String in Cars.TYPES:
		for v in Cars.TYPES[type]["colors"].size():
			var c := MeshInstance3D.new()
			c.mesh = Cars.traffic(type, v)
			c.position = Vector3(n * 1.5 - 14.0, 0, -9)
			stage.add_child(c)
			Cars.axles(type, c)
			n += 1
	track.show_props(stage)
	events.show_all(stage)
	perils.show_all(stage)
	n = 0
	for id: String in Wild.PARTS:
		var thing := MeshInstance3D.new()
		thing.mesh = Kit.baked(id, Wild.PARTS[id])
		thing.position = Vector3(n * 0.7 - 5.0, 0, -8.0)
		stage.add_child(thing)
		n += 1
	for id: String in Beast.PARTS:
		var thing := MeshInstance3D.new()
		thing.mesh = Kit.baked(id, Beast.PARTS[id])
		thing.position = Vector3(n * 0.7 - 12.0, 0.6, -8.5)
		stage.add_child(thing)
		n += 1
	for parts: Dictionary in [Walker.PARTS, Lookout.PARTS]:
		for id: String in parts:
			var thing := MeshInstance3D.new()
			thing.mesh = Kit.baked(id, parts[id])
			thing.position = Vector3(n * 0.5 - 16.0, 0.6, -10.0)
			stage.add_child(thing)
			n += 1
	for kind: String in ["coin", "rock", "balloon"]:
		var toy := MeshInstance3D.new()
		toy.mesh = Soar.mesh(kind)
		toy.scale = Vector3.ONE * (1.0 if kind == "coin" else 0.2)
		toy.position = Vector3(-4.0, 1.0, -7.0)
		stage.add_child(toy)
	cockpit.show_keeps(range(Perils.GIFTS.size()))
	Station.build(stage, track, 40, Vector3(-18, 0, -30), 0.0)
	var machine := Slots.new()
	stage.add_child(machine)
	machine.display({"st": 2, "win": "can", "t": 0.0, "pull": 0.5}, Transform3D(Basis(Vector3.UP, PI / 2), Vector3(2, -0.5, -4)), 1.0)
	var hut := Shop.new()
	stage.add_child(hut)
	hut.display({"st": 2, "offer": "can", "say": "", "t": 0.0}, Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-3, -0.5, -5)), Vector3.ZERO, 1.0, 1.0)
	_truck.mesh = Kit.baked("truck_flat", Station.truck)
	track.obstacles.clear()
	var things: Array[Node3D] = []
	for kind: String in ["money", "weed", "can", "crow", "dog", "radio", "parcel", "eggs", "note", "ice", "photo", "map"]:
		things.append(_item_node(kind))
	# Nur was wirklich im Bild ist, wird vorbereitet. Geld kommt einzeln, mehrfach, in der Hand, innen und draußen vor.
	for i in things.size():
		things[i].position = Vector3(i * 0.13 - 0.64, 1.25, -0.5)
	for i in 6:
		var bill: Node3D = _bill.duplicate() if i % 3 == 0 else _item_node("money")
		if bill.get_parent():
			bill.get_parent().remove_child(bill)
		bill.visible = true
		(cockpit if i < 3 else stage).add_child(bill)
		bill.position = Vector3(i * 0.2 - 0.2, 1.1, -0.5) if i < 3 else Vector3(i * 0.4 - 1.6, 0.9, -1.0)
		things.append(bill)
	var tool := _nozzle.duplicate() as Node3D
	cockpit.add_child(tool)
	tool.visible = true
	tool.position = Vector3(0.2, 1.3, -0.5)
	things.append(tool)
	# Kaputte Räder leuchten draußen rot und gelb.
	outside.show_damage([1, 2, 1, 2] as Array[int], [3, 9, 3, 9] as Array[int])
	sfx.warm_up()
	ui.wheel.prepare(hand.style)
	_warming = true
	for icon in cockpit.wheel_icons:
		icon.visible = true
	# Jede Ansicht bei Tag und bei Nacht, denn das Licht verändert die nötigen Shader.
	for i in 18:
		state = [State.LOBBY, State.DRIVE, State.OUT][(i / 2) % 3]
		weather.hour = 10.0 if i < 7 or i in [14, 15] else 22.0
		# Zuletzt Innenraum und Karosserie zusammen, wie beim Aussteigen.
		if i >= 14:
			state = State.OUT
			_step = 0.5
			_step_from = Transform3D(Basis.IDENTITY, Cockpit.EYE)
		# Draußen leuchtet keine Innenlampe, das ist wieder ein eigener Shader.
		stage.visible = state != State.OUT
		# Der Benzinstrahl samt Spritzern.
		_pour = 1.0
		cockpit._flow = 1.0
		stage.global_transform = cam.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, -1.0, -4))
		if i == 2:
			weather.set_weather("rain")
		elif i == 5:
			weather.set_weather("snow")
		elif i == 8:
			weather.set_weather("dust")
		elif i in [1, 9, 11]:
			weather.strike(0.1, 0.5)
		await get_tree().process_frame
	_warming = false
	_pour = 0.0
	_step = -1.0
	state = State.LOBBY
	weather.hour = 10.0
	weather.set_weather("clear")
	for t in things:
		t.queue_free()
	stage.queue_free()
	outside.show_damage(damage, hurt)
	ui.loading(false)
	print("BEREIT")


func _make_tools() -> void:
	_front = Kit.front()
	var one := MeshInstance3D.new()
	one.mesh = Bill.mesh()
	one.material_override = Bill.material(true)
	_bill.add_child(one)
	add_child(_bill)
	# Geldstapel unten rechts: liegt immer vor der Kamera und nie in Gegenständen.
	_stack_mat = Bill.material(true, true)
	for i in 9:
		var m := MeshInstance3D.new()
		m.mesh = one.mesh
		m.material_override = _stack_mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.position = Vector3(sin(i * 2.1) * 0.006, cos(i * 1.7) * 0.005, i * 0.0135)
		m.rotation.z = sin(i * 3.3) * 0.09
		_stack.add_child(m)
		_stack_bills.append(m)
	cam.add_child(_stack)
	var n := Kit.new()
	n.use(Kit.LEATHER, 0.0, 0.012)
	n.box(Vector3(0, 0.02, 0), Vector3(0.045, 0.11, 0.06), Color(0.55, 0.07, 0.05))
	n.box(Vector3(0, -0.08, 0.01), Vector3(0.034, 0.12, 0.04), Color(0.10, 0.10, 0.10))
	n.use(Kit.CHROME, 0.15, 0.004)
	n.tube(PackedVector3Array([Vector3(0, 0.045, -0.01), Vector3(0, 0.075, -0.06), Vector3(0, 0.08, -0.11), Vector3(0, 0.062, -0.155)]), PackedFloat32Array([0.016, 0.014, 0.012, 0.011]), Color(0.7, 0.7, 0.68), 14)
	n.tube(PackedVector3Array([Vector3(0, -0.01, -0.03), Vector3(0, -0.06, -0.055), Vector3(0, -0.12, -0.03), Vector3(0, -0.14, 0.0)]), PackedFloat32Array([0.005, 0.005, 0.005, 0.005]), Color(0.6, 0.6, 0.58), 8)
	n.node(_nozzle)
	add_child(_nozzle)
	var h := Kit.new().use(Kit.RUBBER)
	h.cyl(Vector3(0, 0.5, 0), 0.018, 0.018, 1.0, 6, Color(0.05, 0.05, 0.06))
	_hose.mesh = h.mesh()
	_hose.custom_aabb = AABB(Vector3(-8, -8, -8), Vector3(16, 16, 16))
	add_child(_hose)


# --- Spielstand und Menüs ---

func _load() -> void:
	var c := ConfigFile.new()
	if c.load(SAVE_PATH) == OK:
		for key: String in save:
			save[key] = c.get_value("save", key, save[key])
		options["gearbox"] = c.get_value("options", "gearbox", 0)
		options["glove"] = clampi(int(c.get_value("options", "glove", 0)), 0, Hand.STYLES.size() - 1)
		hand.style = options["glove"]
		options["sens"] = clampf(float(c.get_value("options", "sens", 1.0)), 0.5, 1.6)
		options["line"] = bool(c.get_value("options", "line", false))
		options["pedals"] = bool(c.get_value("options", "pedals", false))
		options["hints"] = clampi(int(c.get_value("options", "hints", UI.Hints.ALL)), UI.Hints.NONE, UI.Hints.ALL)
		ui.hints = options["hints"]
		options["car"] = str(c.get_value("options", "car", "wagon"))
		if not PlayerCar.CARS.has(options["car"]) or not _owns(options["car"]):
			options["car"] = "wagon"


func _store() -> void:
	var c := ConfigFile.new()
	for key: String in save:
		c.set_value("save", key, save[key])
	c.set_value("options", "gearbox", _my_gearbox if _my_gearbox >= 0 else options["gearbox"])
	c.set_value("options", "glove", options["glove"])
	c.set_value("options", "sens", options["sens"])
	c.set_value("options", "line", options["line"])
	c.set_value("options", "pedals", options["pedals"])
	c.set_value("options", "hints", options["hints"])
	c.set_value("options", "car", options["car"])
	c.save(SAVE_PATH)


func _new_run(fixed_seed := -1) -> void:
	run_seed = fixed_seed if fixed_seed >= 0 else randi()
	death_text = ""
	if track:
		track.queue_free()
		traffic.queue_free()
	track = Track.new()
	add_child(track)
	track.setup(run_seed)
	traffic = Traffic.new()
	add_child(traffic)
	traffic.setup(track)
	for i in _items:
		i["node"].queue_free()
	_items.clear()
	setup = Parts.default_setup()
	setup["car"] = options["car"]
	s = START_S
	lat = 6.2
	pos = track.at(s, lat)
	head = track.heading(s)
	vel = Vector3.ZERO
	steer = 0.0
	swing = 0.0
	gear = 1
	_lever_pos = 0.0 if options["gearbox"] == 0 else 0.4
	handbrake_on = true
	engine_on = false
	_crank = 0.0
	_key_turn = 0.0
	fuel = 100.0
	money = 0
	dist = 0.0
	damage = [0, 0, 0, 0]
	hurt = [0, 0, 0, 0]
	cracks = 0
	_mercy = 0.0
	_wreck = false
	credit = 0.0
	station = {}
	job = []
	jobs_done = 0
	jobs.reset()
	events.reset()
	perils.reset()
	wild.reset()
	rider.reset()
	stages.reset()
	wear = 0.0
	_wear_told = false
	goals.reset()
	_near_n = 0
	_near_t = 0.0
	_hop = 0.0
	_hop_v = 0.0
	_hop_nose = 0.0
	_hop_s = -1.0
	_rise = 0.0
	_crossed = -1
	_leave_scene()
	_look_front()
	keeps = save["keeps"].duplicate()
	cockpit.show_keeps(keeps)
	_truck_at = -1
	_awarded = 0
	_nitro = 3.0
	_drift = 0.0
	_drift_bank = 0.0
	_drift_t = 0.0
	draft = 0.0
	_spring = 0.0
	fly = 0.0
	climb = 0.0
	bent = 0
	_coins = 0
	_doom = ""
	_fall = 0.0
	_empty = 0.0
	_item_timer = 7.0
	_assisted = false
	_drop()
	_drink_t = 0.0
	_hb_pull = 1.0
	# Mal morgens, mal mittags, mal am späten Nachmittag
	weather.hour = [7.5, 10.0, 13.0, 16.0][run_seed % 4]
	weather.set_weather("clear")
	cockpit.clean_glass()
	cockpit.glass.set_shader_parameter("crack", 0.0)
	_dress()
	outside.show_damage(damage, hurt)
	track.update(s, true)
	ui.fade(0.0)


## Zeigt das gewählte Auto mit seinen Teilen von außen und von innen.
func _dress() -> void:
	outside.apply(setup)
	cockpit.set_car(setup["car"])
	cockpit.show_deco(setup)


## Mit Flügeln gibt es ab jetzt Abzweigungen zur Flugstrecke. Gäste bekommen die Stelle zusammen mit der Streckenlänge.
func _open_sky() -> void:
	if setup["wings"] != "" and track.sky_from < 0:
		track.sky_from = track.main.pos.size()


## Flügel: auf dem Dach zusammengeklappt, vor der Kante fahren sie aus. Verbogene hängen schief.
func _show_wings(delta: float) -> void:
	if _wings.is_empty():
		for id: String in ["wing_l", "wing_r"]:
			var m := MeshInstance3D.new()
			m.mesh = Parts.model(id)
			body.add_child(m)
			_wings.append(m)
	var near: bool = track.main.sky and s > (track.main.rail + Track.RAIL_HIGH - 11) * Track.STEP and s < (track.main.rail + track.main.past(Track.RAIL_LOW)) * Track.STEP + 20.0
	var have: bool = setup["wings"] != "" or state == State.GARAGE and garage_pick == "wings"
	_spread = move_toward(_spread, 1.0 if near or airborne() or state == State.GARAGE and garage_pick == "wings" else 0.0, delta * 1.6)
	var open := smoothstep(0.0, 1.0, _spread)
	var roof: float = outside.spec()["tall"]
	for i in 2:
		var sgn: float = [-1.0, 1.0][i]
		_wings[i].visible = have and (open > 0.02 or outside.visible)
		_wings[i].position = Vector3(sgn * (_half().x - 0.20), roof + 0.06 + (1.0 - open) * i * 0.10, 0.15)
		_wings[i].scale = Vector3(lerpf(0.46, 1.0, open), 1.0, 1.0)
		var droop := -0.20 + climb * 0.012 - bent * 0.022 * (1.0 if i == 0 else 0.5)
		_wings[i].rotation.z = sgn * lerpf(PI * 0.985, droop, open)


func _half() -> Vector2:
	return outside.spec()["half"]


## Heute für alle dieselbe Strecke.
static func day_seed() -> int:
	return hash("Strecke " + Time.get_date_string_from_system(true)) & 0x7fffffff


func _owns(id: String) -> bool:
	return save["best"] >= PlayerCar.CARS[id]["unlock"]


func _show_pause() -> void:
	ui.pause(options, not coop.guest and not coop.hosting, save)


func _to_lobby() -> void:
	state = State.LOBBY
	sfx.radio_off()
	_show_lobby()


func _show_lobby(message := "") -> void:
	goals.active()
	ui.lobby(save, options, {"net": coop.net != null, "hosting": coop.hosting, "guest": coop.guest, "room": coop.room, "players": coop.players()}, message)


func _on_action(id: String, value: Variant) -> void:
	match id:
		"gearbox", "pedals", "line":
			options[id] = value
			_store()
			if state == State.PAUSE:
				_show_pause()
			else:
				_show_lobby()
		"hints":
			options["hints"] = value
			ui.hints = value
			ui.hush()
			_store()
			_show_pause()
		"sens":
			options["sens"] = value
			_store()
		"glove":
			options["glove"] = value
			hand.style = value
			_store()
			_show_lobby()
		"car":
			# Ansehen darf man jedes Auto, fahren nur die freigeschalteten.
			options["car"] = value
			setup["car"] = value
			_dress()
			outside.show_damage(damage, hurt)
			_store()
			_show_lobby()
			if coop.hosting:
				coop.net.send(JSON.stringify({"lobby": 1, "car": value}))
		"start", "again", "daily":
			if not _owns(options["car"]):
				_to_lobby()
				return
			if id != "again":
				daily = id == "daily"
			save["runs"] += 1
			_new_run(day_seed() if daily else -1)
			state = State.SHOP
			ui.shop(save, setup, false)
			if coop.hosting:
				coop.net.send(JSON.stringify({"lobby": 1, "car": options["car"], "text": "Gleich geht es los, das Auto wird gerade ausgesucht"}))
		"prebuy":
			save["tickets"] -= Parts.TICKET_PRICE
			setup[Parts.ITEMS[value]["slot"]] = value
			_open_sky()
			# Auch der Innenraum: Würfel, Wackeldackel und Lichterkette hängen dort.
			_dress()
			_store()
			ui.shop(save, setup, false)
		"unlocks":
			ui.shop(save, setup, true)
		"unlock":
			save["tickets"] -= Parts.ITEMS[value]["unlock"]
			save["unlocked"].append(value)
			_store()
			ui.shop(save, setup, true)
		"drive":
			state = State.DRIVE
			ui.close()
			coop.send_start()
			ui.tip("Zündschlüssel drehen, Handbremse lösen, Gas halten", "Du hast nur eine Hand: lenken oder Pedal, nicht beides")
		"host":
			_show_lobby("Raum wird erstellt ...")
			coop.host()
		"join":
			options["code"] = str(value).strip_edges().to_upper()
			if options["code"].length() == 4:
				coop.join(options["code"])
				_show_lobby("Verbinde mit Raum %s ..." % options["code"])
			else:
				_show_lobby("Der Raumcode hat 4 Zeichen.")
		"copy":
			coop.net.copyLink()
			ui.toast("Einladungslink kopiert", "", 2.0, false, true)
		"leave_room":
			coop.leave()
			_own_gearbox_back()
			_new_run()
			_to_lobby()
		"lobby":
			if coop.guest:
				coop.leave()
				_own_gearbox_back()
			elif coop.hosting:
				coop.net.send(JSON.stringify({"lobby": 1, "car": options["car"]}))
			_new_run()
			_to_lobby()
		"revive":
			if not coop.guest:
				save["tickets"] -= REVIVE
				_store()
				_revive()
		"scene":
			_enter_scene()
		"resume":
			state = _prev_state
			ui.close()
		"select":
			garage_pick = value
			_show_garage()
		"view":
			garage_view = value
			garage_pick = ["i4", "stock", "nitro", "cherry"][garage_view]
			_show_garage()
		"buy":
			act("buy", [value])
			if not Parts.shown(garage_pick, setup):
				for next: String in Parts.ITEMS:
					if Parts.ITEMS[next].get("after", "") == garage_pick:
						garage_pick = next
						break
			_show_garage()
		"glow":
			act("glow", [value])
			_show_garage()
		"enter":
			_enter_car()


func _own_gearbox_back() -> void:
	if _my_gearbox >= 0:
		options["gearbox"] = _my_gearbox
	_my_gearbox = -1


func _revive() -> void:
	traffic.clear()
	_leave_scene()
	_look_front()
	# Auf dem Aquädukt ein Stück vor der Absturzstelle, mitten auf den Gleisen.
	var high: bool = track.main.mark[track.index(s)] >= 4
	s = maxf(s - (8.0 if high else 0.0), START_S)
	if track.main.mark[track.index(s)] == 7:
		# Die Flugstrecke beginnt von vorn, im Tunnel vor der Kante.
		s = (track.main.rail + Track.RAIL_HIGH - 16) * Track.STEP
		for o: Dictionary in track.sky_items():
			o["got"] = false
		coop.share("unsky", [])
	fly = 0.0
	climb = 0.0
	bent = 0
	_coins = 0
	_doom = ""
	# Nicht im Abgrund oder in einem Hindernis weitermachen.
	lat = 0.0 if high else (6.2 if track.edges(track.main, track.index(s)).y >= 8.0 else 2.1)
	pos = track.at(s, lat)
	head = track.heading(s)
	vel = Vector3.ZERO
	steer = 0.0
	swing = 0.0
	damage = [0, 0, 0, 0]
	hurt = [0, 0, 0, 0]
	cracks = 0
	_mercy = MERCY
	_wreck = false
	_fall = 0.0
	_empty = 0.0
	fuel = maxf(fuel, 40.0)
	handbrake_on = true
	cockpit.clean_glass()
	cockpit.glass.set_shader_parameter("crack", 0.0)
	outside.show_damage(damage, hurt)
	ui.close()
	ui.fade(0.0)
	state = State.DRIVE


func _show_garage() -> void:
	# Das Menü kommt erst, wenn man draußen steht.
	if stepping():
		return
	var preview := setup.duplicate()
	if garage_pick != "fresh":
		preview[Parts.ITEMS[garage_pick]["slot"]] = garage_pick
	outside.apply(preview)
	outside.set_hood(garage_view == 0)
	ui.garage(setup, save, money, garage_view, garage_pick, out_side > 0.0, wear)


func _enter_car() -> void:
	outside.apply(setup)
	outside.set_hood(false)
	ui.close()
	ui.note("")
	state = State.DRIVE
	_yaw = 0.0
	_pitch = -0.36
	_begin_step(false)


func _begin_step(leaving: bool) -> void:
	_step = 0.0
	_step_out = leaving
	_step_from = body.global_transform.affine_inverse() * cam.global_transform
	_shut = false
	_drop()
	# Aus der Lage der Hand lesen die Mitspieler ab, welche Tür aufgeht.
	hand.position = Vector3(out_side * 0.70, 0.80, -0.30)
	Sfx.play("door_open")


func stepping() -> bool:
	return _step >= 0.0


## Wie weit eine Tür in diesem Teil des Ein- oder Aussteigens offen steht.
static func door_open(t: float) -> float:
	return smoothstep(0.0, 0.30, t) - smoothstep(0.70, 0.95, t)


## Türen und Fortschritt. Steigt ein Mitfahrer ein oder aus, geht seine Tür bei allen auf und zu.
func _update_step(delta: float) -> void:
	if stepping():
		if state not in [State.DRIVE, State.OUT, State.GARAGE]:
			_step = -1.0
		else:
			_step += delta / STEP_TIME
			if _step > 0.86 and not _shut:
				_shut = true
				Sfx.play("door_close")
			if _step >= 1.0:
				_step = -1.0
				if state == State.GARAGE:
					_show_garage()
	var open := Vector2.ZERO
	if stepping():
		open[0 if out_side < 0.0 else 1] = door_open(_step)
	for m: Dictionary in coop.mates.values():
		if m["step"] >= 0.0:
			m["step"] += delta / STEP_TIME
			var i := 0 if m["side"] < 0.0 else 1
			open[i] = maxf(open[i], door_open(m["step"]))
			if m["step"] >= 1.0:
				m["step"] = -1.0
	# Ein Anhalter steigt auf der Beifahrerseite ein und aus.
	open.y = maxf(open.y, rider.door)
	cockpit.swing(open)
	outside.swing(open)


## Weg der Kamera: vom Sitz zur Tür, seitlich hinaus mit Blick nach vorn ins Auto, dann zurücktreten. Beim Einsteigen rückwärts.
func _step_camera() -> void:
	var half := _half()
	var van := half.y > 2.0
	var goal: Array = _outside_view(true)
	var keys := [[Vector3(out_side * 0.42, 1.27, 0.12 if van else 0.30), Vector3(out_side * 0.30, 0.82, -0.75)],
		[Vector3(out_side * (half.x + 0.34), 1.30, -0.12 if van else 0.14), Vector3(out_side * 0.05, 0.74, -0.70)]]
	if not _step_out and absf(_step_from.origin.z) > 1.3:
		# Wer vorn oder am Heck steht, geht erst neben die Tür, sonst liefe man durch sie hindurch.
		keys.append([Vector3(out_side * (half.x + 1.9), 1.5, 0.1), Vector3(0, 0.8, -0.4)])
	var here := [_step_from.origin, _step_from.origin - _step_from.basis.orthonormalized().z * 1.3]
	if _step_out:
		keys.push_front(here)
		keys.append(goal)
	else:
		var seat := Basis.from_euler(Vector3(_pitch, _yaw, 0))
		keys.push_front([Cockpit.EYE, Cockpit.EYE - seat.z * 1.3])
		keys.append(here)
		keys.reverse()
	# Gleichmäßig nach Weglänge, sonst rast die Kamera durch lange Abschnitte und klebt in kurzen.
	const PARTS := 12
	var lengths := PackedFloat32Array([0.0])
	var last := _between(keys, 0.0)
	for n in range(1, (keys.size() - 1) * PARTS + 1):
		var here2 := _between(keys, n / float(PARTS))
		lengths.append(lengths[-1] + last[0].distance_to(here2[0]) + last[1].distance_to(here2[1]) * 0.35)
		last = here2
	var want := smoothstep(0.0, 1.0, _step) * lengths[-1]
	var n := clampi(lengths.bsearch(want), 1, lengths.size() - 1)
	var point := _between(keys, (n - 1 + inverse_lerp(lengths[n - 1], maxf(lengths[n], lengths[n - 1] + 0.0001), want)) / PARTS)
	cam.global_transform = body.global_transform * Transform3D(Basis.IDENTITY, point[0]).looking_at(point[1])


## Weiche Kurve durch die Stationen [Ort, Blickziel].
static func _between(keys: Array, at: float) -> Array[Vector3]:
	var i := mini(int(at), keys.size() - 2)
	var f := at - i
	var point: Array[Vector3] = []
	for k in 2:
		var b: Vector3 = keys[i][k]
		var c: Vector3 = keys[i + 1][k]
		var a: Vector3 = keys[i - 1][k] if i > 0 else b
		var d: Vector3 = keys[i + 2][k] if i + 2 < keys.size() else c
		point.append(b.cubic_interpolate(c, a, d, f))
	return point


func _die(reason: String) -> void:
	if state == State.DEAD:
		return
	state = State.DEAD
	death_text = reason
	_dead_t = 0.0
	_drop()
	cockpit.glass.set_shader_parameter("crack", float(CRACKS))
	var won := maxi(int(dist / TICKET_WAY) - _awarded, 0)
	_awarded += won
	save["tickets"] += won
	if not _assisted:
		save["best"] = maxi(save["best"], int(dist))
		if daily and not coop.guest:
			var today := Time.get_date_string_from_system(true)
			save["day_best"] = maxi(save["day_best"] if save["day"] == today else 0, int(dist))
			save["day"] = today
	_store()
	ui.death(reason, int(dist), save["best"], won, save["tickets"], REVIVE, coop.guest)


# --- Eingabe ---

func _unhandled_input(event: InputEvent) -> void:
	if scenic and state == State.DRIVE:
		_scene_input(event)
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and aiming:
		if event.pressed:
			_lower_gun()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and state == State.DRIVE and not stepping():
		if event.pressed:
			_look_from = [event.position, _yaw, _pitch]
		elif not _look_from.is_empty():
			# Nur kurz geklickt: wieder nach vorn.
			if event.position.distance_to(_look_from[0]) < 12.0:
				_look_front()
			_look_from = []
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		mouse = _aim(event.position)
		if event.pressed:
			if state == State.DRIVE:
				_press()
			elif state == State.OUT:
				_press_outside()
		else:
			_drop()
	elif event.is_action_pressed("ui_cancel"):
		if stepping():
			return
		if state in [State.DRIVE, State.OUT]:
			_prev_state = state
			state = State.PAUSE
			_drop()
			_show_pause()
		elif state == State.PAUSE:
			_on_action("resume", null)


func _me() -> String:
	return str(coop.net.myId()) if coop.guest else "host"


func _lower_gun() -> void:
	if aiming:
		aiming = false
		act("gun", [0.0])


func _shoot() -> void:
	if _bolt > 0.0:
		return
	_bolt = 1.1
	_recoil = 1.0
	if coop.guest:
		Sfx.play("shot", 2.0)
	act("shot", [float(wild.aimed(cam.project_ray_origin(mouse), cam.project_ray_normal(mouse)))])


## Blick wieder nach vorn.
func _look_front() -> void:
	_looking = false
	_look_from = []


## Gerade parkt das Auto an einem Ort mit Aussicht: Plattform auf dem Aquädukt oder ein Aussichtspunkt.
func _at_view() -> bool:
	if state != State.DRIVE or not handbrake_on or vel.length() > 0.3 or stepping() or _fall > 0.0:
		return false
	var i := track.index(s)
	if track.main.mark[i] in [5, 6]:
		return true
	return not _lookout().is_empty()


## Der Aussichtspunkt, auf dessen Platz das Auto gerade steht.
func _lookout() -> Dictionary:
	return track.peril("view", s, 0.0, 0.0) if lat > 29.0 else {}


## Wie weit man hier schauen kann, 0 bis 1. Im Tunnel davor lichtet sich der Dunst schon.
func _outlook() -> float:
	if not track.peril("view", s, 0.0, 0.0).is_empty():
		return smoothstep(13.0, 32.0, lat) * 1.18
	if track.main.rail < 0:
		return 0.0
	var n := s / Track.STEP - track.main.rail
	return smoothstep(Track.RAIL_TUNNEL + 16.0, Track.RAIL_HIGH - 4.0, n) * (1.0 - smoothstep(Track.RAIL_LOW + 2.0, Track.RAIL_OUT, n - track.main.past(0)))


func _enter_scene() -> void:
	if not _at_view():
		return
	_drop()
	_look_front()
	scenic = true
	_scene_t = 0.0
	_scene_drag = null
	_scene_turn = Vector2(0.5, 0.20)
	_scene_goal = _scene_turn
	_scene_rest = INF
	ui.hush()
	var f := _lookout()
	if not f.is_empty():
		# Der Blick geht über das Auto hinweg ins Tal, egal wie es steht.
		_scene_rest = wrapf(track.heading(s) - PI / 2 + 0.16 - head, -PI, PI)
		_scene_turn = Vector2(_scene_rest, 0.50)
		_scene_goal = _scene_turn
		shout(Lookout.TITLES[Lookout.which(f)])


func _leave_scene() -> void:
	if not scenic:
		return
	scenic = false
	ui.scene("")


## In der Aussicht: ziehen dreht die Kamera, kurz klicken oder eine Taste bringt zurück ans Steuer.
func _scene_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		if event.pressed:
			_scene_drag = [event.position, _scene_goal]
		elif _scene_drag != null:
			if event.position.distance_to(_scene_drag[0]) < 10.0 and _scene_t > 0.6:
				_leave_scene()
			_scene_drag = null
	elif event is InputEventMouseMotion and _scene_drag != null:
		var d: Vector2 = (event.position - _scene_drag[0]) / get_viewport().get_visible_rect().size
		_scene_goal = Vector2(_scene_drag[1].x - d.x * 4.5, clampf(_scene_drag[1].y + d.y * 1.6, 0.03, 1.1))
	elif event is InputEventKey and event.pressed:
		_leave_scene()


## Die Kamera gleitet hinter das Auto und dreht sich danach ganz langsam weiter, solange niemand sie anfasst.
func _scene_camera(delta: float) -> void:
	_scene_t += delta
	if _scene_drag == null and _scene_t > 3.0:
		if is_finite(_scene_rest):
			# Am Aussichtspunkt schweift der Blick nur ein wenig hin und her.
			_scene_goal.x = lerpf(_scene_goal.x, _scene_rest + sin((_scene_t - 3.0) * 0.11) * 0.42, 1.0 - exp(-0.5 * delta))
		else:
			_scene_goal.x += delta * 0.035
	_scene_turn = _scene_turn.lerp(_scene_goal, 1.0 - exp(-5.0 * delta))
	var out := is_finite(_scene_rest)
	# Am Aussichtspunkt steht die Kamera höher und schaut über das Auto hinweg ins Tal.
	var far := 10.0 if out else 5.6 + _half().y * 0.8
	var b := Basis(Vector3.UP, head + _scene_turn.x) * Basis(Vector3.RIGHT, -_scene_turn.y)
	var goal := body.position + Vector3.UP * 1.25
	var at := goal + b.z * far
	# Nicht in den Hang oder unter die Straße tauchen.
	at.y = maxf(at.y, body.position.y + 0.55)
	var tf := Transform3D(Basis.IDENTITY, at).looking_at(goal + Vector3.UP * 0.55 - (Vector3(b.z.x, 0, b.z.z).normalized() * 10.0 if out else Vector3.ZERO))
	cam.global_transform = cam.global_transform.interpolate_with(tf, 1.0 - exp(-(1.2 + _scene_t * 4.0) * delta))


func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		if ui.wheel.visible:
			# Solange das Rad offen ist, bleibt die Hand stehen und die Maus wählt.
			ui.wheel.point(_wheel_from, event.position)
		else:
			mouse = _aim(event.position)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_MIDDLE:
		_gesture(event)


## Darf die Hand gerade eine Geste zeigen? Sie muss frei und im Bild sein.
func _idle_hand() -> bool:
	return state in [State.DRIVE, State.OUT] and not stepping() and not scenic and not aiming and grabbed == "" and held.is_empty()


func _gesture(event: InputEventMouseButton) -> void:
	if event.pressed:
		if _idle_hand():
			_wheel_from = event.position
			ui.wheel.open(event.position, hand.style)
	elif ui.wheel.visible:
		var n: int = ui.wheel.close()
		if n > 0 and _idle_hand():
			hand.emote = n
			hand.punch = 0.6
			_emote_t = Hand.EMOTES[n].get("time", EMOTE_TIME)
			sfx.local("click")
		mouse = _aim(event.position)


## Nach ein paar Sekunden oder sobald die Hand etwas anderes tut, ist die Geste vorbei. Ein ganzes Herz bleibt, solange man es hält.
func _hold_gesture(delta: float) -> void:
	_emote_t = maxf(_emote_t - delta, 1.5 if hand.joined else 0.0)
	if _emote_t <= 0.0 or not _idle_hand():
		hand.emote = 0
	if ui.wheel.visible and not _idle_hand():
		ui.wheel.close()


## „Fahr wie ich“: Links und rechts, oben und unten sind vertauscht.
func _aim(at: Vector2) -> Vector2:
	if state in [State.DRIVE, State.OUT] and not job.is_empty() and job[0] == "drunk" and job[2] == 0:
		return get_viewport().get_visible_rect().size - at
	return at



func _ray() -> Array[Vector3]:
	var inv := body.global_transform.affine_inverse()
	return [inv * cam.project_ray_origin(mouse), inv.basis * cam.project_ray_normal(mouse)]


func _near(node: Node3D, radius: float) -> bool:
	return not cam.is_position_behind(node.global_position) and cam.unproject_position(node.global_position).distance_to(mouse) < radius


func _spot_near(at: Vector3, radius: float) -> bool:
	return not cam.is_position_behind(at) and cam.unproject_position(at).distance_to(mouse) < radius


func _press() -> void:
	if stepping():
		return
	if aiming:
		_shoot()
		return
	if wild.hunting() and wild.now["gun"] == "" and _spot_near(wild.gun_at(), 90.0):
		_drop()
		_look_front()
		aiming = true
		act("gun", [1.0])
		return
	if money > 0 and _bill_move.is_empty() and _at_stack():
		held = {"kind": "bill"}
		Sfx.play("bill")
		return
	# Lose Dinge zuerst, sie fliegen vor allem anderen.
	for it in _items:
		if _near(it["node"], 95.0) and _reachable(it):
			_grab_item(it)
			return
	if rider.aboard() and _spot_near(rider.face(), 120.0):
		hand.punch = 0.5
		act("ask")
		return
	if not station.is_empty() and _looking_at_pump():
		if _near(_nozzle, 90.0):
			if not coop.holder(Coop.NOZZLE).is_empty():
				ui.toast("Den Zapfhahn hält schon jemand", "", 2.0)
			elif credit <= 0.0 and fuel < 99.0:
				ui.toast("Erst bezahlen", "Nimm einen Schein vom Stapel unten rechts und schieb ihn in den Schlitz", 3.0, true)
			else:
				held = {"kind": "nozzle"}
			return
	if not bay.is_empty() and bay["kind"] == "shop" and _looking_at_pump():
		if _spot_near(shop.bell(), 80.0):
			hand.punch = 0.7
			act("ring")
			return
		if bay["st"] == 2 and bay["offer"] != "" and _spot_near(shop.slip(), 110.0):
			hand.punch = 0.5
			act("accept")
			return
	if not bay.is_empty() and bay["kind"] == "slots" and _looking_at_pump():
		if bay["st"] == 0 and _spot_near(slots.global_transform * Slots.BUTTON, 75.0):
			hand.punch = 0.6
			act("press")
			return
		if bay["st"] == 2 and _spot_near(slots.handle(), 110.0):
			grabbed = "drawer"
			_pull_from = mouse.y - bay["pull"] * 110.0
			return
	var r := _ray()
	var hit := cockpit.pick(r[0], r[1])
	match hit["id"]:
		"horn":
			grabbed = "horn"
			act("horn")
		"wheel":
			grabbed = "wheel"
			_last_angle = _wheel_angle()
			_grab_angle = _last_angle - steer
			_line_from = Vector2(mouse.x, steer)
			_line_at = steer
		"gas", "brake", "lever", "volume", "nitro", "glass":
			grabbed = hit["id"]
		"handbrake":
			grabbed = "handbrake"
			_hb_from = Vector2(mouse.y, 1.0 if handbrake_on else 0.0)
			_hb_want = handbrake_on
		"key":
			grabbed = "key"
			_key_from = mouse.x
		"hop":
			hand.punch = 0.6
			act("hop")
		"ride":
			hand.punch = 0.4
			act("ride")
		"radio":
			act("radio", [0.0 if sfx.radio_on else 1.0])
		"exit_l", "exit_r":
			_try_exit(-1.0 if hit["id"] == "exit_l" else 1.0)


func _drop() -> void:
	if held.get("kind", "") == "item":
		var it: Dictionary = held["item"]
		if not bay.is_empty() and bay["kind"] == "shop" and bay["st"] == 2 and _looking_at_pump() and it["kind"] in Jobs.REST and (_spot_near(shop.give(), 230.0) or _spot_near(shop.slip(), 230.0)):
			act("give", [float(it["id"])])
		act("release", [float(it["id"])])
	elif held.get("kind", "") == "bill":
		_bill_move = {"t": 0.0, "slot": _pump_zone(SLOT, 0.24), "from": _bill.global_transform}
		if _bill_move["slot"]:
			Sfx.play("bill")
	held = {}
	grabbed = ""


## Jede Handlung läuft hier durch: allein oder als Host sofort, als Gast über den Host.
func act(cmd: String, args: Array = []) -> void:
	if coop.guest:
		coop.command(cmd, args)
		# Eigene Handlungen wirken sofort, der Host bestätigt sie kurz darauf.
		if cmd == "horn":
			Sfx.play("horn" if setup["horn"] == "" else "airhorn")
		elif cmd == "steer" or Coop.PREDICT.has(cmd):
			who = str(coop.net.myId())
			apply(cmd, args)
			who = "host"
	else:
		apply(cmd, args)


func _item(id: float) -> Dictionary:
	for it in _items:
		if it["id"] == int(id):
			return it
	return {}


func apply(cmd: String, args: Array) -> void:
	match cmd:
		"steer":
			steer = clampf(steer + args[0], -MAX_STEER, MAX_STEER)
		"handbrake":
			if handbrake_on and (coop.anyone_out() or is_out()):
				ui.toast("Warte, bis alle wieder im Auto sind")
				coop.share("toast", ["Warte, bis alle wieder im Auto sind", ""])
				return
			if handbrake_on == (args[0] > 0.5):
				return
			handbrake_on = args[0] > 0.5
			Sfx.play("brake_on" if handbrake_on else "brake_off")
		"ignite":
			if not engine_on:
				engine_on = true
				_crank = 2.7
				Sfx.play("start")
		"radio":
			if sfx.radio_on != (args[0] > 0.5):
				sfx.toggle_radio()
		"ask":
			rider.again()
		"horn":
			_horn()
		"gun":
			wild.take_gun(who, args[0] > 0.5)
		"shot":
			if wild.hunting() and wild.now["gun"] == who:
				Sfx.play("shot", 2.0)
				wild.shot(int(args[0]))
		"gear":
			gear = clampi(int(args[0]), -1, 5 if options["gearbox"] > 0 else 1)
			_lever_pos = clampf(args[1], 0.0, 1.0)
			Sfx.play("gear")
		"wipe":
			cockpit.wipe(Vector2(args[0], args[1]))
			coop.share("wipe", args)
		"money":
			var it := _item(args[0])
			if not it.is_empty() and it["kind"] == "money" and it.get("by", "") == who:
				money += 1
				tally("money")
				Sfx.play("coin")
				it["node"].queue_free()
				_items.erase(it)
		"take":
			var it := _item(args[0])
			# Greifen zwei zugleich, bekommt es der Erste.
			if not it.is_empty() and it.get("feed", 0.0) <= 0.0 and it.get("by", "") in ["", who]:
				it["by"] = who
				it["held"] = true
				it.erase("spot")
				it["fly"] = false
				it["stay"] = false
				it.erase("back")
		"release":
			var it := _item(args[0])
			if it.is_empty() or it.get("by", "") != who:
				return
			it["by"] = ""
			it["held"] = false
			var from: Vector3 = it["node"].position
			if it.has("home") and not bay.is_empty():
				# Über dem Auto losgelassen, bleibt es dort. Sonst zurück an seinen Platz.
				if not (it["kind"] in Jobs.REST and absf(from.x) < 0.95):
					it["spot"] = it["home"]
					return
				it.erase("home")
			if it["kind"] in Jobs.REST and from.z > 0.62 and absf(from.x) < 0.85:
				# Hinten abgelegt: bleibt genau dort, auch in Kurven.
				it["back"] = Vector3(clampf(from.x, -0.5, 0.5), 0.60, clampf(from.z, 0.95, 1.35))
				Sfx.play("thud", -12.0, 1.4)
			if it["kind"] == "crow":
				Sfx.play("caw", 0.0)
				Sfx.play("wings", 0.0)
			if not it["kind"] in Jobs.REST:
				var side := signf(from.x + 0.01)
				it.merge({"fly": true, "t": 0.0, "time": 0.6, "from": from, "via": from + Vector3(side * 0.8, 0.3, -0.2), "to": from + Vector3(side * 3.0, 0.3, 1.0)}, true)
		"feed":
			# Das Maul hält den Kanister selbst fest und trinkt ihn in einem Zug leer.
			var it := _item(args[0])
			if not it.is_empty() and it["kind"] == "can" and it.get("feed", 0.0) <= 0.0 and fuel < 99.0 and it.get("by", "") == who:
				it["by"] = ""
				it["held"] = false
				it["fly"] = false
				it["feed"] = CAN_FUEL
		"pay":
			if money > 0 and not station.is_empty():
				money -= 1
				credit += 60.0
				Sfx.play("coin")
		"fuel":
			var add := minf(minf(clampf(args[0], 0.0, 3.0), credit), 100.0 - fuel)
			credit -= add
			fuel += add
			if add > 0.0:
				_drink_t = 0.25
				if credit <= 0.01 or fuel >= 99.99:
					_drink_t = 0.0
					credit = 0.0 if credit <= 0.01 else credit
					Sfx.play("burp")
					shout("Ausgetrunken", "Häng den Zapfhahn zurück: einfach loslassen", true)
		"hit":
			if int(args[0]) == 5:
				_hit_wings()
			elif int(args[0]) == 4:
				_hit_glass()
			else:
				_hit_wheel(clampi(int(args[0]), 0, 3))
		"keep":
			# Andenken vom Tisch nehmen: Alle im Auto bekommen es.
			if perils.has_gift(bay) and not coop.guest:
				bay["st"] = 3
				coop.share("keep", [bay["gift"]], true)
				keep(bay["gift"])
				if not bay["gift"] in keeps:
					keeps.append(bay["gift"])
					cockpit.show_keeps(keeps)
		"ring":
			if not bay.is_empty() and bay["kind"] == "shop":
				jobs.ring(bay)
		"accept":
			if not bay.is_empty() and bay["kind"] == "shop":
				jobs.accept(bay)
		"give":
			var it := _item(args[0])
			if not it.is_empty() and it.get("by", "") == who and not bay.is_empty() and bay["kind"] == "shop":
				jobs.give(bay, it)
		"press":
			if not bay.is_empty() and bay["kind"] == "slots" and bay["st"] == 0:
				bay["st"] = 1
				bay["t"] = 0.0
				bay["win"] = "" if coop.guest else Slots.pick_win(randf())
				Sfx.play("click", 4.0)
		"pull":
			if not bay.is_empty() and bay["kind"] == "slots" and bay["st"] == 2:
				bay["pull"] = clampf(maxf(bay["pull"], args[0]), 0.0, 1.0)
				if bay["pull"] >= 1.0 and not coop.guest:
					bay["st"] = 3
					Sfx.play("gear")
					var win: Array = {"money": ["money"], "two": ["money", "money"], "can": ["can"]}[bay["win"]]
					for n in win.size():
						spawn_item(win[n])
						var spot := Slots.OUT + Vector3(0, 0, (n - (win.size() - 1) * 0.5) * 0.3)
						_items[-1].merge({"spot": spot, "home": spot, "bay": bay["i"], "fly": false}, true)
					shout("Gewonnen", {"money": "Ein Geldschein", "two": "Zwei Geldscheine", "can": "Ein voller Kanister"}[bay["win"]] + ". Greif zu")
		"buy":
			var item: Dictionary = Parts.ITEMS[args[0]]
			if money >= item["price"] and _in_garage() and (not item.has("after") or setup[item["slot"]] == item["after"]):
				money -= item["price"]
				if args[0] == "fresh" or item["slot"] == "wheels" and item["price"] > 0:
					wear = 0.0
					_wear_told = false
				if args[0] != "fresh":
					setup[item["slot"]] = args[0]
				cockpit.show_deco(setup)
				Sfx.play("coin")
				if not coop.guest:
					_open_sky()
		"glow":
			if setup["drift"] == "drift2" and _in_garage():
				setup["glow"] = Parts.GLOWS.keys()[clampi(int(args[0]), 0, Parts.GLOWS.size() - 1)]
				Sfx.play("click", 2.0)
		"hop":
			if setup["springs"] != "" and _spring <= 0.0 and _hop == 0.0 and _fall == 0.0 and not airborne() and state == State.DRIVE and not handbrake_on:
				_spring = 9.0 if setup["springs"] == "spring1" else 6.0
				var push := 5.3 if setup["springs"] == "spring1" else 6.6
				bounce(push)
				coop.share("hop", [push], true)
				Sfx.play("bump", 2.0, 1.5)
		"ride":
			if setup["chassis"] != "":
				setup["ride"] = "" if setup["ride"] == "high" else "high"
				Sfx.play("click", 4.0)
				shout("Fahrwerk hoch" if setup["ride"] == "high" else "Fahrwerk tief", "Fürs Gelände" if setup["ride"] == "high" else "Für die Straße")


## Federn stoßen das Auto hoch.
func bounce(push: float) -> void:
	_hop_v = push
	_hop_s = s
	_hop = 0.001


func is_out() -> bool:
	return state in [State.OUT, State.GARAGE]


func _horn() -> void:
	var loud: bool = setup["horn"] != ""
	Sfx.play("airhorn" if loud else "horn")
	if not coop.guest:
		perils.honk(loud)
		wild.honk()
		rider.honk()
	for c in traffic.cars:
		var d: float = c["s"] - s
		if c["dir"] == 1 and d > 0.0 and d < (90.0 if loud else 45.0) and absf(c["lat"] - lat) < 2.5 and c["kind"] == "normal":
			c["goal"] = 2.1 if c["goal"] > 4.0 else 6.2
		elif loud and d > 0.0 and d < 130.0 and c["kind"] in ["wrong", "cross", "drunk"]:
			# Die Zughupe weckt auch Betrunkene und Geisterfahrer auf.
			c["kind"] = "normal"
			c["goal"] = 6.2 if c["dir"] == 1 else -6.2


func _try_exit(side: float) -> void:
	if not handbrake_on or vel.length() > 0.6:
		_exit_flash = 2.0
		ui.toast("Zieh die Handbremse, um auszusteigen")
		return
	if _in_garage(3.8) and not _in_garage():
		ui.toast("Fahr noch ein Stück hinein", "Das Tor muss hinter dir zugehen können")
		return
	out_side = side
	_begin_step(true)
	if _in_garage():
		state = State.GARAGE
		garage_view = 1
		garage_pick = setup["wheels"]
	else:
		state = State.OUT


func _wheel_angle() -> float:
	var c := cam.unproject_position(cockpit.wheel.global_position)
	var d := mouse - c
	return d.angle()


# --- Hauptschleife ---

func _process(delta: float) -> void:
	# Stockt der Rechner kurz, holt die Fahrt die Zeit in kleinen Schritten nach. Sonst zöge es im Mehrspieler alle anderen zurück.
	delta = minf(delta, 0.3 if coop.guest or coop.hosting else 0.05)
	_shake = maxf(_shake - delta * 1.6, 0.0)
	if _warming:
		_present(delta)
		return
	coop.process(delta)
	if coop.guest and state not in [State.LOBBY, State.SHOP]:
		_follow(delta)
	elif state != State.PAUSE or coop.hosting:
		var steps := maxi(ceili(delta / 0.02), 1)
		for i in steps:
			_simulate(delta / steps)
	stamp = Coop.now()
	_present(minf(delta, 0.05))


func _simulate(delta: float) -> void:
	_mercy = maxf(_mercy - delta, 0.0)
	var driving := state == State.DRIVE
	var running := state in [State.DRIVE, State.OUT, State.GARAGE] or (state == State.PAUSE and coop.hosting)
	gas = 0.0
	brake = 0.0
	_nitro_on = false
	if driving:
		_use_hand(delta)
		if options["pedals"]:
			_assisted = _assisted or Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_S)
			gas = maxf(gas, 1.0 if Input.is_physical_key_pressed(KEY_W) else 0.0)
			brake = maxf(brake, 1.0 if Input.is_physical_key_pressed(KEY_S) else 0.0)
	own_gas = gas > 0.0
	own_brake = brake > 0.0
	if running:
		gas = 1.0 if coop.grabbing("gas") else gas
		brake = 1.0 if coop.grabbing("brake") else brake
		if coop.grabbing("nitro"):
			_burn_nitro(delta)
	if _fall > 0.0:
		_fall += delta
		vel.y -= 14.0 * delta
		pos += vel * delta
		if _doom != "" and _fall > 1.5:
			_die(_doom)
		elif _fall > (1.7 if track.main.mark[track.index(s)] < 4 else 2.6):
			_die("Du bist in den Canyon gefallen" if track.main.mark[track.index(s)] < 4 else "Du bist vom Aquädukt gestürzt")
	elif running or state == State.DEAD:
		_drive(delta)
	if state not in [State.LOBBY, State.SHOP]:
		traffic.density = 1.0 + dist / 7000.0
		traffic.update(delta, s, lat, vel.dot(Track.dir(track.heading(s))))
		if _fall == 0.0 and state != State.GARAGE:
			_collide()
	track.update(s)
	if track.choose(pos, s):
		traffic.swap_paths()
		var p := track.project(pos, s)
		s = p.x
		lat = p.y
	if Vector2(pos.x, pos.z).length() > 2500.0:
		var off := -pos
		track.shift(off)
		pos += off
	if running:
		_wind(delta)
		_count_drift(delta)
		_gather()
		_spring = maxf(_spring - delta, 0.0)
		_update_items(delta)
		jobs.update(delta)
		_update_station(delta)
		_cross()
		_update_glass(delta)
		_near_miss(delta)
		_wear_down(delta)
		dist = maxf(dist, s - START_S)
		if fuel <= 0.0 and vel.length() < 0.6:
			_empty += delta
			if _empty > 7.0:
				_die("Dein Tank ist leer")
		else:
			_empty = 0.0


## Windschatten: dicht hinter einem anderen Auto, das in dieselbe Richtung fährt.
func _wind(delta: float) -> void:
	var goal := 0.0
	var v := vel.length()
	if setup["spoiler"] != "" and v > 11.0:
		var far := 24.0 if setup["spoiler"] == "wing1" else 36.0
		for c in traffic.cars:
			var gap: float = c["s"] - s - c["half"].y - _half().y
			if c["dir"] > 0 and not c["alt"] and gap > 0.5 and gap < far and absf(c["lat"] - lat) < 1.5 and c["v"] > 6.0:
				goal = maxf(goal, 1.0 - 0.5 * gap / far)
	draft = move_toward(draft, goal, delta * (0.9 if goal > draft else (0.33 if setup["spoiler"] == "wing2" else 1.5)))


## Winkel zwischen Nase und Fahrtrichtung.
func _slant() -> float:
	return atan2(vel.dot(Track.side(head)), maxf(absf(vel.dot(Track.dir(head))), 0.1))


func _count_drift(delta: float) -> void:
	if setup["drift"] == "":
		return
	if absf(_slant()) > 0.16 and vel.length() > 9.0 and _hop == 0.0:
		_drift += vel.length() * delta
		_drift_t = 0.0
		return
	_drift_t += delta
	if _drift_t < 0.5 or _drift == 0.0:
		return
	var far := int(_drift)
	_drift = 0.0
	if far < 20:
		return
	tally("drift", far)
	_drift_bank += far
	var need := 100.0 if setup["drift"] == "drift1" else 70.0
	var won := int(_drift_bank / need)
	_drift_bank -= won * need
	money += won
	if won > 0:
		Sfx.play("coin")
	shout("%d m Drift" % far, "Das gibt $%d" % won if won > 0 else "")


## Wer heil über das Aquädukt kommt, hört es. Geld gibt es dafür nicht.
func _cross() -> void:
	var i := track.index(s)
	if track.main.rail < 0 or track.main.sky:
		return
	var n := i - track.main.rail
	if n >= Track.RAIL_HIGH and n < Track.RAIL_LOW and _crossed != -2 - track.main.rail:
		_crossed = track.main.rail
	elif n >= Track.RAIL_LOW and _crossed == track.main.rail:
		_crossed = -2 - track.main.rail
		shout("Heil hinübergekommen!")


func _part(slot: String, key: String) -> float:
	return Parts.ITEMS[setup[slot]].get(key, 1.0)


## live: echtes Fahren. Beim Nachrechnen eines Gastes ändert sich nur die Bewegung.
func _drive(delta: float, live := true) -> void:
	if airborne():
		_soar(delta)
		return
	var f := Track.dir(head)
	var r := Track.side(head)
	vel.y = 0.0
	var vf := vel.dot(f)
	var vr := vel.dot(r)
	_find_surface()
	var grip: float = Parts.GRIP["wet" if surface == "trail" else surface][setup["wheels"]]
	# Blanke Reifen verlieren bis zu einem Fünftel ihres Halts.
	grip *= 1.0 - 0.2 * wear * wear
	var high: bool = setup["ride"] == "high"
	var cling := 1.0
	if setup["chassis"] != "":
		if surface in ["mud", "gravel", "drift", "snow", "trail"] and high:
			grip = minf(grip + 0.35, maxf(grip, 1.0))
		elif surface in ["dry", "wet"]:
			cling = 0.88 if high else 1.1
	# Stabilisatoren und Rennlenkung: mehr Halt in Kurven, und ein ausbrechendes Auto fängt sich schneller.
	var sway: float = Parts.SWAY[setup["sway"]]
	cling *= 1.0 + 0.12 * sway
	swing *= exp(-0.9 * sway * delta)
	# Bremsdrift: Steht das Heck schon quer und man tritt die Bremse, bleibt der Drift stehen und zieht sich enger. Gegenlenken beendet ihn.
	var skew := atan2(vr, maxf(absf(vf), 0.1))
	var pinch: bool = setup["drift"] != "" and brake > 0.2 and absf(skew) > 0.12 and vf > 5.0 and steer * skew < 0.8 and not handbrake_on and surface in ["dry", "wet", "trail", "gravel"] and track.main.mark[track.index(s)] < 4
	# Auf Geröll greift die Lenkung schlecht, und wer zu schnell hineinfährt, gerät ins Schleudern.
	var hold := 1.0
	# Gegenlenken: gegen das Schleudern oder dorthin, wohin das Auto rutscht. Fängt den Wagen verlässlich wieder ein.
	var catch := clampf(absf(steer) / (MAX_STEER * 0.3), 0.0, 1.0) * maxf(clampf(absf(swing) * 4.0, 0.0, 1.0) if steer * swing < 0.0 else 0.0, clampf(absf(vr) / 2.0, 0.0, 1.0) if steer * vr > 0.0 else 0.0)
	if surface == "gravel":
		hold = lerpf(0.5, 1.0, clampf((grip - 0.4) / 0.5, 0.0, 1.0)) * (1.0 - _deep * 0.15)
		var wild := (1.0 + _deep * 0.35) * clampf((absf(vf) + _deep * 2.5 - lerpf(12.0, 22.0, clampf((grip - 0.3) / 0.6, 0.0, 1.0))) / 9.0, 0.0, 1.0)
		swing = clampf(swing + (sin(s * 0.21) * 1.5 * (1.0 - catch * 0.8) + steer / MAX_STEER * 2.5) * wild * 2.4 * delta, -1.5, 1.5)
	else:
		swing = move_toward(swing * exp(-1.7 * delta), 0.0, 0.05 * delta)
	if track.main.mark[track.index(s)] == 5 and brake > 0.0 and absf(vf) > 11.0:
		# Wer auf den Schienen in voller Fahrt bremst, kommt ins Schlingern. Lieber früh vom Gas.
		swing = clampf(swing + sin(s * 0.3) * (absf(vf) - 11.0) * 0.16 * delta, -0.5, 0.5)
	if _water > 0.3 and absf(vf) > 15.0:
		# Zu schnell ins Wasser: Das Auto schwimmt auf.
		swing = clampf(swing + (sin(s * 0.33) + steer / MAX_STEER * 1.6) * (absf(vf) - 15.0) * 0.34 * delta, -1.1, 1.1)
	if steer * swing < 0.0:
		swing = move_toward(swing * exp(-4.0 * catch * delta), 0.0, 0.6 * catch * delta)
	hold = lerpf(hold, 1.0, catch)
	if absf(vf) < 5.0:
		swing = move_toward(swing, 0.0, 4.0 * delta)
	var loose := 1.0 - 0.8 * clampf(absf(swing) * 1.4, 0.0, 1.0)
	loose = lerpf(loose, 1.0, catch)
	var broken := 0.0
	var pull := 0.0
	for i in 4:
		var bad := clampf(hurt[i] / float(HURT_MAX), 0.0, 1.0)
		broken += bad
		pull += 0.05 * pow(bad, 1.7) * (-1.0 if i % 2 == 0 else 1.0)
	var top := TOP_SPEED * _part("engine", "top") * _part("wheels", "top") * (1.0 - broken * 0.18) * (1.0 + draft * (0.12 if setup["spoiler"] == "wing1" else 0.18)) * (1.04 if setup["chassis"] != "" and not high else 1.0)
	var power := 5.4 * _part("engine", "acc") * _part("wheels", "acc")
	var accel := 0.0
	var ratio := 0.0
	if gear < 0:
		ratio = clampf(-vf / 7.0, 0.0, 1.0)
		accel = -power * 0.7 * gas * (1.0 - ratio)
	elif gear > 0:
		var n := gear
		if options["gearbox"] == 0:
			n = clampi(int(vf / top * 5.0 + 0.55) + 1, 1, 5)
		var limit := top * n / 5.0
		ratio = maxf(vf, 0.0) / limit
		var pullg: float = [1.2, 1.0, 0.84, 0.72, 0.64][n - 1] * (1.0 if ratio > 0.3 or n == 1 else 0.3)
		accel = power * pullg * gas * (1.0 - pow(minf(vf / top, 1.0), 2.0)) if ratio < 1.0 else -2.5
	else:
		ratio = gas * 0.9
	_crank = maxf(_crank - delta, 0.0)
	_scrape_t -= delta
	var runs := engine_on and _crank <= 0.0
	if fuel <= 0.0 or not runs:
		accel = minf(accel, 0.0) if vf > 0.0 and accel < 0.0 else 0.0
	if gas > 0.0 and gear > 0 and runs and fuel > 0.0:
		accel += draft * 2.6
	if _nitro_on:
		accel += 11.0
		top *= 1.35
	accel = clampf(accel, -9.0 * grip, 9.0 * grip + (9.0 if _nitro_on else 0.0))
	rpm = lerpf(rpm, clampf(0.12 + ratio * 0.75 + gas * 0.12, 0.0, 1.1) if runs else 0.0, 1.0 - exp(-9.0 * delta))
	vf += accel * delta
	vf -= 9.8 * 0.55 * track.slope(s) * cos(head - track.heading(s)) * delta * (0.0 if handbrake_on and absf(vf) < 0.3 else 1.0)
	var slow := 0.14 + absf(vf) * 0.012 + broken * 0.25
	slow += brake * 10.5 * Parts.BRAKES[setup["brakes"]] * minf(grip, 1.0) * (0.20 if pinch else 1.0) + (7.0 * minf(grip, 1.0) if handbrake_on else 0.0)
	if high and surface in ["drift", "mud"]:
		slow += 0.4
	elif surface == "drift" and setup["plow"] != "plow":
		slow += 5.0 if absf(vf) > 5.0 else 0.5
	elif surface == "mud" and setup["wheels"] != "offroad":
		slow += 2.2 if absf(vf) > 6.0 else 0.0
	if _water > 0.0:
		slow += _water * clampf((absf(vf) - 5.0) * 0.55, 0.0, 7.0)
	vf = move_toward(vf, 0.0, slow * delta)
	fuel = maxf(fuel - (absf(vf) * 0.018 + gas * 0.07 + 0.006) * _part("engine", "fuel") * _part("wheels", "fuel") * (0.65 if setup["tank"] != "" else 1.0) * delta, 0.0)

	if grabbed != "wheel" and not coop.grabbing("wheel") and not pinch:
		steer = lerpf(steer, 0.0, 1.0 - exp(-clampf(absf(vf) * 0.09, 0.0, 1.6) * delta))
	var angle := (steer / MAX_STEER) * 0.63 * hold * lerpf(1.0, 0.48 + 0.05 * sway, clampf(absf(vf) / 28.0, 0.0, 1.0)) + pull * clampf(absf(vf) / 12.0, 0.0, 1.0) * 0.35
	var turn := vf * tan(angle) / 2.5
	var corner := (CORNER_LOOSE if surface in ["ice", "gravel"] else CORNER) * cling
	var max_turn := grip * hold * corner / maxf(absf(vf), 1.0) * (1.0 + 1.8 * catch * float(surface == "gravel"))
	# Reifen quietschen in zu engen Kurven und mit gezogener Handbremse, auf Geröll rutscht es statt zu quietschen.
	_slide_t -= delta
	# Nur starkes, anhaltendes Einschlagen in voller Fahrt zählt, kleine Lenkbewegungen nicht.
	var hard := absf(steer) > MAX_STEER * 0.5 and absf(turn) > max_turn * 1.5
	_slip = _slip + delta if hard and absf(vf) > 11.0 else maxf(_slip - delta * 2.0, 0.0)
	if _slide_t <= 0.0 and absf(vf) > 7.0 and not coop.guest:
		var slips := _slip > 0.45 or handbrake_on
		if surface in ["dry", "wet"] and slips:
			_slide_t = 4.0
			_slip = 0.0
			Sfx.play("tires", 0.0, randf_range(0.94, 1.06))
		elif surface == "gravel" and (slips or brake > 0.0):
			_slide_t = 1.4
			Sfx.play("slide")
	# Driftfahrwerk: Wer stark einlenkt, dem kommt das Heck herum. Je weiter es schon quer steht, desto weniger, sonst dreht es sich.
	var slide := 0.0
	var slant := atan2(vr, maxf(absf(vf), 0.1))
	if setup["drift"] != "" and vf > 10.0 and surface in ["dry", "wet", "trail", "gravel"] and track.main.mark[track.index(s)] < 4:
		slide = smoothstep(0.34, 0.55, absf(steer) / MAX_STEER) * smoothstep(10.0, 13.0, vf)
		max_turn *= 1.0 + 0.85 * slide * clampf(1.0 - absf(slant) / (0.56 if setup["drift"] == "drift1" else 0.74), 0.0, 1.0)
		if slide < 0.3 and absf(slant) > 0.04 and vf > 4.0:
			# Losgelassen richtet sich der Wagen von selbst wieder aus.
			head -= slant * 1.6 * delta
	var bite := 1.0
	if pinch:
		# So schnell drehen, wie das Auto um die Kurve rutscht, und dabei auf den vollen Winkel gehen.
		slide = 1.0
		bite = 1.55
		var wide := 0.70 if setup["drift"] == "drift1" else 0.88
		turn = -signf(slant) * (grip * loose * (corner + 0.5) * bite * cos(slant) / maxf(vel.length(), 4.0) + (wide - absf(slant)) * 3.0)
		max_turn = absf(turn)
	turn = clampf(turn, -max_turn, max_turn)
	vel = f * vf + r * vr
	head -= (turn * lerpf(1.0, 0.6, 1.0 - loose) + swing) * delta
	f = Track.dir(head)
	r = Track.side(head)
	vf = vel.dot(f)
	var before := Vector2(vf, vel.dot(r)).length()
	vr = move_toward(vel.dot(r), 0.0, grip * loose * (corner + 0.5) * bite * (1.0 + catch * float(surface == "gravel")) * delta)
	vel = f * vf + r * vr
	if slide > 0.0 or setup["drift"] != "" and absf(slant) > 0.1 and vf > 7.0:
		# Quer verliert man sonst fast den ganzen Schwung.
		vel *= 1.0 + (before / maxf(vel.length(), 0.1) - 1.0) * (0.97 if pinch else 0.80 if setup["drift"] == "drift1" else 0.90)
	pos += vel * delta
	# Böen drücken zur Seite. Sie hängen nur vom Ort ab, damit sie bei allen Spielern gleich sind.
	if weather.kind in ["dust", "storm"] and not track.roofed(s):
		pos += Track.side(track.heading(s)) * sin(s * 0.031) * sin(s * 0.0173 + 1.0) * (1.5 if weather.kind == "dust" else 0.8) * clampf(absf(vf) / 14.0, 0.0, 1.0) * delta
	_slope(delta)
	perils.sway(delta)
	_guide(delta, vf)
	_halt(delta)
	if live:
		outside.roll(vf * delta / 0.33)

	var p := track.project(pos, s)
	s = p.x
	lat = p.y
	pos.y = track.at(s, 0.0).y
	_rails(delta)
	if s < 24.0:
		vel = Vector3.ZERO
		pos += Track.dir(track.heading(s)) * 0.1


func airborne() -> bool:
	return fly > 0.0 or track.main.mark[track.index(s)] == 7


## Gleiten: Lenkrad gibt die Richtung, Gas steigt, Bremse sinkt. Beides wirkt nach, damit eine Hand abwechselnd für beides reicht.
func _soar(delta: float) -> void:
	var lift := 1.0 - bent / 9.0 * 0.6
	var h := track.heading(s)
	var n := s / Track.STEP - track.main.rail
	var f := Track.dir(h)
	var r := Track.side(h)
	var v := maxf(vel.dot(f), 1.0)
	var grade := track.slope(s)
	# Wie ein Segelflugzeug: Sinken macht schnell, Steigen kostet Schwung. climb zählt ab der fallenden Straßenhöhe, sink ab dem Horizont.
	var sink := climb + grade * v
	var across := vel.dot(r)
	if grabbed != "wheel" and not coop.grabbing("wheel"):
		steer = lerpf(steer, 0.0, 1.0 - exp(-0.45 * delta))
	var want := steer / MAX_STEER * 21.0 * lift
	var over := track.main.mark[track.index(s)] == 7
	var gust := Soar.gust(track, s) if over else Vector2.ZERO
	var rise := -2.7 - 3.0 * (1.0 - lift) - absf(steer) / MAX_STEER * 0.8
	if gas > 0.0:
		# Hochziehen: Mit Schwung steigt es kräftig, langsam trägt die Luft kaum noch.
		rise = (4.6 * smoothstep(12.0, 20.0, v) + maxf(v - 22.0, 0.0) * 0.5) * lift
	elif brake > 0.0:
		rise = -10.0
	rise -= maxf(16.0 - v, 0.0) * 0.5
	v += (-9.0 * sink / maxf(v, 12.0) - 1.1 * v * v / 625.0 + (7.0 if _nitro_on else (2.6 if gas > 0.0 else 0.0)) + maxf(16.0 - v, 0.0) * 1.2) * delta
	rise += gust.y - grade * v
	var close := smoothstep(-34.0, -14.0, n - track.main.past(Track.RAIL_LOW))
	if close > 0.0 and gas == 0.0 and brake == 0.0:
		# Vor der Landung zieht es das Auto von selbst auf die Höhe der Straße und zur Mitte.
		rise = lerpf(rise, clampf((1.5 - fly) * 0.8, -5.0, 1.5 * lift), close)
	if close > 0.0 and absf(steer) < 0.25:
		want = lerpf(want, clampf(-lat * 0.9, -7.0, 7.0), close)
	# Erst legt es sich in die Kurve, dann zieht es herum.
	across = lerpf(across, want + gust.x, 1.0 - exp(-1.7 * delta))
	if not over:
		# Über der Straße drüben setzt es auf.
		rise = -5.0
	elif fly > 24.0:
		rise = minf(rise, -1.0)
	# Die Nase folgt weich, vor der Landung etwas straffer. So schwingt es durch, statt wie ein Aufzug zu fahren.
	climb = lerpf(climb, rise, 1.0 - exp(-(2.6 if close > 0.0 or not over else 1.5) * delta))
	fly += climb * delta
	vel = f * v + r * across
	pos += vel * delta
	var p := track.project(pos, s)
	s = p.x
	lat = clampf(p.y, -40.0, 40.0) if over else clampf(p.y, -Track.EDGE + 1.0, track.edges(track.main, track.index(s)).y - 1.0)
	if over:
		n = s / Track.STEP - track.main.rail
		for o: Dictionary in track.sky_items():
			if o["kind"] == "coin":
				continue
			var out := Soar.push(o, n, lat, fly)
			if out != 0.0:
				lat += clampf(out, -12.0 * delta, 12.0 * delta)
				if across * out < 0.0:
					across = signf(out) * 4.0
				_bend(o, absf(out))
	h = track.heading(s)
	vel = Track.dir(h) * v + Track.side(h) * across
	head = h - atan2(across, maxf(v, 5.0)) * 0.7
	pos = track.at(s, lat)
	swing = 0.0
	rpm = lerpf(rpm, 0.55 + gas * 0.35 if engine_on else 0.0, 1.0 - exp(-5.0 * delta))
	if over and track.main.mark[track.index(s)] != 7:
		_touchdown()
	elif over and fly < track.main.deep[track.index(s)] + 10.0 and not coop.guest:
		_doom = "Du bist ins Tal gestürzt"
		_fall = 0.9
	if not over and fly <= 0.0:
		if live_drop():
			Sfx.play("bump", 0.0, 0.8)
		_shake = maxf(_shake, clampf(-climb * 0.08, 0.1, 0.6))
		fly = 0.0
		climb = 0.0
	pos.y = track.at(s, 0.0).y + fly


## Nur der Host macht die Geräusche, sonst hört man sie doppelt.
func live_drop() -> bool:
	return not coop.guest and climb < -1.0


## Ein Hindernis gestreift: Leichte Treffer sind harmlos, harte verbiegen die Flügel.
func _bend(o: Dictionary, deep: float) -> void:
	_shake = maxf(_shake, 0.35)
	if coop.guest or o["got"]:
		return
	o["got"] = true
	if deep < 0.45:
		Sfx.play("tap")
		return
	bent = mini(bent + 3, 9)
	Sfx.play("crash", -3.0)
	_drop()
	coop.share("drop", [])
	shout("Flügel verbogen!", "Das Auto steigt schlechter. Nach der Landung draufschlagen", true)


## Genau an der Kante drüben entscheidet sich, ob es reicht.
func _touchdown() -> void:
	if coop.guest:
		fly = maxf(fly, 0.0)
		return
	if fly < -0.9 or absf(lat) > Track.EDGE + 1.0:
		_doom = "Du bist an der Felswand zerschellt"
		Sfx.play("crash")
		_fall = 0.01
		vel = -vel * 0.15
		_drop()
		return
	fly = maxf(fly, 0.02)
	lat = clampf(lat, -Track.EDGE + 1.0, Track.EDGE - 1.0)
	var won := _coins / 2
	money += won
	if won > 0:
		Sfx.play("coin")
	tally("fly")
	shout("Geschafft, du bist drüben!", "%d Münzen, das gibt $%d" % [_coins, won] if won > 0 else "")
	_coins = 0


## Host: Münzen einsammeln.
func _gather() -> void:
	if track.main.mark[track.index(s)] != 7:
		return
	var n := s / Track.STEP - track.main.rail
	var list := track.sky_items()
	for i in list.size():
		var o: Dictionary = list[i]
		if o["kind"] == "coin" and not o["got"] and absf(n - o["n"]) * Track.STEP < 2.5 and Vector2(lat - o["lat"], fly + 0.8 - o["up"]).length() < o["r"] + 2.2:
			o["got"] = true
			_coins += 1
			Sfx.play("coin", -5.0, 1.0 + (_coins % 4) * 0.12)
			coop.share("sky", [i])


func _find_surface() -> void:
	_deep = 0.0
	surface = {"clear": "dry", "fog": "dry", "rain": "wet", "storm": "wet", "dust": "dry", "snow": "snow"}[weather.kind]
	if track.main.dirt[track.index(s)] > 0.5:
		surface = "snow" if track.biome_at(s) == Track.Biome.SNOW else "trail"
		_shake = maxf(_shake, vel.length() * 0.0035)
	if afield():
		surface = "trail"
	var lake := Places.surface(track, s, lat)
	if lake != "":
		surface = lake
	_water = perils.depth(s)
	if _water > 0.3:
		surface = "wet"
	if track.main.mark[track.index(s)] == 2:
		# Die alten Bohlen rütteln das Auto durch.
		_shake = maxf(_shake, minf(vel.length() * 0.016, 0.4))
	for h in track.hazards:
		if _hop > 0.3:
			# Darüber hinweg gesprungen
			break
		if absf(h["s"] - s) < h["len"] * 0.5 + 1.0 and absf(h["lat"] - lat) < h["wid"] + 0.3:
			surface = h["kind"]
			_deep = maxf(_deep, h.get("deep", 0.0))
			var v := vel.length()
			if not coop.guest and not h["used"] and v > 5.0 and state == State.DRIVE:
				h["used"] = true
				if surface == "mud":
					cockpit.totals.y += 0.12
					Sfx.play("splash", 2.0)
				elif surface == "drift":
					cockpit.totals.x += 0.22
					Sfx.play("splash", 0.0, 1.5)
				elif surface == "gravel":
					Sfx.play("slide")
					if v > 14.0 and setup["wheels"] != "offroad" and setup["skid"] == "" and randf() < 0.3:
						_hurt_wheel(1)
			if surface == "gravel":
				_shake = maxf(_shake, v * 0.012)


func _rails(_delta: float) -> void:
	var i := track.index(s)
	var e := track.edges(track.main, i)
	var inner: float = track.main.inner[i]
	if track.main.mark[i] == 5:
		# Bei ruhiger Fahrt spuren die Räder ein wenig in den Schienen. Wer rast, verliert diese Hilfe.
		var v := vel.dot(Track.dir(head))
		var ease_in := clampf(v / 4.0, 0.0, 1.0) * (1.0 - smoothstep(13.0, 21.0, v))
		head -= wrapf(head - track.heading(s), -PI, PI) * (1.0 - exp(-1.3 * ease_in * _delta))
		_balance(_delta)
		return
	for sgn: float in [-1.0, 1.0]:
		if signf(inner) == sgn and absf(inner) < Track.EDGE + 0.5:
			continue
		var limit := absf(e.x if sgn < 0.0 else e.y) - 0.95
		if track.main.roam(i, sgn) > 0.0:
			limit = track.main.wide[i] - 1.0
		var over := lat * sgn - limit
		if over <= 0.0:
			continue
		if sgn > 0.0 and track.main.gap[i]:
			if over > 1.5 and not coop.guest:
				_fall = 0.01
				vel.y = 0.0
				_drop()
			continue
		if over > 1.5 and _hem(i, sgn):
			continue
		var h := track.heading(s)
		var out := Track.side(h) * sgn
		var hit := vel.dot(out)
		pos -= out * over
		lat = limit * sgn
		if hit > 0.0:
			vel -= out * (hit + minf(hit * 0.25, REBOUND))
			vel *= 0.985
			if vel.length() > 4.0 and _scrape_t <= 0.0 and not coop.guest:
				_scrape_t = 1.3
				Sfx.play("scrape", 0.0, randf_range(0.9, 1.1))
			# Das Auto an der Leitplanke entlang ausrichten.
			var forward := 1.0 if vel.dot(Track.dir(h)) >= 0.0 else -1.0
			if vel.length() > 2.0 and gear > 0 and forward > 0.0:
				head = lerp_angle(head, h, clampf(hit * 0.06, 0.02, 0.5))
			if not coop.guest:
				_crash(hit * 1.35, Places.RIM.get(track.place_id(i), "das Geländer" if track.main.roam(i, sgn) > 0.0 and not track.peril("view", s, 0.0, 0.0).is_empty() else "das Dickicht" if track.main.dirt[i] > 0.4 or track.main.roam(i, sgn) > 0.0 else "die Leitplanke"), -out)


## Vorderes oder hinteres Ende eines offenen Gebiets: Dort geht es nur auf der Straße weiter, sonst hält das Auto am Rand.
func _hem(i: int, sgn: float) -> bool:
	for way: int in [-1, 1]:
		for n in range(1, 4):
			var q := clampi(i + way * n, 0, track.main.pos.size() - 1)
			if track.main.roam(q, sgn) <= 0.0:
				continue
			var edge := (q + (1 if way < 0 else 0)) * Track.STEP + (-0.05 if way < 0 else 0.05)
			var out := Track.dir(track.heading(s)) * -way
			pos = track.at(edge, lat)
			s = edge
			var hit := vel.dot(out)
			if hit > 0.0:
				vel -= out * (hit + minf(hit * 0.25, REBOUND))
				if not coop.guest:
					_crash(hit, "das Dickicht", -out)
			return true
	return false


## Neben der Straße im offenen Gelände?
func afield() -> bool:
	return absf(lat) > Track.EDGE - 0.5 and track.main.roam(track.index(s), signf(lat)) > 0.0 and track.main.place[track.index(s)] != Places.ICE


## Im Gelände zieht es das Auto bergab, und ohne Geländereifen rollt es schwerer. Hängt nur vom Ort ab.
func _slope(delta: float) -> void:
	if not afield() or _hop > 0.3:
		return
	var along := (track.ground(s + 1.5, lat) - track.ground(s - 1.5, lat)) / 3.0
	var across := (track.ground(s, lat + 1.5) - track.ground(s, lat - 1.5)) / 3.0
	var h := track.heading(s)
	if vel.length() > 0.5 or not handbrake_on:
		vel -= (Track.dir(h) * along + Track.side(h) * across) * 9.8 * 0.30 * delta
	if setup["wheels"] != "offroad" and setup["ride"] != "high":
		vel = vel.move_toward(Vector3.ZERO, clampf(vel.length() - 9.0, 0.0, 6.0) * 0.22 * delta)
	_shake = maxf(_shake, vel.length() * (0.0012 if setup["ride"] == "high" else 0.0028))


## Der Aufbau folgt dem Boden über Federn. Das verstellbare Fahrwerk schluckt in der hohen Stellung viel mehr. Nur fürs Auge, die Fahrt rechnet ohne.
func _suspend(floor_y: float, lean: Vector2, delta: float) -> Vector2:
	var soft: bool = setup["ride"] == "high"
	if absf(floor_y - _floor) > 1.2 or delta <= 0.0:
		_hill = floor_y
		_hill_v = 0.0
		_floor = floor_y
		_sag = lean
		return lean
	var w := 4.5 if soft else 9.0
	var climbing := (floor_y - _floor) / delta
	_floor = floor_y
	_hill_v += (w * w * (floor_y - _hill) + 1.7 * w * (climbing - _hill_v)) * delta
	_hill += _hill_v * delta
	var room := 0.20 if soft else 0.11
	_hill = clampf(_hill, floor_y - room, floor_y + room)
	_sag = _sag.lerp(lean, 1.0 - exp(-(4.5 if soft else 9.0) * delta))
	return _sag


## Wie weit das Auto über die Kante kippt: 0 steht fest, 1 stürzt ab. Hängt nur vom Ort ab, damit es bei allen gleich aussieht.
func _tip() -> float:
	var i := track.index(s)
	if track.main.mark[i] != 5:
		return 0.0
	return clampf((absf(lat) - (track.main.slim[i] - 0.82)) / 1.10, 0.0, 1.0)


## Auf dem Aquädukt hält keine Leitplanke. Ein Rad über der Kante zieht das Auto weiter hinaus, bis man gegenlenkt oder es kippt.
func _balance(delta: float) -> void:
	var tip := _tip()
	if tip <= 0.0:
		return
	var out := Track.side(track.heading(s)) * signf(lat)
	pos += out * (0.12 + tip * 0.65) * delta * clampf(vel.length() / 3.0, 0.0, 1.0)
	_shake = maxf(_shake, 0.10 + tip * 0.35)
	if tip >= 1.0 and not coop.guest and _fall == 0.0:
		_fall = 0.01
		vel = vel * 0.6 + out * 2.2
		vel.y = 0.0
		Sfx.play("scrape")
		_drop()


func _collide() -> void:
	var here := Vector2(pos.x, pos.z)
	for o in track.obstacles:
		if _hop > OVER_LOW:
			break
		var push := Traffic.overlap(here, head, _half(), Vector2(o["pos"].x, o["pos"].z), o["head"], o["half"])
		if push != Vector2.ZERO:
			_bounce(push, Vector3.ZERO, o["name"])
	for o: Array in (perils.solids() if _hop < OVER_LOW else []):
		var push := Traffic.overlap(here, head, _half(), Vector2(o[0].x, o[0].z), o[1], o[2])
		if push != Vector2.ZERO:
			_bounce(push, Vector3.ZERO, o[3])
			perils.honk(false)
	for st in track.stations:
		if st["gate"] < 0.55 and absf(st["i"] * Track.STEP - s) < 60.0:
			var turn := Basis(Vector3.UP, track.main.head[st["i"]])
			var at: Vector3 = track.main.pos[st["i"]] + turn * Station.GATE
			var push := Traffic.overlap(here, head, _half(), Vector2(at.x, at.z), track.main.head[st["i"]], Vector2(Station.GARAGE_HALF.x, 0.08))
			if push != Vector2.ZERO:
				_bounce(push, Vector3.ZERO, "das Garagentor")
	for c in traffic.cars:
		if absf(c["s"] - s) > 12.0 or _hop > OVER_CAR:
			continue
		var push := Traffic.overlap(here, head, _half(), Vector2(c["pos"].x, c["pos"].z), c["head"], c["half"])
		if push == Vector2.ZERO:
			continue
		var cv: Vector3 = Track.dir(track.heading(c["s"], c["alt"])) * c["v"] * c["dir"]
		if c["ghost"] > 0.0:
			continue
		if c["stun"] <= 0.0:
			c["push"] = randf_range(-0.7, 0.7)
			c["stun"] = 4.0
		_bounce(push, cv, Cars.TYPES[c["type"]]["name"], true)
		# Das andere Auto gibt seinen Schwung ab, statt gleich noch einmal nachzuschieben.
		var n := Vector3(push.x, 0, push.y).normalized()
		var along := n.dot(Track.dir(track.heading(c["s"], c["alt"])) * c["dir"])
		c["v"] = maxf(vel.dot(n) / along, 0.0) if absf(along) > 0.5 else c["v"] * 0.4
		c["s"] -= push.dot(Vector2(sin(track.heading(s)), cos(track.heading(s)))) * -0.4


func _bounce(push: Vector2, other: Vector3, what: String, car := false) -> void:
	var n := Vector3(push.x, 0, push.y)
	pos += n
	# Gäste bekommen Strecke und Seite: Beides muss das Wegschieben schon enthalten.
	var p := track.project(pos, s)
	s = p.x
	lat = p.y
	n = n.normalized()
	var hit := _knocked(n, other, car)
	if hit > 0.0:
		_crash(hit, what, n, car)


## Ändert das Tempo nach einem Stoß, beim Host und beim Gast gleich. n zeigt vom Hindernis weg. Rückgabe: Wucht des Aufpralls.
func _knocked(n: Vector3, other: Vector3, car: bool) -> float:
	var mine := vel.dot(n)
	var hit := other.dot(n) - mine
	if hit <= 0.0:
		return 0.0
	var after := minf(mine + hit * (SHARE if car else 1.15), maxf(mine, 0.0) + (SHOVE if car else REBOUND))
	vel += n * (after - mine)
	return hit


## away zeigt vom Hindernis zum Auto. Ohne Angabe gilt es als Aufprall von vorn.
## car: Zusammenstoß mit einem anderen Auto.
func _crash(hit: float, what: String, away := Vector3.ZERO, car := false) -> void:
	if hit < 1.5 or state not in [State.DRIVE, State.PAUSE, State.OUT]:
		return
	_shake = maxf(_shake, minf(hit * 0.05, 1.0))
	jobs.bump(hit)
	traffic.excuse(5.0)
	# Ein robusteres Auto steckt mehr weg: Von einem Aufprall kommt weniger an.
	var speed := hit
	hit *= float(outside.spec()["soft"])
	var along := away.dot(Track.dir(head)) if away != Vector3.ZERO else -1.0
	if setup["plow"] == "ram" and along < -0.5:
		hit *= 0.65
	# Wer von hinten oder von der Seite gerammt wird, kann wenig dafür.
	if car and along > -0.5:
		hit *= 0.65
	if hit < 6.5 or _mercy > 0.0:
		Sfx.play("tap" if hit < 3.0 else "bump", minf(hit, 6.0) - 6.0, randf_range(0.93, 1.07))
		return
	Sfx.play("crash")
	_drop()
	goals.crashed()
	stages.crashed()
	jobs.crashed()
	_near_n = 0
	coop.share("drop", [])
	# Ein Unfall beendet die Fahrt nur, wenn schon alle vier Räder kaputt sind und es noch einmal heftig kracht.
	# Davor gibt es immer eine letzte Warnung, und solange jemand draußen steht, ist nie Schluss.
	_mercy = MERCY
	var out := is_out() or coop.anyone_out()
	if damage.count(2) == 4:
		if hit <= 14.0 or out:
			return
		if not _wreck:
			_wreck = true
			cracks = CRACKS
			cockpit.glass.set_shader_parameter("crack", float(cracks))
			shout("Letzte Warnung!", "Noch so ein Aufprall und das Auto ist hin. Halt an und reparier die Räder", true)
			return
		_die("Du bist mit %d km/h in %s gefahren" % [int(speed * 3.6), what])
		return
	if along < -0.5:
		# Von vorn trifft es genau die beiden Vorderräder.
		_break_wheel(0, 2)
		_break_wheel(1, 2)
		cracks = CRACKS
	else:
		# Sonst das Rad auf der getroffenen Seite, von hinten ein Hinterrad.
		var left := away.dot(Track.side(head)) > 0.0
		_break_wheel((2 if along > 0.5 else 0) + (0 if left else 1), 2 if hit > 11.0 else 1)
		cracks = maxi(cracks, 2)
	cockpit.glass.set_shader_parameter("crack", float(cracks))
	shout("Dein Auto wurde gerammt!" if out else "Dein Auto ist beschädigt!", "Reparier die Räder, dann geht es weiter" if out else "Halt an, zieh die Handbremse und steig aus, um Räder und Scheibe zu reparieren", true)


func _hurt_wheel(level: int) -> void:
	if randf() > float(outside.spec()["soft"]):
		return
	var ok: Array[int] = []
	for i in 4:
		if damage[i] < level:
			ok.append(i)
	if ok.is_empty():
		return
	# Vorderräder trifft es zuerst.
	var i: int = ok[0] if randf() < 0.6 else ok[randi() % ok.size()]
	_break_wheel(i, level)


## 0 vorne links, 1 vorne rechts, 2 hinten links, 3 hinten rechts
func _break_wheel(i: int, level: int) -> void:
	if damage[i] >= level:
		return
	damage[i] = level
	_wreck = false
	hurt[i] = HURT_MAX if level == 2 else HURT_LOOSE
	outside.show_damage(damage, hurt)


# --- Was die Hand gerade tut ---

func _use_hand(delta: float) -> void:
	_mouth_open = false
	match grabbed:
		"wheel":
			if options["line"]:
				# Ohne Kreisen: Wie weit die Maus seit dem Zugreifen nach links oder rechts ging, so weit ist eingeschlagen.
				var want := clampf(_line_from.y + (mouse.x - _line_from.x) / LINE * MAX_STEER * options["sens"], -MAX_STEER, MAX_STEER)
				if want != _line_at:
					act("steer", [want - _line_at])
					_line_at = want
				return
			var a := _wheel_angle()
			var c := cam.unproject_position(cockpit.wheel.global_position)
			if mouse.distance_to(c) > 22.0:
				act("steer", [wrapf(a - _last_angle, -PI, PI) * options["sens"]])
			_last_angle = a
		"gas":
			gas = 1.0
		"brake":
			brake = 1.0
		"nitro":
			if not coop.guest:
				_burn_nitro(delta)
		"glass":
			var r := _ray()
			var uv := cockpit.glass_uv(r[0], r[1])
			if uv.x >= 0.0:
				if _last_uv.x >= 0.0:
					for i in 6:
						cockpit.wipe(_last_uv.lerp(uv, i / 6.0))
				if uv.distance_to(_last_uv) > 0.02 and cockpit.covered_any():
					_wipe_sound -= delta
					if _wipe_sound <= 0.0:
						_wipe_sound = 0.13
						Sfx.play("wipe", 2.0, randf_range(0.8, 1.2))
				cockpit.wipe(uv)
				_last_uv = uv
				act("wipe", [snappedf(uv.x, 0.001), snappedf(uv.y, 0.001)])
		"volume":
			var r := _ray()
			var t: float = (-0.475 - r[0].z) / r[1].z
			sfx.set_radio_volume(inverse_lerp(0.712, 0.778, r[0].y + r[1].y * t))
		"lever":
			_move_lever()
		"key":
			if not engine_on:
				_key_turn = clampf((mouse.x - _key_from) / 60.0, 0.0, 1.0)
				if _key_turn >= 1.0:
					act("ignite")
					grabbed = ""
		"drawer":
			var pulled := clampf((mouse.y - _pull_from) / 110.0, 0.0, 1.0)
			if bay.is_empty() or bay["st"] != 2:
				grabbed = ""
			elif pulled > bay["pull"] + 0.03 or (pulled >= 1.0 and bay["pull"] < 1.0):
				act("pull", [snappedf(pulled, 0.01)])
		"handbrake":
			_hb_pull = clampf(_hb_from.y + (mouse.y - _hb_from.x) / 75.0, 0.0, 1.0)
			var want := _hb_want
			if _hb_pull > 0.7:
				want = true
			elif _hb_pull < 0.3:
				want = false
			if want != _hb_want:
				_hb_want = want
				act("handbrake", [1.0 if want else 0.0])
	if grabbed != "glass":
		_last_uv = -Vector2.ONE
	if grabbed != "key" or engine_on:
		_key_turn = move_toward(_key_turn, (1.0 if _crank > 0.0 else 0.6) if engine_on else 0.0, delta * 5.0)
	if grabbed != "handbrake":
		_hb_pull = move_toward(_hb_pull, 1.0 if handbrake_on else 0.0, delta * 8.0)
	if not coop.guest and not _nitro_on and not coop.grabbing("nitro") and _nitro < 3.0:
		_nitro += delta if _nitro < 0.0 else delta * 0.05
		if _nitro >= 0.0 and _nitro < 0.05:
			_nitro = 3.0
	if held.get("kind", "") in ["nozzle", "item"]:
		var r := _ray()
		var over := _over_mouth(r)
		if held["kind"] == "nozzle":
			_mouth_open = over
			if over and credit <= 0.0 and _drink_t <= 0.0 and fuel < 99.0:
				ui.toast("Erst bezahlen", "Schieb einen Geldschein in den Schlitz der Zapfsäule", 1.5, true)
			elif over and credit > 0.0 and (fuel < 99.0 or drinking()):
				act("fuel", [PUMP_RATE * delta])
				ui.toast("Festhalten, es trinkt ...", "Tank %d%%" % int(fuel), 0.6)
		elif held["item"]["kind"] == "can" and over:
			_mouth_open = true
			if fuel >= 99.0:
				ui.toast("Der Tank ist voll", "", 1.0)
			else:
				act("feed", [float(held["item"]["id"])])
				held = {}
		elif held["item"]["kind"] == "money" and _in_pocket():
			act("money", [float(held["item"]["id"])])
			held = {}


func _over_mouth(r: Array[Vector3]) -> bool:
	return cockpit.zones["mouth"].grow(0.12 if _drink_t > 0.0 else 0.05).intersects_ray(r[0], r[1]) != null


func _at_stack() -> bool:
	return cam.unproject_position(_stack.global_position).distance_to(mouse) < 120.0


## Geldstapel und Schein bewegen. Fern der Maus klein, grau und durchscheinend, nah dran groß und kräftig.
func _money_view(delta: float) -> void:
	var view := get_viewport().get_visible_rect().size
	var usable := state == State.DRIVE
	_stack.visible = state in [State.DRIVE, State.PAUSE]
	var spot := Vector2(view.x * 0.93, view.y * 0.88)
	var near: bool = usable and (mouse.distance_to(spot) < 250.0 or _holding("money") or held.get("kind", "") == "bill") and grabbed == ""
	_stack_open = lerpf(_stack_open, 1.0 if near else 0.0, 1.0 - exp(-7.0 * delta))
	var o := _stack_open
	var half := tan(deg_to_rad(cam.fov * 0.5)) * 0.6
	var wide := half * view.x / view.y
	_stack.position = Vector3(wide - lerpf(0.085, 0.17, o), -half + lerpf(0.075, 0.13, o), -0.6)
	_stack.rotation = Vector3(-0.25, -0.35 * o, PI / 2 - 0.12)
	_stack.scale = Vector3.ONE * lerpf(0.62, 1.05, o)
	var left := money - (1 if held.get("kind", "") == "bill" or not _bill_move.is_empty() else 0)
	for i in _stack_bills.size():
		_stack_bills[i].visible = i < maxi(left, 1)
	var strong := lerpf(0.42, 1.0, o) if left > 0 else 0.16
	_stack_mat.albedo_color = Color(0.52, 0.52, 0.50).lerp(Color(0.78, 0.78, 0.76), o if left > 0 else 0.0)
	_stack_mat.albedo_color.a = strong
	_bill.visible = held.get("kind", "") == "bill" or not _bill_move.is_empty()
	if _bill_move.is_empty():
		var m := coop.holder(Coop.BILL)
		if held.get("kind", "") != "bill" and not m.is_empty():
			var h: Hand = m["hand"]
			_bill.visible = true
			_bill.global_transform = body.global_transform * Transform3D(h.basis.orthonormalized() * Basis(Vector3.BACK, 0.3), h.position + Vector3(0, 0, -0.03))
		return
	_bill_move["t"] += delta / (0.55 if _bill_move["slot"] else 0.3)
	var t := minf(_bill_move["t"], 1.0)
	if _bill_move["slot"] and station.is_empty():
		_bill_move["slot"] = false
	if _bill_move["slot"]:
		# Der Automat zieht den Schein ruckelnd ein.
		var goal := _slot_pose(lerpf(0.0, 0.17, clampf(t * 1.25 - 0.25, 0.0, 1.0)))
		_bill.global_transform = _bill_move["from"].interpolate_with(goal, minf(t * 5.0, 1.0))
	else:
		_bill.global_transform = _bill_move["from"].interpolate_with(_stack.global_transform, smoothstep(0.0, 1.0, t))
	if t >= 1.0:
		if _bill_move["slot"]:
			act("pay")
			ui.toast("Bezahlt: 60%", "Jetzt den Zapfhahn nehmen und ins Maul halten, bis es ausgetrunken hat", 5.0, true)
		_bill_move = {}


## Schein flach vor dem Schlitz, deep schiebt ihn hinein.
func _slot_pose(deep: float) -> Transform3D:
	return _pump_frame() * Transform3D(Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)).scaled(Vector3.ONE * 1.5), SLOT + Vector3(-0.05 + deep, 0, 0))


## Unten rechts im Bild steckt man Geld ein.
func _in_pocket() -> bool:
	var view := get_viewport().get_visible_rect().size
	return mouse.x > view.x * 0.74 and mouse.y > view.y * 0.7


func drinking() -> bool:
	return _drink_t > 0.0


## Läuft gerade Benzin aus dem Zapfhahn ins Maul, egal wer ihn hält?
func _fuelling() -> bool:
	return drinking() and (held.get("kind", "") == "nozzle" or not coop.holder(Coop.NOZZLE).is_empty())


## Zapfhahn schräg über dem Maul, die Tülle genau dort, wo der Strahl beginnt.
func _nozzle_pose() -> Transform3D:
	var b := Basis.from_euler(Vector3(-0.55, 0, 0))
	var shake := sin(Time.get_ticks_msec() * 0.011) * 0.003 if drinking() else 0.0
	return Transform3D(b, Cockpit.SPOUT - b * Vector3(0, 0.062, -0.155) + Vector3(0, shake, 0))


func _burn_nitro(delta: float) -> void:
	if _nitro > 0.0 and setup["nitro"] != "":
		_nitro_on = true
		_nitro = maxf(_nitro - delta, 0.0)
		if _nitro == 0.0:
			_nitro = -60.0


func _move_lever() -> void:
	var a := cam.unproject_position(body.to_global(Vector3(Cockpit.LEVER_POS.x, 0.72, -0.4)))
	var b := cam.unproject_position(body.to_global(Vector3(Cockpit.LEVER_POS.x, 0.72, -0.12)))
	var t := clampf((mouse.y - a.y) / maxf(b.y - a.y, 1.0), 0.0, 1.0)
	if options["gearbox"] == 0:
		var want := 1 if t < 0.5 else -1
		if want != gear:
			act("gear", [float(want), 0.0 if want > 0 else 1.0])
	else:
		# Von oben nach unten: R, N, 1 bis 5
		var slot := clampi(int(t * 7.0), 0, 6)
		var want := slot - 1
		if want == gear:
			return
		if options["gearbox"] == 2 and not Input.is_physical_key_pressed(KEY_SHIFT):
			ui.toast("Kupplung!", "Zum Schalten die Umschalttaste halten", 2.0)
			return
		act("gear", [float(want), slot / 6.0])


func _gear_text() -> String:
	if options["gearbox"] == 0:
		return "D" if gear > 0 else "R"
	return "R" if gear < 0 else ("N" if gear == 0 else str(gear))


# --- Geld, Kanister und Steppenläufer ---

func _update_items(delta: float) -> void:
	_item_timer -= delta
	if _item_timer <= 0.0 and vel.length() > 6.0:
		_item_timer = randf_range(10, 18.5)
		var roll := randf()
		if roll < 0.18 and track.biome_at(s) in [Track.Biome.DESERT, Track.Biome.CANYON]:
			spawn_item("weed")
		else:
			spawn_item("money")
	for it: Dictionary in _items.duplicate():
		var n: Node3D = it["node"]
		if it["feed"] > 0.0:
			it["pour"] = it.get("pour", 0.0) + delta
			var tilt := smoothstep(0.0, 0.55, it["pour"])
			var sip := minf(delta * 11.0, it["feed"]) if it["pour"] > 0.6 else 0.0
			it["feed"] -= sip
			fuel = minf(fuel + sip, 100.0)
			_drink_t = 0.25
			_pour = 0.12 if sip > 0.0 and it["feed"] > 0.8 else 0.0
			_pose_pour(n, tilt, it["feed"], delta)
			if it["feed"] <= 0.0:
				Sfx.play("burp")
				shout("Kanister leer", "Tank %d%%" % int(fuel))
				n.queue_free()
				_items.erase(it)
			continue
		if it.has("spot"):
			# Liegt noch im Spender des Automaten.
			var ahead := absi(it["bay"]) * Track.STEP - s
			if ahead < -70.0 or (it["kind"] in ["money", "can"] and ahead < -25.0):
				n.queue_free()
				_items.erase(it)
			else:
				_lay(it)
			continue
		if it["held"]:
			for id: String in coop.mates:
				if id.right(6) == it.get("by", ""):
					n.position = coop.mates[id]["hand"].position + _in_hand(it["kind"])
			continue
		if it["fly"]:
			it["t"] += delta / it["time"]
			var t: float = it["t"]
			var a: Vector3 = it["from"].lerp(it["via"], t)
			n.position = a.lerp(it["via"].lerp(it["to"], t), t)
			n.rotation += Vector3(1.3, 2.1, 0.8) * delta
			if t >= 1.0:
				if it["stay"]:
					it["fly"] = false
					it["stay"] = false
				else:
					n.queue_free()
					_items.erase(it)
		elif it["kind"] in Jobs.REST:
			# Liegt es im Auto, gehört es nicht mehr in den Automaten, aus dem es kam.
			it.erase("home")
			n.position = n.position.lerp(it.get("back", Jobs.REST[it["kind"]]), 1.0 - exp(-8.0 * delta))
			n.rotation = REST_TURN.get(it["kind"], Vector3(0, 0.3, 0))
		elif it["kind"] == "crow":
			# Flattert vor dem Gesicht herum, bis sie jemand packt.
			var a: float = it.get("wild", 0.0) + delta
			it["wild"] = a
			var spot := Vector3(sin(a * 1.9) * 0.30 + sin(a * 4.3) * 0.07, 1.02 + sin(a * 3.1) * 0.10, -0.42 + sin(a * 1.3) * 0.10)
			n.position = n.position.lerp(spot, 1.0 - exp(-7.0 * delta))
			n.rotation = Vector3(0.3 + sin(a * 5.0) * 0.25, sin(a * 1.9 + 1.2) * 1.4, sin(a * 3.7) * 0.4)
			if fmod(a, 1.9) < delta:
				Sfx.play("wings", -4.0, randf_range(0.95, 1.15))
			if fmod(a + 0.8, 3.1) < delta:
				Sfx.play("caw", -2.0, randf_range(0.93, 1.08))


## Papier zum Lesen: So weit liegt seine Mitte seitlich und über der Hand, die es an der Ecke hält.
const PAPER := {"note": Vector2(0.125, 0.165), "photo": Vector2(0.105, 0.195), "map": Vector2(0.20, 0.19)}
var _paper := 1.0


const REST_TURN := {"dog": Vector3(0, 2.6, 0), "radio": Vector3(0, 0.25, 0), "parcel": Vector3(0, 0.2, 0), "note": Vector3(-1.1, 0, 0.1), "ice": Vector3(0, 0.15, 0), "photo": Vector3(-1.1, 0, 0.1), "map": Vector3(-0.9, -0.25, 0)}


## Wo etwas in der Hand eines Mitspielers liegt.
static func _in_hand(kind: String) -> Vector3:
	var p: Vector2 = PAPER.get(kind, Vector2.ZERO)
	return Vector3(-p.x, p.y, -0.05)


## Liegt noch im Automaten, auf Tisch, Theke oder Ladefläche. Rechnet jeder für sich, damit in der Fahrt nichts zittert.
func _lay(it: Dictionary) -> void:
	var tf := body.global_transform.affine_inverse() * track.place_frame(it["bay"])
	var spot: Vector3 = it["spot"]
	if it.get("home", Vector3.ZERO).x == Slots.OUT.x:
		# Der Gewinn kommt von selbst aus der Klappe und schwebt frei davor.
		it["out"] = minf(it.get("out", 0.0) + get_process_delta_time() / 0.7, 1.0)
		var t := smoothstep(0.0, 1.0, it["out"])
		spot = Slots.TRAY.lerp(spot, t) + Vector3(0, sin(t * PI) * 0.10 + sin(Time.get_ticks_msec() * 0.0025 + it["id"]) * 0.012 * t, 0)
	it["node"].position = tf * spot
	var turn := Vector3(0, -PI / 2, 0.12) if it["kind"] == "money" else Vector3(0, PI / 2 if it["kind"] == "dog" else -PI / 2, 0)
	it["node"].basis = tf.basis.orthonormalized() * Basis.from_euler(turn)


## Was draußen liegt, erreicht man nur aus dem stehenden Auto direkt daneben.
func _reachable(it: Dictionary) -> bool:
	return not it.has("spot") or (vel.length() < 2.0 and it["node"].position.length() < 3.4)


## Kanister über dem Maul kippen, sodass der Ausguss genau über dem Strahl liegt.
func _pose_pour(n: Node3D, tilt: float, feed: float, delta: float) -> void:
	# Zur Seite gekippt, damit man den Strahl von vorn sieht.
	var turn := Vector3(0, 0, 1.85 * tilt + 0.25 * (1.0 - feed / CAN_FUEL) + 0.03 * sin(feed * 2.4))
	n.basis = Basis(n.basis.get_rotation_quaternion().slerp(Basis.from_euler(turn).get_rotation_quaternion(), 1.0 - exp(-12.0 * delta)))
	n.position = n.position.lerp(Cockpit.SPOUT - n.basis * Vector3(0.06, 0.15, 0), 1.0 - exp(-14.0 * delta))


func _item_node(kind: String) -> Node3D:
	var node := Node3D.new()
	var k := Kit.new()
	k.use(Kit.PAINT, 0.0, 0.004)
	match kind:
		"money":
			node.add_child(Bill.node())
			cargo.add_child(node)
			return node
		"can":
			var red := Color(0.62, 0.10, 0.07)
			k.use(Kit.PAINT, 0.42, 0.018)
			k.box(Vector3.ZERO, Vector3(0.17, 0.2, 0.085), red)
			k.use(Kit.PAINT, 0.3, 0.006)
			for t: float in [-0.62, 0.62]:
				k.box(Vector3(0, -0.005, 0), Vector3(0.018, 0.2, 0.094), red.darkened(0.2), Vector3(0, 0, t))
			k.use(Kit.PAINT, 0.5, 0.006)
			for z: float in [-0.024, 0.0, 0.024]:
				k.tube(PackedVector3Array([Vector3(-0.07, 0.095, z), Vector3(-0.06, 0.128, z), Vector3(0.0, 0.132, z), Vector3(0.025, 0.098, z)]), PackedFloat32Array([0.006, 0.006, 0.006, 0.006]), red.darkened(0.15), 8)
			k.use(Kit.METAL, 0.2, 0.003)
			k.cyl(Vector3(0.06, 0.115, 0), 0.02, 0.018, 0.04, 14, Color(0.25, 0.24, 0.22))
			k.cyl(Vector3(0.06, 0.142, 0), 0.013, 0.013, 0.03, 12, Color(0.12, 0.12, 0.12))
		"weed":
			var rng := RandomNumberGenerator.new()
			for i in 42:
				var a := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
				var b := (a + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 0.55).normalized()
				k.use(Kit.WOOD).rod(a * 0.17, b * 0.17, 0.004, Color(0.50, 0.40, 0.24), 5)
		"crow":
			var bird := Crow.new()
			bird.flap = 1.0
			bird.pace = 24.0
			bird.scale = Vector3.ONE * 0.92
			node.add_child(bird)
		"dog":
			var fur := Color(0.50, 0.32, 0.17)
			var pale := Color(0.78, 0.66, 0.48)
			k.use(Kit.CLOTH, 0.3, 0.0)
			k.blob(Vector3(0, -0.02, 0.05), Vector3(0.095, 0.125, 0.11), fur, 3, 16, 10, 0.12)
			k.blob(Vector3(0, 0.03, -0.045), Vector3(0.07, 0.10, 0.06), pale, 5, 14, 10, 0.12)
			k.blob(Vector3(0, 0.165, -0.06), Vector3(0.068, 0.064, 0.072), fur, 6, 16, 10, 0.08)
			k.blob(Vector3(0, 0.145, -0.135), Vector3(0.036, 0.032, 0.048), pale, 7, 14, 9, 0.06)
			k.blob(Vector3(0, 0.160, -0.182), Vector3(0.016, 0.012, 0.012), Color(0.05, 0.04, 0.04), 1, 10, 8, 0.0)
			k.blob(Vector3(0.008, 0.112, -0.165), Vector3(0.014, 0.006, 0.024), Color(0.72, 0.30, 0.30), 1, 10, 7, 0.0)
			for x: float in [-1.0, 1.0]:
				k.blob(Vector3(x * 0.066, 0.165, -0.045), Vector3(0.018, 0.058, 0.032), fur.darkened(0.35), 4, 12, 8, 0.1)
				k.blob(Vector3(x * 0.028, 0.182, -0.120), Vector3(0.011, 0.012, 0.008), Color(0.04, 0.03, 0.03), 1, 10, 8, 0.0)
				k.rod(Vector3(x * 0.045, 0.02, -0.06), Vector3(x * 0.05, -0.145, -0.085), 0.021, fur, 10)
				k.blob(Vector3(x * 0.05, -0.145, -0.10), Vector3(0.026, 0.016, 0.034), pale, 2, 10, 8, 0.05)
				k.blob(Vector3(x * 0.085, -0.11, 0.02), Vector3(0.038, 0.045, 0.07), fur, 8, 12, 8, 0.08)
			k.tube(PackedVector3Array([Vector3(0, -0.07, 0.14), Vector3(0.03, 0.0, 0.22), Vector3(0.05, 0.09, 0.22)]), PackedFloat32Array([0.022, 0.018, 0.010]), fur, 10)
			k.use(Kit.LEATHER, 0.4, 0.0).ring(Vector3(0, 0.105, -0.035), 0.062, 0.010, Color(0.55, 0.12, 0.09), Basis(Vector3.RIGHT, 0.35), 22, 8)
			k.use(Kit.METAL, 0.1, 0.0).cyl(Vector3(0, 0.085, -0.105), 0.013, 0.013, 0.005, 12, Color(0.75, 0.62, 0.25), Vector3(PI / 2, 0, 0))
		"radio":
			k.use(Kit.WOOD, 0.7, 0.014).box(Vector3.ZERO, Vector3(0.32, 0.20, 0.13), Color(0.42, 0.24, 0.12))
			k.use(Kit.CLOTH, 0.4, 0.004).box(Vector3(-0.055, 0.01, 0.062), Vector3(0.17, 0.145, 0.012), Color(0.55, 0.46, 0.31))
			k.use(Kit.PLASTER, 0.0, 0.004).box(Vector3(0.092, 0.042, 0.064), Vector3(0.095, 0.06, 0.01), Color(0.80, 0.72, 0.48))
			k.use(Kit.METAL, 0.2, 0.002)
			for x: float in [0.065, 0.12]:
				k.cyl(Vector3(x, -0.045, 0.074), 0.019, 0.016, 0.022, 16, Color(0.60, 0.50, 0.30), Vector3(PI / 2, 0, 0))
			k.tube(PackedVector3Array([Vector3(-0.12, 0.10, 0), Vector3(-0.09, 0.15, 0), Vector3(0.09, 0.15, 0), Vector3(0.12, 0.10, 0)]), PackedFloat32Array([0.007, 0.008, 0.008, 0.007]), Color(0.25, 0.18, 0.12), 8)
			k.rod(Vector3(0.13, 0.09, -0.04), Vector3(0.21, 0.34, -0.05), 0.0035, Color(0.70, 0.68, 0.62), 6)
		"parcel":
			k.use(Kit.PLASTER, 0.1, 0.008).box(Vector3.ZERO, Vector3(0.30, 0.22, 0.24), Color(0.56, 0.41, 0.25))
			k.use(Kit.CLOTH, 0.2, 0.002)
			k.box(Vector3.ZERO, Vector3(0.306, 0.226, 0.018), Color(0.75, 0.66, 0.48))
			k.box(Vector3.ZERO, Vector3(0.018, 0.226, 0.246), Color(0.75, 0.66, 0.48))
			k.use(Kit.PLASTER, 0.0, 0.0).box(Vector3(0.07, 0.112, 0.06), Vector3(0.10, 0.004, 0.07), Color(0.85, 0.82, 0.72), Vector3(0, 0.1, 0))
		"eggs":
			k.use(Kit.PLASTER, 0.2, 0.012).box(Vector3(0, -0.02, 0), Vector3(0.26, 0.05, 0.18), Color(0.50, 0.47, 0.42))
			for x in 4:
				for z in 3:
					k.blob(Vector3(-0.09 + x * 0.06, 0.022, -0.056 + z * 0.056), Vector3(0.021, 0.029, 0.021), Color(0.84, 0.68, 0.52).lightened(0.12 * ((x + z) % 3)), 1, 12, 9, 0.0)
		"ice":
			k.use(Kit.PLASTER, 0.25, 0.016).box(Vector3(0, -0.01, 0), Vector3(0.32, 0.19, 0.22), Color(0.30, 0.46, 0.50))
			k.use(Kit.PLASTER, 0.15, 0.014).box(Vector3(0, 0.105, 0), Vector3(0.335, 0.05, 0.235), Color(0.84, 0.82, 0.75))
			k.use(Kit.PLASTER, 0.0, 0.003).box(Vector3(0, -0.01, 0.111), Vector3(0.17, 0.09, 0.004), Color(0.88, 0.85, 0.78))
			k.tube(PackedVector3Array([Vector3(-0.165, 0.04, 0), Vector3(-0.15, 0.19, 0), Vector3(0.15, 0.19, 0), Vector3(0.165, 0.04, 0)]), PackedFloat32Array([0.008, 0.009, 0.009, 0.008]), Color(0.20, 0.30, 0.33), 10)
			# Erdbeereis auf dem Deckel und auf dem Aufkleber
			for d: Array in [[Vector3(-0.05, 0.142, 0.02), 0.5], [Vector3(0.045, 0.142, -0.02), -0.35]]:
				var turn := Vector3(PI / 2, d[1], 0)
				k.cyl(d[0], 0.024, 0.024, 0.075, 14, Color(0.80, 0.33, 0.38), turn)
				k.use(Kit.WOOD, 0.1, 0.001).cyl(d[0] + Basis(Vector3.UP, d[1]) * Vector3(0, 0, 0.055), 0.006, 0.006, 0.05, 8, Color(0.74, 0.60, 0.40), turn)
				k.use(Kit.PLASTER, 0.0, 0.003)
			k.box(Vector3(0, 0.0, 0.114), Vector3(0.028, 0.05, 0.003), Color(0.80, 0.33, 0.38))
			k.box(Vector3(0, -0.035, 0.114), Vector3(0.008, 0.024, 0.003), Color(0.74, 0.60, 0.40))
		"map":
			k.use(Kit.PLASTER, 0.0, 0.0)
			for n in 4:
				k.box(Vector3((n - 1.5) * 0.115, 0, 0), Vector3(0.117, 0.27, 0.003), Color(0.86, 0.80, 0.62).darkened(0.05 * (n % 2)), Vector3(0, 0.10 * (1 if n % 2 else -1), 0))
			for z: float in [-0.10, 0.09]:
				k.rod(Vector3(-0.21, z, 0.006), Vector3(0.21, z + 0.02, 0.006), 0.0025, Color(0.62, 0.20, 0.12), 5)
			var words := Label3D.new()
			words.font = UI.font()
			words.font_size = 56
			words.pixel_size = 0.00055
			words.outline_size = 0
			words.modulate = Color(0.14, 0.10, 0.08)
			words.position = Vector3(0, 0, 0.012)
			node.add_child(words)
		"photo":
			k.use(Kit.PLASTER, 0.0, 0.0).box(Vector3.ZERO, Vector3(0.125, 0.145, 0.003), Color(0.90, 0.88, 0.82))
			for z: float in [1.0, -1.0]:
				k.box(Vector3(0, 0.014, 0.0018 * z), Vector3(0.105, 0.095, 0.001), Color(0.16, 0.17, 0.17))
				# Das Auto von vorn im Blitzlicht, dahinter ein verdutztes Gesicht
				k.box(Vector3(0, 0.0, 0.0024 * z), Vector3(0.070, 0.026, 0.001), Color(0.52, 0.56, 0.54))
				k.box(Vector3(0, 0.026, 0.0024 * z), Vector3(0.050, 0.026, 0.001), Color(0.30, 0.33, 0.33))
				k.cyl(Vector3(-0.012 * z, 0.026, 0.0028 * z), 0.009, 0.009, 0.001, 14, Color(0.74, 0.60, 0.48), Vector3(PI / 2, 0, 0))
				for x: float in [-0.026, 0.026]:
					k.cyl(Vector3(x, 0.002, 0.0028 * z), 0.006, 0.006, 0.001, 12, Color(0.98, 0.95, 0.80), Vector3(PI / 2, 0, 0))
				var l := Label3D.new()
				l.text = "GEBLITZT!"
				l.font = UI.font()
				l.font_size = 40
				l.pixel_size = 0.00042
				l.outline_size = 0
				l.modulate = Color(0.45, 0.10, 0.08)
				l.position = Vector3(0, -0.052, 0.0024 * z)
				l.rotation.y = 0.0 if z > 0.0 else PI
				node.add_child(l)
		"note":
			k.use(Kit.PLASTER, 0.0, 0.0).box(Vector3.ZERO, Vector3(0.15, 0.10, 0.003), Color(0.93, 0.62, 0.72))
			for z: float in [1.0, -1.0]:
				var l := Label3D.new()
				l.text = "Okay, du hast mich\ngeschlagen. Ich geb\nmich geschlagen!\nFreddy"
				l.font = UI.font()
				l.font_size = 40
				l.pixel_size = 0.00031
				l.outline_size = 0
				l.modulate = Color(0.22, 0.06, 0.14)
				l.position.z = 0.0022 * z
				l.rotation.y = 0.0 if z > 0.0 else PI
				node.add_child(l)
	if not k.verts.is_empty():
		k.node(node)
	if kind in ["note", "photo"]:
		# Groß genug, um es in der Hand zu lesen
		for c: Node3D in node.get_children():
			c.scale *= 1.45
			c.position *= 1.45
	cargo.add_child(node)
	return node


func spawn_item(kind: String) -> void:
	var node := _item_node(kind)
	var side := -1.0 if randf() < 0.5 else 1.0
	_item_ids += 1
	var it := {"id": _item_ids, "kind": kind, "node": node, "t": 0.0, "fly": true, "held": false, "stay": not kind in ["money", "note", "photo"], "feed": 0.0, "time": 4.6,
		"from": Vector3(side * 4.6, 1.7, -1.6), "via": Vector3(side * 0.1, 0.85, -0.45), "to": Vector3(-side * 4.0, 1.6, -0.6)}
	if kind == "can":
		it["fly"] = false
		it["from"] = Cockpit.SEAT
	elif kind in ["weed", "crow"]:
		it["to"] = Vector3(-side * randf_range(0.0, 0.25), 1.12, -0.42)
		it["time"] = 1.0
	node.position = it["from"]
	_items.append(it)


func _grab_item(it: Dictionary) -> void:
	if it.get("feed", 0.0) > 0.0:
		return
	act("take", [float(it["id"])])
	held = {"kind": "item", "item": it}


# --- Tankstelle und Werkstatt ---

func _pump_frame() -> Transform3D:
	var i: int = station["i"]
	return Transform3D(Basis(Vector3.UP, track.main.head[i]), track.main.pos[i]) * Transform3D(Basis.IDENTITY, Station.PUMP)


func _pump_zone(local: Vector3, radius: float) -> bool:
	if station.is_empty():
		return false
	var p := _pump_frame() * local
	return not cam.is_position_behind(p) and cam.unproject_position(p).distance_to(cam.unproject_position(p + Vector3.UP * radius)) > cam.unproject_position(p).distance_to(mouse)


func _looking_at_pump() -> bool:
	return absf(_yaw) > 0.45


## back: wie weit hinten das Auto noch stehen darf. Erst ganz drinnen passt das Tor dahinter zu.
func _in_garage(slack := 0.0) -> bool:
	for st in track.stations:
		if absf(st["i"] * Track.STEP - s) < 60.0:
			var g := Transform3D(Basis(Vector3.UP, track.main.head[st["i"]]), track.main.pos[st["i"]]) * Station.GARAGE
			var d := Basis(Vector3.UP, track.main.head[st["i"]]).inverse() * (pos - g)
			return absf(d.x) < 4.6 and d.z > -4.5 and d.z < 4.65 - _half().y + slack
	return false


## Das Werkstatttor geht auf, wenn das Auto dicht vor der Einfahrt ist (wer schnell darauf zufährt, etwas früher), und zu, solange jemand umbaut.
## Jeder rechnet es selbst aus Ort und Aussteigen, beides ist bei allen gleich.
func _update_gates(delta: float) -> void:
	for st in track.stations:
		if absf(st["i"] * Track.STEP - s) > 130.0:
			continue
		var frame := Transform3D(Basis(Vector3.UP, track.main.head[st["i"]]), track.main.pos[st["i"]])
		var here := frame.affine_inverse() * pos
		var d := here - Station.GARAGE
		var up: bool = st["up"]
		# Der Bereich vor dem Tor wird nach außen etwas breiter. Straße und Platz daneben gehören nicht dazu.
		var reach := 20.0 + clampf(-vel.dot(frame.basis.z) * 2.4 - 12.0, 0.0, 18.0)
		var wide := 6.0 + maxf(d.z - 5.0, 0.0) * 0.25
		if d.z > -5.5 and d.z < reach and absf(d.x) < wide:
			up = true
		elif d.z < -7.0 or d.z > reach + 5.0 or absf(d.x) > wide + 3.0:
			up = false
		# Zu nur, wenn das Auto ganz drinnen steht.
		if state == State.GARAGE or coop.anyone_out():
			if absf(d.x) < 4.6 and d.z > -4.5 and d.z < 4.70 - _half().y:
				up = false
		if absf(d.x) < 5.6 and absf(d.z - 4.82) < _half().y + 0.1:
			up = true
		if up != st["up"]:
			st["up"] = up
			var gap := cam.global_position.distance_to(frame * Station.GATE)
			sfx.gate(up, -clampf(gap - 5.0, 0.0, 60.0) * 0.2, st["gate"] if up else 1.0 - st["gate"])
		st["gate"] = move_toward(st["gate"], 1.0 if up else 0.0, delta / 3.6)
		var node: Variant = track.gates.get(st["i"])
		if is_instance_valid(node):
			Station.show_gate(node, st["gate"])


## Führt das Auto vor und in der Werkstatt sanft auf die Mittellinie, damit man nicht an den Seitenwänden hängen bleibt.
## Draußen nur, wenn es wirklich auf die Einfahrt zufährt und niemand selbst kräftig lenkt.
func _guide(delta: float, speed: float) -> void:
	if absf(speed) < 0.3:
		return
	for st in track.stations:
		if absf(st["i"] * Track.STEP - s) > 60.0:
			continue
		var frame := Transform3D(Basis(Vector3.UP, track.main.head[st["i"]]), track.main.pos[st["i"]])
		var d := frame.affine_inverse() * pos - Station.GARAGE
		if d.z < -5.5 or d.z > 12.0 or absf(d.x) > 5.0:
			continue
		var tilt := wrapf(head - track.main.head[st["i"]], -PI, PI)
		# Vorwärts wie rückwärts hinein.
		var back := absf(tilt) > PI / 2
		if back:
			tilt = wrapf(tilt - PI, -PI, PI)
		if absf(tilt) > 0.95:
			continue
		var power := (1.0 - smoothstep(5.5, 12.0, d.z)) * minf(absf(speed) / 3.0, 1.0)
		var into := -vel.dot(frame.basis.z)
		if into <= 0.0:
			# Hinaus nur, solange das Auto noch zwischen den Wänden steckt.
			power *= 1.0 - smoothstep(3.5, 6.5, d.z)
		elif d.z > 7.0:
			# Wo käme das Auto am Tor an, wenn es so weiterfährt?
			if absf(d.x + vel.dot(frame.basis.x) / maxf(into, 0.1) * (d.z - 4.8)) > 5.0:
				continue
			power *= 1.0 - smoothstep(0.1, 0.3, absf(steer) / MAX_STEER)
		if power <= 0.0:
			continue
		var want := clampf(d.x * 0.24, -0.5, 0.5) * signf(speed) * (-1.0 if back else 1.0)
		head += (want - tilt) * (1.0 - exp(-3.2 * power * delta))
		vel = Track.dir(head) * speed + Track.side(head) * vel.dot(Track.side(head))
		pos -= frame.basis.x * d.x * (1.0 - exp(-0.7 * power * delta))
		return


## Hält das Auto in der Werkstatt vor der Werkbank an und zieht die Handbremse. Zurück geht es immer.
func _halt(delta: float) -> void:
	for st in track.stations:
		if absf(st["i"] * Track.STEP - s) > 60.0:
			continue
		var frame := Transform3D(Basis(Vector3.UP, track.main.head[st["i"]]), track.main.pos[st["i"]])
		var d := frame.affine_inverse() * pos - Station.GARAGE
		var into := -vel.dot(frame.basis.z)
		var room := d.z - (Station.BENCH + 0.75 + _half().y)
		if absf(d.x) > 4.6 or d.z < -5.5 or room > 14.0 or into <= 0.0:
			continue
		# Sanft langsamer werden. Wer zu schnell kommt, wird härter gebremst.
		var allowed := minf(sqrt(maxf(room, 0.0) * 2.0 * 6.0), maxf(room, 0.0) * 4.0 + 0.3)
		if into <= allowed and room > 0.03:
			return
		var next := maxf(allowed, into - 30.0 * delta) if room > 0.03 else 0.0
		if room < 0.05 or next < 0.4:
			next = 0.0
		vel *= next / into
		if next == 0.0:
			if room < 0.0:
				pos -= frame.basis.z * maxf(room, -into * delta)
			# Erst beim Ankommen ziehen, sonst ließe sie sich davor nie mehr lösen. Den Zustand bestimmt der Host.
			if into > 0.15 and not coop.guest and not handbrake_on:
				handbrake_on = true
				Sfx.play("brake_on")
		return


func _find_station() -> void:
	station = {}
	for st in track.stations:
		if absf(st["i"] * Track.STEP - s) < 60.0:
			station = st
			var d := body.global_transform.affine_inverse() * (_pump_frame().origin)
			# Die Zapfsäule muss neben dem Auto stehen, Bedienseite zum Fenster.
			if d.x < 0.9 or d.x > 3.6 or absf(d.z + 0.3) > 2.2:
				station = {}
	if vel.length() > 5.0:
		station = {}
	if station.is_empty() and held.get("kind", "") in ["bill", "nozzle"]:
		held = {}
	bay = {}
	for b in track.bays:
		if absf(b["i"] * Track.STEP - s) < 12.0 and vel.length() < 5.0:
			var d := body.global_transform.affine_inverse() * track.bay_frame(b["i"]).origin
			if d.x > 1.1 and d.x < 3.8 and absf(d.z + 0.1) < 2.4:
				bay = b


## Steht rechts etwas zum Bedienen? Dann sein Ort vom Auto aus gesehen, sonst null.
func _beside() -> Vector3:
	if not station.is_empty():
		return body.global_transform.affine_inverse() * _pump_frame().origin
	if not bay.is_empty():
		return body.global_transform.affine_inverse() * track.bay_frame(bay["i"]).origin
	if _truck_at >= 0 and absf(_truck_at * Track.STEP - s) < 60.0:
		var d := body.global_transform.affine_inverse() * track.place_frame(-_truck_at) * Vector3(0, 0, 0.4)
		if d.x > 0.8 and d.x < 3.4 and absf(d.z) < 2.6:
			return d
	return Vector3.ZERO


func _update_station(_delta: float) -> void:
	_station_hints()
	if station.is_empty():
		credit = 0.0
	for b in track.bays:
		if b["st"] == 1 and b["kind"] == "slots":
			b["t"] += _delta
			if b["t"] >= Slots.ROLL:
				b["st"] = 2
				Sfx.play("coin")


## Gilt für alle im Auto, auch für Gäste.
func _station_hints() -> void:
	var before := station.is_empty()
	var bay_before := bay.is_empty()
	_find_station()
	if bay_before and not bay.is_empty() and bay["kind"] == "shop" and bay["st"] == 0:
		ui.tip("Krimskrams", "Halt an, schau nach rechts und drück die Klingel auf der Theke", 5.0)
	elif bay_before and not bay.is_empty() and bay["kind"] == "slots" and bay["st"] < 3:
		ui.tip("Preisstopp", "Halt an, schau nach rechts und drück den grünen Knopf", 5.0)
	if before and not station.is_empty() and vel.length() < 4.0:
		ui.tip("Tankstelle", "Halt an und schau nach rechts. Nimm unten rechts einen Schein und schieb ihn in den Schlitz" if money > 0 else "Du hast kein Geld. Fang Scheine, die durchs Fenster fliegen", 6.0)
	if _in_garage() and vel.length() < 1.0 and handbrake_on:
		ui.tip("Werkstatt", "Steig links oder rechts aus, um die Umbauten zu sehen", 0.5)


func _update_glass(delta: float) -> void:
	var moving := 0.4 + clampf(vel.length() / 20.0, 0.0, 1.0)
	if track.roofed(s) or _in_garage(1.0):
		return
	if weather.kind == "dust":
		cockpit.totals.y += delta / 45.0 * moving
	elif weather.kind == "snow":
		cockpit.totals.x += delta / 38.0 * moving
	elif weather.kind in ["rain", "storm"]:
		cockpit.totals.z += delta / 14.0 * moving
	# Unter den Kirschbäumen wehen Blütenblätter auf die Scheibe. Im Regen werden sie weggespült, bevor es viele sind.
	if track.biome_at(s) == Track.Biome.SAKURA:
		cockpit.petals += delta / (55.0 if weather.kind in ["rain", "storm"] else 32.0) * moving


# --- Darstellung ---

func _present(delta: float) -> void:
	if scenic and (state not in [State.DRIVE, State.PAUSE] or vel.length() > 0.8):
		_leave_scene()
	var inside := (state in [State.DRIVE, State.DEAD, State.SHOP] or (state == State.PAUSE and _prev_state == State.DRIVE)) and not scenic
	_update_step(delta)
	# Beim Ein- und Aussteigen sind Innenraum und Karosserie zusammen zu sehen, sobald die Kamera durch die Tür ist.
	var x := absf((body.global_transform.affine_inverse() * cam.global_position).x)
	var within := 1.0 if inside else 0.0
	if stepping():
		within = 0.5 if _warming else 1.0 - smoothstep(_half().x - 0.32, _half().x + 0.24, x)
	outside.visible = within < 1.0
	cockpit.show_hull(_warming or within > 0.0)
	# Der Innenraum des Kombis ist etwas breiter als sein Blech. Von außen gesehen rückt er unmerklich zusammen.
	cockpit.scale.x = lerpf(1.0, 0.955, smoothstep(0.15, _half().x - 0.32, x)) if stepping() and setup["car"] == "wagon" else 1.0
	_update_gates(delta)
	track.hide_rail(s, out_side if state == State.OUT or stepping() and state == State.DRIVE and not _in_garage() else 0.0, HULL if within > 0.0 else 1)
	cockpit.visible = inside or stepping() or (_warming and state != State.OUT)
	var tilt := atan(track.slope(s) * cos(head - track.heading(s)))
	if _fall > 0.0:
		tilt = -minf(_fall * 0.5, 0.8)
	_jump(delta)
	_high = move_toward(_high, (0.13 if setup["ride"] == "high" else -0.05) if setup["chassis"] != "" else 0.0, delta * 0.25)
	# Alle vier Räder stehen auf dem Boden: Höhe und Neigung aus den Punkten unter dem Auto.
	var lean := Vector2.ZERO
	if track.main.wide[track.index(s)] > 0.0:
		var h := wrapf(head - track.heading(s), -PI, PI)
		var fore := Vector2(cos(h), -sin(h)) * 1.3
		var wing := Vector2(sin(h), cos(h)) * 0.75
		var spots: Array[float] = []
		for q: Vector2 in [fore, -fore, wing, -wing]:
			spots.append(track.ground(s + q.x, lat + q.y))
		lean = Vector2(atan((spots[0] - spots[1]) / 2.6), atan((spots[2] - spots[3]) / 1.5))
		lean = _suspend((spots[0] + spots[1] + spots[2] + spots[3]) * 0.25, lean, delta)
	else:
		_hill = 0.0
		_hill_v = 0.0
		_floor = 0.0
		_sag = Vector2.ZERO
	# Die Räder bleiben am Boden, nur der Aufbau federt.
	outside.ride(_high + _hill - _floor)
	body.position = pos + Vector3.UP * (_hop + _high + _hill)
	_glow = lerpf(_glow, clampf((absf(_slant()) - 0.1) * 4.0, 0.0, 1.0) if setup["drift"] != "" and vel.length() > 6.0 and _fall == 0.0 else 0.0, 1.0 - exp(-7.0 * delta))
	# In der Werkstatt leuchtet die gewählte Farbe zum Ansehen.
	outside.glow(setup["glow"], 1.0 if state == State.GARAGE and setup["drift"] != "" else _glow)
	body.rotation = Vector3(tilt + _hop_nose + lean.x, head, 0)
	_show_wings(delta)
	if _fall > 0.0 and track.main.mark[track.index(s)] >= 4:
		body.rotation.z = -signf(lat) * (0.42 + _fall * 0.9)
	else:
		# Über der Kante neigt sich das Auto, und die losen Schienen schaukeln es ein wenig.
		var sway := sin(s * 0.19) * 0.012 * clampf(vel.length() / 12.0, 0.0, 1.5) if track.main.mark[track.index(s)] >= 4 else 0.0
		if track.main.place[track.index(s)] == Places.HANG:
			sway = sin(s * 0.11) * 0.03 * clampf(vel.length() / 10.0, 0.2, 1.4)
		body.rotation.z = -signf(lat) * _tip() * 0.42 + sway + lean.y
	if airborne() and _fall == 0.0:
		# Nase und Querlage zeigen, wohin es gleitet. Die Schräglage kommt vor der Kurve, Böen rütteln daran.
		var along := maxf(vel.dot(Track.dir(track.heading(s))), 8.0)
		var gust := Soar.gust(track, s)
		var to := Vector2((climb + track.slope(s) * along) / along * 1.25 + gust.y * 0.012, steer / MAX_STEER * 0.42 + vel.dot(Track.side(track.heading(s))) * 0.010 + gust.x * 0.022)
		_bank = _bank.lerp(to, 1.0 - exp(-4.5 * delta))
		body.rotation.x = _bank.x
		body.rotation.z = -_bank.y
		_shake = maxf(_shake, minf(absf(gust.y) * 0.035, 0.22))
	else:
		_bank = Vector2.ZERO
	if coop.guest:
		weather.hour = fposmod(weather.hour, 24.0)
	if (state != State.PAUSE or coop.hosting or coop.guest) and weather.update(delta, track.biome_at(s), pos, vel, setup["lamps"] != "", coop.guest, track.mist(s), _outlook()):
		if state in [State.DRIVE, State.OUT] and not _warming:
			ui.toast(Weather.TEXTS[weather.kind][0], Weather.TEXTS[weather.kind][1], 5.0, true)
	_tunnel = move_toward(_tunnel, 1.0 if track.roofed(s) else 0.0, delta * 1.6)
	if weather.kind in ["rain", "snow", "storm", "dust"] or weather.bloom > 0.0:
		var roofs: Array[Transform3D] = [body.global_transform * Transform3D(Basis.from_scale(Vector3(0.82, 0.66, 1.45)), Vector3(0, 0.95, 0.35))]
		var here := track.index(s)
		for step: int in [0, 6, 12]:
			var q := mini(here + step, track.main.pos.size() - 1)
			if track.main.roof[q]:
				roofs.append(Transform3D(Basis(Vector3.UP, track.main.head[q]), track.main.pos[q] + Vector3.UP * 4.0) * Transform3D(Basis.from_scale(Vector3(9.5, 5.0, 15.0)), Vector3.ZERO))
		for st in track.stations:
			if absf(st["i"] * Track.STEP - s) < 90.0:
				var at := Transform3D(Basis(Vector3.UP, track.main.head[st["i"]]), track.main.pos[st["i"]])
				for roof: Array in Station.ROOFS:
					roofs.append(at * Transform3D(Basis.from_scale(roof[1]), roof[0]))
				break
		weather.shelter(roofs)
	var dark := maxf(1.0 - weather.daylight, _tunnel * 0.9)
	var strong: bool = setup["lamps"] != ""
	_head_lamp.light_energy = clampf(dark * 1.4 - 0.1, 0.0, 1.0) * (30.0 if strong else 18.0)
	_head_lamp.spot_range = 110.0 if strong else 72.0
	_head_lamp.visible = _head_lamp.light_energy > 0.0
	_cabin_lamp.light_energy = lerpf(2.3, 1.7, dark)
	_cabin_lamp.light_color = Color(0.82, 0.88, 1.0).lerp(Color(1, 0.86, 0.66), dark)
	_exit_flash = maxf(_exit_flash - delta, 0.0)
	_knock = maxf(_knock - delta * 1.6, 0.0)
	_camera(delta, inside)
	_blend(within)
	_mirror_view(inside or stepping())
	_tools()
	_show_bay()
	if state != State.PAUSE or coop.hosting or coop.guest:
		events.update(delta)
		perils.update(delta)
		wild.update(delta)
		rider.update(delta)
		stages.update(delta)
		goals.update()
	_hold_gesture(get_process_delta_time())
	_hand_and_cursor(inside)
	coop.join_hearts()
	_money_view(delta)
	_pour = maxf(_pour - delta, 0.0)
	sfx.ambience(delta, state in [State.DRIVE, State.OUT, State.GARAGE], inside, engine_on and _crank <= 0.0 and fuel > 0.0,
		{"speed": vel.length(), "gas": gas, "rpm": rpm, "stones": surface == "gravel", "trail": track.main.dirt[track.index(s)] > 0.5 or afield(), "rain": weather.kind in ["rain", "storm"], "rush": clampf((vel.length() - 14.0) / 16.0, 0.0, 1.3) if airborne() else 0.0, "gale": airborne() or weather.kind == "dust" and not track.roofed(s), "night": weather.daylight < 0.25, "pour": _pour > 0.0 or _fuelling(), "nitro": _nitro_on})
	var nitro_text := ""
	if setup["nitro"] != "":
		nitro_text = "%d s" % ceili(-_nitro) if _nitro < 0.0 else "%d%%" % int(_nitro / 3.0 * 100.0)
	cockpit.update(delta, {"has_hop": setup["springs"] != "", "hop_text": "%d s" % ceili(_spring) if _spring > 0.0 else "", "has_ride": setup["chassis"] != "", "high": setup["ride"] == "high", "glow": Color(Parts.GLOWS[setup["glow"]], _glow), "steer": steer, "lever": _lever_pos, "handbrake": handbrake_on, "pull": _hb_pull, "key": _key_turn, "engine": engine_on, "drink": drinking(), "flow": 1.0 if _fuelling() else _pour, "gas": gas, "brake": brake, "mouth": _mouth_open or coop.mates.values().any(func(m: Dictionary) -> bool: return m["mouth"]),
		"kmh": vel.length() * 3.6, "fuel": fuel, "gear": _gear_text(), "has_nitro": setup["nitro"] != "", "nitro_text": nitro_text,
		"radio": sfx.station_name.left(18) if sfx.radio_on else "AUS", "volume": sfx.radio_volume, "damage": damage,
		"exit_hint": 1.0 if _exit_flash > 0.0 else 0.35, "wipers": setup["wipers"] != "", "light": lerpf(0.3, 1.0, 1.0 - dark)})
	ui.hud(state in [State.DRIVE, State.OUT, State.GARAGE, State.PAUSE] and not scenic, dist, money, handbrake_on, state == State.GARAGE)
	if state == State.DEAD:
		_dead_t += delta
		ui.fade(clampf(_dead_t * 1.2, 0.0, 0.8))


func _mirror_view(inside: bool) -> void:
	_drink_t = maxf(_drink_t - get_process_delta_time(), 0.0)
	if _drink_t > 0.0:
		_gulp_t -= get_process_delta_time()
		if _gulp_t <= 0.0:
			_gulp_t = 0.57
			Sfx.play("gulp", 0.0, randf_range(0.85, 1.1))
	# Jedes zweite Bild reicht und spart die Hälfte der Arbeit.
	if inside and Engine.get_process_frames() % 2 == 0:
		_rear_cam.global_transform = body.global_transform * Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -0.04), Vector3(0, 1.25, 2.1))
		_rear.render_target_update_mode = SubViewport.UPDATE_ONCE


func _camera(delta: float, inside: bool) -> void:
	if scenic:
		cam.h_offset = 0.0
		cam.v_offset = 0.0
		_scene_camera(delta)
		return
	var view := get_viewport().get_visible_rect().size
	var n := (mouse / view * 2.0 - Vector2.ONE).clampf(-1.0, 1.0)
	var jolt := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * maxf(_shake, _knock) * 0.05
	cam.h_offset = 0.0
	cam.v_offset = 0.0
	if state == State.LOBBY:
		# Schwenkt auf der Fahrbahnseite langsam von der Front zum Heck, dort verdeckt keine Leitplanke das Auto.
		var a := sin(Time.get_ticks_msec() * 0.00022) * 1.15
		var target := pos + Vector3(0, 0.8, 0)
		cam.look_at_from_position(target + Basis(Vector3.UP, head) * Vector3(-cos(a) * 9.3, 2.1, -sin(a) * 9.3), target)
		# Das Auto steht links im freien Platz über der Autowahl, nicht hinter dem Menü.
		var high := 9.5 * tan(deg_to_rad(cam.fov) * 0.5)
		cam.h_offset = (1.0 - 2.0 * 262.0 / view.x) * high * view.x / view.y
		cam.v_offset = -0.18 * high
	elif stepping():
		_step_camera()
	elif inside:
		if aiming and (state != State.DRIVE or not wild.hunting() or not wild.now["gun"] in ["", _me()]):
			_lower_gun()
		_bolt = maxf(_bolt - delta, 0.0)
		_recoil = lerpf(_recoil, 0.0, 1.0 - exp(-9.0 * delta))
		_leaned = move_toward(_leaned, 1.0 if aiming else 0.0, delta * 3.5)
		var yaw := 0.0
		var pitch := -0.36
		if state == State.DRIVE and grabbed not in ["wheel", "gas", "brake", "lever", "nitro", "glass", "handbrake", "key"] and not _holding("money"):
			var edge := smoothstep(0.6, 0.97, absf(n.x))
			var far := 0.8
			# An der Zapfsäule bleibt der Blick dort, bis die Hand ganz nach links geht.
			var beside := _beside()
			if beside == Vector3.ZERO or vel.length() > 1.0 or n.x < -0.85:
				_pump_view = false
			elif n.x > 0.8:
				_pump_view = true
			if _pump_view:
				edge = 1.0
				n.x = 1.0
			if beside != Vector3.ZERO and n.x > 0.0:
				var d := beside - Cockpit.EYE
				far = clampf(atan2(d.x, -d.z), 0.8, 2.1)
				pitch = lerpf(pitch, -0.16 if bay.is_empty() else 0.02, edge)
			yaw = -signf(n.x) * edge * far
			pitch -= smoothstep(0.75, 1.0, n.y) * 0.2
		if grabbed == "handbrake":
			pitch = -0.56
		if not _look_from.is_empty():
			var moved: Vector2 = (mouse - _look_from[0]) / view
			if (mouse - _look_from[0]).length() > 12.0:
				_looking = true
				# Bis ganz nach hinten zur Rückbank, hinauf zum Himmel und hinunter zu den Pedalen.
				_look_to = Vector2(clampf(_look_from[1] - moved.x * 6.0, -2.95, 2.95), clampf(_look_from[2] - moved.y * 2.4, -1.05, 0.65))
		if grabbed in ["wheel", "gas", "brake", "lever", "nitro"]:
			_looking = false
		if _looking:
			yaw = _look_to.x
			pitch = _look_to.y
		if aiming:
			yaw = -PI / 2 - n.x * 1.0
			pitch = -0.06 - n.y * 0.28 + _recoil * 0.05
		_yaw = lerpf(_yaw, yaw, 1.0 - exp(-7.0 * delta))
		_pitch = lerpf(_pitch, pitch, 1.0 - exp(-7.0 * delta))
		var bob := Vector3(0, sin(Time.get_ticks_msec() * 0.02) * 0.0012 * minf(vel.length() / 10.0, 1.0), 0)
		cam.global_transform = body.global_transform * Transform3D(Basis.from_euler(Vector3(_pitch, _yaw, 0)), Cockpit.EYE.lerp(Vector3(_half().x + 0.16, 1.34, -0.05), smoothstep(0.0, 1.0, _leaned)) + jolt + bob)
	else:
		var goal := _outside_view()
		_glide(delta, goal[0], goal[1])


## Kamera draußen: Ort und Blickziel, bezogen auf das Auto.
func _outside_view(beside := false) -> Array:
	var n := (mouse / get_viewport().get_visible_rect().size * 2.0 - Vector2.ONE).clampf(-1.0, 1.0) if not beside else Vector2.ZERO
	if state == State.GARAGE:
		var spots := [[Vector3(-2.2, 2.5, -3.7), Vector3(0.3, 0.75, -0.7)], [Vector3(-4.4, 1.35, -0.3), Vector3(0, 0.95, 0.1)], [Vector3(-2.7, 1.8, 3.9), Vector3(0.1, 0.8, 0.7)]]
		if _half().y > 2.0:
			spots = [[Vector3(-2.5, 2.6, -4.3), Vector3(0.3, 0.85, -1.0)], [Vector3(-4.7, 1.5, -0.3), Vector3(0, 1.1, 0.1)], [Vector3(-3.1, 2.1, 4.3), Vector3(0.1, 0.95, 0.9)]]
		# Man steht auf der Seite, auf der man ausgestiegen ist.
		var flip := Vector3(-out_side, 1, 1)
		var spot: Array = spots[0 if garage_view == 3 else garage_view]
		return [_indoors(spot[0] * flip), spot[1] * flip]
	else:
		# Schon vor der Windschutzscheibe schwenkt der Blick nach vorn, sodass sie dann genau unter der Hand liegt.
		var nose := smoothstep(0.24, 0.44, n.x * out_side)
		# Der Bus ist länger und höher, also steht man weiter weg und beugt sich höher über die Haube.
		var big := _half().y - 1.95
		# Liegt ein Andenken auf dem Tisch hinter einem, dreht man sich dorthin um, bis die Hand nach vorn oder hinten geht.
		if perils.has_gift(bay) and out_side > 0.0 and not beside and absf(n.x) < 0.55:
			var d := body.to_local(perils.gift_at(bay))
			return [Vector3(1.22 + big * 0.1, 1.62, d.z + 0.05), d + Vector3(0, 0.02, 0)]
		return [Vector3(out_side * (3.1 + big), 1.1 + big * 0.4, n.x * 1.0 * -out_side).lerp(Vector3(out_side * 1.6, 1.95 + big * 0.7, -2.6 - big * 1.8), nose), Vector3(0, 0.75 + big * 0.3, n.x * (1.6 + big) * -out_side).lerp(Vector3(out_side * 0.3, 0.65 + big, 0.9 - big), nose)]


## Hält die Kamera in der Werkstatt, sonst steht sie hinter Wand oder Tor.
func _indoors(at: Vector3) -> Vector3:
	for st in track.stations:
		if absf(st["i"] * Track.STEP - s) < 60.0:
			var room := Transform3D(Basis(Vector3.UP, track.main.head[st["i"]]), track.main.pos[st["i"]]) * Transform3D(Basis.IDENTITY, Station.GARAGE)
			var p := room.affine_inverse() * body.to_global(at)
			p = Vector3(clampf(p.x, -4.9, 3.8), p.y, clampf(p.z, -4.5, 4.3))
			return body.to_local(room * p)
	return at


func _holding(kind: String) -> bool:
	return held.get("kind", "") == "item" and held["item"]["kind"] == kind


func _glide(delta: float, from: Vector3, to: Vector3) -> void:
	var goal := Transform3D(Basis.IDENTITY, body.to_global(from)).looking_at(body.to_global(to))
	cam.global_transform = cam.global_transform.interpolate_with(goal, 1.0 - exp(-8.0 * delta))


## Der nächste Automat an der Strecke.
func _show_bay() -> void:
	var hut := {}
	for b in track.bays:
		if b["kind"] == "shop" and b["i"] < track.main.pos.size() - 2 and (hut.is_empty() or absf(b["i"] * Track.STEP - s) < absf(hut["i"] * Track.STEP - s)):
			hut = b
	shop.visible = not hut.is_empty() and absf(hut["i"] * Track.STEP - s) < 480.0
	if shop.visible:
		shop.display(hut, track.bay_frame(hut["i"]), cam.global_position, get_process_delta_time(), 1.0 - weather.daylight)
	# Was der Alte sagt, steht für alle im Auto oben im Bild.
	var words: String = bay["say"] if not bay.is_empty() and bay["kind"] == "shop" and bay["st"] == 2 else ""
	if words != _spoken:
		_spoken = words
		if words != "":
			ui.toast("Der alte Kauz", words, 4.0 + words.length() * 0.06)
	# Der Laster ohne Benzin steht nur während des Auftrags da.
	var at: int = job[3] if not job.is_empty() and job[0] == "parcel" else _truck_at
	if at >= 0 and at * Track.STEP < s - 160.0:
		at = -1
	if at != _truck_at:
		_truck_at = at
		if at >= 0:
			track.obstacles.append({"pos": track.place_frame(-at) * Vector3(1.15, 0, -0.4), "head": track.main.head[at], "half": Vector2(1.2, 3.9), "i": at, "name": "den Laster"})
	_truck.visible = _truck_at >= 0
	if _truck.visible:
		_truck.global_transform = track.place_frame(-_truck_at)
	var best := {}
	for b in track.bays:
		if b["kind"] == "slots" and b["i"] < track.main.pos.size() - 2 and (best.is_empty() or absf(b["i"] * Track.STEP - s) < absf(best["i"] * Track.STEP - s)):
			best = b
	slots.visible = not best.is_empty() and absf(best["i"] * Track.STEP - s) < 480.0
	if slots.visible:
		slots.display(best, track.bay_frame(best["i"]), weather.daylight)


func _tools() -> void:
	var show := state == State.DRIVE and not station.is_empty()
	_nozzle.visible = show
	_hose.visible = show
	if not show:
		return
	var frame := _pump_frame()
	if held.get("kind", "") != "nozzle":
		_nozzle.global_transform = frame * Transform3D(Basis(Vector3.UP, PI / 2).scaled(Vector3.ONE * 2.4), Vector3(-0.46, 1.36, 0.4))
		# Hält ein anderer den Zapfhahn, hängt er an dessen Hand.
		var m := coop.holder(Coop.NOZZLE)
		if not m.is_empty():
			var h: Hand = m["hand"]
			_nozzle.global_transform = body.global_transform * (_nozzle_pose() if drinking() else Transform3D(h.basis.orthonormalized(), h.position + Vector3(0, 0, -0.04)))
	var a := frame * Vector3(-0.36, 0.45, 0.45)
	var b := _nozzle.global_position - _nozzle.global_basis.y.normalized() * 0.1
	_lay_hose(a, b)


## Der Schlauch hängt durch. Ist der Zapfhahn im Auto, liegt er über der Türkante und geht durchs offene Fenster.
func _lay_hose(from: Vector3, to: Vector3) -> void:
	var inv := body.global_transform.affine_inverse()
	var a := inv * from
	var b := inv * to
	var side := signf(a.x)
	var path := PackedVector3Array([a])
	var depth := smoothstep(0.98, 0.70, b.x * side)
	if depth > 0.0:
		var z := clampf(lerpf(a.z, b.z, 0.6), -0.45, 0.45)
		var out := Vector3(side * 0.90, 1.085, z)
		var over := Vector3(side * 0.69, 1.085, lerpf(z, b.z, 0.15))
		path.append(a.lerp(out, 0.45) + Vector3(0, -0.22, 0))
		path.append(a.lerp(b, 0.7).lerp(out, depth))
		path.append(a.lerp(b, 0.85).lerp(over, depth))
	else:
		path.append(a.lerp(b, 0.5) + Vector3(0, -0.25, 0))
	path.append(b)
	# Ecken abschneiden rundet den Weg, ohne dass er über das Ziel hinausschwingt.
	var curve := path
	for pass_ in 3:
		var next := PackedVector3Array([curve[0]])
		for i in curve.size() - 1:
			next.append(curve[i].lerp(curve[i + 1], 0.25))
			next.append(curve[i].lerp(curve[i + 1], 0.75))
		next.append(curve[-1])
		curve = next
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var index := PackedInt32Array()
	for i in curve.size():
		var along := (curve[mini(i + 1, curve.size() - 1)] - curve[maxi(i - 1, 0)]).normalized()
		var u := along.cross(Vector3.BACK).normalized()
		var v := u.cross(along)
		for q in 9:
			var n := u * cos(TAU * q / 8.0) + v * sin(TAU * q / 8.0)
			verts.append(curve[i] + n * 0.017)
			normals.append(n)
			colors.append(Color(0.05, 0.05, 0.06))
			uvs.append(Vector2(Kit.RUBBER, 0.0))
			if i < curve.size() - 1 and q < 8:
				var k := i * 9 + q
				index.append_array([k, k + 1, k + 9, k + 1, k + 10, k + 9])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = index
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	m.surface_set_material(0, Kit.paint())
	_hose.mesh = m
	_hose.global_transform = body.global_transform


func _hand_and_cursor(inside: bool) -> void:
	var menu := state in [State.LOBBY, State.SHOP, State.GARAGE, State.DEAD, State.PAUSE]
	ui.scene("" if not _at_view() else ("back" if scenic else "offer"))
	if scenic:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		hand.visible = false
		ui.cursor(mouse, "", false)
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if menu else Input.MOUSE_MODE_HIDDEN
	hand.visible = not menu
	if menu:
		ui.cursor(mouse, "", false)
		return
	if stepping():
		# Die Hand liegt am Türgriff und schwingt mit, danach ist sie weg.
		var side := 0 if out_side < 0.0 else 1
		hand.visible = absf(cam.global_position.distance_to(body.global_position + Vector3.UP)) < 1.1
		var grip := cockpit.doors[side].transform * (Vector3(out_side * 0.70, 0.80, -0.30) - cockpit.doors[side].position)
		hand.position = hand.position.lerp(grip, 1.0 - exp(-14.0 * get_process_delta_time()))
		hand.target_curl = 0.8
		hand.scale = Vector3.ONE * 1.55
		ui.cursor(mouse, "", false)
		return
	if aiming:
		# Das Gewehr folgt dem Punkt, auf den man zielt.
		hand.visible = false
		var eye := cam.global_transform
		var dir := cam.project_ray_normal(mouse)
		var butt := eye.origin + dir * (0.34 - _recoil * 0.09) - eye.basis.y * (0.13 - _recoil * 0.02) + eye.basis.x * 0.09
		wild._gun.global_transform = Transform3D(Basis.looking_at((eye.origin + dir * 60.0 - butt).normalized(), eye.basis.y), butt)
		ui.cursor(mouse, ("Klick: schießen, Rechtsklick: weglegen" if _bolt <= 0.0 else "Lädt nach") if ui.hints != UI.Hints.NONE else "", true)
		return
	var r := _ray()
	var hint := ""
	# Bei weniger Hinweisen bleibt nur stehen, was man sonst nicht wissen kann.
	var news := false
	var target := Vector3.ZERO
	var look := cam.global_basis.orthonormalized()
	var basis := body.global_basis.inverse() * look
	hand.target_curl = 0.12
	hand.target_flat = 0.0
	hand.target_press = 1.0 if grabbed in ["gas", "brake", "lever", "handbrake", "horn", "nitro", "key"] else 0.0
	_lean = lerpf(_lean, clampf((_mouse_before.x - mouse.x) * 0.03, -0.6, 0.6), 1.0 - exp(-10.0 * get_process_delta_time()))
	_mouse_before = mouse
	if inside:
		var hit := cockpit.pick(r[0], r[1])
		target = hit["pos"] - r[1] * 0.045
		var id: String = hit["id"]
		hint = HINTS.get(id, "")
		if id.begins_with("exit"):
			hint = "Aussteigen" if handbrake_on and vel.length() < 0.6 else "Zieh die Handbremse, um auszusteigen"
		if not bay.is_empty() and bay["kind"] == "shop" and _looking_at_pump() and id in ["", "glass", "exit_r"]:
			hint = ""
			target = r[0] + r[1] * 1.1
			if _spot_near(shop.bell(), 80.0):
				hint = "Klingeln"
				target = body.to_local(shop.bell()) - r[1] * 0.1
			elif bay["st"] == 2 and bay["offer"] != "" and _spot_near(shop.slip(), 110.0):
				hint = "Auftrag annehmen: " + Jobs.JOBS[bay["offer"]]["title"]
				news = true
				target = body.to_local(shop.slip()) - r[1] * 0.08
		if not bay.is_empty() and bay["kind"] == "slots" and _looking_at_pump() and id in ["", "glass", "exit_r"]:
			hint = ""
			target = r[0] + r[1] * 1.1
			if bay["st"] == 0 and _spot_near(slots.global_transform * Slots.BUTTON, 75.0):
				hint = "Knopf drücken"
				target = body.to_local(slots.global_transform * Slots.BUTTON) - r[1] * 0.1
			elif bay["st"] == 2:
				hint = "Greif den Spender und zieh ihn nach unten"
				if _spot_near(slots.handle(), 110.0):
					target = body.to_local(slots.handle()) - r[1] * 0.08
		if not station.is_empty() and _looking_at_pump() and id in ["", "glass", "exit_r"]:
			hint = "Zapfhahn" if _near(_nozzle, 90.0) else ""
			target = r[0] + r[1] * 0.7
		if perils.has_gift(bay) and _spot_near(perils.gift_at(bay), 130.0):
			hint = "Steig rechts aus, um das Andenken zu holen"
		for it in _items:
			if _near(it["node"], 95.0) and _reachable(it):
				hint = {"money": "Greifen und auf den Stapel unten rechts ziehen", "can": "Kanister ins Maul ziehen", "weed": "Hinauswerfen", "crow": "Packen und hinauswerfen", "dog": "Den Hund mitnehmen" if it.has("spot") else "Schraube", "radio": "Das alte Radio", "parcel": "Das Paket für den Alten", "eggs": "Rohe Eier: nicht anstoßen", "note": "Freddys Zettel: Fang ihn für den Alten", "ice": "Kühlbox mit Eis: Beeil dich", "photo": "Dein Blitzerfoto: Fang es für den Alten", "map": "Karte: " + rider.directions().replace("\n", ", ")}[it["kind"]]
				if held.is_empty() and it["kind"] in Jobs.REST and not bay.is_empty() and bay["kind"] == "shop":
					hint = "Nimm es und leg es auf die Theke" if not it.has("spot") else "Mitnehmen"
				target = it["node"].position - r[1] * 0.08
		if rider.aboard() and held.is_empty() and grabbed == "" and hint == "" and _spot_near(rider.face(), 120.0):
			hint = HINTS["rider"]
			target = body.to_local(rider.face()) - r[1] * 0.2
		if wild.hunting() and wild.now["gun"] == "" and held.is_empty() and grabbed == "" and _spot_near(wild.gun_at(), 90.0):
			hint = "Gewehr nehmen und aus dem Fenster lehnen"
			news = true
			target = body.to_local(wild.gun_at()) - r[1] * 0.06
		match grabbed:
			"wheel":
				var a := _grab_angle + steer
				target = cockpit.wheel.transform * (Vector3(cos(a), -sin(a), 0) * 0.175 + Vector3(0, 0, 0.045))
				basis = basis * Basis(Vector3.BACK, clampf(-steer * 0.4, -0.7, 0.7))
				hand.target_curl = 0.6
			"gas", "brake":
				target = Vector3(-0.2 if grabbed == "gas" else -0.42, 0.43, -0.6)
				if grabbed == "gas" and not engine_on:
					hint = "Erst den Zündschlüssel drehen"
				hand.target_curl = 0.05
			"lever":
				target = cockpit.lever.transform * Vector3(0, 0.2, 0.045)
				hand.target_curl = 0.75
			"key":
				target = cockpit.key.position + Vector3(0, 0, 0.06)
				basis = basis * Basis(Vector3.BACK, -_key_turn * 1.1)
				hand.target_curl = 0.75
				hint = "Nach rechts ziehen zum Starten" if not engine_on else "Motor läuft"
			"drawer":
				target = body.to_local(slots.handle()) - r[1] * 0.06
				hand.target_curl = 0.8
				hint = "Nach unten ziehen"
			"handbrake":
				target = cockpit.handbrake.transform * Vector3(0, 0.055, -0.15)
				hand.target_curl = 0.8
				hint = "Weiter zurückziehen" if _hb_pull < 0.7 and handbrake_on else ("Nach vorne schieben zum Lösen" if handbrake_on else "Nach hinten ziehen zum Anziehen")
			"glass":
				var uv := cockpit.glass_uv(r[0], r[1])
				if uv.x >= 0.0:
					# Handfläche liegt platt auf dem Glas und neigt sich in die Wischrichtung.
					basis = Cockpit.glass_basis() * Basis(Vector3.BACK, _lean)
					target = cockpit.glass_point(uv) + Cockpit.glass_basis().z * 0.022
					hand.target_flat = 1.0
		if held.is_empty() and grabbed == "" and _at_stack() and state == State.DRIVE:
			hint = "Schein nehmen" if money > 0 else "Noch kein Geld"
			target = r[0] + r[1] * 0.62 - cam.global_basis.y * 0.12 + cam.global_basis.x * 0.05
			hand.target_curl = 0.35
		if held.is_empty() and grabbed == "" and _over_mouth(r):
			# Die Hand hält den kippenden Kanister von rechts, sonst verdeckt sie den Strahl.
			for it in _items:
				if it["kind"] == "can" and (it.get("feed", 0.0) > 0.0 or it.get("pouring", 0.0) > 0.0):
					hint = ""
					hand.target_curl = 0.65
					target = it["node"].position + Vector3(0.09, -0.06, 0.07)
		if not held.is_empty():
			hand.target_curl = 0.65
			target = r[0] + r[1] * 0.75
			var zone: bool = _over_mouth(r) and (held["kind"] == "nozzle" or _holding("can"))
			if _holding("money"):
				hint = "Auf den Stapel unten rechts ziehen"
			elif held["kind"] == "item" and held["item"]["kind"] in Jobs.REST and absf(_yaw) > 1.7:
				hint = "Loslassen legt es hinten ab"
			if zone:
				hint = "Festhalten" if drinking() else ""
				target = Cockpit.MOUTH + Vector3(0.0, -0.1, 0.24)
				basis = Basis(Vector3.RIGHT, -0.5)
				if held["kind"] == "nozzle":
					target = _nozzle_pose().origin + Vector3(0, -0.045, 0.07)
			var slotted: bool = held["kind"] == "bill" and _pump_zone(SLOT, 0.24)
			if slotted:
				target = body.to_local(_pump_frame() * (SLOT + Vector3(-0.16, 0.02, 0)))
				hint = "Loslassen zum Bezahlen"
			elif held["kind"] == "bill":
				hint = "In den Schlitz der Zapfsäule schieben" if not station.is_empty() else "Loslassen legt den Schein zurück"
			var tool_tf := Transform3D(body.global_basis * basis, body.to_global(target + r[1] * 0.03))
			match held["kind"]:
				"bill":
					_bill.global_transform = _slot_pose(0.0) if slotted else Transform3D(tool_tf.basis * Basis(Vector3.BACK, 0.3) * Basis(Vector3.RIGHT, -0.3), tool_tf.origin)
				"nozzle":
					_nozzle.global_transform = tool_tf
					if zone:
						_nozzle.global_transform = body.global_transform * _nozzle_pose()
				"item":
					var paper: Variant = PAPER.get(held["item"]["kind"])
					if paper != null:
						# Zettel hält die Hand an der unteren Ecke, die zur Bildmitte abgewandt ist. So bleibt die Schrift frei.
						var want := 1.0 if mouse.x > get_viewport().get_visible_rect().size.x * 0.5 else -1.0
						_paper = lerpf(_paper, want, 1.0 - exp(-9.0 * get_process_delta_time()))
						tool_tf = tool_tf.translated_local(Vector3(-_paper * paper.x, paper.y, 0.0))
					held["item"]["node"].global_transform = tool_tf
	else:
		var hit := _pick_outside(r)
		hint = hit["hint"]
		target = hit["pos"] - r[1] * 0.1
		var over_wheel := body.to_global(outside.spec()["wheels"][maxi(hit["wheel"], 0)] + Vector3(out_side * 0.2, 0.52, 0))
		if hit["glass"]:
			over_wheel = body.to_global(outside.spec()["top"] + Vector3(0.45 * out_side, 0.26, -0.37))
		ui.note(hit["count"], cam.unproject_position(over_wheel) if hit["count"] != "" else Vector2.ZERO)
		hand.target_curl = 1.0 if hit["glass"] or (hit["wheel"] >= 0 and damage[hit["wheel"]] > 0) else 0.12
	if inside and _looking and _look_from.is_empty() and hint == "" and absf(_yaw) > 0.9:
		hint = "Kurzer Rechtsklick: wieder nach vorn"
	var follow := 1.0 - exp(-28.0 * get_process_delta_time())
	hand.position = hand.position.lerp(target, follow if hand.position.distance_to(target) < 3.0 else 1.0)
	hand.basis = hand.basis.orthonormalized().slerp(basis.orthonormalized(), follow)
	hand.scale = Vector3.ONE * (1.55 if inside else 2.3)
	ui.cursor(mouse, hint if ui.hints == UI.Hints.ALL or news and ui.hints == UI.Hints.FEWER else "", true)


# --- Draußen ---

func _pick_outside(r: Array[Vector3]) -> Dictionary:
	var car := outside.spec()
	var half := _half()
	var out := {"wheel": -1, "glass": false, "door": false, "hint": "", "pos": r[0] + r[1] * 2.4, "count": ""}
	if perils.has_gift(bay) and _spot_near(perils.gift_at(bay), 130.0):
		out["hint"] = "Andenken mitnehmen"
		out["pos"] = body.to_local(perils.gift_at(bay) + Vector3.UP * 0.12)
		return out
	if bent > 0:
		var hit: Variant = AABB(Vector3(-half.x, car["tall"] - 0.06, -0.6), Vector3(half.x * 2.0, 0.34, 1.5)).intersects_ray(r[0], r[1])
		if hit != null:
			out["wheel"] = 5
			out["pos"] = hit
			out["hint"] = "Flügel verbogen, draufschlagen"
			out["count"] = str(bent)
			return out
	for i in 4:
		var w: Vector3 = car["wheels"][i]
		if w.x * out_side < 0.0:
			continue
		var hit: Variant = AABB(w - Vector3(0.2, 0.36, 0.36), Vector3(0.4, 0.72, 0.72)).intersects_ray(r[0], r[1])
		if hit != null:
			out["wheel"] = i
			out["pos"] = hit
			if damage[i] > 0:
				out["hint"] = "Rad kaputt, draufschlagen" if damage[i] == 2 else "Rad locker, draufschlagen"
				out["count"] = str(hurt[i])
			else:
				out["hint"] = "Rad in Ordnung"
			return out
	# Genau auf der Scheibe im Rahmen, nicht davor. Auch heil verdeckt sie die Tür, sonst steigt der nächste Schlag ein.
	var pane: Variant = Plane(car["low"], car["low"] + Vector3.RIGHT, car["top"]).intersects_ray(r[0], r[1])
	if pane != null and absf(pane.x) < car["pane"].x + 0.023 and pane.y > car["low"].y - 0.038 and pane.y < car["top"].y + 0.044 and (cracks > 0 or absf(r[0].x) < half.x + 1.2):
		out["pos"] = pane
		if cracks > 0:
			out["glass"] = true
			out["hint"] = "Scheibe gesprungen, draufschlagen"
			out["count"] = str(cracks)
		else:
			out["hint"] = "Scheibe in Ordnung"
		return out
	var door: Variant = AABB(Vector3(-half.x - 0.01, 0.4, car["door"].x), Vector3(half.x * 2.0 + 0.02, car["tall"] - 0.45, car["door"].y - car["door"].x)).intersects_ray(r[0], r[1])
	# Nur an der Seite des Autos, nicht über Haube oder Dach hinweg.
	if door != null and absf(door.x) > half.x - 0.05:
		out["door"] = true
		out["pos"] = door
		out["hint"] = "Einsteigen"
	else:
		var side: Variant = AABB(Vector3(-half.x - 0.01, 0.3, -half.y), Vector3(half.x * 2.0 + 0.02, car["tall"] - 0.85, half.y * 2.0)).intersects_ray(r[0], r[1])
		if side != null:
			out["pos"] = side
	return out


func _press_outside() -> void:
	if stepping():
		return
	if perils.has_gift(bay) and _spot_near(perils.gift_at(bay), 130.0):
		hand.punch = 0.5
		act("keep")
		return
	var hit := _pick_outside(_ray())
	if hit["door"]:
		_enter_car()
		return
	var i: int = 4 if hit["glass"] else hit["wheel"]
	if i < 0 or (i < 4 and damage[i] == 0) or (i == 5 and bent == 0):
		return
	hand.punch = 1.0
	_knock = 0.2
	act("hit", [float(i)])


func _hit_glass() -> void:
	if cracks == 0:
		return
	cracks -= 1
	Sfx.play("thud", 0.0, randf_range(1.3, 1.6))
	cockpit.glass.set_shader_parameter("crack", float(cracks))
	if cracks == 0:
		Sfx.play("coin")
		if damage.max() == 0:
			shout("Alles repariert", "Steig wieder ein und fahr weiter", true)


func _hit_wings() -> void:
	if bent == 0:
		return
	bent -= 1
	Sfx.play("thud", 2.0, randf_range(1.0, 1.3))
	if bent == 0:
		Sfx.play("coin")
		shout("Flügel wieder gerade", "", true)


func _hit_wheel(i: int) -> void:
	if damage[i] == 0:
		return
	Sfx.play("thud", 2.0, randf_range(0.85, 1.2))
	hurt[i] = maxi(hurt[i] - 1, 0)
	_wreck = false
	damage[i] = 2 if hurt[i] > HURT_LOOSE else (1 if hurt[i] > 0 else 0)
	outside.show_damage(damage, hurt)
	if hurt[i] > 0:
		return
	Sfx.play("coin")
	tally("wheels")
	if damage.max() == 0:
		shout("Alle Räder repariert", "Steig wieder ein und fahr weiter", true)


## Für die dauerhaften Ziele aller Mitfahrenden zählen. Nur Host oder allein.
func keep(kind: int) -> void:
	sfx.local("coin")
	var text: Array = Perils.GIFTS[kind]
	if kind in save["keeps"]:
		save["tickets"] += 2
		ui.toast(text[0], "So eins hast du schon. Dafür gibt es 2 Tickets")
	else:
		save["keeps"].append(kind)
		ui.toast("Andenken gefunden: " + text[0], "%s. Es steht jetzt auf deinem Armaturenbrett (%d von %d)" % [text[1][0].to_upper() + text[1].substr(1), save["keeps"].size(), Perils.GIFTS.size()])
	goals.count("keep")
	_store()


func tally(id: String, n := 1) -> void:
	if coop.guest:
		return
	goals.count(id, n)
	coop.share("tally", [id, n], true)


## Reifen fahren sich ab: auf der Straße in gut 14 km, beim Driften und auf Kies viel schneller.
func _wear_down(delta: float) -> void:
	if coop.guest or airborne() or _hop > 0.0:
		return
	var way := vel.length() * delta
	wear = minf(wear + way / 14000.0 * (5.0 if absf(_drift) > 0.15 else (2.0 if surface in ["gravel", "trail"] else 1.0)), 1.0)
	if wear > 0.75 and not _wear_told:
		_wear_told = true
		shout("Die Reifen sind fast blank", "In Kurven rutscht es leichter. In der Werkstatt gibt es frische", true)


const RAMP_LONG := 7.0
const RAMP_HIGH := 1.15


func _jump(delta: float) -> void:
	if airborne():
		_hop = 0.0
		_hop_v = 0.0
		_hop_nose = 0.0
		return
	var v := vel.dot(Track.dir(track.heading(s)))
	var on := -1.0
	for r in track.ramps:
		var into: float = s + _half().y * 0.5 - r["i"] * Track.STEP
		if into > 0.0 and into < RAMP_LONG and absf(lat - r["lat"]) < 1.9:
			on = into / RAMP_LONG
	# Kuppen: Fällt die Straße schneller weg, als das Auto fallen kann, hebt es ab.
	var rise := v * track.slope(s)
	var drop := _rise - rise
	_rise = rise
	if on < 0.0 and _hop == 0.0 and v > 17.0 and delta > 0.0 and drop > 9.8 * delta and drop < 1.5 and _fall == 0.0:
		_hop_v = maxf(drop - 9.8 * delta, 0.0) + 0.02
		_hop_s = s
		_hop = 0.001
	elif on < 0.0 and _hop > 0.0 and _hop_v != 0.0:
		_hop_v += clampf(drop, -1.5, 1.5)
	if on >= 0.0 and _hop_v == 0.0 and _hop <= RAMP_HIGH + 0.1:
		_hop = lerpf(_hop, on * on * RAMP_HIGH * 0.4 + on * RAMP_HIGH * 0.6, 1.0 - exp(-30.0 * delta))
		_hop_nose = lerpf(_hop_nose, 0.17, 1.0 - exp(-9.0 * delta))
		_hop_s = s
		return
	if _hop <= 0.0:
		_hop = 0.0
		_hop_nose = lerpf(_hop_nose, 0.0, 1.0 - exp(-9.0 * delta))
		return
	if _hop_v == 0.0:
		_hop_v = clampf(v * 0.21, 0.01, 7.0)
	_hop_v -= 9.8 * delta
	_hop += _hop_v * delta
	_hop_nose = lerpf(_hop_nose, -0.10, 1.0 - exp(-1.6 * delta))
	if _hop > 0.0:
		return
	_hop = 0.0
	_hop_v = 0.0
	var far := s - _hop_s
	if far < 7.0:
		return
	_shake = maxf(_shake, 0.55)
	if coop.guest or state != State.DRIVE and state != State.PAUSE:
		return
	Sfx.play("bump", 0.0, 0.85)
	jobs.bump(8.0 if far > 22.0 else 3.0)
	if far > 8.0:
		tally("jump")
		shout("Sprung: %d Meter!" % int(far))


## Mit hohem Tempo haarscharf an einem Auto vorbei: jedes dritte Mal in Folge gibt es Geld.
func _near_miss(delta: float) -> void:
	_near_t -= delta
	if _near_t <= 0.0:
		_near_n = 0
	if state != State.DRIVE and not (state == State.PAUSE and coop.hosting):
		return
	for c in traffic.cars:
		var d: float = c["s"] - s
		var before: float = c.get("was", d)
		c["was"] = d
		if absf(d) > 9.0 or signf(d) == signf(before) or c["stun"] > 0.0 or c["ghost"] > 0.0 or c["alt"]:
			continue
		var gap: float = absf(c["lat"] - lat) - _half().x - c["half"].x
		if gap > 1.0 or gap < -0.2 or absf(vel.length() - c["v"] * c["dir"]) < 9.0 or vel.length() < 8.0:
			continue
		_near_n += 1
		_near_t = 14.0
		ui.near(_near_n)
		coop.share("near", [_near_n], true)
		tally("near")
		jobs.near()
		if _near_n % 3 == 0:
			money += 1
			Sfx.play("coin")


## tip: Der Text darunter ist nur eine Anleitung und fällt weg, wenn jemand die Hinweise abgeschaltet hat.
func shout(title: String, text := "", tip := false) -> void:
	ui.toast(title, text, 5.0, tip)
	coop.share("toast", [title, text, tip])


# --- Gemeinsam fahren ---

func on_room_ready() -> void:
	_show_lobby()


func on_room_closed(text: String) -> void:
	_own_gearbox_back()
	_new_run()
	state = State.LOBBY
	sfx.radio_off()
	_show_lobby(text)


func on_mates_changed() -> void:
	if state == State.LOBBY:
		if coop.hosting:
			coop.net.send(JSON.stringify({"lobby": 1, "car": options["car"]}))
		_show_lobby()
	elif state != State.SHOP:
		ui.toast("%d Hände im Auto" % coop.players(), "", 3.0)


func follow_lobby(text := "", id := "") -> void:
	if state != State.LOBBY:
		_new_run()
	state = State.LOBBY
	sfx.radio_off()
	if PlayerCar.CARS.has(id):
		setup["car"] = id
		_dress()
	_show_lobby(text)


## Gast: gleiche Strecke wie der Host aufbauen und einsteigen.
func follow_start(new_seed: int, swaps: Array, at_s: float, id := "", sky := -1) -> void:
	_new_run(new_seed)
	track.sky_from = sky
	if PlayerCar.CARS.has(id):
		setup["car"] = id
		_dress()
	if _my_gearbox < 0:
		_my_gearbox = options["gearbox"]
	track.replay(at_s, swaps)
	track.cap = track.main.pos.size()
	s = at_s
	pos = track.at(s, lat)
	track.update(s, true)
	ui.close()
	state = State.DRIVE
	_past.clear()
	_steered = coop.steered
	_sim = [s, lat, 0.0, 0.0, 0.0, 0.0, 0.0]
	_off = [0.0, 0.0, 0.0, 0.0]
	ui.tip("Du fährst mit", "Ihr teilt euch ein Auto. Sprecht ab, wer lenkt und wer Gas gibt")


## Gast: Das Auto fährt hier mit den eigenen Eingaben sofort mit, statt auf den Host zu warten.
## Jeder Stand des Hosts gilt für einen Augenblick, der schon etwas her ist. Von dort aus werden die eigenen Eingaben
## seitdem noch einmal gerechnet. Bleibt ein Unterschied zum Bild, wird er weich ausgeblendet statt zu springen.
func _follow(delta: float) -> void:
	_load_sim()
	gas = 0.0
	brake = 0.0
	if state == State.DRIVE:
		_use_hand(delta)
		if options["pedals"]:
			_assisted = _assisted or Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_S)
			gas = maxf(gas, 1.0 if Input.is_physical_key_pressed(KEY_W) else 0.0)
			brake = maxf(brake, 1.0 if Input.is_physical_key_pressed(KEY_S) else 0.0)
	own_gas = gas > 0.0
	own_brake = brake > 0.0
	if not coop.synced:
		_sim[4] = steer
		return
	var t := coop.target
	var fresh := coop.fresh_car
	var turned: float = coop.steered - _steered
	_steered = coop.steered
	_note(delta, turned)
	# Immer zuerst ganz normal weiterfahren, wie beim Host. Erst danach zählt, was er meldet.
	if _fall > 0.0:
		_fall += delta
	elif Coop.now() - coop.heard < 700:
		_pedals(own_gas, own_brake)
		_move(delta, true)
	if coop.fresh_world:
		_read_world(t)
	if fresh:
		_read_car(t)
	coop.fresh_car = false
	coop.fresh_world = false
	if fresh and int(t["at"]) > 0:
		_rewind(t)
	_sim = [s, lat, wrapf(head - track.heading(s), -PI, PI), vel.dot(Track.dir(head)), steer, vel.dot(Track.side(head)), swing]
	_pedals(own_gas, own_brake)
	# Ab hier zählt, was man sieht.
	var k := exp(-4.0 * delta)
	for i in 4:
		# Große Abweichungen (Schleudern auf Kies) gleiten gleichmäßig weg, statt sichtbar zu springen.
		var most: float = [1.15, 1.0, 0.8, 99.0][i] * delta * (1.0 + maxf(absf(_off[i]) - 3.0, 0.0))
		_off[i] -= clampf(_off[i] * (1.0 - k), -most, most)
	s += _off[0]
	lat += _off[1]
	head = track.heading(s) + _sim[2] + _off[2]
	steer = clampf(steer + _off[3], -MAX_STEER, MAX_STEER)
	vel = Track.dir(head) * float(_sim[3]) + Track.side(head) * float(_sim[5])
	_fy = lerpf(_fy, t["fy"], 1.0 - exp(-18.0 * delta)) if t["fall"] > 0.0 else 0.0
	_fly_seen = lerpf(_fly_seen, fly, 1.0 - exp(-16.0 * delta)) if absf(_fly_seen - fly) < 6.0 else fly
	pos = track.at(s, lat) + Vector3.UP * (_fy if t["fall"] > 0.0 else _fly_seen)
	if Vector2(pos.x, pos.z).length() > 2500.0:
		var off := -pos
		track.shift(off)
		pos += off
	track.update(s)
	traffic.follow(t.get("traffic", []), delta, coop.fresh_cars, coop.ahead(t.get("cars_t")))
	coop.fresh_cars = false
	if state in [State.DRIVE, State.OUT, State.GARAGE]:
		_station_hints()
	else:
		_find_station()
	for b in track.bays:
		if b["st"] == 1 and b["kind"] == "slots":
			b["t"] += delta
	_drink_t = maxf(_drink_t, 0.0)
	var k2 := 1.0 - exp(-14.0 * delta)
	for it in _items:
		if held.get("item", {}).get("id", -1) == it["id"]:
			continue
		var n: Node3D = it["node"]
		if it.get("pouring", 0.0) > 0.0:
			it["pour"] = it.get("pour", 0.0) + delta
			_pose_pour(n, smoothstep(0.0, 0.55, it["pour"]), it["pouring"], delta)
			_pour = 0.12 if it["pour"] > 0.6 and it["pouring"] > 0.8 else 0.0
			continue
		if it.has("spot"):
			_lay(it)
			continue
		var at: Vector3 = it["goal"]
		# Hält es ein anderer, klebt es an dessen Hand.
		if it.get("by", "") != "":
			for id: String in coop.mates:
				if id == it["by"]:
					at = coop.mates[id]["hand"].position + _in_hand(it["kind"])
		n.position = n.position.lerp(at, k2)
		n.basis = Basis(n.basis.get_rotation_quaternion().slerp(it["turn"], k2))


## Der gerechnete Stand (Strecke, Seite, Winkel zur Straße, Tempo, Lenkung) und wie weit das Bild davon noch abweicht.
var _sim: Array = [START_S, 6.2, 0.0, 0.0, 0.0, 0.0, 0.0]
var _off: Array = [0.0, 0.0, 0.0, 0.0]
## Eigene Eingaben der letzten Zeit: [Ende in ms, Dauer, gelenkt, Gas, Bremse, Hand am Lenkrad, letzte davor gesendete Eingabe]
var _past: Array = []
## Gast: So lange (ms) nach einem Tod gilt ein Versatz als Weiterfahren und gleitet nicht.
var _placed := 0
var _steered := 0.0
var _fy := 0.0


func _load_sim() -> void:
	s = _sim[0]
	lat = _sim[1]
	head = track.heading(s) + _sim[2]
	vel = Track.dir(head) * float(_sim[3]) + Track.side(head) * float(_sim[5])
	steer = _sim[4]
	swing = _sim[6]
	pos = track.at(s, lat)


## Kurze Bilder werden zusammengefasst, das spart beim Nachrechnen Zeit.
func _note(delta: float, turned: float) -> void:
	var last: Array = _past[-1] if not _past.is_empty() else []
	if not last.is_empty() and last[1] + delta < 0.017 and last[3] == own_gas and last[4] == own_brake and last[5] == (grabbed == "wheel") and last[6] == coop.sent():
		last[0] = Coop.now()
		last[1] += delta
		last[2] += turned
	else:
		_past.append([Coop.now(), delta, turned, own_gas, own_brake, grabbed == "wheel", coop.sent()])
	while _past.size() > 1 and _past[0][0] < Coop.now() - 1000:
		_past.pop_front()


func _pedals(own_g: bool, own_b: bool) -> void:
	gas = 1.0 if own_g or coop.target["hg"] or coop.grabbing("gas") else 0.0
	brake = 1.0 if own_b or coop.target["hbr"] or coop.grabbing("brake") else 0.0


## ago: So lange (s) ist das Ende dieses Stücks beim Nachrechnen schon her.
func _move(delta: float, live: bool, ago := 0.0) -> void:
	var steps := maxi(ceili(delta / 0.02), 1)
	for i in steps:
		_drive(delta / steps, live)
		_touch(ago + delta * (steps - 1 - i) / steps)


func _rewind(t: Dictionary) -> void:
	var seen := [s + _off[0], lat + _off[1], wrapf(head - track.heading(s), -PI, PI) + _off[2], steer + _off[3]]
	s = t["s"]
	lat = t["lat"]
	head = track.heading(s) + t["rh"]
	vel = Track.dir(head) * float(t["v"]) + Track.side(head) * float(t["vr"])
	swing = t["swing"]
	steer = t["steer"]
	pos = track.at(s, lat)
	_fall = t["fall"]
	fly = t["fly"]
	climb = t["climb"]
	if _fall == 0.0:
		var keep := [rpm, fuel, _crank, _scrape_t, _slide_t, _slip, _shake]
		var hand := grabbed
		for e: Array in _past:
			var left := minf(e[0] - int(t["at"]), e[1] * 1000.0) / 1000.0
			# Gelenkt zählt genau das, was der Host noch nicht hatte. Nach der Uhr gerechnet, zitterte das Lenkrad mit der Leitung.
			if e[6] >= int(t["in"]):
				steer = clampf(steer + e[2], -MAX_STEER, MAX_STEER)
			if left <= 0.0:
				continue
			grabbed = "wheel" if e[5] else ""
			_pedals(e[3], e[4])
			_move(left, false, (Coop.now() - e[0]) / 1000.0)
		grabbed = hand
		rpm = keep[0]
		fuel = keep[1]
		_crank = keep[2]
		_scrape_t = keep[3]
		_slide_t = keep[4]
		_slip = keep[5]
		_shake = keep[6]
	var old := _off
	_off = [seen[0] - s, seen[1] - lat, wrapf(seen[2] - wrapf(head - track.heading(s), -PI, PI), -PI, PI), seen[3] - steer]
	# So viel auf einmal ist kein Fahrfehler: Der Host hat das Auto versetzt, etwa beim Weiterfahren nach dem Tod.
	if state == State.DEAD:
		_placed = Coop.now() + 800
	var moved := Vector2(_off[0] - old[0], _off[1] - old[1]).length()
	if absf(_off[0]) > 15.0 or absf(_off[1] - old[1]) > 2.0 or Coop.now() < _placed and moved > 0.5:
		_off = [0.0, 0.0, 0.0, 0.0]


## Gast: an Hindernissen und Autos genauso abprallen wie beim Host, ohne Schaden zu berechnen. Den meldet der Host.
func _touch(ago: float) -> void:
	if state == State.GARAGE:
		return
	var here := Vector2(pos.x, pos.z)
	for o: Dictionary in (track.obstacles if _hop < OVER_LOW else []):
		_push_off(Traffic.overlap(here, head, _half(), Vector2(o["pos"].x, o["pos"].z), o["head"], o["half"]), Vector3.ZERO)
	for o: Array in (perils.solids() if _hop < OVER_LOW else []):
		_push_off(Traffic.overlap(here, head, _half(), Vector2(o[0].x, o[0].z), o[1], o[2]), Vector3.ZERO)
	for c in traffic.cars:
		if absf(c["s"] - s) < 12.0 and c["ghost"] <= 0.0 and _hop < OVER_CAR:
			# Beim Nachrechnen zählt, wo das andere Auto damals war, nicht wo es jetzt ist.
			var going: Vector3 = Track.dir(track.heading(c["s"], c["alt"])) * c["v"] * c["dir"]
			var at: Vector3 = c["pos"] - going * ago
			_push_off(Traffic.overlap(here, head, _half(), Vector2(at.x, at.z), c["head"], c["half"]), going, true)


func _push_off(push: Vector2, other: Vector3, car := false) -> void:
	if push == Vector2.ZERO:
		return
	var n := Vector3(push.x, 0, push.y)
	pos += n
	n = n.normalized()
	_knocked(n, other, car)
	var p := track.project(pos, s)
	s = p.x
	lat = p.y


func _read_car(t: Dictionary) -> void:
	coop.show_hands(str(coop.net.myId()))
	# Vor dem Nachbauen, sonst fehlt an der nächsten Gabelung die Flugstrecke.
	track.sky_from = int(t["sky"])
	if t["swaps"].size() != track.swaps.size() and track.replay(t["s"], t["swaps"]):
		# Der andere Ast der Gabelung ist jetzt die Hauptstraße: eigenen Stand darauf umrechnen.
		traffic.swap_paths()
		var seen := track.at(s + _off[0], lat + _off[1], true)
		var p := track.project(seen, s)
		_off[0] = p.x - s
		_off[1] = p.y - lat
	track.cap = int(t["n"])
	_shake = maxf(_shake, t["shk"])
	if coop.settled("gear", false):
		gear = int(t["gear"])
		_lever_pos = t["lev"]
	if coop.settled("hb", false):
		handbrake_on = t["hb"]
	if coop.settled("en", false):
		engine_on = t["en"]
		_crank = t["crank"]
	if t["drink"]:
		_drink_t = 0.25
	fuel = t["fuel"]
	if coop.settled("money", false):
		credit = t["credit"]
	_nitro = t["nitro"]
	draft = t["draft"]
	_spring = t["spring"]
	_nitro_on = t["non"]


## Gast: Uhr eines Ereignisses nachstellen. Kleine Unterschiede gleiten, damit nichts springt.
func _clock(f: Dictionary, want: float) -> void:
	f["t"] = maxf(want if f["t"] <= 0.0 or absf(f["t"] - want) > 0.4 else lerpf(f["t"], want, 0.1), 0.001)


func _read_world(t: Dictionary) -> void:
	options["gearbox"] = int(t["gb"])
	if coop.settled("money", true):
		money = int(t["money"])
	dist = t["dist"]
	if coop.settled("radio", true):
		sfx.follow_radio(t["radio"][0], int(t["radio"][1]), t["radio"][2])
	if absf(weather.hour - t["hour"]) > 0.03:
		weather.hour = t["hour"]
	if absf(weather.wet - t["wet"]) > 0.05:
		weather.wet = t["wet"]
	if weather.kind != t["w"]:
		weather.set_weather(t["w"])
		ui.toast(Weather.TEXTS[weather.kind][0], Weather.TEXTS[weather.kind][1], 5.0, true)
	cockpit.totals = Vector3(t["tot"][0], t["tot"][1], t["tot"][2])
	cockpit.petals = t["tot"][3]
	var left: Array[int] = []
	for d: float in t["hurt"]:
		left.append(int(d))
	if left != hurt and coop.settled("hurt", true):
		hurt = left
		for i in 4:
			damage[i] = 2 if hurt[i] > HURT_LOOSE else (1 if hurt[i] > 0 else 0)
		outside.show_damage(damage, hurt)
	if coop.settled("hurt", true):
		bent = int(t["bent"])
	if int(t["crack"]) != cracks and coop.settled("hurt", true):
		cracks = int(t["crack"])
		cockpit.glass.set_shader_parameter("crack", float(cracks))
	if setup != t["setup"]:
		setup = t["setup"]
		_dress()
		if state == State.GARAGE:
			_show_garage()
	if coop.settled("bay", true):
		for d: Array in t["bays"]:
			for b in track.bays:
				if b["i"] == int(d[0]):
					if b["st"] != int(d[1]) or absf(b["t"] - d[3]) > 0.4:
						b["t"] = d[3]
					b["st"] = int(d[1])
					b["win"] = str(d[2])
					b["pull"] = maxf(b["pull"], d[4])
					b["offer"] = str(d[5]) if Jobs.JOBS.has(d[5]) else ""
					b["say"] = str(d[6]).left(260)
	for b in track.bays:
		if b["kind"] == "shop" and b["st"] > 0 and not t["bays"].any(func(d: Array) -> bool: return int(d[0]) == b["i"]):
			b["st"] = 0
			b["say"] = ""
			b["offer"] = ""
	var mine: Array = t["keeps"].map(func(x: float) -> int: return int(x))
	if mine != keeps:
		keeps = mine
		cockpit.show_keeps(keeps)
	# Der Gast ist dem Host ein Stück voraus: Was geschieht, geschieht auch bei ihm so viel früher. Sonst käme es für sein Auto zu spät.
	var ahead: float = coop.ahead(t.get("world_t"))
	wild.now = t["wild"]
	stages.now = t["stage"]
	wear = t["wear"]
	rider.now = t["rider"] if Rider.KINDS.has(t["rider"].get("kind", "")) else {}
	for d: Array in t["perils"]:
		for f in track.perils:
			if f["i"] == int(d[0]):
				_clock(f, float(d[1]) + ahead)
				f["a"] = float(d[2])
				f["drops"] = d[3]
	jobs_done = int(t["jobs"])
	job = [] if t["job"].is_empty() or not Jobs.JOBS.has(t["job"][0]) else [str(t["job"][0]), int(t["job"][1]), int(t["job"][2]), int(t["job"][3])]
	for d: Array in t["falls"]:
		for f in track.falls:
			if f["i"] == int(d[0]):
				_clock(f, float(d[1]) + ahead)
	for d: Array in t["deer"]:
		for f in track.deer:
			if f["i"] == int(d[0]):
				_clock(f, float(d[1]) + ahead)
	var seen := {}
	for d: Array in t["items"]:
		var it := _item(d[0])
		var p := Vector3(d[2], d[3], d[4])
		var turn := Basis.from_euler(Vector3(d[5], d[6], d[7])).get_rotation_quaternion()
		if it.is_empty():
			if not coop.settled("items", true):
				continue
			it = {"id": int(d[0]), "kind": d[1], "node": _item_node(d[1])}
			it["node"].position = p
			it["node"].basis = Basis(turn)
			_items.append(it)
		it["goal"] = p
		it["turn"] = turn
		it["pouring"] = float(d[9])
		it["feed"] = float(d[9])
		if d[10] is Array and coop.settled("items", true):
			it["bay"] = int(d[10][0])
			it["spot"] = Vector3(d[10][1], d[10][2], d[10][3])
			if d[10][4]:
				it["home"] = it["spot"]
		elif coop.settled("items", true):
			it.erase("spot")
		if coop.settled("items", true):
			it["by"] = str(d[8])
			# Jemand anderes war schneller.
			if held.get("item", {}).get("id", -1) == it["id"] and d[8] != str(coop.net.myId()):
				held = {}
		seen[it["id"]] = true
	for it: Dictionary in _items.duplicate():
		if not seen.has(it["id"]):
			if held.get("item", {}).get("id", -1) == it["id"]:
				held = {}
			it["node"].queue_free()
			_items.erase(it)
	if int(t["st"]) == State.DEAD and state != State.DEAD:
		_die(t["why"])
	elif int(t["st"]) != State.DEAD and state == State.DEAD:
		cockpit.clean_glass()
		cockpit.glass.set_shader_parameter("crack", 0.0)
		ui.close()
		ui.fade(0.0)
		state = State.DRIVE
