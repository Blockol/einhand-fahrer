shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// wiped speichert je Stelle, wie viel Belag beim letzten Wischen schon gefallen war (r Schnee, g Schlamm, b Regen).
uniform sampler2D wiped : filter_linear, repeat_disable;
uniform vec3 total = vec3(0.0);
uniform float light = 1.0;
uniform float crack = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float cover(float amount, float n) { return smoothstep(1.0 - amount * 1.25, 1.25 - amount * 1.25, n); }
float drops(vec2 uv, float amount) {
	vec2 cell = floor(uv);
	vec2 o = vec2(hash(cell), hash(cell + 7.3)) * 0.6 + 0.2;
	float d = length((fract(uv) - o) * vec2(1.0, 0.8));
	float r = 0.05 + 0.13 * hash(cell + 3.1);
	return hash(cell + 1.7) < amount ? smoothstep(r, r - 0.03, d) * (0.4 + 0.6 * smoothstep(r * 0.3, r, d)) : 0.0;
}
float cracks(vec2 uv, vec2 c) {
	vec2 d = uv - c;
	float r = length(d);
	float a = atan(d.y, d.x);
	float ray = abs(fract(a * 2.2 + noise(uv * 9.0) * 0.7) - 0.5);
	float ring = abs(fract(r * 9.0 + noise(vec2(a * 3.0, 1.0)) * 0.8) - 0.5);
	return max(smoothstep(0.05, 0.0, ray * r * 2.2), smoothstep(0.06, 0.0, ring) * 0.6) * smoothstep(0.75, 0.1, r);
}
void fragment() {
	vec2 p = UV * vec2(2.4, 1.0);
	vec2 wob = (vec2(noise(p * 16.0), noise(p * 16.0 + 9.0)) - 0.5) * vec2(0.012, 0.03);
	vec3 here = texture(wiped, UV + wob).rgb;
	vec3 left = clamp(total - here, 0.0, 1.0);
	// Vergleich mit der Umgebung: Wo gewischt an ungewischt grenzt, türmt sich der Belag.
	vec3 lo = min(min(texture(wiped, UV + wob + vec2(0.014, 0.0)).rgb, texture(wiped, UV + wob - vec2(0.014, 0.0)).rgb),
		min(texture(wiped, UV + wob + vec2(0.0, 0.034)).rgb, texture(wiped, UV + wob - vec2(0.0, 0.034)).rgb));
	vec3 ridge = clamp((here - lo) * 1.4, 0.0, 1.0);
	// Hauchdünne Schlieren, die die Hand hinterlässt.
	float smear = smoothstep(0.55, 0.9, noise(p * vec2(6.0, 60.0))) * 0.1;
	left.rg = clamp(left.rg + ridge.rg * 0.75, 0.0, 1.0);
	float fine = noise(p * 70.0) * 0.55 + noise(p * 28.0) * 0.3 + noise(p * 7.0) * 0.15;
	float snow = cover(left.r, fine) * 0.94;
	float mud = cover(left.g * 0.85, noise(p * 13.0) * 0.65 + noise(p * 45.0) * 0.35) * 0.96;
	float rain = drops(p * 17.0, left.b * 0.8) + drops(p * 31.0 + 4.0, left.b * 0.6) * 0.7;
	vec3 col = vec3(0.7, 0.83, 0.92) * light;
	// Das Glas selbst: leichte Tönung, dunkler Keil oben, schräge Spiegelungen und der Schein des Armaturenbretts.
	float slant = p.x * 0.75 + p.y * 0.62;
	float streak = smoothstep(0.52, 0.60, slant) * smoothstep(0.86, 0.78, slant) + 0.55 * smoothstep(0.93, 0.97, slant) * smoothstep(1.07, 1.03, slant)
		+ 0.7 * smoothstep(1.82, 1.90, slant) * smoothstep(2.10, 2.02, slant);
	streak *= smoothstep(0.02, 0.4, UV.y) * (0.75 + 0.25 * noise(p * 3.0));
	float band = smoothstep(0.80, 1.0, UV.y);
	float edge = max(smoothstep(0.035, 0.0, min(UV.x, 1.0 - UV.x)), smoothstep(0.05, 0.0, min(UV.y, 1.0 - UV.y)));
	float dash = smoothstep(0.30, 0.0, UV.y) * (0.6 + 0.4 * noise(vec2(p.x * 5.0, p.y * 2.0)));
	float dust = smoothstep(0.45, 0.95, noise(p * 90.0)) * 0.05 + noise(p * 5.0) * 0.03;
	vec3 pane = mix(vec3(0.50, 0.68, 0.70), vec3(0.88, 0.96, 1.0), clamp(streak + dash * 0.4, 0.0, 1.0)) * light;
	pane = mix(pane, vec3(0.03, 0.07, 0.08), max(band * 0.9, edge));
	float glassy = clamp(0.085 + streak * 0.13 + dash * 0.10 + dust + band * 0.38 + edge * 0.75, 0.0, 0.92);
	float wet = clamp(rain, 0.0, 1.0) * 0.5;
	col = mix(pane, col, clamp(wet * 2.0, 0.0, 1.0));
	float a = max(wet, glassy);
	col = mix(col, vec3(0.86, 0.9, 0.95) * light * (0.85 + 0.15 * noise(p * 50.0)), snow);
	a = max(a, snow);
	col = mix(col, vec3(0.24, 0.15, 0.08) * light, mud);
	a = max(a, mud);
	a = max(a, smear * step(0.02, here.r + here.g));
	float c = 0.0;
	if (crack > 0.0) { c = cracks(p, vec2(0.65, 0.45)); }
	if (crack > 1.0) { c = max(c, cracks(p, vec2(1.8, 0.6))); }
	ALBEDO = mix(col, vec3(0.9, 0.95, 1.0) * light, c);
	ALPHA = max(a, c * 0.75);
}
