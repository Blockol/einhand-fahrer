shader_type canvas_item;
// Dunkler Rand und feines Filmkorn, ohne das Bild noch einmal auszulesen.
void fragment() {
	vec2 p = UV - 0.5;
	float n = fract(sin(dot(floor(FRAGCOORD.xy * 0.5) + fract(TIME * 7.0) * 91.0, vec2(12.9898, 78.233))) * 43758.5453);
	COLOR = vec4(0.0, 0.015, 0.03, smoothstep(0.32, 0.86, length(p * vec2(1.0, 0.9))) * 0.62 + n * 0.035);
}
