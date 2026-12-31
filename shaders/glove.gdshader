shader_type spatial;
// Handschuh: gemalte Farbe, Höhe (r) und Glanz (g). fuzz lässt Wolle am Rand hell ausfransen.
uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D height_map : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 tone = vec4(1.0);
uniform float clip = 0.3;
uniform float relief = 1.0;
uniform float fuzz = 0.0;
uniform float hem = 1.0;
varying float down;
global uniform vec4 sky_horizon : source_color;
void vertex() { Z_CLIP_SCALE = clip; down = -NORMAL.y; }
void fragment() {
	vec2 e = vec2(1.0 / 1664.0, 1.0 / 1312.0) * 1.3;
	vec2 hg = texture(height_map, UV).rg;
	float du = texture(height_map, UV + vec2(e.x, 0.0)).r - hg.r;
	float dv = texture(height_map, UV + vec2(0.0, e.y)).r - hg.r;
	NORMAL_MAP = normalize(vec3(-du * relief * 7.0, dv * relief * 7.0, 1.0)) * 0.5 + 0.5;
	vec3 c = texture(albedo_map, UV).rgb * tone.rgb;
	// Unten ist der Handschuh offen, innen ist es dunkel.
	float inside = smoothstep(0.55, 0.85, down) * step(hem, UV.y);
	c *= 1.0 - inside * 0.93;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	ALBEDO = c * (1.0 + fuzz * rim * 2.2);
	ROUGHNESS = mix(0.95, 0.34, hg.g);
	SPECULAR = mix(0.12, 0.55, hg.g);
	EMISSION = sky_horizon.rgb * hg.g * rim * 0.16 * (1.0 - inside);
}
