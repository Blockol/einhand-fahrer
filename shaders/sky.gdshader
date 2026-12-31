shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;
uniform vec3 top : source_color;
uniform vec3 horizon : source_color;
uniform vec3 glow : source_color = vec3(0.0);
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform float stars = 0.0;
uniform float haze = 0.0;
varying vec3 dir;
float hash(float n) { return fract(sin(n * 127.1) * 43758.5453); }
float noise(float x) { float i = floor(x); float f = fract(x); f = f * f * (3.0 - 2.0 * f); return mix(hash(i), hash(i + 1.0), f); }
void vertex() { dir = VERTEX; }
void fragment() {
	vec3 d = normalize(dir);
	vec3 c = mix(horizon, top, smoothstep(0.02, 0.55, d.y));
	float s = max(dot(d, normalize(sun_dir)), 0.0);
	c += glow * (pow(s, 5.0) * 0.35 + pow(s, 60.0) * 0.5);
	vec3 q = floor(d * 300.0);
	float h = fract(sin(dot(q, vec3(12.9, 78.2, 37.7))) * 43758.5);
	c += step(0.9988, h) * stars * smoothstep(0.05, 0.3, d.y);
	// Bergketten, die nach hinten im Dunst verschwinden. sin/cos halten den Kreis geschlossen.
	float a = atan(d.x, d.z);
	for (int i = 0; i < 3; i++) {
		float f = float(i);
		float ridge = 0.16 - f * 0.045 + (noise(sin(a) * (3.0 + f) + 20.0 + f * 9.0) * noise(cos(a) * (4.0 + f * 2.0) + 40.0 + f * 5.0) - 0.3) * 0.2 + noise(a * 22.0 + f * 31.0) * 0.008 * step(abs(a), 3.0);
		c = mix(c, horizon * (0.9 - f * 0.1), smoothstep(ridge + 0.004, ridge - 0.004, d.y) * (0.45 + f * 0.1) * (1.0 - haze) * smoothstep(-0.02, 0.07, d.y));
	}
	ALBEDO = c;
}
