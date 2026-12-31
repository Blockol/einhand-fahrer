shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;
uniform vec3 top : source_color;
uniform vec3 horizon : source_color;
uniform float stars = 0.0;
varying vec3 dir;
void vertex() { dir = VERTEX; }
void fragment() {
	vec3 d = normalize(dir);
	vec3 c = mix(horizon, top, smoothstep(0.0, 0.5, d.y));
	vec3 q = floor(d * 130.0);
	float h = fract(sin(dot(q, vec3(12.9, 78.2, 37.7))) * 43758.5);
	ALBEDO = c + step(0.9975, h) * stars * smoothstep(0.05, 0.3, d.y);
}
