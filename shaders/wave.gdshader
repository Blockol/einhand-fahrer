shader_type spatial;
render_mode cull_disabled;
// Riesenwelle: ein Gitter, das sich zum Kamm aufstellt, überschlägt und auf der Straße zerläuft. +x zeigt aufs Wasser.
uniform float high = 0.0;
uniform float curl = 0.0;
uniform float dry = 0.0;
global uniform vec4 sky_top : source_color;
global uniform vec4 sky_horizon : source_color;
varying float crest;
varying vec2 spot;
varying vec2 grid;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
vec3 shape(vec2 q) {
	float x = q.x * 16.0 - 5.0;
	float ends = 1.0 - smoothstep(0.45, 1.0, abs(q.y));
	float ripple = noise(vec2(q.y * 9.0, 3.0)) * 0.35 + noise(vec2(q.y * 23.0, 9.0)) * 0.12;
	float hill = exp(-pow(x / (x < 0.0 ? 1.7 : 5.0), 2.0)) * ends;
	float y = hill * high * (0.72 + ripple);
	return vec3(x - curl * hill * hill * (2.6 + ripple), y - curl * 0.5 * hill * hill * smoothstep(0.6, -0.8, x), q.y * 30.0);
}
void vertex() {
	vec2 q = VERTEX.xz;
	vec3 a = shape(q);
	vec3 b = shape(q + vec2(0.01, 0.0));
	vec3 c = shape(q + vec2(0.0, 0.01));
	VERTEX = a;
	NORMAL = normalize(cross(c - a, b - a));
	crest = clamp(a.y / 5.5, 0.0, 1.0);
	grid = q;
	spot = vec2(q.x * 16.0, q.y * 30.0);
}
void fragment() {
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	// Adern laufen am Hang der Welle hoch, die Muster verbiegen sich wie mit dem Pinsel gezogen.
	vec2 w = spot + vec2(noise(spot * 0.8), noise(spot * 0.8 + 7.0)) * 1.6;
	float veins = abs(noise(vec2(w.y * 1.3, w.x * 0.9 - TIME * 3.2)) - 0.5) * 2.0;
	float small = abs(noise(vec2(w.y * 4.0, w.x * 2.4 - TIME * 5.0)) - 0.5) * 2.0;
	float fine = noise(spot * 9.0 + vec2(TIME * 6.0, 0.0));
	float lace = smoothstep(0.24, 0.06, veins) * 0.75 + smoothstep(0.20, 0.05, small) * 0.5;
	float lip = smoothstep(0.58, 0.86, crest + (veins - 0.4) * 0.22 + (fine - 0.5) * 0.30);
	float foot = smoothstep(0.16, 0.03, crest + (fine - 0.5) * 0.10 + (veins - 0.4) * 0.12);
	float foam = clamp(max(max(lip, foot * 0.8), lace * smoothstep(0.02, 0.35, crest)), 0.0, 1.0);
	foam = mix(foam, floor(foam * 4.0 + 0.5) / 4.0, 0.6);
	float day = clamp(dot(sky_horizon.rgb, vec3(0.75)), 0.05, 1.0);
	float f = 0.06 + 0.94 * pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 3.0);
	vec3 sky = mix(sky_horizon.rgb, sky_top.rgb, 0.45);
	// Unten tief und dunkel, zum Kamm hin scheint das Licht durchs dünne Wasser.
	vec3 deep = mix(vec3(0.010, 0.060, 0.070), vec3(0.055, 0.300, 0.260), smoothstep(0.0, 0.9, crest));
	ALBEDO = mix(deep, vec3(0.78, 0.85, 0.84), foam) * mix(0.85, 1.1, fine);
	NORMAL = normalize(n + (VIEW_MATRIX * vec4(noise(w * 2.2) - 0.5, noise(w * 2.2 + 5.0) - 0.5, noise(w * 2.2 + 9.0) - 0.5, 0.0)).xyz * 0.7);
	ROUGHNESS = mix(0.22, 0.95, foam);
	SPECULAR = 0.4 * (1.0 - foam);
	EMISSION = (sky * f * 0.55 + deep * 0.9 * day) * (1.0 - foam) + vec3(0.26, 0.30, 0.30) * foam * day;
	// Dicht vor der Kamera zerfällt sie in Tropfen, statt das Bild schwarz zu füllen.
	if (fine * 0.6 + hash(floor(FRAGCOORD.xy * 0.5)) * 0.4 > smoothstep(1.0, 3.4, -VERTEX.z) + 0.02) {
		discard;
	}
	// Der Rand läuft in Zungen aus, und am Ende versickert alles.
	float rim = min(min(grid.x, 1.0 - grid.x) * 5.0, (1.0 - abs(grid.y)) * 4.0);
	if (rim < noise(spot * vec2(0.5, 0.45)) * 0.9 + fine * 0.18 || noise(w * 0.7) * 0.7 + fine * 0.3 < dry) {
		discard;
	}
}
