class_name EmoteWheel
extends Control
## Gestenrad: Mittlere Maustaste halten, auf eine Geste zeigen und loslassen. In der Mitte loslassen bricht ab.

const WIDE := 190.0
const DEAD := 38.0
const ICON := 124.0

var pick := 0
## Mauszeiger vom Druckpunkt aus
var _tip := Vector2.ZERO
var _icons: Array[TextureRect] = []
var _hands: Array[Hand] = []
var _views: Array[SubViewport] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	z_index = 20
	for n in range(1, Hand.EMOTES.size()):
		var vp := SubViewport.new()
		vp.size = Vector2i(248, 248)
		vp.own_world_3d = true
		vp.transparent_bg = true
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(vp)
		var h := Hand.new()
		h.reach = 1.0
		vp.add_child(h)
		var env := Environment.new()
		env.background_mode = Environment.BG_CLEAR_COLOR
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color.WHITE
		env.ambient_light_energy = 1.5
		var cam := Camera3D.new()
		cam.environment = env
		cam.fov = 21
		vp.add_child(cam)
		cam.look_at_from_position(Vector3(0.0, 0.05, 0.62), Vector3(0.0, 0.035, 0.0))
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-40, 25, 0)
		sun.light_energy = 1.6
		vp.add_child(sun)
		var r := TextureRect.new()
		r.texture = vp.get_texture()
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.size = Vector2.ONE * ICON
		r.pivot_offset = r.size * 0.5
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(r)
		_views.append(vp)
		_hands.append(h)
		_icons.append(r)


## Zeichnet die Gesten einmal im gewählten Handschuh.
func prepare(style: int) -> void:
	for n in _hands.size():
		_hands[n].style = style
		_hands[n].hold(n + 1)
		_views[n].render_target_update_mode = SubViewport.UPDATE_ONCE


static func _way(n: int) -> Vector2:
	return Vector2.UP.rotated(TAU * n / (Hand.EMOTES.size() - 1))


func open(at: Vector2, style: int) -> void:
	if _hands[0].style != style:
		prepare(style)
	var view := get_viewport_rect().size
	position = at.clamp(Vector2.ONE * (WIDE + 6.0), view - Vector2.ONE * (WIDE + 6.0))
	pick = 0
	_tip = Vector2.ZERO
	visible = true
	for n in _icons.size():
		_icons[n].position = _way(n) * WIDE * 0.60 - _icons[n].size * 0.5 + Vector2(0, -14)
	queue_redraw()


## Welche Geste liegt unter dem Mauszeiger? from ist die Stelle, an der gedrückt wurde.
func point(from: Vector2, to: Vector2) -> void:
	_tip = (to - from).limit_length(WIDE)
	queue_redraw()
	var d := to - from
	pick = 0 if d.length() < DEAD else 1 + posmod(roundi(Vector2.UP.angle_to(d) / TAU * _icons.size()), _icons.size())


func close() -> int:
	visible = false
	return pick


func _draw() -> void:
	draw_circle(Vector2.ZERO, WIDE, Color(0.07, 0.08, 0.10, 0.66), true, -1.0, true)
	var part := TAU / _icons.size()
	if pick > 0:
		var fan := PackedVector2Array()
		for n in 21:
			fan.append(_way(pick - 1).rotated((n / 20.0 - 0.5) * part) * WIDE)
		for n in range(20, -1, -1):
			fan.append(_way(pick - 1).rotated((n / 20.0 - 0.5) * part) * DEAD)
		draw_colored_polygon(fan, Color(0.98, 0.70, 0.16, 0.42))
	draw_arc(Vector2.ZERO, WIDE, 0.0, TAU, 72, Color(0.95, 0.90, 0.78, 0.55), 2.0, true)
	draw_circle(_tip, 5.0, Color(1, 0.95, 0.84, 0.9), true, -1.0, true)
	for n in _icons.size():
		_icons[n].scale = Vector2.ONE * (1.14 if n + 1 == pick else 1.0)
		var text: String = Hand.EMOTES[n + 1]["name"]
		var wide := UI.font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
		var at := _way(n) * WIDE * 0.60 + Vector2(-wide * 0.5, ICON * 0.5 + 8.0)
		draw_string_outline(UI.font(), at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, 5, Color(0, 0, 0, 0.6))
		draw_string(UI.font(), at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(1, 0.95, 0.84))
