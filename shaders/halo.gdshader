shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;
// Lichthof um Lampen. Er dreht sich immer zum Betrachter, sonst sähe man ihn von der Seite als hellen Strich.
// UV = Stelle im Hof, UV2.x = Halbmesser, NORMAL = Richtung, in die die Lampe strahlt.
uniform sampler2D tex : source_color;
uniform float power = 0.0;
varying float seen;
void vertex() {
	vec2 c = UV * 2.0 - 1.0;
	float r = UV2.x;
	vec3 mid = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 out_dir = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 to_eye = normalize(-mid);
	// Von vorn voll, von der Seite nur noch ein Schimmer, von hinten nichts.
	float face = dot(out_dir, to_eye);
	seen = smoothstep(-0.08, 0.75, face);
	// Ein Stück zum Betrachter gerückt, damit die Karosserie ihn nicht anschneidet.
	VERTEX = mid + to_eye * min(r * 0.5, length(mid) * 0.5) + vec3(c * r * mix(0.45, 1.0, seen), 0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
}
void fragment() {
	vec4 t = texture(tex, UV);
	ALBEDO = t.rgb * COLOR.rgb;
	ALPHA = t.a * COLOR.a * power * seen;
}
