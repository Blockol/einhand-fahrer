shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// wiped speichert je Stelle, wie viel Belag beim letzten Wischen schon gefallen war (r Schnee, g Schlamm, b Regen).
uniform sampler2D wiped : filter_linear, repeat_disable;
uniform vec3 total = vec3(0.0);
uniform float light = 1.0;
uniform float crack = 0.0;
// Blütenblätter, der gewischte Stand liegt in der Deckkraft von wiped.
uniform float petals = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float cover(float amount, float n) { return smoothstep(1.0 - amount * 1.25, 1.25 - amount * 1.25, n); }
// Tropfen: x = Deckung, y = Helligkeit. Unten heller, oben dunkel wie eine umgedrehte Landschaft, dazu ein Glanzpunkt.
vec2 drops(vec2 uv, float amount) {
	vec2 cell = floor(uv);
	float h = hash(cell + 1.7);
	if (h > amount) { return vec2(0.0); }
	vec2 o = vec2(hash(cell), hash(cell + 7.3)) * 0.5 + 0.25;
	vec2 d = fract(uv) - o;
	float r = 0.06 + 0.10 * hash(cell + 3.1);
	d.x += (noise(uv * 5.0) - 0.5) * r * 0.9;
	d.y *= 0.72 + 0.2 * step(0.0, d.y);
	float l = length(d) / r;
	float body = smoothstep(1.0, 0.82, l);
	float bright = mix(1.15, 0.28, smoothstep(-0.8, 0.7, d.y / r)) + smoothstep(0.32, 0.12, length(d / r - vec2(-0.32, 0.38))) * 1.3;
	return vec2(body * (0.16 + 0.62 * smoothstep(0.45, 0.95, l) + smoothstep(0.32, 0.12, length(d / r - vec2(-0.32, 0.38)))), bright);
}
// Dünne Wasserfäden, die der Fahrtwind von der Haube aus nach oben auffächert.
float threads(vec2 p, float amount) {
	vec2 d = p - vec2(1.2, -0.42);
	float a = atan(d.x, d.y);
	float r = length(d);
	float sum = 0.0;
	for (int q = 0; q < 2; q++) {
		float n = q == 0 ? 26.0 : 47.0;
		float x = a * n + (noise(vec2(r * 5.0, a * 9.0 + float(q) * 7.0)) - 0.5) * 0.9;
		float id = floor(x);
		float h = hash(vec2(id, 3.0 + float(q)));
		if (h > amount * 0.8) { continue; }
		float t = TIME * (0.10 + 0.16 * hash(vec2(id, 8.0))) + h * 9.0;
		float head = 0.45 + fract(t) * 1.5;
		float len = 0.25 + 0.5 * hash(vec2(id, 5.0));
		float w = 0.05 + 0.10 * hash(vec2(id, 6.0));
		float line = smoothstep(w, w * 0.2, abs(fract(x) - 0.5)) * smoothstep(head - len, head, r) * smoothstep(head + 0.02, head, r);
		sum = max(sum, line * (0.55 + 0.45 * noise(vec2(r * 40.0, id))));
	}
	return sum;
}
// Einschlag mit gezackten Strahlen und Bruchkanten dazwischen. x = heller Riss, y = dunkle Kante, z = Tönung der Scherbe.
vec3 shatter(vec2 uv, vec2 c, float size, float seed) {
	vec2 d = uv - c;
	float r = length(d);
	if (r > size) { return vec3(0.0); }
	float a = atan(d.y, d.x) / 6.28318 + 0.5;
	float wob = (noise(d * 11.0 + seed) - 0.5) * 0.016 + (noise(d * 34.0 + seed) - 0.5) * 0.004;
	const float N = 13.0;
	float cell = a * N;
	float line = 0.0;
	float dark = 0.0;
	float wide = mix(0.0034, 0.0011, r / size);
	float lo = 0.0;
	float hi = 1.0;
	for (int q = -1; q <= 1; q++) {
		float k = mod(floor(cell) + float(q) + N, N);
		float at = floor(cell) + float(q) + 0.5 + (hash(vec2(k, seed)) - 0.5) * 0.75;
		float off = (cell - at) / N * 6.28318 * r + wob;
		float reach = size * (0.35 + 0.65 * hash(vec2(k, seed + 2.0)));
		float on = smoothstep(reach, reach * 0.8, r);
		line = max(line, smoothstep(wide, wide * 0.25, abs(off)) * on);
		dark = max(dark, smoothstep(wide * 2.2, wide, abs(off - wide * 1.6)) * on);
	}
	float sector = floor(cell);
	float mid = (cell - sector - 0.5) / N * 6.28318;
	float chord = r * cos(mid) / size + wob * 1.5;
	for (int j = 0; j < 4; j++) {
		float h = hash(vec2(sector + float(j) * 17.0, seed + 5.0));
		if (h < 0.35 + float(j) * 0.12) { continue; }
		float at = 0.07 + float(j) * 0.13 + (h - 0.5) * 0.09;
		float off = (chord - at) * size;
		line = max(line, smoothstep(wide, wide * 0.25, abs(off)) * 0.85);
		dark = max(dark, smoothstep(wide * 2.2, wide, abs(off + wide * 1.6)));
	}
	// Mitte: zu feinem Mehl zerdrücktes Glas
	float dust = smoothstep(0.05, 0.008, r + (noise(d * 90.0) - 0.5) * 0.03) * (0.5 + 0.5 * noise(d * 240.0));
	float shard = hash(vec2(sector, floor(chord * 7.0) + seed)) * smoothstep(size * 0.55, 0.0, r);
	return vec3(max(line, dust), dark, shard);
}
void fragment() {
	vec2 p = UV * vec2(2.4, 1.0);
	vec2 wob = (vec2(noise(p * 16.0), noise(p * 16.0 + 9.0)) - 0.5) * vec2(0.012, 0.03);
	vec4 state = texture(wiped, UV + wob);
	vec3 here = state.rgb;
	float bloom = clamp(petals - state.a, 0.0, 1.0);
	vec3 left = clamp(total - here, 0.0, 1.0);
	// Vergleich mit der Umgebung: Wo gewischt an ungewischt grenzt, türmt sich der Belag.
	vec3 lo = min(min(texture(wiped, UV + wob + vec2(0.014, 0.0)).rgb, texture(wiped, UV + wob - vec2(0.014, 0.0)).rgb),
		min(texture(wiped, UV + wob + vec2(0.0, 0.034)).rgb, texture(wiped, UV + wob - vec2(0.0, 0.034)).rgb));
	vec3 ridge = clamp((here - lo) * 1.4, 0.0, 1.0);
	// Hauchdünne Schlieren, die die Hand hinterlässt.
	float smear = smoothstep(0.55, 0.9, noise(p * vec2(6.0, 60.0))) * 0.1;
	left.rg = clamp(left.rg + ridge.rg * 0.75, 0.0, 1.0);
	float border = max(smoothstep(0.30, 0.0, min(p.x, 2.4 - p.x)), smoothstep(0.24, 0.0, min(UV.y, 1.0 - UV.y)));
	// Schnee: wächst vom Rand her, dick und weich, mit blauen Schatten und feinen Eisblumen.
	float snow = 0.0;
	vec3 snow_col = vec3(0.0);
	if (left.r > 0.004) {
		float lump = noise(p * 9.0) * 0.5 + noise(p * 21.0) * 0.3 + noise(p * 52.0) * 0.2;
		float up = noise((p + vec2(0.008, 0.012)) * 9.0) * 0.5 + noise((p + vec2(0.008, 0.012)) * 21.0) * 0.3 + noise((p + vec2(0.004, 0.006)) * 52.0) * 0.2;
		float thick = lump + border * 0.35;
		snow = cover(left.r, thick) * 0.97;
		float relief = clamp(0.5 + (lump - up) * 5.0, 0.0, 1.0);
		snow_col = mix(vec3(0.50, 0.62, 0.72), vec3(0.95, 0.96, 0.95), relief);
		float fern = 1.0 - abs(noise(p * vec2(30.0, 12.0) + noise(p * 14.0) * 2.5) * 2.0 - 1.0);
		float frost = smoothstep(0.72, 0.98, fern) * smoothstep(0.0, 0.25, left.r) * (0.25 + 0.5 * border);
		snow_col = mix(vec3(0.80, 0.88, 0.94), snow_col, clamp(snow * 1.5, 0.0, 1.0));
		snow = max(snow, frost * 0.6);
	}
	// Schlamm: einzelne weiche Spritzer. Mit jeder Pfütze kommen welche dazu, erst ganz zum Schluss ist alles zu.
	float mud = 0.0;
	vec3 mud_col = vec3(0.0);
	if (left.g > 0.004) {
		float thick = 0.0;
		for (int q = 0; q < 3; q++) {
			float n = q == 0 ? 5.5 : (q == 1 ? 11.0 : 24.0);
			vec2 g = p * n + float(q) * 3.7;
			vec2 cell = floor(g);
			for (int y = -1; y <= 1; y++) {
				for (int x = -1; x <= 1; x++) {
					vec2 c = cell + vec2(float(x), float(y));
					// Unten auf der Scheibe landet mehr als oben.
					float need = hash(c + 1.3) * (0.75 + 0.45 * c.y / n);
					if (need > left.g * (q == 0 ? 0.62 : 0.95)) { continue; }
					vec2 d = g - c - vec2(hash(c), hash(c + 5.1));
					vec2 away = normalize(c / n - vec2(1.2, -0.3));
					float along = dot(d, away);
					float across = dot(d, vec2(-away.y, away.x));
					float r = 0.24 + 0.34 * hash(c + 9.7);
					float l = length(vec2(along * 0.72, across)) / r;
					l += (noise(g * 5.0) - 0.5) * 0.45;
					thick = max(thick, smoothstep(1.0, 0.25, l) * (q == 2 ? 0.75 : 1.0));
				}
			}
		}
		// Schmierfilm, erst wenn schon viel drauf ist
		float film = smoothstep(0.55, 1.0, left.g) * (0.55 + 0.45 * noise(p * 9.0));
		thick = max(thick, film * 0.8);
		mud = smoothstep(0.05, 0.55, thick) * 0.95;
		mud_col = mix(vec3(0.33, 0.20, 0.10), vec3(0.10, 0.062, 0.035), smoothstep(0.25, 0.85, thick)) * (0.8 + 0.4 * noise(p * 60.0));
	}
	vec2 rain = vec2(0.0);
	if (left.b > 0.004) {
		vec2 big = drops(p * 8.0, left.b * 0.62);
		vec2 small = drops(p * 19.0 + 4.0, left.b * 0.62);
		rain = big.x > small.x * 0.8 ? big : small * vec2(0.8, 1.0);
		rain.x = min(rain.x * 1.35, 1.0);
	}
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
	float wet = clamp(rain.x, 0.0, 1.0);
	col = mix(pane, mix(vec3(0.10, 0.15, 0.17), vec3(0.80, 0.90, 0.95), clamp(rain.y * 0.75, 0.0, 1.4)) * light, clamp(wet * 1.6, 0.0, 1.0));
	float a = max(wet * 0.8, glassy);
	if (left.b > 0.004) {
		float wire = threads(p, left.b) * 0.42;
		col = mix(col, vec3(0.78, 0.88, 0.94) * light, clamp(wire * 2.5, 0.0, 1.0));
		a = max(a, wire);
	}
	col = mix(col, snow_col * light, smoothstep(0.0, 0.25, snow));
	a = max(a, snow);
	col = mix(col, mud_col * light, smoothstep(0.0, 0.3, mud));
	a = max(a, mud);
	a = max(a, smear * step(0.02, here.r + here.g));
	if (bloom > 0.004) {
		// Einzelne Blütenblätter, mit jeder Sekunde werden es mehr. Jedes liegt anders und hat vorn eine kleine Kerbe.
		for (int q = 0; q < 3; q++) {
			float n = q == 0 ? 7.0 : (q == 1 ? 10.0 : 14.0);
			vec2 g = p * n + float(q) * 5.3;
			vec2 cell = floor(g);
			for (int y = -1; y <= 1; y++) {
				for (int x = -1; x <= 1; x++) {
					vec2 k = cell + vec2(float(x), float(y));
					if (hash(k + 2.9) > bloom * 0.9) { continue; }
					vec2 d = g - k - vec2(hash(k + 4.4), hash(k + 8.1));
					float t = hash(k + 6.2) * 6.28318;
					d = vec2(d.x * cos(t) - d.y * sin(t), d.x * sin(t) + d.y * cos(t)) / (0.34 + 0.14 * hash(k + 1.1));
					// Spitz am Stiel, breit und eingekerbt an der Spitze
					float wide = 0.62 * sqrt(clamp((d.y + 1.0) * 0.5, 0.0, 1.0)) * sqrt(clamp(1.0 - d.y, 0.0, 1.0)) * 1.25;
					float notch = smoothstep(0.0, 0.16, abs(d.x) + 0.86 - d.y);
					float on = smoothstep(0.0, 0.10, wide - abs(d.x)) * notch;
					if (on <= 0.0) { continue; }
					float vein = 0.90 + 0.10 * smoothstep(0.0, 0.10, abs(d.x));
					vec3 tone = mix(vec3(0.93, 0.50, 0.63), vec3(1.0, 0.84, 0.88), clamp(d.y * 0.5 + 0.5, 0.0, 1.0) * 0.8 + hash(k + 3.3) * 0.2) * vein;
					col = mix(col, tone * light, on);
					a = max(a, on * 0.94);
				}
			}
		}
	}
	if (crack > 0.0) {
		vec3 c = shatter(p, vec2(0.86, 0.50), 0.22 + crack * 0.14, 3.0);
		if (crack > 2.0) {
			vec3 e = shatter(p, vec2(1.72, 0.66), crack * 0.11, 11.0);
			c = max(c, e);
		}
		col = mix(col, vec3(0.03, 0.05, 0.06), c.y * 0.8);
		a = max(a, c.y * 0.45);
		col = mix(col, vec3(0.75, 0.85, 0.88) * light, c.z * 0.5 * (1.0 - snow) * (1.0 - mud));
		a = max(a, c.z * 0.17);
		col = mix(col, vec3(0.93, 0.98, 1.0) * mix(0.35, 1.0, light), c.x);
		a = max(a, c.x * 0.9);
	}
	ALBEDO = col;
	ALPHA = clamp(a, 0.0, 1.0);
}
