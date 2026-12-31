shader_type spatial;
// Gemaltes Material für alles Gebaute. UV.x = Oberfläche (Kit.PAINT ...), UV.y = Abnutzung, COLOR.a = 1 - Kante.
uniform sampler2DArray skins : filter_linear_mipmap, repeat_enable;
// Feine Innenraum-Oberflächen: Leder, Wurzelholz, Sitzstoff, Himmel, Teppich, Vinyl. Helligkeit ist zugleich Höhe.
uniform sampler2DArray cabin : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float clip = 1.0;
uniform vec4 tone : source_color = vec4(1.0);
global uniform vec4 sky_top : source_color;
global uniform vec4 sky_horizon : source_color;
global uniform float wet;
varying vec3 opos;
varying vec3 onor;
varying flat float skin_id;
vec3 rusty(vec3 t) { return mix(vec3(0.10, 0.040, 0.020), vec3(0.34, 0.135, 0.045), clamp(t.r * 2.6 - 0.2, 0.0, 1.0)); }
vec3 lin(vec3 c) { return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c)); }
// Ebenen-Texturen wandelt der Browser-Renderer nicht selbst in lineare Farben um.
vec4 pick(vec3 uvl) { return vec4(pow(texture(skins, uvl).rgb, vec3(2.2)), 1.0); }
void vertex() {
	opos = VERTEX;
	onor = NORMAL;
	skin_id = UV.x;
	Z_CLIP_SCALE = clip;
}
void fragment() {
	int skin = int(skin_id + 0.5);
	vec3 n = abs(onor);
	vec2 uv = n.y > n.x && n.y > n.z ? opos.xz : (n.x > n.z ? vec2(opos.z, -opos.y) : vec2(opos.x, -opos.y));
	float edge = 1.0 - COLOR.a;
	float wear = UV.y;
	vec3 base = lin(COLOR.rgb) * tone.rgb;
	float rough = 0.8;
	float gloss = 0.0;
	float metal = 0.0;
	float layer = 0.0;
	float scale = 0.6;
	if (skin == 1) { layer = 1.0; rough = 0.5; gloss = 0.35; scale = 0.8; }
	else if (skin == 2) { layer = 2.0; rough = 0.28; gloss = 0.4; scale = 1.9; uv = uv.yx * vec2(1.6, 0.7); }
	else if (skin == 3) { layer = 3.0; rough = 0.62; gloss = 0.10; scale = 2.6; }
	else if (skin == 4) { layer = 4.0; rough = 0.96; scale = 4.4; }
	else if (skin == 5) { layer = 5.0; rough = 0.92; scale = 0.33; }
	else if (skin == 6) { layer = 6.0; rough = 0.9; scale = 0.8; }
	else if (skin == 7) { layer = 7.0; rough = 0.85; scale = 0.5; }
	else if (skin == 8) { layer = 0.0; rough = 0.16; gloss = 1.0; metal = 0.6; scale = 3.0; }
	else if (skin == 9) { layer = 3.0; rough = 0.93; scale = 3.0; }
	else if (skin == 10) { layer = 0.0; rough = 0.07; gloss = 1.0; scale = 0.4; }
	else if (skin == 11) { layer = 0.0; rough = 0.75; scale = 0.5; }
	else { rough = 0.38; gloss = 0.42; }
	float fine = -1.0;
	float relief = 0.0;
	if (skin == 3 && clip > 0.9) { fine = 0.0; scale = 2.4; relief = 0.9; rough = 0.58; gloss = 0.14; }
	else if (skin == 2) { fine = 1.0; uv = uv.yx * vec2(1.0, 0.62); scale = 2.1; relief = 0.10; rough = 0.24; gloss = 0.5; }
	else if (skin == 12) { fine = 2.0; scale = 2.6; relief = 1.1; rough = 0.97; }
	else if (skin == 13) { fine = 3.0; scale = 1.7; relief = 0.7; rough = 0.97; }
	else if (skin == 14) { fine = 4.0; scale = 2.2; relief = 1.4; rough = 1.0; }
	else if (skin == 16) { fine = 0.0; scale = 3.0; relief = 0.22; rough = 0.66; gloss = 0.10; }
	else if (skin == 15) { fine = 5.0; scale = 2.0; relief = 1.5; rough = 0.55; gloss = 0.12; }
	vec3 bump = NORMAL;
	vec3 tex;
	if (fine >= 0.0) {
		vec2 fuv = uv * scale;
		float h = texture(cabin, vec3(fuv, fine)).r;
		tex = vec3(pow(h, 2.2));
		// Relief aus der Helligkeit. In der Ferne flacht es ab, damit nichts flimmert.
		float near = clamp(1.4 - length(VERTEX) * 0.45, 0.0, 1.0) * relief;
		if (near > 0.0) {
			const float e = 0.0014;
			float du = texture(cabin, vec3(fuv + vec2(e, 0.0), fine)).r - h;
			float dv = texture(cabin, vec3(fuv + vec2(0.0, e), fine)).r - h;
			vec2 g = (skin == 2 ? vec2(dv, du) : vec2(du, dv)) * near * 2.6;
			vec3 slope = n.y > n.x && n.y > n.z ? vec3(g.x, 0.0, g.y) : (n.x > n.z ? vec3(0.0, -g.y, g.x) : vec3(g.x, -g.y, 0.0));
			bump = normalize(NORMAL - (VIEW_MATRIX * MODEL_MATRIX * vec4(slope, 0.0)).xyz);
		}
	} else {
		tex = pick(vec3(uv * scale, layer)).rgb;
	}
	vec3 col = base * tex * 4.6;
	if (skin == 2) { col = mix(vec3(0.050, 0.022, 0.010), vec3(0.330, 0.165, 0.062), clamp(tex.r * 2.3, 0.0, 1.0)) * base; }
	else if (skin == 6) { col = rusty(tex) * base; }
	float mask = pick(vec3(uv * 0.33 + 0.37, 6.0)).r * 1.6 + (pick(vec3(uv * 1.35, 6.0)).r - 0.25) * 0.9;
	if (skin == 16) {
		// Altes, bemaltes Vinyl: ruhige Fläche mit scharf umrissenen Flecken, matten Wischern und blanken Kanten.
		float n1 = pick(vec3(uv * 0.55 + 0.13, 6.0)).r + (pick(vec3(uv * 2.3 + 0.4, 6.0)).r - 0.25) * 0.35;
		float n2 = pick(vec3(uv * 0.9 + 0.61, 6.0)).r;
		col = base * (0.86 + tex.r * 0.62);
		col *= 1.0 - wear * 0.34 * smoothstep(0.262, 0.274, n1);
		col *= 1.0 - wear * 0.20 * smoothstep(0.30, 0.31, n2);
		col = mix(col, col * 1.25 + 0.012, wear * 0.7 * smoothstep(0.20, 0.13, n2));
		float rub = edge * smoothstep(0.35, 0.75, mask + edge * 0.35);
		col = mix(col, base * 1.7 + vec3(0.030, 0.028, 0.022), rub * 0.55);
		rough = mix(rough, 0.85, rub);
	} else if (skin >= 12) {
		// Unten im Fußraum und in den Ecken kommt weniger Licht an, dazu etwas Staub und Flecken.
		col *= mix(0.45, 1.0, smoothstep(0.25, 0.80, opos.y));
		col *= 0.90 + 0.45 * pick(vec3(uv * 0.9 + 0.2, 6.0)).r;
	}
	if (skin == 4) { col = base * mix(1.05, tex.r * 4.6, 0.28); }
	if (skin == 10) { col = base * 0.6; }
	if (skin == 11 && mask < 0.30 + wear * 0.2) { discard; }
	if (skin == 3 && wear > 0.0) {
		// Abgewetztes Leder: helle, matte Stellen an Kanten und Griffen, dunkle Falten, etwas Staub.
		float rub = smoothstep(0.62 - wear * 0.35 - edge * 0.45, 0.95 - wear * 0.2 - edge * 0.45, mask);
		col = mix(col, base * 1.75 + vec3(0.055, 0.040, 0.025), rub * 0.8);
		float crease = smoothstep(0.10, 0.02, abs(pick(vec3(uv * 1.7, 5.0)).r - 0.20));
		col *= 1.0 - crease * 0.35 * wear;
		rough = mix(rough, 0.92, rub);
		gloss *= 1.0 - rub;
		col = mix(col, vec3(0.20, 0.165, 0.12), smoothstep(0.75, 1.0, onor.y) * 0.22 * smoothstep(0.15, 0.55, mask));
	} else if (wear > 0.0 && skin != 11 && skin != 16) {
		// Abgeplatzter Lack: erst helle Grundierung, darunter Rost. Kanten zuerst, unten mehr Schmutz.
		float t = 1.02 - wear * 0.75 - edge * (0.25 + wear * 0.3);
		float chip = smoothstep(t - 0.035, t - 0.015, mask);
		float rust = smoothstep(t, t + 0.02, mask);
		vec3 r = rusty(pick(vec3(uv * 1.1, 6.0)).rgb);
		// Holz rostet nicht, es wird grau.
		if (skin == 7) { r = vec3(0.150, 0.128, 0.104) * (0.45 + tex.r * 2.6); }
		col = mix(col, mix(col, vec3(0.42, 0.40, 0.36), 0.55), chip);
		col = mix(col, r, rust);
		rough = mix(rough, 0.92, max(rust, chip));
		gloss *= 1.0 - max(rust, chip);
		float dirt = smoothstep(0.62, 0.15, opos.y) * step(-0.2, opos.y) * 0.55 * smoothstep(0.1, 0.5, mask);
		col = mix(col, vec3(0.10, 0.075, 0.05), dirt * min(wear * 3.0, 1.0));
		gloss *= 1.0 - dirt;
	} else {
		// Kanten fangen etwas Licht, das wirkt wie gemalt.
		col *= 1.0 + edge * 0.35;
	}
	vec3 wn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	vec3 wv = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
	vec3 rr = reflect(-wv, wn);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	vec3 sky = mix(sky_horizon.rgb, sky_top.rgb, smoothstep(0.02, 0.5, rr.y));
	sky = mix(sky * 0.18, sky, smoothstep(-0.06, 0.08, rr.y));
	EMISSION = sky * gloss * (skin == 8 ? 0.45 : 0.06 + 0.55 * fres) * mix(vec3(1.0), COLOR.rgb, metal);
	ALBEDO = col * (1.0 - metal * 0.4);
	ROUGHNESS = rough;
	SPECULAR = 0.25 + gloss * 0.35;
	NORMAL = bump;
}
