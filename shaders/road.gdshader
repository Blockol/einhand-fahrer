shader_type spatial;
// Asphalt mit Flicken, Rissen und dunklen Fahrspuren. Nass spiegelt er Himmel und Lichter.
uniform sampler2D road : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray ground : filter_linear_mipmap, repeat_enable;
global uniform vec4 sky_top : source_color;
global uniform vec4 sky_horizon : source_color;
global uniform float wet;
// Ebenen-Texturen wandelt der Browser-Renderer nicht selbst in lineare Farben um.
vec4 pick(vec3 uvl) { return vec4(pow(texture(ground, uvl).rgb, vec3(2.2)), 1.0); }
void fragment() {
	vec3 a = texture(road, UV * vec2(1.0, 0.83)).rgb;
	float big = texture(road, UV.yx * 0.13 + 0.4).r;
	float x = UV2.x;
	// Reifen haben die Mitte jeder Spur glatt und dunkel gefahren.
	float lane = abs(fract((x + 8.2) / 4.1) - 0.5) * 4.1;
	float tracks = smoothstep(0.55, 0.15, abs(lane - 0.85));
	vec3 c = a * (0.62 + big * 0.95) * vec3(0.98, 0.96, 0.94);
	c *= vec3(0.50, 0.505, 0.52) * (1.0 - tracks * 0.22);
	float dust = smoothstep(1.4, 0.0, UV2.y) * (0.35 + pick(vec3(UV * 1.2, 0.0)).r * 2.0);
	vec3 sand = pick(vec3(UV * 2.4, 6.0)).rgb * COLOR.rgb * 2.2;
	sand = mix(vec3(dot(sand, vec3(0.3, 0.6, 0.1))), sand, 0.45);
	c = mix(c, sand, clamp(dust * 0.6, 0.0, 0.7) * (1.0 - wet * 0.5));
	float hollow = smoothstep(0.50, 0.34, big + (a.r - 0.3) * 0.5) * 0.6 + tracks * 0.55;
	float w = clamp(wet * (0.35 + hollow), 0.0, 1.0);
	c *= mix(1.0, 0.45, w);
	ALBEDO = c;
	ROUGHNESS = mix(0.86, 0.20, w);
	SPECULAR = mix(0.3, 0.75, w);
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0);
	EMISSION = mix(sky_horizon.rgb, sky_top.rgb, 0.25) * f * (0.05 + w * 0.75);
}
