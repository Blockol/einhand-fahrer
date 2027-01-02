class_name Weather
extends Node3D
## Tageszeit, Himmel, Licht und Wetter. Folgt der Kamera.

const TEXTS := {
	"clear": ["Wetter: Klar", "Freie Sicht"],
	"rain": ["Wetter: Regen", "Die Straße ist rutschig. Wische die Tropfen mit der Hand weg"],
	"snow": ["Wetter: Schnee", "Schnee sammelt sich auf der Scheibe: Wische ihn mit der Hand ab"],
	"storm": ["Wetter: Gewitter", "Nasse Straße, Böen und Blitze. Halt das Lenkrad fest"],
	"dust": ["Wetter: Sandsturm", "Kaum Sicht, und der Wind drückt dich zur Seite. Wisch den Staub weg"],
	"fog": ["Wetter: Nebel", "Fahr langsamer, du siehst nicht weit"],
}

var hour := 10.0
var kind := "clear"
var daylight := 1.0
var sun := DirectionalLight3D.new()
var env := Environment.new()
var _sky: ShaderMaterial
var _rain := CPUParticles3D.new()
var _snow := CPUParticles3D.new()
var _timer := 60.0
var _falling: Array[ShaderMaterial] = []
var _fog := 0.005
var wet := 0.0
var _dull := 0.0      # 0 = klar, 1 = bedeckt, blendet langsam über
var _pour := 0.0      # wie dicht Regen gerade fällt
var _flakes := 0.0
var _sand := 0.0
var _dust := CPUParticles3D.new()
## Fallende Kirschblüten, 0 bis 1.
var bloom := 0.0
var _petals := CPUParticles3D.new()
## Blitz: wie lange er her ist und wie nah er war.
var _bolt_t := 9.0
var _bolt_near := 0.0
var _bolts: Array[MeshInstance3D] = []
## Sternschnuppe: Alter, Startpunkt am Himmel, Flugrichtung und Zeit bis zur nächsten. In der Wüste kommen ganze Schauer.
var _star := MeshInstance3D.new()
var _star_t := 9.0
var _star_from := Vector3.ZERO
var _star_way := Vector3.RIGHT
var _star_next := 6.0
var _clear := 0.0
var _top := DAY[0][0]
var _hor := DAY[0][1]
var _sun := DAY[0][2]

## Stimmung je Gebiet: Himmel oben, Dunst am Horizont, Sonnenlicht, Dunstdichte.
const DAY := [
	[Color(0.40, 0.55, 0.60), Color(0.84, 0.70, 0.53), Color(1.0, 0.82, 0.60), 0.0042],
	[Color(0.52, 0.44, 0.42), Color(0.82, 0.57, 0.42), Color(1.0, 0.74, 0.52), 0.0052],
	[Color(0.40, 0.52, 0.60), Color(0.70, 0.78, 0.83), Color(0.92, 0.95, 1.0), 0.0050],
	[Color(0.30, 0.42, 0.45), Color(0.56, 0.66, 0.65), Color(1.0, 0.93, 0.78), 0.0068],
	[Color(0.44, 0.58, 0.72), Color(0.88, 0.76, 0.79), Color(1.0, 0.90, 0.84), 0.0042],
]


func _ready() -> void:
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.fog_enabled = true
	env.fog_sky_affect = 0.0
	env.fog_sun_scatter = 0.22
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 1.4
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 0.95
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 90.0
	sun.shadow_bias = 0.08
	sun.shadow_normal_bias = 2.6
	add_child(sun)
	var dome := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 850
	s.height = 1700
	dome.mesh = s
	_sky = ShaderMaterial.new()
	_sky.shader = load("res://shaders/sky.gdshader")
	# Immer zuerst zeichnen, sonst übermalt der Himmel alles Durchsichtige vor ihm.
	_sky.render_priority = -20
	dome.material_override = _sky
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dome)
	for n in 3:
		var b := MeshInstance3D.new()
		b.mesh = _bolt(n)
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.visible = false
		add_child(b)
		_bolts.append(b)
	var k := Kit.new()
	k.rod(Vector3.ZERO, Vector3(0, 0, 30), 0.7, Color(0.95, 0.97, 1.0), 5)
	k.rod(Vector3(0, 0, 30), Vector3(0, 0, 75), 0.3, Color(0.50, 0.58, 0.78), 5)
	_star.mesh = k.mesh(_bolts[0].mesh.surface_get_material(0))
	_star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_star.visible = false
	add_child(_star)
	for p: CPUParticles3D in [_rain, _snow, _dust, _petals]:
		p.emitting = false
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.local_coords = false
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/fall.gdshader")
		_falling.append(m)
		var box := BoxMesh.new()
		if p == _rain:
			box.size = Vector3(0.02, 0.9, 0.02)
			m.set_shader_parameter("tint", Color(0.7, 0.8, 0.95, 0.4))
			p.amount = 350
			p.lifetime = 0.7
			p.initial_velocity_min = 22
			p.initial_velocity_max = 26
			p.emission_box_extents = Vector3(16, 3, 18)
		elif p == _dust:
			box.size = Vector3(0.7, 0.018, 0.018)
			m.set_shader_parameter("tint", Color(0.82, 0.62, 0.38, 0.5))
			p.amount = 300
			p.lifetime = 1.3
			p.initial_velocity_min = 15
			p.initial_velocity_max = 24
			p.emission_box_extents = Vector3(16, 4, 20)
		elif p == _petals:
			box.size = Vector3(0.075, 0.016, 0.055)
			m.set_shader_parameter("tint", Color(1.0, 0.72, 0.80, 0.95))
			p.amount = 380
			p.lifetime = 4.5
			p.initial_velocity_min = 0.9
			p.initial_velocity_max = 2.0
			p.emission_box_extents = Vector3(18, 5, 24)
			p.angle_max = 360.0
			p.particle_flag_rotate_y = true
		else:
			box.size = Vector3(0.07, 0.07, 0.07)
			m.set_shader_parameter("tint", Color(0.96, 0.98, 1.0, 0.9))
			p.amount = 420
			p.lifetime = 3.2
			p.initial_velocity_min = 2.5
			p.initial_velocity_max = 4.0
			p.emission_box_extents = Vector3(20, 5, 26)
		p.direction = Vector3(1, -0.06, 0.1) if p == _dust else (Vector3(0.45, -1, 0.15) if p == _petals else Vector3.DOWN)
		p.spread = 28 if p == _petals else 6
		p.gravity = Vector3.ZERO
		p.mesh = box
		box.material = m
		add_child(p)


## Zackiger Blitz aus leuchtenden Stücken mit zwei Ästen.
static func _bolt(n: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 40 + n
	var k := Kit.new()
	var p := Vector3(0, 230, 0)
	var forks := [rng.randi_range(3, 5), rng.randi_range(6, 8)]
	for step in 12:
		var q := p + Vector3(rng.randf_range(-17, 17), -20.0, rng.randf_range(-6, 6))
		k.rod(p, q, 1.05 - step * 0.05, Color(0.80, 0.86, 1.0), 5)
		if step in forks:
			var a := q
			var way := signf(rng.randf_range(-1, 1))
			for t in 4:
				var b := a + Vector3(way * rng.randf_range(6, 17), -13.0, rng.randf_range(-4, 4))
				k.rod(a, b, 0.55 - t * 0.1, Color(0.66, 0.74, 1.0), 5)
				a = b
		p = q
	# Durch Dunst und Regen hindurch sichtbar.
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.disable_fog = true
	m.albedo_color = Color(1.5, 1.5, 1.5)
	return k.mesh(m)


## Ein Blitz in Richtung turn. near: 0 weit weg, 1 ganz nah.
func strike(turn: float, near: float) -> void:
	_bolt_t = 0.0
	_bolt_near = near
	for b in _bolts:
		b.visible = false
	var b := _bolts[absi(int(turn * 100.0)) % 3]
	b.position = Vector3(sin(turn), 0, cos(turn)) * lerpf(620.0, 330.0, near)
	b.rotation.y = turn
	b.visible = true


## Nur fürs Auge, jeder sieht seine eigenen.
func _shoot(delta: float, biome: int, cloud: float) -> void:
	_star_t += delta
	_star.visible = _star_t < 0.7 and daylight < 0.3
	if _star.visible:
		_star.position = _star_from + _star_way * _star_t * 420.0
		_star.scale = Vector3.ONE * sin(clampf(_star_t / 0.7, 0.0, 1.0) * PI)
	if daylight > 0.25 or cloud > 0.4:
		return
	_star_next -= delta
	if _star_next > 0.0:
		return
	_star_next = randf_range(0.8, 3.5) if biome == Track.Biome.DESERT else randf_range(6.0, 18.0)
	if _clear > 0.5:
		# An einem Aussichtspunkt lohnt sich das Warten auf Sternschnuppen.
		_star_next *= 0.3
	_star_t = 0.0
	var turn := randf() * TAU
	_star_from = Vector3(sin(turn), randf_range(0.35, 0.75), cos(turn)).normalized() * 620.0
	_star_way = (Vector3(cos(turn), 0, -sin(turn)) * (1.0 if randf() < 0.5 else -1.0) + Vector3.DOWN * randf_range(0.25, 0.7)).normalized()
	_star.look_at_from_position(_star_from + position, _star_from + position + _star_way, Vector3.UP)


func set_weather(k: String) -> void:
	kind = k


## Kästen, in die weder Regen noch Schnee fällt. Jede Transform3D bildet den Kasten auf -1 bis 1 ab.
func shelter(boxes: Array[Transform3D]) -> void:
	var list: Array[Projection] = []
	for b in boxes.slice(0, 5):
		list.append(Projection(b.affine_inverse()))
	while list.size() < 5:
		list.append(Projection.IDENTITY)
	for m in _falling:
		m.set_shader_parameter("roofs", list)
		m.set_shader_parameter("roof_count", mini(boxes.size(), 5))


## Gibt true zurück, wenn sich das Wetter gerade geändert hat.
## bank: Nebelbank an dieser Stelle der Straße, 0 bis 1. view: Aussicht, der Dunst lichtet sich.
func update(delta: float, biome: int, pos: Vector3, vel: Vector3, strong_lamps: bool, follow := false, bank := 0.0, view := 0.0) -> bool:
	_clear = view
	hour = fmod(hour + delta * 24.0 / 480.0, 24.0)
	position = pos
	_rain.position = Vector3(0, 11, 0) + vel * 0.6
	_snow.position = Vector3(0, 6, 0) + vel * 1.3
	var changed := false
	_timer -= delta
	# Niederschlag zieht mit über die Gebietsgrenze: Regen wird im Schnee zu Flocken, Schnee anderswo zu Regen.
	if not follow and _timer > 0.0 and _timer < 200.0:
		if kind == "storm" and biome == Track.Biome.SNOW:
			set_weather("snow")
			changed = true
		elif kind == "dust" and biome in [Track.Biome.SNOW, Track.Biome.FOREST, Track.Biome.SAKURA]:
			set_weather("clear")
			changed = true
		elif kind == "rain" and biome == Track.Biome.SNOW or kind == "snow" and biome != Track.Biome.SNOW:
			set_weather("snow" if kind == "rain" else "rain")
			_timer = maxf(_timer, 30.0)
			changed = true
	if not follow and _timer <= 0.0:
		_timer = randf_range(55, 120)
		var list: Array = [["clear", "clear", "clear", "clear", "rain", "fog", "dust", "dust", "storm"], ["clear", "clear", "rain", "rain", "fog", "storm", "dust"], ["snow", "snow", "snow", "clear", "fog"], ["clear", "clear", "clear", "rain", "rain", "fog", "storm"], ["clear", "clear", "clear", "clear", "rain", "fog"]][biome]
		var next: String = list[randi() % list.size()]
		changed = next != kind
		set_weather(next)
	var arc := sin((hour - 6.0) / 12.0 * PI)
	daylight = smoothstep(-0.12, 0.3, arc)
	var dusk := smoothstep(0.45, 0.05, absf(arc))
	_dull = move_toward(_dull, 0.0 if kind == "clear" else 1.0, delta / 9.0)
	_pour = move_toward(_pour, 1.0 if kind in ["rain", "storm"] else 0.0, delta / 5.0)
	_sand = move_toward(_sand, 1.0 if kind == "dust" else 0.0, delta / 8.0)
	_dust.position = Vector3(-12, 4, 0) + vel * 0.8
	_dust.emitting = _sand > 0.02
	bloom = move_toward(bloom, 1.0 if biome == Track.Biome.SAKURA else 0.0, delta / 6.0)
	_petals.position = Vector3(0, 5, 0) + vel * 1.6
	_petals.emitting = bloom > 0.02
	_falling[3].set_shader_parameter("tint", Color(1.0, 0.72, 0.80, 0.95 * bloom))
	_falling[2].set_shader_parameter("tint", Color(0.82, 0.62, 0.38, 0.5 * _sand))
	_flakes = move_toward(_flakes, 1.0 if kind == "snow" else 0.0, delta / 7.0)
	_rain.emitting = _pour > 0.02
	_snow.emitting = _flakes > 0.02
	_falling[0].set_shader_parameter("tint", Color(0.7, 0.8, 0.95, 0.4 * _pour))
	_falling[1].set_shader_parameter("tint", Color(0.96, 0.98, 1.0, 0.9 * _flakes))
	var cloud := smoothstep(0.0, 1.0, _dull)
	var dull := lerpf(1.0, 0.5, cloud)
	var k := 1.0 - exp(-0.13 * delta)
	var look: Array = DAY[biome]
	_top = _top.lerp(look[0], k)
	_hor = _hor.lerp(look[1], k)
	_sun = _sun.lerp(look[2], k)
	# Nachts taucht alles in dunkles Petrol, morgens und abends glüht der Dunst bernsteinfarben.
	var top := Color(0.012, 0.022, 0.048).lerp(_top, daylight)
	var hor := Color(0.045, 0.072, 0.115).lerp(_hor, daylight)
	var amber := dusk * smoothstep(0.02, 0.5, daylight) * lerpf(1.0, 0.35, cloud)
	hor = hor.lerp(Color(0.98, 0.50, 0.22), amber * 0.8)
	top = top.lerp(Color(0.62, 0.36, 0.26), amber * 0.6)
	if cloud > 0.0:
		var grey := Color(0.44, 0.52, 0.54).lerp(_hor, 0.35) * (0.12 + 0.88 * daylight)
		top = top.lerp(grey * 0.8, 0.7 * cloud)
		hor = hor.lerp(grey, 0.65 * cloud)
	if _sand > 0.0:
		var sand := Color(0.70, 0.50, 0.30) * (0.10 + 0.90 * daylight)
		top = top.lerp(sand * 0.92, 0.85 * _sand)
		hor = hor.lerp(sand, 0.90 * _sand)
	if bank > 0.0:
		var milk := Color(0.62, 0.68, 0.68).lerp(_hor, 0.25) * (0.10 + 0.90 * daylight)
		top = top.lerp(milk, 0.95 * bank)
		hor = hor.lerp(milk, 0.92 * bank)
	# Ein Blitz flackert zwei-, dreimal und taucht alles kurz in kaltes Licht.
	_bolt_t += delta
	var bolt := 0.0
	if _bolt_t < 0.9:
		bolt = (exp(-_bolt_t * 16.0) + 0.8 * exp(-absf(_bolt_t - 0.17) * 22.0) + 0.35 * exp(-absf(_bolt_t - 0.42) * 18.0)) * lerpf(0.35, 1.0, _bolt_near)
	for b in _bolts:
		b.visible = b.visible and _bolt_t < 0.30
	if bolt > 0.0:
		top = top.lerp(Color(0.62, 0.70, 0.92), clampf(bolt * 0.55, 0.0, 0.8))
		hor = hor.lerp(Color(0.72, 0.78, 0.95), clampf(bolt * 0.45, 0.0, 0.7))
	_shoot(delta, biome, cloud)
	sun.rotation = Vector3(-maxf(arc, 0.16) * 1.0 - 0.05, 0.7 + (hour - 12.0) * 0.1, 0)
	_sky.set_shader_parameter("top", top)
	_sky.set_shader_parameter("horizon", hor)
	_sky.set_shader_parameter("sun_dir", sun.global_basis.z)
	_sky.set_shader_parameter("glow", _sun.lerp(Color(1, 0.55, 0.25), amber) * daylight * dull)
	_sky.set_shader_parameter("haze", maxf(0.75 * cloud, bank))
	_sky.set_shader_parameter("stars", (1.0 - daylight) * (1.0 - cloud))
	env.background_color = hor
	RenderingServer.global_shader_parameter_set("sky_top", top)
	RenderingServer.global_shader_parameter_set("sky_horizon", hor)
	wet = move_toward(wet, 1.0 if kind in ["rain", "storm"] else 0.0, delta * (0.12 if kind in ["rain", "storm"] else 0.03))
	RenderingServer.global_shader_parameter_set("wet", wet)
	env.fog_light_color = hor
	var want: float = look[3] + {"clear": 0.0, "rain": 0.004, "snow": 0.004, "fog": 0.016, "storm": 0.006, "dust": 0.022}[kind] + amber * 0.002
	if strong_lamps:
		want *= 0.72
	_fog = lerpf(_fog, want, 1.0 - exp(-0.22 * delta))
	env.fog_density = _fog * lerpf(1.0, 0.27, view) + bank * 0.06
	env.ambient_light_color = Color(0.30, 0.38, 0.56).lerp(hor.lerp(Color(0.75, 0.85, 1.0), 0.5), daylight)
	env.ambient_light_energy = lerpf(0.66, 0.55, daylight) + bolt * 1.1
	sun.light_energy = lerpf(0.16, 0.85, daylight) * dull * (0.75 if kind == "storm" else 1.0) + bolt * 0.9
	sun.light_color = Color(0.58, 0.68, 0.90).lerp(_sun.lerp(Color(1, 0.55, 0.28), amber), daylight)
	Cars.night(1.0 - daylight, _fog + bank * 0.06)
	return changed
