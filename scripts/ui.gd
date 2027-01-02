class_name UI
extends CanvasLayer
## Anzeigen und Menüs. Meldet Knopfdrücke über das Signal action.

signal action(id: String, value: Variant)

static var _font: FontVariation

var dot := Panel.new()
var _hint := Label.new()
var _dist := Label.new()
var _money := Label.new()
var _toast := VBoxContainer.new()
var _toast_box: PanelContainer
var _toast_time := 0.0
## Im Pausemenü wählbar: gar keine Meldungen, nur Warnungen und Ergebnisse oder auch alle Anleitungen.
enum Hints { NONE, FEWER, ALL }
var hints := Hints.ALL as int
var _brake := Label.new()
var _screen: Control
var _black := ColorRect.new()
var _icons := {}
var _center_note := Label.new()
var _loading: ColorRect
var _near := Label.new()
var _near_t := 9.0
var _white := ColorRect.new()


static func font() -> FontVariation:
	if _font == null:
		_font = FontVariation.new()
		_font.base_font = load("res://fonts/Montserrat.ttf")
		_font.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 850}
	return _font


var _toast_text: Label
## Gestenrad an der mittleren Maustaste
var wheel := EmoteWheel.new()


func _ready() -> void:
	var frame := ColorRect.new()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/vignette.gdshader")
	frame.material = mat
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)
	_black.color = Color(0, 0, 0, 0)
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_black)
	_white.color = Color(1, 0.97, 0.92, 0)
	_white.set_anchors_preset(Control.PRESET_FULL_RECT)
	_white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_white)
	_setup_label(_near, 30, Control.PRESET_CENTER_TOP, Vector2(-300, 176), Vector2(600, 44))
	_near.add_theme_color_override("font_color", Color(1, 0.80, 0.42))
	_near.modulate.a = 0.0
	_setup_label(_dist, 40, Control.PRESET_CENTER_TOP, Vector2(-200, 14), Vector2(400, 50))
	_setup_label(_money, 32, Control.PRESET_TOP_RIGHT, Vector2(-190, 14), Vector2(170, 46))
	_money.add_theme_color_override("font_color", Color(0.80, 0.84, 0.62))
	_setup_label(_brake, 24, Control.PRESET_BOTTOM_LEFT, Vector2(24, -60), Vector2(400, 40))
	_brake.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_setup_label(_center_note, 60, Control.PRESET_CENTER, Vector2(-100, -190), Vector2(200, 80))
	_center_note.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_center_note.custom_minimum_size = Vector2(86, 0)
	_center_note.add_theme_stylebox_override("normal", box(Color(0.08, 0.09, 0.11, 0.7), 8))
	_center_note.visible = false
	add_child(wheel)
	_toast_box = PanelContainer.new()
	_toast_box.add_theme_stylebox_override("panel", box(Color(0.1, 0.11, 0.14, 0.62), 10))
	_toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_box.add_child(_toast)
	_toast_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var row := VBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_TOP_WIDE)
	row.offset_top = 74
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_toast_box)
	add_child(row)
	for size: int in [24, 17]:
		var l := label("", size)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_toast.add_child(l)
	_toast_text = _toast.get_child(1)
	_toast_box.visible = false
	_hint.add_theme_font_override("font", font())
	_hint.add_theme_font_size_override("font_size", 19)
	_hint.add_theme_stylebox_override("normal", box(Color(0.1, 0.11, 0.14, 0.6), 5))
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hint)
	var s := box(Color.WHITE, 0)
	s.set_corner_radius_all(6)
	dot.add_theme_stylebox_override("panel", s)
	dot.size = Vector2(10, 10)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dot)


func _setup_label(l: Label, size: int, preset: int, offset: Vector2, dims: Vector2) -> void:
	l.add_theme_font_override("font", font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(1, 0.97, 0.88))
	l.add_theme_constant_override("outline_size", 8)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.45))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.set_anchors_preset(preset)
	l.offset_left = offset.x
	l.offset_top = offset.y
	l.offset_right = offset.x + dims.x
	l.offset_bottom = offset.y + dims.y
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)


static func box(col: Color, margin: int, border := Color.TRANSPARENT) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.set_content_margin_all(margin)
	if border.a > 0.0:
		s.border_color = border
		s.set_border_width_all(3)
	return s


static func label(text: String, size: int, col := Color(1, 0.97, 0.88)) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func button(text: String, id: String, value: Variant = null, size := 24, col := Color(0.12, 0.13, 0.16, 0.8), selected := false, text_col := Color(1, 0.97, 0.88)) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", font())
	b.add_theme_font_size_override("font_size", size)
	for c: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(c, text_col)
	b.add_theme_color_override("font_disabled_color", Color(0.7, 0.7, 0.72))
	var edge := Color(0.85, 0.86, 0.9) if selected else Color.TRANSPARENT
	b.add_theme_stylebox_override("normal", box(col, 14, edge))
	b.add_theme_stylebox_override("hover", box(col.lightened(0.12), 14, edge))
	b.add_theme_stylebox_override("pressed", box(col.darkened(0.15), 14, edge))
	b.add_theme_stylebox_override("disabled", box(Color(col, 0.4), 14, edge))
	b.pressed.connect(func() -> void:
		Sfx.play("click")
		action.emit(id, value))
	return b


func hud(show: bool, dist := 0.0, money := 0, brake := false, garage := false) -> void:
	_dist.visible = show
	_money.visible = show
	_brake.visible = show and not garage
	if show:
		_dist.text = "%d M" % int(dist)
		_money.text = "$%d" % money
		_brake.text = "Handbremse angezogen" if brake else "Handbremse gelöst"
		_brake.add_theme_color_override("font_color", Color(1, 0.3, 0.25) if brake else Color(0.75, 0.78, 0.8, 0.7))


func cursor(pos: Vector2, hint: String, visible_dot: bool) -> void:
	dot.visible = visible_dot
	dot.position = pos - dot.size * 0.5
	_hint.visible = hint != "" and visible_dot
	_hint.text = hint
	_hint.reset_size()
	var view := get_viewport().get_visible_rect().size
	_hint.position = Vector2(minf(pos.x + 26, view.x - _hint.size.x - 8), minf(pos.y + 16, view.y - _hint.size.y - 8))


## Reine Anleitung: erscheint nur, wenn alle Hinweise an sind.
func tip(title: String, text := "", time := 5.0) -> void:
	if hints == Hints.ALL:
		toast(title, text, time)


## Nimmt die gerade sichtbare Meldung weg.
func hush() -> void:
	_toast_time = 0.0
	_toast_box.visible = false
	_near_t = 99.0


## guide: Der Text darunter ist nur eine Anleitung und fällt bei weniger Hinweisen weg, die Meldung bleibt.
## always: Bestätigung aus dem Menü, kommt auch ganz ohne Hinweise.
func toast(title: String, text := "", time := 5.0, guide := false, always := false) -> void:
	if hints == Hints.NONE and not always:
		return
	if guide and hints != Hints.ALL:
		text = ""
	(_toast.get_child(0) as Label).text = title
	# Lange Sätze umbrechen, kurze bleiben einzeilig.
	var wide := font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x > 700.0
	_toast_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wide else TextServer.AUTOWRAP_OFF
	_toast_text.custom_minimum_size.x = 700.0 if wide else 0.0
	_toast_text.text = text
	_toast_box.reset_size()
	_toast.get_child(1).visible = text != ""
	_toast_box.visible = true
	_toast_time = time


## Zahl an einer bestimmten Bildschirmstelle, etwa über einem Rad.
func note(text: String, at := Vector2.ZERO) -> void:
	if hints == Hints.NONE:
		text = ""
	_center_note.text = text
	_center_note.visible = text != ""
	if text != "":
		_center_note.reset_size()
		_center_note.position = at - Vector2(_center_note.size.x * 0.5, _center_note.size.y)


var _scene: Control
var _scene_kind := ""


## Knopf für die Aussichtskamera: "offer" bietet sie an, "back" zeigt, wie man zurückkommt, "" nichts.
func scene(kind: String) -> void:
	if kind == _scene_kind:
		return
	_scene_kind = kind
	if _scene:
		_scene.queue_free()
		_scene = null
	if kind == "offer":
		_scene = button("Aussicht genießen", "scene", null, 20)
	elif kind == "back" and hints != Hints.NONE:
		_scene = label("Ziehen dreht die Kamera, ein Klick bringt dich zurück ans Steuer", 17, Color(1, 0.97, 0.88, 0.75))
	if _scene:
		add_child(_scene)
		_scene.reset_size()
		_scene.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 26)
		if kind == "offer":
			_scene.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT, Control.PRESET_MODE_MINSIZE, 22)


func loading(show: bool) -> void:
	if show:
		_loading = ColorRect.new()
		_loading.color = Color(0.05, 0.07, 0.08)
		_loading.set_anchors_preset(Control.PRESET_FULL_RECT)
		_loading.z_index = 100
		add_child(_loading)
		# Alle Schriftgrößen einmal zeichnen, sonst stockt die erste Anzeige.
		for size: int in [15, 16, 17, 18, 19, 20, 22, 24, 26, 28, 32, 40, 60]:
			var l := label("ABCDEFGHIJKLMNOPQRSTUVWXYZÄÖÜabcdefghijklmnopqrstuvwxyzäöüß0123456789%$+-,.!←→", size, Color(1, 1, 1, 0.004))
			_loading.add_child(l)
		var t := label("Der Motor läuft warm ...", 28)
		t.set_anchors_preset(Control.PRESET_CENTER)
		t.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_loading.add_child(t)
	elif _loading:
		_loading.queue_free()
		_loading = null


func fade(amount: float) -> void:
	_black.color.a = amount


## „Knapp vorbei“ mit Zähler, verschwindet von selbst.
func near(n: int) -> void:
	if hints == Hints.NONE:
		return
	_near.text = "KNAPP VORBEI" + ("  x%d" % n if n > 1 else "") + ("   +$1" if n % 3 == 0 else "")
	_near_t = 0.0


## Der Blitzer blendet kurz.
func white() -> void:
	_white.color.a = 0.85


func _process(delta: float) -> void:
	_near_t += delta
	_near.modulate.a = clampf((1.7 - _near_t) * 2.5, 0.0, 1.0)
	_white.color.a = maxf(_white.color.a - delta * 3.0, 0.0)
	_toast_time -= delta
	if _toast_time <= 0.0:
		_toast_box.visible = false


func close() -> void:
	if _screen:
		_screen.queue_free()
		_screen = null


func open() -> Control:
	close()
	_screen = Control.new()
	_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_screen)
	move_child(dot, -1)
	return _screen


func _centered(width: float) -> VBoxContainer:
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.add_child(c)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(Color(0.13, 0.13, 0.14, 0.78), 30))
	c.add_child(p)
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = width
	v.add_theme_constant_override("separation", 14)
	p.add_child(v)
	return v


func _middle(l: Label) -> Label:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func lobby(save: Dictionary, options: Dictionary, room: Dictionary, message := "") -> void:
	open()
	_glove_row(options)
	if not room["guest"]:
		_car_row(save, options)
	_goal_list(save, true)
	var v := _centered(620)
	if not room["guest"]:
		# Ein Stück nach rechts, damit links das Auto zu sehen ist.
		(v.get_parent().get_parent() as Control).offset_left = 90
	if room["guest"]:
		v.add_child(_middle(label("Raum %s" % options["code"], 46)))
		v.add_child(_middle(label(message if message != "" else "Du bist drin. Warte, bis der Host losfährt.", 20)))
		v.add_child(button("Raum verlassen", "leave_room", null, 22, Color(0.88, 0.22, 0.18)))
		return
	v.add_child(label("NEUE FAHRT", 18, Color(0.75, 0.76, 0.8)))
	v.add_child(label("Einhand-Fahrer", 46))
	v.add_child(label("Bestweite %d m     Tickets %d" % [save["best"], save["tickets"]], 20, Color(1, 0.82, 0.3)))
	v.add_child(HSeparator.new())
	v.add_child(_middle(label("GETRIEBE", 18, Color(0.75, 0.76, 0.8))))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	for i in 3:
		var b := button(["Automatik", "Manuell", "Manuell\n+ Kupplung"][i], "gearbox", i, 21, Color(0.06, 0.06, 0.07, 0.9) if options["gearbox"] == i else Color(0.25, 0.25, 0.26, 0.8), options["gearbox"] == i)
		b.custom_minimum_size = Vector2(200, 84)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	v.add_child(_middle(label(["Nur Gas und Bremse", "Ganghebel nach oben und unten ziehen", "Zum Schalten zusätzlich Umschalttaste halten"][options["gearbox"]], 17)))
	_pedal_row(v, options)
	if message != "":
		v.add_child(_middle(label(message, 18, Color(1, 0.82, 0.3))))
	if room["net"]:
		v.add_child(_middle(label("ZUSAMMEN FAHREN: EIN AUTO, BIS ZU 4 HÄNDE", 18, Color(0.75, 0.76, 0.8))))
		row = HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		v.add_child(row)
		if room["room"] != "":
			var info := label("Raum %s     %d/4 im Auto" % [room["room"], room["players"]], 22, Color(0.80, 0.84, 0.62))
			info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(info)
			row.add_child(button("Link kopieren", "copy", null, 18))
			row.add_child(button("Schließen", "leave_room", null, 18))
		else:
			var make := button("Raum erstellen", "host", null, 20)
			make.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(make)
			var code := LineEdit.new()
			code.placeholder_text = "CODE"
			code.text = options["code"]
			code.max_length = 4
			code.alignment = HORIZONTAL_ALIGNMENT_CENTER
			code.custom_minimum_size.x = 130
			code.add_theme_font_override("font", font())
			code.add_theme_font_size_override("font_size", 22)
			row.add_child(code)
			var go := button("Beitreten", "", null, 20)
			go.pressed.connect(func() -> void: action.emit("join", code.text))
			row.add_child(go)
	var need: int = PlayerCar.CARS[options["car"]]["unlock"]
	if save["best"] < need:
		v.add_child(_middle(label("%s: ab %d m Bestweite. Dir fehlen noch %d m." % [PlayerCar.CARS[options["car"]]["name"], need, need - int(save["best"])], 18, Color(1, 0.82, 0.3))))
	var start := button("GESPERRT" if save["best"] < need else "START", "start", null, 32, Color(0.1, 0.1, 0.11, 0.95))
	start.custom_minimum_size.y = 76
	v.add_child(start)
	if save["best"] >= need:
		var today: int = save["day_best"] if save["day"] == Time.get_date_string_from_system(true) else 0
		row = HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		v.add_child(row)
		for b: Button in [button("Strecke des Tages" + (": %d m" % today if today > 0 else ""), "daily", null, 20, Color(0.25, 0.25, 0.26, 0.8)), button("Teile freischalten", "unlocks", null, 20, Color(0.25, 0.25, 0.26, 0.8))]:
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(b)
	else:
		v.add_child(button("Teile freischalten", "unlocks", null, 20, Color(0.25, 0.25, 0.26, 0.8)))


## Oben links: die drei laufenden Ziele mit Stand und Lohn.
func _goal_list(save: Dictionary, stats: bool) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(Color(0.13, 0.13, 0.14, 0.78), 18))
	p.offset_left = 30
	p.offset_top = 36
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.custom_minimum_size.x = 390
	p.add_child(v)
	v.add_child(label("DEINE ZIELE", 18, Color(0.75, 0.76, 0.8)))
	for a: Array in save["goals"]["open"]:
		var full := Goals.need(a)
		var row := HBoxContainer.new()
		v.add_child(row)
		var l := label(Goals.text(a), 16)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		row.add_child(label("  +%d" % (Goals.LIST[a[0]][3] + int(a[1])), 16, Color(1, 0.82, 0.3)))
		var bar := ProgressBar.new()
		bar.max_value = full
		bar.value = a[2]
		bar.show_percentage = false
		bar.custom_minimum_size.y = 6
		bar.add_theme_stylebox_override("background", box(Color(0.05, 0.05, 0.06, 0.8), 0))
		bar.add_theme_stylebox_override("fill", box(Color(0.88, 0.60, 0.25), 0))
		v.add_child(bar)
		v.add_child(label("%d / %d" % [mini(a[2], full), full], 13, Color(0.75, 0.76, 0.8)))
	if stats and save["total"] > 0:
		v.add_child(label("Insgesamt %.1f km in %d Fahrten" % [save["total"] / 1000.0, save["runs"]], 15, Color(0.75, 0.76, 0.8)))


## Eigene Handschuhe aussuchen, nur im Hauptmenü: Jeder wählt für sich, auch wer nur mitfährt.
## Autowahl links. Gesperrte Autos lassen sich anklicken und ansehen, nur nicht fahren.
func _car_row(save: Dictionary, options: Dictionary) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(Color(0.13, 0.13, 0.14, 0.78), 18))
	p.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	p.grow_horizontal = Control.GROW_DIRECTION_END
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	p.offset_left = 30
	p.offset_right = 30
	p.offset_top = -36
	p.offset_bottom = -36
	_screen.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	v.add_child(_middle(label("DEIN AUTO", 18, Color(0.75, 0.76, 0.8))))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	for id: String in PlayerCar.CARS:
		var c: Dictionary = PlayerCar.CARS[id]
		var on: bool = options["car"] == id
		var open_now: bool = save["best"] >= c["unlock"]
		var b := button("", "car", id, 16, Color(0.30, 0.31, 0.33, 0.85) if on else Color(0.20, 0.20, 0.21, 0.7), on)
		b.custom_minimum_size = Vector2(208, 178)
		var pic := TextureRect.new()
		pic.texture = car_icon(id)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.set_anchors_preset(Control.PRESET_FULL_RECT)
		pic.offset_top = 6
		pic.offset_bottom = -56
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pic.modulate = Color.WHITE if open_now else Color(0.45, 0.45, 0.48)
		b.add_child(pic)
		var l := _middle(label(c["name"], 20))
		l.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		l.offset_top = -60
		b.add_child(l)
		l = _middle(label(c["text"] if open_now else "Gesperrt bis %d m" % c["unlock"], 15, Color(0.75, 0.76, 0.8) if open_now else Color(1, 0.82, 0.3)))
		l.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		l.offset_top = -32
		b.add_child(l)
		row.add_child(b)


## Bild des Autos für die Auswahl.
func car_icon(id: String) -> Texture2D:
	var key := "car_" + id
	if _icons.has(key):
		return _icons[key]
	var vp := SubViewport.new()
	vp.size = Vector2i(400, 240)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	var c: Dictionary = PlayerCar.CARS[id]
	var shell := MeshInstance3D.new()
	shell.mesh = PlayerCar.body_mesh(id)
	vp.add_child(shell)
	for i in 2:
		var d := MeshInstance3D.new()
		d.mesh = PlayerCar.door_mesh(id, i)
		vp.add_child(d)
	var lid := MeshInstance3D.new()
	lid.mesh = PlayerCar._once(c["hood"])
	lid.position = c["hinge"]
	lid.rotation.x = c["shut"]
	vp.add_child(lid)
	for at: Vector3 in c["wheels"]:
		var w := MeshInstance3D.new()
		w.mesh = PlayerCar._once(c["wheel"]) if c["wheel"] != "" else Parts.wheel_mesh("stock")
		w.position = at
		w.scale = Vector3.ONE * c["size"]
		vp.add_child(w)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.7
	var cam := Camera3D.new()
	cam.environment = env
	cam.fov = 14.5
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(-7.6, 3.0, -8.2), Vector3(0, 0.92, 0))
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, -140, 0)
	sun.light_energy = 1.3
	vp.add_child(sun)
	_icons[key] = vp.get_texture()
	return _icons[key]


func _glove_row(options: Dictionary) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(Color(0.13, 0.13, 0.14, 0.78), 18))
	p.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	p.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	p.offset_right = -36
	p.offset_left = -36
	_screen.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	v.add_child(_middle(label("DEINE HANDSCHUHE", 18, Color(0.75, 0.76, 0.8))))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	v.add_child(grid)
	for i in Hand.STYLES.size():
		var on: bool = options["glove"] == i
		var b := button("", "glove", i, 16, Color(0.30, 0.31, 0.33, 0.85) if on else Color(0.20, 0.20, 0.21, 0.7), on)
		b.custom_minimum_size = Vector2(160, 178)
		var pic := TextureRect.new()
		pic.texture = _glove_icon(i)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.set_anchors_preset(Control.PRESET_FULL_RECT)
		pic.offset_top = 8
		pic.offset_bottom = -34
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(pic)
		var l := _middle(label(Hand.STYLES[i][0], 16))
		l.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		l.offset_top = -32
		b.add_child(l)
		grid.add_child(b)
	_steer_row(v, options)


## Alles mit der Maus oder Gas und Bremse auf W und S.
func _pedal_row(v: Control, options: Dictionary) -> void:
	v.add_child(_middle(label("GAS UND BREMSE", 18, Color(0.75, 0.76, 0.8))))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	for i in 2:
		var on: bool = options["pedals"] == (i == 1)
		var b := button(["Nur Maus", "W und S"][i], "pedals", i == 1, 21, Color(0.06, 0.06, 0.07, 0.9) if on else Color(0.25, 0.25, 0.26, 0.8), on)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	v.add_child(_middle(label("W ist Gas, S ist Bremse. Zählt nicht für die Bestweite." if options["pedals"] else "Alles mit einer Hand", 17)))


## Wie viel das Spiel erklärt und meldet.
func _hint_row(v: Control, options: Dictionary) -> void:
	v.add_child(_middle(label("HINWEISE", 18, Color(0.75, 0.76, 0.8))))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	for i: int in [Hints.ALL, Hints.FEWER, Hints.NONE]:
		var on: bool = options["hints"] == i
		var b := button(["Keine", "Weniger", "Alle"][i], "hints", i, 21, Color(0.06, 0.06, 0.07, 0.9) if on else Color(0.25, 0.25, 0.26, 0.8), on)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	v.add_child(_middle(label(["Gar keine Meldungen", "Nur Warnungen und Ergebnisse", "Erklärt auch, was du tun kannst"][options["hints"]], 17)))


func _steer_row(v: Control, options: Dictionary) -> void:
	v.add_child(_middle(label("LENKEN", 18, Color(0.75, 0.76, 0.8))))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	for i in 2:
		var on: bool = options["line"] == (i == 1)
		var b := button(["Im Kreis", "Links / rechts"][i], "line", i == 1, 18, Color(0.06, 0.06, 0.07, 0.9) if on else Color(0.25, 0.25, 0.26, 0.8), on)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	v.add_child(_middle(label("Maus nur seitlich bewegen" if options["line"] else "Lenkrad greifen und drehen", 15)))
	var title := _middle(label("", 18, Color(0.75, 0.76, 0.8)))
	v.add_child(title)
	var bar := HSlider.new()
	bar.min_value = 50
	bar.max_value = 160
	bar.step = 5
	bar.value = options["sens"] * 100.0
	bar.custom_minimum_size = Vector2(0, 34)
	bar.focus_mode = Control.FOCUS_NONE
	v.add_child(bar)
	var show := func(x: float) -> void: title.text = "LENKEMPFINDLICHKEIT  %d %%" % int(x)
	show.call(bar.value)
	bar.value_changed.connect(func(x: float) -> void:
		show.call(x)
		action.emit("sens", x / 100.0))


func _glove_icon(i: int) -> Texture2D:
	var id := "glove%d" % i
	if _icons.has(id):
		return _icons[id]
	var vp := SubViewport.new()
	vp.size = Vector2i(220, 260)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	var h := Hand.new()
	h.style = i
	h.rotation = Vector3(0.1, 0.25, -0.12)
	vp.add_child(h)
	h.set_process(false)
	h._process(0.0)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.6
	var cam := Camera3D.new()
	cam.environment = env
	cam.fov = 24
	cam.near = 0.02
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(-0.01, 0.0, 0.66), Vector3(-0.016, 0.0, 0))
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, -35, 0)
	sun.light_energy = 1.5
	vp.add_child(sun)
	_icons[id] = vp.get_texture()
	return _icons[id]


func shop(save: Dictionary, setup: Dictionary, unlock_mode: bool) -> void:
	open()
	var v := _centered(1320 if unlock_mode else 1480)
	var head := HBoxContainer.new()
	v.add_child(head)
	var title := label("Teile freischalten" if unlock_mode else "Vor der Fahrt", 40)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(label("Tickets: %d" % save["tickets"], 30, Color(1, 0.82, 0.3)))
	var grid := GridContainer.new()
	grid.columns = 7 if unlock_mode else 9
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	# Wird die Liste zu lang, rollt sie. Der Knopf darunter bleibt immer im Bild.
	var roll := ScrollContainer.new()
	roll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(roll)
	roll.add_child(grid)
	# Frische Reifen hat man beim Start ohnehin, dafür soll niemand Tickets ausgeben.
	for id: String in Parts.ITEMS:
		var it: Dictionary = Parts.ITEMS[id]
		if it["price"] == 0 or id == "fresh" or it.has("after") or (unlock_mode and not it.has("unlock")):
			continue
		var card := VBoxContainer.new()
		card.custom_minimum_size = Vector2(178 if unlock_mode else 152, 0)
		grid.add_child(card)
		card.add_child(_icon_rect(id, 128 if unlock_mode else 52))
		var title_of := _middle(label(it["name"], 20 if unlock_mode else (11 if it["name"].length() > 18 else 14)))
		title_of.clip_text = true
		card.add_child(title_of)
		var t := _middle(label(it["text"], 13 if unlock_mode else 12, Color(0.9, 0.88, 0.8)))
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.custom_minimum_size.y = 76 if unlock_mode else 80
		card.add_child(t)
		var locked: bool = it.has("unlock") and not save["unlocked"].has(id)
		var b: Button
		if unlock_mode:
			b = button("%d Tickets" % it["unlock"] if locked else "Frei", "unlock", id, 18, Color(0.98, 0.7, 0.16), false, Color(0.18, 0.1, 0))
			b.disabled = not locked or save["tickets"] < it["unlock"]
		elif locked:
			b = button("GESPERRT", "", null, 18)
			b.disabled = true
		else:
			var has: bool = setup[it["slot"]] == id
			b = button("EINGEBAUT" if has else "%d Tickets" % Parts.TICKET_PRICE, "prebuy", id, 18, Color(0.98, 0.7, 0.16), false, Color(0.18, 0.1, 0))
			b.disabled = has or save["tickets"] < Parts.TICKET_PRICE
		card.add_child(b)
	# Die Texte brechen erst um, wenn die Karten ihre Breite haben.
	var fit := func() -> void: roll.custom_minimum_size.y = minf(grid.get_combined_minimum_size().y, 722.0)
	grid.minimum_size_changed.connect(fit)
	fit.call()
	v.add_child(button("Zurück" if unlock_mode else "LOSFAHREN", "lobby" if unlock_mode else "drive", null, 26, Color(0.06, 0.06, 0.07, 0.95)))


func _icon_rect(id: String, size: int) -> TextureRect:
	var r := TextureRect.new()
	r.texture = icon(id)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(size, size)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## Rendert jedes Teil einmal in ein eigenes kleines Bild.
func icon(id: String) -> Texture2D:
	if _icons.has(id):
		return _icons[id]
	var vp := SubViewport.new()
	vp.size = Vector2i(200, 200)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	var mi := MeshInstance3D.new()
	mi.mesh = Parts.model(id)
	vp.add_child(mi)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.45
	var cam := Camera3D.new()
	cam.environment = env
	cam.fov = 30
	vp.add_child(cam)
	var aabb := mi.get_aabb()
	var dist := aabb.size.length() * 1.95
	var from := Vector3(-1.0, 0.45, 0.45) if Parts.ITEMS[id]["slot"] == "wheels" else (Vector3(-0.8, 0.5, 0.9) if id == "nitro" else Vector3(-0.8, 0.65, -0.9))
	cam.look_at_from_position(aabb.get_center() + from.normalized() * dist, aabb.get_center())
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, -120, 0)
	sun.light_energy = 0.7
	vp.add_child(sun)
	_icons[id] = vp.get_texture()
	return _icons[id]


func garage(setup: Dictionary, save: Dictionary, money: int, view: int, selected: String, right := false, wear := 0.0) -> void:
	open()
	var bar := HBoxContainer.new()
	# Viele Teile: schmalere Karten, links angeschlagen, damit rechts die Beschreibung Platz hat.
	var ids := Parts.ITEMS.keys().filter(func(id: String) -> bool: return Parts.ITEMS[id]["view"] == view and Parts.shown(id, setup))
	var wide := 130 if ids.size() < 7 else 118
	bar.set_anchors_preset(Control.PRESET_TOP_LEFT)
	bar.offset_left = maxf(24.0, 600.0 - ids.size() * (wide + 10) * 0.5)
	bar.offset_top = 80
	bar.add_theme_constant_override("separation", 10)
	_screen.add_child(bar)
	for id: String in ids:
		var it: Dictionary = Parts.ITEMS[id]
		var b := button("", "select", id, 20, Color(0.3, 0.3, 0.31, 0.62), id == selected)
		b.custom_minimum_size = Vector2(wide, 160)
		bar.add_child(b)
		var r := _icon_rect(id, wide - 20)
		r.position = Vector2(10, 8)
		b.add_child(r)
		var locked: bool = it.has("unlock") and not save["unlocked"].has(id)
		var p := _middle(label("EINGEBAUT" if setup[it["slot"]] == id else ("GESPERRT" if locked else "$%d" % it["price"]), 16))
		p.position = Vector2(0, 124)
		p.size = Vector2(wide, 30)
		b.add_child(p)
	var item: Dictionary = Parts.ITEMS[selected]
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", box(Color(0.13, 0.13, 0.15, 0.75), 20))
	panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.offset_left = -20
	panel.offset_right = -20
	panel.offset_top = 80
	_screen.add_child(panel)
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 330
	panel.add_child(v)
	v.add_child(label(item["cat"], 15, Color(0.75, 0.76, 0.8)))
	v.add_child(label(item["name"], 28))
	var t := label(item["text"], 16)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(t)
	var facts: Array = item["stats"] if selected != "fresh" else [["Abgefahren", "%d%%" % int(wear * 100.0)]] + item["stats"]
	for s: Array in facts:
		var row := HBoxContainer.new()
		var a := label(s[0], 16)
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(a)
		row.add_child(label(s[1], 16, Color.WHITE))
		v.add_child(row)
	var locked: bool = item.has("unlock") and not save["unlocked"].has(selected)
	var have: bool = setup[item["slot"]] == selected
	var buy := button("Eingebaut" if have else ("In der Lobby freischalten" if locked else ("EINBAUEN" if item["price"] == 0 else "KAUFEN  $%d" % item["price"])), "buy", selected, 26, Color(0.98, 0.7, 0.16), false, Color(0.18, 0.1, 0))
	if have and selected == "drift2":
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		_place(row, Control.PRESET_CENTER_BOTTOM, Vector2(-156, -180), Vector2(312, 44))
		for n in Parts.GLOWS.size():
			var key: String = Parts.GLOWS.keys()[n]
			var c := button("", "glow", n, 16, Parts.GLOWS[key], setup["glow"] == key)
			c.custom_minimum_size = Vector2(56, 44)
			row.add_child(c)
	if selected == "fresh" and wear < 0.1:
		buy.text = "Reifen sind noch gut"
	buy.disabled = selected == "fresh" and wear < 0.1 or have or locked or money < item["price"]
	_place(buy, Control.PRESET_CENTER_BOTTOM, Vector2(-170, -120), Vector2(340, 90))
	_place(button("← Einsteigen", "enter", null, 22), Control.PRESET_BOTTOM_LEFT, Vector2(20, -80), Vector2(230, 56))
	# Von rechts gesehen liegt die Front rechts und das Heck links.
	for step: int in [-1, 1]:
		var to := view + step
		if to < 0 or to > 3:
			continue
		var left := (step < 0) != right
		_place(button("%s\n%s" % [["Vorn", "Seite", "Heck", "Lack\nReifen"][to], "←" if left else "→"], "view", to, 24), Control.PRESET_CENTER_LEFT if left else Control.PRESET_CENTER_RIGHT, Vector2(20 if left else -150, -55), Vector2(130, 110))


func _place(c: Control, preset: int, offset: Vector2, dims: Vector2) -> void:
	c.set_anchors_preset(preset)
	c.offset_left = offset.x
	c.offset_top = offset.y
	c.offset_right = offset.x + dims.x
	c.offset_bottom = offset.y + dims.y
	_screen.add_child(c)


func death(reason: String, dist: int, best: int, won: int, tickets: int, revive_price: int, guest := false) -> void:
	open()
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.add_child(c)
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 640
	v.add_theme_constant_override("separation", 12)
	c.add_child(v)
	v.add_child(_middle(label("DU BIST GESTORBEN", 72, Color(1, 0.28, 0.23))))
	v.add_child(_middle(label(reason, 27, Color(0.75, 0.76, 0.82))))
	v.add_child(_middle(label("%d m" % dist, 46, Color(0.75, 0.76, 0.82))))
	v.add_child(_middle(label("Bestweite: %d m" % best, 19)))
	if won > 0:
		v.add_child(_middle(label("+%d %s" % [won, "Ticket" if won == 1 else "Tickets"], 26, Color(1, 0.82, 0.3))))
	if guest:
		v.add_child(_middle(label("Der Host entscheidet, wie es weitergeht", 20)))
		v.add_child(button("RAUM VERLASSEN", "leave_room", null, 24, Color(0.88, 0.22, 0.18)))
		return
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	v.add_child(row)
	var again := button("NOCHMAL", "again", null, 24, Color(0.16, 0.17, 0.2))
	var revive := button("WEITERFAHREN  %d Tickets" % revive_price, "revive", null, 20, Color(0.28, 0.82, 0.4), false, Color(0.03, 0.2, 0.06))
	revive.disabled = tickets < revive_price
	for b: Button in [again, revive]:
		b.custom_minimum_size.y = 70
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	var lob := button("ZUR LOBBY", "lobby", null, 24, Color(0.88, 0.22, 0.18))
	lob.custom_minimum_size.y = 70
	v.add_child(lob)


func pause(options: Dictionary, alone := false, save := {}) -> void:
	open()
	if not save.is_empty():
		_goal_list(save, false)
	var v := _centered(420)
	v.add_child(_middle(label("Pause", 44)))
	v.add_child(button("Weiterfahren", "resume", null, 26))
	_steer_row(v, options)
	_hint_row(v, options)
	if alone:
		_pedal_row(v, options)
	v.add_child(button("Zur Lobby", "lobby", null, 22, Color(0.88, 0.22, 0.18)))
