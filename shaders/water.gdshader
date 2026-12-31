shader_type spatial;
// Seen: dunkles Wasser, das den Himmel spiegelt, mit gemalten hellen Wellenflecken.
global uniform vec4 sky_top : source_color;
global uniform vec4 sky_horizon : source_color;
global uniform float wet;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	float far = clamp(-VERTEX.z / 160.0, 0.0, 1.0);
	vec2 p = UV;
	float a = noise(p * vec2(0.22, 0.5) + vec2(TIME * 0.12, TIME * 0.05));
	float b = noise(p * vec2(0.7, 1.3) - vec2(TIME * 0.2, TIME * 0.11));
	float c = noise(p * 2.3 + vec2(TIME * 0.4, 0.0)) * (1.0 - far);
	float wave = a * 0.5 + b * 0.33 + c * 0.17;
	vec2 tilt = vec2(a - 0.5, b - 0.5) * mix(0.16, 0.03, far);
	vec3 n = normalize((VIEW_MATRIX * vec4(tilt.x, 1.0, tilt.y, 0.0)).xyz);
	float f = 0.10 + 0.90 * pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 3.0);
	vec3 sky = mix(sky_horizon.rgb, sky_top.rgb, 0.45);
	vec3 deep = vec3(0.012, 0.045, 0.055);
	// Harte Kanten wie mit dem Pinsel gesetzt
	float patches = smoothstep(0.54, 0.57, wave) * 0.30 + smoothstep(0.64, 0.66, wave) * 0.35;
	float shore = smoothstep(7.0, 0.0, UV2.x) * smoothstep(0.35, 0.6, b);
	float ring = wet * smoothstep(0.86, 0.95, noise(p * 6.0 + floor(TIME * 7.0) * 13.0)) * (1.0 - far);
	ALBEDO = deep;
	NORMAL = n;
	ROUGHNESS = 0.22;
	SPECULAR = 0.6;
	EMISSION = sky * clamp(f * 0.85 + patches * (0.35 + 0.65 * f) + shore * 0.25 + ring * 0.25, 0.0, 1.1);
}
