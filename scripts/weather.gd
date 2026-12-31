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
var _fog := 0.0022


func _ready() -> void:
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.fog_enabled = true
	env.fog_sky_affect = 0.0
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
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var box := BoxMesh.new()
		if p == _rain:
			box.size = Vector3(0.02, 0.9, 0.02)
			m.albedo_color = Color(0.7, 0.8, 0.95, 0.4)
			p.amount = 350
			p.lifetime = 0.7
			p.initial_velocity_min = 22
			p.initial_velocity_max = 26
			p.emission_box_extents = Vector3(16, 3, 18)
		else:
			box.size = Vector3(0.07, 0.07, 0.07)
			m.albedo_color = Color(0.96, 0.98, 1.0, 0.9)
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
	var dull := 1.0 if kind == "clear" else 0.62
	var top := Color(0.02, 0.03, 0.09).lerp(Color(0.22, 0.52, 0.78), daylight)
	var hor := Color(0.05, 0.07, 0.15).lerp(Color(0.62, 0.8, 0.88), daylight)
	hor = hor.lerp(Color(0.95, 0.55, 0.35), dusk * 0.55 * daylight)
	if kind != "clear":
		var grey := Color(0.5, 0.55, 0.6) * (0.18 + 0.82 * daylight)
		top = top.lerp(grey, 0.6)
		hor = hor.lerp(grey, 0.75)
	_sky.set_shader_parameter("top", top)
	_sky.set_shader_parameter("horizon", hor)
	_sky.set_shader_parameter("stars", (1.0 - daylight) * (1.0 if kind == "clear" else 0.0))
	env.background_color = hor
	env.fog_light_color = hor
	var want: float = {"clear": 0.0016, "rain": 0.005, "snow": 0.007, "fog": 0.02}[kind]
	if strong_lamps:
		want *= 0.72
	_fog = lerpf(_fog, want, 1.0 - exp(-0.5 * delta))
	env.fog_density = _fog
	env.ambient_light_color = Color(0.3, 0.38, 0.62).lerp(Color(0.72, 0.82, 1.0), daylight)
	env.ambient_light_energy = lerpf(0.2, 0.34, daylight)
	sun.rotation = Vector3(-maxf(arc, 0.16) * 1.15 - 0.05, 0.7 + (hour - 12.0) * 0.1, 0)
	sun.light_energy = lerpf(0.07, 0.5, daylight) * dull
	sun.light_color = Color(0.6, 0.7, 1.0).lerp(Color(1, 0.95, 0.85).lerp(Color(1, 0.65, 0.42), dusk * 0.7), daylight)
	return changed
