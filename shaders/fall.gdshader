shader_type spatial;
render_mode unshaded, shadows_disabled;
// Regen und Schnee. Alles, was sich unter einem Dach oder im Auto befindet, wird nicht gezeichnet.
uniform vec4 tint : source_color = vec4(1.0);
uniform mat4 roofs[5];
uniform int roof_count = 0;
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
	ALBEDO = tint.rgb;
	ALPHA = tint.a;
}
