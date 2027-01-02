shader_type spatial;
// Boden: fünf Gebiete werden weich gemischt, dazu Kies am Straßenrand und Fels an steilen Stellen.
uniform sampler2DArray ground : filter_linear_mipmap_anisotropic, repeat_enable;
global uniform vec4 sky_horizon : source_color;
global uniform float wet;
// Ebenen-Texturen wandelt der Browser-Renderer nicht selbst in lineare Farben um.
vec4 pick(vec3 uvl) { return vec4(pow(texture(ground, uvl).rgb, vec3(2.2)), 1.0); }
varying vec4 mixw;
varying vec3 wnor;
void vertex() { mixw = COLOR; wnor = NORMAL; }
vec3 tile(vec2 uv, float l) {
	vec3 a = pick(vec3(uv * 0.21, l)).rgb;
	vec3 b = pick(vec3(uv.yx * 0.047 + 0.3, l)).rgb;
	a = mix(vec3(dot(a, vec3(0.3, 0.6, 0.1))), a, 0.62);
	b = vec3(dot(b, vec3(0.3, 0.6, 0.1)));
	return a * (0.45 + b * 2.4);
}
void fragment() {
	vec4 w = mixw * mixw + 0.0001;
	// Was den vier Anteilen zu eins fehlt, ist Sakura.
	float bloom = clamp(1.0 - dot(mixw, vec4(1.0)), 0.0, 1.0);
	bloom *= bloom;
	float all = dot(w, vec4(1.0)) + bloom;
	w /= all;
	bloom /= all;
	vec3 c = vec3(0.0);
	if (w.x > 0.02) { c += tile(UV, 0.0) * vec3(1.25, 0.98, 0.70) * w.x; }
	if (w.y > 0.02) { c += tile(UV, 1.0) * vec3(0.88, 0.73, 0.62) * w.y; }
	if (w.z > 0.02) { c += tile(UV, 2.0) * vec3(1.65, 1.82, 2.0) * w.z; }
	if (w.w > 0.02) {
		float patchy = smoothstep(0.35, 0.65, pick(vec3(UV * 0.021, 0.0)).g * 4.0);
		c += mix(tile(UV, 3.0), tile(UV, 5.0), patchy) * vec3(0.34, 0.43, 0.29) * w.w;
	}
	if (bloom > 0.02) {
		// Gepflegte Wiese, darauf Teppiche aus Blütenblättern
		float drift = smoothstep(0.42, 0.68, pick(vec3(UV * 0.031, 0.0)).g * 3.6);
		float bits = smoothstep(0.10, 0.20, pick(vec3(UV * 0.9, 6.0)).g);
		vec3 lawn = tile(UV, 3.0) * vec3(0.46, 0.56, 0.34);
		vec3 rose = vec3(0.46, 0.22, 0.28) * (0.55 + 0.75 * bits);
		c += mix(lawn, rose, clamp(drift * 0.72 + bits * 0.10, 0.0, 0.9)) * bloom;
	}
	float slope = smoothstep(0.82, 0.62, wnor.y);
	if (slope > 0.01) {
		vec3 r = tile(vec2(UV.x + UV.y, UV2.y) * vec2(0.6, 1.0), 4.0) * mix(vec3(1.0), vec3(0.95, 0.72, 0.60), w.y) * mix(1.0, 0.75, w.w);
		c = mix(c, r, slope * (1.0 - w.z * 0.4));
	}
	float shoulder = UV2.x;
	if (shoulder > 0.01) {
		float n = pick(vec3(UV * 0.11, 0.0)).r * 4.2;
		vec3 g = vec3(pick(vec3(UV * 0.55, 6.0)).g) * 1.25 * mix(vec3(0.62, 0.55, 0.46), vec3(1.2), w.z);
		c = mix(c, g, smoothstep(0.35, 0.65, shoulder + (n - 1.0) * 0.6));
	}
	// Große, weiche Helligkeitsflecken gegen gleichmäßige Flächen
	c *= 0.62 + 2.0 * pick(vec3(UV * 0.0083, 0.0)).r;
	c *= 1.35;
	ALBEDO = c * (1.0 - wet * 0.35);
	ROUGHNESS = 0.95 - wet * 0.35;
	SPECULAR = 0.15 + wet * 0.2;
	float puddle = smoothstep(1.25, 1.5, pick(vec3(UV * 0.05, 0.0)).r * 4.2) * wet * smoothstep(0.93, 0.99, wnor.y) * (1.0 - w.z);
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = sky_horizon.rgb * puddle * f * 0.4;
}
