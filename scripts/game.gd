extends Node3D
## Spielablauf: Fahrphysik, Bedienung mit der Hand, Aussteigen, Tanken, Werkstatt und Menüs.

enum State { LOBBY, SHOP, DRIVE, OUT, GARAGE, DEAD, PAUSE }

const START_S := 120.0
const MAX_STEER := 2.2
const TOP_SPEED := 30.0
const CAR_HALF := Vector2(0.84, 1.95)
const REVIVE := 5
const CAN_FUEL := 30.0
const PUMP_RATE := 11.0
const HURT_MAX := 9
const HURT_LOOSE := 4
const SLOT := Vector3(-0.41, 0.88, -0.2)
const CAN_STAND := Vector3(-0.42, 1.12, -0.98)
const SAVE_PATH := "user://einhand.cfg"
const HINTS := {"horn": "Hupen", "wheel": "Lenkrad", "brake": "Bremse", "gas": "Gas", "lever": "Ganghebel", "handbrake": "Handbremse", "mouth": "Tankklappe", "radio": "Radio", "volume": "Lautstärke", "nitro": "Nitro halten", "key": "Zündschlüssel", "glass": ""}  # Hinweise an der Hand

var state := State.LOBBY
var track: Track
var traffic: Traffic
var weather := Weather.new()
var ui := UI.new()
var sfx := Sfx.new()
var body := Node3D.new()
var outside := PlayerCar.new()
var cockpit := Cockpit.new()
var hand := Hand.new()
var cam := Camera3D.new()
var coop := Coop.new()
var run_seed := 0
var death_text := ""

var save := {"best": 0, "tickets": 10, "unlocked": []}
var options := {"gearbox": 0, "pedals": false, "code": ""}
var setup := Parts.default_setup()

var pos := Vector3.ZERO
var head := 0.0
var vel := Vector3.ZERO
var s := START_S
var lat := 6.2
var steer := 0.0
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
var garage_view := 1
var garage_pick := "stock"

var _grab_angle := 0.0
var _last_angle := 0.0
var _lever_pos := 0.0
var _yaw := 0.0
var _pitch := -0.36
var _items: Array[Dictionary] = []
var _item_timer := 7.0
var _nitro := 3.0
var _nitro_on := false
var _fall := 0.0
var _empty := 0.0
var _awarded := 0
## Fehlende Schläge je Rad. Ab 5 ist es kaputt (rot), darunter locker (gelb), 0 ist heil.
var hurt: Array[int] = [0, 0, 0, 0]
## Drückt die eigene Hand oder Taste gerade Gas oder Bremse?
var own_gas := false
var own_brake := false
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
	coop.game = self
	add_child(coop)
	Sfx.on_play = func(n: String, db: float, pitch: float) -> void:
		if n != "click":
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
	n = 0
	for type: String in Cars.TYPES:
		for v in Cars.TYPES[type]["colors"].size():
			var c := MeshInstance3D.new()
			c.mesh = Cars.traffic(type, v)
			c.position = Vector3(n * 1.5 - 14.0, 0, -9)
			stage.add_child(c)
			n += 1
	track.show_props(stage)
	Station.build(stage, track, 40, Vector3(-18, 0, -30), 0.0)
	track.obstacles.clear()
	var things: Array[Node3D] = []
	for kind: String in ["money", "weed"]:
		things.append(_item_node(kind))
	sfx.warm_up()
	_warming = true
	for icon in cockpit.wheel_icons:
		icon.visible = true
	# Jede Ansicht bei Tag und bei Nacht, denn das Licht verändert die nötigen Shader.
	for i in 14:
		state = [State.LOBBY, State.DRIVE, State.OUT][(i / 2) % 3]
		weather.hour = 10.0 if i < 7 else 22.0
		# Draußen leuchtet keine Innenlampe, das ist wieder ein eigener Shader.
		stage.visible = state != State.OUT
		stage.global_transform = cam.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, -1.0, -4))
		if i == 2:
			weather.set_weather("rain")
		elif i == 5:
			weather.set_weather("snow")
		await get_tree().process_frame
	_warming = false
	state = State.LOBBY
	weather.hour = 10.0
	weather.set_weather("clear")
	for t in things:
		t.queue_free()
	stage.queue_free()
	ui.loading(false)
	print("BEREIT")


func _make_tools() -> void:
	var k := Kit.new()
	bill_mesh(k, 1.0)
	_front = Kit.front()
	k.node(_bill, Vector3.ZERO, _front)
	add_child(_bill)
	# Geldstapel unten rechts: liegt immer vor der Kamera und nie in Gegenständen.
	_stack_mat = Kit.front(true)
	var one := Kit.new()
	bill_mesh(one, 1.0)
	var bill := one.mesh(_stack_mat)
	for i in 9:
		var m := MeshInstance3D.new()
		m.mesh = bill
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.position = Vector3(sin(i * 2.1) * 0.006, cos(i * 1.7) * 0.005, i * 0.0185)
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
	add_child(_hose)


static func bill_mesh(k: Kit, z: float) -> void:
	k.box(Vector3.ZERO, Vector3(0.17, 0.09, 0.025) * z, Color(0.16, 0.5, 0.2))
	for f: float in [-1.0, 1.0]:
		k.box(Vector3(0, 0, 0.0128 * f) * z, Vector3(0.15, 0.072, 0.002) * z, Color(0.36, 0.76, 0.36))
		for x: float in [-0.045, 0.0, 0.045]:
			k.cyl(Vector3(x, 0, 0.0142 * f) * z, 0.017 * z, 0.017 * z, 0.002 * z, 6, Color(0.2, 0.52, 0.24), Vector3(PI / 2, 0, 0))
	k.box(Vector3.ZERO, Vector3(0.016, 0.094, 0.032) * z, Color(0.92, 0.9, 0.6))


# --- Spielstand und Menüs ---

func _load() -> void:
	var c := ConfigFile.new()
	if c.load(SAVE_PATH) == OK:
		for key: String in save:
			save[key] = c.get_value("save", key, save[key])
		options["gearbox"] = c.get_value("options", "gearbox", 0)


func _store() -> void:
	var c := ConfigFile.new()
	for key: String in save:
		c.set_value("save", key, save[key])
	c.set_value("options", "gearbox", options["gearbox"])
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
	s = START_S
	lat = 6.2
	pos = track.at(s, lat)
	head = track.heading(s)
	vel = Vector3.ZERO
	steer = 0.0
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
	credit = 0.0
	station = {}
	_awarded = 0
	_nitro = 3.0
	_fall = 0.0
	_empty = 0.0
	_item_timer = 7.0
	_drop()
	_drink_t = 0.0
	_hb_pull = 1.0
	weather.hour = 10.0
	weather.set_weather("clear")
	cockpit.clean_glass()
	cockpit.glass.set_shader_parameter("crack", 0.0)
	outside.apply(setup)
	outside.show_damage(damage, hurt)
	track.update(s, true)
	ui.fade(0.0)


func _to_lobby() -> void:
	state = State.LOBBY
	_show_lobby()


func _show_lobby(message := "") -> void:
	ui.lobby(save, options, {"net": coop.net != null, "hosting": coop.hosting, "guest": coop.guest, "room": coop.room, "players": coop.players()}, message)


func _on_action(id: String, value: Variant) -> void:
	match id:
		"gearbox", "pedals":
			options[id] = value
			_store()
			_show_lobby()
		"start":
			_new_run()
			state = State.SHOP
			ui.shop(save, setup, false)
		"prebuy":
			save["tickets"] -= Parts.TICKET_PRICE
			setup[Parts.ITEMS[value]["slot"]] = value
			outside.apply(setup)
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
			ui.toast("Zündschlüssel drehen, Handbremse lösen, Gas halten", "Du hast nur eine Hand: lenken oder Pedal, nicht beides")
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
			ui.toast("Einladungslink kopiert", "", 2.0)
		"leave_room":
			coop.leave()
			_new_run()
			_to_lobby()
		"lobby":
			if coop.guest:
				coop.leave()
			elif coop.hosting:
				coop.net.send(JSON.stringify({"lobby": 1}))
			_new_run()
			_to_lobby()
		"again":
			_new_run()
			state = State.SHOP
			ui.shop(save, setup, false)
		"revive":
			if not coop.guest:
				save["tickets"] -= REVIVE
				_store()
				_revive()
		"resume":
			state = _prev_state
			ui.close()
		"select":
			garage_pick = value
			_show_garage()
		"view":
			garage_view = value
			garage_pick = ["i4", "stock", "nitro"][garage_view]
			_show_garage()
		"buy":
			act("buy", [value])
			_show_garage()
		"enter":
			_enter_car()


func _revive() -> void:
	traffic.clear()
	s = maxf(s, START_S)
	# Nicht im Abgrund oder in einem Hindernis weitermachen.
	lat = 6.2 if track.edges(track.main, track.index(s)).y >= 8.0 else 2.1
	pos = track.at(s, lat)
	head = track.heading(s)
	vel = Vector3.ZERO
	steer = 0.0
	damage = [0, 0, 0, 0]
	hurt = [0, 0, 0, 0]
	cracks = 0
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
	var preview := setup.duplicate()
	preview[Parts.ITEMS[garage_pick]["slot"]] = garage_pick
	outside.apply(preview)
	outside.set_hood(garage_view == 0)
	ui.garage(setup, save, money, garage_view, garage_pick)


func _enter_car() -> void:
	outside.apply(setup)
	outside.set_hood(false)
	ui.close()
	ui.note("")
	state = State.DRIVE
	Sfx.play("door_close")


func _die(reason: String) -> void:
	if state == State.DEAD:
		return
	state = State.DEAD
	death_text = reason
	_dead_t = 0.0
	_drop()
	cockpit.glass.set_shader_parameter("crack", 2.0)
	var won := maxi(int(dist / 1000.0) - _awarded, 0)
	_awarded += won
	save["tickets"] += won
	if not options["pedals"]:
		save["best"] = maxi(save["best"], int(dist))
	_store()
	ui.death(reason, int(dist), save["best"], won, save["tickets"], REVIVE, coop.guest)


# --- Eingabe ---

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		mouse = event.position
		if event.pressed:
			if state == State.DRIVE:
				_press()
			elif state == State.OUT:
				_press_outside()
		else:
			_drop()
	elif event.is_action_pressed("ui_cancel"):
		if state in [State.DRIVE, State.OUT]:
			_prev_state = state
			state = State.PAUSE
			_drop()
			ui.pause()
		elif state == State.PAUSE:
			_on_action("resume", null)


func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		mouse = event.position


func _ray() -> Array[Vector3]:
	var inv := body.global_transform.affine_inverse()
	return [inv * cam.project_ray_origin(mouse), inv.basis * cam.project_ray_normal(mouse)]


func _near(node: Node3D, radius: float) -> bool:
	return not cam.is_position_behind(node.global_position) and cam.unproject_position(node.global_position).distance_to(mouse) < radius


func _press() -> void:
	if money > 0 and _bill_move.is_empty() and _at_stack():
		held = {"kind": "bill"}
		Sfx.play("bill")
		return
	# Lose Dinge zuerst, sie fliegen vor allem anderen.
	for it in _items:
		if _near(it["node"], 95.0):
			_grab_item(it)
			return
	if not station.is_empty() and _looking_at_pump():
		if _near(_nozzle, 90.0):
			if credit <= 0.0 and fuel < 99.0:
				ui.toast("Erst bezahlen", "Nimm einen Schein vom Stapel unten rechts und schieb ihn in den Schlitz", 3.0)
			else:
				held = {"kind": "nozzle"}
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
		"gas", "brake", "lever", "volume", "nitro", "glass":
			grabbed = hit["id"]
		"handbrake":
			grabbed = "handbrake"
			_hb_from = Vector2(mouse.y, 1.0 if handbrake_on else 0.0)
			_hb_want = handbrake_on
		"key":
			grabbed = "key"
			_key_from = mouse.x
		"radio":
			act("radio", [0.0 if sfx.radio_on else 1.0])
		"exit_l", "exit_r":
			_try_exit(-1.0 if hit["id"] == "exit_l" else 1.0)


func _drop() -> void:
	if held.get("kind", "") == "item":
		var it: Dictionary = held["item"]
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
			Sfx.play("horn")
		elif cmd == "steer" or Coop.PREDICT.has(cmd):
			apply(cmd, args)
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
		"horn":
			_horn()
		"gear":
			gear = clampi(int(args[0]), -1, 5 if options["gearbox"] > 0 else 1)
			_lever_pos = clampf(args[1], 0.0, 1.0)
			Sfx.play("gear")
		"wipe":
			cockpit.wipe(Vector2(args[0], args[1]))
			coop.share("wipe", args)
		"money":
			var it := _item(args[0])
			if not it.is_empty() and it["kind"] == "money":
				money += 1
				Sfx.play("coin")
				it["node"].queue_free()
				_items.erase(it)
		"take":
			var it := _item(args[0])
			if not it.is_empty() and it["feed"] <= 0.0:
				it["held"] = true
				it["stand"] = false
				it["fly"] = false
				it["stay"] = false
		"release":
			var it := _item(args[0])
			if it.is_empty():
				return
			it["held"] = false
			var from: Vector3 = it["node"].position
			if it["kind"] == "can" and from.x > 0.85 and not station.is_empty():
				it["stand"] = true
			if it["kind"] != "can":
				var side := signf(from.x + 0.01)
				it.merge({"fly": true, "t": 0.0, "time": 0.6, "from": from, "via": from + Vector3(side * 0.8, 0.3, -0.2), "to": from + Vector3(side * 3.0, 0.3, 1.0)}, true)
		"feed":
			# Das Maul hält den Kanister selbst fest und trinkt ihn in einem Zug leer.
			var it := _item(args[0])
			if not it.is_empty() and it["kind"] == "can" and it["feed"] <= 0.0 and fuel < 99.0:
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
					shout("Ausgetrunken", "Häng den Zapfhahn zurück: einfach loslassen")
		"hit":
			_hit_wheel(clampi(int(args[0]), 0, 3))
		"buy":
			var item: Dictionary = Parts.ITEMS[args[0]]
			if money >= item["price"] and _in_garage():
				money -= item["price"]
				setup[item["slot"]] = args[0]
				Sfx.play("coin")


func is_out() -> bool:
	return state in [State.OUT, State.GARAGE]


func _horn() -> void:
	Sfx.play("horn")
	for c in traffic.cars:
		var d: float = c["s"] - s
		if c["dir"] == 1 and d > 0.0 and d < 45.0 and absf(c["lat"] - lat) < 2.5 and c["kind"] == "normal":
			c["goal"] = 2.1 if c["goal"] > 4.0 else 6.2


func _try_exit(side: float) -> void:
	if not handbrake_on or vel.length() > 0.6:
		_exit_flash = 2.0
		ui.toast("Zieh die Handbremse, um auszusteigen")
		return
	out_side = side
	Sfx.play("door_open")
	if _in_garage():
		state = State.GARAGE
		garage_view = 1
		garage_pick = setup["wheels"]
		_show_garage()
	else:
		state = State.OUT


func _wheel_angle() -> float:
	var c := cam.unproject_position(cockpit.wheel.global_position)
	var d := mouse - c
	return d.angle()


# --- Hauptschleife ---

func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	if _warming:
		_present(delta)
		return
	coop.process(delta)
	if coop.guest and state not in [State.LOBBY, State.SHOP]:
		_follow(delta)
	elif state != State.PAUSE or coop.hosting:
		var steps := 2 if delta > 0.02 else 1
		for i in steps:
			_simulate(delta / steps)
	_present(delta)


func _simulate(delta: float) -> void:
	var driving := state == State.DRIVE
	var running := state in [State.DRIVE, State.OUT, State.GARAGE] or (state == State.PAUSE and coop.hosting)
	gas = 0.0
	brake = 0.0
	_nitro_on = false
	if driving:
		_use_hand(delta)
		if options["pedals"]:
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
		if _fall > 1.7:
			_die("Du bist in den Canyon gefallen")
	elif running or state == State.DEAD:
		_drive(delta)
	if state != State.LOBBY and state != State.SHOP:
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
		_update_items(delta)
		_update_station(delta)
		_update_glass(delta)
		dist = maxf(dist, s - START_S)
		if fuel <= 0.0 and vel.length() < 0.6:
			_empty += delta
			if _empty > 7.0:
				_die("Dein Tank ist leer")
		else:
			_empty = 0.0


func _part(slot: String, key: String) -> float:
	return Parts.ITEMS[setup[slot]].get(key, 1.0)


func _drive(delta: float) -> void:
	var f := Track.dir(head)
	var r := Track.side(head)
	vel.y = 0.0
	var vf := vel.dot(f)
	var vr := vel.dot(r)
	_find_surface()
	var grip: float = Parts.GRIP[surface][setup["wheels"]]
	var broken := 0.0
	var pull := 0.0
	for i in 4:
		var bad := clampf(hurt[i] / float(HURT_MAX), 0.0, 1.0)
		broken += bad
		pull += 0.05 * pow(bad, 1.7) * (-1.0 if i % 2 == 0 else 1.0)
	var top := TOP_SPEED * _part("engine", "top") * _part("wheels", "top") * (1.0 - broken * 0.18)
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
	if _nitro_on:
		accel += 11.0
		top *= 1.35
	accel = clampf(accel, -9.0 * grip, 9.0 * grip + (9.0 if _nitro_on else 0.0))
	rpm = lerpf(rpm, clampf(0.12 + ratio * 0.75 + gas * 0.12, 0.0, 1.1) if runs else 0.0, 1.0 - exp(-9.0 * delta))
	vf += accel * delta
	vf -= 9.8 * 0.55 * track.slope(s) * cos(head - track.heading(s)) * delta * (0.0 if handbrake_on and absf(vf) < 0.3 else 1.0)
	var slow := 0.14 + absf(vf) * 0.012 + broken * 0.25
	slow += brake * 10.5 * minf(grip, 1.0) + (7.0 * minf(grip, 1.0) if handbrake_on else 0.0)
	if surface == "drift" and setup["plow"] == "":
		slow += 5.0 if absf(vf) > 5.0 else 0.5
	elif surface == "mud" and setup["wheels"] != "offroad":
		slow += 2.2 if absf(vf) > 6.0 else 0.0
	vf = move_toward(vf, 0.0, slow * delta)
	fuel = maxf(fuel - (absf(vf) * 0.018 + gas * 0.07 + 0.006) * _part("engine", "fuel") * _part("wheels", "fuel") * delta, 0.0)

	if grabbed != "wheel" and not coop.grabbing("wheel"):
		steer = lerpf(steer, 0.0, 1.0 - exp(-clampf(absf(vf) * 0.09, 0.0, 1.6) * delta))
	var angle := (steer / MAX_STEER) * 0.52 * lerpf(1.0, 0.33, clampf(absf(vf) / 28.0, 0.0, 1.0)) + pull * clampf(absf(vf) / 12.0, 0.0, 1.0) * 0.35
	var turn := vf * tan(angle) / 2.5
	var max_turn := grip * 9.0 / maxf(absf(vf), 1.0)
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
	turn = clampf(turn, -max_turn, max_turn)
	vel = f * vf + r * vr
	head -= turn * delta
	f = Track.dir(head)
	r = Track.side(head)
	vf = vel.dot(f)
	vr = move_toward(vel.dot(r), 0.0, grip * 12.0 * delta)
	vel = f * vf + r * vr
	pos += vel * delta
	outside.roll(vf * delta / 0.33)

	var p := track.project(pos, s)
	s = p.x
	lat = p.y
	pos.y = track.at(s, 0.0).y
	_rails(delta)
	if s < 24.0:
		vel = Vector3.ZERO
		pos += Track.dir(track.heading(s)) * 0.1


func _find_surface() -> void:
	surface = {"clear": "dry", "fog": "dry", "rain": "wet", "snow": "snow"}[weather.kind]
	for h in track.hazards:
		if absf(h["s"] - s) < h["len"] * 0.5 + 1.0 and absf(h["lat"] - lat) < h["wid"] + 0.3:
			surface = h["kind"]
			if coop.guest:
				continue
			var v := vel.length()
			if not h["used"] and v > 5.0 and state == State.DRIVE:
				h["used"] = true
				if surface == "mud":
					cockpit.totals.y += 0.95
					Sfx.play("splash", 2.0)
				elif surface == "drift":
					cockpit.totals.x += 0.55
					Sfx.play("splash", 0.0, 1.5)
				elif surface == "gravel":
					Sfx.play("slide")
					if v > 14.0 and setup["wheels"] != "offroad" and randf() < 0.3:
						_hurt_wheel(1)
			if surface == "gravel":
				_shake = maxf(_shake, v * 0.012)


func _rails(_delta: float) -> void:
	var i := track.index(s)
	var e := track.edges(track.main, i)
	var inner: float = track.main.inner[i]
	for sgn: float in [-1.0, 1.0]:
		if signf(inner) == sgn and absf(inner) < Track.EDGE + 0.5:
			continue
		var limit := absf(e.x if sgn < 0.0 else e.y) - 0.95
		var over := lat * sgn - limit
		if over <= 0.0:
			continue
		if sgn > 0.0 and track.main.gap[i]:
			if over > 1.5 and not coop.guest:
				_fall = 0.01
				vel.y = 0.0
				_drop()
			continue
		var h := track.heading(s)
		var out := Track.side(h) * sgn
		var hit := vel.dot(out)
		pos -= out * over
		lat = limit * sgn
		if hit > 0.0:
			vel -= out * hit * 1.25
			vel *= 0.985
			if vel.length() > 4.0 and _scrape_t <= 0.0 and not coop.guest:
				_scrape_t = 1.3
				Sfx.play("scrape", 0.0, randf_range(0.9, 1.1))
			# Das Auto an der Leitplanke entlang ausrichten.
			var forward := 1.0 if vel.dot(Track.dir(h)) >= 0.0 else -1.0
			if vel.length() > 2.0 and gear > 0 and forward > 0.0:
				head = lerp_angle(head, h, clampf(hit * 0.06, 0.02, 0.5))
			if not coop.guest:
				_crash(hit * 1.35, "die Leitplanke")


func _collide() -> void:
	var here := Vector2(pos.x, pos.z)
	for o in track.obstacles:
		var push := Traffic.overlap(here, head, CAR_HALF, Vector2(o["pos"].x, o["pos"].z), o["head"], o["half"])
		if push != Vector2.ZERO:
			_bounce(push, Vector3.ZERO, o["name"])
	for c in traffic.cars:
		if absf(c["s"] - s) > 12.0:
			continue
		var push := Traffic.overlap(here, head, CAR_HALF, Vector2(c["pos"].x, c["pos"].z), c["head"], c["half"])
		if push == Vector2.ZERO:
			continue
		var cv: Vector3 = Track.dir(track.heading(c["s"], c["alt"])) * c["v"] * c["dir"]
		if c["ghost"] > 0.0:
			continue
		if c["stun"] <= 0.0:
			c["push"] = randf_range(-0.7, 0.7)
			c["stun"] = 4.0
		if is_out() or coop.anyone_out():
			_die("Dein Auto wurde gerammt")
			return
		_bounce(push, cv, Cars.TYPES[c["type"]]["name"])
		c["v"] *= 0.4
		c["s"] -= push.dot(Vector2(sin(track.heading(s)), cos(track.heading(s)))) * -0.4


func _bounce(push: Vector2, other: Vector3, what: String) -> void:
	var n := Vector3(push.x, 0, push.y)
	pos += n
	n = n.normalized()
	var hit := -(vel - other).dot(n)
	if hit > 0.0:
		vel += n * hit * 1.15
		_crash(hit, what)


func _crash(hit: float, what: String) -> void:
	if hit < 1.5 or state not in [State.DRIVE, State.PAUSE]:
		return
	_shake = maxf(_shake, minf(hit * 0.05, 1.0))
	if hit < 6.5:
		Sfx.play("tap" if hit < 3.0 else "bump", minf(hit, 6.0) - 6.0, randf_range(0.93, 1.07))
		return
	Sfx.play("crash")
	_drop()
	var broken := damage.count(2)
	if hit > 18.0 or (broken >= 2 and hit > 8.0):
		_die("Du bist mit %d km/h in %s gefahren" % [int(hit * 3.6), what])
		return
	cracks = 1
	cockpit.glass.set_shader_parameter("crack", 1.0)
	_hurt_wheel(2 if hit > 9.0 else 1)
	if hit > 12.0:
		_hurt_wheel(2)
	shout("Dein Auto ist beschädigt!", "Halt an, zieh die Handbremse und steig aus, um die Räder zu reparieren")


func _hurt_wheel(level: int) -> void:
	var ok: Array[int] = []
	for i in 4:
		if damage[i] < level:
			ok.append(i)
	if ok.is_empty():
		return
	# Vorderräder trifft es zuerst.
	var i: int = ok[0] if randf() < 0.6 else ok[randi() % ok.size()]
	damage[i] = level
	hurt[i] = HURT_MAX if level == 2 else HURT_LOOSE
	outside.show_damage(damage, hurt)


# --- Was die Hand gerade tut ---

func _use_hand(delta: float) -> void:
	_mouth_open = false
	match grabbed:
		"wheel":
			var a := _wheel_angle()
			var c := cam.unproject_position(cockpit.wheel.global_position)
			if mouse.distance_to(c) > 22.0:
				act("steer", [wrapf(a - _last_angle, -PI, PI)])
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
				ui.toast("Erst bezahlen", "Schieb einen Geldschein in den Schlitz der Zapfsäule", 1.5)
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
	_stack_mat.albedo_color = Color(0.72, 0.74, 0.72).lerp(Color.WHITE, o if left > 0 else 0.0)
	_stack_mat.albedo_color.a = strong
	_bill.visible = held.get("kind", "") == "bill" or not _bill_move.is_empty()
	if _bill_move.is_empty():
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
			ui.toast("Bezahlt: 60%", "Jetzt den Zapfhahn nehmen und ins Maul halten, bis es ausgetrunken hat", 5.0)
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
		if want != gear and absf(vel.dot(Track.dir(head))) > 2.5:
			ui.toast("Erst anhalten, dann den Gang wechseln", "", 2.0)
			return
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
		if want == -1 and vel.length() > 2.5:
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
		_item_timer = randf_range(7, 13)
		var roll := randf()
		if roll < 0.13 and track.biome_at(s) in [Track.Biome.DESERT, Track.Biome.CANYON]:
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
		if it["stand"]:
			if station.is_empty():
				n.queue_free()
				_items.erase(it)
			else:
				var tf := body.global_transform.affine_inverse() * _pump_frame()
				n.position = tf * CAN_STAND
				n.basis = tf.basis.orthonormalized() * Basis(Vector3.UP, PI / 2)
			continue
		if it["held"]:
			for m: Dictionary in coop.mates.values():
				if m["item"] == it["id"]:
					n.position = m["pos"] + Vector3(0, 0, -0.05)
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
		elif it["kind"] == "can":
			n.position = n.position.lerp(Cockpit.SEAT, 1.0 - exp(-8.0 * delta))
			n.rotation = Vector3(0, 0.3, 0)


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
			bill_mesh(k, 1.25)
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
	k.node(node)
	cockpit.add_child(node)
	return node


func spawn_item(kind: String) -> void:
	var node := _item_node(kind)
	var side := -1.0 if randf() < 0.5 else 1.0
	_item_ids += 1
	var it := {"id": _item_ids, "kind": kind, "node": node, "t": 0.0, "fly": true, "held": false, "stay": kind != "money", "feed": 0.0, "stand": false, "time": 4.2,
		"from": Vector3(side * 1.7, 1.45, -1.3), "via": Vector3(side * 0.1, 1.05, -0.35), "to": Vector3(-side * 1.7, 1.35, 0.0)}
	if kind == "can":
		it["fly"] = false
		it["from"] = Cockpit.SEAT
	elif kind == "weed":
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


func _in_garage() -> bool:
	for st in track.stations:
		if absf(st["i"] * Track.STEP - s) < 60.0:
			var g := Transform3D(Basis(Vector3.UP, track.main.head[st["i"]]), track.main.pos[st["i"]]) * Station.GARAGE
			var d := Basis(Vector3.UP, track.main.head[st["i"]]).inverse() * (pos - g)
			return absf(d.x) < 4.6 and absf(d.z) < 4.5
	return false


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


func _update_station(_delta: float) -> void:
	var before := station.is_empty()
	_find_station()
	if before and not station.is_empty() and vel.length() < 4.0:
		ui.toast("Tankstelle", "Halt an und schau nach rechts. Nimm unten rechts einen Schein und schieb ihn in den Schlitz" if money > 0 else "Du hast kein Geld. Fang Scheine, die durchs Fenster fliegen", 6.0)
	if station.is_empty():
		credit = 0.0
	elif not station.get("can", false) and vel.length() < 1.0 and not _items.any(func(i: Dictionary) -> bool: return i["kind"] == "can"):
		# An jeder Zapfsäule steht ein voller Reservekanister.
		station["can"] = true
		spawn_item("can")
		_items[-1]["stand"] = true
	if _in_garage() and vel.length() < 1.0 and handbrake_on:
		ui.toast("Werkstatt", "Steig links oder rechts aus, um die Umbauten zu sehen", 0.5)


func _update_glass(delta: float) -> void:
	var moving := 0.4 + clampf(vel.length() / 20.0, 0.0, 1.0)
	if weather.kind == "snow":
		cockpit.totals.x += delta / 38.0 * moving
	elif weather.kind == "rain":
		cockpit.totals.z += delta / 14.0 * moving


# --- Darstellung ---

func _present(delta: float) -> void:
	var inside := state in [State.DRIVE, State.DEAD, State.SHOP] or (state == State.PAUSE and _prev_state == State.DRIVE)
	outside.visible = not inside
	track.hide_rail(s, out_side if state == State.OUT else 0.0)
	cockpit.visible = inside or (_warming and state != State.OUT)
	var tilt := atan(track.slope(s) * cos(head - track.heading(s)))
	if _fall > 0.0:
		tilt = -minf(_fall * 0.5, 0.8)
	body.position = pos
	body.rotation = Vector3(tilt, head, 0)
	if coop.guest:
		weather.hour = fposmod(weather.hour, 24.0)
	if (state != State.PAUSE or coop.hosting or coop.guest) and weather.update(delta, track.biome_at(s), pos, vel, setup["lamps"] != "", coop.guest):
		if state in [State.DRIVE, State.OUT]:
			ui.toast(Weather.TEXTS[weather.kind][0], Weather.TEXTS[weather.kind][1])
	if weather.kind in ["rain", "snow"]:
		var roofs: Array[Transform3D] = [body.global_transform * Transform3D(Basis.from_scale(Vector3(0.82, 0.66, 1.45)), Vector3(0, 0.95, 0.35))]
		for st in track.stations:
			if absf(st["i"] * Track.STEP - s) < 90.0:
				var at := Transform3D(Basis(Vector3.UP, track.main.head[st["i"]]), track.main.pos[st["i"]])
				for roof: Array in Station.ROOFS:
					roofs.append(at * Transform3D(Basis.from_scale(roof[1]), roof[0]))
				break
		weather.shelter(roofs)
	var dark := 1.0 - weather.daylight
	var strong: bool = setup["lamps"] != ""
	_head_lamp.light_energy = clampf(dark * 1.4 - 0.1, 0.0, 1.0) * (30.0 if strong else 18.0)
	_head_lamp.spot_range = 110.0 if strong else 72.0
	_head_lamp.visible = _head_lamp.light_energy > 0.0
	_cabin_lamp.light_energy = lerpf(1.1, 1.25, dark)
	_cabin_lamp.light_color = Color(0.82, 0.88, 1.0).lerp(Color(1, 0.86, 0.66), dark)
	_exit_flash = maxf(_exit_flash - delta, 0.0)
	_shake = maxf(_shake - delta * 1.6, 0.0)
	_camera(delta, inside)
	_mirror_view(inside)
	_tools()
	_hand_and_cursor(inside)
	_money_view(delta)
	_pour = maxf(_pour - delta, 0.0)
	sfx.ambience(delta, state in [State.DRIVE, State.OUT, State.GARAGE], inside, engine_on and _crank <= 0.0 and fuel > 0.0,
		{"speed": vel.length(), "gas": gas, "rpm": rpm, "stones": surface == "gravel", "rain": weather.kind == "rain", "night": weather.daylight < 0.25, "pour": _pour > 0.0 or (drinking() and held.get("kind", "") == "nozzle")})
	var nitro_text := ""
	if setup["nitro"] != "":
		nitro_text = "%d s" % ceili(-_nitro) if _nitro < 0.0 else "%d%%" % int(_nitro / 3.0 * 100.0)
	cockpit.update(delta, {"steer": steer, "lever": _lever_pos, "handbrake": handbrake_on, "pull": _hb_pull, "key": _key_turn, "engine": engine_on, "drink": drinking(), "flow": _pour, "gas": gas, "brake": brake, "mouth": _mouth_open,
		"kmh": vel.length() * 3.6, "fuel": fuel, "gear": _gear_text(), "has_nitro": setup["nitro"] != "", "nitro_text": nitro_text,
		"radio": sfx.station_name.left(18) if sfx.radio_on else "AUS", "volume": sfx.radio_volume, "damage": damage,
		"exit_hint": 1.0 if _exit_flash > 0.0 else 0.35, "wipers": setup["wipers"] != "", "light": lerpf(0.3, 1.0, weather.daylight)})
	ui.hud(state in [State.DRIVE, State.OUT, State.GARAGE, State.PAUSE], dist, money, handbrake_on, state == State.GARAGE)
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
	var view := get_viewport().get_visible_rect().size
	var n := (mouse / view * 2.0 - Vector2.ONE).clampf(-1.0, 1.0)
	var jolt := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _shake * 0.05
	if state == State.LOBBY:
		var t := Time.get_ticks_msec() * 0.00012
		var target := pos + Vector3(0, 0.8, 0)
		cam.look_at_from_position(target + Vector3(sin(t) * 6.5, 1.6, cos(t) * 6.5), target)
	elif inside:
		var yaw := 0.0
		var pitch := -0.36
		if state == State.DRIVE and grabbed not in ["wheel", "gas", "brake", "lever", "nitro", "glass", "handbrake", "key"] and not _holding("money"):
			var edge := smoothstep(0.6, 0.97, absf(n.x))
			var far := 0.8
			# An der Zapfsäule bleibt der Blick dort, bis die Hand ganz nach links geht.
			if station.is_empty() or vel.length() > 1.0 or n.x < -0.85:
				_pump_view = false
			elif n.x > 0.8:
				_pump_view = true
			if _pump_view:
				edge = 1.0
				n.x = 1.0
			if not station.is_empty() and n.x > 0.0:
				var d := body.global_transform.affine_inverse() * _pump_frame().origin - Cockpit.EYE
				far = clampf(atan2(d.x, -d.z), 0.8, 2.1)
				pitch = lerpf(pitch, -0.16, edge)
			yaw = -signf(n.x) * edge * far
			pitch -= smoothstep(0.75, 1.0, n.y) * 0.2
		if grabbed == "handbrake":
			pitch = -0.56
		_yaw = lerpf(_yaw, yaw, 1.0 - exp(-7.0 * delta))
		_pitch = lerpf(_pitch, pitch, 1.0 - exp(-7.0 * delta))
		var bob := Vector3(0, sin(Time.get_ticks_msec() * 0.02) * 0.0012 * minf(vel.length() / 10.0, 1.0), 0)
		cam.global_transform = body.global_transform * Transform3D(Basis.from_euler(Vector3(_pitch, _yaw, 0)), Cockpit.EYE + jolt + bob)
	elif state == State.GARAGE:
		var spots := [[Vector3(-2.2, 2.5, -3.7), Vector3(0.3, 0.75, -0.7)], [Vector3(-4.4, 1.35, -0.3), Vector3(0, 0.95, 0.1)], [Vector3(-2.7, 1.8, 3.9), Vector3(0.1, 0.8, 0.7)]]
		_glide(delta, spots[garage_view][0], spots[garage_view][1])
	else:
		_glide(delta, Vector3(out_side * 3.1, 1.1, n.x * 1.0 * -out_side), Vector3(0, 0.75, n.x * 1.6 * -out_side))


func _holding(kind: String) -> bool:
	return held.get("kind", "") == "item" and held["item"]["kind"] == kind


func _glide(delta: float, from: Vector3, to: Vector3) -> void:
	var goal := Transform3D(Basis.IDENTITY, body.to_global(from)).looking_at(body.to_global(to))
	cam.global_transform = cam.global_transform.interpolate_with(goal, 1.0 - exp(-8.0 * delta))


func _tools() -> void:
	var show := state == State.DRIVE and not station.is_empty()
	_nozzle.visible = show
	_hose.visible = show
	if not show:
		return
	var frame := _pump_frame()
	if held.get("kind", "") != "nozzle":
		_nozzle.global_transform = frame * Transform3D(Basis(Vector3.UP, PI / 2).scaled(Vector3.ONE * 2.4), Vector3(-0.46, 1.36, 0.4))
	var a := frame * Vector3(-0.36, 0.45, 0.45)
	var b := _nozzle.global_position - _nozzle.global_basis.y.normalized() * 0.1
	var d := b - a
	if d.length() > 0.05:
		var up := d.normalized()
		var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
		_hose.global_transform = Transform3D(Basis(side, d, side.cross(up)), a)


func _hand_and_cursor(inside: bool) -> void:
	var menu := state in [State.LOBBY, State.SHOP, State.GARAGE, State.DEAD, State.PAUSE]
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if menu else Input.MOUSE_MODE_HIDDEN
	hand.visible = not menu
	if menu:
		ui.cursor(mouse, "", false)
		return
	var r := _ray()
	var hint := ""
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
		if not station.is_empty() and _looking_at_pump() and id in ["", "glass", "exit_r"]:
			hint = "Zapfhahn" if _near(_nozzle, 90.0) else ""
			target = r[0] + r[1] * 0.7
		for it in _items:
			if _near(it["node"], 95.0):
				hint = {"money": "Greifen und auf den Stapel unten rechts ziehen", "can": "Kanister ins Maul ziehen", "weed": "Hinauswerfen"}[it["kind"]]
				target = it["node"].position - r[1] * 0.08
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
		if not held.is_empty():
			hand.target_curl = 0.65
			target = r[0] + r[1] * 0.75
			var zone: bool = _over_mouth(r) and (held["kind"] == "nozzle" or _holding("can"))
			if _holding("money"):
				hint = "Auf den Stapel unten rechts ziehen"
			if zone:
				hint = "Festhalten" if drinking() else ""
				target = Cockpit.MOUTH + Vector3(0.0, -0.1, 0.24)
				basis = Basis(Vector3.RIGHT, -0.5)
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
						# Die Tülle steckt im Maul.
						var shake := sin(Time.get_ticks_msec() * 0.011) * 0.006 if drinking() else 0.0
						_nozzle.global_transform = body.global_transform * Transform3D(Basis(Vector3.RIGHT, -0.12), Cockpit.MOUTH + Vector3(0, -0.055 + shake, 0.17))
				"item":
					held["item"]["node"].global_transform = tool_tf
	else:
		var hit := _pick_outside(r)
		hint = hit["hint"]
		target = hit["pos"] - r[1] * 0.1
		var over_wheel := body.to_global(PlayerCar.WHEEL_POS[maxi(hit["wheel"], 0)] + Vector3(out_side * 0.2, 0.52, 0))
		ui.note(hit["count"], cam.unproject_position(over_wheel) if hit["count"] != "" else Vector2.ZERO)
		hand.target_curl = 1.0 if hit["wheel"] >= 0 and damage[hit["wheel"]] > 0 else 0.12
	var follow := 1.0 - exp(-28.0 * get_process_delta_time())
	hand.position = hand.position.lerp(target, follow if hand.position.distance_to(target) < 3.0 else 1.0)
	hand.basis = hand.basis.orthonormalized().slerp(basis.orthonormalized(), follow)
	hand.scale = Vector3.ONE * (1.55 if inside else 2.3)
	ui.cursor(mouse, hint, true)


# --- Draußen ---

func _pick_outside(r: Array[Vector3]) -> Dictionary:
	var out := {"wheel": -1, "door": false, "hint": "", "pos": r[0] + r[1] * 2.4, "count": ""}
	for i in 4:
		var w := PlayerCar.WHEEL_POS[i]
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
	var door: Variant = AABB(Vector3(-0.85, 0.4, -0.8), Vector3(1.7, 1.1, 1.4)).intersects_ray(r[0], r[1])
	if door != null:
		out["door"] = true
		out["pos"] = door
		out["hint"] = "Einsteigen"
	else:
		var side: Variant = AABB(Vector3(-0.85, 0.3, -1.95), Vector3(1.7, 0.7, 3.9)).intersects_ray(r[0], r[1])
		if side != null:
			out["pos"] = side
	return out


func _press_outside() -> void:
	var hit := _pick_outside(_ray())
	if hit["door"]:
		_enter_car()
		return
	var i: int = hit["wheel"]
	if i < 0 or damage[i] == 0:
		return
	hand.punch = 1.0
	_shake = 0.2
	act("hit", [float(i)])


func _hit_wheel(i: int) -> void:
	if damage[i] == 0:
		return
	Sfx.play("thud", 2.0, randf_range(0.85, 1.2))
	hurt[i] = maxi(hurt[i] - 1, 0)
	damage[i] = 2 if hurt[i] > HURT_LOOSE else (1 if hurt[i] > 0 else 0)
	outside.show_damage(damage, hurt)
	if hurt[i] > 0:
		return
	Sfx.play("coin")
	if damage.max() == 0:
		shout("Alle Räder repariert", "Steig wieder ein und fahr weiter")


func shout(title: String, text := "") -> void:
	ui.toast(title, text)
	coop.share("toast", [title, text])


# --- Gemeinsam fahren ---

func on_room_ready() -> void:
	_show_lobby()


func on_room_closed(text: String) -> void:
	_new_run()
	state = State.LOBBY
	_show_lobby(text)


func on_mates_changed() -> void:
	if state == State.LOBBY:
		_show_lobby()
	elif state != State.SHOP:
		ui.toast("%d Hände im Auto" % coop.players(), "", 3.0)


func follow_lobby() -> void:
	_new_run()
	_to_lobby()


## Gast: gleiche Strecke wie der Host aufbauen und einsteigen.
func follow_start(new_seed: int, swaps: Array, at_s: float) -> void:
	_new_run(new_seed)
	for i in _items:
		i["node"].queue_free()
	_items.clear()
	track.replay(at_s, swaps)
	s = at_s
	pos = track.at(s, lat)
	track.update(s, true)
	ui.close()
	state = State.DRIVE
	_past.clear()
	_moved = [0.0, 0.0, 0.0, 0.0, 0.0]
	_error = [0.0, 0.0, 0.0, 0.0, 0.0]
	ui.toast("Du fährst mit", "Ihr teilt euch ein Auto. Sprecht ab, wer lenkt und wer Gas gibt")


## Gast: Das Auto fährt hier mit den eigenen Eingaben sofort mit, statt auf den Host zu warten.
## Trifft dessen Stand ein, wird er mit dem eigenen Stand von genau damals verglichen und der Unterschied weich ausgeglichen.
func _follow(delta: float) -> void:
	gas = 0.0
	brake = 0.0
	if state == State.DRIVE:
		_use_hand(delta)
		if options["pedals"]:
			gas = maxf(gas, 1.0 if Input.is_physical_key_pressed(KEY_W) else 0.0)
			brake = maxf(brake, 1.0 if Input.is_physical_key_pressed(KEY_S) else 0.0)
	own_gas = gas > 0.0
	own_brake = brake > 0.0
	if not coop.synced:
		return
	var t := coop.target
	if coop.fresh_world:
		_read_world(t)
	if coop.fresh_car:
		_read_car(t)
	if t["hg"] or coop.grabbing("gas"):
		gas = 1.0
	if t["hbr"] or coop.grabbing("brake"):
		brake = 1.0
	if track.replay(t["s"], t["swaps"]):
		# Der andere Ast der Gabelung ist jetzt die Hauptstraße, alte Vergleichswerte gelten nicht mehr.
		var p := track.project(pos, s)
		s = p.x
		lat = p.y
		_past.clear()
		_error = [0.0, 0.0, 0.0, 0.0, 0.0]
	if t["fall"]:
		var k := 1.0 - exp(-12.0 * delta)
		s = lerpf(s, t["s"], k)
		lat = lerpf(lat, t["lat"], k)
		head = lerp_angle(head, track.heading(s) + t["rh"], k)
		vel = Track.dir(head) * float(t["v"])
		_past.clear()
	else:
		var steps := 2 if delta > 0.02 else 1
		for i in steps:
			_drive(delta / steps)
		if coop.fresh_car and int(t["at"]) > 0 and int(t["sw"]) == track.swaps.size():
			_compare(t)
		var k := 1.0 - exp(-9.0 * delta)
		var step := []
		for i in 5:
			var d: float = _error[i] * k
			step.append(d)
			_error[i] -= d
			_moved[i] += d
		s += step[0]
		lat += step[1]
		head += track.heading(s) - track.heading(s - step[0]) + step[2]
		vel += Track.dir(head) * step[3]
		steer = clampf(steer + step[4], -MAX_STEER, MAX_STEER)
		_past.append([Time.get_ticks_msec(), _state_now()])
		if _past.size() > 200:
			_past.pop_front()
	pos = track.at(s, lat) + Vector3.UP * t["fy"]
	if Vector2(pos.x, pos.z).length() > 2500.0:
		var off := -pos
		track.shift(off)
		pos += off
	track.update(s)
	traffic.follow(t["cars"], delta, coop.fresh_world, coop.lead)
	coop.fresh_car = false
	coop.fresh_world = false
	_find_station()
	var k2 := 1.0 - exp(-14.0 * delta)
	for it in _items:
		if held.get("item", {}).get("id", -1) != it["id"]:
			if it.get("pouring", 0.0) > 0.0:
				_pose_pour(it["node"], 1.0, it["pouring"], delta)
				_pour = 0.12 if it["pouring"] < CAN_FUEL - 0.5 else 0.0
				continue
			it["node"].position = it["node"].position.lerp(it["goal"], k2)
			it["node"].rotation += Vector3(1.3, 2.1, 0.8) * delta * (1.0 if it["kind"] == "money" else 0.0)


## Eigener Verlauf als [Zeit, Werte ohne Korrekturen], Summe der Korrekturen, noch offener Unterschied.
## Werte: Strecke, Seite, Winkel zur Straße, Tempo, Lenkung.
var _past: Array = []
var _moved: Array = [0.0, 0.0, 0.0, 0.0, 0.0]
var _error: Array = [0.0, 0.0, 0.0, 0.0, 0.0]


func _state_now() -> Array:
	var now := [s, lat, wrapf(head - track.heading(s), -PI, PI), vel.dot(Track.dir(head)), steer]
	for i in 5:
		now[i] -= _moved[i]
	return now


func _compare(t: Dictionary) -> void:
	var at: int = t["at"]
	var i := _past.size() - 1
	while i > 0 and _past[i][0] > at:
		i -= 1
	var host := [t["s"], t["lat"], t["rh"], t["v"], t["steer"]]
	if i < 0 or absf(t["s"] - s) > 25.0:
		s = t["s"]
		lat = t["lat"]
		head = track.heading(s) + t["rh"]
		vel = Track.dir(head) * float(t["v"])
		steer = t["steer"]
		_past.clear()
		_error = [0.0, 0.0, 0.0, 0.0, 0.0]
		return
	var a: Array = _past[i]
	var b: Array = _past[mini(i + 1, _past.size() - 1)]
	var f := clampf(float(at - a[0]) / maxf(b[0] - a[0], 1.0), 0.0, 1.0)
	for n in 5:
		_error[n] = host[n] - (lerpf(a[1][n], b[1][n], f) + _moved[n])
	_error[2] = wrapf(_error[2], -PI, PI)


func _read_car(t: Dictionary) -> void:
	coop.show_hands(str(coop.net.myId()))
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
	_nitro_on = t["non"]


func _read_world(t: Dictionary) -> void:
	options["gearbox"] = int(t["gb"])
	if coop.settled("money", true):
		money = int(t["money"])
	dist = t["dist"]
	if coop.settled("radio", true):
		sfx.follow_radio(t["radio"][0], int(t["radio"][1]), t["radio"][2])
	weather.hour = t["hour"]
	if weather.kind != t["w"]:
		weather.set_weather(t["w"])
		ui.toast(Weather.TEXTS[weather.kind][0], Weather.TEXTS[weather.kind][1])
	cockpit.totals = Vector3(t["tot"][0], t["tot"][1], t["tot"][2])
	var left: Array[int] = []
	for d: float in t["hurt"]:
		left.append(int(d))
	if left != hurt and coop.settled("hurt", true):
		hurt = left
		for i in 4:
			damage[i] = 2 if hurt[i] > HURT_LOOSE else (1 if hurt[i] > 0 else 0)
		outside.show_damage(damage, hurt)
	if int(t["crack"]) != cracks:
		cracks = int(t["crack"])
		cockpit.glass.set_shader_parameter("crack", float(cracks))
	if setup != t["setup"]:
		setup = t["setup"]
		outside.apply(setup)
		if state == State.GARAGE:
			_show_garage()
	var seen := {}
	for d: Array in t["items"]:
		var it := _item(d[0])
		var p := Vector3(d[2], d[3], d[4])
		if it.is_empty():
			if not coop.settled("items", true):
				continue
			it = {"id": int(d[0]), "kind": d[1], "node": _item_node(d[1]), "goal": p}
			it["node"].position = p
			_items.append(it)
		it["goal"] = p
		it["pouring"] = float(d[6])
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
