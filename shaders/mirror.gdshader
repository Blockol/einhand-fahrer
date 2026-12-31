shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;
// Bild der nach hinten schauenden Kamera, seitenverkehrt. range: linker und rechter Bildrand.
uniform sampler2D view : source_color, filter_linear, repeat_disable;
uniform vec2 range = vec2(1.0, 0.0);
uniform vec2 height = vec2(0.1, 0.9);
void fragment() {
	vec3 c = texture(view, vec2(mix(range.x, range.y, UV.x), mix(height.x, height.y, UV.y))).rgb;
	vec2 e = min(UV, 1.0 - UV);
	ALBEDO = c * 0.92 * smoothstep(0.0, 0.06, min(e.x, e.y * 1.5));
}
