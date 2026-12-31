class_name Weather
extends Node3D
## Tageszeit, Himmel, Licht und Wetter. Folgt der Kamera.

const TEXTS := {
	"clear": ["Wetter: Klar", "Freie Sicht"],
	"rain": ["Wetter: Regen", "Die Straße ist rutschig. Wische die Tropfen mit der Hand weg"],
	"snow": ["Wetter: Schnee", "Schnee sammelt sich auf der Scheibe: Wische ihn mit der Hand ab"],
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
var _wet := 0.0
var _top := DAY[0][0]
var _hor := DAY[0][1]
var _sun := DAY[0][2]

## Stimmung je Gebiet: Himmel oben, Dunst am Horizont, Sonnenlicht, Dunstdichte.
const DAY := [
	[Color(0.40, 0.55, 0.60), Color(0.84, 0.70, 0.53), Color(1.0, 0.82, 0.60), 0.0042],
	[Color(0.52, 0.44, 0.42), Color(0.82, 0.57, 0.42), Color(1.0, 0.74, 0.52), 0.0052],
	[Color(0.40, 0.52, 0.60), Color(0.70, 0.78, 0.83), Color(0.92, 0.95, 1.0), 0.0050],
	[Color(0.30, 0.42, 0.45), Color(0.56, 0.66, 0.65), Color(1.0, 0.93, 0.78), 0.0068],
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
	add_child(sun)
	var dome := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 850
	s.height = 1700
	dome.mesh = s
	_sky = ShaderMaterial.new()
	_sky.shader = load("res://shaders/sky.gdshader")
	dome.material_override = _sky
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dome)
	for p: CPUParticles3D in [_rain, _snow]:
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
		else:
			box.size = Vector3(0.07, 0.07, 0.07)
			m.set_shader_parameter("tint", Color(0.96, 0.98, 1.0, 0.9))
			p.amount = 420
			p.lifetime = 3.2
			p.initial_velocity_min = 2.5
			p.initial_velocity_max = 4.0
			p.emission_box_extents = Vector3(20, 5, 26)
		p.direction = Vector3.DOWN
		p.spread = 6
		p.gravity = Vector3.ZERO
		p.mesh = box
		box.material = m
		add_child(p)


func set_weather(k: String) -> void:
	kind = k
	_rain.emitting = k == "rain"
	_snow.emitting = k == "snow"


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
func update(delta: float, biome: int, pos: Vector3, vel: Vector3, strong_lamps: bool, follow := false) -> bool:
	hour = fmod(hour + delta * 24.0 / 480.0, 24.0)
	position = pos
	_rain.position = Vector3(0, 11, 0) + vel * 0.6
	_snow.position = Vector3(0, 6, 0) + vel * 1.3
	var changed := false
	_timer -= delta
	var odd := (kind == "snow") != (biome == Track.Biome.SNOW) and kind in ["snow", "rain"]
	if not follow and (_timer <= 0.0 or (odd and _timer < 200.0 and not (kind == "rain" and biome != Track.Biome.SNOW))):
		_timer = randf_range(55, 120)
		var list: Array = [["clear", "clear", "clear", "rain", "fog"], ["clear", "rain", "rain", "fog"], ["snow", "snow", "snow", "clear", "fog"], ["clear", "rain", "clear", "fog"]][biome]
		var next: String = list[randi() % list.size()]
		changed = next != kind
		set_weather(next)
	var arc := sin((hour - 6.0) / 12.0 * PI)
	daylight = smoothstep(-0.12, 0.3, arc)
	var dusk := smoothstep(0.45, 0.05, absf(arc))
	var dull := 1.0 if kind == "clear" else 0.5
	var k := 1.0 - exp(-0.35 * delta)
	var look: Array = DAY[biome]
	_top = _top.lerp(look[0], k)
	_hor = _hor.lerp(look[1], k)
	_sun = _sun.lerp(look[2], k)
	# Nachts taucht alles in dunkles Petrol, morgens und abends glüht der Dunst bernsteinfarben.
	var top := Color(0.010, 0.030, 0.045).lerp(_top, daylight)
	var hor := Color(0.030, 0.095, 0.110).lerp(_hor, daylight)
	var amber := dusk * smoothstep(0.02, 0.5, daylight) * (1.0 if kind == "clear" else 0.35)
	hor = hor.lerp(Color(0.98, 0.50, 0.22), amber * 0.8)
	top = top.lerp(Color(0.62, 0.36, 0.26), amber * 0.6)
	if kind != "clear":
		var grey := Color(0.44, 0.52, 0.54).lerp(_hor, 0.35) * (0.12 + 0.88 * daylight)
		top = top.lerp(grey * 0.8, 0.7)
		hor = hor.lerp(grey, 0.65)
	sun.rotation = Vector3(-maxf(arc, 0.16) * 1.0 - 0.05, 0.7 + (hour - 12.0) * 0.1, 0)
	_sky.set_shader_parameter("top", top)
	_sky.set_shader_parameter("horizon", hor)
	_sky.set_shader_parameter("sun_dir", sun.global_basis.z)
	_sky.set_shader_parameter("glow", _sun.lerp(Color(1, 0.55, 0.25), amber) * daylight * dull)
	_sky.set_shader_parameter("haze", 0.0 if kind == "clear" else 0.75)
	_sky.set_shader_parameter("stars", (1.0 - daylight) * (1.0 if kind == "clear" else 0.0))
	env.background_color = hor
	RenderingServer.global_shader_parameter_set("sky_top", top)
	RenderingServer.global_shader_parameter_set("sky_horizon", hor)
	_wet = move_toward(_wet, 1.0 if kind == "rain" else 0.0, delta * (0.12 if kind == "rain" else 0.03))
	RenderingServer.global_shader_parameter_set("wet", _wet)
	env.fog_light_color = hor
	var want: float = look[3] + {"clear": 0.0, "rain": 0.004, "snow": 0.004, "fog": 0.016}[kind] + amber * 0.002
	if strong_lamps:
		want *= 0.72
	_fog = lerpf(_fog, want, 1.0 - exp(-0.5 * delta))
	env.fog_density = _fog
	env.ambient_light_color = Color(0.22, 0.46, 0.56).lerp(hor.lerp(Color(0.75, 0.85, 1.0), 0.5), daylight)
	env.ambient_light_energy = lerpf(0.62, 0.46, daylight)
	sun.light_energy = lerpf(0.16, 0.85, daylight) * dull
	sun.light_color = Color(0.45, 0.75, 0.85).lerp(_sun.lerp(Color(1, 0.55, 0.28), amber), daylight)
	Cars.night(1.0 - daylight, _fog)
	return changed
