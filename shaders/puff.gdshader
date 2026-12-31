shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;
// Gemalte Wolkenballen für Schneestaub, Windhose, Gischt und Rauch. Drehen sich immer zur Kamera.
global uniform vec4 sky_horizon : source_color;
varying flat float seed;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() {
	seed = float(INSTANCE_ID);
	float size = length(MODEL_MATRIX[0].xyz);
	vec4 mid = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	mid.xy += VERTEX.xy * size;
	POSITION = PROJECTION_MATRIX * mid;
	VERTEX = (inverse(MODELVIEW_MATRIX) * mid).xyz;
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float n = noise(UV * 3.4 + seed * 7.3) * 0.65 + noise(UV * 8.0 + seed * 3.1) * 0.35;
	float edge = length(p) + (n - 0.5) * 0.75;
	float a = smoothstep(0.92, 0.42, edge);
	// Oben hell, unten im Schatten, in groben Pinselstufen
	float lit = clamp(0.62 - p.y * 0.42 + (n - 0.5) * 0.9, 0.0, 1.0);
	lit = mix(lit, floor(lit * 4.0 + 0.5) / 4.0, 0.55);
	float day = mix(0.16, 1.0, clamp(dot(sky_horizon.rgb, vec3(0.75)), 0.0, 1.0));
	ALBEDO = pow(COLOR.rgb, vec3(2.2)) * mix(0.55, 1.12, lit) * day;
	// Direkt vor der Kamera durchsichtig, sonst wäre das Bild ganz zu.
	ALPHA = a * COLOR.a * smoothstep(0.6, 4.0, -VERTEX.z);
}
