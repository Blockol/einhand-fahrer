shader_type spatial;
// Gemaltes Material für alles Gebaute. UV.x = Oberfläche (Kit.PAINT ...), UV.y = Abnutzung, COLOR.a = 1 - Kante.
uniform sampler2DArray skins : filter_linear_mipmap, repeat_enable;
uniform float clip = 1.0;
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
	vec3 base = lin(COLOR.rgb);
	float rough = 0.8;
	float gloss = 0.0;
	float metal = 0.0;
	float layer = 0.0;
	float scale = 0.6;
	if (skin == 1) { layer = 1.0; rough = 0.5; gloss = 0.35; scale = 0.8; }
	else if (skin == 2) { layer = 2.0; rough = 0.28; gloss = 0.4; scale = 1.9; uv = uv.yx * vec2(1.6, 0.7); }
	else if (skin == 3) { layer = 3.0; rough = 0.62; gloss = 0.10; scale = 2.6; }
	else if (skin == 4) { layer = 4.0; rough = 0.96; scale = 2.2; }
	else if (skin == 5) { layer = 5.0; rough = 0.92; scale = 0.33; }
	else if (skin == 6) { layer = 6.0; rough = 0.9; scale = 0.8; }
	else if (skin == 7) { layer = 7.0; rough = 0.85; scale = 0.5; }
	else if (skin == 8) { layer = 0.0; rough = 0.16; gloss = 1.0; metal = 0.6; scale = 3.0; }
	else if (skin == 9) { layer = 3.0; rough = 0.93; scale = 3.0; }
	else if (skin == 10) { layer = 0.0; rough = 0.07; gloss = 1.0; scale = 0.4; }
	else if (skin == 11) { layer = 0.0; rough = 0.75; scale = 0.5; }
	else { rough = 0.38; gloss = 0.42; }
	vec3 tex = pick(vec3(uv * scale, layer)).rgb;
	vec3 col = base * tex * 4.6;
	if (skin == 2) { col = vec3(0.32, 0.165, 0.062) * (0.25 + tex.r * 2.4) * base; }
	else if (skin == 6) { col = rusty(tex) * base; }
	if (skin == 4) { col = base * mix(0.95, tex.r * 4.6, 0.55); }
	if (skin == 10) { col = base * 0.6; }
	float mask = pick(vec3(uv * 0.33 + 0.37, 6.0)).r * 1.6 + (pick(vec3(uv * 1.35, 6.0)).r - 0.25) * 0.9;
	if (skin == 11 && mask < 0.30 + wear * 0.2) { discard; }
	if (wear > 0.0 && skin != 11) {
		// Abgeplatzter Lack: erst helle Grundierung, darunter Rost. Kanten zuerst, unten mehr Schmutz.
		float t = 1.02 - wear * 0.75 - edge * (0.25 + wear * 0.3);
		float chip = smoothstep(t - 0.035, t - 0.015, mask);
		float rust = smoothstep(t, t + 0.02, mask);
		vec3 r = rusty(pick(vec3(uv * 1.1, 6.0)).rgb);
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
}
