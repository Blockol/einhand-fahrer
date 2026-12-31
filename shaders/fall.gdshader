shader_type spatial;
render_mode unshaded, shadows_disabled;
// Regen und Schnee. Alles, was sich unter einem Dach oder im Auto befindet, wird nicht gezeichnet.
uniform vec4 tint : source_color = vec4(1.0);
uniform mat4 roofs[5];
uniform int roof_count = 0;
global uniform vec4 sky_horizon : source_color;
varying float hide;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	hide = 0.0;
	for (int i = 0; i < roof_count; i++) {
		vec3 q = abs((roofs[i] * vec4(w, 1.0)).xyz);
		if (max(q.x, max(q.y, q.z)) < 1.0) { hide = 1.0; }
	}
}
void fragment() {
	if (hide > 0.01) { discard; }
	// Nachts dunkler, und direkt vor der Kamera fast durchsichtig.
	ALBEDO = tint.rgb * mix(0.22, 1.0, clamp(dot(sky_horizon.rgb, vec3(1.2)), 0.0, 1.0));
	ALPHA = tint.a * mix(0.12, 1.0, smoothstep(1.0, 7.0, -VERTEX.z));
}
