shader_type spatial;
render_mode cull_disabled;
// Benzinstrahl: head ist die Spitze, tail das abreißende Ende.
uniform float head = 1.0;
uniform float tail = 0.0;
void vertex() {
	float w = sin(UV.y * 24.0 - TIME * 26.0) * 0.0016 + sin(UV.y * 11.0 - TIME * 17.0) * 0.0022;
	VERTEX += NORMAL * w * smoothstep(0.0, 0.3, UV.y);
	VERTEX.x += sin(TIME * 13.0 + UV.y * 5.0) * 0.003 * UV.y;
}
void fragment() {
	if (UV.y > head || UV.y < tail) { discard; }
	float streak = 0.5 + 0.5 * sin(UV.x * 25.0 + UV.y * 9.0 - TIME * 21.0);
	ALBEDO = mix(vec3(0.80, 0.42, 0.06), vec3(1.0, 0.80, 0.34), streak);
	ROUGHNESS = 0.08;
	SPECULAR = 0.8;
	EMISSION = ALBEDO * 0.16;
	ALPHA = 0.86;
}
