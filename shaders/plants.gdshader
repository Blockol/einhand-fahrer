shader_type spatial;
render_mode cull_disabled;
// Bäume und Büsche als gekreuzte Bildkarten. UV2.x = Schnee, UV2.y = Biegsamkeit.
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
varying vec3 flat_n;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float sway = sin(TIME * 1.1 + w.x * 0.3 + w.z * 0.2) + 0.5 * sin(TIME * 2.7 + w.z);
	VERTEX.x += sway * UV2.y * 0.035 * max(VERTEX.y, 0.0);
	flat_n = (MODELVIEW_MATRIX * vec4(TANGENT, 0.0)).xyz;
}
void fragment() {
	vec4 t = texture(atlas, UV);
	// Karten, die man nur von der Kante sieht, verschwinden, sonst entstehen Striche.
	float facing = abs(dot(normalize(flat_n), VIEW));
	if (t.a * smoothstep(0.06, 0.30, facing) < 0.42) { discard; }
	vec3 c = t.rgb * COLOR.rgb;
	float lum = dot(t.rgb, vec3(0.3, 0.6, 0.1));
	c = mix(c, vec3(0.80, 0.87, 0.94), smoothstep(0.05, 0.16, lum) * UV2.x);
	ALBEDO = c;
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz * 0.55 + normalize(NORMAL) * 0.6 + VIEW * 0.25);
	ROUGHNESS = 0.95;
	SPECULAR = 0.08;
	BACKLIGHT = c * 0.55;
}
