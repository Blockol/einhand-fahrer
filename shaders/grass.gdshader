shader_type spatial;
render_mode cull_disabled;
// Breite, gemalte Grashalme im Wind, unten dunkel, an der Spitze hell.
varying float tip;
vec3 lin(vec3 c) { return pow(c, vec3(2.2)); }
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	tip = UV.y;
	float s = sin(TIME * 1.7 + w.x * 0.35 + w.z * 0.25) * 0.6 + sin(TIME * 3.9 + w.x * 1.7 + VERTEX.x * 3.0) * 0.25;
	VERTEX.x += (s + 0.35) * tip * tip * 0.16;
	VERTEX.z += s * tip * tip * 0.08;
	NORMAL = vec3(0.0, 1.0, 0.0);
	// Jedes Büschel hat einen eigenen Farbton.
	float h = fract(sin(dot(floor(w.xz * 3.0), vec2(12.9, 78.2))) * 43758.5);
	COLOR.rgb = lin(COLOR.rgb) * (0.75 + 0.5 * h) * mix(vec3(1.0), vec3(1.25, 1.0, 0.7), step(0.8, h));
}
void fragment() {
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz + VIEW * 0.3);
	ALBEDO = COLOR.rgb * mix(0.28, 1.25, tip);
	ROUGHNESS = 0.7;
	SPECULAR = 0.2;
	BACKLIGHT = ALBEDO * 0.8;
}
